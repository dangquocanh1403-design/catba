import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import sharp from 'sharp'

const root = new URL('../public/geodata/processed/', import.meta.url)
const out = new URL('xanh-island/', root)
const preview = new URL('../preview/xanh-island/', root)
await Promise.all([mkdir(out, { recursive: true }), mkdir(preview, { recursive: true })])

const readLayer = async (name) => JSON.parse(await readFile(new URL(`${name}.geojson`, root), 'utf8'))
const [island, coastlineSource, roadsSource, buildingsSource] = await Promise.all([
  readLayer('island_boundary'), readLayer('coastline'), readLayer('roads'), readLayer('buildings'),
])

// Digitized from the developer masterplan page 14, then fitted to the mapped
// Cat Co 1/3 coves. The source is an illustration, not a geospatial plan.
const control = {
  sourceUrl: 'https://xanhislandbysungroup.vn/wp-content/uploads/2025/07/Saleskit-Xanh-Island.final_-1.pdf',
  sourcePage: 14,
  pixelCrs: 'PDF raster pixels, page rendered at 100 dpi',
  controlPoints: [
    { label: 'Bãi biển Cát Cò 3', pixel: [2458, 405], utm48: [713487, 2291993], source: 'OpenStreetMap way/409741434 centroid' },
    { label: 'Bãi biển Cát Cò 1', pixel: [2458, 57], utm48: [713789, 2292300], source: 'OpenStreetMap way/409741435 centroid' },
  ],
  transform: 'Similarity transform, scale adjusted to 1.13 m/pixel against the two Cat Co cove control points; all plan-digitized points remain ESTIMATED.',
  scaleMetersPerPixel: 1.13,
}
const [anchor1, anchor2] = control.controlPoints
const pixLength = Math.hypot(anchor2.pixel[0] - anchor1.pixel[0], anchor2.pixel[1] - anchor1.pixel[1])
const utmLength = Math.hypot(anchor2.utm48[0] - anchor1.utm48[0], anchor2.utm48[1] - anchor1.utm48[1])
const observedScale = utmLength / pixLength
// Use an orientation-preserving 2D similarity fit from the visible plan labels.
const angle = Math.atan2(anchor2.utm48[1] - anchor1.utm48[1], anchor2.utm48[0] - anchor1.utm48[0])
  - Math.atan2(-(anchor2.pixel[1] - anchor1.pixel[1]), anchor2.pixel[0] - anchor1.pixel[0])
const cosine = Math.cos(angle), sine = Math.sin(angle), scale = control.scaleMetersPerPixel
function fromPlanPixel([px, py]) {
  const dx = px - anchor1.pixel[0], dy = anchor1.pixel[1] - py
  return [
    anchor1.utm48[0] + scale * (cosine * dx - sine * dy),
    anchor1.utm48[1] + scale * (sine * dx + cosine * dy),
  ]
}

const tracedSitePixels = [[1400,60],[1830,55],[1940,100],[2040,200],[2090,330],[2100,450],[2030,540],[1960,600],[1840,570],[1730,520],[1600,520],[1460,600],[1370,560],[1300,480],[1280,390],[1320,260],[1350,140]]
const siteRing = [...tracedSitePixels, tracedSitePixels[0]].map(fromPlanPixel)
const projectBoundary = {
  type: 'Feature', id: 'xanh-island-project-boundary-draft',
  properties: { name: 'Xanh Island — ranh số hóa dự thảo', area_m2_reference: 457765, area_ha_reference: 45.7765, geometry_status: 'ESTIMATED', source: 'Hải Phòng EIA scope + georeferenced developer masterplan; pending approved 1:500 GIS boundary' },
  geometry: { type: 'Polygon', coordinates: [siteRing] },
}

