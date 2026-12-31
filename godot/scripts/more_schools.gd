class_name MoreSchools
extends PetrolKit
## 14 cơ sở mầm non, tiểu học, THCS còn thiếu trên đảo (tools/more_schools.py -> data/more_schools.json): dãy lớp, cổng, hàng rào, sân chơi, sân bóng, ngõ vào.
## Vị trí, hình bao, màu mái, cổng: ảnh vệ tinh Esri z18. Màu tường, số tầng, kiểu cổng, biển tên: ảnh chụp các trường (chỉ xem). ESTIMATED: chiều cao, mặt sau, và cả mặt trước của
## Sơn Ca cơ sở 1, Chu Văn An, Hà Sen, Khe Sâu, Gia Luận (chưa có ảnh mặt đất). TRANG TRÍ: đồ chơi, cây, người. Trong lớp và tầng trên không vào được.
## Khung mỗi dãy: gốc giữa chân mặt trước, x sang phải khi đứng ngoài sân nhìn vào, z ra sân.

const FLOOR_H := 3.5
const GALLERY := 2.0
const YARD := Color("a8a49a")
const LANE := Color("a19c90")
const STYLES := {
	"son_ca": {"wall": "f0dfa6", "band": "8c4a38", "col": "e0ad3c", "door": "3f7fb5", "gate": "e8b63e", "board": "2a62b4", "ink": "fff6d8"},
	"vang": {"wall": "ecd28c", "band": "a4553d", "col": "f3ead2", "door": "2f6a63", "gate": "e5c36a", "board": "96201b", "ink": "ffe36a"},
	"kem": {"wall": "eedfb2", "band": "cf9d45", "col": "f4eedb", "door": "35608f", "gate": "84473a", "board": "96201b", "ink": "ffe36a"},
	"sao_bien": {"wall": "f1efe6", "band": "3f8fc4", "col": "f4f2ea", "door": "5fae4e", "gate": "8d8e8c", "board": "2b77b8", "ink": "ffffff"},
	"phu_long": {"wall": "ecc765", "band": "7c2f33", "col": "f0d78c", "door": "3d6f9c", "gate": "8c99a3", "board": "7c2027", "ink": "ffe36a"},
	"bac_ha": {"wall": "a9dcca", "band": "2f9c96", "col": "f2f4ee", "door": "e0803a", "gate": "58b9a8", "board": "1f8f8a", "ink": "ffffff"},
	"viet_hai": {"wall": "ecc863", "band": "b7472f", "col": "f3e3a8", "door": "2f62a8", "gate": "a92c26", "board": "a92c26", "ink": "ffd95a"}}
const FUN := ["d8402f", "f2b632", "3f9a4c", "2f7fc4", "ee7f2c", "8a57a8"]

var schools := {}
var _sch := {}
var _st_ := {} # bảng màu trường đang dựng


static func load_more_schools() -> Dictionary:
	if not FileAccess.file_exists("res://data/more_schools.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/more_schools.json"))


## Bỏ nhà cũ nằm trên sân trường, cắt phần chờm vào; dùng cho mọi danh sách nhà.
static func trim_houses(list: Array, d: Dictionary) -> Array:
	if d.is_empty():
		return list
	var out := []
	for b: Dictionary in list:
		if d.replaces.has(b.id):
			continue
		if d.trims.has(b.id):
			b = b.duplicate()
			b.polygons = [[d.trims[b.id]]]
		out.append(b)
	return out


static func rings(d: Dictionary) -> Array:
	return d.get("rings", []).map(func(r: Dictionary) -> Dictionary: return {"id": r.id, "polygons": [[r.ring]], "model": true})


## `only`: chỉ dựng các trường có tên trong danh sách (cảnh xem nhanh).
func raise_schools(d: Dictionary, leaves: Material, noise_tex: Texture2D, cars: Material, only: Array = []) -> void:
	schools = d
	setup(leaves, noise_tex, cars, 8701)
	var trees := []
	for s: Dictionary in d.sites:
		if not only.is_empty() and not only.has(s.id):
			continue
		_sch = s
		_st_ = STYLES[s.st]
		_rng.seed = hash(s.id)
		var tag := "Ms" + str(s.id).to_pascal_case()
		_mass(tag, _buildings, 2400.0, 230.0)
		_mass(tag + "Yard", _yard_all, 700.0, 160.0)
		for q: Array in s.get("trees", []):
			var r := float(q[2])
			trees.append([q[0], q[1], [0, 1, 4, 0][_rng.randi() % 4] if r > 2.6 else _rng.randi() % 2, r, r * _rng.randf_range(1.5, 1.75) + 1.4, _rng.randf() * TAU])
		_plants_round()
		_folk()
		_routes()
	_grow(trees)
	_finish_bushes("MoreSchoolBush")


# ---------- dãy nhà ----------

func _dir(a: Array, b: Array) -> Vector2:
	return (Vector2(b[0], b[1]) - Vector2(a[0], a[1])).normalized()


func _block_frame(b: Dictionary) -> float:
	var u := _dir(b.a, b.b)
	var m := (Vector2(b.a[0], b.a[1]) + Vector2(b.b[0], b.b[1])) * 0.5
	_front(m, Vector2(u.y, -u.x), float(b.get("y", _sch.level)))
	return Vector2(b.a[0], b.a[1]).distance_to(Vector2(b.b[0], b.b[1]))


func _buildings() -> void:
	for b: Dictionary in _sch.blocks:
		var w := _block_frame(b)
		var st := _st_
		if b.get("part", "") == "mn":
			_st_ = STYLES.sao_bien
		if b.k == "mai":
			_shed_roof(b, w)
		else:
			_block_house(b, w)
		_st_ = st


## Màu mái đo trên ảnh vệ tinh, hạ độ rực cho hợp ánh sáng trong game.
func _tile(hex: String) -> Color:
	var c := Color(hex)
	return c.lerp(Color(c.v, c.v, c.v) * 0.75, 0.22).darkened(0.2)


func _shed_roof(b: Dictionary, w: float) -> void:
	var d := float(b.d)
	var col := _tile(b.roof)
	var h := 2.9
	_quad("sheet", Vector3(-w * 0.5, h, 0), Vector3(w * 0.5, h, 0), Vector3(w * 0.5, h + 0.55, -d), Vector3(-w * 0.5, h + 0.55, -d), Vector3(0, 1, 0.12).normalized(), col)
	_quad("plain", Vector3(-w * 0.5, h - 0.05, 0), Vector3(w * 0.5, h - 0.05, 0), Vector3(w * 0.5, h + 0.5, -d), Vector3(-w * 0.5, h + 0.5, -d), Vector3.DOWN, Color("b9bfc0"))
	var n := maxi(1, roundi(w / 3.4))
	for k in n + 1:
		var x := -w * 0.5 + 0.12 + (w - 0.24) * k / n
		for z: float in [-0.12, 0.12 - d]:
			_strut(Vector3(x, -0.05, z), Vector3(x, h + 0.5 * (-z / d), z), 0.08, Color("8f9698"))
			_post_hit(Vector3(x, 0, z), 0.06, 2.6)
		_strut(Vector3(x, h - 0.04, -0.12), Vector3(x, h + 0.5, 0.12 - d), 0.06, Color("8f9698"))


## Mặt phẳng cửa sổ dán trên tường (khung nổi 2 cm, kính, đố): nhẹ hơn _win nhiều lần.
func _flat_win(x: float, y: float, w: float, h: float, z: float, frame: Color, cols := 3) -> void:
	_face_q("trim", x - w * 0.5, x + w * 0.5, y, y + h, z + 0.02, frame)
	var lit := Color("e7d2a4").darkened(_rng.randf() * 0.4) if _rng.randf() < 0.12 else Color.BLACK
	_face_q("pane", x - w * 0.5 + 0.07, x + w * 0.5 - 0.07, y + 0.07, y + h - 0.07, z + 0.012, lit) # hiện cả khi khung đã khuất ở xa
	_face_q("pane", x - w * 0.5 + 0.07, x + w * 0.5 - 0.07, y + 0.07, y + h - 0.07, z + 0.03, lit)
	for k in range(1, cols):
		var a := x - w * 0.5 + w * k / cols
		_face_q("trim", a - 0.03, a + 0.03, y, y + h, z + 0.036, frame)
	_face_q("trim", x - w * 0.5, x + w * 0.5, y + h * 0.7 - 0.025, y + h * 0.7 + 0.025, z + 0.036, frame)


