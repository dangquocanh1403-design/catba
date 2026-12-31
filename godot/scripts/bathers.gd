class_name Bathers
extends Crowd
## Người tắm ở các bãi biển (TRANG TRÍ, không phải dữ liệu): bơi, đứng dưới nước, té nước, tung bóng, ngồi phao, đi dọc mép nước, ngồi và
## nằm trên cát, nằm ghế dù, trẻ em chạy và đắp cát, cứu hộ. Tỉ lệ và màu áo quần theo ảnh chụp bãi Cát Cò 1 và Tùng Thu ngày hè.
## Phần dựng bãi gọi Bathers.fill() lúc dựng, main.gd gọi build() một lần. Lưới, động tác: tools/make-bathers.py (data/bathers.*).

const SEA := -0.25 # m, mặt biển
const FAR := 190.0 # m: xa hơn thì không vẽ
const KEEP := 1.5 # m: khoảng cách tối thiểu giữa hai nhóm
const PANTS := [Color("23262b"), Color("2b3f6b"), Color("b33030"), Color("2f7f86"), Color("5b6068"), Color("d7a53a"), Color("3c6b45"), Color("7a4a7d")]
const TOPS := [Color("23262b"), Color("d94f7a"), Color("2f6fb0"), Color("f0efe9"), Color("e8893a"), Color("38a39a"), Color("c23a3a"), Color("8d79b8"), Color("b5c4cf")]
const RINGS := [Color("35c2b4"), Color("f0793a"), Color("6fd06a"), Color("e6476b"), Color("f4d24a"), Color("26282b"), Color("f2f0ea")]
const MEN := ["nam", "nam", "nam_lon", "nam_phao"]
const WOMEN := ["nu", "nu", "nu_lon", "nu_phao"]
const KIDS := ["be_trai", "be_gai"]

static var _folk: Array[Dictionary] = []
static var _towels: Array = [] # [Transform3D, màu]
static var _castles: Array[Transform3D] = []
static var _balls: Array = [] # [các vị trí Vector3]
static var beach_count := {} # tên bãi -> số người, cho kiểm thử

var _rings: MultiMeshInstance3D
var _ball_mm: MultiMeshInstance3D
var _t := 0.0


