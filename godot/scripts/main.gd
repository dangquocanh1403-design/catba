extends Node3D
## Cảnh chính: dựng môi trường, địa hình, biển, camera và HUD từ data/ (tools/export-godot.mjs).
##
## Tham số dòng lệnh (sau "--"), dùng để thử nghiệm:
##   --time=17:30        giờ Việt Nam cố định
##   --loc=cat-co-1      nhảy tới địa danh (id trong data/manifest.json)
##   --at=E,N[,cao]      đặt camera tại tọa độ UTM 48N
##   --look=E,N[,cao]    hướng camera về điểm UTM
##   --walk              bắt đầu ở chế độ đi bộ tại vị trí --at / --loc (mặc định khi không có --at)
##   --screenshot=đường_dẫn.png  chụp ảnh sau vài khung hình rồi thoát
##   --help-text         mở sẵn bảng phím và thông số (F1)
##   --no-hud            ẩn chữ trên màn hình (để chụp ảnh sạch)
##   --shots=danh_sách.txt  chụp nhiều góc trong một lần chạy, mỗi dòng: tệp.png x z cao nhìn_x nhìn_z nhìn_cao [góc mở đứng, độ] (tọa độ game)

## Mặt nước hiển thị thấp hơn 0 m một chút: DEM ghi khu đất lấn biển Xanh Island ở 0,0 m (ảnh DEM chụp trước
## khi san lấp), để nước không trùng mặt đất. 0,25 m nằm trong biên độ thủy triều Cát Bà (ESTIMATED).
const SEA_LEVEL := -0.25
## Ẩn (chỉ khi HIỂN THỊ) nhà OSM trên sườn núi theo yêu cầu người dùng 2026-12-23; dữ liệu nguồn giữ nguyên.
## Chạy với `-- --all-buildings` để hiện lại toàn bộ, `-- --infill` để bật lớp nhà trang trí (tắt mặc định).
const HIDE_HILLSIDE := true

var manifest: Dictionary
var terrain: IslandTerrain
var buildings: Buildings
var wall_mat: ShaderMaterial
var square: XanhSquare
var cat_co: CatCo
var cat_co_walk: CatCoWalk
var beaches: Beaches
var axis: XanhAxis
var landmarks: Landmarks
var town: Neighbourhood
var fort: Fort
var stadium: Stadium
var tung_thu: TungThu
var tung_town: Neighbourhood
var ben_beo: BenBeo
var fleet: Fleet
var crowd: Crowd # người đi dạo
var traffic: Traffic # xe NPC chạy trong thành phố (scripts/traffic.gd)
var beo_town: Neighbourhood
var cai_vieng: CaiVieng
var lan_ha: LanHa
const BAY_TREES := [0.45, 0.6, 1.0] # tầm nhìn cây trong vịnh Lan Hạ theo mức đồ họa
const ANIMAL_REACH := [0.7, 1.0, 1.25] # tầm nhìn động vật theo mức đồ họa
var _bay_stop := -1
var _park_stop := -1
var palm_meshes: Array = [] # [cọ gần, cọ xa] dùng lại cho vịnh Lan Hạ
var ferries: Ferry
var coast: CoastRoad
var island_roads: Array[IslandRoad] = [] # đường xuyên đảo: nhánh A thị trấn - vườn, nhánh B vườn - Hiền Hào
var hospital_cave: HospitalCave
const GIA_LUAN_WATER := Vector4(-9000.0, -17500.0, -5600.0, -12950.0) # biển quanh bến Gia Luận: nước xanh ngọc như vịnh Lan Hạ (ảnh vệ tinh, ảnh chụp)
var _hamlet_stop := -1 # phím Khe Sâu, tổ dân phố 3
var _north_stop := -1
var _civic_stop := -1
var _petrol_stop := -1
var _focused := true # cửa sổ game đang được chọn
var _market_stop := -1
var _tung_stop := -1 # phím Tùng Thu: bãi tắm, khu Cái Giá, đảo biệt thự
var gia_luan: GiaLuan # bến phà Gia Luận ở đầu bắc đảo; đường ra bến nằm cuối island_roads
var police: PoliceHQ # trụ sở công an (tools/civic.py, scripts/police.gd)
var hospital: CatBaHospital # bệnh viện đa khoa (tools/civic.py, scripts/hospital.gd)
var petrol: PetrolStations # hai cây xăng Petrolimex (tools/petrol.py, scripts/petrol.gd)
var school_cafes: SchoolCafes # quán nước quanh ba trường (tools/school_cafes.py, scripts/school_cafes.gd)
var _cafe_stops := {} # phím trường -> lần bấm gần nhất
var small_man_bar: SmallManBar # quán Small Man Bar đối diện cổng Sun Cát Bà (tools/small_man_bar.py, scripts/small_man_bar.gd)
var style_shops: StyleShops # cửa hàng quần áo, tiệm tóc, tiệm xăm (tools/style_shops.py, scripts/style_shops.gd)
var gym: QuocGym # phòng gym Quốc Fitness (tools/gym.py, scripts/gym.gd)
var gym_visit: GymVisit # tập máy, cơ to dần (scripts/gym_visit.gd)
var style_visit: StyleVisit # đổi quần áo, tóc tại cửa hàng, có trả tiền (scripts/style_visit.gd)
var more_schools: MoreSchools # 14 cơ sở mầm non, tiểu học, THCS khắp đảo (tools/more_schools.py, scripts/more_schools.gd)
var khe_sau: KheSau # khu tập thể 54 căn ở Khe Sâu (tools/khe_sau.py, scripts/khe_sau.gd)
var amatina: Amatina # khu đô thị Cái Giá ở Tùng Thu
var port_details: PortDetails
var solids: Solids # va chạm cho thân cây, cột, biển báo (scripts/solids.gd)
var park: NationalPark
var lights: StreetLights
var player: Player
var animals: Animals # chó, mèo, gà, khỉ, chim (scripts/animals.gd, animal_homes.gd)
var walking := false
var quality_level := 1
var environment: Environment
var sea: MeshInstance3D
var sun_light: DirectionalLight3D
var vegetation: Vegetation
var palms: Palms
var street: StreetDetails
var _spawn := Vector3.INF # điểm đứng của nhân vật khi nhảy tới địa danh
var camera: FlyCamera
var day_night: DayNight
var hud: GameHud # thanh trạng thái, minimap, bảng phím F1 (scripts/game_hud.gd)
var guide: Guide # điểm đến và chỉ đường (scripts/guide.gd)
var bag_world: BagWorld # balo (scripts/bag.gd, bag_world.gd, bag_panel.gd, items.gd)
var phone: Phone # điện thoại (scripts/phone.gd)
var atm: Atm # cây ATM (scripts/atm.gd)
var wallet: Wallet # tiền (scripts/wallet.gd); nơi khác gọi Wallet.me
var jobs: Jobs # nghề nghiệp (scripts/jobs.gd)
var vitals: Vitals # máu, thể lực, độ no, độ khát (scripts/vitals.gd)
var locations: Array = []
var _args := {}
var hidden_hillside := 0
var infill_count := 0
var _frames := 0
signal progress(part: float) # 0..1, chỉ phát khi staged
signal finished
var staged := false # true: dựng map từng phần, giữa các phần nhường một khung hình cho intro (scripts/intro.gd)
var built := false