func _flat_door(x: float, y: float, w: float, h: float, z: float, col: Color) -> void:
	_face_q("wall", x - w * 0.5, x + w * 0.5, y, y + h, z + 0.012, col)
	_face_q("trim", x - w * 0.5 - 0.06, x + w * 0.5 + 0.06, y, y + h + 0.06, z + 0.008, Color("f2f0e8"))
	for s: float in [-1.0, 1.0]:
		_face_q("trim", x + s * w * 0.25 - w * 0.18, x + s * w * 0.25 + w * 0.18, y + 0.12, y + h * 0.42, z + 0.022, col.lightened(0.12))
		_face_q("pane", x + s * w * 0.25 - w * 0.18, x + s * w * 0.25 + w * 0.18, y + h * 0.48, y + h * 0.93, z + 0.022, Color.BLACK)
	_face_q("trim", x - 0.012, x + 0.012, y, y + h, z + 0.026, col.darkened(0.4))


func _disc(mat: String, x: float, y: float, z: float, r: float, col: Color, n := 16) -> void:
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		_tri(mat, Vector3(x, y, z), Vector3(x + cos(a) * r, y + sin(a) * r, z), Vector3(x + cos(b) * r, y + sin(b) * r, z), Vector3.BACK, col)


## Vòm giữa hai cột: phần tường trên cung.
func _arch_span(x0: float, x1: float, spring: float, top: float, z: float, col: Color) -> void:
	var m := (x0 + x1) * 0.5
	var r := (x1 - x0) * 0.5
	var rise := minf(r * 0.75, top - spring - 0.12)
	const N := 10
	for k in N:
		var a := PI - PI * k / N
		var b := PI - PI * (k + 1) / N
		var p := Vector2(m + cos(a) * r, spring + sin(a) * rise)
		var q := Vector2(m + cos(b) * r, spring + sin(b) * rise)
		for s: float in [1.0, -1.0]:
			_quad("wall", Vector3(p.x, p.y, z + s * 0.12), Vector3(q.x, q.y, z + s * 0.12), Vector3(q.x, top, z + s * 0.12), Vector3(p.x, top, z + s * 0.12), Vector3(0, 0, s), col)
		_quad("wall", Vector3(p.x, p.y, z - 0.12), Vector3(q.x, q.y, z - 0.12), Vector3(q.x, q.y, z + 0.12), Vector3(p.x, p.y, z + 0.12), Vector3(-cos((a + b) * 0.5), -sin((a + b) * 0.5), 0), col.darkened(0.12))


func _inside_other(b: Dictionary, p: Vector3) -> bool:
	var g := _xf * p
	for o: Dictionary in _sch.blocks:
		if o == b or o.k == "mai":
			continue
		var a := Vector2(o.a[0], o.a[1])
		var e := Vector2(o.b[0], o.b[1])
		var u := (e - a).normalized()
		var q := Vector2(g.x, -g.z) - a
		var along := q.dot(u)
		var deep := -q.dot(Vector2(u.y, -u.x))
		if along > -0.2 and along < a.distance_to(e) + 0.2 and deep > -0.2 and deep < float(o.d) + 0.2:
			return true
	return false


func _block_house(b: Dictionary, w: float) -> void:
	var d := float(b.d)
	var fl := int(b.f)
	var open: bool = b.k == "lop"
	var wall := Color(b.get("wall", _st_.wall))
	var band := Color(_st_.band)
	var post := Color(_st_.col)
	var door := Color(_st_.door)
	var base := float(b.get("podium", 0.3))
	var gal := minf(GALLERY, d * 0.3) if open else 0.0
	var top := base + fl * FLOOR_H
	var h := w * 0.5
	var n := maxi(1, roundi(w / 3.9))
	var bay := w / n
	var kids: bool = _sch.kind == "mn" or b.get("part", "") == "mn"
	# nền nhà
	var plinth := Color("9a9890") if base < 0.5 else Color("8b8a86")
	_box3("concrete" if base < 0.5 else "stonework", Vector3(-h, -0.7, -d), Vector3(h, base, 0.0), plinth)
	_top_q("tile", -h, h, -gal, 0.02, base + 0.006, Color("b9a68c"))
	_hit3(Vector3(-h, -0.5, -d), Vector3(h, base, 0.0))
	_hit3(Vector3(-h, base, -d), Vector3(h, top, -gal))
	# tường sau, hồi
	_on(Vector3(0, 0, -d), PI, func() -> void:
		_face_q("wall", -h, h, base, top, 0.0, wall)
		_face_q("wall", -h, h, base, base + 0.5, 0.008, band.lerp(wall, 0.35))
		for f in fl:
			if f > 0:
				_face_q("wall", -h, h, base + f * FLOOR_H - 0.16, base + f * FLOOR_H + 0.06, 0.01, band.lerp(wall, 0.5))
			for k in n:
				_flat_win(-h + bay * (k + 0.5), base + f * FLOOR_H + 1.0, minf(2.0, bay * 0.55), 1.5, 0.0, Color("e8ebe8"), 4))
	for s: float in [-1.0, 1.0]:
		_on(Vector3(s * h, 0, -d * 0.5), PI * 0.5 * s, func() -> void:
			var a := -d * 0.5 + (0.0 if s < 0.0 else gal)
			var e := d * 0.5 - (gal if s < 0.0 else 0.0)
			_face_q("wall", a, e, base, top, 0.0, wall)
			_face_q("wall", a, e, base, base + 0.5, 0.008, band.lerp(wall, 0.35))
			if gal == 0.0 and d > 6.5:
				for f in fl:
					_flat_win(0.0, base + f * FLOOR_H + 1.0, 1.8, 1.5, 0.0, Color("e8ebe8"), 3)
			elif d > 6.0:
				for f in fl: # ô thoáng đầu hồi
					for i in 3:
						_box3("trim", Vector3((a + e) * 0.5 - 0.5, base + f * FLOOR_H + 2.3 + 0.2 * i, 0.0), Vector3((a + e) * 0.5 + 0.5, base + f * FLOOR_H + 2.38 + 0.2 * i, 0.05), Color("f0eee4")))
	# mặt trước trong hành lang
	for f in fl:
		var y := base + f * FLOOR_H
		_face_q("wall", -h, h, y, y + FLOOR_H, -gal, wall.darkened(0.03))
		_face_q("wall", -h, h, y, y + 0.9, -gal + 0.006, (Color(FUN[(f * 2 + 3) % 6]).lerp(wall, 0.45) if kids else band.lerp(wall, 0.55)))
		for k in n:
			var x := -h + bay * (k + 0.5)
			var hue: Color = Color(FUN[(k / 2 + f * 2) % 6]) if kids else door
			if bool(b.get("hole", false)):
				_disc("wall", x, y + 1.75, -gal + 0.012, 1.0, band)
				_disc("pane", x, y + 1.75, -gal + 0.02, 0.84, Color.BLACK)
				_face_q("trim", x - 0.03, x + 0.03, y + 0.91, y + 2.59, -gal + 0.03, Color("f4f4f0"))
				_face_q("trim", x - 0.84, x + 0.84, y + 1.72, y + 1.78, -gal + 0.03, Color("f4f4f0"))
				continue
			if n > 3 and k == n - 1 and fl > 1: # buồng thang: tường gạch thoáng
				for i in 5:
					for j in 6:
						_face_q("wall", x - 1.05 + 0.44 * i, x - 0.75 + 0.44 * i, y + 0.95 + 0.38 * j, y + 1.2 + 0.38 * j, -gal + 0.012, Color("4a463f"))
				continue
			if k % 2 == 0:
				_flat_door(x - bay * 0.22, y, 1.3, 2.45, -gal, hue)
				_flat_win(x + bay * 0.24, y + 0.95, bay * 0.36, 1.5, -gal, Color("f0f0ea") if not kids else hue, 2)
				if f == 0 and open:
					_sign(x + bay * 0.02, y + 2.78, -gal + 0.02, 0.62, 0.26, ["1A", "1B", "2A", "3A", "4A", "5A", "6A", "7A"][k / 2 % 8] if not kids else ["HOA SEN", "HOA MAI", "SAO BIỂN", "SƠN CA", "HOA CÚC", "BÚP BÊ"][k / 2 % 6], Color("2a62b4"), Color.WHITE, 26.0)
			else:
				_flat_win(x, y + 0.95, bay * 0.62, 1.5, -gal, Color("f0f0ea") if not kids else hue, 4)
	if open:
		_gallery(b, w, n, base, gal, fl, wall, band, post, kids)
	_block_roof(b, w, d, top, wall, band, gal)
	_block_steps(b, w, base)
	if bool(b.get("porch", false)): # sảnh nhô ra giữa dãy
		_box3("wall", Vector3(-3.4, base + FLOOR_H - 0.35, 0.1), Vector3(3.4, base + FLOOR_H + 0.55, 3.6), band)
		_box3("wall", Vector3(-3.5, base + FLOOR_H + 0.55, 0.1), Vector3(3.5, base + FLOOR_H + 0.65, 3.7), post)
		for s: float in [-1.0, 1.0]:
			_box3("wall", Vector3(s * 3.05 - 0.22, -0.1, 3.1), Vector3(s * 3.05 + 0.22, base + FLOOR_H - 0.35, 3.54), post)
			_hit3(Vector3(s * 3.05 - 0.22, -0.1, 3.1), Vector3(s * 3.05 + 0.22, base + FLOOR_H, 3.54))
		_label("THI ĐUA DẠY TỐT, HỌC TỐT", Vector3(0, base + FLOOR_H + 0.1, 3.72), Vector3.BACK, 0.42, 6.2, Color("ffe9a0"), 90.0, 8)


