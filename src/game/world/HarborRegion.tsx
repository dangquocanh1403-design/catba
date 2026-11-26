import { LOCATIONS } from '../locations'
import { MAP_CONFIG } from '../mapConfig'
import { terrainHeight } from './HeightField'

const unit = MAP_CONFIG.worldUnitsPerMeter
const harborLayoutScale = 0.78
const harbor = LOCATIONS.find((location) => location.id === 'cai-beo')!.worldCoordinates

function Pier({ x, z, length, rotation = 0 }: { x: number; z: number; length: number; rotation?: number }) {
  return <group position={[x, -0.1, z]} rotation={[0, rotation, 0]}>
    <mesh position={[0, 0.2, length / 2]} receiveShadow><boxGeometry args={[3.2, 0.45, length]} /><meshStandardMaterial color="#b7956c" roughness={0.92} /></mesh>
    {Array.from({ length: Math.floor(length / 5) + 1 }, (_, index) => [-1, 1].map((side) => <mesh key={`${index}-${side}`} position={[side * 1.25, -0.75, 2 + index * 5]}><cylinderGeometry args={[0.2, 0.25, 1.7, 7]} /><meshStandardMaterial color="#715e48" /></mesh>))}
    <mesh position={[0, 0.8, 2]}><cylinderGeometry args={[0.08, 0.1, 1.3, 6]} /><meshStandardMaterial color="#e5d8b8" /></mesh>
    <mesh position={[0, 1.52, 2]}><sphereGeometry args={[0.22, 8, 6]} /><meshBasicMaterial color="#ffd88f" /></mesh>
  </group>
}

function TourBoat({ x, z, yaw, hull }: { x: number; z: number; yaw: number; hull: string }) {
  return <group position={[x, -0.1, z]} rotation={[0, yaw, 0]}>
    <mesh position={[0, 0.25, 0]} scale={[2.2, 0.6, 7.2]} castShadow><dodecahedronGeometry args={[1, 1]} /><meshStandardMaterial color={hull} roughness={0.62} /></mesh>
    <mesh position={[0, 1.05, -0.8]} castShadow><boxGeometry args={[3.1, 1.6, 2.8]} /><meshStandardMaterial color="#f0eee4" /></mesh>
    <mesh position={[0, 1.92, -0.8]}><boxGeometry args={[3.2, 0.18, 2.9]} /><meshStandardMaterial color="#287b8e" /></mesh>
    {[-1.05, -0.35, 0.35, 1.05].map((offset) => <mesh key={offset} position={[offset, 1.12, 0.67]}><boxGeometry args={[0.44, 0.7, 0.08]} /><meshStandardMaterial color="#79b5bd" roughness={0.28} /></mesh>)}
  </group>
}

function FloatingRaft({ x, z, color }: { x: number; z: number; color: string }) {
  return <group position={[x, -0.12, z]}>
    <mesh position={[0, 0.25, 0]}><boxGeometry args={[8, 0.4, 7]} /><meshStandardMaterial color="#ae8d62" roughness={1} /></mesh>
    {[-3, -1.5, 0, 1.5, 3].map((offset) => <mesh key={offset} position={[offset, 0, 0]}><boxGeometry args={[0.18, 0.45, 7.2]} /><meshStandardMaterial color="#795f48" /></mesh>)}
    {[-2, 0, 2].map((offset) => <mesh key={offset} position={[offset, 1, 0]}><boxGeometry args={[1.5, 1.4, 1.5]} /><meshStandardMaterial color={color} /></mesh>)}
  </group>
}

export function HarborRegion() {
  const [x, z] = harbor
  return <group position={[x, 0, z]} scale={unit}><group scale={harborLayoutScale}>
    <group position={[-5, terrainHeight(x - 5 * unit, z + 4 * unit) / unit, 4]}>
      <mesh position={[0, 0.25, 0]} castShadow receiveShadow><boxGeometry args={[10, 0.5, 8]} /><meshStandardMaterial color="#d6c7a6" /></mesh>
      <mesh position={[0, 2.1, 0]} castShadow><boxGeometry args={[8.2, 3.2, 6.2]} /><meshStandardMaterial color="#f1dfbd" /></mesh>
      <mesh position={[0, 3.82, 0]} castShadow><boxGeometry args={[9, 0.28, 6.6]} /><meshStandardMaterial color="#4d8a83" /></mesh>
      {[-2.7, -0.9, 0.9, 2.7].map((offset) => <mesh key={offset} position={[offset, 2.15, 3.12]}><boxGeometry args={[0.95, 1.35, 0.1]} /><meshStandardMaterial color="#8bc7c1" roughness={0.35} /></mesh>)}
    </group>
    <Pier x={5} z={-9} length={29} rotation={0.12} />
    <Pier x={13} z={-5} length={20} rotation={0.18} />
    <TourBoat x={27} z={-12} yaw={0.22} hull="#e88767" />
    <TourBoat x={39} z={-2} yaw={-0.4} hull="#548b8a" />
    <FloatingRaft x={-23} z={26} color="#e9d6b6" />
    <FloatingRaft x={-10} z={34} color="#f0d8a2" />
  </group></group>
}
