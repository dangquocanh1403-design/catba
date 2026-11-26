import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import sharp from 'sharp'

const dataRoot = new URL('../public/geodata/processed/', import.meta.url)
const outRoot = new URL('../public/geodata/preview/', import.meta.url)
await mkdir(outRoot, { recursive: true })

const read = async (file) => JSON.parse(await readFile(new URL(file, dataRoot), 'utf8'))
const [roads, buildings, boundary, landmarks] = await Promise.all([
  read('roads.geojson'), read('buildings.geojson'), read('xanh-island/boundary.geojson'), read('landmarks.geojson'),
])

// EPSG:32648 coordinates: tight enough to review Sun Island, the town-to-cove
// corridor, and both mapped Cat Co beaches without implying a made-up route.
const extent = { minX: 711700, maxX: 714200, minY: 2291650, maxY: 2294250 }
const width = 1600, height = 1664, pad = 88
const scale = Math.min((width - pad * 2) / (extent.maxX - extent.minX), (height - pad * 2) / (extent.maxY - extent.minY))
const project = ([x, y]) => [pad + (x - extent.minX) * scale, height - pad - (y - extent.minY) * scale]
const inBounds = (b) => b.maxX >= extent.minX && b.minX <= extent.maxX && b.maxY >= extent.minY && b.minY <= extent.maxY
function bbox(geometry) {
  const points = []
  const visit = (value) => Array.isArray(value?.[0]) ? value.forEach(visit) : points.push(value)
  visit(geometry.coordinates)
  return { minX: Math.min(...points.map(p => p[0])), maxX: Math.max(...points.map(p => p[0])), minY: Math.min(...points.map(p => p[1])), maxY: Math.max(...points.map(p => p[1])) }
}
const pathFor = (geometry) => {
  const rings = []
  const visit = (value) => {
    if (Array.isArray(value?.[0]?.[0])) value.forEach(visit)
    else if (Array.isArray(value?.[0])) rings.push(value)
  }
  if (geometry.type === 'LineString') rings.push(geometry.coordinates)
  else if (geometry.type === 'MultiLineString' || geometry.type === 'Polygon') geometry.coordinates.forEach(visit)
  else if (geometry.type === 'MultiPolygon') geometry.coordinates.forEach(poly => poly.forEach(visit))
  return rings.map(line => line.map((p, i) => { const [x, y] = project(p); return `${i ? 'L' : 'M'}${x.toFixed(1)},${y.toFixed(1)}` }).join(' ') + (geometry.type.includes('Polygon') ? ' Z' : '')).join(' ')
}
const esc = (s) => String(s ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;')
const inExtent = (features) => features.filter(f => inBounds(bbox(f.geometry)))
const localRoads = inExtent(roads.features)
const localBuildings = inExtent(buildings.features)
const localLandmarks = landmarks.features.filter(f => /Bãi biển Cát Cỏ [13]/i.test(f.properties?.name ?? '') && inBounds(bbox(f.geometry)))
const boundaryFeature = boundary.features[0]
const boundaryPath = pathFor(boundaryFeature.geometry)
const beach1 = localLandmarks.find(f => /Cát Cỏ 1/i.test(f.properties.name))
const beach3 = localLandmarks.find(f => /Cát Cỏ 3/i.test(f.properties.name))
const centroid = (f) => { const b = bbox(f.geometry); return project([(b.minX + b.maxX) / 2, (b.minY + b.maxY) / 2]) }
const beach1Pt = beach1 && centroid(beach1), beach3Pt = beach3 && centroid(beach3)
const roadStyle = (p) => {
  const h = p.highway ?? ''
  if (['primary', 'secondary', 'tertiary', 'trunk'].includes(h)) return ['#f0a83b', 5.5]
  if (['residential', 'unclassified', 'living_street'].includes(h)) return ['#f7d48a', 3.2]
  if (['service'].includes(h)) return ['#d4d8d3', 1.8]
  if (['footway', 'path', 'steps', 'pedestrian', 'cycleway'].includes(h)) return ['#93a6a1', 1.5]
  if (h === 'construction') return ['#d77e78', 1.6]
  return ['#c7b991', 1.6]
}
const classified = { arterial: 0, local: 0, service: 0, foot: 0, other: 0 }
for (const f of localRoads) {
  const h = f.properties.highway ?? ''
  if (['primary', 'secondary', 'tertiary', 'trunk'].includes(h)) classified.arterial++
  else if (['residential', 'unclassified', 'living_street'].includes(h)) classified.local++
  else if (h === 'service') classified.service++
  else if (['footway', 'path', 'steps', 'pedestrian', 'cycleway'].includes(h)) classified.foot++
  else classified.other++
}
const buildingColors = (p) => {
  if (p.tourism === 'hotel' || p.tourism === 'guest_house' || p.building_subtype === 'hotel') return '#be6b56'
  if (p.amenity === 'restaurant' || p.building_subtype === 'commercial') return '#d49a56'
  return p.geometry_status === 'VERIFIED' ? '#677b78' : '#99a5a0'
}
const verifiedBuildings = localBuildings.filter(f => f.properties.geometry_status === 'VERIFIED').length
const estimatedBuildings = localBuildings.length - verifiedBuildings
const hotels = localBuildings.filter(f => ['hotel', 'guest_house', 'hostel', 'motel'].includes(f.properties.tourism) || f.properties.building_subtype === 'hotel').length
const boundaryArea = boundaryFeature.properties.area_ha_reference

const parts = []
parts.push(`<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">`)
parts.push(`<rect width="100%" height="100%" fill="#e9f5f3"/><rect x="${pad}" y="${pad}" width="${width - pad * 2}" height="${height - pad * 2}" rx="18" fill="#d9eff0" stroke="#9fc7c4" stroke-width="2"/>`)
parts.push(`<text x="${pad + 22}" y="52" font-family="Segoe UI,Arial,sans-serif" font-size="29" font-weight="700" fill="#183b43">CÁT BÀ · SUN ISLAND → CÁT CÒ</text><text x="${pad + 22}" y="78" font-family="Segoe UI,Arial,sans-serif" font-size="14" fill="#547077">Bản rà soát 2D · EPSG:32648 · nguồn hình học được giữ nguyên · không tự nối tuyến</text>`)
// Draw underlying mapped coastline and local road network; no route is invented.
for (const f of roads.features) {
  if (!inBounds(bbox(f.geometry))) continue
  const [color, lineWidth] = roadStyle(f.properties)
  parts.push(`<path d="${pathFor(f.geometry)}" fill="none" stroke="${color}" stroke-width="${lineWidth}" stroke-linecap="round" stroke-linejoin="round" opacity=".94"/>`)
}
// Existing footprint layer, with verified and imagery-derived records visually distinct.
for (const f of localBuildings) {
  const verified = f.properties.geometry_status === 'VERIFIED'
  const color = buildingColors(f.properties)
  parts.push(`<path d="${pathFor(f.geometry)}" fill="${color}" fill-opacity="${verified ? '.78' : '.34'}" stroke="${verified ? '#344a49' : '#83918d'}" stroke-width="${verified ? '.65' : '.42'}"/>`)
}
parts.push(`<path d="${boundaryPath}" fill="#e9a4a0" fill-opacity=".1" stroke="#c7443f" stroke-width="3" stroke-dasharray="11 8"/>`)
for (const f of localLandmarks) {
  const beach = /Cát Cỏ 1/i.test(f.properties.name) ? '#f4d77b' : '#f0c86b'
  parts.push(`<path d="${pathFor(f.geometry)}" fill="${beach}" fill-opacity=".95" stroke="#9c7837" stroke-width="2.6"/>`)
  const [x,y] = centroid(f)
  const label = f.properties.name.replace('Bãi biển ', '')
  parts.push(`<rect x="${x - 60}" y="${y - 31}" width="120" height="25" rx="6" fill="#fffdf1" stroke="#9c7837"/><text x="${x}" y="${y - 13}" text-anchor="middle" font-family="Segoe UI,Arial,sans-serif" font-size="13" font-weight="700" fill="#4a442e">${esc(label)}</text>`)
}
// Labels for the resort boundary, plus simple map furniture.
const b = bbox(boundaryFeature.geometry), [sx,sy] = project([(b.minX+b.maxX)/2,(b.minY+b.maxY)/2])
parts.push(`<rect x="${sx-73}" y="${sy-14}" width="146" height="28" rx="7" fill="#fff7f5" stroke="#c7443f"/><text x="${sx}" y="${sy+5}" text-anchor="middle" font-family="Segoe UI,Arial,sans-serif" font-size="13" font-weight="700" fill="#9d332f">SUN · ranh ước tính</text>`)
// North arrow and scale bar.
parts.push(`<path d="M${width-100},${pad+60} l-12,27 h24 z" fill="#234b52"/><text x="${width-88}" y="${pad+49}" text-anchor="middle" font-family="Segoe UI,Arial,sans-serif" font-size="14" font-weight="700" fill="#234b52">N</text>`)
const barM = 500, barW = barM * scale
parts.push(`<path d="M${pad+24},${height-pad-22} h${barW}" stroke="#233c3d" stroke-width="5"/><path d="M${pad+24},${height-pad-29} v14 M${pad+24+barW},${height-pad-29} v14" stroke="#233c3d" stroke-width="2"/><text x="${pad+24+barW/2}" y="${height-pad-32}" text-anchor="middle" font-family="Segoe UI,Arial,sans-serif" font-size="12" fill="#233c3d">500 m</text>`)
// Compact data and confidence legend on the right margin of the map.
const lx = width - pad - 286, ly = height - pad - 267
parts.push(`<rect x="${lx}" y="${ly}" width="265" height="245" rx="13" fill="#ffffff" fill-opacity=".95" stroke="#8fb3af"/><text x="${lx+16}" y="${ly+26}" font-family="Segoe UI,Arial,sans-serif" font-size="15" font-weight="700" fill="#24494b">CHÚ GIẢI / DỮ LIỆU</text>`)
const legend = [
  ['#f0a83b','Đường chính OSM'], ['#f7d48a','Đường khu dân cư OSM'], ['#93a6a1','Lối đi / đường mòn OSM'],
  ['#677b78','Footprint xác minh OSM'], ['#99a5a0','Footprint bổ sung imagery'], ['#be6b56','Khách sạn / lưu trú'],
]
legend.forEach(([color,label],i)=>parts.push(`<rect x="${lx+17}" y="${ly+43+i*23}" width="20" height="12" rx="2" fill="${color}"/><text x="${lx+47}" y="${ly+54+i*23}" font-family="Segoe UI,Arial,sans-serif" font-size="11.5" fill="#354f4e">${label}</text>`))
parts.push(`<path d="M${lx+17},${ly+187} h20" stroke="#c7443f" stroke-width="3" stroke-dasharray="6 4"/><text x="${lx+47}" y="${ly+191}" font-family="Segoe UI,Arial,sans-serif" font-size="11.5" fill="#354f4e">Ranh Sun: ESTIMATED, ${boundaryArea} ha</text>`)
parts.push(`<text x="${lx+17}" y="${ly+216}" font-family="Segoe UI,Arial,sans-serif" font-size="11" font-weight="700" fill="#765a31">Cát Cò 2: chưa có polygon nguồn</text><text x="${lx+17}" y="${ly+232}" font-family="Segoe UI,Arial,sans-serif" font-size="10" fill="#586d6b">Không đặt marker hoặc vẽ tuyến suy đoán.</text>`)
parts.push(`<text x="${pad+18}" y="${pad+25}" font-family="Segoe UI,Arial,sans-serif" font-size="12" fill="#43666a">Đường hiển thị theo OSM hiện có · không có tuyến mới được nội suy</text>`)
parts.push(`<text x="${pad+18}" y="${height-22}" font-family="Segoe UI,Arial,sans-serif" font-size="11" fill="#55716f">${localRoads.length} đoạn đường · ${localBuildings.length} footprint (${verifiedBuildings} verified / ${estimatedBuildings} imagery) · ${hotels} footprint lưu trú · 2 bãi Cát Cò có polygon nguồn</text>`)
parts.push('</svg>')
const svg = parts.join('\n')
const svgPath = new URL('cat-ba-town-corridor-review.svg', outRoot)
const pngPath = new URL('cat-ba-town-corridor-review.png', outRoot)
const reportPath = new URL('cat-ba-town-corridor-review.json', outRoot)
await writeFile(svgPath, svg)
await sharp(Buffer.from(svg)).png().toFile(fileURLToPath(pngPath))
await writeFile(reportPath, JSON.stringify({
  status: 'DRAFT_FOR_USER_REVIEW_2D_ONLY', crs: 'EPSG:32648', extent,
  roads: { total: localRoads.length, classes: classified },
  buildings: { total: localBuildings.length, verified: verifiedBuildings, estimatedImagery: estimatedBuildings, hotelsOrAccommodation: hotels },
  mappedBeaches: localLandmarks.map(f => ({ name: f.properties.name, id: f.id, source: f.properties.source ?? 'OpenStreetMap', bbox: bbox(f.geometry) })),
  missing: [{ name: 'Bãi tắm Cát Cò 2', status: 'NO_SOURCE_POLYGON_IN_LOCAL_DATA', mapTreatment: 'label only; no beach geometry or coordinate invented' }],
  sunBoundary: { status: boundaryFeature.properties.geometry_status, areaHectaresReference: boundaryArea },
  routeStatus: 'Road network shown as mapped OSM segments only; no route corridor is asserted until connectivity/topology is reviewed.',
}, null, 2))
console.log(JSON.stringify({ svg: svgPath.pathname, png: pngPath.pathname, report: reportPath.pathname, roads: localRoads.length, buildings: localBuildings.length, verifiedBuildings, estimatedBuildings, hotels, beaches: localLandmarks.map(f=>f.properties.name) }, null, 2))
