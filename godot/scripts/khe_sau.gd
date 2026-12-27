class_name KheSau
extends PetrolKit
## Khu tái định cư Khe Sâu, thôn Hải Sơn, xã Trân Châu cũ (tools/khe_sau.py -> data/khe_sau.json): 54 căn nhà một tầng xếp bốn dãy, bếp sau, sân trước, ngõ bê tông.
## Vị trí, màu và cỡ từng mái, mái hiên, bếp: đọc trên Esri z18 và ảnh vệ tinh Google. Kiểu tường, cửa, bếp: ảnh Tuổi Trẻ 2012 (chỉ xem).
## ESTIMATED: mọi chiều cao, cửa mặt trước từng căn, hàng rào, vị trí cột điện. TRANG TRÍ: người, xe, dây phơi, chậu cây, luống rau, tấm biển đầu ngõ.
## Khung khu: x = u (dọc dãy nhà), z = -v (ngang dãy). Khung từng căn: gốc giữa chân mặt trước, x sang phải khi đứng ngoài ngõ nhìn vào, z ra ngõ.

const FLOOR := 0.30 # nền nhà cao hơn sân
const WALL_H := 3.25
const RISE := 1.75
const DEEP := 8.5
const MINT := Color("a9cdb4")
const CONC := Color("a39b88")
const DUST := Color("9d8c6d")
const NEWER := Color("b2b2ab")
const GREY := Color("9d9a92")
const ROOFS := {"R": "a9524c", "M": "5c3336", "J": "80564a", "B": "6f84a3", "K": "3d4046", "O": "b3644c", "T": "a34a3b", "S": "d9a487", "C": "ded6bf", "G": "a19d94", "L": "d5d8d6", "N": "b4d0c6", "W": "3f6d96"}

var town := {}
var _s := {} # hàng đang dựng
var _unit := {}
var _bikes: Array = []


static func load_khe_sau() -> Dictionary:
	if not FileAccess.file_exists("res://data/khe_sau.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/khe_sau.json"))


func raise_town(d: Dictionary, leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	town = d
	setup(leaves, noise_tex, cars, 5406)
	for row: String in ["A", "B", "C", "D"]:
		var list: Array = town.units.filter(func(q: Dictionary) -> bool: return q.row == row)
		for half in 2:
			var part := list.slice(half * 7, mini(half * 7 + 7, list.size()))
			_mass("Ks%s%d" % [row, half], _houses.bind(row, part), 2600.0, 210.0)
			_mass("KsBack%s%d" % [row, half], _backs.bind(row, part), 900.0, 150.0)
			_mass("KsYard%s%d" % [row, half], _yards.bind(row, part), 420.0, 130.0)
	_mass("KsStreet", _streets, 2600.0, 260.0)
	_mass("KsWalls", _end_walls, 900.0, 160.0)
	_mass("KsPoles", _poles, 700.0, 260.0)
	_bikes_fine(_bikes, car_mat, "KheSauBikes")
	_cars_here()
	_plants_here()
	_folk()
	_routes()


# ---------- khung ----------

func _pad(v: float) -> float:
	return float(town.pad[0]) + (v - float(town.pad[1])) * float(town.pad[2])


## Khung khu, gốc tại (u, v) và cao độ y.
func _site_at(u: float, v: float, y: float, yaw := 0.0) -> Transform3D:
	var gx: float = float(town.o[0]) + u * float(town.u[0]) + v * float(town.v[0])
	var gz: float = float(town.o[1]) + u * float(town.u[1]) + v * float(town.v[1])
	var x := Vector3(town.u[0], 0, -float(town.u[1])).normalized()
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(gx, y, -gz)) * Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)


func _row(row: String) -> Dictionary:
	var r: Dictionary = town.rows[row].duplicate()
	r.id = row
	r.s = 1.0 if row in ["A", "C"] else -1.0 # A, C quay mặt về phía -v
	r.pad = _pad(float(r.front))
	return r


## Vào khung một căn.
func _enter(q: Dictionary) -> void:
	_unit = q
	_s = _row(q.row)
	_xf = _site_at(float(q.u) + 4.0, _s.front, _s.pad, 0.0 if _s.s > 0 else PI)
	_rng.seed = 7000 + ("ABCD".find(q.row)) * 100 + int(q.n)


## Khoảng cách ra phía ngõ của tọa độ v; và x của tọa độ u trong căn hiện tại.
func _zv(v: float) -> float:
	return (float(_s.front) - v) * float(_s.s)


func _xu(u: float) -> float:
	return (u - float(_unit.u) - 4.0) * float(_s.s)


## Đổi [u0, u1, v0, v1] sang [x0, x1, z0, z1] của căn.
func _local(r: Array) -> Array:
	var a := _xu(r[0])
	var b := _xu(r[1])
	var c := _zv(r[2])
	var d := _zv(r[3])
	return [minf(a, b), maxf(a, b), minf(c, d), maxf(c, d)]


## Độ cao mặt nền (nghiêng nhẹ) so với gốc căn tại z.
func _dy(z: float) -> float:
	return _pad(float(_s.front) - z * float(_s.s)) - float(_s.pad)


func _mine(list: Array) -> Array:
	var c := float(_unit.u) + 4.0
	return list.filter(func(r: Array) -> bool: return absf((float(r[0]) + float(r[1])) * 0.5 - c) < 4.0 or (float(r[1]) - float(r[0]) > 10.0 and float(r[0]) >= c - 4.0 and float(r[0]) < c + 4.0))


func _hue(kind: String) -> Color:
	return Color(ROOFS[kind]).darkened(_rng.randf_range(-0.03, 0.07))


## Tường, cửa, cửa sổ của từng căn chọn cố định theo số nhà.
func _look() -> Dictionary:
	var k := _rng.randf()
	var wall := MINT
	if k > 0.52:
		wall = [Color("d9d3bd"), Color("cfe0d0"), Color("e3cf9d"), Color("b9cdd6"), Color("e6e3da"), Color("c4d5a8")][_rng.randi() % 6]
	return {"wall": wall.darkened(_rng.randf() * 0.06), "door": -1.0 if _rng.randf() < 0.6 else 1.0, "wood": [Color("6b4128"), Color("5a3520"), Color("7a4c2c"), Color("8d8f90")][mini(_rng.randi() % 5, 3)], "gate": _rng.randi() % 4}


# ---------- nhà chính ----------

func _houses(_row_id: String, part: Array) -> void:
	for q: Dictionary in part:
		_enter(q)
		_house_main(q)


func _roof_of(q: Dictionary) -> Dictionary:
	var k := "%s%d" % [q.row, int(q.n) - 1]
	match k:
		"B0": return {"front": 8.4, "y": 0.0, "col": Color(ROOFS.R)}
		"C13": return {"front": 2.6, "back": 3.4, "y": 0.55, "col": Color(ROOFS.K)}
		"D5": return {"front": 0.6, "back": 0.0, "y": 0.75, "col": Color("b34a44")}
	return {}


