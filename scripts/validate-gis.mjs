#!/usr/bin/env node
/**
 * Bộ kiểm tra tự động GIS — Xanh Island (yêu cầu mục 5 trong CONTEXT.md)
 *
 * Chạy:   npm run gis:validate
 * Cờ:     --out=<thư mục>   (mặc định: qa/reports)
 *         --json            (chỉ in JSON ra stdout)
 *
 * Mã thoát: 0 nếu không có FAIL/BLOCKED; 1 nếu có.
 *
 * Trạng thái từng test:
 *   PASS    đạt
 *   WARN    cần xem xét nhưng không chặn
 *   FAIL    vi phạm yêu cầu
 *   BLOCKED thiếu dữ liệu đầu vào để kiểm tra (ví dụ chưa có điểm kiểm tra độc lập)
 *   SKIP    không chạy được trong môi trường này
 *
 * Nguyên tắc: script KHÔNG sửa dữ liệu, chỉ đọc và báo cáo. Không tự đặt con số
 * chính xác giả tạo; ngưỡng nằm trong TOL bên dưới để người dùng tự quyết định.
 */
import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath, pathToFileURL } from 'node:url'
import path from 'node:path'
import { RAD, lonLatToUtm48, utm48ToLonLat, gridScaleFactor } from './lib/geo.mjs'

const ROOT = fileURLToPath(new URL('..', import.meta.url))
const P = (...parts) => path.join(ROOT, ...parts)
const args = Object.fromEntries(process.argv.slice(2).map((a) => {
  const [k, v] = a.replace(/^--/, '').split('=')
  return [k, v ?? true]
}))
const OUT_DIR = args.out ? path.resolve(String(args.out)) : P('qa', 'reports')

/* ------------------------------------------------------------------ */
/* Cấu hình: yêu cầu của dự án và ngưỡng                                */
/* ------------------------------------------------------------------ */

/** Quy định trong CONTEXT.md mục 3.3 và 7 (điểm gốc duy nhất, tỷ lệ 1:1). */
const SPEC = {
  originLonLat: [107.0475, 20.7275],
  originUtm48: [713212.3122, 2293338.5180],
  worldUnitsPerMeter: 1,
  originToleranceM: 0.01,
}

const TOL = {
  roundTripM: 0.001,          // 1 mm (CONTEXT.md mục 2.3)
  scaleRelErr: 1e-9,          // tỷ lệ khoảng cách GIS ↔ game
  angleDeg: 1e-6,             // méo góc footprint
  declaredAreaRel: 0.05,      // lệch diện tích khai báo vs tính lại
  overlapRatio: 0.01,         // chồng lấn / diện tích nhỏ hơn
  overlapMinM2: 0.5,
  roadInBuildingM: 0.5,       // đoạn đường nằm trong footprint
  nodeSnapM: 0.5,             // ngưỡng coi hai điểm là cùng nút giao
  gridScaleDeviation: 0.0005, // CONTEXT.md: biến dạng UTM < 0.05%
  checkpointM: 3.0,           // sai lệch tối đa điểm kiểm tra độc lập (m) — chỉnh theo độ chính xác nguồn
  minCheckpoints: 6,          // CONTEXT.md bước 1: tối thiểu 6 điểm
  duplicateCentroidM: 0.5,
  duplicateOverlap: 0.9,
}

const LAYER_NAMES = ['boundary', 'coastline', 'roads', 'buildings', 'parks', 'beaches', 'plan-blocks', 'landmarks']
const PROJECT_LAYERS = ['parks', 'beaches', 'plan-blocks', 'landmarks'] // phải nằm trong ranh giới dự án
const POLYGON_LAYERS = ['buildings', 'parks', 'beaches', 'plan-blocks']
const STATUSES = ['VERIFIED', 'ESTIMATED', 'UNKNOWN']

/* ------------------------------------------------------------------ */
/* Đọc dữ liệu                                                          */
/* ------------------------------------------------------------------ */

const readJson = async (file) => JSON.parse(await readFile(file, 'utf8'))
const readText = (file) => readFile(file, 'utf8')
const processedDir = P('public', 'geodata', 'processed', 'xanh-island')

const layers = {}
for (const name of LAYER_NAMES) {
  layers[name] = (await readJson(path.join(processedDir, `${name}.geojson`))).features
}

/* ------------------------------------------------------------------ */
/* Phép chiếu độc lập: Krüger n-series (khác công thức Redfearn trong   */
/* src/game/mapConfig.ts nên có thể đối chiếu chéo)                     */
/* ------------------------------------------------------------------ */

/* ------------------------------------------------------------------ */
/* Hình học                                                             */
/* ------------------------------------------------------------------ */

const dist = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1])
const orient = (a, b, c) => (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])

function ringArea(ring) {
  // Tính theo tọa độ cục bộ (trừ đỉnh đầu) để tránh sai số làm tròn khi tọa độ UTM rất lớn.
  const [ox, oy] = ring[0]
  let s = 0
  for (let i = 0; i < ring.length - 1; i++) s += (ring[i][0] - ox) * (ring[i + 1][1] - oy) - (ring[i + 1][0] - ox) * (ring[i][1] - oy)
  return Math.abs(s / 2)
}
function ringPerimeter(ring) {
  let s = 0
  for (let i = 0; i < ring.length - 1; i++) s += dist(ring[i], ring[i + 1])
  return s
}
function ringCentroid(ring) {
  const [ox, oy] = ring[0]
  let a = 0, cx = 0, cy = 0
  for (let i = 0; i < ring.length - 1; i++) {
    const x0 = ring[i][0] - ox, y0 = ring[i][1] - oy, x1 = ring[i + 1][0] - ox, y1 = ring[i + 1][1] - oy
    const f = x0 * y1 - x1 * y0
    a += f; cx += (x0 + x1) * f; cy += (y0 + y1) * f
  }
  return Math.abs(a) < 1e-12 ? ring[0] : [ox + cx / (3 * a), oy + cy / (3 * a)]
}
function interiorAngles(ring) {
  const pts = ring.slice(0, -1), n = pts.length, out = []
  for (let i = 0; i < n; i++) {
    const p = pts[(i + n - 1) % n], c = pts[i], q = pts[(i + 1) % n]
    const a1 = Math.atan2(p[1] - c[1], p[0] - c[0]), a2 = Math.atan2(q[1] - c[1], q[0] - c[0])
    let d = Math.abs(a1 - a2); if (d > Math.PI) d = 2 * Math.PI - d
    out.push(d / RAD)
  }
  return out
}
function bboxOf(points) {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity
  for (const [x, y] of points) { if (x < x0) x0 = x; if (y < y0) y0 = y; if (x > x1) x1 = x; if (y > y1) y1 = y }
  return [x0, y0, x1, y1]
}
const bboxOverlap = (a, b) => a[0] <= b[2] && b[0] <= a[2] && a[1] <= b[3] && b[1] <= a[3]

