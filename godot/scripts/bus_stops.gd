class_name BusStops
extends MeshKit
## Trạm xe buýt (scripts/bus_lines.gd): cột biển, nhà chờ có ghế, chữ XE BUÝT vàng trên mặt đường ở trạm trong phố. Vị trí tính sẵn trong data/bus.json.
## Biển và nhà chờ TRANG TRÍ theo kiểu trạm thường thấy ở Hải Phòng; trạm nào ngoài đời có nhà chờ thì chưa rõ.

const BLUE := Color("1f57a6")
const STEEL := Color("8f979c")
const FAR := 320.0
const PEOPLE := ["nu_tre", "nam_tre", "nu_vay", "nam_so_mi"]

var lines: BusLines


## Khách đứng đợi ở nhà chờ. Gọi trước khi dựng đám đông.
static func people() -> void:
	var d := BusLines.read()
	if d.is_empty():
		return
	var raw := FileAccess.get_file_as_bytes("res://data/bus.f32").to_float32_array()
	var seen := {}
	var k := 0
	for r: Dictionary in d.routes:
		for st: Dictionary in r.stops:
			if not st.has("shed"):
				continue
			var at := Vector3(st.shed[0], st.shed[1], st.shed[2])
			var cell := Vector2i(roundi(at.x / 14.0), roundi(at.z / 14.0))
			if seen.has(cell):
				continue
			seen[cell] = true
			var i := (int(r.at) + int(st.i)) * 4
			var road := Vector3(raw[i], at.y, raw[i + 2])
			var out := (road - at)
			out.y = 0.0
			out = out.normalized()
			var along := out.cross(Vector3.UP)
			var yaw := atan2(-out.x, -out.z)
			for n in 1 + k % 3:
				Crowd.add(PEOPLE[(k + n) % 4], PackedVector3Array([at + along * (-1.1 + 0.95 * n) + out * (0.15 + 0.12 * (n % 2))]), yaw + 0.35 * (n - 1), n == 1, Crowd.SHIRTS[(k * 2 + n) % Crowd.SHIRTS.size()])
			k += 1


func build(by: BusLines) -> void:
	lines = by
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.roughness = 0.5
	metal.metallic = 0.25
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.72, 0.78, 0.32)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("d9a514")
	paint.roughness = 0.85
	paint.render_priority = 1
	var post := _mesh(["metal"], _post_shape, metal, glass)
	var shed := _mesh(["metal", "glass"], _shed_shape, metal, glass)
	var words := TextMesh.new()
	words.text = "XE BUÝT"
	words.font_size = 64
	words.pixel_size = 0.0165
	words.depth = 0.0
	words.curve_step = 4.0
	words.material = paint
	var slim := 2.1 / words.get_aabb().size.x # chữ rộng 2,1 m, nằm gọn dưới thân xe
	var marks: Array[Vector3] = []
	var body := StaticBody3D.new()
	body.name = "Va_cham"
	add_child(body)
	for p in lines.places:
		var had_shed := false
		var had_post := false
		for on: Array in p.lines:
			var l := lines.lines[on[0]]
			var st: Dictionary = l.stops[on[1]]
			var fwd := BusLines.heading(l, int(st.i))
			fwd = Vector3(fwd.x, 0, fwd.z).normalized()
			var right := fwd.cross(Vector3.UP)
			# Hệ của trạm: +Z nhìn ra đường, X dọc theo đường.
			var turn := Basis(fwd, Vector3.UP, -right)
			if st.has("pole") and not had_post:
				had_post = true
				var at := Vector3(st.pole[0], st.pole[1], st.pole[2])
				_put(post, Transform3D(turn, at))
				var c := CylinderShape3D.new()
				c.radius = 0.06
				c.height = 2.6
				_hit_shape(body, c, Transform3D(turn, at + Vector3.UP * 1.3))
				for s: float in [1.0, -1.0]:
					var x := turn.x * s # biển vuông góc với đường, hai mặt
					_label("XE BUÝT", at + Vector3.UP * 2.66 + x * 0.031 + turn.z * 0.30, x, 0.085, 0.5, Color.WHITE)
					_label(p.name, at + Vector3.UP * 2.44 + x * 0.031 + turn.z * 0.30, x, 0.06, 0.5, Color.WHITE)
					var y := 2.15
					for q: Array in p.lines:
						var o := lines.lines[q[0]]
						_label("%s  %s" % [{"14": "14", "VQG": "VQG", "BIEN": "BIỂN"}[o.id], lines.bound(o, q[1])], at + Vector3.UP * y + x * 0.031 + turn.z * 0.30, x, 0.05, 0.5, BusLines.HUE[o.id].darkened(0.15))
						y -= 0.13
			if st.has("shed") and not had_shed:
				had_shed = true
				var at := Vector3(st.shed[0], st.shed[1], st.shed[2])
				_put(shed, Transform3D(turn, at))
				_label(p.name, at + Vector3.UP * 2.42 + turn.z * 0.905, turn.z, 0.13, 3.1, Color.WHITE)
				var wall := BoxShape3D.new()
				wall.size = Vector3(3.3, 2.2, 0.08)
				_hit_shape(body, wall, Transform3D(turn, at + Vector3.UP * 1.1 - turn.z * 0.62))
				var bench := BoxShape3D.new()
				bench.size = Vector3(2.4, 0.46, 0.36)
				_hit_shape(body, bench, Transform3D(turn, at + Vector3.UP * 0.23 - turn.z * 0.36))
			# Chữ vàng trên mặt đường: chỉ trong phố, đường gần phẳng.
			var k := int(st.i)
			var mid: Vector3 = l.pts[k]
			if mid.x > -1000.0 and mid.z > -1100.0 and not marks.any(func(m: Vector3) -> bool: return m.distance_to(mid) < 12.0):
				marks.append(mid)
				var flat := BusLines.heading(l, k)
				var side := flat.cross(Vector3.UP).normalized()
				var up := side.cross(flat).normalized()
				var mi := MeshInstance3D.new()
				mi.mesh = words
				mi.transform = Transform3D(Basis(side, flat, up).scaled_local(Vector3(slim, 1.25, 1.0)), mid + up * 0.045)
				mi.visibility_range_end = 90.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)