func _gallery(b: Dictionary, w: float, n: int, base: float, gal: float, fl: int, wall: Color, band: Color, post: Color, kids: bool) -> void:
	var h := w * 0.5
	var bay := w / n
	var arch := bool(b.get("arch", false))
	for f in fl:
		var y := base + f * FLOOR_H
		var up := y + FLOOR_H
		_top_q("wall", -h, h, -gal, 0.0, up - 0.16, Color("e9e6dc"), -1.0) # trần hành lang
		_box3("wall", Vector3(-h, up - 0.42, -0.24), Vector3(h, up - 0.12, 0.0), post if not arch else wall)
		if f > 0: # lan can xây có dải màu
			_box3("wall", Vector3(-h, y - 0.14, -0.14), Vector3(h, y + 0.95, 0.02), wall)
			_face_q("wall", -h, h, y - 0.02, y + 0.34, 0.03, band)
			_box3("trim", Vector3(-h, y + 0.95, -0.18), Vector3(h, y + 1.03, 0.06), post)
			if kids:
				for k in n * 2:
					_face_q("trim", -h + bay * 0.5 * k + 0.35, -h + bay * 0.5 * (k + 1) - 0.35, y + 0.45, y + 0.82, 0.03, Color(FUN[(k + f) % 6]))
		for k in n + 1:
			var x := clampf(-h + bay * k, -h + 0.17, h - 0.17)
			_box3("wall", Vector3(x - 0.17, y, -0.3), Vector3(x + 0.17, up - 0.12, 0.05), post if not (kids and f == 0) else Color(FUN[k % 6]).lerp(post, 0.25))
			if f == 0:
				_hit3(Vector3(x - 0.17, y, -0.3), Vector3(x + 0.17, up, 0.05))
			if arch and f == 0 and k < n:
				_arch_span(-h + bay * k + (0.34 if k == 0 else 0.17), -h + bay * (k + 1) - (0.34 if k == n - 1 else 0.17), y + 1.95, up - 0.3, -0.12, wall)
	var words := str(_sch.get("motto", ""))
	if words != "" and b == _sch.blocks[0] and fl > 1:
		_box3("trim", Vector3(-minf(h - 0.4, 7.0), base + FLOOR_H + 0.08, 0.05), Vector3(minf(h - 0.4, 7.0), base + FLOOR_H + 0.88, 0.08), Color("c22d24"))
		_label(words, Vector3(0, base + FLOOR_H + 0.48, 0.1), Vector3.BACK, 0.52, minf(h - 0.4, 7.0) * 1.88, Color("ffe36a"), 110.0, 8)


func _block_roof(b: Dictionary, w: float, d: float, top: float, wall: Color, band: Color, gal: float) -> void:
	var h := w * 0.5
	var col := _tile(b.roof)
	_box3("wall", Vector3(-h - 0.08, top - 0.12, -d - 0.08), Vector3(h + 0.08, top + 0.1, 0.12), Color(_st_.col))
	if bool(b.get("flat", false)):
		_top_q("roof", -h, h, -d, 0.0, top + 0.12, col)
		for r: Array in [[-h, h, -0.16, 0.0], [-h, h, -d, 0.16 - d], [-h, 0.16 - h, -d, 0.0], [h - 0.16, h, -d, 0.0]]:
			_box3("wall", Vector3(r[0], top, r[2]), Vector3(r[1], top + 0.75, r[3]), wall)
		_box3("wall", Vector3(-h - 0.03, top + 0.4, 0.0), Vector3(h + 0.03, top + 0.75, 0.05), band)
	else:
		var front := 0.55
		var back := 0.5
		if int(b.f) > 1 and gal > 0.0: # diềm mái phía sân
			_box3("wall", Vector3(-h, top + 0.1, -0.16), Vector3(h, top + 0.7, 0.02), band)
			front = -0.18
		_gable_roof("sheet", -h - 0.35, h + 0.35, -d - back, front, top + 0.12, clampf(d * 0.2, 1.1, 2.4), col, wall, 0.4)


func _block_steps(b: Dictionary, w: float, base: float) -> void:
	var h := w * 0.5
	var mode := str(b.get("stair", ""))
	var stone := Color("b7aea0")
	if base < 0.5:
		var n := maxi(1, roundi(w / 13.0)) if b.k == "lop" else 1
		var bay := w / maxi(1, roundi(w / 3.9))
		for k in n:
			var x := -h + bay * (roundf(w / bay * (k + 0.5) / n - 0.5) + 0.5)
			if _inside_other(b, Vector3(x, 0, 0.9)):
				continue
			_stairs(x, 1.5, 1.7, 0.0, base, 0.35, 0.0, 2, "concrete", stone, stone.lightened(0.1), -0.15)
		return
	var n := roundi(base / 0.15)
	var run := 0.3 * (n - 1)
	var gaps := [] # chỗ hở trên lan can thềm
	if mode == "hai": # hai cầu thang bên, bệ ở giữa có bồn hoa
		for s: float in [-1.0, 1.0]:
			_stairs(s * (h - 2.2), 1.5, 1.6, 0.0, base, run, 0.0, n, "granite", Color("9b9a96"), Color("b5b3ad"), -0.1)
			gaps.append([s * (h - 2.2) - 1.5, s * (h - 2.2) + 1.5])
	elif mode != "":
		_stairs(0.0, 2.6, 3.0, 0.0, base, run, 0.0, n, "granite", Color("9b9a96"), Color("b5b3ad"), -0.1)
		gaps.append([-2.6, 2.6])
		var x1 := h - 1.6 # đường dốc cho xe lăn chạy dọc chân thềm bên phải
		var x0 := x1 - base * 8.0
		_box3("concrete", Vector3(x1, -0.1, 0.0), Vector3(h, base, 1.45), stone, true)
		_hit3(Vector3(x1, -0.1, 0.0), Vector3(h, base, 1.45))
		_solid(Vector3(x0, -0.02, 0.0), Vector3(x1, base, 0.0), Vector3(x1, base, 1.45), Vector3(x0, -0.02, 1.45))
		_quad("concrete", Vector3(x0, 0.01, 0.0), Vector3(x1, base, 0.0), Vector3(x1, base, 1.45), Vector3(x0, 0.01, 1.45), Vector3(-0.12, 1, 0).normalized(), stone)
		_tri("concrete", Vector3(x0, 0.0, 1.45), Vector3(x1, 0.0, 1.45), Vector3(x1, base, 1.45), Vector3.BACK, stone.darkened(0.12))
		var hand := func(a: Vector3, e: Vector3, m: int) -> void:
			_strut(a + Vector3.UP * 0.88, e + Vector3.UP * 0.88, 0.05, Color("c9cdce"))
			for k in m + 1:
				_strut(a.lerp(e, float(k) / m), a.lerp(e, float(k) / m) + Vector3.UP * 0.88, 0.045, Color("c9cdce"))
			_solid(a, e, e + Vector3.UP * 0.95, a + Vector3.UP * 0.95)
		hand.call(Vector3(x0, 0, 1.4), Vector3(x1, base, 1.4), 5)
		hand.call(Vector3(x1, base, 1.4), Vector3(h, base, 1.4), 1)
		hand.call(Vector3(h - 0.03, base, 1.4), Vector3(h - 0.03, base, 0.0), 1)
		gaps.append([h - 1.6, h])
	gaps.sort()
	var x := -h
	for g: Array in gaps + [[h, h]]:
		if float(g[0]) - x > 0.4:
			for yy: float in [0.3, 0.6, 0.9]:
				_strut(Vector3(x, base + yy, -0.1), Vector3(g[0], base + yy, -0.1), 0.045, Color("d8dcdc"))
			var m := maxi(1, roundi((float(g[0]) - x) / 1.3))
			for k in m + 1:
				var px := lerpf(x, g[0], float(k) / m)
				_strut(Vector3(px, base, -0.1), Vector3(px, base + 0.92, -0.1), 0.05, Color("d8dcdc"))
			_solid(Vector3(x, base, -0.1), Vector3(g[0], base, -0.1), Vector3(g[0], base + 1.0, -0.1), Vector3(x, base + 1.0, -0.1))
		x = float(g[1])