function pointInRing(pt, ring) {
  let inside = false
  for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    const a = ring[i], b = ring[j]
    if ((a[1] > pt[1]) !== (b[1] > pt[1]) && pt[0] < (b[0] - a[0]) * (pt[1] - a[1]) / (b[1] - a[1]) + a[0]) inside = !inside
  }
  return inside
}
function distPointSegment(p, a, b) {
  const dx = b[0] - a[0], dy = b[1] - a[1], l2 = dx * dx + dy * dy
  const t = l2 === 0 ? 0 : Math.max(0, Math.min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / l2))
  return Math.hypot(p[0] - (a[0] + t * dx), p[1] - (a[1] + t * dy))
}
function distToRing(p, ring) {
  let d = Infinity
  for (let i = 0; i < ring.length - 1; i++) d = Math.min(d, distPointSegment(p, ring[i], ring[i + 1]))
  return d
}
/** Điểm nằm trong vùng (coi điểm sát biên ≤ eps là nằm trong). */
const insideOrOn = (p, ring, eps = 0.01) => pointInRing(p, ring) || distToRing(p, ring) <= eps
/** Điểm nằm hẳn bên trong (cách biên > eps). */
const strictlyInside = (p, ring, eps = 0.01) => pointInRing(p, ring) && distToRing(p, ring) > eps

/** Hai đoạn cắt nhau tại điểm nằm trong cả hai (không tính chạm đầu mút). */
function properCross(a, b, c, d) {
  const o1 = orient(a, b, c), o2 = orient(a, b, d), o3 = orient(c, d, a), o4 = orient(c, d, b)
  return o1 * o2 < 0 && o3 * o4 < 0
}
function segIntersectionT(a, b, c, d) {
  const r = [b[0] - a[0], b[1] - a[1]], s = [d[0] - c[0], d[1] - c[1]]
  const den = r[0] * s[1] - r[1] * s[0]
  if (Math.abs(den) < 1e-12) return null
  const t = ((c[0] - a[0]) * s[1] - (c[1] - a[1]) * s[0]) / den
  const u = ((c[0] - a[0]) * r[1] - (c[1] - a[1]) * r[0]) / den
  return t >= 0 && t <= 1 && u >= 0 && u <= 1 ? t : null
}

function ringSelfIntersections(ring) {
  let count = 0
  const n = ring.length - 1
  for (let i = 0; i < n; i++) for (let j = i + 2; j < n; j++) {
    if (i === 0 && j === n - 1) continue
    if (properCross(ring[i], ring[i + 1], ring[j], ring[j + 1])) count++
  }
  return count
}

/** Chồng lấn xấp xỉ (lấy mẫu lưới trong bbox giao): diện tích và trọng tâm vùng chồng lấn. Chỉ dùng vòng ngoài. */
function overlapInfo(ringA, ringB) {
  const ba = bboxOf(ringA), bb = bboxOf(ringB)
  const x0 = Math.max(ba[0], bb[0]), y0 = Math.max(ba[1], bb[1]), x1 = Math.min(ba[2], bb[2]), y1 = Math.min(ba[3], bb[3])
  if (x1 <= x0 || y1 <= y0) return { area: 0, centroid: null }
  const area = (x1 - x0) * (y1 - y0)
  const step = Math.max(0.05, Math.sqrt(area / 40000))
  let hit = 0, total = 0, sx = 0, sy = 0
  for (let x = x0 + step / 2; x < x1; x += step) for (let y = y0 + step / 2; y < y1; y += step) {
    total++
    if (pointInRing([x, y], ringA) && pointInRing([x, y], ringB)) { hit++; sx += x; sy += y }
  }
  return { area: total ? area * hit / total : 0, centroid: hit ? [sx / hit, sy / hit] : null }
}
const overlapAreaApprox = (ringA, ringB) => overlapInfo(ringA, ringB).area

const outerRings = (geom) => geom.type === 'Polygon' ? [geom.coordinates[0]] : geom.type === 'MultiPolygon' ? geom.coordinates.map((p) => p[0]) : []
const linesOf = (geom) => geom.type === 'LineString' ? [geom.coordinates] : geom.type === 'MultiLineString' ? geom.coordinates : []
const pointsOf = (geom) => {
  const out = []
  const walk = (v) => { if (!Array.isArray(v)) return; if (typeof v[0] === 'number') out.push([v[0], v[1]]); else v.forEach(walk) }
  walk(geom.coordinates)
  return out
}
const fid = (layer, f, i) => `${layer}:${f.id ?? f.properties?.id ?? `#${i}`}`
const status = (f) => String(f.properties?.geometry_status ?? '').toUpperCase()

/* ------------------------------------------------------------------ */
/* Phép biến đổi đang dùng trong game (đọc từ mã nguồn, không gõ lại)   */
/* ------------------------------------------------------------------ */

const mapConfigText = await readText(P('src', 'game', 'mapConfig.ts'))
const originMatch = mapConfigText.match(/MAP_ORIGIN[^=\n]*=\s*\[\s*([\d.]+)\s*,\s*([\d.]+)\s*\]/)
const scaleMatch = mapConfigText.match(/WORLD_UNITS_PER_METER\s*=\s*([\d.eE+-]+)/)
if (!originMatch || !scaleMatch) {
  console.error('Không đọc được MAP_ORIGIN / WORLD_UNITS_PER_METER từ src/game/mapConfig.ts — kiểm tra lại cú pháp.')
  process.exit(2)
}
const GAME = { origin: [Number(originMatch[1]), Number(originMatch[2])], scale: Number(scaleMatch[1]) }
const utmToGame = ([e, n]) => [(e - GAME.origin[0]) * GAME.scale, (n - GAME.origin[1]) * GAME.scale]
const gameToUtm = ([x, z]) => [GAME.origin[0] + x / GAME.scale, GAME.origin[1] + z / GAME.scale]