func _ready() -> void:
	Solids.reset()
	Settings.setup() # phím, âm lượng, chuột đã lưu (scripts/settings.gd, keys.gd)
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""

	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://data/manifest.json"))
	locations = manifest.locations

	Pbr.setup()
	Quality.prepare(get_viewport(), str(_args.get("card", ""))) # trước khi dựng map: --card=strong|weak để ép
	var env := _make_environment()
	environment = env
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 1800.0
	sun.directional_shadow_split_1 = 0.03
	sun.directional_shadow_split_2 = 0.12
	sun.directional_shadow_split_3 = 0.4
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.0
	sun.light_angular_distance = 0.5
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(sun)
	sun_light = sun
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.directional_shadow_max_distance = 600.0
	add_child(moon)

	if staged:
		await _breath(0.09)
	terrain = IslandTerrain.new()
	terrain.name = "Terrain"
	terrain.load_dem(manifest)
	terrain.load_focus()
	terrain.pit = XanhAxis.pit()
	await terrain.build(_make_terrain_material(), _breath.bind(0.13, 0.32) if staged else Callable())
	add_child(terrain)
	for o in terrain.outposts:
		o.build(terrain, _noise_tex(0.01, false, 512))

	var layers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/focus_layers.json"))
	var noise := _noise_tex(0.01, false, 512)

	var roads := Roads.new()
	roads.name = "Roads"
	roads.terrain = terrain
	var road_mat := ShaderMaterial.new()
	road_mat.shader = load("res://shaders/road.gdshader")
	road_mat.set_shader_parameter("noise_tex", noise)
	road_mat.set_shader_parameter("road_noise", noise)
	Roads.apply(road_mat)
	XanhAxis.apply(road_mat)
	if layers.get("xanhSquare") != null:
		for p in layers.xanhSquare.plaza.polygon:
			roads.skip_area.append(Vector2(p[0], -float(p[1])))
	if FileAccess.file_exists("res://data/xanh_features.json"):
		var mem: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_features.json")).get("memorial", {})
		if mem.has("center"):
			road_mat.set_shader_parameter("keep_out", Vector3(float(mem.center[0]), float(mem.center[1]), 9.9))
	for id in CatCoWalk.load_data().get("ids", []):
		roads.own_mesh[id] = true
	# Pháo đài Thần công: lối đi vòng qua hố pháo và hào (tools/fort.py) thay cho dải OSM đi xuyên qua.
	var fort_data := Fort.load_fort()
	for id in fort_data.get("replaced", []):
		roads.own_mesh[id] = true
	layers.gone_roads = fort_data.get("replaced", []) # bản đồ và chỉ đường không dẫn vào hố pháo, hầm
	layers.roads.append_array(fort_data.get("roads", []))
	# Phố Tùng Thu và các ngõ khu nhà dân đo lại trên ảnh vệ tinh 08/01/2026 (tools/tung_thu.py) thay cho tim đường OSM.
	var tung_data := terrain.tung
	if not tung_data.is_empty():
		layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return not tung_data.replaced.has(r.id)) + tung_data.roads
	# Phố Cái Bèo từ ngã ba thị trấn ra bến Bèo đo lại trên ảnh vệ tinh (tools/ben_beo.py).
	var beo_data := terrain.beo
	if not beo_data.is_empty():
		layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return not beo_data.replaced.has(r.id)) + beo_data.roads
	# Đường vào bệnh viện, lối bộ phía nam trụ sở công an (tools/civic.py).
	var civic_data := terrain.civic
	if not civic_data.is_empty():
		layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return not civic_data.replaced.has(r.id)) + civic_data.roads
	roads.own_mesh["way/494169385:0"] = true # lối cắt ngang sân nhà thi đấu: sân đã lát riêng (scripts/stadium.gd)
	roads.build(layers.roads, road_mat)
	add_child(roads)
	if staged:
		await _breath(0.39)

	buildings = Buildings.new()
	buildings.name = "Buildings"
	buildings.terrain = terrain
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/building_wall.gdshader")
	wall_mat.set_shader_parameter("noise_tex", noise)
	var roof_mat := ShaderMaterial.new()
	roof_mat.shader = load("res://shaders/building_roof.gdshader")
	roof_mat.set_shader_parameter("noise_tex", noise)
	var osm_total: int = layers.buildings.size()
	# Nhà vẽ theo ảnh vệ tinh Esri ở chỗ OSM chưa có (data/imagery_buildings.json, hình ESTIMATED).
	if FileAccess.file_exists("res://data/imagery_buildings.json"):
		var extra: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/imagery_buildings.json"))
		layers.buildings.append_array(extra.buildings)
		print("Nhà vẽ theo ảnh vệ tinh: %d" % extra.buildings.size())
	var shown := []
	# Danh sách ẩn do tools/bake-infill.mjs lập (sườn núi + ảnh vệ tinh là cây); thiếu file thì chỉ theo độ dốc.
	var hide_ids := {}
	var use_list := FileAccess.file_exists("res://data/hidden_buildings.json")
	if use_list:
		for id in JSON.parse_string(FileAccess.get_file_as_string("res://data/hidden_buildings.json")).ids:
			hide_ids[id] = true
	# Chỉnh hình hiển thị (tools/fix-buildings.py): cắt phần nhà chồng lên nhà khác / lấn lòng đường, ẩn bản vẽ trùng.
	var fix_rings := {}
	var fix_hide := {}
	if FileAccess.file_exists("res://data/building_fixes.json"):
		var fx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/building_fixes.json"))
		fix_rings = fx.rings
		for id in fx.hide:
			fix_hide[id] = true
	# Số tầng ước tính nhà phố Xanh Island (tools/xanh-heights.py; ESTIMATED theo quy hoạch, không phải số đo).
	var est_levels := {}
	var towers := {}
	var white_ids := {}
	if FileAccess.file_exists("res://data/xanh_heights.json"):
		var xh: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_heights.json"))
		est_levels = xh.levels
		towers = xh.get("towers", {})
		for id in xh.get("white", []):
			white_ids[id] = true
	# Màu mái đo từ ảnh vệ tinh (tools/roof-colors.py, ESTIMATED).
	var roof_sat := {}
	if FileAccess.file_exists("res://data/roof_colors.json"):
		roof_sat = JSON.parse_string(FileAccess.get_file_as_string("res://data/roof_colors.json")).colors
	# Nhà OSM được thay bằng mô hình chi tiết theo video (scripts/xanh_features.gd).
	if FileAccess.file_exists("res://data/xanh_features.json"):
		for id in JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_features.json")).get("replaces", []):
			fix_hide[id] = true
	# Khu Cát Cò: nhà tách khối, màu và mái theo video (ESTIMATED), xem data/cat_co_buildings.json.
	var resort_data := {}
	if FileAccess.file_exists("res://data/cat_co_buildings.json"):
		resort_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/cat_co_buildings.json"))
		for id in resort_data.hide:
			fix_hide[id] = true
	var axis_data := XanhAxis.load_data()
	for id in axis_data.get("replaces", []):
		fix_hide[id] = true
	# Chợ Cát Bà và ba trường ở Hà Sen: mô hình riêng (scripts/landmarks.gd, tools/landmarks.py).
	var mark_data := Landmarks.load_data()
	for id in mark_data.get("replaces", []):
		fix_hide[id] = true
	est_levels.merge(mark_data.get("levels", {}))
	for id in tung_data.get("replaces", []): # nhà khu Tùng Dinh vẽ lại từng căn (tools/tung_thu.py)
		fix_hide[id] = true
	for id in beo_data.get("replaces", []): # nhà dọc Phố Cái Bèo và quanh bến vẽ lại từng căn (tools/ben_beo.py)
		fix_hide[id] = true
	for id in civic_data.get("replaces", []): # các dãy nhà bệnh viện, trụ sở công an dựng riêng (tools/civic.py)
		fix_hide[id] = true
	var petrol_data := PetrolStations.load_petrol()
	for id in petrol_data.get("replaces", []): # mái che, nhà sau và hai nhà bên của cây xăng Hà Sen dựng riêng (tools/petrol.py)
		fix_hide[id] = true
	var cafe_data := SchoolCafes.load_cafes()
	for id in cafe_data.get("replaces", []): # nhà của bốn quán nước ở Hà Sen dựng riêng (tools/school_cafes.py)
		fix_hide[id] = true
	for k in cafe_data.get("rings", []): # cây trong vườn nhà cũ, xe máy đỗ lề đường không chắn quán
		var ring := PackedVector2Array(k.ring.map(func(p: Array) -> Vector2: return Vector2(p[0], -float(p[1]))))
		Neighbourhood.keep_out.append(Geometry2D.offset_polygon(ring, 0.6 if k.id in ["quannuoc/tra-da", "quannuoc/nuoc-mia"] else 1.6)[0])
	if terrain.estate != null: # nhà cũ trong ranh khu đô thị Cái Giá dựng lại (tools/amatina.py)
		for id in terrain.estate.info.replaces:
			fix_hide[id] = true
	var bar_data := SmallManBar.load_bar()
	for id in bar_data.get("replaces", []): # nhà The Bigman dựng lại thành quán Small Man Bar (tools/small_man_bar.py)
		fix_hide[id] = true
	var style_data := StyleShops.load_shops() # cửa hàng quần áo, tiệm tóc, tiệm xăm (tools/style_shops.py)
	for id in style_data.get("replaces", []):
		fix_hide[id] = true
	fix_rings.merge(style_data.get("trims", {}), true)
	for k in style_data.get("rings", []):
		Neighbourhood.keep_out.append(Geometry2D.offset_polygon(MeshKit._game_ring(k.ring), 1.2)[0])
	var gym_data := QuocGym.load_gym() # phòng gym Quốc Fitness (tools/gym.py)
	for id in gym_data.get("replaces", []):
		fix_hide[id] = true
	for k in gym_data.get("rings", []):
		Neighbourhood.keep_out.append(Geometry2D.offset_polygon(MeshKit._game_ring(k.ring), 1.2)[0])
	var modelled := [] # hình bao OSM của các công trình dựng riêng, chỉ để vẽ minimap
	for b in layers.buildings:
		if fix_hide.has(b.id):
			if civic_data.get("replaces", []).has(b.id) or petrol_data.get("replaces", []).has(b.id) or cafe_data.get("replaces", []).has(b.id):
				modelled.append(b)
			continue
		if not resort_data.is_empty() and resort_data.split.has(b.id):
			var k := 0
			for part in resort_data.split[b.id]:
				var piece: Dictionary = b.duplicate()
				piece.merge(part, true)
				piece.erase("ring")
				if part.has("ring"):
					piece.polygons = [[part.ring]]
					piece.id = "%s#%d" % [b.id, k] if k > 0 else b.id
				shown.append(piece)
				k += 1
			continue
		if fix_rings.has(b.id):
			b = b.duplicate()
			b.polygons = [[fix_rings[b.id]]]
		if est_levels.has(b.id):
			b = b.duplicate()
			b.estLevels = int(est_levels[b.id])
		if towers.has(b.id):
			b = b.duplicate()
			b.heightMeters = float(towers[b.id]) # ESTIMATED, xem xanh_heights.json towers_note
		if white_ids.has(b.id):
			b = b.duplicate()
			b.facadeColor = "#f1efe9" # tường trắng như video/ảnh (ESTIMATED)
		if roof_sat.has(b.id):
			b = b.duplicate()
			b.roofSat = roof_sat[b.id]
		var hide: bool = hide_ids.has(b.id) if use_list else Buildings.is_hillside(b, terrain)
		if HIDE_HILLSIDE and not _args.has("all-buildings") and hide:
			hidden_hillside += 1
			continue
		shown.append(b)
	# Nhà trang trí (không phải dữ liệu) TẮT mặc định từ 2026-12-24: người dùng yêu cầu map giống thật ~90 %. Bật: `-- --infill`.
	if _args.has("infill") and FileAccess.file_exists("res://data/infill_houses.json"):
		var infill: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/infill_houses.json"))
		infill_count = infill.buildings.size()
		shown.append_array(infill.buildings)
	for k in axis_data.get("kiosks", []):
		shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
	for k in mark_data.get("rings", []) + mark_data.get("sites", []) + mark_data.get("clear", []):
		shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
	if not fort_data.is_empty():
		for k in Fort.footprints(fort_data):
			shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
	if not tung_data.is_empty():
		for k in TungThu.footprints(tung_data):
			shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
	if not beo_data.is_empty():
		for k in BenBeo.footprints(beo_data):
			shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
	for k in CivicKit.footprints(civic_data):
		shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
	for k in petrol_data.get("rings", []) + cafe_data.get("rings", []):
		shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
	for k in bar_data.get("rings", []) + style_data.get("rings", []) + gym_data.get("rings", []):
		shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
	shown.append_array(CoastRoad.houses().filter(func(b: Dictionary) -> bool: return not fix_hide.has(b.id))) # nhà dọc đường ven biển (tools/coast_road.py)
	shown.append_array(IslandRoad.island_houses()) # nhà dọc đường xuyên đảo (tools/island_road.py)
	shown.append_array(IslandRoad.island_houses("gia_luan")) # làng Gia Luận (tools/gia_luan_road.py)
	var khe_data := KheSau.load_khe_sau()
	shown.append_array(khe_data.get("houses", [])) # nhà hàng xóm quanh khu tập thể Khe Sâu (tools/khe_sau.py)
	for k in khe_data.get("units", []): # 54 căn vẽ riêng ở scripts/khe_sau.gd: cây, thú tránh ra, minimap vẽ từng căn
		shown.append({"id": "khesau/%s%d" % [k.row, k.n], "polygons": [[k.ring]], "model": true})
	if terrain.estate != null: # khu đô thị Cái Giá ở Tùng Thu (tools/amatina.py): minimap vẽ từng nhà, cây và thú tránh ra
		shown.append_array(Amatina.footprints(terrain.estate.info))
	var school_data := MoreSchools.load_more_schools() # các trường còn thiếu (tools/more_schools.py): bỏ nhà cũ trên sân, thêm nhà hàng xóm, hình bao cho minimap
	if not school_data.is_empty():
		shown.assign(MoreSchools.trim_houses(shown, school_data))
		shown.append_array(school_data.houses)
		shown.append_array(MoreSchools.rings(school_data))
		for k: Dictionary in school_data.sites:
			for p: Dictionary in k.pads:
				Neighbourhood.keep_out.append(Geometry2D.offset_polygon(MeshKit._game_ring(p.ring), 0.8)[0])
	layers.modelled = modelled
	layers.map_lines = khe_data.get("lines", []) + (terrain.estate.info.lines if terrain.estate != null else []) + school_data.get("lines", []) # ngõ trong khu Khe Sâu, đường trong khu Cái Giá cho minimap
	layers.buildings = shown # các lớp sau (cây, xe máy, dừa) tránh đúng các nhà đang hiển thị
	print("Nhà OSM: %d, ẩn trên sườn núi: %d, nhà trang trí đất bằng (KHÔNG phải dữ liệu): %d" % [osm_total, hidden_hillside, infill_count])
	_index_blockers(layers.buildings)
	buildings.road_dist = _road_dist
	buildings.build(layers.buildings, wall_mat, roof_mat)
	add_child(buildings)
	if staged:
		await _breath(0.42)

	square = XanhSquare.new()
	square.name = "XanhSquare"
	square.terrain = terrain
	var paving := ShaderMaterial.new()
	paving.shader = load("res://shaders/paving.gdshader")
	paving.set_shader_parameter("noise_tex", noise)
	var pool := ShaderMaterial.new()
	pool.shader = load("res://shaders/pool.gdshader")
	pool.set_shader_parameter("wave", _noise_tex(0.05, true, 256))
	var hedge := Pbr.surface(Pbr.L_FOLIAGE, 1.1, 1.0, 0.8)
	hedge.set_shader_parameter("tint", Color("4a6d2c"))
	var lawn := ShaderMaterial.new()
	lawn.shader = Pbr.shader("lawn")
	lawn.set_shader_parameter("noise_tex", noise)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f4f4f0")
	white.roughness = 0.35
	if layers.xanhSquare != null and axis_data.is_empty():
		square.build(layers.xanhSquare, paving, pool, hedge, white, lawn)
		terrain.material.set_shader_parameter("bowl", square.bowl)
	add_child(square)

	var veg := Vegetation.new()
	veg.name = "Vegetation"
	veg.terrain = terrain
	var trunk := Pbr.bark(false, Color("75604c"))
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/leaves.gdshader")
	leaves.set_shader_parameter("noise_tex", noise)
	var lc_a: Texture2D = load("res://data/landcover_a.png")
	var lc_b: Texture2D = load("res://data/landcover_b.png")
	veg.landcover_a = _readable(lc_a.get_image())
	veg.landcover_b = _readable(lc_b.get_image())
	var lcm: Dictionary = manifest.landcover
	veg.lc_rect = Vector4(lcm.west, lcm.north, float(lcm.width) * lcm.resolution, float(lcm.height) * lcm.resolution)
	veg.block_layers(layers.buildings, layers.roads + CoastRoad.stub())
	var focus_centre := Geo.game_to_godot(Vector2(200, -600))
	vegetation = veg
	veg.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/vegetation.json")), trunk, leaves, focus_centre, CoastRoad.trees() + IslandRoad.island_trees() + IslandRoad.island_trees("gia_luan"))
	add_child(veg)
	if staged:
		await _breath(0.55)

	# Cây dừa trang trí ven đường trục và mép bãi tắm (họa tiết, không phải dữ liệu).
	palms = Palms.new()
	palms.name = "Palms"
	palms.terrain = terrain
	var palm_trunk := Pbr.bark(true, Color("94836a"))
	var fronds := ShaderMaterial.new()
	fronds.shader = load("res://shaders/fronds.gdshader")
	fronds.set_shader_parameter("noise_tex", noise)
	palms.road_dist = _road_dist
	palms.build(layers, terrain.focus.get("beaches", []), palm_trunk, fronds)
	add_child(palms)

	cat_co = CatCo.new()
	cat_co.name = "CatCo"
	cat_co.terrain = terrain
	var stone := ShaderMaterial.new()
	stone.shader = load("res://shaders/stone.gdshader")
	stone.set_shader_parameter("noise_tex", noise)
	var rock := Pbr.surface(Pbr.L_ROCK, 3.0, 1.0, 0.92)
	rock.set_shader_parameter("tint", Color("8d8d88"))
	rock.set_shader_parameter("srgb", 0.0)
	var plain := Pbr.surface(Pbr.L_PALM_BARK, 0.9, 0.55, 0.85)
	plain.set_shader_parameter("srgb", 0.0)
	if layers.catCo != null and terrain.focus.has("beaches"):
		cat_co.build(terrain.focus.beaches, layers.catCo, {"seawall": stone, "rock": rock, "plain": plain})
	add_child(cat_co)
	# Đường ven biển Cát Cò 1–3, bậc thang, sân quay xe, hồ bơi, Cầu Mây (scripts/cat_co_walk.gd).
	cat_co_walk = CatCoWalk.new()
	cat_co_walk.name = "CatCoWalk"
	cat_co_walk.terrain = terrain
	cat_co_walk.build(layers.roads, pool, leaves)
	add_child(cat_co_walk)
	if layers.catCo != null and terrain.focus.has("beaches"):
		beaches = Beaches.new()
		beaches.name = "Beaches"
		beaches.terrain = terrain
		beaches.build(terrain.focus.beaches, layers.catCo.coastline, pool, leaves)
		add_child(beaches)
	if layers.xanhSquare != null and not axis_data.is_empty():
		axis = XanhAxis.new()
		axis.name = "XanhAxis"
		axis.terrain = terrain
		axis.build(layers.xanhSquare.artworks, pool, leaves)
		add_child(axis)
	if not resort_data.is_empty():
		var resort := Resort.new()
		resort.name = "Resort"
		resort.terrain = terrain
		resort.build(resort_data, buildings.custom, leaves)
		add_child(resort)

	lights = StreetLights.new()
	lights.name = "StreetLights"
	lights.terrain = terrain
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("4d5257")
	metal.metallic = 0.6
	metal.roughness = 0.45
	lights.road_dist = _road_dist
	lights.build(layers.roads, layers.litWays, metal)
	add_child(lights)
	if staged:
		await _breath(0.57)

	# Cầu tàu + tàu thuyền đo trên ảnh vệ tinh Esri (data/harbour.json).
	var harbour := Harbour.new()
	harbour.name = "Harbour"
	var pier_mat := StandardMaterial3D.new()
	pier_mat.vertex_color_use_as_albedo = true
	pier_mat.vertex_color_is_srgb = true
	pier_mat.albedo_color = Color(1, 1, 1)
	pier_mat.roughness = 0.85
	harbour.build(pier_mat, metal)
	add_child(harbour)
	print("Cảng: %d cầu tàu, %d tàu (theo ảnh vệ tinh Esri)" % [harbour.count_piers, harbour.count_boats])

	# Xe đỗ, biển quảng cáo: TRANG TRÍ (xem street_details.gd). Vỉa hè tô phẳng cùng mặt đường.
	var car_mat := ShaderMaterial.new()
	car_mat.shader = load("res://shaders/car.gdshader")
	var board_mat := ShaderMaterial.new()
	board_mat.shader = load("res://shaders/billboard.gdshader")
	street = StreetDetails.new()
	street.name = "StreetDetails"
	street.terrain = terrain
	street.build(layers, car_mat, board_mat, metal)
	add_child(street)

	if not mark_data.is_empty():
		landmarks = Landmarks.new()
		landmarks.name = "Landmarks"
		landmarks.terrain = terrain
		landmarks.build(pool, leaves, noise, car_mat)
		add_child(landmarks)
		lights._lights.append_array(landmarks.lamps)
		# Tổ dân phố 3: từng nhà đo trên ảnh vệ tinh, ngõ trên dốc (tools/tdp3.py, scripts/neighbourhood.gd).
		town = Neighbourhood.new()
		town.name = "Neighbourhood"
		town.terrain = terrain
		town.raise_town(landmarks, leaves, car_mat)
		add_child(town)
		if staged:
			await _breath(0.6)
		lights._lights.append_array(town.lamps)
		# Khu thể thao Cát Bà: nhà thi đấu, sân bóng, sân vận động (tools/stadium.py, scripts/stadium.gd).
		stadium = Stadium.new()
		stadium.name = "Stadium"
		stadium.terrain = terrain
		stadium.small_palm = palms._palm_mesh(palm_trunk, fronds, true)
		stadium.raise_stadium(landmarks, leaves, car_mat)
		add_child(stadium)
		if staged:
			await _breath(0.62)
		lights._lights.append_array(stadium.lamps)
		# Bãi tắm Tùng Thu, đường ra bãi và khu nhà dân đầu Phố Tùng Dinh (tools/tung_thu.py, scripts/tung_thu.gd).
		if not tung_data.is_empty():
			tung_town = Neighbourhood.new()
			tung_town.name = "TungDinh"
			tung_town.terrain = terrain
			tung_town.raise_town(landmarks, leaves, car_mat, JSON.parse_string(FileAccess.get_file_as_string("res://data/tung_dinh_ground.json")))
			add_child(tung_town)
			lights._lights.append_array(tung_town.lamps)
			tung_thu = TungThu.new()
			tung_thu.name = "TungThu"
			tung_thu.terrain = terrain
			tung_thu.palm = [palms._palm_mesh(palm_trunk, fronds, true), palms._palm_mesh(palm_trunk, fronds, false)]
			tung_thu.raise_beach(landmarks, leaves, car_mat)
			add_child(tung_thu)
			if staged:
				await _breath(0.65)
			lights._lights.append_array(tung_thu.lamps)
			for loc in locations: # địa danh có sẵn (phím 6): đứng trên bãi thay vì giữa polygon OSM
				if loc.id == "tung-thu":
					loc.merge(tung_data.place, true)
			locations.append(tung_town.town.place)
		# Bến Bèo, Phố Cái Bèo, đảo đá, bè cá và thuyền lái được (tools/ben_beo.py, scripts/ben_beo.gd, beo_shore.gd, beo_bay.gd, boat.gd).
		if not beo_data.is_empty():
			beo_town = Neighbourhood.new()
			beo_town.name = "CaiBeo"
			beo_town.terrain = terrain
			beo_town.raise_town(landmarks, leaves, car_mat, beo_data.town)
			add_child(beo_town)
			lights._lights.append_array(beo_town.lamps)
			ben_beo = BenBeo.new()
			ben_beo.name = "BenBeo"
			ben_beo.terrain = terrain
			ben_beo.palm = [palms._palm_mesh(palm_trunk, fronds, true), palms._palm_mesh(palm_trunk, fronds, false)]
			ben_beo.raise_harbour(leaves, noise, car_mat)
			add_child(ben_beo)
			if staged:
				await _breath(0.69)
			lights._lights.append_array(ben_beo.lamps)
			for loc in locations: # địa danh có sẵn (phím 8): đứng ở sân trước nhà chờ
				if loc.id == "cai-beo":
					loc.merge({"name": "Bến Bèo (bến tàu du lịch Cái Bèo)", "game": beo_data.place.game, "look": beo_data.place.look}, true)
		# Trụ sở Công an Đặc khu Cát Hải và Bệnh viện Đa khoa Cát Bà (tools/civic.py, scripts/police.gd, scripts/hospital.gd).
		if not civic_data.is_empty():
			var grey_trunk := Pbr.bark(true, Color("aca899")) # thân cau vua xám nhạt
			police = PoliceHQ.new()
			police.name = "PoliceHQ"
			police.terrain = terrain
			police.palm = [palms._palm_mesh(grey_trunk, fronds, true, true), palms._palm_mesh(grey_trunk, fronds, false, true)]
			police.raise_hq(leaves, noise, car_mat)
			add_child(police)
			lights._lights.append_array(police.lamps)
			hospital = CatBaHospital.new()
			hospital.name = "CatBaHospital"
			hospital.terrain = terrain
			hospital.raise_hospital(leaves, noise, car_mat)
			add_child(hospital)
			if staged:
				await _breath(0.71)
			lights._lights.append_array(hospital.lamps)
			locations.append_array(civic_data.places)
		# Hai cây xăng Petrolimex: Cửa hàng 25 (Hà Sen), Cửa hàng 69 (đường ven biển) (tools/petrol.py, scripts/petrol.gd).
		if not petrol_data.is_empty():
			petrol = PetrolStations.new()
			petrol.name = "PetrolStations"
			petrol.terrain = terrain
			petrol.raise_stations(petrol_data, leaves, noise, car_mat)
			add_child(petrol)
			lights._lights.append_array(petrol.lamps)
			locations.append_array(petrol_data.places)
		# Quán nước quanh ba trường ở Hà Sen (tools/school_cafes.py, scripts/school_cafes.gd).
		if not cafe_data.is_empty():
			school_cafes = SchoolCafes.new()
			school_cafes.name = "SchoolCafes"
			school_cafes.terrain = terrain
			school_cafes.raise_cafes(cafe_data, leaves, noise, car_mat)
			add_child(school_cafes)
			lights._lights.append_array(school_cafes.lamps)
			locations.append_array(cafe_data.places)
		# Quán Small Man Bar và bưu điện đối diện cổng Sun Cát Bà (tools/small_man_bar.py, scripts/small_man_bar.gd).
		if not bar_data.is_empty():
			small_man_bar = SmallManBar.new()
			small_man_bar.name = "SmallManBar"
			small_man_bar.terrain = terrain
			small_man_bar.raise_bar(bar_data, leaves, noise, car_mat)
			add_child(small_man_bar)
			lights._lights.append_array(small_man_bar.lamps)
			locations.append_array(bar_data.places)
		# Cửa hàng quần áo, tiệm tóc trên Phố Cát Bà (tools/style_shops.py, scripts/style_shops.gd).
		if not style_data.is_empty():
			style_shops = StyleShops.new()
			style_shops.name = "StyleShops"
			style_shops.terrain = terrain
			style_shops.raise_shops(style_data, leaves, noise, car_mat)
			add_child(style_shops)
			lights._lights.append_array(style_shops.lamps)
			locations.append_array(style_data.places)
		# Phòng gym Quốc Fitness trên Phố Cát Bà (tools/gym.py, scripts/gym.gd).
		if not gym_data.is_empty():
			gym = QuocGym.new()
			gym.name = "QuocFitness"
			gym.terrain = terrain
			gym.raise_gym(gym_data, leaves, noise, car_mat)
			add_child(gym)
			lights._lights.append_array(gym.lamps)
			locations.append_array(gym_data.places)
		# Khu tái định cư (khu tập thể) Khe Sâu cạnh đường xuyên đảo (tools/khe_sau.py, scripts/khe_sau.gd).
		if not khe_data.is_empty():
			khe_sau = KheSau.new()
			khe_sau.name = "KheSau"
			khe_sau.terrain = terrain
			khe_sau.raise_town(khe_data, leaves, noise, car_mat)
			add_child(khe_sau)
			if staged:
				await _breath(0.73)
			lights._lights.append_array(khe_sau.lamps)
			locations.append_array(khe_data.places)
		# Các trường mầm non, tiểu học, THCS khắp đảo (tools/more_schools.py, scripts/more_schools.gd).
		if not school_data.is_empty():
			more_schools = MoreSchools.new()
			more_schools.name = "MoreSchools"
			more_schools.terrain = terrain
			more_schools.raise_schools(school_data, leaves, noise, car_mat)
			add_child(more_schools)
			if staged:
				await _breath(0.735)
			lights._lights.append_array(more_schools.lamps)
			locations.append_array(school_data.places)
		# Khu đô thị du lịch Cái Giá ở Tùng Thu (tools/amatina.py, scripts/amatina.gd).
		if terrain.estate != null:
			amatina = Amatina.new()
			amatina.name = "Amatina"
			amatina.terrain = terrain
			amatina.raise_estate(leaves, noise, car_mat)
			add_child(amatina)
			if staged:
				await _breath(0.75)
			lights._lights.append_array(amatina.lamps)
			locations.append_array(terrain.estate.info.places)
		# Đường ven biển Cát Bà (ĐT.356) tới ngã ba Cái Viềng (tools/coast_road.py, scripts/coast_road.gd).
		coast = CoastRoad.new()
		coast.name = "CoastRoad"
		coast.terrain = terrain
		coast.young_palm = stadium.small_palm
		coast.raise_coast(landmarks, leaves, car_mat, noise, lights.head_material)
		add_child(coast)
		if staged:
			await _breath(0.77)
		lights._lights.append_array(coast.lamps)
		if coast.road.has("place"):
			locations.append(coast.road.place)
		# Đường xuyên đảo tới Vườn quốc gia và Hiền Hào, Hang Quân Y (tools/island_road.py, scripts/island_road.gd, scripts/hospital_cave.gd).
		var island := IslandRoad.load_island()
		if not island.is_empty():
			for k in island.arms.size():
				var arm := IslandRoad.new()
				arm.name = "IslandRoad" + str(island.arms[k].name)
				arm.terrain = terrain
				arm.raise_arm(coast._mats, island, k, leaves, noise, lights.head_material)
				add_child(arm)
				lights._lights.append_array(arm.lamps)
				island_roads.append(arm)
			hospital_cave = HospitalCave.new()
			hospital_cave.name = "HospitalCave"
			hospital_cave.terrain = terrain
			hospital_cave.raise_cave(island.cave, leaves, noise, car_mat)
			add_child(hospital_cave)
			if staged:
				await _breath(0.81)
			lights._lights.append_array(hospital_cave.lamps)
			locations.append_array(island.places)
			# Đường từ Vườn quốc gia ra bến phà Gia Luận (tools/gia_luan_road.py).
			var north := IslandRoad.load_set("gia_luan")
			if not north.is_empty():
				var way := IslandRoad.new()
				way.name = "GiaLuanRoad"
				way.terrain = terrain
				way.raise_arm(coast._mats, north, 0, leaves, noise, lights.head_material)
				add_child(way)
				lights._lights.append_array(way.lamps)
				island_roads.append(way)
		for k in mark_data.places:
			locations.append(k)
		if town.town.has("place"):
			locations.append(town.town.place)

	if not fort_data.is_empty():
		fort = Fort.new()
		fort.name = "Fort"
		fort.terrain = terrain
		fort.raise_fort(leaves, noise)
		add_child(fort)
		locations.append(fort_data.place)

	# Bến phà Cái Viềng (tools/cai_vieng.py, scripts/cai_vieng.gd, scripts/ferry.gd).
	var port := CaiVieng.load_site()
	if not port.is_empty():
		cai_vieng = CaiVieng.new()
		cai_vieng.name = "CaiVieng"
		cai_vieng.terrain = terrain
		cai_vieng.raise_port(leaves, noise, car_mat)
		add_child(cai_vieng)
		port_details = PortDetails.new()
		port_details.name = "PortDetails"
		port_details.terrain = terrain
		port_details.raise_details(noise)
		add_child(port_details)
		ferries = Ferry.new()
		ferries.name = "Ferries"
		ferries.terrain = terrain
		ferries.raise_fleet(noise, car_mat)
		add_child(ferries)
		cai_vieng.walk_paths.append_array(ferries.walk_paths)
		lights._lights.append_array(cai_vieng.lamps)
		for loc in locations:
			if loc.id == port.place.id: # điểm đứng trên sân bến, nhìn ra dốc phà
				loc.game = port.place.game
				loc.look = port.place.look

	if staged:
		await _breath(0.83)
	palm_meshes = [palms._palm_mesh(palm_trunk, fronds, true), palms._palm_mesh(palm_trunk, fronds, false)]
	_make_bay(noise, leaves, trunk, car_mat) # vịnh Lan Hạ (tools/lan_ha/, scripts/lan_ha.gd, lan_ha_ground.gd)
	if lan_ha != null:
		lights._lights.append_array(lan_ha.lamps)
		locations.append(lan_ha.bay.stops[0])

	var water := _make_water()
	if not terrain.outposts.is_empty(): # đầm, ao, lạch trong rừng ngập mặn: nước lặng
		water.material_override.set_shader_parameter("calm_box2", Vector4(-13985.0, -10046.0, -13417.0, -9416.0))
		water.material_override.set_shader_parameter("murk_box", Vector4(-15400.0, -11200.0, -12700.0, -8700.0))
		terrain.material.set_shader_parameter("wet_rect", Vector4(-15000.0, 8700.0, -12300.0, 11400.0))
	if terrain.estate != null:
		water.material_override.set_shader_parameter("lagoon_box", Amatina.LAGOON)
	add_child(water)
	if staged:
		await _breath(0.86)
	sea = water
	# Hồ/ao trong mảnh 5 m: cùng shader nước biển, màu nước hồ xanh lục đục hơn, ít bọt (decorative tint).
	var lake_mat := _lake_material(water.material_override)
	# Vườn quốc gia Cát Bà (tools/national_park.py, scripts/national_park.gd và park_*.gd).
	for o in terrain.outposts:
		if o is ParkGround:
			park = NationalPark.new()
			park.name = "NationalPark"
			park.palm = [palms._palm_mesh(palm_trunk, fronds, true), palms._palm_mesh(palm_trunk, fronds, false)]
			park.car_mat = car_mat
			park.water_mat = lake_mat
			park.environment = env
			park.raise_park(o, leaves, noise)
			add_child(park)
			lights._lights.append_array(park.lamps)
			locations.append(o.info.place)
			locations.append(o.info.hq_place)
			for light: DirectionalLight3D in [sun, moon]: # nắng, trăng không chiếu vào lòng động Trung Trang
				light.light_cull_mask &= ~(1 << 10)
	# Bến phà Gia Luận (tools/gia_luan_road.py, scripts/gia_luan.gd).
	var north_port := GiaLuan.load_port()
	if not north_port.is_empty():
		gia_luan = GiaLuan.new()
		gia_luan.name = "GiaLuan"
		gia_luan.terrain = terrain
		gia_luan.palm = palm_meshes
		gia_luan.raise_terminal(leaves, noise, car_mat, lake_mat)
		add_child(gia_luan)
		lights._lights.append_array(gia_luan.lamps)
		locations.append_array(north_port.places)
		water.material_override.set_shader_parameter("jade_box2", GIA_LUAN_WATER)
	if staged:
		await _breath(0.94)
	var lakes := Lakes.new()
	lakes.name = "Lakes"
	lakes.build(terrain, lake_mat)
	# Kênh nằm sát mực biển: không cho sóng biển nhô lên khỏi mặt kênh.
	for lk in terrain.lakes:
		if float(lk.level) < 0.5:
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for q: Vector2 in lk.ring:
				lo = lo.min(Vector2(q.x, -q.y))
				hi = hi.max(Vector2(q.x, -q.y))
			water.material_override.set_shader_parameter("calm_box", Vector4(lo.x, lo.y, hi.x, hi.y))
	var quay_wall := ShaderMaterial.new()
	quay_wall.shader = load("res://shaders/paving.gdshader")
	quay_wall.set_shader_parameter("noise_tex", noise)
	quay_wall.set_shader_parameter("stone", Color(0.42, 0.40, 0.37))
	lakes.build_quays(terrain, paving, quay_wall)
	# Công trình quanh quảng trường Xanh theo video người dùng gửi (data/xanh_features.json, ESTIMATED).
	var features := XanhFeatures.new()
	features.name = "XanhFeatures"
	features.terrain = terrain
	features.road_mat = road_mat
	add_child(features)
	var prof: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/road_profiles.json"))
	features.build(layers, prof, roof_mat, pool, paving)
	add_child(lakes)
	# Thân cây, cột, biển báo, khối nhà vẽ gộp: chắn đường thật (scripts/solids.gd, tools/solids.py). Sau mọi phần trồng cây.
	solids = Solids.new()
	solids.name = "Solids"
	add_child(solids)
	solids.build(self, not _args.has("no-solids")) # --no-solids: để tools/solids.py dò lại từ đầu
	print("Va chạm thêm: %d thân cây, %d khối, cột, biển báo" % [solids.trunk_count, solids.part_count])
	if not _args.has("no-occlusion"): # thứ khuất sau núi, sau nhà thì khỏi vẽ (scripts/occlusion.gd)
		var hide := Occlusion.new()
		hide.name = "Occlusion"
		add_child(hide)
		hide.cover(buildings)
		get_viewport().use_occlusion_culling = true

	day_night = DayNight.new()
	day_night.sun = sun
	day_night.moon = moon
	day_night.environment = env
	day_night.sky_material = env.sky.sky_material
	day_night.water_material = water.material_override
	day_night.night_materials = [wall_mat, lake_mat, car_mat, board_mat]
	if beaches != null and beaches.glow != null:
		day_night.night_materials.append(beaches.glow)
	if axis != null:
		day_night.night_materials.append_array(axis.night_mats)
	if landmarks != null:
		day_night.night_materials.append_array(landmarks.night_mats)
	if fort != null:
		day_night.night_materials.append_array(fort.night_mats)
	if tung_thu != null:
		day_night.night_materials.append_array(tung_thu.night_mats)
	if ben_beo != null:
		day_night.night_materials.append_array(ben_beo.night_mats)
	if park != null:
		day_night.night_materials.append_array(park.night_mats)
	if lan_ha != null:
		day_night.night_materials.append_array(lan_ha.night_mats)
	if cai_vieng != null:
		day_night.night_materials.append_array(cai_vieng.night_mats + ferries.night_mats + port_details.night_mats)
	if gia_luan != null:
		day_night.night_materials.append_array(gia_luan.night_mats)
	if police != null:
		day_night.night_materials.append_array(police.night_mats + hospital.night_mats)
	if petrol != null:
		day_night.night_materials.append_array(petrol.night_mats)
	if school_cafes != null:
		day_night.night_materials.append_array(school_cafes.night_mats)
	if small_man_bar != null:
		day_night.night_materials.append_array(small_man_bar.night_mats)
	if style_shops != null:
		day_night.night_materials.append_array(style_shops.night_mats)
	if gym != null:
		day_night.night_materials.append_array(gym.night_mats)
	if more_schools != null:
		day_night.night_materials.append_array(more_schools.night_mats)
	if khe_sau != null:
		day_night.night_materials.append_array(khe_sau.night_mats)
	if amatina != null:
		day_night.night_materials.append_array(amatina.night_mats)
	day_night.street_lights = lights
	var center: PackedFloat64Array = Geo.utm_to_lonlat(PackedFloat64Array([713258.78, 2292826.83]))
	day_night.lon = center[0]
	day_night.lat = center[1]
	if _args.has("time"):
		var hm: PackedStringArray = str(_args.time).split(":")
		day_night.override_hours = float(hm[0]) + (float(hm[1]) / 60.0 if hm.size() > 1 else 0.0)
	day_night.keep = not _args.has("time")
	add_child(day_night)
	day_night.apply()

	if staged:
		await _breath(0.96)
	camera = FlyCamera.new()
	camera.name = "Camera"
	camera.terrain = terrain
	camera.near = 0.25
	camera.far = 30000.0
	camera.fov = 65.0
	add_child(camera)
	player = Player.new()
	player.name = "Player"
	player.sea_level = SEA_LEVEL
	player.terrain = terrain
	vitals = Vitals.new()
	vitals.name = "Vitals"
	add_child(vitals)
	player.vitals = vitals
	add_child(player)

	if not _args.has("no-traffic") and not _args.has("no-bus"):
		BusStops.people() # khách đợi xe buýt
	crowd = Crowd.new() # sau mọi phần đã gọi Crowd.add()
	crowd.name = "Crowd"
	crowd.player = player
	add_child(crowd)
	crowd.build()
	crowd.prepare()
	var fight := Fight.new(player) # đánh nhau: người đi đường lấy từ crowd
	fight.crowd = crowd
	add_child(fight)
	if park != null:
		park.light_people([crowd, player])
	print("Đám đông (trang trí): %d người" % crowd.count())
	var bathers := Bathers.new() # người tắm ở các bãi biển, bãi nào gọi Bathers.fill() thì có
	bathers.name = "Bathers"
	bathers.player = player
	add_child(bathers)
	if not _args.has("no-bathers"): # để so độ nặng
		bathers.build()
	print("Người tắm biển (trang trí): %d người %s" % [bathers.count(), Bathers.beach_count])
	animals = Animals.new()
	animals.name = "Animals"
	animals.player = player
	animals.terrain = terrain
	animals.road_dist = _road_dist
	add_child(animals)
	if not _args.has("no-animals"): # để so độ nặng
		AnimalHomes.fill(layers.buildings, terrain, _road_dist)
	animals.build()
	print("Động vật (trang trí): %d con, trong đó %d khỉ" % [animals.count(), animals.count("khi")])
	_place_camera()
	set_walking(_args.has("walk") or not _args.has("at"))

	_make_hud(layers)
	var smash := Smash.new(self) # đồ ngoài phố đổ được, tia lửa, vệt lốp, vụ nổ (scripts/smash.gd)
	smash.name = "Smash"
	add_child(smash)
	fleet = Fleet.new() # xe lái được (scripts/fleet.gd)
	fleet.name = "Fleet"
	add_child(fleet)
	fleet.build(self, Fleet.read())
	crowd.fleet = fleet # xe tông được người đi đường
	hud.fuel.ride = fleet.riding
	hud.speed.ride = fleet.riding
	hud.safety.ride = fleet.riding
	for loc: Dictionary in locations:
		if str(loc.get("id", "")).begins_with("cay-xang"):
			fleet.garages.append(Geo.game_to_godot(Vector2(loc.game[0], loc.game[1])))
	if not _args.has("no-traffic"):
		traffic = Traffic.new()
		traffic.name = "Traffic"
		add_child(traffic)
		traffic.build(self, crowd)
		if not _args.has("no-bus"):
			buses = BusLines.new() # xe buýt ba tuyến (scripts/bus_lines.gd)
			buses.name = "BusLines"
			add_child(buses)
			buses.build(self, traffic)
			hud.bus.lines = buses
			hud.map.stops = buses.dots()
			hud.big.stops = hud.map.stops
	wallet = Wallet.new() # tiền mặt, tài khoản ngân hàng (scripts/wallet.gd)
	wallet.name = "Wallet"
	add_child(wallet)
	wallet.start(not _args.has("new-bag"))
	wallet.refused.connect(func(text: String) -> void: hud.say(text, 3.5))
	bag_world = BagWorld.new() # balo, đồ dưới đất, quầy phát đồ (scripts/bag_world.gd)
	bag_world.name = "BagWorld"
	add_child(bag_world)
	bag_world.setup(player, vitals, terrain, hud)
	if school_cafes != null:
		bag_world.counters.append_array(school_cafes.counters)
	bag_world.start(not _args.has("new-bag")) # --new-bag: balo mới, không đọc và không ghi tệp lưu
	if style_shops != null:
		style_visit = StyleVisit.new() # đổi quần áo, tóc tại cửa hàng (scripts/style_visit.gd)
		style_visit.name = "StyleVisit"
		add_child(style_visit)
		style_visit.setup(self, style_shops.desks)
	if gym != null:
		gym_visit = GymVisit.new() # tập gym (scripts/gym_visit.gd)
		gym_visit.name = "GymVisit"
		add_child(gym_visit)
		gym_visit.setup(self, gym, not _args.has("new-bag"))
	phone = Phone.new() # điện thoại (scripts/phone.gd)
	phone.name = "Phone"
	phone.setup(self, not _args.has("new-bag"))
	hud.phone = phone
	atm = Atm.new() # cây ATM rút, nộp tiền (scripts/atm.gd)
	atm.name = "Atm"
	add_child(atm)
	atm.setup(self)
	jobs = Jobs.new() # nghề nghiệp, xe riêng, xe thuê (scripts/jobs.gd)
	jobs.name = "Jobs"
	add_child(jobs)
	jobs.setup(self, not _args.has("new-bag"))
	hud.map.atms = atm.dots()
	hud.big.atms = hud.map.atms
	hud.money.setup(wallet)
	var gift := wallet.daily()
	if gift > 0:
		hud.say("Hôm nay bạn nhận %s tiền sinh hoạt vào tài khoản" % Wallet.vnd(gift), 10.0)
	if petrol != null:
		refuel = Refuel.new() # tự tay đổ xăng, sạc pin (scripts/refuel.gd)
		refuel.name = "Refuel"
		add_child(refuel)
		refuel.setup(self, petrol.holsters, petrol)
		hud.pump.refuel = refuel
	quality_level = Quality.load_level()
	if _args.has("quality"):
		quality_level = clampi(int(_args.quality), 0, 2)
	moon_light = moon
	_apply_quality()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	add_child(Meter.new(self))
	if not OS.get_cmdline_user_args() or _args.has("perf-log"): # chạy thử, chụp hình thì không ghi
		perf = PerfLog.new(self)
		add_child(perf)
	print("Bản đồ: %d nhà hiển thị, %d đường, %d cột đèn (lit=yes), %d cây rừng thêm, %d cây dừa trang trí" % [layers.buildings.size(), layers.roads.size(), lights.count, veg.dense_count, palms.count])
	if _args.has("check-objects"):
		_check_objects()
	print("Trang trí phố: %d ô tô, %d xe máy, %d biển quảng cáo" % [street.car_count, street.bike_count, street.board_count])
	if (get_node("/root/Net") as NetNode).online(): # chơi mạng (scripts/net/), có địa chỉ trong may_chu.cfg
		var link := NetClient.new()
		link.name = "NetClient"
		add_child(link)
		link.start(self)
	built = true
	finished.emit()


