import * as THREE from 'three'
import type { BuildingFootprint } from './BuildingLoader'

export function landmarkBuildingColor(building: BuildingFootprint) {
  if (building.sourceDatasets.includes('OpenStreetMap')) return new THREE.Color('#d8c79e')
  return new THREE.Color('#b9c9bd')
}