func _house_main(q: Dictionary) -> void:
	var st := _look()
	var wall: Color = st.wall
	var sp := _roof_of(q)
	var up: float = sp.get("y", 0.0)
	var kind := str(q.roof)
	var col: Color = sp.get("col", _hue(kind))
	var top := FLOOR + WALL_H + up
	var rise := RISE
	var zc := -DEEP * 0.5
	var first := int(q.n) == 1
	var last := int(q.n) == (12 if q.row == "D" else 14)
	# nền, chân tường
	_box3("concrete", Vector3(-4.0, -0.5, -DEEP), Vector3(4.0, FLOOR, 0.0), GREY)
	_top_q("tile", -4.0, 4.0, 0.0, 1.25, FLOOR - 0.12, Color("b08a72") if _rng.randf() < 0.5 else Color("a7a59b"))
	_face_q("concrete", -4.0, 4.0, -0.3, FLOOR - 0.12, 1.25, GREY)
	_solid(Vector3(-4, FLOOR - 0.12, 0), Vector3(4, FLOOR - 0.12, 0), Vector3(4, FLOOR - 0.12, 1.25), Vector3(-4, FLOOR - 0.12, 1.25))
	_solid(Vector3(-4, FLOOR - 0.12, 1.25), Vector3(4, FLOOR - 0.12, 1.25), Vector3(4, -0.05, 1.55), Vector3(-4, -0.05, 1.55))
	# mặt trước: cửa đi hai cánh và cửa sổ gỗ bốn ô, ô văng bê tông chạy trên cửa
	var dx: float = 1.55 * float(st.door)
	var wx := -1.75 * float(st.door)
	var dt := FLOOR - 0.12 + 2.35
	var gaps := [[dx - 0.75, dx + 0.75, FLOOR - 0.12, dt], [wx - 0.95, wx + 0.95, FLOOR + 0.85, FLOOR + 2.25]]
	_holed("wall", -4.0, 4.0, FLOOR - 0.12, top, 0.0, 1.0, gaps, wall, false)
	if _rng.randf() < 0.5:
		_plinth(dx, wall.darkened(0.28))
	_hit3(Vector3(-4.0, -0.3, -DEEP), Vector3(4.0, top, 0.0))
	var wood: Color = st.wood
	_on(Vector3(dx, FLOOR - 0.12, -0.12), 0.0, func() -> void: _leaf_door(0.0, 0.0, 1.5, 2.33, wood, "", false))
	for s: float in [-1.0, 1.0]: # pa nô trên cánh cửa
		for r: Array in [[0.12, 0.95], [1.08, 2.18]]:
			_box3("trim", Vector3(dx + s * 0.375 - 0.24, FLOOR - 0.12 + float(r[0]), -0.075), Vector3(dx + s * 0.375 + 0.24, FLOOR - 0.12 + float(r[1]), -0.055), wood.lightened(0.07))
	_win(wx, FLOOR + 0.85, 1.9, 1.4, 0.13, {"frame": wood, "cols": 4, "reveal": wall, "grille": true, "lit": 0.45, "transom": 0.98, "bars": wood.lightened(0.2)})
	_box3("trim", Vector3(wx - 1.05, FLOOR + 0.77, 0.0), Vector3(wx + 1.05, FLOOR + 0.85, 0.1), WHITE_TRIM.darkened(0.08))
	_box3("wall", Vector3(-3.85, FLOOR + 2.44, 0.0), Vector3(3.85, FLOOR + 2.54, 0.62), wall.darkened(0.08))
	_box3("wall", Vector3(-3.85, FLOOR + 2.54, 0.55), Vector3(3.85, FLOOR + 2.64, 0.62), wall.darkened(0.05))
	_label(str(int(q.n) + int([0, 14, 28, 42]["ABCD".find(q.row)])), Vector3(dx, dt + 0.045, 0.02), Vector3.BACK, 0.13, 0.4, Color("23407c"), 22.0, 6)
	_box3("bulb", Vector3(dx + 0.95, FLOOR + 1.95, 0.0), Vector3(dx + 1.07, FLOOR + 2.1, 0.1), Color("fff0d0"))
	# mặt sau
	var back := -DEEP - float(sp.get("back", 0.0))
	_on(Vector3(0, 0, -DEEP), PI, func() -> void:
		_face_q("wall", -4.0, 4.0, -0.3, top, 0.0, wall.lerp(GREY, 0.35))
		_leaf_door(-1.6, 0.0, 0.85, 2.2 + FLOOR, wood.darkened(0.1), "", false)
		_pane(1.7, FLOOR + 1.0, 1.3, 1.1, 0.03, 1.0, 3, wood))
	# mái hai dốc, sóng tôn chạy theo dốc
	var fz: float = sp.get("front", 0.55)
	var ridge := Vector3(0, top + rise, zc)
	var slope := rise / (DEEP * 0.5 + 0.35)
	var mat := "sheet"
	var lo_f := top + rise - (0.55 - zc) * slope
	for s: float in [1.0, -1.0]:
		var e := 0.55 if s > 0 else -DEEP - 0.4
		var ye := top + rise - absf(e - zc) * slope
		_quad(mat, Vector3(-4, ye, e), Vector3(4, ye, e), Vector3(4, ridge.y, zc), Vector3(-4, ridge.y, zc), Vector3(0, 1, s * slope).normalized(), col if s > 0 else col.darkened(0.04))
		_box3("trim", Vector3(-4.0, ye - 0.14, e - 0.05), Vector3(4.0, ye - 0.01, e + 0.05), Color("b9b2a4"))
	if fz > 1.0: # dốc trước kéo dài ra hiên
		var y2 := lo_f - (fz - 0.55) * 0.13
		_quad(mat, Vector3(-4, y2, fz), Vector3(4, y2, fz), Vector3(4, lo_f - 0.03, 0.5), Vector3(-4, lo_f - 0.03, 0.5), Vector3(0, 1, 0.13).normalized(), col)
		_box3("trim", Vector3(-4, y2 - 0.12, fz - 0.05), Vector3(4, y2, fz + 0.02), Color("a6a196"))
		for x: float in [-3.85, 0.0, 3.85]:
			for z: float in ([fz - 0.15] if fz < 5.0 else [fz - 0.15, fz * 0.5]):
				_strut(Vector3(x, _dy(z) - 0.1, z), Vector3(x, lo_f - (z - 0.55) * 0.13 - 0.04, z), 0.09, Color("7d8386"))
				_post_hit(Vector3(x, _dy(z), z), 0.07, 2.4)
	if sp.has("back"): # mái sau kéo dài
		var yb := top + rise - absf(-DEEP - 0.4 - zc) * slope
		var zb := back - 0.1
		if zb < -DEEP - 1.0:
			_quad(mat, Vector3(-4, yb - 0.35, zb), Vector3(4, yb - 0.35, zb), Vector3(4, yb - 0.03, -DEEP - 0.3), Vector3(-4, yb - 0.03, -DEEP - 0.3), Vector3(0, 1, -0.1).normalized(), col)
			_box3("wall", Vector3(-3.95, -0.3, zb + 0.15), Vector3(3.95, yb - 0.4, zb + 0.3), GREY)
	if q.row == "C" and int(q.n) == 14: # tấm kính ô vuông nửa mái sau (ảnh Google)
		for i in 6:
			for j in 4:
				var a := Vector2(-3.7 + 1.22 * i, zc - 0.45 - 1.02 * j)
				var y0 := func(z: float) -> float: return top + rise - absf(z - zc) * slope + 0.05
				_quad("glass", Vector3(a.x, y0.call(a.y), a.y), Vector3(a.x + 1.08, y0.call(a.y), a.y), Vector3(a.x + 1.08, y0.call(a.y - 0.88), a.y - 0.88), Vector3(a.x, y0.call(a.y - 0.88), a.y - 0.88), Vector3(0, 1, -slope).normalized(), Color("8fa3ad"))
	elif kind in ["R", "O"] and _rng.randf() < 0.7:
		_box3("trim", Vector3(-4.0, ridge.y - 0.02, zc - 0.16), Vector3(4.0, ridge.y + 0.05, zc + 0.16), col.darkened(0.12))
	else: # úp nóc nhạt màu (dãy C, D)
		_box3("trim", Vector3(-4.0, ridge.y - 0.02, zc - 0.17), Vector3(4.0, ridge.y + 0.055, zc + 0.17), Color("cfa39d"))
	# tường hồi nhô quá mái: chung giữa hai căn, đầu dãy có thêm một tường
	var left := first if float(_s.s) > 0 else last
	var right := last if float(_s.s) > 0 else first
	var verge := Color("d3aaa2") if kind != "R" or q.row != "A" else Color("c98a83")
	_gable_wall(4.0 - 0.02 if not right else 4.0, top, rise, zc, slope, wall, verge, right, up)
	if left:
		_gable_wall(-4.0, top, rise, zc, slope, wall, verge, true, up)
	if left or right: # tường đầu dãy: dải tường liền màu, ô thoáng
		var x := 4.0 if right else -4.0
		var sx := 1.0 if right else -1.0
		_on(Vector3(x, 0, zc), PI * 0.5 * sx, func() -> void:
			_face_q("wall", -DEEP * 0.5, DEEP * 0.5, -0.4, top, 0.125, wall)
			_face_q("wall", -DEEP * 0.5, DEEP * 0.5, -0.4, FLOOR + 0.45, 0.135, wall.darkened(0.3))
			for e: float in [-1.0, 1.0]:
				for i in 3:
					_box3("trim", Vector3(e * 0.28 - 0.2, top + 0.42 + 0.13 * i, 0.125), Vector3(e * 0.28 + 0.2, top + 0.47 + 0.13 * i, 0.165), WHITE_TRIM.darkened(0.12)))
		_hit3(Vector3(minf(x, x + sx * 0.13), -0.3, -DEEP), Vector3(maxf(x, x + sx * 0.13), top, 0.0))


