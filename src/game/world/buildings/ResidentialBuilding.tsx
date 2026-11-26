import * as THREE from 'three'
import type { BuildingFootprint } from './BuildingLoader'

const palette = ['#e4c79e', '#d9d7b8', '#cad8c1', '#e8d7c7', '#c6d7d7']
export function residentialBuildingColor(building: BuildingFootprint) {
  const color = palette[[...building.id].reduce((hash, char) => (hash * 31 + char.charCodeAt(0)) >>> 0, 0) % palette.length]
  return new THREE.Color(color)
}
