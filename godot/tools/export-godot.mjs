// Xuất dữ liệu GIS đã xử lý của game web (public/data/runtime-map) sang thư mục godot/data cho bản Godot.
// KHÔNG tạo, dời hay đoán đối tượng nào: chỉ đổi định dạng (JSON/float32 → PNG/float32/JSON gọn).
// Chạy từ thư mục gốc dự án:  node godot/tools/export-godot.mjs
//
// Hệ tọa độ: giữ nguyên tọa độ game của bản web (gốc UTM 48N trong src/game/mapConfig.ts, 1 đơn vị = 1 m,
// x = Đông, z = Bắc). Phía Godot (scripts/geo.gd) đổi sang Godot: X = Đông, Y = lên, Z = -Bắc.
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { dirname, join } from 'node:path'
import { writePng } from './png.mjs'
import { lonLatToUtm48 } from '../../scripts/lib/geo.mjs'

const godotDir = join(dirname(fileURLToPath(import.meta.url)), '..')
const root = join(godotDir, '..')
const runtime = join(root, 'public/data/runtime-map')
const out = join(godotDir, 'data')
mkdirSync(out, { recursive: true })
const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'))

// ---------- 1. Metadata + gốc tọa độ ----------
const meta = readJson(join(runtime, 'metadata.json'))
const origin = meta.mapOriginUtm
const configText = existsSync(join(root, 'src/game/mapConfig.ts')) ? readFileSync(join(root, 'src/game/mapConfig.ts'), 'utf8') : ''
const configOrigin = configText.match(/const MAP_ORIGIN: UtmPoint = \[([\d.]+),\s*([\d.]+)\]/)
if (configOrigin && (Number(configOrigin[1]) !== origin[0] || Number(configOrigin[2]) !== origin[1])) {
  throw new Error(`Gốc tọa độ metadata.json ${origin} khác mapConfig.ts ${configOrigin.slice(1)}: dừng để tránh lệch bản đồ.`)
}
if (meta.worldUnitsPerMeter !== 1) throw new Error('Bản Godot giả định 1 đơn vị = 1 m (metadata.worldUnitsPerMeter phải là 1).')

// ---------- 2. Địa hình (DEM Copernicus GLO-30, đã chiếu sang UTM 48N) ----------
const dem = meta.dem
const demBytes = readFileSync(join(runtime, 'elevation.f32'))
if (demBytes.length !== dem.width * dem.height * 4) throw new Error('elevation.f32 sai kích thước so với metadata.json')
writeFileSync(join(out, 'elevation.f32'), demBytes)

// ---------- 3. Lớp phủ mặt đất OSM → 2 ảnh trọng số RGBA ----------
// landcover_a: R = đá, G = rừng, B = bãi biển, A = đất ngập nước. landcover_b: R = mặt nước, G = cỏ/ruộng/công viên.
// Polygon giữ nguyên (landcover.json), chỉ tô điểm ảnh có tâm nằm trong polygon (luật chẵn-lẻ, có lỗ).
const LC_RES = 10 // m mỗi điểm ảnh
const landcover = readJson(join(runtime, 'landcover.json'))
const lcWest = dem.origin[0], lcNorth = dem.origin[1]
const lcW = Math.ceil(dem.width * dem.resolution / LC_RES), lcH = Math.ceil(dem.height * dem.resolution / LC_RES)
const imgA = new Uint8Array(lcW * lcH * 4), imgB = new Uint8Array(lcW * lcH * 4)
for (let i = 0; i < lcW * lcH; i++) { imgA[i * 4 + 3] = 0; imgB[i * 4 + 3] = 255 }
const channelOf = { rock: [imgA, 0], wood: [imgA, 1], beach: [imgA, 2], wetland: [imgA, 3], water: [imgB, 0], grass: [imgB, 1] }
function fillPolygon(rings, image, channel) {
  // Quét theo hàng điểm ảnh, giao với mọi cạnh của mọi vòng (vòng trong tạo lỗ theo chẵn-lẻ).
  let minZ = Infinity, maxZ = -Infinity
  for (const ring of rings) for (const [, z] of ring) { minZ = Math.min(minZ, z); maxZ = Math.max(maxZ, z) }
  const rowStart = Math.max(0, Math.floor((lcNorth - maxZ) / LC_RES)), rowEnd = Math.min(lcH - 1, Math.ceil((lcNorth - minZ) / LC_RES))
  for (let row = rowStart; row <= rowEnd; row++) {
    const z = lcNorth - (row + 0.5) * LC_RES
    const xs = []
    for (const ring of rings) {
      for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
        const [xi, zi] = ring[i], [xj, zj] = ring[j]
        if ((zi > z) !== (zj > z)) xs.push(xi + (z - zi) / (zj - zi) * (xj - xi))
      }
    }
    xs.sort((a, b) => a - b)
    for (let k = 0; k + 1 < xs.length; k += 2) {
      const c0 = Math.max(0, Math.ceil((xs[k] - lcWest) / LC_RES - 0.5)), c1 = Math.min(lcW - 1, Math.floor((xs[k + 1] - lcWest) / LC_RES - 0.5))
      for (let col = c0; col <= c1; col++) image[(row * lcW + col) * 4 + channel] = 255
    }
  }
}
const lcCounts = {}
for (const [kind, polygons] of Object.entries(landcover.classes)) {
  const [image, channel] = channelOf[kind]
  for (const rings of polygons) fillPolygon(rings, image, channel)
  lcCounts[kind] = polygons.length
}
writePng(join(out, 'landcover_a.png'), lcW, lcH, imgA)
writePng(join(out, 'landcover_b.png'), lcW, lcH, imgB)