## Chân tường sơn sẫm, chừa cửa đi.
func _plinth(dx: float, col: Color) -> void:
	for r: Array in [[-4.0, dx - 0.82], [dx + 0.82, 4.0]]:
		_face_q("wall", r[0], r[1], FLOOR - 0.12, FLOOR + 0.38, 0.012, col)


## Tường hồi dày 22 cm nhô khỏi mái, mép trên gấp theo hai dốc; `open`: mặt ngoài trống (đầu dãy) thì tường kín xuống nền.
func _gable_wall(x: float, top: float, rise: float, zc: float, slope: float, wall: Color, verge: Color, open: bool, up: float) -> void:
	const T := 0.11
	var z0 := -DEEP - 0.45
	var z1 := 0.6
	var over := 0.24
	var y := func(z: float) -> float: return top + rise - absf(z - zc) * slope
	for s: float in [1.0, -1.0]:
		var e := z1 if s > 0 else z0
		var ye: float = y.call(e)
		var yr: float = y.call(zc)
		var lo := 0.0 if up == 0.0 else 1.1
		for f: float in [-1.0, 1.0]:
			_quad("wall", Vector3(x + f * T, ye - 0.18 - lo, e), Vector3(x + f * T, yr - 0.6 - lo, zc), Vector3(x + f * T, yr + over, zc), Vector3(x + f * T, ye + over, e), Vector3(f, 0, 0), wall.lerp(verge, 0.55) if not open else wall)
		_quad("trim", Vector3(x - T - 0.03, ye + over, e), Vector3(x + T + 0.03, ye + over, e), Vector3(x + T + 0.03, yr + over, zc), Vector3(x - T - 0.03, yr + over, zc), Vector3(0, 1, s * slope).normalized(), verge)
		_quad("trim", Vector3(x - T, ye - 0.18 - lo, e), Vector3(x + T, ye - 0.18 - lo, e), Vector3(x + T, ye + over, e), Vector3(x - T, ye + over, e), Vector3(0, 0, s), verge)
	if open:
		var f := signf(x)
		for e: float in [0.0, -DEEP]:
			_quad("wall", Vector3(x + f * 0.112, top - 0.3, e), Vector3(x + f * 0.112, top - 0.3, zc), Vector3(x + f * 0.112, float(y.call(zc)) + 0.1, zc), Vector3(x + f * 0.112, float(y.call(e)) + 0.1, e), Vector3(f, 0, 0), wall)


# ---------- mái hiên, bếp, sân sau ----------

func _backs(row: String, part: Array) -> void:
	for q: Dictionary in part:
		_enter(q)
		_look()
		_porches(row)
		_kitchens(row)


## Mái tôn trên cột thép. Cao y0 phía nhà, y1 phía ngoài.
func _lean_to(r: Array, y0: float, y1: float, kind: String, posts := true) -> void:
	var col := _hue(kind)
	var mat := "roof" if kind == "T" else "sheet"
	if kind == "W":
		for x: float in [r[0], (r[0] + r[1]) * 0.5, r[1]]:
			for z: float in [r[2], r[3]]:
				_strut(Vector3(x, _dy(z) - 0.05, z), Vector3(x, 2.45, z), 0.05, Color("8a8f91"))
		for i in 6:
			for j in 4:
				var h := func(a: int, b: int) -> Vector3: return Vector3(lerpf(r[0], r[1], a / 6.0), 2.45 - 0.16 * sin(PI * a / 3.0) * sin(PI * b / 4.0) - 0.04 * ((a + b) % 2), lerpf(r[2], r[3], b / 4.0))
				_quad("plain", h.call(i, j), h.call(i + 1, j), h.call(i + 1, j + 1), h.call(i, j + 1), Vector3.UP, col.darkened(0.08 * ((i + j) % 2)))
		return
	var n := Vector3(0, float(r[3]) - float(r[2]), y0 - y1).normalized()
	_quad(mat, Vector3(r[0], y1, r[3]), Vector3(r[1], y1, r[3]), Vector3(r[1], y0, r[2]), Vector3(r[0], y0, r[2]), n, col)
	_box3("trim", Vector3(r[0], y1 - 0.1, float(r[3]) - 0.04), Vector3(r[1], y1 - 0.005, float(r[3]) + 0.03), col.darkened(0.25))
	for s in 2:
		var x: float = r[s]
		_strut(Vector3(x, y0 - 0.05, r[2]), Vector3(x, y1 - 0.05, r[3]), 0.08, col.darkened(0.2))
	for k in range(1, 3):
		var t := k / 3.0
		_strut(Vector3(r[0], lerpf(y0, y1, t) - 0.05, lerpf(r[2], r[3], t)), Vector3(r[1], lerpf(y0, y1, t) - 0.05, lerpf(r[2], r[3], t)), 0.05, Color("8f9496"))
	if posts:
		for x: float in [float(r[0]) + 0.1, float(r[1]) - 0.1]:
			var z: float = float(r[3]) - 0.12
			_strut(Vector3(x, _dy(z) - 0.1, z), Vector3(x, y1 - 0.05, z), 0.075, Color("858b8e"))
			_post_hit(Vector3(x, _dy(z), z), 0.06, 2.2)


