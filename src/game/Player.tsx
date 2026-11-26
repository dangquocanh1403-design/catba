import { useEffect, useRef } from 'react'
import * as THREE from 'three'
import { OrbitControls } from '@react-three/drei'
import { useFrame, useThree } from '@react-three/fiber'
import type { OrbitControls as OrbitControlsImpl } from 'three-stdlib'
import { MAP_CONFIG } from './mapConfig'
import { playerInput } from './PlayerInput'
import { isLand, terrainHeight } from './world/HeightField'
import { getWorldData } from './world/WorldData'

const skin = new THREE.MeshStandardMaterial({ color: '#d9a27d', roughness: 0.82 })
const skinLight = new THREE.MeshStandardMaterial({ color: '#e8b895', roughness: 0.78 })
const shirt = new THREE.MeshStandardMaterial({ color: '#216c73', roughness: 0.82 })
const trousers = new THREE.MeshStandardMaterial({ color: '#344d62', roughness: 0.88 })
const shoes = new THREE.MeshStandardMaterial({ color: '#d8d7ca', roughness: 0.76 })
const hair = new THREE.MeshStandardMaterial({ color: '#292b2b', roughness: 0.94 })
const backpack = new THREE.MeshStandardMaterial({ color: '#9b8462', roughness: 0.88 })
const backpackTrim = new THREE.MeshStandardMaterial({ color: '#61533f', roughness: 0.84 })

