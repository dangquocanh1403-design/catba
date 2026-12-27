// Nướng mặt đất chi tiết 5 m cho khu Xanh Island + Cát Cò + thị trấn sang data/focus.f32.
// Dùng ĐÚNG hàm renderedGroundMeters() của bản web (HeightField.ts: san nền thị trấn TownGrading,
// chỉnh mép bờ CoastGrading, mặt cát Cát Cò CatCo) để hai bản có cùng cao độ, không viết lại thuật toán.
// Chạy từ thư mục gốc dự án:  node godot/tools/bake-focus.mjs   (cần node_modules của bản web: three, esbuild qua vite)
import { build } from 'esbuild'
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { dirname, join } from 'node:path'
import { tmpdir } from 'node:os'

const godotDir = join(dirname(fileURLToPath(import.meta.url)), '..')
const root = join(godotDir, '..')
const entry = `
import { loadWorldData } from './src/game/world/WorldData'
import { renderedGroundMeters } from './src/game/world/HeightField'
import { getTownPatch } from './src/game/world/TownGrading'
import { coastBounds } from './src/game/world/CoastGrading'
import { prepareBeaches, catCoSurface } from './src/game/world/CatCo'
export async function bake() {
  const world = await loadWorldData()
  const p = getTownPatch()
  if (!p) throw new Error('Không dựng được mảnh lưới 5 m (TownGrading).')
  const heights = new Float32Array(p.nx * p.nz)
  const sand = new Uint8Array(p.nx * p.nz) // 1 = mặt cát bãi Cát Cò (polygon OSM / ảnh vệ tinh)
  for (let j = 0; j < p.nz; j++) for (let i = 0; i < p.nx; i++) {
    const x = p.x0 + i * p.step, z = p.zTop - j * p.step
    const v = renderedGroundMeters(x, z)
    heights[j * p.nx + i] = v === null ? NaN : v
    if (catCoSurface(x, z) !== null) sand[j * p.nx + i] = 1
  }
  // Cạnh nào của polygon bãi là mép nước (đúng như bản web tính), để Godot đặt kè, ô dù.
  const beaches = prepareBeaches().map((b) => ({ id: b.beach.id, osm: b.beach.osm, label: b.beach.label, umbrella: b.beach.umbrella, polygon: b.ring, seaward: b.seaward }))
  // Ngoài khung chỉnh bờ Cát Cò: cắt mép đất theo đường bờ OSM của đảo chính (context.json boundary) thay cho
  // bậc thang 30 m của DEM. Chỉ đổi chỗ thấp (< LOW m): ngoài đường bờ -> biển; trong đường bờ mà DEM là biển -> đất 0 m.
  const LOW = 2.0
  const coast = coastBounds()
  const inCoastBox = (x, z) => coast && x >= coast[0] && x <= coast[1] && z >= coast[2] && z <= coast[3]
  let clipped = 0, filled = 0
  for (let j = 0; j < p.nz; j++) {
    const z = p.zTop - j * p.step
    const xs = []
    for (const ring of world.boundary) for (let a = 0, b = ring.length - 1; a < ring.length; b = a++) {
      const [xa, za] = ring[a], [xb, zb] = ring[b]
      if ((za > z) !== (zb > z)) xs.push(xa + (z - za) / (zb - za) * (xb - xa))
    }
    xs.sort((m, n) => m - n)
    for (let i = 0; i < p.nx; i++) {
      const x = p.x0 + i * p.step
      if (inCoastBox(x, z)) continue
      let inside = false
      for (const cx of xs) { if (cx > x) break; inside = !inside }
      const k = j * p.nx + i, v = heights[k]
      if (!inside && !Number.isNaN(v) && v < LOW) { heights[k] = NaN; clipped++ }
      else if (inside && Number.isNaN(v)) { heights[k] = 0; filled++ }
    }
  }
  return { x0: p.x0, zTop: p.zTop, step: p.step, nx: p.nx, nz: p.nz, heights, sand, beaches, clipped, filled }
}`
const outFile = join(tmpdir(), `bake-focus-${process.pid}.mjs`)
await build({ stdin: { contents: entry, resolveDir: root, loader: 'ts' }, bundle: true, format: 'esm', platform: 'node', outfile: outFile, logLevel: 'error', nodePaths: [join(root, 'node_modules'), ...(process.env.NODE_PATH ? [process.env.NODE_PATH] : [])] })

// fetch('/data/...') của bản web → đọc tệp trong public/.
globalThis.fetch = async (url) => {
  const path = join(root, 'public', String(url).replace(/^\//, ''))
  try {
    const buf = readFileSync(path)
    return { ok: true, status: 200, json: async () => JSON.parse(buf.toString('utf8')), arrayBuffer: async () => buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength) }
  } catch { return { ok: false, status: 404 } }
}
const { bake } = await import(pathToFileURL(outFile).href)
const r = await bake()
mkdirSync(join(godotDir, 'data'), { recursive: true })
writeFileSync(join(godotDir, 'data/focus.f32'), Buffer.from(r.heights.buffer))
writeFileSync(join(godotDir, 'data/focus_sand.u8'), Buffer.from(r.sand.buffer))
let land = 0
for (const v of r.heights) if (!Number.isNaN(v)) land++
writeFileSync(join(godotDir, 'data/focus.json'), JSON.stringify({
  file: 'focus.f32', sandFile: 'focus_sand.u8', beaches: r.beaches,
  beachNote: 'Polygon bãi Cát Cò (OSM; Cát Cò 2 vẽ từ ảnh Esri). seaward[i] = cạnh i giáp biển (CatCo.prepareBeaches). Mặt cát dốc 1:14 từ 0,15 m (ESTIMATED).',
  x0: r.x0, zTop: r.zTop, step: r.step, nx: r.nx, nz: r.nz,
  layout: 'float32 little-endian, hàng j từ Bắc xuống Nam, cột i từ Tây sang Đông; đỉnh (i,j) tại game x = x0 + i*step, z = zTop - j*step; NaN = biển',
  status: 'ESTIMATED: cao độ hiển thị từ DEM 30 m + san nền dọc đường OSM + chỉnh mép bờ theo đường bờ OSM/ảnh vệ tinh + mặt cát Cát Cò (dốc 1:14); ngoài khung Cát Cò, mép đất thấp (< 2 m) cắt theo đường bờ OSM đảo chính (context.json). Không phải số đo.',
  generator: 'godot/tools/bake-focus.mjs (gọi renderedGroundMeters của src/game/world/HeightField.ts)',
  generatedAt: new Date().toISOString(),
}, null, 1))
console.log(`Đã nướng mặt đất 5 m: ${r.nx}x${r.nz} đỉnh (${land} đỉnh đất; theo đường bờ OSM: ${r.clipped} đỉnh thành biển, ${r.filled} đỉnh thành đất), gốc x0=${r.x0.toFixed(1)} zTop=${r.zTop.toFixed(1)}`)