# ---------- sân, rào, cổng ----------

func _yard_all() -> void:
	for k in _sch.pads.size():
		_pad_slab(_sch.pads[k], float(_sch.low[k]), k)
	for l: Dictionary in schools.lanes:
		if l.site == _sch.id:
			_lane_way(l)
	for f: Dictionary in _sch.fences:
		_fence_line(f)
	_gate_at(_sch.gate, str(_sch.title), str(_sch.sub), _sch.gate.kind)
	if _sch.has("gate2"):
		var st := _st_
		_st_ = STYLES.sao_bien
		_gate_at(_sch.gate2, _sch.gate2.title, _sch.gate2.sub, _sch.gate2.kind)
		_st_ = st
	_xf = Transform3D.IDENTITY
	var y := float(_sch.level)
	if _sch.has("turf"):
		_flat("court", _line(_sch.turf), y + 0.012, Color("3f6f3a"), false)
	if _sch.has("flag"):
		var f: Array = _sch.flag
		_front(Vector2(f[0], f[1]), Vector2(f[2], f[3]).normalized(), y)
		for k in 3:
			var r := 1.5 - 0.4 * k
			_box3("granite", Vector3(-r, 0.16 * k, -r), Vector3(r, 0.16 * (k + 1), r), Color("a8705c").lightened(0.05 * k))
			_hit3(Vector3(-r, 0.16 * k, -r), Vector3(r, 0.16 * (k + 1), r))
		_xf = Transform3D.IDENTITY
		_flag(Vector2(f[0], -float(f[1])), y + 0.45, 8.2, Vector2(0.8, 0.6), 1.9, Color("d0241c"), true)
		_wall_hit(Vector3(float(f[0]) - 0.06, y, -float(f[1])), Vector3(float(f[0]) + 0.06, y, -float(f[1])), 3.0)
	if bool(_sch.get("flags5", false)):
		_gate_frame(_sch.gate)
		var w := float(_sch.gate.w) * 0.5
		var xs := []
		for k in 5:
			xs.append(w + 2.4 + 1.1 * k)
		_pennants(xs, 0.0, -1.3, ["d0241c", "f2c233", "2f7fc4", "3f9a4c", "ee7f2c"], 3.0)
	if _sch.has("hut"):
		_guard_hut()
	if _sch.has("stage"):
		_yard_stage(Vector2(_sch.stage[0], _sch.stage[1]), _sch.gate.c)
	if _sch.has("pitch"):
		_court_ball(_sch.pitch)
	for p: Dictionary in _sch.get("pitches", []):
		_football(p, float(_sch.pads[1].y))
	for q: Array in _sch.get("play", []):
		_front(Vector2(q[1][0], q[1][1]), Vector2(sin(deg_to_rad(float(q[2]))), cos(deg_to_rad(float(q[2])))), y)
		match q[0]:
			"cau-truot": _slide()
			"xich-du": _swing()
			"bap-benh": _seesaw()
			"ngua": _springers()
			"san-khau": _stage_kids()
	for q: Array in _sch.get("beds", []):
		_front(Vector2(q[0], q[1]), Vector2(0, 1), y)
		_turned("concrete", Vector3.ZERO, [[1.25, -0.05], [1.25, 0.38], [1.05, 0.4], [1.0, 0.3], [0.0, 0.34]], 12, Color("c9b9a4"))
		_hit3(Vector3(-0.9, 0, -0.9), Vector3(0.9, 0.4, 0.9))
		var g := _xf.origin
		for k in 4:
			_bush(g + Vector3(cos(k * 1.6) * 0.5, 0.25, sin(k * 1.6) * 0.5), 0.55)


## Mặt sân bê tông có khe co giãn, vách đứng quanh mép.
func _pad_slab(p: Dictionary, low: float, k: int) -> void:
	_xf = Transform3D.IDENTITY
	var y := float(p.y)
	var ring := _line(p.ring)
	_flat("slab", ring, y, YARD if k == 0 or _sch.id != "mn-phu-long" else Color("7f8a66"))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := _outward(ring, a, b)
		_quad("stonework", _v(a, low - 0.7), _v(b, low - 0.7), _v(b, y), _v(a, y), Vector3(n.x, 0, n.y), Color("8f8b82"))
		_solid(_v(a, low - 0.7), _v(b, low - 0.7), _v(b, y), _v(a, y))
	if not (_sch.has("turf") or k > 0): # khe sân 5 m
		var box := Rect2(ring[0], Vector2.ZERO)
		for q in ring:
			box = box.expand(q)
		for axis in 2:
			var c0: float = box.position[axis]
			var c := ceilf(c0 / 5.0) * 5.0
			while c < box.end[axis]:
				var a := Vector2(c, box.position.y - 1.0) if axis == 0 else Vector2(box.position.x - 1.0, c)
				var b := Vector2(c, box.end.y + 1.0) if axis == 0 else Vector2(box.end.x + 1.0, c)
				for seg: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), ring):
					var o := (seg[-1] - seg[0]).normalized().orthogonal() * 0.018
					_quad("bars", _v(seg[0] - o, y + 0.006), _v(seg[-1] - o, y + 0.006), _v(seg[-1] + o, y + 0.006), _v(seg[0] + o, y + 0.006), Vector3.UP, YARD.darkened(0.4))
				c += 5.0


func _lane_way(l: Dictionary) -> void:
	_xf = Transform3D.IDENTITY
	var line := PackedVector3Array()
	for q: Array in l.p:
		line.append(Vector3(q[0], q[2], -float(q[1])))
	var e := _edges(line, float(l.w) * 0.5)
	for i in line.size() - 1:
		var a: Vector3 = e[0][i]
		var b: Vector3 = e[1][i]
		var c: Vector3 = e[1][i + 1]
		var d: Vector3 = e[0][i + 1]
		var n := (c - a).cross(b - d).normalized()
		_quad("slab", a, b, c, d, n * signf(n.y), LANE.darkened(0.04 * float(i % 3 == 0)))
		_solid(a, b, c, d)
		var o := (a - b).normalized()
		for s: Array in [[a, d, o], [b, c, -o]]:
			var down := Vector3.DOWN * 0.4 + (s[2] as Vector3) * 0.22
			_quad("concrete", s[0], s[1], s[1] + down, s[0] + down, ((s[2] as Vector3) + Vector3.UP).normalized(), LANE.darkened(0.15))
		if bool(l.get("dash", false)) and i % 3 == 0:
			var m := (line[i] + line[i + 1]) * 0.5 + Vector3.UP * 0.012
			var t := (line[i + 1] - line[i]) * 0.42
			var r := (b - a).normalized() * 0.05
			_quad("paint", m - t - r, m + t - r, m + t + r, m - t + r, Vector3.UP, Color("d6a92e"))


