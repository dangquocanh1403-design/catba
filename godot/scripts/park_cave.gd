extends ParkKit
## Động Trung Trang: đi xuyên từ cửa vào (cao 55,5 m) tới cửa ra (49 m), dài 343 m. Tim hang theo OSM; bề rộng, chiều cao, nhũ đá, chỗ đặt đèn: ESTIMATED
## theo ảnh khách chụp. Lưới hang nằm trên lớp hiển thị riêng để nắng ngoài trời không lọt vào; đèn hang chỉ chiếu hang và người.

const ROCK_LAYER := 1 << 10
const PEOPLE_LAYER := 1 << 11
const SIDES := 22
const MOSS := Color("5f7d4a")
const BARK_GREEN := Color("6c7b4e")

var park: NationalPark
var _rings: Array = [] # [tâm Vector3 (sàn), hướng ngang Vector3, nửa rộng, cao]
var _stone: ShaderMaterial
var _wob := FastNoiseLite.new()
var _zone := AABB()
var _env: Environment
var _cam: Camera3D


func raise(from: NationalPark, leaves: Material, noise_tex: Texture2D) -> void:
	park = from
	ready_kit(from.ground, leaves, noise_tex)
	_stone = ShaderMaterial.new()
	_stone.shader = Pbr.shader("cave_rock")
	_stone.set_shader_parameter("noise_tex", noise_tex)
	_wob.seed = 11
	_wob.frequency = 0.22
	_wob.fractal_octaves = 3
	_read()
	_tunnel()
	_dripstone()
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.86, 0.62)
	glow.emission_energy_multiplier = 2.4
	_mats.lit = glow
	_mats.cave = _stone
	_group("PCaveIn", _fittings, 130.0, 60.0)
	for s in range(0, _rings.size(), 60):
		_group("PCavePath%d" % s, _inside.bind(s, mini(s + 60, _rings.size() - 1)), 75.0, 45.0)
	_lights()
	for c in get_children():
		if c is GeometryInstance3D and str(c.name).begins_with("PCave"):
			c.layers = ROCK_LAYER
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_group("PMouth", _mouths, 500.0)
	_group("PCaveGate", _gate_area, 420.0, 160.0)
	_group("PLogRailIn", _log_rails.bind("bac"), 170.0, 140.0)
	_group("PLogRailOut", _log_rails.bind("ra"), 210.0, 160.0)
	_group("PJungle", _jungle_bar, 420.0, 160.0)
	_finish_bushes("PCaveBush")
	_people()
	var path := []
	for i in range(0, _rings.size(), 2):
		path.append(_rings[i][0])
	path.append(_rings[-1][0])
	walk_paths.append(["hang", path])
	for k: String in ["vao", "bac", "ra"]:
		var out := []
		var all := _way(k)
		for i in all.size():
			if i % 2 == 0 or i == all.size() - 1:
				out.append(all[i])
		walk_paths.append(["hang_" + k, out])


## Điểm trên lối đi ngoài trời; sát cửa hang lấy cao độ của lối đi vì ô đất ở đó đã khoét bỏ.
func _way(k: String) -> Array:
	var out := []
	var list: Array = site.cave_walk[k]
	for i in list.size():
		var p := _g(list[i])
		var hole := k == "bac" and i > list.size() - 7 or k == "ra" and i < 6
		out.append(_v(p, float(list[i][2]) if hole else _h(p)))
	return out


func _read() -> void:
	var c: Array = site.cave
	var n := c.size()
	for i in n:
		var a := _g(c[maxi(0, i - 2)])
		var b := _g(c[mini(n - 1, i + 2)])
		var d := (b - a).normalized()
		_rings.append([_v(_g(c[i]), float(c[i][2])), Vector3(-d.y, 0, d.x), float(c[i][3]), float(c[i][4])])
	_zone = AABB(_rings[0][0], Vector3.ZERO)
	for r: Array in _rings:
		_zone = _zone.expand(r[0])
	_zone = _zone.grow(10.0)


func _depth(i: int) -> float:
	return float(mini(i, _rings.size() - 1 - i))


## Điểm trên vách: k = 0..SIDES chạy từ chân vách phải qua trần tới chân vách trái.
func _wall(i: int, k: int) -> Vector3:
	var r: Array = _rings[i]
	var a := PI * k / SIDES
	var s: Vector3 = r[1]
	var x := cos(a)
	var y := pow(sin(a), 0.72)
	var bulge := 1.0 + 0.16 * sin(2.0 * a) * sin(i * 0.11)
	var p: Vector3 = r[0] + s * (float(r[2]) * bulge * signf(x) * pow(absf(x), 0.72)) + Vector3.UP * (float(r[3]) * y)
	var out := (s * x + Vector3.UP * y * 0.8).normalized()
	var calm := clampf(_depth(i) / 5.0, 0.25, 1.0)
	var low := clampf(float(k if k < SIDES / 2 else SIDES - k) / 3.0, 0.0, 1.0) # chân vách ít lồi để không chắn lối
	var bump := _wob.get_noise_3dv(p) * 1.5 + _wob.get_noise_3dv(p * 3.1) * 0.6
	return p + out * clampf(bump * calm * lerpf(0.35, 1.0, low), -0.55, 1.6)


func _tone(p: Vector3, i: int) -> Color:
	var v := _wob.get_noise_3dv(p * 0.55 + Vector3(40, 0, 0))
	var mouth := clampf(1.0 - _depth(i) / 9.0, 0.0, 1.0)
	return Color(clampf(0.42 + v * 1.5, 0.0, 1.0), clampf(0.15 - v, 0.0, 1.0), clampf(_wob.get_noise_3dv(p * 0.4 - Vector3(0, 0, 70)) * 2.2, 0.0, 1.0), mouth)


