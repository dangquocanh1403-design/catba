import { useEffect, useMemo, useState } from 'react'
import * as THREE from 'three'
import { MAP_CONFIG } from '../mapConfig'
import { terrainHeight } from './HeightField'
import { getWorldData } from './WorldData'

type XY = readonly [number, number]
interface Feature<G = { type: string; coordinates: unknown }> { type: 'Feature'; id?: string | number; properties: Record<string, unknown>; geometry: G }
interface FeatureCollection<G = { type: string; coordinates: unknown }> { type: 'FeatureCollection'; features: Feature<G>[] }
type PolygonFeature = Feature<{ type: 'Polygon'; coordinates: XY[][] }>
type LineFeature = Feature<{ type: 'LineString'; coordinates: XY[] }>
interface XanhData { boundary: PolygonFeature; parks: PolygonFeature[]; beach: PolygonFeature[]; blocks: Feature<{ type: 'Polygon'; coordinates: XY[][] }>[]; roads: LineFeature[]; landmarks: Feature<{ type: 'Point'; coordinates: XY }>[] }

const DATA = '/geodata/processed/xanh-island/'
// Keep the Sun Group plan registered to the same projected UTM grid as terrain,
// roads and the OSM building footprints. Plan geometry remains marked estimated.
const SCENE_SCALE = MAP_CONFIG.worldUnitsPerMeter
const BUILDING_FOOTPRINT_SCALE = 1.18
function worldPoint([east, north]: XY): [number, number, number] {
  const [x, z] = MAP_CONFIG.utmOrigin.map((origin, index) => (index === 0 ? east - origin : north - origin) * SCENE_SCALE) as [number, number]
  return [x, 0, z]
}

function groundHeight(x: number, z: number, lift = 0) { return terrainHeight(x, z) + lift }

async function readCollection<G>(name: string): Promise<FeatureCollection<G>> {
  const response = await fetch(`${DATA}${name}.geojson`)
  if (!response.ok) throw new Error(`Không tải được lớp Xanh Island ${name} (${response.status}).`)
  const payload: unknown = await response.json()
  if (!payload || typeof payload !== 'object' || !Array.isArray((payload as FeatureCollection<G>).features)) {
    throw new Error(`Lớp Xanh Island ${name} sai cấu trúc GeoJSON.`)
  }
  return payload as FeatureCollection<G>
}

function makePolygonGeometry(rings: XY[][], elevation: number) {
  const outer = rings[0]
  if (!outer || outer.length < 4) return new THREE.BufferGeometry()
  const shape = new THREE.Shape()
  outer.forEach((point, index) => {
    const [x, , z] = worldPoint(point)
    if (index === 0) shape.moveTo(x, z)
    else shape.lineTo(x, z)
  })
  shape.closePath()
  for (const hole of rings.slice(1)) {
    const path = new THREE.Path()
    hole.forEach((point, index) => {
      const [x, , z] = worldPoint(point)
      if (index === 0) path.moveTo(x, z)
      else path.lineTo(x, z)
    })
    path.closePath(); shape.holes.push(path)
  }
  const geometry = new THREE.ShapeGeometry(shape, 1)
  const positions = geometry.attributes.position
  for (let index = 0; index < positions.count; index++) {
    const x = positions.getX(index), z = positions.getY(index)
    positions.setXYZ(index, x, groundHeight(x, z, elevation), z)
  }
  positions.needsUpdate = true
  geometry.computeVertexNormals()
  return geometry
}