func _fence_line(f: Dictionary) -> void:
	_xf = Transform3D.IDENTITY
	var kind := str(_sch.fence)
	if _sch.id == "mn-phu-long" and int(f.pad) == 1:
		kind = "luoi"
	var y := float(f.y)
	var lo := float(f.low) - 0.6
	var gate := Vector2(_sch.gate.c[0], -float(_sch.gate.c[1]))
	var line := _line(f.p)
	var post := Color(_st_.col)
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var long := a.distance_to(b)
		if long < 0.25:
			continue
		var d := (b - a) / long
		var n := maxi(1, roundi(long / 3.0))
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var q := a.lerp(b, float(k + 1) / n)
			var m := (p + q) * 0.5
			var l := p.distance_to(q)
			var solid := kind == "gach" or (kind != "luoi" and m.distance_to(gate) > 34.0) # phía sau xây kín
			var high := 1.9
			if kind == "luoi":
				high = 5.0
				for e: Vector2 in [p, q]:
					_strut(_v(e, y - 0.2), _v(e, y + high), 0.07, Color("4f7a56"))
				for yy: float in [0.05, 1.7, 3.35, 5.0]:
					_strut(_v(p, y + yy), _v(q, y + yy), 0.035, Color("4f7a56"))
				for c in range(1, 12):
					_strut(_v(p.lerp(q, c / 12.0), y), _v(p.lerp(q, c / 12.0), y + high), 0.012, Color("6f8f74"))
			elif solid:
				var face := Color(_st_.wall)
				_block("wall", m, d, l, 0.18, lo, y + 1.75, face)
				_block("wall", m, d, l, 0.28, y + 1.75, y + 1.84, post)
				if kind == "gach":
					for s: float in [-1.0, 1.0]:
						var o := d.orthogonal() * s
						_panel("brick", p + d * 0.32 + o * 0.1, q - d * 0.32 + o * 0.1, y + 0.4, y + 1.5, o, Color("84473a"))
			else:
				_block("wall" if kind != "mn" else "brick", m, d, l, 0.2, lo, y + 0.6, Color(_st_.wall) if kind != "mn" else Color("8f5343"))
				_block("wall", m, d, l, 0.28, y + 0.6, y + 0.68, post)
				var bar := Color("2f62a8") if kind == "xanh" else Color("d9dedc")
				if kind == "th" and _sch.st == "vang":
					bar = Color("3f7a72")
				for yy: float in [0.85, 1.62]:
					_block("steel", m, d, l, 0.04, y + yy, y + yy + 0.05, bar)
				var c := floori(l / (0.3 if kind == "mn" else 0.2))
				for e in range(1, c):
					var at := p + d * l * e / c
					var hue: Color = Color(FUN[(e + k * 3) % 6]) if kind == "mn" else bar
					var wide := 0.075 if kind == "mn" else 0.014
					_panel("steel" if kind == "mn" else "bars", at - d * wide, at + d * wide, y + 0.68, y + 1.72 + (0.12 * sin(e * 0.9) if kind == "mn" else 0.12), d.orthogonal(), hue)
					_panel("steel" if kind == "mn" else "bars", at - d * wide, at + d * wide, y + 0.68, y + 1.72 + (0.12 * sin(e * 0.9) if kind == "mn" else 0.12), -d.orthogonal(), hue)
			_wall_hit(_v(p, lo), _v(q, lo), y + maxf(high, 1.9) - lo)
			if kind != "luoi":
				for e: Vector2 in ([p, q] if k == n - 1 else [p]):
					var hue := post if kind != "mn" else Color(["c8413a", "9bbf3f"][k % 2])
					_block("wall", e, d, 0.34, 0.34, lo, y + 1.95, hue)
					_block("wall", e, d, 0.44, 0.44, y + 1.95, y + 2.04, hue.lightened(0.15))


func _gate_frame(g: Dictionary) -> void:
	_front(Vector2(g.c[0], g.c[1]), Vector2(g.out[0], g.out[1]), float(_sch.level))


func _gate_at(g: Dictionary, title: String, sub: String, kind: String) -> void:
	_gate_frame(g)
	var w := float(g.w) * 0.5
	var board := Color(_st_.board)
	var ink := Color(_st_.ink)
	var pillar := Color(_st_.gate)
	var mat: String = {"gach": "brick", "song": "granite", "granit": "granite", "phang-da": "granite"}.get(kind, "wall")
	if kind == "granit":
		pillar = Color("7d4a3a")
	var clear := 3.6
	var r := 0.42
	for s: float in [-1.0, 1.0]:
		var x := s * (w + r)
		var tint := pillar if kind != "mn" else Color(["d9483c", "8cbf45"][int(s > 0)])
		_box3(mat, Vector3(x - r, -0.7, -r), Vector3(x + r, clear + 0.1, r), tint)
		_box3("wall", Vector3(x - r - 0.06, -0.05, -r - 0.06), Vector3(x + r + 0.06, 0.35, r + 0.06), tint.darkened(0.25))
		_hit3(Vector3(x - r, -0.5, -r), Vector3(x + r, clear, r))
		for side in 2:
			_on(Vector3(x, 0, 0), PI * side, _pillar_art.bind(kind, r, pillar))
	var half := w + r * 2.0 + 0.15
	var y0 := clear + 0.1
	var tall := (1.6 if title.contains("TRUNG HỌC CƠ SỞ ") else 1.2) if sub != "" else 0.95
	if kind == "song": # bảng tên mép lượn sóng
		for k in 14:
			var a := lerpf(-half, half, k / 14.0)
			var e := lerpf(-half, half, (k + 1) / 14.0)
			_box3("trim", Vector3(a, y0 - 0.08, -0.12), Vector3(e, y0 + tall + 0.16 * sin((k + 0.5) / 14.0 * TAU * 1.5), 0.12), board)
			_box3("trim", Vector3(a, y0 - 0.2, -0.16), Vector3(e, y0 - 0.02 + 0.05 * sin((k + 0.5) / 14.0 * TAU * 1.5), 0.16), Color("f2c233"))
	else:
		_box3("wall", Vector3(-half, y0, -0.3), Vector3(half, y0 + tall, 0.3), board)
		_box3("wall", Vector3(-half - 0.12, y0 - 0.12, -0.42), Vector3(half + 0.12, y0, 0.42), pillar.lightened(0.1))
		if kind in ["mai", "granit"]:
			_hip_roof("sheet", -half - 0.4, half + 0.4, -1.0, 1.0, y0 + tall + 0.12, 0.85, _tile("8e4634"))
		else:
			_box3("wall", Vector3(-half - 0.12, y0 + tall, -0.45), Vector3(half + 0.12, y0 + tall + 0.12, 0.45), pillar.lightened(0.1))
	_hit3(Vector3(-half, y0, -0.3), Vector3(half, y0 + tall, 0.3))
	var words := [title]
	if title.contains("TRUNG HỌC CƠ SỞ "):
		words = ["TRƯỜNG TIỂU HỌC VÀ TRUNG HỌC CƠ SỞ", title.get_slice("TRUNG HỌC CƠ SỞ ", 1)]
	for side in 2:
		_on(Vector3.ZERO, PI * side, func() -> void:
			var z := 0.33 if kind != "song" else 0.15
			var rows := [] # [chữ, cao, mực]
			if sub != "":
				rows.append([sub, 0.13])
			for i in words.size():
				rows.append([words[i], 0.34 if words.size() == 1 else [0.2, 0.32][i]])
			var gap := tall
			for e: Array in rows:
				gap -= float(e[1]) * 1.3
			gap /= rows.size() + 1
			var y := y0 + tall
			for e: Array in rows:
				y -= gap + float(e[1]) * 0.65
				_label(e[0], Vector3(0, y, z), Vector3.BACK, e[1], half * 1.86, ink, 130.0 if float(e[1]) > 0.15 else 50.0, 7)
				y -= float(e[1]) * 0.65)
	# hai cánh sắt mở vào trong
	var leaf := Color({"gach": "9aa1a3", "granit": "27456f", "phang-da": "c3c8ca", "do": "2f62a8", "song": "f0f1ee"}.get(kind, "2f62a8"))
	if kind == "mn":
		leaf = Color("2f9c96")
	for s: float in [-1.0, 1.0]:
		_on(Vector3(s * (w - 0.04), 0, -r), 0.0, func() -> void:
			var a := Vector3(0, 0, 0)
			var q := Vector3(-s * 0.14, 0, -(w - 0.15))
			for yy: float in [0.12, 0.95, 2.05]:
				_strut(a + Vector3.UP * yy, q + Vector3.UP * yy, 0.055, leaf)
			for k in 11:
				var p := a.lerp(q, k / 10.0)
				_strut(p + Vector3.UP * 0.1, p + Vector3.UP * (2.05 if k % 10 else 2.2), 0.05 if k % 10 == 0 else 0.028, leaf)
			_quad("sheet", a + Vector3.UP * 0.12, q + Vector3.UP * 0.12, q + Vector3.UP * 0.95, a + Vector3.UP * 0.95, Vector3(-s, 0, 0), leaf)
			_quad("sheet", a + Vector3.UP * 0.12, q + Vector3.UP * 0.12, q + Vector3.UP * 0.95, a + Vector3.UP * 0.95, Vector3(s, 0, 0), leaf)
			_solid(a, q, q + Vector3.UP * 2.1, a + Vector3.UP * 2.1))
	_box3("bulb", Vector3(-0.3, y0 - 0.2, -0.08), Vector3(0.3, y0 - 0.13, 0.08), Color("fff0d0"))
	_light(Vector3(0, y0 - 0.5, 0.6), 11.0)