func _tunnel() -> void:
	const STEP := 24
	var grid := []
	var tint := []
	for i in _rings.size():
		var row := []
		var col := []
		for k in SIDES + 1:
			var p := _wall(i, k)
			row.append(p)
			col.append(_tone(p, i))
		# sàn: mép gồ ghề, giữa phẳng cho lối đi
		var r: Array = _rings[i]
		var left: Vector3 = row[SIDES]
		var right: Vector3 = row[0]
		var far := (1.08 + float(r[2])) * 0.5
		for x: float in [-far, -1.08, 0.0, 1.08, far]:
			var y := 0.0 if absf(x) < 1.1 else maxf(0.0, _wob.get_noise_3dv(r[0] + r[1] * x) * 0.8 + 0.14) * clampf((absf(x) - 1.0) / 1.2, 0.0, 1.0)
			row.append(r[0] + r[1] * x + Vector3.UP * y)
			col.append(_tone(row[-1], i).darkened(0.1))
		row[0] = Vector3(right.x, r[0].y + 0.12, right.z)
		row[SIDES] = Vector3(left.x, r[0].y + 0.12, left.z)
		grid.append(row)
		tint.append(col)
	# pháp tuyến trơn hướng vào trong
	var N: int = grid[0].size()
	var norm := []
	for i in grid.size():
		var row := []
		var i0 := maxi(0, i - 1)
		var i1 := mini(grid.size() - 1, i + 1)
		var mid: Vector3 = _rings[i][0] + Vector3.UP * float(_rings[i][3]) * 0.45
		for k in N:
			var n := ((grid[i][(k + 1) % N] - grid[i][(k + N - 1) % N]) as Vector3).cross(grid[i1][k] - grid[i0][k]).normalized()
			if n.dot(mid - grid[i][k]) < 0.0:
				n = -n
			row.append(n)
		norm.append(row)
	for s in range(0, grid.size() - 1, STEP):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var faces := PackedVector3Array()
		for i in range(s, mini(s + STEP, grid.size() - 1)):
			var mid: Vector3 = _rings[i][0] + Vector3.UP * float(_rings[i][3]) * 0.45
			for k in N:
				var k2 := (k + 1) % N
				for t: Array in [[[i, k], [i, k2], [i + 1, k2]], [[i, k], [i + 1, k2], [i + 1, k]]]:
					var a: Vector3 = grid[t[0][0]][t[0][1]]
					var b: Vector3 = grid[t[1][0]][t[1][1]]
					var c: Vector3 = grid[t[2][0]][t[2][1]]
					var order := [t[0], t[1], t[2]]
					if (b - a).cross(c - a).dot(mid - a) > 0.0: # Godot: mặt trước theo chiều kim đồng hồ
						order = [t[0], t[2], t[1]]
					for e: Array in order:
						st.set_color(tint[e[0]][e[1]])
						st.set_normal(norm[e[0]][e[1]])
						st.add_vertex(grid[e[0]][e[1]])
						faces.append(grid[e[0]][e[1]])
		st.index()
		var mi := MeshInstance3D.new()
		mi.name = "PCaveRock%d" % (s / STEP)
		mi.mesh = st.commit()
		mi.material_override = _stone
		mi.visibility_range_end = 170.0
		add_child(mi)
		var body := StaticBody3D.new()
		body.name = "PCaveBody%d" % (s / STEP)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		add_child(body)


## Nhũ đá treo, măng đá, cột đá, rèm đá.
func _dripstone() -> void:
	var cone := func(seed_value: int, sides: int) -> ArrayMesh: # mũi nhũ dài 1 m, chúc xuống
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		return _proto(func() -> void:
			var prev := []
			const R := 7
			for i in R + 1:
				var t := float(i) / R
				var row := []
				for k in sides:
					var a := TAU * k / sides
					var r := (0.20 * pow(1.0 - t, 1.35) + 0.016 * (1.0 if i < R else 0.0)) * (1.0 + 0.22 * sin(a * 3.0 + seed_value) + 0.10 * sin(t * 19.0))
					row.append(Vector3(cos(a) * r + 0.02 * sin(t * 5.0), 0.12 - t * 1.12, sin(a) * r))
				if i > 0:
					for k in sides:
						var k2 := (k + 1) % sides
						var a := TAU * (k + 0.5) / sides
						_quad("_", prev[k], prev[k2], row[k2], row[k], Vector3(cos(a), -0.2, sin(a)).normalized(), Color(rng.randf_range(0.75, 1.0), 0.45 + 0.4 * t, 0.25, 0.0))
				prev = row)
	var hang := [[], [], []]
	var grow := [[], []]
	var cols := []
	for i in range(3, _rings.size() - 3):
		var r: Array = _rings[i]
		var rich := clampf(_wob.get_noise_1d(i * 0.21 + 300.0) * 2.4 + 0.55, 0.08, 1.4) * clampf(_depth(i) / 14.0, 0.1, 1.0)
		for m in int(rich * 6.5 + _rng.randf()):
			var a := PI * _rng.randf_range(0.16, 0.84)
			var k := a / PI * SIDES
			var p := _wall(i, int(k)).lerp(_wall(i, int(k) + 1), k - int(k))
			var room := p.y - float(r[0].y)
			var off := absf((p - (r[0] as Vector3)).dot(r[1]))
			var L := minf(_rng.randf_range(0.25, 1.0) + pow(_rng.randf(), 5.0) * 2.4, room - (2.5 if off < 1.5 else 0.7))
			if L < 0.15:
				continue
			var fat := _rng.randf_range(0.7, 1.5) * (0.6 + 0.35 * L)
			hang[_rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(fat, L, fat)), p))
			if off > 1.7 and _rng.randf() < 0.35:
				var h := _rng.randf_range(0.2, 0.9)
				grow[_rng.randi() % 2].append(Transform3D((Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, _rng.randf() * TAU)).scaled(Vector3(fat * 1.3, h, fat * 1.3)), Vector3(p.x, float(r[0].y) + 0.02, p.z)))
		if i % 11 == 0 and float(r[2]) > 3.6: # cột đá nối trần với sàn ở chỗ rộng
			var side := 1.0 if (i / 11) % 2 else -1.0
			cols.append([i, side * _rng.randf_range(0.66, 0.80) * float(r[2])])
	for i in range(26, _rings.size() - 20, 13): # rèm nhũ: hàng nhũ sát nhau uốn lượn như ống đàn
		var r: Array = _rings[i]
		if float(r[2]) < 3.0:
			continue
		var side := 1.0 if (i / 13) % 2 else -1.0
		var ahead := (r[1] as Vector3).cross(Vector3.UP)
		for k in 22:
			var x: float = side * lerpf(0.42, 0.93, k / 21.0) * float(r[2])
			var c := PI * 0.5 - signf(x) * asin(clampf(absf(x) / float(r[2]), 0.0, 1.0))
			var p := _wall(i, clampi(roundi(c / PI * SIDES), 0, SIDES)) + ahead * (0.45 * sin(k * 0.55))
			p = Vector3((r[0] + r[1] * x).x, p.y + 0.1, (r[0] + r[1] * x).z) + ahead * (0.45 * sin(k * 0.55))
			var L := minf(0.9 + 0.7 * absf(sin(k * 0.8 + i)) + _rng.randf() * 0.5, p.y - float(r[0].y) - 2.4)
			if L > 0.3:
				hang[k % 3].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(0.95, L, 0.95)), p))
	for v in 3:
		_multi("PCaveDrip%d" % v, cone.call(5 + v, 7), hang[v], 26.0, 0.0, 62.0, false, PackedColorArray(), PackedColorArray(), _stone)
	for v in 2:
		_multi("PCaveGrow%d" % v, cone.call(9 + v, 8), grow[v], 26.0, 0.0, 62.0, false, PackedColorArray(), PackedColorArray(), _stone)
	var pillar := _proto(func() -> void:
		var prev := []
		for i in 13:
			var t := i / 12.0
			var row := []
			for k in 12:
				var a := TAU * k / 12.0
				var r := (0.26 + 0.42 * pow(absf(t - 0.5) * 2.0, 2.4)) * (1.0 + 0.16 * sin(a * 4.0 + t * 3.0) + 0.09 * sin(t * 23.0 + a))
				row.append(Vector3(cos(a) * r, t, sin(a) * r))
			if i > 0:
				for k in 12:
					var a := TAU * (k + 0.5) / 12.0
					_quad("_", prev[k], prev[(k + 1) % 12], row[(k + 1) % 12], row[k], Vector3(cos(a), 0, sin(a)), Color(0.95, 0.55, 0.35 + 0.3 * t, 0.0))
			prev = row)
	var at := []
	var body := StaticBody3D.new()
	body.name = "PCavePillarBody"
	for e: Array in cols:
		var r: Array = _rings[e[0]]
		var p: Vector3 = r[0] + r[1] * float(e[1])
		var h: float = float(r[3]) + 1.2
		at.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.0, h, 1.0)), p - Vector3.UP * 0.2))
		var c := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.4
		cyl.height = 4.0
		c.shape = cyl
		c.position = p + Vector3.UP * 2.0
		body.add_child(c)
	add_child(body)
	_multi("PCavePillar", pillar, at, 40.0, 0.0, 90.0, false, PackedColorArray(), PackedColorArray(), _stone)


