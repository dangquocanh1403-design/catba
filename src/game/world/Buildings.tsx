import { useMemo } from 'react'
import * as THREE from 'three'
import { terrainHeight } from './HeightField'
import { BuildingLOD } from './buildings/BuildingLOD'

export function Buildings() {
  return <BuildingLOD />
}

export function TownStreetLights() {
  const material = useMemo(() => new THREE.MeshStandardMaterial({ color: '#776b58' }), [])
  const lamps = useMemo(() => new THREE.MeshBasicMaterial({ color: '#fff1ad' }), [])
  const lights = [[-2.5, -44], [-1.4, -41], [0.5, -45], [1.5, -42], [-3, -46], [2, -44]] as const
  return <group>{lights.map(([x, z], index) => <group key={index} position={[x, terrainHeight(x, z), z]} scale={0.00625}>
    <mesh position={[0, 1.25, 0]} castShadow><cylinderGeometry args={[0.06, 0.1, 2.5, 5]} /><primitive object={material} attach="material" /></mesh>
    <mesh position={[0.35, 2.38, 0]} rotation={[0, 0, -0.35]}><boxGeometry args={[0.7, 0.09, 0.09]} /><primitive object={material} attach="material" /></mesh>
    <mesh position={[0.62, 2.24, 0]}><sphereGeometry args={[0.16, 6, 5]} /><primitive object={lamps} attach="material" /></mesh>
  </group>)}</group>
}
