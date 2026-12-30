extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd -- --scene=amatina: địa hình, đường ven biển, khu đô thị Cái Giá ở Tùng Thu, nhà và cây quanh khu (không dựng thị trấn).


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
	sea.material_override.set_shader_parameter("lagoon_box", Amatina.LAGOON)
	add_child(sea)
	lights = StreetLights.new()
	var t0 := Time.get_ticks_msec()
	amatina = Amatina.new()
	amatina.name = "Amatina"
	amatina.terrain = terrain
	amatina.raise_estate(leaves, noise, car_mat)
	add_child(amatina)
	print("Khu Cái Giá dựng trong %d ms, %d đèn" % [Time.get_ticks_msec() - t0, amatina.lamps.size()])
	lights._lights.append_array(amatina.lamps)
	buildings = Buildings.new()
	buildings.terrain = terrain
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/building_wall.gdshader")
	wall_mat.set_shader_parameter("noise_tex", noise)
	var roof_mat := ShaderMaterial.new()
	roof_mat.shader = load("res://shaders/building_roof.gdshader")
	roof_mat.set_shader_parameter("noise_tex", noise)
	var c := Vector2(-1000, 950)
	var gone: Array = terrain.estate.info.replaces
	var layers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/focus_layers.json"))
	var shown: Array = (layers.buildings + CoastRoad.houses()).filter(func(b: Dictionary) -> bool: return not gone.has(b.id) and c.distance_to(Vector2(b.polygons[0][0][0][0], b.polygons[0][0][0][1])) < 900.0)
	_index_blockers(shown)
	buildings.road_dist = _road_dist
	buildings.build(shown, wall_mat, roof_mat)
	add_child(buildings)
	add_child(lights)
	var veg := Vegetation.new()
	veg.terrain = terrain
	veg.build({"trees": []}, Pbr.bark(false, Color("75604c")), leaves, Vector3.INF, CoastRoad.trees())
	add_child(veg)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = [car_mat, wall_mat] + amatina.night_mats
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


func _unhandled_input(_e: InputEvent) -> void:
	pass
