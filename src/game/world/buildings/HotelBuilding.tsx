import * as THREE from 'three'
import type { BuildingFootprint } from './BuildingLoader'

const palette = ['#e6a48e', '#d6b08e', '#c8d7cc', '#e2c98f', '#d9a69f']
export function hotelBuildingColor(building: BuildingFootprint) {
  if (building.facadeColor && /^#[\da-f]{6}$/i.test(building.facadeColor)) return new THREE.Color(building.facadeColor)
  const hash = [...building.id].reduce((value, char) => (value * 33 + char.charCodeAt(0)) >>> 0, 0)
  return new THREE.Color(palette[hash % palette.length])
}