function makeRoadGeometry(roads: LineFeature[]) {
  const vertices: number[] = [], indices: number[] = []
  const sourceRoads = getWorldData().roads
  const roadCellSize = 0.08
  const roadSegments = new Map<string, Array<{ a: XY; b: XY }>>()
  for (const source of sourceRoads) for (let index = 0; index < source.points.length - 1; index++) {
    const a = source.points[index], b = source.points[index + 1]
    const minX = Math.floor(Math.min(a[0], b[0]) / roadCellSize), maxX = Math.floor(Math.max(a[0], b[0]) / roadCellSize)
    const minZ = Math.floor(Math.min(a[1], b[1]) / roadCellSize), maxZ = Math.floor(Math.max(a[1], b[1]) / roadCellSize)
    for (let cx = minX; cx <= maxX; cx++) for (let cz = minZ; cz <= maxZ; cz++) {
      const key = `${cx}:${cz}`, items = roadSegments.get(key) ?? []
      items.push({ a, b }); roadSegments.set(key, items)
    }
  }
  const distanceToSegment = (x: number, z: number, ax: number, az: number, bx: number, bz: number) => {
    const dx = bx - ax, dz = bz - az, lengthSquared = dx * dx + dz * dz
    const t = lengthSquared ? THREE.MathUtils.clamp(((x - ax) * dx + (z - az) * dz) / lengthSquared, 0, 1) : 0
    return Math.hypot(x - (ax + dx * t), z - (az + dz * t))
  }
  for (const road of roads) {
    const highway = String(road.properties.highway ?? '')
    if (!['primary', 'secondary', 'tertiary', 'residential', 'unclassified'].includes(highway)) continue
    const points = road.geometry.coordinates
    if (points.length < 2) continue
    const projected = points.map((point) => worldPoint(point))
    const overlapsMappedRoad = projected.filter(([x, , z]) => {
      const cx = Math.floor(x / roadCellSize), cz = Math.floor(z / roadCellSize)
      for (let ox = -1; ox <= 1; ox++) for (let oz = -1; oz <= 1; oz++) {
        const candidates = roadSegments.get(`${cx + ox}:${cz + oz}`) ?? []
        if (candidates.some(({ a, b }) => distanceToSegment(x, z, a[0], a[1], b[0], b[1]) < 0.025)) return true
      }
      return false
    }).length / projected.length
    if (overlapsMappedRoad >= 0.65) continue
    const widthMeters = Number(road.properties.width) || (highway === 'primary' ? 13 : highway === 'secondary' ? 10 : highway === 'tertiary' ? 8 : 7)
    const halfWidth = widthMeters * SCENE_SCALE / 2
    const base = vertices.length / 3
    for (let index = 0; index < points.length; index++) {
      const [x, , z] = projected[index]
      const [px, , pz] = projected[index === 0 ? 0 : index - 1], [nx, , nz] = projected[Math.min(projected.length - 1, index + 1)]
      const dx = nx - px, dz = nz - pz, length = Math.hypot(dx, dz) || 1
      const sideX = -dz / length * halfWidth, sideZ = dx / length * halfWidth
      vertices.push(x + sideX, groundHeight(x + sideX, z + sideZ, 0.04 * SCENE_SCALE), z + sideZ, x - sideX, groundHeight(x - sideX, z - sideZ, 0.04 * SCENE_SCALE), z - sideZ)
    }
    for (let index = 0; index < points.length - 1; index++) {
      const a = base + index * 2, b = a + 1, c = a + 2, d = a + 3
      indices.push(a, b, c, b, d, c)
    }
  }
  const geometry = new THREE.BufferGeometry()
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3))
  geometry.setIndex(indices); geometry.computeVertexNormals()
  return geometry
}

