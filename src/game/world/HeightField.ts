import * as THREE from 'three'
import { MAP_CONFIG } from '../mapConfig'
import { getWorldData } from './WorldData'

export function elevationMetersAt(x: number, z: number) {
  const { grid } = getWorldData()
  const px = (x - grid.origin[0]) / grid.resolution - 0.5
  const py = (grid.origin[1] - z) / grid.resolution - 0.5
  const x0 = Math.floor(px), z0 = Math.floor(py), tx = px - x0, tz = py - z0
  const samples = [
    [x0, z0, (1 - tx) * (1 - tz)], [x0 + 1, z0, tx * (1 - tz)],
    [x0, z0 + 1, (1 - tx) * tz], [x0 + 1, z0 + 1, tx * tz],
  ] as const
  let weightedElevation = 0, totalWeight = 0
  for (const [column, row, weight] of samples) {
    if (column < 0 || column >= grid.width || row < 0 || row >= grid.height) continue
    const elevation = grid.elevations[row * grid.width + column]
    if (elevation <= grid.nodata || !Number.isFinite(elevation)) continue
    weightedElevation += elevation * weight
    totalWeight += weight
  }
  return totalWeight > 0 ? Math.max(0, weightedElevation / totalWeight) : 0
}

export function terrainHeight(x: number, z: number) {
  return elevationMetersAt(x, z) * MAP_CONFIG.verticalScale
}

export function isLand(x: number, z: number) {
  return elevationMetersAt(x, z) > 0.8
}

export function terrainColor(height: number, x: number, z: number) {
  const elevation = height / MAP_CONFIG.verticalScale
  const sand = new THREE.Color('#d9c69a')
  const shoreGrass = new THREE.Color('#93ad76')
  const forest = new THREE.Color('#5c8055')
  const limestone = new THREE.Color('#7e8278')
  const blend = (start: number, end: number) => THREE.MathUtils.smoothstep(elevation, start, end)
  const color = sand.clone().lerp(shoreGrass, blend(1.5, 7))
    .lerp(forest, blend(18, 75))
    .lerp(limestone, blend(110, 190))
  const facet = 0.958 + 0.025 * Math.sin(x * 0.043 + z * 0.071) * Math.cos(z * 0.053 - x * 0.019)
    + 0.012 * Math.sin((x + z) * 0.31)
  return color.multiplyScalar(facet)
}