const amenityRows = [
  ['central-01','Khu ẩm thực',[1570,160],'central-park'],['central-02','Phố trải nghiệm Xanh',[1590,255],'central-park'],
  ['central-03','Bến tàu trung tâm',[1640,125],'central-park'],['central-04','Thác nước biểu tượng',[1585,198],'central-park'],
  ['central-05','Đài phun nước',[1608,171],'central-park'],['central-06','Bãi cỏ chìm',[1590,286],'central-park'],
  ['central-07','Đường dạo bộ',[1650,320],'central-park'],['central-08','Ghế nghỉ công cộng',[1545,308],'central-park'],
  ['central-09','Quảng trường công cộng',[1607,180],'central-park'],['central-10','Cổng vào',[1670,388],'central-park'],
  ['chu-tuoc-11','Beach Clubhouse',[1704,422],'chu-tuoc-beach-park'],['chu-tuoc-12','Khu mua sắm ven biển',[1770,430],'chu-tuoc-beach-park'],
  ['chu-tuoc-13','Quảng trường biển',[1825,430],'chu-tuoc-beach-park'],['chu-tuoc-14','Sân chơi trẻ em',[1843,458],'chu-tuoc-beach-park'],
  ['chu-tuoc-15','Sảnh chờ CLB thể thao',[1885,442],'chu-tuoc-beach-park'],['chu-tuoc-16','Vui Fest Cát Bà',[1825,475],'chu-tuoc-beach-park'],
  ['chu-tuoc-17','Khu vui chơi trên cát',[1863,514],'chu-tuoc-beach-park'],['chu-tuoc-18','Phố giải trí',[1920,480],'chu-tuoc-beach-park'],
  ['chu-tuoc-19','Nhà hàng Hải Đăng',[2004,454],'chu-tuoc-beach-park'],['thanh-long-20','Cầu cảng',[2050,523],'thanh-long-park'],
  ['thanh-long-21','Đường dạo ven biển',[1985,560],'thanh-long-park'],['thanh-long-22','Quảng trường Thanh Long',[2050,570],'thanh-long-park'],
  ['thanh-long-23','Khu mua sắm bên cảng',[2090,545],'thanh-long-park'],['thanh-long-24','Không gian trải nghiệm công cộng',[2110,592],'thanh-long-park'],
  ['bach-ho-25','Nhà ga cáp treo',[1400,482],'bach-ho-park'],['bach-ho-26','Bãi cỏ đa năng',[1430,542],'bach-ho-park'],
  ['bach-ho-27','Sân chơi ngoài trời',[1460,550],'bach-ho-park'],['bach-ho-28','Hồ cảnh quan',[1428,525],'bach-ho-park'],
  ['bach-ho-29','Mê cung rừng ngập mặn',[1480,575],'bach-ho-park'],['huyen-vu-30','Trung tâm khách du lịch',[1535,580],'huyen-vu-park'],
  ['huyen-vu-31','Bến tàu riêng',[1570,644],'huyen-vu-park'],['huyen-vu-32','Rừng cây ngập nước',[1540,612],'huyen-vu-park'],
  ['huyen-vu-33','Công viên ven kênh',[1605,620],'huyen-vu-park'],['huyen-vu-34','Bến tàu công cộng',[1680,620],'huyen-vu-park'],
  ['huyen-vu-35','Công trình biểu tượng',[1710,584],'huyen-vu-park'],['huyen-vu-36','Bãi biển Các Bà',[1770,500],'chu-tuoc-beach-park'],
  ['huyen-vu-37','Cat Ba Night Time Show',[1830,650],'huyen-vu-park'],['huyen-vu-38','Hồ cảnh quan',[1510,235],'huyen-vu-park'],
  ['huyen-vu-39','Tổ hợp thương mại 7 tầng',[2058,388],'huyen-vu-park'],
]
const plannedLandmarks = amenityRows.map(([id,name,pixel,park]) => ({
  type:'Feature', id, properties:{ name, park_id:park, amenity_id:Number(String(id).match(/\d+$/)?.[0] ?? 0),
    geometry_status:'ESTIMATED', source:'Xanh Island developer masterplan page 14; marker location digitized from plan image' },
  geometry:{ type:'Point', coordinates:fromPlanPixel(pixel) },
}))