// ---------- 4. Địa danh (src/game/locations.ts) ----------
// Đọc nguyên điểm UTM / kinh-vĩ độ và nguồn trong locations.ts; không thêm địa danh nào.
const locations = []
const locText = existsSync(join(root, 'src/game/locations.ts')) ? readFileSync(join(root, 'src/game/locations.ts'), 'utf8') : ''
for (const line of locText.split('\n')) {
  const id = line.match(/id: '([^']+)'/)?.[1]
  if (!id) continue
  const name = line.match(/name: '([^']+)'/)?.[1]
  const type = line.match(/type: '([^']+)'/)?.[1]
  const source = line.match(/source: '([^']+)'/)?.[1]
  const utm = line.match(/point: \[([\d.]+),\s*([\d.]+)\]/)
  const geo = line.match(/point: geoToUtm\(\[([\d.]+),\s*([\d.]+)\]\)/)
  const [e, n] = utm ? [Number(utm[1]), Number(utm[2])] : geo ? lonLatToUtm48([Number(geo[1]), Number(geo[2])]) : [NaN, NaN]
  if (!Number.isFinite(e)) continue
  locations.push({ id, name, type, source, utm: [e, n], game: [e - origin[0], n - origin[1]] })
}

// ---------- 5. Lớp chi tiết cho khu Xanh Island + Cát Cò + thị trấn ----------
// Khung trùng mảnh mặt đất 5 m (tools/bake-focus.mjs). Giữ nguyên hình học và nhãn nguồn/độ tin cậy.
const FOCUS = { west: -727, east: 1133, south: -1504, north: 297 }
const inFocus = ([x, z], pad = 0) => x >= FOCUS.west - pad && x <= FOCUS.east + pad && z >= FOCUS.south - pad && z <= FOCUS.north + pad
const round2 = (v) => Math.round(v * 100) / 100
const pts = (list) => list.map(([x, z]) => [round2(x), round2(z)])
const ringsOf = (g) => g.type === 'Polygon' ? [g.coordinates] : g.type === 'MultiPolygon' ? g.coordinates : []
const keepBuilding = (b) => ({
  id: b.id, name: b.name, category: b.category, buildingType: b.buildingType, tourism: b.tourism, amenity: b.amenity,
  levels: b.levels, heightMeters: b.heightMeters, roofType: b.roofType, roofMaterial: b.roofMaterial, facadeColor: b.facadeColor,
  geometryStatus: b.geometryStatus, heightStatus: b.heightStatus, sources: b.sourceDatasets,
  polygons: ringsOf(b.geometry).map((poly) => poly.map(pts)),
})
const osmBuildings = readJson(join(runtime, 'buildings.json')).buildings.filter((b) => inFocus(b.center))
const imageryFile = join(runtime, 'buildings-imagery.json')
const imageryBuildings = existsSync(imageryFile) ? readJson(imageryFile).buildings.filter((b) => inFocus(b.center)) : []
const roadData = readJson(join(runtime, 'roads.json'))
const roads = roadData.roads.filter((r) => r.points.some((p) => inFocus(p, 60))).map((r) => ({
  id: r.id, name: r.name, highway: r.highway, surface: r.surface, width: r.widthMeters, widthSource: r.widthSource,
  sidewalks: r.sidewalks, kind: r.kind, points: pts(r.points),
}))
const optional = (name) => existsSync(join(runtime, name)) ? readJson(join(runtime, name)) : null
const lighting = optional('lighting.json')
const focusLayers = {
  box: FOCUS,
  provenance: {
    buildings: 'runtime-map/buildings.json (OSM + Overture) và buildings-imagery.json (vẽ tay từ ảnh Esri 2026-01-08). Chiều cao: heightMeters/levels OSM nếu có (VERIFIED), còn lại khối mặc định theo loại nhà giống bản web (ESTIMATED, heightStatus UNKNOWN).',
    roads: 'runtime-map/roads.json (OSM). Bề rộng: ' + [...new Set(roads.map((r) => r.widthSource))].join('; '),
  },
  buildings: [...osmBuildings.map(keepBuilding), ...imageryBuildings.map(keepBuilding)],
  roads,
  junctions: roadData.junctions.filter((j) => inFocus(j.point)).map((j) => ({ id: j.id, point: pts([j.point])[0], radius: round2(j.radius) })),
  litWays: lighting?.litWays ?? [],
  catCo: optional('cat-co.json'),
  xanhSquare: optional('xanh-square.json'),
  beachWalk: optional('beach-walk.json'),
}
if (focusLayers.catCo) delete focusLayers.catCo.shore // lưới khoảng cách bờ đã được nướng vào focus.f32
writeFileSync(join(out, 'focus_layers.json'), JSON.stringify(focusLayers))
console.log(`Khu chi tiết: ${focusLayers.buildings.length} nhà (${imageryBuildings.length} từ ảnh vệ tinh), ${roads.length} đường`)