/* ------------------------------------------------------------------ */
/* Khung kết quả                                                        */
/* ------------------------------------------------------------------ */

const results = []
const MAX_DETAILS = 30
/** Danh sách xung đột đầy đủ, có cấu trúc (dùng để vẽ bản đồ nghiệm thu). */
const conflicts = { outsideBoundary: [], overlaps: [], roadInFootprint: [] }
const repPoint = (geom) => geom.type === 'Point' ? geom.coordinates : ringCentroid(outerRings(geom)[0])
function record(id, name, st, summary, metrics = {}, details = []) {
  results.push({ id, name, status: st, summary, metrics, details: details.slice(0, MAX_DETAILS), detailsTotal: details.length })
}
const worst = (...sts) => ['FAIL', 'BLOCKED', 'WARN', 'SKIP', 'PASS'].find((s) => sts.includes(s)) ?? 'PASS'
const fmt = (x, d = 3) => Number.isFinite(x) ? Number(x.toFixed(d)) : x

/* ============================ T01 ================================== */
{
  const copies = [{ file: 'src/game/mapConfig.ts', origin: GAME.origin, scale: GAME.scale }]
  const grab = async (rel, originRe, scaleRe) => {
    try {
      const t = await readText(P(rel))
      const o = t.match(originRe), s = scaleRe ? t.match(scaleRe) : null
      if (o) copies.push({ file: rel, origin: [Number(o[1]), Number(o[2])], scale: s ? Number(s[1]) : null })
    } catch { /* file không tồn tại */ }
  }
  await grab('scripts/build-runtime-map.mjs', /MAP_ORIGIN_UTM\s*=\s*\[\s*([\d.]+)\s*,\s*([\d.]+)\s*\]/, /WORLD_UNITS_PER_METER\s*=\s*([\d.eE+-]+)/)
  await grab('scripts/audit-xanh-island-accuracy.mjs', /const ORIGIN\s*=\s*\[\s*([\d.]+)\s*,\s*([\d.]+)\s*\]/, /WORLD_UNITS_PER_METER\s*=\s*([\d.eE+-]+)/)
  try {
    const m = await readJson(P('public', 'data', 'runtime-map', 'metadata.json'))
    copies.push({ file: 'public/data/runtime-map/metadata.json', origin: m.mapOriginUtm, scale: m.worldUnitsPerMeter })
  } catch { /* bỏ qua */ }

  const inconsistent = copies.filter((c) => dist(c.origin, GAME.origin) > 1e-6 || (c.scale != null && c.scale !== GAME.scale))
  const originLL = utm48ToLonLat(GAME.origin)
  const specOriginDelta = dist(GAME.origin, SPEC.originUtm48)
  const details = copies.map((c) => `${c.file}: origin=[${c.origin.map((v) => fmt(v, 4))}], scale=${c.scale ?? 'n/a'}`)
  const problems = []
  if (inconsistent.length) problems.push(`${inconsistent.length} bản sao điểm gốc/tỷ lệ không khớp nhau`)
  if (specOriginDelta > SPEC.originToleranceM) {
    problems.push(`điểm gốc đang dùng (lon ${fmt(originLL[0], 5)}, lat ${fmt(originLL[1], 5)}) lệch ${fmt(specOriginDelta, 1)} m so với điểm gốc quy định trong CONTEXT.md (lon ${SPEC.originLonLat[0]}, lat ${SPEC.originLonLat[1]})`)
  }
  if (GAME.scale !== SPEC.worldUnitsPerMeter) {
    problems.push(`tỷ lệ đang dùng là ${GAME.scale} đơn vị/mét (≈ 1:${fmt(1 / GAME.scale, 1)}), CONTEXT.md quy định 1:1`)
  }
  details.push('Ghi chú: mapConfig.ts đặt z = +(northing − gốc); CONTEXT.md mục 3.3 mô tả Z = −(northing − gốc). Cần xác nhận quy ước trục mà renderer dùng.')
  record('T01', 'Một điểm gốc và một tỷ lệ duy nhất', problems.length ? 'FAIL' : 'PASS',
    problems.length ? problems.join('; ') : 'Mọi bản sao dùng cùng một điểm gốc và tỷ lệ, khớp quy định.',
    { copiesChecked: copies.length, inconsistentCopies: inconsistent.length, originDeltaToSpecM: fmt(specOriginDelta, 2), worldUnitsPerMeter: GAME.scale }, details)
}

