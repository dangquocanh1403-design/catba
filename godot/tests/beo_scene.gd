extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_beo.gd: địa hình, biển, trời, đường và bến Bèo; `--veg` thêm rừng, `--bare` chỉ mặt đất và đường.


func _ready() -> void:
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://data/manifest.json"))
	Pbr.setup()
	environment = _make_environment()
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 1800.0
	sun_light.directional_shadow_split_1 = 0.03
	sun_light.directional_shadow_split_2 = 0.12
	sun_light.directional_shadow_split_3 = 0.4
	add_child(sun_light)
	moon_light = DirectionalLight3D.new()
	add_child(moon_light)
	terrain = IslandTerrain.new()
	terrain.name = "Terrain"
	terrain.load_dem(manifest)
	terrain.load_focus()
	terrain.build(_make_terrain_material())
	add_child(terrain)
	var noise := _noise_tex(0.01, false, 512)
	for o in terrain.outposts:
		if o.karst:
			o.build(terrain, noise)
	var beo: Dictionary = terrain.beo
	var box := Rect2(560.0, -1400.0, 1300.0, 1800.0)
	var layers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/focus_layers.json"))
	layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return not beo.replaced.has(r.id)) + beo.roads
	layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return box.has_point(Vector2(r.points[0][0], -float(r.points[0][1]))))
	var road_mat := ShaderMaterial.new()
	road_mat.shader = load("res://shaders/road.gdshader")
	road_mat.set_shader_parameter("noise_tex", noise)
	road_mat.set_shader_parameter("road_noise", noise)
	Roads.apply(road_mat)
	var roads := Roads.new()
	roads.terrain = terrain
	roads.build(layers.roads, road_mat)
	add_child(roads)
	var hide := {}
	for id in beo.replaces:
		hide[id] = true
	for id in JSON.parse_string(FileAccess.get_file_as_string("res://data/hidden_buildings.json")).ids:
		hide[id] = true
	layers.buildings = layers.buildings.filter(func(b: Dictionary) -> bool: return not hide.has(b.id) and box.has_point(Vector2(b.polygons[0][0][0][0], -float(b.polygons[0][0][0][1]))))
	buildings = Buildings.new()
	buildings.terrain = terrain
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/building_wall.gdshader")
	wall_mat.set_shader_parameter("noise_tex", noise)
	var roof_mat := ShaderMaterial.new()
	roof_mat.shader = load("res://shaders/building_roof.gdshader")
	roof_mat.set_shader_parameter("noise_tex", noise)
	_index_blockers(layers.buildings)
	buildings.road_dist = _road_dist
	buildings.build(layers.buildings, wall_mat, roof_mat)
	add_child(buildings)
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/leaves.gdshader")
	leaves.set_shader_parameter("noise_tex", noise)
	var car_mat := ShaderMaterial.new()
	car_mat.shader = load("res://shaders/car.gdshader")
	lights = StreetLights.new()
	add_child(lights)
	var nights := [car_mat, wall_mat]
	if not _args.has("bare"):
		var pool := ShaderMaterial.new()
		pool.shader = load("res://shaders/pool.gdshader")
		pool.set_shader_parameter("wave", _noise_tex(0.05, true, 256))
		landmarks = Landmarks.new()
		landmarks.terrain = terrain
		landmarks.build(pool, leaves, noise, car_mat)
		beo_town = Neighbourhood.new()
		beo_town.terrain = terrain
		beo_town.raise_town(landmarks, leaves, car_mat, beo.town)
		add_child(beo_town)
		var palm_trunk := Pbr.bark(true, Color("94836a"))
		var fronds := ShaderMaterial.new()
		fronds.shader = load("res://shaders/fronds.gdshader")
		fronds.set_shader_parameter("noise_tex", noise)
		palms = Palms.new()
		ben_beo = BenBeo.new()
		ben_beo.name = "BenBeo"
		ben_beo.terrain = terrain
		ben_beo.palm = [palms._palm_mesh(palm_trunk, fronds, true), palms._palm_mesh(palm_trunk, fronds, false)]
		ben_beo.raise_harbour(leaves, noise, car_mat)
		add_child(ben_beo)
		lights._lights.append_array(ben_beo.lamps + beo_town.lamps)
		nights.append_array(ben_beo.night_mats + landmarks.night_mats)
	if _args.has("veg"):
		var veg := Vegetation.new()
		veg.terrain = terrain
		veg.landcover_a = _readable((load("res://data/landcover_a.png") as Texture2D).get_image())
		veg.landcover_b = _readable((load("res://data/landcover_b.png") as Texture2D).get_image())
		var lcm: Dictionary = manifest.landcover
		veg.lc_rect = Vector4(lcm.west, lcm.north, float(lcm.width) * lcm.resolution, float(lcm.height) * lcm.resolution)
		if not _args.has("bare"):
			for k in BenBeo.footprints(beo):
				layers.buildings.append({"id": k.id, "polygons": [[k.ring]], "model": true})
		veg.block_layers(layers.buildings, layers.roads)
		veg.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/vegetation.json")), Pbr.bark(false, Color("75604c")), leaves, Geo.game_to_godot(Vector2(200, -600)), PackedFloat32Array())
		add_child(veg)
	sea = _make_water()
	add_child(sea)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = nights
	day_night.street_lights = lights
	day_night.lon = 107.05
	day_night.lat = 20.73
	var hm: PackedStringArray = str(_args.get("time", "9:30")).split(":")
	day_night.override_hours = float(hm[0]) + float(hm[1]) / 60.0
	add_child(day_night)
	var crowd := Crowd.new()
	add_child(crowd)
	crowd.build()
	Quality.apply(int(_args.get("quality", "1")), get_viewport(), environment, sun_light, moon_light, null)
	get_viewport().scaling_3d_scale = 1.0
	if _args.has("clash"):
		var list := (ben_beo.get_node("Bay") as BeoBay).clashes()
		print("CHẠM %d chỗ" % list.size())
		for c: String in list:
			print("CHẠM: ", c)


func _process(_d: float) -> void:
	pass


func _unhandled_input(_e: InputEvent) -> void:
	pass
