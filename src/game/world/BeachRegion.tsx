import { LOCATIONS } from '../locations'
import { MAP_CONFIG } from '../mapConfig'
import { terrainHeight } from './HeightField'

const unit = MAP_CONFIG.worldUnitsPerMeter

function BeachFurniture({ x, z, color, yaw = 0 }: { x: number; z: number; color: string; yaw?: number }) {
  return <group position={[x, terrainHeight(x, z), z]} scale={unit} rotation={[0, yaw, 0]}>
    <mesh position={[0, 0.95, 0]}><cylinderGeometry args={[0.055, 0.075, 1.9, 8]} /><meshStandardMaterial color="#9a7959" /></mesh>
    <mesh position={[0, 1.92, 0]}><coneGeometry args={[1.25, 0.42, 10]} /><meshStandardMaterial color={color} roughness={0.8} side={2} /></mesh>
    <mesh position={[1.8, 0.28, 2.1]} rotation={[-0.14, 0, 0]}><boxGeometry args={[0.82, 0.12, 1.8]} /><meshStandardMaterial color="#f5eddb" /></mesh>
    <mesh position={[1.8, 0.48, 1.48]} rotation={[-0.32, 0, 0]}><boxGeometry args={[0.84, 0.08, 0.66]} /><meshStandardMaterial color="#fff7e7" /></mesh>
  </group>
}

export function BeachRegion() {
  const beaches = LOCATIONS.filter((location) => location.id === 'cat-co-1' || location.id === 'cat-co-3')
  const colors = ['#e98267', '#e5c774', '#76a9a1', '#f1e7d2']
  return <group>{beaches.flatMap((beach, beachIndex) => {
    const [x, z] = beach.worldCoordinates
    return Array.from({ length: 2 }, (_, index) => <BeachFurniture
      key={`${beach.id}-${index}`} x={x + (index ? 12 : -12) * unit} z={z + (beachIndex ? 8 : -8) * unit}
      color={colors[beachIndex * 2 + index]} yaw={index * 0.35 + beachIndex * 0.5}
    />)
  })}</group>
}
