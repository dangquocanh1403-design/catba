extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd -- --scene=schools [--site=id,id]: địa hình, các trường của tools/more_schools.py, nhà và cây quanh đó (không dựng thị trấn, đường lớn).


func _ready() -> void:
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://data/manifest.json"))
	Pbr.setup()
	environment = _make_environment()
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	add_child(sun_light)
	moon_light = DirectionalLight3D.new()
	add_child(moon_light)
	terrain = IslandTerrain.new()
	terrain.load_dem(manifest)
	terrain.load_focus()
	terrain.build(_make_terrain_material())
	add_child(terrain)
	var noise := _noise_tex(0.01, false, 512)
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/leaves.gdshader")
	leaves.set_shader_parameter("noise_tex", noise)
	var car_mat := ShaderMaterial.new()
	car_mat.shader = load("res://shaders/car.gdshader")
	sea = _make_water()
	add_child(sea)
	lights = StreetLights.new()
	var info := MoreSchools.load_more_schools()
	var only: Array = Array(str(_args.site).split(",")) if _args.has("site") else []
	more_schools = MoreSchools.new()
	more_schools.name = "MoreSchools"
	more_schools.terrain = terrain
	more_schools.raise_schools(info, leaves, noise, car_mat, only)
	add_child(more_schools)
	lights._lights.append_array(more_schools.lamps)
	buildings = Buildings.new()
	buildings.terrain = terrain
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/building_wall.gdshader")
	wall_mat.set_shader_parameter("noise_tex", noise)
	var roof_mat := ShaderMaterial.new()
	roof_mat.shader = load("res://shaders/building_roof.gdshader")
	roof_mat.set_shader_parameter("noise_tex", noise)
	var gates: Array = info.sites.filter(func(s: Dictionary) -> bool: return only.is_empty() or only.has(s.id)).map(func(s: Dictionary) -> Vector2: return Vector2(s.gate.c[0], s.gate.c[1]))
	var near := func(b: Dictionary) -> bool:
		var c := Vector2(b.polygons[0][0][0][0], b.polygons[0][0][0][1])
		return gates.any(func(g: Vector2) -> bool: return g.distance_to(c) < 420.0)
	var focus: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/focus_layers.json"))
	var gone := {}
	for id in JSON.parse_string(FileAccess.get_file_as_string("res://data/hidden_buildings.json")).ids + Landmarks.load_data().replaces + SchoolCafes.load_cafes().replaces:
		gone[id] = true
	var fx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/building_fixes.json"))
	for id in fx.hide:
		gone[id] = true
	var sat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/roof_colors.json")).colors
	var town := []
	for b: Dictionary in focus.buildings:
		if not gone.has(b.id):
			if fx.rings.has(b.id):
				b.polygons = [[fx.rings[b.id]]]
			if sat.has(b.id):
				b.roofSat = sat[b.id]
			town.append(b)
	var roads := Roads.new()
	roads.terrain = terrain
	var road_mat := ShaderMaterial.new()
	road_mat.shader = load("res://shaders/road.gdshader")
	road_mat.set_shader_parameter("noise_tex", noise)
	road_mat.set_shader_parameter("road_noise", noise)
	Roads.apply(road_mat)
	roads.build(focus.roads.filter(func(r: Dictionary) -> bool: return r.points.any(func(p: Array) -> bool: return gates.any(func(g: Vector2) -> bool: return g.distance_to(Vector2(p[0], p[1])) < 300.0))), road_mat)
	add_child(roads)
	var all: Array = town + CoastRoad.houses() + IslandRoad.island_houses() + IslandRoad.island_houses("gia_luan") + info.houses
	var shown: Array = MoreSchools.trim_houses(all, info).filter(near) + MoreSchools.rings(info)
	_index_blockers(shown)
	buildings.road_dist = _road_dist
	buildings.build(shown, wall_mat, roof_mat)
	add_child(buildings)
	add_child(lights)
	if str(_args.get("only", "")) != "road":
		var veg := Vegetation.new()
		veg.terrain = terrain
		veg.build({"trees": []}, Pbr.bark(false, Color("75604c")), leaves, Vector3.INF, IslandRoad.island_trees() if not _args.has("coast") else CoastRoad.trees())
		add_child(veg)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = [car_mat, wall_mat] + more_schools.night_mats
	day_night.street_lights = lights
	day_night.lon = 106.99
	day_night.lat = 20.77
	var hm: PackedStringArray = str(_args.get("time", "9:30")).split(":")
	day_night.override_hours = float(hm[0]) + float(hm[1]) / 60.0
	add_child(day_night)
	var crowd := Crowd.new()
	add_child(crowd)
	crowd.build()
	Quality.apply(int(_args.get("quality", "1")), get_viewport(), environment, sun_light, moon_light, null)
	get_viewport().scaling_3d_scale = 1.0


func _process(_d: float) -> void:
	pass


func _unhandled_input(_e: InputEvent) -> void:
	pass
