extends "res://scripts/main.gd"
## Cảnh rút gọn cho tests/view_port.gd -- --scene=park: địa hình đảo, trời và Vườn quốc gia Cát Bà. --only=centre,trail: chỉ dựng vài phần.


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
	var fronds := ShaderMaterial.new()
	fronds.shader = load("res://shaders/fronds.gdshader")
	fronds.set_shader_parameter("noise_tex", noise)
	var p := Palms.new()
	var trunk := Pbr.bark(true, Color("94836a"))
	for o in terrain.outposts:
		if o is ParkGround:
			o.build(terrain, noise)
			park = NationalPark.new()
			park.palm = [p._palm_mesh(trunk, fronds, true), p._palm_mesh(trunk, fronds, false)]
			park.car_mat = car_mat
			park.environment = environment
			park.water_mat = _lake_material(sea.material_override)
			park.raise_park(o, leaves, noise, str(_args.get("only", "")))
			add_child(park)
	lights = StreetLights.new()
	lights._lights.append_array(park.lamps)
	add_child(lights)
	sun_light.light_cull_mask &= ~(1 << 10) # nắng, trăng không chiếu vào lòng hang
	moon_light.light_cull_mask &= ~(1 << 10)
	day_night = DayNight.new()
	day_night.sun = sun_light
	day_night.moon = moon_light
	day_night.environment = environment
	day_night.sky_material = environment.sky.sky_material
	day_night.water_material = sea.material_override
	day_night.night_materials = [car_mat] + park.night_mats
	day_night.street_lights = lights
	day_night.lon = 106.99
	day_night.lat = 20.794
	var hm: PackedStringArray = str(_args.get("time", "9:30")).split(":")
	day_night.override_hours = float(hm[0]) + float(hm[1]) / 60.0
	add_child(day_night)
	var crowd := Crowd.new()
	add_child(crowd)
	crowd.build()
	load("res://scripts/park_cave.gd").light_people([crowd])
	Quality.apply(int(_args.get("quality", "1")), get_viewport(), environment, sun_light, moon_light, null)
	get_viewport().scaling_3d_scale = 1.0


func _process(_d: float) -> void:
	pass


func _unhandled_input(_e: InputEvent) -> void:
	pass