## Báo tiến độ rồi nhường một khung hình để intro còn vẽ và cửa sổ không bị treo. `from`, `to`: chỉ dùng khi một phần tự chia nhỏ.
func _breath(part: float, from := 0.0, to := 1.0) -> void:
	progress.emit(lerpf(from, to, part))
	await get_tree().process_frame


## Nước hồ, kênh: cùng shader nước biển, xanh lục đục, không sóng dài.
func _lake_material(sea_mat: ShaderMaterial) -> ShaderMaterial:
	var lake_mat: ShaderMaterial = sea_mat.duplicate()
	lake_mat.set_shader_parameter("shallow_color", Color(0.12, 0.32, 0.27)) # nước kênh sẫm như video thực tế
	lake_mat.set_shader_parameter("deep_color", Color(0.03, 0.13, 0.12))
	lake_mat.set_shader_parameter("clarity", 2.2)
	lake_mat.set_shader_parameter("swell", 0.0)
	lake_mat.set_shader_parameter("foam_depth", 0.35)
	lake_mat.set_shader_parameter("wave_scale", 0.03)
	lake_mat.set_shader_parameter("foam_color", Color(0.62, 0.80, 0.74))
	return lake_mat


func _make_environment() -> Environment:
	var sky_mat := ShaderMaterial.new() # màu trời do DayNight cập nhật theo giờ
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("cloud_noise", _noise_tex(0.004, false, 512))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.35 # bớt ám xanh trời lên tường/bóng đổ
	env.ambient_light_color = Color(0.78, 0.76, 0.70)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX # giữ chi tiết vùng sáng (tường trắng, sân đá) không cháy
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00014
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.15
	env.fog_sun_scatter = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18 # màu tự nhiên (người dùng 2026-12-24: chất lượng như ảnh tham khảo, bớt rực)
	env.adjustment_contrast = 1.16

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	return env


