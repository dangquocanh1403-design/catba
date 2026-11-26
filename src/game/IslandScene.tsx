import { Canvas } from '@react-three/fiber'
import { Sky } from '@react-three/drei'
import { Player } from './Player'
import { WorldMap } from './world/WorldMap'
import { MAP_CONFIG } from './mapConfig'
import * as THREE from 'three'
import { terrainHeight } from './world/HeightField'
import type { PlayerSnapshot } from './Player'

interface IslandSceneProps { onPositionChange: (position: PlayerSnapshot) => void }

export function IslandScene({ onPositionChange }: IslandSceneProps) {
  const { x, z } = MAP_CONFIG.spawn
  const spawnY = terrainHeight(x, z), fov = 48
  const scale = MAP_CONFIG.worldUnitsPerMeter
  const direction = new THREE.Vector3(0.56, 0.48, -0.78).normalize().multiplyScalar(7.6 * scale)
  return <Canvas shadows="soft" dpr={[1, 1.5]} camera={{ position: [x + direction.x, spawnY + direction.y + 1.02 * scale, z + direction.z], fov, near: 0.0001, far: 1400 }} gl={{ antialias: true, powerPreference: 'high-performance', toneMapping: THREE.ACESFilmicToneMapping, toneMappingExposure: 1.08 }}>
    <color attach="background" args={['#aebfca']} />
    <fog attach="fog" args={['#aebfca', 220, 680]} />
    <Sky distance={450000} sunPosition={[35, 55, -40]} inclination={0.48} azimuth={0.25} rayleigh={1.3} turbidity={6} />
    <ambientLight intensity={0.72} color="#dbe6e2" />
    <directionalLight castShadow position={[35, 70, 32]} intensity={3.1} color="#fff0d7" shadow-mapSize={[2048, 2048]} shadow-camera-left={-115} shadow-camera-right={115} shadow-camera-top={115} shadow-camera-bottom={-115} shadow-bias={-0.00015} shadow-radius={4} />
    <hemisphereLight args={['#c6dbe5', '#506448', 0.95]} />
    <WorldMap />
    <Player onPositionChange={onPositionChange} />
  </Canvas>
}

