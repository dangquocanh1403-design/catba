extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd -- --scene=catco: địa hình, đường ven biển, hồ bơi và ba bãi Cát Cò (không dựng phần còn lại).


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
	var near := func(p: Array) -> bool: return float(p[0]) > 150.0 and float(p[0]) < 920.0 and float(p[1]) > -1400.0 and float(p[1]) < -760.0
	var roads := Roads.new()
	roads.terrain = terrain
	var road_mat := ShaderMaterial.new()
	road_mat.shader = load("res://shaders/road.gdshader")
	road_mat.set_shader_parameter("noise_tex", noise)
	road_mat.set_shader_parameter("road_noise", noise)
	Roads.apply(road_mat)
	var all_roads: Array = layers.roads
	layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return r.points.any(near))
	for id in CatCoWalk.load_data().ids:
		roads.own_mesh[id] = true
	roads.build(layers.roads, road_mat)
	add_child(roads)
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/leaves.gdshader")
	leaves.set_shader_parameter("noise_tex", noise)
	var pool := ShaderMaterial.new()
	pool.shader = load("res://shaders/pool.gdshader")
	pool.set_shader_parameter("wave", _noise_tex(0.05, true, 256))
	cat_co_walk = CatCoWalk.new()
	cat_co_walk.terrain = terrain
	cat_co_walk.build(all_roads, pool, leaves)
	add_child(cat_co_walk)
	beaches = Beaches.new()
	beaches.terrain = terrain
	beaches.build(terrain.focus.beaches, layers.catCo.coastline, pool, leaves)
	add_child(beaches)
	lights = StreetLights.new()
	add_child(lights)
	sea = _make_water()
	add_child(sea)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = []
	day_night.street_lights = lights
	day_night.lon = 107.04
	day_night.lat = 20.73
	var hm: PackedStringArray = str(_args.get("time", "9:30")).split(":")
	day_night.override_hours = float(hm[0]) + float(hm[1]) / 60.0
	add_child(day_night)
	Quality.apply(int(_args.get("quality", "1")), get_viewport(), environment, sun_light, moon_light, null)
	get_viewport().scaling_3d_scale = 1.0


func _process(_d: float) -> void:
	pass
