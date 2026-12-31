class_name LanHa
extends CaiVieng
## Vịnh Lan Hạ: làng bè, nhà hàng nổi, tàu neo, Đảo Khỉ (Cát Dứa), Ba Trái Đào, hang Sáng Tối, bến Việt Hải, bãi Nam Cát, khu nghỉ, trại giống.
## Mặt đất và rừng ở lan_ha_ground.gd. Vị trí bè (từng ô 5 m), nhà nổi, tàu, cầu, đường, nhà trên bờ: đo trên ảnh Esri z17-18 và OSM
## (tools/lan_ha/*.py -> data/lan_ha.json). Hình dáng, màu: theo ảnh chụp công khai (Google Maps, vinwonders, sunparadiseland, mia.vn...), chỉ để xem.
## ESTIMATED: mọi cao độ, chiều cao nhà và tàu, bên trong hang, phao cập bến. TRANG TRÍ: người, kayak, đồ trên bè, biển chữ, phao tiêu.

const SEA_Y := -0.25
const CELL := 5.0
const DECK_Y := 0.27 # m: mặt bè, cao hơn nước khoảng nửa mét
const THATCH := Color("9a815c")
const CREAM_WALL := Color("e6d9b4")
const TEAK := Color("7a5638")
const ROOFS := [Color("b5573c"), Color("3f6fa8"), Color("a9b0b3")]
const PAINTS := [Color("3f8f78"), Color("c9783a"), Color("5f8f4a"), Color("7c5b3f"), Color("4d86a6")]

var bay := {}
var palm: Array = [] # [lưới cọ gần, lưới cọ xa]
var karst: ShaderMaterial
var _cruisers: Array = [] # tàu chạy theo luồng: [nút, đường, dài, vị trí, chiều]
var _body: StaticBody3D


static func load_bay() -> Dictionary:
	if not FileAccess.file_exists("res://data/lan_ha.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/lan_ha.json"))


func raise_bay(leaf_mat: Material, noise: Texture2D, car_mat: Material) -> void:
	bay = load_bay()
	if bay.is_empty() or terrain.bay == null:
		return
	_rng.seed = 2026
	_mats = materials(noise)
	_mats["thatch"] = Pbr.surface(Pbr.L_BARK, 0.7, 0.9, 0.95, true)
	_mats["karst"] = karst
	night_mats = [_mats.bulb]
	_body = StaticBody3D.new()
	_body.name = "LanHaVaCham"
	add_child(_body)
	_rafts()
	_ships()
	_part("DaoKhi", _monkey_island, 1500.0)
	_part("CatDua2", _second_beach, 1500.0)
	_part("NamCat", _nam_cat, 1500.0)
	_part("SandyBeach", _sandy_resort, 1500.0)
	_part("VietHai", _viet_hai, 2200.0)
	_part("TraiGiong", _hatchery, 1800.0)
	for t: Dictionary in bay.tunnels:
		_part("HangSangToi", _cave.bind(t), 900.0)
	for l: Dictionary in bay.landings:
		_part("Cap_" + str(l.id), _landing.bind(l), 1300.0)
	_part("DaTang", _boulders, 1200.0)
	_trails()
	_things(leaf_mat, car_mat)
	_buoys()
	_folk()
	_night()
	_walks()


# ---------- nguyên mẫu ----------

## Lưới nhiều bản sao: mọi khối vẽ vào vật liệu "_" (màu theo đỉnh), đèn vào "bulb".
func _model(make: Callable) -> ArrayMesh:
	_st["_"] = SurfaceTool.new()
	_st["_"].begin(Mesh.PRIMITIVE_TRIANGLES)
	_st["bulb"] = SurfaceTool.new()
	_st["bulb"].begin(Mesh.PRIMITIVE_TRIANGLES)
	_xf = Transform3D.IDENTITY
	make.call()
	var mesh := ArrayMesh.new()
	for k: String in ["_", "bulb"]:
		_st[k].index()
		var had := mesh.get_surface_count()
		_st[k].commit(mesh)
		if mesh.get_surface_count() > had:
			mesh.surface_set_material(had, _mats.trim if k == "_" else _mats.bulb)
	_st.clear()
	_hit = PackedVector3Array()
	return mesh


func _b(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color) -> void:
	_box3("_", Vector3(x0, y0, z0), Vector3(x1, y1, z1), col)


