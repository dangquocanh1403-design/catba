import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { fromFile } from 'geotiff'

const root = new URL('../public/geodata/processed/', import.meta.url)
const out = new URL('../public/data/runtime-map/', import.meta.url)
await mkdir(out, { recursive: true })

const MAP_ORIGIN_UTM = [713384.9329515337, 2300262.0051513184]
const WORLD_UNITS_PER_METER = 0.00625
const localPoint = ([easting, northing]) => [
  (easting - MAP_ORIGIN_UTM[0]) * WORLD_UNITS_PER_METER,
  (northing - MAP_ORIGIN_UTM[1]) * WORLD_UNITS_PER_METER,
]
const readLayer = async (name) => JSON.parse(await readFile(new URL(`${name}.geojson`, root), 'utf8'))
const [roadsLayer, buildingsLayer, boundaryLayer, forestLayer, landmarksLayer] = await Promise.all([
  readLayer('roads'), readLayer('buildings'), readLayer('island_boundary'), readLayer('natural_features'), readLayer('landmarks'),
])

const demTiff = await fromFile(fileURLToPath(new URL('terrain_dem.tif', root)))
const demImage = await demTiff.getImage()
const [utmWest, utmNorth] = demImage.getOrigin()
const [resolutionX, resolutionY] = demImage.getResolution()
const demRaster = await demImage.readRasters({ samples: [0] })
const demSource = demRaster[0]
const dem = new Float32Array(demSource.length)
for (let index = 0; index < demSource.length; index++) dem[index] = Number(demSource[index])
const demResolutionMeters = Math.abs(resolutionX)
const demOrigin = [
  (utmWest - MAP_ORIGIN_UTM[0]) * WORLD_UNITS_PER_METER,
  (utmNorth - MAP_ORIGIN_UTM[1]) * WORLD_UNITS_PER_METER,
]

const parseWidthMeters = (properties) => {
  const explicit = String(properties.width ?? '').match(/[\d.]+/)
  if (explicit) {
    const value = Number(explicit[0])
    if (Number.isFinite(value) && value > 0.5 && value < 60) return { meters: value, source: 'OSM width tag' }
  }
  const byClass = {
    motorway: 8, trunk: 7, primary: 6.5, primary_link: 5.5, secondary: 5.8, secondary_link: 5,
    tertiary: 4.5, tertiary_link: 4, unclassified: 3.8, residential: 4, living_street: 4,
    service: 3.4, track: 2.8, path: 1.5, footway: 1.8, pedestrian: 3, steps: 1.4,
    construction: 4, corridor: 1.5, cycleway: 2,
  }
  return { meters: byClass[properties.highway] ?? 3, source: 'Estimated from OSM road class' }
}
const roadKind = (highway) => ['path', 'footway', 'steps', 'cycleway', 'pedestrian', 'track'].includes(highway)
  ? 'path'
  : ['primary', 'secondary', 'trunk', 'motorway'].includes(highway) ? 'main' : 'street'

const roadRows = []
for (const feature of roadsLayer.features) {
  const properties = feature.properties ?? {}
  const sourceId = String(feature.id ?? properties.osm_id ?? roadRows.length)
  const lineSets = feature.geometry.type === 'LineString' ? [feature.geometry.coordinates]
    : feature.geometry.type === 'MultiLineString' ? feature.geometry.coordinates : []
  const width = parseWidthMeters(properties)
  const explicitSidewalk = ['yes', 'both', 'left', 'right', 'separate'].includes(String(properties.sidewalk ?? '').toLowerCase())
  lineSets.forEach((line, segment) => {
    if (line.length < 2) return
    roadRows.push({
      id: `${sourceId}:${segment}`, sourceId, name: properties.name ?? properties.ref ?? '',
      highway: properties.highway ?? 'unclassified', surface: properties.surface ?? '',
      width: width.meters * WORLD_UNITS_PER_METER, widthMeters: width.meters, widthSource: width.source,
      sidewalks: explicitSidewalk, sidewalksSource: explicitSidewalk ? 'OSM sidewalk tag' : 'unknown',
      kind: roadKind(properties.highway), points: line.map(localPoint),
    })
  })
}

