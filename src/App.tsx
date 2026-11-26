import { useEffect, useMemo, useState } from 'react'
import { Compass, Footprints, HelpCircle, Map, MapPin } from 'lucide-react'
import { IslandScene } from './game/IslandScene'
import { MiniMap } from './game/MiniMap'
import { PlayerSnapshot } from './game/Player'
import { LOCATIONS } from './game/locations'
import { MAP_CONFIG, worldToGeo } from './game/mapConfig'
import { playerInput, setTouchMovement, setTouchSprint } from './game/PlayerInput'
import { getWorldData } from './game/world/WorldData'
import { WorldMapOverlay } from './game/WorldMapOverlay'
import './styles.css'

const initialPlayer: PlayerSnapshot = { ...MAP_CONFIG.spawn, heading: 0, moving: false, sprinting: false }

function TouchControls() {
  const [stick, setStick] = useState({ x: 0, y: 0 })
  const setFromPointer = (event: React.PointerEvent<HTMLDivElement>) => {
    const rect = event.currentTarget.getBoundingClientRect()
    const dx = event.clientX - (rect.left + rect.width / 2)
    const dy = event.clientY - (rect.top + rect.height / 2)
    const max = rect.width * 0.31
    const length = Math.hypot(dx, dy)
    const scale = length > max ? max / length : 1
    const x = dx * scale, y = dy * scale
    setStick({ x, y })
    setTouchMovement(x / max, y / max)
  }
  const stopMovement = () => { setStick({ x: 0, y: 0 }); setTouchMovement(0, 0) }

  useEffect(() => () => { setTouchMovement(0, 0); setTouchSprint(false) }, [])

  return <div className="touch-controls" aria-label="Điều khiển cảm ứng">
    <div
      className="joystick-base"
      onPointerDown={(event) => { event.preventDefault(); event.currentTarget.setPointerCapture(event.pointerId); setFromPointer(event) }}
      onPointerMove={(event) => { if (event.currentTarget.hasPointerCapture(event.pointerId)) setFromPointer(event) }}
      onPointerUp={stopMovement}
      onPointerCancel={stopMovement}
    >
      <span className="joystick-ring" />
      <span className="joystick-knob" style={{ transform: `translate(calc(-50% + ${stick.x}px), calc(-50% + ${stick.y}px))` }} />
    </div>
    <button
      className={`touch-run ${playerInput.sprint ? 'is-active' : ''}`}
      onPointerDown={(event) => { event.preventDefault(); event.currentTarget.setPointerCapture(event.pointerId); setTouchSprint(true) }}
      onPointerUp={() => setTouchSprint(false)}
      onPointerCancel={() => setTouchSprint(false)}
      onLostPointerCapture={() => setTouchSprint(false)}
      aria-label="Giữ để chạy"
    ><Footprints size={22} /><span>CHẠY</span></button>
  </div>
}

