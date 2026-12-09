#!/usr/bin/env node
/**
 * Bản đồ đối chiếu 2D phục vụ nghiệm thu — Xanh Island (CONTEXT.md mục 2.6)
 *
 * Chạy:  npm run gis:maps        (tự chạy gis:validate nếu chưa có báo cáo)
 * Ra:    qa/maps/*.svg và *.png
 *
 *   01-gis-source        dữ liệu GIS gốc: lưới UTM 48N + lưới kinh/vĩ độ WGS84
 *   02-game-coordinates  cùng dữ liệu sau khi chuyển sang tọa độ game
 *   03-overlay           chồng GIS gốc lên GIS suy ngược từ tọa độ game
 *   04-conflicts         các xung đột do bộ kiểm tra phát hiện (qa/reports)
 *
 * Script chỉ đọc dữ liệu; không sửa bất kỳ lớp nào.
 */
import { mkdir, readFile, writeFile, access } from 'node:fs/promises'
import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import path from 'node:path'
import sharp from 'sharp'
import { utm48ToLonLat, lonLatToUtm48, gridConvergenceDeg } from './lib/geo.mjs'

const ROOT = fileURLToPath(new URL('..', import.meta.url))
const P = (...p) => path.join(ROOT, ...p)
const args = Object.fromEntries(process.argv.slice(2).map((a) => { const [k, v] = a.replace(/^--/, '').split('='); return [k, v ?? true] }))
const OUT = args.out ? path.resolve(String(args.out)) : P('qa', 'maps')
const REPORT = P('qa', 'reports', 'validation-report.json')
const readJson = async (f) => JSON.parse(await readFile(f, 'utf8'))
const exists = async (f) => access(f).then(() => true, () => false)

/* ---------------- dữ liệu ---------------- */
const dir = P('public', 'geodata', 'processed', 'xanh-island')
const L = {}
for (const n of ['boundary', 'coastline', 'roads', 'buildings', 'parks', 'beaches', 'plan-blocks', 'landmarks']) L[n] = (await readJson(path.join(dir, `${n}.geojson`))).features
const islandFile = P('public', 'geodata', 'processed', 'island_boundary.geojson')
const island = (await exists(islandFile)) ? (await readJson(islandFile)).features : []
const qaReport = (await exists(path.join(dir, 'qa-report.json'))) ? await readJson(path.join(dir, 'qa-report.json')) : null

if (!(await exists(REPORT))) {
  console.log('Chưa có qa/reports/validation-report.json — chạy gis:validate trước...')
  try { execFileSync(process.execPath, [P('scripts', 'validate-gis.mjs')], { stdio: 'ignore' }) } catch { /* mã thoát 1 là bình thường khi có FAIL */ }
}
const report = await readJson(REPORT)
const conflicts = report.conflicts ?? { outsideBoundary: [], overlaps: [], roadInFootprint: [] }

const mapCfg = await readFile(P('src', 'game', 'mapConfig.ts'), 'utf8')
const om = mapCfg.match(/MAP_ORIGIN[^=\n]*=\s*\[\s*([\d.]+)\s*,\s*([\d.]+)\s*\]/), sm = mapCfg.match(/WORLD_UNITS_PER_METER\s*=\s*([\d.eE+-]+)/)
if (!om || !sm) { console.error('Không đọc được MAP_ORIGIN / WORLD_UNITS_PER_METER từ src/game/mapConfig.ts'); process.exit(2) }
const O = [Number(om[1]), Number(om[2])], S = Number(sm[1])
const toGame = ([e, n]) => [(e - O[0]) * S, (n - O[1]) * S]
const fromGame = ([x, z]) => [O[0] + x / S, O[1] + z / S]