func _porches(row: String) -> void:
	for p: Array in town.porch.get(row, []):
		if absf((float(p[0]) + float(p[1])) * 0.5 - float(_unit.u) - 4.0) > 3.9:
			continue
		if row == "B" and int(_unit.n) == 1: # mái chính kéo ra hiên
			continue
		var r := _local([p[0], p[1], _s.front, p[2]])
		r[2] = 0.05
		r[0] = maxf(r[0], -3.9)
		r[1] = minf(r[1], 3.9)
		_lean_to(r, 3.18, 3.18 - 0.13 * float(r[3]) - 0.1, p[3])
	var k := 0
	for p: Array in _mine(town.awn.get(row, [])):
		var r := _local(p)
		var y := 2.42 - 0.12 * (k % 3)
		_lean_to(r, y, y - 0.12, p[4])
		if p[4] != "W":
			for x: float in [float(r[0]) + 0.1, float(r[1]) - 0.1]:
				_strut(Vector3(x, _dy(r[2]) - 0.1, float(r[2]) + 0.1), Vector3(x, y - 0.05, float(r[2]) + 0.1), 0.07, Color("858b8e"))
		k += 1


func _kitchens(row: String) -> void:
	var k := 0
	for p: Array in _mine(town.yard.get(row, [])):
		var r := _local(p) # z âm: sau nhà
		r[0] = maxf(r[0], -3.88)
		r[1] = minf(r[1], 3.88)
		r[2] = maxf(r[2], -absf(float(_s.wall) - float(_s.front)) + 0.12)
		r[3] = minf(r[3], -DEEP - 0.02)
		if r[1] - r[0] < 0.6 or r[3] - r[2] < 0.6:
			continue
		var touches: bool = r[3] > -DEEP - 1.0
		if p[4] == "G":
			_grey_hut(r, 2.25 + 0.08 * (k % 3))
		else:
			var hi: float = (2.95 if touches else 2.62) - 0.07 * (k % 4)
			var lo := hi - 0.09 * (float(r[3]) - float(r[2])) - 0.06
			if touches:
				r[3] = -DEEP - 0.02
			var col := _hue(p[4])
			_quad("roof" if p[4] == "T" else "sheet", Vector3(r[0], hi, r[3]), Vector3(r[1], hi, r[3]), Vector3(r[1], lo, r[2]), Vector3(r[0], lo, r[2]), Vector3(0, float(r[3]) - float(r[2]), lo - hi).normalized(), col)
			_box3("trim", Vector3(r[0], lo - 0.09, float(r[2]) - 0.03), Vector3(r[1], lo - 0.005, float(r[2]) + 0.04), col.darkened(0.25))
			var open: bool = p[4] in ["C", "N", "L", "B"]
			for s in 2:
				var x: float = r[s]
				var f := 1.0 if s else -1.0
				_quad("trim", Vector3(x, hi - 0.1, r[3]), Vector3(x, lo - 0.1, r[2]), Vector3(x, lo + 0.01, r[2]), Vector3(x, hi + 0.01, r[3]), Vector3(f, 0, 0), col.darkened(0.2))
				if open:
					for z: float in [float(r[2]) + 0.1, float(r[3]) - 0.1]:
						_strut(Vector3(x - f * 0.1, _dy(z) - 0.1, z), Vector3(x - f * 0.1, lo - 0.02 if z < float(r[3]) - 0.5 else hi - 0.02, z), 0.07, Color("858b8e"))
				else:
					_quad("plaster", Vector3(x - f * 0.06, -0.4, r[3]), Vector3(x - f * 0.06, -0.4, r[2]), Vector3(x - f * 0.06, lo - 0.02, r[2]), Vector3(x - f * 0.06, hi - 0.02, r[3]), Vector3(f, 0, 0), GREY)
			if not open:
				_face_q("plaster", float(r[0]) + 0.06, float(r[1]) - 0.06, -0.4, lo - 0.02, float(r[2]) + 0.06, GREY.darkened(0.04), -1.0)
				if not touches:
					_face_q("plaster", float(r[0]) + 0.06, float(r[1]) - 0.06, -0.4, hi - 0.02, float(r[3]) - 0.06, GREY, 1.0)
					var m := (float(r[0]) + float(r[1])) * 0.5
					_face_q("trim", m - 0.4, m + 0.4, 0.0, 1.95, float(r[3]) - 0.05, Color("4b3a30"))
				_hit3(Vector3(r[0], -0.3, r[2]), Vector3(r[1], lo, r[3]))
		k += 1
	# bể nước, lu, dây phơi
	var used: Array = _mine(town.yard.get(row, [])).map(func(p: Array) -> Array: return _local(p))
	var zb: float = -absf(float(_s.wall) - float(_s.front))
	for i in 1 + _rng.randi() % 2:
		var c := Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(zb + 0.9, -DEEP - 1.4))
		var y := _dy(c.y) - 0.1
		for r: Array in used:
			if c.x > float(r[0]) - 0.6 and c.x < float(r[1]) + 0.6 and c.y > float(r[2]) - 0.6 and c.y < float(r[3]) + 0.6:
				y = 3.0
		if y < 2.0:
			_box3("concrete", Vector3(c.x - 0.6, y, c.y - 0.6), Vector3(c.x + 0.6, 1.25, c.y + 0.6), GREY.darkened(0.05))
			_hit3(Vector3(c.x - 0.6, y, c.y - 0.6), Vector3(c.x + 0.6, 2.5, c.y + 0.6))
			_tank(c, 1.25, 0.5, 1.25, [Color("2f5fb8"), Color("c9ced0"), Color("d8dcdc")][_rng.randi() % 3])
		elif i == 0:
			for a: float in [-0.45, 0.45]:
				_strut(Vector3(c.x + a, 2.2, c.y - 0.4), Vector3(c.x + a, 3.12, c.y - 0.4), 0.06, Color("7e8486"))
				_strut(Vector3(c.x + a, 2.2, c.y + 0.4), Vector3(c.x + a, 3.12, c.y + 0.4), 0.06, Color("7e8486"))
			_box3("steel", Vector3(c.x - 0.52, 3.12, c.y - 0.48), Vector3(c.x + 0.52, 3.18, c.y + 0.48), Color("7e8486"))
			_tank(c, 3.18, 0.46, 1.15, [Color("2f5fb8"), Color("c9ced0"), Color("d8dcdc")][_rng.randi() % 3])
	# tường ngăn sân sau hai căn
	if int(_unit.n) != (12 if row == "D" else 14):
		var x := 4.0 * float(_s.s)
		_box3("plaster", Vector3(x - 0.06, -0.4, zb), Vector3(x + 0.06, 1.95, -DEEP), GREY.lightened(0.06))
		_solid(Vector3(x, -0.3, zb), Vector3(x, -0.3, -DEEP), Vector3(x, 1.95, -DEEP), Vector3(x, 1.95, zb))