const parks = [
  { id:'central-park', name:'Công viên Trung tâm — Central Park', pixels:[[1515,90],[1645,85],[1690,210],[1640,330],[1570,320],[1510,210]] },
  { id:'chu-tuoc-beach-park', name:'Công viên Bãi biển Chu Tước — Ladies Beach Park', pixels:[[1655,365],[1770,352],[1910,372],[2025,420],[1980,500],[1830,520],[1690,490]] },
  { id:'thanh-long-park', name:'Công viên Thanh Long — Dragon Park', pixels:[[1970,470],[2100,465],[2170,520],[2130,615],[2040,600],[1980,550]] },
  { id:'bach-ho-park', name:'Công viên Bạch Hổ — Tiger Park', pixels:[[1335,430],[1425,430],[1510,510],[1465,590],[1370,570],[1290,500]] },
  { id:'huyen-vu-park', name:'Công viên Huyền Vũ — Nature Park', pixels:[[1475,555],[1590,545],[1710,570],[1775,630],[1670,665],[1550,635]] },
].map(({id,name,pixels}) => ({ type:'Feature', id, properties:{name, geometry_status:'ESTIMATED', source:'Xanh Island developer masterplan page 14; park extent digitized from plan image'}, geometry:{type:'Polygon',coordinates:[[...pixels,pixels[0]].map(fromPlanPixel)]} }))

const beaches = [{
  type:'Feature', id:'ladies-beach-estimated',
  properties:{name:'Bãi biển Các Bà — khu bãi tắm quy hoạch', area_m2_reference:30123.47, length_m_reference:1000,
    geometry_status:'ESTIMATED', source:'Hải Phòng EIA land-use table and developer masterplan page 14; current shoreline remains separate OSM data'},
  geometry:{type:'Polygon',coordinates:[[[1580,492],[1645,472],[1740,464],[1845,467],[1930,478],[1910,512],[1825,523],[1710,522],[1615,516],[1580,492]].map(fromPlanPixel)]},
}]

const planBlocks = [
  ['boutique-5f-01','Xanh Boutique · loại 5 tầng',[[1440,190],[1530,160],[1560,207],[1470,237]],5,'#88c93f'],
  ['boutique-4f-01','Xanh Boutique · loại 4 tầng',[[1475,242],[1582,208],[1610,254],[1504,292]],4,'#f59b25'],
  ['boutique-3f-01','Xanh Boutique · loại 3 tầng',[[1368,285],[1440,240],[1482,272],[1410,322]],3,'#62c6a7'],
  ['boutique-5f-02','Xanh Boutique · loại 5 tầng',[[1620,105],[1755,105],[1768,135],[1632,138]],5,'#88c93f'],
  ['boutique-4f-02','Xanh Boutique · loại 4 tầng',[[1630,151],[1770,148],[1778,180],[1638,184]],4,'#f59b25'],
  ['boutique-3f-02','Xanh Boutique · loại 3 tầng',[[1640,198],[1780,190],[1790,222],[1645,232]],3,'#62c6a7'],
  ['boutique-5f-03','Xanh Boutique · loại 5 tầng',[[1785,242],[1930,255],[1922,291],[1778,278]],5,'#88c93f'],
  ['boutique-4f-03','Xanh Boutique · loại 4 tầng',[[1782,300],[1930,312],[1918,346],[1775,332]],4,'#f59b25'],
  ['boutique-3f-03','Xanh Boutique · loại 3 tầng',[[1550,334],[1685,322],[1695,353],[1562,370]],3,'#62c6a7'],
  ['xanh-sky-25f-01','Khối Xanh Sky · cao tầng theo tổng mặt bằng',[[2080,575],[2160,610],[2132,642],[2050,607]],25,'#2c8ccb'],
  ['xanh-sky-25f-02','Khối Xanh Sky · cao tầng theo tổng mặt bằng',[[1370,470],[1450,488],[1437,528],[1355,511]],25,'#2c8ccb'],
  ['hotel-10f-01','Khối khách sạn 10 tầng theo hồ sơ quy hoạch',[[1982,408],[2012,415],[2000,454],[1970,447]],10,'#e34b37'],
].map(([id,name,pixels,floors,color])=>({
  type:'Feature',id,properties:{name,levels:floors,display_color:color,geometry_status:'ESTIMATED',level_status:'ESTIMATED',
    source:'Developer masterplan color legend page 14; block position generalized from illustration'},geometry:{type:'Polygon',coordinates:[[...pixels,pixels[0]].map(fromPlanPixel)]},
}))