func _ring_frame(i: int) -> Transform3D:
	var r: Array = _rings[clampi(i, 0, _rings.size() - 1)]
	var x: Vector3 = r[1]
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), r[0])


## Lối đi xi măng, đèn hắt, rèm nhũ, ban thờ nhỏ, biển, lan can chỗ hẹp.
func _inside(from: int, to: int) -> void:
	_xf = Transform3D.IDENTITY
	var n := _rings.size()
	for i in range(from, to):
		var a: Array = _rings[i]
		var b: Array = _rings[i + 1]
		var up := Vector3.UP * 0.045
		var tone := Color("a9a294").darkened(0.10 * (_wob.get_noise_1d(i * 0.7) + 0.5))
		_quad("ramp", a[0] - a[1] * 0.80 + up, a[0] + a[1] * 0.80 + up, b[0] + b[1] * 0.80 + up, b[0] - b[1] * 0.80 + up, Vector3.UP, tone)
		for s: float in [-1.0, 1.0]: # gờ bê tông thấp hai mép
			var p: Vector3 = a[0] + a[1] * 0.80 * s
			var q: Vector3 = b[0] + b[1] * 0.80 * s
			var o: Vector3 = a[1] * 0.12 * s
			_quad("ramp", p + Vector3.UP * 0.11, p + o + Vector3.UP * 0.11, q + o + Vector3.UP * 0.11, q + Vector3.UP * 0.11, Vector3.UP, tone.darkened(0.12))
			_quad("ramp", p + Vector3.UP * 0.045, p + Vector3.UP * 0.11, q + Vector3.UP * 0.11, q + Vector3.UP * 0.045, -a[1] * s, tone.darkened(0.2))
			_quad("ramp", p + o, p + o + Vector3.UP * 0.11, q + o + Vector3.UP * 0.11, q + o, a[1] * s, tone.darkened(0.2))


