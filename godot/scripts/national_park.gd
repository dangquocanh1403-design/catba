class_name NationalPark
extends Node3D
## Vườn quốc gia Cát Bà, khu Trung Trang (v40): cổng, nhà vườn, bảo tàng, hồ, rừng Kim Giao, đỉnh Ngự Lâm, động Trung Trang và một đoạn đường xuyên đảo.
## Vị trí: OSM và ảnh vệ tinh Esri (tools/national_park.py). Hình dáng công trình: theo ảnh khách chụp trên Google Maps, vinpearl.com, mia.vn (chỉ xem).
## ESTIMATED: chiều cao, số bậc, mặt nhà phía sau, nội thất, lòng hang. TRANG TRÍ: người, xe, quán nước, thú, hàng hóa.

var ground: ParkGround
var parts: Array = []
var lamps: Array[OmniLight3D] = []
var night_mats: Array = []
var walk_paths: Array = []
var palm: Array = [] # [bản gần, bản xa] từ Palms
var car_mat: Material
var water_mat: ShaderMaterial
var environment: Environment # môi trường chung: phần hang làm tối bản sao của nó khi máy quay vào hang


func raise_park(from: ParkGround, leaves: Material, noise: Texture2D, only := "") -> void:
	ground = from
	leaves = leaves.duplicate()
	(leaves as ShaderMaterial).set_shader_parameter("tint", Vector3(0.70, 0.75, 0.74)) # rừng già trên núi đá: sẫm hơn cây phố (ảnh chụp từ đỉnh Ngự Lâm)
	water_mat = water_mat.duplicate()
	for e: Array in [["shallow_color", Color("66803f")], ["deep_color", Color("3a5a30")], ["mirror", 0.22], ["clarity", 0.7], ["foam_depth", 0.12], ["wave_scale", 0.05], ["wave_speed", 0.008]]:
		water_mat.set_shader_parameter(e[0], e[1]) # hồ nước ngọt xanh rêu
	_paving(noise)
	for name_: String in ["forest", "centre", "houses", "office", "trail", "cave"]:
		if (only != "" and not only.contains(name_)) or not ResourceLoader.exists("res://scripts/park_%s.gd" % name_):
			continue
		var t := Time.get_ticks_msec()
		var part: ParkKit = load("res://scripts/park_%s.gd" % name_).new()
		part.name = "Park" + name_.capitalize()
		if name_ == "forest":
			part.plant(ground, leaves, noise)
		else:
			part.raise(self, leaves, noise)
		add_child(part)
		parts.append(part)
		lamps.append_array(part.lamps)
		night_mats.append_array(part.night_mats)
		for w: Array in part.walk_paths:
			walk_paths.append([w[0], PackedVector3Array(w[1])])
		print("Vườn quốc gia, phần %s: %d ms" % [name_, Time.get_ticks_msec() - t])


## Vật liệu mặt lát: kind 0 bê tông tấm, 1 gạch xếp hình quạt.
static func _tiles(noise: Texture2D, kind: float, size: float, alt := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Pbr.shader("park_paving")
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("alt", alt)
	return m


## Gạch vuông 44 cm in hình quạt, khe thẳng theo hướng nhà trụ sở (sân trụ sở, sân hội trường, lối quanh vườn tròn).
static func _squares(noise: Texture2D, alt: Color, turn := -1.0214) -> ShaderMaterial:
	var m := _tiles(noise, 1.0, 0.44, alt)
	m.set_shader_parameter("turn", turn)
	m.set_shader_parameter("grid", 1.0)
	m.set_shader_parameter("rings", 7.0)
	return m


## Mặt đường, sân, lối đất: tam giác cắt sẵn khít mặt đất (data/national_park_paving.f32), chia khối 120 m. Va chạm nằm trong lưới đất.
func _paving(noise: Texture2D) -> void:
	var m := ParkKit.kit_materials(noise)
	var look := {
		"asphalt": [m.asphalt, Color("484a4c"), 0.0], "drain": [_tiles(noise, 0.0, 2.4), Color("8f8c82"), 500.0], "tile": [_tiles(noise, 1.0, 1.15, Color("75706a")), Color("9d958a"), 900.0],
		"court": [_squares(noise, Color("7d5f58"), 0.3187), Color("956c63"), 600.0], "slab": [_tiles(noise, 0.0, 3.6), Color("95918a"), 1500.0], "old": [m.ramp, Color("706e67"), 700.0],
		"fan": [_squares(noise, Color("707173")), Color("858585"), 900.0], "red": [_squares(noise, Color("715a58")), Color("876c69"), 700.0],
		"terrace": [m.stonework, Color("71776f"), 700.0], "paint": [m.paint, Color("c9c8c0"), 420.0], "dirt": [m.soil, Color("7d674e"), 330.0], "island": [_tiles(noise, 0.0, 1.2), Color("8d897f"), 700.0],
	}
	var raw := FileAccess.get_file_as_bytes("res://data/national_park_paving.f32").to_float32_array()
	for k: String in ground.info.paving:
		var at := int(ground.info.paving[k][0])
		var n := int(ground.info.paving[k][1])
		var cells := {}
		for t in range(at, at + n, 3):
			var key := Vector2i(floori(raw[t * 4] / 120.0), floori(raw[t * 4 + 2] / 120.0))
			if not cells.has(key):
				cells[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
			var c: Array = cells[key]
			var p := []
			for q in 3:
				var o := (t + q) * 4
				var packed := raw[o + 3]
				var a := floorf(packed / 4096.0)
				var nx := a / 1000.0 - 1.0
				var nz := (packed - a * 4096.0) / 1000.0 - 1.0
				p.append([Vector3(raw[o], raw[o + 1], raw[o + 2]), Vector3(nx, sqrt(maxf(1.0 - nx * nx - nz * nz, 0.01)), nz)])
			if ((p[1][0] - p[0][0]) as Vector3).cross(p[2][0] - p[0][0]).y > 0.0:
				p.reverse()
			for q: Array in p:
				c[0].append(q[0])
				c[1].append(q[1])
				c[2].append(look[k][1])
		for key: Vector2i in cells:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = cells[key][0]
			arrays[Mesh.ARRAY_NORMAL] = cells[key][1]
			arrays[Mesh.ARRAY_COLOR] = cells[key][2]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var st := SurfaceTool.new()
			st.create_from(mesh, 0)
			st.index()
			mesh = st.commit()
			mesh.surface_set_material(0, look[k][0])
			var mi := MeshInstance3D.new()
			mi.name = "Paving_%s_%d_%d" % [k, key.x, key.y]
			mi.mesh = mesh
			mi.visibility_range_end = look[k][2]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)


## Người và nhân vật nhận thêm ánh đèn trong động Trung Trang. Gọi sau khi đã dựng xong đám đông.
func light_people(nodes: Array) -> void:
	for p in parts:
		if p.has_method("light_people"):
			p.light_people(nodes)
