extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd -- --scene=style: địa hình, đường và nhà quanh cửa hàng quần áo và tiệm tóc (không dựng phần còn lại của thị trấn).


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
	var near := func(p: Array) -> bool: return absf(float(p[0]) + 20.0) < 150.0 and absf(float(p[1]) + 50.0) < 110.0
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
	var bar_data := StyleShops.load_shops()
	var gone := {}
	for id in JSON.parse_string(FileAccess.get_file_as_string("res://data/hidden_buildings.json")).ids + bar_data.replaces + Landmarks.load_data().replaces:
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
		if bar_data.trims.has(b.id):
			b.polygons = [[bar_data.trims[b.id]]]
		if sat.has(b.id):
			b.roofSat = sat[b.id]
		shown.append(b)
	for k in bar_data.rings:
		shown.append({"id": k.id, "polygons": [[k.ring]], "model": true})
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
	style_shops = StyleShops.new()
	style_shops.name = "StyleShops"
	style_shops.terrain = terrain
	style_shops.raise_shops(bar_data, leaves, noise, car_mat)
	add_child(style_shops)
	lights._lights.append_array(style_shops.lamps)
	var glow: Array = style_shops.night_mats.duplicate()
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