func _fittings() -> void:
	_xf = Transform3D.IDENTITY
	var n := _rings.size()
	# bệ đèn: hộp sẫm và mặt đèn sáng dọc chân vách
	for e: Array in _lamp_list():
		var f := _ring_frame(e[0])
		_xf = f
		var x: float = e[1]
		_box3("steel", Vector3(x - 0.14, 0.05, -0.09), Vector3(x + 0.14, 0.24, 0.09), Color("2f3231"))
		_quad("lit", Vector3(x - 0.11, 0.245, -0.07), Vector3(x + 0.11, 0.245, -0.07), Vector3(x + 0.11, 0.245, 0.07), Vector3(x - 0.11, 0.245, 0.07), Vector3.UP, e[2])
	_xf = Transform3D.IDENTITY
	# dây điện men vách
	for i in range(0, n - 3, 3):
		var a := _wall(i, 3)
		var b := _wall(i + 3, 3)
		_rod3("steel", a.lerp(_rings[i][0], 0.06), b.lerp(_rings[i + 3][0], 0.06), 0.022, Color("222423"))
	# ban thờ nhỏ trong ngách rộng
	var at := 205
	_xf = _ring_frame(at)
	var w: float = float(_rings[at][2]) * 0.74
	var keep := _xf
	_xf = keep * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(w, 0.05, 0))
	_box3("ramp", Vector3(-0.8, 0.0, -0.45), Vector3(0.8, 0.85, 0.25), Color("9c978a"), true)
	_box3("plain", Vector3(-0.84, 0.72, -0.5), Vector3(0.84, 0.9, 0.29), Color("a52622"))
	_turned("granite", Vector3(0, 0.9, 0.0), [[0.07, 0.0], [0.15, 0.08], [0.16, 0.18], [0.13, 0.19], [0.0, 0.15]], 12, Color("c9a24a"))
	for k in 7:
		_tube(Vector3(-0.05 + 0.016 * k, 1.05, 0.01 * (k % 3)), Vector3(-0.08 + 0.026 * k, 1.36, 0.02 * (k % 3) - 0.01), 0.005, 0.005, Color("b0402a"), "trim", 4)
	for x: float in [-0.55, 0.55]:
		_turned("lit", Vector3(x, 0.9, -0.05), [[0.05, 0.0], [0.09, 0.1], [0.09, 0.22], [0.05, 0.3], [0.0, 0.32]], 9, Color("ff5a34"))
		_turned("trim", Vector3(x * 0.6, 0.9, 0.1), [[0.10, 0.0], [0.12, 0.02], [0.0, 0.03]], 9, Color("e8e6dc"))
		for k in 3:
			_blob("plain", Transform3D(Basis.IDENTITY, Vector3(x * 0.6 - 0.04 + 0.04 * k, 0.96, 0.1 + 0.03 * (k % 2))), Vector3(0.04, 0.04, 0.04), [Color("d9552a"), Color("d8b33a"), Color("a8322a")][k], 7, 5)
	_boulder3(Vector3(0, 0.6, -0.9), Vector3(1.4, 1.3, 0.7), 31)
	_xf = Transform3D.IDENTITY
	# biển trong hang
	for e: Array in [[14, -1.0, "CẨN THẬN ĐẦU", "MIND YOUR HEAD"], [n / 2, 1.0, "GIỮ GÌN NHŨ ĐÁ", "DO NOT TOUCH THE FORMATIONS"], [n - 26, -1.0, "LỐI RA  ›", "EXIT  ›"]]:
		_xf = _ring_frame(e[0]) * Transform3D(Basis(Vector3.UP, PI if _ring_frame(e[0]).basis.z.dot(_rings[mini(e[0] + 3, n - 1)][0] - _rings[e[0]][0]) > 0.0 else 0.0), Vector3.ZERO)
		var x: float = float(e[1]) * minf(float(_rings[e[0]][2]) * 0.72, 2.6)
		_xf = _xf * Transform3D(Basis.IDENTITY, Vector3(x, 0.05, 0))
		_board2(0.95, 0.75, 0.42, SIGN_GREEN, Color("6b4a2f"), [[e[2], 0.12, Color.WHITE], [e[3], 0.065, Color("f4e07a")]])
	# lan can khúc gỗ xi măng ở vài đoạn sàn dốc
	_xf = Transform3D.IDENTITY
	for e: Array in [[132, 152, 1.0], [194, 214, -1.0], [312, 330, 1.0]]:
		var prev := Vector3.INF
		for i in range(e[0], e[1], 2):
			var c: Vector3 = _rings[i][0] + _rings[i][1] * float(e[2]) * 1.18
			_tube(c, c + Vector3.UP * 0.95, 0.06, 0.06, BARK_GREEN, "ramp", 7)
			if prev != Vector3.INF:
				for h: float in [0.45, 0.88]:
					_tube(prev + Vector3.UP * h, c + Vector3.UP * h, 0.05, 0.05, BARK_GREEN.lightened(0.05), "ramp", 7, false)
				_solid(prev, c, c + Vector3.UP * 0.95, prev + Vector3.UP * 0.95)
			prev = c


## Tảng đá dùng vật liệu hang.
func _boulder3(c: Vector3, r: Vector3, seed_value: int, mat := "cave", tone := Color(0.7, 0.3, 0.2, 0.0)) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	const R := 7
	const S := 11
	var grid := []
	for i in R + 1:
		var row := []
		for k in S:
			var phi := PI * i / R
			var a := TAU * k / S
			var u := Vector3(sin(phi) * cos(a), cos(phi), sin(phi) * sin(a))
			row.append(c + u * r * (1.0 if i in [0, R] else rng.randf_range(0.80, 1.16)))
		grid.append(row)
	for i in R:
		for k in S:
			var a: Vector3 = grid[i][k]
			var b: Vector3 = grid[i][(k + 1) % S]
			var d: Vector3 = grid[i + 1][(k + 1) % S]
			var e: Vector3 = grid[i + 1][k]
			var n := (d - a).cross(e - b).normalized()
			if n.dot((a + b + d + e) * 0.25 - c) < 0.0:
				n = -n
			_quad(mat, a, b, d, e, n, tone)
			if i > 0 and i < R - 1:
				_solid(a, b, d, e)


## Đèn: [vòng, lệch ngang, màu]. Chủ yếu vàng ấm, vài buồng rộng có đèn màu như ảnh.
func _lamp_list() -> Array:
	var out := []
	var i := 7
	var k := 0
	while i < _rings.size() - 5:
		var side := 1.0 if k % 2 else -1.0
		var col := Color("ffd9a0")
		if k % 5 == 3:
			col = [Color("ffb060"), Color("8fd8ff"), Color("b6ffb0"), Color("ffa7c8")][(k / 5) % 4]
		out.append([i, side * float(_rings[i][2]) * 0.70, col])
		i += 9
		k += 1
	return out


func _lights() -> void:
	for e: Array in _lamp_list():
		var r: Array = _rings[e[0]]
		var l := OmniLight3D.new()
		l.name = "PCaveLamp%d" % int(e[0])
		l.position = _ring_frame(e[0]) * Vector3(float(e[1]) * 0.72, 1.25, 0)
		l.light_color = e[2]
		l.light_energy = 3.2
		l.omni_range = clampf(float(r[2]) + float(r[3]), 8.0, 13.0)
		l.omni_attenuation = 1.15
		l.shadow_enabled = false
		l.light_cull_mask = ROCK_LAYER | PEOPLE_LAYER
		l.distance_fade_enabled = true
		l.distance_fade_begin = 48.0
		l.distance_fade_length = 14.0
		add_child(l)


# ---------- ngoài trời: cửa hang, cổng, quầy, lan can ----------

