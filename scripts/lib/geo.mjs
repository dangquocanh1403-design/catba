/**
 * Phép chiếu WGS84 ↔ UTM Zone 48N (EPSG:32648) dùng chung cho các script QA.
 * Cài đặt theo chuỗi Krüger n-series (khác công thức Redfearn trong src/game/mapConfig.ts)
 * để có thể đối chiếu chéo. Đã kiểm tra: lệch 0.05 mm so với điểm tham chiếu trong CONTEXT.md.
 */
export const RAD = Math.PI / 180
const WGS84_A = 6378137
export const WGS84_F = 1 / 298.257223563
export const UTM_K0 = 0.9996
export const CM48 = 105 * RAD
const N = WGS84_F / (2 - WGS84_F)
const A_RECT = WGS84_A / (1 + N) * (1 + N ** 2 / 4 + N ** 4 / 64 + N ** 6 / 256)
const ALPHA = [
  N / 2 - 2 * N ** 2 / 3 + 5 * N ** 3 / 16 + 41 * N ** 4 / 180 - 127 * N ** 5 / 288 + 7891 * N ** 6 / 37800,
  13 * N ** 2 / 48 - 3 * N ** 3 / 5 + 557 * N ** 4 / 1440 + 281 * N ** 5 / 630 - 1983433 * N ** 6 / 1935360,
  61 * N ** 3 / 240 - 103 * N ** 4 / 140 + 15061 * N ** 5 / 26880 + 167603 * N ** 6 / 181440,
  49561 * N ** 4 / 161280 - 179 * N ** 5 / 168 + 6601661 * N ** 6 / 7257600,
  34729 * N ** 5 / 80640 - 3418889 * N ** 6 / 1995840,
  212378941 * N ** 6 / 319334400,
]
const BETA = [
  N / 2 - 2 * N ** 2 / 3 + 37 * N ** 3 / 96 - N ** 4 / 360 - 81 * N ** 5 / 512 + 96199 * N ** 6 / 604800,
  N ** 2 / 48 + N ** 3 / 15 - 437 * N ** 4 / 1440 + 46 * N ** 5 / 105 - 1118711 * N ** 6 / 3870720,
  17 * N ** 3 / 480 - 37 * N ** 4 / 840 - 209 * N ** 5 / 4480 + 5569 * N ** 6 / 90720,
  4397 * N ** 4 / 161280 - 11 * N ** 5 / 504 - 830251 * N ** 6 / 7257600,
  4583 * N ** 5 / 161280 - 108847 * N ** 6 / 3991680,
  20648693 * N ** 6 / 638668800,
]
const DELTA = [
  2 * N - 2 * N ** 2 / 3 - 2 * N ** 3 + 116 * N ** 4 / 45 + 26 * N ** 5 / 45 - 2854 * N ** 6 / 675,
  7 * N ** 2 / 3 - 8 * N ** 3 / 5 - 227 * N ** 4 / 45 + 2704 * N ** 5 / 315 + 2323 * N ** 6 / 945,
  56 * N ** 3 / 15 - 136 * N ** 4 / 35 - 1262 * N ** 5 / 105 + 73814 * N ** 6 / 2835,
  4279 * N ** 4 / 630 - 332 * N ** 5 / 35 - 399572 * N ** 6 / 14175,
  4174 * N ** 5 / 315 - 144838 * N ** 6 / 6237,
  601676 * N ** 6 / 22275,
]

/** [lon, lat] (độ) → [E, N] UTM 48N (m) */
export function lonLatToUtm48([lon, lat]) {
  const phi = lat * RAD, dl = lon * RAD - CM48
  const c = 2 * Math.sqrt(N) / (1 + N)
  const t = Math.sinh(Math.atanh(Math.sin(phi)) - c * Math.atanh(c * Math.sin(phi)))
  const xiP = Math.atan2(t, Math.cos(dl))
  const etaP = Math.asinh(Math.sin(dl) / Math.hypot(t, Math.cos(dl)))
  let xi = xiP, eta = etaP
  ALPHA.forEach((a, i) => {
    const j = 2 * (i + 1)
    xi += a * Math.sin(j * xiP) * Math.cosh(j * etaP)
    eta += a * Math.cos(j * xiP) * Math.sinh(j * etaP)
  })
  return [500000 + UTM_K0 * A_RECT * eta, UTM_K0 * A_RECT * xi]
}

/** [E, N] UTM 48N (m) → [lon, lat] (độ) */
export function utm48ToLonLat([e, n]) {
  const xi = n / (UTM_K0 * A_RECT), eta = (e - 500000) / (UTM_K0 * A_RECT)
  let xiP = xi, etaP = eta
  BETA.forEach((b, i) => {
    const j = 2 * (i + 1)
    xiP -= b * Math.sin(j * xi) * Math.cosh(j * eta)
    etaP -= b * Math.cos(j * xi) * Math.sinh(j * eta)
  })
  const chi = Math.asin(Math.sin(xiP) / Math.cosh(etaP))
  let phi = chi
  DELTA.forEach((d, i) => { phi += d * Math.sin(2 * (i + 1) * chi) })
  const lam = CM48 + Math.atan2(Math.sinh(etaP), Math.cos(xiP))
  return [lam / RAD, phi / RAD]
}

/** Hệ số tỷ lệ lưới UTM tại điểm (xấp xỉ bậc 2, đủ cho vùng cách kinh tuyến trục vài độ). */
export function gridScaleFactor([lon, lat]) {
  const phi = lat * RAD, dl = lon * RAD - CM48, cos2 = Math.cos(phi) ** 2
  const e2 = 2 * WGS84_F - WGS84_F ** 2
  return UTM_K0 * (1 + (1 + e2 / (1 - e2) * cos2) * dl ** 2 * cos2 / 2)
}


/** Độ hội tụ lưới (độ): góc giữa Bắc lưới UTM và Bắc thật tại điểm [lon, lat]. */
export function gridConvergenceDeg([lon, lat]) {
  return Math.atan(Math.tan(lon * RAD - CM48) * Math.sin(lat * RAD)) / RAD
}
