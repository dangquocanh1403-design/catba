import * as THREE from 'three'
import type { BuildingFootprint } from './BuildingLoader'

const palette = ['#d8b39c', '#c8d3ce', '#dec69e', '#d5c2b3']
export function commercialBuildingColor(building: BuildingFootprint) {
  const hash = [...building.id].reduce((value, char) => (value * 29 + char.charCodeAt(0)) >>> 0, 0)
  return new THREE.Color(palette[hash % palette.length])
}