func _mouths() -> void:
	_xf = Transform3D.IDENTITY
	for e: Array in [[0, 1.0], [_rings.size() - 1, -1.0]]: # đá tảng viền quanh cửa hang che mép lưới đất
		var r: Array = _rings[e[0]]
		var x: Vector3 = r[1]
		var out: Vector3 = (_rings[e[0]][0] - _rings[e[0] + int(e[1]) * 3][0]).normalized()
		var w: float = float(r[2])
		var h: float = float(r[3])
		_apron(r[0], x, out, w)
		for k in 15:
			var a := PI * (k - 0.5) / 13.0
			var c: Vector3 = r[0] + x * cos(a) * (w + 1.15) + Vector3.UP * (sin(a) * (h + 0.75) - 0.1) + out * (0.25 + 0.3 * sin(k * 2.3))
			_boulder3(c, Vector3(1.05, 1.1, 1.15) * (0.9 + 0.25 * sin(k * 1.7)), 60 + k + int(e[0]), "rock", Color(0.92, 1, 1))
		for k in 7: # nhũ và dây leo rủ trước cửa
			var t := -0.75 + 1.5 * k / 6.0
			var top: Vector3 = r[0] + x * t * w + Vector3.UP * (h * sqrt(maxf(1.0 - t * t * 0.7, 0.1)) + 0.4) + out * 0.7
			_rod3("wood", top, top - Vector3.UP * (0.7 + 0.8 * absf(sin(k * 2.1))), 0.035, Color("5b6b3a"))
		for k in 10:
			var a := PI * k / 9.0
			_bush(r[0] + x * cos(a) * (w + 1.7) + Vector3.UP * (sin(a) * (h + 1.7)) + out * 0.5, 0.8)


## Nền trước cửa hang: nối sàn hang với mặt đất, phủ kín các ô đất đã bỏ.
func _apron(mid: Vector3, x: Vector3, out: Vector3, w: float) -> void:
	var gaps := {}
	for h: Array in site.holes:
		gaps[Vector2i(int(h[0]), int(h[1]))] = true
	var step := float(site.step)
	var at := func(u: float, v: float) -> Vector3:
		var p := mid + x * u + out * v
		var c := Vector2i(floori((p.x - float(site.x0)) / step), floori((p.z + float(site.zTop)) / step))
		var open := false
		for i in [-1, 0, 1]:
			for j in [-1, 0, 1]:
				open = open or gaps.has(c + Vector2i(i, j))
		p.y = mid.y if open or v < 0.0 or absf(u) < 1.2 and v < 2.0 else clampf(ground.height(p.x, p.z), mid.y - 5.0, mid.y + 2.0)
		return p + Vector3.UP * 0.05
	const NU := 10
	const NV := 5
	for i in NU:
		for j in NV:
			var u0 := lerpf(-w - 0.9, w + 0.9, float(i) / NU)
			var u1 := lerpf(-w - 0.9, w + 0.9, float(i + 1) / NU)
			var v0 := -0.8 + 0.8 * j
			var a: Vector3 = at.call(u0, v0)
			var b: Vector3 = at.call(u1, v0)
			var c: Vector3 = at.call(u1, v0 + 0.8)
			var d: Vector3 = at.call(u0, v0 + 0.8)
			var n := (b - a).cross(d - a).normalized()
			_quad("soil", a, b, c, d, n if n.y > 0.0 else -n, Color("a09684"))
			_solid(a, b, c, d)


func _frame_at(k: String, i: int) -> Array:
	var list: Array = site.cave_walk[k]
	i = clampi(i, 1, list.size() - 2)
	var p := _g(list[i])
	return [p, (_g(list[i + 1]) - _g(list[i - 1])).normalized()]


