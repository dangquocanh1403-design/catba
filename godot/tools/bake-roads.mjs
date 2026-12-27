// Nướng mạng đường OSM (data/focus_layers.json) thành ảnh trường khoảng cách data/roads.png để shader địa hình
// tô mặt đường thẳng lên mặt đất. Không thêm, bớt hay dời đường nào: tim đường và bề rộng lấy nguyên từ roads.json.
// Cách này thay cho dải lưới đường cũ (chồng nhau ở ngã ba, nhấp nhô, nhấp nháy z-fighting).
// Chạy sau export-godot.mjs:  node godot/tools/bake-roads.mjs
//
// Ảnh RGBA 8 bit, RES mét mỗi điểm ảnh, hàng 0 = mép bắc:
//   R: khoảng cách có dấu tới mép đường gần nhất, 0,5 + d/(2·RANGE) (d < 0 là trong lòng đường)
//   G: khoảng cách CÓ DẤU tới tim đường trục gần nhất, 0,5 + d/4 (±2 m), cho vạch giữa (họa tiết)
//   B: 0,5 + 0,5·sin(2π·s/9 m) theo chiều dài đường trục gần nhất, cho vạch đứt (họa tiết)
//   A: loại mặt đường (CLASSES) · 32 + 16
import { readFileSync, writeFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { tmpdir } from 'node:os'
import { fileURLToPath } from 'node:url'
import { dirname, join } from 'node:path'
import { writePng } from './png.mjs'

const dataDir = join(dirname(fileURLToPath(import.meta.url)), '..', 'data')
const layers = JSON.parse(readFileSync(join(dataDir, 'focus_layers.json'), 'utf8'))

// ---------- Hình đường HIỂN THỊ (ESTIMATED) ----------
// Tim đường OSM có nhiều điểm gãy nhỏ, các đoạn nối nhau lại mang bề rộng khác nhau (ước theo loại đường),
// nên mép đường lượn sóng và rộng hẹp đột ngột. Chỉ để hiển thị: (1) làm tròn góc gãy của tim đường
// (Chaikin 2 lượt, mỗi góc cắt tối đa 3 m, giữ nguyên đầu mút và điểm nối với đường khác);
// (2) ở chỗ hai đoạn nối tiếp nhau gần thẳng hàng (lệch < 40°) mà khác bề rộng, bề rộng chuyển dần
// trong 25 m về giá trị trung bình. focus_layers.json (dữ liệu nguồn) không đổi.
const keyOf = ([x, z]) => `${Math.round(x * 10)},${Math.round(z * 10)}`
const pointUse = new Map()
for (const r of layers.roads) for (const p of r.points) pointUse.set(keyOf(p), (pointUse.get(keyOf(p)) || 0) + 1)
function smoothLine(pts) {
  let line = pts.map((p) => [p[0], p[1]])
  const fixed = line.map((p, i) => i === 0 || i === line.length - 1 || pointUse.get(keyOf(p)) > 1)
  for (let pass = 0; pass < 2; pass++) {
    const out = [line[0]], outFixed = [true]
    for (let i = 1; i < line.length - 1; i++) {
      if (fixed[i]) { out.push(line[i]); outFixed.push(true); continue }
      const [px, pz] = line[i - 1], [cx, cz] = line[i], [nx, nz] = line[i + 1]
      const la = Math.hypot(cx - px, cz - pz), lb = Math.hypot(nx - cx, nz - cz)
      if (la < 1e-6 || lb < 1e-6) { out.push(line[i]); outFixed.push(false); continue }
      const ca = Math.min(3, la * 0.25) / la, cb = Math.min(3, lb * 0.25) / lb
      out.push([cx + (px - cx) * ca, cz + (pz - cz) * ca]); outFixed.push(false)
      out.push([cx + (nx - cx) * cb, cz + (nz - cz) * cb]); outFixed.push(false)
    }
    out.push(line[line.length - 1]); outFixed.push(true)
    line = out
    fixed.length = 0; fixed.push(...outFixed)
  }
  return line
}
const sourceRoads = layers.roads
const endIndex = new Map() // khóa điểm mút -> [{r, end}]
for (const r of sourceRoads) {
  if (r.points.length < 2) continue
  for (const end of [0, 1]) {
    const k = keyOf(end ? r.points[r.points.length - 1] : r.points[0])
    if (!endIndex.has(k)) endIndex.set(k, [])
    endIndex.get(k).push({ r, end })
  }
}
function endDir(r, end) {
  const p = r.points
  const a = end ? p[p.length - 1] : p[0], b = end ? p[p.length - 2] : p[1]
  const l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1
  return [(b[0] - a[0]) / l, (b[1] - a[1]) / l] // hướng đi vào trong đường từ đầu mút
}
function endWidth(r, end) {
  // Bề rộng ở đầu mút: trung bình với đoạn nối tiếp gần thẳng hàng nhất (nếu có).
  const list = endIndex.get(keyOf(end ? r.points[r.points.length - 1] : r.points[0])) || []
  const d0 = endDir(r, end)
  let best = null, bestDot = Math.cos((140 * Math.PI) / 180)
  for (const o of list) {
    if (o.r === r || o.r.kind === 'path' || r.kind === 'path') continue
    const d1 = endDir(o.r, o.end)
    const dot = d0[0] * d1[0] + d0[1] * d1[1] // thẳng hàng: hai hướng vào trong ngược nhau (dot ~ -1)
    if (dot < bestDot) { bestDot = dot; best = o.r }
  }
  const w = Number(r.width)
  return best ? (w + Number(best.width)) / 2 : w
}
const TAPER = 25
layers.roads = sourceRoads.map((r) => {
  const points = r.kind === 'path' || r.highway === 'steps' ? r.points.map((p) => [p[0], p[1]]) : smoothLine(r.points)
  const w = Number(r.width)
  const w0 = r.points.length > 1 ? endWidth(r, 0) : w, w1 = r.points.length > 1 ? endWidth(r, 1) : w
  const cum = [0]
  for (let i = 1; i < points.length; i++) cum.push(cum[i - 1] + Math.hypot(points[i][0] - points[i - 1][0], points[i][1] - points[i - 1][1]))
  const total = cum[cum.length - 1]
  const taper = Math.min(TAPER, total / 2)
  const halves = cum.map((s) => {
    let v = w
    if (taper > 0 && s < taper) v += (w0 - w) * (1 - s / taper)
    if (taper > 0 && total - s < taper) v += (w1 - w) * (1 - (total - s) / taper)
    return v / 2
  })
  return { ...r, points, halves }
})

const RES = 1 // m
const RANGE = 4 // m: khoảng cách lưu được mỗi phía mép đường
const MARGIN = 12
const DASH = 9 // m chu kỳ vạch đứt (họa tiết)
const MAIN = ['primary', 'secondary', 'tertiary', 'primary_link', 'secondary_link', 'tertiary_link']
const UNPAVED = ['sand', 'dirt', 'ground', 'gravel', 'unpaved', 'compacted', 'fine_gravel', 'earth', 'grass']
const PAVERS = ['paving_stones', 'sett', 'concrete:plates', 'bricks']
// Thứ tự phải khớp bảng màu trong shaders/terrain.gdshader
const CLASSES = ['main', 'street', 'path', 'unpaved', 'pavers', 'steps', 'sett', 'lane']
// Phố trong khu Xanh Island lát đá cục xám, không kẻ vạch (ảnh Esri + ảnh flycam 06/2026)
const XANH = new Set([1563998931, 1563998932, 1563998935, 1570361614, 1570361616, 1487179618, 1487179630, 1487179632, 1487179634, 1487179635, 1487179636, 1563998933, 1563998934, 1563998936, 1563998937, 1563998938, 1570361605])
const inXanh = (r) => XANH.has(Number(r.id.split('/')[1].split(':')[0]))

function classOf(r) {
  if (r.highway === 'steps') return 5
  if (UNPAVED.includes(r.surface)) return 3
  if (PAVERS.includes(r.surface)) return 4
  if (MAIN.includes(r.highway)) return 0
  if (r.kind === 'path') return 2
  if (r.lane) return 7 // ngõ bê tông không kẻ vạch (tools/tdp3.py)
  if (inXanh(r)) return 6
  return 1
}

let west = Infinity, east = -Infinity, south = Infinity, north = -Infinity
for (const r of layers.roads) for (const [x, z] of r.points) {
  west = Math.min(west, x); east = Math.max(east, x); south = Math.min(south, z); north = Math.max(north, z)
}
west = Math.floor(west - MARGIN); north = Math.ceil(north + MARGIN)
const width = Math.ceil((east + MARGIN - west) / RES), height = Math.ceil((north - (south - MARGIN)) / RES)

const dist = new Float32Array(width * height).fill(RANGE)
const veh = new Float32Array(width * height).fill(RANGE) // chỉ đường xe chạy: mép nhựa không bị lối đi bộ nhập vào cắt răng cưa
const cls = new Uint8Array(width * height).fill(1)
const centre = new Float32Array(width * height).fill(2) // khoảng cách có dấu tới tim đường trục, ±2 m
const phase = new Float32Array(width * height).fill(0)
const two = new Uint8Array(width * height) // 1 = đường hai chiều (vạch tim vàng), 0 = một chiều (vạch chia làn trắng)
const centreD = new Float32Array(width * height).fill(Infinity)

// Ưu tiên loại mặt đường khi các đường chồng nhau (trong lòng đường): đường xe chạy thắng lối đi bộ cắt ngang,
// để chỗ vạch qua đường/lối đi OSM vẽ đè không thành mảng gạch lát trên mặt nhựa.
const RANK = [5, 4, 1, 3, 2, 0, 4, 3] // theo chỉ số CLASSES
const clsRank = new Int8Array(width * height).fill(-1)
const clsD = new Float32Array(width * height).fill(Infinity)
// Vỉa hè (HỌA TIẾT, OSM không gắn thẻ): dải SW m ngoài mép đường trục / đường khu dân cư, chỉ trong khu có nhà.
const SIDEWALK_ROADS = ['primary', 'secondary', 'tertiary', 'primary_link', 'secondary_link', 'tertiary_link', 'residential', 'unclassified', 'living_street']
const sidewalkWidth = (r) => SIDEWALK_ROADS.includes(r.highway) ? (r.kind === 'main' || MAIN.includes(r.highway) ? 2.0 : 1.5) : 0
const swEdge = new Float32Array(width * height).fill(RANGE) // khoảng cách có dấu tới mép ngoài dải vỉa hè gần nhất
const counts = CLASSES.map(() => 0)
for (const r of layers.roads) {
  const c = classOf(r)
  counts[c]++
  const halfMax = Math.max(...r.halves)
  // Tim đường: đường trục và mọi đường hai chiều đủ rộng cho hai làn (tools/widen-roads.py).
  const isMain = c === 0 || (c === 1 && r.twoWay === true && Number(r.width) >= 5)
  const sw = sidewalkWidth(r)
  let along = 0
  for (let i = 1; i < r.points.length; i++) {
    const [ax, az] = r.points[i - 1], [bx, bz] = r.points[i]
    const dx = bx - ax, dz = bz - az
    const len2 = dx * dx + dz * dz
    const len = Math.sqrt(len2)
    if (len < 1e-6) continue
    const half0 = r.halves[i - 1], half1 = r.halves[i]
    const reach = halfMax + RANGE + sw
    const c0 = Math.max(0, Math.floor((Math.min(ax, bx) - reach - west) / RES))
    const c1 = Math.min(width - 1, Math.ceil((Math.max(ax, bx) + reach - west) / RES))
    const r0 = Math.max(0, Math.floor((north - Math.max(az, bz) - reach) / RES))
    const r1 = Math.min(height - 1, Math.ceil((north - Math.min(az, bz) + reach) / RES))
    for (let row = r0; row <= r1; row++) {
      const pz = north - (row + 0.5) * RES
      for (let col = c0; col <= c1; col++) {
        const px = west + (col + 0.5) * RES
        let t = ((px - ax) * dx + (pz - az) * dz) / len2
        t = t < 0 ? 0 : t > 1 ? 1 : t
        const qx = ax + dx * t - px, qz = az + dz * t - pz
        const dc = Math.sqrt(qx * qx + qz * qz)
        const d = dc - (half0 + (half1 - half0) * t)
        const k = row * width + col
        if (d < dist[k]) dist[k] = d
        if (r.kind !== 'path' && c !== 5 && d < veh[k]) veh[k] = d
        if (d < 0.5 && RANK[c] > clsRank[k]) { clsRank[k] = RANK[c]; cls[k] = c }
        else if (clsRank[k] < 0 && d < clsD[k]) { clsD[k] = d; cls[k] = c }
        if (sw > 0 && d - sw < swEdge[k]) swEdge[k] = d - sw
        if (isMain && dc < centreD[k]) {
          centreD[k] = dc
          two[k] = r.twoWay ? 1 : 0
          // Có dấu theo phía của tim đường: nội suy tuyến tính qua tim cho đúng 0 (vạch giữa mảnh vẫn hiện).
          const sgn = dx * (pz - az) - dz * (px - ax) >= 0 ? 1 : -1
          centre[k] = Math.max(-2, Math.min(2, sgn * dc))
          phase[k] = 0.5 + 0.5 * Math.sin((2 * Math.PI * (along + t * len)) / DASH)
        }
      }
    }
    along += len
  }
}

// Làm mịn nhẹ trường khoảng cách (2 lượt hộp 3x3, ~1 m) để mép đường gọn, bớt răng cưa ở chỗ hai tim đường
// OSM chạy sát/cắt nhau. Tim đường không đổi; mép chỉ xê dịch dưới 1 m ở góc gãy.
for (const f of [dist, veh]) for (let pass = 0; pass < 2; pass++) {
  const src = f.slice()
  for (let row = 1; row < height - 1; row++) for (let col = 1; col < width - 1; col++) {
    let sum = 0
    for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) sum += src[(row + dr) * width + col + dc]
    f[row * width + col] = sum / 9
  }
}

