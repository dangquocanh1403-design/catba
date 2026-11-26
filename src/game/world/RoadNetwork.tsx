import { useMemo } from 'react'
import * as THREE from 'three'
import { terrainHeight } from './HeightField'
import { getWorldData, type OSMRoad } from './WorldData'
import { MAP_CONFIG } from '../mapConfig'

function buildRibbon(roads: OSMRoad[], widthOf: (road: OSMRoad) => number, lift: number, sideOffset: (road: OSMRoad) => number = () => 0) {
  const positions: number[] = [], indices: number[] = []
  for (const road of roads) {
    const points = road.points
    if (points.length < 2) continue
    const base = positions.length / 3
    for (let i = 0; i < points.length; i++) {
      const prev = points[Math.max(0, i - 1)], next = points[Math.min(points.length - 1, i + 1)]
      const dx = next[0] - prev[0], dz = next[1] - prev[1], length = Math.hypot(dx, dz) || 1
      const nx = -dz / length, nz = dx / length, half = widthOf(road) / 2, offset = sideOffset(road)
      for (const side of [-1, 1]) {
        const x = points[i][0] + nx * (offset + half * side), z = points[i][1] + nz * (offset + half * side)
        positions.push(x, terrainHeight(x, z) + lift, z)
      }
    }
    for (let i = 0; i < points.length - 1; i++) {
      const a = base + i * 2, b = a + 1, c = a + 2, d = a + 3
      indices.push(a, c, b, b, c, d)
    }
  }
  const geometry = new THREE.BufferGeometry()
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
  geometry.setIndex(indices); geometry.computeVertexNormals()
  return geometry
}

function roadLength(road: OSMRoad) {
  let length = 0
  for (let i = 1; i < road.points.length; i++) {
    length += Math.hypot(road.points[i][0] - road.points[i - 1][0], road.points[i][1] - road.points[i - 1][1])
  }
  return length
}

const VEHICLE_ROADS = new Set(['primary', 'primary_link', 'secondary', 'secondary_link', 'tertiary', 'tertiary_link', 'residential', 'living_street', 'unclassified'])
const SCENIC_PATHS = new Set(['footway', 'pedestrian', 'path', 'cycleway', 'track'])

function buildCenterDashes(roads: OSMRoad[]) {
  const positions: number[] = []
  const dashLength = 2.8 * MAP_CONFIG.worldUnitsPerMeter
  const gapLength = 4.2 * MAP_CONFIG.worldUnitsPerMeter
  const lift = 0.075 * MAP_CONFIG.worldUnitsPerMeter
  for (const road of roads) {
    if (!['primary', 'secondary'].includes(road.highway)) continue
    let distanceToDash = 0
    for (let i = 1; i < road.points.length; i++) {
      const a = road.points[i - 1], b = road.points[i]
      const dx = b[0] - a[0], dz = b[1] - a[1], length = Math.hypot(dx, dz)
      if (length < 1e-5) continue
      let cursor = 0
      while (cursor < length) {
        const cycle = dashLength + gapLength
        const offset = distanceToDash % cycle
        const remaining = offset < dashLength ? dashLength - offset : cycle - offset
        const end = Math.min(length, cursor + remaining)
        if (offset < dashLength && end > cursor) {
          const startRatio = cursor / length, endRatio = end / length
          const halfWidth = 0.07 * MAP_CONFIG.worldUnitsPerMeter
          for (const ratio of [startRatio, endRatio]) {
            const x = a[0] + dx * ratio, z = a[1] + dz * ratio
            const nx = -dz / length * halfWidth, nz = dx / length * halfWidth
            positions.push(x - nx, terrainHeight(x - nx, z - nz) + lift, z - nz)
            positions.push(x + nx, terrainHeight(x + nx, z + nz) + lift, z + nz)
          }
        }
        const step = Math.max(remaining, 1e-5)
        cursor += step
        distanceToDash += step
      }
      distanceToDash = (distanceToDash % (dashLength + gapLength))
    }
  }
  const indices: number[] = []
  for (let i = 0; i < positions.length / 3; i += 4) indices.push(i, i + 1, i + 2, i + 1, i + 3, i + 2)
  const geometry = new THREE.BufferGeometry()
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
  geometry.setIndex(indices)
  return geometry
}

