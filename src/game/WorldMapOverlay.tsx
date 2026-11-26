import { LOCATIONS } from './locations'
import type { OSMRoad } from './world/WorldData'
import type { PlayerSnapshot } from './Player'
import { getWorldData } from './world/WorldData'

interface WorldMapOverlayProps {
  roads: readonly OSMRoad[]
  player: PlayerSnapshot
  onClose: () => void
}

export function WorldMapOverlay({ roads, player, onClose }: WorldMapOverlayProps) {
  const { grid } = getWorldData()
  const mapWidth = (grid.width - 1) * grid.resolution
  const mapDepth = (grid.height - 1) * grid.resolution
  const mapScale = 940 / Math.max(mapWidth, mapDepth)
  const centerX = grid.origin[0] + mapWidth / 2
  const centerZ = grid.origin[1] - mapDepth / 2
  const screenPoint = ([x, z]: readonly [number, number]) => [
    500 + (x - centerX) * mapScale,
    500 + (centerZ - z) * mapScale,
  ] as const
  const paths = roads.map((road) => {
    const d = road.points.map((point, index) => { const [x, y] = screenPoint(point); return `${index ? 'L' : 'M'} ${x} ${y}` }).join(' ')
    const category = ['primary', 'secondary', 'tertiary'].includes(road.highway) ? 'main' : road.kind === 'path' ? 'path' : 'local'
    return <path key={road.id} d={d} className={`map-road map-road-${category}`} />
  })
  const boundary = getWorldData().boundary.map((ring, ringIndex) => {
    const d = ring.map((point, index) => { const [x, y] = screenPoint(point); return `${index ? 'L' : 'M'} ${x} ${y}` }).join(' ')
    return <path key={`coast-${ringIndex}`} d={`${d} Z`} className="map-island-coast" />
  })
  const sourcePlaces = getWorldData().places.filter((place) =>
    ['hotel', 'guest_house', 'hostel', 'motel', 'ferry_terminal', 'viewpoint', 'cave_entrance', 'attraction'].includes(place.type),
  )

  return <div className="world-map-backdrop" role="presentation" onClick={onClose}>
    <section className="world-map-panel" role="dialog" aria-modal="true" aria-labelledby="world-map-title" onClick={(event) => event.stopPropagation()}>
      <header className="map-panel-header">
        <div><span className="panel-eyebrow">CAT BA LIFE RP</span><h2 id="world-map-title">Bản đồ đường giao thông</h2><p>Đường hiển thị theo dữ liệu OSM đang nạp trong game.</p></div>
        <button className="icon-button map-close" onClick={onClose} aria-label="Đóng bản đồ">×</button>
      </header>
      <svg className="world-map-svg" viewBox="0 0 1000 1000" role="img" aria-label="Mạng đường và vị trí nhân vật trên nền bản đồ GIS">
        <rect width="1000" height="1000" fill="#b9d9dc" />
        <g>{boundary}</g>
        <g>{paths}</g>
        <g>{sourcePlaces.map((place) => {
          const [x, y] = screenPoint(place.point)
          const kind = place.type === 'ferry_terminal' ? 'ferry' : place.type === 'viewpoint' ? 'viewpoint' : 'hotel'
          return <g key={place.id} className={`map-source-poi map-source-${kind}`}>
            <circle cx={x} cy={y} r={kind === 'hotel' ? 3.4 : 5}>
              <title>{place.name} · {place.type.replaceAll('_', ' ')}</title>
            </circle>
          </g>
        })}</g>
        {LOCATIONS.map((location) => {
          const [x, y] = screenPoint(location.worldCoordinates)
          return <g key={location.id} className="map-place"><circle cx={x} cy={y} r="8" /><text x={x + 12} y={y - 10}>{location.name}</text></g>
        })}
        <g className="map-player" transform={`translate(${screenPoint([player.x, player.z]).join(' ')}) rotate(${-player.heading * 180 / Math.PI})`}>
          <circle r="18" /><path d="M0 -14 L9 10 L0 5 L-9 10 Z" />
        </g>
      </svg>
      <footer className="map-panel-footer"><span><i className="legend-line" /> Đường xe</span><span><i className="legend-line legend-path" /> Lối đi / đường mòn</span><span><i className="legend-poi" /> Khách sạn / điểm tham quan GIS</span><span><i className="legend-player" /> Người chơi</span><span>EPSG:32648 / UTM 48N</span></footer>
    </section>
  </div>
}
