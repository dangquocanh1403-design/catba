import { useMemo, useRef } from 'react'
import { useFrame, useThree } from '@react-three/fiber'
import * as THREE from 'three'
import { getWorldData } from '../WorldData'
import { createBuildingChunks, type BuildingChunkGeometry } from './BuildingFactory'

function BuildingChunk({ chunk, material }: { chunk: BuildingChunkGeometry; material: THREE.Material }) {
  const near = useRef<THREE.Mesh>(null)
  const far = useRef<THREE.Mesh>(null)
  const { camera } = useThree()
  const nearVisible = useRef(false)

  useFrame(() => {
    const distance = Math.hypot(camera.position.x - chunk.center.x, camera.position.z - chunk.center.y)
    const shouldShowNear = distance < 30
    if (nearVisible.current === shouldShowNear) return
    nearVisible.current = shouldShowNear
    if (near.current) near.current.visible = shouldShowNear
    if (far.current) far.current.visible = !shouldShowNear
  })

  return <group>
    <mesh ref={far} geometry={chunk.far} material={material} receiveShadow frustumCulled />
    <mesh ref={near} geometry={chunk.near} material={material} castShadow receiveShadow visible={false} frustumCulled />
  </group>
}

export function BuildingLOD() {
  const buildings = getWorldData().buildings
  const chunks = useMemo(() => createBuildingChunks(buildings), [buildings])
  const material = useMemo(() => new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.88, metalness: 0.02, side: THREE.DoubleSide }), [])
  return <group>
    {chunks.map((chunk) => <BuildingChunk key={chunk.id} chunk={chunk} material={material} />)}
  </group>
}