## Bếp, nhà vệ sinh xây vữa xám mái bằng chìa ra (ảnh 2012): cửa gỗ, hai ô thoáng.
func _grey_hut(r: Array, h: float) -> void:
	var x0: float = r[0] + 0.15
	var x1: float = r[1] - 0.15
	var z0: float = r[2] + 0.1
	var z1: float = r[3] - 0.25
	_box3("plaster", Vector3(x0, -0.4, z0), Vector3(x1, h, z1), GREY)
	_box3("concrete", Vector3(r[0], h, r[2]), Vector3(r[1], h + 0.11, r[3]), GREY.darkened(0.06))
	_hit3(Vector3(x0, -0.3, z0), Vector3(x1, h + 0.1, z1))
	var w := x1 - x0
	var dx := x0 + 0.55
	_face_q("trim", dx - 0.38, dx + 0.38, 0.0, 1.95, z1 + 0.012, Color("6b4a33"))
	if w > 2.0:
		for k in 2:
			var c := x0 + w * (0.55 + 0.27 * k)
			_face_q("glass", c - 0.24, c + 0.24, 1.15, 1.75, z1 + 0.012, Color("2b2f31"))
			for i in 4:
				_box3("trim", Vector3(c - 0.24 + 0.16 * i - 0.012, 1.15, z1 + 0.012), Vector3(c - 0.24 + 0.16 * i + 0.012, 1.75, z1 + 0.025), Color("a7a49b"))


# ---------- sân trước ----------

func _yards(row: String, part: Array) -> void:
	for q: Dictionary in part:
		_enter(q)
		var st := _look()
		_front_yard(row, st)


func _ground_q(mat: String, x0: float, x1: float, z0: float, z1: float, up: float, col: Color) -> void:
	_quad(mat, Vector3(x0, _dy(z0) + up, z0), Vector3(x1, _dy(z0) + up, z0), Vector3(x1, _dy(z1) + up, z1), Vector3(x0, _dy(z1) + up, z1), Vector3.UP, col)


func _front_yard(row: String, st: Dictionary) -> void:
	var zf := _zv(_s.fence)
	var zk := _zv(_s.kerb)
	var dx: float = 1.55 * float(st.door)
	var deep := 3.6
	for p: Array in town.porch.get(row, []):
		if absf((float(p[0]) + float(p[1])) * 0.5 - float(_unit.u) - 4.0) < 3.9:
			deep = maxf(deep, absf(float(p[2]) - float(_s.front)))
	if row == "B" and int(_unit.n) == 1:
		deep = zf - 0.3
	deep = minf(deep, zf - 0.25)
	# sân xi măng dưới hiên, lối vào, vỉa hè nhô 12 cm
	_ground_q("concrete", -4.0, 4.0, 1.25, deep, -0.02, CONC.darkened(_rng.randf() * 0.1))
	_ground_q("concrete", dx - 0.95, dx + 0.95, deep, zf, -0.02, CONC)
	_solid(Vector3(-4, -0.02, 1.25), Vector3(4, -0.02, 1.25), Vector3(4, _dy(zf) - 0.02, zf), Vector3(-4, _dy(zf) - 0.02, zf))
	var y0 := _dy(zf)
	for s: float in [-1.0, 1.0]: # luống đất hai bên lối vào
		var a := -4.0 if s < 0 else dx + 0.95
		var b := dx - 0.95 if s < 0 else 4.0
		if b - a < 0.4:
			continue
		_ground_q("soil", a, b, deep, zf, -0.01, Color("6e5a41"))
		_box3("trim", Vector3(b if s < 0 else a - 0.08, y0 - 0.1, deep), Vector3(b + 0.08 if s < 0 else a, y0 + 0.08, zf), Color("a99f8d"))
		var veg := _rng.randf() < 0.45
		var n := int((b - a) * (zf - deep) * (1.5 if veg else 0.75))
		for i in n:
			var p := Vector3(_rng.randf_range(a + 0.35, b - 0.35), 0, _rng.randf_range(deep + 0.35, zf - 0.4))
			var size := _rng.randf_range(0.28, 0.45) if veg else _rng.randf_range(0.45, 1.05)
			p.y = _dy(p.z) - 0.03 - 0.12 * size
			_bush(_xf * p, size)
	# vỉa hè, bó vỉa, rãnh có nắp đan, hố trồng cây
	_box3("slab", Vector3(-4.0, _dy(zk) - 0.4, zf + 0.1), Vector3(4.0, y0 + 0.10, zk), CONC.lightened(0.06))
	_solid(Vector3(-4, y0 + 0.10, zf), Vector3(4, y0 + 0.10, zf), Vector3(4, y0 + 0.10, zk), Vector3(-4, y0 + 0.10, zk))
	_solid(Vector3(-4, y0 + 0.10, zk), Vector3(4, y0 + 0.10, zk), Vector3(4, _dy(zk), zk + 0.25), Vector3(-4, _dy(zk), zk + 0.25))
	_box3("concrete", Vector3(-4.0, _dy(zk) - 0.4, zk), Vector3(4.0, y0 + 0.11, zk + 0.14), Color("aaa598"))
	for i in 8:
		_box3("concrete", Vector3(-4.0 + i + 0.02, y0 + 0.10, zk - 0.62), Vector3(-3.0 + i - 0.02, y0 + 0.115, zk - 0.12), Color("a5a094").darkened(0.05 * (i % 2)))
	for i in 3:
		var c := [-3.0, -0.3, 2.7][i] as float
		if absf(c - dx) < 1.5 or _rng.randf() < 0.2:
			continue
		_top_q("soil", c - 0.75, c + 0.75, zf + 0.25, zf + 1.5, y0 + 0.112, Color("6b5840"))
		for e in 3:
			_bush(_xf * Vector3(c + _rng.randf_range(-0.5, 0.5), y0 + 0.06, zf + _rng.randf_range(0.5, 1.3)), _rng.randf_range(0.4, 1.1))
	_fence_front(st, dx, zf, y0)
	# tường ngăn hai sân
	if int(_unit.n) != (12 if row == "D" else 14):
		var x := 4.0 * float(_s.s)
		_box3("wall", Vector3(x - 0.055, -0.4, 1.3), Vector3(x + 0.055, 1.15, zf), (st.wall as Color).lerp(GREY, 0.4))
		_solid(Vector3(x, -0.2, 1.3), Vector3(x, -0.2, zf), Vector3(x, 1.15, zf), Vector3(x, 1.15, 1.3))
	# đồ dưới hiên
	var side := -signf(dx)
	if _rng.randf() < 0.62:
		var z := _rng.randf_range(2.4, maxf(2.5, deep - 1.0))
		_bikes.append(_xf * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4) + (PI if _rng.randf() < 0.5 else 0.0)), Vector3(side * _rng.randf_range(1.2, 2.8), 0.0, z)))
	if _rng.randf() < 0.5:
		var tz := 2.2
		_box3("trim", Vector3(side * 3.1 - 0.35, 0.44, tz - 0.35), Vector3(side * 3.1 + 0.35, 0.48, tz + 0.35), Color("3f6fb0"))
		_strut(Vector3(side * 3.1, 0.0, tz), Vector3(side * 3.1, 0.44, tz), 0.09, Color("3a5f94"))
		_stool(Vector3(side * 3.1, 0.0, tz + 0.85), PI, [Color("c8283a"), Color("2f63b5")][_rng.randi() % 2])
	if _rng.randf() < 0.45: # dây phơi
		var zz := minf(deep - 0.4, 3.2)
		var a := Vector3(-3.7, 2.05, zz)
		var b := Vector3(3.7, 2.05, zz)
		_strut(a, b, 0.012, Color("7c8083"))
		var x := -3.0 if side < 0 else 0.4
		for i in 5:
			var w := _rng.randf_range(0.38, 0.55)
			var h := _rng.randf_range(0.5, 0.85)
			_quad("plain", Vector3(x, 2.04 - h, zz + 0.04 * sin(i)), Vector3(x + w, 2.04 - h, zz - 0.03), Vector3(x + w, 2.04, zz), Vector3(x, 2.04, zz), Vector3.BACK, [Color("d7d9d6"), Color("8fa9c9"), Color("b84a4a"), Color("d8c27a"), Color("5d6f5b"), Color("d49bb0")][_rng.randi() % 6])
			x += w + 0.1
	for i in _rng.randi() % 4: # chậu cây sát tường
		var c := Vector3(-3.6 + 0.55 * i if side < 0 else 3.6 - 0.55 * i, FLOOR - 0.12, 0.35)
		_turned("trim", c, [[0.13, 0.0], [0.19, 0.3], [0.2, 0.32], [0.0, 0.29]], 9, [Color("a5583a"), Color("d8d5cc"), Color("6b7f8c")][_rng.randi() % 3])
		_bush(_xf * (c + Vector3(0, 0.24, 0)), _rng.randf_range(0.3, 0.5))
	if _rng.randf() < 0.2:
		_pennants([side * 3.7], 1.9, 0.3, ["vn"], 0.8)