func _put(mesh: Mesh, at: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = at
	mi.visibility_range_end = FAR
	add_child(mi)


func _hit_shape(body: StaticBody3D, shape: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = at
	body.add_child(c)


func _mesh(parts: Array, make: Callable, metal: Material, glass: Material) -> ArrayMesh:
	_begin(parts)
	make.call()
	var out := ArrayMesh.new()
	for k: String in parts:
		var part := (_st[k] as SurfaceTool).commit_to_arrays()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
		out.surface_set_material(out.get_surface_count() - 1, metal if k == "metal" else glass)
	return out


## Cột tròn, biển xanh trên, bảng trắng ghi tuyến bên dưới; biển quay cạnh ra đường.
func _post_shape() -> void:
	_tube(Vector3.ZERO, Vector3(0, 2.92, 0), 0.036, STEEL)
	_box(Vector3(0, 0.02, 0), Vector3(0.26, 0.04, 0.26), Color("7d8488"))
	_box(Vector3(0, 2.56, 0.30), Vector3(0.05, 0.46, 0.60), BLUE)
	_box(Vector3(0, 2.02, 0.30), Vector3(0.05, 0.58, 0.60), Color("f2f2ee"))
	_box(Vector3(0, 1.72, 0.30), Vector3(0.056, 0.03, 0.60), BLUE)


## Nhà chờ 3,6 m: khung thép, mái cong nhẹ, vách kính sau, ghế dài, bảng tên.
func _shed_shape() -> void:
	for x: float in [-1.6, 0.0, 1.6]:
		_box(Vector3(x, 1.14, -0.62), Vector3(0.08, 2.28, 0.08), STEEL)
		_box(Vector3(x, 2.30, 0.10), Vector3(0.07, 0.08, 1.52), STEEL)
	var rows := 6
	for i in rows: # mái cong
		var a := float(i) / rows
		var b := float(i + 1) / rows
		var pa := Vector3(0, 2.36 + 0.14 * sin(a * PI), lerpf(-0.78, 0.90, a))
		var pb := Vector3(0, 2.36 + 0.14 * sin(b * PI), lerpf(-0.78, 0.90, b))
		var n := Vector3(0, pb.z - pa.z, pa.y - pb.y).normalized()
		var w := Vector3(1.85, 0, 0)
		_quad("metal", pa - w, pa + w, pb + w, pb - w, n, Color("e9ebea"))
		_quad("metal", pa - w + Vector3.DOWN * 0.04, pa + w + Vector3.DOWN * 0.04, pb + w + Vector3.DOWN * 0.04, pb - w + Vector3.DOWN * 0.04, -n, Color("c4c9cb"))
	_box(Vector3(0, 2.42, 0.88), Vector3(3.70, 0.24, 0.04), BLUE)
	for x: float in [-0.8, 0.8]:
		_quad("glass", Vector3(x - 0.74, 0.35, -0.62), Vector3(x + 0.74, 0.35, -0.62), Vector3(x + 0.74, 2.10, -0.62), Vector3(x - 0.74, 2.10, -0.62), Vector3.BACK, Color.WHITE)
		_box(Vector3(x, 0.33, -0.62), Vector3(1.5, 0.05, 0.05), STEEL)
		_box(Vector3(x, 2.12, -0.62), Vector3(1.5, 0.05, 0.05), STEEL)
	for i in 3: # ghế nan
		_box(Vector3(0, 0.45, -0.46 + i * 0.12), Vector3(2.4, 0.035, 0.10), Color("a9743f"))
	for x: float in [-1.0, 1.0]:
		_box(Vector3(x, 0.215, -0.35), Vector3(0.06, 0.43, 0.32), STEEL)


func _box(c: Vector3, s: Vector3, col: Color) -> void:
	for ax in 3:
		for sg: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(ax + 1) % 3] = s[(ax + 1) % 3] * 0.5
			v[(ax + 2) % 3] = s[(ax + 2) % 3] * 0.5
			var o := c + n * s[ax] * 0.5
			_quad("metal", o - u - v, o + u - v, o + u + v, o - u + v, n, col)


func _tube(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	for k in 10:
		var d0 := Vector3(cos(TAU * k / 10), 0, sin(TAU * k / 10))
		var d1 := Vector3(cos(TAU * (k + 1) / 10), 0, sin(TAU * (k + 1) / 10))
		_quad("metal", a + d0 * r, a + d1 * r, b + d1 * r, b + d0 * r, (d0 + d1).normalized(), col)


func _label(text: String, at: Vector3, out: Vector3, height: float, room: float, col: Color) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 96
	lb.outline_size = 0
	lb.modulate = col
	lb.double_sided = false
	lb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var wide := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	lb.pixel_size = minf(height / 70.0, room / maxf(wide, 1.0))
	lb.transform = Transform3D(Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out), at)
	lb.visibility_range_end = 45.0
	add_child(lb)
