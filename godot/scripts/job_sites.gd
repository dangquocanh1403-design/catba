class_name JobSites
extends Node3D
## Chỗ làm việc bằng tay: câu cá và thả lưới ở Bến Bèo, ruộng lúa ở các xã, cột điện hay hỏng. Ca làm, tiền, bằng nghề: scripts/jobs.gd.
## Vị trí do tests/find_job_spots.gd dò trên đất trống, bằng phẳng; ruộng, cột, điểm thu mua đều là TRANG TRÍ, không phải dữ liệu. Giá cá, giá lúa, thời gian lớn: luật chơi tự đặt.

const SEA := -0.25
## Chỗ câu trên cầu tàu Bến Bèo, mặt nhìn ra +x.
const RODS := [Vector3(1176.08, 2.30, -492.79), Vector3(1167.40, 2.30, -466.08), Vector3(1181.61, 2.30, -513.74), Vector3(1157.64, 2.30, -434.49), Vector3(1152.86, 2.30, -421.91)]
const BUYER := Vector3(1164.0, 2.30, -480.0) # điểm thu mua hải sản
const PIER := Vector2(1183.0, -458.0)
const NET_NEAR := 130.0 # m: ra xa bến chừng này mới thả lưới
const NET_FAR := 5000.0
const BASKET := 30.0 # kg
## [tên, kg ít nhất, kg nhiều nhất, đồng mỗi kg, độ hay gặp khi câu, khi thả lưới]
const FISH := [["cá đối", 0.15, 0.4, 23000, 5.0, 3.0], ["cá nục", 0.15, 0.3, 20000, 4.0, 5.0], ["cá bống biển", 0.05, 0.2, 30000, 4.0, 1.0], ["mực ống", 0.15, 0.5, 67000, 1.5, 2.0],
	["ghẹ xanh", 0.2, 0.4, 73000, 0.0, 2.5], ["cá vược", 0.4, 1.2, 47000, 1.0, 1.5], ["cá giò", 0.6, 1.8, 50000, 0.3, 1.0], ["cá song", 0.4, 1.3, 93000, 0.4, 0.6]]

## Ruộng: [xã, tâm và cao độ mặt ruộng, góc xoay độ]. Mỗi ruộng 6 thửa, 3 x 2.
const FIELDS := [["Trân Châu", Vector3(-1861.0, 10.24, -3837.8), 41.5], ["Xuân Đám", Vector3(-5363.6, 4.25, -2521.3), 121.9], ["Hiền Hào", Vector3(-8304.9, 2.20, -5790.2), 205.2],
	["Gia Luận", Vector3(-7884.2, 17.81, -11758.5), 16.6], ["Phù Long", Vector3(-12728.1, 3.96, -8230.9), 183.7],
	# ruộng thêm theo yêu cầu (nối vào cuối, đừng đổi thứ tự vì tệp lưu ghi theo số thứ tự)
	["Trân Châu", Vector3(-1839.5, 8.28, -3969.0), 40.3], ["Xuân Đám", Vector3(-5366.4, 5.95, -2336.5), 40.8], ["Xuân Đám", Vector3(-5329.2, 6.99, -2404.3), 160.9],
	["Xuân Đám", Vector3(-5392.2, 4.05, -2546.8), 169.0], ["Xuân Đám", Vector3(-5414.1, 4.72, -2520.4), 169.5], ["Hiền Hào", Vector3(-8343.3, 1.89, -5784.8), -32.8],
	["Hiền Hào", Vector3(-8325.7, 2.09, -5823.4), -31.1], ["Hiền Hào", Vector3(-8289.8, 2.23, -5825.8), 204.4], ["Hiền Hào", Vector3(-8262.7, 2.61, -5855.6), 206.7],
	["Hiền Hào", Vector3(-8399.0, 7.70, -5689.6), -35.1], ["Gia Luận", Vector3(-7852.3, 17.76, -11776.7), 17.1], ["Gia Luận", Vector3(-7997.4, 17.09, -11738.0), 37.4],
	["Gia Luận", Vector3(-7943.1, 17.37, -11747.2), 25.6], ["Gia Luận", Vector3(-8060.3, 17.69, -11693.4), 14.1], ["Gia Luận", Vector3(-8280.4, 23.50, -11474.4), 61.3],
	["Phù Long", Vector3(-12582.6, 3.92, -8340.4), 3.7], ["Phù Long", Vector3(-12956.1, 3.69, -8381.1), -82.1]]