const metersToLonLat = ([east,north]) => {
  const a=6378137,e2=0.0066943799901413165,ep2=e2/(1-e2),k0=.9996,x=east-500000,m=north/k0
  const mu=m/(a*(1-e2/4-3*e2**2/64-5*e2**3/256)),e1=(1-Math.sqrt(1-e2))/(1+Math.sqrt(1-e2))
  const j1=3*e1/2-27*e1**3/32,j2=21*e1**2/16-55*e1**4/32,j3=151*e1**3/96,j4=1097*e1**4/512
  const fp=mu+j1*Math.sin(2*mu)+j2*Math.sin(4*mu)+j3*Math.sin(6*mu)+j4*Math.sin(8*mu)
  const sin=Math.sin(fp),cos=Math.cos(fp),tan=Math.tan(fp),c1=ep2*cos**2,t1=tan**2,n1=a/Math.sqrt(1-e2*sin**2),r1=a*(1-e2)/(1-e2*sin**2)**1.5,d=x/(n1*k0)
  const lat=fp-(n1*tan/r1)*(d**2/2-(5+3*t1+10*c1-4*c1**2-9*ep2)*d**4/24+(61+90*t1+298*c1+45*t1**2-252*ep2-3*c1**2)*d**6/720)
  const lon=105*Math.PI/180+(d-(1+2*t1+c1)*d**3/6+(5-2*c1+28*t1-3*c1**2+8*ep2+24*t1**2)*d**5/120)/cos
  return [lon*180/Math.PI,lat*180/Math.PI]
}
const convertToGeo = (geometry) => {
  if (geometry.type==='Point') return {...geometry,coordinates:metersToLonLat(geometry.coordinates)}
  const recur=(v)=>Array.isArray(v[0])?v.map(recur):metersToLonLat(v)
  return {...geometry,coordinates:recur(geometry.coordinates)}
}
const collection=(name,features,crs='EPSG:32648')=>({type:'FeatureCollection',name,crs:{type:'name',properties:{name:crs}},features})

function geometryPoints(geometry) {
  const result=[]
  const walk=(value)=>{ if(Array.isArray(value)&&typeof value[0]==='number')result.push(value); else if(Array.isArray(value))value.forEach(walk) }
  walk(geometry.coordinates); return result
}
const boundaryXY=siteRing
const bounds={minX:Math.min(...boundaryXY.map(p=>p[0]))-220,maxX:Math.max(...boundaryXY.map(p=>p[0]))+220,minY:Math.min(...boundaryXY.map(p=>p[1]))-220,maxY:Math.max(...boundaryXY.map(p=>p[1]))+220}
const intersectsBounds=(geometry)=>geometryPoints(geometry).some(([x,y])=>x>=bounds.minX&&x<=bounds.maxX&&y>=bounds.minY&&y<=bounds.maxY)
const clipBase=(features)=>features.filter(f=>intersectsBounds(f.geometry))
// Mọi đối tượng phải có nhãn độ tin cậy rõ ràng; lớp nền OSM chưa được đối chiếu nên ghi UNKNOWN.
const withStatus=(features)=>features.map(f=>({...f,properties:{...f.properties,geometry_status:f.properties?.geometry_status??'UNKNOWN'}}))
const nearbyRoads=withStatus(clipBase(roadsSource.features).filter(f=>['motorway','trunk','primary','secondary','tertiary','unclassified','residential','living_street'].includes(f.properties.highway)))
const nearbyBuildings=clipBase(buildingsSource.features)
const nearbyCoast=withStatus(clipBase(coastlineSource.features))

