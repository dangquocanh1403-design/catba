extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd: chỉ địa hình đảo, biển, trời và bến Cái Viềng.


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
	for o in terrain.outposts:
		o.build(terrain, noise)
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/leaves.gdshader")
	leaves.set_shader_parameter("noise_tex", noise)
	var car_mat := ShaderMaterial.new()
	car_mat.shader = load("res://shaders/car.gdshader")
	cai_vieng = CaiVieng.new()
	cai_vieng.terrain = terrain
	cai_vieng.raise_port(leaves, noise, car_mat)
	add_child(cai_vieng)
	port_details = PortDetails.new()
	port_details.terrain = terrain
	port_details.raise_details(noise)
	add_child(port_details)
	ferries = Ferry.new()
	ferries.terrain = terrain
	ferries.raise_fleet(noise, car_mat)
	add_child(ferries)
	sea = _make_water()
	sea.material_override.set_shader_parameter("calm_box2", Vector4(-13985.0, -10046.0, -13417.0, -9416.0))
	sea.material_override.set_shader_parameter("murk_box", Vector4(-15400.0, -11200.0, -12700.0, -8700.0))
	terrain.material.set_shader_parameter("wet_rect", Vector4(-15000.0, 8700.0, -12300.0, 11400.0))
	add_child(sea)
	lights = StreetLights.new()
	lights._lights.append_array(cai_vieng.lamps)
	add_child(lights)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = [car_mat] + cai_vieng.night_mats + ferries.night_mats + port_details.night_mats
	day_night.street_lights = lights
	day_night.lon = 106.913
	day_night.lat = 20.818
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