const HALF := Vector2(14.0, 9.0)
const GROW := 600.0 # giây chơi từ lúc cấy tới lúc chín (10 phút)
const RICE := 42000 # tiền mỗi thửa
const RICH := 14000 # thêm nếu đã bón phân
const SEED := 6000 # tiền mạ mỗi thửa
## Trạng thái thửa: 0 đất hoang, 1 đã cày, 2 đang lớn, 3 đã bón phân; chín khi đủ GROW.

## Cột điện: [chân cột, góc xoay độ]
const POLES := [[Vector3(38.39, 1.97, 487.88), -67.0], [Vector3(-113.57, 4.44, 27.26), 30.0], [Vector3(-377.46, 26.14, -582.85), -36.0], [Vector3(-436.54, 10.68, -871.47), -83.0], [Vector3(77.39, 32.58, -385.80), -4.0],
	[Vector3(-1868.11, 10.80, -3769.40), -152.0], [Vector3(-776.45, 2.88, -382.17), 103.0], [Vector3(-771.15, 2.73, -935.16), 149.0], [Vector3(-1663.62, 5.20, -1251.73), 34.0], [Vector3(-7020.78, 19.34, -12222.95), -13.0],
	[Vector3(-6185.60, 36.12, -7324.61), -147.0], [Vector3(-13923.29, 3.12, -9791.97), 48.0]]
const FIX := [["cắt cầu dao ở tủ điện", "Đang cắt cầu dao", 2.5, "day_keo"], ["đeo găng, dùng sào cách điện nối lại dây", "Đang nối dây", 6.0, "day_cai"], ["kiểm tra rồi đóng điện", "Đang đóng điện", 2.5, "ui_xong"]]

var jobs: Jobs
var main: Node
var player: Player
var basket: Array = [] # [tên, kg, tiền]
var plots: Array = [] # ruộng -> 6 x [trạng thái, giây đã lớn]
var _work := {} # việc đang làm: {text, left, total, act, at}
var _line := "" # "" không câu, "cho" đợi cá, "can" cá cắn, "luoi" đang thả lưới
var _wait := 0.0
var _spot := Vector3.ZERO
var _last_net := Vector2.INF
var _plants: Array = [] # ruộng -> 6 x [MeshInstance3D đất, MultiMeshInstance3D lúa]
var _mats := {}
var _lamps: Array[MeshInstance3D] = []
var _broken := -1
var _step := 0
var _spark: CPUParticles3D
var _loose: MeshInstance3D
var _rod: Node3D
var _bob: MeshInstance3D
var _string: MeshInstance3D
var _arm: ArmPose
var _hand: BoneAttachment3D
var _draw := 0.0


func setup(root: Node) -> void:
	main = root
	player = root.player
	for f in FIELDS:
		var six := []
		for i in 6:
			six.append([0, 0.0])
		plots.append(six)
	for i in FIELDS.size():
		_make_field(i)
	for p: Array in POLES:
		_make_pole(p[0], p[1])
	_make_buyer()
	_make_rod()


## Chỗ làm trên bản đồ lớn, bản đồ điện thoại.
static func places() -> Array:
	var out := [{"id": "ben-cau-ca", "name": "Chỗ câu cá Bến Bèo", "game": [RODS[0].x, -RODS[0].z], "y": RODS[0].y}, {"id": "thu-mua-ca", "name": "Điểm thu mua hải sản Bến Bèo", "game": [BUYER.x, -BUYER.z], "y": BUYER.y}]
	out.append(JobCentre.place())
	for i in 5: # mỗi xã một dấu, các ruộng khác nằm gần đó
		out.append({"id": "ruong-%d" % i, "name": "Ruộng lúa xã %s" % FIELDS[i][0], "game": [FIELDS[i][1].x, -FIELDS[i][1].z], "y": FIELDS[i][1].y})
	return out


# ---------- lưu ----------
func pack() -> Dictionary:
	return {"basket": basket, "plots": plots}