## Hàng rào mặt ngõ: trụ gạch trát, chân tường thấp, song sắt hoặc tường hoa; cổng hai cánh mở vào trong.
func _fence_front(st: Dictionary, dx: float, zf: float, y0: float) -> void:
	var style: int = st.gate
	var wall: Color = (st.wall as Color).lerp(WHITE_TRIM, 0.35)
	var iron := [Color("4b6780"), Color("7f8588"), Color("3f6b4a"), Color("8a3b30")][style] as Color
	for s: float in [-1.0, 1.0]:
		var a := -3.95 if s < 0 else dx + 0.95
		var b := dx - 0.95 if s < 0 else 3.95
		if b - a < 0.3:
			continue
		var low := [0.55, 0.9, 0.4, 0.7][style] as float
		_box3("wall", Vector3(a, y0 - 0.3, zf - 0.06), Vector3(b, y0 + low, zf + 0.06), wall)
		_box3("trim", Vector3(a, y0 + low, zf - 0.09), Vector3(b, y0 + low + 0.06, zf + 0.09), wall.darkened(0.12))
		var hi := y0 + (1.45 if style != 1 else 1.3)
		for yy: float in [y0 + low + 0.16, hi - 0.1]:
			_box3("steel", Vector3(a, yy, zf - 0.015), Vector3(b, yy + 0.03, zf + 0.015), iron)
		var n := int((b - a) / 0.14)
		for k in n:
			var x := a + (b - a) * (k + 0.5) / n
			_box3("bars", Vector3(x - 0.008, y0 + low + 0.06, zf - 0.008), Vector3(x + 0.008, hi, zf + 0.008), iron)
		_solid(Vector3(a, y0 - 0.2, zf), Vector3(b, y0 - 0.2, zf), Vector3(b, hi, zf), Vector3(a, hi, zf))
		_box3("wall", Vector3((a if s < 0 else b) - 0.12, y0 - 0.3, zf - 0.12), Vector3((a if s < 0 else b) + 0.12, hi + 0.08, zf + 0.12), wall)
	for s: float in [-1.0, 1.0]: # trụ cổng, cánh cổng
		var x := dx + s * 1.02
		_box3("wall", Vector3(x - 0.15, y0 - 0.3, zf - 0.15), Vector3(x + 0.15, y0 + 1.75, zf + 0.15), wall)
		_box3("trim", Vector3(x - 0.2, y0 + 1.75, zf - 0.2), Vector3(x + 0.2, y0 + 1.83, zf + 0.2), wall.darkened(0.15))
		_post_hit(Vector3(x, y0, zf), 0.15, 1.7)
		_on(Vector3(dx + s * 0.86, y0, zf - 0.1), PI * 0.5, func() -> void:
			for yy: float in [0.08, 0.75, 1.42]:
				_box3("steel", Vector3(0.0, yy, -0.02), Vector3(0.82, yy + 0.045, 0.02), iron)
			for e: float in [0.0, 0.78]:
				_box3("steel", Vector3(e, 0.06, -0.02), Vector3(e + 0.045, 1.5, 0.02), iron)
			_face_q("steel", 0.04, 0.78, 0.1, 0.75, 0.0, iron.lightened(0.08))
			for k in 6:
				_box3("bars", Vector3(0.12 + 0.11 * k, 0.75, -0.008), Vector3(0.136 + 0.11 * k, 1.46, 0.008), iron))


# ---------- tường đầu dãy, tường giữa hai lô ----------