func _noise_tex(frequency: float, normal_map: bool, size: int = 1024) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.as_normal_map = normal_map
	tex.bump_strength = 6.0
	tex.generate_mipmaps = true
	tex.noise = noise
	return tex


func _make_terrain_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	var lc: Dictionary = manifest.landcover
	mat.set_shader_parameter("landcover_a", load("res://data/landcover_a.png"))
	mat.set_shader_parameter("landcover_b", load("res://data/landcover_b.png"))
	mat.set_shader_parameter("lc_rect", Vector4(lc.west, lc.north, float(lc.width) * lc.resolution, float(lc.height) * lc.resolution))
	mat.set_shader_parameter("noise_tex", _noise_tex(0.01, false, 512))
	mat.set_shader_parameter("detail_normal", _noise_tex(0.02, true, 512))
	Roads.apply(mat)
	XanhAxis.apply(mat)
	return mat


## Vịnh Lan Hạ (tools/lan_ha/build.py): mặt đất, vách, rừng nạp dần quanh người chơi.
func _make_bay(noise: Texture2D, leaves: Material, trunk: Material, car_mat: Material) -> void:
	if terrain.bay == null:
		return
	var karst := ShaderMaterial.new()
	karst.shader = Pbr.shader("karst")
	karst.set_shader_parameter("noise_tex", noise)
	var scrub: ShaderMaterial = leaves.duplicate()
	scrub.set_shader_parameter("tint", Color(0.66, 0.74, 0.66)) # cây bụi núi đá sẫm hơn cây trong phố (ảnh thật)
	var meshes := []
	for lod in 4:
		meshes.append(Vegetation._tree_mesh(maxi(lod, 3) if lod == 2 else lod, trunk, scrub)) # từ bản vừa trở đi bỏ thân: rừng núi đá khép tán, không thấy gốc
	lan_ha = LanHa.new()
	lan_ha.name = "LanHa"
	lan_ha.terrain = terrain
	lan_ha.karst = karst
	if palms != null:
		lan_ha.palm = palm_meshes
	for t: Dictionary in LanHa.load_bay().get("tunnels", []):
		terrain.bay.tunnels.append({"a": Vector2(t.a[0], -float(t.a[1])), "b": Vector2(t.b[0], -float(t.b[1])), "half": float(t.w) * 0.5, "top": float(t.h)})
	lan_ha.raise_bay(leaves, noise, car_mat)
	add_child(lan_ha)
	terrain.bay.name = "LanHaGround"
	terrain.bay.tree_scale = BAY_TREES[clampi(int(_args.get("quality", Quality.load_level())), 0, 2)]
	terrain.bay.build(karst, meshes)
	add_child(terrain.bay)


