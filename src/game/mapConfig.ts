export type MapPoint = readonly [x: number, z: number]
export type GeoPoint = readonly [longitude: number, latitude: number]
export type UtmPoint = readonly [easting: number, northing: number]
export type DistrictId = 'town' | 'cat-co' | 'harbor' | 'forest' | 'resort'

export interface DistrictConfig {
  id: DistrictId
  title: string
  center: MapPoint
  radius: MapPoint
  kind: 'town' | 'beach' | 'harbor' | 'forest' | 'resort'
}

const RADIANS = Math.PI / 180
const WGS84_A = 6378137
const WGS84_E2 = 0.0066943799901413165
const UTM_K0 = 0.9996
const UTM_ZONE_48_CENTRAL_MERIDIAN = 105 * RADIANS

// EPSG:32648 origin chosen at the middle of the currently mapped game extent.
// Game coordinates remain scaled for a full-island overview, while real-world
// dimensions, roads and elevations all use the same 0.00625 units-per-meter.
const MAP_ORIGIN: UtmPoint = [713384.9329515337, 2300262.0051513184]
const WORLD_UNITS_PER_METER = 0.00625

export function geoToUtm([longitude, latitude]: GeoPoint): UtmPoint {
  const phi = latitude * RADIANS, lambda = longitude * RADIANS
  const sinPhi = Math.sin(phi), cosPhi = Math.cos(phi), tanPhi = Math.tan(phi)
  const eccentricityPrimeSquared = WGS84_E2 / (1 - WGS84_E2)
  const n = WGS84_A / Math.sqrt(1 - WGS84_E2 * sinPhi * sinPhi)
  const t = tanPhi * tanPhi, c = eccentricityPrimeSquared * cosPhi * cosPhi
  const a = cosPhi * (lambda - UTM_ZONE_48_CENTRAL_MERIDIAN)
  const m = WGS84_A * (
    (1 - WGS84_E2 / 4 - 3 * WGS84_E2 ** 2 / 64 - 5 * WGS84_E2 ** 3 / 256) * phi
    - (3 * WGS84_E2 / 8 + 3 * WGS84_E2 ** 2 / 32 + 45 * WGS84_E2 ** 3 / 1024) * Math.sin(2 * phi)
    + (15 * WGS84_E2 ** 2 / 256 + 45 * WGS84_E2 ** 3 / 1024) * Math.sin(4 * phi)
    - (35 * WGS84_E2 ** 3 / 3072) * Math.sin(6 * phi)
  )
  const easting = 500000 + UTM_K0 * n * (a + (1 - t + c) * a ** 3 / 6 + (5 - 18 * t + t ** 2 + 72 * c - 58 * eccentricityPrimeSquared) * a ** 5 / 120)
  const northing = UTM_K0 * (m + n * tanPhi * (a ** 2 / 2 + (5 - t + 9 * c + 4 * c ** 2) * a ** 4 / 24 + (61 - 58 * t + t ** 2 + 600 * c - 330 * eccentricityPrimeSquared) * a ** 6 / 720))
  return [easting, northing]
}