func unpack(d: Variant) -> void:
	if not d is Dictionary:
		return
	if d.get("basket") is Array:
		for f: Variant in d.basket:
			if f is Array and f.size() == 3 and f[0] is String and Wallet._whole(f[1]) and Wallet._whole(f[2]) and f[1] <= 2.0 and f[2] <= 600000:
				if weight() + float(f[1]) <= BASKET:
					basket.append([f[0], float(f[1]), int(f[2])])
	if d.get("plots") is Array and d.plots.size() <= FIELDS.size():
		for i in d.plots.size():
			for k in 6:
				if d.plots[i] is Array and d.plots[i].size() == 6 and d.plots[i][k] is Array and d.plots[i][k].size() == 2:
					plots[i][k] = [clampi(int(d.plots[i][k][0]), 0, 3), clampf(float(d.plots[i][k][1]), 0.0, GROW)]
			_dress_field(i)


# ---------- dựng hình ----------
func _mat(hue: Color, rough := 0.9, glow := 0.0) -> StandardMaterial3D:
	var key := "%s%.1f%.1f" % [hue.to_html(), rough, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = hue
		m.roughness = rough
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = hue
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]


func _piece(on: Node3D, mesh: Mesh, at: Vector3, mat: Material, far := 260.0, turn := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = far
	on.add_child(mi)
	mi.position = at
	mi.rotation = turn
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _rod_mesh(top: float, low: float, high: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = low
	c.height = high
	c.radial_segments = sides
	c.rings = 1
	return c


func _solid(on: Node3D, size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	on.add_child(b)
	b.position = at


func _sign(on: Node3D, text: String, at: Vector3, high: float, hue: Color, turn := 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = high / 46.0
	l.modulate = hue
	l.outline_size = 0
	l.double_sided = false
	l.visibility_range_end = 60.0
	on.add_child(l)
	l.position = at
	l.rotation.y = turn


func _make_field(i: int) -> void:
	var n := Node3D.new()
	n.name = "Ruong_%d" % i
	add_child(n)
	n.position = FIELDS[i][1]
	n.rotation.y = deg_to_rad(FIELDS[i][2])
	var mud := _mat(Color("5b4630"))
	var bank := _mat(Color("6f7f3c"))
	_piece(n, _box(Vector3(HALF.x * 2.0, 1.2, HALF.y * 2.0)), Vector3(0, -0.6, 0), mud)
	_solid(n, Vector3(HALF.x * 2.0, 1.2, HALF.y * 2.0), Vector3(0, -0.6, 0))
	for z: float in [-HALF.y, 0.0, HALF.y]: # bờ ruộng
		_piece(n, _box(Vector3(HALF.x * 2.0 + 0.7, 1.4, 0.7)), Vector3(0, -0.56, z), bank)
	for x: float in [-HALF.x, -HALF.x / 3.0, HALF.x / 3.0, HALF.x]:
		_piece(n, _box(Vector3(0.7, 1.4, HALF.y * 2.0)), Vector3(x, -0.57, 0), bank)
	_piece(n, _rod_mesh(0.04, 0.05, 2.0), Vector3(-HALF.x - 0.6, 0.9, HALF.y + 0.4), _mat(Color("8a6a45")))
	_piece(n, _box(Vector3(1.7, 0.6, 0.05)), Vector3(-HALF.x - 0.6, 1.75, HALF.y + 0.44), _mat(Color("2f6b3a")))
	_sign(n, "RUỘNG LÚA\nXÃ %s" % str(FIELDS[i][0]).to_upper(), Vector3(-HALF.x - 0.6, 1.75, HALF.y + 0.475), 0.15, Color.WHITE)
	var tuft := _tuft()
	var rows := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 50 + i
	for k in 6:
		var at := plot_at(k)
		var soil := _piece(n, _box(Vector3(HALF.x * 2.0 / 3.0 - 0.7, 0.05, HALF.y - 0.7)), at + Vector3.UP * 0.02, mud)
		soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tuft
		mm.instance_count = 24 * 22
		for a in 24:
			for b in 22:
				var p := Vector3((a + 0.5) / 24.0 - 0.5, 0, (b + 0.5) / 22.0 - 0.5) * Vector3(8.3, 0, 8.0) + Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
				mm.set_instance_transform(a * 22 + b, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.15)), p))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 150.0
		n.add_child(mmi)
		mmi.position = at + Vector3.UP * 0.04
		rows.append([soil, mmi])
	_plants.append(rows)
	_dress_field(i)


static func plot_at(k: int) -> Vector3:
	return Vector3((k % 3 - 1) * HALF.x * 2.0 / 3.0, 0, (-0.5 if k < 3 else 0.5) * HALF.y)


## Khóm lúa cao 1 m: bảy lá mảnh tỏa ra, ngọn cong; đổi cỡ và màu theo tuổi.
static func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var out := Vector3(cos(TAU * i / 7.0), 0, sin(TAU * i / 7.0))
		var side := out.cross(Vector3.UP) * 0.022
		var mid := out * 0.10 + Vector3.UP * (0.62 + 0.05 * (i % 3))
		var tip := out * 0.27 + Vector3.UP * (0.93 - 0.05 * (i % 2))
		for v: Array in [[-side, 0.45], [side, 0.45], [mid + side, 0.8], [-side, 0.45], [mid + side, 0.8], [mid - side, 0.8], [mid - side, 0.8], [mid + side, 0.8], [tip, 1.0]]:
			st.set_color(Color(v[1], v[1], v[1]))
			st.set_normal((Vector3.UP * 2.0 + out).normalized())
			st.add_vertex(v[0])
	return st.commit()


func _dress_field(i: int) -> void:
	for k in 6:
		_dress_plot(i, k)


func _dress_plot(i: int, k: int) -> void:
	var s: Array = plots[i][k]
	var age := clampf(float(s[1]) / GROW, 0.0, 1.0)
	var row: Array = _plants[i][k]
	(row[0] as MeshInstance3D).material_override = _mat(Color("77803f")) if s[0] == 0 else _mat(Color("4a3826"), 0.35) if s[0] == 1 else _mat(Color("4d4a33"), 0.25)
	var mmi: MultiMeshInstance3D = row[1]
	mmi.visible = s[0] >= 2
	var high := lerpf(0.25, 0.95, minf(age * 1.4, 1.0))
	mmi.scale = Vector3(1, high, 1)
	var green := Color("7fb83a").lerp(Color("4f8f2c"), minf(age * 2.0, 1.0))
	var m := mmi.material_override as StandardMaterial3D
	if m == null:
		m = StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.85
		mmi.material_override = m
	m.albedo_color = green.lerp(Color("e0b445"), smoothstep(0.7, 1.0, age))


func _make_pole(at: Vector3, turn: float) -> void:
	var n := Node3D.new()
	n.name = "CotDien_%d" % _lamps.size()
	add_child(n)
	n.position = at
	n.rotation.y = deg_to_rad(turn)
	var stone := _mat(Color("a9a7a0"))
	var steel := _mat(Color("7b8286"), 0.5)
	_piece(n, _rod_mesh(0.10, 0.17, 8.4, 12), Vector3(0, 4.2, 0), stone)
	_piece(n, _box(Vector3(0.6, 0.3, 0.6)), Vector3(0, 0.05, 0), stone, 120.0)
	_piece(n, _box(Vector3(1.9, 0.09, 0.09)), Vector3(0, 7.7, 0), steel)
	for x: float in [-0.85, -0.35, 0.35, 0.85]:
		_piece(n, _rod_mesh(0.035, 0.05, 0.16, 8), Vector3(x, 7.83, 0), _mat(Color("7a3b25"), 0.3), 90.0)
	_piece(n, _rod_mesh(0.03, 0.03, 1.9, 6), Vector3(0.85, 6.95, 0), steel, 160.0, Vector3(0, 0, deg_to_rad(-72.0)))
	_lamps.append(_piece(n, _box(Vector3(0.55, 0.09, 0.22)), Vector3(1.9, 7.25, 0), _mat(Color("fff2cf"), 0.4, 1.2)))
	_piece(n, _box(Vector3(0.42, 0.62, 0.24)), Vector3(0, 1.35, 0.27), _mat(Color("c9ced0"), 0.5), 140.0) # tủ điện
	_piece(n, _box(Vector3(0.2, 0.2, 0.01)), Vector3(0, 1.42, 0.395), _mat(Color("f2c51d")), 60.0)
	_sign(n, "⚡" if ThemeDB.fallback_font.has_char("⚡".unicode_at(0)) else "!", Vector3(0, 1.42, 0.402), 0.13, Color("1d1f22"))
	_piece(n, _rod_mesh(0.02, 0.02, 6.2, 6), Vector3(0, 4.7, 0.17), _mat(Color("1d1f22")), 90.0)
	_solid(n, Vector3(0.36, 8.4, 0.42), Vector3(0, 4.2, 0.06))


func _make_buyer() -> void:
	var n := Node3D.new()
	n.name = "ThuMuaCa"
	add_child(n)
	n.position = BUYER
	n.rotation.y = deg_to_rad(-90.0)
	_piece(n, _box(Vector3(1.5, 0.06, 0.7)), Vector3(0, 0.78, 0), _mat(Color("b9bec2"), 0.35), 90.0)
	for x: float in [-0.68, 0.68]:
		for z: float in [-0.28, 0.28]:
			_piece(n, _rod_mesh(0.02, 0.02, 0.76, 6), Vector3(x, 0.38, z), _mat(Color("7b8286"), 0.5), 60.0)
	_piece(n, _box(Vector3(0.4, 0.12, 0.34)), Vector3(-0.45, 0.87, 0), _mat(Color("2f6fb0"), 0.4), 60.0) # cân
	_piece(n, _box(Vector3(0.58, 0.34, 0.4)), Vector3(0.35, 0.98, 0), _mat(Color("f2f4f4")), 60.0) # thùng xốp
	_piece(n, _box(Vector3(1.4, 0.36, 0.04)), Vector3(0, 2.0, -0.3), _mat(Color("0f5f78")), 90.0)
	for x: float in [-0.65, 0.65]:
		_piece(n, _rod_mesh(0.02, 0.02, 1.4, 6), Vector3(x, 1.5, -0.33), _mat(Color("7b8286"), 0.5), 60.0)
	_sign(n, "THU MUA HẢI SẢN", Vector3(0, 2.0, -0.275), 0.11, Color.WHITE)
	_sign(n, "THU MUA HẢI SẢN", Vector3(0, 2.0, -0.325), 0.11, Color.WHITE, PI)
	_solid(n, Vector3(1.5, 1.0, 0.7), Vector3(0, 0.5, 0))


func _make_rod() -> void:
	_rod = Node3D.new()
	_rod.top_level = true
	_rod.visible = false
	player.add_child(_rod)
	_piece(_rod, _rod_mesh(0.004, 0.014, 2.6, 6), Vector3(0, 1.1, 0), _mat(Color("2b2f33"), 0.4))
	_piece(_rod, _rod_mesh(0.03, 0.03, 0.05, 8), Vector3(0, 0.12, 0.04), _mat(Color("9d1c37"), 0.4))
	var ball := SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.12
	_bob = _piece(self, ball, Vector3.ZERO, _mat(Color("e0392f"), 0.4))
	_bob.visible = false
	_string = _piece(self, _rod_mesh(0.003, 0.003, 1.0, 4), Vector3.ZERO, _mat(Color("e8eef0")))
	_string.visible = false
	var sk: Skeleton3D = player.find_children("*", "Skeleton3D", true, false)[0]
	_arm = ArmPose.new()
	sk.add_child(_arm)
	_hand = BoneAttachment3D.new()
	sk.add_child(_hand)
	_hand.bone_name = "hand_r"
	_spark = CPUParticles3D.new()
	_spark.amount = 26
	_spark.lifetime = 0.7
	_spark.explosiveness = 0.6
	_spark.direction = Vector3.DOWN
	_spark.spread = 60.0
	_spark.initial_velocity_min = 1.0
	_spark.initial_velocity_max = 3.5
	_spark.mesh = _box(Vector3(0.03, 0.03, 0.03))
	_spark.material_override = _mat(Color("ffe08a"), 0.5, 6.0)
	_spark.emitting = false
	add_child(_spark)
	_loose = _piece(self, _rod_mesh(0.018, 0.018, 2.4, 6), Vector3.ZERO, _mat(Color("1d1f22")))
	_loose.visible = false


# ---------- việc cần vài giây ----------
func _do(text: String, seconds: float, sound: String, low: bool, act: Callable) -> void:
	_work = {"text": text, "left": seconds, "total": seconds, "act": act, "at": player.global_position, "low": low}
	Sounds.play(sound, "HanhDong", 0.7)
	if low:
		player._set_low(true)


func _stop_work() -> void:
	if _work.get("low", false):
		player.stand_up()
	_work = {}


func _process(delta: float) -> void:
	for i in FIELDS.size():
		for k in 6:
			var s: Array = plots[i][k]
			if s[0] >= 2 and s[1] < GROW:
				s[1] = minf(s[1] + delta, GROW)
	_draw -= delta
	if _draw < 0.0:
		_draw = 2.0
		for i in FIELDS.size():
			if player.global_position.distance_to(FIELDS[i][1]) < 200.0:
				_dress_field(i)
	if not _work.is_empty():
		if not jobs._on_foot() or player.global_position.distance_to(_work.at) > 0.9:
			_stop_work()
			main.hud.say("Bạn đã bỏ dở việc", 2.0)
		else:
			_work.left -= delta
			if _work.left <= 0.0:
				var act: Callable = _work.act
				_stop_work()
				act.call()
	_fish_step(delta)


# ---------- cá ----------
func weight() -> float:
	var sum := 0.0
	for f: Array in basket:
		sum += f[1]
	return sum


func worth() -> int:
	var sum := 0
	for f: Array in basket:
		sum += f[2]
	return sum


func _catch(net: bool) -> Array:
	var total := 0.0
	for f: Array in FISH:
		total += f[5 if net else 4]
	var pick := randf() * total
	for f: Array in FISH:
		pick -= f[5 if net else 4]
		if pick <= 0.0 and f[5 if net else 4] > 0.0:
			var kg := snappedf(randf_range(f[1], f[2]), 0.05)
			return [f[0], kg, maxi(roundi(kg * f[3] / 1000.0), 1) * 1000]
	return ["cá đối", 0.2, 5000]


func _rod_spot() -> Vector3:
	if jobs._on_foot():
		for r: Vector3 in RODS:
			if r.distance_to(player.global_position) < 2.6:
				return r
	return Vector3.INF


func _net_ok() -> String:
	var b := player.riding as Boat
	var at := Vector2(b.global_position.x, b.global_position.z)
	var far := at.distance_to(PIER)
	if far < NET_NEAR or far > NET_FAR:
		return "ra xa bến" if far < NET_NEAR else "xa quá"
	if _last_net != Vector2.INF and at.distance_to(_last_net) < 90.0:
		return "cho moi"
	return "" if absf(b.speed) < 2.0 else "nhanh"


func _fish_step(delta: float) -> void:
	var rod := _line in ["cho", "can"]
	if rod and (not jobs._on_foot() or player.global_position.distance_to(_spot) > 1.2):
		_line = ""
		rod = false
	if _line == "luoi" and (not player.riding is Boat or Vector2(player.global_position.x, player.global_position.z).distance_to(_last_net) > 70.0):
		_line = ""
		main.hud.say("Thuyền đi quá xa, lưới bị tuột hết cá", 3.0)
	if _line != "":
		_wait -= delta
		if _line == "cho" and _wait <= 0.0:
			_line = "can"
			_wait = 1.5
			Sounds.play("nuoc_1", "HanhDong", 0.9)
		elif _line == "can" and _wait <= 0.0:
			_line = "cho"
			_wait = randf_range(12.0, 28.0)
			main.hud.say("Hụt rồi, cá nhả mồi", 1.5)
	_arm.target = Vector3(-0.16, 1.15, 0.42)
	_arm.weight = move_toward(_arm.weight, 1.0 if rod else 0.0, delta * 4.0)
	_rod.visible = _arm.weight > 0.4
	_bob.visible = rod
	_string.visible = rod
	if rod:
		player._body.rotation.y = lerp_angle(player._body.rotation.y, -PI * 0.5 - player.rotation.y, 1.0 - exp(-delta * 9.0))
		_rod.global_transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(-52.0)), _hand.global_position)
		var tip := _rod.global_transform * Vector3(0, 2.4, 0)
		var t := Time.get_ticks_msec() / 1000.0
		_bob.global_position = Vector3(_spot.x + 5.0, SEA + 0.03 * sin(t * 2.0) - (0.14 + 0.08 * sin(t * 24.0) if _line == "can" else 0.0), _spot.z)
		var d := _bob.global_position - tip
		_string.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1)), tip + d * 0.5)