## Một bãi. shore: [[điểm gần mép nước, hướng ra biển], …] cách đều; ground: cao độ mặt đất, đáy biển tại (x, z).
## n: tổng số người muốn có; beds: chỗ ghế dù (đầu ghế ở -Z cục bộ); twin: ghế đôi; sand: điểm có phải bãi cát trống không.
## far_out: m, không ra xa hơn (hàng phao); avoid: chỗ có đồ vật (cầu gỗ, kayak, thuyền), không ai đứng sát.
static func fill(beach: String, shore: Array, ground: Callable, n: int, beds: Array, sand: Callable, far_out := 36.0, twin := true, avoid: Array[Vector2] = []) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(beach)
	var before := _folk.size()
	var taken: Array[Vector2] = avoid.duplicate()
	for t: Transform3D in beds:
		taken.append(Vector2(t.origin.x, t.origin.z))
	# Mép nước thật dọc bãi: đi từ trong ra tới khi đất thấp hơn mặt biển.
	var edge: Array = []
	for s: Array in shore:
		var nrm: Vector2 = (s[1] as Vector2).normalized()
		var d := -14.0
		while d < 30.0 and ground.call(s[0] + nrm * d) > SEA:
			d += 0.5
		if d > -14.0 and d < 30.0:
			edge.append([s[0] + nrm * d, nrm])
	if edge.size() < 3:
		push_warning("Bathers: không thấy mép nước ở bãi %s" % beach)
		return
	var free := func(p: Vector2, gap: float) -> bool:
		return taken.all(func(q: Vector2) -> bool: return q.distance_squared_to(p) > gap * gap)
	# Chỗ trống dưới nước theo khoảng độ sâu, hoặc trên cát theo khoảng cao độ.
	var water := func(lo: float, hi: float, gap: float) -> Vector2:
		for tries in 40:
			var e: Array = edge[rng.randi() % edge.size()]
			var p: Vector2 = e[0] + e[1] * rng.randf_range(0.3, far_out) * sqrt(rng.randf()) + (e[1] as Vector2).orthogonal() * rng.randf_range(-1.5, 1.5)
			var deep: float = SEA - float(ground.call(p))
			if deep >= lo and deep <= hi and free.call(p, gap):
				return p
		return Vector2.INF
	var dry := func(from: float, to: float, gap: float) -> Vector2:
		for tries in 40:
			var e: Array = edge[rng.randi() % edge.size()]
			var p: Vector2 = e[0] - e[1] * lerpf(from, to, pow(rng.randf(), 1.4)) + (e[1] as Vector2).orthogonal() * rng.randf_range(-1.5, 1.5)
			if ground.call(p) > SEA + 0.08 and sand.call(p) and free.call(p, gap):
				return p
		return Vector2.INF
	var sea_yaw := func(p: Vector2) -> float:
		var best: Array = edge[0]
		for e: Array in edge:
			if p.distance_squared_to(e[0]) < p.distance_squared_to(best[0]):
				best = e
		return atan2(-best[1].x, -best[1].y)
	var at := func(p: Vector2, y := INF) -> Vector3:
		return Vector3(p.x, float(ground.call(p)) + 0.01 if is_inf(y) else y, p.y)
	# Đường đi song song mép nước, cách mép `off` (âm = trên cát); `lo`, `hi`: khoảng cao độ mặt đất cho phép.
	var along := func(off: float, metres: float, lo: float, hi: float, y: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		var i := rng.randi() % edge.size()
		while i < edge.size():
			var p: Vector2 = edge[i][0] + edge[i][1] * off
			var g: float = ground.call(p)
			if g < lo or g > hi or not free.call(p, 1.1) or (g > SEA and not sand.call(p)):
				break
			var q: Vector3 = at.call(p, y)
			if not out.is_empty() and (out[-1].distance_to(q) > 6.0 or absf(out[-1].y - q.y) > 0.6):
				break
			out.append(q)
			if out[0].distance_to(q) > metres:
				break
			i += 1
		if out.size() > 2:
			for q in out:
				taken.append(Vector2(q.x, q.z))
		return out
	var pick := func(list: Array) -> String:
		return list[rng.randi() % list.size()]
	var adult := func() -> String:
		return pick.call(MEN) if rng.randf() < 0.55 else pick.call(WOMEN)
	var bare := func() -> String: # không mặc áo phao
		return ["nam", "nam_lon", "nu", "nu_lon"][rng.randi() % 4]
	var made := func() -> int:
		return _folk.size() - before

	# Nằm, ngồi ghế dù.
	for t: Transform3D in beds:
		for x: float in ([-0.62, 0.62] if twin else [0.0]):
			if rng.randf() < 0.3 and made.call() < n * 0.2:
				_add(rng, bare.call(), "ghe", PackedVector3Array([t * Vector3(x, 0.385, -0.22)]), t.basis.get_euler().y + PI)
	# Cứu hộ: cứ chừng 70 bước dọc bãi một người, đứng trên cát nhìn ra biển; bãi đông thêm một người đi tuần.
	var step := mini(edge.size(), 70)
	for i in range(step / 2, edge.size(), step):
		var p: Vector2 = edge[i][0] - edge[i][1] * 3.0
		if sand.call(p) and free.call(p, 1.2):
			taken.append(p)
			_add(rng, "cuu_ho", "dung", PackedVector3Array([at.call(p)]), sea_yaw.call(p), Color("f2c522"), 2)
	var patrol: PackedVector3Array = along.call(-4.0, 45.0, SEA + 0.05, 4.0, INF)
	if n >= 100 and patrol.size() > 3:
		_add(rng, "cuu_ho", "di", patrol, 0.0, Color("f2c522"), 2)
	var guard := 0
	while made.call() < n and guard < n * 6:
		guard += 1
		var r := rng.randf()
		if made.call() < n * 0.2 and guard < n: # người bơi, lội, chạy cần đường dài còn trống nên xếp trước
			r = [0.25, 0.25, 0.55, 0.55, 0.62][rng.randi() % 5]
		if r < 0.15: # nhóm đứng dưới nước: nói chuyện, té nước vào nhau
			var c: Vector2 = water.call(0.35, 1.2, 2.2)
			if c == Vector2.INF:
				continue
			taken.append(c)
			var m := 2 + rng.randi() % 3
			var turn := rng.randf() * TAU
			var splash := rng.randf() < 0.55
			for k in m:
				var a := turn + TAU * k / m
				var p := c + Vector2(sin(a), cos(a)) * (1.05 if splash else 0.75)
				var kid := rng.randf() < 0.3 and SEA - float(ground.call(p)) < 0.75
				var clip := "te_nuoc" if splash and rng.randf() < 0.7 else ("dung" if kid or rng.randf() < 0.5 else "noi")
				_add(rng, pick.call(KIDS) if kid else adult.call(), clip, PackedVector3Array([at.call(p)]), a)
		elif r < 0.20: # tung bóng dưới nước nông, 3-4 người
			var c: Vector2 = water.call(0.3, 1.0, 4.0)
			if c == Vector2.INF or _balls.size() > 0 and _balls[-1][0] == beach and rng.randf() < 0.7:
				continue
			taken.append(c)
			var m := 3 + rng.randi() % 2
			var spots := []
			for k in m:
				var a := TAU * k / m + 0.4
				var p := c + Vector2(sin(a), cos(a)) * 2.1
				var deep := SEA - float(ground.call(p))
				if deep > 1.25 or deep < 0.0:
					continue
				taken.append(p)
				spots.append(at.call(p))
				_add(rng, ["nam", "nu", "nam_phao", "nu_phao"][(k + rng.randi() % 2) % 4], "tung_bong", PackedVector3Array([at.call(p)]), a)
			if spots.size() > 1:
				_balls.append([beach, spots, rng.randf()])
		elif r < 0.29: # bơi qua lại song song bờ
			var path: PackedVector3Array = along.call(rng.randf_range(5.0, far_out), rng.randf_range(10.0, 26.0), -60.0, SEA - 1.05, SEA)
			if path.size() < 3:
				continue
			_add(rng, "nam" if rng.randf() < 0.6 else "nu", "boi", path, 0.0)
		elif r < 0.37: # đứng nước chỗ sâu
			var p: Vector2 = water.call(1.25, 60.0, KEEP)
			if p == Vector2.INF:
				continue
			taken.append(p)
			_add(rng, adult.call(), "dap_nuoc", PackedVector3Array([at.call(p, SEA)]), rng.randf() * TAU)
		elif r < 0.46: # trẻ em trong phao tròn, có người lớn đứng cạnh
			var p: Vector2 = water.call(0.8, 1.5, 2.0)
			if p == Vector2.INF:
				continue
			taken.append(p)
			var yaw := rng.randf() * TAU
			_add(rng, pick.call(KIDS), "phao", PackedVector3Array([at.call(p, SEA)]), yaw, Color.TRANSPARENT, -1, 0.72)
			var q := p + Vector2(-sin(yaw), -cos(yaw)) * 1.15
			if SEA - float(ground.call(q)) < 1.3:
				_add(rng, bare.call(), "te_nuoc" if rng.randf() < 0.4 else "dung", PackedVector3Array([at.call(q)]), yaw + PI)
		elif r < 0.51: # người lớn ngả trên phao
			var p: Vector2 = water.call(0.7, 60.0, 2.2)
			if p == Vector2.INF:
				continue
			taken.append(p)
			_add(rng, "nam" if rng.randf() < 0.5 else "nu", "nam_phao", PackedVector3Array([at.call(p, SEA)]), rng.randf() * TAU, Color.TRANSPARENT, -1, 1.12)
		elif r < 0.59: # lội nước dọc bờ
			var path: PackedVector3Array = along.call(rng.randf_range(0.4, 2.5), rng.randf_range(12.0, 40.0), SEA - 0.5, SEA + 0.05, INF)
			if path.size() < 4:
				continue
			_add(rng, bare.call(), "di", path, 0.0)
		elif r < 0.64: # trẻ em chạy theo mép sóng
			var path: PackedVector3Array = along.call(rng.randf_range(-2.0, 0.6), rng.randf_range(10.0, 22.0), SEA - 0.2, 3.0, INF)
			if path.size() < 4:
				continue
			_add(rng, pick.call(KIDS), "chay", path, 0.0)
		elif r < 0.79: # ngồi trên cát ướt nhìn ra biển, một hoặc hai người
			var p: Vector2 = dry.call(0.6, 10.0, KEEP)
			if p == Vector2.INF:
				continue
			taken.append(p)
			var yaw: float = sea_yaw.call(p) + rng.randf_range(-0.35, 0.35)
			_add(rng, bare.call(), "ngoi", PackedVector3Array([at.call(p)]), yaw)
			var q := p + Vector2(cos(yaw), -sin(yaw)) * 1.0
			if rng.randf() < 0.6 and sand.call(q) and ground.call(q) > SEA + 0.08 and free.call(q, 0.95):
				_add(rng, pick.call(KIDS) if rng.randf() < 0.3 else bare.call(), "ngoi", PackedVector3Array([at.call(q)]), yaw + 0.2)
		elif r < 0.86: # nằm khăn phơi nắng
			var p: Vector2 = dry.call(3.0, 18.0, 2.4)
			if p == Vector2.INF:
				continue
			taken.append(p)
			var yaw: float = sea_yaw.call(p) + rng.randf_range(-0.3, 0.3)
			var o: Vector3 = at.call(p)
			var fwd := Vector2(-sin(yaw), -cos(yaw))
			var tilt := atan((float(ground.call(p + fwd * 0.8)) - float(ground.call(p - fwd * 0.8))) / 1.6)
			var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
			_towels.append([Transform3D(basis, o + Vector3.UP * 0.02), TOPS[rng.randi() % TOPS.size()]])
			_add(rng, "nam", "nam", PackedVector3Array([o + Vector3.UP * 0.04]), yaw)
			_folk[-1].tilt = tilt
		elif r < 0.91: # trẻ em đắp cát
			var c: Vector2 = dry.call(1.2, 8.0, 2.4)
			if c == Vector2.INF:
				continue
			taken.append(c)
			_castles.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at.call(c)))
			for k in 1 + rng.randi() % 2:
				var a := rng.randf() * 1.2 + PI * k
				_add(rng, KIDS[k], "xay_cat", PackedVector3Array([at.call(c + Vector2(sin(a), cos(a)) * 0.75)]), a)
		else: # đứng nói chuyện trên cát
			var c: Vector2 = dry.call(1.0, 18.0, 2.2)
			if c == Vector2.INF:
				continue
			taken.append(c)
			var turn := rng.randf() * TAU
			for k in 2:
				var a := turn + PI * k
				_add(rng, bare.call(), "noi" if k == 0 else "dung", PackedVector3Array([at.call(c + Vector2(sin(a), cos(a)) * 0.5)]), a)
	beach_count[beach] = made.call()


