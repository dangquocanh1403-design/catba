import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import sharp from 'sharp'

const processed = new URL('../public/geodata/processed/xanh-island/', import.meta.url)
const preview = new URL('../public/geodata/preview/xanh-island/', import.meta.url)
await mkdir(preview, { recursive: true })
const readJson = async (url) => JSON.parse(await readFile(url, 'utf8'))
const layerNames = ['boundary', 'coastline', 'roads', 'buildings', 'parks', 'beaches', 'plan-blocks', 'landmarks']
const [layers, metadata, controls] = await Promise.all([
  Promise.all(layerNames.map(async (name) => [name, await readJson(new URL(`${name}.geojson`, processed))])),
  readJson(new URL('metadata.json', processed)),
  readJson(new URL('masterplan-control-points.json', processed)),
])
const sourceLayers = Object.fromEntries(layers)

const ORIGIN = [713384.9329515337, 2300262.0051513184]
const WORLD_UNITS_PER_METER = 0.00625
const EXPECTED_PROJECT_AREA_M2 = 457765
const allFeatures = layerNames.flatMap((name) => sourceLayers[name].features.map((feature) => ({ layer: name, feature })))

function geometryPoints(geometry) {
  const points = []
  const visit = (value) => {
    if (!Array.isArray(value)) return
    if (value.length >= 2 && typeof value[0] === 'number' && typeof value[1] === 'number') points.push([value[0], value[1]])
    else value.forEach(visit)
  }
  visit(geometry.coordinates)
  return points
}

function toGame([east, north]) {
  return [(east - ORIGIN[0]) * WORLD_UNITS_PER_METER, (north - ORIGIN[1]) * WORLD_UNITS_PER_METER]
}
function toGIS([x, z]) {
  return [ORIGIN[0] + x / WORLD_UNITS_PER_METER, ORIGIN[1] + z / WORLD_UNITS_PER_METER]
}
function gameRoundTrip(point) { return toGIS(toGame(point)) }
function distance(a, b) { return Math.hypot(a[0] - b[0], a[1] - b[1]) }

const vertices = allFeatures.flatMap(({ feature }) => geometryPoints(feature.geometry))
const maxRoundTripErrorM = Math.max(0, ...vertices.map((point) => distance(point, gameRoundTrip(point))))
const boundary = sourceLayers.boundary.features[0]
const boundaryRing = boundary?.geometry?.coordinates?.[0] ?? []
function ringArea(points) {
  let twice = 0
  for (let index = 0; index < points.length - 1; index++) twice += points[index][0] * points[index + 1][1] - points[index + 1][0] * points[index][1]
  return Math.abs(twice / 2)
}
const estimatedBoundaryAreaM2 = ringArea(boundaryRing)
const areaDifferencePercent = (estimatedBoundaryAreaM2 - EXPECTED_PROJECT_AREA_M2) / EXPECTED_PROJECT_AREA_M2 * 100

const [anchorA, anchorB] = controls.controlPoints
const pixelSpan = distance(anchorA.pixel, anchorB.pixel)
const utmSpan = distance(anchorA.utm48, anchorB.utm48)
const observedPlanScale = utmSpan / pixelSpan
const appliedPlanScale = controls.scaleMetersPerPixel
const planScaleDifferencePercent = (appliedPlanScale - observedPlanScale) / observedPlanScale * 100

function normalizeGeometry(geometry) { return JSON.stringify(geometry.coordinates) }
const geometryDiagnostics = Object.fromEntries(layerNames.map((name) => {
  const features = sourceLayers[name].features
  const ids = features.map((feature) => String(feature.id ?? '')).filter(Boolean)
  const geometryKeys = features.map((feature) => normalizeGeometry(feature.geometry))
  const duplicates = (values) => values.length - new Set(values).size
  const statusCounts = { VERIFIED: 0, ESTIMATED: 0, UNKNOWN: 0 }
  for (const feature of features) {
    const status = String(feature.properties?.geometry_status ?? 'UNKNOWN').toUpperCase()
    statusCounts[status in statusCounts ? status : 'UNKNOWN']++
  }
  return [name, {
    featureCount: features.length,
    duplicateIds: duplicates(ids),
    duplicateGeometries: duplicates(geometryKeys),
    declaredGeometryStatus: statusCounts,
  }]
}))

