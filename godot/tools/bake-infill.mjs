// Nhà TRANG TRÍ lấp đầy đất bằng trong thị trấn (KHÔNG phải dữ liệu thật).
// Người dùng muốn bớt nhà trên núi, tập trung nhà dưới đất bằng với mật độ cao hơn chút (2026-12-23).
// Vị trí, kích thước, số tầng của các nhà này đều là họa tiết sinh ngẫu nhiên có hạt cố định:
// dãy nhà ống dọc hai bên đường xe chạy, chỉ trên đất bằng thấp, gần nhà OSM có sẵn,
// tránh đường, vỉa hè, nhà OSM, hồ, bãi cát, quảng trường Xanh.
// Cũng ghi data/paved.png: nền bê tông/lát gạch TRANG TRÍ thay cỏ trên đất bằng trong thị trấn (yêu cầu người dùng 2026-12-24).
// Chạy sau bake-roads.mjs và bake-lakes.mjs: node godot/tools/bake-infill.mjs -> data/infill_houses.json, data/paved.png, data/paved.json
import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { dirname, join } from 'node:path'
import { writePng } from './png.mjs'

const dataDir = join(dirname(fileURLToPath(import.meta.url)), '..', 'data')
const layers = JSON.parse(readFileSync(join(dataDir, 'focus_layers.json'), 'utf8'))
// Nhà vẽ theo ảnh vệ tinh Esri (chỗ OSM chưa có) coi như nhà thật.
try { layers.buildings.push(...JSON.parse(readFileSync(join(dataDir, 'imagery_buildings.json'), 'utf8')).buildings) } catch {}
// Chợ Cát Bà, sân ba trường (tools/landmarks.py): nền lát, không phải cỏ.
try {
  const lm = JSON.parse(readFileSync(join(dataDir, 'landmarks.json'), 'utf8'))
  layers.buildings.push(...lm.sites.map((s) => ({ id: `site/${s.id}`, name: s.id, polygons: [[s.ring]] })))
} catch {}
const focus = JSON.parse(readFileSync(join(dataDir, 'focus.json'), 'utf8'))
const lakes = JSON.parse(readFileSync(join(dataDir, 'lakes.json'), 'utf8')).lakes
const gbuf = readFileSync(join(dataDir, 'focus_graded.f32'))
const ground = new Float32Array(gbuf.buffer, gbuf.byteOffset, gbuf.byteLength / 4)
const sand = readFileSync(join(dataDir, focus.sandFile))
const { x0, zTop, step, nx, nz } = focus
// Ảnh vệ tinh Sentinel-2 (tools/fetch-sentinel.py): NDVI 10 m, 255 = nước. Không có file thì dùng luật cũ.
let sat = null
try {
  const meta = JSON.parse(readFileSync(join(dataDir, 'sentinel_town.json'), 'utf8'))
  sat = { ...meta, data: readFileSync(join(dataDir, meta.file)) }
} catch { console.log('Không có data/sentinel_town.*: chạy python3 godot/tools/fetch-sentinel.py') }
// Trả về NDVI, 9 = nước, NaN = ngoài vùng ảnh.
function ndviAt(x, z) {
  if (!sat) return NaN
  const i = Math.floor((x - sat.west) / sat.resolution), j = Math.floor((sat.north - z) / sat.resolution)
  if (i < 0 || j < 0 || i >= sat.width || j >= sat.height) return NaN
  const v = sat.data[j * sat.width + i]
  return v === 255 ? 9 : v / 127 - 1
}
const BUILT_NDVI = 0.33 // dưới ngưỡng = bê tông/mái nhà/đất trống trên ảnh vệ tinh (ESTIMATED)

// ---- Ngưỡng (họa tiết, chỉnh được) ----
const MAX_GROUND = 9.0 // m: chỉ đất thấp
const MAX_RELIEF = 1.6 // m: chênh cao mặt đất trong một lô (đất bằng)
const NEAR_OSM = 90 // m: chỉ trong thị trấn (gần nhà OSM trên đất bằng)
const ROADS_FOR_HOUSES = new Set(['primary', 'secondary', 'tertiary', 'primary_link', 'secondary_link', 'tertiary_link',
  'residential', 'unclassified', 'living_street', 'service'])
