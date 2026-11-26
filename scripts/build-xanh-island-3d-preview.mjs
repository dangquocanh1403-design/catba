import { readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import sharp from 'sharp'

const root = new URL('../public/geodata/processed/xanh-island/', import.meta.url)
const out = new URL('../public/geodata/preview/xanh-island/', import.meta.url)
const load = async (name) => JSON.parse(await readFile(new URL(`${name}.geojson`, root), 'utf8'))
const [boundary, parks, beaches, blocks, landmarks] = await Promise.all([
  load('boundary'), load('parks'), load('beaches'), load('plan-blocks'), load('landmarks'),
])

const ring = boundary.features[0].geometry.coordinates[0]
const allPoints = [
  ...ring,
  ...parks.features.flatMap((feature) => feature.geometry.coordinates[0]),
  ...blocks.features.flatMap((feature) => feature.geometry.coordinates[0]),
]
const bounds = allPoints.reduce((value, [east, north]) => ({
  minE: Math.min(value.minE, east), maxE: Math.max(value.maxE, east),
  minN: Math.min(value.minN, north), maxN: Math.max(value.maxN, north),
}), { minE: Infinity, maxE: -Infinity, minN: Infinity, maxN: -Infinity })
const center = [(bounds.minE + bounds.maxE) / 2, (bounds.minN + bounds.maxN) / 2]
const width = 1600, height = 1000, mapCenter = [790, 515]
const isoScale = 0.72
const project = ([east, north], elevation = 0) => [
  mapCenter[0] + ((east - center[0]) - (north - center[1])) * isoScale,
  mapCenter[1] - ((east - center[0]) + (north - center[1])) * isoScale * 0.48 - elevation * 1.24,
]
const fmt = ([x, y]) => `${x.toFixed(1)},${y.toFixed(1)}`
const polygonPath = (points, elevation = 0) => `${points.map((point, index) => `${index ? 'L' : 'M'}${fmt(project(point, elevation))}`).join('')}Z`
const escape = (value) => String(value).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;')

const projectBoundary = ring.slice(0, -1)
const slabDepth = 25
const slabWall = projectBoundary.map((point, index) => {
  const next = projectBoundary[(index + 1) % projectBoundary.length]
  const a = project(point), b = project(next), c = project(next); c[1] += slabDepth
  const d = project(point); d[1] += slabDepth
  const centerX = (a[0] + b[0]) / 2
  return `<path d="M${fmt(a)}L${fmt(b)}L${fmt(c)}L${fmt(d)}Z" fill="${centerX < mapCenter[0] ? '#66866f' : '#587b67'}" stroke="#496a5a" stroke-width="1"/>`
}).join('')
const base = `<path d="${polygonPath(projectBoundary)}" fill="#b7c997" stroke="#f3e7c6" stroke-width="4" stroke-linejoin="round"/>`
const beachMarkup = beaches.features.map((feature) => `<path d="${polygonPath(feature.geometry.coordinates[0])}" fill="#f0d795" stroke="#d7b66c" stroke-width="2"/>`).join('')
const parkColors = ['#82b982', '#72b59a', '#9bc87b', '#77a977', '#a0c781']
const parkMarkup = parks.features.map((feature, index) => `<path d="${polygonPath(feature.geometry.coordinates[0])}" fill="${parkColors[index % parkColors.length]}" fill-opacity=".9" stroke="#527c5c" stroke-width="2"/>`).join('')
const towerPalette = ['#e9e2cf', '#e5eee8', '#f2e5d5', '#ebeadf', '#dde8e9', '#efe4d2']
const buildingMarkup = blocks.features.map((feature, featureIndex) => {
  const footprint = feature.geometry.coordinates[0].slice(0, -1)
  const floors = Math.min(13, Number(feature.properties.levels) || 3)
  const elevation = 3.1 * floors
  const top = footprint.map((point) => project(point, elevation))
  const bottom = footprint.map((point) => project(point))
  const sides = footprint.map((_, index) => {
    const next = (index + 1) % footprint.length
    const shade = index % 2 ? '#aeb6ac' : '#c3c7b9'
    return `<path d="M${fmt(bottom[index])}L${fmt(bottom[next])}L${fmt(top[next])}L${fmt(top[index])}Z" fill="${shade}" stroke="#8a978b" stroke-width=".75"/>`
  }).join('')
  const color = feature.properties.display_color ?? towerPalette[featureIndex % towerPalette.length]
  const label = String(feature.properties.name ?? '')
  const centerPoint = footprint.reduce((sum, point) => [sum[0] + point[0] / footprint.length, sum[1] + point[1] / footprint.length], [0, 0])
  const [labelX, labelY] = project(centerPoint, elevation)
  const windows = footprint.map((point, index) => {
    const next = footprint[(index + 1) % footprint.length]
    const a = project(point), b = project(next)
    const t = 0.5
    const x = a[0] + (b[0] - a[0]) * t, y = a[1] + (b[1] - a[1]) * t
    return `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="2.1" fill="#8ab6b7" opacity=".9"/>`
  }).join('')
  return `${sides}<path d="${polygonPath(footprint, elevation)}" fill="${color}" stroke="#695e4e" stroke-width="1.2" stroke-linejoin="round"/>${windows}<text x="${labelX.toFixed(1)}" y="${(labelY - 7).toFixed(1)}" class="building-label">${escape(label)}</text>`
}).join('')

const amenityMarkup = landmarks.features.map((feature) => {
  const [x, y] = project(feature.geometry.coordinates)
  const number = String(feature.properties.amenity_id ?? '').padStart(2, '0')
  return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)})"><circle r="8" fill="#f4d874" stroke="#31584f" stroke-width="2"/><text y="3.2" text-anchor="middle" class="amenity-number">${escape(number)}</text></g>`
}).join('')