function lineStrings(geometry) {
  if (geometry.type === 'LineString') return [geometry.coordinates]
  if (geometry.type === 'MultiLineString') return geometry.coordinates
  return []
}
function polygons(geometry) {
  if (geometry.type === 'Polygon') return [geometry.coordinates]
  if (geometry.type === 'MultiPolygon') return geometry.coordinates
  return []
}
function pointInRing(point, ring) {
  let inside = false
  for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    const a = ring[i], b = ring[j]
    if ((a[1] > point[1]) !== (b[1] > point[1]) && point[0] < (b[0] - a[0]) * (point[1] - a[1]) / (b[1] - a[1]) + a[0]) inside = !inside
  }
  return inside
}
function orientation(a, b, c) { return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]) }
function segmentsIntersect(a, b, c, d) {
  const abC = orientation(a, b, c), abD = orientation(a, b, d), cdA = orientation(c, d, a), cdB = orientation(c, d, b)
  return abC * abD <= 0 && cdA * cdB <= 0
}
function lineCrossesPolygon(line, polygon) {
  const outer = polygon[0]
  if (!outer?.length) return false
  for (let i = 0; i < line.length - 1; i++) {
    const a = line[i], b = line[i + 1], midpoint = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]
    if (pointInRing(a, outer) || pointInRing(midpoint, outer)) return true
    for (let j = 0; j < outer.length - 1; j++) if (segmentsIntersect(a, b, outer[j], outer[j + 1])) return true
  }
  return false
}
const roadBuildingPairs = []
for (const road of sourceLayers.roads.features) for (const line of lineStrings(road.geometry)) {
  for (const building of sourceLayers.buildings.features) for (const polygon of polygons(building.geometry)) {
    if (lineCrossesPolygon(line, polygon)) roadBuildingPairs.push({ roadId: String(road.id), buildingId: String(building.id) })
  }
}

const geographicEvidence = {
  projectBoundary: 'ESTIMATED: traced from a non-georeferenced brochure page and fitted to two OSM cove centroids',
  shoreline: 'UNKNOWN for current as-built site: source coastline is volunteered OSM geometry and may predate reclamation',
  internalRoads: 'UNKNOWN: OSM nearby roads are not the approved 1:500 internal-road plan',
  plannedFootprints: 'ESTIMATED: 12 representative development blocks digitized from brochure; not individual approved building footprints',
  parksAndAmenities: 'ESTIMATED: 5 park polygons and 39 points digitized from brochure artwork',
  terrain: 'UNKNOWN for construction-grade site surface: Copernicus GLO-30 is a nominal 30 m DSM, not project survey or bare-earth terrain',
  independentSurveyCheckpoints: 0,
}