export default function App() {
  const [showGuide, setShowGuide] = useState(true)
  const [showMap, setShowMap] = useState(false)
  const [position, setPosition] = useState<PlayerSnapshot>(initialPlayer)
  const [clock, setClock] = useState(() => new Date())
  const roads = getWorldData().roads

  useEffect(() => {
    const interval = window.setInterval(() => setClock(new Date()), 30_000)
    return () => window.clearInterval(interval)
  }, [])

  const nearbyBuilding = useMemo(() => {
    const buildings = getWorldData().buildings
    let nearest: (typeof buildings)[number] | null = null
    let nearestDistance = 2.2
    for (const building of buildings) {
      if (!building.name) continue
      const distance = Math.hypot(building.center[0] - position.x, building.center[1] - position.z)
      if (distance < nearestDistance) { nearest = building; nearestDistance = distance }
    }
    return nearest
  }, [position.x, position.z])

  const [longitude, latitude] = worldToGeo([position.x, position.z])
  const coordinateLabel = `${latitude.toFixed(4)}°N · ${longitude.toFixed(4)}°E`
  const nearestPlace = useMemo(() => [...LOCATIONS].sort((a, b) =>
    Math.hypot(a.worldCoordinates[0] - position.x, a.worldCoordinates[1] - position.z)
      - Math.hypot(b.worldCoordinates[0] - position.x, b.worldCoordinates[1] - position.z),
  )[0], [position.x, position.z])
  return <main className="game-shell">
    <IslandScene onPositionChange={setPosition} />
    <div className="scene-grade" />

    <section className="hud-left" aria-label="Thông tin bản đồ">
      <MiniMap roads={roads} position={position} />
      <div className="location-card">
        <div className="location-heading"><MapPin size={15} /><span>HẢI PHÒNG · VIỆT NAM</span></div>
        <strong>{nearestPlace.name}</strong>
        <div className="location-meta"><span>{coordinateLabel}</span><span className="meta-divider" /><span>{clock.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' })}</span></div>
      </div>
    </section>

    <header className="top-actions">
      <a className="brand" href="#home" aria-label="Cat Ba Life RP"><span className="brand-mark">CB</span><span><strong>CAT BA LIFE</strong><small>ROLEPLAY · HẢI PHÒNG</small></span></a>
      <button className="hud-button map-action" onClick={() => setShowMap(true)}><Map size={17} /><span>BẢN ĐỒ</span></button>
      <button className="hud-button help-action" onClick={() => setShowGuide((value) => !value)}><HelpCircle size={17} /><span>HƯỚNG DẪN</span></button>
    </header>

    <aside className="exploration-card">
      <span className="card-eyebrow"><span className="live-dot" /> KHÁM PHÁ TỰ DO</span>
      <strong>{nearestPlace.name}</strong>
      <span className="card-description">Xoay góc nhìn để ngắm đảo · Tọa độ theo vị trí nhân vật</span>
      <div className="heading-readout"><Compass size={14} style={{ transform: `rotate(${-position.heading * 180 / Math.PI}deg)` }} /><span>HƯỚNG DI CHUYỂN</span><b>{position.moving ? (position.sprinting ? 'CHẠY' : 'ĐI BỘ') : 'ĐỨNG YÊN'}</b></div>
    </aside>

    {nearbyBuilding && <aside className="building-card"><span>FOOTPRINT GẦN NHẤT</span><strong>{nearbyBuilding.name}</strong><small>{nearbyBuilding.category} · cao độ công trình: {nearbyBuilding.heightStatus === 'UNKNOWN' ? 'chưa có dữ liệu' : nearbyBuilding.heightStatus.toLowerCase()}</small></aside>}

    {showGuide && <aside className="controls-card"><div className="card-heading"><span>ĐIỀU KHIỂN</span><span className="key-icon">⌨</span></div><div className="movement-row"><div className="key-cluster"><kbd>W</kbd><div><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd></div></div><p>Di chuyển<br /><small>Giữ Shift để chạy</small></p></div><div className="mouse-hint"><span className="mouse-icon">↗</span> KÉO CHUỘT ĐỂ XOAY · LĂN ĐỂ ZOOM</div></aside>}

    <div className="position-chip"><span className="position-dot" /><span>{coordinateLabel}</span><small>X {position.x.toFixed(1)} · Z {position.z.toFixed(1)} đơn vị bản đồ</small></div>
    <TouchControls />
    <div className="right-compass" aria-label="La bàn"><span>N</span><Compass size={48} /><i style={{ transform: `translate(-50%, -50%) rotate(${-position.heading}rad)` }} /></div>

    <footer className="footer"><span>CAT BÀ · OPEN WORLD ROLEPLAY</span><span className="footer-separator">✳</span><span>ĐƯỜNG / CÔNG TRÌNH THEO LỚP GIS ĐANG CÓ</span><a href="/data-sources.html">NGUỒN DỮ LIỆU</a></footer>
    {showMap && <WorldMapOverlay roads={roads} player={position} onClose={() => setShowMap(false)} />}
  </main>
}