func _make_water() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Sea"
	mi.mesh = _sea_mesh()
	mi.extra_cull_margin = 100.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("wave_a", _noise_tex(0.008, true))
	mat.set_shader_parameter("wave_b", _noise_tex(0.015, true))
	mat.set_shader_parameter("foam_noise", _noise_tex(0.03, false, 512))
	mat.set_shader_parameter("swell", 0.16)
	mi.material_override = mat
	# Đặt tâm tấm nước ở giữa lưới DEM.
	var lc: Dictionary = manifest.terrain
	mi.position = Vector3(float(lc.origin[0]) + lc.width * lc.resolution * 0.5, SEA_LEVEL, -(float(lc.origin[1]) - lc.height * lc.resolution * 0.5))
	if terrain != null and terrain.bay != null:
		mat.set_shader_parameter("jade_box", Vector4(900.0, -9900.0, 13500.0, 5200.0))
	return mi


## Mặt biển dạng nan quạt đồng tâm: dày quanh camera (đủ đỉnh cho sóng dài), thưa dần tới 45 km.
func _sea_mesh() -> ArrayMesh:
	const SEG := 96
	var radii: Array[float] = [0.0]
	var r := 2.0
	while r < 45000.0:
		radii.append(r)
		r += 2.0 if r < 60.0 else (4.0 if r < 200.0 else r * 0.12)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in radii:
		for j in SEG:
			var a := TAU * j / SEG
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(cos(a) * q, 0.0, sin(a) * q))
	for i in radii.size() - 1:
		for j in SEG:
			var a := i * SEG + j
			var b := i * SEG + (j + 1) % SEG
			for v in [a, a + SEG, b + SEG, a, b + SEG, b]:
				st.add_index(v)
	return st.commit()