## yaw: 0 nhìn về -Z. top trong suốt / pants -1: tự chọn màu. ring > 0: cỡ phao tròn.
static func _add(rng: RandomNumberGenerator, kind: String, clip: String, path: PackedVector3Array, yaw: float, top := Color.TRANSPARENT, pants := -1, ring := 0.0) -> void:
	var c: Color = top if top.a > 0.5 else TOPS[rng.randi() % TOPS.size()]
	c.a = float(pants if pants >= 0 else rng.randi() % 16) / 16.0
	_folk.append({kind = kind, clip = clip, path = path, yaw = yaw, color = c, ring = ring, ring_color = RINGS[rng.randi() % RINGS.size()],
		pace = rng.randf_range(0.85, 1.15), phase = rng.randf(), scale = rng.randf_range(0.95, 1.05), d = rng.randf()})


func build() -> void:
	_info = JSON.parse_string(FileAccess.get_file_as_string("res://data/bathers.json"))
	var raw := FileAccess.get_file_as_bytes("res://data/bathers.u8")
	var mx: Dictionary = _info.matrix
	var bones := ImageTexture.create_from_image(Image.create_from_data(int(mx.width), int(mx.height), false, Image.FORMAT_RGBAF, _cut(raw, mx.data)))
	var total := {}
	for q in _folk:
		total[q.kind] = int(total.get(q.kind, 0)) + 1
	for kind: String in total:
		var sets := []
		var lods := {}
		for part: Array in PARTS:
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/bathers.gdshader")
			mat.set_shader_parameter("atlas", load("res://characters/bather_%s.webp" % kind))
			mat.set_shader_parameter("bones", bones)
			mat.set_shader_parameter("smooth_pose", part[0] == 0)
			mat.set_shader_parameter("pants", PackedColorArray(PANTS))
			if not lods.has(part[0]):
				lods[part[0]] = _mesh(raw, _info.people[kind].lods[part[0]])
			var mmi := _multi("%s_%s" % [kind, part[1]], lods[part[0]], total[kind], mat, true)
			mmi.cast_shadow = part[2]
			sets.append(mmi)
		_meshes[kind] = sets
	for q in _folk:
		var len_ := 0.0
		for i in q.path.size() - 1:
			len_ += q.path[i].distance_to(q.path[i + 1])
		q.len = len_
		q.d = q.d * len_
		q.way = 1.0 if q.phase < 0.5 else -1.0
		q.pos = q.path[0]
		q.walking = len_ > 0.5
		q.rate = 1.0
		q.speed = 0.0
		var native: float = _info.people[q.kind].speed.get(q.clip, 0.0)
		match q.clip:
			"di":
				q.speed = native * q.pace * 0.85
				q.rate = 0.85
			"chay": # trẻ em chạy lon ton: chân chậm lại theo tốc độ
				q.speed = native * q.pace * 0.62
				q.rate = 0.62
			"boi":
				q.speed = 0.75 * q.pace
		q.floats = q.clip in ["boi", "dap_nuoc", "phao", "nam_phao"]
		_people.append(q)
	_folk = []
	_props()