function Character({
  playerRef,
  walkingRef,
  sprintingRef,
  initialPosition,
}: {
  playerRef: React.RefObject<THREE.Group | null>
  walkingRef: React.RefObject<boolean>
  sprintingRef: React.RefObject<boolean>
  initialPosition: [number, number, number]
}) {
  const torsoRef = useRef<THREE.Group>(null)
  const leftArmRef = useRef<THREE.Group>(null)
  const rightArmRef = useRef<THREE.Group>(null)
  const leftLegRef = useRef<THREE.Group>(null)
  const rightLegRef = useRef<THREE.Group>(null)

  useFrame(({ clock }) => {
    const active = walkingRef.current
    const sprint = sprintingRef.current
    const phase = clock.elapsedTime * (sprint ? 12 : 8)
    const gait = active ? Math.sin(phase) : 0
    const swing = active ? gait * (sprint ? 0.56 : 0.36) : 0
    if (leftArmRef.current) leftArmRef.current.rotation.x = swing
    if (rightArmRef.current) rightArmRef.current.rotation.x = -swing
    if (leftLegRef.current) leftLegRef.current.rotation.x = -swing * 0.9
    if (rightLegRef.current) rightLegRef.current.rotation.x = swing * 0.9
    if (torsoRef.current) {
      torsoRef.current.position.y = active ? Math.abs(gait) * (sprint ? 0.045 : 0.022) : 0
      torsoRef.current.rotation.z = active ? -gait * 0.025 : 0
    }
  })

  return <group ref={playerRef} position={initialPosition} scale={MAP_CONFIG.worldUnitsPerMeter}>
    {/* Human-scale silhouette with layered clothing and a visible travel pack. */}
    <group ref={torsoRef}>
      <mesh position={[0, 1.1, 0]} castShadow receiveShadow>
        <capsuleGeometry args={[0.235, 0.43, 8, 14]} />
        <primitive object={shirt} attach="material" />
      </mesh>
      <mesh position={[0, 1.39, -0.015]} castShadow>
        <sphereGeometry args={[0.13, 12, 10]} />
        <primitive object={skinLight} attach="material" />
      </mesh>
      <mesh position={[0, 1.64, 0.015]} castShadow>
        <sphereGeometry args={[0.205, 16, 12]} />
        <primitive object={skinLight} attach="material" />
      </mesh>
      <mesh position={[0, 1.765, -0.015]} castShadow>
        <sphereGeometry args={[0.214, 14, 8, 0, Math.PI * 2, 0, Math.PI * 0.62]} />
        <primitive object={hair} attach="material" />
      </mesh>
      <mesh position={[0, 1.62, -0.166]} castShadow>
        <sphereGeometry args={[0.14, 12, 8]} />
        <primitive object={hair} attach="material" />
      </mesh>
      {[-1, 1].map((side) => <mesh key={`ear-${side}`} position={[side * 0.205, 1.635, 0]} castShadow>
        <sphereGeometry args={[0.047, 8, 8]} />
        <primitive object={skin} attach="material" />
      </mesh>)}

      {/* Daypack, shoulder straps and buckle. */}
      <mesh position={[0, 1.06, -0.285]} castShadow>
        <boxGeometry args={[0.37, 0.52, 0.2, 2, 3, 2]} />
        <primitive object={backpack} attach="material" />
      </mesh>
      <mesh position={[0, 1.13, -0.395]}>
        <boxGeometry args={[0.22, 0.17, 0.025]} />
        <primitive object={backpackTrim} attach="material" />
      </mesh>
      {[-1, 1].map((side) => <mesh key={`strap-${side}`} position={[side * 0.145, 1.18, -0.13]} rotation={[0, 0, side * -0.12]}>
        <boxGeometry args={[0.048, 0.43, 0.06]} />
        <primitive object={backpackTrim} attach="material" />
      </mesh>)}
      <mesh position={[0, 0.875, 0]} castShadow>
        <capsuleGeometry args={[0.22, 0.16, 6, 12]} />
        <primitive object={trousers} attach="material" />
      </mesh>

      {[-1, 1].map((side) => <group key={`arm-${side}`} ref={side < 0 ? leftArmRef : rightArmRef} position={[side * 0.285, 1.3, 0]}>
        <mesh position={[0, -0.17, 0]} castShadow>
          <capsuleGeometry args={[0.09, 0.23, 6, 10]} />
          <primitive object={shirt} attach="material" />
        </mesh>
        <mesh position={[0, -0.43, 0.012]} castShadow>
          <capsuleGeometry args={[0.067, 0.24, 6, 10]} />
          <primitive object={skinLight} attach="material" />
        </mesh>
        <mesh position={[0, -0.59, 0.02]} castShadow>
          <sphereGeometry args={[0.072, 9, 8]} />
          <primitive object={skinLight} attach="material" />
        </mesh>
      </group>)}
    </group>

    {[-1, 1].map((side) => <group key={`leg-${side}`} ref={side < 0 ? leftLegRef : rightLegRef} position={[side * 0.12, 0.77, 0]}>
      <mesh position={[0, -0.2, 0]} castShadow>
        <capsuleGeometry args={[0.105, 0.28, 7, 10]} />
        <primitive object={trousers} attach="material" />
      </mesh>
      <mesh position={[0, -0.53, 0.015]} castShadow>
        <capsuleGeometry args={[0.083, 0.3, 7, 10]} />
        <primitive object={trousers} attach="material" />
      </mesh>
      <mesh position={[0, -0.715, 0.075]} castShadow>
        <boxGeometry args={[0.17, 0.105, 0.29]} />
        <primitive object={shoes} attach="material" />
      </mesh>
      <mesh position={[0, -0.757, 0.105]}>
        <boxGeometry args={[0.17, 0.025, 0.22]} />
        <meshStandardMaterial color="#555956" roughness={0.92} />
      </mesh>
    </group>)}
  </group>
}

export interface PlayerSnapshot { x: number; z: number; heading: number; moving: boolean; sprinting: boolean }