const report = {
  createdAt: new Date().toISOString(),
  readiness: 'BLOCKED_PENDING_VERIFIED_GIS',
  policy: 'Do not render the estimated Xanh Island geometry in the playable 3D scene until the 2D source and game-coordinate layers pass independent GIS checks.',
  reference: {
    officialProjectAreaM2: EXPECTED_PROJECT_AREA_M2,
    officialSource: 'Hai Phong EIA document, citing approved 1:500 plan under Decision 511/QD-UBND dated 2022-04-29',
    sourceUrl: 'https://cdn.haiphong.gov.vn/gov-hpg/SiteFolders/sotnmt/5892/tintuc/2024/8/qdpd1.pdf',
    projectAreaInSource: '457,765 m²',
    coordinateNote: 'The official EIA also reports survey points in VN-2000 / central meridian 105°45′ / 3° TM; those points must not be treated as EPSG:32648 without a documented datum operation.',
  },
  sourceInventory: {
    retrievedAt: '2026-11-14T08:32:25.197Z',
    crs: 'EPSG:32648',
    inputs: Object.fromEntries(Object.entries(geometryDiagnostics)),
    currentMapOriginUTM48: ORIGIN,
    worldUnitsPerMeter: WORLD_UNITS_PER_METER,
    features: geometryDiagnostics,
  },
  measurements: {
    estimatedBoundaryAreaM2,
    officialReferenceAreaM2: EXPECTED_PROJECT_AREA_M2,
    boundaryAreaDifferenceM2: estimatedBoundaryAreaM2 - EXPECTED_PROJECT_AREA_M2,
    boundaryAreaDifferencePercent: areaDifferencePercent,
    masterplanObservedScaleMetersPerPixel: observedPlanScale,
    masterplanAppliedScaleMetersPerPixel: appliedPlanScale,
    masterplanScaleDifferencePercent: planScaleDifferencePercent,
    coordinateRoundTripMaxErrorM: maxRoundTripErrorM,
    coordinateRoundTripVertexCount: vertices.length,
    existingRoadBuildingIntersectionPairs: roadBuildingPairs.length,
    existingRoadBuildingIntersectionExamples: roadBuildingPairs.slice(0, 20),
  },
  validation: {
    gisToGameUniformScaleAndInverse: { status: 'PASS', meaning: 'The implemented local-coordinate transform is algebraically invertible; this does not establish that source GIS coordinates match the site.' },
    estimatedBoundaryAgainstOfficialGeometry: { status: 'BLOCKED', reason: 'No approved boundary vertex file or survey-control list is present in the workspace.' },
    shorelineAgainstAsBuiltSurvey: { status: 'BLOCKED', reason: 'No dated, georeferenced as-built shoreline/orthophoto for the project is present.' },
    roadsAgainstApprovedDesign: { status: 'BLOCKED', reason: 'No approved 1:500 road centerline/edge geometry is present.' },
    buildingFootprintsAndHeights: { status: 'BLOCKED', reason: 'No complete, individually identified, georeferenced approved/as-built building footprint dataset is present.' },
    siteTerrainAndFill: { status: 'BLOCKED', reason: 'A 30 m regional DSM cannot verify project grading, reclamation, or construction surfaces.' },
    independentCheckpoints: { status: 'BLOCKED', reason: 'The two current fit anchors are OSM cove centroids reused to place the brochure drawing; they are not independent survey checks.' },
    polygonOverlapAndLineCrossing: { status: roadBuildingPairs.length ? 'REVIEW_REQUIRED' : 'NO_INTERSECTION_FOUND', meaning: 'Computed only for the current OSM/Overture context layers; it is not a design-conformance result.' },
  },
  evidence: geographicEvidence,
  missingInputs: [
    'Approved 1:500 plan boundary as GeoPackage, SHP, DXF, DWG, or a coordinate table with CRS and vertical datum.',
    'Survey control points that tie the approved project boundary to WGS84/EPSG:4326 or a documented VN-2000 to EPSG:32648 operation.',
    'Dated as-built shoreline and reclamation boundary, preferably survey/CAD or orthophoto with acquisition date and stated accuracy.',
    'Approved or as-built road centerlines/edges and complete project building footprints with stable IDs.',
    'Verified building heights/floors and surveyed site elevation/fill surfaces with stated vertical datum and accuracy.',
    'Independent checkpoints not used to georeference the brochure, for positional and scale residual reporting.',
  ],
  disposition: '2D source/game maps and a transform overlay are generated for review. The Xanh Island estimated 3D scene layer is disabled until the missing sources are supplied and independent checks pass.',
}