const SIDEWALK_ROADS = new Set(['primary', 'secondary', 'tertiary', 'primary_link', 'secondary_link', 'tertiary_link',
  'residential', 'unclassified', 'living_street'])
const MAIN = new Set(['primary', 'secondary', 'tertiary', 'primary_link', 'secondary_link', 'tertiary_link'])

// ---- Lưới chiếm chỗ 1 m ----
const W = 1, west = -760, north = 330, cols = 1950, rows = 1900 // nhà trang trí chỉ tính tới z = 330
const occ = new Uint8Array(cols * rows) // 1 = cấm
const ci = (x) => Math.floor((x - west) / W)
const cj = (z) => Math.floor((north - z) / W)

function groundAt(x, z) {
  const fi = (x - x0) / step, fj = (zTop - z) / step
  const i = Math.round(fi), j = Math.round(fj)
  if (i < 0 || j < 0 || i >= nx || j >= nz) return NaN
  return ground[j * nx + i]
}
function sandAt(x, z) {
  const i = Math.round((x - x0) / step), j = Math.round((zTop - z) / step)
  if (i < 0 || j < 0 || i >= nx || j >= nz) return 0
  return sand[j * nx + i]
}

function fillPoly(ring, grow, val = 1) {
  let minx = Infinity, maxx = -Infinity, minz = Infinity, maxz = -Infinity
  for (const [x, z] of ring) { minx = Math.min(minx, x); maxx = Math.max(maxx, x); minz = Math.min(minz, z); maxz = Math.max(maxz, z) }
  for (let j = Math.max(0, cj(maxz + grow)); j <= Math.min(rows - 1, cj(minz - grow)); j++) {
    for (let i = Math.max(0, ci(minx - grow)); i <= Math.min(cols - 1, ci(maxx + grow)); i++) {
      const x = west + (i + 0.5) * W, z = north - (j + 0.5) * W
      if (inside(ring, x, z) || (grow > 0 && distRing(ring, x, z) < grow)) occ[j * cols + i] = val
    }
  }
}
function inside(ring, x, z) {
  let c = false
  for (let a = 0, b = ring.length - 1; a < ring.length; b = a++) {
    const [xa, za] = ring[a], [xb, zb] = ring[b]
    if ((za > z) !== (zb > z) && x < ((xb - xa) * (z - za)) / (zb - za) + xa) c = !c
  }
  return c
}
function segDist(x, z, ax, az, bx, bz) {
  const dx = bx - ax, dz = bz - az, l = dx * dx + dz * dz
  const t = l > 0 ? Math.max(0, Math.min(1, ((x - ax) * dx + (z - az) * dz) / l)) : 0
  return Math.hypot(x - ax - t * dx, z - az - t * dz)
}
function distRing(ring, x, z) {
  let d = Infinity
  for (let a = 0, b = ring.length - 1; a < ring.length; b = a++) d = Math.min(d, segDist(x, z, ring[a][0], ring[a][1], ring[b][0], ring[b][1]))
  return d
}
function fillLine(pts, half) {
  for (let k = 0; k + 1 < pts.length; k++) {
    const [ax, az] = pts[k], [bx, bz] = pts[k + 1]
    for (let j = Math.max(0, cj(Math.max(az, bz) + half)); j <= Math.min(rows - 1, cj(Math.min(az, bz) - half)); j++) {
      for (let i = Math.max(0, ci(Math.min(ax, bx) - half)); i <= Math.min(cols - 1, ci(Math.max(ax, bx) + half)); i++) {
        if (segDist(west + (i + 0.5) * W, north - (j + 0.5) * W, ax, az, bx, bz) < half) occ[j * cols + i] = 1
      }
    }
  }
}

const sidewalkW = (r) => (SIDEWALK_ROADS.has(r.highway) ? (MAIN.has(r.highway) ? 2.0 : 1.5) : 0)
const halfRoad = (r) => (Number(r.width) || 3) / 2

