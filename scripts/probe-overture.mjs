import { readFile } from 'node:fs/promises'
import duckdb from 'duckdb'

const db = new duckdb.Database(':memory:')
const exec = (sql) => new Promise((resolve, reject) => db.exec(sql, (error) => error ? reject(error) : resolve()))
const all = (sql) => new Promise((resolve, reject) => db.all(sql, (error, rows) => error ? reject(error) : resolve(rows)))
try {
  const release = await fetch('https://stac.overturemaps.org/catalog.json').then((response) => response.json())
  const root = `https://stac.overturemaps.org/${release.latest}/buildings/building`
  const collection = await fetch(`${root}/collection.json`).then((response) => response.json())
  const items = collection.links.filter((link) => link.rel === 'item')
  const matching = []
  let cursor = 0
  const workers = Array.from({ length: 24 }, async () => {
    while (cursor < items.length) {
      const link = items[cursor++]
      const item = await fetch(link.href).then((response) => response.json())
      const [west, south, east, north] = item.bbox
      if (west <= 107.118056 && east >= 106.903056 && south <= 20.879167 && north >= 20.711111) matching.push(item)
    }
  })
  await Promise.all(workers)
  console.log('Overture release', release.latest, 'items', items.length, 'matching shards', matching.map((item) => ({ id: item.id, bbox: item.bbox, url: item.assets.azure.href, bytes: item.assets.azure['file:size'] })))
  await exec('INSTALL httpfs; LOAD httpfs; INSTALL spatial; LOAD spatial;')
  const parquet = matching[0].assets.azure.href
  const sqlPath = parquet.replaceAll("'", "''")
  const boundary = JSON.parse(await readFile(new URL('../public/geodata/raw/osm/cat-ba-island-relation.geojson', import.meta.url), 'utf8')).features[0].geometry
  const boundarySql = JSON.stringify(boundary).replaceAll("'", "''")
  console.log('AOI parquet schema', (await all(`DESCRIBE SELECT * FROM read_parquet('${sqlPath}') LIMIT 0`)).map((row) => `${row.column_name} ${row.column_type}`))
  console.log('AOI footprint count', await all(`SELECT count(*) AS footprint_count FROM read_parquet('${sqlPath}') WHERE bbox.xmin <= 107.118056 AND bbox.xmax >= 106.903056 AND bbox.ymin <= 20.879167 AND bbox.ymax >= 20.711111`))
  console.log('Island-interior footprint count', await all(`WITH boundary AS (SELECT ST_GeomFromGeoJSON('${boundarySql}') AS geom) SELECT count(*) AS footprint_count FROM read_parquet('${sqlPath}'), boundary WHERE bbox.xmin <= 107.118056 AND bbox.xmax >= 106.903056 AND bbox.ymin <= 20.879167 AND bbox.ymax >= 20.711111 AND ST_CoveredBy(ST_PointOnSurface(geometry), boundary.geom)`))
  console.log('sample', await all(`SELECT id,names.primary AS name,class,subtype,height,num_floors,ST_AsGeoJSON(geometry) AS geom,to_json(sources) AS sources FROM read_parquet('${sqlPath}') WHERE bbox.xmin <= 107.05 AND bbox.xmax >= 107.04 AND bbox.ymin <= 20.73 AND bbox.ymax >= 20.72 LIMIT 1`))
} finally {
  await new Promise((resolve) => db.close(() => resolve()))
}
