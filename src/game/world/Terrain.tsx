import { useMemo } from 'react'
import * as THREE from 'three'
import { MAP_CONFIG } from '../mapConfig'
import { getWorldData } from './WorldData'
import { terrainColor } from './HeightField'

export function Terrain() {
  const geometry = useMemo(() => {
    const { grid } = getWorldData()
    const nx = grid.width - 1, nz = grid.height - 1
    const vertexCount = grid.width * grid.height
    const positions = new Float32Array(vertexCount * 3), colors = new Float32Array(vertexCount * 3)
    const indices = new Uint32Array(nx * nz * 6)
    let vertexOffset = 0, indexOffset = 0
    for (let row = 0; row <= nz; row++) for (let col = 0; col <= nx; col++) {
      const x = grid.origin[0] + (col + 0.5) * grid.resolution
      const z = grid.origin[1] - (row + 0.5) * grid.resolution
      const elevation = grid.elevations[row * grid.width + col]
      const y = elevation > grid.nodata ? elevation * MAP_CONFIG.verticalScale : -0.003
      positions[vertexOffset] = x; positions[vertexOffset + 1] = y; positions[vertexOffset + 2] = z
      const c = terrainColor(Math.max(y, 0), x, z)
      colors[vertexOffset] = c.r; colors[vertexOffset + 1] = c.g; colors[vertexOffset + 2] = c.b
      vertexOffset += 3
    }
    for (let row = 0; row < nz; row++) for (let col = 0; col < nx; col++) {
      const a = row * grid.width + col, b = a + 1, c = a + grid.width, d = c + 1
      if ([a, b, c, d].some((index) => grid.elevations[index] <= grid.nodata)) continue
      indices[indexOffset] = a; indices[indexOffset + 1] = c; indices[indexOffset + 2] = b
      indices[indexOffset + 3] = b; indices[indexOffset + 4] = c; indices[indexOffset + 5] = d
      indexOffset += 6
    }
    const mesh = new THREE.BufferGeometry()
    mesh.setAttribute('position', new THREE.BufferAttribute(positions, 3))
    mesh.setAttribute('color', new THREE.BufferAttribute(colors, 3))
    mesh.setIndex(new THREE.BufferAttribute(indices, 1)); mesh.computeVertexNormals()
    return mesh
  }, [])
  return <mesh geometry={geometry} receiveShadow><meshStandardMaterial vertexColors roughness={0.94} metalness={0} side={THREE.DoubleSide} /></mesh>
}