func _fish_tip() -> String:
	var g := Keys.text("nhat_do")
	if _line == "cho":
		return "Đang câu, đợi cá cắn…   %s: thu cần" % g
	if _line == "can":
		return "CÁ CẮN! Bấm %s ngay" % g
	if _line == "luoi":
		return "Lưới đang dưới nước, đợi %d giây" % ceili(_wait) if _wait > 0.0 else "%s: kéo lưới lên" % g
	if player.riding is Boat:
		match _net_ok():
			"":
				return "%s: thả lưới đánh cá (giỏ %.1f/%d kg)" % [g, weight(), int(BASKET)]
			"cho moi":
				return "Chỗ này vừa đánh xong, chạy thuyền ra chỗ khác rồi thả lưới"
		return ""
	if _rod_spot() != Vector3.INF:
		return "%s: câu cá (giỏ %.1f/%d kg)" % [g, weight(), int(BASKET)]
	if jobs._on_foot() and player.global_position.distance_to(BUYER) < 2.6:
		return "%s: bán %.1f kg hải sản, %s" % [g, weight(), Wallet.vnd(worth())] if not basket.is_empty() else "Điểm thu mua hải sản: câu hoặc đánh lưới rồi đem cá tới đây"
	return ""


func _fish_take() -> bool:
	if _line == "cho":
		_line = ""
		return true
	if _line == "can":
		_line = ""
		_keep([_catch(false)])
		return true
	if _line == "luoi":
		if _wait <= 0.0:
			_line = ""
			var all := []
			for i in randi_range(2, 5):
				all.append(_catch(true))
			_keep(all)
		return true
	if player.riding is Boat:
		if _net_ok() == "" and not _allowed("danh_ca"):
			return true
		if _net_ok() != "" or _full():
			return _net_ok() == ""
		_line = "luoi"
		_wait = 60.0
		_last_net = Vector2(player.global_position.x, player.global_position.z)
		Sounds.play("nuoc_3", "HanhDong", 0.9)
		return true
	var r := _rod_spot()
	if r != Vector3.INF:
		if _allowed("danh_ca") and not _full():
			_spot = player.global_position
			_line = "cho"
			_wait = randf_range(12.0, 28.0)
			Sounds.play("vung_tay", "HanhDong", 0.8)
		return true
	if jobs._on_foot() and player.global_position.distance_to(BUYER) < 2.6 and not basket.is_empty():
		var sum := worth()
		main.hud.say("Bán %.1f kg hải sản được %s" % [weight(), Wallet.vnd(sum)], 4.0)
		basket.clear()
		jobs.pay("danh_ca", sum)
		return true
	return false


