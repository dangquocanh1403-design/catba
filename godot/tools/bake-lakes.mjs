// Mặt nước hồ/ao trong mảnh chi tiết 5 m (Xanh Island + thị trấn).
// Chạy từ thư mục gốc dự án, SAU bake-focus.mjs và bake-roads.mjs:
//   node godot/tools/bake-lakes.mjs
// Đầu vào: public/data/runtime-map/landcover.json (lớp water = polygon OSM natural=water, VERIFIED hình dạng),
//          godot/data/focus.json + focus_graded.f32 (mặt đất hiển thị).
// Đầu ra: godot/data/lakes.json. Mực nước ESTIMATED: OSM và DEM 30 m không có cao độ mặt hồ, nên lấy
// min(phân vị 10 % mặt đất trong hồ, phân vị 10 % mép hồ) - 0,3 m, không thấp hơn mực biển hiển thị.
// Hồ có mực nước bằng mực biển (hồ nước mặn nối biển) không cần tấm nước riêng: mặt biển hiện qua chỗ đáy hạ.
import fs from 'node:fs'
import path from 'node:path'

const root = process.cwd()
const SEA_LEVEL = -0.25
const BELOW = 0.3
const landcover = JSON.parse(fs.readFileSync(path.join(root, 'public/data/runtime-map/landcover.json'), 'utf8'))
const focus = JSON.parse(fs.readFileSync(path.join(root, 'godot/data/focus.json'), 'utf8'))
const gradedPath = path.join(root, 'godot/data/focus_graded.f32')
const heightPath = fs.existsSync(gradedPath) ? gradedPath : path.join(root, 'godot/data', focus.file)
const buf = fs.readFileSync(heightPath)
const h = new Float32Array(buf.buffer, buf.byteOffset, buf.byteLength / 4)
const { x0, zTop, step, nx, nz } = focus
const x1 = x0 + step * (nx - 1)
const zBottom = zTop - step * (nz - 1)

function inside(ring, x, z) {
  let c = false
  for (let a = 0, b = ring.length - 1; a < ring.length; b = a++) {
    const [xa, za] = ring[a]
    const [xb, zb] = ring[b]
    if ((za > z) !== (zb > z) && x < ((xb - xa) * (z - za)) / (zb - za) + xa) c = !c
  }
  return c
}
function heightAt(x, z) {
  const i = Math.round((x - x0) / step)
  const j = Math.round((zTop - z) / step)
  if (i < 0 || j < 0 || i >= nx || j >= nz) return NaN
  return h[j * nx + i]
}
function pct(values, p) {
  const v = values.filter((x) => Number.isFinite(x)).sort((a, b) => a - b)
  if (!v.length) return NaN
  return v[Math.min(v.length - 1, Math.floor((p / 100) * v.length))]
}

const lakes = []
landcover.classes.water.forEach((poly, index) => {
  const ring = poly[0].slice()
  const last = ring[ring.length - 1]
  if (ring.length > 1 && last[0] === ring[0][0] && last[1] === ring[0][1]) ring.pop()
  const xs = ring.map((p) => p[0])
  const zs = ring.map((p) => p[1])
  const bbox = [Math.min(...xs), Math.min(...zs), Math.max(...xs), Math.max(...zs)]
  // Chỉ hồ nằm trọn trong mảnh 5 m (ngoài mảnh đáy là lưới 30 m, chưa hạ được).
  if (bbox[0] < x0 + step || bbox[2] > x1 - step || bbox[1] < zBottom + step || bbox[3] > zTop - step) return
  const holes = poly.slice(1)
  const interior = []
  for (let z = Math.ceil(bbox[1] / step) * step; z <= bbox[3]; z += step) {
    for (let x = Math.ceil(bbox[0] / step) * step; x <= bbox[2]; x += step) {
      if (inside(ring, x, z) && !holes.some((hole) => inside(hole, x, z))) interior.push(heightAt(x, z))
    }
  }
  const edge = []
  for (let a = 0; a < ring.length; a++) {
    const [xa, za] = ring[a]
    const [xb, zb] = ring[(a + 1) % ring.length]
    const n = Math.max(1, Math.ceil(Math.hypot(xb - xa, zb - za) / 2.5))
    for (let k = 0; k < n; k++) edge.push(heightAt(xa + ((xb - xa) * k) / n, za + ((zb - za) * k) / n))
  }
  const ground = Math.min(pct(interior, 10), pct(edge, 10))
  if (!Number.isFinite(ground)) return
  const level = Math.max(SEA_LEVEL, Math.round((ground - BELOW) * 100) / 100)
  const area = Math.abs(ring.reduce((s, p, a) => { const q = ring[(a + 1) % ring.length]; return s + p[0] * q[1] - q[0] * p[1] }, 0)) / 2
  lakes.push({
    index,
    level,
    sea: level <= SEA_LEVEL + 0.05,
    area: Math.round(area),
    ring,
    holes,
  })
  console.log(`Hồ #${index}: ${Math.round(area)} m², mặt đất p10 ${ground.toFixed(2)} m -> mực nước ${level} m${level <= SEA_LEVEL + 0.05 ? ' (bằng mực biển, dùng mặt biển)' : ''}`)
})

fs.writeFileSync(path.join(root, 'godot/data/lakes.json'), JSON.stringify({
  status: 'Hình dạng VERIFIED (OSM natural=water qua landcover.json). Mực nước và độ sâu đáy ESTIMATED (không có số đo): mực = min(p10 mặt đất trong hồ, p10 mép hồ) - 0,3 m; đáy hạ 0,35 m ở mép, sâu dần tới ~1,6 m.',
  generator: 'godot/tools/bake-lakes.mjs',
  source: path.relative(root, heightPath).replaceAll('\\', '/'),
  seaLevel: SEA_LEVEL,
  lakes,
}))
console.log(`Ghi godot/data/lakes.json: ${lakes.length} hồ`)
