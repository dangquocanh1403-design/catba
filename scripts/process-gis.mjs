import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { fromFile, writeArrayBuffer } from 'geotiff'
import sharp from 'sharp'

const aoi = { west: 106.903056, east: 107.118056, south: 20.711111, north: 20.879167 }
const R = Math.PI / 180
const rawRoot = new URL('../public/geodata/raw/', import.meta.url)
const processedRoot = new URL('../public/geodata/processed/', import.meta.url)
const previewRoot = new URL('../public/geodata/preview/', import.meta.url)
await Promise.all([mkdir(processedRoot, { recursive: true }), mkdir(previewRoot, { recursive: true })])

function utm48([lon, lat]) {
  const a = 6378137, e2 = 0.0066943799901413165, ep2 = e2 / (1 - e2), k0 = 0.9996
  const phi = lat * R, lambda = lon * R, lambda0 = 105 * R
  const sinPhi = Math.sin(phi), cosPhi = Math.cos(phi), tanPhi = Math.tan(phi)
  const n = a / Math.sqrt(1 - e2 * sinPhi * sinPhi), t = tanPhi * tanPhi, c = ep2 * cosPhi * cosPhi, aa = cosPhi * (lambda - lambda0)
  const m = a * ((1 - e2 / 4 - 3 * e2 ** 2 / 64 - 5 * e2 ** 3 / 256) * phi
    - (3 * e2 / 8 + 3 * e2 ** 2 / 32 + 45 * e2 ** 3 / 1024) * Math.sin(2 * phi)
    + (15 * e2 ** 2 / 256 + 45 * e2 ** 3 / 1024) * Math.sin(4 * phi)
    - (35 * e2 ** 3 / 3072) * Math.sin(6 * phi))
  const easting = 500000 + k0 * n * (aa + (1 - t + c) * aa ** 3 / 6 + (5 - 18 * t + t ** 2 + 72 * c - 58 * ep2) * aa ** 5 / 120)
  const northing = k0 * (m + n * tanPhi * (aa ** 2 / 2 + (5 - t + 9 * c + 4 * c ** 2) * aa ** 4 / 24 + (61 - 58 * t + t ** 2 + 600 * c - 330 * ep2) * aa ** 6 / 720))
  return [easting, northing]
}

function inverseUtm([easting, northing]) {
  const a = 6378137, e2 = 0.0066943799901413165, ep2 = e2 / (1 - e2), k0 = 0.9996
  const x = easting - 500000, m = northing / k0
  const mu = m / (a * (1 - e2 / 4 - 3 * e2 ** 2 / 64 - 5 * e2 ** 3 / 256))
  const e1 = (1 - Math.sqrt(1 - e2)) / (1 + Math.sqrt(1 - e2))
  const j1 = 3 * e1 / 2 - 27 * e1 ** 3 / 32, j2 = 21 * e1 ** 2 / 16 - 55 * e1 ** 4 / 32
  const j3 = 151 * e1 ** 3 / 96, j4 = 1097 * e1 ** 4 / 512
  const fp = mu + j1 * Math.sin(2 * mu) + j2 * Math.sin(4 * mu) + j3 * Math.sin(6 * mu) + j4 * Math.sin(8 * mu)
  const sin = Math.sin(fp), cos = Math.cos(fp), tan = Math.tan(fp)
  const c1 = ep2 * cos ** 2, t1 = tan ** 2, n1 = a / Math.sqrt(1 - e2 * sin ** 2), r1 = a * (1 - e2) / (1 - e2 * sin ** 2) ** 1.5
  const d = x / (n1 * k0)
  const lat = fp - (n1 * tan / r1) * (d ** 2 / 2 - (5 + 3 * t1 + 10 * c1 - 4 * c1 ** 2 - 9 * ep2) * d ** 4 / 24 + (61 + 90 * t1 + 298 * c1 + 45 * t1 ** 2 - 252 * ep2 - 3 * c1 ** 2) * d ** 6 / 720)
  const lon = 105 * R + (d - (1 + 2 * t1 + c1) * d ** 3 / 6 + (5 - 2 * c1 + 28 * t1 - 3 * c1 ** 2 + 8 * ep2 + 24 * t1 ** 2) * d ** 5 / 120) / cos
  return [lon / R, lat / R]
}

const POINT_BIN_DEGREES = 0.0005
const EDGE_BIN_DEGREES = 0.002
function makeRingIndex(ring) {
  let minY = Infinity, maxY = -Infinity
  for (const point of ring) { minY = Math.min(minY, point[1]); maxY = Math.max(maxY, point[1]) }
  const yBuckets = new Map()
  const edgeBuckets = new Map()
  for (let i = 0; i < ring.length - 1; i++) {
    const a = ring[i], b = ring[i + 1]
    for (let bin = Math.floor(Math.min(a[1], b[1]) / POINT_BIN_DEGREES); bin <= Math.floor(Math.max(a[1], b[1]) / POINT_BIN_DEGREES); bin++) {
      const list = yBuckets.get(bin) ?? []; list.push(i); yBuckets.set(bin, list)
    }
    const minX = Math.floor(Math.min(a[0], b[0]) / EDGE_BIN_DEGREES), maxX = Math.floor(Math.max(a[0], b[0]) / EDGE_BIN_DEGREES)
    const minEdgeY = Math.floor(Math.min(a[1], b[1]) / EDGE_BIN_DEGREES), maxEdgeY = Math.floor(Math.max(a[1], b[1]) / EDGE_BIN_DEGREES)
    for (let bx = minX; bx <= maxX; bx++) for (let by = minEdgeY; by <= maxEdgeY; by++) {
      const key = `${bx},${by}`, list = edgeBuckets.get(key) ?? []; list.push(i); edgeBuckets.set(key, list)
    }
  }
  return { ring, yBuckets, edgeBuckets, minY, maxY }
}

function pointInRing(point, index) {
  const [x, y] = point
  if (y < index.minY || y > index.maxY) return false
  const edges = index.yBuckets.get(Math.floor(y / POINT_BIN_DEGREES)) ?? []
  let inside = false
  for (const i of edges) {
    const [xi, yi] = index.ring[i], [xj, yj] = index.ring[i + 1]
    if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) inside = !inside
  }
  return inside
}

function pointInPolygon(point, indexes) {
  return pointInRing(point, indexes[0]) && !indexes.slice(1).some((ring) => pointInRing(point, ring))
}

function polygonArea(ring) {
  let area = 0
  for (let i = 0; i < ring.length - 1; i++) area += ring[i][0] * ring[i + 1][1] - ring[i + 1][0] * ring[i][1]
  return Math.abs(area / 2)
}

function segmentCuts(a, b, index) {
  const rx = b[0] - a[0], ry = b[1] - a[1], cuts = [0, 1]
  const edgeCells = new Set()
  const x0 = Math.floor(Math.min(a[0], b[0]) / EDGE_BIN_DEGREES), x1 = Math.floor(Math.max(a[0], b[0]) / EDGE_BIN_DEGREES)
  const y0 = Math.floor(Math.min(a[1], b[1]) / EDGE_BIN_DEGREES), y1 = Math.floor(Math.max(a[1], b[1]) / EDGE_BIN_DEGREES)
  for (let bx = x0; bx <= x1; bx++) for (let by = y0; by <= y1; by++) for (const i of index.edgeBuckets.get(`${bx},${by}`) ?? []) edgeCells.add(i)
  for (const i of edgeCells) {
    const ring = index.ring
    const c = ring[i], d = ring[i + 1], sx = d[0] - c[0], sy = d[1] - c[1]
    const denominator = rx * sy - ry * sx
    if (Math.abs(denominator) < 1e-12) continue
    const qx = c[0] - a[0], qy = c[1] - a[1]
    const t = (qx * sy - qy * sx) / denominator, u = (qx * ry - qy * rx) / denominator
    if (t > 0 && t < 1 && u >= 0 && u <= 1) cuts.push(t)
  }
  return [...new Set(cuts)].sort((x, y) => x - y)
}

