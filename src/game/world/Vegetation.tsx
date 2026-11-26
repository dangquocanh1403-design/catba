import { useLayoutEffect, useMemo, useRef } from 'react'
import * as THREE from 'three'
import { MAP_CONFIG } from '../mapConfig'
import { terrainHeight } from './HeightField'
import { getWorldData, type VegetationSite } from './WorldData'

function TreeInstances({ sites }: { sites: VegetationSite[] }) {
  const parts = useMemo(() => ({
    trunkGeometry: new THREE.CylinderGeometry(0.18, 0.28, 5, 7),
    leafGeometry: new THREE.IcosahedronGeometry(2.15, 1),
    trunkMaterial: new THREE.MeshStandardMaterial({ color: '#806247', roughness: 0.94 }),
    leafMaterial: new THREE.MeshStandardMaterial({ color: '#527d4b', roughness: 0.96 }),
  }), [])
  const matrices = useMemo(() => {
    const transform = new THREE.Object3D()
    const trunks: THREE.Matrix4[] = []
    const crowns: THREE.Matrix4[] = []
    const crownColors: THREE.Color[] = []
    sites.forEach((site, index) => {
      const ground = terrainHeight(site.x, site.z), scale = MAP_CONFIG.worldUnitsPerMeter * site.scale
      transform.position.set(site.x, ground + 2.5 * scale, site.z)
      transform.rotation.set(0, site.yaw, 0); transform.scale.setScalar(scale); transform.updateMatrix()
      trunks.push(transform.matrix.clone())
      const crownScale = scale * (site.species === 'woodland' ? 0.88 : 1.04) * (0.9 + (index % 5) * 0.045)
      for (let cluster = 0; cluster < 3; cluster++) {
        const angle = site.yaw + cluster * Math.PI * 2 / 3 + (index % 7) * 0.07
        const clusterScale = cluster === 0 ? crownScale : crownScale * (0.66 + (index % 3) * 0.035)
        const radius = cluster === 0 ? 0 : 1.1 * crownScale / Math.max(scale, 1e-8)
        transform.position.set(
          site.x + Math.cos(angle) * radius * scale,
          ground + (cluster === 0 ? 6.15 : 5.65) * scale,
          site.z + Math.sin(angle) * radius * scale,
        )
        transform.rotation.set(0, angle, 0)
        transform.scale.set(clusterScale * 1.12, clusterScale * 0.82, clusterScale)
        transform.updateMatrix()
        crowns.push(transform.matrix.clone())
        const hue = site.species === 'woodland' ? 0.285 + (index % 4) * 0.008 : 0.265 + (index % 5) * 0.009
        const lightness = 0.33 + (index % 3) * 0.018 + (cluster === 0 ? 0.02 : 0)
        crownColors.push(new THREE.Color().setHSL(hue, 0.36, lightness))
      }
    })
    return { trunks, crowns, crownColors }
  }, [sites])
  return <group>
    <InstanceBatch geometry={parts.trunkGeometry} material={parts.trunkMaterial} matrices={matrices.trunks} />
    <InstanceBatch geometry={parts.leafGeometry} material={parts.leafMaterial} matrices={matrices.crowns} colors={matrices.crownColors} />
  </group>
}

function InstanceBatch({ geometry, material, matrices, colors = [] }: {
  geometry: THREE.BufferGeometry
  material: THREE.Material
  matrices: THREE.Matrix4[]
  colors?: THREE.Color[]
}) {
  const mesh = useRef<THREE.InstancedMesh>(null)
  useLayoutEffect(() => {
    const current = mesh.current
    if (!current || !matrices.length) return
    matrices.forEach((matrix, index) => current.setMatrixAt(index, matrix))
    colors.forEach((color, index) => current.setColorAt(index, color))
    current.instanceMatrix.needsUpdate = true
    if (current.instanceColor) current.instanceColor.needsUpdate = true
    current.computeBoundingSphere()
  }, [matrices, colors])
  if (!matrices.length) return null
  return <instancedMesh ref={mesh} args={[geometry, material, matrices.length]} />
}

export function Vegetation() {
  const sites = useMemo(() => getWorldData().vegetation.trees, [])
  return <TreeInstances sites={sites} />
}