// Vỉa hè: chỉ ngoài lòng mọi đường, trong dải của đường có vỉa hè, gần nhà (≤ 60 m) và không đè lên nhà.
const houseMask = new Uint8Array(width * height)
const nearHouse = new Uint8Array(width * height)
{
  const NEAR = 60
  for (const b of layers.buildings) for (const poly of b.polygons) {
    const ring = poly[0]
    let bx0 = Infinity, bx1 = -Infinity, bz0 = Infinity, bz1 = -Infinity
    for (const [x, z] of ring) { bx0 = Math.min(bx0, x); bx1 = Math.max(bx1, x); bz0 = Math.min(bz0, z); bz1 = Math.max(bz1, z) }
    const c0 = Math.max(0, Math.floor((bx0 - NEAR - west) / RES)), c1 = Math.min(width - 1, Math.ceil((bx1 + NEAR - west) / RES))
    const r0 = Math.max(0, Math.floor((north - bz1 - NEAR) / RES)), r1 = Math.min(height - 1, Math.ceil((north - bz0 + NEAR) / RES))
    for (let row = r0; row <= r1; row++) {
      const pz = north - (row + 0.5) * RES
      for (let col = c0; col <= c1; col++) {
        const px = west + (col + 0.5) * RES
        const k = row * width + col
        nearHouse[k] = 1
        if (px < bx0 || px > bx1 || pz < bz0 || pz > bz1) continue
        let inside = false
        for (let a = 0, p = ring.length - 1; a < ring.length; p = a++) {
          const [xa, za] = ring[a], [xp, zp] = ring[p]
          if ((za > pz) !== (zp > pz) && px < ((xp - xa) * (pz - za)) / (zp - za) + xa) inside = !inside
        }
        if (inside) houseMask[k] = 1
      }
    }
  }
}
const side = new Float32Array(width * height)
for (let k = 0; k < width * height; k++) {
  // Trường có dấu của dải vỉa hè (âm = trên vỉa hè): giao của "ngoài lòng đường" và "trong dải".
  side[k] = nearHouse[k] && !houseMask[k] ? Math.max(-dist[k], swEdge[k]) : RANGE
}
for (let pass = 0; pass < 1; pass++) {
  const src = side.slice()
  for (let row = 1; row < height - 1; row++) for (let col = 1; col < width - 1; col++) {
    let sum = 0
    for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) sum += src[(row + dr) * width + col + dc]
    side[row * width + col] = sum / 9
  }
}
// Vùng nút giao (họa tiết): vạch tim/vạch mép dừng trước nút giao như đường thật, không vẽ nhoè bên trong nút.
// Nút = điểm chung của >= 2 đường xe chạy, hoặc đầu đường xe chạy nằm trên thân đường xe khác (ngã ba chữ T).
const VEH = layers.roads.filter((r) => r.kind !== 'path' && r.highway !== 'steps' && r.highway !== 'track')
const jmap = new Map()
const jkey = (x, z) => `${Math.round(x * 2)},${Math.round(z * 2)}`
VEH.forEach((r, ri) => r.points.forEach(([x, z]) => {
  const key = jkey(x, z)
  if (!jmap.has(key)) jmap.set(key, { x, z, roads: new Set(), half: 0 })
  const j = jmap.get(key); j.roads.add(ri); j.half = Math.max(j.half, (Number(r.width) || 3) / 2)
}))
const jpts = [...jmap.values()].filter((j) => j.roads.size >= 2)
for (const [ri, r] of VEH.entries()) for (const [x, z] of [r.points[0], r.points[r.points.length - 1]]) {
  if (jmap.get(jkey(x, z)).roads.size >= 2) continue
  for (const [oi, o] of VEH.entries()) {
    if (oi === ri) continue
    let hit = false
    for (let k = 0; k + 1 < o.points.length && !hit; k++) {
      const [ax, az] = o.points[k], [bx, bz] = o.points[k + 1]
      const dx = bx - ax, dz = bz - az, l = dx * dx + dz * dz
      const t = l > 0 ? Math.max(0, Math.min(1, ((x - ax) * dx + (z - az) * dz) / l)) : 0
      if (Math.hypot(x - ax - t * dx, z - az - t * dz) < (Number(o.width) || 3) / 2 + 0.5) hit = true
    }
    if (hit) { jpts.push({ x, z, half: Math.max((Number(r.width) || 3) / 2, (Number(o.width) || 3) / 2) }); break }
  }
}
const mark = new Float32Array(width * height).fill(1)
for (const j of jpts) {
  const R0 = j.half + 4.5, R1 = R0 + 3
  const c0 = Math.floor((j.x - R1 - west) / RES), c1 = Math.ceil((j.x + R1 - west) / RES)
  const r0 = Math.floor((north - j.z - R1) / RES), r1 = Math.ceil((north - j.z + R1) / RES)
  for (let row = Math.max(0, r0); row <= Math.min(height - 1, r1); row++) for (let col = Math.max(0, c0); col <= Math.min(width - 1, c1); col++) {
    const x = west + (col + 0.5) * RES, z = north - (row + 0.5) * RES
    const dd = Math.hypot(x - j.x, z - j.z)
    const v = Math.max(0, Math.min(1, (dd - R0) / (R1 - R0)))
    const k = row * width + col
    mark[k] = Math.min(mark[k], v)
  }
}
console.log(`Nút giao (dừng vạch kẻ): ${jpts.length}`)
const simg = new Uint8Array(width * height * 4)
let sideCells = 0
for (let k = 0; k < width * height; k++) {
  const v = Math.max(0, Math.min(255, Math.round((0.5 + side[k] / (2 * RANGE)) * 255)))
  simg[k * 4] = v; simg[k * 4 + 1] = Math.round(mark[k] * 255); simg[k * 4 + 2] = Math.max(0, Math.min(255, Math.round((0.5 + veh[k] / (2 * RANGE)) * 255))); simg[k * 4 + 3] = 255 // G = cho phép vạch kẻ (0 trong nút giao), B = khoảng cách tới mép đường xe chạy
  if (side[k] < 0) sideCells++
}
writePng(join(dataDir, 'sidewalks.png'), width, height, simg)
console.log(`Vỉa hè (họa tiết): ${sideCells} m² → sidewalks.png`)

