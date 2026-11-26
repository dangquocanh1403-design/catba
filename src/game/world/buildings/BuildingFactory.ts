import * as THREE from 'three'
import { terrainHeight } from '../HeightField'
import { MAP_CONFIG } from '../../mapConfig'
import type { MapPoint } from '../../mapConfig'
import type { BuildingFootprint, BuildingFootprintGeometry } from './BuildingLoader'
import { commercialBuildingColor } from './CommercialBuilding'
import { hotelBuildingColor } from './HotelBuilding'
import { landmarkBuildingColor } from './LandmarkBuilding'
import { residentialBuildingColor } from './ResidentialBuilding'
import { getBuildingRole, getBuildingRenderHeight } from './BuildingRegistry'

const CHUNK_SIZE = 14
type MeshBuffers = { positions: number[]; colors: number[] }
export interface BuildingChunkGeometry {
  id: string
  center: THREE.Vector2
  near: THREE.BufferGeometry
  far: THREE.BufferGeometry
  count: number
}

function polygonsOf(geometry: BuildingFootprintGeometry) {
  return geometry.type === 'Polygon' ? [geometry.coordinates] : geometry.coordinates
}

function closeRing(ring: readonly THREE.Vector2[]) {
  if (ring.length > 1 && ring[0].distanceToSquared(ring.at(-1)!) < 1e-12) return ring.slice(0, -1)
  return [...ring]
}

function pushTriangle(buffers: MeshBuffers, a: THREE.Vector3, b: THREE.Vector3, c: THREE.Vector3, color: THREE.Color) {
  buffers.positions.push(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z)
  for (let i = 0; i < 3; i++) buffers.colors.push(color.r, color.g, color.b)
}

function addQuad(buffers: MeshBuffers, corners: readonly [THREE.Vector3, THREE.Vector3, THREE.Vector3, THREE.Vector3], color: THREE.Color) {
  pushTriangle(buffers, corners[0], corners[1], corners[2], color)
  pushTriangle(buffers, corners[1], corners[3], corners[2], color)
}

function addWindows(buffers: MeshBuffers, ring: readonly MapPoint[], baseHeight: number, height: number) {
  const scale = MAP_CONFIG.worldUnitsPerMeter
  const windowFrame = new THREE.Color('#ede3cf')
  const glass = new THREE.Color('#4b7580')
  const floorCount = Math.max(1, Math.min(8, Math.round(height / (3.1 * scale))))
  for (let edgeIndex = 0; edgeIndex < ring.length; edgeIndex++) {
    const start = ring[edgeIndex], end = ring[(edgeIndex + 1) % ring.length]
    const dx = end[0] - start[0], dz = end[1] - start[1], edgeLength = Math.hypot(dx, dz)
    if (edgeLength < 2.5 * scale) continue
    const windowCount = Math.max(1, Math.min(5, Math.floor(edgeLength / (6.5 * scale))))
    const windowWidth = Math.min(1.15 * scale, edgeLength / (windowCount + 1) * 0.55)
    const windowHeight = Math.min(1.22 * scale, height / (floorCount + 0.5) * 0.44)
    const along = new THREE.Vector3(dx / edgeLength, 0, dz / edgeLength)
    const outward = new THREE.Vector3(-dz / edgeLength, 0, dx / edgeLength)
    const faceOffset = 0.000055
    for (let floor = 0; floor < floorCount; floor++) for (let column = 0; column < windowCount; column++) {
      const alongDistance = edgeLength * (column + 1) / (windowCount + 1)
      const sillY = baseHeight + Math.min(height - windowHeight * 0.65, (floor * 3.05 + 1.05) * scale)
      if (sillY + windowHeight >= baseHeight + height - 0.3 * scale) continue
      const center = new THREE.Vector3(start[0], sillY + windowHeight / 2, start[1])
        .addScaledVector(along, alongDistance)
        .addScaledVector(outward, faceOffset)
      const quad = (width: number, tall: number, offset = 0) => {
        const c = center.clone().addScaledVector(outward, offset)
        const a = c.clone().addScaledVector(along, -width / 2).add(new THREE.Vector3(0, -tall / 2, 0))
        const b = c.clone().addScaledVector(along, width / 2).add(new THREE.Vector3(0, -tall / 2, 0))
        const d = c.clone().addScaledVector(along, width / 2).add(new THREE.Vector3(0, tall / 2, 0))
        const e = c.clone().addScaledVector(along, -width / 2).add(new THREE.Vector3(0, tall / 2, 0))
        return [a, b, e, d] as const
      }
      addQuad(buffers, quad(windowWidth, windowHeight), windowFrame)
      addQuad(buffers, quad(windowWidth * 0.76, windowHeight * 0.78, 0.000012), glass)
    }
  }
}

function roofColor(building: BuildingFootprint, facade: THREE.Color) {
  if (building.roofMaterial?.toLowerCase().includes('metal')) return new THREE.Color('#77868a')
  if (building.roofMaterial?.toLowerCase().includes('tile')) return new THREE.Color('#a75f4b')
  const hash = [...building.id].reduce((value, char) => (value * 33 + char.charCodeAt(0)) >>> 0, 0)
  const roofs = ['#a76350', '#b6775d', '#78847e', '#c2a878', '#8a7467']
  const selected = new THREE.Color(roofs[hash % roofs.length])
  return selected.lerp(facade, 0.14)
}