function makeBuilding(feature: XanhData['blocks'][number]) {
  const points = feature.geometry.coordinates[0]
  const uniquePoints = points.slice(0, -1)
  const centerEasting = uniquePoints.reduce((sum, point) => sum + point[0] / uniquePoints.length, 0)
  const centerNorthing = uniquePoints.reduce((sum, point) => sum + point[1] / uniquePoints.length, 0)
  const centerWorld = worldPoint([centerEasting, centerNorthing])
  const buildingPoint = ([easting, northing]: XY): [number, number, number] => [
    centerWorld[0] + (easting - centerEasting) * SCENE_SCALE * BUILDING_FOOTPRINT_SCALE,
    0,
    centerWorld[2] + (northing - centerNorthing) * SCENE_SCALE * BUILDING_FOOTPRINT_SCALE,
  ]
  const shape = new THREE.Shape()
  // ShapeGeometry is ideal for the ground polygon, but create a separate shape
  // in X/Z coordinates and remap its extrusion depth to world Y for the mass.
  points.forEach((point, index) => {
    const [x, , z] = buildingPoint(point)
    if (index === 0) shape.moveTo(x, z)
    else shape.lineTo(x, z)
  })
  shape.closePath()
  for (const hole of feature.geometry.coordinates.slice(1)) {
    const path = new THREE.Path()
    hole.forEach((point, index) => {
      const [x, , z] = buildingPoint(point)
      if (index === 0) path.moveTo(x, z)
      else path.lineTo(x, z)
    })
    path.closePath(); shape.holes.push(path)
  }
  const sourceFloors = Number(feature.properties.levels) || 3
  // This seaside neighborhood is low-rise. The brochure has tower categories,
  // but the supplied real-world reference is a 3–4 storey boulevard, so those
  // illustrative tower blocks are represented at the same low-rise scale.
  const floors = Math.min(4, sourceFloors)
  const floorHeight = 3.1 * SCENE_SCALE
  const depth = floors * floorHeight
  const centerX = centerWorld[0]
  const centerZ = centerWorld[2]
  const baseY = groundHeight(centerX, centerZ, 0.08 * SCENE_SCALE)
  const mass = new THREE.ExtrudeGeometry(shape, { depth, bevelEnabled: false, curveSegments: 1 })
  const position = mass.attributes.position
  for (let index = 0; index < position.count; index++) {
    const x = position.getX(index), z = position.getY(index), y = position.getZ(index)
    // Make the building plinth follow the sampled DEM at every footprint vertex.
    // Using one center height made blocks float above one side of the hilly site.
    position.setXYZ(index, x, groundHeight(x, z, 0.08 * SCENE_SCALE) + y, z)
  }
  // Remapping ExtrudeGeometry's Z depth into world Y swaps two axes and flips
  // handedness. Reverse each triangle so exterior walls keep outward normals.
  const massIndex = mass.index
  if (massIndex) for (let index = 0; index < massIndex.count; index += 3) {
    const second = massIndex.getX(index + 1), third = massIndex.getX(index + 2)
    massIndex.setX(index + 1, third); massIndex.setX(index + 2, second)
  }
  if (massIndex) massIndex.needsUpdate = true
  position.needsUpdate = true; mass.computeVertexNormals()
  const palette = ['#f2eadb', '#e8eee7', '#f1e3d7', '#efeee4', '#e7ebed', '#f4e9d7']
  const hash = [...String(feature.id ?? feature.properties.name ?? 'villa')].reduce((value, character) => value + character.charCodeAt(0), 0)
  const color = palette[hash % palette.length]
  const label = String(feature.properties.name ?? '')
  const tower = sourceFloors >= 10
  const mat = new THREE.MeshStandardMaterial({ color, roughness: 0.76, metalness: 0.015 })
  const windowMaterial = new THREE.MeshStandardMaterial({ color: '#8dbab8', emissive: '#284a4c', emissiveIntensity: 0.045, roughness: 0.24, metalness: 0.08 })
  const balconyMaterial = new THREE.MeshStandardMaterial({ color: '#eee9dc', roughness: 0.72, metalness: 0.04 })
  const roofMaterial = new THREE.MeshStandardMaterial({ color: ['#bd765c', '#c98464', '#b56d55'][hash % 3], roughness: 0.88, side: THREE.DoubleSide })
  const windows: THREE.Matrix4[] = []
  const balconies: THREE.Matrix4[] = []
  const rails: THREE.Matrix4[] = []
  const dummy = new THREE.Object3D()
  for (let i = 0; i < points.length - 1; i++) {
    const a = buildingPoint(points[i]), b = buildingPoint(points[i + 1])
    const ax = a[0], az = a[2], bx = b[0], bz = b[2]
    const dx = bx - ax, dz = bz - az, length = Math.hypot(dx, dz)
    if (length < 0.2 * SCENE_SCALE) continue
    const count = Math.max(1, Math.floor(length / ((tower ? 0.6 : 0.52) * SCENE_SCALE)))
    const tangent = new THREE.Vector3(dx / length, 0, dz / length)
    const outward = new THREE.Vector3(-tangent.z, 0, tangent.x)
    const orientation = new THREE.Matrix4().makeBasis(tangent, new THREE.Vector3(0, 1, 0), outward)
    for (let floor = 0; floor < floors; floor++) for (let window = 0; window < count; window++) {
      const t = (window + 0.5) / count
      const wx = THREE.MathUtils.lerp(ax, bx, t) + outward.x * 0.035 * SCENE_SCALE
      const wz = THREE.MathUtils.lerp(az, bz, t) + outward.z * 0.035 * SCENE_SCALE
      const windowBaseY = groundHeight(wx, wz, 0.08 * SCENE_SCALE)
      dummy.position.set(wx, windowBaseY + floor * floorHeight + floorHeight * 0.63, wz)
      dummy.quaternion.setFromRotationMatrix(orientation)
      dummy.scale.set(Math.min(0.21 * SCENE_SCALE, length / count * 0.48), floorHeight * 0.43, 0.035 * SCENE_SCALE)
      dummy.updateMatrix(); windows.push(dummy.matrix.clone())
      dummy.position.set(wx + outward.x * 0.12 * SCENE_SCALE, windowBaseY + floor * floorHeight + floorHeight * 0.2, wz + outward.z * 0.12 * SCENE_SCALE)
      dummy.scale.set(Math.min(0.3 * SCENE_SCALE, length / count * 0.65), 0.035 * SCENE_SCALE, 0.24 * SCENE_SCALE)
      dummy.updateMatrix(); balconies.push(dummy.matrix.clone())
      dummy.position.set(wx + outward.x * 0.24 * SCENE_SCALE, windowBaseY + floor * floorHeight + floorHeight * 0.47, wz + outward.z * 0.24 * SCENE_SCALE)
      dummy.scale.set(Math.min(0.3 * SCENE_SCALE, length / count * 0.65), 0.08 * SCENE_SCALE, 0.035 * SCENE_SCALE)
      dummy.updateMatrix(); rails.push(dummy.matrix.clone())
    }
  }
  const roofVertices: number[] = [], roofIndices: number[] = []
  const roofCenter = [centerWorld[0], centerWorld[2]]
  const roofBaseY = points.slice(0, -1).reduce((sum, point) => {
    const [x, , z] = worldPoint(point)
    return sum + groundHeight(x, z, 0.08 * SCENE_SCALE) / (points.length - 1)
  }, 0) + depth
  points.slice(0, -1).forEach((point, index) => {
    const a = buildingPoint(point), b = buildingPoint(points[index + 1])
    const base = roofVertices.length / 3
    roofVertices.push(a[0], groundHeight(a[0], a[2], 0.08 * SCENE_SCALE) + depth, a[2], b[0], groundHeight(b[0], b[2], 0.08 * SCENE_SCALE) + depth, b[2], roofCenter[0], roofBaseY + 0.18 * SCENE_SCALE, roofCenter[1])
    roofIndices.push(base, base + 1, base + 2)
  })
  const roof = new THREE.BufferGeometry()
  roof.setAttribute('position', new THREE.Float32BufferAttribute(roofVertices, 3)); roof.setIndex(roofIndices); roof.computeVertexNormals()
  return { mass, roof, mat, roofMaterial, balconyMaterial, windowMaterial, windows, balconies, rails, floors, depth, baseY, label, centerWorld }
}