function clipLine(coords, indexes) {
  const paths = []; let path = []
  const close = () => { if (path.length > 1) paths.push(path); path = [] }
  const interpolate = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
  for (let i = 0; i < coords.length - 1; i++) {
    const a = coords[i], b = coords[i + 1], cuts = segmentCuts(a, b, indexes[0])
    for (let j = 0; j < cuts.length - 1; j++) {
      const t0 = cuts[j], t1 = cuts[j + 1], mid = interpolate(a, b, (t0 + t1) / 2)
      if (!pointInPolygon(mid, indexes)) { close(); continue }
      const start = interpolate(a, b, t0), end = interpolate(a, b, t1)
      if (!path.length || Math.hypot(path.at(-1)[0] - start[0], path.at(-1)[1] - start[1]) > 1e-7) { close(); path = [start] }
      path.push(end)
    }
  }
  close()
  return paths
}

function decodeXml(value) {
  return value.replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&apos;', "'").replaceAll('&lt;', '<').replaceAll('&gt;', '>')
}

function parseAttributes(source) {
  return Object.fromEntries([...source.matchAll(/([\w:]+)="([^"]*)"/g)].map((match) => [match[1], decodeXml(match[2])]))
}

const rawBoundary = JSON.parse(await readFile(new URL('osm/cat-ba-island-relation.geojson', rawRoot), 'utf8'))
const boundaryFeature = rawBoundary.features[0]
const boundaryRings = boundaryFeature.geometry.coordinates
const boundaryIndexes = boundaryRings.map(makeRingIndex)
if (boundaryFeature.geometry.type !== 'Polygon' || boundaryRings[0].length < 100) throw new Error('The OSM island relation geometry failed validation.')
for (const ring of boundaryRings) {
  if (Math.hypot(ring[0][0] - ring.at(-1)[0], ring[0][1] - ring.at(-1)[1]) > 1e-8) throw new Error('The source island boundary is not closed.')
}

const nodes = new Map(), ways = new Map()
for (let i = 1; i <= 4; i++) {
  const xml = await readFile(new URL(`osm/cat-ba-aoi-${i}.osm`, rawRoot), 'utf8')
  const nodePattern = /<node\b([^>]*?)(?:\/>|>([\s\S]*?)<\/node>)/g
  for (const match of xml.matchAll(nodePattern)) {
    const attrs = parseAttributes(match[1])
    if (!attrs.id || !attrs.lat || !attrs.lon) continue
    const tags = Object.fromEntries([...(match[2] ?? '').matchAll(/<tag\b([^>]*)\/>/g)].map((tag) => { const item = parseAttributes(tag[1]); return [item.k, item.v] }))
    nodes.set(attrs.id, { id: attrs.id, coordinate: [Number(attrs.lon), Number(attrs.lat)], tags })
  }
  for (const match of xml.matchAll(/<way\b([^>]*)>([\s\S]*?)<\/way>/g)) {
    const attrs = parseAttributes(match[1]), body = match[2]
    if (!attrs.id) continue
    const refs = [...body.matchAll(/<nd\b([^>]*)\/>/g)].map((nd) => parseAttributes(nd[1]).ref).filter(Boolean)
    const tags = Object.fromEntries([...body.matchAll(/<tag\b([^>]*)\/>/g)].map((tag) => { const item = parseAttributes(tag[1]); return [item.k, item.v] }))
    ways.set(attrs.id, { id: attrs.id, refs, tags })
  }
}
console.log(`Parsed source extracts: ${nodes.size} distinct nodes, ${ways.size} distinct ways.`)

function feature(id, tags, geometry, extra = {}) {
  return { type: 'Feature', id, properties: { ...tags, ...extra }, geometry }
}

const boundaryProjected = boundaryRings.map((ring) => ring.map(utm48))
const islandGeometry = { type: 'Polygon', coordinates: boundaryProjected }
const islandBoundary = feature(`relation/${boundaryFeature.properties.osm_id}`, {
  name: boundaryFeature.properties.name, source: 'OpenStreetMap relation', osm_id: boundaryFeature.properties.osm_id,
}, islandGeometry)

const roadFeatures = [], buildingFeatures = [], landFeatures = [], naturalFeatures = [], landmarkFeatures = []
const namedSeen = new Set()
for (const [id, node] of nodes) {
  if (node.tags.name && pointInPolygon(node.coordinate, boundaryIndexes)) {
    const key = `${node.tags.name}|${node.coordinate.join(',')}`
    if (!namedSeen.has(key) && Object.entries(node.tags).some(([tag]) => ['place', 'tourism', 'historic', 'amenity', 'natural', 'leisure', 'man_made', 'shop'].includes(tag))) {
      namedSeen.add(key); landmarkFeatures.push(feature(`node/${id}`, { ...node.tags, osm_type: 'node', osm_id: id }, { type: 'Point', coordinates: utm48(node.coordinate) }))
    }
  }
}
let processedWayCount = 0
for (const way of ways.values()) {
  processedWayCount++
  if (processedWayCount % 500 === 0) console.log(`Processed ${processedWayCount}/${ways.size} OSM ways...`)
  const coords = way.refs.map((ref) => nodes.get(ref)?.coordinate).filter(Boolean)
  if (coords.length < 2) continue
  if (way.tags.highway) {
    const clipped = clipLine(coords, boundaryIndexes)
    if (clipped.length) {
      const lines = clipped.map((line) => line.map(utm48))
      roadFeatures.push(feature(`way/${way.id}`, way.tags, lines.length === 1 ? { type: 'LineString', coordinates: lines[0] } : { type: 'MultiLineString', coordinates: lines }))
    }
  }
  const closed = way.refs.length >= 4 && way.refs[0] === way.refs.at(-1) && coords.length === way.refs.length
  if (closed && way.tags.building) {
    const center = coords.slice(0, -1).reduce((sum, point) => [sum[0] + point[0] / (coords.length - 1), sum[1] + point[1] / (coords.length - 1)], [0, 0])
    if (pointInPolygon(center, boundaryIndexes) && coords.slice(0, -1).every((point) => pointInPolygon(point, boundaryIndexes))) {
      buildingFeatures.push(feature(`way/${way.id}`, way.tags, { type: 'Polygon', coordinates: [coords.map(utm48)] }))
    }
  }
  const polygonTag = way.tags.landuse || way.tags.natural || way.tags.leisure || way.tags.waterway
  if (closed && polygonTag) {
    const center = coords.slice(0, -1).reduce((sum, point) => [sum[0] + point[0] / (coords.length - 1), sum[1] + point[1] / (coords.length - 1)], [0, 0])
    if (pointInPolygon(center, boundaryIndexes) && coords.slice(0, -1).every((point) => pointInPolygon(point, boundaryIndexes))) {
      const target = way.tags.landuse || way.tags.leisure ? landFeatures : naturalFeatures
      target.push(feature(`way/${way.id}`, way.tags, { type: 'Polygon', coordinates: [coords.map(utm48)] }))
    }
  } else if (!closed && way.tags.natural) {
    const clipped = clipLine(coords, boundaryIndexes)
    for (const line of clipped) naturalFeatures.push(feature(`way/${way.id}`, way.tags, { type: 'LineString', coordinates: line.map(utm48) }))
  }
  if (way.tags.name && Object.entries(way.tags).some(([tag]) => ['place', 'tourism', 'historic', 'amenity', 'natural', 'leisure', 'man_made', 'shop'].includes(tag))) {
    const center = coords.reduce((sum, point) => [sum[0] + point[0] / coords.length, sum[1] + point[1] / coords.length], [0, 0])
    const key = `${way.tags.name}|${center.join(',')}`
    if (pointInPolygon(center, boundaryIndexes) && !namedSeen.has(key)) {
      namedSeen.add(key)
      const geometry = closed ? { type: 'Polygon', coordinates: [coords.map(utm48)] } : { type: 'Point', coordinates: utm48(center) }
      landmarkFeatures.push(feature(`way/${way.id}`, { ...way.tags, osm_type: 'way', osm_id: way.id }, geometry))
    }
  }
}

const overtureRaw = JSON.parse(await readFile(new URL('overture/overture-buildings-aoi.geojson', rawRoot), 'utf8'))
if (!overtureRaw.features?.length) throw new Error('Overture raw building footprint extract is missing or empty; run npm run gis:overture first.')
const sourceMetadata = JSON.parse(await readFile(new URL('source-metadata.json', rawRoot), 'utf8'))
const numericValue = (value) => {
  if (value == null || value === '') return null
  const number = Number.parseFloat(String(value).replace(',', '.'))
  return Number.isFinite(number) ? number : null
}
const areaOfRings = (rings) => Math.max(0, Math.abs(polygonArea(rings[0])) - rings.slice(1).reduce((sum, ring) => sum + Math.abs(polygonArea(ring)), 0))
const areaOfProjectedGeometry = (geometry) => {
  if (geometry.type === 'Polygon') return areaOfRings(geometry.coordinates)
  if (geometry.type === 'MultiPolygon') return geometry.coordinates.reduce((sum, rings) => sum + areaOfRings(rings), 0)
  return 0
}
const geometryCenter = (geometry) => {
  const ring = geometry.type === 'Polygon' ? geometry.coordinates[0] : geometry.coordinates[0]?.[0]
  if (!ring?.length) return [0, 0]
  return ring.slice(0, -1).reduce((sum, coordinate) => [sum[0] + coordinate[0] / (ring.length - 1), sum[1] + coordinate[1] / (ring.length - 1)], [0, 0])
}
const projectGeometry = (geometry) => {
  if (geometry.type === 'Polygon') return { type: 'Polygon', coordinates: geometry.coordinates.map((ring) => ring.map(utm48)) }
  if (geometry.type === 'MultiPolygon') return { type: 'MultiPolygon', coordinates: geometry.coordinates.map((rings) => rings.map((ring) => ring.map(utm48))) }
  return null
}

// Nhãn hình học tự động. CONTEXT.md mục 2.7: VERIFIED cần >= 2 nguồn độc lập đã đối chiếu.
// Pipeline này không so sánh hình học giữa các nguồn, và bản ghi Overture khớp với OSM thực chất là
// bản sao dữ liệu OSM (cùng record_id), nên không được coi là nguồn thứ hai. Vì vậy mọi footprint
// chỉ được gán ESTIMATED. VERIFIED chỉ được đặt sau khi có đối chiếu độc lập (xem qa/ và gis:validate).
const GEOMETRY_STATUS_AUTO = 'ESTIMATED'

const osmBuildingsById = new Map(buildingFeatures.map((item) => [String(item.id).replace(/^way\//, ''), item]))
for (const building of buildingFeatures) {
  const tags = building.properties
  const osmId = String(building.id).replace(/^way\//, '')
  const center = geometryCenter(building.geometry)
  const geoCenter = inverseUtm(center)
  const footprintArea = areaOfProjectedGeometry(building.geometry)
  const levels = numericValue(tags['building:levels'] ?? tags.levels)
  const height = numericValue(tags.height)
  const sources = [{ dataset: 'OpenStreetMap', license: 'ODbL-1.0', record_id: `way/${osmId}`, update_time: sourceMetadata.retrievedAt, provider: 'openstreetmap' }]
  Object.assign(tags, {
    osm_id: osmId, overture_id: null, name: tags.name ?? null,
    latitude: geoCenter[1], longitude: geoCenter[0], footprint_area_m2: Number(footprintArea.toFixed(2)),
    building_levels: levels, height_m: height, roof_type: tags['roof:shape'] ?? null,
    address: [tags['addr:housenumber'], tags['addr:street'], tags['addr:suburb'], tags['addr:city']].filter(Boolean).join(', ') || null,
    source: 'OpenStreetMap', source_date: sourceMetadata.retrievedAt, sources,
    confidence_score: null, geometry_status: GEOMETRY_STATUS_AUTO, height_status: height !== null ? 'VERIFIED' : levels !== null ? 'ESTIMATED' : 'UNKNOWN', appearance_status: 'UNKNOWN',
  })
}

const matchedOvertureIds = new Set()
let mergedOvertureCount = 0, unmatchedOvertureCount = 0, badOvertureCount = 0
for (const rawFeature of overtureRaw.features) {
  const properties = rawFeature.properties ?? {}
  const projectedGeometry = projectGeometry(rawFeature.geometry)
  if (!projectedGeometry) { badOvertureCount++; continue }
  const rings = projectedGeometry.type === 'Polygon' ? projectedGeometry.coordinates : projectedGeometry.coordinates.flat()
  if (rings.some((ring) => ring.length < 4 || ring.some((point) => !Number.isFinite(point[0]) || !Number.isFinite(point[1])))) { badOvertureCount++; continue }
  const area = areaOfProjectedGeometry(projectedGeometry)
  if (!Number.isFinite(area) || area < 0.5 || area > 100000) { badOvertureCount++; continue }
  const sourceRows = Array.isArray(properties.sources) ? properties.sources : []
  const osmSource = sourceRows.find((source) => source.dataset === 'OpenStreetMap' && source.record_id)
  const osmId = osmSource?.record_id?.match(/(?:way|w)\/(\d+)|w(\d+)/)?.slice(1).find(Boolean) ?? null
  const osmMatch = osmId ? osmBuildingsById.get(String(osmId)) : null
  const confidenceValues = sourceRows.map((source) => source.confidence).filter((value) => Number.isFinite(value))
  const confidence = confidenceValues.length ? Math.max(...confidenceValues) : null
  const datasetNames = [...new Set(sourceRows.map((source) => source.dataset).filter(Boolean))]
  const center = geometryCenter(projectedGeometry), geoCenter = inverseUtm(center)
  const name = properties.name ?? (osmMatch?.properties.name || null)
  const tags = osmMatch?.properties ?? {}
  const sourceDate = sourceRows.map((source) => source.update_time || source.version).find(Boolean) ?? overtureRaw.release
  const levels = numericValue(tags['building:levels'] ?? tags.levels) ?? numericValue(properties.num_floors)
  const height = numericValue(tags.height) ?? numericValue(properties.height)
  const normalized = {
    osm_id: osmId ?? tags.osm_id ?? null, overture_id: properties.id ?? null,
    name, building: tags.building ?? properties.class ?? properties.subtype ?? 'unknown',
    building_class: properties.class ?? null, building_subtype: properties.subtype ?? null,
    tourism: tags.tourism ?? null, amenity: tags.amenity ?? null,
    latitude: geoCenter[1], longitude: geoCenter[0], footprint_area_m2: Number(area.toFixed(2)),
    building_levels: levels, height_m: height,
    roof_type: tags['roof:shape'] ?? properties.roof_shape ?? null,
    roof_material: tags['roof:material'] ?? properties.roof_material ?? null,
    facade_color: properties.facade_color ?? null, facade_material: properties.facade_material ?? null,
    roof_color: properties.roof_color ?? null, roof_height_m: numericValue(properties.roof_height),
    address: tags.address ?? ([tags['addr:housenumber'], tags['addr:street'], tags['addr:suburb'], tags['addr:city']].filter(Boolean).join(', ') || null),
    source: osmMatch ? 'OpenStreetMap + Overture' : 'Overture', source_date: sourceDate,
    sources: [...(osmMatch?.properties.sources ?? []), ...sourceRows], confidence_score: confidence,
    geometry_status: GEOMETRY_STATUS_AUTO,
    height_status: height !== null ? 'VERIFIED' : levels !== null ? 'ESTIMATED' : 'UNKNOWN',
    appearance_status: properties.facade_color || properties.roof_shape ? 'ESTIMATED' : 'UNKNOWN',
    source_tags: { ...tags },
  }
  if (osmMatch) {
    Object.assign(osmMatch.properties, normalized)
    matchedOvertureIds.add(properties.id)
    mergedOvertureCount++
    continue
  }
  buildingFeatures.push(feature(`overture/${properties.id}`, normalized, projectedGeometry))
  unmatchedOvertureCount++
}

const hotelKinds = new Set(['hotel', 'resort'])
const accommodationKinds = new Set(['hotel', 'guest_house', 'hostel', 'apartment', 'motel', 'chalet', 'camp_site', 'resort'])
let linkedNamedPois = 0
const namedBusinessFeatures = landmarkFeatures.filter((item) => item.geometry.type === 'Point' && item.properties.name && (item.properties.tourism || item.properties.amenity))
for (const poi of namedBusinessFeatures) {
  const targetKinds = [poi.properties.tourism, poi.properties.amenity].filter(Boolean)
  const isBuildingBusiness = targetKinds.some((kind) => accommodationKinds.has(kind) || ['restaurant', 'cafe', 'fast_food', 'bar', 'pub', 'shop'].includes(kind))
  if (!isBuildingBusiness) continue
  const point = poi.geometry.coordinates
  let best = null
  for (const candidate of buildingFeatures) {
    const center = geometryCenter(candidate.geometry), distance = Math.hypot(center[0] - point[0], center[1] - point[1])
    if (distance <= 24 && (!best || distance < best.distance)) best = { candidate, distance }
  }
  if (!best) continue
  const properties = best.candidate.properties
  properties.linked_pois ??= []
  properties.linked_pois.push({ id: poi.id, name: poi.properties.name, tourism: poi.properties.tourism ?? null, amenity: poi.properties.amenity ?? null, distance_m: Number(best.distance.toFixed(1)), source: 'OpenStreetMap' })
  if (!properties.name || best.distance <= 8) properties.name = poi.properties.name
  properties.tourism ??= poi.properties.tourism ?? null
  properties.amenity ??= poi.properties.amenity ?? null
  properties.sources.push({ dataset: 'OpenStreetMap', license: 'ODbL-1.0', record_id: poi.id, update_time: sourceMetadata.retrievedAt, provider: 'openstreetmap', role: 'named business POI linked to nearest footprint' })
  if (best.distance <= 12) linkedNamedPois++
}

function collection(features, name) {
  return { type: 'FeatureCollection', name, crs: { type: 'name', properties: { name: 'EPSG:32648' } }, features }
}
const writeLayer = (name, features) => writeFile(new URL(`${name}.geojson`, processedRoot), JSON.stringify(collection(features, name)))
await Promise.all([
  writeLayer('island_boundary', [islandBoundary]),
  writeLayer('coastline', boundaryProjected.map((ring, index) => feature(`relation/${boundaryFeature.properties.osm_id}/ring/${index}`, { source: 'OSM island relation boundary' }, { type: 'LineString', coordinates: ring }))),
  writeLayer('roads', roadFeatures), writeLayer('buildings', buildingFeatures), writeLayer('landuse', landFeatures),
  writeLayer('natural_features', naturalFeatures), writeLayer('landmarks', landmarkFeatures),
])

const hotels = [...buildingFeatures, ...landmarkFeatures].filter((item) => hotelKinds.has(item.properties.tourism) || item.properties.building === 'hotel')
const accommodations = [...buildingFeatures, ...landmarkFeatures].filter((item) => accommodationKinds.has(item.properties.tourism) || item.properties.building === 'guest_house')
const restaurants = [
  ...buildingFeatures.filter((item) => item.properties.amenity === 'restaurant'),
  ...landmarkFeatures.filter((item) => item.properties.amenity === 'restaurant'),
]
const buildingSourceIndex = buildingFeatures.map((item) => ({
  building_id: item.id, source: item.properties.source, source_date: item.properties.source_date,
  confidence_score: item.properties.confidence_score, geometry_status: item.properties.geometry_status,
  sources: item.properties.sources,
}))
const buildingAttributeIndex = buildingFeatures.map((item) => {
  const p = item.properties
  return {
    building_id: item.id, name: p.name ?? null, building_type: p.building ?? null, tourism_type: p.tourism ?? null,
    amenity: p.amenity ?? null, latitude: p.latitude, longitude: p.longitude, area_m2: p.footprint_area_m2,
    height_m: p.height_m ?? null, building_levels: p.building_levels ?? null, roof_type: p.roof_type ?? null,
    roof_material: p.roof_material ?? null, facade_color: p.facade_color ?? null, facade_material: p.facade_material ?? null,
    address: p.address ?? null, source: p.source, source_date: p.source_date,
    confidence_score: p.confidence_score ?? null, geometry_status: p.geometry_status,
    height_status: p.height_status, appearance_status: p.appearance_status,
  }
})
const namedBuildingProfiles = buildingFeatures.filter((item) => item.properties.name || accommodationKinds.has(item.properties.tourism)).map((item) => {
  const p = item.properties
  const references = p.name === "Hôtel Perle d'Orient"
    ? [{ title: 'Accor Universal Registration Document 2024', url: 'https://assets.group.accor.com/yrj0orc8tx24/60b0FHwTQyquNUIrlNsFKE/5ec6c92c7c237a5ef4e6a0d3b5432197/ACCOR_URD2024_UK_20250328_MEL.pdf', usage: 'Visual reference only; image rights are not copied into game assets.' }]
    : []
  return {
    building_id: item.id, name: p.name ?? null, building_type: p.building ?? null, tourism_type: p.tourism ?? null,
    latitude: p.latitude, longitude: p.longitude, footprint_area_m2: p.footprint_area_m2,
    footprint_status: p.geometry_status, levels: p.building_levels ?? null, height_m: p.height_m ?? null,
    roof_type: p.roof_type ?? null, facade_color: p.facade_color ?? null,
    architecture_status: references.length ? 'ESTIMATED' : 'UNKNOWN', reference_sources: references,
    reference_assets: [], source_records: p.sources ?? [],
  }
})
await Promise.all([
  writeLayer('hotels', hotels), writeLayer('accommodations', accommodations), writeLayer('restaurants', restaurants),
  writeFile(new URL('building_attributes.json', processedRoot), JSON.stringify({ crs: 'EPSG:32648', buildings: buildingAttributeIndex })),
  writeFile(new URL('building_sources.json', processedRoot), JSON.stringify({ sources: buildingSourceIndex, licenses: { OpenStreetMap: 'ODbL-1.0', 'Overture Buildings': 'ODbL; each source-specific license is retained per record.' } })),
  writeFile(new URL('building_profiles.json', processedRoot), JSON.stringify({ crs: 'EPSG:32648', profiles: namedBuildingProfiles })),
])

const worldBounds = { west: 106.89, east: 107.21, south: 20.67, north: 20.91, width: 210, depth: 166 }
const toGamePoint = ([east, north]) => {
  const [longitude, latitude] = inverseUtm([east, north])
  return [((longitude - worldBounds.west) / (worldBounds.east - worldBounds.west) - 0.5) * worldBounds.width, ((latitude - worldBounds.south) / (worldBounds.north - worldBounds.south) - 0.5) * worldBounds.depth]
}
const toGameGeometry = (geometry) => {
  if (geometry.type === 'Polygon') return { type: 'Polygon', coordinates: geometry.coordinates.map((ring) => ring.map(toGamePoint)) }
  if (geometry.type === 'MultiPolygon') return { type: 'MultiPolygon', coordinates: geometry.coordinates.map((rings) => rings.map((ring) => ring.map(toGamePoint))) }
  return null
}
const gameBuildings = buildingFeatures.map((item) => {
  const p = item.properties, geometry = toGameGeometry(item.geometry)
  const exterior = geometry.type === 'Polygon' ? geometry.coordinates[0] : geometry.coordinates[0][0]
  const center = exterior.slice(0, -1).reduce((sum, point) => [sum[0] + point[0] / (exterior.length - 1), sum[1] + point[1] / (exterior.length - 1)], [0, 0])
  return {
    id: item.id, name: p.name ?? null, category: accommodationKinds.has(p.tourism) || p.building === 'hotel' ? 'accommodation' : p.amenity === 'restaurant' ? 'restaurant' : p.building_class || p.building || 'building',
    buildingType: p.building ?? 'unknown', tourism: p.tourism ?? null, amenity: p.amenity ?? null,
    levels: p.building_levels ?? null, heightMeters: p.height_m ?? null, roofType: p.roof_type ?? null,
    roofMaterial: p.roof_material ?? null, facadeColor: p.facade_color ?? null,
    sourceDatasets: [...new Set((p.sources ?? []).map((source) => source.dataset).filter(Boolean))],
    confidence: p.confidence_score ?? null, geometryStatus: p.geometry_status, heightStatus: p.height_status,
    center, geometry,
  }
})
await writeFile(new URL('../public/data/cat-ba-building-footprints.json', import.meta.url), JSON.stringify({ crs: 'local world coordinates derived from EPSG:32648', scale: { bounds: worldBounds }, buildings: gameBuildings }))
console.log(`Wrote vector layers: ${roadFeatures.length} roads, ${buildingFeatures.length} buildings.`)

const rawDemTiff = await fromFile(fileURLToPath(new URL('dem/copernicus-glo30-aoi-native.tif', rawRoot)))
const rawImage = await rawDemTiff.getImage()
const [rawWest, rawNorth] = rawImage.getOrigin(), [rawResX, rawResY] = rawImage.getResolution()
const rawRaster = await rawImage.readRasters({ samples: [0] })
const rawValues = rawRaster[0]
const rawWidth = rawImage.getWidth(), rawHeight = rawImage.getHeight()
const utmCoordinates = boundaryProjected.flat()
const extent = {
  minX: Math.min(...utmCoordinates.map((point) => point[0])), maxX: Math.max(...utmCoordinates.map((point) => point[0])),
  minY: Math.min(...utmCoordinates.map((point) => point[1])), maxY: Math.max(...utmCoordinates.map((point) => point[1])),
}
const resolution = 30
const originX = Math.floor(extent.minX / resolution) * resolution, originY = Math.ceil(extent.maxY / resolution) * resolution
const width = Math.ceil((extent.maxX - originX) / resolution), height = Math.ceil((originY - extent.minY) / resolution)
const dem = new Float32Array(width * height); dem.fill(-9999)
const sampleRaw = (lon, lat) => {
  const px = (lon - rawWest) / rawResX - 0.5, py = (lat - rawNorth) / rawResY - 0.5
  const x0 = Math.floor(px), y0 = Math.floor(py), x1 = x0 + 1, y1 = y0 + 1, tx = px - x0, ty = py - y0
  if (x0 < 0 || y0 < 0 || x1 >= rawWidth || y1 >= rawHeight) return -9999
  const values = [rawValues[y0 * rawWidth + x0], rawValues[y0 * rawWidth + x1], rawValues[y1 * rawWidth + x0], rawValues[y1 * rawWidth + x1]]
  if (values.some((value) => !Number.isFinite(Number(value)) || Number(value) <= -9990)) return -9999
  return (values[0] * (1 - tx) + values[1] * tx) * (1 - ty) + (values[2] * (1 - tx) + values[3] * tx) * ty
}
let minElevation = Infinity, maxElevation = -Infinity, validDemCells = 0
for (let row = 0; row < height; row++) for (let col = 0; col < width; col++) {
  const x = originX + (col + 0.5) * resolution, y = originY - (row + 0.5) * resolution
  const geo = inverseUtm([x, y])
  if (!pointInPolygon(geo, boundaryIndexes)) continue
  const value = sampleRaw(...geo)
  if (value <= -9990) continue
  dem[row * width + col] = value; minElevation = Math.min(minElevation, value); maxElevation = Math.max(maxElevation, value); validDemCells++
}
if (!validDemCells || maxElevation < minElevation) throw new Error('DEM reprojection produced no valid land cells inside the island polygon.')
console.log(`DEM clipped/reprojected: ${width} × ${height}, ${validDemCells} land cells.`)
const geotiff = writeArrayBuffer(dem, {
  width, height, BitsPerSample: [32], SampleFormat: [3], Compression: 1, PhotometricInterpretation: 1,
  SamplesPerPixel: 1, PlanarConfiguration: 1, ModelPixelScale: [resolution, resolution, 0],
  ModelTiepoint: [0, 0, 0, originX, originY, 0],
  GTModelTypeGeoKey: 1, GTRasterTypeGeoKey: 1, ProjectedCSTypeGeoKey: 32648,
  GDAL_NODATA: '-9999',
})
await writeFile(new URL('terrain_dem.tif', processedRoot), Buffer.from(geotiff))
await writeFile(new URL('metadata.json', processedRoot), JSON.stringify({
  createdAt: new Date().toISOString(), aoi, targetCrs: 'EPSG:32648', transformation: 'WGS84 longitude/latitude to WGS84 / UTM zone 48N; 30 m DEM sampled bilinearly from the native GLO-30 source grid.',
  boundary: { source: 'OSM place=island relation 15981536 (Đảo Cát Bà)', vertices: boundaryRings[0].length, areaSquareKilometers: Number((polygonArea(boundaryProjected[0]) / 1e6).toFixed(2)), selection: 'One named main-island relation; not the search bbox and not the Cat Ba archipelago.' },
  dem: { source: 'Copernicus DEM GLO-30 public COG', sourceNominalResolutionMeters: 30, targetResolutionMeters: resolution, width, height, validCells: validDemCells, minMeters: Number(minElevation.toFixed(2)), maxMeters: Number(maxElevation.toFixed(2)), nodata: -9999, type: 'DSM' },
  buildings: {
    sources: ['OpenStreetMap', 'Overture Maps Buildings theme'], release: overtureRaw.release,
    rawOvertureFootprintsInsideMainIsland: overtureRaw.features.length,
    matchedByOpenStreetMapWayId: mergedOvertureCount, additionalOvertureFootprints: unmatchedOvertureCount,
    rejectedInvalidOrOutOfRange: badOvertureCount, uniqueOutputFootprints: buildingFeatures.length,
    hotelsAndResorts: hotels.length, accommodations: accommodations.length, restaurants: restaurants.length,
    sourceDatasets: overtureRaw.features.reduce((counts, item) => { for (const source of item.properties.sources ?? []) counts[source.dataset] = (counts[source.dataset] ?? 0) + 1; return counts }, {}),
  },
  counts: { osmNodes: nodes.size, osmWays: ways.size, clippedRoadFeatures: roadFeatures.length, buildings: buildingFeatures.length, osmBuildingFootprints: osmBuildingsById.size, landusePolygons: landFeatures.length, naturalFeatures: naturalFeatures.length, namedLandmarks: landmarkFeatures.length },
  limitations: [
    'Overture footprints derived from Google Open Buildings or Microsoft ML Buildings are detections from imagery; their footprint confidence does not validate current occupancy or building use.',
    'Height, floor count, facade color, and roof type are missing for most buildings. Missing values remain null and 3D render fallback heights are marked UNKNOWN.',
    'OpenStreetMap bbox extracts provide nodes and ways. Relation-based land-use multipolygons other than the authoritative island boundary are not included in the current landuse layer.',
  ],
}, null, 2))
await rawDemTiff.close()

function contourSegments(level) {
  const segments = []
  const interp = (a, b, va, vb) => {
    const t = (level - va) / (vb - va)
    return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
  }
  for (let row = 0; row < height - 1; row++) for (let col = 0; col < width - 1; col++) {
    const ids = [row * width + col, row * width + col + 1, (row + 1) * width + col + 1, (row + 1) * width + col]
    const values = ids.map((id) => dem[id])
    if (values.some((value) => value < -9990)) continue
    const points = [[originX + (col + 0.5) * resolution, originY - (row + 0.5) * resolution], [originX + (col + 1.5) * resolution, originY - (row + 0.5) * resolution], [originX + (col + 1.5) * resolution, originY - (row + 1.5) * resolution], [originX + (col + 0.5) * resolution, originY - (row + 1.5) * resolution]]
    const crossings = []
    for (let edge = 0; edge < 4; edge++) {
      const next = (edge + 1) % 4
      if ((values[edge] < level) !== (values[next] < level)) crossings.push(interp(points[edge], points[next], values[edge], values[next]))
    }
    if (crossings.length === 2) segments.push(crossings)
    else if (crossings.length === 4) { segments.push([crossings[0], crossings[1]]); segments.push([crossings[2], crossings[3]]) }
  }
  return segments
}

const mapWidth = 2400, mapHeight = 1900
const margin = { left: 130, top: 120, right: 510, bottom: 160 }
const plotW = mapWidth - margin.left - margin.right, plotH = mapHeight - margin.top - margin.bottom
const padding = Math.max(extent.maxX - extent.minX, extent.maxY - extent.minY) * 0.045
const mapBounds = { minX: extent.minX - padding, maxX: extent.maxX + padding, minY: extent.minY - padding, maxY: extent.maxY + padding }
const mapScale = Math.min(plotW / (mapBounds.maxX - mapBounds.minX), plotH / (mapBounds.maxY - mapBounds.minY))
const mapOffsetX = margin.left + (plotW - (mapBounds.maxX - mapBounds.minX) * mapScale) / 2
const mapOffsetY = margin.top + (plotH - (mapBounds.maxY - mapBounds.minY) * mapScale) / 2
const projectSvg = ([x, y]) => [mapOffsetX + (x - mapBounds.minX) * mapScale, mapOffsetY + (mapBounds.maxY - y) * mapScale]
const pathData = (coordinates, close = false) => coordinates.map((coordinate, index) => { const [x, y] = projectSvg(coordinate); return `${index ? 'L' : 'M'}${x.toFixed(1)},${y.toFixed(1)}` }).join(' ') + (close ? ' Z' : '')
// Keep the island interior transparent so the DEM hillshade remains visible.
const boundarySvg = boundaryProjected.map((ring) => `<path d="${pathData(ring, true)}" fill="none" stroke="#244f59" stroke-width="4"/>`).join('')
const maxContour = Math.floor(maxElevation / 50) * 50
console.log(`Rendering map previews with contours up to ${maxContour} m.`)
const roadsMarkup = roadFeatures.map((item) => {
  const color = item.properties.highway === 'primary' ? '#d25b47' : ['secondary', 'tertiary', 'trunk'].includes(item.properties.highway) ? '#d99b4d' : '#f7f5e9'
  const weight = item.properties.highway === 'primary' ? 4.2 : ['secondary', 'tertiary'].includes(item.properties.highway) ? 3 : 1.8
  const lines = item.geometry.type === 'LineString' ? [item.geometry.coordinates] : item.geometry.coordinates
  return lines.map((line) => `<path d="${pathData(line)}" fill="none" stroke="#586364" stroke-width="${weight + 1.8}" stroke-linecap="round" stroke-linejoin="round"/><path d="${pathData(line)}" fill="none" stroke="${color}" stroke-width="${weight}" stroke-linecap="round" stroke-linejoin="round"/>`).join('')
}).join('')
const buildingSvg = buildingFeatures.map((item) => `<path d="${pathData(item.geometry.coordinates[0], true)}" fill="#cf9a7f" fill-opacity=".84" stroke="#73574c" stroke-width=".7"/>`).join('')
const landuseSvg = landFeatures.map((item) => `<path d="${pathData(item.geometry.coordinates[0], true)}" fill="${item.properties.landuse === 'forest' ? '#88ab78' : '#c7d8ae'}" fill-opacity=".34" stroke="none"/>`).join('')
const naturalSvg = naturalFeatures.filter((item) => item.properties.natural === 'beach' || item.properties.natural === 'cliff').map((item) => {
  const isBeach = item.properties.natural === 'beach'
  const paths = item.geometry.type === 'Polygon' ? item.geometry.coordinates.map((ring) => pathData(ring, true)) : item.geometry.type === 'LineString' ? [pathData(item.geometry.coordinates)] : []
  return paths.map((path) => `<path d="${path}" fill="${isBeach ? '#e7c77f' : 'none'}" fill-opacity=".9" stroke="${isBeach ? '#b69a5e' : '#82766c'}" stroke-width="${isBeach ? 1.2 : 1.4}"/>`).join('')
}).join('')
const labelCandidates = landmarkFeatures.filter((item) => item.properties.name && (item.properties.place || item.properties.tourism || item.properties.historic || item.properties.amenity === 'ferry_terminal' || ['peak', 'beach', 'bay'].includes(item.properties.natural) || ['pier', 'harbour', 'marina'].includes(item.properties.man_made)))
  .map((item) => {
    const geometry = item.geometry
    const point = geometry.type === 'Point' ? geometry.coordinates : geometry.coordinates[0].reduce((sum, coord) => [sum[0] + coord[0] / geometry.coordinates[0].length, sum[1] + coord[1] / geometry.coordinates[0].length], [0, 0])
    const [x, y] = projectSvg(point)
    const priority = item.properties.place ? 0 : item.properties.natural === 'bay' ? 1 : item.properties.amenity === 'ferry_terminal' ? 2 : item.properties.natural === 'beach' ? 3 : item.properties.historic ? 4 : item.properties.natural === 'peak' ? 5 : item.properties.tourism === 'attraction' ? 6 : 7
    return { item, x, y, priority, text: String(item.properties.name) }
  }).sort((a, b) => a.priority - b.priority || a.text.localeCompare(b.text))
const labelBoxes = []
const labels = labelCandidates.filter((candidate) => {
  const width = Math.min(235, candidate.text.length * 8.5), box = [candidate.x + 8, candidate.y - 24, candidate.x + 8 + width, candidate.y + 6]
  if (labelBoxes.some((used) => box[0] < used[2] + 8 && box[2] + 8 > used[0] && box[1] < used[3] + 5 && box[3] + 5 > used[1])) return false
  labelBoxes.push(box); return true
}).slice(0, 35).map(({ item, x, y, text }) => `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="5" fill="#973e35" stroke="#fff" stroke-width="2"/><text x="${(x + 9).toFixed(1)}" y="${(y - 8).toFixed(1)}" class="label">${text.replaceAll('&', '&amp;').replaceAll('<', '&lt;')}</text>`).join('')
const northX = mapWidth - 280, northY = 170
const scaleLength = 2000 * mapScale
const scaleX = mapWidth - 440, scaleY = mapHeight - 78
const header = `<rect width="${mapWidth}" height="${mapHeight}" fill="#f6f5ea"/><rect x="0" y="0" width="${mapWidth}" height="${mapHeight}" fill="#c7e4e7"/><text x="80" y="66" class="title">ĐẢO CÁT BÀ · BẢN ĐỒ GIS</text><text x="82" y="101" class="subtitle">OSM island relation · Copernicus DEM GLO-30 · EPSG:32648</text>`
const legend = `<g transform="translate(${mapWidth - 430} 380)"><text class="legend-title" y="0">CHÚ GIẢI</text><path d="M0 34h48" stroke="#d25b47" stroke-width="5"/><text x="65" y="40" class="legend">Đường chính</text><path d="M0 74h48" stroke="#f7f5e9" stroke-width="5"/><text x="65" y="80" class="legend">Đường nhánh</text><rect x="0" y="99" width="18" height="18" fill="#cf9a7f"/><text x="65" y="115" class="legend">Công trình</text><rect x="0" y="137" width="18" height="18" fill="#88ab78"/><text x="65" y="153" class="legend">Rừng / landuse</text><rect x="0" y="175" width="18" height="18" fill="#e7c77f"/><text x="65" y="191" class="legend">Bãi biển</text><path d="M0 220h48" stroke="#597a62" stroke-width="2"/><text x="65" y="226" class="legend">Đường đồng mức · 50 m</text><text x="0" y="266" class="legend-small">DEM cao độ bề mặt · ô lưới 30 m</text><text x="0" y="296" class="legend-small">Ranh đảo: OSM relation 15981536</text></g>`
const footer = `<g transform="translate(80 ${mapHeight - 52})"><text class="footer">UTM 48N · EPSG:32648</text><text x="270" class="footer">Nguồn: © OpenStreetMap contributors (ODbL), Copernicus DEM GLO-30</text></g>`
const north = `<g transform="translate(${northX} ${northY})"><text x="0" y="-24" text-anchor="middle" class="north">N</text><path d="M0 0 L-18 54 L0 43 L18 54 Z" fill="#244f59"/><path d="M0 0 L0 43 L18 54 Z" fill="#f6f5ea" stroke="#244f59" stroke-width="2"/></g>`
const scalebar = `<g transform="translate(${scaleX} ${scaleY})"><path d="M0 0h${scaleLength.toFixed(1)}" stroke="#283f41" stroke-width="6"/><path d="M0 -8v16 M${scaleLength.toFixed(1)} -8v16" stroke="#283f41" stroke-width="3"/><text x="0" y="-16" class="scale">0</text><text x="${scaleLength.toFixed(1)}" y="-16" text-anchor="end" class="scale">2 km</text></g>`
const svgFor = (layers) => `<svg xmlns="http://www.w3.org/2000/svg" width="${mapWidth}" height="${mapHeight}" viewBox="0 0 ${mapWidth} ${mapHeight}"><style>text{font-family:Arial,sans-serif;fill:#233d3d}.title{font-size:34px;font-weight:700;letter-spacing:1px}.subtitle,.footer{font-size:18px}.label{font-size:15px;font-weight:600;paint-order:stroke;stroke:#f6f5ea;stroke-width:4px;stroke-linejoin:round}.legend-title{font-size:21px;font-weight:700}.legend{font-size:17px}.legend-small{font-size:14px}.north{font-size:23px;font-weight:700}.scale{font-size:14px}</style>${header}${layers}${north}${legend}${scalebar}${footer}</svg>`

const elevationPixels = new Uint8Array(width * height * 4)
for (let row = 0; row < height; row++) for (let col = 0; col < width; col++) {
  const value = dem[row * width + col], p = (row * width + col) * 4
  if (value <= -9990) { elevationPixels[p + 3] = 0; continue }
  const t = Math.max(0, Math.min(1, value / 320)), bands = t < 0.08 ? [211, 205, 155] : t < 0.3 ? [160, 188, 128] : t < 0.62 ? [112, 151, 94] : [137, 143, 120]
  const left = dem[row * width + Math.max(0, col - 1)], right = dem[row * width + Math.min(width - 1, col + 1)]
  const up = dem[Math.max(0, row - 1) * width + col], down = dem[Math.min(height - 1, row + 1) * width + col]
  const dx = left > -9990 && right > -9990 ? (right - left) / 60 : 0
  const dy = up > -9990 && down > -9990 ? (up - down) / 60 : 0
  const shade = Math.max(0.72, Math.min(1.15, 0.98 + (dx * -0.22 + dy * 0.28)))
  elevationPixels[p] = Math.round(bands[0] * shade); elevationPixels[p + 1] = Math.round(bands[1] * shade); elevationPixels[p + 2] = Math.round(bands[2] * shade); elevationPixels[p + 3] = 255
}
const elevationPng = await sharp(Buffer.from(elevationPixels.buffer), { raw: { width, height, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
await writeFile(new URL('catba_elevation_surface.png', previewRoot), elevationPng)
const topLeft = projectSvg([originX, originY]), imageWidth = width * resolution * mapScale, imageHeight = height * resolution * mapScale
const elevationUnderlay = `<image x="${topLeft[0]}" y="${topLeft[1]}" width="${imageWidth}" height="${imageHeight}" href="data:image/png;base64,${elevationPng.toString('base64')}" preserveAspectRatio="none"/>`
const generalLayers = `${elevationUnderlay}${boundarySvg}${landuseSvg}${naturalSvg}${buildingSvg}${roadsMarkup}${labels}`
const contourPaths = []
for (let level = 50; level <= maxContour; level += 50) {
  const parts = contourSegments(level).map((segment) => `M${projectSvg(segment[0]).map((n) => n.toFixed(1)).join(',')} L${projectSvg(segment[1]).map((n) => n.toFixed(1)).join(',')}`).join(' ')
  if (parts) contourPaths.push(`<path d="${parts}" fill="none" stroke="#49694f" stroke-opacity=".62" stroke-width="1.5"/>`)
}
const contourSvg = `${elevationUnderlay}${boundarySvg}${landuseSvg}${naturalSvg}${contourPaths.join('')}${roadsMarkup}${labels}`
const roadsOnlySvg = `${boundarySvg}${buildingSvg}${roadsMarkup}${labels}`
for (const [name, svg] of [
  ['catba_2d_map', svgFor(generalLayers)], ['catba_elevation_map', svgFor(contourSvg)], ['catba_roads_map', svgFor(roadsOnlySvg)],
]) {
  await writeFile(new URL(`${name}.svg`, previewRoot), svg)
  await sharp(Buffer.from(svg)).png({ compressionLevel: 9 }).toFile(fileURLToPath(new URL(`${name}.png`, previewRoot)))
}

const townAnchor = landmarkFeatures.find((item) => item.properties.name === 'Quảng trường Cát Bà') ?? landmarkFeatures.find((item) => item.properties.name === 'Phố Cát Bà')
if (townAnchor) {
  const anchorPoint = townAnchor.geometry.type === 'Point' ? townAnchor.geometry.coordinates : geometryCenter(townAnchor.geometry)
  const townWidth = 3000, townHeight = 2000, townMargins = { left: 90, top: 120, right: 510, bottom: 100 }
  const townBounds = { minX: anchorPoint[0] - 1700, maxX: anchorPoint[0] + 1700, minY: anchorPoint[1] - 1200, maxY: anchorPoint[1] + 1200 }
  const townPlotW = townWidth - townMargins.left - townMargins.right, townPlotH = townHeight - townMargins.top - townMargins.bottom
  const townScale = Math.min(townPlotW / (townBounds.maxX - townBounds.minX), townPlotH / (townBounds.maxY - townBounds.minY))
  const townOffsetX = townMargins.left + (townPlotW - (townBounds.maxX - townBounds.minX) * townScale) / 2
  const townOffsetY = townMargins.top + (townPlotH - (townBounds.maxY - townBounds.minY) * townScale) / 2
  const townProject = ([x, y]) => [townOffsetX + (x - townBounds.minX) * townScale, townOffsetY + (townBounds.maxY - y) * townScale]
  const townPath = (line, close = false) => line.map((coordinate, index) => { const [x, y] = townProject(coordinate); return `${index ? 'L' : 'M'}${x.toFixed(1)},${y.toFixed(1)}` }).join(' ') + (close ? ' Z' : '')
  const inTownExtent = (point) => point[0] >= townBounds.minX && point[0] <= townBounds.maxX && point[1] >= townBounds.minY && point[1] <= townBounds.maxY
  const townBoundary = boundaryProjected.map((ring) => `<path d="${townPath(ring, true)}" fill="#e5ebd8" fill-rule="evenodd" stroke="#244f59" stroke-width="4"/>`).join('')
  const townBuildings = buildingFeatures.filter((item) => inTownExtent(geometryCenter(item.geometry))).map((item) => {
    const geometry = item.geometry
    const polygons = geometry.type === 'Polygon' ? [geometry.coordinates] : geometry.type === 'MultiPolygon' ? geometry.coordinates : []
    const sourceNames = (item.properties.sources ?? []).map((source) => source.dataset)
    const color = item.properties.tourism === 'hotel' || item.properties.tourism === 'resort' || item.properties.building === 'hotel'
      ? '#dd8b77' : sourceNames.includes('OpenStreetMap') ? '#b8c998' : sourceNames.includes('Google Open Buildings') ? '#c8b6df' : '#e6c99d'
    return polygons.map((polygon) => `<path d="${polygon.map((ring) => townPath(ring, true)).join(' ')}" fill="${color}" fill-opacity=".95" fill-rule="evenodd" stroke="#766d5d" stroke-width=".75"/>`).join('')
  }).join('')
  const townRoads = roadFeatures.filter((item) => {
    const lines = item.geometry.type === 'LineString' ? [item.geometry.coordinates] : item.geometry.coordinates
    return lines.some((line) => line.some(inTownExtent))
  }).map((item) => {
    const lines = item.geometry.type === 'LineString' ? [item.geometry.coordinates] : item.geometry.coordinates
    return lines.map((line) => `<path d="${townPath(line)}" fill="none" stroke="#566263" stroke-width="${item.properties.highway === 'primary' ? 5 : 2.8}" stroke-linecap="round"/><path d="${townPath(line)}" fill="none" stroke="${item.properties.highway === 'primary' ? '#d25b47' : '#fffdf1'}" stroke-width="${item.properties.highway === 'primary' ? 3.5 : 1.8}" stroke-linecap="round"/>`).join('')
  }).join('')
  const townLabelBoxes = []
  const townLabels = landmarkFeatures.filter((item) => item.properties.name && (item.properties.tourism || item.properties.amenity || item.properties.natural === 'beach' || item.properties.amenity === 'ferry_terminal'))
    .map((item) => {
      const point = item.geometry.type === 'Point' ? item.geometry.coordinates : geometryCenter(item.geometry)
      const [x, y] = townProject(point), priority = item.properties.amenity === 'ferry_terminal' ? 0 : item.properties.natural === 'beach' ? 1 : item.properties.tourism === 'hotel' ? 2 : item.properties.amenity === 'restaurant' ? 3 : 4
      return { item, x, y, priority, text: String(item.properties.name) }
    }).filter((item) => inTownExtent([anchorPoint[0] + (item.x - townProject(anchorPoint)[0]) / townScale, anchorPoint[1] - (item.y - townProject(anchorPoint)[1]) / townScale]))
    .sort((a, b) => a.priority - b.priority || a.text.localeCompare(b.text))
  const townLabelsSvg = townLabels.filter(({ x, y, text }) => {
    const box = [x + 7, y - 21, x + Math.min(245, text.length * 8) + 7, y + 6]
    if (townLabelBoxes.some((used) => box[0] < used[2] + 8 && box[2] + 8 > used[0] && box[1] < used[3] + 5 && box[3] + 5 > used[1])) return false
    townLabelBoxes.push(box); return true
  }).slice(0, 32).map(({ x, y, text, item }) => `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="4.5" fill="#973e35" stroke="#fff" stroke-width="1.7"/><text x="${(x + 8).toFixed(1)}" y="${(y - 6).toFixed(1)}" class="label">${text.replaceAll('&', '&amp;').replaceAll('<', '&lt;')}</text>`).join('')
  const townHeader = `<rect width="${townWidth}" height="${townHeight}" fill="#c7e4e7"/><text x="70" y="62" class="title">THỊ TRẤN CÁT BÀ · FOOTPRINT CÔNG TRÌNH</text><text x="72" y="96" class="subtitle">Dữ liệu OSM + Overture · EPSG:32648 · ${buildingFeatures.filter((item) => inTownExtent(geometryCenter(item.geometry))).length.toLocaleString('vi-VN')} footprint trong khung chi tiết</text>`
  const townLegend = `<g transform="translate(${townWidth - 420} 300)"><text class="legend-title">NGUỒN FOOTPRINT</text><rect x="0" y="28" width="18" height="18" fill="#b8c998"/><text x="34" y="43" class="legend">OpenStreetMap</text><rect x="0" y="62" width="18" height="18" fill="#c8b6df"/><text x="34" y="77" class="legend">Google Open Buildings</text><rect x="0" y="96" width="18" height="18" fill="#e6c99d"/><text x="34" y="111" class="legend">Microsoft ML Buildings</text><rect x="0" y="130" width="18" height="18" fill="#dd8b77"/><text x="34" y="145" class="legend">Khách sạn / resort OSM</text><text x="0" y="190" class="legend-small">Tầng / chiều cao thiếu dữ liệu giữ UNKNOWN</text><text x="0" y="222" class="legend-small">Màu phân nguồn để kiểm tra độ phủ</text></g>`
  const townScaleLength = 500 * townScale, townSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="${townWidth}" height="${townHeight}" viewBox="0 0 ${townWidth} ${townHeight}"><style>text{font-family:Arial,sans-serif;fill:#233d3d}.title{font-size:32px;font-weight:700}.subtitle,.footer{font-size:17px}.label{font-size:14px;font-weight:600;paint-order:stroke;stroke:#f6f5ea;stroke-width:4px;stroke-linejoin:round}.legend-title{font-size:20px;font-weight:700}.legend{font-size:16px}.legend-small{font-size:13px}.scale{font-size:14px}</style>${townHeader}${townBoundary}${townBuildings}${townRoads}${townLabelsSvg}${townLegend}<g transform="translate(80 ${townHeight - 55})"><text class="footer">N: ↑</text><text x="120" class="footer">© OpenStreetMap contributors · Overture Maps</text></g><g transform="translate(${townWidth - 440} ${townHeight - 74})"><path d="M0 0h${townScaleLength.toFixed(1)}" stroke="#283f41" stroke-width="6"/><path d="M0 -8v16 M${townScaleLength.toFixed(1)} -8v16" stroke="#283f41" stroke-width="3"/><text x="0" y="-16" class="scale">0</text><text x="${townScaleLength.toFixed(1)}" y="-16" text-anchor="end" class="scale">500 m</text></g></svg>`
  await writeFile(new URL('catba_town_buildings_map.svg', previewRoot), townSvg)
  await sharp(Buffer.from(townSvg)).png({ compressionLevel: 9 }).toFile(fileURLToPath(new URL('catba_town_buildings_map.png', previewRoot)))
}

console.log(JSON.stringify({
  boundaryRelation: boundaryFeature.properties.osm_id, boundaryVertices: boundaryRings[0].length,
  boundaryAreaKm2: Number((polygonArea(boundaryProjected[0]) / 1e6).toFixed(2)), targetCrs: 'EPSG:32648',
  dem: { width, height, resolutionMeters: resolution, validCells: validDemCells, minMeters: Number(minElevation.toFixed(2)), maxMeters: Number(maxElevation.toFixed(2)) },
  layers: { osmNodes: nodes.size, osmWays: ways.size, roads: roadFeatures.length, buildings: buildingFeatures.length, landuse: landFeatures.length, natural: naturalFeatures.length, landmarks: landmarkFeatures.length },
  buildingCoverage: { overtureFootprints: overtureRaw.features.length, osmOvertureMatched: mergedOvertureCount, additionalOverture: unmatchedOvertureCount, rejected: badOvertureCount, hotels: hotels.length, accommodations: accommodations.length, restaurants: restaurants.length },
  preview: ['catba_2d_map.png', 'catba_elevation_map.png', 'catba_roads_map.png', 'catba_town_buildings_map.png'],
}, null, 2))