func _gate_area() -> void:
	# cổng: hai cột giả thân cây xanh rêu, xà khúc gỗ cong, biển cam
	var q := _frame_at("vao", 7)
	_facing(q[0], -q[1])
	for s: float in [-1.0, 1.0]:
		var prof := []
		for k in 12:
			var t := k / 11.0
			prof.append([0.44 - 0.14 * t + 0.10 * pow(1.0 - t, 6.0) + 0.025 * sin(k * 2.3), -0.4 + 3.9 * t])
		_turned("ramp", Vector3(s * 2.2, 0, 0), prof, 13, BARK_GREEN, func(a: float, y: float) -> Color: return BARK_GREEN.darkened(0.25 * absf(sin(a * 40.0))).lerp(MOSS, 0.4 * absf(sin(y * 2.1))))
		_tube(Vector3(s * 2.2, 2.7, 0), Vector3(s * 3.0, 3.6, 0.15), 0.16, 0.09, BARK_GREEN, "ramp", 9)
		_post_hit(Vector3(s * 2.2, 0, 0), 0.42, 3.2)
		for k in 7: # cánh cổng sắt mở
			_box3("steel", Vector3(s * 1.76 - 0.015, 0.1, -0.2 - 0.23 * k), Vector3(s * 1.76 + 0.015, 1.9, -0.17 - 0.23 * k), Color("3f5a48"))
		for y: float in [0.12, 1.0, 1.86]:
			_box3("steel", Vector3(s * 1.76 - 0.02, y, -1.62), Vector3(s * 1.76 + 0.02, y + 0.05, -0.1), Color("3f5a48"))
		_solid(Vector3(s * 1.76, 0, -0.1), Vector3(s * 1.76, 0, -1.6), Vector3(s * 1.76, 1.9, -1.6), Vector3(s * 1.76, 1.9, -0.1))
		for k in 9: # hàng rào gỗ hai bên
			var a := Vector3(s * (2.7 + 1.2 * k), 0, 0)
			var b := Vector3(s * (3.9 + 1.2 * k), 0, 0)
			a.y = _down(a)
			b.y = _down(b)
			_tube(a - Vector3.UP * 0.3, a + Vector3.UP * 1.15, 0.06, 0.05, Color("7a5837"), "wood", 7)
			for h: float in [0.4, 0.8, 1.08]:
				_tube(a + Vector3.UP * h, b + Vector3.UP * h, 0.04, 0.04, Color("8a6540"), "wood", 6, false)
			_solid(a, b, b + Vector3.UP * 1.1, a + Vector3.UP * 1.1)
	for k in 10:
		var t0 := k / 10.0
		var t1 := (k + 1) / 10.0
		_tube(Vector3(lerpf(-2.5, 2.5, t0), 3.35 + 0.55 * sin(PI * t0), 0), Vector3(lerpf(-2.5, 2.5, t1), 3.35 + 0.55 * sin(PI * t1), 0), 0.17, 0.17, BARK_GREEN.lightened(0.04 * (k % 2)), "ramp", 9, false)
	_box3("plain", Vector3(-1.55, 2.62, -0.05), Vector3(1.55, 3.42, 0.05), Color("d9742a"))
	_label("Động Trung Trang", Vector3(0, 3.16, 0.07), Vector3.BACK, 0.32, 2.8, Color("fff6dc"), 90.0, 5)
	_label("Trung Trang Cave", Vector3(0, 2.82, 0.07), Vector3.BACK, 0.20, 2.6, Color("fff6dc"), 60.0, 3)
	_light(Vector3(0, 2.9, 0.9), 9.0)
	# hai bảng thông báo mái xanh
	for e: Array in [[0, [["ĐỘNG TRUNG TRANG", 0.22, Color("f4e07a")], ["TRUNG TRANG CAVE", 0.15, Color.WHITE], ["Hang đá vôi dài khoảng 300 m", 0.10, Color.WHITE], ["Limestone cave, about 300 m long", 0.09, Color.WHITE]]], [1, [["SƠ ĐỒ TUYẾN THAM QUAN", 0.17, Color("f4e07a")], ["ĐỘNG TRUNG TRANG", 0.17, Color("f4e07a")], ["Cửa vào › 112 bậc › trong hang › cửa ra", 0.10, Color.WHITE]]]]:
		var p := _g(site.cave_boards[e[0]])
		var near := _frame_at("vao", 3 if e[0] == 0 else 18)
		var away: Vector2 = p - (near[0] as Vector2)
		if away.length() < 2.6: # biển đứng lệch hẳn khỏi lối đi
			p = near[0] + (away.normalized() if away.length() > 0.2 else Vector2(-near[1].y, near[1].x)) * 2.8
		_facing(p, ((near[0] as Vector2) - p).normalized() - (near[1] as Vector2) * 0.8)
		_board2(2.3, 1.0, 1.3, Color("1d6b3a"), BARK_GREEN, e[1])
		for s: float in [-1.0, 1.0]:
			_quad("sheet", Vector3(-1.4, 2.5, 0.07 + s * 0.5), Vector3(1.4, 2.5, 0.07 + s * 0.5), Vector3(1.4, 2.85, 0.07), Vector3(-1.4, 2.85, 0.07), Vector3(0, 0.8, s * 0.5).normalized(), GREEN_SHEET)
			_quad("plain", Vector3(-1.4, 2.48, 0.07 + s * 0.5), Vector3(1.4, 2.48, 0.07 + s * 0.5), Vector3(1.4, 2.83, 0.07), Vector3(-1.4, 2.83, 0.07), Vector3(0, -0.8, -s * 0.5).normalized(), Color("7b6a52"))
	# quầy soát vé gỗ
	var h := _at_house("hang_ve")
	var w: float = h.w * 0.5
	var d: float = h.d
	_box3("slab", Vector3(-w - 0.2, -0.5, -d - 0.2), Vector3(w + 0.2, 0.1, 0.3), Color("a19d92"), true)
	_box3("wood", Vector3(-w, 0.1, -d), Vector3(w, 1.0, 0), Color("8a5f3a"), true)
	for x: float in [-w + 0.07, w - 0.07]:
		for z: float in [-d + 0.07, -0.07]:
			_box3("wood", Vector3(x - 0.07, 1.0, z - 0.07), Vector3(x + 0.07, 2.4, z + 0.07), Color("5d3f28"))
	_quad("wood", Vector3(-w, 1.0, -d + 0.02), Vector3(w, 1.0, -d + 0.02), Vector3(w, 2.4, -d + 0.02), Vector3(-w, 2.4, -d + 0.02), Vector3.BACK, Color("8a5f3a"))
	_quad("wood", Vector3(-w, 1.0, -d), Vector3(w, 1.0, -d), Vector3(w, 2.4, -d), Vector3(-w, 2.4, -d), Vector3.FORWARD, Color("8a5f3a"))
	_solid(Vector3(-w, 1.0, 0), Vector3(w, 1.0, 0), Vector3(w, 2.4, 0), Vector3(-w, 2.4, 0))
	_box3("wood", Vector3(-w - 0.1, 1.0, -0.1), Vector3(w + 0.1, 1.06, 0.25), Color("a07448"))
	_gable_roof("thatch", -w - 0.5, w + 0.5, -d - 0.4, 0.6, 2.4, 1.1, Color("8f7a4f"), Color("8a5f3a"))
	_label("SOÁT VÉ · TICKET", Vector3(0, 0.62, 0.02), Vector3.BACK, 0.18, 2.6, Color("f6e7c1"), 45.0, 3)
	_light(Vector3(0, 2.2, 0.3), 7.0)
	h = _at_house("hang_wc")
	w = h.w * 0.5
	d = h.d
	_box3("wall", Vector3(-w, -0.5, -d), Vector3(w, 2.6, 0), Color("dcd9cc"), true)
	_gable_roof("sheet", -w - 0.4, w + 0.4, -d - 0.3, 0.5, 2.6, 0.9, GREEN_SHEET, Color("dcd9cc"))
	for x: float in [-1.2, 1.2]:
		_box3("wood", Vector3(x - 0.42, 0.05, 0), Vector3(x + 0.42, 2.05, 0.05), Color("5d3f28"))
	_label("WC", Vector3(0, 2.2, 0.03), Vector3.BACK, 0.26, 1.0, Color("1d5b39"), 40.0, 3)
	# biển chỉ lối ra đường
	q = _frame_at("ra", site.cave_walk.ra.size() - 6)
	_facing(q[0] + Vector2(-q[1].y, q[1].x) * 2.2, q[1])
	_board2(1.7, 1.0, 0.6, Color("d9742a"), BARK_GREEN, [["LỐI RA ĐỘNG TRUNG TRANG", 0.13, Color.WHITE], ["CAVE EXIT · NO ENTRY", 0.10, Color.WHITE]])


func _down(p: Vector3) -> float:
	var w := _xf * p
	return ground.height(w.x, w.z) - _xf.origin.y