function pointInPolygon(x: number, z: number, points: XY[]) {
  let inside = false
  for (let i = 0, j = points.length - 1; i < points.length; j = i++) {
    const [xi, , zi] = worldPoint(points[i]), [xj, , zj] = worldPoint(points[j])
    const crosses = (zi > z) !== (zj > z) && x < (xj - xi) * (z - zi) / (zj - zi) + xi
    if (crosses) inside = !inside
  }
  return inside
}

function Trees({ parks }: { parks: PolygonFeature[] }) {
  const trees = useMemo(() => {
    const sites: Array<{ x: number; z: number; h: number; color: THREE.Color }> = []
    let seed = 99173
    const random = () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646 }
    for (let parkIndex = 0; parkIndex < parks.length; parkIndex++) {
      const points = parks[parkIndex].geometry.coordinates[0]
      if (!points?.length) continue
      const world = points.map(worldPoint), minX = Math.min(...world.map((p) => p[0])), maxX = Math.max(...world.map((p) => p[0]))
      const minZ = Math.min(...world.map((p) => p[2])), maxZ = Math.max(...world.map((p) => p[2]))
      let added = 0
      for (let attempt = 0; attempt < 160 && added < 14; attempt++) {
        const x = minX + random() * (maxX - minX), z = minZ + random() * (maxZ - minZ)
        // Parks are deliberately kept open around their centers for walking and plaza space.
        if (!pointInPolygon(x, z, points) || random() < 0.45) continue
        const h = 0.8 + random() * 0.5
        sites.push({ x, z, h, color: new THREE.Color().setHSL(0.27 + parkIndex * 0.012, 0.36, 0.38 + random() * 0.12) }); added++
      }
    }
    return sites
  }, [parks])
  const instances = useMemo(() => {
    const trunk = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.2, 0.28, 5, 5), new THREE.MeshStandardMaterial({ color: '#8d6a4b', flatShading: true }), trees.length)
    const canopy = new THREE.InstancedMesh(new THREE.SphereGeometry(1.8, 10, 8), new THREE.MeshStandardMaterial({ color: '#5d8954', roughness: 0.95 }), trees.length)
    const dummy = new THREE.Object3D()
    trees.forEach((tree, index) => {
      const baseY = groundHeight(tree.x, tree.z)
      dummy.position.set(tree.x, baseY + 2.5 * tree.h * SCENE_SCALE, tree.z); dummy.scale.set(1, tree.h, 1).multiplyScalar(SCENE_SCALE); dummy.updateMatrix(); trunk.setMatrixAt(index, dummy.matrix)
      dummy.position.set(tree.x, baseY + 4.6 * tree.h * SCENE_SCALE, tree.z); dummy.scale.setScalar(SCENE_SCALE * (0.9 + tree.h * 0.2)); dummy.updateMatrix(); canopy.setMatrixAt(index, dummy.matrix); canopy.setColorAt(index, tree.color)
    })
    trunk.computeBoundingSphere(); canopy.computeBoundingSphere()
    return { trunk, canopy }
  }, [trees])
  return <group><primitive object={instances.trunk} castShadow /><primitive object={instances.canopy} castShadow /></group>
}

