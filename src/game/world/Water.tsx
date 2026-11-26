import { useFrame } from '@react-three/fiber'
import { useRef } from 'react'
import * as THREE from 'three'
import { MAP_CONFIG } from '../mapConfig'

const RIPPLE_POINTS: [number, number][] = [[-74, 0], [78, 10], [20, 75], [-3, -75], [72, -62], [-79, 44]]

function WaterRipples() {
  const group = useRef<THREE.Group>(null)
  useFrame(({ clock }) => {
    if (!group.current) return
    group.current.children.forEach((child, index) => {
      const phase = (clock.elapsedTime * 0.16 + index * 0.17) % 1
      const scale = 0.4 + phase * 1.6
      child.scale.set(scale, scale, scale)
      const material = (child as THREE.Mesh).material as THREE.MeshBasicMaterial
      material.opacity = 0.34 * (1 - phase)
    })
  })
  return <group ref={group}>{RIPPLE_POINTS.map(([x, z], index) => <mesh key={index} position={[x, 0.001, z]} rotation={[-Math.PI / 2, 0, 0]} scale={0.5}>
    <ringGeometry args={[0.008, 0.009, 24]} /><meshBasicMaterial color="#b9eff0" transparent opacity={0.25} depthWrite={false} />
  </mesh>)}</group>
}

export function Water() {
  return <group>
    <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, MAP_CONFIG.seaLevel - 0.001, 0]}><planeGeometry args={[1000, 1000]} /><meshPhysicalMaterial color="#3f9da3" roughness={0.3} metalness={0.02} clearcoat={0.34} clearcoatRoughness={0.32} /></mesh>
    <WaterRipples />
  </group>
}