/* ============================ T02 ================================== */
{
  // (a) Độ đúng của phép chiếu độc lập so với điểm tham chiếu trong CONTEXT.md
  const ref = utm48ToLonLat(SPEC.originUtm48)
  const fwd = lonLatToUtm48(SPEC.originLonLat)
  const refErr = dist(fwd, SPEC.originUtm48)
  // (b) Vòng WGS84 → UTM → WGS84 và UTM → game → UTM trên mọi đỉnh
  let maxUtmLl = 0, maxGame = 0, count = 0
  for (const name of LAYER_NAMES) for (const f of layers[name]) for (const p of pointsOf(f.geometry)) {
    count++
    maxUtmLl = Math.max(maxUtmLl, dist(p, lonLatToUtm48(utm48ToLonLat(p))))
    maxGame = Math.max(maxGame, dist(p, gameToUtm(utmToGame(p))))
  }
  // (c) Đối chiếu chéo với mapConfig.ts nếu import được
  let cross = 'SKIP'
  let crossMax = null
  try {
    const mod = await import(pathToFileURL(P('src', 'game', 'mapConfig.ts')).href)
    const samples = [SPEC.originLonLat, [107.035, 20.715], [107.06, 20.74], [107.0475, 20.7275], [107.0301, 20.7194]]
    crossMax = Math.max(...samples.map((s) => dist(mod.geoToUtm(s), lonLatToUtm48(s))))
    cross = crossMax <= TOL.roundTripM ? 'PASS' : 'FAIL'
  } catch { cross = 'SKIP' }
  const ok = refErr <= TOL.roundTripM && maxUtmLl <= TOL.roundTripM && maxGame <= TOL.roundTripM && cross !== 'FAIL'
  record('T02', 'Chuyển đổi tọa độ hai chiều (GIS ↔ game)', ok ? 'PASS' : 'FAIL',
    `${count} đỉnh; sai số tối đa UTM↔WGS84 ${fmt(maxUtmLl * 1000, 4)} mm, UTM↔game ${fmt(maxGame * 1000, 4)} mm; lệch so với điểm tham chiếu CONTEXT.md ${fmt(refErr * 1000, 3)} mm. ` +
    `Đối chiếu chéo với mapConfig.ts: ${cross}${crossMax != null ? ` (${fmt(crossMax * 1000, 4)} mm)` : ' (Node không import được .ts — chạy với Node ≥ 23.6 hoặc --experimental-strip-types)'}. ` +
    'Lưu ý: kiểm tra này chỉ xác nhận phép toán, không xác nhận vị trí địa lý của dữ liệu.',
    { vertices: count, maxUtmWgs84RoundTripMm: fmt(maxUtmLl * 1000, 5), maxUtmGameRoundTripMm: fmt(maxGame * 1000, 5), referencePointErrorMm: fmt(refErr * 1000, 4), crossCheckMapConfig: cross, thresholdMm: TOL.roundTripM * 1000 })
  void ref
}

/* ============================ T03 ================================== */
{
  const file = P('qa', 'independent-checkpoints.json')
  let data = null
  try { data = await readJson(file) } catch { /* chưa có */ }
  if (!data?.checkpoints?.length) {
    record('T03', 'Điểm kiểm tra độc lập (có tọa độ GIS đã biết)', 'BLOCKED',
      `Chưa có file qa/independent-checkpoints.json (hoặc rỗng). Cần tối thiểu ${TOL.minCheckpoints} điểm đo độc lập, không dùng để nắn ảnh quy hoạch. Xem qa/independent-checkpoints.example.json.`,
      { checkpoints: 0, required: TOL.minCheckpoints })
  } else {
    const rows = [], problems = []
    const usable = data.checkpoints.filter((c) => !c.usedForGeoreferencing)
    const excluded = data.checkpoints.length - usable.length
    for (const c of usable) {
      const expectedUtm = lonLatToUtm48([c.lon, c.lat])
      const expectedGame = utmToGame(expectedUtm)
      const layer = layers[c.layer]
      const feat = layer?.find((f, i) => String(f.id ?? i) === String(c.featureId))
      if (!feat) { problems.push(`${c.id}: không tìm thấy feature ${c.layer}/${c.featureId}`); continue }
      const pts = pointsOf(feat.geometry)
      const p = c.vertexIndex != null ? pts[c.vertexIndex] : pts[0]
      if (!p) { problems.push(`${c.id}: vertexIndex ${c.vertexIndex} không tồn tại`); continue }
      const residual = dist(p, expectedUtm)
      const gameResidual = dist(utmToGame(p), expectedGame) / GAME.scale
      const tol = Math.max(TOL.checkpointM, 2 * (c.horizontalAccuracyM ?? 0))
      rows.push({ id: c.id, residualM: fmt(residual, 3), gameResidualM: fmt(gameResidual, 3), toleranceM: tol, ok: residual <= tol })
    }
    const failed = rows.filter((r) => !r.ok)
    const enough = rows.length >= TOL.minCheckpoints
    const st = !enough ? 'BLOCKED' : problems.length || failed.length ? 'FAIL' : 'PASS'
    record('T03', 'Điểm kiểm tra độc lập (có tọa độ GIS đã biết)', st,
      `${rows.length} điểm hợp lệ (cần ≥ ${TOL.minCheckpoints}); ${excluded} điểm bị loại vì đã dùng để nắn ảnh; ${failed.length} điểm vượt ngưỡng. ` +
      (rows.length ? `Sai lệch lớn nhất ${fmt(Math.max(...rows.map((r) => r.residualM)), 2)} m.` : ''),
      { checkpoints: rows.length, excludedUsedForGeoreferencing: excluded, failed: failed.length, required: TOL.minCheckpoints },
      [...problems, ...rows.map((r) => `${r.id}: sai lệch ${r.residualM} m (ngưỡng ${r.toleranceM} m) ${r.ok ? 'OK' : 'VƯỢT'}`)])
  }
}

/* ============================ T04 ================================== */
{
  // Tỷ lệ khoảng cách: game vs UTM (phải đúng bằng hệ số tỷ lệ) và hệ số méo lưới UTM so với mặt ellipsoid.
  const pts = []
  for (const name of LAYER_NAMES) for (const f of layers[name]) pts.push(...pointsOf(f.geometry).slice(0, 3))
  let maxRel = 0, pairs = 0
  const step = Math.max(1, Math.floor(pts.length / 400))
  const sample = pts.filter((_, i) => i % step === 0)
  for (let i = 0; i < sample.length; i++) for (let j = i + 1; j < sample.length; j += 7) {
    const d = dist(sample[i], sample[j])
    if (d < 1) continue
    pairs++
    maxRel = Math.max(maxRel, Math.abs(dist(utmToGame(sample[i]), utmToGame(sample[j])) / d - GAME.scale) / GAME.scale)
  }
  const ks = sample.filter((_, i) => i % 5 === 0).map((p) => gridScaleFactor(utm48ToLonLat(p)))
  const kDev = Math.max(...ks.map((k) => Math.abs(k - 1)))
  const st = maxRel > TOL.scaleRelErr ? 'FAIL' : kDev > TOL.gridScaleDeviation ? 'WARN' : 'PASS'
  record('T04', 'Tỷ lệ khoảng cách', st,
    `${pairs} cặp điểm: sai lệch tỷ lệ game/UTM tối đa ${maxRel.toExponential(2)} (ngưỡng ${TOL.scaleRelErr}). ` +
    `Méo lưới UTM trong vùng dữ liệu tối đa ${fmt(kDev * 100, 4)}% (ngưỡng ${TOL.gridScaleDeviation * 100}%). ` +
    'Khoảng cách trong game là khoảng cách lưới UTM, không phải khoảng cách trắc địa; chênh lệch ở mức trên.',
    { pairs, maxScaleRelativeError: maxRel, maxGridScaleDeviationPct: fmt(kDev * 100, 5) })
}