function HotelMasses({ blocks }: { blocks: XanhData['blocks'] }) {
  const masses = useMemo(() => blocks.map(makeBuilding), [blocks])
  return <group>{masses.map((building, index) => <group key={String(blocks[index].id ?? index)}>
    <mesh geometry={building.mass} castShadow receiveShadow material={building.mat} />
    <mesh geometry={building.roof} material={building.roofMaterial} />
    <WindowInstances matrices={building.windows} material={building.windowMaterial} />
    <WindowInstances matrices={building.balconies} material={building.balconyMaterial} />
    <WindowInstances matrices={building.rails} material={building.balconyMaterial} />
    {building.label.includes('Sky') && <mesh position={[building.centerWorld[0], building.baseY + building.depth + 0.24 * SCENE_SCALE, building.centerWorld[2]]}>
      <boxGeometry args={[0.65 * SCENE_SCALE, 0.12 * SCENE_SCALE, 0.12 * SCENE_SCALE]} /><meshBasicMaterial color="#e8c878" />
    </mesh>}
  </group>)}</group>
}

function WindowInstances({ matrices, material }: { matrices: THREE.Matrix4[]; material: THREE.Material }) {
  const mesh = useMemo(() => {
    const instance = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), material, Math.max(1, matrices.length))
    matrices.forEach((matrix, index) => instance.setMatrixAt(index, matrix))
    instance.instanceMatrix.needsUpdate = true; instance.computeBoundingSphere()
    return instance
  }, [matrices, material])
  return matrices.length ? <primitive object={mesh} /> : null
}