/* ---------------- hình học tiện ích ---------------- */
const fmtMm = (v) => (Number(v) < 0.001 ? '< 0,001 mm' : `${num(v, 3)} mm`)
const esc = (t) => String(t ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
const num = (v, d = 1) => Number(v).toFixed(d)
const thin = (v) => Math.round(v).toString().replace(/\B(?=(\d{3})+(?!\d))/g, '\u202f')
const parts = (g) => g.type === 'Polygon' ? [g.coordinates] : g.type === 'MultiPolygon' ? g.coordinates : []
const lines = (g) => g.type === 'LineString' ? [g.coordinates] : g.type === 'MultiLineString' ? g.coordinates : []
const status = (f) => String(f.properties?.geometry_status ?? 'UNKNOWN').toUpperCase()
const ringCentroid = (ring) => {
  const [ox, oy] = ring[0]; let a = 0, cx = 0, cy = 0
  for (let i = 0; i < ring.length - 1; i++) {
    const x0 = ring[i][0] - ox, y0 = ring[i][1] - oy, x1 = ring[i + 1][0] - ox, y1 = ring[i + 1][1] - oy, f = x0 * y1 - x1 * y0
    a += f; cx += (x0 + x1) * f; cy += (y0 + y1) * f
  }
  return Math.abs(a) < 1e-9 ? ring[0] : [ox + cx / (3 * a), oy + cy / (3 * a)]
}

/* ---------------- khung bản đồ ---------------- */
const W = 1860, H = 1300, FX = 100, FY = 140, FW = 1100, FH = 1060, PX = 1295, PW = 525
const bRing = L.boundary[0].geometry.coordinates[0]
const bb = bRing.reduce((a, [x, y]) => [Math.min(a[0], x), Math.min(a[1], y), Math.max(a[2], x), Math.max(a[3], y)], [Infinity, Infinity, -Infinity, -Infinity])
const MARGIN = 190
const ext = [bb[0] - MARGIN, bb[1] - MARGIN, bb[2] + MARGIN, bb[3] + MARGIN]
const ppm = Math.min(FW / (ext[2] - ext[0]), FH / (ext[3] - ext[1]))
const cxm = (ext[0] + ext[2]) / 2, cym = (ext[1] + ext[3]) / 2
const px = ([e, n]) => [FX + FW / 2 + (e - cxm) * ppm, FY + FH / 2 - (n - cym) * ppm]
const view = { e0: cxm - FW / 2 / ppm, e1: cxm + FW / 2 / ppm, n0: cym - FH / 2 / ppm, n1: cym + FH / 2 / ppm }
const pt = (p) => px(p).map((v) => v.toFixed(1)).join(' ')
const pathOf = (rings, close) => rings.map((r) => 'M' + r.map(pt).join('L') + (close ? 'Z' : '')).join('')
const convergence = gridConvergenceDeg(utm48ToLonLat([cxm, cym]))

/* ---------------- kiểu theo độ tin cậy ---------------- */
const STYLE = {
  VERIFIED: { dash: '', fo: 0.8, sw: 1.4 },
  ESTIMATED: { dash: '5 3', fo: 0.45, sw: 1.4 },
  UNKNOWN: { dash: '1.5 3', fo: 0.25, sw: 1.2 },
}
const LAYER = {
  buildings: { fill: '#8e979b', stroke: '#4d5659', label: 'Footprint hiện trạng (OSM/Overture)' },
  'plan-blocks': { fill: '#d9776b', stroke: '#9c3b30', label: 'Khối quy hoạch (số = số tầng)' },
  parks: { fill: '#6fb06f', stroke: '#2f6b36', label: 'Công viên' },
  beaches: { fill: '#f0d28a', stroke: '#b98a34', label: 'Bãi biển' },
}
const shortId = (id) => {
  const [layer, rest = ''] = String(id).split(/:(.*)/s)
  const tag = { buildings: 'nhà', parks: 'CV', beaches: 'bãi', 'plan-blocks': 'khối', landmarks: 'tiện ích', roads: 'đường' }[layer] ?? layer
  const r = rest.startsWith('overture/') ? 'ov/' + rest.slice(9, 15) : rest
  return `${tag} ${r}`
}

/* ---------------- vẽ lớp dữ liệu ---------------- */
function drawBase({ fade = 1, outline = false } = {}) {
  const o = []
  if (island.length) o.push(`<path d="${island.flatMap((f) => parts(f.geometry).map((p) => pathOf(p, true))).join('')}" fill="#e3ead7" fill-rule="evenodd" stroke="none" opacity="${fade}"/>`)
  for (const f of L.coastline) o.push(`<path d="${pathOf([...lines(f.geometry), ...parts(f.geometry).flat()], false)}" fill="none" stroke="#3b95a8" stroke-width="1.6" opacity="${fade}"/>`)
  for (const f of L.roads) {
    const hw = f.properties?.highway
    const w = { secondary: 4.2, tertiary: 3.4 }[hw] ?? 2.4
    const d = pathOf(lines(f.geometry), false)
    o.push(`<path d="${d}" fill="none" stroke="#b8a77f" stroke-width="${w + 1.6}" stroke-linecap="round" stroke-linejoin="round" opacity="${fade}"/>`)
    o.push(`<path d="${d}" fill="none" stroke="#f6edd3" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" opacity="${fade}"/>`)
  }
  const poly = (name) => L[name].forEach((f) => {
    const st = STYLE[status(f)] ?? STYLE.UNKNOWN, c = LAYER[name]
    o.push(`<path d="${parts(f.geometry).map((p) => pathOf(p, true)).join('')}" fill="${outline ? '#cfd6d8' : c.fill}" fill-opacity="${outline ? 0.5 : st.fo}" stroke="${outline ? '#8b9599' : c.stroke}" stroke-width="${st.sw}" stroke-dasharray="${st.dash}"/>`)
  })
  poly('buildings'); poly('beaches'); poly('parks'); poly('plan-blocks')
  return o.join('')
}
function drawBoundary(stroke = '#c0392b') {
  return `<path d="${pathOf([bRing], true)}" fill="none" stroke="${stroke}" stroke-width="2.6" stroke-dasharray="11 6"/>`
}
function drawLandmarkDots() {
  return L.landmarks.map((f) => { const [x, y] = px(f.geometry.coordinates); return `<circle cx="${num(x)}" cy="${num(y)}" r="3.4" fill="#fff" stroke="#243e3d" stroke-width="1.4"/>` }).join('')
}
function drawLabels() {
  const o = []
  const halo = 'paint-order="stroke" stroke="#fff" stroke-width="3.5" stroke-linejoin="round"'
  L['plan-blocks'].forEach((f) => {
    const [x, y] = px(ringCentroid(parts(f.geometry)[0][0]))
    o.push(`<text x="${num(x)}" y="${num(y + 3.5)}" font-size="10.5" font-weight="700" text-anchor="middle" fill="#6e1f17" ${halo}>${esc(f.properties?.levels ?? '')}F</text>`)
  })
  L.parks.forEach((f) => {
    const [x, y] = px(ringCentroid(parts(f.geometry)[0][0]))
    const name = String(f.properties?.name ?? f.id).split(' — ')[0].replace('Công viên ', 'CV ')
    o.push(`<text x="${num(x)}" y="${num(y)}" font-size="11" font-weight="700" text-anchor="middle" fill="#1f5a2a" ${halo}>${esc(name)}</text>`)
  })
  L.landmarks.forEach((f) => {
    const [x, y] = px(f.geometry.coordinates)
    o.push(`<circle cx="${num(x)}" cy="${num(y)}" r="3.4" fill="#fff" stroke="#243e3d" stroke-width="1.4"/>`)
    o.push(`<text x="${num(x + 5)}" y="${num(y - 4)}" font-size="9" fill="#243e3d" ${halo}>${esc(f.properties?.amenity_id ?? '')}</text>`)
  })
  return o.join('')
}

/* ---------------- lưới tọa độ ---------------- */
const niceStep = (span, target) => { const raw = span / target, p = 10 ** Math.floor(Math.log10(raw)); return [1, 2, 5, 10].map((m) => m * p).find((s) => s >= raw) ?? raw }
const lbl = (x, y, t, anchor = 'middle', extra = '') => `<text x="${num(x)}" y="${num(y)}" font-size="11" fill="#33474a" text-anchor="${anchor}" ${extra}>${esc(t)}</text>`

/** system: 'utm' | 'game' | 'lonlat'; side: 'bl' (nhãn dưới/trái) hoặc 'tr' (nhãn trên/phải). Trả về { lines, labels }. */
function grid(system, side, { draw = true } = {}) {
  const gl = [], tx = []
  const bottom = FY + FH, right = FX + FW
  const put = (isX, pos, text) => {
    if (side === 'bl') tx.push(isX ? lbl(pos, bottom + 17, text) : lbl(FX - 8, pos + 4, text, 'end'))
    else tx.push(isX ? lbl(pos, FY - 8, text) : lbl(right + 8, pos + 4, text, 'start'))
  }
  const style = (c) => `stroke="${c}" stroke-width="0.8" fill="none"`
  if (system === 'utm') {
    const step = 200
    for (let e = Math.ceil(view.e0 / step) * step; e <= view.e1; e += step) { const x = px([e, view.n0])[0]; if (draw) gl.push(`<path d="M${num(x)} ${FY}V${bottom}" ${style('#7c9aa0')} stroke-dasharray="2 4"/>`); put(true, x, `E ${thin(e)}`) }
    for (let n = Math.ceil(view.n0 / step) * step; n <= view.n1; n += step) { const y = px([view.e0, n])[1]; if (draw) gl.push(`<path d="M${FX} ${num(y)}H${right}" ${style('#7c9aa0')} stroke-dasharray="2 4"/>`); put(false, y, `N ${thin(n)}`) }
  } else if (system === 'game') {
    const step = 1
    const g0 = toGame([view.e0, view.n0]), g1 = toGame([view.e1, view.n1])
    for (let x = Math.ceil(g0[0] / step) * step; x <= g1[0]; x += step) { const X = px(fromGame([x, g0[1]]))[0]; if (draw) gl.push(`<path d="M${num(X)} ${FY}V${bottom}" ${style('#b6783a')} stroke-dasharray="2 4"/>`); put(true, X, `x ${x}`) }
    for (let z = Math.ceil(g0[1] / step) * step; z <= g1[1]; z += step) { const Y = px(fromGame([g0[0], z]))[1]; if (draw) gl.push(`<path d="M${FX} ${num(Y)}H${right}" ${style('#b6783a')} stroke-dasharray="2 4"/>`); put(false, Y, `z ${z}`) }
  } else {
    const corners = [[view.e0, view.n0], [view.e1, view.n0], [view.e0, view.n1], [view.e1, view.n1]].map(utm48ToLonLat)
    const lons = corners.map((c) => c[0]), lats = corners.map((c) => c[1])
    const step = 0.005
    const lat0 = Math.min(...lats) - 0.01, lat1 = Math.max(...lats) + 0.01, lon0 = Math.min(...lons) - 0.01, lon1 = Math.max(...lons) + 0.01
    for (let lon = Math.ceil(Math.min(...lons) / step) * step; lon <= Math.max(...lons); lon += step) {
      const a = px(lonLatToUtm48([lon, lat0])), b = px(lonLatToUtm48([lon, lat1]))
      if (draw) gl.push(`<path d="M${num(a[0])} ${num(a[1])}L${num(b[0])} ${num(b[1])}" ${style('#4f7fc0')} stroke-dasharray="6 5"/>`)
      const t = (FY - a[1]) / (b[1] - a[1]), x = a[0] + t * (b[0] - a[0])
      if (x > FX + 20 && x < right - 20) put(true, x, `${lon.toFixed(3)}°E`)
    }
    for (let lat = Math.ceil(Math.min(...lats) / step) * step; lat <= Math.max(...lats); lat += step) {
      const a = px(lonLatToUtm48([lon0, lat])), b = px(lonLatToUtm48([lon1, lat]))
      if (draw) gl.push(`<path d="M${num(a[0])} ${num(a[1])}L${num(b[0])} ${num(b[1])}" ${style('#4f7fc0')} stroke-dasharray="6 5"/>`)
      const t = (right - a[0]) / (b[0] - a[0]), y = a[1] + t * (b[1] - a[1])
      if (y > FY + 20 && y < bottom - 20) put(false, y, `${lat.toFixed(3)}°N`)
    }
  }
  return { lines: gl.join(''), labels: tx.join('') }
}

/* ---------------- tỷ lệ, hướng Bắc ---------------- */
function scaleBar(unit = 'm') {
  const o = [], x0 = FX + 24, y0 = FY + FH - 34
  const meters = unit === 'game' ? 1 / S : 200
  const w = meters * ppm
  o.push(`<rect x="${x0 - 12}" y="${y0 - 34}" width="${num(w + 150)}" height="58" fill="#fff" fill-opacity="0.85" rx="6"/>`)
  o.push(`<path d="M${x0} ${y0}h${num(w)}" stroke="#243e3d" stroke-width="5"/><path d="M${x0} ${y0 - 8}v16M${num(x0 + w)} ${y0 - 8}v16" stroke="#243e3d" stroke-width="2"/>`)
  o.push(lbl(x0, y0 - 14, '0', 'middle', 'font-weight="700"'))
  o.push(lbl(x0 + w, y0 - 14, unit === 'game' ? '1 đơn vị game' : '200 m', 'middle', 'font-weight="700"'))
  o.push(lbl(x0 + w + 16, y0 + 4, unit === 'game' ? `= ${Math.round(meters)} m thực tế` : `1 px ≈ ${num(1 / ppm, 2)} m trên ảnh`, 'start'))
  return o.join('')
}
function northArrow() {
  const x = FX + FW - 60, y = FY + 70
  return `<g><rect x="${x - 36}" y="${y - 52}" width="72" height="116" fill="#fff" fill-opacity="0.85" rx="6"/>
  <path d="M${x} ${y - 38}L${x + 13} ${y + 8}L${x} ${y}L${x - 13} ${y + 8}Z" fill="#243e3d"/>
  <text x="${x}" y="${y - 42}" font-size="16" font-weight="700" text-anchor="middle" fill="#243e3d">N</text>
  <text x="${x}" y="${y + 24}" font-size="9.5" text-anchor="middle" fill="#33474a">Bắc lưới UTM</text>
  <text x="${x}" y="${y + 37}" font-size="9" text-anchor="middle" fill="#33474a">Bắc thật lệch</text>
  <text x="${x}" y="${y + 49}" font-size="9" text-anchor="middle" fill="#33474a">${num(Math.abs(convergence), 2)}° về Tây</text></g>`
}

/* ---------------- bảng bên phải ---------------- */
class Panel {
  constructor() { this.y = FY; this.o = [] }
  h(t) { this.y += 6; this.o.push(`<text x="${PX}" y="${this.y + 14}" font-size="14" font-weight="700" fill="#243e3d">${esc(t)}</text><path d="M${PX} ${this.y + 21}h${PW}" stroke="#c9d3cc"/>`); this.y += 32 }
  t(t, { size = 11.5, color = '#33474a', weight = 400, dy = 16 } = {}) { this.o.push(`<text x="${PX}" y="${this.y + 11}" font-size="${size}" font-weight="${weight}" fill="${color}">${esc(t)}</text>`); this.y += dy }
  raw(svg, h) { this.o.push(svg); this.y += h }
  swatch(kind, text) {
    const y = this.y, c = LAYER[kind] ?? {}
    let s = ''
    if (kind === 'boundary') s = `<path d="M${PX} ${y + 8}h34" stroke="#c0392b" stroke-width="2.6" stroke-dasharray="9 5"/>`
    else if (kind === 'coast') s = `<path d="M${PX} ${y + 8}h34" stroke="#3b95a8" stroke-width="2"/>`
    else if (kind === 'road') s = `<path d="M${PX} ${y + 8}h34" stroke="#b8a77f" stroke-width="5.6" stroke-linecap="round"/><path d="M${PX} ${y + 8}h34" stroke="#f6edd3" stroke-width="4" stroke-linecap="round"/>`
    else if (kind === 'landmark') s = `<circle cx="${PX + 17}" cy="${y + 8}" r="4" fill="#fff" stroke="#243e3d" stroke-width="1.4"/>`
    else if (kind === 'plaza') s = `<rect x="${PX}" y="${y + 1}" width="34" height="14" fill="none" stroke="#999" stroke-dasharray="1.5 3"/>`
    else if (c.fill) s = `<rect x="${PX}" y="${y + 1}" width="34" height="14" fill="${c.fill}" fill-opacity="0.45" stroke="${c.stroke}" stroke-width="1.4" stroke-dasharray="5 3"/>`
    this.o.push(s + `<text x="${PX + 46}" y="${y + 12}" font-size="11.5" fill="#33474a">${esc(text)}</text>`); this.y += 21
  }
}
function legendBlock(p) {
  p.h('Chú giải lớp dữ liệu')
  p.swatch('boundary', 'Ranh giới dự án — ESTIMATED (số hóa từ brochure)')
  p.swatch('coast', 'Đường bờ biển nền (OSM) — chưa đối chiếu')
  p.swatch('road', 'Đường giao thông nền (OSM) — chưa đối chiếu')
  p.swatch('buildings', LAYER.buildings.label)
  p.swatch('plan-blocks', LAYER['plan-blocks'].label)
  p.swatch('parks', 'Công viên — ESTIMATED')
  p.swatch('beaches', 'Bãi biển quy hoạch — ESTIMATED')
  p.swatch('landmark', 'Điểm tiện ích (số = amenity_id) — ESTIMATED')
  p.swatch('plaza', 'Quảng trường: CHƯA có dữ liệu riêng (UNKNOWN)')
  p.y += 4
  p.t('Nét viền thể hiện độ tin cậy:', { weight: 700 })
  p.raw(`<path d="M${PX} ${p.y + 8}h50" stroke="#555" stroke-width="1.6"/><text x="${PX + 60}" y="${p.y + 12}" font-size="11.5" fill="#33474a">VERIFIED (≥ 2 nguồn độc lập đã đối chiếu)</text>
    <path d="M${PX} ${p.y + 29}h50" stroke="#555" stroke-width="1.6" stroke-dasharray="5 3"/><text x="${PX + 60}" y="${p.y + 33}" font-size="11.5" fill="#33474a">ESTIMATED (1 nguồn hoặc số hóa từ tài liệu)</text>
    <path d="M${PX} ${p.y + 50}h50" stroke="#555" stroke-width="1.6" stroke-dasharray="1.5 3"/><text x="${PX + 60}" y="${p.y + 54}" font-size="11.5" fill="#33474a">UNKNOWN (chưa có dữ liệu đáng tin cậy)</text>`, 64)
}
function statsBlock(p) {
  p.h('Thống kê theo lớp')
  const names = [['boundary', 'Ranh giới'], ['coastline', 'Bờ biển'], ['roads', 'Đường'], ['buildings', 'Footprint'], ['plan-blocks', 'Khối QH'], ['parks', 'Công viên'], ['beaches', 'Bãi biển'], ['landmarks', 'Tiện ích']]
  const cols = [PX, PX + 150, PX + 215, PX + 305, PX + 405, PX + 500]
  const head = ['Lớp', 'Số lượng', 'VERIFIED', 'ESTIMATED', 'UNKNOWN']
  p.raw(head.map((h, i) => `<text x="${cols[i]}" y="${p.y + 11}" font-size="11" font-weight="700" fill="#243e3d">${h}</text>`).join(''), 18)
  for (const [k, label] of names) {
    const c = { VERIFIED: 0, ESTIMATED: 0, UNKNOWN: 0 }
    L[k].forEach((f) => { c[status(f)] = (c[status(f)] ?? 0) + 1 })
    const row = [label, L[k].length, c.VERIFIED, c.ESTIMATED, c.UNKNOWN]
    p.raw(row.map((v, i) => `<text x="${cols[i]}" y="${p.y + 11}" font-size="11.5" fill="#33474a">${v}</text>`).join(''), 17)
  }
}
function metaBlock(p, extraLines = []) {
  p.h('Hệ tọa độ và nguồn dữ liệu')
  const ll = utm48ToLonLat(O)
  p.t('Dữ liệu đầu vào: WGS84 (EPSG:4326); xử lý hình học: UTM 48N (EPSG:32648).')
  p.t(`Gốc game: E ${num(O[0], 2)}, N ${num(O[1], 2)}  (${num(ll[1], 5)}°N, ${num(ll[0], 5)}°E)`)
  p.t(`Tỷ lệ game: ${S} đơn vị/mét  (1 đơn vị = ${num(1 / S, 0)} m);  x = Đông, z = Bắc.`)
  for (const l of extraLines) p.t(l)
  p.t('Nguồn: OpenStreetMap (ODbL), Overture Maps, Copernicus GLO-30,', { dy: 15 })
  p.t('brochure Xanh Island tr.14, ĐTM Hải Phòng (Quyết định 511/QĐ-UBND).', { dy: 15 })
  if (qaReport?.sourceInventory?.retrievedAt) p.t(`Ngày thu thập dữ liệu nền: ${qaReport.sourceInventory.retrievedAt.slice(0, 10)}.`)
}
function statusBlock(p) {
  const c = report.counts ?? {}
  const failing = report.results.filter((r) => r.status === 'FAIL' || r.status === 'BLOCKED').map((r) => r.id).join(', ')
  p.h('Trạng thái nghiệm thu')
  p.t(`CHƯA ĐẠT — ${Object.entries(c).map(([k, v]) => `${k}: ${v}`).join(', ')}`, { weight: 700, color: '#9c2f23' })
  p.t(`Chưa đạt: ${failing || 'không có'}  (chi tiết: qa/reports/validation-report.md)`, { dy: 15 })
  p.t('Chưa được dựng 3D khi 2D chưa nghiệm thu (CONTEXT.md mục 2.6).', { dy: 15 })
}

/* ---------------- ghép trang ---------------- */
function page({ title, subtitle, layersSvg, gridA, gridB, scale, panel, note }) {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" font-family="Arial, 'DejaVu Sans', sans-serif">
<defs><clipPath id="clip"><rect x="${FX}" y="${FY}" width="${FW}" height="${FH}"/></clipPath></defs>
<rect width="${W}" height="${H}" fill="#f7f8f4"/>
<text x="${FX}" y="46" font-size="12" font-weight="700" fill="#6b8a85" letter-spacing="2">XANH ISLAND · BẢN ĐỒ ĐỐI CHIẾU 2D PHỤC VỤ NGHIỆM THU</text>
<text x="${FX}" y="84" font-size="30" font-weight="700" fill="#243e3d">${esc(title)}</text>
<text x="${FX}" y="110" font-size="14" fill="#4b5f5c">${esc(subtitle)}</text>
<rect x="${FX}" y="${FY}" width="${FW}" height="${FH}" fill="#d6e8ee"/>
<g clip-path="url(#clip)">${gridA.lines}${gridB.lines}${layersSvg}</g>
<rect x="${FX}" y="${FY}" width="${FW}" height="${FH}" fill="none" stroke="#5c7773" stroke-width="1.5"/>
${gridA.labels}${gridB.labels}${scale}${northArrow()}
${panel.o.join('')}
<text x="${FX}" y="${H - 30}" font-size="11" fill="#6b5a3a" font-weight="700">${esc(note)}</text>
<text x="${FX}" y="${H - 14}" font-size="10.5" fill="#6b7d78">© OpenStreetMap contributors · Overture Maps · Sun Group (tài liệu tham chiếu) · Tạo bằng scripts/build-acceptance-maps.mjs lúc ${new Date().toISOString().slice(0, 16).replace('T', ' ')} UTC</text>
</svg>`
}
const NOTE = 'RANH GIỚI, CÔNG VIÊN, KHỐI QUY HOẠCH VÀ TIỆN ÍCH ĐƯỢC SỐ HÓA TỪ BROCHURE KHÔNG CÓ TỌA ĐỘ (ESTIMATED); CHƯA CÓ ĐIỂM KIỂM TRA ĐỘC LẬP.'

/* ================= Bản đồ 1: GIS gốc ================= */
const maps = []
{
  const p = new Panel()
  legendBlock(p); statsBlock(p); metaBlock(p, ['Lưới: UTM 200 m (dưới/trái); kinh/vĩ độ 0.005° (trên/phải).'])
  statusBlock(p)
  maps.push({
    name: '01-gis-source',
    svg: page({
      title: 'Bản đồ 1 — Dữ liệu GIS gốc', subtitle: 'EPSG:32648 (UTM 48N), nhãn lưới kinh/vĩ độ WGS84 · chưa chuyển sang tọa độ game',
      layersSvg: drawBase() + drawBoundary() + drawLabels(), gridA: grid('utm', 'bl'), gridB: grid('lonlat', 'tr'), scale: scaleBar('m'), panel: p, note: NOTE,
    }),
  })
}

/* ================= Bản đồ 2: tọa độ game ================= */
{
  const p = new Panel()
  legendBlock(p)
  p.h('Biến đổi GIS → game')
  p.t(`x = (E − ${num(O[0], 2)}) × ${S}`, { size: 12, weight: 700 })
  p.t(`z = (N − ${num(O[1], 2)}) × ${S}`, { size: 12, weight: 700 })
  p.t('Một gốc và một tỷ lệ cho mọi lớp; không xoay, không kéo giãn.', { dy: 18 })
  const bounds = [['Cực Bắc', bRing.reduce((a, b) => (b[1] > a[1] ? b : a))], ['Cực Nam', bRing.reduce((a, b) => (b[1] < a[1] ? b : a))], ['Cực Đông', bRing.reduce((a, b) => (b[0] > a[0] ? b : a))], ['Cực Tây', bRing.reduce((a, b) => (b[0] < a[0] ? b : a))]]
  p.t('Đỉnh ranh giới dự án (UTM → game):', { weight: 700 })
  for (const [lab, v] of bounds) { const g = toGame(v); p.t(`${lab}: E ${thin(v[0])}, N ${thin(v[1])}  →  x ${num(g[0], 4)}, z ${num(g[1], 4)}`, { size: 11, dy: 15 }) }
  p.y += 6
  const t02 = report.results.find((r) => r.id === 'T02')
  p.t(`Sai số chuyển đổi hai chiều tối đa: ${t02 ? fmtMm(t02.metrics.maxUtmGameRoundTripMm) : '?'} (ngưỡng 1 mm).`, { dy: 15 })
  p.t('Chỉ xác nhận phép toán, không xác nhận vị trí địa lý.', { dy: 15 })
  metaBlock(p); statusBlock(p)
  maps.push({
    name: '02-game-coordinates',
    svg: page({
      title: 'Bản đồ 2 — Dữ liệu sau khi chuyển sang tọa độ game', subtitle: `Lưới tọa độ game (x, z) mỗi 1 đơn vị = ${num(1 / S, 0)} m · nhãn trên/phải: UTM 48N để đối chiếu`,
      layersSvg: drawBase() + drawBoundary() + drawLabels(), gridA: grid('game', 'bl'), gridB: grid('utm', 'tr', { draw: false }), scale: scaleBar('game'), panel: p, note: NOTE,
    }),
  })
}

/* ================= Bản đồ 3: chồng lớp ================= */
{
  // GIS gốc (đặc) + GIS suy ngược từ tọa độ game (cam, nét đứt)
  const rt = (c) => fromGame(toGame(c))
  const mapDeep = (v) => (typeof v[0] === 'number' ? rt(v) : v.map(mapDeep))
  let maxErr = 0, nPts = 0
  const walk = (v) => { if (typeof v[0] === 'number') { const r = rt(v); maxErr = Math.max(maxErr, Math.hypot(r[0] - v[0], r[1] - v[1])); nPts++ } else v.forEach(walk) }
  const back = []
  for (const k of Object.keys(L)) for (const f of L[k]) {
    walk(f.geometry.coordinates)
    const g = { type: f.geometry.type, coordinates: mapDeep(f.geometry.coordinates) }
    if (g.type === 'Point') back.push(`<circle cx="${px(g.coordinates)[0].toFixed(1)}" cy="${px(g.coordinates)[1].toFixed(1)}" r="6" fill="none" stroke="#e67e22" stroke-width="1.4" stroke-dasharray="2 2"/>`)
    else back.push(`<path d="${pathOf(g.type === 'LineString' || g.type === 'MultiLineString' ? lines(g) : parts(g).flat(), g.type.includes('Polygon'))}" fill="none" stroke="#e67e22" stroke-width="1.5" stroke-dasharray="6 3" opacity="0.95"/>`)
  }
  const p = new Panel()
  p.h('Chú giải chồng lớp')
  p.raw(`<path d="M${PX} ${p.y + 8}h50" stroke="#243e3d" stroke-width="2.4"/><text x="${PX + 60}" y="${p.y + 12}" font-size="11.5" fill="#33474a">GIS gốc (UTM 48N)</text>
  <path d="M${PX} ${p.y + 29}h50" stroke="#e67e22" stroke-width="2" stroke-dasharray="6 3"/><text x="${PX + 60}" y="${p.y + 33}" font-size="11.5" fill="#33474a">GIS suy ngược từ tọa độ game (game → UTM)</text>`, 44)
  p.t('Nếu hai lớp lệch nhau, nét cam sẽ tách khỏi lớp gốc.', { dy: 22 })
  p.h('Kết quả đối chiếu số học')
  p.t(`${nPts} đỉnh/điểm của ${Object.values(L).reduce((a, b) => a + b.length, 0)} đối tượng được chuyển đi-về.`)
  p.t(`Sai lệch tối đa: ${fmtMm(maxErr * 1000)}  (ngưỡng 1 mm).`, { weight: 700 })
  p.t('Lưu ý: hai lớp trùng nhau theo thiết kế vì cùng một phép biến đổi', { dy: 15 })
  p.t('tuyến tính. Kết quả này KHÔNG chứng minh vị trí địa lý đúng;', { dy: 15 })
  p.t('điều đó cần điểm kiểm tra độc lập (T03).', { dy: 22 })
  const t03 = report.results.find((r) => r.id === 'T03')
  p.t(`Điểm kiểm tra độc lập: ${t03?.metrics?.checkpoints ?? 0} / ≥ ${t03?.metrics?.required ?? 6}  — ${t03?.status ?? 'BLOCKED'}`, { weight: 700, color: '#9c2f23' })
  p.t('Điểm neo đã dùng để nắn ảnh quy hoạch: 2 (không dùng để kiểm chứng).', { dy: 15 })
  const sc = qaReport?.measurements
  if (sc?.masterplanObservedScaleMetersPerPixel) {
    p.t(`Tỷ lệ ảnh quy hoạch: quan sát ${num(sc.masterplanObservedScaleMetersPerPixel, 4)} m/px, đang áp ${num(sc.masterplanAppliedScaleMetersPerPixel, 2)} m/px`, { dy: 15 })
    p.t(`(lệch ${num(sc.masterplanScaleDifferencePercent, 2)}%) — cần quyết định xử lý trước khi nghiệm thu.`, { dy: 15 })
  }
  p.y += 8
  metaBlock(p, ['Lưới: UTM 200 m (dưới/trái); tọa độ game mỗi 1 đơn vị (trên/phải).']); statusBlock(p)
  maps.push({
    name: '03-overlay',
    svg: page({
      title: 'Bản đồ 3 — Chồng lớp GIS gốc và GIS suy ngược từ tọa độ game', subtitle: 'Nhãn dưới/trái: UTM 48N · nhãn trên/phải: tọa độ game (x, z)',
      layersSvg: drawBase() + drawBoundary() + drawLandmarkDots() + back.join(''), gridA: grid('utm', 'bl'), gridB: grid('game', 'tr'), scale: scaleBar('m'), panel: p, note: NOTE,
    }),
  })
}

/* ================= Bản đồ 4: xung đột ================= */
{
  const mk = (x, y, label, color) => `<circle cx="${num(x)}" cy="${num(y)}" r="11.5" fill="${color}" stroke="#fff" stroke-width="2"/><text x="${num(x)}" y="${num(y + 3.8)}" font-size="10" font-weight="700" fill="#fff" text-anchor="middle">${esc(label)}</text>`
  const rows = [], marks = [], hl = []
  const layerOf = (id) => String(id).split(':')[0]
  const featById = (id) => {
    const [layer, ...rest] = String(id).split(':'), key = rest.join(':')
    return (L[layer] ?? []).find((f, i) => String(f.id ?? `#${i}`) === key)
  }
  const outline = (id, color, w = 3) => { const f = featById(id); if (f && f.geometry.type !== 'Point') hl.push(`<path d="${parts(f.geometry).map((q) => pathOf(q, true)).join('')}" fill="${color}" fill-opacity="0.18" stroke="${color}" stroke-width="${w}"/>`) }
  // A: ranh giới
  let a = 0
  const lm = conflicts.outsideBoundary.filter((c) => c.layer === 'landmarks')
  for (const c of conflicts.outsideBoundary.filter((c) => c.layer !== 'landmarks')) {
    a++; outline(c.id, '#c0392b', 3.4)
    const [x, y] = px(c.at); marks.push(mk(x, y, `A${a}`, '#c0392b'))
    rows.push([`A${a}`, c.kind === 'outside' ? 'Ngoài ranh giới' : 'Cắt qua ranh giới', shortId(c.id), '#c0392b'])
  }
  for (const c of lm) { const [x, y] = px(c.at); hl.push(`<circle cx="${num(x)}" cy="${num(y)}" r="9" fill="none" stroke="#c0392b" stroke-width="2.4"/>`) }
  if (lm.length) rows.push(['○', `${lm.length} tiện ích ngoài ranh giới`, lm.map((c) => c.name ?? c.id.split(':')[1]).slice(0, 2).join(', ') + '…', '#c0392b'])
  // B: chồng lấn
  let b = 0
  for (const c of conflicts.overlaps) {
    b++; const col = c.footprintConflict ? '#d35400' : '#e0a100'
    outline(c.a, col, 2); outline(c.b, col, 2)
    if (c.at) { const [x, y] = px(c.at); marks.push(mk(x, y, `B${b}`, col)) }
    rows.push([`B${b}`, `${c.kind} ${num(c.overlapM2, 0)} m²`, `${shortId(c.a)} ↔ ${shortId(c.b)}`, col])
  }
  // C: đường xuyên footprint
  let cc = 0
  for (const c of conflicts.roadInFootprint) {
    cc++
    for (const [s, e] of c.pieces ?? []) hl.push(`<path d="M${pt(s)}L${pt(e)}" stroke="#8e24aa" stroke-width="6" stroke-linecap="round"/>`)
    outline(c.target, '#8e24aa', 2)
    const mid = c.pieces?.[0] ? [(c.pieces[0][0][0] + c.pieces[0][1][0]) / 2, (c.pieces[0][0][1] + c.pieces[0][1][1]) / 2] : null
    if (mid) { const [x, y] = px(mid); marks.push(mk(x, y, `C${cc}`, '#8e24aa')) }
    rows.push([`C${cc}`, `Đường xuyên khối ${num(c.insideM, 0)} m`, `${shortId(c.road)} ↔ ${shortId(c.target)}`, '#8e24aa'])
  }
  const p = new Panel()
  p.h('Chú giải xung đột')
  p.t('A  Đối tượng dự án ngoài/cắt qua ranh giới (đỏ)', { color: '#c0392b', weight: 700, dy: 15 })
  p.t('B  Chồng lấn: cam = footprint; vàng = công viên/bãi biển', { color: '#b45309', weight: 700, dy: 15 })
  p.t('C  Đường đi xuyên footprint (tím)', { color: '#8e24aa', weight: 700, dy: 18 })
  p.t(`Tổng: ${a + lm.length} ngoài/cắt ranh giới, ${b} chồng lấn, ${cc} đường xuyên khối.`, { dy: 15 })
  p.t('Diện tích chồng lấn là xấp xỉ lấy mẫu lưới. Nền: ranh giới và khối', { dy: 14 })
  p.t('quy hoạch đều ESTIMATED nên đây là mâu thuẫn dữ liệu, chưa kết luận lỗi.', { dy: 14 })
  p.t('Không tự dịch chuyển hay cắt xén đối tượng để "cho khớp".', { dy: 20 })
  p.h(`Danh sách (${rows.length} dòng)`)
  const rh = Math.min(17, Math.max(13, (FY + FH - p.y - 150) / Math.max(rows.length, 1)))
  for (const [id, kind, obj, col] of rows) {
    p.raw(`<rect x="${PX}" y="${p.y + 1}" width="30" height="${rh - 3}" rx="3" fill="${col}"/><text x="${PX + 15}" y="${p.y + rh - 5}" font-size="10" font-weight="700" fill="#fff" text-anchor="middle">${esc(id)}</text>
      <text x="${PX + 38}" y="${p.y + rh - 5}" font-size="10.5" fill="#243e3d" font-weight="700">${esc(kind)}</text>
      <text x="${PX + 205}" y="${p.y + rh - 5}" font-size="10" fill="#33474a">${esc(obj.length > 56 ? obj.slice(0, 55) + '…' : obj)}</text>`, rh)
  }
  p.y += 10
  statusBlock(p)
  maps.push({
    name: '04-conflicts',
    svg: page({
      title: 'Bản đồ 4 — Xung đột phát hiện bởi bộ kiểm tra tự động', subtitle: 'Nguồn: qa/reports/validation-report.json (T06 ngoài ranh giới, T07 chồng lấn, T08 đường xuyên footprint)',
      layersSvg: drawBase({ fade: 0.55, outline: true }) + drawBoundary('#7f8c8d') + hl.join('') + marks.join(''), gridA: grid('utm', 'bl'), gridB: grid('lonlat', 'tr'), scale: scaleBar('m'), panel: p, note: NOTE,
    }),
  })
}

/* ---------------- xuất file ---------------- */
await mkdir(OUT, { recursive: true })
for (const m of maps) {
  await writeFile(path.join(OUT, `${m.name}.svg`), m.svg)
  await sharp(Buffer.from(m.svg), { density: 110 }).png().toFile(path.join(OUT, `${m.name}.png`))
  console.log(`✔ ${path.relative(ROOT, path.join(OUT, m.name))}.{svg,png}`)
}