function featurePoints(feature) { return geometryPoints(feature.geometry) }
const boundaryVertices = geometryPoints(boundary.geometry)
const bounds = boundaryVertices.reduce((b, [east, north]) => ({
  minE: Math.min(b.minE, east), maxE: Math.max(b.maxE, east), minN: Math.min(b.minN, north), maxN: Math.max(b.maxN, north),
}), { minE: Infinity, maxE: -Infinity, minN: Infinity, maxN: -Infinity })
const contextPaddingM = 400
bounds.minE -= contextPaddingM; bounds.maxE += contextPaddingM
bounds.minN -= contextPaddingM; bounds.maxN += contextPaddingM
const imageWidth = 1500, imageHeight = 1000
const plot = { left: 100, top: 135, right: 1390, bottom: 855 }
const mapScale = Math.min((plot.right - plot.left) / (bounds.maxE - bounds.minE), (plot.bottom - plot.top) / (bounds.maxN - bounds.minN))
const mapDrawWidth = (bounds.maxE - bounds.minE) * mapScale
const mapDrawHeight = (bounds.maxN - bounds.minN) * mapScale
const drawOrigin = [plot.left + ((plot.right - plot.left) - mapDrawWidth) / 2, plot.top + ((plot.bottom - plot.top) - mapDrawHeight) / 2]
function screen([east, north], mode) {
  const coordinate = mode === 'game' ? gameRoundTrip([east, north]) : [east, north]
  return [drawOrigin[0] + (coordinate[0] - bounds.minE) * mapScale, drawOrigin[1] + (bounds.maxN - coordinate[1]) * mapScale]
}
const fmt = ([x, y]) => `${x.toFixed(2)},${y.toFixed(2)}`
function ringPath(ring, mode) { return ring.length ? `${ring.map((point, index) => `${index ? 'L' : 'M'}${fmt(screen(point, mode))}`).join('')}Z` : '' }
function linePath(line, mode) { return line.length ? line.map((point, index) => `${index ? 'L' : 'M'}${fmt(screen(point, mode))}`).join('') : '' }
function polygonRings(geometry) {
  if (geometry.type === 'Polygon') return geometry.coordinates
  if (geometry.type === 'MultiPolygon') return geometry.coordinates.flat()
  return []
}
function lineArrays(geometry) {
  if (geometry.type === 'LineString') return [geometry.coordinates]
  if (geometry.type === 'MultiLineString') return geometry.coordinates
  return []
}
function pathMarkup(feature, mode, className) {
  const polygon = polygonRings(feature.geometry)
  if (polygon.length) return `<path class="${className}" d="${polygon.map((ring) => ringPath(ring, mode)).join('')}"/>`
  return lineArrays(feature.geometry).map((line) => `<path class="${className}" d="${linePath(line, mode)}"/>`).join('')
}
function featureMarkup(name, mode) {
  const styles = {
    coastline: 'coast', boundary: 'boundary', roads: 'road', buildings: 'building', parks: 'park',
    beaches: 'beach', 'plan-blocks': 'plan-block', landmarks: 'landmark',
  }
  return sourceLayers[name].features.map((feature) => pathMarkup(feature, mode, styles[name])).join('')
}
function panel(title, subtitle, mode, overlay = false) {
  const source = ['coastline', 'roads', 'buildings', 'boundary'].map((name) => featureMarkup(name, mode)).join('')
  const planned = ['parks', 'beaches', 'plan-blocks', 'landmarks'].map((name) => featureMarkup(name, mode)).join('')
  const gameLines = overlay ? ['coastline', 'roads', 'boundary'].map((name) => sourceLayers[name].features.map((feature) => pathMarkup(feature, 'game', `game-backproject ${name === 'boundary' ? 'game-boundary' : name === 'roads' ? 'game-road' : 'game-coast'}`)).join('')).join('') : ''
  const scaleBarM = 200, scaleBarPx = scaleBarM * mapScale
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${imageWidth}" height="${imageHeight}" viewBox="0 0 ${imageWidth} ${imageHeight}">
<rect width="100%" height="100%" fill="#f4f6f1"/><text x="60" y="54" class="eyebrow">XANH ISLAND · GIS ACCURACY REVIEW</text><text x="60" y="94" class="title">${title}</text><text x="60" y="121" class="subtitle">${subtitle}</text>
<defs><clipPath id="map-clip"><rect x="${plot.left}" y="${plot.top}" width="${plot.right - plot.left}" height="${plot.bottom - plot.top}" rx="8"/></clipPath></defs><rect x="${plot.left}" y="${plot.top}" width="${plot.right - plot.left}" height="${plot.bottom - plot.top}" rx="8" fill="#dcecef" stroke="#abbfc0"/>
<g clip-path="url(#map-clip)">${source}${planned}${gameLines}</g>
<g transform="translate(1415 185)"><text x="0" y="-18" text-anchor="middle" class="north-label">N</text><path d="M0 -8L10 15L0 9L-10 15Z" fill="#264d48"/><circle r="2.5" fill="#e5bc58"/></g>
<g transform="translate(${plot.left + 24} ${plot.bottom - 28})"><path d="M0 0h${scaleBarPx.toFixed(1)}" stroke="#345b53" stroke-width="4"/><path d="M0 -7v14M${scaleBarPx.toFixed(1)} -7v14" stroke="#345b53" stroke-width="2"/><text x="0" y="-11" class="scale-label">0</text><text x="${scaleBarPx.toFixed(1)}" y="-11" text-anchor="end" class="scale-label">${scaleBarM} m</text></g>
<g transform="translate(60 915)"><text class="footer">CRS nguồn: EPSG:32648 · Game: local coordinates from one UTM origin · view reconstructed at ${mapScale.toFixed(3)} px/m</text></g>
<g transform="translate(800 885)"><rect width="610" height="52" rx="10" fill="#fffdf6" stroke="#d9dfd7"/><path d="M18 19h28" stroke="#236b8a" stroke-width="4"/><text x="55" y="23" class="legend">GIS source</text><path d="M172 19h28" stroke="#d87b36" stroke-width="4" stroke-dasharray="6 4"/><text x="208" y="23" class="legend">Game round trip</text><rect x="358" y="12" width="18" height="14" rx="2" fill="#c46e5f" fill-opacity=".28" stroke="#aa504c"/><text x="384" y="23" class="legend">Estimated plan layers</text><text x="18" y="42" class="footnote">Overlay checks the coordinate transform only; it is not independent ground-truth validation.</text></g>
<text x="60" y="974" class="footnote">PROJECT BOUNDARY, PARKS, BUILDING BLOCKS AND AMENITIES ARE ESTIMATED FROM A NON-GEOREFERENCED MASTERPLAN.</text>
<style>.eyebrow{font:800 12px Arial,sans-serif;letter-spacing:2px;fill:#688079}.title{font:800 28px Arial,sans-serif;fill:#263f3d}.subtitle{font:500 13px Arial,sans-serif;fill:#647870}.coast{fill:none;stroke:#27818c;stroke-width:2.4}.boundary{fill:#c46e5f;fill-opacity:.12;stroke:#aa504c;stroke-width:3;stroke-dasharray:11 7}.road{fill:none;stroke:#ead6a8;stroke-width:3.6;stroke-linecap:round;stroke-linejoin:round}.building{fill:#939e9b;fill-opacity:.65;stroke:#586764;stroke-width:.75}.park{fill:#75ad80;fill-opacity:.55;stroke:#43805c;stroke-width:1.5}.beach{fill:#eed390;fill-opacity:.75;stroke:#c59e55;stroke-width:1.5}.plan-block{fill:#bd7862;fill-opacity:.62;stroke:#8f4e45;stroke-width:1.6}.landmark{fill:#e2b649;fill-opacity:.8;stroke:#735c27;stroke-width:1}.game-coast{fill:none;stroke:#d87b36;stroke-width:1.8;stroke-dasharray:8 5;opacity:.9}.game-road{fill:none;stroke:#d87b36;stroke-width:1.5;stroke-dasharray:5 4;opacity:.9}.game-boundary{fill:none;stroke:#d87b36;stroke-width:2;stroke-dasharray:4 4}.north-label{font:800 14px Arial,sans-serif;fill:#294d47}.scale-label{font:700 11px Arial,sans-serif;fill:#405d55}.footer{font:600 12px Arial,sans-serif;fill:#536e64}.legend{font:600 11px Arial,sans-serif;fill:#516a61}.footnote{font:600 10px Arial,sans-serif;fill:#776850}</style></svg>`
}
async function saveMap(name, svg) {
  await writeFile(new URL(`${name}.svg`, preview), svg)
  await sharp(Buffer.from(svg)).png().toFile(fileURLToPath(new URL(`${name}.png`, preview)))
}
await Promise.all([
  saveMap('xanh-island-gis-source', panel('BẢN ĐỒ GIS NGUỒN', 'EPSG:32648 · Dữ liệu nguồn đã xử lý, có phân biệt lớp dự thảo', 'source')),
  saveMap('xanh-island-game-coordinates', panel('BẢN ĐỒ HỆ TỌA ĐỘ GAME', 'EPSG:32648 → local game → back-project to EPSG:32648', 'game')),
  saveMap('xanh-island-transform-overlay', panel('CHỒNG LỚP GIS / GAME', 'GIS source vs. coordinates transformed into game and back', 'source', true)),
])

await writeFile(new URL('qa-report.json', processed), JSON.stringify(report, null, 2))
const md = `# Xanh Island GIS accuracy review\n\n**Status:** ${report.readiness}\n\n## Results\n\n- GIS to game transform round-trip maximum error: ${maxRoundTripErrorM.toExponential(3)} m over ${vertices.length.toLocaleString('en-US')} vertices. This validates the arithmetic only, not source geolocation.\n- Estimated project polygon area: ${estimatedBoundaryAreaM2.toFixed(1)} m²; official EIA reference: ${EXPECTED_PROJECT_AREA_M2.toLocaleString('en-US')} m²; difference: ${areaDifferencePercent.toFixed(2)}%. The polygon is digitized from a brochure and is not a verified parcel boundary.\n- Masterplan observed scale from the two OSM cove anchors: ${observedPlanScale.toFixed(4)} m/pixel; applied scale: ${appliedPlanScale.toFixed(4)} m/pixel; difference: ${planScaleDifferencePercent.toFixed(2)}%.\n- Independent surveyed checkpoints: 0. The two anchors were reused to fit the brochure image and cannot validate it independently.\n- Existing OSM/Overture road-building intersection pairs flagged for review: ${roadBuildingPairs.length}. This is a geometry diagnostic on context data, not a design compliance result.\n\n## Blockers\n\n${report.missingInputs.map((item) => `- ${item}`).join('\n')}\n\n## Disposition\n\n${report.disposition}\n\nThe official EIA confirms the project area and cites the approved 1:500 plan, but this workspace does not include that plan's georeferenced boundary or CAD/GIS geometry. The 2D overlay therefore tests only the local-coordinate transformation; it cannot establish the map's absolute positional accuracy.\n`
await writeFile(new URL('qa-report.md', preview), md)
console.log(JSON.stringify({
  readiness: report.readiness,
  area: { estimated: estimatedBoundaryAreaM2, reference: EXPECTED_PROJECT_AREA_M2, differencePercent: areaDifferencePercent },
  masterplanScale: { observed: observedPlanScale, applied: appliedPlanScale, differencePercent: planScaleDifferencePercent },
  transformRoundTripMaxErrorM: maxRoundTripErrorM,
  roadBuildingIntersectionPairs: roadBuildingPairs.length,
  outputs: ['xanh-island-gis-source.png', 'xanh-island-game-coordinates.png', 'xanh-island-transform-overlay.png', 'qa-report.json', 'qa-report.md'],
}, null, 2))
