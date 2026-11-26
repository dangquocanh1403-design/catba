import { useEffect, useRef } from 'react'
import type { OSMRoad } from './world/WorldData'
import { MAP_CONFIG } from './mapConfig'

interface MiniMapProps {
  roads: readonly OSMRoad[]
  position: { x: number; z: number; heading: number }
}

export function MiniMap({ roads, position }: MiniMapProps) {
  const canvasRef = useRef<HTMLCanvasElement>(null)

  useEffect(() => {
    const canvas = canvasRef.current
    const context = canvas?.getContext('2d')
    if (!canvas || !context) return
    const size = 220
    const radius = size / 2
    const range = 20 * MAP_CONFIG.worldUnitsPerMeter
    const pixelScale = size / (range * 2)
    const paint = () => {
      context.clearRect(0, 0, size, size)
      context.save()
      context.beginPath()
      context.arc(radius, radius, radius - 2, 0, Math.PI * 2)
      context.clip()
      context.fillStyle = '#b9d7d1'
      context.fillRect(0, 0, size, size)
      const screenPoint = (x: number, z: number) => [radius + (x - position.x) * pixelScale, radius + (position.z - z) * pixelScale] as const

      for (const road of roads) {
        if (road.points.length < 2) continue
        context.beginPath()
        road.points.forEach(([x, z], index) => {
          const [sx, sy] = screenPoint(x, z)
          if (index === 0) context.moveTo(sx, sy)
          else context.lineTo(sx, sy)
        })
        const isMain = ['primary', 'secondary', 'tertiary'].includes(road.highway)
        context.strokeStyle = isMain ? '#f7e8bb' : road.kind === 'path' ? '#829995' : '#fffdf3'
        context.lineWidth = isMain ? 2.2 : road.kind === 'path' ? 0.75 : 1.2
        context.lineCap = 'round'
        context.lineJoin = 'round'
        context.stroke()
      }

      context.translate(radius, radius)
      context.rotate(position.heading)
      context.beginPath()
      context.moveTo(0, -8)
      context.lineTo(5.5, 6)
      context.lineTo(0, 3.5)
      context.lineTo(-5.5, 6)
      context.closePath()
      context.fillStyle = '#e45e4f'
      context.strokeStyle = '#fff'
      context.lineWidth = 1.5
      context.fill()
      context.stroke()
      context.restore()

      context.beginPath()
      context.arc(radius, radius, radius - 2, 0, Math.PI * 2)
      context.strokeStyle = 'rgba(255,255,255,.94)'
      context.lineWidth = 3
      context.stroke()
    }
    paint()
    const timer = window.setInterval(paint, 120)
    return () => window.clearInterval(timer)
  }, [roads, position.x, position.z, position.heading])

  return <div className="minimap-frame" aria-label="Bản đồ đường giao thông quanh nhân vật">
    <canvas ref={canvasRef} width={220} height={220} />
    <span className="minimap-north">N</span>
  </div>
}
