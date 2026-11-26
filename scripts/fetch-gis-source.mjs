import { mkdir, writeFile } from 'node:fs/promises'
import { fromUrl, writeArrayBuffer } from 'geotiff'

const aoi = { west: 106.903056, east: 107.118056, south: 20.711111, north: 20.879167 }
const rawOsm = new URL('../public/geodata/raw/osm/', import.meta.url)
const rawDem = new URL('../public/geodata/raw/dem/', import.meta.url)
await Promise.all([mkdir(rawOsm, { recursive: true }), mkdir(rawDem, { recursive: true })])

async function fetchText(url, options = {}) {
  for (let attempt = 1; attempt <= 4; attempt++) {
    try {
      const response = await fetch(url, { ...options, signal: AbortSignal.timeout(120_000) })
      if (!response.ok) throw new Error(`${response.status} ${response.statusText} for ${url}`)
      return response.text()
    } catch (error) {
      if (attempt === 4) throw error
      await new Promise((resolve) => setTimeout(resolve, attempt * 1500))
    }
  }
}

const relationUrl = new URL('https://nominatim.openstreetmap.org/search')
relationUrl.search = new URLSearchParams({ format: 'geojson', polygon_geojson: '1', limit: '5', q: 'Cat Ba Island, Vietnam' }).toString()
const relationResponse = await fetch(relationUrl, { headers: { 'user-agent': 'CAT-BA-LIFE-RP/0.1 GIS data preparation' }, signal: AbortSignal.timeout(45_000) })
if (!relationResponse.ok) throw new Error(`Nominatim returned ${relationResponse.status}`)
const relationData = await relationResponse.json()
const island = relationData.features?.find((feature) => feature.properties?.osm_type === 'relation' && String(feature.properties?.osm_id) === '15981536')
if (!island?.geometry || island.geometry.type !== 'Polygon') throw new Error('OSM relation 15981536 did not return a polygon geometry.')
await writeFile(new URL('cat-ba-island-relation.geojson', rawOsm), JSON.stringify({ ...relationData, features: [island] }))
console.log(`Saved OSM main-island relation ${island.properties.osm_id}.`)

const mx = (aoi.west + aoi.east) / 2, my = (aoi.south + aoi.north) / 2
const boxes = [
  [aoi.west, aoi.south, mx, my], [mx, aoi.south, aoi.east, my],
  [aoi.west, my, mx, aoi.north], [mx, my, aoi.east, aoi.north],
]
for (let i = 0; i < boxes.length; i++) {
  const [west, south, east, north] = boxes[i]
  const url = `https://api.openstreetmap.org/api/0.6/map?bbox=${west},${south},${east},${north}`
  const xml = await fetchText(url, { headers: { 'user-agent': 'CAT-BA-LIFE-RP/0.1 GIS data preparation', accept: 'application/xml' } })
  if (!xml.startsWith('<?xml') || !xml.includes('<osm ')) throw new Error(`OSM bbox extract ${i + 1} was not valid OSM XML.`)
  await writeFile(new URL(`cat-ba-aoi-${i + 1}.osm`, rawOsm), xml)
  console.log(`Saved OSM AOI piece ${i + 1}/4 (${Buffer.byteLength(xml)} bytes).`)
  await new Promise((resolve) => setTimeout(resolve, 1_100))
}