export function utmToGeo([easting, northing]: UtmPoint): GeoPoint {
  const eccentricityPrimeSquared = WGS84_E2 / (1 - WGS84_E2)
  const x = easting - 500000, m = northing / UTM_K0
  const mu = m / (WGS84_A * (1 - WGS84_E2 / 4 - 3 * WGS84_E2 ** 2 / 64 - 5 * WGS84_E2 ** 3 / 256))
  const e1 = (1 - Math.sqrt(1 - WGS84_E2)) / (1 + Math.sqrt(1 - WGS84_E2))
  const j1 = 3 * e1 / 2 - 27 * e1 ** 3 / 32, j2 = 21 * e1 ** 2 / 16 - 55 * e1 ** 4 / 32
  const j3 = 151 * e1 ** 3 / 96, j4 = 1097 * e1 ** 4 / 512
  const fp = mu + j1 * Math.sin(2 * mu) + j2 * Math.sin(4 * mu) + j3 * Math.sin(6 * mu) + j4 * Math.sin(8 * mu)
  const sin = Math.sin(fp), cos = Math.cos(fp), tan = Math.tan(fp)
  const c1 = eccentricityPrimeSquared * cos ** 2, t1 = tan ** 2
  const n1 = WGS84_A / Math.sqrt(1 - WGS84_E2 * sin ** 2)
  const r1 = WGS84_A * (1 - WGS84_E2) / (1 - WGS84_E2 * sin ** 2) ** 1.5
  const d = x / (n1 * UTM_K0)
  const latitude = fp - (n1 * tan / r1) * (d ** 2 / 2 - (5 + 3 * t1 + 10 * c1 - 4 * c1 ** 2 - 9 * eccentricityPrimeSquared) * d ** 4 / 24 + (61 + 90 * t1 + 298 * c1 + 45 * t1 ** 2 - 252 * eccentricityPrimeSquared - 3 * c1 ** 2) * d ** 6 / 720)
  const longitude = UTM_ZONE_48_CENTRAL_MERIDIAN + (d - (1 + 2 * t1 + c1) * d ** 3 / 6 + (5 - 2 * c1 + 28 * t1 - 3 * c1 ** 2 + 8 * eccentricityPrimeSquared + 24 * t1 ** 2) * d ** 5 / 120) / cos
  return [longitude / RADIANS, latitude / RADIANS]
}

export function utmToWorld([easting, northing]: UtmPoint): MapPoint {
  return [(easting - MAP_ORIGIN[0]) * WORLD_UNITS_PER_METER, (northing - MAP_ORIGIN[1]) * WORLD_UNITS_PER_METER]
}

export function worldToUtm([x, z]: MapPoint): UtmPoint {
  return [MAP_ORIGIN[0] + x / WORLD_UNITS_PER_METER, MAP_ORIGIN[1] + z / WORLD_UNITS_PER_METER]
}

export const MAP_CONFIG = {
  size: { width: 140, depth: 122 },
  geographicBounds: { west: 106.89, east: 107.21, south: 20.67, north: 20.91 },
  utmOrigin: MAP_ORIGIN,
  seaLevel: 0,
  verticalScale: WORLD_UNITS_PER_METER,
  worldUnitsPerMeter: WORLD_UNITS_PER_METER,
  districts: [
    { id: 'town', title: 'Trung tâm thị trấn Cát Bà', center: utmToWorld([713424.7253, 2292987.3657]), radius: [650 * WORLD_UNITS_PER_METER, 450 * WORLD_UNITS_PER_METER], kind: 'town' },
    { id: 'cat-co', title: 'Bãi tắm Cát Cò', center: utmToWorld([713647, 2292149]), radius: [380 * WORLD_UNITS_PER_METER, 500 * WORLD_UNITS_PER_METER], kind: 'beach' },
    { id: 'harbor', title: 'Bến tàu Cái Bèo', center: utmToWorld([714351.6426311561, 2293849.5024618865]), radius: [400 * WORLD_UNITS_PER_METER, 320 * WORLD_UNITS_PER_METER], kind: 'harbor' },
    { id: 'forest', title: 'Rừng quốc gia Cát Bà', center: utmToWorld([707000, 2300000]), radius: [56, 58], kind: 'forest' },
    { id: 'resort', title: 'Khu du lịch Cát Cò', center: utmToWorld([713797.8223, 2292303.9563]), radius: [300 * WORLD_UNITS_PER_METER, 300 * WORLD_UNITS_PER_METER], kind: 'resort' },
  ] satisfies DistrictConfig[],
  spawn: (() => { const [x, z] = utmToWorld([713424.7253, 2292987.3657]); return { x, z } })(),
} as const

export function geoToWorld(point: GeoPoint): MapPoint {
  return utmToWorld(geoToUtm(point))
}

export function worldToGeo(point: MapPoint): GeoPoint {
  return utmToGeo(worldToUtm(point))
}