// Derive intersection patches from shared OSM segment vertices. This closes
// ribbon joins while keeping each road centerline and its source geometry.
const endpointIndex = new Map()
for (const road of roadRows) {
  for (const point of [road.points[0], road.points.at(-1)]) {
    const key = `${Math.round(point[0] / 0.001)},${Math.round(point[1] / 0.001)}`
    const entry = endpointIndex.get(key) ?? { point, roads: new Map() }
    entry.roads.set(road.sourceId, road.width)
    endpointIndex.set(key, entry)
  }
}
const junctions = [...endpointIndex.values()].filter((item) => item.roads.size >= 2).map((item, index) => ({
  id: `junction-${index}`,
  point: item.point,
  radius: Math.max(0.006, Math.max(...item.roads.values()) * 0.68),
}))

const buildingRows = buildingsLayer.features.map((feature) => {
  const p = feature.properties ?? {}
  const geometry = feature.geometry
  if (!['Polygon', 'MultiPolygon'].includes(geometry.type)) return null
  const convertRing = (ring) => ring.map(localPoint)
  const localGeometry = geometry.type === 'Polygon'
    ? { type: 'Polygon', coordinates: geometry.coordinates.map(convertRing) }
    : { type: 'MultiPolygon', coordinates: geometry.coordinates.map((polygon) => polygon.map(convertRing)) }
  const exterior = localGeometry.type === 'Polygon' ? localGeometry.coordinates[0] : localGeometry.coordinates[0][0]
  if (!exterior || exterior.length < 4) return null
  const unique = exterior.slice(0, -1)
  let twiceArea = 0, centerX = 0, centerZ = 0
  for (let i = 0; i < unique.length; i++) {
    const [x1, z1] = unique[i], [x2, z2] = unique[(i + 1) % unique.length]
    const cross = x1 * z2 - x2 * z1
    twiceArea += cross; centerX += (x1 + x2) * cross; centerZ += (z1 + z2) * cross
  }
  const center = Math.abs(twiceArea) > 1e-10
    ? [centerX / (3 * twiceArea), centerZ / (3 * twiceArea)]
    : unique.reduce((sum, point) => [sum[0] + point[0] / unique.length, sum[1] + point[1] / unique.length], [0, 0])
  return {
    id: String(feature.id ?? p.osm_id ?? p.overture_id), name: p.name ?? null,
    category: p.tourism ? 'accommodation' : p.amenity === 'restaurant' ? 'restaurant' : p.building_class ?? p.building ?? 'building',
    buildingType: p.building ?? 'unknown', tourism: p.tourism ?? null, amenity: p.amenity ?? null,
    levels: p.building_levels ?? null, heightMeters: p.height_m ?? null, roofType: p.roof_type ?? null,
    roofMaterial: p.roof_material ?? null, facadeColor: p.facade_color ?? null,
    sourceDatasets: [...new Set((p.sources ?? []).map((source) => source.dataset).filter(Boolean))],
    confidence: p.confidence_score ?? null, geometryStatus: p.geometry_status ?? 'UNKNOWN',
    heightStatus: p.height_status ?? 'UNKNOWN', center, geometry: localGeometry,
  }
}).filter(Boolean)

const boundary = boundaryLayer.features[0]
const boundaryGeometry = boundary?.geometry?.type === 'Polygon'
  ? boundary.geometry.coordinates.map((ring) => ring.map(localPoint)) : []
const forestPolygons = forestLayer.features.filter((feature) =>
  feature.properties?.natural === 'wood' || feature.properties?.landuse === 'forest',
).flatMap((feature) => {
  const polygons = feature.geometry.type === 'Polygon' ? [feature.geometry.coordinates]
    : feature.geometry.type === 'MultiPolygon' ? feature.geometry.coordinates : []
  return polygons.map((rings, index) => ({
    id: `${String(feature.id ?? 'wood')}:${index}`,
    rings: rings.map((ring) => ring.map(localPoint)),
  }))
})
const places = landmarksLayer.features.filter((feature) => feature.geometry.type === 'Point' && feature.properties?.name).map((feature) => ({
  id: String(feature.id ?? ''), name: String(feature.properties.name),
  type: feature.properties.tourism ?? feature.properties.amenity ?? feature.properties.natural ?? feature.properties.historic ?? 'landmark',
  point: localPoint(feature.geometry.coordinates),
  source: 'OpenStreetMap',
}))