function ParkProps({ landmarks }: { landmarks: XanhData['landmarks'] }) {
  const dockPoints = landmarks.filter((feature) => /bến tàu|cầu cảng/i.test(String(feature.properties.name)))
  return <group>{dockPoints.slice(0, 4).map((feature, index) => {
    const [x, , z] = worldPoint(feature.geometry.coordinates)
    return <group key={String(feature.id ?? index)} position={[x, groundHeight(x, z, 0.08 * SCENE_SCALE), z]} scale={SCENE_SCALE} rotation={[0, index % 2 ? 0.24 : -0.18, 0]}>
      <mesh position={[0, 0, 1.5]} receiveShadow><boxGeometry args={[0.42, 0.12, 3.4]} /><meshStandardMaterial color="#b89567" roughness={1} /></mesh>
      {[-1.1, 0, 1.1, 2.2].map((offset) => <mesh key={offset} position={[0, -0.32, offset + 1.5]}><cylinderGeometry args={[0.045, 0.06, 0.72, 5]} /><meshStandardMaterial color="#795f48" flatShading /></mesh>)}
    </group>
  })}</group>
}

function CentralPromenade({ parks }: { parks: PolygonFeature[] }) {
  const central = parks.find((park) => String(park.properties.name).includes('Central Park')) ?? parks[0]
  if (!central) return null
  const ring = central.geometry.coordinates[0].slice(0, -1)
  const center = ring.reduce((sum, point) => [sum[0] + point[0] / ring.length, sum[1] + point[1] / ring.length], [0, 0]) as [number, number]
  const [x, , z] = worldPoint(center)
  const y = groundHeight(x, z, 0.08 * SCENE_SCALE)
  return <group position={[x, y, z]} scale={SCENE_SCALE}>
    <mesh rotation={[-Math.PI / 2, 0, 0]}><circleGeometry args={[1.72, 64]} /><meshStandardMaterial color="#d6c7a9" roughness={1} /></mesh>
    <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.025, 0]}><circleGeometry args={[1.19, 64]} /><meshStandardMaterial color="#b2a88d" roughness={1} /></mesh>
    <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.045, 0]}><circleGeometry args={[0.82, 48]} /><meshStandardMaterial color="#4a9690" roughness={0.24} metalness={0.08} /></mesh>
    {[1.24, 0.84].map((radius, index) => <mesh key={radius} rotation={[Math.PI / 2, 0, 0]} position={[0, 0.05 + index * 0.006, 0]}>
      <torusGeometry args={[radius, index ? 0.025 : 0.045, 6, 48]} /><meshStandardMaterial color={index ? '#d5bf91' : '#f0dfbb'} roughness={0.85} />
    </mesh>)}
    <mesh position={[0, 0.16, 0]}><cylinderGeometry args={[0.17, 0.2, 0.2, 8]} /><meshStandardMaterial color="#d8c7a3" flatShading /></mesh>
    <mesh position={[0, 0.31, 0]}><sphereGeometry args={[0.12, 8, 6]} /><meshStandardMaterial color="#b9ded0" roughness={0.22} /></mesh>
    {Array.from({ length: 8 }, (_, index) => {
      const angle = index / 8 * Math.PI * 2, bx = Math.cos(angle) * 2.18, bz = Math.sin(angle) * 2.18
      return <group key={index} position={[bx, 0.06, bz]} rotation={[0, -angle + Math.PI / 2, 0]}>
        <mesh position={[0, 0.16, 0]}><boxGeometry args={[0.58, 0.08, 0.18]} /><meshStandardMaterial color="#b89569" /></mesh>
        <mesh position={[0, 0.34, -0.07]}><boxGeometry args={[0.58, 0.28, 0.07]} /><meshStandardMaterial color="#b89569" /></mesh>
      </group>
    })}
  </group>
}