func _allowed(job: String) -> bool:
	if jobs.joined.has(job):
		return true
	main.hud.say("Đăng ký nghề này ở %s trước đã" % JobCentre.NAME, 4.0)
	return false


func _full() -> bool:
	if weight() > BASKET - 2.0:
		main.hud.say("Giỏ cá đầy rồi, đem tới điểm thu mua ở Bến Bèo", 3.0)
		return true
	return false


func _keep(all: Array) -> void:
	var words := PackedStringArray()
	for f: Array in all:
		basket.append(f)
		words.append("%s %s kg" % [f[0], ("%.2f" % f[1]).replace(".", ",")])
	Sounds.play("nuoc_2", "HanhDong", 0.9)
	main.hud.say("Được " + ", ".join(words), 4.0)


# ---------- lúa ----------
## [ruộng, thửa] đang đứng, [] nếu ở ngoài ruộng.
func _plot() -> Array:
	if not jobs._on_foot():
		return []
	for i in FIELDS.size():
		var o: Vector3 = FIELDS[i][1]
		if o.distance_to(player.global_position) > 20.0:
			continue
		var p: Vector3 = (player.global_position - o) * Basis(Vector3.UP, deg_to_rad(FIELDS[i][2]))
		if absf(p.x) < HALF.x and absf(p.z) < HALF.y and absf(p.y) < 1.5:
			return [i, clampi(floori((p.x + HALF.x) / (HALF.x * 2.0 / 3.0)), 0, 2) + (3 if p.z > 0.0 else 0)]
	return []