func _end_walls() -> void:
	var white := Color("dcdcd2")
	for pair: Array in [["A", "B"], ["C", "D"]]:
		var a: Dictionary = town.rows[pair[0]]
		var b: Dictionary = town.rows[pair[1]]
		var v := (float(a.wall) + float(b.wall)) * 0.5
		var u1 := 64.0 if pair[0] == "A" else 48.0
		_xf = _site_at(0, v, _pad(v))
		_box3("plaster", Vector3(-48.0, -0.4, -0.07), Vector3(64.0 if pair[0] == "A" else 64.0, 2.05, 0.07), GREY)
		_solid(Vector3(-48, -0.3, 0), Vector3(64, -0.3, 0), Vector3(64, 2.05, 0), Vector3(-48, 2.05, 0))
		for u: float in [-48.0, 64.0]: # tường quét vôi dọc hai ngõ đầu khu (ảnh 2012)
			var vs := [[float(a.back), v], [v, float(b.back)]]
			if u > 0 and pair[0] == "C":
				vs = [[float(a.back), v]]
			for q: Array in vs:
				_xf = _site_at(u, (float(q[0]) + float(q[1])) * 0.5, _pad(v))
				var h := absf(float(q[1]) - float(q[0])) * 0.5
				_box3("plaster", Vector3(-0.08, -0.5, -h), Vector3(0.08, 2.0, h), white)
				_box3("concrete", Vector3(-0.12, 2.0, -h), Vector3(0.12, 2.07, h), white.darkened(0.2))
				_solid(Vector3(0, -0.4, -h), Vector3(0, -0.4, h), Vector3(0, 2.0, h), Vector3(0, 2.0, -h))
		if u1 < 60.0: # vườn cuối dãy D: rào gạch thấp
			for q: Array in [[48.0, 102.1, 64.0, 102.1], [64.0, 78.0, 64.0, 102.1]]:
				var m := Vector2((q[0] + q[2]) * 0.5, (q[1] + q[3]) * 0.5)
				_xf = _site_at(m.x, m.y, _pad(m.y), 0.0 if q[1] == q[3] else PI * 0.5)
				var l := maxf(absf(q[2] - q[0]), absf(q[3] - q[1])) * 0.5
				_box3("plaster", Vector3(-l, -0.4, -0.06), Vector3(l, 0.95, 0.06), GREY.lightened(0.1))
				_solid(Vector3(-l, -0.3, 0), Vector3(l, -0.3, 0), Vector3(l, 0.95, 0), Vector3(-l, 0.95, 0))
	# hông sân trước ở đầu mỗi dãy
	for row: String in ["A", "B", "C", "D"]:
		var r := _row(row)
		for u: float in [-48.0, 48.0 if row == "D" else 64.0]:
			var v0 := float(r.front) - 1.3 * float(r.s)
			var v1 := float(r.fence)
			_xf = _site_at(u, (v0 + v1) * 0.5, float(r.pad))
			var h := absf(v1 - v0) * 0.5
			_box3("wall", Vector3(-0.07, -0.5, -h), Vector3(0.07, 1.3, h), Color("cfd8cb"))
			_box3("trim", Vector3(-0.1, 1.3, -h), Vector3(0.1, 1.36, h), Color("a9aea3"))
			_solid(Vector3(0, -0.4, -h), Vector3(0, -0.4, h), Vector3(0, 1.3, h), Vector3(0, 1.3, -h))


# ---------- ngõ ----------

func _streets() -> void:
	_xf = Transform3D.IDENTITY
	var lift := {"vao": 0.0, "ngo-tren": 0.0, "dau-bac": 0.004, "dau-nam": 0.004, "pho-a": 0.010, "pho-bc": 0.008, "pho-d": 0.012, "xom": -0.02}
	for r: Dictionary in town.roads:
		var n: int = r.p.size() / 3
		var hw := float(r.w) * 0.5
		var flat: bool = str(r.id).begins_with("pho-")
		var mat := "slab" if r.kind == "be-tong" else "soil"
		var ends := []
		for k in n:
			var u: float = r.p[k * 3]
			var v: float = r.p[k * 3 + 1]
			var a := Vector2(r.p[maxi(k - 1, 0) * 3], r.p[maxi(k - 1, 0) * 3 + 1])
			var b := Vector2(r.p[mini(k + 1, n - 1) * 3], r.p[mini(k + 1, n - 1) * 3 + 1])
			var o := (b - a).normalized().orthogonal()
			var side := []
			for s: float in [-1.0, 1.0]:
				var q := Vector2(u, v) - o * hw * s
				var y := float(r.p[k * 3 + 2]) + float(lift[r.id])
				if r.has("edge"):
					var e: Array = r.edge[k].slice(0 if s < 0.0 else 3)
					q = Vector2(e[0], e[1])
					y = e[2]
				if flat:
					y = _pad(q.y) + float(lift[r.id])
				side.append(_site_at(q.x, q.y, y).origin)
			var low := []
			for s: float in [-1.0, 1.0]:
				var q := Vector2(u, v) - o * (hw + 0.35) * s
				if r.has("edge"):
					q = Vector2(r.edge[k][0 if s < 0.0 else 3], r.edge[k][1 if s < 0.0 else 4]) - o * 0.35 * s
				low.append(_site_at(q.x, q.y, float(r.p[k * 3 + 2]) - 0.35).origin)
			ends.append([side, low, u, v])
		for k in n - 1:
			var p: Array = ends[k][0]
			var q: Array = ends[k + 1][0]
			var u: float = ends[k][2]
			var col := CONC
			if mat == "soil":
				col = Color("a08a66")
			elif r.id in ["vao", "ngo-tren"]:
				col = DUST if r.id == "vao" else Color("8f8b7b")
			elif r.id == "pho-bc" and u > -6.0:
				col = NEWER # nửa cuối phố giữa đổ bê tông mới, sáng hơn (ảnh Esri)
			elif int(u * 0.2 + float(ends[k][3]) * 0.2) % 3 == 0:
				col = CONC.darkened(0.035)
			_quad(mat, p[0], p[1], q[1], q[0], (Vector3(q[0] - p[0]).cross(p[1] - p[0])).normalized().abs(), col)
			_solid(p[0], p[1], q[1], q[0])
			for s in 2:
				_quad("concrete", p[s], q[s], ends[k + 1][1][s], ends[k][1][s], Vector3.UP, col.darkened(0.12))
			var cross := (absf(u + 54.5) < 4.5 or absf(u - 69.5) < 4.5) if flat else (str(r.id).begins_with("dau-") and (absf(float(ends[k][3]) + 16.0) < 4.5 or absf(float(ends[k][3]) - 46.6) < 4.5 or float(ends[k][3]) > 103.5))
			if mat == "slab" and k % 3 == 2 and not cross and not (r.has("edge") and k < 6): # khe co giãn 4,5 m
				var d: Vector3 = (Vector3(q[0]) - p[0]).normalized() * 0.02
				_quad("paint", Vector3(q[0]) - d + Vector3.UP * 0.006, Vector3(q[1]) - d + Vector3.UP * 0.006, Vector3(q[1]) + d + Vector3.UP * 0.006, Vector3(q[0]) + d + Vector3.UP * 0.006, Vector3.UP, col.darkened(0.42))
	# biển đầu ngõ (trang trí)
	var y := _h(_flat2(-93.4, -13.5))
	_xf = _site_at(-93.4, -13.5, y, PI * 0.12)
	_board2(2.6, 1.25, 0.95, Color("1f5fa8"), Color("8e9496"), [["THÔN HẢI SƠN", 0.15, Color.WHITE], ["KHU TÁI ĐỊNH CƯ KHE SÂU", 0.17, Color.WHITE], ["54 HỘ", 0.12, Color("ffe36a")]])
	_xf = Transform3D.IDENTITY


## Điểm (u, v) -> Vector2(x, z) thế giới.
func _flat2(u: float, v: float) -> Vector2:
	var p := _site_at(u, v, 0.0).origin
	return Vector2(p.x, p.z)


# ---------- cột điện ----------