export function RoadNetwork() {
  const { roads, junctions } = getWorldData()
  // Keep the drivable hierarchy legible: remove construction geometry and
  // unlabelled service driveways, which otherwise turn the town into a mesh of
  // overlapping gray lines. Long footpaths remain visible as trails.
  const streets = roads.filter((road) => VEHICLE_ROADS.has(road.highway)
    || (road.highway === 'service' && (road.name.length > 0 || (road.widthMeters >= 4 && roadLength(road) >= 0.12))))
  const paths = roads.filter((road) => SCENIC_PATHS.has(road.highway) && !road.sidewalks && (
    road.name.length > 0 || (roadLength(road) >= 0.24 && !['footway', 'pedestrian'].includes(road.highway))
  ))
  const sidewalks = streets.filter((road) => road.sidewalks && (
    ['primary', 'secondary', 'tertiary'].includes(road.highway) || road.name.length > 0
  ))
  const surfaces = useMemo(() => ({
    shoulders: buildRibbon(streets, (road) => road.width + 0.55 * MAP_CONFIG.worldUnitsPerMeter, 0.016 * MAP_CONFIG.worldUnitsPerMeter),
    mainRoads: buildRibbon(streets.filter((road) => ['primary', 'primary_link', 'secondary', 'secondary_link'].includes(road.highway)), (road) => road.width, 0.031 * MAP_CONFIG.worldUnitsPerMeter),
    localRoads: buildRibbon(streets.filter((road) => !['primary', 'primary_link', 'secondary', 'secondary_link'].includes(road.highway)), (road) => road.width, 0.031 * MAP_CONFIG.worldUnitsPerMeter),
    paths: buildRibbon(paths, (road) => Math.max(road.width * 0.66, 0.75 * MAP_CONFIG.worldUnitsPerMeter), 0.04 * MAP_CONFIG.worldUnitsPerMeter),
    markings: buildCenterDashes(streets),
    sidewalks: [buildRibbon(sidewalks, () => 1.35 * MAP_CONFIG.worldUnitsPerMeter, 0.04 * MAP_CONFIG.worldUnitsPerMeter, (road) => road.width / 2 + 0.68 * MAP_CONFIG.worldUnitsPerMeter), buildRibbon(sidewalks, () => 1.35 * MAP_CONFIG.worldUnitsPerMeter, 0.04 * MAP_CONFIG.worldUnitsPerMeter, (road) => -(road.width / 2 + 0.68 * MAP_CONFIG.worldUnitsPerMeter))],
  }), [streets, paths, sidewalks, junctions])
  const junctionGeometry = useMemo(() => {
    const geometry = new THREE.CircleGeometry(1, 12)
    const dummy = new THREE.Object3D()
    const roadJunctions = junctions.filter((junction) => junction.degree >= 3)
    const visibleCount = roadJunctions.length
    const junctionMesh = new THREE.InstancedMesh(geometry, new THREE.MeshStandardMaterial({ color: '#555b59', roughness: 1 }), Math.max(1, visibleCount))
    roadJunctions.forEach((junction, index) => {
      dummy.position.set(junction.point[0], terrainHeight(...junction.point) + 0.03 * MAP_CONFIG.worldUnitsPerMeter, junction.point[1])
      dummy.rotation.x = -Math.PI / 2
      dummy.scale.set(junction.radius * 1.06, junction.radius * 1.06, 1)
      dummy.updateMatrix(); junctionMesh.setMatrixAt(index, dummy.matrix)
    })
    junctionMesh.instanceMatrix.needsUpdate = true; junctionMesh.computeBoundingSphere()
    return junctionMesh
  }, [junctions])
  return <group>
    <mesh geometry={surfaces.shoulders} receiveShadow><meshStandardMaterial color="#b2aa96" roughness={0.95} side={THREE.DoubleSide} /></mesh>
    <mesh geometry={surfaces.mainRoads} receiveShadow><meshStandardMaterial color="#464d4d" roughness={0.93} side={THREE.DoubleSide} /></mesh>
    <mesh geometry={surfaces.localRoads} receiveShadow><meshStandardMaterial color="#646866" roughness={0.95} side={THREE.DoubleSide} /></mesh>
    <mesh geometry={surfaces.paths} receiveShadow><meshStandardMaterial color="#c6b58f" roughness={1} side={THREE.DoubleSide} /></mesh>
    <mesh geometry={surfaces.markings}><meshStandardMaterial color="#f1d58e" roughness={0.8} side={THREE.DoubleSide} polygonOffset polygonOffsetFactor={-1} /></mesh>
    {surfaces.sidewalks.map((geometry, index) => <mesh key={index} geometry={geometry}><meshStandardMaterial color="#c9c1a9" roughness={1} side={THREE.DoubleSide} /></mesh>)}
    <primitive object={junctionGeometry} receiveShadow />
  </group>
}
