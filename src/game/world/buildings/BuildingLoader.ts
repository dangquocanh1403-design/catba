import type { MapPoint } from '../../mapConfig'

export type BuildingFootprintGeometry =
  | { type: 'Polygon'; coordinates: MapPoint[][] }
  | { type: 'MultiPolygon'; coordinates: MapPoint[][][] }

export interface BuildingFootprint {
  id: string
  name: string | null
  category: string
  buildingType: string
  tourism: string | null
  amenity: string | null
  levels: number | null
  heightMeters: number | null
  roofType: string | null
  roofMaterial: string | null
  facadeColor: string | null
  sourceDatasets: string[]
  confidence: number | null
  geometryStatus: 'VERIFIED' | 'ESTIMATED' | 'UNKNOWN'
  heightStatus: 'VERIFIED' | 'ESTIMATED' | 'UNKNOWN'
  center: MapPoint
  geometry: BuildingFootprintGeometry
}

function isPoint(value: unknown): value is MapPoint {
  return Array.isArray(value) && value.length >= 2 && Number.isFinite(value[0]) && Number.isFinite(value[1])
}

function isRing(value: unknown): value is MapPoint[] {
  return Array.isArray(value) && value.length >= 4 && value.every(isPoint)
}

function validGeometry(value: unknown): value is BuildingFootprintGeometry {
  if (!value || typeof value !== 'object') return false
  const geometry = value as { type?: string; coordinates?: unknown }
  if (geometry.type === 'Polygon') return Array.isArray(geometry.coordinates) && geometry.coordinates.length > 0 && geometry.coordinates.every(isRing)
  if (geometry.type === 'MultiPolygon') return Array.isArray(geometry.coordinates) && geometry.coordinates.length > 0
    && geometry.coordinates.every((polygon) => Array.isArray(polygon) && polygon.length > 0 && polygon.every(isRing))
  return false
}

export async function loadBuildingFootprints(): Promise<BuildingFootprint[]> {
  const response = await fetch('/data/runtime-map/buildings.json')
  if (!response.ok) throw new Error(`Không tải được footprint công trình (${response.status}).`)
  const payload: unknown = await response.json()
  if (!payload || typeof payload !== 'object' || !Array.isArray((payload as { buildings?: unknown }).buildings)) {
    throw new Error('Tệp footprint công trình không đúng định dạng.')
  }
  const buildings = (payload as { buildings: unknown[] }).buildings
  const valid: BuildingFootprint[] = []
  for (const value of buildings) {
    if (!value || typeof value !== 'object') continue
    const item = value as Partial<BuildingFootprint>
    if (typeof item.id !== 'string' || !isPoint(item.center) || !validGeometry(item.geometry)) continue
    valid.push(item as BuildingFootprint)
  }
  if (valid.length < 8000) throw new Error(`Thiếu dữ liệu footprint: chỉ đọc được ${valid.length} công trình hợp lệ.`)
  return valid
}