function sampleElevationMeters(x, z) {
  const resolution = demResolutionMeters * WORLD_UNITS_PER_METER
  const px = (x - demOrigin[0]) / resolution - 0.5
  const py = (demOrigin[1] - z) / resolution - 0.5
  const x0 = Math.floor(px), y0 = Math.floor(py), tx = px - x0, ty = py - y0
  const samples = [[x0, y0, (1 - tx) * (1 - ty)], [x0 + 1, y0, tx * (1 - ty)], [x0, y0 + 1, (1 - tx) * ty], [x0 + 1, y0 + 1, tx * ty]]
  let value = 0, weight = 0
  for (const [column, row, factor] of samples) {
    if (column < 0 || column >= demImage.getWidth() || row < 0 || row >= demImage.getHeight()) continue
    const sample = dem[row * demImage.getWidth() + column]
    if (sample <= -9990 || !Number.isFinite(sample)) continue
    value += sample * factor; weight += factor
  }
  return weight ? Math.max(0, value / weight) : 0
}

function createVegetation() {
  let seed = 48271
  const random = () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646 }
  const roadCellSize = 0.07, roadCells = new Set()
  for (const road of roadRows) for (let index = 0; index < road.points.length - 1; index++) {
    const a = road.points[index], b = road.points[index + 1]
    const steps = Math.max(1, Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1]) / roadCellSize))
    for (let step = 0; step <= steps; step++) {
      const t = step / steps
      roadCells.add(`${Math.floor((a[0] + (b[0] - a[0]) * t) / roadCellSize)}:${Math.floor((a[1] + (b[1] - a[1]) * t) / roadCellSize)}`)
    }
  }
  const roadBufferCells = new Set()
  for (const key of roadCells) {
    const [cx, cz] = key.split(':').map(Number)
    for (let ox = -1; ox <= 1; ox++) for (let oz = -1; oz <= 1; oz++) roadBufferCells.add(`${cx + ox}:${cz + oz}`)
  }
  const buildingCellSize = 0.045, buildingCells = new Set()
  for (const building of buildingRows) {
    const polygons = building.geometry.type === 'Polygon' ? [building.geometry.coordinates] : building.geometry.coordinates
    for (const polygon of polygons) {
      const ring = polygon[0]
      if (!ring?.length) continue
      const minX = Math.min(...ring.map(([x]) => x)), maxX = Math.max(...ring.map(([x]) => x))
      const minZ = Math.min(...ring.map(([, z]) => z)), maxZ = Math.max(...ring.map(([, z]) => z))
      for (let cx = Math.floor(minX / buildingCellSize) - 1; cx <= Math.floor(maxX / buildingCellSize) + 1; cx++) {
        for (let cz = Math.floor(minZ / buildingCellSize) - 1; cz <= Math.floor(maxZ / buildingCellSize) + 1; cz++) buildingCells.add(`${cx}:${cz}`)
      }
    }
  }
  const mappedWood = forestPolygons.map((area) => area.rings[0]).filter((ring) => ring?.length > 3)
  const woodBounds = mappedWood.map((ring) => ({ minX: Math.min(...ring.map(([x]) => x)), maxX: Math.max(...ring.map(([x]) => x)), minZ: Math.min(...ring.map(([, z]) => z)), maxZ: Math.max(...ring.map(([, z]) => z)) }))
  const inRing = (x, z, ring) => {
    let inside = false
    for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      const [xi, zi] = ring[i], [xj, zj] = ring[j]
      if ((zi > z) !== (zj > z) && x < (xj - xi) * (z - zi) / (zj - zi) + xi) inside = !inside
    }
    return inside
  }
  const isMappedWood = (x, z) => mappedWood.some((ring, index) => {
    const bounds = woodBounds[index]
    return x >= bounds.minX && x <= bounds.maxX && z >= bounds.minZ && z <= bounds.maxZ && inRing(x, z, ring)
  })
  const origin = [713424.7253, 2292987.3657]
  const district = (utm, rx, rz) => ({ center: localPoint(utm), rx: rx * WORLD_UNITS_PER_METER, rz: rz * WORLD_UNITS_PER_METER })
  const exclusions = [
    district(origin, 650, 450), district([713647, 2292149], 380, 500),
    district([714351.6426311561, 2293849.5024618865], 400, 320),
    district([713797.8223390657, 2292303.956329803], 300, 300),
  ]
  const xMin = demOrigin[0], xMax = xMin + (demImage.getWidth() - 1) * demResolutionMeters * WORLD_UNITS_PER_METER
  const zMax = demOrigin[1], zMin = zMax - (demImage.getHeight() - 1) * demResolutionMeters * WORLD_UNITS_PER_METER
  const trees = []
  for (let attempt = 0; attempt < 240000 && trees.length < 28000; attempt++) {
    const x = xMin + random() * (xMax - xMin), z = zMin + random() * (zMax - zMin)
    const height = sampleElevationMeters(x, z), mapped = isMappedWood(x, z)
    if (height <= 0.8 || (!mapped && height < 12)) continue
    if (exclusions.some(({ center, rx, rz }) => ((x - center[0]) / rx) ** 2 + ((z - center[1]) / rz) ** 2 < 0.85)) continue
    if (buildingCells.has(`${Math.floor(x / buildingCellSize)}:${Math.floor(z / buildingCellSize)}`)
      || roadBufferCells.has(`${Math.floor(x / roadCellSize)}:${Math.floor(z / roadCellSize)}`)) continue
    const probe = 0.15
    const slope = Math.max(
      Math.abs(sampleElevationMeters(x + probe, z) - sampleElevationMeters(x - probe, z)),
      Math.abs(sampleElevationMeters(x, z + probe) - sampleElevationMeters(x, z - probe)),
    ) / (2 * probe / WORLD_UNITS_PER_METER)
    if (!mapped && slope > 0.62) continue
    trees.push({ x, z, scale: mapped ? 0.82 + random() * 0.45 : 0.68 + random() * 0.48, yaw: random() * Math.PI * 2, species: mapped ? 'woodland' : 'upland' })
  }
  return { trees, provenance: 'procedural visual canopy on mapped woodland and elevated DEM land; not a verified forest inventory' }
}
const vegetation = createVegetation()