// Hình đường hiển thị được làm mượt (cắt góc ≤ 3 m) nên chừa thêm lề 1,6 m.
for (const r of layers.roads) fillLine(r.points, halfRoad(r) + sidewalkW(r) + 1.6)
for (const b of layers.buildings) for (const poly of b.polygons) fillPoly(poly[0], 1.2)
for (const l of lakes) fillPoly(l.ring, 16) // bờ hồ để trống (lối dạo ven hồ)
for (const w of layers.beachWalk?.ways ?? []) if (w.points) fillLine(w.points, 3)
const sq = layers.xanhSquare
for (const key of Object.keys(sq)) {
  const v = sq[key]
  if (v && Array.isArray(v.polygon)) fillPoly(v.polygon, 6)
}

// Nhà OSM trên đất bằng (để biết đâu là thị trấn)
const town = new Uint8Array(Math.ceil(cols / 10) * Math.ceil(rows / 10))
const tcols = Math.ceil(cols / 10)
for (const b of layers.buildings) {
  const ring = b.polygons[0][0]
  let cx = 0, cz = 0
  for (const [x, z] of ring) { cx += x; cz += z }
  cx /= ring.length; cz /= ring.length
  const h = groundAt(cx, cz)
  if (!(h < MAX_GROUND + 4)) continue
  const R = Math.ceil(NEAR_OSM / 10)
  const ti = Math.floor(ci(cx) / 10), tj = Math.floor(cj(cz) / 10)
  for (let dj = -R; dj <= R; dj++) for (let di = -R; di <= R; di++) {
    if (di * di + dj * dj > R * R) continue
    const a = ti + di, b2 = tj + dj
    if (a >= 0 && b2 >= 0 && a < tcols && b2 < Math.ceil(rows / 10)) town[b2 * tcols + a] = 1
  }
}
const inTown = (x, z) => {
  const i = ci(x), j = cj(z)
  if (i < 0 || j < 0 || i >= cols || j >= rows) return false
  return town[Math.floor(j / 10) * tcols + Math.floor(i / 10)] === 1
}

// Ngẫu nhiên có hạt cố định
let seed = 20261223
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296)

const why = {}
function lotFree(c) { const r = lotFree0(c); why[r] = (why[r] || 0) + 1; return r === "ok" }
function lotFree0(c) {
  let minx = Infinity, maxx = -Infinity, minz = Infinity, maxz = -Infinity
  for (const [x, z] of c) { minx = Math.min(minx, x); maxx = Math.max(maxx, x); minz = Math.min(minz, z); maxz = Math.max(maxz, z) }
  for (let j = cj(maxz); j <= cj(minz); j++) for (let i = ci(minx); i <= ci(maxx); i++) {
    if (i < 0 || j < 0 || i >= cols || j >= rows) return 'edge'
    const x = west + (i + 0.5) * W, z = north - (j + 0.5) * W
    if (inside(c, x, z) && occ[j * cols + i]) return 'occ'
  }
  let lo = Infinity, hi = -Infinity
  const probes = [...c, [(c[0][0] + c[2][0]) / 2, (c[0][1] + c[2][1]) / 2]]
  for (const [x, z] of probes) {
    const h = groundAt(x, z)
    if (!(h > 0.4)) return 'low'
    if (h > MAX_GROUND) return 'high'
    if (sandAt(x, z)) return 'sand'
    lo = Math.min(lo, h); hi = Math.max(hi, h)
  }
  if (hi - lo > MAX_RELIEF) return 'relief'
  // Theo ảnh vệ tinh: chỉ đặt nhà trang trí nơi ảnh cho thấy đã xây dựng/đất trống, không đè lên cây xanh.
  const nd = ndviAt(probes[4][0], probes[4][1])
  if (nd === 9 || nd > 0.42) return 'green'
  return 'ok'
}

function house(c, floors, type) {
  const r2 = c.map(([x, z]) => [+x.toFixed(2), +z.toFixed(2)])
  return {
    id: `deco/${out.length}`,
    name: null,
    category: 'decorative',
    buildingType: type,
    tourism: null, amenity: null, levels: null,
    heightMeters: +(floors * 3.1).toFixed(1),
    roofType: null, roofMaterial: null, facadeColor: null,
    geometryStatus: 'DECORATIVE', heightStatus: 'DECORATIVE',
    sources: ['bake-infill.mjs (họa tiết, không phải dữ liệu)'],
    polygons: [[[...r2, r2[0]]]],
  }
}

