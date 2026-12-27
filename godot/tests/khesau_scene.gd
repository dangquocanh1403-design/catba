extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd -- --scene=khesau: địa hình, đường xuyên đảo, khu tập thể Khe Sâu, nhà và cây quanh khu (không dựng thị trấn, vườn).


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
	var base := {"concrete": Pbr.surface(12.0, 2.4, 0.8, 0.85), "trim": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.2, 0.5), "steel": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.4, true), "wall": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.45, 0.85),
		"soil": Pbr.surface(4.0, 2.4, 1.0, 0.95), "grass": Pbr.surface(2.0, 2.2, 1.0, 0.95), "paver": Pbr.surface(6.0, 1.5, 0.9, 0.86)}
	var head := StandardMaterial3D.new()
	var info := IslandRoad.load_island()
	for k in 1:
		var arm := IslandRoad.new()
		arm.name = "IslandRoad" + str(info.arms[k].name)
		arm.terrain = terrain
		arm.raise_arm(base, info, k, leaves, noise, head)
		add_child(arm)
		lights._lights.append_array(arm.lamps)
	var khe_data := KheSau.load_khe_sau()
	khe_sau = KheSau.new()
	khe_sau.name = "KheSau"
	khe_sau.terrain = terrain
	khe_sau.raise_town(khe_data, leaves, noise, car_mat)
	add_child(khe_sau)
	lights._lights.append_array(khe_sau.lamps)
	buildings = Buildings.new()
	buildings.terrain = terrain
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/building_wall.gdshader")
	wall_mat.set_shader_parameter("noise_tex", noise)
	var roof_mat := ShaderMaterial.new()
	roof_mat.shader = load("res://shaders/building_roof.gdshader")
	roof_mat.set_shader_parameter("noise_tex", noise)
	var c := Vector2(-1850, 3745)
	var shown: Array = khe_data.houses + IslandRoad.island_houses().filter(func(b: Dictionary) -> bool: return c.distance_to(Vector2(b.polygons[0][0][0][0], b.polygons[0][0][0][1])) < 420.0)
	_index_blockers(shown)
	buildings.road_dist = _road_dist
	buildings.build(shown, wall_mat, roof_mat)
	add_child(buildings)
	add_child(lights)
	if str(_args.get("only", "")) != "road":
		var veg := Vegetation.new()
		veg.terrain = terrain
		veg.build({"trees": []}, Pbr.bark(false, Color("75604c")), leaves, Vector3.INF, IslandRoad.island_trees())
		add_child(veg)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = [car_mat, wall_mat] + khe_sau.night_mats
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