func _poles() -> void:
	var lines := [[[-50.6, -14.2], [-18, -14.0], [14, -14.0], [46, -14.0], [66.4, -13.6]], [[-93.6, 42.6], [-62, 42.6], [-50.4, 43.0], [-18, 43.1], [14, 43.1], [46, 43.1], [66.3, 43.1]], [[-50.4, 105.6], [-18, 105.6], [14, 105.6], [46, 105.6], [66.2, 105.6]]]
	var d := Vector2(town.u[0], -float(town.u[1])).normalized()
	for l: Array in lines:
		var prev: Array = []
		for i in l.size():
			var p := _flat2(l[i][0], l[i][1])
			_xf = Transform3D.IDENTITY
			_pole(p, d, 7.6)
			var y := _h(p)
			var o := d.orthogonal()
			var tips := []
			for e: float in [-0.6, -0.2, 0.2, 0.6]:
				tips.append(_v(p + o * e, y + 7.42))
			tips.append(_v(p, y + 6.2))
			for k in prev.size():
				var a: Vector3 = prev[k]
				var b: Vector3 = tips[k]
				for s in 6:
					var t0 := s / 6.0
					var t1 := (s + 1) / 6.0
					var sag := a.distance_to(b) * 0.018
					_strut(a.lerp(b, t0) - Vector3.UP * sag * 4.0 * t0 * (1.0 - t0), a.lerp(b, t1) - Vector3.UP * sag * 4.0 * t1 * (1.0 - t1), 0.018 if k < 4 else 0.035, Color("26282a"))
			prev = tips
			if i % 2 == 0: # đèn ngõ
				_xf = _site_at(l[i][0], l[i][1], y + 5.4)
				var s := -1.0 if l[i][1] > 0.0 else 1.0
				_tube(Vector3.ZERO, Vector3(0, 0.45, s * 1.5), 0.035, 0.03, Color("9ea4a6"), "steel", 6)
				_box3("trim", Vector3(-0.14, 0.36, s * 1.5 - 0.3), Vector3(0.14, 0.48, s * 1.5 + 0.3), Color("b9bec0"))
				_box3("bulb", Vector3(-0.11, 0.335, s * 1.5 - 0.26), Vector3(0.11, 0.36, s * 1.5 + 0.26), Color("fff0cf"))
				_light(Vector3(0, -0.2, s * 1.7), 14.0, Color("ffe2b0"))
	_xf = Transform3D.IDENTITY


# ---------- cây, xe, người ----------

func _spot_uv(u: float, v: float) -> Array:
	var p := _flat2(u, v)
	return [p.x, -p.y]


func _plants_here() -> void:
	var trees := []
	for q: Array in town.trees:
		trees.append(_spot_uv(q[0], q[1]) + [_rng.randi() % 2, float(q[2]), float(q[2]) * _rng.randf_range(1.75, 2.1), _rng.randf() * TAU])
	_grow(trees)
	var put := func(u: float, v: float, k: float) -> void:
		var p := _flat2(u, v)
		_bush(Vector3(p.x, _h(p) - 0.05 - 0.12 * k, p.y), k)
	for i in 130: # vườn cuối dãy D, dải vườn giữa ngõ trên và phố A, hai lô cỏ phía bắc (ảnh vệ tinh); từng khóm là trang trí
		var z := i % 4
		if z == 0:
			put.call(_rng.randf_range(49.5, 63.0), _rng.randf_range(79.5, 101.0), _rng.randf_range(0.5, 1.5))
		elif z == 1:
			put.call(_rng.randf_range(-49.0, 65.0), _rng.randf_range(-33.0, -20.5), _rng.randf_range(0.5, 1.4))
		else:
			put.call(_rng.randf_range(-95.0, -61.0), _rng.randf_range(-8.0, 40.0) if z == 2 else _rng.randf_range(53.0, 102.0), _rng.randf_range(0.5, 1.3))
	for r in 7: # luống rau phía nam khu
		for c in 16:
			put.call(82.0 + r * 3.2, 25.0 + c * 1.35, _rng.randf_range(0.3, 0.42))
	for r in 5:
		for c in 12:
			put.call(-44.0 + c * 1.3, -32.0 + r * 1.9, _rng.randf_range(0.28, 0.4))
	_finish_bushes("KheSauBush")


func _cars_here() -> void:
	var cars := []
	for q: Array in [[-19.0, 44.6, 0.0, "e9ebea", 1], [-76.0, 48.6, PI, "8a2f2b", 0], [-60.0, 104.4, 0.0, "5b6d7c", 0]]:
		cars.append([_site_at(q[0], q[1], _pad(q[1]) + 0.01, PI * 0.5 + float(q[2])), Color(q[3]), q[4]])
	_cars_fine(cars, car_mat)


func _folk() -> void:
	var at := func(u: float, v: float, up := 0.0) -> Vector3: return _site_at(u, v, _pad(v) + 0.01 + up).origin
	_rng.seed = 771
	for q: Array in [[6.0, 45.2, 3], [10.0, -16.4, 2], [36.0, 108.0, 2], [-54.0, 20.0, 2]]:
		Crowd.add_group(at.call(q[0], q[1]), q[2], _rng)
	Crowd.add("nam_tre", PackedVector3Array([at.call(-46.0, 45.4), at.call(60.0, 45.4)]), 0.0, false, Color("4d6f9a"))
	Crowd.add("nu_tre", PackedVector3Array([at.call(62.0, -15.0), at.call(-50.0, -15.0)]), 0.0, false, Color("d2a0b2"))
	Crowd.add("nam_so_mi", PackedVector3Array([at.call(-50.0, 107.0), at.call(64.0, 107.0)]), 0.0, false, Color("d9d6c8"))


func _routes() -> void:
	var on := func(pts: Array) -> PackedVector3Array:
		var out := PackedVector3Array()
		for q: Array in pts:
			out.append(_site_at(q[0], q[1], float(q[2]) if q.size() > 2 else _pad(q[1]) + 0.01).origin)
		return out
	var ys := {}
	for r: Dictionary in town.roads:
		var line := []
		for k in range(1, r.p.size() / 3 - 1, 3):
			line.append([r.p[k * 3], r.p[k * 3 + 1], float(r.p[k * 3 + 2]) + 0.02])
		ys[r.id] = line
		walk_paths.append(["Khe Sâu: ngõ " + str(r.id), on.call(line)])
	for q: Dictionary in town.units: # từ ngõ qua cổng tới cửa từng căn thứ ba
		if (int(q.n) + "ABCD".find(q.row)) % 3 != 0:
			continue
		_enter(q)
		var st := _look()
		var dx: float = 1.55 * float(st.door)
		var out := PackedVector3Array()
		var zf := _zv(_s.fence)
		for p: Array in [[dx, _zv(_s.kerb) + 1.6, 0.0], [dx, zf + 1.4, 0.10], [dx, zf - 1.2, 0.0], [dx, 2.0, 0.0], [dx, 0.75, FLOOR - 0.12]]:
			out.append(_xf * Vector3(p[0], _dy(p[1]) + float(p[2]) + 0.01, p[1]))
		walk_paths.append(["Khe Sâu: vào sân căn %s%d" % [q.row, int(q.n)], out])
	_xf = Transform3D.IDENTITY