const metadata = {
  crs: 'EPSG:32648', coordinateUnits: 'meters scaled by 0.00625 for the current game scene',
  mapOriginUtm: MAP_ORIGIN_UTM, worldUnitsPerMeter: WORLD_UNITS_PER_METER,
  dem: { width: demImage.getWidth(), height: demImage.getHeight(), origin: demOrigin,
    resolution: demResolutionMeters * WORLD_UNITS_PER_METER, resolutionMeters: demResolutionMeters,
    nodata: -9999, source: 'Copernicus GLO-30, reprojected EPSG:32648 terrain_dem.tif' },
  counts: { roads: roadRows.length, junctions: junctions.length, buildings: buildingRows.length,
    forestPolygons: forestPolygons.length, namedOsmPlaces: places.length, vegetationInstances: vegetation.trees.length },
  vegetation: { provenance: vegetation.provenance },
}
const write = (name, payload) => writeFile(new URL(name, out), JSON.stringify(payload))
await Promise.all([
  write('metadata.json', metadata),
  writeFile(new URL('elevation.f32', out), Buffer.from(dem.buffer)),
  write('roads.json', { roads: roadRows, junctions }),
  write('buildings.json', { buildings: buildingRows }),
  write('context.json', { boundary: boundaryGeometry, forestPolygons, places }),
  write('vegetation.json', vegetation),
])
console.log(JSON.stringify(metadata, null, 2))
