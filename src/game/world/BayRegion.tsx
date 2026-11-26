import { useMemo } from 'react'
import * as THREE from 'three'
import { LOCATIONS } from '../locations'
import type { MapPoint } from '../mapConfig'

function BayLabel({ label, position }: { label: string; position: MapPoint }) {
  const texture = useMemo(() => {
    const canvas = document.createElement('canvas'); canvas.width = 640; canvas.height = 128
    const context = canvas.getContext('2d')
    if (context) {
      context.fillStyle = 'rgba(35, 101, 104, .9)'; context.beginPath(); context.roundRect(8, 8, 624, 112, 42); context.fill()
      context.fillStyle = '#fff8e6'; context.font = '700 43px Arial, sans-serif'; context.textAlign = 'center'; context.textBaseline = 'middle'; context.fillText(label, 320, 66, 590)
    }
    const map = new THREE.CanvasTexture(canvas); map.colorSpace = THREE.SRGBColorSpace; return map
  }, [label])
  const material = useMemo(() => new THREE.SpriteMaterial({ map: texture, transparent: true, depthTest: false }), [texture])
  const [x, z] = position
  return <sprite position={[x, 0.09, z]} scale={[8.5, 0.75, 1]} material={material} />
}

export function BayRegion() {
  const lanHa = LOCATIONS.find((location) => location.id === 'lan-ha-bay')!
  return <group>
    <BayLabel label="VỊNH LAN HẠ" position={lanHa.worldCoordinates} />
  </group>
}