/* ============================ T05 ================================== */
{
  const issues = [], stats = {}
  for (const layerName of POLYGON_LAYERS.concat('boundary')) {
    let n = 0, badRing = 0, selfX = 0, areaDeclMismatch = 0, shapeMax = 0, areaMax = 0
    layers[layerName].forEach((f, i) => {
      for (const ring of outerRings(f.geometry)) {
        n++
        const closed = dist(ring[0], ring[ring.length - 1]) < 1e-9
        const area = ringArea(ring)
        if (!closed || ring.length < 4 || area < 1e-6) { badRing++; issues.push(`${fid(layerName, f, i)}: vòng không hợp lệ (đóng=${closed}, đỉnh=${ring.length}, diện tích=${fmt(area, 4)})`); continue }
        const si = ringSelfIntersections(ring)
        if (si) { selfX += si; issues.push(`${fid(layerName, f, i)}: tự cắt ${si} chỗ`) }
        // Méo hình sau khi chuyển sang game (phải là đồng dạng thuần)
        const g = ring.map(utmToGame)
        const aRel = Math.abs(ringArea(g) / (area * GAME.scale ** 2) - 1)
        const angU = interiorAngles(ring), angG = interiorAngles(g)
        const angErr = Math.max(...angU.map((a, k) => Math.abs(a - angG[k])))
        areaMax = Math.max(areaMax, aRel); shapeMax = Math.max(shapeMax, angErr)
        if (aRel > 1e-9 || angErr > TOL.angleDeg) issues.push(`${fid(layerName, f, i)}: méo hình sau chuyển đổi (diện tích ${aRel.toExponential(1)}, góc ${angErr.toExponential(1)}°)`)
        // Diện tích khai báo vs tính lại (chỉ với layer có thuộc tính)
        const declared = f.properties?.footprint_area_m2 ?? f.properties?.area_m2_reference
        if (declared && layerName !== 'boundary') {
          const rel = Math.abs(area - declared) / declared
          if (rel > TOL.declaredAreaRel) { areaDeclMismatch++; if (areaDeclMismatch <= 10) issues.push(`${fid(layerName, f, i)}: diện tích khai báo ${declared} m², tính lại ${fmt(area, 1)} m² (${fmt(rel * 100, 1)}%)`) }
        }
      }
    })
    stats[layerName] = { rings: n, invalid: badRing, selfIntersections: selfX, declaredAreaMismatch: areaDeclMismatch, maxAreaDistortion: areaMax, maxAngleDistortionDeg: shapeMax }
  }
  const hard = Object.values(stats).some((s) => s.invalid || s.selfIntersections || s.maxAreaDistortion > 1e-9 || s.maxAngleDistortionDeg > TOL.angleDeg)
  const soft = Object.values(stats).some((s) => s.declaredAreaMismatch)
  record('T05', 'Footprint: hợp lệ, không xoay/méo, đúng diện tích', hard ? 'FAIL' : soft ? 'WARN' : 'PASS',
    hard ? 'Có footprint không hợp lệ hoặc bị méo sau chuyển đổi.' : soft ? 'Hình học nhất quán, nhưng có footprint lệch diện tích khai báo.' : 'Mọi footprint hợp lệ và không méo.', stats, issues)
}

/* ============================ T06 ================================== */
{
  const boundary = layers.boundary[0]?.geometry.coordinates[0]
  const classify = (pts, ring) => {
    const ins = pts.filter((p) => insideOrOn(p, ring)).length
    if (ins === pts.length) return 'inside'
    return ins === 0 ? 'outside' : 'partial'
  }
  const crossesBoundary = (line, ring) => {
    for (let i = 0; i < line.length - 1; i++) for (let j = 0; j < ring.length - 1; j++) if (properCross(line[i], line[i + 1], ring[j], ring[j + 1])) return true
    return false
  }
  const stats = {}, details = []
  let projectOutside = 0
  for (const name of PROJECT_LAYERS) {
    const c = { inside: 0, partial: 0, outside: 0 }
    layers[name].forEach((f, i) => {
      const pts = pointsOf(f.geometry)
      let k = classify(pts, boundary)
      if (k === 'inside' && f.geometry.type !== 'Point') for (const ring of outerRings(f.geometry)) if (crossesBoundary(ring, boundary)) k = 'partial'
      c[k]++
      if (k !== 'inside') {
        projectOutside++; details.push(`${fid(name, f, i)} ${k === 'outside' ? 'nằm ngoài' : 'cắt qua'} ranh giới dự án`)
        conflicts.outsideBoundary.push({ id: fid(name, f, i), layer: name, kind: k, name: f.properties?.name ?? null, at: repPoint(f.geometry) })
      }
    })
    stats[name] = c
  }
  for (const name of ['buildings', 'roads']) {
    const c = { inside: 0, partial: 0, outside: 0 }
    layers[name].forEach((f) => {
      const parts = name === 'roads' ? linesOf(f.geometry) : outerRings(f.geometry)
      const pts = parts.flat()
      let k = classify(pts, boundary)
      if (k !== 'partial') for (const part of parts) if (crossesBoundary(part, boundary)) k = 'partial'
      c[k]++
    })
    stats[`${name} (dữ liệu nền, chỉ thông tin)`] = c
  }
  const partialBuildings = stats['buildings (dữ liệu nền, chỉ thông tin)'].partial
  const st = projectOutside ? 'FAIL' : partialBuildings ? 'WARN' : 'PASS'
  record('T06', 'Đối tượng nằm trong phạm vi ranh giới dự án', st,
    projectOutside ? `${projectOutside} đối tượng của dự án nằm ngoài/cắt qua ranh giới.` : 'Mọi đối tượng quy hoạch của dự án nằm trong ranh giới.' +
      (partialBuildings ? ` ${partialBuildings} công trình nền (OSM/Overture) cắt qua ranh giới — cần xác định công trình đó thuộc hay không thuộc dự án.` : '') +
      ' Ranh giới này vẫn là ESTIMATED nên kết quả chỉ có giá trị tương đối.',
    stats, details)
}