await Promise.all([
  writeFile(new URL('boundary.geojson',out),JSON.stringify(collection('xanh-island-draft-boundary',[projectBoundary]))),
  writeFile(new URL('coastline.geojson',out),JSON.stringify(collection('xanh-island-existing-coastline',nearbyCoast))),
  writeFile(new URL('roads.geojson',out),JSON.stringify(collection('xanh-island-osm-roads',nearbyRoads))),
  writeFile(new URL('buildings.geojson',out),JSON.stringify(collection('xanh-island-existing-footprints',nearbyBuildings))),
  writeFile(new URL('parks.geojson',out),JSON.stringify(collection('xanh-island-planned-parks',parks))),
  writeFile(new URL('beaches.geojson',out),JSON.stringify(collection('xanh-island-planned-beach',beaches))),
  writeFile(new URL('landmarks.geojson',out),JSON.stringify(collection('xanh-island-planned-landmarks',plannedLandmarks))),
  writeFile(new URL('plan-blocks.geojson',out),JSON.stringify(collection('xanh-island-plan-blocks',planBlocks))),
  writeFile(new URL('masterplan-control-points.json',out),JSON.stringify({...control,observedScaleMetersPerPixel:observedScale,fitScaleMetersPerPixel:scale,sourceImagePackaged:false},null,2)),
])

