import { useMemo } from 'react'
import * as THREE from 'three'
import { LOCATIONS } from '../locations'
import { MAP_CONFIG } from '../mapConfig'
import { terrainHeight } from './HeightField'

function ViewpointMarker({ locationId, label }: { locationId: string; label: string }) {
  const location = LOCATIONS.find((item) => item.id === locationId)
  if (!location) return null
  const [x, z] = location.worldCoordinates
  const signTexture = useMemo(() => {
    const canvas = document.createElement('canvas'); canvas.width = 512; canvas.height = 128
    const context = canvas.getContext('2d')
    if (context) { context.fillStyle = '#688a78'; context.fillRect(0, 0, 512, 128); context.fillStyle = '#fff5dd'; context.font = '700 38px Arial'; context.textAlign = 'center'; context.textBaseline = 'middle'; context.fillText(label, 256, 66, 485) }
    const texture = new THREE.CanvasTexture(canvas); texture.colorSpace = THREE.SRGBColorSpace; return texture
  }, [label])
  return <group position={[x, terrainHeight(x, z), z]} scale={MAP_CONFIG.worldUnitsPerMeter}>
    <mesh position={[0, 0.12, 0]} castShadow receiveShadow><cylinderGeometry args={[2.3, 2.5, 0.24, 10]} /><meshStandardMaterial color="#bda67c" roughness={0.92} /></mesh>
    <mesh position={[0, 1.7, -1.3]} rotation={[-0.08, 0, 0]}><boxGeometry args={[3.8, 1.05, 0.14]} /><meshStandardMaterial color="#688a78" /></mesh>
    <mesh position={[0, 1.7, -1.19]}><planeGeometry args={[3.5, 0.78]} /><meshBasicMaterial map={signTexture} toneMapped={false} /></mesh>
  </group>
}

export function AttractionsRegion() {
  return <group>
    <ViewpointMarker locationId="viewpoint-bay" label="Điểm ngắm vịnh Cát Bà" />
    <ViewpointMarker locationId="viewpoint-town" label="Tầm nhìn Cát Bà" />
  </group>
}