/* ============================ T07 ================================== */
{
  const items = []
  for (const name of POLYGON_LAYERS) layers[name].forEach((f, i) => outerRings(f.geometry).forEach((ring) => items.push({ layer: name, id: fid(name, f, i), ring, bbox: bboxOf(ring), area: ringArea(ring) })))
  const pairsChecked = { total: 0 }, found = [], byKind = {}
  // cặp layer cần kiểm tra: mọi cặp trừ (parks, beaches) vì công viên/bãi biển có thể kề nhau hợp lệ chỉ khi chạm cạnh — vẫn kiểm tra nhưng ngưỡng như nhau
  for (let i = 0; i < items.length; i++) for (let j = i + 1; j < items.length; j++) {
    const a = items[i], b = items[j]
    if (!bboxOverlap(a.bbox, b.bbox)) continue
    pairsChecked.total++
    const info = overlapInfo(a.ring, b.ring), ov = info.area
    const ratio = ov / Math.min(a.area, b.area)
    if (ov >= TOL.overlapMinM2 && ratio >= TOL.overlapRatio) {
      const kind = [a.layer, b.layer].sort().join(' × ')
      byKind[kind] = (byKind[kind] ?? 0) + 1
      found.push({ a: a.id, b: b.id, overlapM2: fmt(ov, 1), ratioOfSmaller: fmt(ratio, 3), kind, at: info.centroid })
    }
  }
  found.sort((x, y) => y.overlapM2 - x.overlapM2)
  conflicts.overlaps = found.map((x) => ({ a: x.a, b: x.b, kind: x.kind, overlapM2: x.overlapM2, ratioOfSmaller: x.ratioOfSmaller, at: x.at, footprintConflict: !x.kind.split(' × ').some((k) => ['parks', 'beaches'].includes(k)) }))
  const AREA_ONLY = new Set(['parks', 'beaches'])
  const footprintConflicts = found.filter((x) => !x.kind.split(' × ').some((k) => AREA_ONLY.has(k)))
  record('T07', 'Chồng lấn giữa các footprint/vùng', footprintConflicts.length ? 'FAIL' : found.length ? 'WARN' : 'PASS',
    found.length ? `${found.length} cặp chồng lấn ≥ ${TOL.overlapRatio * 100}% diện tích đối tượng nhỏ hơn (và ≥ ${TOL.overlapMinM2} m²), trong đó ${footprintConflicts.length} cặp là xung đột giữa các footprint (công trình/khối quy hoạch) và ${found.length - footprintConflicts.length} cặp liên quan công viên/bãi biển. Diện tích chồng lấn là xấp xỉ lấy mẫu lưới.` : `Không có chồng lấn đáng kể (đã xét ${pairsChecked.total} cặp có bbox giao nhau).`,
    { objects: items.length, candidatePairs: pairsChecked.total, overlappingPairs: found.length, footprintConflicts: footprintConflicts.length, byKind },
    found.map((x) => `${x.a} ↔ ${x.b}: ${x.overlapM2} m² (${fmt(x.ratioOfSmaller * 100, 1)}% đối tượng nhỏ hơn)`))
}

/* ============================ T08 ================================== */
{
  const hits = [], exempt = []
  const buildings = []
  layers.buildings.forEach((f, i) => outerRings(f.geometry).forEach((ring) => buildings.push({ id: fid('buildings', f, i), ring, bbox: bboxOf(ring) })))
  const blocks = []
  layers['plan-blocks'].forEach((f, i) => outerRings(f.geometry).forEach((ring) => blocks.push({ id: fid('plan-blocks', f, i), ring, bbox: bboxOf(ring) })))
  layers.roads.forEach((road, ri) => {
    const p = road.properties ?? {}
    const grade = (p.bridge && p.bridge !== 'no') || (p.tunnel && p.tunnel !== 'no') || (p.layer && Number(p.layer) !== 0)
    for (const line of linesOf(road.geometry)) {
      const lb = bboxOf(line)
      for (const target of [...buildings, ...blocks]) {
        if (!bboxOverlap(lb, target.bbox)) continue
        let inside = 0
        const pieces = []
        for (let s = 0; s < line.length - 1; s++) {
          const a = line[s], b = line[s + 1]
          const ts = [0, 1]
          for (let k = 0; k < target.ring.length - 1; k++) { const t = segIntersectionT(a, b, target.ring[k], target.ring[k + 1]); if (t != null) ts.push(t) }
          ts.sort((x, y) => x - y)
          for (let k = 0; k < ts.length - 1; k++) {
            const mid = (ts[k] + ts[k + 1]) / 2
            const m = [a[0] + (b[0] - a[0]) * mid, a[1] + (b[1] - a[1]) * mid]
            if (strictlyInside(m, target.ring)) {
              inside += (ts[k + 1] - ts[k]) * dist(a, b)
              pieces.push([[a[0] + (b[0] - a[0]) * ts[k], a[1] + (b[1] - a[1]) * ts[k]], [a[0] + (b[0] - a[0]) * ts[k + 1], a[1] + (b[1] - a[1]) * ts[k + 1]]])
            }
          }
        }
        if (inside >= TOL.roadInBuildingM) {
          const rec = { road: fid('roads', road, ri), target: target.id, insideM: fmt(inside, 1), name: p.name ?? p.highway, pieces }
          ;(grade ? exempt : hits).push(rec)
        }
      }
    }
  })
  conflicts.roadInFootprint = hits.map((h) => ({ road: h.road, target: h.target, insideM: h.insideM, name: h.name ?? null, pieces: h.pieces }))
  const bld = hits.filter((h) => h.target.startsWith('buildings'))
  const blk = hits.filter((h) => h.target.startsWith('plan-blocks'))
  record('T08', 'Đường xuyên qua footprint công trình', hits.length ? 'FAIL' : 'PASS',
    hits.length ? `${hits.length} trường hợp (${bld.length} với công trình nền, ${blk.length} với khối quy hoạch) có đoạn đường nằm trong footprint ≥ ${TOL.roadInBuildingM} m.` : 'Không có tuyến đường nào đi xuyên footprint.' + (exempt.length ? ` ${exempt.length} trường hợp bỏ qua vì đường là cầu/hầm/layer ≠ 0.` : ''),
    { hits: hits.length, withBuildings: bld.length, withPlanBlocks: blk.length, exemptBridgeTunnelLayer: exempt.length },
    hits.map((h) => `${h.road} (${h.name ?? '?'}) ↔ ${h.target}: ${h.insideM} m trong footprint`))
}