const img = new Uint8Array(width * height * 4)
const byte = (v) => Math.max(0, Math.min(255, Math.round(v * 255)))
for (let k = 0; k < width * height; k++) {
  img[k * 4] = byte(0.5 + dist[k] / (2 * RANGE))
  img[k * 4 + 1] = byte(0.5 + centre[k] / 4)
  img[k * 4 + 2] = byte(phase[k])
  img[k * 4 + 3] = cls[k] * 32 + (two[k] ? 26 : 10)
}
writePng(join(dataDir, 'roads.png'), width, height, img)
// ---------- Cao độ mặt đường và san nền ----------
// Toàn mạng đường được giải chung thành MỘT mặt nền trơn (tools/grade-ground.py): không gập ghềnh dọc đường,
// không bậc ở ngã ba. Kết quả: ground_surface.f32 (mặt nền), focus_graded.f32 (lưới đất, hạ nhẹ dưới mặt đường),
// road_profiles.json (cao độ dọc tim đường). focus.f32 gốc giữ nguyên.
const linesFile = join(tmpdir(), `road-lines-${process.pid}.json`)
writeFileSync(linesFile, JSON.stringify(layers.roads.map((r) => ({ id: r.id, kind: r.kind, highway: r.highway, points: r.points, halves: r.halves, sidewalk: sidewalkWidth(r) }))))
execFileSync('python3', [join(dataDir, '..', 'tools', 'grade-ground.py'), linesFile], { stdio: 'inherit' })
const meta = { sidewalksFile: 'sidewalks.png', gradedFile: 'focus_graded.f32', surfaceFile: 'ground_surface.f32', profilesFile: 'road_profiles.json', west, north, resolution: RES, width, height, range: RANGE, classes: CLASSES, dashMeters: DASH, source: 'focus_layers.json roads (OSM, roads.json)' }
writeFileSync(join(dataDir, 'roads_tex.json'), JSON.stringify(meta, null, 1))
console.log(`Đã nướng ${layers.roads.length} đường → roads.png ${width}x${height} (${RES} m/điểm ảnh), loại: ${CLASSES.map((n, i) => `${n} ${counts[i]}`).join(', ')}`)
