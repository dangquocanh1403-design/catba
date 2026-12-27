extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd -- --scene=petrol: địa hình, đường ven biển, đường và nhà quanh hai cây xăng (không dựng phần còn lại của thị trấn).


func _ready() -> void:
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://data/manifest.json"))
	Pbr.setup()
	environment = _make_environment()
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 260.0
	add_child(sun_light)
	moon_light = DirectionalLight3D.new()
	add_child(moon_light)
	terrain = IslandTerrain.new()
	terrain.load_dem(manifest)
	terrain.load_focus()
	terrain.pit = XanhAxis.pit()
	terrain.build(_make_terrain_material())
	add_child(terrain)
	var noise := _noise_tex(0.01, false, 512)
	var layers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/focus_layers.json"))
	var near := func(p: Array) -> bool: return (absf(float(p[0]) + 130.0) < 110.0 and absf(float(p[1]) - 515.0) < 110.0) or (absf(float(p[0]) + 1675.0) < 160.0 and absf(float(p[1]) - 1235.0) < 160.0)
	var roads := Roads.new()
	roads.terrain = terrain
	var road_mat := ShaderMaterial.new()
	road_mat.shader = load("res://shaders/road.gdshader")
	road_mat.set_shader_parameter("noise_tex", noise)
	road_mat.set_shader_parameter("road_noise", noise)
	Roads.apply(road_mat)
	layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return r.points.any(near))
	roads.build(layers.roads, road_mat)
	add_child(roads)
	buildings = Buildings.new()
	buildings.terrain = terrain
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/building_wall.gdshader")
	wall_mat.set_shader_parameter("noise_tex", noise)
	var roof_mat := ShaderMaterial.new()
	roof_mat.shader = load("res://shaders/building_roof.gdshader")
	roof_mat.set_shader_parameter("noise_tex", noise)
	var petrol_data := PetrolStations.load_petrol()
	var gone := {}
	for id in JSON.parse_string(FileAccess.get_file_as_string("res://data/hidden_buildings.json")).ids + petrol_data.replaces + Landmarks.load_data().replaces:
		gone[id] = true
	var fx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/building_fixes.json"))
	for id in fx.hide:
		gone[id] = true
	var sat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/roof_colors.json")).colors
	var shown := []
	for b: Dictionary in layers.buildings:
		if gone.has(b.id) or not near.call(b.polygons[0][0][0]):
			continue
		if fx.rings.has(b.id):
			b.polygons = [[fx.rings[b.id]]]
		if sat.has(b.id):
			b.roofSat = sat[b.id]
		shown.append(b)
	shown.append_array(CoastRoad.houses().filter(func(b: Dictionary) -> bool: return near.call(b.polygons[0][0][0])))
	layers.buildings = shown
	_index_blockers(shown)
	buildings.road_dist = _road_dist
	buildings.build(shown, wall_mat, roof_mat)
	add_child(buildings)
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/leaves.gdshader")
	leaves.set_shader_parameter("noise_tex", noise)
	var car_mat := ShaderMaterial.new()
	car_mat.shader = load("res://shaders/car.gdshader")
	lights = StreetLights.new()
	petrol = PetrolStations.new()
	petrol.name = "PetrolStations"
	petrol.terrain = terrain
	petrol.raise_stations(petrol_data, leaves, noise, car_mat)
	add_child(petrol)
	lights._lights.append_array(petrol.lamps)
	var glow: Array = petrol.night_mats.duplicate()
	var base := Landmarks.new()
	base._mats = petrol._mats.duplicate()
	base._mats.merge({"paver": Pbr.surface(6.0, 2.4, 0.75, 0.9), "thin": base._mats.plain, "net": base._mats.plain})
	coast = CoastRoad.new()
	coast.name = "CoastRoad"
	coast.terrain = terrain
	coast.raise_coast(base, leaves, car_mat, noise, lights.head_material)
	add_child(coast)
	base.free()
	add_child(lights)
	sea = _make_water()
	add_child(sea)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = [car_mat, wall_mat] + glow
	day_night.street_lights = lights
	day_night.lon = 107.04
	day_night.lat = 20.73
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