func _utm_arg(text: String) -> Vector3:
	var p := text.split(",")
	var game: PackedFloat64Array = Geo.utm_to_game(PackedFloat64Array([float(p[0]), float(p[1])]))
	var pos := Geo.game_to_godot(Vector2(game[0], game[1]))
	pos.y = float(p[2]) if p.size() > 2 else terrain.height_at(pos.x, pos.z) + 1.7
	return pos


func _place_camera() -> void:
	if _args.has("at"):
		camera.global_position = _utm_arg(_args.at)
		if _args.has("look"):
			camera.look_toward(_utm_arg(_args.look))
		return
	teleport(str(_args.get("loc", "xanh-square")))


## Bay tới địa danh: đứng cách 260 m về phía nam, cao 90 m, nhìn về địa danh.
## Đổi giữa đi bộ (nhân vật) và bay tự do (phím F2). Nhân vật xuất hiện trên mặt đất dưới camera.
func set_walking(on: bool) -> void:
	if player.riding != null: # đang lái thuyền, lái xe: thả tay lái trước khi bay hoặc nhảy tới nơi khác
		player.riding.release()
	player.stand_now()
	walking = on
	if on:
		var p := camera.global_position
		var spawned := _spawn != Vector3.INF
		if spawned:
			p = _spawn
			_spawn = Vector3.INF
		elif _args.has("at") and _frames == 0:
			p = _utm_arg(_args.at)
		player.global_position = Vector3(p.x, maxf(maxf(terrain.height_at(p.x, p.z), SEA_LEVEL), p.y if spawned else -INF) + 1.0, p.z)
		player.yaw = camera.yaw
		player.snap_camera()
		player.velocity = Vector3.ZERO
		vitals.placed()
	else:
		camera.global_position = player.camera.global_position if player.camera.current else camera.global_position
	player.set_active(on)
	player.visible = on
	camera.current = not on
	camera.set_process(not on)
	camera.set_process_unhandled_input(not on)


func view_camera() -> Camera3D:
	return player.camera if walking else camera


func teleport(id: String) -> void:
	for loc in locations:
		if loc.get("id", "") == id:
			_go(loc)
			return


func _go(loc: Dictionary) -> void:
	var target := Geo.game_to_godot(Vector2(loc.game[0], loc.game[1]))
	target.y = float(loc.get("y", maxf(terrain.height_at(target.x, target.z), 0.0)))
	camera.global_position = target + Vector3(0, 90, 260)
	if loc.has("look"): # chợ, trường: hạ thấp trước cổng, nhìn vào trong
		var into := Geo.game_to_godot(Vector2(loc.look[0], loc.look[1])) - target
		into.y = 0.0
		camera.global_position = target - into.normalized() * 26.0 + Vector3.UP * 14.0
	camera.look_toward(target)
	_spawn = target
	if terrain.bay != null and terrain.bay.material != null:
		terrain.bay.follow(target, 0.0) # nạp đất trước khi thả nhân vật
	if walking:
		set_walking(true)


func _make_hud(layers: Dictionary) -> void:
	hud = GameHud.new(vitals)
	hud.name = "Hud"
	add_child(hud)
	hud.map.gather(layers, self)
	locations.append_array(JobSites.places()) # chỗ câu cá, ruộng lúa
	hud.map.set_places(locations)
	_make_guide()
	hud.visible = not _args.has("no-hud")
	hud.help.visible = _args.has("help-text")
	vitals.fainted.connect(_faint)
	settings_panel = SettingsPanel.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.places = locations
	hud.add_panel(settings_panel)
	hud.gear.pressed.connect(open_settings)
	chat = ChatBox.new(hud, player) # chat và voice chat (scripts/chat_box.gd); nối máy chủ: chat.use(lớp con của ChatLink)
	chat.name = "Chat"
	hud.add_panel(chat)
	settings_panel.voice = chat.voice
	settings_panel.changed.connect(_setting_changed)
	settings_panel.quality_picked.connect(set_quality)
	settings_panel.quit_asked.connect(func() -> void: get_tree().quit())
	settings_panel.leave_asked.connect(_log_out)
	settings_panel.person_asked.connect(func() -> void:
		hud.close_modal()
		edit_person())
	sounds = Sounds.new(self)
	sounds.name = "Sounds"
	add_child(sounds)
	for key in ["goc_nhin", "do_sang", "co_giao_dien"]:
		_setting_changed(key)
	Settings.apply_window()


var settings_panel: SettingsPanel
var chat: ChatBox
var refuel: Refuel
var buses: BusLines # null khi chạy với --no-bus, --no-traffic
var sounds: Sounds


## Mở bảng Cài đặt (Esc hoặc nút bánh răng). Thế giới vẫn chạy như lúc mở balo, bản đồ (v99); player.busy khóa phím đi, lái, đánh.
func open_settings() -> void:
	settings_panel.quality = quality_level
	hud.open_modal(settings_panel)


## Đăng xuất giữa lúc chơi: lưu hết, gỡ map rồi về màn hình đăng nhập.
func _log_out() -> void:
	propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST) # ai đang giữ dữ liệu dở thì ghi, như lúc đóng cửa sổ
	await get_tree().process_frame
	await Account.logout()
	Account.back = true
	get_tree().change_scene_to_file("res://scenes/intro.tscn")


## Mở màn hình tạo nhân vật (scripts/character_creator). `first`: chưa có nhân vật nào, phải tạo rồi mới vào game.
## `mode`: xem CharCreator; ở cửa hàng là "quan_ao", "toc" hoặc "xam" (scripts/style_visit.gd).
func edit_person(first := false, mode := "nguoi") -> CharCreator:
	if player == null or get_node_or_null("TaoNhanVat"):
		return null
	var c := CharCreator.open(self, player.look, not first, "" if first else mode)
	c.name = "TaoNhanVat"
	c.done.connect(func(look: Dictionary) -> void:
		if look.is_empty():
			return
		look["gym"] = player.look.get("gym", {}) # sửa người, đổi giới tính không mất cơ đã tập
		CharStore.save_look(look)
		player.wear(look)
		bag_world._dress())
	return c


func set_quality(level: int) -> void:
	quality_level = level
	Quality.save_level(level)
	_apply_quality()


## Áp dụng một mục cài đặt vừa đổi. Âm thanh, cửa sổ, độ nhạy chuột: scripts/settings.gd tự lo.
func _setting_changed(key: String) -> void:
	match key:
		"goc_nhin":
			player.camera.fov = Settings.number(key)
		"do_sang":
			environment.adjustment_brightness = Settings.number(key) / 100.0
		"co_giao_dien", "hien_minimap", "hien_thanh":
			hud.refresh()
		"micro":
			chat.voice.change_mic()
	_update_hud()


## Bản đồ lớn, đánh dấu điểm đến, chỉ đường (scripts/big_map.gd, guide.gd, navigator.gd).
func _make_guide() -> void:
	guide = Guide.new(terrain, hud.map)
	guide.name = "Guide"
	add_child(guide)
	if lan_ha != null:
		for l: Dictionary in lan_ha.bay.landings: # [chỗ thuyền ghé, chỗ đặt chân lên bờ]
			var foot: Array = l.get("shore", l.game)
			guide.nav.landings.append([_flat(l.game), _flat(foot)])
	if ben_beo != null and not ben_beo.boats.is_empty():
		var b: Vector3 = ben_beo.boats[0].global_position
		guide.nav.landings.append([Vector2(b.x, b.z), _flat(terrain.beo.place.game)])
	if gia_luan != null:
		guide.nav.landings.append([Vector2(-6895.0, -14450.0), Vector2(-6908.6, -14436.0)])
	if cai_vieng != null:
		guide.nav.landings.append([Vector2(-14118.0, -9884.0), Vector2(-14060.0, -9856.0)])
	var spots := []
	for loc: Dictionary in locations: # tâm bãi tắm OSM có khi nằm ngoài mép nước: dẫn tới chỗ khô gần đường nhất
		var spot: Vector2 = guide.nav.foot(_flat(loc.game))
		spots.append({"name": loc.name, "game": [spot.x, -spot.y]})
	hud.big.set_places(spots)
	hud.on_big_map = toggle_map
	hud.big.marked.connect(func(at: Vector2, title: String) -> void: guide.set_goal(at, title, _stand_point(), _on_boat(), _free_boats()))
	hud.big.cleared.connect(guide.clear)
	guide.changed.connect(_tell_way)
	guide.arrived.connect(func(title: String) -> void: hud.say("Đã tới %s" % title, 5.0))
	hud._layout()
	_tell_way()


static func _flat(game: Array) -> Vector2:
	return Vector2(game[0], -float(game[1]))


func _stand_point() -> Vector2:
	var p := player.global_position if walking else camera.global_position
	return Vector2(p.x, p.z)


func _on_boat() -> bool:
	return walking and player.riding is Boat


func _free_boats() -> Array:
	var out := []
	if ben_beo != null:
		for b: Boat in ben_beo.boats:
			if b != player.riding:
				out.append(Vector2(b.global_position.x, b.global_position.z).snappedf(0.5))
	return out


func _tell_way() -> void:
	if guide.goal == Vector2.INF:
		hud.nav.tell("", "", "")
		hud.big.set_route_text("", "")
	else:
		hud.nav.tell(guide.icon, guide.tip, "%s, còn %s" % [guide.title, Guide.metres(guide.left)])
		hud.big.set_route_text(guide.title, guide.summary())


func toggle_map() -> void:
	if hud.modal == hud.big:
		hud.close_modal()
		return
	hud.open_modal(hud.big)
	hud.big.set_hint(Keys.text("ban_do"))
	hud.big.cars = fleet.spots()
	hud.big.buses = buses.moving() if buses != null else []
	hud.big.open(_stand_point(), player._smooth_yaw if walking else camera.yaw, _free_boats())


## Hết máu: tối màn hình rồi tỉnh lại ở Bệnh viện Đa khoa Cát Bà.
func _faint() -> void:
	bag_world.look(false)
	hud.close_modal()
	if walking and player.riding == null and not player.fallen(): # kiệt sức: gục xuống tại chỗ
		player.fall_down(player.velocity, null)
	hud.black_out(func() -> void:
		vitals.revive()
		if walking:
			teleport("benh-vien-cat-ba")
	)


## Minimap bám theo người chơi (hoặc camera khi bay); đi càng nhanh, bay càng cao thì thấy càng rộng.
func _follow_map(delta: float) -> void:
	if not hud.visible:
		return
	if hud.modal == hud.big: # hai khung dùng chung nền, nét: chỉ một khung vẽ
		return
	var boats := _free_boats()
	hud.map.cars = fleet.spots() if fleet != null else []
	hud.map.buses = buses.moving() if buses != null else []
	if walking:
		var p := player.global_position
		if player.riding != null:
			var d: Vector3 = player.riding.call("forward")
			var wide := 620.0 if player.riding is Boat else 260.0 + 9.0 * absf(float(player.riding.get("speed")))
			hud.map.follow(Vector2(p.x, p.z), player._smooth_yaw, atan2(-d.x, -d.z), wide, delta, boats)
		else:
			var flat := Vector2(player.velocity.x, player.velocity.z).length()
			hud.map.follow(Vector2(p.x, p.z), player._smooth_yaw, player._body.rotation.y, 260.0 if flat > 6.0 else 200.0, delta, boats)
	else:
		var p := camera.global_position
		var high := maxf(p.y - terrain.height_at(p.x, p.z), 0.0)
		hud.map.follow(Vector2(p.x, p.z), camera.yaw, camera.yaw, clampf(240.0 + high * 4.0, 240.0, 2600.0), delta, boats)