func _multi(title: String, mesh: Mesh, n: int, mat: Material, custom := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = title
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visible = false
	add_child(mmi)
	return mmi


func _paint(rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	return m


## Phao tròn, bóng, khăn trải, lâu đài cát với xô nhựa.
func _props() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.50
	torus.rings = 28
	torus.ring_segments = 12
	var ring := ShaderMaterial.new()
	ring.shader = load("res://shaders/swim_ring.gdshader")
	_rings = _multi("PhaoTron", torus, maxi(1, _people.filter(func(p: Dictionary) -> bool: return p.ring > 0.0).size()), ring)
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.32
	ball.radial_segments = 16
	ball.rings = 8
	var arr := ball.get_mesh_arrays()
	var cols := PackedColorArray()
	for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
		cols.append([Color("e23b3b"), Color("f6f4ee"), Color("2f7fd0"), Color("f3cf3a")][int((atan2(v.z, v.x) / TAU + 0.5) * 7.99) % 4])
	arr[Mesh.ARRAY_COLOR] = cols
	var ball_mesh := ArrayMesh.new()
	ball_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_ball_mm = _multi("BongBien", ball_mesh, maxi(1, _balls.size()), _paint(0.4))
	for i in _balls.size():
		_ball_mm.multimesh.set_instance_color(i, Color.WHITE)
	var towel := PlaneMesh.new()
	towel.size = Vector2(0.95, 2.05)
	_spread("KhanTam", towel, _towels.map(func(e: Array) -> Transform3D: return e[0]), _towels.map(func(e: Array) -> Color: return e[1]), 0.95, 120.0)
	_spread("LauDaiCat", _castle(), _castles, [], 0.95, 90.0)


func _spread(title: String, mesh: Mesh, list: Array, cols: Array, rough: float, reach: float) -> void:
	if list.is_empty():
		return
	var cells := {} # chia theo ô 200 m để bãi ở xa không phải vẽ
	for i in list.size():
		cells.get_or_add(Vector2i((list[i] as Transform3D).origin.x / 200.0, (list[i] as Transform3D).origin.z / 200.0), []).append(i)
	for cell in cells:
		var mmi := _multi("%s_%d_%d" % [title, cell.x, cell.y], mesh, cells[cell].size(), _paint(rough))
		mmi.multimesh.visible_instance_count = -1
		mmi.visibility_range_end = reach + 140.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visible = true
		for k in cells[cell].size():
			mmi.multimesh.set_instance_transform(k, list[cells[cell][k]])
			mmi.multimesh.set_instance_color(k, cols[cells[cell][k]] if not cols.is_empty() else Color.WHITE)


func _castle() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sand := Color("b99b72")
	var put := func(at: Vector3, r0: float, r1: float, h: float, col: Color) -> void:
		var c := CylinderMesh.new()
		c.bottom_radius = r0
		c.top_radius = r1
		c.height = h
		c.radial_segments = 12
		c.rings = 0
		var a := c.get_mesh_arrays()
		for i: int in a[Mesh.ARRAY_INDEX]:
			st.set_color(col)
			st.set_normal(a[Mesh.ARRAY_NORMAL][i])
			st.add_vertex(at + a[Mesh.ARRAY_VERTEX][i] + Vector3.UP * h * 0.5)
	put.call(Vector3(0, -0.05, 0), 0.42, 0.26, 0.17, sand)
	put.call(Vector3(0, 0.1, 0), 0.12, 0.09, 0.2, sand)
	put.call(Vector3(0, 0.3, 0), 0.1, 0.0, 0.1, sand.darkened(0.08))
	for a in 4:
		var u := Vector3(cos(TAU * a / 4.0 + 0.4), 0, sin(TAU * a / 4.0 + 0.4)) * 0.23
		put.call(u + Vector3(0, 0.08, 0), 0.07, 0.055, 0.13, sand)
	put.call(Vector3(0.55, -0.01, 0.2), 0.075, 0.11, 0.2, Color("1fa39a"))
	put.call(Vector3(-0.5, -0.01, 0.35), 0.06, 0.085, 0.15, Color("e0553c"))
	return st.commit()


func _process(delta: float) -> void:
	if _people.is_empty():
		return
	_tick += 1
	_t += delta
	if _tick % 12 == 0 or _eye().distance_squared_to(_last_eye) > 100.0:
		_last_eye = _eye()
		_near.clear()
		for i in _people.size():
			if (_people[i].pos as Vector3).distance_squared_to(_last_eye) < (FAR + 15.0) * (FAR + 15.0):
				_near.append(i)
	_step(delta)


func _step(delta: float) -> void:
	if _near.is_empty() and not _rings.visible and not _ball_mm.visible and _tick % 12:
		return
	var eye := _eye()
	var cam := get_viewport().get_camera_3d()
	var used := {}
	var box := {}
	for kind in _meshes:
		used[kind] = [0, 0, 0, 0, 0]
		box[kind] = [AABB(), AABB(), AABB(), AABB(), AABB()]
	var rings := 0
	var ring_box := AABB()
	var blocker := player.global_position if player and player.visible else Vector3.INF
	var car: Vehicle = (player as Player).riding as Vehicle if player is Player else null
	for i in _near:
		var p := _people[i]
		var clip_name: String = p.clip
		if p.walking:
			var gap: Vector3 = blocker - p.pos
			if gap.length_squared() < PAUSE * PAUSE and gap.dot(Vector3(-sin(p.yaw), 0, -cos(p.yaw))) > 0.0:
				clip_name = "dap_nuoc" if p.floats else "dung"
			else:
				_walk(p, delta)
		if (car or p.has("dodge")) and not p.floats:
			_make_way(p, car, delta)
		var pos: Vector3 = p.pos + p.get("dodge", Vector3.ZERO)
		if p.floats: # nhấp nhô theo sóng
			pos.y += 0.035 * sin(_t * 1.3 + pos.x * 0.35 + pos.z * 0.22)
		var far := pos.distance_to(eye)
		if far > FAR:
			continue
		var lv := 0 if far < RANGES[0] else (1 if far < RANGES[1] else 2)
		var seen := far < 4.0 or (cam != null and (cam.is_position_in_frustum(pos + Vector3.UP * 0.2) or cam.is_position_in_frustum(pos + Vector3.UP * 1.5)))
		if not seen and lv == 2:
			continue
		var basis := Basis(Vector3.UP, p.yaw)
		if p.has("tilt"):
			basis = basis * Basis(Vector3.RIGHT, p.tilt)
		var tr := Transform3D(basis.scaled(Vector3.ONE * p.scale), pos)
		var clip: Array = _info.people[p.kind].clips[clip_name]
		var custom := Color(clip[0], clip[1], p.phase, float(clip[2]) * p.pace * p.rate)
		var around := AABB(pos - Vector3(1.2, 1.7, 1.2), Vector3(2.4, 4.0, 2.4))
		for part in ([lv, 3 + lv] if lv < 2 else [2]):
			if part < 3 and not seen:
				continue
			var mm: MultiMesh = _meshes[p.kind][part].multimesh
			var slot: int = used[p.kind][part]
			used[p.kind][part] = slot + 1
			box[p.kind][part] = around if slot == 0 else (box[p.kind][part] as AABB).merge(around)
			mm.set_instance_transform(slot, tr)
			mm.set_instance_color(slot, p.color)
			mm.set_instance_custom_data(slot, custom)
		if p.ring > 0.0 and seen:
			_rings.multimesh.set_instance_transform(rings, Transform3D(Basis.from_scale(Vector3(p.ring, p.ring * 1.05, p.ring)).rotated(Vector3.UP, p.phase * TAU), pos + Vector3.UP * 0.035))
			_rings.multimesh.set_instance_color(rings, p.ring_color)
			ring_box = around if rings == 0 else ring_box.merge(around)
			rings += 1
	_show(_rings, rings, ring_box)
	for kind in _meshes:
		for part in PARTS.size():
			_show(_meshes[kind][part], used[kind][part], box[kind][part])
	var balls := 0
	var ball_box := AABB()
	for e: Array in _balls:
		var spots: Array = e[1]
		if (spots[0] as Vector3).distance_squared_to(eye) > 110.0 * 110.0:
			continue
		var s := _t / 1.8 + float(e[2]) # mỗi lượt tung 1,8 giây, bằng một vòng động tác
		var k := int(s) % spots.size()
		var a: Vector3 = spots[k]
		var b: Vector3 = spots[(k + 1) % spots.size()]
		var mid := (a + b) * 0.5
		var u := fmod(s, 1.0)
		var at := a.lerp(b, lerpf(0.16, 0.84, u)) + Vector3.UP * (1.95 + 5.2 * u * (1.0 - u))
		_ball_mm.multimesh.set_instance_transform(balls, Transform3D(Basis(Vector3(0.6, 0.0, 0.8), s * 5.0), at))
		var around := AABB(mid - Vector3.ONE * 4.0, Vector3.ONE * 9.0)
		ball_box = around if balls == 0 else ball_box.merge(around)
		balls += 1
	_show(_ball_mm, balls, ball_box)


func _show(mmi: MultiMeshInstance3D, n: int, box: AABB) -> void:
	mmi.visible = n > 0
	if n > 0:
		mmi.multimesh.visible_instance_count = n
		mmi.custom_aabb = box


## Người tắm không vào cuộc đánh nhau (scripts/fight.gd chỉ hỏi nhóm người trong phố).
func wake(_at: Vector3, _reach: float) -> void:
	pass
