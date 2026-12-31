extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd -- --scene=bay_scene: chỉ địa hình đảo, biển, trời và vịnh Lan Hạ.


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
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
	print("Địa hình %d ms" % (Time.get_ticks_msec() - t0))
	t0 = Time.get_ticks_msec()
	var noise := _noise_tex(0.01, false, 512)
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/leaves.gdshader")
	leaves.set_shader_parameter("noise_tex", noise)
	var car_mat := ShaderMaterial.new()
	car_mat.shader = load("res://shaders/car.gdshader")
	var fronds := ShaderMaterial.new()
	fronds.shader = load("res://shaders/fronds.gdshader")
	fronds.set_shader_parameter("noise_tex", noise)
	palms = Palms.new()
	for near: bool in [true, false]:
		palm_meshes.append(palms._palm_mesh(Pbr.bark(true, Color("94836a")), fronds, near))
	_make_bay(noise, leaves, Pbr.bark(false, Color("75604c")), car_mat)
	print("Vịnh Lan Hạ %d ms" % (Time.get_ticks_msec() - t0))
	sea = _make_water()
	add_child(sea)
	lights = StreetLights.new()
	add_child(lights)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = [car_mat]
	day_night.street_lights = lights
	day_night.lon = 107.1
	day_night.lat = 20.75
	var hm: PackedStringArray = str(_args.get("time", "9:30")).split(":")
	day_night.override_hours = float(hm[0]) + float(hm[1]) / 60.0
	add_child(day_night)
	var crowd := Crowd.new()
	add_child(crowd)
	crowd.build()
	var bathers := Bathers.new()
	add_child(bathers)
	bathers.build()
	print(Bathers.beach_count)
	animals = Animals.new()
	animals.terrain = terrain
	add_child(animals)
	AnimalHomes.monkey_island()
	AnimalHomes._shore(terrain)
	AnimalHomes._sky(terrain)
	animals.build()
	Quality.apply(int(_args.get("quality", "1")), get_viewport(), environment, sun_light, moon_light, null)
	get_viewport().scaling_3d_scale = 1.0


func _process(_d: float) -> void:
	pass


func _unhandled_input(_e: InputEvent) -> void:
	pass