## Bấm nhiều lần một phím: lần lượt sang từng địa danh trong danh sách.
func _next_stop(ids: Array) -> void:
	_north_stop = (_north_stop + 1) % ids.size()
	teleport(ids[_north_stop])


const PLACE_KEYS := {"den_truong_th": "th-nguyen-van-troi", "den_truong_thcs": "thcs-cat-ba", "den_truong_thpt": "thpt-cat-ba",
	"den_san": "san-van-dong", "den_phao_dai": "phao-dai-than-cong", "den_ven_bien": "duong-ven-bien", "den_ben_beo": "cai-beo"}

## Bấm lại phím trường thì sang quán nước gần trường đó.
const CAFE_KEYS := {"den_truong_th": ["quan-nuoc-mia"], "den_truong_thcs": ["quan-tra-da", "quan-long"], "den_truong_thpt": ["quan-mixue", "quan-kati", "quan-anvat"]}
## Bấm tiếp nữa: các trường khác trên đảo. V: tiểu học và mầm non; B: các trường liên cấp TH và THCS.
const SCHOOL_KEYS := {"den_truong_th": ["truong-th-chu-van-an", "truong-th-viet-hai", "truong-mn-son-ca-2", "truong-mn-son-ca-1", "truong-mn-sao-bien", "truong-mn-hien-hao", "truong-mn-phu-long"],
	"den_truong_thcs": ["truong-th-thcs-ha-sen", "truong-ha-sen-khu-2", "truong-khe-sau", "truong-th-thcs-hoang-thanh-loan", "truong-hien-hao", "truong-phu-long", "truong-gia-luan"]}


## Phím nào làm gì nằm ở scripts/keys.gd (người chơi đổi được); ở đây chỉ so tên hành động.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		if hud.modal != null:
			hud.close_modal()
		elif hud.visible:
			open_settings()
		return
	if bag_world.looking and event.is_action_pressed("ban_do"): # đang nhìn ống nhòm: cất ống nhòm đã
		bag_world.look(false)
		return
	if hud.modal == null or hud.modal == hud.big: # bấm lại phím bản đồ thì đóng
		if event.is_action_pressed("ban_do") and not event.is_echo():
			toggle_map()
			return
		if hud.modal != null and event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_SPACE:
			hud.big.recentre()
			return
	if hud.modal == null and hud.visible and event.is_action_pressed("chat") and not event.is_echo():
		hud.open_modal(chat)
		get_viewport().set_input_as_handled()
		return
	if hud.modal != null or not event.is_pressed() or event.is_echo() or not (event is InputEventKey or event is InputEventMouseButton):
		return
	if bag_world.looking and not event.is_action_pressed("chup_anh"): # đang nhìn ống nhòm: phím nào cũng là cất ống nhòm
		bag_world.look(false)
		return
	if style_visit != null and walking and style_visit.take(event): # đứng ở quầy, gương, ghế cắt tóc
		return
	if gym_visit != null and walking and gym_visit.take(event): # đứng cạnh máy tập, đang tập
		return
	if refuel != null and refuel.take(event): # cầm vòi, cắm vòi, bơm; đang cầm vòi thì chặn điện thoại, lên xe
		return
	if jobs != null and jobs.take(event): # câu cá, làm ruộng, sửa điện, giao đồ ăn, nhận cuốc
		return
	if atm != null and atm.take(event): # đứng trước cây ATM
		return
	if walking and fleet != null and fleet.riding() != null: # phím riêng lúc lái xe, xét trước vì dùng chung nút với việc khác
		if event.is_action_pressed("coi"):
			fleet.honk()
			return
		if event.is_action_pressed("den_xe"):
			fleet.switch_lights()
			return
		if event.is_action_pressed("an_toan"):
			fleet.secure()
			return
	if walking and player.riding is BusRide and (player.riding as BusRide).take(event):
		return
	if event.is_action_pressed("xe") and walking and fleet != null:
		if buses != null and not (player.riding is Boat) and fleet.riding() == null and buses.toggle():
			return
		if not (player.riding is Boat) and not fleet.toggle():
			hud.say("Quanh đây không có xe. Xe đậu có hình ô tô trên bản đồ nhỏ", 2.5)
		return
	for a: String in PLACE_KEYS:
		if event.is_action_pressed(a):
			var stops: Array = [PLACE_KEYS[a]] + (CAFE_KEYS.get(a, []) if school_cafes != null else []) + (SCHOOL_KEYS.get(a, []) if more_schools != null else [])
			_cafe_stops[a] = (int(_cafe_stops.get(a, -1)) + 1) % stops.size()
			teleport(stops[_cafe_stops[a]])
			return
	for i in 10:
		if event.is_action_pressed("den_%d" % (i + 1)) and i < locations.size():
			teleport(locations[i].id)
			return
	if event.is_action_pressed("den_vuon") and park != null: # bấm tiếp để sang trụ sở vườn, Hang Quân Y, đèo Áng Sỏi
		var stops := ["vuon-quoc-gia", "tru-so-vuon-quoc-gia", "hang-quan-y", "deo-ang-soi"].filter(func(id: String) -> bool: return locations.any(func(l: Dictionary) -> bool: return l.get("id", "") == id))
		_park_stop = (_park_stop + 1) % stops.size()
		teleport(stops[_park_stop])
	elif event.is_action_pressed("den_gia_luan") and gia_luan != null: # bấm tiếp: cổng chào ở cầu tàu, đường sát biển, làng Gia Luận
		_next_stop(["ben-gia-luan", "cau-tau-gia-luan", "duong-bien-gia-luan", "lang-gia-luan"])
	elif event.is_action_pressed("den_cong_an") and police != null: # bấm tiếp: bệnh viện
		_civic_stop = (_civic_stop + 1) % 2
		teleport(["cong-an-cat-hai", "benh-vien-cat-ba"][_civic_stop])
	elif event.is_action_pressed("den_cay_xang") and petrol != null: # bấm tiếp: cây xăng Cửa hàng 69 trên đường ven biển
		_petrol_stop = (_petrol_stop + 1) % 2
		teleport(["cay-xang-25", "cay-xang-69"][_petrol_stop])
	elif event.is_action_pressed("den_cho"): # bấm tiếp: Small Man Bar, cửa hàng quần áo, tiệm tóc, tiệm xăm, phòng gym, Trung tâm nghề nghiệp
		_market_stop = (_market_stop + 1) % (7 if small_man_bar != null and style_shops != null and gym != null else 1)
		teleport(["cho-cat-ba", "small-man-bar", "cua-hang-quan-ao", "tiem-toc", "tiem-xam", "quoc-fitness", "trung-tam-nghe"][_market_stop])
	elif event.is_action_pressed("den_tung_thu"): # bấm tiếp: khu đô thị Cái Giá, đảo biệt thự
		_tung_stop = (_tung_stop + 1) % (3 if amatina != null else 1)
		teleport(["tung-thu", "cai-gia", "cai-gia-dao"][_tung_stop])
	elif event.is_action_pressed("den_khe_sau"): # bấm tiếp: tổ dân phố 3
		_hamlet_stop = (_hamlet_stop + 1) % 2
		teleport(["khu-khe-sau", "to-dan-pho-3"][_hamlet_stop])
	elif event.is_action_pressed("thuyen") and walking and ben_beo != null and (player.riding == null or player.riding is Boat):
		Boat.toggle(player, ben_beo.boats, Input.is_action_pressed("chay_nhanh"))
	elif event.is_action_pressed("den_lan_ha") and lan_ha != null: # mỗi lần bấm sang điểm kế tiếp trong vịnh
		_bay_stop = (_bay_stop + 1) % lan_ha.bay.stops.size()
		_go(lan_ha.bay.stops[_bay_stop])
	elif event.is_action_pressed("bang_phim"):
		hud.help.visible = not hud.help.visible
		_update_hud()
	elif event.is_action_pressed("an") and walking:
		bag_world.quick("an")
	elif event.is_action_pressed("uong") and walking:
		bag_world.quick("uong")
	elif event.is_action_pressed("dien_thoai") and walking:
		phone.toggle()
	elif event.is_action_pressed("balo") and walking:
		bag_world.toggle()
	elif event.is_action_pressed("nhat_do") and walking:
		bag_world.pick_up()
	elif event.is_action_pressed("gio_tien"):
		day_night.time_scale = minf(day_night.time_scale + 0.25, 4.0)
	elif event.is_action_pressed("gio_lui"):
		day_night.time_scale = maxf(day_night.time_scale - 0.25, -4.0)
	elif event.is_action_pressed("do_hoa"):
		set_quality((quality_level + 1) % 3)
	elif event.is_action_pressed("bay"):
		set_walking(not walking)
	elif event.is_action_pressed("chup_anh"):
		_screenshot("user://anh-%d.png" % Time.get_unix_time_from_system())


func _apply_quality() -> void:
	Quality.apply(quality_level, get_viewport(), environment, sun_light, moon_light, vegetation)
	if terrain.bay != null:
		terrain.bay.tree_scale = BAY_TREES[quality_level]
	animals.reach = ANIMAL_REACH[quality_level]
	var full := quality_level == 2 and Quality.strong
	day_night.live_sky = full
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_256 if full else Sky.RADIANCE_SIZE_64
	_tune_wait = 1.5
	_tune_run = 0
	_gpu_ms = 0.0


var _bench_t := 0
var moon_light: DirectionalLight3D
var perf: PerfLog # nhật ký tốc độ (scripts/perf_log.gd)
var _gpu_ms := 0.0
var _cpu_ms := 0.0
var _hud_wait := 0.0
var _tune_wait := 3.0
var _tune_run := 0 # số lần đo liền nhau cùng thấy chậm (âm) hoặc dư sức (dương)


## Đồng hồ riêng cho _measure: màn hình tạo nhân vật dừng cả game mà vẫn phải tự chỉnh độ phân giải.
class Meter extends Node:
	var main: Node

	func _init(of: Node) -> void:
		main = of
		name = "Meter"
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(delta: float) -> void:
		main._measure(delta)


## Đo thời gian dựng hình thật trên máy và tự chỉnh độ phân giải 3D (scripts/quality.gd).
func _measure(delta: float) -> void:
	if get_viewport().disable_3d: # màn hình tạo nhân vật che kín map: số đo lúc này không nói gì về map, đừng tăng độ phân giải theo nó
		_gpu_ms = 0.0
		_tune_wait = 1.5
		_tune_run = 0
		return
	var rid := get_viewport().get_viewport_rid()
	var k := 1.0 - exp(-delta * 3.0) if _gpu_ms > 0.0 else 1.0
	_gpu_ms = lerpf(_gpu_ms, RenderingServer.viewport_get_measured_render_time_gpu(rid), k)
	_cpu_ms = lerpf(_cpu_ms, RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu(), k)
	_tune_wait -= delta
	if _tune_wait > 0.0 or _args.has("screenshot") or _args.has("shots") or not Quality.tunes(quality_level):
		return
	_tune_wait = 1.5
	var vp := get_viewport()
	var s := Quality.tune(quality_level, vp.scaling_3d_scale, _gpu_ms)
	var way := signi(roundi((s - vp.scaling_3d_scale) * 100.0))
	# Mỗi lần đổi độ phân giải là cấp lại bộ đệm hình, khựng một nhịp: chậm vừa phải thì chờ thấy hai lần liền, chậm hẳn thì hạ ngay,
	# dư sức thì phải dư bốn lần liền (6 giây) mới tăng.
	_tune_run = _tune_run + way if signi(_tune_run) == way else way
	if way < 0 and (_tune_run <= -2 or _gpu_ms > Quality.TARGET_MS[quality_level] * 1.35) or _tune_run >= 4:
		vp.scaling_3d_scale = s
		_tune_run = 0
	elif way == 0:
		Quality.ease_off(quality_level, _gpu_ms, environment, sun_light, moon_light, vegetation)
	if way >= 0:
		Quality.ease_back(quality_level, vp.scaling_3d_scale, environment, sun_light, moon_light, vegetation)