func _farm_tip() -> String:
	var at := _plot()
	if at.is_empty():
		return ""
	var s: Array = plots[at[0]][at[1]]
	var g := Keys.text("nhat_do")
	match int(s[0]):
		0:
			return g + ": cày thửa ruộng này"
		1:
			return "%s: cấy lúa (tiền mạ %s)" % [g, Wallet.vnd(SEED)]
	if s[1] >= GROW:
		return "%s: gặt lúa, bán được %s" % [g, Wallet.vnd(RICE + (RICH if s[0] == 3 else 0))]
	var left := "Lúa đang lớn, còn %d phút" % ceili((GROW - s[1]) / 60.0)
	return left if s[0] == 3 else "%s: bón phân (thêm %s lúc gặt)   %s" % [g, Wallet.vnd(RICH), left]


func _farm_take() -> bool:
	var at := _plot()
	if at.is_empty():
		return false
	if not _allowed("trong_lua"):
		return true
	var s: Array = plots[at[0]][at[1]]
	var to := func(state: int) -> void:
		s[0] = state
		_dress_plot(at[0], at[1])
	match int(s[0]):
		0:
			_do("Đang cày đất", 3.5, "chan_co_3", false, to.bind(1))
		1:
			if not Wallet.me.can_pay(SEED):
				Wallet.me.pay(SEED, "Mạ lúa")
				return true
			_do("Đang cấy lúa", 4.0, "nuoc_1", true, func() -> void:
				if Wallet.me.pay(SEED, "Mạ lúa"):
					s[1] = 0.0
					to.call(2))
		_:
			if s[1] >= GROW:
				var sum := RICE + (RICH if s[0] == 3 else 0)
				_do("Đang gặt lúa", 4.0, "chan_co_1", true, func() -> void:
					s[1] = 0.0
					to.call(0)
					jobs.pay("trong_lua", sum)
					main.hud.say("Thương lái mua lúa tại ruộng: %s" % Wallet.vnd(sum), 3.0))
			elif s[0] == 2:
				_do("Đang bón phân", 2.5, "chan_co_2", false, to.bind(3))
	return true