function addPolygon(
  buffers: MeshBuffers,
  rings: readonly (readonly MapPoint[])[],
  height: number,
  color: THREE.Color,
  roof: THREE.Color,
  detailed: boolean,
) {
  if (!rings.length) return
  const contours = rings.map((ring) => closeRing(ring.map(([x, z]) => new THREE.Vector2(x, -z))))
  if (contours[0].length < 3 || contours.slice(1).some((hole) => hole.length < 3)) return
  const contour = contours[0], holes = contours.slice(1), vertices = contour.concat(...holes)
  const elevations = vertices.map((point) => terrainHeight(point.x, -point.y))
  // Keep rooftops level even when a GIS footprint crosses several DEM cells.
  // The walls still meet the local terrain along each edge.
  const outerCount = contours[0].length
  const roofBase = elevations.slice(0, outerCount).reduce((sum, elevation) => sum + elevation, 0) / outerCount
  const top = vertices.map(() => roofBase + height)
  for (const triangle of THREE.ShapeUtils.triangulateShape(contour, holes)) {
    const a2 = vertices[triangle[0]], b2 = vertices[triangle[1]], c2 = vertices[triangle[2]]
    const a = new THREE.Vector3(a2.x, top[triangle[0]], -a2.y), b = new THREE.Vector3(b2.x, top[triangle[1]], -b2.y), c = new THREE.Vector3(c2.x, top[triangle[2]], -c2.y)
    pushTriangle(buffers, a, b, c, roof)
  }
  if (height <= 1e-4) return
  let vertexOffset = 0
  for (const ring of contours) {
    for (let index = 0; index < ring.length; index++) {
      const start = ring[index], end = ring[(index + 1) % ring.length]
      const startIndex = vertexOffset + index, endIndex = vertexOffset + (index + 1) % ring.length
      const a = new THREE.Vector3(start.x, elevations[startIndex], -start.y), b = new THREE.Vector3(end.x, elevations[endIndex], -end.y)
      const c = new THREE.Vector3(end.x, top[endIndex], -end.y), d = new THREE.Vector3(start.x, top[startIndex], -start.y)
      const wallShade = 0.88 + ((index % 3) * 0.045)
      const wallColor = color.clone().multiplyScalar(wallShade)
      pushTriangle(buffers, a, b, c, wallColor); pushTriangle(buffers, a, c, d, wallColor)
    }
    vertexOffset += ring.length
  }
  if (detailed && height > 2.3 * MAP_CONFIG.worldUnitsPerMeter) addWindows(buffers, rings[0], roofBase, height)
}

function geometryFromBuffers(buffers: MeshBuffers) {
  const geometry = new THREE.BufferGeometry()
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(buffers.positions, 3))
  geometry.setAttribute('color', new THREE.Float32BufferAttribute(buffers.colors, 3))
  geometry.computeVertexNormals()
  geometry.computeBoundingSphere()
  return geometry
}

function buildingColor(building: BuildingFootprint) {
  switch (getBuildingRole(building)) {
    case 'hotel': return hotelBuildingColor(building)
    case 'commercial': return commercialBuildingColor(building)
    case 'landmark': return landmarkBuildingColor(building)
    default: return residentialBuildingColor(building)
  }
}

export function createBuildingChunks(buildings: readonly BuildingFootprint[]): BuildingChunkGeometry[] {
  const chunks = new Map<string, { x: number; z: number; entries: BuildingFootprint[] }>()
  for (const building of buildings) {
    const [x, z] = building.center, ix = Math.floor(x / CHUNK_SIZE), iz = Math.floor(z / CHUNK_SIZE), id = `${ix}:${iz}`
    const chunk = chunks.get(id) ?? { x: (ix + 0.5) * CHUNK_SIZE, z: (iz + 0.5) * CHUNK_SIZE, entries: [] }
    chunk.entries.push(building); chunks.set(id, chunk)
  }

  return [...chunks].map(([id, chunk]) => {
    const nearBuffers: MeshBuffers = { positions: [], colors: [] }, farBuffers: MeshBuffers = { positions: [], colors: [] }
    for (const building of chunk.entries) {
      const exactColor = buildingColor(building), farColor = exactColor.clone().lerp(new THREE.Color('#f5efda'), 0.24)
      const topColor = roofColor(building, exactColor)
      const detailHeight = getBuildingRenderHeight(building, MAP_CONFIG.verticalScale)
      const [x, z] = building.center
      const isInTown = Math.hypot(x - MAP_CONFIG.spawn.x, z - MAP_CONFIG.spawn.z) < 12
      const detailed = isInTown || Boolean(building.name || building.levels || building.amenity || building.tourism)
      for (const polygon of polygonsOf(building.geometry)) {
        addPolygon(nearBuffers, polygon, detailHeight, exactColor, topColor, detailed)
        addPolygon(farBuffers, polygon, Math.min(detailHeight, 0.16), farColor, topColor.clone().lerp(farColor, 0.28), false)
      }
    }
    return {
      id, center: new THREE.Vector2(chunk.x, chunk.z), count: chunk.entries.length,
      near: geometryFromBuffers(nearBuffers), far: geometryFromBuffers(farBuffers),
    }
  })
}