## Lan can khúc cây xi măng xanh rêu bên phía vực, dọc bậc lên cửa hang và lối ra.
func _log_rails(which: String) -> void:
	_xf = Transform3D.IDENTITY
	for k: String in [which]:
		var list: Array = site.cave_walk[k]
		var way := _way(k)
		_concrete(way)
		var prev := {}
		for i in range(1, list.size() - 1, 2):
			var d := (_g(list[i + 1]) - _g(list[i - 1])).normalized()
			var o := Vector2(-d.y, d.x)
			var p := _g(list[i])
			var y: float = way[i].y
			for s: float in [-1.0, 1.0]:
				var fall := y - _h(p + o * s * 3.2)
				var need := fall > 0.55 and (k == "bac" and i < list.size() - 6 or k == "ra" and i > 6)
				if not need:
					prev.erase(s)
					continue
				var c := _v(p + o * s * 1.08, _h(p + o * s * 1.08))
				_tube(c - Vector3.UP * 0.4, c + Vector3.UP * 0.98, 0.085, 0.075, BARK_GREEN.darkened(0.1 * (i % 3)), "ramp", 8)
				if prev.has(s):
					var b: Vector3 = prev[s]
					for h: float in [0.42, 0.88]:
						_tube(b + Vector3.UP * h, c + Vector3.UP * h, 0.065, 0.065, BARK_GREEN.lightened(0.05), "ramp", 8, false)
					_solid(b, c, c + Vector3.UP * 0.98, b + Vector3.UP * 0.98)
				prev[s] = c


## Lối đi bê tông: dải phẳng ở đoạn thoải, bậc cao 16 cm ở đoạn dốc. Va chạm vẫn là mặt đất bên dưới.
func _concrete(pts: Array) -> void:
	var climbed := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var before: Vector3 = pts[maxi(0, i - 1)]
		var after: Vector3 = pts[mini(pts.size() - 1, i + 2)]
		var sa := Vector3(-(b - before).z, 0, (b - before).x).normalized() * 1.12
		var sb := Vector3(-(after - a).z, 0, (after - a).x).normalized() * 1.12
		var flat := Vector2(b.x - a.x, b.z - a.z).length()
		var m := absf(b.y - a.y) / maxf(flat, 0.05)
		var tone := Color("aaa89d").darkened(0.10 * (_wob.get_noise_1d(i * 1.3) + 0.5))
		if m < 0.16:
			climbed = 0.0
			_quad("ramp", a - sa + Vector3.UP * 0.05, a + sa + Vector3.UP * 0.05, b + sb + Vector3.UP * 0.05, b - sb + Vector3.UP * 0.05, Vector3.UP, tone)
			for s: float in [-1.0, 1.0]:
				_quad("ramp", a + sa * s - Vector3.UP * 0.35, a + sa * s + Vector3.UP * 0.05, b + sb * s + Vector3.UP * 0.05, b + sb * s - Vector3.UP * 0.35, sa * s, tone.darkened(0.2))
			continue
		var rise := absf(b.y - a.y)
		var next := 0.16 - climbed
		var way := Vector3(b.x - a.x, 0, b.z - a.z).normalized() * (1.0 if b.y > a.y else -1.0) # hướng lên dốc
		while next <= rise:
			var t := next / rise
			var c := a.lerp(b, t)
			var w := sa.lerp(sb, t)
			var run := 0.16 / m + 0.06
			var top := c.y + 0.02
			var f := c - way * run * 0.5
			var g := c + way * run * 0.5
			f.y = top
			g.y = top
			var shade := tone.darkened(0.06 * _rng.randf())
			_quad("ramp", f - w, f + w, g + w, g - w, Vector3.UP, shade)
			_quad("ramp", f - w - Vector3.UP * 0.2, f + w - Vector3.UP * 0.2, f + w, f - w, -way, shade.darkened(0.25))
			for s: float in [-1.0, 1.0]:
				_quad("ramp", f + w * s - Vector3.UP * 0.45, f + w * s, g + w * s, g + w * s - Vector3.UP * 0.45, w * s, shade.darkened(0.2))
			next += 0.16
		climbed = rise - (next - 0.16)