const pageW=1590,pageH=1450,pad=100
const spanX=bounds.maxX-bounds.minX,spanY=bounds.maxY-bounds.minY,scalePx=Math.min((pageW-2*pad)/spanX,(pageH-2*pad)/spanY)
const mapXY=([x,y])=>[pad+(x-bounds.minX)*scalePx,pageH-pad-(y-bounds.minY)*scalePx]
const esc=(text)=>String(text).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
const pathFrom=(coords,close=false)=>{const pts=coords.map(mapXY);return `M${pts.map(([x,y])=>`${x.toFixed(1)},${y.toFixed(1)}`).join('L')}${close?'Z':''}`}
const lineMarkup=nearbyRoads.map(f=>`<path d="${pathFrom(f.geometry.coordinates)}" fill="none" stroke="${['primary','secondary','tertiary'].includes(f.properties.highway)?'#78817d':'#a7aaa0'}" stroke-width="${['primary','secondary'].includes(f.properties.highway)?'3.2':'1.6'}" stroke-linecap="round" stroke-linejoin="round" opacity=".46"/>`).join('')
const buildMarkup=nearbyBuildings.map(f=>{
  const p=f.geometry.type==='Polygon'?f.geometry.coordinates[0]:f.geometry.coordinates[0]?.[0];if(!p)return''
  const d=pathFrom(p,true),src=f.properties.source||''
  const color=src.includes('OpenStreetMap')?'#7d927c':src.includes('Google')?'#aaa2c1':'#c4a77e'
  return `<path d="${d}" fill="${color}" fill-opacity=".56" stroke="#fbfaf4" stroke-width=".35"/>`
}).join('')
const islandD=island.features.map((feature)=>{
  const rings=feature.geometry.type==='Polygon'?feature.geometry.coordinates:feature.geometry.type==='MultiPolygon'?feature.geometry.coordinates.flat():[]
  return rings.map((ring)=>pathFrom(ring,true)).join('')
}).join('')
const coastlineMarkup=nearbyCoast.map(f=>`<path d="${pathFrom(f.geometry.coordinates)}" fill="none" stroke="#4a9fb2" stroke-width="2" opacity=".86"/>`).join('')
const parkColors=['#8bcf9d','#78c6a7','#b5d98a','#93c678','#a3cf99']
const parkMarkup=parks.map((f,i)=>`<path d="${pathFrom(f.geometry.coordinates[0],true)}" fill="${parkColors[i]}" fill-opacity=".62" stroke="#468b62" stroke-width="2" stroke-dasharray="7 5"/>`).join('')
const beachPath=pathFrom(beaches[0].geometry.coordinates[0],true)
const blockMarkup=planBlocks.map(f=>`<path d="${pathFrom(f.geometry.coordinates[0],true)}" fill="${f.properties.display_color}" fill-opacity=".78" stroke="#594f42" stroke-width="1.2"/>`).join('')
const boundaryPath=pathFrom(projectBoundary.geometry.coordinates[0],true)
const landmarkMarkup=plannedLandmarks.map((f)=>{const [x,y]=mapXY(f.geometry.coordinates);return `<g><circle cx="${x}" cy="${y}" r="6" fill="#f6d75e" stroke="#355c58" stroke-width="1.7"><title>${esc(f.properties.amenity_id)} · ${esc(f.properties.name)} · ESTIMATED</title></circle></g>`}).join('')
const boundaryPoints=siteRing.map(mapXY),labelPos=mapXY(fromPlanPixel([1660,560]))
const labels=parks.map((f,i)=>{const [x,y]=mapXY(f.geometry.coordinates[0].reduce((sum,p)=>[sum[0]+p[0]/f.geometry.coordinates[0].length,sum[1]+p[1]/f.geometry.coordinates[0].length],[0,0]));return `<text x="${x}" y="${y}" class="zone">${['A','B','C','D','E'][i]} · ${esc(f.properties.name.split(' — ')[0])}</text>`}).join('')
const scaleWidth=200*scalePx
const legend=`<g transform="translate(1080 170)"><rect x="0" y="0" width="410" height="445" rx="18" fill="#fffdf5" stroke="#d8ded0"/><text x="22" y="42" class="legend-title">CHÚ GIẢI · DỰ THẢO 2D</text><path d="M24 75h36" stroke="#727f7f" stroke-width="5"/><text x="76" y="81" class="legend">Đường hiện có · OSM</text><rect x="24" y="100" width="32" height="17" fill="#bdad8d"/><text x="76" y="114" class="legend">Footprint hiện có · GIS</text><rect x="24" y="134" width="32" height="17" fill="#8bcf9d" fill-opacity=".7"/><text x="76" y="148" class="legend">Công viên quy hoạch</text><rect x="24" y="168" width="32" height="17" fill="#88c93f"/><text x="76" y="182" class="legend">Boutique 5 tầng · ESTIMATED</text><rect x="24" y="202" width="32" height="17" fill="#f59b25"/><text x="76" y="216" class="legend">Boutique 4 tầng · ESTIMATED</text><rect x="24" y="236" width="32" height="17" fill="#62c6a7"/><text x="76" y="250" class="legend">Boutique 3 tầng · ESTIMATED</text><rect x="24" y="270" width="32" height="17" fill="#2c8ccb"/><text x="76" y="284" class="legend">Xanh Sky · vị trí ESTIMATED</text><rect x="24" y="304" width="32" height="17" fill="#e34b37"/><text x="76" y="318" class="legend">Khối 10 tầng theo hồ sơ</text><circle cx="40" cy="351" r="7" fill="#f6d75e" stroke="#355c58" stroke-width="2"/><text x="76" y="357" class="legend">Tiện ích đánh số theo tổng mặt bằng</text><text x="22" y="394" class="small">Ranh &amp; vị trí số hóa từ ảnh quy hoạch;</text><text x="22" y="416" class="small">cần đối chiếu bản vẽ 1:500 / ảnh thực tế.</text></g>`
const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="${pageW}" height="${pageH}" viewBox="0 0 ${pageW} ${pageH}"><style>text{font-family:Arial,sans-serif;fill:#243e3d}.title{font-size:30px;font-weight:700}.subtitle{font-size:15px}.zone{font-size:12px;font-weight:700;paint-order:stroke;stroke:#fffdf5;stroke-width:4px;stroke-linejoin:round}.legend-title{font-size:16px;font-weight:700}.legend{font-size:13px}.small{font-size:11px;fill:#586b63}.coord{font-size:11px;fill:#586b63}</style><rect width="100%" height="100%" fill="#b9dfeb"/><path d="${islandD}" fill="#d9e6cf" fill-rule="evenodd" stroke="none"/><g>${coastlineMarkup}${buildMarkup}${lineMarkup}<path d="${beachPath}" fill="#f0d79b" fill-opacity=".88" stroke="#c99e5d" stroke-width="2"/>${parkMarkup}${blockMarkup}<path d="${boundaryPath}" fill="none" stroke="#cb5c50" stroke-width="3" stroke-dasharray="11 8"/>${landmarkMarkup}${labels}</g><text x="60" y="58" class="title">XANH ISLAND · BẢN ĐỒ BỐ CỤC DỰ THẢO</text><text x="60" y="86" class="subtitle">Vịnh Trung tâm Cát Bà · EPSG:32648 · nền GIS hiện trạng + lớp quy hoạch số hóa</text><text x="60" y="112" class="subtitle">Quy mô tham chiếu pháp lý: 457.765 m² | vị trí hạng mục trong tổng mặt bằng: ESTIMATED</text>${legend}<g transform="translate(70 ${pageH-80})"><path d="M0 0h${scaleWidth.toFixed(1)}" stroke="#304b49" stroke-width="5"/><path d="M0 -8v16M${scaleWidth.toFixed(1)} -8v16" stroke="#304b49" stroke-width="2"/><text x="0" y="-16" class="coord">0</text><text x="${scaleWidth.toFixed(1)}" y="-16" text-anchor="end" class="coord">200 m</text><text x="${scaleWidth+28}" y="5" class="coord">N ↑ (grid UTM 48N)</text></g><text x="60" y="${pageH-27}" class="coord">© OpenStreetMap contributors · Overture Maps · Sun Group plan (linked reference only)</text></svg>`
await Promise.all([
  writeFile(new URL('xanh-island-layout-draft.svg',preview),svg),
  sharp(Buffer.from(svg)).png().toFile(fileURLToPath(new URL('xanh-island-layout-draft.png',preview))),
])

const metadata={
  createdAt:new Date().toISOString(),crs:'EPSG:32648',status:'BLOCKED_PENDING_VERIFIED_GIS',
  referenceArea:{projectAreaSquareMeters:457765,reportedOverallAreaSquareMeters:499945,source:'Hải Phòng EIA + developer disclosure'},
  controlPoints:control.controlPoints,observedPlanFitScaleMetersPerPixel:observedScale,appliedScaleMetersPerPixel:scale,
  counts:{osmRoads:nearbyRoads.length,existingBuildingFootprints:nearbyBuildings.length,plannedParks:parks.length,plannedLandmarks:plannedLandmarks.length,planBuildingBlocks:planBlocks.length},
  limitations:['The official masterplan is a non-georeferenced illustration, not an approved GIS/CAD base.','Project polygon, amenity positions, park extents and development blocks are ESTIMATED from the plan image and two OSM cove control points; there are zero independent surveyed checkpoints.','Existing coastline and mapped road/building layers retain source geometries and may not reflect latest construction/reclamation.','No approved georeferenced 1:500 boundary, project survey control, as-built shoreline, or detailed terrain surface is present in the workspace.','The Xanh Island geometry is gated off from the playable 3D scene until the 2D GIS is independently verified.'],
  sources:[
    {name:'Hải Phòng EIA report for Vịnh Trung tâm Cát Bà',url:'https://cdn.haiphong.gov.vn/gov-hpg/SiteFolders/sotnmt/5892/tintuc/2024/8/qdpd1.pdf',usage:'Site location bounds, adjacent roads, project land use and area.'},
    {name:'Xanh Island developer masterplan brochure, page 14',url:control.sourceUrl,usage:'Plan amenity names, relative placement, parcel categories; visual reference only.'},
    {name:'OpenStreetMap',usage:'Existing coastline, roads, building footprints; geometry retained in EPSG:32648.'},
    {name:'Overture Maps Buildings 2026-10-21.0',usage:'Additional existing footprint context; imagery detections remain estimated.'},
  ],
}
await writeFile(new URL('metadata.json',out),JSON.stringify(metadata,null,2))
console.log(JSON.stringify(metadata.counts,null,2))