/* ============================ T09 ================================== */
{
  const roads = layers.roads.flatMap((r, ri) => linesOf(r.geometry).map((line) => ({ id: fid('roads', r, ri), props: r.properties ?? {}, line })))
  const key = (p) => `${p[0].toFixed(2)},${p[1].toFixed(2)}`
  const crossings = [], missingNodes = [], zeroLen = [], dups = []
  const grade = (r) => (r.props.bridge && r.props.bridge !== 'no') || (r.props.tunnel && r.props.tunnel !== 'no') || (r.props.layer && Number(r.props.layer) !== 0)
  const vertexKeys = roads.map((r) => new Set(r.line.map(key)))
  // trùng điểm liên tiếp và đoạn dài 0
  roads.forEach((r) => { for (let i = 0; i < r.line.length - 1; i++) if (dist(r.line[i], r.line[i + 1]) < 1e-6) { zeroLen.push(r.id); break } })
  // giao cắt không có nút chung
  for (let i = 0; i < roads.length; i++) for (let j = i; j < roads.length; j++) {
    const A = roads[i], B = roads[j]
    if (i !== j && !bboxOverlap(bboxOf(A.line), bboxOf(B.line))) continue
    if (i !== j && (grade(A) || grade(B))) continue
    for (let s = 0; s < A.line.length - 1; s++) for (let t = (i === j ? s + 2 : 0); t < B.line.length - 1; t++) {
      if (properCross(A.line[s], A.line[s + 1], B.line[t], B.line[t + 1])) crossings.push(`${A.id} × ${B.id}`)
    }
  }
  // nút giao thiếu: đầu mút nằm sát thân đường khác nhưng không có đỉnh chung
  const endpoints = []
  roads.forEach((r, i) => { endpoints.push({ r: i, p: r.line[0] }, { r: i, p: r.line.at(-1) }) })
  const uf = roads.map((_, i) => i)
  const find = (x) => (uf[x] === x ? x : (uf[x] = find(uf[x])))
  const union = (a, b) => { uf[find(a)] = find(b) }
  const byKey = new Map()
  roads.forEach((r, i) => vertexKeys[i].forEach((k) => { if (byKey.has(k)) union(i, byKey.get(k)); else byKey.set(k, i) }))
  let dangling = 0
  for (const e of endpoints) {
    let connected = false, near = null
    for (let j = 0; j < roads.length; j++) {
      if (j === e.r) continue
      for (let s = 0; s < roads[j].line.length - 1; s++) {
        const d = distPointSegment(e.p, roads[j].line[s], roads[j].line[s + 1])
        if (d <= TOL.nodeSnapM) { connected = true; near = j; break }
      }
      if (connected) break
    }
    if (connected) {
      if (!vertexKeys[near].has(key(e.p)) && !roads[near].line.some((q) => dist(q, e.p) <= TOL.nodeSnapM)) missingNodes.push(`${roads[e.r].id} chạm ${roads[near].id} nhưng không có nút chung`)
      union(e.r, near)
    } else dangling++
  }
  const comps = new Set(roads.map((_, i) => find(i))).size
  const idCount = new Map(); roads.forEach((r) => idCount.set(r.id, (idCount.get(r.id) ?? 0) + 1)); idCount.forEach((c, id) => { if (c > 1) dups.push(id) })
  const st = crossings.length || zeroLen.length ? 'FAIL' : missingNodes.length || comps > 1 ? 'WARN' : 'PASS'
  record('T09', 'Mạng lưới đường: giao cắt bất thường và liên tục', st,
    `${roads.length} tuyến; ${crossings.length} giao cắt không có nút chung; ${missingNodes.length} nút giao thiếu đỉnh chung; ${zeroLen.length} tuyến có đoạn dài 0; ${comps} thành phần liên thông; ${dangling} đầu mút cụt (thông tin — đường kết thúc ở rìa vùng dữ liệu là bình thường). ` +
    'Không tự nối đường: các điểm đứt chỉ được báo cáo.',
    { roads: roads.length, crossingsWithoutNode: crossings.length, missingNodes: missingNodes.length, zeroLengthSegments: zeroLen.length, connectedComponents: comps, danglingEndpoints: dangling },
    [...crossings.map((c) => `giao cắt: ${c}`), ...missingNodes, ...zeroLen.map((id) => `đoạn dài 0: ${id}`)])
}