const north = `<g transform="translate(1430 110)"><text x="0" y="-25" text-anchor="middle" class="north">BẮC</text><path d="M0 -12L12 17L0 10L-12 17Z" fill="#244d48" stroke="#f8f2de" stroke-width="2"/><circle r="3" fill="#f5d777"/></g>`
const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">
<defs><linearGradient id="sea" x2="0" y2="1"><stop stop-color="#afd9df"/><stop offset="1" stop-color="#77b6c4"/></linearGradient><linearGradient id="panel" x2="0" y2="1"><stop stop-color="#203e45" stop-opacity=".96"/><stop offset="1" stop-color="#173238" stop-opacity=".94"/></linearGradient><filter id="shadow" x="-30%" y="-30%" width="170%" height="170%"><feDropShadow dx="0" dy="14" stdDeviation="12" flood-color="#193b3d" flood-opacity=".26"/></filter><clipPath id="siteClip"><path d="${polygonPath(projectBoundary)}"/></clipPath></defs>
<rect width="100%" height="100%" fill="url(#sea)"/><path d="M0 725Q210 650 390 740T800 723T1200 680T1600 730V1000H0Z" fill="#99c9cf" opacity=".34"/><path d="M0 835Q240 760 470 840T920 812T1300 825T1600 785" fill="none" stroke="#e5f1e7" stroke-width="3" opacity=".3"/>
<g filter="url(#shadow)">${slabWall}${base}${beachMarkup}${parkMarkup}${buildingMarkup}${amenityMarkup}</g>
<rect x="55" y="54" width="390" height="168" rx="22" fill="url(#panel)" stroke="#ffffff" stroke-opacity=".45"/><text x="84" y="95" class="eyebrow">CAT BA LIFE · MAP PREVIEW</text><text x="82" y="141" class="title">XANH ISLAND</text><text x="84" y="171" class="subtitle">Mô hình 3D isometric · Vịnh Trung tâm Cát Bà</text><text x="84" y="197" class="note">12 khối công trình · 5 công viên · 39 tiện ích tham khảo</text>
${north}
<g transform="translate(1060 770)"><rect width="470" height="178" rx="18" fill="#f8f6ea" fill-opacity=".96" stroke="#ffffff" filter="url(#shadow)"/><text x="25" y="38" class="legend-title">CHÚ GIẢI</text><rect x="26" y="58" width="18" height="13" rx="3" fill="#82b982"/><text x="56" y="70" class="legend">Công viên quy hoạch</text><rect x="26" y="84" width="18" height="13" rx="3" fill="#f0d795"/><text x="56" y="96" class="legend">Bãi biển</text><rect x="26" y="110" width="18" height="13" rx="3" fill="#e9e2cf" stroke="#8a978b"/><text x="56" y="122" class="legend">Khối công trình nổi khối</text><circle cx="35" cy="149" r="8" fill="#f4d874" stroke="#31584f"/><text x="56" y="153" class="legend">Điểm tiện ích được đánh số</text></g>
<text x="57" y="963" class="footnote">BỐ CỤC THAM KHẢO · Ranh giới, vị trí công trình và tiện ích số hóa từ hình tổng mặt bằng; cần đối chiếu hồ sơ 1:500 / hiện trạng.</text>
<style>.eyebrow{font:700 12px Arial,sans-serif;letter-spacing:2.1px;fill:#e9d796}.title{font:800 32px Arial,sans-serif;letter-spacing:1px;fill:#fff}.subtitle{font:500 15px Arial,sans-serif;fill:#dae9e2}.note{font:500 12px Arial,sans-serif;fill:#bcd0c8}.building-label{font:600 9px Arial,sans-serif;fill:#28453f;paint-order:stroke;stroke:#f8f2df;stroke-width:2.7px;stroke-linejoin:round;text-anchor:middle}.amenity-number{font:700 6px Arial,sans-serif;fill:#294b47}.north{font:800 12px Arial,sans-serif;fill:#254d47;letter-spacing:1px}.legend-title{font:800 14px Arial,sans-serif;fill:#34564d;letter-spacing:1px}.legend{font:500 12px Arial,sans-serif;fill:#49645b}.footnote{font:600 10px Arial,sans-serif;fill:#284c49;letter-spacing:.2px}</style></svg>`

await writeFile(new URL('xanh-island-3d-preview.svg', out), svg)
await sharp(Buffer.from(svg)).png().toFile(fileURLToPath(new URL('xanh-island-3d-preview.png', out)))
console.log(`Wrote Xanh Island 3D preview from ${blocks.features.length} blocks, ${parks.features.length} parks and ${landmarks.features.length} amenities.`)