function CoconutPalms({ parks }: { parks: PolygonFeature[] }) {
  const sites = useMemo(() => {
    const central = parks.find((park) => String(park.properties.name).includes('Central Park')) ?? parks[0]
    if (!central) return [] as Array<{ x: number; z: number; yaw: number }>
    const ring = central.geometry.coordinates[0].slice(0, -1)
    const center = ring.reduce((sum, point) => [sum[0] + point[0] / ring.length, sum[1] + point[1] / ring.length], [0, 0]) as [number, number]
    const [cx, , cz] = worldPoint(center)
    const result: Array<{ x: number; z: number; yaw: number }> = []
    for (let index = 0; index < 12; index++) {
      const yaw = index / 12 * Math.PI * 2, radius = 1.9
      result.push({ x: cx + Math.cos(yaw) * radius * SCENE_SCALE, z: cz + Math.sin(yaw) * radius * SCENE_SCALE, yaw })
    }
    for (const side of [-1, 1]) for (let step = -3; step <= 3; step++) {
      result.push({ x: cx + side * 3.15 * SCENE_SCALE, z: cz + step * 1.15 * SCENE_SCALE, yaw: side < 0 ? 0.15 : Math.PI - 0.15 })
    }
    const beachPark = parks.find((park) => String(park.properties.name).includes('Ladies Beach Park'))
    if (beachPark) {
      const beachRing = beachPark.geometry.coordinates[0].slice(0, -1)
      const beachCenter = beachRing.reduce((sum, point) => [sum[0] + point[0] / beachRing.length, sum[1] + point[1] / beachRing.length], [0, 0]) as [number, number]
      const [bx, , bz] = worldPoint(beachCenter)
      for (let step = -4; step <= 4; step++) result.push({ x: bx + step * 0.8 * SCENE_SCALE, z: bz - 1.1 * SCENE_SCALE, yaw: Math.PI })
    }
    return result
  }, [parks])
  const batches = useMemo(() => {
    const trunk = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.22, 0.34, 9, 6), new THREE.MeshStandardMaterial({ color: '#9a704e', flatShading: true }), sites.length)
    const leaf = new THREE.InstancedMesh(new THREE.ConeGeometry(0.34, 3.2, 5), new THREE.MeshStandardMaterial({ color: '#55a05f', flatShading: true }), sites.length * 6)
    const dummy = new THREE.Object3D(), up = new THREE.Vector3(0, 1, 0)
    sites.forEach((site, index) => {
      const baseY = groundHeight(site.x, site.z)
      dummy.position.set(site.x, baseY + 4.5 * SCENE_SCALE, site.z); dummy.rotation.set(0, site.yaw, 0); dummy.scale.setScalar(SCENE_SCALE); dummy.updateMatrix(); trunk.setMatrixAt(index, dummy.matrix)
      for (let frond = 0; frond < 6; frond++) {
        const angle = frond / 6 * Math.PI * 2 + site.yaw
        const direction = new THREE.Vector3(Math.cos(angle) * 0.85, 0.34, Math.sin(angle) * 0.85).normalize()
        dummy.position.set(site.x + direction.x * 0.8 * SCENE_SCALE, baseY + (9 + direction.y * 0.8) * SCENE_SCALE, site.z + direction.z * 0.8 * SCENE_SCALE)
        dummy.quaternion.setFromUnitVectors(up, direction); dummy.scale.setScalar(SCENE_SCALE); dummy.updateMatrix()
        leaf.setMatrixAt(index * 6 + frond, dummy.matrix); leaf.setColorAt(index * 6 + frond, new THREE.Color().setHSL(0.28 + (index % 4) * 0.01, 0.42, 0.43 + (frond % 2) * 0.035))
      }
    })
    trunk.computeBoundingSphere(); leaf.computeBoundingSphere()
    return { trunk, leaf }
  }, [sites])
  return <group><primitive object={batches.trunk} castShadow /><primitive object={batches.leaf} castShadow /></group>
}