// ---------- 6. Cây (runtime-map/vegetation.json) ----------
// Lưu ý: đây là tán cây minh họa sinh theo vùng rừng OSM và DEM, KHÔNG phải kiểm kê cây thật (xem provenance).
const vegetation = readJson(join(runtime, 'vegetation.json'))
writeFileSync(join(out, 'vegetation.json'), JSON.stringify({
  provenance: vegetation.provenance ?? meta.vegetation?.provenance,
  format: '[x, z, scale, yaw, species] với species 0 = woodland, 1 = upland (tọa độ game)',
  trees: vegetation.trees.map((t) => [Math.round(t.x * 10) / 10, Math.round(t.z * 10) / 10, Math.round(t.scale * 100) / 100, Math.round(t.yaw * 100) / 100, t.species === 'upland' ? 1 : 0]),
}))

// ---------- 7. Tệp mô tả ----------
const manifest = {
  generatedAt: new Date().toISOString(),
  generator: 'godot/tools/export-godot.mjs',
  crs: meta.crs,
  originUtm: origin,
  axes: 'game: x = Đông, z = Bắc (m). Godot: X = Đông, Y = lên, Z = -Bắc.',
  terrain: {
    file: 'elevation.f32', width: dem.width, height: dem.height, origin: dem.origin, resolution: dem.resolution,
    nodata: dem.nodata, source: dem.source, status: 'VERIFIED (DEM gốc, độ phân giải 30 m)',
    seaNote: 'Ô nodata là biển. Đáy biển trong Godot là độ sâu hiển thị (ESTIMATED), không có dữ liệu độ sâu (bathymetry).',
  },
  landcover: {
    files: ['landcover_a.png', 'landcover_b.png'], resolution: LC_RES, west: lcWest, north: lcNorth, width: lcW, height: lcH,
    channels: { landcover_a: ['rock', 'wood', 'beach', 'wetland'], landcover_b: ['water', 'grass'] },
    polygons: lcCounts, provenance: landcover.provenance,
  },
  locations,
}
writeFileSync(join(out, 'manifest.json'), JSON.stringify(manifest, null, 1))
console.log(`Đã xuất: DEM ${dem.width}x${dem.height}, landcover ${lcW}x${lcH} (${JSON.stringify(lcCounts)}), ${locations.length} địa danh → ${out}`)