/* ============================ T10 ================================== */
{
  const details = []; let dupIds = 0, dupGeom = 0, nearDup = 0
  for (const name of LAYER_NAMES) {
    const ids = new Map(), geoms = new Map()
    layers[name].forEach((f, i) => {
      const id = String(f.id ?? ''); if (id) { if (ids.has(id)) { dupIds++; details.push(`ID trùng trong ${name}: ${id}`) } else ids.set(id, i) }
      const g = JSON.stringify(f.geometry.coordinates); if (geoms.has(g)) { dupGeom++; details.push(`Hình học trùng trong ${name}: ${fid(name, f, i)} = ${fid(name, layers[name][geoms.get(g)], geoms.get(g))}`) } else geoms.set(g, i)
      if (!id) details.push(`Thiếu ID: ${name} #${i}`)
    })
  }
  const bl = []
  layers.buildings.forEach((f, i) => outerRings(f.geometry).forEach((ring) => bl.push({ id: fid('buildings', f, i), ring, c: ringCentroid(ring), area: ringArea(ring), bbox: bboxOf(ring) })))
  for (let i = 0; i < bl.length; i++) for (let j = i + 1; j < bl.length; j++) {
    if (dist(bl[i].c, bl[j].c) > TOL.duplicateCentroidM + 5 || !bboxOverlap(bl[i].bbox, bl[j].bbox)) continue
    if (dist(bl[i].c, bl[j].c) <= TOL.duplicateCentroidM) {
      const ov = overlapAreaApprox(bl[i].ring, bl[j].ring)
      if (ov / Math.min(bl[i].area, bl[j].area) >= TOL.duplicateOverlap) { nearDup++; details.push(`Gần như trùng: ${bl[i].id} ≈ ${bl[j].id}`) }
    }
  }
  const missingIds = details.filter((d) => d.startsWith('Thiếu ID')).length
  record('T10', 'Đối tượng trùng lặp và ID ổn định', dupIds || dupGeom || nearDup || missingIds ? 'FAIL' : 'PASS',
    `${dupIds} ID trùng, ${dupGeom} hình học trùng hệt, ${nearDup} công trình gần như trùng, ${missingIds} đối tượng thiếu ID.`,
    { duplicateIds: dupIds, duplicateGeometries: dupGeom, nearDuplicateBuildings: nearDup, missingIds }, details)
}

/* ============================ T11 ================================== */
{
  const stats = {}, details = []; let undeclared = 0, badVerified = 0
  for (const name of LAYER_NAMES) {
    const c = { VERIFIED: 0, ESTIMATED: 0, UNKNOWN: 0, undeclared: 0 }
    layers[name].forEach((f, i) => {
      const s = status(f)
      if (!STATUSES.includes(s)) { c.undeclared++; undeclared++; return }
      c[s]++
      if (s === 'VERIFIED') {
        const srcs = f.properties?.sources
        const datasets = new Set((srcs ?? []).map((x) => String(x.dataset ?? x.provider ?? '').toLowerCase().replace(/\s+/g, '')))
        const providers = new Set((srcs ?? []).map((x) => String(x.provider ?? '').toLowerCase()))
        // Hai bản ghi cùng thuộc OpenStreetMap (osm/openstreetmap) là MỘT nguồn.
        const norm = (v) => (v === 'osm' ? 'openstreetmap' : v)
        const distinct = new Set([...datasets].map(norm).filter(Boolean))
        void providers
        if (distinct.size < 2) { badVerified++; if (badVerified <= 20) details.push(`${fid(name, f, i)} gắn VERIFIED nhưng chỉ có ${distinct.size} nguồn độc lập (${[...distinct].join(', ') || 'không có'})`) }
      }
    })
    stats[name] = c
  }
  record('T11', 'Nhãn độ tin cậy VERIFIED / ESTIMATED / UNKNOWN', badVerified ? 'FAIL' : undeclared ? 'WARN' : 'PASS',
    `${badVerified} đối tượng VERIFIED không đủ ≥ 2 nguồn độc lập; ${undeclared} đối tượng chưa khai báo geometry_status (hiện được coi là UNKNOWN). ` +
    'Lưu ý: bản ghi Overture lấy lại từ OpenStreetMap không phải nguồn thứ hai độc lập (tính theo trường dataset). Số liệu theo lớp xem metrics. Script không tự đổi nhãn.',
    stats, details)
}

/* ------------------------------------------------------------------ */
/* Xuất báo cáo                                                         */
/* ------------------------------------------------------------------ */

const overall = worst(...results.map((r) => r.status))
const counts = results.reduce((a, r) => ({ ...a, [r.status]: (a[r.status] ?? 0) + 1 }), {})
const report = {
  createdAt: new Date().toISOString(),
  overall,
  counts,
  gameTransform: { origin: GAME.origin, worldUnitsPerMeter: GAME.scale, crs: 'EPSG:32648' },
  thresholds: TOL,
  results,
  conflicts,
  note: 'Báo cáo chỉ phản ánh các kiểm tra tự động trên dữ liệu hiện có. Các lớp ESTIMATED không thể trở thành VERIFIED nếu chưa có điểm kiểm tra độc lập (T03).',
}

const icon = { PASS: '✅', WARN: '⚠️', FAIL: '❌', BLOCKED: '⛔', SKIP: '⏭️' }
const md = [
  '# Báo cáo kiểm tra GIS tự động — Xanh Island',
  '',
  `Tạo lúc: ${report.createdAt}  `,
  `Kết quả chung: **${icon[overall]} ${overall}** (${Object.entries(counts).map(([k, v]) => `${k}: ${v}`).join(', ')})`,
  '',
  `Phép biến đổi game đang dùng: gốc UTM48 = [${GAME.origin.map((v) => fmt(v, 4)).join(', ')}], ${GAME.scale} đơn vị/mét.`,
  '',
  '| ID | Kiểm tra | Trạng thái |', '|---|---|---|',
  ...results.map((r) => `| ${r.id} | ${r.name} | ${icon[r.status]} ${r.status} |`),
  '',
  ...results.flatMap((r) => [
    `## ${r.id} — ${r.name}: ${icon[r.status]} ${r.status}`, '', r.summary, '',
    '```json', JSON.stringify(r.metrics, null, 2), '```', '',
    ...(r.details.length ? [`Chi tiết (${r.details.length}/${r.detailsTotal}):`, '', ...r.details.map((d) => `- ${d}`), ''] : []),
  ]),
  '---', report.note, '',
].join('\n')

if (args.json) {
  process.stdout.write(JSON.stringify(report, null, 2))
} else {
  await mkdir(OUT_DIR, { recursive: true })
  await writeFile(path.join(OUT_DIR, 'validation-report.json'), JSON.stringify(report, null, 2))
  await writeFile(path.join(OUT_DIR, 'validation-report.md'), md)
  console.log(`\nKIỂM TRA GIS — Xanh Island   [${overall}]\n`)
  for (const r of results) console.log(`${icon[r.status]} ${r.id} ${r.status.padEnd(7)} ${r.name}\n     ${r.summary}\n`)
  console.log(`Báo cáo: ${path.relative(ROOT, path.join(OUT_DIR, 'validation-report.md'))}`)
}
process.exit(overall === 'FAIL' || overall === 'BLOCKED' ? 1 : 0)