## Lúc chơi thì ẩn con trỏ, rê chuột là xoay camera. Con trỏ chỉ hiện khi có thứ cần bấm: bảng (cài đặt, balo, bản đồ), điện thoại, hoặc đang ở cửa sổ khác.
func _rule_mouse() -> void:
	var who: Node3D = player if walking else camera
	if hud.modal != null:
		who.dragging = false
		who.free_mouse = false
	var show_pointer: bool = hud.modal != null or phone.up and not phone.shooting or not _focused or who.free_mouse
	var hidden: bool = not show_pointer or who.dragging and _focused
	if who._captured != hidden or Input.mouse_mode != (Input.MOUSE_MODE_CAPTURED if hidden else Input.MOUSE_MODE_VISIBLE):
		who._set_captured(hidden)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _process(delta: float) -> void:
	player.busy = hud.modal != null or bag_world.looking or phone.selfie # đang mở bảng thì nhân vật, thuyền, camera bay không nhận phím
	camera.busy = player.busy
	_rule_mouse()
	_follow_map(delta)
	guide.driving = walking and (player.riding is Vehicle or player.riding is BusRide or player.riding is BackSeat)
	guide.track(_stand_point(), _on_boat(), not walking, _free_boats(), delta)
	_hud_wait -= delta
	if _hud_wait <= 0.0:
		_hud_wait = 0.2
		_update_hud()
	# Lưới biển đi theo camera, nhảy bước 8 m; sóng tính theo tọa độ thế giới nên mặt nước không trôi theo người chơi.
	var eye := get_viewport().get_camera_3d()
	if eye and park != null: # núi che hết, đừng vẽ rừng quốc gia khi đang ở ngoài vịnh hay trong phố xa
		park.visible = Vector2(eye.global_position.x + 6069.0, eye.global_position.z + 7246.0).length() < 6500.0
	animals.night = day_night.night > 0.5
	if eye and terrain.bay != null and terrain.bay.material != null:
		terrain.bay.follow(player.global_position if walking else eye.global_position, delta)
	if eye and sea:
		sea.position = Vector3(snappedf(eye.global_position.x, 8.0), SEA_LEVEL, snappedf(eye.global_position.z, 8.0))
	_frames += 1
	if _args.has("shots") and _frames >= 12 and _frames % 5 == 2:
		_next_shot()
	if _args.has("bench") and _frames == 8:
		_bench_t = Time.get_ticks_usec()
	elif _args.has("bench") and _frames == 14:
		print("BENCH %.0f ms/khung" % ((Time.get_ticks_usec() - _bench_t) / 6000.0))
	if _args.has("screenshot") and _frames == int(_args.get("frames", "15" if _args.has("bench") else "12")):
		_screenshot(str(_args.screenshot))
		get_tree().quit()


func _update_hud() -> void:
	var now := ""
	if walking:
		if player.riding != null:
			now = player.riding.call("status")
		elif buses != null and buses.near_bus() != null:
			now = buses.prompt()
		elif fleet != null and (fleet.nearest() != null or fleet.hitch() != null):
			now = fleet.prompt()
		elif ben_beo != null and Boat.nearest(player, ben_beo.boats) != null:
			now = Keys.text("thuyen") + ": LÊN THUYỀN, tự lái ra vịnh Lan Hạ"
		elif buses != null:
			now = buses.prompt()
	if walking and bag_world != null and (now == "" or bag_world.looking):
		var tip := bag_world.prompt()
		now = tip if tip != "" else now
	if walking and style_visit != null and not bag_world.looking and style_visit.prompt() != "":
		now = style_visit.prompt()
	if walking and gym_visit != null and not bag_world.looking and gym_visit.prompt() != "":
		now = gym_visit.prompt()
	if walking and atm != null and not bag_world.looking:
		var tip := atm.prompt()
		now = tip if tip != "" else now
	if walking and jobs != null and not bag_world.looking:
		var tip := jobs.prompt()
		if tip != "":
			now = tip if player.riding == null or now == "" else tip + "\n" + now
	if walking and refuel != null and not bag_world.looking:
		var tip := refuel.prompt()
		now = tip if tip != "" else now
	if walking and player.fight and player.fight.prompt() != "":
		now = player.fight.prompt()
	if walking and player.prompt() != "":
		now = player.prompt()
	hud.set_prompt(now, walking)
	hud.set_fps(Settings.on("hien_fps") and not hud.help.visible)
	if not hud.help.visible:
		return
	var g := Geo.godot_to_game(player.global_position if walking else camera.global_position)
	var game := PackedFloat64Array([g.x, g.y])
	var utm: PackedFloat64Array = Geo.game_to_utm(game)
	var ll: PackedFloat64Array = Geo.game_to_lonlat(game)
	var ground: Variant = terrain.dem_meters_at_game(g.x, g.y)
	var nearest := ""
	var best := 1e20
	for loc in locations:
		var d := Vector2(loc.game[0], loc.game[1]).distance_to(g)
		if d < best:
			best = d
			nearest = "%s (%.0f m)" % [loc.name, d]
	var lines := PackedStringArray([
		"Gần: " + nearest,
		"UTM 48N  E %.1f  N %.1f   |   %.6f°E  %.6f°N" % [utm[0], utm[1], ll[0], ll[1]],
		"Mặt đất DEM: " + ("biển (không có dữ liệu)" if ground == null else "%.1f m (VERIFIED, Copernicus 30 m)" % ground),
		"Giờ: %s   tốc độ %+.2f h/s   FPS %d   Đồ họa: %s   GPU %.0f ms, CPU %.0f ms, dựng %d%%" % [day_night.local_time_text(), day_night.time_scale, Engine.get_frames_per_second(), Quality.NAMES[quality_level], _gpu_ms, _cpu_ms, roundi(get_viewport().scaling_3d_scale * 100.0)],
	])
	var k := func(a: String) -> String: return Keys.text(a)
	var move: String = "%s %s %s %s" % [k.call("move_forward"), k.call("move_left"), k.call("move_back"), k.call("move_right")]
	if walking:
		lines.append("ĐI BỘ  %s: chạy bước nhỏ  %s: đi bộ  %s: chạy nhanh  %s: nhảy  %s: ngồi  %s: ăn  %s: uống  %s: balo  %s: điện thoại  %s: nhặt đồ  %s: lên/xuống xe  Chuột: xoay  Lăn: gần/xa" % [move, k.call("di_bo"), k.call("chay_nhanh"), k.call("nhay"), k.call("ngoi"), k.call("an"), k.call("uong"), k.call("balo"), k.call("dien_thoai"), k.call("nhat_do"), k.call("xe")])
	else:
		lines.append("BAY  %s: bay  %s / %s: lên, xuống  %s: nhanh  Chuột: xoay  Lăn: tốc độ" % [move, k.call("move_up"), k.call("move_down"), k.call("chay_nhanh")])
	lines.append("Esc: cài đặt, đổi phím, âm thanh  %s: bản đồ, chỉ đường%s  %s: đồ họa  %s: chụp ảnh  %s: ẩn bảng này" % [k.call("ban_do"), "  %s: đổi đi bộ/bay  %s %s: giờ" % [k.call("bay"), k.call("gio_lui"), k.call("gio_tien")] if Account.power() else "", k.call("do_hoa"), k.call("chup_anh"), k.call("bang_phim")])
	if not Account.power():
		hud.help.text = "\n".join(lines)
		return
	var row := PackedStringArray()
	for r: Array in Keys.LIST: # mọi phím đến nhanh, kể cả phím các phần khác thêm sau này
		if r[2] == "Đến nhanh" and not str(r[0]).trim_prefix("den_").is_valid_int():
			row.append("%s: %s" % [Keys.text(r[0]), r[1]])
			if row.size() == 6:
				lines.append(("ĐẾN NHANH  " if lines.size() < 7 else "") + "   ".join(row))
				row.clear()
	if not row.is_empty():
		lines.append("   ".join(row))
	lines.append("%s đến %s: địa danh   (Lan Hạ, vườn quốc gia, Gia Luận, công an, cây xăng, Khe Sâu: bấm tiếp để sang điểm kế)" % [k.call("den_1"), k.call("den_10")])
	hud.help.text = "\n".join(lines)


func _readable(img: Image) -> Image:
	if img.is_compressed():
		img.decompress()
	return img


var _shots := []
var _shot := -1


func _next_shot() -> void:
	if _shot < 0:
		for l in FileAccess.get_file_as_string(str(_args.shots)).split("\n", false):
			_shots.append(l.split(" ", false))
	else:
		_screenshot(_shots[_shot][0])
	_shot += 1
	if _shot >= _shots.size():
		get_tree().quit()
		return
	var s: PackedStringArray = _shots[_shot]
	camera.global_position = Vector3(float(s[1]), float(s[3]), -float(s[2]))
	camera.look_toward(Vector3(float(s[4]), float(s[6]), -float(s[5])))
	camera.fov = float(s[7]) if s.size() > 7 else 65.0


func _screenshot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Đã lưu ảnh: ", ProjectSettings.globalize_path(path))
	print("TẢI: %d tam giác, %d lệnh vẽ, %d MB" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])


# ---- Chỗ vướng (để đồ vật không đặt vào lòng đường hay trong nhà) ----
var _road_img: Image
var _road_meta := {}
var _house_cells := {}
const _CELL := 10.0


func _index_blockers(blds: Array) -> void:
	if FileAccess.file_exists("res://data/roads_tex.json"):
		_road_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/roads_tex.json"))
		var tex: Texture2D = load("res://data/roads.png")
		_road_img = tex.get_image()
		if _road_img.is_compressed():
			_road_img.decompress()
	for b in blds:
		var poly := PackedVector2Array()
		for p in b.polygons[0][0]:
			poly.append(Vector2(p[0], -float(p[1])))
		var lo := poly[0]
		var hi := poly[0]
		for p in poly:
			lo = lo.min(p)
			hi = hi.max(p)
		for cx in range(floori(lo.x / _CELL), floori(hi.x / _CELL) + 1):
			for cz in range(floori(lo.y / _CELL), floori(hi.y / _CELL) + 1):
				var key := Vector2i(cx, cz)
				if not _house_cells.has(key):
					_house_cells[key] = []
				_house_cells[key].append(poly)


## Khoảng cách (m) tới mép lòng đường gần nhất theo data/roads.png (âm = trong lòng đường); INF nếu điểm nằm trong nhà.
func _road_dist(p: Vector2) -> float:
	var key := Vector2i(floori(p.x / _CELL), floori(p.y / _CELL))
	for poly in _house_cells.get(key, []):
		if Geometry2D.is_point_in_polygon(p, poly):
			return INF
	if _road_img == null:
		return 99.0
	var res := float(_road_meta.resolution)
	var col := int((p.x - float(_road_meta.west)) / res)
	var row := int((float(_road_meta.north) - (-p.y)) / res)
	if col < 0 or row < 0 or col >= _road_img.get_width() or row >= _road_img.get_height():
		return 99.0
	return (_road_img.get_pixel(col, row).r - 0.5) * 2.0 * float(_road_meta.range)


## `-- --check-objects`: đếm đồ vật (cột đèn, dừa, xe, xe máy, biển) đứng trong nhà hoặc giữa lòng đường.
func _check_objects() -> void:
	for node in [lights, palms, street]:
		var in_house := 0
		var in_road := 0
		var total := 0
		for mmi in node.find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = mmi.multimesh
			for i in mm.instance_count:
				var o: Vector3 = (mmi.global_transform * mm.get_instance_transform(i)).origin
				var d := _road_dist(Vector2(o.x, o.z))
				total += 1
				if d == INF:
					in_house += 1
				elif d < -0.3:
					in_road += 1
		print("CHECK đồ vật %s: %d, trong nhà %d, giữa lòng đường %d" % [node.name, total, in_house, in_road])