func _hitbox(t: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = t
	_body.add_child(col)


## Một ô bè 5 m: khung gỗ đi được quanh lồng lưới, phao phuy xanh bên dưới. `solid`: lát ván kín.
func _cage(solid: bool) -> void:
	var wood := Color("8a7050")
	for s: float in [-1.0, 1.0]:
		for q in 2:
			var o := s * (2.42 - 0.34 * q)
			var c := wood.darkened(0.12 * q + 0.06 * float(s > 0.0))
			_b(-2.5, 2.5, 0.40, 0.50, o - 0.15, o + 0.15, c)
			_b(o - 0.15, o + 0.15, 0.36, 0.46, -2.5, 2.5, c.darkened(0.08))
		for x: float in [-1.35, 1.35]:
			for along: bool in [true, false]:
				var a := Vector3(x - 0.45, 0.12, s * 2.2) if along else Vector3(s * 2.2, 0.12, x - 0.45)
				var b := Vector3(x + 0.45, 0.12, s * 2.2) if along else Vector3(s * 2.2, 0.12, x + 0.45)
				_tube(a, b, 0.29, 0.29, Color("2f5f9c") if fposmod(x + s, 2.0) > 0.5 else Color("37648f"), "_", 7)
	if solid:
		for k in 9:
			var z := -2.0 + 0.5 * k
			_b(-2.1, 2.1, 0.41, 0.49, z - 0.235, z + 0.235, wood.lightened(0.05 * float(k % 3)).darkened(0.07 * float((k * 5) % 4)))
	else: # miệng lồng: nước sẫm sau lưới, đặt cao hơn đỉnh sóng
		_quad("_", Vector3(-2.1, 0.27, -2.1), Vector3(2.1, 0.27, -2.1), Vector3(2.1, 0.27, 2.1), Vector3(-2.1, 0.27, 2.1), Vector3.UP, Color("1b2f2b"))
		for k in 5:
			var t := -1.6 + 0.8 * k
			_b(-2.1, 2.1, 0.275, 0.29, t - 0.015, t + 0.015, Color("44594f"))
			_b(t - 0.015, t + 0.015, 0.275, 0.29, -2.1, 2.1, Color("44594f"))


func _cage_far(solid: bool) -> void:
	var wood := Color("7d674b")
	if solid:
		_b(-2.5, 2.5, 0.05, 0.48, -2.5, 2.5, wood)
		return
	for s: float in [-1.0, 1.0]:
		_quad("_", Vector3(-2.5, 0.46, s * 2.5), Vector3(2.5, 0.46, s * 2.5), Vector3(2.5, 0.46, s * 1.95), Vector3(-2.5, 0.46, s * 1.95), Vector3.UP, wood)
		_quad("_", Vector3(s * 2.5, 0.46, -2.5), Vector3(s * 2.5, 0.46, 2.5), Vector3(s * 1.95, 0.46, 2.5), Vector3(s * 1.95, 0.46, -2.5), Vector3.UP, wood)
	_quad("_", Vector3(-2.1, 0.27, -2.1), Vector3(2.1, 0.27, -2.1), Vector3(2.1, 0.27, 2.1), Vector3(-2.1, 0.27, 2.1), Vector3.UP, Color("1b2f2b"))


## Mái tôn hai mái sóng dọc theo hướng dốc, sống mái theo trục x.
func _tin_roof(x0: float, x1: float, half: float, y: float, rise: float, col: Color, ribs := true) -> void:
	for s: float in [-1.0, 1.0]:
		var n := Vector3(0, half, s * rise).normalized()
		var a := Vector3(x0, y, s * half)
		var b := Vector3(x1, y, s * half)
		var up := Vector3(0, rise, -s * half)
		_quad("_", a, b, b + up, a + up, n, col)
		_quad("_", a - n * 0.05, b - n * 0.05, b + up - n * 0.05, a + up - n * 0.05, -n, col.darkened(0.45))
		if ribs:
			var k := maxi(4, int((x1 - x0) / 0.42))
			for i in k:
				var x := lerpf(x0 + 0.1, x1 - 0.1, (i + 0.5) / k)
				var e := Vector3(0.05, 0, 0)
				var g := Vector3(x, y, s * half) + n * 0.045
				_quad("_", g - e, g + e, g + e + up, g - e + up, n, col.lightened(0.10) if i % 2 else col.darkened(0.14))
	_b(x0, x1, y + rise - 0.03, y + rise + 0.06, -0.12, 0.12, col.darkened(0.2))
	for x: float in [x0 + 0.25, x1 - 0.25]:
		_tri("_", Vector3(x, y, -half + 0.2), Vector3(x, y, half - 0.2), Vector3(x, y + rise - 0.05, 0), Vector3(signf(x - (x0 + x1) * 0.5), 0, 0), col.darkened(0.35))


## Nhà bè nhỏ của chủ lồng cá (ảnh làng bè Cái Bèo): vách ván sơn, hiên trước, phuy nước, dây phơi.
func _raft_house(roof: Color, paint: Color) -> void:
	_b(-2.1, 2.1, 0.0, 0.06, -2.1, 2.1, Color("8b7355"))
	var h := 2.35
	for side: Array in [[-1.95, 1.95, -1.85, -1.79], [-1.95, 1.95, 0.85, 0.91], [-1.95, -1.89, -1.85, 0.9], [1.89, 1.95, -1.85, 0.9]]:
		_b(side[0], side[1], 0.05, h, side[2], side[3], paint)
	for k in 13: # nẹp ván dọc
		var x := -1.9 + 0.316 * k
		_b(x - 0.018, x + 0.018, 0.05, h, 0.905, 0.925, paint.darkened(0.28))
		_b(x - 0.018, x + 0.018, 0.05, h, -1.865, -1.845, paint.darkened(0.28))
	_b(-0.45, 0.45, 0.06, 1.95, 0.90, 0.94, Color("22201d")) # cửa mở
	_b(-0.52, -0.45, 0.06, 2.0, 0.90, 0.97, paint.lightened(0.35))
	_b(0.45, 0.52, 0.06, 2.0, 0.90, 0.97, paint.lightened(0.35))
	for x: float in [-1.25, 1.25]:
		_b(x - 0.38, x + 0.38, 0.95, 1.7, 0.90, 0.935, Color("27343a"))
		_b(x - 0.42, x + 0.42, 0.9, 0.96, 0.90, 0.98, paint.lightened(0.35))
		_b(x - 0.42, x + 0.42, 1.7, 1.76, 0.90, 0.98, paint.lightened(0.35))
		_b(signf(x) * 1.945, signf(x) * 1.975, 0.95, 1.7, -0.9, -0.1, Color("27343a"))
	_xf = Transform3D(Basis(), Vector3(0, 0, -0.45))
	_tin_roof(-2.35, 2.35, 1.95, h, 0.95, roof)
	_xf = Transform3D.IDENTITY
	for x: float in [-1.95, 0.0, 1.95]: # hiên
		_b(x - 0.04, x + 0.04, 0.05, 2.15, 1.98, 2.06, Color("6b5138"))
	var e := Vector3(0, -0.28, 1.1)
	_quad("_", Vector3(-2.3, 2.42, 1.2), Vector3(2.3, 2.42, 1.2), Vector3(2.3, 2.42, 1.2) + e, Vector3(-2.3, 2.42, 1.2) + e, Vector3(0, 1, 0.25).normalized(), roof.darkened(0.1))
	_quad("_", Vector3(-2.3, 2.38, 1.2), Vector3(2.3, 2.38, 1.2), Vector3(2.3, 2.38, 1.2) + e, Vector3(-2.3, 2.38, 1.2) + e, Vector3.DOWN, roof.darkened(0.5))
	for k in 3: # phuy nước ngọt, thùng xốp
		_tube(Vector3(-1.75 + 0.62 * k, 0.05, -2.08), Vector3(-1.75 + 0.62 * k, 0.92, -2.08), 0.27, 0.27, [Color("2c62a8"), Color("2f6fb0"), Color("d8dcd6")][k], "_", 9)
	_b(1.3, 1.85, 0.06, 0.42, 1.35, 1.75, Color("e9ece8"))
	_b(0.75, 1.2, 0.06, 0.36, 1.4, 1.75, Color("c8553a"))
	for k in 5: # áo quần phơi
		_b(-1.7 + 0.32 * k, -1.46 + 0.32 * k, 1.25, 1.85, 1.95, 1.97, [Color("d9d2c2"), Color("b04a4a"), Color("3f67a0"), Color("e0b94a"), Color("6a9a70")][k])
	_b(-0.12, 0.12, 1.98, 2.08, 1.62, 1.70, Color("4a4a4a"))
	_box3("bulb", Vector3(-0.06, 1.88, 1.6), Vector3(0.06, 1.98, 1.72), Color("ffe0a0"))


func _house_far(roof: Color, paint: Color) -> void:
	_b(-1.95, 1.95, 0.0, 2.35, -1.85, 0.9, paint)
	_b(-0.45, 0.45, 0.06, 1.95, 0.88, 0.94, Color("22201d"))
	_xf = Transform3D(Basis(), Vector3(0, 0, -0.45))
	_tin_roof(-2.35, 2.35, 1.95, 2.35, 0.95, roof, false)
	_xf = Transform3D.IDENTITY
	_b(-2.3, 2.3, 2.12, 2.2, 1.0, 2.3, roof.darkened(0.12))


## Nhà hàng nổi: sàn gỗ, cột, mái lớn, bàn ghế, bể hải sản (khung thiết kế 14,4 x 9,6 m).
func _raft_hall(roof: Color) -> void:
	_b(-7.2, 7.2, 0.0, 0.07, -4.8, 4.8, Color("93765a"))
	for x: float in [-6.6, -3.3, 0.0, 3.3, 6.6]:
		for z: float in [-4.3, 4.3]:
			_b(x - 0.09, x + 0.09, 0.05, 2.95, z - 0.09, z + 0.09, Color("f0efe9"))
	_tin_roof(-7.5, 7.5, 5.2, 2.9, 1.9, roof)
	for z: float in [-4.35, 4.35]:
		for y: float in [0.5, 0.95]:
			_b(-6.6, 6.6, y, y + 0.05, z - 0.03, z + 0.03, Color("e9e6da"))
	_b(-7.0, -5.0, 0.06, 2.8, -4.2, 1.2, Color("dfe4e2")) # bếp, quầy
	_b(-5.0, -4.96, 1.0, 1.9, -3.6, 0.6, Color("26343b"))
	for k in 3: # bể hải sản kính
		_b(-4.4 + 1.5 * k, -3.1 + 1.5 * k, 0.06, 0.95, -4.1, -3.4, Color("4f8f96"))
	for i in 3:
		for j in 2:
			var x := -2.6 + 3.2 * i
			var z := -1.6 + 3.2 * j
			_b(x - 0.95, x + 0.95, 0.72, 0.78, z - 0.45, z + 0.45, Color("e8e2d0"))
			_b(x - 0.06, x + 0.06, 0.06, 0.72, z - 0.06, z + 0.06, Color("4a4038"))
			for q: float in [-0.6, 0.0, 0.6]:
				for s: float in [-1.0, 1.0]:
					_b(x + q - 0.2, x + q + 0.2, 0.42, 0.47, z + s * 0.78 - 0.2, z + s * 0.78 + 0.2, Color("b23a30"))
					_b(x + q - 0.2, x + q + 0.2, 0.47, 0.88, z + s * 0.98 - 0.02, z + s * 0.98 + 0.02, Color("b23a30"))
					_b(x + q - 0.03, x + q + 0.03, 0.06, 0.42, z + s * 0.78 - 0.03, z + s * 0.78 + 0.03, Color("8a2c25"))
			_box3("bulb", Vector3(x - 0.09, 2.4, z - 0.09), Vector3(x + 0.09, 2.55, z + 0.09), Color("ffe2a8"))


# ---------- tàu ----------

func _deck_plan(st: Array, y: float, col: Color) -> void:
	for i in st.size() - 1:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		_quad("_", Vector3(a[0], a[3] if is_inf(y) else y, -a[1]), Vector3(b[0], b[3] if is_inf(y) else y, -b[1]), Vector3(b[0], b[3] if is_inf(y) else y, b[1]), Vector3(a[0], a[3] if is_inf(y) else y, a[1]), Vector3.UP, col)


func _rail_line(x0: float, x1: float, z: float, y: float, col: Color, gap := 1.4) -> void:
	for h: float in [0.5, 0.95]:
		_b(x0, x1, y + h, y + h + 0.04, z - 0.02, z + 0.02, col)
	var n := maxi(1, int((x1 - x0) / gap))
	for k in n + 1:
		var x := lerpf(x0, x1, float(k) / n)
		_b(x - 0.02, x + 0.02, y, y + 0.97, z - 0.02, z + 0.02, col)


## Du thuyền ngủ đêm vỏ trắng viền xanh ngọc, bốn tầng, cầu trượt nước (kiểu tàu 5 sao trên vịnh, ảnh du thuyền 2025). Dài thiết kế 40 m.
func _cruise(fine: bool) -> void:
	var white := Color("f0f1ee")
	var teal := Color("23808a")
	var st := [[-20.0, 3.9, 3.2, 2.1, -1.2], [-16.0, 4.4, 3.8, 2.0, -1.5], [8.0, 4.4, 3.6, 2.1, -1.5], [14.0, 3.4, 2.0, 2.5, -1.4], [18.0, 1.7, 0.7, 3.0, -0.8], [20.6, 0.15, 0.05, 3.5, 0.6]]
	_hull(st, white, teal, 0.55, "_")
	_deck_plan(st, INF, Color("b89568"))
	var glass := Color("1d2c33")
	var tiers := [[-18.6, 11.5, 4.1, 2.1], [-17.6, 9.5, 4.0, 4.75], [-16.6, 6.8, 3.8, 7.4]]
	for t in 3:
		var q: Array = tiers[t]
		var y: float = q[3]
		_b(q[0], q[1], y, y + 2.5, -q[2] + 0.75, q[2] - 0.75, white)
		_b(q[0] - 0.8, q[1] + 1.4, y + 2.5, y + 2.66, -q[2] - 0.12, q[2] + 0.12, white)
		_b(q[0] - 0.8, q[1] + 1.4, y + 2.5, y + 2.58, -q[2] - 0.15, q[2] + 0.15, teal)
		var n := int((q[1] - q[0]) / 3.3)
		for s: float in [-1.0, 1.0]:
			for k in n:
				var x := lerpf(q[0], q[1], (k + 0.5) / n)
				_b(x - 1.25, x + 1.25, y + 0.25, y + 2.2, minf(s * (q[2] - 0.78), s * (q[2] - 0.72)), maxf(s * (q[2] - 0.78), s * (q[2] - 0.72)), glass)
				if fine:
					_b(x - 0.04, x + 0.04, y + 0.25, y + 2.2, minf(s * (q[2] - 0.74), s * (q[2] - 0.69)), maxf(s * (q[2] - 0.74), s * (q[2] - 0.69)), white)
					_b(x + 1.55, x + 1.65, y, y + 2.5, minf(s * (q[2] - 0.8), s * q[2]), maxf(s * (q[2] - 0.8), s * q[2]), white)
			if fine:
				_rail_line(q[0], q[1], s * (q[2] - 0.05), y, Color("d8dcdc"), 1.7)
			else:
				_b(q[0], q[1], y + 0.1, y + 0.95, s * q[2] - 0.03, s * q[2] + 0.03, Color("cfd6d6"))
		_b(q[1], q[1] + 0.05, y + 0.6, y + 2.1, -q[2] + 1.2, q[2] - 1.2, glass)
	var top := 10.06
	_b(3.4, 7.6, top, top + 2.2, -2.2, 2.2, white) # buồng lái
	_b(7.55, 7.68, top + 0.9, top + 1.9, -1.9, 1.9, glass)
	_b(2.9, 8.3, top + 2.2, top + 2.35, -2.5, 2.5, teal)
	_b(-15.8, -6.0, top + 2.5, top + 2.62, -3.2, 3.2, Color("e4dcc6")) # giàn che ghế nằm
	for x: float in [-15.4, -10.9, -6.4]:
		for z: float in [-3.0, 3.0]:
			_b(x - 0.06, x + 0.06, top, top + 2.5, z - 0.06, z + 0.06, white)
	if fine:
		for k in 8:
			_b(-15.0 + 1.1 * k, -14.35 + 1.1 * k, top + 0.25, top + 0.38, 0.6, 2.5, Color("efe9da"))
		_rail_line(-16.6, 3.0, -3.7, top, Color("d8dcdc"), 1.8)
		_rail_line(-16.6, 3.0, 3.7, top, Color("d8dcdc"), 1.8)
		for k in 6:
			_box3("bulb", Vector3(-14.0 + 4.0 * k, 4.5, -3.2), Vector3(-13.8 + 4.0 * k, 4.6, 3.2), Color("ffe6b8"))
	var pts := [Vector3(-16.4, top + 0.6, -3.0), Vector3(-18.6, top - 1.4, -3.6), Vector3(-20.4, 6.0, -3.0), Vector3(-21.6, 3.4, -2.2), Vector3(-22.6, 1.2, -2.0)] # cầu trượt nước
	for k in pts.size() - 1:
		_tube(pts[k], pts[k + 1], 0.42, 0.42, Color("2f8fc4"), "_", 8, false)
	_tube(Vector3(5.4, top + 2.3, 0), Vector3(5.4, top + 5.0, 0), 0.07, 0.04, white, "_", 6)
	_quad("_", Vector3(-19.9, 5.6, 0), Vector3(-21.3, 5.5, 0.1), Vector3(-21.3, 4.6, 0.1), Vector3(-19.9, 4.7, 0), Vector3(0, 0, 1), Color("c9271f"))
	_quad("_", Vector3(-19.9, 5.6, -0.01), Vector3(-21.3, 5.5, 0.09), Vector3(-21.3, 4.6, 0.09), Vector3(-19.9, 4.7, -0.01), Vector3(0, 0, -1), Color("c9271f"))


## Tàu thăm vịnh ban ngày hai tầng: vỏ trắng, tầng trên mui che xanh, ghế nhựa. Dài thiết kế 22 m.
func _day_boat(fine: bool) -> void:
	var white := Color("eceeea")
	var st := [[-11.0, 2.3, 1.9, 1.35, -0.7], [-6.0, 2.7, 2.2, 1.3, -0.9], [4.0, 2.7, 2.0, 1.4, -0.9], [8.0, 1.8, 0.9, 1.75, -0.6], [10.4, 0.6, 0.2, 2.15, 0.1], [11.2, 0.08, 0.04, 2.35, 0.9]]
	_hull(st, white, Color("a8442f"), 0.30, "_")
	_hull([[-11.02, 2.32, 2.28, 1.12, 0.92], [-6.0, 2.73, 2.68, 1.10, 0.90], [4.0, 2.73, 2.66, 1.18, 0.98], [8.0, 1.82, 1.72, 1.5, 1.3], [10.4, 0.62, 0.55, 1.92, 1.72]], Color("2f6fae"), Color("2f6fae"), 0.0, "_")
	_deck_plan(st, INF, Color("a78457"))
	_b(-9.6, 5.2, 1.35, 3.5, -2.15, 2.15, white)
	for s: float in [-1.0, 1.0]:
		for k in 8:
			var x := -8.7 + 1.8 * k
			_b(x - 0.7, x + 0.7, 2.05, 3.05, minf(s * 2.14, s * 2.19), maxf(s * 2.14, s * 2.19), Color("20323a"))
	_b(5.15, 5.25, 2.0, 3.1, -1.8, 1.8, Color("20323a"))
	_b(-10.6, 6.4, 3.5, 3.62, -2.65, 2.65, Color("d9d3c2"))
	_b(1.6, 5.0, 3.62, 5.5, -1.5, 1.5, white)
	_b(4.95, 5.06, 4.4, 5.25, -1.3, 1.3, Color("20323a"))
	_b(-10.2, 5.8, 5.55, 5.68, -2.6, 2.6, Color("2f74b4"))
	_b(-10.2, 5.8, 5.5, 5.56, -2.55, 2.55, Color("e9eae6"))
	for k in 6:
		var x := -9.8 + 2.9 * k
		for z: float in [-2.45, 2.45]:
			_b(x - 0.05, x + 0.05, 3.6, 5.55, z - 0.05, z + 0.05, white)
	for z: float in [-2.5, 2.5]:
		if fine:
			_rail_line(-10.2, 5.8, z, 3.62, Color("dfe2df"), 1.6)
		else:
			_b(-10.2, 5.8, 3.7, 4.55, z - 0.02, z + 0.02, Color("cfd4d2"))
	if fine:
		for i in 6:
			for z: float in [-1.6, -0.8, 0.8, 1.6]:
				_b(-9.0 + 1.6 * i, -8.55 + 1.6 * i, 4.0, 4.06, z - 0.22, z + 0.22, Color("2e65a8"))
				_b(-9.04 + 1.6 * i, -8.99 + 1.6 * i, 4.06, 4.5, z - 0.22, z + 0.22, Color("2e65a8"))
		for k in 7:
			_box3("bulb", Vector3(-8.0 + 2.0 * k, 5.38, -0.08), Vector3(-7.8 + 2.0 * k, 5.48, 0.08), Color("ffe6b8"))
	_tube(Vector3(-10.4, 3.6, 0), Vector3(-10.4, 6.6, 0), 0.035, 0.025, white, "_", 5)
	for s: float in [0.0, 1.0]:
		_quad("_", Vector3(-10.42, 6.5, -0.01 * s), Vector3(-11.5, 6.42, 0.08 - 0.01 * s), Vector3(-11.5, 5.75, 0.08 - 0.01 * s), Vector3(-10.42, 5.83, -0.01 * s), Vector3(0, 0, 1.0 - 2.0 * s), Color("c9271f"))


## Tàu cá vỏ gỗ sơn xanh dương, viền đỏ, cabin sau (ảnh bến Cái Bèo). Dài thiết kế 15 m.
func _fisher(fine: bool) -> void:
	var blue := Color("2f66a0")
	var st := [[-7.4, 1.5, 1.1, 1.35, -0.4], [-4.0, 1.95, 1.5, 1.1, -0.6], [2.5, 1.95, 1.4, 1.15, -0.6], [5.5, 1.3, 0.7, 1.6, -0.3], [7.0, 0.5, 0.15, 2.05, 0.3], [7.7, 0.07, 0.04, 2.3, 0.9]]
	_hull(st, blue, Color("8f3b2c"), 0.22, "_")
	_hull([[-7.42, 1.55, 1.5, 1.42, 1.26], [-4.0, 2.0, 1.95, 1.17, 1.02], [2.5, 2.0, 1.95, 1.22, 1.07], [5.5, 1.35, 1.28, 1.67, 1.52], [7.0, 0.54, 0.47, 2.12, 1.97]], Color("c23c2b"), Color("c23c2b"), 0.0, "_")
	_deck_plan(st, INF, Color("8d6f4e"))
	_b(-6.4, -2.6, 1.2, 3.1, -1.25, 1.25, Color("3d8a72"))
	_b(-6.8, -2.1, 3.1, 3.2, -1.5, 1.5, Color("b9beb9"))
	_b(-2.62, -2.55, 2.1, 2.85, -1.0, 1.0, Color("21323a"))
	for s: float in [-1.0, 1.0]:
		_b(-5.8, -3.4, 2.1, 2.8, minf(s * 1.24, s * 1.29), maxf(s * 1.24, s * 1.29), Color("21323a"))
	_tube(Vector3(-1.4, 1.1, 0), Vector3(-1.4, 5.6, 0), 0.08, 0.05, Color("8a7050"), "_", 6)
	_tube(Vector3(-1.4, 4.6, 0), Vector3(3.4, 3.4, 0), 0.05, 0.04, Color("8a7050"), "_", 5)
	if fine:
		for k in 5:
			_b(-0.6 + 0.8 * k, -0.05 + 0.8 * k, 1.12, 1.5, -0.9 + 0.4 * (k % 3), -0.4 + 0.4 * (k % 3), [Color("d9dcd8"), Color("2e6fb0"), Color("c8553a"), Color("4f8f5a"), Color("e0c060")][k])
		_xf = Transform3D(Basis(), Vector3(3.2, 1.3, 0))
		for k in 3: # đống lưới
			_tube(Vector3(-0.3 + 0.35 * k, -0.15, -0.5), Vector3(-0.2 + 0.3 * k, 0.25, 0.3), 0.55, 0.2, Color("3f6a5a").lightened(0.06 * k), "_", 7)
		_xf = Transform3D.IDENTITY
		_box3("bulb", Vector3(-1.5, 5.5, -0.1), Vector3(-1.3, 5.7, 0.1), Color("fff0c8"))


func _launch(_fine: bool) -> void:
	var white := Color("eef0ec")
	var st := [[-4.5, 1.15, 0.95, 0.85, -0.3], [0.5, 1.25, 0.9, 0.9, -0.35], [2.8, 0.95, 0.4, 1.1, -0.15], [4.0, 0.4, 0.1, 1.3, 0.2], [4.6, 0.05, 0.03, 1.42, 0.7]]
	_hull(st, white, Color("2a6aa6"), 0.28, "_")
	_deck_plan(st, 0.55, Color("c9c4b4"))
	for k in 3:
		_b(-3.4 + 1.3 * k, -2.9 + 1.3 * k, 0.55, 0.92, -0.95, 0.95, Color("30506e"))
	_b(-3.9, 1.4, 2.15, 2.22, -1.15, 1.15, Color("2f74b4"))
	for x: float in [-3.7, -1.2, 1.2]:
		for z: float in [-1.05, 1.05]:
			_b(x - 0.03, x + 0.03, 0.85, 2.15, z - 0.03, z + 0.03, Color("d7dadb"))
	_b(1.3, 1.36, 0.9, 1.7, -0.95, 0.95, Color("49646e"))
	_b(-5.0, -4.5, 0.2, 1.35, -0.22, 0.22, Color("26292c"))


func _ships() -> void:
	var made := [[_model(_cruise.bind(true)), _model(_cruise.bind(false)), 40.0], [_model(_day_boat.bind(true)), _model(_day_boat.bind(false)), 22.0], [_model(_fisher.bind(true)), _model(_fisher.bind(false)), 15.0], [_model(_launch.bind(true)), _model(_launch.bind(true)), 9.2]]
	var lists := [[], [], [], []]
	for s: Array in bay.ships:
		var l := float(s[3])
		var kind := 0 if l > 29.0 else 1 if l > 15.5 and int(s[5]) > 105 else 2 if l > 10.0 else 3
		var a := deg_to_rad(float(s[2])) + (PI if fposmod(float(s[0]) * 7.3 + float(s[1]) * 3.1, 2.0) > 1.0 else 0.0)
		var t := _stand(Vector2(s[0], -float(s[1])), Vector2(cos(a), -sin(a)), SEA_Y)
		var k := clampf(l / float(made[kind][2]), 0.72, 1.45)
		t.basis = t.basis.scaled_local(Vector3.ONE * k)
		lists[kind].append(t)
		_hitbox(Transform3D(t.basis.orthonormalized(), t.origin + Vector3.UP * 1.0), Vector3(l * 0.96, 8.0, [9.0, 5.6, 4.0, 2.5][kind] * k))
	for q in 4:
		_multi("Tau%d" % q, made[q][0], lists[q], 480.0, 0.0, 420.0)
		_multi("TauXa%d" % q, made[q][1], lists[q], 480.0, 420.0, 5200.0 if q < 2 else 2600.0, false)
	# vài tàu thăm vịnh chạy theo luồng
	for r in bay.routes.size():
		var line := _line(bay.routes[r].points)
		var length := 0.0
		for i in line.size() - 1:
			length += line[i].distance_to(line[i + 1])
		if length < 1200.0:
			continue
		for n in 1 if r in [0, 3] else 2:
			var node := Node3D.new()
			node.name = "TauChay_%d_%d" % [r, n]
			for part in 2:
				var mi := MeshInstance3D.new()
				mi.mesh = made[1 if (r + n) % 3 else 0][part]
				mi.visibility_range_begin = 0.0 if part == 0 else 380.0
				mi.visibility_range_end = 380.0 if part == 0 else 5200.0
				node.add_child(mi)
			add_child(node)
			_cruisers.append([node, line, length, length * (0.3 + 0.45 * n), 1.0 if n % 2 == 0 else -1.0])
	_move(0.0)


func _process(delta: float) -> void:
	_move(delta)


## Tàu chạy tới lui theo luồng, lệch phải 14 m; dừng khi có người chơi chắn phía trước.
func _move(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for c: Array in _cruisers:
		var line: PackedVector2Array = c[1]
		var node: Node3D = c[0]
		if cam != null and delta > 0.0:
			var to := cam.global_position - node.position
			if to.length() < 38.0 and to.dot(node.basis.x) > 0.0:
				continue
		c[3] += delta * 4.2 * c[4]
		if c[3] < 60.0 or c[3] > float(c[2]) - 60.0:
			c[4] = 1.0 if c[3] < 60.0 else -1.0
		var run: float = clampf(c[3], 1.0, float(c[2]) - 1.0)
		var i := 0
		while i < line.size() - 2 and run > line[i].distance_to(line[i + 1]):
			run -= line[i].distance_to(line[i + 1])
			i += 1
		var len := line[i].distance_to(line[i + 1])
		var d := (line[i + 1] - line[i]) / maxf(len, 0.01)
		# rẽ mềm quanh góc
		var near := clampf(run / 30.0, 0.0, 1.0)
		if near < 1.0 and i > 0:
			d = d.lerp((line[i] - line[i - 1]).normalized(), 0.5 - 0.5 * near).normalized()
		elif len - run < 30.0 and i < line.size() - 2:
			d = d.lerp((line[i + 2] - line[i + 1]).normalized(), 0.5 - 0.5 * clampf((len - run) / 30.0, 0.0, 1.0)).normalized()
		d *= float(c[4])
		var p := line[i].lerp(line[i + 1], run / maxf(len, 0.01)) + Vector2(-d.y, d.x) * 14.0
		node.transform = _stand(p, d, SEA_Y)


# ---------- bè ----------

func _rafts() -> void:
	var cage := [_model(_cage.bind(false)), _model(_cage.bind(true))]
	var cage_far := [_model(_cage_far.bind(false)), _model(_cage_far.bind(true))]
	var cells := [[], []]
	var homes := {}
	var halls := {}
	for r: Dictionary in bay.rafts:
		var a := deg_to_rad(float(r.a))
		var base := _stand(_g(r.at), Vector2(cos(a), -sin(a)), SEA_Y)
		var rows := {}
		for c: Array in r.cells:
			# trục v của tools là (-sin, cos) game = -z của khung này
			cells[int(c[2])].append(base * Transform3D(Basis(), Vector3(c[0] * CELL, 0, -c[1] * CELL)))
			if not rows.has(int(c[1])):
				rows[int(c[1])] = []
			rows[int(c[1])].append(int(c[0]))
		for j: int in rows: # va chạm: gộp các ô liền nhau trong hàng
			var xs: Array = rows[j]
			xs.sort()
			var from: int = xs[0]
			for k in xs.size():
				if k == xs.size() - 1 or xs[k + 1] != xs[k] + 1:
					_hitbox(base * Transform3D(Basis(), Vector3((from + xs[k]) * 0.5 * CELL, -2.75, -j * CELL)), Vector3((xs[k] - from + 1) * CELL, 6.5, CELL))
					if k < xs.size() - 1:
						from = xs[k + 1]
		for h: Array in r.houses:
			var turn: bool = h[3] > h[2]
			var l: float = maxf(h[2], h[3])
			var w: float = minf(h[2], h[3])
			var t := base * Transform3D(Basis(Vector3.UP, (PI * 0.5 if turn else 0.0) + (PI if _rng.randf() < 0.5 else 0.0)), Vector3(h[0] * CELL, 0.5, -h[1] * CELL))
			var size := Vector3(l * CELL * 0.92, 5.0, w * CELL * 0.92)
			if l * w < 5.0:
				_hitbox(Transform3D(t.basis, t.origin + Vector3.UP * 0.8), Vector3(size.x * 0.86, 3.2, size.z * 0.62))
			var roof: int = clampi(int(h[4]) - 2, 0, 2)
			if l * w >= 5.0:
				t.basis = t.basis * Basis.from_scale(Vector3(l * CELL / 14.4, 1.12, w * CELL / 9.6))
				if not halls.has(roof):
					halls[roof] = []
				halls[roof].append(t)
			else:
				t.basis = t.basis * Basis.from_scale(Vector3(l * CELL / 4.7, 1.0 + 0.12 * (l - 1.0), w * CELL / 4.7))
				var key := roof * 10 + _rng.randi() % PAINTS.size()
				if not homes.has(key):
					homes[key] = []
				homes[key].append(t)
	for s in 2:
		_multi("Long%d" % s, cage[s], cells[s], 240.0, 0.0, 190.0, false)
		_multi("LongXa%d" % s, cage_far[s], cells[s], 480.0, 190.0, 2600.0, false)
	for key: int in homes:
		var roof: Color = ROOFS[key / 10]
		_multi("NhaBe%d" % key, _model(_raft_house.bind(roof, PAINTS[key % 10])), homes[key], 480.0, 0.0, 330.0)
		_multi("NhaBeXa%d" % key, _model(_house_far.bind(roof, PAINTS[key % 10])), homes[key], 960.0, 330.0, 3200.0, false)
	for key: int in halls:
		_multi("NhaHangNoi%d" % key, _model(_raft_hall.bind(ROOFS[key])), halls[key], 480.0, 0.0, 2600.0)


# ---------- nhà trên bờ ----------

## Mái lá hai lớp bốn phía, mép xơ (chòi, nhà hàng mái cọ trên Đảo Khỉ).
func _thatch(l: float, w: float, y: float, h: float, over := 0.7) -> void:
	for layer in 2:
		var k := 1.0 - 0.42 * layer
		var x := (l * 0.5 + over) * k if layer == 0 else (l * 0.5 + over) - (w * 0.5 + over) * 0.42
		var z := (w * 0.5 + over) * k
		var y0 := y + (h * 0.42 + 0.14) * layer
		var y1 := y + h
		var r := maxf((l - w) * 0.5, 0.15)
		var col := THATCH.lightened(0.05 * layer)
		for s: float in [-1.0, 1.0]:
			_quad("thatch", Vector3(-x, y0, s * z), Vector3(x, y0, s * z), Vector3(r, y1, 0), Vector3(-r, y1, 0), Vector3(0, z, s * (y1 - y0)).normalized(), col)
			_tri("thatch", Vector3(s * x, y0, -z), Vector3(s * x, y0, z), Vector3(s * r, y1, 0), Vector3(s * (y1 - y0), x - r, 0).normalized(), col.darkened(0.06))
			var n := int(x * 2.0 / 0.34)
			for q in n: # mép lá xơ
				var a := -x + 0.34 * q
				var d := 0.16 + 0.16 * fposmod(q * 0.618 + layer * 0.3, 1.0)
				_tri("thatch", Vector3(a, y0 + 0.03, s * z), Vector3(a + 0.36, y0 + 0.03, s * z), Vector3(a + 0.18, y0 - d, s * (z + 0.05)), Vector3(0, 0.2, s).normalized(), col.darkened(0.12 * float(q % 3)))
			n = int(z * 2.0 / 0.34)
			for q in n:
				var a := -z + 0.34 * q
				var d := 0.16 + 0.16 * fposmod(q * 0.618, 1.0)
				_tri("thatch", Vector3(s * x, y0 + 0.03, a), Vector3(s * x, y0 + 0.03, a + 0.36), Vector3(s * (x + 0.05), y0 - d, a + 0.18), Vector3(s, 0.2, 0).normalized(), col.darkened(0.12 * float(q % 3)))
	_box3("thatch", Vector3(-maxf((l - w) * 0.5, 0.3), y + h - 0.12, -0.2), Vector3(maxf((l - w) * 0.5, 0.3), y + h + 0.14, 0.2), THATCH.darkened(0.2))


## Bungalow mái lá: nền kê, vách gỗ, hiên có lan can quay ra +z. Tâm p (game), hướng ra `front` (game).
func _bungalow(p: Array, front: Array, l: float, w: float, style := 0) -> void:
	var f := Vector2(front[0], -float(front[1])).normalized()
	var c := _g(p)
	var y := -INF
	for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2.ZERO]:
		var side := Vector2(f.y, -f.x)
		y = maxf(y, terrain.height_at((c + side * l * q.x + f * w * q.y).x, (c + side * l * q.x + f * w * q.y).y))
	y += 0.35
	_xf = Transform3D(Basis(Vector3(f.y, 0, -f.x), Vector3.UP, Vector3(f.x, 0, f.y)), _v(c, y))
	var hl := l * 0.5
	var hw := w * 0.5
	var wall := [Color("a5794c"), CREAM_WALL, Color("8c6a48")][style] as Color
	_box3("stonework", Vector3(-hl, -2.4, -hw), Vector3(hl, -0.08, hw), Color("9b978c"), true)
	_box3("wood", Vector3(-hl, -0.08, -hw), Vector3(hl, 0.0, hw), TEAK)
	_solid(Vector3(-hl, 0, -hw), Vector3(hl, 0, -hw), Vector3(hl, 0, hw), Vector3(-hl, 0, hw))
	var front_z := hw - 1.7
	_box3("wall" if style == 1 else "wood", Vector3(-hl + 0.3, 0, -hw + 0.3), Vector3(hl - 0.3, 2.6, front_z), wall, true)
	_box3("glass", Vector3(-0.95, 0.05, front_z), Vector3(0.95, 2.1, front_z + 0.05), Color("26343a"))
	_box3("trim", Vector3(-1.05, 0.0, front_z), Vector3(-0.95, 2.2, front_z + 0.09), TEAK)
	_box3("trim", Vector3(0.95, 0.0, front_z), Vector3(1.05, 2.2, front_z + 0.09), TEAK)
	_box3("trim", Vector3(-0.04, 0.0, front_z), Vector3(0.04, 2.1, front_z + 0.08), TEAK)
	for s: float in [-1.0, 1.0]:
		var x := s * (hl * 0.5 + 0.55)
		if hl > 2.6:
			_box3("glass", Vector3(x - 0.45, 0.9, front_z), Vector3(x + 0.45, 1.95, front_z + 0.04), Color("26343a"))
			_box3("trim", Vector3(x - 0.52, 0.82, front_z), Vector3(x + 0.52, 0.9, front_z + 0.1), TEAK)
		_box3("glass", Vector3(minf(s * (hl - 0.32), s * (hl - 0.27)), 1.0, -hw * 0.4), Vector3(maxf(s * (hl - 0.32), s * (hl - 0.27)), 1.9, hw * 0.1), Color("26343a"))
		for z: float in [hw - 0.14]:
			_box3("wood", Vector3(s * (hl - 0.14) - 0.07, 0, z - 0.07), Vector3(s * (hl - 0.14) + 0.07, 2.55, z + 0.07), DARK_WOOD)
		for h: float in [0.45, 0.9]:
			_box3("wood", Vector3(minf(s * 0.85, s * (hl - 0.14)), h, hw - 0.17), Vector3(maxf(s * 0.85, s * (hl - 0.14)), h + 0.06, hw - 0.11), DARK_WOOD)
		_solid(Vector3(s * 0.85, 0, hw - 0.14), Vector3(s * hl, 0, hw - 0.14), Vector3(s * hl, 1.1, hw - 0.14), Vector3(s * 0.85, 1.1, hw - 0.14))
	_steps(0.0, hw, 1.7, 0.0)
	_box3("bulb", Vector3(-0.09, 2.25, front_z + 0.25), Vector3(0.09, 2.42, front_z + 0.43), Color("ffdf9e"))
	if style == 1:
		_mat_hip(l + 1.0, w + 1.0, 2.6, minf(w, l) * 0.34, Color("a8503a"))
	else:
		_thatch(l, w, 2.5, minf(w, l) * 0.55)


## Bậc tam cấp ra +z từ mép (x, z) của khung hiện tại, xuống tới mặt đất.
func _steps(x: float, z: float, w: float, top: float) -> void:
	var out := _xf * Vector3(x, 0, z + 1.2)
	var drop := top - (terrain.height_at(out.x, out.z) - _xf.origin.y)
	var n := clampi(ceili(drop / 0.19), 1, 14)
	for k in n:
		_box3("slab", Vector3(x - w * 0.5, top - 0.19 * (k + 1) - 0.5, z + 0.32 * k), Vector3(x + w * 0.5, top - 0.19 * (k + 1), z + 0.32 * (k + 1)), Color("b7b1a3"))
	var a := Vector3(x - w * 0.5, top, z - 0.05)
	var b := Vector3(x + w * 0.5, top, z - 0.05)
	var d := Vector3(0, -0.19 * n, 0.32 * n + 0.05)
	_solid(a, b, b + d, a + d)


## Mái ngói bốn dốc trong khung hiện tại.
func _mat_hip(l: float, w: float, y: float, h: float, col: Color, mat := "sheet") -> void:
	var r := maxf((l - w) * 0.5, 0.1)
	var x := l * 0.5
	var z := w * 0.5
	for s: float in [-1.0, 1.0]:
		_quad(mat, Vector3(-x, y, s * z), Vector3(x, y, s * z), Vector3(r, y + h, 0), Vector3(-r, y + h, 0), Vector3(0, z, s * h).normalized(), col)
		_tri(mat, Vector3(s * x, y, -z), Vector3(s * x, y, z), Vector3(s * r, y + h, 0), Vector3(s * h, x - r, 0).normalized(), col.darkened(0.05))
		_box3("trim", Vector3(-x, y - 0.16, minf(s * z, s * (z - 0.1))), Vector3(x, y, maxf(s * z, s * (z - 0.1))), Color("d9d2bd"))
		_box3("trim", Vector3(minf(s * x, s * (x - 0.1)), y - 0.16, -z), Vector3(maxf(s * x, s * (x - 0.1)), y, z), Color("d9d2bd"))
	_quad("trim", Vector3(-x, y - 0.1, -z), Vector3(x, y - 0.1, -z), Vector3(x, y - 0.1, z), Vector3(-x, y - 0.1, z), Vector3.DOWN, Color("c8bfa6"))


## Nhà hàng mở mái lá trên bệ đá: hai dãy cột, bàn gỗ ghế đỏ (ảnh khách chụp ở bãi Cát Dứa 1).
func _open_hall(p: Array, axis: Array, l: float, w: float, y: float, chairs := Color("b3322a")) -> void:
	var a := Vector2(axis[0], -float(axis[1])).normalized()
	_xf = _stand(_g(p), a, y)
	var hl := l * 0.5
	var hw := w * 0.5
	_box3("stonework", Vector3(-hl, -2.5, -hw), Vector3(hl, 0.45, hw), Color("a39c8d"), true)
	_box3("tile", Vector3(-hl + 0.02, 0.45, -hw + 0.02), Vector3(hl - 0.02, 0.48, hw - 0.02), Color("b98f6d"))
	var n := maxi(2, int(l / 3.6))
	for k in n + 1:
		var x := lerpf(-hl + 0.4, hl - 0.4, float(k) / n)
		for z: float in [-hw + 0.35, hw - 0.35]:
			_box3("wood", Vector3(x - 0.11, 0.48, z - 0.11), Vector3(x + 0.11, 3.3, z + 0.11), DARK_WOOD, true)
		_box3("wood", Vector3(x - 0.07, 3.2, -hw + 0.3), Vector3(x + 0.07, 3.36, hw - 0.3), DARK_WOOD)
		if k < n:
			var m := lerpf(-hl + 0.4, hl - 0.4, (k + 0.5) / n)
			for z: float in [-hw * 0.45, hw * 0.45]:
				_box3("wood", Vector3(m - 0.8, 1.18, z - 0.42), Vector3(m + 0.8, 1.24, z + 0.42), Color("8a5f3f"))
				for q: float in [-0.65, 0.65]:
					_box3("wood", Vector3(m + q - 0.04, 0.48, z - 0.3), Vector3(m + q + 0.04, 1.18, z + 0.3), DARK_WOOD)
				for q: float in [-0.42, 0.42]:
					for s: float in [-1.0, 1.0]:
						_box3("trim", Vector3(m + q - 0.21, 0.88, z + s * 0.72 - 0.2), Vector3(m + q + 0.21, 0.93, z + s * 0.72 + 0.2), chairs)
						_box3("trim", Vector3(m + q - 0.21, 0.93, z + s * 0.92 - 0.02), Vector3(m + q + 0.21, 1.38, z + s * 0.92 + 0.02), chairs)
						_box3("trim", Vector3(m + q - 0.17, 0.48, z + s * 0.72 - 0.16), Vector3(m + q + 0.17, 0.52, z + s * 0.72 + 0.16), chairs.darkened(0.4))
				_solid(Vector3(m - 0.8, 0.5, z), Vector3(m + 0.8, 0.5, z), Vector3(m + 0.8, 1.24, z), Vector3(m - 0.8, 1.24, z))
			_box3("bulb", Vector3(m - 0.1, 2.75, -0.1), Vector3(m + 0.1, 2.92, 0.1), Color("ffdc98"))
	for s: float in [-1.0, 1.0]:
		_steps(s * hl * 0.45, hw, 2.2, 0.45)
	_thatch(l, w, 3.3, w * 0.42, 1.0)


## Nhà chính hai tầng tường kem mái ngói đỏ.
func _main_house(p: Array, axis: Array, l: float, w: float, y: float, floors := 2, roof := Color("a5452f"), wall := CREAM_WALL) -> void:
	var a := Vector2(axis[0], -float(axis[1])).normalized()
	_xf = _stand(_g(p), a, y)
	var hl := l * 0.5
	var hw := w * 0.5
	_box3("stonework", Vector3(-hl - 0.2, -2.6, -hw - 0.2), Vector3(hl + 0.2, 0.3, hw + 0.2), Color("9c968a"), true)
	var h := 3.3
	_box3("wall", Vector3(-hl, 0.3, -hw), Vector3(hl, 0.3 + h * floors, hw), wall, true)
	for f in floors:
		var y0 := 0.3 + h * f
		_box3("trim", Vector3(-hl - 0.1, y0 + h - 0.16, -hw - 0.1), Vector3(hl + 0.1, y0 + h, hw + 0.1), Color("f3ecd6"))
		var n := maxi(2, int(l / 3.2))
		for k in n:
			var x := lerpf(-hl, hl, (k + 0.5) / n)
			for s: float in [-1.0, 1.0]:
				var door := f == 0 and s > 0.0 and k == n / 2
				var z0 := s * hw
				_box3("glass", Vector3(x - 0.6, y0 + (0.05 if door else 0.9), minf(z0, z0 + s * 0.04)), Vector3(x + 0.6, y0 + 2.35, maxf(z0, z0 + s * 0.04)), Color("2b3a40"))
				_box3("trim", Vector3(x - 0.7, y0 + 2.35, minf(z0, z0 + s * 0.12)), Vector3(x + 0.7, y0 + 2.47, maxf(z0, z0 + s * 0.12)), Color("f3ecd6"))
				_box3("trim", Vector3(x - 0.03, y0 + (0.05 if door else 0.9), minf(z0, z0 + s * 0.07)), Vector3(x + 0.03, y0 + 2.35, maxf(z0, z0 + s * 0.07)), Color("5a4634"))
				if not door:
					_box3("trim", Vector3(x - 0.72, y0 + 0.8, minf(z0, z0 + s * 0.16)), Vector3(x + 0.72, y0 + 0.9, maxf(z0, z0 + s * 0.16)), Color("f3ecd6"))
		if f > 0: # ban công trước
			_box3("slab", Vector3(-hl * 0.7, y0 - 0.12, hw), Vector3(hl * 0.7, y0, hw + 1.5), Color("d8cfb6"))
			for k in int(l * 0.7 / 0.32):
				var x := -hl * 0.7 + 0.16 + 0.32 * k
				_box3("trim", Vector3(x - 0.05, y0, hw + 1.36), Vector3(x + 0.05, y0 + 0.82, hw + 1.46), Color("f3ecd6"))
			_box3("trim", Vector3(-hl * 0.7, y0 + 0.82, hw + 1.3), Vector3(hl * 0.7, y0 + 0.95, hw + 1.52), Color("f3ecd6"))
			for x: float in [-hl * 0.68, hl * 0.68]:
				_box3("wall", Vector3(x - 0.16, 0.0, hw + 1.2), Vector3(x + 0.16, y0 - 0.1, hw + 1.5), Color("f3ecd6"), true)
	_steps((0.5 + maxi(2, int(l / 3.2)) / 2) * l / maxi(2, int(l / 3.2)) - hl, hw + 0.2, 2.0, 0.3)
	_xf.origin.y += 0.3 + h * floors
	_mat_hip(l + 1.6, w + 1.6, 0.05, w * 0.30, roof)
	_box3("bulb", Vector3(-0.12, -h * floors + 2.6, hw + 0.05), Vector3(0.12, -h * floors + 2.8, hw + 0.25), Color("ffdf9e"))


func _board_sign(p: Vector2, out: Vector2, lines: Array, w: float, y: float, col := Color("2d5c46")) -> void:
	_xf = Transform3D(Basis(Vector3(out.y, 0, -out.x), Vector3.UP, Vector3(out.x, 0, out.y)), _v(p, y))
	var h := 0.5 + 0.42 * lines.size()
	for s: float in [-1.0, 1.0]:
		_box3("wood", Vector3(s * (w * 0.5 - 0.1) - 0.08, -0.6, -0.08), Vector3(s * (w * 0.5 - 0.1) + 0.08, 1.35 + h, 0.08), DARK_WOOD, true)
	_box3("trim", Vector3(-w * 0.5, 1.2, -0.05), Vector3(w * 0.5, 1.2 + h, 0.05), col)
	_box3("trim", Vector3(-w * 0.5 - 0.06, 1.14, -0.07), Vector3(w * 0.5 + 0.06, 1.2, 0.07), TEAK)
	_box3("trim", Vector3(-w * 0.5 - 0.06, 1.2 + h, -0.07), Vector3(w * 0.5 + 0.06, 1.26 + h, 0.07), TEAK)
	for k in lines.size():
		_label(lines[k], Vector3(0, 1.2 + h - 0.45 - 0.44 * k, 0.065), Vector3(0, 0, 1), 0.34 if k == 0 else 0.22, w * 0.9, Color("f6f0dc"), 90.0, 6 if k == 0 else 0)


## Mặt đất theo mép: tường đá thấp men sau bãi, bám mặt đất.
func _stone_wall(points: Array, h: float) -> void:
	_xf = Transform3D.IDENTITY
	var line := _line(points)
	for i in line.size() - 1:
		var n := maxi(1, int(line[i].distance_to(line[i + 1]) / 3.0))
		for k in n:
			var a := line[i].lerp(line[i + 1], float(k) / n)
			var b := line[i].lerp(line[i + 1], float(k + 1) / n)
			var y := (terrain.height_at(a.x, a.y) + terrain.height_at(b.x, b.y)) * 0.5
			var lo := minf(terrain.height_at(a.x, a.y), terrain.height_at(b.x, b.y)) - 0.8
			_bar("stonework", _v(a, lo), _v(b, lo), 0.5, y + h - lo, Color("a29b8b").darkened(0.05 * float(k % 3)))
			_wall_hit(_v(a, lo), _v(b, lo), y + h - lo)


# ---------- Đảo Khỉ ----------

func _monkey_island() -> void:
	_open_hall([3208, 257], [0.975, 0.22], 26.0, 8.0, 2.55)
	_main_house([3219.5, 238.5], [0.70, -0.71], 15.0, 9.5, 2.55)
	_bungalow([3225.5, 217], [-0.8, -0.6], 7.0, 6.0)
	_bungalow([3231, 207], [-0.85, -0.5], 7.0, 6.0)
	_bungalow([3235.5, 196], [-0.9, -0.4], 6.5, 6.0)
	_bungalow([3190.5, 250.5], [-0.3, -0.95], 5.5, 5.0, 2)
	_stone_wall([[3146, 251.5], [3164, 248.5], [3181, 240]], 0.45)
	_stone_wall([[3188.5, 235], [3203, 220.5], [3214, 205.5]], 0.45)
	_board_sign(Vector2(3176, -239.5), Vector2(-0.45, 0.89), ["ĐẢO KHỈ", "MONKEY ISLAND · CÁT DỨA"], 3.4, 2.4)
	_board_sign(Vector2(3219.5, -262.5), Vector2(-0.9, 0.3), ["LỐI LÊN ĐỈNH NGẮM CẢNH", "Không cho khỉ ăn"], 3.0, terrain.height_at(3219.5, -262.5), Color("6b4a2c"))
	_xf = Transform3D.IDENTITY


func _second_beach() -> void:
	_open_hall([3327, 436], [0.35, 0.94], 16.0, 8.0, 2.7, Color("2f6aa8"))
	_bungalow([3335, 459], [-0.85, 0.5], 7.5, 7.0, 2)
	_board_sign(Vector2(3305.5, -451.5), Vector2(-0.88, -0.47), ["BÃI CÁT DỨA 2"], 2.8, terrain.height_at(3305.5, -451.5))
	_xf = Transform3D.IDENTITY


# ---------- bãi Nam Cát, Cat Ba Sandy Beach ----------

func _nam_cat() -> void:
	for k in 6: # sáu nhà cạnh nhau sau bãi (OSM), một nhà dài, hai nhà phía đông
		_bungalow([1604.5 + [0.0, 10.4, 20.8, 31.0, 40.5, 48.0][k], 3746.5 + [0, -0.5, 0, 0.5, 0.5, 0.5][k]], [-0.05, -1.0], [8.0, 7.0, 7.0, 8.0, 5.5, 5.5][k], 7.5, 2 if k % 2 else 0)
	_open_hall([1669, 3750.5], [0.97, 0.24], 16.0, 6.5, 2.6, Color("8a5f3f"))
	_bungalow([1684.5, 3744], [-0.8, -0.6], 11.0, 5.5, 0)
	_board_sign(Vector2(1652, -3735.5), Vector2(0.1, 1.0), ["BÃI NAM CÁT"], 2.8, terrain.height_at(1652.0, -3735.5))
	_xf = Transform3D.IDENTITY


func _sandy_resort() -> void:
	var d := [0.55, -0.83]
	for q: Array in [[952.5, 3158.5, 7.0, 7.0, 0], [958, 3172.5, 13.0, 6.0, 0], [969.5, 3174.5, 6.5, 6.0, 2], [977, 3199.5, 17.0, 7.0, 1], [955.5, 3190, 7.5, 6.0, 0], [983.5, 3214.5, 8.0, 5.0, 0], [996, 3219, 12.0, 6.0, 0], [1019, 3218.5, 10.0, 6.5, 0], [1031, 3220.5, 9.0, 7.0, 2], [1041.5, 3227.5, 15.0, 6.5, 0]]:
		_bungalow([q[0], q[1]], d, q[2], q[3], q[4])
	_open_hall([989, 3187.5], [0.80, 0.60], 30.0, 7.0, 2.5, Color("d8d2c0"))
	_board_sign(Vector2(1003, -3187.0), Vector2(0.55, 0.83), ["SANDY BEACH"], 2.8, terrain.height_at(1003.0, -3187.0), Color("2b5a80"))
	_xf = Transform3D.IDENTITY


# ---------- bến Việt Hải ----------

func _slab(line: PackedVector2Array, w: float, y: float, bottom: float, col: Color, rail := false) -> void:
	var pts := PackedVector3Array()
	for p in line:
		pts.append(_v(p, y))
	var e := _edges(pts, w * 0.5)
	for i in pts.size() - 1:
		var q := [e[0][i], e[0][i + 1], e[1][i + 1], e[1][i]]
		_quad("slab", q[0], q[1], q[2], q[3], Vector3.UP, col)
		_solid(q[0], q[1], q[2], q[3])
		for s in 2:
			var a: Vector3 = e[s][i]
			var b: Vector3 = e[s][i + 1]
			var n := (a - pts[i]).normalized()
			var dn := Vector3(0, bottom - y, 0)
			_quad("ramp", a, b, b + dn, a + dn, n, col.darkened(0.25))
			_solid(a, b, b + dn, a + dn)
			_bar("trim", a - n * 0.1, b - n * 0.1, 0.2, 0.12, Color("cfc9ba"))
	for i: int in [0, pts.size() - 1]:
		var n := (pts[i] - pts[1 if i == 0 else i - 1]).normalized()
		var dn := Vector3(0, bottom - y, 0)
		_quad("ramp", e[0][i], e[1][i], e[1][i] + dn, e[0][i] + dn, n, col.darkened(0.25))
	if rail:
		for s in 2:
			var ln: PackedVector3Array = e[s]
			for i in ln.size() - 1:
				_railing(Vector2(ln[i].x, ln[i].z), Vector2(ln[i + 1].x, ln[i + 1].z), y, Color("dfe3e4"), "steel")


func _viet_hai() -> void:
	_xf = Transform3D.IDENTITY
	var road := _line(bay.road)
	_slab(MeshKit._round_open(road), float(bay.road_w), float(bay.road_y), -2.0, Color("b9b4a6"))
	var py := 1.5
	# cầu tàu đổ bê tông: thân dài 48 m từ bờ ra, đầu cầu hình tam giác (đo trên ảnh Esri z18)
	_slab(_line([[1806, 6288], [1812, 6282]]), 9.0, 1.66, -2.0, Color("b9b4a6"))
	_slab(_line([[1811, 6283], [1843.5, 6248.5]]), 8.0, py, -10.0, Color("c0bbac"))
	var hub := _line([[1838.6, 6243.4], [1846, 6252.5], [1861, 6251], [1862, 6249], [1841.5, 6232.5], [1836, 6239]])
	var mid := _v(_g([1848, 6244]), py + 0.01)
	for i in hub.size():
		var a := _v(hub[i], py + 0.01)
		var b := _v(hub[(i + 1) % hub.size()], py + 0.01)
		_tri("slab", mid, a, b, Vector3.UP, Color("c0bbac"))
		_hit.append_array([mid, a, b])
		var out := (a + b) * 0.5 - mid
		var n := Vector3(-(b - a).z, 0, (b - a).x).normalized()
		n = n if n.dot(out) > 0.0 else -n
		_quad("ramp", a, b, b + Vector3.DOWN * 11.5, a + Vector3.DOWN * 11.5, n, Color("8f8a7c"))
		_solid(a, b, b + Vector3.DOWN * 11.5, a + Vector3.DOWN * 11.5)
		if i in [2, 3, 5]:
			_bar("trim", a - n * 0.12, b - n * 0.12, 0.24, 0.14, Color("d8c24a"))
	_railing(Vector2(1815.0, -6284.6), Vector2(1844.4, -6253.4), py, Color("dfe3e4"), "steel")
	_railing(Vector2(1818.2, -6269.2), Vector2(1836.8, -6249.4), py, Color("dfe3e4"), "steel")
	for q: Array in [[1859.5, 6250.2], [1849.0, 6239.4], [1843.0, 6234.6], [1837.4, 6238.6]]: # cọc bích
		_tube(_v(_g(q), py), _v(_g(q), py + 0.45), 0.16, 0.20, Color("2b2d2f"), "trim", 8)
	# mái che trên cầu, tôn xanh xám
	_xf = _stand(_g([1836.2, 6256.2]), Vector2(0.69, 0.73), py)
	for x: float in [-4.2, 0.0, 4.2]:
		for z: float in [-1.9, 1.9]:
			_box3("trim", Vector3(x - 0.06, 0, z - 0.06), Vector3(x + 0.06, 2.75, z + 0.06), Color("8b9296"), true)
	_tin("sheet", 9.6, 4.8, 2.75, 0.7, Color("7f9db0"))
	_box3("wood", Vector3(-3.8, 0.42, -1.75), Vector3(3.8, 0.5, -1.35), TEAK, true)
	_box3("bulb", Vector3(-0.6, 2.62, -0.06), Vector3(0.6, 2.7, 0.06), Color("fff0cc"))
	_xf = Transform3D.IDENTITY
	_pontoon(_g([1831.5, 6235.6]), Vector2(1, 0.05), 8.0, 2.0, 0.15)
	# nhà chờ và ki ốt dọc bờ, mái tôn xanh (OSM: chuỗi nhà nhỏ 1753..1807)
	var row := [[1752, 6231.5, 0.95, 0.28, 11.0, 4.5], [1761, 6236.5, 0.55, 0.83, 6.0, 4.5], [1766, 6245.5, 0.5, 0.86, 9.0, 4.5], [1772, 6257, 0.5, 0.86, 9.0, 4.5], [1778, 6268, 0.55, 0.83, 9.0, 4.5], [1786, 6277.5, 0.68, 0.73, 9.0, 4.5]]
	for k in row.size():
		_kiosk(row[k], k)
	_wait_house()
	_board_sign(Vector2(1806, -6277.5), Vector2(0.72, 0.69), ["BẾN VIỆT HẢI", "VIET HAI PIER · CÁT BÀ"], 4.2, 1.75, Color("1f5b8c"))
	# cuối đoạn đường dựng: rào và biển chỉ làng
	var a := road[road.size() - 1]
	var d := (a - road[road.size() - 2]).normalized()
	for s: float in [-1.7, 0.0, 1.7]:
		_xf = _stand(a - d * 1.0 + d.orthogonal() * s, d.orthogonal(), float(bay.road_y))
		_box3("trim", Vector3(-0.75, 0.55, -0.05), Vector3(0.75, 0.85, 0.05), Color("d8d5cc") if s != 0.0 else Color("c23b2c"), true)
		_box3("trim", Vector3(-0.65, 0.0, -0.05), Vector3(-0.55, 0.9, 0.05), Color("b5b2aa"))
		_box3("trim", Vector3(0.55, 0.0, -0.05), Vector3(0.65, 0.9, 0.05), Color("b5b2aa"))
	_xf = Transform3D.IDENTITY
	_wall_hit(_v(a - d + d.orthogonal() * 2.6, 1.5), _v(a - d - d.orthogonal() * 2.6, 1.5), 1.6)
	_board_sign(a - d * 4.0 + d.orthogonal() * 3.4, -d, ["LÀNG VIỆT HẢI", "3 km"], 2.6, float(bay.road_y) - 0.1)
	_xf = Transform3D.IDENTITY


func _kiosk(r: Array, k: int) -> void:
	var u := Vector2(r[2], -float(r[3])).normalized()
	_xf = _stand(_g([r[0], r[1]]), u, 1.72)
	var hl: float = r[4] * 0.5
	var hw: float = r[5] * 0.5
	# mặt trước quay ra đường: phía +z (bên phải hướng u trong Godot)
	var paint := [Color("dfe5df"), Color("cfe0e6"), Color("e8dfc2"), Color("d7e3cf")][k % 4] as Color
	_box3("slab", Vector3(-hl, -2.0, -hw), Vector3(hl, 0.12, hw), Color("b5b0a2"), true)
	_box3("wall", Vector3(-hl + 0.1, 0.12, -hw + 0.1), Vector3(hl - 0.1, 2.7, -hw + 0.25), paint, true)
	for s: float in [-1.0, 1.0]:
		_box3("wall", Vector3(minf(s * (hl - 0.1), s * (hl - 0.25)), 0.12, -hw + 0.1), Vector3(maxf(s * (hl - 0.1), s * (hl - 0.25)), 2.7, hw - 1.0), paint, true)
		_box3("trim", Vector3(s * (hl - 0.18) - 0.06, 0.12, hw - 0.16), Vector3(s * (hl - 0.18) + 0.06, 2.55, hw - 0.04), Color("8b9296"))
	_box3("wood", Vector3(-hl + 0.6, 0.12, hw - 1.5), Vector3(hl * 0.35, 1.05, hw - 0.95), Color("9a7350"), true) # quầy
	for q in 9: # hàng bày
		_box3("trim", Vector3(-hl + 0.7 + 0.32 * q, 1.05, hw - 1.4), Vector3(-hl + 0.92 + 0.32 * q, 1.3 + 0.08 * (q % 3), hw - 1.15), [Color("c8402f"), Color("e0b030"), Color("2f7fb0"), Color("4f9a55"), Color("e7e2d4")][q % 5])
	for q in 3:
		_box3("wood", Vector3(-hl + 0.4, 0.7 + 0.6 * q, -hw + 0.25), Vector3(hl - 0.4, 0.74 + 0.6 * q, -hw + 0.6), TEAK)
	var blue := Color("2f6fae") if k % 3 != 2 else Color("a94f3a")
	_quad("sheet", Vector3(-hl - 0.4, 3.15, -hw - 0.3), Vector3(hl + 0.4, 3.15, -hw - 0.3), Vector3(hl + 0.4, 2.6, hw + 0.9), Vector3(-hl - 0.4, 2.6, hw + 0.9), Vector3(0, 1, 0.13).normalized(), blue)
	_quad("trim", Vector3(-hl - 0.4, 3.1, -hw - 0.3), Vector3(hl + 0.4, 3.1, -hw - 0.3), Vector3(hl + 0.4, 2.55, hw + 0.9), Vector3(-hl - 0.4, 2.55, hw + 0.9), Vector3.DOWN, Color("9aa0a2"))
	_box3("bulb", Vector3(-0.1, 2.4, 0.2), Vector3(0.1, 2.52, 0.4), Color("ffe6b4"))
	_awning_sign(k, hl, hw)
	_xf = Transform3D.IDENTITY


func _awning_sign(k: int, hl: float, hw: float) -> void:
	_box3("trim", Vector3(-hl * 0.75, 2.05, hw + 0.8), Vector3(hl * 0.75, 2.5, hw + 0.86), [Color("1d5c8f"), Color("2f7a4e"), Color("a83a2c")][k % 3])
	_label(["Nước uống", "Thuê xe đạp", "Quán ăn", "Vé xe điện", "Tạp hóa", "Cà phê"][k], Vector3(0, 2.27, hw + 0.875), Vector3(0, 0, 1), 0.27, hl * 1.35, Color("fdfdf6"), 60.0, 5)


func _wait_house() -> void: # nhà chờ khách ở đầu cầu (OSM 1799..1808, 6288..6299)
	_xf = _stand(_g([1799.5, 6291.5]), Vector2(0.78, -0.62), 1.72)
	_box3("slab", Vector3(-5.5, -2.0, -3.6), Vector3(5.5, 0.15, 3.6), Color("b5b0a2"), true)
	for x: float in [-5.0, -1.7, 1.7, 5.0]:
		for z: float in [-3.1, 3.1]:
			_box3("trim", Vector3(x - 0.12, 0.15, z - 0.12), Vector3(x + 0.12, 3.1, z + 0.12), Color("e7e3d6"), true)
	for z: float in [-1.6, 0.4]:
		_box3("wood", Vector3(-4.0, 0.55, z - 0.22), Vector3(4.0, 0.62, z + 0.22), TEAK)
		for x: float in [-3.6, 0.0, 3.6]:
			_box3("trim", Vector3(x - 0.05, 0.15, z - 0.2), Vector3(x + 0.05, 0.55, z + 0.2), Color("4d5256"))
		_solid(Vector3(-4.0, 0.15, z), Vector3(4.0, 0.15, z), Vector3(4.0, 0.62, z), Vector3(-4.0, 0.62, z))
	_box3("bulb", Vector3(-0.8, 2.9, -0.08), Vector3(0.8, 3.0, 0.08), Color("fff0cc"))
	_mat_hip(12.4, 8.4, 3.1, 1.9, Color("a5452f"))
	_xf = Transform3D.IDENTITY


# ---------- trại giống trên đảo trước bến Bèo ----------

func _hatchery() -> void:
	_xf = Transform3D.IDENTITY
	_slab(_line([[1612, 423.5], [1640, 422], [1670, 419.5]]), 4.6, 1.75, -4.0, Color("b3ae9f"))
	_slab(_line([[1610, 419], [1614, 427.5]]), 4.0, 1.75, -4.0, Color("b3ae9f"))
	_slab(_line([[1669, 414.6], [1768, 414.6]]), 1.2, 2.0, -4.0, Color("aaa596")) # mép kè âu nước
	_slab(_line([[1668.5, 390], [1767, 385.5]]), 1.4, 1.6, -4.0, Color("aaa596"))
	_slab(_line([[1561.5, 164], [1563.5, 200]]), 3.2, 1.7, -4.0, Color("a7a294")) # đập ngăn đầm phía tây
	for q: Array in [[1746, 427, 40.0, 14.0, Color("b9bfc1")], [1717, 428, 12.0, 9.0, Color("9fb0b4")]]: # nhà bể mái tôn thấp
		_xf = _stand(_g([q[0], q[1]]), Vector2(1, -0.02), 1.9)
		var hl: float = q[2] * 0.5
		var hw: float = q[3] * 0.5
		_box3("wall", Vector3(-hl, 0, -hw), Vector3(hl, 1.0, hw), Color("cfcabb"), true)
		for k in int(q[2] / 4.0) + 1:
			for z: float in [-hw + 0.1, hw - 0.1]:
				_box3("trim", Vector3(-hl + 4.0 * k - 0.08, 1.0, z - 0.08), Vector3(-hl + 4.0 * k + 0.08, 3.0, z + 0.08), Color("8b9296"))
		for s: float in [-1.0, 1.0]:
			_quad("sheet", Vector3(-hl - 0.5, 2.9, s * (hw + 0.5)), Vector3(hl + 0.5, 2.9, s * (hw + 0.5)), Vector3(hl + 0.5, 4.3, 0), Vector3(-hl - 0.5, 4.3, 0), Vector3(0, hw, s * 1.4).normalized(), q[4])
			_quad("trim", Vector3(-hl - 0.5, 2.85, s * (hw + 0.5)), Vector3(hl + 0.5, 2.85, s * (hw + 0.5)), Vector3(hl + 0.5, 4.25, 0), Vector3(-hl - 0.5, 4.25, 0), Vector3.DOWN, Color("7d8486"))
	for q: Array in [[1774, 429, 11.0, 7.0], [1787, 432, 9.0, 8.0], [1793, 409, 9.0, 16.0]]:
		_main_house([q[0], q[1]], [1.0, -0.1], q[2], q[3], 1.9, 1, Color("a5553f"), Color("e3dfd0"))
	_main_house([1516, 163.6], [1.0, 0.0], 11.0, 4.4, 1.7, 1, Color("7d8f97"), Color("d9d6c8"))
	_xf = Transform3D.IDENTITY


# ---------- chỗ cập bến ----------

func _landing(l: Dictionary) -> void:
	_xf = Transform3D.IDENTITY
	if l.id == "viet-hai":
		# phao thấp hai bên nhánh cầu, bậc xuống từ sàn giữa
		var along := (_g([1862, 6249]) - _g([1841.5, 6232.5])).normalized()
		_pontoon(_g(l.game), along, 12.0, 3.4, float(l.y))
		_xf = _stand(_g(l.game), along, float(l.y)) # cầu dốc áp thành cầu, từ mặt cầu xuống phao
		_slope(Vector3(-3.6, 1.37, -1.0), Vector3(1.6, 0.04, -1.0), 1.5)
		_slope(Vector3(-5.6, 1.37, -1.4), Vector3(-3.6, 1.37, -1.4), 2.4)
		return
	var p := _g(l.game)
	if l.id == "sang-toi": # bè chèo kayak
		_pontoon(p, Vector2(1, 0.1), 18.0, 9.0, float(l.y))
		_xf = _stand(p + Vector2(-3.5, -1.0), Vector2(1, 0.1), float(l.y))
		_box3("wood", Vector3(-3.2, 0, -2.6), Vector3(1.2, 2.5, 0.6), Color("4d86a6"), true)
		_mat_hip(5.6, 4.6, 2.5, 1.2, Color("3f6fa8"))
		_board_sign(p + Vector2(5.0, 3.6), Vector2(0.1, 1.0), ["HANG SÁNG TỐI", "Chèo kayak · Mặc áo phao"], 3.4, float(l.y), Color("1f5b8c"))
		return
	var s := _g(l.shore)
	var d := (s - p).normalized()
	_pontoon(p, d.orthogonal(), 13.0, 4.0, float(l.y))
	# cầu dẫn từ phao lên bãi
	var top := terrain.height_at(s.x, s.y) + 0.12
	var a := p + d * 1.9
	var n := maxi(1, int(a.distance_to(s) / 6.0))
	for k in n: # cọc
		var q := a.lerp(s, (k + 0.6) / n)
		var y := lerpf(float(l.y) + 0.1, top, (k + 0.6) / n)
		for o: float in [-0.75, 0.75]:
			_tube(_v(q + d.orthogonal() * o, minf(terrain.height_at(q.x, q.y) - 1.0, -1.0)), _v(q + d.orthogonal() * o, y - 0.05), 0.11, 0.11, TEAK.darkened(0.2), "wood", 7)
	_xf = Transform3D.IDENTITY
	var va := _v(a, float(l.y) + 0.05)
	var vb := _v(s, top)
	var o := _v(d.orthogonal() * 0.95, 0)
	_solid(va - o, vb - o, vb + o, va + o)
	var m := int(va.distance_to(vb) / 0.3)
	for k in m:
		var c := va.lerp(vb, (k + 0.5) / m)
		_bar("wood", c - o + Vector3.DOWN * 0.07, c + o + Vector3.DOWN * 0.07, 0.27, 0.07, TEAK.lightened(0.05 * float(k % 3)).darkened(0.05 * float(k % 4)))
	for side: float in [-1.0, 1.0]:
		_bar("wood", va + o * side * 0.96 + Vector3.DOWN * 0.2, vb + o * side * 0.96 + Vector3.DOWN * 0.2, 0.1, 0.16, DARK_WOOD)


## Mái tôn hai mái mỏng trong khung hiện tại, tâm ở gốc.
func _tin(mat: String, l: float, w: float, y: float, rise: float, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		var n := Vector3(0, w * 0.5, s * rise).normalized()
		var a := Vector3(-l * 0.5, y, s * w * 0.5)
		var b := Vector3(l * 0.5, y, s * w * 0.5)
		var up := Vector3(0, rise, -s * w * 0.5)
		_quad(mat, a, b, b + up, a + up, n, col)
		_quad("trim", a - n * 0.05, b - n * 0.05, b + up - n * 0.05, a + up - n * 0.05, -n, col.darkened(0.3))


func _slope(a: Vector3, b: Vector3, w: float) -> void:
	var o := Vector3(0, 0, w * 0.5)
	_quad("wood", a - o, b - o, b + o, a + o, Vector3.UP, TEAK)
	_quad("wood", a - o + Vector3.DOWN * 0.08, b - o + Vector3.DOWN * 0.08, b + o + Vector3.DOWN * 0.08, a + o + Vector3.DOWN * 0.08, Vector3.DOWN, DARK_WOOD)
	_solid(a - o, b - o, b + o, a + o)


## Phao nổi ghép từ khối nhựa 0,5 m, có cọc bích và lốp chống va.
func _pontoon(c: Vector2, u: Vector2, l: float, w: float, top: float) -> void:
	_xf = _stand(c, u, top)
	var hl := l * 0.5
	var hw := w * 0.5
	_box3("trim", Vector3(-hl, -0.42, -hw), Vector3(hl, -0.02, hw), Color("2d6496"))
	for i in int(l):
		for j in int(w):
			var x := -hl + i + 0.5
			var z := -hw + j + 0.5
			_box3("trim", Vector3(x - 0.48, -0.02, z - 0.48), Vector3(x + 0.48, 0.02, z + 0.48), Color("3f7fb6") if (i + j) % 2 else Color("4a88bd"))
	_solid(Vector3(-hl, 0.02, -hw), Vector3(hl, 0.02, -hw), Vector3(hl, 0.02, hw), Vector3(-hl, 0.02, hw))
	for s: float in [-1.0, 1.0]:
		_solid(Vector3(-hl, 0.02, s * hw), Vector3(hl, 0.02, s * hw), Vector3(hl, -3.0, s * hw), Vector3(-hl, -3.0, s * hw))
		_solid(Vector3(s * hl, 0.02, -hw), Vector3(s * hl, 0.02, hw), Vector3(s * hl, -3.0, hw), Vector3(s * hl, -3.0, -hw))
		for k in int(l / 2.4):
			_tire(Vector3(-hl + 1.2 + 2.4 * k, -0.16, s * hw), Vector3(0, 0, s), 0.3)
		for z: float in [-hw + 0.3, hw - 0.3]:
			_tube(Vector3(s * (hl - 0.4), 0.0, z), Vector3(s * (hl - 0.4), 0.42, z), 0.09, 0.12, Color("d9a32c"), "trim", 8)
	_xf = Transform3D.IDENTITY


# ---------- hang Sáng Tối ----------

## Hang xuyên núi: lòng hang dạng vòm gồ ghề nối hai mặt vách, thành ngoài phủ kín chỗ khoét trên lưới đất, nhũ đá thả từ trần.
func _cave(t: Dictionary) -> void:
	var a := _g(t.a)
	var b := _g(t.b)
	var axis := (b - a).normalized()
	var side := axis.orthogonal()
	var half: float = float(t.w) * 0.5
	var high: float = t.h
	var ground: LanHaGround = terrain.bay
	var fast := FastNoiseLite.new()
	fast.seed = 9
	fast.frequency = 0.16
	fast.fractal_octaves = 3
	# mặt cắt: từ đáy trái lên vòm xuống đáy phải
	var arch: Array[Vector2] = []
	const K := 22
	for k in K + 1:
		var g := PI * (1.0 - float(k) / K)
		arch.append(Vector2(cos(g) * half, SEA_Y + 0.3 + sin(g) * (high - 0.3)))
	arch.push_front(Vector2(-half * 1.05, -10.0))
	arch.push_back(Vector2(half * 1.05, -10.0))
	var march := func(o: float, y: float, from_a: bool) -> Vector3: # đi từ ngoài nước vào tới khi chạm mặt núi ở cao độ y
		var start := (a - axis * 16.0) if from_a else (b + axis * 16.0)
		var dir := axis if from_a else -axis
		for k in 160:
			var p := start + dir * 0.25 * k + side * o
			if ground.surface(p.x, p.y) > y:
				return _v(p - dir * 0.7, y)
		return _v(start + dir * 40.0 + side * o, y)
	const N := 34
	var rings := []
	var ea := PackedVector3Array()
	var eb := PackedVector3Array()
	for q in arch:
		ea.append(march.call(q.x, maxf(q.y, 0.2), true) * Vector3(1, 0, 1) + Vector3(0, q.y, 0))
		eb.append(march.call(q.x, maxf(q.y, 0.2), false) * Vector3(1, 0, 1) + Vector3(0, q.y, 0))
	for r in N + 1:
		var f := float(r) / N
		var ring := PackedVector3Array()
		for k in arch.size():
			var p := ea[k].lerp(eb[k], f)
			var mid := a.lerp(b, f)
			var c := Vector3(mid.x, SEA_Y + 1.0, mid.y)
			var out := (p - c)
			out -= Vector3(axis.x, 0, axis.y) * out.dot(Vector3(axis.x, 0, axis.y))
			var w := sin(PI * f)
			var bulge := fast.get_noise_3dv(p * 1.0) * 1.7 * minf(w * 4.0, 1.0) + 0.9 * w * (0.6 + 0.4 * sin(f * 9.0)) + 0.35
			ring.append(p + out.normalized() * maxf(bulge, -0.35) + Vector3(side.x, 0, side.y) * sin(f * TAU) * 1.1)
		rings.append(ring)
	for r in N:
		for k in arch.size() - 1:
			var p0: Vector3 = rings[r][k]
			var p1: Vector3 = rings[r + 1][k]
			var p2: Vector3 = rings[r + 1][k + 1]
			var p3: Vector3 = rings[r][k + 1]
			var mid := a.lerp(b, (r + 0.5) / N)
			var n := (p2 - p0).cross(p3 - p1).normalized()
			if n.dot(Vector3(mid.x, 1.0, mid.y) - p0) < 0.0:
				n = -n
			var dim := lerpf(1.0, 0.42, smoothstep(0.0, 0.25, minf(float(r) / N, 1.0 - float(r) / N)))
			_quad("karst", p0, p1, p2, p3, n, Color(0, 1, 0, dim))
			_solid(p0, p1, p2, p3)
	# thành ngoài quanh hai miệng hang
	for from_a: bool in [true, false]:
		var edge: PackedVector3Array = rings[0] if from_a else rings[N]
		var last := edge
		for s: float in [1.25, 1.6, 2.1, 2.7]:
			var ring := PackedVector3Array()
			for k in arch.size():
				var q := arch[k]
				var o := q.x * s
				var y := maxf((q.y - SEA_Y) * s + SEA_Y, -1.0) if q.y > -4.0 else -10.0
				var p: Vector3 = march.call(o, clampf(y, 0.1, 40.0), from_a)
				ring.append(Vector3(p.x, y, p.z) + (Vector3(axis.x, 0, axis.y) * (0.9 if from_a else -0.9) * float(s > 2.5)))
			for k in arch.size() - 1:
				var out := Vector3(-axis.x, 0.3, -axis.y) if from_a else Vector3(axis.x, 0.3, axis.y)
				var n := (ring[k + 1] - last[k]).cross(ring[k] - last[k + 1]).normalized()
				if n.dot(out) < 0.0:
					n = -n
				if (ring[k] - last[k]).length() + (ring[k + 1] - last[k + 1]).length() > 0.05:
					_quad("karst", last[k], ring[k], ring[k + 1], last[k + 1], n, Color(0, 1, 0, 0.9))
					_solid(last[k], ring[k], ring[k + 1], last[k + 1])
			last = ring
	# nhũ đá
	for k in 150:
		var f := _rng.randf_range(0.01, 0.99)
		var r := int(f * N)
		var q := _rng.randi_range(5, arch.size() - 7)
		var top: Vector3 = (rings[r][q] as Vector3).lerp(rings[r + 1][q + 1], 0.5)
		var len := _rng.randf_range(0.25, 1.15) * (1.0 if absi(q - arch.size() / 2) < 5 else 0.7)
		if top.y - len < SEA_Y + 2.7 and absi(q - arch.size() / 2) < 6:
			len = maxf(top.y - SEA_Y - 2.7, 0.15)
		_tube(top + Vector3.UP * 0.3, top - Vector3.UP * len, _rng.randf_range(0.10, 0.28), 0.02, Color(0, 1, 0, _rng.randf_range(0.45, 0.9)), "karst", 6, false)
	for f: float in [0.2, 0.5, 0.8]: # ánh sáng hắt yếu trong hang để thuyền thấy đường
		var l := OmniLight3D.new()
		var c := a.lerp(b, f)
		l.position = _v(c, 2.0)
		l.light_color = Color("a9d6cc")
		l.light_energy = 0.55
		l.omni_range = 17.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 150.0
		l.distance_fade_length = 40.0
		add_child(l)


# ---------- đường mòn ----------

func _trails() -> void:
	_mats.erase("karst")
	for k in bay.trails.size():
		_part("DuongMon%d" % k, _trail.bind(bay.trails[k]), 420.0)


func _trail(pts: Array) -> void:
	_xf = Transform3D.IDENTITY
	var line := PackedVector3Array()
	for p: Array in pts:
		line.append(Vector3(p[0], p[2], -float(p[1])))
	var e := _edges(line, 0.8)
	for i in line.size() - 1:
		_solid(e[0][i], e[0][i + 1], e[1][i + 1], e[1][i])
		var a := line[i]
		var b := line[i + 1]
		var n := maxi(1, roundi(Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) / 0.5))
		var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var o := Vector3(-d.z, 0, d.x)
		for k in n: # phiến đá kê thành bậc
			var p := a.lerp(b, (k + 0.5) / n)
			var w := 0.72 + 0.12 * fposmod(p.x * 3.7 + p.z * 1.9, 1.0)
			_bar("stonework", p - o * w + Vector3.DOWN * 0.42, p + o * w + Vector3.DOWN * 0.42, 0.52, 0.47, Color("9b968a").darkened(0.18 * fposmod(p.x * 1.3 + p.z * 2.7, 1.0)))
		var fork: bool = bay.trails.any(func(t: Array) -> bool: return t != pts and Vector2(t[0][0], -t[0][1]).distance_to(Vector2(a.x, a.z)) < 13.0)
		if i % 3 == 0 and i > 2 and not fork: # tay vịn dây trên cọc gỗ, một bên
			_tube(e[1][i], e[1][i] + Vector3.UP * 1.0, 0.05, 0.05, DARK_WOOD, "wood", 6)
			var j := mini(i + 3, line.size() - 1)
			_tube(e[1][i] + Vector3.UP * 0.9, e[1][j] + Vector3.UP * 0.9, 0.022, 0.022, Color("c8b48a"), "wood", 5, false)


# ---------- đồ vật bản sao ----------

func _kayak_model(crew: bool) -> void:
	var st := [[-2.1, 0.03, 0.02, 0.34, 0.16], [-1.4, 0.28, 0.16, 0.27, -0.02], [0.0, 0.40, 0.26, 0.24, -0.06], [1.4, 0.28, 0.16, 0.27, -0.02], [2.1, 0.03, 0.02, 0.36, 0.18]]
	_hull(st, Color.WHITE, Color.WHITE, 0.0, "_")
	_deck_plan(st, INF, Color(0.92, 0.92, 0.92))
	for x: float in [-0.75, 0.65]:
		_b(x - 0.38, x + 0.38, 0.235, 0.262, -0.22, 0.22, Color(0.12, 0.12, 0.12))
		if crew:
			var skin := Color("b98a66")
			_tube(Vector3(x, 0.2, 0), Vector3(x + 0.03, 0.72, 0), 0.19, 0.17, Color("e2641e"), "_", 8) # áo phao cam
			_tube(Vector3(x + 0.03, 0.74, 0), Vector3(x + 0.04, 0.86, 0), 0.06, 0.09, skin, "_", 7)
			_tube(Vector3(x + 0.04, 0.84, 0), Vector3(x + 0.04, 1.05, 0), 0.105, 0.07, Color("2a211c"), "_", 8)
			for s: float in [-1.0, 1.0]:
				_tube(Vector3(x + 0.03, 0.66, s * 0.17), Vector3(x + 0.38, 0.55, s * 0.36), 0.045, 0.035, skin, "_", 5)
			_tube(Vector3(x + 0.38, 0.30, -1.0), Vector3(x + 0.38, 0.80, 1.0), 0.018, 0.018, Color("d8d8d8"), "_", 4)
			_b(x + 0.36, x + 0.40, 0.18, 0.36, -1.28, -0.95, Color("e6b422"))
			_b(x + 0.36, x + 0.40, 0.74, 0.92, 0.95, 1.28, Color("e6b422"))


func _lounger_model() -> void:
	_b(-0.32, 0.32, 0.30, 0.36, -0.95, 0.55, Color("caa97a"))
	for z: float in [-0.85, 0.45]:
		for x: float in [-0.28, 0.28]:
			_b(x - 0.03, x + 0.03, 0.0, 0.30, z - 0.03, z + 0.03, Color("8a6a45"))
	_quad("_", Vector3(-0.32, 0.36, 0.5), Vector3(0.32, 0.36, 0.5), Vector3(0.32, 0.85, 1.05), Vector3(-0.32, 0.85, 1.05), Vector3(0, 0.75, -0.65), Color("caa97a"))
	_quad("_", Vector3(-0.32, 0.35, 0.52), Vector3(0.32, 0.35, 0.52), Vector3(0.32, 0.84, 1.07), Vector3(-0.32, 0.84, 1.07), Vector3(0, -0.75, 0.65), Color("8a6a45"))
	_b(-0.30, 0.30, 0.36, 0.42, -0.9, 0.5, Color("efe6d0"))


func _buggy_model() -> void: # xe điện chở khách bến Việt Hải
	_b(-1.9, 1.9, 0.32, 0.50, -0.7, 0.7, Color("e8ebe8"))
	_b(1.3, 1.95, 0.50, 0.95, -0.68, 0.68, Color("2f7a4e"))
	for x: float in [-1.5, -0.6, 0.35]:
		_b(x - 0.22, x + 0.22, 0.5, 0.82, -0.62, 0.62, Color("6b4a32"))
		_b(x - 0.27, x - 0.2, 0.82, 1.3, -0.62, 0.62, Color("6b4a32"))
	_b(-1.95, 1.65, 1.95, 2.03, -0.75, 0.75, Color("f0f1ec"))
	for x: float in [-1.85, 0.0, 1.45]:
		for z: float in [-0.66, 0.66]:
			_b(x - 0.025, x + 0.025, 0.5, 1.95, z - 0.025, z + 0.025, Color("d0d4d2"))
	for x: float in [-1.35, 1.35]:
		for z: float in [-0.66, 0.66]:
			_tube(Vector3(x, 0.26, z - 0.09), Vector3(x, 0.26, z + 0.09), 0.26, 0.26, Color("1d1d1e"), "_", 12)
			_tube(Vector3(x, 0.26, z + 0.09), Vector3(x, 0.26, z - 0.09), 0.26, 0.26, Color("1d1d1e"), "_", 12)


func _buoy_model(col: Color) -> void:
	_tube(Vector3(0, -0.4, 0), Vector3(0, 0.55, 0), 0.62, 0.62, col, "_", 12)
	_tube(Vector3(0, 0.55, 0), Vector3(0, 2.2, 0), 0.34, 0.10, col, "_", 8)
	_box3("bulb", Vector3(-0.09, 2.2, -0.09), Vector3(0.09, 2.42, 0.09), Color("ffb090") if col.r > 0.5 else Color("b8ffc8"))
	_b(-0.35, 0.35, 1.3, 1.36, -0.02, 0.02, Color("e6e6e0"))


func _on_sand(p: Array) -> Transform3D:
	var q := _g(p)
	return Transform3D(Basis(), _v(q, terrain.height_at(q.x, q.y)))


## Người tắm ở bãi này (scripts/bathers.gd); đảo xa nên thưa hơn Cát Cò.
func _bathers(beach: String, line: PackedVector2Array, beds: Array, n: int) -> void:
	var ground := func(p: Vector2) -> float: return terrain.height_at(p.x, p.y)
	var sand := func(p: Vector2) -> bool: return terrain.bay.mask(p.x, p.y, "sand") > 110 and terrain.height_at(p.x, p.y) < 2.2
	var shore: Array = []
	for q: Array in _walk(line, 1.0, 0.5):
		var p: Vector2 = q[0]
		var sea := (q[1] as Vector2).orthogonal()
		if ground.call(p + sea * 12.0) > ground.call(p - sea * 12.0):
			sea = -sea
		shore.append([p, sea])
	var avoid: Array[Vector2] = [] # cầu gỗ ra phao, kayak xếp trên cát
	for l: Dictionary in bay.landings:
		if l.has("shore"):
			for q: Array in _walk(PackedVector2Array([_g(l.game), _g(l.shore)]), 1.0):
				avoid.append(q[0])
	for g: Array in [[3183, 241.5], [3178.5, 243.5], [1600, 3737], [966, 3166]]:
		avoid.append(_g(g))
	var seats := beds.map(func(t: Transform3D) -> Transform3D: return t * Transform3D(Basis(Vector3.UP, PI), Vector3.UP * 0.035)) # ghế ở đây quay ngược ghế Cát Cò
	Bathers.fill(beach, shore, ground, n, seats, sand, 28.0, false, avoid)


func _things(leaf_mat: Material, car_mat: Material) -> void:
	var straw := _proto(_straw_umbrella)
	var cloth := _proto(_canvas_umbrella)
	var lounger := _model(_lounger_model)
	var shades: Array = []
	var cloths: Array = []
	var cloth_col := PackedColorArray()
	var beds: Array = []
	# dù và ghế nằm dọc các bãi: [đường men bãi, hướng ra biển, bước, dù lá?]
	for b: Array in [[[[3148, 243], [3168, 236.5], [3186, 224], [3200, 209], [3211, 195]], 8.0, true, "cat-dua-1", 46], [[[3298, 412], [3306, 436], [3314, 462], [3322, 486], [3334, 508]], 11.0, true, "cat-dua-2", 24], [[[1588, 3731.5], [1615, 3733], [1642, 3729.5], [1668, 3724], [1686, 3718]], 8.5, true, "nam-cat", 34], [[[958, 3152], [972, 3168], [990, 3181], [1008, 3192]], 9.0, false, "sandy-beach", 30], [[[5770, 7044], [5784, 7036], [5796, 7024]], 10.0, false, "ba-trai-dao", 20]]:
		var first := beds.size()
		for q: Array in _walk(_line(b[0]), b[1], 2.0):
			var p: Vector2 = q[0]
			var y := terrain.height_at(p.x, p.y)
			if y < 0.55 or y > 3.4:
				continue
			var dir: Vector2 = q[1]
			var sea := Vector2(-dir.y, dir.x)
			if terrain.height_at(p.x + sea.x * 12.0, p.y + sea.y * 12.0) > terrain.height_at(p.x - sea.x * 12.0, p.y - sea.y * 12.0):
				sea = -sea
			if b[2]:
				shades.append(_place(p, sea, y))
			else:
				cloths.append(_place(p, sea, y))
				cloth_col.append([Color("2f74b4"), Color("d7503a"), Color("e9c443")][cloths.size() % 3])
			for s: float in [-1.0, 1.0]:
				var g := p + dir * s * 1.15 + sea * 0.3
				beds.append(Transform3D(Basis(Vector3.UP, atan2(-sea.x, -sea.y)), _v(g, terrain.height_at(g.x, g.y))))
		_bathers(b[3], _line(b[0]), beds.slice(first), b[4])
	var thatch: Material = _mats.thatch
	_multi("DuLa", straw, shades, 480.0, 0.0, 700.0, true, PackedColorArray(), PackedColorArray(), thatch)
	_multi("DuVai", cloth, cloths, 480.0, 0.0, 700.0, true, cloth_col, PackedColorArray(), _mats.plain)
	_multi("GheNam", lounger, beds, 480.0, 0.0, 260.0)
	# kayak: chồng trên bãi, neo quanh bè, và người đang chèo
	var hues := [Color("e8b62a"), Color("cf3f2e"), Color("2f7fc0"), Color("e9ece8"), Color("3f9a5a")]
	var idle: Array = []
	var idle_col := PackedColorArray()
	for g: Array in [[3183, 241.5, 0.8], [3178.5, 243.5, 0.8], [1600, 3737, 0.1], [966, 3166, 0.9]]:
		var t := _on_sand(g)
		for k in 6:
			idle.append(t * Transform3D(Basis(Vector3.UP, float(g[2])), Vector3((k % 2) * 1.0 - 0.5, 0.10 + 0.34 * (k / 2), 0.15 * (k / 2))))
			idle_col.append(hues[(k + idle.size()) % 5])
	for k in 10: # bè kayak hang Sáng Tối
		idle.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(5173.0 + 1.15 * k, SEA_Y, -8173.2 + 0.05 * k)))
		idle_col.append(hues[k % 5])
	var crew: Array = []
	var crew_col := PackedColorArray()
	for q: Array in [[5196, 8152, 1.9], [5206, 8138, 1.6], [5212, 8126, 1.8], [5214, 8074, 1.7], [5232, 7996, 2.6], [5200, 7974, 0.4], [5160, 7960, 0.2], [5080, 7950, 3.3], [3120, 140, 0.5], [3100, 175, 2.2], [3250, 520, 1.1], [3240, 470, 4.2], [5740, 6960, 0.6], [5715, 6985, 2.0], [5850, 6965, 5.0], [1600, 3690, 1.0], [1670, 3680, 3.0], [2190, 4680, 0.4], [2205, 4716, 1.2]]:
		crew.append(Transform3D(Basis(Vector3.UP, float(q[2])), Vector3(q[0], SEA_Y, -float(q[1]))))
		crew_col.append(hues[crew.size() % 5])
	_multi("Kayak", _model(_kayak_model.bind(false)), idle, 480.0, 0.0, 420.0, true, idle_col)
	_multi("KayakNguoi", _model(_kayak_model.bind(true)), crew, 480.0, 0.0, 520.0, true, crew_col)
	# xe điện, xe đạp thuê ở bến Việt Hải
	var cars: Array = []
	for k in 4:
		cars.append(_stand(_g([1786.5 - 1.2 * k, 6261 - 9.0 * k]).lerp(_g([1770, 6232]), 0.15), Vector2(0.4, 0.92), 1.76))
	if StreetDetails.MODELS:
		_multi("XeDien", _model(_buggy_model), cars, 480.0, 0.0, 500.0)
	var bikes: Array = []
	for k in 7:
		bikes.append(_stand(_g([1741.5 - 0.95 * k, 6226.8 + 0.35 * k]), Vector2(0.2, -1.0), 1.76))
	if StreetDetails.MODELS:
		_multi("XeMayVietHai", CarModels.scooter(), bikes, 480.0, 0.0, 260.0, true, PackedColorArray(), PackedColorArray([Color("b23a30"), Color("2f5f9c"), Color("e0e0dc"), Color("3a3a3c"), Color("2f7a4e"), Color("c9a03a"), Color("7c8a94")]), car_mat)
	# dừa sau bãi
	if palm.size() == 2:
		var list: Array = []
		for q: Array in [[3143, 254], [3153, 252.5], [3166, 251], [3176, 249.5], [3186, 243], [3197, 235], [3205, 227.5], [3211, 219], [3218, 207], [3222, 199], [3226, 190], [3200, 246], [3229, 228], [3302, 424], [3306, 446], [3318, 470], [3326, 484], [3338, 500], [1594, 3738], [1609, 3738.5], [1624, 3738], [1640, 3737.5], [1656, 3735.5], [1672, 3732], [1688, 3727], [962, 3160], [974, 3171], [984, 3178], [1000, 3190], [1014, 3203], [1028, 3209], [1043, 3216], [1764, 6241.5], [1790, 6283], [1748, 6235.5]]:
			var t := _on_sand(q)
			if t.origin.y < 0.8:
				continue
			t.basis = Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.72, 1.12))
			t.origin.y -= 0.15
			list.append(t)
		Solids.trunks(list, 0.22, 8.0)
		_multi("DuaBai", palm[0], list, 480.0, 0.0, 170.0)
		_multi("DuaBaiXa", palm[1], list, 960.0, 170.0, 2200.0, false)
	# bụi dứa dại, cây bụi quanh nhà
	var shrub := _shrub_mesh()
	var bushes: Array = []
	for g: Array in [[3190, 262, 34.0], [3236, 214, 20.0], [3228, 252, 14.0], [3338, 474, 20.0], [1640, 3756, 50.0], [985, 3224, 60.0]]:
		for k in 46:
			var q := Vector2(g[0], -float(g[1])) + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * float(g[2])
			var y := terrain.height_at(q.x, q.y)
			if y < 2.0 or terrain.bay.mask(q.x, q.y, "pave") > 120 or terrain.bay.mask(q.x, q.y, "sand") > 90:
				continue
			bushes.append(_spin(q, y - 0.05, _rng.randf_range(1.0, 2.1)))
	_multi("BuiCay", shrub, bushes, 240.0, 0.0, 240.0, false, PackedColorArray(), PackedColorArray(), leaf_mat)