# ---------- cột điện ----------
func pick_pole(from: Vector2) -> int:
	var near := range(POLES.size())
	near.sort_custom(func(a: int, b: int) -> bool: return Vector2(POLES[a][0].x, POLES[a][0].z).distance_to(from) < Vector2(POLES[b][0].x, POLES[b][0].z).distance_to(from))
	return near[randi_range(1, 4)] # không lặp lại đúng cột đang đứng cạnh


## Cột thứ i bị hỏng, -1 là không cột nào.
func break_pole(i: int) -> void:
	if _broken >= 0:
		_lamps[_broken].material_override = _mat(Color("fff2cf"), 0.4, 1.2)
	_broken = i
	_step = 0
	_spark.emitting = i >= 0
	_loose.visible = i >= 0
	if i >= 0:
		_lamps[i].material_override = _mat(Color("3a3d40"))
		var b := Basis(Vector3.UP, deg_to_rad(POLES[i][1]))
		_spark.global_position = POLES[i][0] + Vector3.UP * 7.7 + b.x * 0.85
		_loose.global_transform = Transform3D(b * Basis(Vector3.BACK, deg_to_rad(16.0)), POLES[i][0] + Vector3.UP * 6.6 + b.x * 1.15)


func _at_pole() -> bool:
	return _broken >= 0 and jobs._on_foot() and player.global_position.distance_to(POLES[_broken][0]) < 2.8


func _fix_take() -> bool:
	if not _at_pole():
		return false
	var f: Array = FIX[_step]
	_do(f[1], f[2], f[3], false, func() -> void:
		_step += 1
		if _step == 1:
			_spark.emitting = false
		elif _step == 2:
			_loose.visible = false
		else:
			break_pole(-1)
			jobs._finish())
	return true


# ---------- chung ----------
func prompt() -> String:
	if not _work.is_empty():
		var n := clampi(int(10.0 * (1.0 - _work.left / _work.total)), 0, 10)
		return "%s  %d %%" % [_work.text, n * 10]
	var fish := _fish_tip()
	if fish != "":
		return fish
	var farm := _farm_tip()
	if farm != "":
		return farm
	return "%s: %s (bước %d/3)" % [Keys.text("nhat_do"), FIX[_step][0], _step + 1] if _at_pole() else ""


func take() -> bool:
	return not _work.is_empty() or _fish_take() or _farm_take() or _fix_take()