const demBounds = { west: aoi.west, east: aoi.east, south: aoi.south, north: aoi.north }
const pixelSizeDegrees = 1 / 3600
const width = Math.ceil((aoi.east - aoi.west) / pixelSizeDegrees)
const height = Math.ceil((aoi.north - aoi.south) / pixelSizeDegrees)
const dem = new Float32Array(width * height); dem.fill(-9999)
for (const tileLon of [106, 107]) {
  const tileName = `Copernicus_DSM_COG_10_N20_00_E${tileLon}_00_DEM`
  const tileUrl = `https://copernicus-dem-30m.s3.eu-central-1.amazonaws.com/${tileName}/${tileName}.tif`
  let image
  for (let attempt = 1; attempt <= 4; attempt++) {
    try { image = await (await fromUrl(tileUrl)).getImage(); break }
    catch (error) { if (attempt === 4) throw error; await new Promise((resolve) => setTimeout(resolve, attempt * 1500)) }
  }
  const [originX, originY] = image.getOrigin()
  const [resX, resY] = image.getResolution()
  const minLon = Math.max(aoi.west, tileLon), maxLon = Math.min(aoi.east, tileLon + 1)
  const col0 = Math.max(0, Math.floor((minLon - originX) / resX))
  const col1 = Math.min(image.getWidth(), Math.ceil((maxLon - originX) / resX))
  const row0 = Math.max(0, Math.floor((originY - aoi.north) / Math.abs(resY)))
  const row1 = Math.min(image.getHeight(), Math.ceil((originY - aoi.south) / Math.abs(resY)))
  const tileWidth = col1 - col0, tileHeight = row1 - row0
  const raster = await image.readRasters({ window: [col0, row0, col1, row1], width: tileWidth, height: tileHeight, samples: [0] })
  const values = raster[0]
  for (let row = 0; row < tileHeight; row++) for (let col = 0; col < tileWidth; col++) {
    const lon = originX + (col0 + col + 0.5) * resX
    const lat = originY + (row0 + row + 0.5) * resY
    const outCol = Math.floor((lon - aoi.west) / pixelSizeDegrees)
    const outRow = Math.floor((aoi.north - lat) / pixelSizeDegrees)
    if (outCol >= 0 && outCol < width && outRow >= 0 && outRow < height) {
      const value = Number(values[row * tileWidth + col])
      if (Number.isFinite(value)) dem[outRow * width + outCol] = value
    }
  }
  console.log(`Read native Copernicus window ${tileName} (${tileWidth} × ${tileHeight}).`)
}
if (dem.every((value) => value === -9999)) throw new Error('Copernicus DEM tiles contained no samples for the AOI.')
const tiepoint = [0, 0, 0, aoi.west, aoi.north, 0]
const tiff = writeArrayBuffer(dem, {
  width, height, BitsPerSample: [32], SampleFormat: [3], Compression: 1,
  PhotometricInterpretation: 1, SamplesPerPixel: 1, PlanarConfiguration: 1,
  ModelPixelScale: [pixelSizeDegrees, pixelSizeDegrees, 0], ModelTiepoint: tiepoint,
  GTModelTypeGeoKey: 2, GTRasterTypeGeoKey: 1, GeographicTypeGeoKey: 4326, GeogCitationGeoKey: 'WGS 84',
  GDAL_NODATA: '-9999',
})
await writeFile(new URL('copernicus-glo30-aoi-native.tif', rawDem), Buffer.from(tiff))
await writeFile(new URL('source-metadata.json', new URL('../public/geodata/raw/', import.meta.url)), JSON.stringify({
  retrievedAt: new Date().toISOString(), aoi, coordinateReferenceSystem: 'EPSG:4326',
  osm: { api: 'https://api.openstreetmap.org/api/0.6/map', islandRelation: 'https://nominatim.openstreetmap.org', relationId: 15981536, files: boxes.map((_, i) => `osm/cat-ba-aoi-${i + 1}.osm`), license: 'Open Database License (ODbL) 1.0; © OpenStreetMap contributors' },
  dem: { source: 'Copernicus DEM GLO-30 public COG', tiles: [106, 107].map((lon) => `Copernicus_DSM_COG_10_N20_00_E${lon}_00_DEM`), sourceResolution: '1 arc-second sample spacing (nominal 30 m)', file: 'dem/copernicus-glo30-aoi-native.tif', license: 'Copernicus DEM License (GLO-30-F)' },
}, null, 2))
console.log(`Saved native DEM mosaic ${width} × ${height} at nominal 30 m.`)