## Đá tảng: Ba Trái Đào có năm sáu tảng lớn trên cát (ảnh vệ tinh), vài hòn ở đầu các bãi khác.
func _boulders() -> void:
	for q: Array in [[5780, 7053, 2.6], [5792, 7049, 3.0], [5802, 7041, 3.6], [5806, 7027, 3.0], [5815, 7021, 3.8], [5774, 7045, 1.2], [5797, 7034, 1.3], [3139, 246, 1.7], [3143, 243, 1.1], [3213, 190, 1.6], [3296, 403, 1.5], [3341, 514, 1.8], [1583, 3729, 1.4], [1693, 3712, 1.8], [1690, 3707, 1.2]]:
		var c := _g(q)
		var r: float = q[2]
		var at := _v(c, terrain.height_at(c.x, c.y) + r * 0.12)
		var fast := FastNoiseLite.new()
		fast.seed = int(q[0])
		fast.frequency = 0.9
		var put := func(u: int, v: int) -> Vector3:
			var a := TAU * (u % 12) / 12.0
			var b := PI * (v / 7.0 - 0.5)
			var d := Vector3(cos(b) * cos(a) * 1.15, sin(b) * 0.72, cos(b) * sin(a) * 0.9)
			return at + d * r * (1.0 + 0.32 * fast.get_noise_3dv(d))
		for u in 12:
			for v in range(1, 7):
				var p := [put.call(u, v), put.call(u + 1, v), put.call(u + 1, v + 1), put.call(u, v + 1)]
				var n: Vector3 = ((p[2] - p[0]) as Vector3).cross(p[3] - p[1]).normalized()
				if n.dot((p[0] + p[2]) * 0.5 - at) < 0.0:
					n = -n
				_quad("karst", p[0], p[1], p[2], p[3], n, Color(0, 1, 0, 0.55 + 0.07 * v))
				_solid(p[0], p[1], p[2], p[3])