export function Player({ onPositionChange }: { onPositionChange: (position: PlayerSnapshot) => void }) {
  const { grid } = getWorldData()
  const minX = grid.origin[0], maxX = minX + (grid.width - 1) * grid.resolution
  const maxZ = grid.origin[1], minZ = maxZ - (grid.height - 1) * grid.resolution
  const playerRef = useRef<THREE.Group>(null)
  const controlsRef = useRef<OrbitControlsImpl>(null)
  const keys = useRef(new Set<string>())
  const lastPosition = useRef<{ x: number; y: number; z: number } | null>(null)
  const lastSent = useRef(0)
  const walkingRef = useRef(false)
  const sprintingRef = useRef(false)
  const headingRef = useRef(Math.PI)
  const { camera } = useThree()

  useEffect(() => {
    const down = (event: KeyboardEvent) => {
      if (['KeyW', 'KeyA', 'KeyS', 'KeyD', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'ShiftLeft', 'ShiftRight'].includes(event.code)) {
        event.preventDefault()
        keys.current.add(event.code)
      }
    }
    const up = (event: KeyboardEvent) => keys.current.delete(event.code)
    const clear = () => { keys.current.clear(); playerInput.x = 0; playerInput.z = 0; playerInput.sprint = false }
    window.addEventListener('keydown', down)
    window.addEventListener('keyup', up)
    window.addEventListener('blur', clear)
    return () => {
      window.removeEventListener('keydown', down)
      window.removeEventListener('keyup', up)
      window.removeEventListener('blur', clear)
    }
  }, [])

  useFrame((_, delta) => {
    const player = playerRef.current, controls = controlsRef.current
    if (!player || !controls) return
    const activeKeys = keys.current
    const inputX = THREE.MathUtils.clamp(
      Number(activeKeys.has('KeyD') || activeKeys.has('ArrowRight')) - Number(activeKeys.has('KeyA') || activeKeys.has('ArrowLeft')) + playerInput.x, -1, 1,
    )
    const inputZ = THREE.MathUtils.clamp(
      Number(activeKeys.has('KeyS') || activeKeys.has('ArrowDown')) - Number(activeKeys.has('KeyW') || activeKeys.has('ArrowUp')) + playerInput.z, -1, 1,
    )
    const moving = Math.hypot(inputX, inputZ) > 0.08
    const sprinting = moving && (activeKeys.has('ShiftLeft') || activeKeys.has('ShiftRight') || playerInput.sprint)
    walkingRef.current = moving
    sprintingRef.current = sprinting

    if (moving) {
      const azimuth = controls.getAzimuthalAngle()
      const forwardX = -Math.sin(azimuth), forwardZ = -Math.cos(azimuth)
      const rightX = Math.cos(azimuth), rightZ = -Math.sin(azimuth)
      let dx = rightX * inputX + forwardX * -inputZ
      let dz = rightZ * inputX + forwardZ * -inputZ
      const length = Math.hypot(dx, dz) || 1
      dx /= length; dz /= length
      const speed = (sprinting ? 7.2 : 4.25) * MAP_CONFIG.worldUnitsPerMeter
      const x = THREE.MathUtils.clamp(player.position.x + dx * delta * speed, minX, maxX)
      const z = THREE.MathUtils.clamp(player.position.z + dz * delta * speed, minZ, maxZ)
      if (isLand(x, z) && terrainHeight(x, z) > 0.8 * MAP_CONFIG.worldUnitsPerMeter) {
        player.position.set(x, terrainHeight(x, z), z)
        const targetHeading = Math.atan2(dx, dz)
        const angleDelta = Math.atan2(Math.sin(targetHeading - headingRef.current), Math.cos(targetHeading - headingRef.current))
        headingRef.current += angleDelta * Math.min(1, delta * 12)
        player.rotation.y = headingRef.current
      }
    }

    const position = { x: player.position.x, z: player.position.z }
    if (!lastPosition.current) {
      controls.target.set(position.x, player.position.y + 1.02 * MAP_CONFIG.worldUnitsPerMeter, position.z)
      lastPosition.current = { ...position, y: player.position.y }
    } else {
      const moveX = position.x - lastPosition.current.x, moveY = player.position.y - lastPosition.current.y, moveZ = position.z - lastPosition.current.z
      if (moveX || moveY || moveZ) {
        camera.position.x += moveX; camera.position.y += moveY; camera.position.z += moveZ
        controls.target.x += moveX; controls.target.y += moveY; controls.target.z += moveZ
        lastPosition.current = { ...position, y: player.position.y }
      }
    }
    controls.update()
    const now = performance.now()
    if (now - lastSent.current > 100) {
      onPositionChange({ ...position, heading: headingRef.current, moving, sprinting })
      lastSent.current = now
    }
  })

  const { x, z } = MAP_CONFIG.spawn
  const spawnY = terrainHeight(x, z)
  return <>
    <Character playerRef={playerRef} walkingRef={walkingRef} sprintingRef={sprintingRef} initialPosition={[x, spawnY, z]} />
    <OrbitControls
      ref={controlsRef}
      makeDefault
      enableDamping
      dampingFactor={0.08}
      enablePan={false}
      minDistance={2.4 * MAP_CONFIG.worldUnitsPerMeter}
      maxDistance={260}
      minPolarAngle={0.12}
      maxPolarAngle={Math.PI * 0.48}
      rotateSpeed={0.55}
      zoomSpeed={0.8}
      target={[x, spawnY + 1.02 * MAP_CONFIG.worldUnitsPerMeter, z]}
    />
  </>
}