## Hình trang trí trên mặt trụ cổng.
func _pillar_art(kind: String, r: float, pillar: Color) -> void:
	match kind:
		"xanh": # ô xanh vẽ cành cây, chim
			_face_q("trim", -0.3, 0.3, 0.6, 3.2, r + 0.01, Color("3f8fc9"))
			_strut(Vector3(-0.2, 0.8, r + 0.02), Vector3(0.14, 3.0, r + 0.02), 0.04, Color("6a4a30"))
			for k in 7:
				_disc("trim", -0.16 + 0.3 * float(k % 2) + 0.03 * k, 1.1 + 0.3 * k, r + 0.03, 0.1, Color("5cb04f"), 8)
			_disc("trim", 0.1, 2.35, r + 0.036, 0.09, Color("f2c233"), 8)
		"song": # vạch lá trắng
			for k in 6:
				for e: float in [-1.0, 1.0]:
					_quad("trim", Vector3(0, 0.7 + 0.42 * k, r + 0.01), Vector3(e * 0.28, 0.92 + 0.42 * k, r + 0.01), Vector3(e * 0.28, 1.06 + 0.42 * k, r + 0.01), Vector3(0, 0.84 + 0.42 * k, r + 0.01), Vector3.BACK, Color("f1f1ec"))
		"mn":
			for k in 4:
				_disc("trim", 0.0, 0.9 + 0.62 * k, r + 0.01, 0.2, Color(FUN[(k + 1) % 6]), 12)
		_:
			_face_q("trim", -0.26, 0.26, 0.6, 3.1, r + 0.01, pillar.lightened(0.18))


func _guard_hut() -> void:
	var c := Vector2(_sch.hut[0], _sch.hut[1])
	_front(c, Vector2(-float(_sch.gate.out[0]), -float(_sch.gate.out[1])), float(_sch.level))
	var wall := Color(_st_.wall)
	_box3("wall", Vector3(-1.4, -0.3, -1.3), Vector3(1.4, 2.7, 1.3), wall)
	_box3("wall", Vector3(-1.75, 2.7, -1.65), Vector3(1.75, 2.88, 1.65), Color(_st_.band))
	_hit3(Vector3(-1.4, -0.3, -1.3), Vector3(1.4, 2.8, 1.3))
	_flat_door(-0.7, 0.05, 0.85, 2.1, 1.3, Color(_st_.door))
	_flat_win(0.55, 0.95, 1.2, 1.15, 1.3, Color("eef0ec"), 2)
	for s: float in [-1.0, 1.0]:
		_on(Vector3(s * 1.4, 0, 0), PI * 0.5 * s, func() -> void: _flat_win(0.0, 0.95, 1.5, 1.15, 0.0, Color("eef0ec"), 2))
	_on(Vector3(0, 0, -1.3), PI, func() -> void: _flat_win(0.0, 0.95, 1.7, 1.15, 0.0, Color("eef0ec"), 3))
	_label("PHÒNG BẢO VỆ", Vector3(0.0, 2.45, 1.34), Vector3.BACK, 0.16, 1.8, Color("9c2a22"), 30.0, 5)


## Bục lễ trước sân, phông xanh.
func _yard_stage(c: Vector2, gate: Array) -> void:
	_front(c, (Vector2(gate[0], gate[1]) - c).normalized(), float(_sch.level))
	_box3("concrete", Vector3(-3.6, -0.1, -2.0), Vector3(3.6, 0.45, 2.0), Color("b9a88f"))
	_hit3(Vector3(-3.6, -0.1, -2.0), Vector3(3.6, 0.45, 2.0))
	_stairs(0.0, 1.4, 1.5, 2.0, 0.45, 2.6, 0.0, 3, "concrete", Color("b7aea0"), Color("c9c0b2"), -0.1)
	_box3("wall", Vector3(-3.0, 0.45, -1.9), Vector3(3.0, 3.0, -1.7), Color("2f6db0"))
	_hit3(Vector3(-3.0, 0.45, -1.9), Vector3(3.0, 3.0, -1.7))
	_label("TIÊN HỌC LỄ, HẬU HỌC VĂN", Vector3(0, 2.4, -1.66), Vector3.BACK, 0.4, 5.6, Color("ffe36a"), 90.0, 8)


# ---------- sân bóng ----------

func _pitch_line(x0: float, x1: float, z0: float, z1: float, y: float, col: Color) -> void:
	_top_q("paint", x0, x1, z0, z1, y, col)


func _pitch_frame(p: Dictionary, y: float) -> void:
	var u := Vector2(p.u[0], p.u[1]).normalized()
	_front(Vector2(p.c[0], p.c[1]), Vector2(u.y, -u.x), y)


func _court_ball(p: Dictionary) -> void:
	_pitch_frame(p, float(_sch.level))
	var l := float(p.l) * 0.5
	var w := float(p.w) * 0.5
	_top_q("court", -l, l, -w, w, 0.012, Color("4c7d9c"))
	for q: Array in [[-l, l, -w, -w + 0.07], [-l, l, w - 0.07, w], [-l, -l + 0.07, -w, w], [l - 0.07, l, -w, w], [-0.035, 0.035, -w, w]]:
		_pitch_line(q[0], q[1], q[2], q[3], 0.022, Color("eef0ea"))
	for s: float in [-1.0, 1.0]:
		_strut(Vector3(s * (l + 0.5), -0.1, 0), Vector3(s * (l + 0.5), 3.1, 0), 0.14, Color("2f5f9e"))
		_strut(Vector3(s * (l + 0.5), 3.0, 0), Vector3(s * (l - 0.4), 3.4, 0), 0.09, Color("2f5f9e"))
		_box3("trim", Vector3(minf(s * (l - 0.4), s * (l - 0.45)), 2.85, -0.9), Vector3(maxf(s * (l - 0.4), s * (l - 0.45)), 3.95, 0.9), Color("eef0ee"))
		_post_hit(Vector3(s * (l + 0.5), 0, 0), 0.1, 2.8)
		for k in 10:
			var a := TAU * k / 10.0
			var e := TAU * (k + 1) / 10.0
			var x := s * (l - 0.7)
			_strut(Vector3(x + cos(a) * 0.23, 3.05, sin(a) * 0.23), Vector3(x + cos(e) * 0.23, 3.05, sin(e) * 0.23), 0.025, Color("d8622a"))


