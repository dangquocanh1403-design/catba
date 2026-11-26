import { mkdir, writeFile } from 'node:fs/promises'
import { fromUrl } from 'geotiff'

const bounds = { west: 106.89, east: 107.21, south: 20.67, north: 20.91 }
const grid = { width: 384, height: 288 }
const out = new URL('../public/data/', import.meta.url)
await mkdir(out, { recursive: true })

const elevations = new Int16Array(grid.width * grid.height)
elevations.fill(-32768)
for (const tileLon of [106, 107]) {
  const tile = `Copernicus_DSM_COG_10_N20_00_E${tileLon}_00_DEM`
  const url = `https://copernicus-dem-30m.s3.eu-central-1.amazonaws.com/${tile}/${tile}.tif`
  console.log(`Reading ${tile} ...`)
  const image = await (await fromUrl(url)).getImage()
  const west = Math.max(bounds.west, tileLon), east = Math.min(bounds.east, tileLon + 1)
  const firstCol = Math.max(0, Math.round((west - bounds.west) / (bounds.east - bounds.west) * (grid.width - 1)))
  const lastCol = Math.min(grid.width - 1, Math.round((east - bounds.west) / (bounds.east - bounds.west) * (grid.width - 1)))
  const partWidth = lastCol - firstCol + 1
  const xStart = Math.round((west - tileLon) * 3600), xEnd = Math.round((east - tileLon) * 3600)
  const yStart = Math.round((21 - bounds.north) * 3600), yEnd = Math.round((21 - bounds.south) * 3600)
  const raster = await image.readRasters({
    window: [xStart, yStart, xEnd, yEnd],
    width: partWidth,
    height: grid.height,
    resampleMethod: 'bilinear',
    samples: [0],
  })
  const values = raster[0]
  for (let row = 0; row < grid.height; row++) for (let col = 0; col < partWidth; col++) {
    const value = Number(values[row * partWidth + col])
    elevations[row * grid.width + firstCol + col] = Number.isFinite(value) && value > 0 ? Math.round(value * 10) : 0
  }
}

const demBytes = Buffer.from(elevations.buffer, elevations.byteOffset, elevations.byteLength)
await writeFile(new URL('cat-ba-dem.bin', out), demBytes)
await writeFile(new URL('cat-ba-dem.json', out), JSON.stringify({ ...grid, bounds, format: 'int16-decimeters-little-endian', source: 'Copernicus DEM GLO-30 Public, 2021 release; resampled bilinearly to this local grid.' }, null, 2))