const out = []
for (const r of layers.roads) {
  if (!ROADS_FOR_HOUSES.has(r.highway)) continue
  const front = halfRoad(r) + sidewalkW(r) + 1.7
  const pts = r.points
  for (const side of [1, -1]) {
    let carry = rnd() * 3
    for (let k = 0; k + 1 < pts.length; k++) {
      const [ax, az] = pts[k], [bx, bz] = pts[k + 1]
      const len = Math.hypot(bx - ax, bz - az)
      if (len < 6) { carry = 0; continue }
      const ux = (bx - ax) / len, uz = (bz - az) / len
      const nxv = -uz * side, nzv = ux * side // pháp tuyến về phía lô
      let s = carry + 3 // chừa đầu đoạn (gần nút giao)
      while (s < len - 3) {
        const w = 4 + Math.floor(rnd() * 3) // 4..6 m mặt tiền
        let d = 9 + rnd() * 6 // 9..15 m sâu
        if (s + w > len - 3) break
        const px = ax + ux * s, pz = az + uz * s
        const lot = (dd) => [
          [px + nxv * front, pz + nzv * front],
          [px + ux * w + nxv * front, pz + uz * w + nzv * front],
          [px + ux * w + nxv * (front + dd), pz + uz * w + nzv * (front + dd)],
          [px + nxv * (front + dd), pz + nzv * (front + dd)],
        ]
        let c = lot(d)
        if (!lotFree(c)) { d = 6.5; c = lot(d) } // lô nông hơn khi phía sau vướng
        const mid = [(c[0][0] + c[2][0]) / 2, (c[0][1] + c[2][1]) / 2]
        if (inTown(mid[0], mid[1]) && lotFree(c) && rnd() < 0.85) {
          fillPoly(c, 0.3)
          const floors = [2, 3, 3, 3, 4, 4][Math.floor(rnd() * 6)]
          out.push(house(c, floors, rnd() < 0.3 ? 'commercial' : 'house'))
          // Dãy sau (cách hẻm 2,5 m), thấp hơn: tăng mật độ ở đất bằng.
          const f2 = front + d + 2.5, d2 = 8 + rnd() * 4
          const c2 = [
            [px + nxv * f2, pz + nzv * f2],
            [px + ux * w + nxv * f2, pz + uz * w + nzv * f2],
            [px + ux * w + nxv * (f2 + d2), pz + uz * w + nzv * (f2 + d2)],
            [px + nxv * (f2 + d2), pz + nzv * (f2 + d2)],
          ]
          const mid2 = [(c2[0][0] + c2[2][0]) / 2, (c2[0][1] + c2[2][1]) / 2]
          if (rnd() < 0.7 && inTown(mid2[0], mid2[1]) && lotFree(c2)) {
            fillPoly(c2, 0.3)
            out.push(house(c2, [2, 2, 3][Math.floor(rnd() * 3)], 'house'))
          }
          s += w + (rnd() < 0.25 ? 1 + rnd() * 2 : 0.2)
        } else {
          s += 2
        }
      }
      carry = 0
    }
  }
}

writeFileSync(join(dataDir, 'infill_houses.json'), JSON.stringify({
  status: 'DECORATIVE: nhà lấp đầy sinh tự động, KHÔNG phải dữ liệu thật (vị trí, kích thước, số tầng đều là họa tiết)',
  generator: 'godot/tools/bake-infill.mjs',
  rules: { MAX_GROUND, MAX_RELIEF, NEAR_OSM },
  buildings: out,
}))
console.log(JSON.stringify(why))
console.log(`Nhà trang trí trên đất bằng: ${out.length}`)