func _football(p: Dictionary, y: float) -> void:
	_pitch_frame(p, y)
	var l := float(p.l) * 0.5
	var w := float(p.w) * 0.5
	var n := 8
	for k in n: # cỏ nhân tạo sọc
		_top_q("court", -l + 2.0 * l * k / n, -l + 2.0 * l * (k + 1) / n, -w, w, 0.014, Color("3f7036") if k % 2 else Color("497d3e"))
	var i := 0.6
	var white := Color("eef2ea")
	for q: Array in [[i - l, l - i, i - w, i - w + 0.08], [i - l, l - i, w - i - 0.08, w - i], [i - l, i - l + 0.08, i - w, w - i], [l - i - 0.08, l - i, i - w, w - i], [-0.04, 0.04, i - w, w - i]]:
		_pitch_line(q[0], q[1], q[2], q[3], 0.026, white)
	for k in 24:
		var a := TAU * k / 24.0
		var e := TAU * (k + 1) / 24.0
		_quad("paint", Vector3(cos(a) * 2.0, 0.026, sin(a) * 2.0), Vector3(cos(e) * 2.0, 0.026, sin(e) * 2.0), Vector3(cos(e) * 2.08, 0.026, sin(e) * 2.08), Vector3(cos(a) * 2.08, 0.026, sin(a) * 2.08), Vector3.UP, white)
	for s: float in [-1.0, 1.0]:
		var x := s * (l - i)
		for z: float in [-1.5, 1.5]:
			_strut(Vector3(x, 0, z), Vector3(x, 2.0, z), 0.09, white)
			_strut(Vector3(x, 2.0, z), Vector3(x + s * 0.55, 0, z), 0.04, white)
			_post_hit(Vector3(x, 0, z), 0.06, 2.0)
		_strut(Vector3(x, 2.0, -1.5), Vector3(x, 2.0, 1.5), 0.09, white)
		for k in 11:
			var z := -1.5 + 0.3 * k
			_strut(Vector3(x, 2.0, z), Vector3(x + s * 0.55, 0, z), 0.012, white)


# ---------- đồ chơi mầm non ----------

func _slide() -> void:
	var red := Color("d8402f")
	var blue := Color("2f7fc4")
	var amber := Color("f2b632")
	_box3("court", Vector3(-3.4, -0.02, -2.0), Vector3(3.6, 0.016, 2.0), Color("3f8f7a"))
	for x: float in [-1.7, -0.3]:
		for z: float in [-0.7, 0.7]:
			_strut(Vector3(x, 0, z), Vector3(x, 2.9, z), 0.11, blue)
			_post_hit(Vector3(x, 0, z), 0.06, 2.0)
	_box3("trim", Vector3(-1.75, 1.25, -0.75), Vector3(-0.25, 1.35, 0.75), amber)
	_hit3(Vector3(-1.75, 1.25, -0.75), Vector3(-0.25, 1.35, 0.75))
	for z: float in [-0.7, 0.7]:
		_box3("trim", Vector3(-1.7, 1.35, z - 0.03), Vector3(-0.3, 2.0, z + 0.03), red if z > 0 else Color("3f9a4c"))
	_hip_roof("trim", -2.0, 0.0, -1.0, 1.0, 2.9, 0.75, red)
	for k in 5: # thang
		_box3("trim", Vector3(-3.0 + 0.26 * k, 0.25 * k + 0.12, -0.5), Vector3(-2.74 + 0.26 * k, 0.25 * k + 0.2, 0.5), amber)
	_solid(Vector3(-3.1, 0, -0.5), Vector3(-3.1, 0, 0.5), Vector3(-1.75, 1.35, 0.5), Vector3(-1.75, 1.35, -0.5))
	for z: float in [-0.52, 0.52]:
		_strut(Vector3(-3.05, 0.05, z), Vector3(-1.75, 1.3, z), 0.07, blue)
		_strut(Vector3(-3.05, 0.85, z), Vector3(-1.75, 2.1, z), 0.05, blue)
	var line := PackedVector3Array()
	for k in 9:
		var t := k / 8.0
		line.append(Vector3(lerpf(-0.25, 2.9, t), 1.32 * (1.0 - t) * (1.0 - t * 0.12) + 0.22 * t * t, 0))
	for k in line.size(): # _chute không theo khung _xf: đổi sẵn sang tọa độ thế giới
		line[k] = _xf * line[k]
	var keep := _xf
	_xf = Transform3D.IDENTITY
	_chute(line, 0.36, amber, "trim")
	_xf = keep


func _swing() -> void:
	var blue := Color("2f7fc4")
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.8, 0.8]:
			_strut(Vector3(s * 1.7, 0, z), Vector3(s * 1.6, 2.2, 0), 0.08, Color("d8402f"))
			_post_hit(Vector3(s * 1.7, 0, z), 0.05, 1.6)
	_strut(Vector3(-1.6, 2.2, 0), Vector3(1.6, 2.2, 0), 0.08, blue)
	for x: float in [-0.8, 0.8]:
		for e: float in [-0.22, 0.22]:
			_strut(Vector3(x + e, 0.5, 0), Vector3(x + e, 2.2, 0), 0.018, Color("9aa0a2"))
		_box3("trim", Vector3(x - 0.26, 0.45, -0.14), Vector3(x + 0.26, 0.5, 0.14), Color("f2b632"))


func _seesaw() -> void:
	_box3("trim", Vector3(-0.12, 0, -0.2), Vector3(0.12, 0.45, 0.2), Color("2f7fc4"))
	_strut(Vector3(-1.3, 0.25, 0), Vector3(1.3, 0.65, 0), 0.11, Color("d8402f"))
	for s: float in [-1.0, 1.0]:
		var y := 0.45 + 0.17 * s
		_box3("trim", Vector3(s * 1.15 - 0.2, y, -0.17), Vector3(s * 1.15 + 0.2, y + 0.06, 0.17), Color("f2b632"))
		_strut(Vector3(s * 0.8, y, 0), Vector3(s * 0.8, y + 0.36, 0), 0.04, Color("3f9a4c"))
	_hit3(Vector3(-1.3, 0, -0.15), Vector3(1.3, 0.55, 0.15))


func _springers() -> void:
	for k in 3:
		_on(Vector3(-1.5 + 1.5 * k, 0, 0.2 * (k % 2)), 0.4 * k, func() -> void:
			var col := Color(FUN[k * 2 % 6])
			_tube(Vector3.ZERO, Vector3(0, 0.34, 0), 0.09, 0.09, Color("55595c"), "steel", 7)
			_box3("trim", Vector3(-0.13, 0.34, -0.4), Vector3(0.13, 0.62, 0.34), col)
			_box3("trim", Vector3(-0.09, 0.6, 0.18), Vector3(0.09, 1.02, 0.42), col)
			_box3("trim", Vector3(-0.08, 0.84, 0.38), Vector3(0.08, 1.0, 0.62), col.lightened(0.15))
			_strut(Vector3(-0.26, 0.82, 0.24), Vector3(0.26, 0.82, 0.24), 0.04, Color("f2f0e6"))
			_hit3(Vector3(-0.15, 0, -0.4), Vector3(0.15, 0.95, 0.5)))