const osmBoxes = [
  [106.89, 20.67, 107.05, 20.79], [107.05, 20.67, 107.21, 20.79],
  [106.89, 20.79, 107.05, 20.91], [107.05, 20.79, 107.21, 20.91],
]
const nodes = new Map(), ways = new Map()
const attributes = (source) => Object.fromEntries([...source.matchAll(/([\w:]+)="([^"]*)"/g)].map((match) => [match[1], match[2].replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&apos;', "'").replaceAll('&lt;', '<').replaceAll('&gt;', '>')]))
for (const [west, south, east, north] of osmBoxes) {
  const url = `https://api.openstreetmap.org/api/0.6/map?bbox=${west},${south},${east},${north}`
  console.log(`Reading OpenStreetMap bbox ${west},${south},${east},${north} ...`)
  const response = await fetch(url, { headers: { 'user-agent': 'CatBaLifeRP/0.1 (local game map asset preparation)' }, signal: AbortSignal.timeout(60000) })
  if (!response.ok) throw new Error(`OpenStreetMap API returned ${response.status} ${response.statusText}`)
  const xml = await response.text()
  for (const match of xml.matchAll(/<node\b([^>]*)\/?\s*>/g)) {
    const node = attributes(match[1]); if (node.id && node.lon && node.lat) nodes.set(node.id, { id: node.id, lon: Number(node.lon), lat: Number(node.lat) })
  }
  for (const match of xml.matchAll(/<way\b([^>]*)>([\s\S]*?)<\/way>/g)) {
    const header = attributes(match[1]), body = match[2]
    if (!header.id) continue
    const refs = [...body.matchAll(/<nd\b([^>]*)\/?\s*>/g)].map((item) => attributes(item[1]).ref).filter(Boolean)
    const tags = Object.fromEntries([...body.matchAll(/<tag\b([^>]*)\/?\s*>/g)].map((item) => { const tag = attributes(item[1]); return [tag.k, tag.v] }))
    ways.set(header.id, { id: header.id, nodes: refs, tags })
  }
}

const widthFor = (highway) => ({ motorway: 5, trunk: 5, primary: 4.6, primary_link: 3.8, secondary: 4, secondary_link: 3.5, tertiary: 3.4, tertiary_link: 3, unclassified: 2.8, residential: 2.7, living_street: 2.5, pedestrian: 2, service: 2.1, track: 1.9, path: 1.35, footway: 1.35, steps: 1.2, construction: 2.4, corridor: 1.2 }[highway])
const inBounds = (node) => node && node.lon >= bounds.west && node.lon <= bounds.east && node.lat >= bounds.south && node.lat <= bounds.north
const toWorld = (node) => [Number((((node.lon - bounds.west) / (bounds.east - bounds.west) - 0.5) * 210).toFixed(3)), Number((((node.lat - bounds.south) / (bounds.north - bounds.south) - 0.5) * 166).toFixed(3))]
const roadWays = [...ways.values()].filter((way) => widthFor(way.tags.highway) !== undefined)
const nodeWays = new Map()
for (const way of roadWays) for (const id of way.nodes) {
  const set = nodeWays.get(id) ?? new Set(); set.add(way.id); nodeWays.set(id, set)
}
const roadFeatures = roadWays.map((way) => {
  const highway = way.tags.highway
  const geometry = way.nodes.map((id) => nodes.get(id)).filter(inBounds)
  if (geometry.length < 2) return null
  const center = geometry.reduce((acc, node) => [acc[0] + node.lon, acc[1] + node.lat], [0, 0]).map((value) => value / geometry.length)
  const inTown = Math.hypot((center[0] - 107.0482) / 0.04, (center[1] - 20.7278) / 0.028) < 1
  return {
    id: way.id,
    name: way.tags.name ?? way.tags.ref ?? '',
    highway,
    surface: way.tags.surface ?? '',
    width: Number((widthFor(highway) * 0.00625).toFixed(5)),
    sidewalks: inTown && !['path', 'footway', 'steps', 'track'].includes(highway),
    kind: ['path', 'footway', 'steps', 'track'].includes(highway) ? 'path' : ['primary', 'secondary', 'trunk', 'motorway'].includes(highway) ? 'main' : 'street',
    nodes: way.nodes.filter((id) => nodes.has(id)),
    points: geometry.map(toWorld),
  }
}).filter(Boolean)

const roadWidthById = new Map(roadFeatures.map((way) => [way.id, way.width]))
const junctions = []
for (const [id, wayIds] of nodeWays) {
  const node = nodes.get(id)
  if (wayIds.size < 3 || !inBounds(node)) continue
  const widest = Math.max(...[...wayIds].map((wayId) => roadWidthById.get(wayId) ?? 0))
  junctions.push({ id, degree: wayIds.size, point: toWorld(node), radius: Number(Math.max(0.012, widest * 0.68).toFixed(4)) })
}

const buildingFeatures = [...ways.values()].filter((way) => way.tags.building && way.nodes.length >= 5 && way.nodes[0] === way.nodes.at(-1)).map((way) => {
  if (way.nodes.slice(0, -1).some((id) => !inBounds(nodes.get(id)))) return null
  const polygon = way.nodes.map((id) => nodes.get(id)).filter(inBounds)
  if (polygon.length < 4) return null
  const points = polygon.map(toWorld), center = points.slice(0, -1).reduce((sum, point) => [sum[0] + point[0] / (points.length - 1), sum[1] + point[1] / (points.length - 1)], [0, 0])
  let xx = 0, zz = 0, xz = 0
  for (const [x, z] of points) { xx += (x - center[0]) ** 2; zz += (z - center[1]) ** 2; xz += (x - center[0]) * (z - center[1]) }
  const yaw = 0.5 * Math.atan2(2 * xz, xx - zz), cos = Math.cos(yaw), sin = Math.sin(yaw)
  const along = points.map(([x, z]) => (x - center[0]) * cos + (z - center[1]) * sin)
  const across = points.map(([x, z]) => -(x - center[0]) * sin + (z - center[1]) * cos)
  const rawWidth = Math.max(...along) - Math.min(...along), rawDepth = Math.max(...across) - Math.min(...across)
  const levels = Math.min(6, Math.max(1, Number(way.tags['building:levels'] ?? way.tags.levels ?? (['apartments', 'hotel', 'commercial'].includes(way.tags.building) ? 3 : 1))))
  return { id: way.id, center, size: [Math.max(0.18, Math.min(10, rawWidth * 4)), Math.max(0.18, Math.min(10, rawDepth * 4))], yaw, levels, type: way.tags.building, amenity: way.tags.amenity ?? '', tourism: way.tags.tourism ?? '' }
}).filter(Boolean)

await writeFile(new URL('cat-ba-roads.json', out), JSON.stringify({ bounds, ways: roadFeatures.map(({ nodes: _, ...way }) => way), junctions }, null, 0))
await writeFile(new URL('cat-ba-buildings.json', out), JSON.stringify({ bounds, buildings: buildingFeatures }, null, 0))
let minElevation = Infinity, maxElevation = -Infinity, validCells = 0
for (const value of elevations) if (value > 0) { minElevation = Math.min(minElevation, value); maxElevation = Math.max(maxElevation, value); validCells++ }
console.log(JSON.stringify({
  dem: { tiles: 2, grid, minMeters: minElevation / 10, maxMeters: maxElevation / 10, validCells },
  osm: { roads: roadFeatures.length, buildings: buildingFeatures.length, junctions: junctions.length, nodes: nodes.size, totalWays: ways.size },
  output: ['public/data/cat-ba-dem.bin', 'public/data/cat-ba-dem.json', 'public/data/cat-ba-roads.json', 'public/data/cat-ba-buildings.json'],
}, null, 2))