## Quán Jungle Bar cạnh lối ra: sàn gỗ mở, mái lá, quầy, bàn ghế.
func _jungle_bar() -> void:
	var h := _at_house("jungle_bar")
	var w: float = h.w * 0.5
	var d: float = h.d
	_box3("wood", Vector3(-w, -0.6, -d), Vector3(w, 0.28, 0), Color("8a6a45"), true)
	_box3("wood", Vector3(-1.4, -0.5, 0), Vector3(1.4, 0.14, 0.45), Color("8a6a45"), true)
	for x: float in [-w + 0.3, -w / 3.0, w / 3.0, w - 0.3]:
		for z: float in [-0.3, -d * 0.5, -d + 0.3]:
			_tube(Vector3(x, 0.28, z), Vector3(x, 3.1, z), 0.13, 0.11, Color("6b4a2f"), "wood", 9)
			_post_hit(Vector3(x, 0.28, z), 0.13, 2.6)
	_hip_roof("thatch", -w - 0.9, w + 0.9, -d - 0.9, 0.9, 3.05, 3.3, Color("8f7a4f"), Color("6b5a3a"))
	_box3("wood", Vector3(-w + 1.0, 0.28, -d + 2.4), Vector3(-1.0, 1.35, -d + 3.0), Color("5d3f28"), true)
	_box3("wood", Vector3(-w + 0.8, 1.35, -d + 2.2), Vector3(-0.8, 1.43, -d + 3.2), Color("a07448"))
	_box3("wall", Vector3(-w + 0.4, 0.28, -d + 0.1), Vector3(0.5, 2.9, -d + 0.4), Color("7b6a4a"), true)
	for y: float in [1.3, 1.8, 2.3]:
		_box3("wood", Vector3(-w + 1.0, y, -d + 0.4), Vector3(-0.4, y + 0.05, -d + 0.7), Color("5d3f28"))
		for k in 16:
			_turned("trim", Vector3(-w + 1.3 + 0.48 * k, y + 0.05, -d + 0.55), [[0.045, 0.0], [0.045, 0.2], [0.018, 0.27], [0.018, 0.33], [0.0, 0.33]], 7, [Color("3c6b3a"), Color("9a5a24"), Color("c9c6b4"), Color("2f4f7a"), Color("a5402a")][(k * 3 + int(y * 10.0)) % 5])
	for k in 5:
		_turned("wood", Vector3(-w + 1.8 + 1.7 * k, 0.28, -d + 3.7), [[0.18, 0.0], [0.04, 0.05], [0.04, 0.68], [0.17, 0.7], [0.17, 0.76], [0.0, 0.77]], 10, Color("a07448"))
	for q: Array in [[3.4, -3.0], [7.4, -3.4], [3.8, -7.6], [7.6, -8.0], [-2.6, -3.2], [-7.0, -3.2]]:
		var c := Vector3(q[0], 0.28, q[1])
		_box3("wood", c + Vector3(-0.5, 0.68, -0.5), c + Vector3(0.5, 0.74, 0.5), Color("a07448"))
		_box3("wood", c + Vector3(-0.05, 0.0, -0.05), c + Vector3(0.05, 0.68, 0.05), Color("5d3f28"))
		_post_hit(c, 0.45, 0.74)
		for m in 4:
			var a := TAU * m / 4.0
			_turned("wood", c + Vector3(cos(a), 0, sin(a)) * 0.85, [[0.2, 0.0], [0.17, 0.42], [0.2, 0.45], [0.0, 0.46]], 8, Color("8a5f3a"))
	for e: Array in [[Vector3(-w + 0.1, 0.28, -0.1), Vector3(-1.5, 0.28, -0.1)], [Vector3(1.5, 0.28, -0.1), Vector3(w - 0.1, 0.28, -0.1)], [Vector3(w - 0.1, 0.28, -0.1), Vector3(w - 0.1, 0.28, -d + 0.1)]]:
		for y: float in [0.45, 0.9]:
			_tube(e[0] + Vector3.UP * y, e[1] + Vector3.UP * y, 0.045, 0.045, Color("7a5837"), "wood", 7)
		_solid(e[0], e[1], e[1] + Vector3.UP * 0.92, e[0] + Vector3.UP * 0.92)
	_box3("wood", Vector3(-2.6, 2.62, 0.95), Vector3(2.6, 3.32, 1.03), Color("5d3f28"))
	_label("JUNGLE BAR", Vector3(0, 2.98, 1.05), Vector3.BACK, 0.46, 4.6, Color("ffd45a"), 110.0, 6)
	for x: float in [-6.0, 0.0, 6.0]:
		_box3("bulb", Vector3(x - 0.1, 2.6, -d * 0.5 - 0.1), Vector3(x + 0.1, 2.85, -d * 0.5 + 0.1), Color("ffe3ad"))
		_light(Vector3(x, 2.6, -d * 0.5), 10.0)


func _people() -> void:
	var walk := func(i0: int, i1: int, off: float, kind: String) -> void:
		var path := PackedVector3Array()
		var step := 4 if i1 > i0 else -4
		for i in range(i0, i1, step):
			path.append(_rings[i][0] + _rings[i][1] * off + Vector3.UP * 0.04)
		Crowd.add(kind, path, 0.0, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	walk.call(30, 92, 0.35, "nam_tre")
	walk.call(26, 88, -0.35, "nu_tre")
	walk.call(170, 250, 0.3, "nam_so_mi")
	walk.call(330, 268, -0.3, "nu_vay")
	Crowd.add_group(_rings[205][0] + _rings[205][1] * 1.6 + Vector3.UP * 0.04, 2, _rng, ["nam_tre", "nu_tre"])
	for q: Array in [["vao", 14, 0.0], ["vao", 40, 0.4]]:
		var f := _frame_at(q[0], q[1])
		var p: Vector2 = f[0] + Vector2(-f[1].y, f[1].x) * float(q[2])
		Crowd.add_group(_v(p, _h(p) + 0.01), 2, _rng, ["nam_tre", "nu_tre", "nam_so_mi"])
	var h: Dictionary = site.houses.jungle_bar
	var fr := _stand(_g(h.c), Vector2(h.u[0], -float(h.u[1])), float(h.y))
	Crowd.add("nam_so_mi", PackedVector3Array([fr * Vector3(-5.0, 0.3, -float(h.d) + 1.7)]), fr.basis.get_euler().y + PI, false, Color("3b3c3e"))
	Crowd.add_group(fr * Vector3(0.6, 0.3, -5.4), 3, _rng, ["nam_tre", "nu_tre"])


## Người (và nhân vật) nhận thêm ánh đèn trong hang. Gọi sau khi đã dựng xong đám đông.
static func light_people(nodes: Array) -> void:
	for n: Node in nodes:
		for m in n.find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).layers |= PEOPLE_LAYER


# ---------- tối dần khi máy quay vào hang ----------

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var env := park.environment
	if cam == null or env == null:
		return
	_stone.set_shader_parameter("day", clampf(env.ambient_light_energy - 0.55, 0.02, 0.45) * 1.6)
	var k := _dark_at(cam.global_position)
	if k <= 0.0:
		if _cam != null and is_instance_valid(_cam) and _cam.environment == _env:
			_cam.environment = null
		_cam = null
		_env = null
		return
	if _env == null or _cam != cam:
		_env = env.duplicate()
		_cam = cam
		cam.environment = _env
	_env.ambient_light_energy = env.ambient_light_energy * lerpf(1.0, 0.22, k)
	_env.ambient_light_sky_contribution = env.ambient_light_sky_contribution * (1.0 - k)
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if k > 0.4 else env.reflected_light_source


## 0 ngoài trời, 1 trong lòng hang sâu hơn 45 m.
func _dark_at(p: Vector3) -> float:
	if not _zone.has_point(p):
		return 0.0
	var best := 1e9
	var at := -1
	for i in _rings.size():
		var q: Vector3 = _rings[i][0]
		var d := Vector2(p.x - q.x, p.z - q.z).length_squared()
		if d < best and p.y > q.y - 1.0 and p.y < q.y + float(_rings[i][3]) + 1.0:
			best = d
			at = i
	if at < 0 or sqrt(best) > float(_rings[at][2]) + 1.0:
		return 0.0
	return smoothstep(4.0, 46.0, _depth(at))