## Sân khấu bậc xanh, mái vòm thép (ảnh Sơn Ca, điểm Phù Long).
func _stage_kids() -> void:
	var teal: bool = _sch.st == "bac_ha"
	var face := Color("1f8f8a") if teal else Color("2f7fc4")
	for k in 2:
		var g := 0.4 * (1 - k)
		_box3("tile", Vector3(-4.0 - g, -0.1, -2.6), Vector3(4.0 + g, 0.18 * (k + 1), 2.2 + g), face.lightened(0.12 * k))
		_hit3(Vector3(-4.0 - g, -0.1, -2.6), Vector3(4.0 + g, 0.18 * (k + 1), 2.2 + g))
	_box3("wall", Vector3(-3.9, 0.36, -2.6), Vector3(3.9, 3.3, -2.42), Color("8ed0e8") if not teal else Color("bfe6dc"))
	_hit3(Vector3(-3.9, 0.36, -2.6), Vector3(3.9, 3.3, -2.42))
	_disc("trim", 2.9, 2.5, -2.4, 0.42, Color("f7c93a")) # mặt trời, đồi, hoa vẽ phông
	for k in 3:
		_disc("trim", -2.6 + 1.7 * k, 0.75, -2.405 + 0.004 * k, 0.75, Color(["6fb84f", "8cc75a", "57a548"][k]))
	for k in 7:
		_disc("trim", -3.3 + 1.05 * k, 0.95 + 0.25 * (k % 2), -2.385, 0.15, Color(FUN[k % 6]), 8)
	for s: float in [-1.0, 1.0]:
		_box3("wall", Vector3(s * 3.85 - 0.2, 0.36, 1.6), Vector3(s * 3.85 + 0.2, 3.3, 2.0), Color("c8332b") if teal else Color("e0ad3c"))
		_hit3(Vector3(s * 3.85 - 0.2, 0.36, 1.6), Vector3(s * 3.85 + 0.2, 3.3, 2.0))
	const N := 10
	for k in N: # mái vòm
		var a := PI - PI * k / N
		var b := PI - PI * (k + 1) / N
		var p := Vector2(cos(a) * 4.3, 3.3 + sin(a) * 1.0)
		var q := Vector2(cos(b) * 4.3, 3.3 + sin(b) * 1.0)
		var m := Vector3(cos((a + b) * 0.5) * 0.3, sin((a + b) * 0.5), 0).normalized()
		_quad("sheet", Vector3(p.x, p.y, -2.8), Vector3(q.x, q.y, -2.8), Vector3(q.x, q.y, 2.5), Vector3(p.x, p.y, 2.5), m, face)
		_quad("plain", Vector3(p.x, p.y - 0.03, -2.8), Vector3(q.x, q.y - 0.03, -2.8), Vector3(q.x, q.y - 0.03, 2.5), Vector3(p.x, p.y - 0.03, 2.5), -m, Color("c9d3d6"))
	_box3("trim", Vector3(-3.6, 2.75, 2.0), Vector3(3.6, 3.45, 2.08), face.darkened(0.15))
	_label(str(_sch.get("motto", "")), Vector3(0, 3.1, 2.11), Vector3.BACK, 0.4, 6.8, Color.WHITE, 90.0, 8)


# ---------- cây bụi, người, lối đi thử ----------

func _free(p: Vector2) -> bool: # tọa độ game: trong sân, ngoài nhà
	_xf = Transform3D.IDENTITY
	return not _inside_other({}, Vector3(p.x, 0, -p.y))


func _plants_round() -> void:
	var y := float(_sch.level)
	for f: Dictionary in _sch.fences:
		if int(f.pad) > 0:
			continue
		var line := _line(f.p)
		var ring := _line(_sch.pads[0].ring)
		for q: Array in _walk(line, 1.5, 1.2):
			if _rng.randf() < 0.45:
				continue
			var o: Vector2 = -_outward(ring, q[0] - q[1] * 0.1, q[0] + q[1] * 0.1)
			var p: Vector2 = q[0] + o * 0.55
			if Geometry2D.is_point_in_polygon(p, ring) and _free(Vector2(p.x, -p.y)) and _free(Vector2(p.x + o.x, -p.y - o.y)):
				_bush(_v(p, y - 0.03), _rng.randf_range(0.45, 0.7))


func _spot_in() -> Vector3: # chỗ trống trên đường từ cổng vào sân
	var c := Vector2(_sch.gate.c[0], _sch.gate.c[1])
	var o := Vector2(_sch.gate.out[0], _sch.gate.out[1])
	return Vector3(c.x - o.x * 5.0, _sch.level, -(c.y - o.y * 5.0))


func _folk() -> void:
	var kids: bool = _sch.kind == "mn"
	var ring := _line(_sch.pads[0].ring)
	var got := 0
	for i in 60:
		if got >= 5:
			break
		var b := Rect2(ring[0], Vector2.ZERO)
		for q in ring:
			b = b.expand(q)
		var p := b.position + Vector2(_rng.randf(), _rng.randf()) * b.size
		if not Geometry2D.is_point_in_polygon(p, ring) or not _free(Vector2(p.x, -p.y)):
			continue
		var near := false
		for t: Array in _sch.get("trees", []):
			near = near or p.distance_to(Vector2(t[0], -float(t[1]))) < 1.2
		for t: Array in _sch.get("play", []):
			near = near or p.distance_to(Vector2(t[1][0], -float(t[1][1]))) < 4.6
		if _sch.has("flag"):
			near = near or p.distance_to(Vector2(_sch.flag[0], -float(_sch.flag[1]))) < 2.4
		if _sch.has("stage"):
			near = near or p.distance_to(Vector2(_sch.stage[0], -float(_sch.stage[1]))) < 4.6
		if near:
			continue
		var at := _v(p, float(_sch.level) + 0.01)
		if got == 0:
			Crowd.add("nu_tre", PackedVector3Array([at]), _rng.randf() * TAU, true, Color("d9a5bb"))
		else:
			Crowd.add((["be_nam", "be_nu"] if kids else ["hs_nam", "hs_nu"])[got % 2], PackedVector3Array([at]), _rng.randf() * TAU, got % 2 == 0)
		got += 1


func _routes() -> void:
	var g: Dictionary = _sch.gate
	var c := Vector3(g.c[0], _sch.level, -float(g.c[1]))
	var o := Vector3(g.out[0], 0, -float(g.out[1]))
	var entered := false
	for l: Dictionary in schools.lanes:
		if l.site != _sch.id:
			continue
		var pts := PackedVector3Array()
		for q: Array in l.p:
			pts.append(Vector3(q[0], float(q[2]) + 0.02, -float(q[1])))
		if bool(l.get("stub", false)) and (c - pts[-1]).dot(o) > 0.5 and pts[-1].distance_to(c) < 9.0:
			pts.append(pts[-1] - o * 3.0)
			walk_paths.append([str(_sch.short) + ": qua cổng vào sân", pts])
			entered = true
		elif not bool(l.get("stub", false)):
			walk_paths.append([str(_sch.short) + ": ngõ vào", pts])
	if not entered: # cổng mở thẳng ra ngõ: đi từ điểm ngõ gần nhất
		var best := c + o * 40.0
		for l: Dictionary in schools.lanes:
			for q: Array in l.p:
				var at := Vector3(q[0], float(q[2]) + 0.02, -float(q[1]))
				if (at - c).dot(o) > 0.5 and at.distance_to(c) < best.distance_to(c):
					best = at
		walk_paths.append([str(_sch.short) + ": qua cổng vào sân", PackedVector3Array([best, c, c - o * 4.0])])
	for i in _sch.blocks.size(): # lên hành lang từng dãy
		var b: Dictionary = _sch.blocks[i]
		if b.k != "lop":
			continue
		var w := _block_frame(b)
		var base := float(b.get("podium", 0.3))
		var x := 0.0
		if b.get("stair", "") is String and str(b.get("stair", "")) == "hai":
			x = w * 0.5 - 2.2
		elif base < 0.5:
			var n := maxi(1, roundi(w / 13.0))
			var bay := w / maxi(1, roundi(w / 3.9))
			x = INF
			for k in n:
				var e := -w * 0.5 + bay * (roundf(w / bay * (k + 0.5) / n - 0.5) + 0.5)
				if not _inside_other(b, Vector3(e, 0, 0.9)) and not _inside_other(b, Vector3(e, 0, 2.4)):
					x = e
			if x == INF:
				continue
		var z := 0.4 + 0.3 * base / 0.15 + 1.0
		walk_paths.append(["%s: lên hành lang dãy %d" % [_sch.short, i + 1], PackedVector3Array([_xf * Vector3(x, 0.01, z), _xf * Vector3(x, base + 0.01, -0.6), _xf * Vector3(x, base + 0.01, -1.1)])])
	_xf = Transform3D.IDENTITY
