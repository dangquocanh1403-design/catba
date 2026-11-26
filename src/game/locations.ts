import { geoToUtm, utmToGeo, utmToWorld, type GeoPoint, type MapPoint, type UtmPoint } from './mapConfig'

export interface Location {
  id: string
  name: string
  coordinates: GeoPoint
  worldCoordinates: MapPoint
  type: 'town' | 'beach' | 'harbor' | 'bay' | 'viewpoint' | 'resort' | 'nature' | 'village'
  description: string
  source: string
}

type LocationSource = Omit<Location, 'coordinates' | 'worldCoordinates'> & { point: UtmPoint }
const places: LocationSource[] = [
  { id: 'town', name: 'Quảng trường trung tâm Cát Bà', point: [713424.7253, 2292987.3657], type: 'town', description: 'Quảng trường trung tâm trong dữ liệu OpenStreetMap.', source: 'OSM way/1182833332' },
  { id: 'cat-co-1', name: 'Bãi tắm Cát Cò 1', point: [713797.8223390657, 2292303.956329803], type: 'beach', description: 'Bãi tắm Cát Cò 1 theo footprint bãi trong dữ liệu bản đồ.', source: 'OSM way/409741435' },
  { id: 'cat-co-3', name: 'Bãi tắm Cát Cò 3', point: [713475.8093775846, 2291994.433400722], type: 'beach', description: 'Bãi tắm Cát Cò 3 theo footprint bãi trong dữ liệu bản đồ.', source: 'OSM way/409741434' },
  { id: 'tung-thu', name: 'Bãi tắm Tùng Thu', point: [712365.279408123, 2293647.9256946403], type: 'beach', description: 'Bãi biển Tùng Thu theo dữ liệu OSM.', source: 'OSM way/690132854' },
  { id: 'cai-beo', name: 'Bến tàu du lịch Cái Bèo', point: [714351.6426311561, 2293849.5024618865], type: 'harbor', description: 'Bến tàu du lịch tại khu vực Cái Bèo.', source: 'OSM node/6469062153' },
  { id: 'cai-vieng', name: 'Bến phà Cái Viềng', point: [699128.3189691928, 2303216.5637840624], type: 'harbor', description: 'Bến phà phía tây đảo Cát Bà.', source: 'OSM node/267557985' },
  { id: 'gia-luan', name: 'Bến phà Gia Luận', point: [706208.9197432955, 2307809.6891928823], type: 'harbor', description: 'Bến phà phía bắc đảo Cát Bà.', source: 'OSM node/622797283' },
  { id: 'lan-ha-bay', name: 'Vịnh Lan Hạ', point: geoToUtm([107.1042778, 20.7515722]), type: 'bay', description: 'Vị trí nhãn vịnh theo điểm tự nhiên được ghi trong OSM.', source: 'OSM node/4858968321 · natural=bay' },
  { id: 'viewpoint-bay', name: 'Điểm ngắm vịnh Cát Bà', point: [713674.5812716756, 2293127.5656189364], type: 'viewpoint', description: 'Điểm tham quan được ghi nhận trong dữ liệu OpenStreetMap.', source: 'OSM node/4742839722' },
  { id: 'viewpoint-town', name: 'Tầm nhìn Cát Bà', point: [713195.5181541602, 2293139.2166891093], type: 'viewpoint', description: 'Điểm ngắm cảnh được ghi nhận trong dữ liệu OpenStreetMap.', source: 'OSM node/5267034121' },
]

export const LOCATIONS: Location[] = places.map(({ point, ...place }) => ({
  ...place, coordinates: utmToGeo(point), worldCoordinates: utmToWorld(point),
}))