// ================= Nền bê tông (TRANG TRÍ, không phải dữ liệu) =================
// Ô 2 m. Lát theo ảnh vệ tinh Sentinel-2: nơi NDVI thấp (không có cây) hoặc trong 10 m quanh nhà đang hiển thị,
// đất ≤ 12 m, dốc ít. Ngoài vùng ảnh: trong 40 m quanh nhà, hoặc đất lấn biển < 3 m gần đường.
// Không lát: hồ (+3 m), bãi cát, vườn quảng trường Xanh. Cỏ/rừng/bãi biển theo lớp phủ OSM do shader giữ lại.
const PR = 2, PW = 1004, PH = 1296, PWEST = -828, PNORTH = 1032
const pidx = (x, z) => [Math.floor((x - PWEST) / PR), Math.floor((PNORTH - z) / PR)]
function isHillside(b) {
  if (b.name) return false
  const ring = b.polygons[0][0]
  let cx = 0, cz = 0
  for (const [x, z] of ring) { cx += x; cz += z }
  cx /= ring.length; cz /= ring.length
  const h = groundAt(cx, cz)
  if (h > 30) return true
  if (!(h > 15)) return false
  const sx = Math.abs(groundAt(cx + 10, cz) - groundAt(cx - 10, cz))
  const sz = Math.abs(groundAt(cx, cz + 10) - groundAt(cx, cz - 10))
  return Math.max(sx, sz) / 20 > 0.45
}
const INF = 1e9
const dB = new Float32Array(PW * PH).fill(INF)
const dR = new Float32Array(PW * PH).fill(INF)
function seedPoly(ring, arr) {
  let minx = Infinity, maxx = -Infinity, minz = Infinity, maxz = -Infinity
  for (const [x, z] of ring) { minx = Math.min(minx, x); maxx = Math.max(maxx, x); minz = Math.min(minz, z); maxz = Math.max(maxz, z) }
  const [i0, j0] = pidx(minx, maxz), [i1, j1] = pidx(maxx, minz)
  for (let j = Math.max(0, j0); j <= Math.min(PH - 1, j1); j++) for (let i = Math.max(0, i0); i <= Math.min(PW - 1, i1); i++) {
    const x = PWEST + (i + 0.5) * PR, z = PNORTH - (j + 0.5) * PR
    if (inside(ring, x, z) || distRing(ring, x, z) < PR) arr[j * PW + i] = 0
  }
}
// Nhà OSM ẩn khi hiển thị: trên sườn núi VÀ ảnh vệ tinh tại đó là cây xanh (NDVI > 0,45).
// Nhà trên núi mà ảnh vệ tinh thấy rõ đã xây dựng thì giữ (luật người dùng: dựa vào ảnh vệ tinh).
function centroid(b) {
  const ring = b.polygons[0][0]
  let cx = 0, cz = 0
  for (const [x, z] of ring) { cx += x; cz += z }
  return [cx / ring.length, cz / ring.length]
}
const hiddenIds = []
// Danh sách đã chốt (hidden_lock.json): đất dưới nhà đổi theo danh sách này nên tính lại mỗi lần sẽ không hội tụ.
let lock = null
try { lock = new Set(JSON.parse(readFileSync(join(dataDir, 'hidden_lock.json'), 'utf8')).show) } catch {}
let shownOsm = 0
// Tổ dân phố 3 (tools/tdp3.py): lát sát quanh từng nhà ~4 m, phần vườn cây phía sau giữ nguyên như ảnh.
let near3 = [], lanes3 = [], green3 = null
try {
  const t = JSON.parse(readFileSync(join(dataDir, 'tdp3.json'), 'utf8'))
  near3 = t.houses
  lanes3 = Object.values(t.lanes)
  const here3 = dirname(fileURLToPath(import.meta.url))
  green3 = { ...JSON.parse(readFileSync(join(here3, 'tdp3_green.json'), 'utf8')), data: readFileSync(join(here3, 'tdp3_green.u8')) }
} catch {}
// Vườn cây giữa các nhà theo ảnh vệ tinh: để đất trồng, không đổ bê tông.
function greenAt(x, z) {
  if (!green3) return false
  const i = Math.floor(x - green3.west), j = Math.floor(green3.north - z)
  return i >= 0 && j >= 0 && i < green3.cols && j < green3.rows && green3.data[j * green3.cols + i] === 1
}
for (const b of layers.buildings) {
  if (lock) {
    if (lock.has(b.id)) { hiddenIds.push(b.id); continue }
  } else if (isHillside(b)) {
    const nd = ndviAt(...centroid(b))
    if (Number.isNaN(nd) || nd > 0.45) { hiddenIds.push(b.id); continue }
  }
  shownOsm++
  for (const poly of b.polygons) seedPoly(poly[0], dB)
}
writeFileSync(join(dataDir, 'hidden_buildings.json'), JSON.stringify({
  status: 'Chỉ ẩn khi HIỂN THỊ, dữ liệu OSM giữ nguyên',
  rule: 'không tên, mặt đất > 30 m hoặc > 15 m và dốc > 0,45, và ảnh Sentinel-2 2026-10-13 tại tâm nhà là cây xanh (NDVI > 0,45)',
  ids: hiddenIds,
}))
console.log(`Nhà OSM ẩn (trên núi + ảnh vệ tinh là cây): ${hiddenIds.length}`)
// Nhà trang trí tắt mặc định (main.gd --infill) nên không lát quanh chúng.
const VEHICLE = new Set([...ROADS_FOR_HOUSES])
for (const r of layers.roads) {
  if (!VEHICLE.has(r.highway)) continue
  const pts = r.points
  for (let k = 0; k + 1 < pts.length; k++) {
    const [ax, az] = pts[k], [bx, bz] = pts[k + 1]
    const n = Math.ceil(Math.hypot(bx - ax, bz - az) / 1)
    for (let t = 0; t <= n; t++) {
      const [i, j] = pidx(ax + (bx - ax) * t / n, az + (bz - az) * t / n)
      if (i >= 0 && j >= 0 && i < PW && j < PH) dR[j * PW + i] = 0
    }
  }
}
function chamfer(d) {
  const a = PR, c = PR * Math.SQRT2
  for (let j = 0; j < PH; j++) for (let i = 0; i < PW; i++) {
    const k = j * PW + i
    let v = d[k]
    if (i > 0) v = Math.min(v, d[k - 1] + a)
    if (j > 0) {
      v = Math.min(v, d[k - PW] + a)
      if (i > 0) v = Math.min(v, d[k - PW - 1] + c)
      if (i < PW - 1) v = Math.min(v, d[k - PW + 1] + c)
    }
    d[k] = v
  }
  for (let j = PH - 1; j >= 0; j--) for (let i = PW - 1; i >= 0; i--) {
    const k = j * PW + i
    let v = d[k]
    if (i < PW - 1) v = Math.min(v, d[k + 1] + a)
    if (j < PH - 1) {
      v = Math.min(v, d[k + PW] + a)
      if (i < PW - 1) v = Math.min(v, d[k + PW + 1] + c)
      if (i > 0) v = Math.min(v, d[k + PW - 1] + c)
    }
    d[k] = v
  }
}
chamfer(dB); chamfer(dR)
const dH = new Float32Array(PW * PH).fill(1e6)
for (const h of near3) seedPoly(h.ring, dH)
chamfer(dH)
const dL = new Float32Array(PW * PH).fill(1e6) // cách tim ngõ trừ nửa bề rộng
for (const l of lanes3) {
  const hw = l[l.length - 1]
  for (let k = 0; k + 2 < l.length; k++) {
    const [ax, az] = l[k], [bx, bz] = l[k + 1], n = Math.ceil(Math.hypot(bx - ax, bz - az) * 2)
    for (let t = 0; t <= n; t++) {
      const [i, j] = pidx(ax + (bx - ax) * t / n, az + (bz - az) * t / n)
      if (i >= 0 && j >= 0 && i < PW && j < PH) dL[j * PW + i] = Math.min(dL[j * PW + i], -hw)
    }
  }
}
chamfer(dL)
const noPave = new Uint8Array(PW * PH)
function markNo(ring, grow) {
  let minx = Infinity, maxx = -Infinity, minz = Infinity, maxz = -Infinity
  for (const [x, z] of ring) { minx = Math.min(minx, x); maxx = Math.max(maxx, x); minz = Math.min(minz, z); maxz = Math.max(maxz, z) }
  const [i0, j0] = pidx(minx - grow, maxz + grow), [i1, j1] = pidx(maxx + grow, minz - grow)
  for (let j = Math.max(0, j0); j <= Math.min(PH - 1, j1); j++) for (let i = Math.max(0, i0); i <= Math.min(PW - 1, i1); i++) {
    const x = PWEST + (i + 0.5) * PR, z = PNORTH - (j + 0.5) * PR
    if (inside(ring, x, z) || (grow > 0 && distRing(ring, x, z) < grow)) noPave[j * PW + i] = 1
  }
}
for (const l of lakes) markNo(l.ring, 3)
if (sq.garden && Array.isArray(sq.garden.polygon)) markNo(sq.garden.polygon, 0)
let m = new Float32Array(PW * PH)
let f = new Float32Array(PW * PH) // lát bắt buộc: 12 m quanh mọi nhà đang hiển thị + lòng phố giữa các nhà
let pavedCells = 0
for (let j = 0; j < PH; j++) for (let i = 0; i < PW; i++) {
  const k = j * PW + i
  if (noPave[k]) continue
  const x = PWEST + (i + 0.5) * PR, z = PNORTH - (j + 0.5) * PR
  const h = groundAt(x, z)
  const nd0 = ndviAt(x, z)
  if (dH[k] < 30 && dH[k] > 1.3 && dL[k] > 0.9 && greenAt(x, z)) continue
  // Người dùng 2026-12-24: không nhà nào đứng trên cỏ (thời hiện đại) -> sân bê tông quanh mọi nhà, cả trên dốc.
  if (nd0 !== 9 && !sandAt(x, z) && !(h < -0.2) && (dB[k] <= 8 || dH[k] <= 3.6 || (dB[k] <= 30 && dR[k] <= 9))) f[k] = 1
  if (!(h > -0.2) || h > (z > 297 ? 45 : 12) || sandAt(x, z)) continue // thung lũng Hà Sen cao 14-30 m
  const sx = Math.abs(groundAt(x + 5, z) - groundAt(x - 5, z)), sz = Math.abs(groundAt(x, z + 5) - groundAt(x, z - 5))
  const sl = Math.max(sx, sz) / 10
  if (!(sl < 0.25)) continue
  const nd = ndviAt(x, z)
  let pave
  if (Number.isNaN(nd)) pave = sl < 0.16 && (dB[k] <= 40 || (h < 3 && dR[k] <= 60)) // ngoài vùng ảnh: luật cũ
  else if (nd === 9) pave = false
  // Ảnh vệ tinh không có cây (bê tông, mái, đất san lấp) hoặc sát chân nhà đang hiển thị.
  else pave = (nd < BUILT_NDVI && (z < 297 || dB[k] <= 40)) || // bắc Hà Sen: bãi đất trống chưa có nhà thì để nguyên
    (dB[k] <= 10 && sl < 0.16)
  if (pave) { m[k] = 1; pavedCells++ }
}
function blur(src) {
  let m = src
  for (let pass = 0; pass < 2; pass++) {
    const n2 = new Float32Array(PW * PH)
    for (let j = 0; j < PH; j++) for (let i = 0; i < PW; i++) {
      let s = 0, c = 0
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
        const a = i + di, b2 = j + dj
        if (a < 0 || b2 < 0 || a >= PW || b2 >= PH) continue
        s += m[b2 * PW + a]; c++
      }
      n2[j * PW + i] = s / c
    }
    m = n2
  }
  return m
}
m = blur(m); f = blur(f)
const rgba = new Uint8Array(PW * PH * 4)
for (let k = 0; k < PW * PH; k++) { rgba[k * 4] = Math.round(m[k] * 255); rgba[k * 4 + 1] = Math.round(f[k] * 255); rgba[k * 4 + 2] = dH[k] < 28 || dL[k] < 24 ? 255 : 0; rgba[k * 4 + 3] = 255 }
writePng(join(dataDir, 'paved.png'), PW, PH, rgba)
writeFileSync(join(dataDir, 'paved.json'), JSON.stringify({
  status: 'DECORATIVE: nền bê tông/lát gạch thay cỏ trên đất bằng trong thị trấn, KHÔNG phải dữ liệu thật',
  generator: 'godot/tools/bake-infill.mjs', file: 'paved.png', west: PWEST, north: PNORTH, channels: 'R = lát theo ảnh vệ tinh (NDVI thấp), G = lát bắt buộc quanh nhà/đường phố (mọi độ dốc), B = xóm trong ngõ (xi măng)', resolution: PR, width: PW, height: PH,
}, null, 1))
console.log(`Nền bê tông trang trí: ${(pavedCells * PR * PR / 1e4).toFixed(1)} ha (nhà OSM hiển thị ${shownOsm})`)
