import { mkdir, readFile, writeFile } from 'node:fs/promises'
import duckdb from 'duckdb'

const aoi = { west: 106.903056, east: 107.118056, south: 20.711111, north: 20.879167 }
const rawRoot = new URL('../public/geodata/raw/', import.meta.url)
const boundaryFile = new URL('osm/cat-ba-island-relation.geojson', rawRoot)
const outputRoot = new URL('overture/', rawRoot)
const outputFile = new URL('overture-buildings-aoi.geojson', outputRoot)
await mkdir(outputRoot, { recursive: true })

async function getJson(url) {
  for (let attempt = 1; attempt <= 4; attempt++) {
    try {
      const response = await fetch(url, { headers: { 'user-agent': 'CatBaLifeRP/0.2 (GIS building-footprint preparation)' }, signal: AbortSignal.timeout(30000) })
      if (!response.ok) throw new Error(`HTTP ${response.status} ${response.statusText} at ${url}`)
      return await response.json()
    } catch (error) {
      if (attempt === 4) throw error
      await new Promise((resolve) => setTimeout(resolve, 400 * attempt))
    }
  }
}

function pointInRing([x, y], ring) {
  let inside = false
  for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    const [xi, yi] = ring[i], [xj, yj] = ring[j]
    if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) inside = !inside
  }
  return inside
}

function pointInPolygon(point, rings) {
  return pointInRing(point, rings[0]) && !rings.slice(1).some((ring) => pointInRing(point, ring))
}

const catalog = await getJson('https://stac.overturemaps.org/catalog.json')
const buildingCollectionUrl = `https://stac.overturemaps.org/${catalog.latest}/buildings/building/collection.json`
const collection = await getJson(buildingCollectionUrl)
const itemLinks = collection.links.filter((link) => link.rel === 'item')
let nextItem = 0
const shards = []
const workers = Array.from({ length: 16 }, async () => {
  while (nextItem < itemLinks.length) {
    const item = await getJson(itemLinks[nextItem++].href)
    const [west, south, east, north] = item.bbox
    if (west <= aoi.east && east >= aoi.west && south <= aoi.north && north >= aoi.south) shards.push(item)
  }
})
await Promise.all(workers)
if (!shards.length) throw new Error(`No Overture building shard intersects the Cat Ba AOI in release ${catalog.latest}.`)

const db = new duckdb.Database(':memory:')
const exec = (sql) => new Promise((resolve, reject) => db.exec(sql, (error) => error ? reject(error) : resolve()))
const all = (sql) => new Promise((resolve, reject) => db.all(sql, (error, rows) => error ? reject(error) : resolve(rows)))
try {
  await exec('INSTALL httpfs; LOAD httpfs; INSTALL spatial; LOAD spatial; SET threads = 4;')
  const boundary = JSON.parse(await readFile(boundaryFile, 'utf8')).features[0].geometry
  const rings = boundary.coordinates
  const rawFeatures = []
  for (const shard of shards) {
    const parquetUrl = shard.assets.azure?.href ?? shard.assets.aws?.href
    if (!parquetUrl) throw new Error(`STAC item ${shard.id} has no downloadable GeoParquet asset.`)
    const safeUrl = parquetUrl.replaceAll("'", "''")
    const rows = await all(`
      SELECT id, names.primary AS name, class, subtype, level, height, min_height, num_floors,
        facade_color, facade_material, roof_material, roof_shape, roof_direction,
        roof_orientation, roof_color, roof_height, has_parts,
        to_json(sources) AS source_json, ST_AsGeoJSON(geometry) AS geometry_json
      FROM read_parquet('${safeUrl}')
      WHERE bbox.xmin <= ${aoi.east} AND bbox.xmax >= ${aoi.west}
        AND bbox.ymin <= ${aoi.north} AND bbox.ymax >= ${aoi.south}
    `)
    for (const row of rows) {
      if (!row.geometry_json) continue
      const geometry = JSON.parse(row.geometry_json)
      const polygons = geometry.type === 'Polygon' ? [geometry.coordinates] : geometry.type === 'MultiPolygon' ? geometry.coordinates : []
      if (!polygons.length) continue
      const ring = polygons[0][0]
      if (!ring?.length) continue
      const center = ring.slice(0, -1).reduce((sum, coordinate) => [sum[0] + coordinate[0] / (ring.length - 1), sum[1] + coordinate[1] / (ring.length - 1)], [0, 0])
      if (!pointInPolygon(center, rings)) continue
      rawFeatures.push({
        type: 'Feature', id: `overture/${row.id}`,
        properties: {
          id: row.id, name: row.name ?? null, class: row.class ?? null, subtype: row.subtype ?? null,
          level: row.level ?? null, height: row.height ?? null, min_height: row.min_height ?? null,
          num_floors: row.num_floors ?? null, facade_color: row.facade_color ?? null,
          facade_material: row.facade_material ?? null, roof_material: row.roof_material ?? null,
          roof_shape: row.roof_shape ?? null, roof_direction: row.roof_direction ?? null,
          roof_orientation: row.roof_orientation ?? null, roof_color: row.roof_color ?? null,
          roof_height: row.roof_height ?? null, has_parts: row.has_parts ?? null,
          sources: row.source_json ? JSON.parse(row.source_json) : [],
        }, geometry,
      })
    }
    console.log(`Overture shard ${shard.id}: retained ${rawFeatures.length} island footprints so far.`)
  }
  const output = {
    type: 'FeatureCollection', name: 'Overture building footprints (main Cat Ba island)',
    source: 'Overture Maps Foundation', release: catalog.latest, coordinateReferenceSystem: 'EPSG:4326',
    aoi, filters: { authoritativeBoundary: 'OpenStreetMap island relation 15981536', selection: 'Feature interior representative point inside the main-island polygon.' },
    attribution: 'Overture Maps Foundation; © OpenStreetMap contributors where indicated in each feature source record.',
    license: 'Overture Buildings theme is distributed under ODbL; per-feature sources/licenses are retained.',
    retrievedAt: new Date().toISOString(), shards: shards.map((shard) => ({ id: shard.id, href: shard.assets.azure?.href ?? shard.assets.aws?.href, bytes: shard.assets.azure?.['file:size'] ?? shard.assets.aws?.['file:size'] })),
    features: rawFeatures,
  }
  await writeFile(outputFile, JSON.stringify(output))
  console.log(JSON.stringify({ release: catalog.latest, shardCount: shards.length, bboxFeatureCount: rawFeatures.length, output: outputFile.pathname }, null, 2))
} finally {
  await new Promise((resolve) => db.close(() => resolve()))
}