export function XanhIslandRegion() {
  const [data, setData] = useState<XanhData | null>(null)
  useEffect(() => {
    let alive = true
    Promise.all([
      readCollection<{ type: 'Polygon'; coordinates: XY[][] }>('boundary'),
      readCollection<{ type: 'Polygon'; coordinates: XY[][] }>('parks'),
      readCollection<{ type: 'Polygon'; coordinates: XY[][] }>('beaches'),
      readCollection<{ type: 'Polygon'; coordinates: XY[][] }>('plan-blocks'),
      readCollection<{ type: 'LineString'; coordinates: XY[] }>('roads'),
      readCollection<{ type: 'Point'; coordinates: XY }>('landmarks'),
    ]).then(([boundary, parks, beach, blocks, roads, landmarks]) => {
      if (alive && boundary.features[0]) setData({ boundary: boundary.features[0], parks: parks.features, beach: beach.features, blocks: blocks.features, roads: roads.features, landmarks: landmarks.features })
    }).catch((error: unknown) => { if (alive) console.error('Không tải được mô hình 3D Xanh Island.', error) })
    return () => { alive = false }
  }, [])

  const layers = useMemo(() => {
    if (!data) return null
    return {
      boundary: makePolygonGeometry(data.boundary.geometry.coordinates, 0.04 * SCENE_SCALE),
      parks: data.parks.map((feature) => makePolygonGeometry(feature.geometry.coordinates, 0.04 * SCENE_SCALE)),
      beach: data.beach.map((feature) => makePolygonGeometry(feature.geometry.coordinates, 0.04 * SCENE_SCALE)),
      roads: makeRoadGeometry(data.roads),
    }
  }, [data])
  if (!data || !layers) return null
  return <group>
    <mesh geometry={layers.boundary} receiveShadow><meshStandardMaterial color="#b8c995" roughness={1} side={THREE.DoubleSide} /></mesh>
    {layers.parks.map((geometry, index) => <mesh key={`park-${index}`} geometry={geometry} receiveShadow><meshStandardMaterial color={['#84b878', '#77bba0', '#9ac27f', '#71a977', '#a6c987'][index % 5]} roughness={1} side={THREE.DoubleSide} /></mesh>)}
    {layers.beach.map((geometry, index) => <mesh key={`beach-${index}`} geometry={geometry} receiveShadow><meshStandardMaterial color="#efd49a" roughness={1} side={THREE.DoubleSide} /></mesh>)}
    <mesh geometry={layers.roads} receiveShadow><meshStandardMaterial color="#9a9a8d" roughness={1} side={THREE.DoubleSide} /></mesh>
    <Trees parks={data.parks} />
    <CoconutPalms parks={data.parks} />
    <CentralPromenade parks={data.parks} />
    <HotelMasses blocks={data.blocks} />
    <ParkProps landmarks={data.landmarks} />
  </group>
}
