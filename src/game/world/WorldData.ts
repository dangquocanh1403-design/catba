import type { MapPoint } from '../mapConfig'
import { loadBuildingFootprints, type BuildingFootprint } from './buildings/BuildingLoader'

export interface WorldGrid {
  width: number
  height: number
  origin: MapPoint
  resolution: number
  nodata: number
  source: string
  elevations: Float32Array
}

export interface OSMRoad {
  id: string
  name: string
  highway: string
  surface: string
  width: number
  widthMeters: number
  widthSource: string
  sidewalks: boolean
  kind: 'main' | 'street' | 'path'
  points: MapPoint[]
}

export interface OSMJunction {
  id: string
  degree: number
  point: MapPoint
  radius: number
}

export interface WorldData {
  grid: WorldGrid
  roads: OSMRoad[]
  junctions: OSMJunction[]
  buildings: BuildingFootprint[]
  boundary: MapPoint[][]
  forestPolygons: ForestArea[]
  vegetation: VegetationData
  places: WorldPlace[]
}

export interface WorldPlace { id: string; name: string; type: string; point: MapPoint; source: string }
export interface ForestArea { id: string; rings: MapPoint[][] }
export interface VegetationSite { x: number; z: number; scale: number; yaw: number; species: 'woodland' | 'upland' }
export interface VegetationData { trees: VegetationSite[]; provenance: string }

let worldData: WorldData | null = null

export async function loadWorldData() {
  if (worldData) return worldData
  const [metaResponse, demResponse, roadsResponse, contextResponse, vegetationResponse, buildings] = await Promise.all([
    fetch('/data/runtime-map/metadata.json'), fetch('/data/runtime-map/elevation.f32'),
    fetch('/data/runtime-map/roads.json'), fetch('/data/runtime-map/context.json'),
    fetch('/data/runtime-map/vegetation.json'), loadBuildingFootprints(),
  ])
  for (const response of [metaResponse, demResponse, roadsResponse, contextResponse, vegetationResponse]) {
    if (!response.ok) throw new Error(`Không tải được dữ liệu bản đồ (${response.status}).`)
  }
  const [meta, demBuffer, roadData, context, vegetation] = await Promise.all([
    metaResponse.json(), demResponse.arrayBuffer(), roadsResponse.json(), contextResponse.json(), vegetationResponse.json(),
  ])
  const expectedBytes = meta.dem.width * meta.dem.height * 4
  if (demBuffer.byteLength !== expectedBytes) throw new Error('Tệp DEM EPSG:32648 không đúng kích thước đã khai báo.')
  const probe = new DataView(demBuffer)
  const raster = new Float32Array(meta.dem.width * meta.dem.height)
  for (let i = 0; i < raster.length; i++) raster[i] = probe.getFloat32(i * 4, true)
  const grid: WorldGrid = {
    width: meta.dem.width, height: meta.dem.height, origin: meta.dem.origin,
    resolution: meta.dem.resolution, nodata: meta.dem.nodata,
    source: meta.dem.source, elevations: raster,
  }
  worldData = {
    grid,
    roads: roadData.roads,
    junctions: roadData.junctions,
    buildings,
    boundary: context.boundary,
    forestPolygons: context.forestPolygons,
    vegetation,
    places: context.places,
  }
  return worldData
}

export function getWorldData() {
  if (!worldData) throw new Error('Dữ liệu địa hình chưa được khởi tạo.')
  return worldData
}

export function getWorldDataIfLoaded() {
  return worldData
}