## Phao tiêu hai bên luồng (TRANG TRÍ): xanh bên phải, đỏ bên trái khi đi từ bến Bèo ra.
func _buoys() -> void:
	var lists := [[], []]
	var seen: Array[Vector2] = []
	for r: Dictionary in bay.routes:
		for q: Array in _walk(_line(r.points), 420.0, 240.0):
			var p: Vector2 = q[0]
			if seen.any(func(o: Vector2) -> bool: return o.distance_to(p) < 260.0):
				continue
			seen.append(p)
			var o := Vector2(-q[1].y, q[1].x)
			for s in 2:
				var g := p + o * (24.0 if s == 0 else -24.0)
				if terrain.height_at(g.x, g.y) < -3.0:
					lists[s].append(Transform3D(Basis(), _v(g, SEA_Y)))
	for s in 2:
		_multi("PhaoTieu%d" % s, _model(_buoy_model.bind([Color("2f8a4a"), Color("c23a2a")][s])), lists[s], 960.0, 0.0, 1100.0, false)


func _folk() -> void:
	var adults := Crowd.ADULTS
	var put := func(p: Array, y := INF, yaw := INF) -> void:
		var q := _g(p)
		Crowd.add(adults[_rng.randi() % adults.size()], PackedVector3Array([_v(q, terrain.height_at(q.x, q.y) if is_inf(y) else y)]), _rng.randf() * TAU if is_inf(yaw) else yaw, _rng.randf() < 0.3, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	var stroll := func(a: Array, b: Array) -> void:
		var line := PackedVector3Array()
		for k in 7:
			var q := _g(a).lerp(_g(b), k / 6.0)
			line.append(_v(q, terrain.height_at(q.x, q.y)))
		Crowd.add(adults[_rng.randi() % adults.size()], line, 0.0, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	stroll.call([3160, 235], [3196, 206])
	stroll.call([3150, 238], [3180, 224])
	stroll.call([3300, 400], [3318, 460])
	stroll.call([1600, 3727], [1660, 3720])
	stroll.call([5774, 7036], [5790, 7022])
	for q: Array in [[3172, 231], [3189, 217], [3204, 229], [3181, 237], [3202, 306.5], [3204, 304.5], [3305, 430], [1630, 3728], [1648, 3734], [5782, 7030], [5788, 7034], [975, 3163]]:
		put.call(q)
	Crowd.add_group(_on_sand([3178, 226]).origin, 3, _rng)
	Crowd.add_group(_on_sand([3200, 224]).origin, 2, _rng)
	Crowd.add_group(_on_sand([1622, 3730]).origin, 3, _rng)
	for q: Array in [[1800, 6266], [1792, 6251], [1782, 6234], [1762, 6224]]:
		put.call(q, float(bay.road_y))
	put.call([1840, 6246], 1.51)
	put.call([1848, 6247], 1.51)
	put.call([1826, 6269], 1.51)
	put.call([5181, 8178], 0.12)
	put.call([5184, 8181], 0.12)
	# chủ bè
	var n := 0
	for r: Dictionary in bay.rafts:
		if r.cells.size() < 9 or n > 26:
			continue
		var a := deg_to_rad(float(r.a))
		var base := _stand(_g(r.at), Vector2(cos(a), -sin(a)), SEA_Y + 0.5)
		for c: Array in r.cells:
			if int(c[2]) == 1 and not r.houses.any(func(h: Array) -> bool: return absf(h[0] - c[0]) <= h[2] * 0.5 and absf(h[1] - c[1]) <= h[3] * 0.5):
				Crowd.add(adults[_rng.randi() % adults.size()], PackedVector3Array([base * Vector3(c[0] * CELL, 0, -c[1] * CELL)]), _rng.randf() * TAU, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
				n += 1
				break


func _night() -> void:
	for q: Array in [[3208, 257, 5.4, 14.0], [3222, 236, 5.6, 12.0], [3216, 224, 5.2, 13.0], [3182, 236, 5.0, 13.0], [3326, 436, 5.6, 13.0], [1669, 3748, 5.0, 13.0], [1620, 3740, 5.0, 14.0], [990, 3190, 5.0, 14.0], [1836, 6256, 4.0, 10.0], [1849, 6244, 5.0, 14.0], [1800, 6291, 4.4, 10.0], [1786, 6258, 4.6, 14.0], [1768, 6234, 4.6, 14.0], [1746, 421, 5.0, 14.0], [5178, 8180, 3.4, 11.0]]:
		var l := OmniLight3D.new()
		l.position = _v(_g(q), q[2])
		l.light_color = Color("ffd9a0")
		l.omni_range = q[3]
		_register(l)


## Lối đi bộ để tests/check_catco.gd --part=lanha đi thử.
func _walks() -> void:
	var on_land := func(pts: Array) -> PackedVector3Array:
		var out := PackedVector3Array()
		for q: Array in _walk(_line(pts), 1.0):
			out.append(_v(q[0], terrain.height_at(q[0].x, q[0].y)))
		return out
	for l: Dictionary in bay.landings:
		if not l.has("shore") or l.id == "viet-hai":
			continue
		var p := _g(l.game)
		var s := _g(l.shore)
		walk_paths.append(["phao %s lên bãi" % l.id, PackedVector3Array([_v(p, float(l.y)), _v(s, terrain.height_at(s.x, s.y) + 0.12)])])
	for k in bay.trails.size():
		var line := PackedVector3Array()
		for p: Array in bay.trails[k]:
			line.append(Vector3(p[0], p[2], -float(p[1])))
		walk_paths.append(["đường mòn Đảo Khỉ %d" % k, line])
	walk_paths.append(["bãi Cát Dứa 1", on_land.call([[3155, 241], [3175, 233], [3194, 217], [3206, 203]])])
	walk_paths.append(["sân sau bãi Cát Dứa 1", on_land.call([[3199, 226], [3207, 234], [3208, 247], [3222, 251], [3225, 262]])])
	walk_paths.append(["bãi Cát Dứa 2", on_land.call([[3299, 408], [3308, 436], [3313, 456], [3320, 480]])])
	walk_paths.append(["bãi Nam Cát", on_land.call([[1590, 3728], [1615, 3731], [1642, 3730.5], [1665, 3723]])])
	walk_paths.append(["bãi Ba Trái Đào", on_land.call([[5766, 7046], [5782, 7036], [5795, 7026]])])
	walk_paths.append(["Sandy Beach", on_land.call([[964, 3155], [980, 3171], [1000, 3187], [1020, 3204]])])
	walk_paths.append(["cầu tàu Việt Hải", PackedVector3Array([_v(_g([1849, 6245]), 1.51), _v(_g([1842, 6249.5]), 1.51), _v(_g([1832, 6260.8]), 1.51), _v(_g([1814, 6280]), 1.5), _v(_g([1806, 6283]), 1.75), _v(_g([1799, 6272]), 1.75), _v(_g([1789, 6240]), 1.75)])])
	var along := (_g([1862, 6249]) - _g([1841.5, 6232.5])).normalized()
	var o := along.orthogonal()
	var c := _g([1853.5, 6240])
	var ramp := PackedVector3Array()
	for q: Array in [[3.5, 0.2, 0.17], [2.6, -1.0, 0.17], [1.6, -1.0, 0.2], [-3.6, -1.0, 1.52], [-4.6, -1.6, 1.52], [-4.8, -5.0, 1.51]]:
		ramp.append(_v(c + along * float(q[0]) - o * float(q[1]), q[2]))
	walk_paths.append(["phao Việt Hải lên cầu", ramp])
	var road := MeshKit._round_open(_line(bay.road))
	var way := PackedVector3Array()
	for q: Array in _walk(road, 6.0, 4.0):
		if way.size() < 40:
			way.append(_v(q[0], float(bay.road_y)))
	walk_paths.append(["đường Việt Hải", way])
