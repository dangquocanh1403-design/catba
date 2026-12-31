class_name SmallManBar
extends PetrolKit
## Quán Small Man Bar đối diện cổng Sun Cát Bà (tools/small_man_bar.py -> data/small_man_bar.json), dựng theo quán The Big Man thật ở 222 đường 1/4, chỉ đổi tên.
## Vị trí, bề ngang: ghim Google Maps, Overture, Esri z18. Màu, chữ, bàn ghế, lò pizza, quầy, bàn bi-a: ảnh khách chụp 2024-2026 (chỉ xem, không đưa vào game).
## ESTIMATED: mọi chiều cao, chiều sâu, chỗ cầu thang, mặt sau, bưu điện bên cạnh. TRANG TRÍ: hình trên logo, biển trên nóc, chai lọ, người, xe.
## Khung `_lot()`: gốc góc trái chân mặt tiền, x sang phải khi đứng ngoài phố nhìn vào, y từ nền sân, z ra phía phố.

const TERRA := Color("93402f")
const TERRA_DARK := Color("6f2c20")
const INK := Color("1b1816")
const GLOW := Color("ffe6b0")
const DARK_OAK := Color("4a2f22")
const LEATHER := Color("8e1f22")
const CLAY := Color("a8573c")
const STONES := [Color("b79a75"), Color("a08c74"), Color("8f8a82"), Color("c4aa84"), Color("7f776c"), Color("a89f92"), Color("b08a62")]
const PAINTED := [Color("2f6db4"), Color("e07a26"), Color("c8322b"), Color("3a8f4a"), Color("e2b32e"), Color("7a4aa8"), Color("2b9c9c")]
const F1 := 0.75 # m: sàn tầng trệt
const F2 := 6.6 # sàn tầng pub
const W := 10.0
const D := 10.5
const WALL := 0.25
const DOORS := [[0.9, 4.1], [5.7, 8.9]]
const WELL := [7.4, -5.0] # lỗ cầu thang: x từ, z tới (sát tường phải và tường sau)

var info := {}

static var SUEZ: Font = load("res://fonts/SuezOne-Regular.ttf")
static var LOBSTER: Font = load("res://fonts/Lobster-Regular.ttf")
static var CHALK: Font = load("res://fonts/PatrickHand-Regular.ttf")


static func load_bar() -> Dictionary:
	if not FileAccess.file_exists("res://data/small_man_bar.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/small_man_bar.json"))


func raise_bar(d: Dictionary, leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	info = d
	setup(leaves, noise_tex, cars, 222)
	var laser := ShaderMaterial.new()
	laser.shader = load("res://shaders/laser.gdshader")
	_mats["laser"] = laser
	night_mats.append(laser)
	_mass("BarShell", _shell, 1500.0, 420.0)
	_mass("BarSigns", _signs, 600.0, 420.0)
	_mass("BarBoard", _roof_board, 1500.0, 700.0)
	_mass("BarFront", _front_wall, 420.0, 200.0)
	_mass("BarAwning", _awning, 420.0, 200.0)
	_mass("BarTerrace", _terrace, 300.0, 120.0)
	_mass("BarOven", _pizza_yard, 200.0, 120.0)
	_mass("BarKitchen", _kitchen, 900.0, 200.0)
	_mass("BarGround", _ground_floor, 70.0, 60.0)
	_mass("BarPub", _pub, 60.0, 55.0)
	_mass("BarStairs", _stairwell, 60.0, 55.0)
	_mass("BarPost", _post_office, 900.0, 220.0)
	_tables_all()
	_vehicles()
	_finish_bushes("BarBush")
	_folk()
	_routes()


func _lot() -> void:
	_front(Vector2(info.o[0], info.o[1]), Vector2(info.out[0], info.out[1]), float(info.y))


## Điểm khung quán -> thế giới.
func _w(x: float, y: float, z: float) -> Vector3:
	var f := Vector3(info.out[0], 0, -float(info.out[1])).normalized()
	return Vector3(info.o[0], float(info.y) + y, -float(info.o[1])) + Vector3.UP.cross(f) * x + f * z


## Chữ khối nổi từ phông: tâm `c`, cao `h` (cả hình chữ), không rộng quá `wide`.
func _text3(text: String, font: Font, c: Vector3, h: float, wide: float, deep: float, mat: String, col: Color, side: Color) -> void:
	var tm := TextMesh.new()
	tm.font = font
	tm.font_size = 48
	tm.pixel_size = 0.01
	tm.depth = 0.1
	tm.curve_step = 1.2
	tm.text = text
	var a := tm.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var box := AABB(v[0], Vector3.ZERO)
	for p in v:
		box = box.expand(p)
	var k := minf(h / box.size.y, wide / box.size.x)
	var mid := box.get_center()
	for i in range(0, idx.size(), 3):
		var nn := n[idx[i]]
		if nn.z < -0.5:
			continue
		var q: Array[Vector3] = []
		for e in 3:
			var p := v[idx[i + e]] - mid
			q.append(c + Vector3(p.x * k, p.y * k, p.z * deep / 0.1))
		_tri(mat if nn.z > 0.5 else "trim", q[0], q[1], q[2], nn, col if nn.z > 0.5 else side)


## Chữ phẳng bằng phông riêng (bảng phấn, biển gỗ), quay ra +z của khung hiện tại.
func _ink(text: String, font: Font, pos: Vector3, h: float, wide: float, col: Color, vis := 40.0) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font = font
	lb.font_size = 96
	lb.outline_size = 0
	lb.modulate = col
	lb.double_sided = false
	lb.shaded = false
	lb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	lb.pixel_size = minf(h / 70.0, wide / maxf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x, 1.0))
	lb.transform = _xf * Transform3D(Basis(), pos)
	lb.visibility_range_end = vis
	add_child(lb)


## Tường đá không đều: từng viên lệch cạnh, lệch màu, chừa các ô `gaps` [x0, x1, y0, y1]; vữa là nền phía sau.
func _masonry(xa: float, xb: float, ya: float, yb: float, z: float, gaps: Array, hues: Array, size: float, mortar: Color, solid := false) -> void:
	_holed("stonework", xa, xb, ya, yb, z, 1.0, gaps, mortar, solid)
	var ys := [ya, yb]
	for g: Array in gaps:
		for v: float in [g[2], g[3]]:
			if v > ya + 0.01 and v < yb - 0.01 and not ys.has(v):
				ys.append(v)
	ys.sort()
	for band in ys.size() - 1:
		var rows := maxi(1, roundi((float(ys[band + 1]) - float(ys[band])) / (size * 0.72)))
		for r in rows:
			var y0 := lerpf(ys[band], ys[band + 1], float(r) / rows)
			var y1 := lerpf(ys[band], ys[band + 1], float(r + 1) / rows)
			var runs := [[xa, xb]]
			for g: Array in gaps:
				if float(g[2]) < y1 - 0.01 and float(g[3]) > y0 + 0.01:
					var cut := []
					for q: Array in runs:
						if float(g[1]) <= float(q[0]) or float(g[0]) >= float(q[1]):
							cut.append(q)
							continue
						if float(g[0]) > float(q[0]):
							cut.append([q[0], g[0]])
						if float(g[1]) < float(q[1]):
							cut.append([g[1], q[1]])
					runs = cut
			for q: Array in runs:
				var x: float = q[0]
				while x < float(q[1]) - 0.02:
					var e := x + size * _rng.randf_range(0.65, 1.55)
					if e > float(q[1]) - size * 0.45:
						e = q[1]
					var j := size * 0.10
					var m := size * 0.045
					var r4 := func() -> float: return _rng.randf_range(0.0, j)
					var c := [Vector3(x + m + r4.call(), y0 + m + r4.call(), z + 0.012), Vector3(e - m - r4.call(), y0 + m + r4.call(), z + 0.012),
							Vector3(e - m - r4.call(), y1 - m - r4.call(), z + 0.012), Vector3(x + m + r4.call(), y1 - m - r4.call(), z + 0.012)]
					_quad("stonework", c[0], c[1], c[2], c[3], Vector3.BACK, (hues[_rng.randi() % hues.size()] as Color).darkened(_rng.randf() * 0.18))
					x = e


func _disc(mat: String, c: Vector3, r0: float, r1: float, col: Color, n := 40) -> void:
	for k in n:
		var u := Vector3(cos(TAU * k / n), sin(TAU * k / n), 0)
		var v := Vector3(cos(TAU * (k + 1) / n), sin(TAU * (k + 1) / n), 0)
		if r0 <= 0.0:
			_tri(mat, c, c + u * r1, c + v * r1, Vector3.BACK, col)
		else:
			_quad(mat, c + u * r0, c + v * r0, c + v * r1, c + u * r1, Vector3.BACK, col)


## Logo tròn tự vẽ (không phải logo của quán thật): mũ, ria mép, vành đỏ.
func _badge_bar(x: float, y: float, z: float, r: float, far := 200.0) -> void:
	_disc("plain", Vector3(x, y, z), 0.0, r, Color("fdf6e6"))
	_disc("bulb", Vector3(x, y, z - 0.004), r, r * 1.09, Color("ffb09a")) # viền sáng ban đêm
	_disc("trim", Vector3(x, y, z + 0.006), r * 0.93, r * 1.03, Color("c0261f"))
	_disc("trim", Vector3(x, y, z + 0.006), r * 0.60, r * 0.63, Color("c0261f"))
	var c := Vector2(x, y)
	var hat := _smooth_ring([Vector2(-0.42, 0.10), Vector2(-0.24, 0.13), Vector2(-0.22, 0.38), Vector2(0.0, 0.43), Vector2(0.22, 0.38), Vector2(0.24, 0.13), Vector2(0.42, 0.10), Vector2(0.0, 0.03)], 5)
	_poly("trim", hat, c, r, z + 0.008, INK)
	_poly("trim", PackedVector2Array([Vector2(-0.235, 0.12), Vector2(0.235, 0.12), Vector2(0.23, 0.19), Vector2(-0.23, 0.19)]), c, r, z + 0.011, Color("c0261f"))
	for s: float in [-1.0, 1.0]:
		var half := PackedVector2Array()
		for p: Vector2 in [Vector2(0.0, -0.10), Vector2(0.14, -0.06), Vector2(0.27, -0.13), Vector2(0.38, -0.04), Vector2(0.30, -0.23), Vector2(0.12, -0.25), Vector2(0.0, -0.17)]:
			half.append(Vector2(p.x * s, p.y))
		_poly("trim", half, c, r, z + 0.008, INK)
	_ink("SMALL MAN", SUEZ, Vector3(x, y + r * 0.76, z + 0.02), r * 0.17, r * 0.95, Color("c0261f"), far)
	_ink("CÁT BÀ", LOBSTER, Vector3(x, y - r * 0.44, z + 0.02), r * 0.15, r * 0.6, INK, far)
	_ink("BAR & PUB", SUEZ, Vector3(x, y - r * 0.76, z + 0.02), r * 0.15, r * 0.9, Color("c0261f"), far)


# ---------- vỏ nhà ----------

func _shell() -> void:
	_lot()
	# hai hông, mặt sau
	var side := Color("c9b79c")
	for s: float in [-1.0, 1.0]:
		_on(Vector3(W if s > 0.0 else 0.0, 0, -D * 0.5), PI * 0.5 * s, func() -> void:
			var xs := [[-2.6, 1.3], [1.2, 1.3]]
			_elev(-D * 0.5, D * 0.5, 12.0, 1, 3.7, xs, {"wall": side, "sill": 0.9, "h": 1.5, "frame": INK, "cols": 2})
			if s > 0.0: # phía bếp: hai cửa sổ tầng pub cao hơn mái bếp
				_holed("wall", -D * 0.5, D * 0.5, -0.4, 12.0, 0.0, 1.0, [[-4.3, -3.0, 8.4, 9.6]], side, true)
				_on(Vector3(-3.65, 0, 0), 0.0, _win.bind(0.0, 8.4, 1.3, 1.2, 0.14, {"cols": 2, "frame": INK, "reveal": side}))
			else:
				_face_q("wall", -D * 0.5, D * 0.5, -0.4, 12.0, 0.0, side)
				_solid(Vector3(-D * 0.5, -0.4, 0), Vector3(D * 0.5, -0.4, 0), Vector3(D * 0.5, 12.0, 0), Vector3(-D * 0.5, 12.0, 0)))
	_on(Vector3(W * 0.5, 0, -D), PI, func() -> void:
		_elev(-5.0, 5.0, 6.4, 3, 3.1, [[-3.2, 1.4], [0.0, 1.4]], {"wall": side.darkened(0.06), "sill": 0.9, "h": 1.4, "frame": INK, "cols": 2})
		_face_q("wall", -5.0, 5.0, -0.4, 6.4, 0.0, side.darkened(0.06))
		_solid(Vector3(-5, -0.4, 0), Vector3(5, -0.4, 0), Vector3(5, 15.7, 0), Vector3(-5, 15.7, 0)))
	# mái bằng, gờ
	_top_q("concrete", 0, W, -D, 0, 15.3, Color("8d8a84"))
	_top_q("wall", 0, W, -D, 0, 15.27, Color("8d8a84")) # lớp đổ bóng: bê tông không đổ bóng, nắng sẽ lọt xuống các tầng
	for q: Array in [[0.0, 0.18, -D, 0.0], [W - 0.18, W, -D, 0.0], [0.0, W, -D, -D + 0.18]]:
		_box3("wall", Vector3(q[0], 15.3, q[2]), Vector3(q[1], 16.0, q[3]), side)
	for x: float in [6.4, 8.2]: # bồn nước
		_turned("steel", Vector3(x, 15.9, -7.4), [[0.62, 0.0], [0.62, 1.5], [0.40, 1.75], [0.0, 1.8]], 16, Color("c3c8ca"))
		_box3("steel", Vector3(x - 0.55, 15.3, -7.9), Vector3(x + 0.55, 15.9, -6.9), Color("5d6266"))
	_box3("wall", Vector3(1.0, 15.3, -9.6), Vector3(4.2, 17.9, -6.6), side.lightened(0.1)) # tum thang
	# mặt tiền trên mái hiên: dải đỏ, kính tầng lửng, kính tầng pub, ban công tầng bốn
	_box3("wall", Vector3(-0.04, 6.2, -WALL), Vector3(W + 0.04, 6.8, 0.16), TERRA)
	_box3("wall", Vector3(-0.04, 10.1, -WALL), Vector3(W + 0.04, 12.0, 0.16), TERRA)
	_box3("wall", Vector3(-0.04, 14.4, -1.7), Vector3(W + 0.04, 15.7, 0.16), TERRA)
	for y: float in [6.72, 10.1, 11.92, 14.4, 15.62]:
		_box3("trim", Vector3(-0.08, y, 0.16), Vector3(W + 0.08, y + 0.08, 0.22), TERRA_DARK)
	for x: float in [0.0, W - 0.3]: # hai trụ đỏ hai mép
		_box3("wall", Vector3(x, 4.6, -WALL), Vector3(x + 0.3, 15.7, 0.10), TERRA)
	_glazing(0.3, W - 0.3, 4.8, 6.2, 6, 1)
	_glazing(0.3, W - 0.3, 6.8, 10.1, 6, 3)
	_hit3(Vector3(0.3, 4.8, -0.12), Vector3(W - 0.3, 10.1, -0.06))
	# ban công tầng bốn lùi vào 1,6 m
	_top_q("tile", 0.3, W - 0.3, -1.7, 0.16, 12.02, Color("8f6a55"))
	_on(Vector3(0, 0, -1.6), 0.0, func() -> void:
		var holes := [[1.3, 4.3, 12.5, 14.1], [5.7, 8.7, 12.5, 14.1]]
		_masonry(0.3, W - 0.3, 12.0, 14.4, 0.0, holes, STONES, 0.42, Color("6d655a"))
		for h: Array in holes:
			_win((float(h[0]) + float(h[1])) * 0.5, h[2], 3.0, 1.6, 0.12, {"cols": 4, "frame": INK, "reveal": STONES[0], "lit": 0.8}))
	for s: float in [-1.0, 1.0]:
		var x := W - 0.3 if s > 0.0 else 0.3
		_quad("wall", Vector3(x, 12.0, -1.6), Vector3(x, 12.0, 0.1), Vector3(x, 14.4, 0.1), Vector3(x, 14.4, -1.6), Vector3(-s, 0, 0), TERRA_DARK)
	_box3("steel", Vector3(0.3, 12.98, -0.03), Vector3(W - 0.3, 13.04, 0.05), INK)
	_box3("steel", Vector3(0.3, 12.12, -0.01), Vector3(W - 0.3, 12.15, 0.03), INK)
	for k in 64:
		var x := 0.38 + (W - 0.76) * k / 63.0
		_box3("steel", Vector3(x - 0.009, 12.12, 0.0), Vector3(x + 0.009, 13.0, 0.018), INK)
	for x: float in [0.75, 1.5, 8.5, 9.2]: # cây hai đầu ban công
		_box3("trim", Vector3(x - 0.28, 12.02, -0.75), Vector3(x + 0.28, 12.4, -0.35), Color("6b4a38"))
		_bush(_xf * Vector3(x, 12.35, -0.5), _rng.randf_range(0.7, 0.95))


## Vách kính khung đen: `nx` cột, `ny` hàng.
func _glazing(x0: float, x1: float, y0: float, y1: float, nx: int, ny: int) -> void:
	_face_q("clear", x0, x1, y0, y1, -0.08, Color.WHITE)
	for k in nx + 1:
		var x := lerpf(x0, x1, float(k) / nx)
		_box3("trim", Vector3(x - 0.045, y0, -0.14), Vector3(x + 0.045, y1, 0.0), INK)
	for k in ny + 1:
		var y := lerpf(y0, y1, float(k) / ny)
		_box3("trim", Vector3(x0, y - 0.04, -0.13), Vector3(x1, y + 0.04, -0.01), INK)


func _signs() -> void:
	_lot()
	_badge_bar(W * 0.5, 11.05, 0.24, 0.92)
	# chữ khối kem đứng trên mép mái hiên, khung thép phía sau
	const Z := 5.16
	_light(Vector3(5.0, 11.2, 2.4), 5.5, Color("fff0dc"))
	_text3("SMALL MAN", SUEZ, Vector3(5.3, 5.62, Z), 1.35, 9.6, 0.16, "bulb", GLOW, Color("8a6a3a"))
	_text3("The", SUEZ, Vector3(1.75, 7.02, Z), 0.95, 3.0, 0.14, "bulb", GLOW, Color("8a6a3a"))
	for y: float in [5.2, 6.05]:
		_box3("steel", Vector3(0.3, y, Z - 0.17), Vector3(10.3, y + 0.05, Z - 0.11), INK)
	_box3("steel", Vector3(0.7, 6.85, Z - 0.17), Vector3(2.8, 6.9, Z - 0.11), INK)
	for x: float in [0.8, 2.7, 5.3, 7.9, 10.0]:
		_strut(Vector3(x, 4.55, Z - 0.14), Vector3(x, 7.2 if x < 3.0 else 6.1, Z - 0.14), 0.06, INK)
		_strut(Vector3(x, 4.5, Z - 1.3), Vector3(x, 6.0, Z - 0.16), 0.05, INK)
	_text3("Restaurant & Bar", LOBSTER, Vector3(4.9, 3.95, 5.25), 0.82, 6.6, 0.04, "bulb", Color("fbf7ee"), Color("b9b4a6"))
	_label("222 ĐƯỜNG 1/4 - CÁT BÀ", Vector3(12.0, 3.70, 5.26), Vector3.BACK, 0.17, 3.2, Color("e9d6a8"), 90.0, 3)
	_ink("Pizza · Pasta · Steak", LOBSTER, Vector3(12.0, 4.18, 5.26), 0.34, 3.4, Color("fbf7ee"), 120.0)
	_light(Vector3(5.0, 6.0, 7.2), 9.0, Color("ffdba0"))


## Biển lớn trên nóc: biển của quán (ngoài đời là quảng cáo bất động sản, không chép lại).
func _roof_board() -> void:
	_lot()
	const Z := -0.25
	_box3("trim", Vector3(-0.1, 15.9, Z - 0.12), Vector3(10.1, 20.9, Z), Color("23262a"))
	_face_q("plain", 0.0, 10.0, 16.0, 20.8, Z + 0.01, Color("1d1a1c"))
	_poly("plain", PackedVector2Array([Vector2(0, 16.0), Vector2(10, 16.0), Vector2(10, 17.2), Vector2(6.6, 16.75), Vector2(3.2, 17.3), Vector2(0, 16.9)]), Vector2.ZERO, 1.0, Z + 0.014, TERRA)
	_text3("SMALL MAN BAR", SUEZ, Vector3(6.15, 19.45, Z + 0.05), 1.0, 7.0, 0.04, "bulb", GLOW, Color("8a6a3a"))
	_text3("Restaurant · Pizza · Pub", LOBSTER, Vector3(6.15, 18.25, Z + 0.04), 0.62, 6.6, 0.02, "plain", Color("f6f1e4"), Color("b9b4a6"))
	_label("ĐỐI DIỆN CỔNG SUN CÁT BÀ", Vector3(5.0, 16.42, Z + 0.05), Vector3.BACK, 0.34, 8.4, Color("fff3d8"), 260.0, 4)
	_badge_bar(1.45, 18.85, Z + 0.03, 1.15, 260.0)
	for x: float in [0.4, 3.45, 6.55, 9.6]:
		_strut(Vector3(x, 15.3, Z - 0.2), Vector3(x, 20.8, Z - 0.2), 0.12, Color("4d5358"))
		_strut(Vector3(x, 15.3, Z - 2.6), Vector3(x, 20.2, Z - 0.25), 0.09, Color("4d5358"))
		_strut(Vector3(x, 17.7, Z - 0.2), Vector3(x, 17.7, Z - 1.4), 0.06, Color("4d5358"))
	for y: float in [16.4, 18.4, 20.4]:
		_strut(Vector3(0.0, y, Z - 0.2), Vector3(10.0, y, Z - 0.2), 0.08, Color("4d5358"))
	for x: float in [2.6, 7.4]:
		_light(Vector3(x, 20.6, 2.6), 7.5, Color("fff0dc"))
	for x: float in [1.7, 5.0, 8.3]: # ba đèn hắt
		_strut(Vector3(x, 20.9, Z), Vector3(x, 21.3, Z + 1.1), 0.05, INK)
		_box3("steel", Vector3(x - 0.2, 21.2, Z + 0.95), Vector3(x + 0.2, 21.36, Z + 1.25), INK)
		_box3("bulb", Vector3(x - 0.17, 21.17, Z + 0.98), Vector3(x + 0.17, 21.2, Z + 1.22), Color("fff3d8"))


# ---------- mặt tiền tầng trệt, bậc thềm ----------

func _front_wall() -> void:
	_lot()
	var gaps := []
	for q: Array in DOORS:
		gaps.append([q[0], q[1], F1, 3.35])
	_masonry(0.0, W, 0.0, 4.8, 0.0, gaps, STONES, 0.40, Color("5f574c"), true)
	for q: Array in DOORS:
		var a: float = q[0]
		var b: float = q[1]
		for x: float in [a, b - 0.1]:
			_box3("trim", Vector3(x, F1, -WALL - 0.03), Vector3(x + 0.1, 3.35, 0.05), DARK_OAK)
		_box3("trim", Vector3(a, 3.22, -WALL - 0.03), Vector3(b, 3.35, 0.05), DARK_OAK)
		_top_q("trim", a, b, -WALL, 0.02, F1 + 0.012, DARK_OAK.lightened(0.1))
		for e: float in [-1.0, 1.0]: # ba cánh xếp gọn về mỗi bên
			for k in 3:
				var hinge := Vector3((a + 0.12 if e < 0.0 else b - 0.12) - e * 0.07 * k, F1 + 0.02, -0.12)
				_on(hinge, (0.24 if k % 2 else -0.16) * e, func() -> void:
					_box3("trim", Vector3(-0.022, 0, 0.0), Vector3(0.022, 0.75, 0.62), DARK_OAK)
					_box3("trim", Vector3(-0.022, 2.32, 0.0), Vector3(0.022, 2.44, 0.62), DARK_OAK)
					for z: float in [0.0, 0.54]:
						_box3("trim", Vector3(-0.022, 0.75, z), Vector3(0.022, 2.32, z + 0.08), DARK_OAK)
					_box3("clear", Vector3(-0.004, 0.75, 0.08), Vector3(0.004, 2.32, 0.54), Color.WHITE))
	# biển gỗ lượn sóng
	for q: Array in [[2.5, "Pizza & Pasta"], [7.3, "Restaurant & Bar"]]:
		var ring := PackedVector2Array()
		for k in 25:
			var t := k / 24.0
			ring.append(Vector2(lerpf(-1.35, 1.35, t), 0.24 + 0.05 * sin(t * 13.0 + float(q[0]))))
		for k in 25:
			var t := 1.0 - k / 24.0
			ring.append(Vector2(lerpf(-1.35, 1.35, t), -0.24 + 0.05 * sin(t * 11.0 + 1.0)))
		_poly("trim", ring, Vector2(q[0], 3.78), 1.0, 0.09, Color("9a6b40"))
		_box3("trim", Vector3(float(q[0]) - 1.2, 3.62, 0.0), Vector3(float(q[0]) + 1.2, 3.94, 0.085), Color("6b4528"))
		_ink(q[1], LOBSTER, Vector3(q[0], 3.80, 0.10), 0.34, 2.3, Color("fff0cf"), 60.0)
	# đèn neon tròn STEAK house trên trụ giữa
	_disc("trim", Vector3(4.9, 3.02, 0.05), 0.0, 0.52, INK)
	_disc("bulb", Vector3(4.9, 3.02, 0.06), 0.46, 0.50, Color("ff5a3c"))
	_text3("STEAK", SUEZ, Vector3(4.9, 3.10, 0.07), 0.22, 0.80, 0.02, "bulb", Color("ffd27a"), INK)
	_text3("house", LOBSTER, Vector3(4.9, 2.82, 0.07), 0.19, 0.6, 0.02, "bulb", Color("ff7a5a"), INK)
	for x: float in [0.45, 4.2, 5.6, 9.45]: # đèn tường
		_box3("steel", Vector3(x - 0.05, 2.75, 0.0), Vector3(x + 0.05, 3.05, 0.10), INK)
		_box3("bulb", Vector3(x - 0.045, 2.6, 0.03), Vector3(x + 0.045, 2.75, 0.12), Color("ffcf86"))
	for x: float in [0.45, 9.55]: # loa
		_box3("trim", Vector3(x - 0.16, 3.42, 0.02), Vector3(x + 0.16, 3.92, 0.28), INK)
		_disc("trim", Vector3(x, 3.57, 0.285), 0.0, 0.11, Color("3a3d40"), 16)
		_disc("trim", Vector3(x, 3.79, 0.285), 0.0, 0.06, Color("3a3d40"), 12)
	_steps()
	# tivi, tủ đồ uống, chậu cây góc trái trên thềm; bảng phấn trước trụ giữa
	_chalk_stand(Vector3(4.9, F1, 0.34), 0.0)
	for q: Array in [[0.32, 0.45], [9.62, 0.45]]:
		_potted(Vector3(q[0], F1, q[1]), 0.8)


## Thềm và bốn bậc cong màu đất nung.
func _steps() -> void:
	const N := 28
	const X0 := 0.0
	const X1 := 9.95
	var edge := func(k: int, i: int) -> Vector3: # mép ngoài bậc k (0 = thềm), điểm i
		var u := 2.0 * i / N - 1.0
		var f := 1.0 - 0.55 * pow(absf(u), 5.0)
		return Vector3(lerpf(X0, X1, float(i) / N), F1 - 0.15 * k, (0.78 + 0.33 * k) * f)
	for i in N:
		_quad("tile", Vector3((edge.call(0, i) as Vector3).x, F1, 0.0), Vector3((edge.call(0, i + 1) as Vector3).x, F1, 0.0), edge.call(0, i + 1), edge.call(0, i), Vector3.UP, CLAY)
		_solid(Vector3((edge.call(0, i) as Vector3).x, F1, -0.1), Vector3((edge.call(0, i + 1) as Vector3).x, F1, -0.1), edge.call(0, i + 1), edge.call(0, i))
		for k in 5:
			var a: Vector3 = edge.call(k, i)
			var b: Vector3 = edge.call(k, i + 1)
			var dn := Vector3.DOWN * 0.15
			var n := Vector3(-(b.z - a.z), 0, b.x - a.x).normalized()
			_quad("tile", a, b, b + dn, a + dn, n, CLAY.darkened(0.22))
			_quad("trim", a + n * 0.006, b + n * 0.006, b + n * 0.006 + dn * 0.22, a + n * 0.006 + dn * 0.22, n, Color("d9b48a"))
			if k < 4:
				var c: Vector3 = edge.call(k + 1, i)
				var e: Vector3 = edge.call(k + 1, i + 1)
				_quad("tile", a + dn, b + dn, e, c, Vector3.UP, CLAY)
		var lo0: Vector3 = edge.call(5, i)
		var lo1: Vector3 = edge.call(5, i + 1)
		_solid(edge.call(0, i), edge.call(0, i + 1), lo1, lo0)
	for x: float in [X0, X1]:
		var z: float = (edge.call(4, 0) as Vector3).z
		_quad("tile", Vector3(x, 0, 0), Vector3(x, 0, z), Vector3(x, F1, (edge.call(0, 0) as Vector3).z), Vector3(x, F1, 0), Vector3(-1.0 if x == X0 else 1.0, 0, 0), CLAY.darkened(0.15))
		_solid(Vector3(x, 0, 0), Vector3(x, 0, z), Vector3(x, F1 + 0.5, (edge.call(0, 0) as Vector3).z), Vector3(x, F1 + 0.5, 0))


func _chalk_stand(p: Vector3, yaw: float) -> void:
	_on(p, yaw, func() -> void:
		_box3("trim", Vector3(-0.44, 0.0, -0.05), Vector3(0.44, 1.72, 0.0), DARK_OAK)
		_face_q("plain", -0.39, 0.39, 0.08, 1.66, 0.006, Color("1f2422"))
		_ink("HAPPY HOUR", SUEZ, Vector3(0, 1.52, 0.02), 0.10, 0.70, Color("ffd76a"), 25.0)
		var rows := [["18h - 20h", Color("ffffff")], ["PIZZA", Color("ff9a6a")], ["BURGER · PASTA", Color("f4f4ee")], ["Cocktail 2 tặng 1", Color("8fd3ff")], ["Bia tươi / Draft beer", Color("ffe08a")], ["Live DJ mỗi tối", Color("ff8fc4")], ["Pub tầng 3 mở đến 3h", Color("bff09a")]]
		for i in rows.size():
			_ink(rows[i][0], CHALK, Vector3(0, 1.33 - 0.19 * i, 0.02), 0.115, 0.70, rows[i][1], 18.0)
		_hit3(Vector3(-0.44, 0, -0.05), Vector3(0.44, 1.7, 0.02)))


func _potted(p: Vector3, k: float) -> void:
	_turned("trim", p, [[0.13 * k, 0.0], [0.22 * k, 0.42 * k], [0.24 * k, 0.46 * k], [0.19 * k, 0.46 * k], [0.18 * k, 0.40 * k]], 12, Color("8b4a34"))
	_turned("soil", p, [[0.185 * k, 0.40 * k], [0.0, 0.41 * k]], 12, Color("4a3628"))
	_bush(_xf * (p + Vector3(0, 0.36 * k, 0)), k)


# ---------- mái hiên, dây đèn, cờ ----------

func _awning() -> void:
	_lot()
	const Z := 5.1
	for q: Array in [[-0.5, 0.0], [14.0, PI]]:
		var x: float = q[0]
		_box3("trim", Vector3(minf(x, x + 0.1), 3.3, 0.0), Vector3(maxf(x, x + 0.1), 4.6, Z), INK)
	_box3("trim", Vector3(-0.5, 3.3, Z), Vector3(14.1, 4.6, Z + 0.12), INK)
	for y: float in [3.34, 4.5]:
		_face_q("trim", -0.45, 14.05, y, y + 0.05, Z + 0.126, TERRA)
	_top_q("sheet", -0.4, 14.0, 0.0, Z, 4.36, Color("4a4d50"))
	_top_q("trim", -0.4, 14.0, 0.0, Z, 4.32, Color("2a2c2e"), -1.0)
	_hit3(Vector3(-0.5, 3.5, 0.0), Vector3(14.1, 4.6, Z + 0.12))
	var frames := [-0.35, 3.25, 6.55, 9.9, 13.85]
	for x: float in frames: # vì kèo thép đen
		_strut(Vector3(x, 3.42, 0.0), Vector3(x, 3.42, Z), 0.06, INK)
		_strut(Vector3(x, 4.2, 0.0), Vector3(x, 4.2, Z), 0.06, INK)
		for k in 6:
			var z0 := Z * k / 6.0
			_strut(Vector3(x, 3.42 if k % 2 else 4.2, z0), Vector3(x, 4.2 if k % 2 else 3.42, z0 + Z / 6.0), 0.035, INK)
	for x: float in [-0.35, 9.9, 13.85]:
		_box3("steel", Vector3(x - 0.06, 0.0, Z - 0.16), Vector3(x + 0.06, 3.5, Z - 0.04), INK)
		_box3("steel", Vector3(x - 0.14, 0.0, Z - 0.24), Vector3(x + 0.14, 0.03, Z + 0.04), INK)
		_post_hit(Vector3(x, 0, Z - 0.1), 0.08, 3.3)
	# vải che: kem và đỏ cam, võng nhẹ
	for k in frames.size() - 1:
		for r in 3:
			var x0 := float(frames[k]) + 0.1
			var x1 := float(frames[k + 1]) - 0.1
			var z0 := 0.25 + 1.62 * r
			var col := Color("efe3c6") if (k + r) % 2 == 0 else Color("d9582e")
			for h in 6:
				var a := h / 6.0
				var b := (h + 1) / 6.0
				var ya := 3.66 - 0.9 * a * (1.0 - a)
				var yb := 3.66 - 0.9 * b * (1.0 - b)
				_quad("plain", Vector3(lerpf(x0, x1, a), ya, z0), Vector3(lerpf(x0, x1, b), yb, z0), Vector3(lerpf(x0, x1, b), yb, z0 + 1.45), Vector3(lerpf(x0, x1, a), ya, z0 + 1.45), Vector3.DOWN, col)
	for z: float in [0.9, 2.5, 4.1]:
		for k in frames.size() - 1:
			_bulbs(Vector3(frames[k], 3.36, z), Vector3(frames[k + 1], 3.36, z))
	# dây cờ các nước ở mép ngoài và mép trong
	var n := 0
	for z: float in [4.9, 1.7]:
		for k in frames.size() - 1:
			var a := Vector3(frames[k], 3.36, z)
			var b := Vector3(frames[k + 1], 3.36, z)
			for h in 7:
				var t0 := h / 7.0
				var t1 := (h + 1) / 7.0
				var p := a.lerp(b, t0) - Vector3.UP * 0.9 * t0 * (1.0 - t0)
				var q := a.lerp(b, t1) - Vector3.UP * 0.9 * t1 * (1.0 - t1)
				_rod3("bars", p, q, 0.012, INK)
				_flaglet((p + q) * 0.5, n)
				n += 1
	for q: Array in [[1.4, 5.0], [4.9, 5.0], [8.2, 5.0], [11.9, 5.0]]: # giỏ cây treo
		_strut(Vector3(q[0], 3.3, float(q[1]) - 0.1), Vector3(q[0], 2.95, float(q[1]) - 0.1), 0.012, INK)
		_turned("trim", Vector3(q[0], 2.72, float(q[1]) - 0.1), [[0.09, 0.0], [0.17, 0.2], [0.18, 0.24]], 10, Color("6b4a38"))
		_bush(_xf * Vector3(q[0], 2.72, float(q[1]) - 0.1), 0.5)
	for x: float in [2.0, 7.6, 12.0]:
		_light(Vector3(x, 3.0, 3.4), 8.0, Color("ffcf8a"))


## Cờ nhỏ hai mặt treo dưới dây, tâm mép trên `p`.
func _flaglet(p: Vector3, k: int) -> void:
	const FLAGS := [["v", "0055a4", "ffffff", "ef4135"], ["h", "000000", "dd0000", "ffce00"], ["vn"], ["v", "009246", "ffffff", "ce2b37"], ["h", "ae1c28", "ffffff", "21468b"], ["jp"], ["h", "ffffff", "ffffff", "d52b1e"], ["v", "000000", "fae042", "ed2939"], ["se"], ["h", "a51931", "f4f5f8", "2d2a4a"]]
	var f: Array = FLAGS[k % FLAGS.size()]
	var x0 := p.x - 0.19
	var y0 := p.y - 0.28
	var z := p.z
	if f[0] == "v" or f[0] == "h":
		for i in 3:
			if f[0] == "v":
				_face_q("plain", x0 + 0.38 * i / 3.0, x0 + 0.38 * (i + 1) / 3.0, y0, p.y, z, Color(f[i + 1]))
			else:
				_face_q("plain", x0, x0 + 0.38, p.y - 0.28 * (i + 1) / 3.0, p.y - 0.28 * i / 3.0, z, Color(f[i + 1]))
		return
	_face_q("plain", x0, x0 + 0.38, y0, p.y, z, {"vn": Color("d0241c"), "jp": Color("f7f7f4"), "se": Color("0a5da8")}[f[0]])
	for s: float in [-1.0, 1.0]:
		var c := Vector3(p.x, p.y - 0.14, z + 0.006 * s)
		if f[0] == "se":
			for q: Array in [[-0.19, 0.19, -0.025, 0.025], [-0.075, -0.025, -0.14, 0.14]]:
				_quad("plain", c + Vector3(q[0], q[2], 0), c + Vector3(q[1], q[2], 0), c + Vector3(q[1], q[3], 0), c + Vector3(q[0], q[3], 0), Vector3(0, 0, s), Color("fecc02"))
		else:
			var m := 10 if f[0] == "vn" else 14
			for i in m:
				var ra := (0.085 if i % 2 == 0 else 0.034) if f[0] == "vn" else 0.075
				var rb := (0.085 if i % 2 == 1 else 0.034) if f[0] == "vn" else 0.075
				var a := PI * 0.5 + TAU * i / m
				var b := PI * 0.5 + TAU * (i + 1) / m
				_tri("plain", c, c + Vector3(cos(a), sin(a), 0) * ra, c + Vector3(cos(b), sin(b), 0) * rb, Vector3(0, 0, s), Color("ffd23c") if f[0] == "vn" else Color("bc002d"))


# ---------- sân trước ----------

func _terrace() -> void:
	_lot()
	_drape("slab", info.terrace, 0.022, Color("8b8984"), 0.12)
	_strip("granite", info.kerb, 0.32, 0.05, Color("d8d4cb"))
	_lot()
	for q: Array in [[-0.45, 6.6], [3.95, 6.7], [5.85, 6.7], [9.9, 6.6]]:
		_potted(Vector3(q[0], 0.02, q[1]), 0.85)
	_on(Vector3(10.35, 0.0, 6.4), 0.25, func() -> void: # giá thực đơn
		_box3("trim", Vector3(-0.03, 0, -0.03), Vector3(0.03, 1.05, 0.03), DARK_OAK)
		_box3("trim", Vector3(-0.2, 0, -0.2), Vector3(0.2, 0.05, 0.2), DARK_OAK)
		_box3("trim", Vector3(-0.27, 1.0, -0.03), Vector3(0.27, 1.55, 0.03), DARK_OAK)
		_face_q("plain", -0.23, 0.23, 1.04, 1.51, 0.034, Color("f3e9d2"))
		_ink("MENU", SUEZ, Vector3(0, 1.44, 0.045), 0.06, 0.4, TERRA, 14.0)
		for i in 5:
			_ink(["Pizza Margherita", "Steak & chips", "Spaghetti", "Bún chả", "Trà chanh"][i], CHALK, Vector3(0, 1.35 - 0.065 * i, 0.045), 0.05, 0.4, INK, 10.0)
		_hit3(Vector3(-0.2, 0, -0.2), Vector3(0.2, 1.5, 0.2)))
	for q: Array in [[10.35, 1.5], [14.6, 1.5]]: # dù đỏ gấp
		_tube(Vector3(q[0], 0.0, q[1]), Vector3(q[0], 2.7, q[1]), 0.025, 0.02, Color("d8d4cb"), "steel", 8)
		_turned("plain", Vector3(q[0], 0.0, q[1]), [[0.05, 1.05], [0.15, 1.2], [0.12, 2.0], [0.04, 2.62]], 10, Color("b5201d"))
		_turned("concrete", Vector3(q[0], 0.0, q[1]), [[0.27, 0.0], [0.27, 0.07], [0.0, 0.08]], 14, Color("6d6f70"))
		_post_hit(Vector3(q[0], 0, q[1]), 0.15, 2.0)


# ---------- góc lò pizza ----------

func _pizza_yard() -> void:
	_lot()
	_box3("slab", Vector3(10.0, -0.1, -3.3), Vector3(15.5, 0.04, 0.3), Color("8f8a80"))
	# mái ngói gỗ dốc ra phía trước
	const Y1 := 4.5
	const Y0 := 3.75
	for r in 9:
		var t0 := r / 9.0
		var t1 := (r + 1) / 9.0
		for k in 14:
			var x := 10.02 + 0.392 * k
			var col := Color("6e4d36").darkened(_rng.randf() * 0.3).lightened(_rng.randf() * 0.08)
			var lift := 0.012 * _rng.randf()
			_quad("wood", Vector3(x, lerpf(Y1, Y0, t0) + lift, lerpf(-3.3, 0.0, t0)), Vector3(x + 0.38, lerpf(Y1, Y0, t0) + lift, lerpf(-3.3, 0.0, t0)), Vector3(x + 0.38, lerpf(Y1, Y0, t1) + 0.05 + lift, lerpf(-3.3, 0.0, t1) + 0.04), Vector3(x, lerpf(Y1, Y0, t1) + 0.05 + lift, lerpf(-3.3, 0.0, t1) + 0.04), Vector3(0, 0.97, 0.22), col)
	_quad("wood", Vector3(10, Y1 - 0.06, -3.3), Vector3(15.5, Y1 - 0.06, -3.3), Vector3(15.5, Y0 - 0.04, 0.02), Vector3(10, Y0 - 0.04, 0.02), Vector3(0, -0.97, -0.22), Color("4a3425"))
	for x: float in [10.12, 15.4]:
		_box3("wood", Vector3(x - 0.07, 0, -0.1), Vector3(x + 0.07, Y0, 0.04), DARK_OAK)
		_post_hit(Vector3(x, 0, -0.03), 0.08, 3.0)
	_oven(Vector3(11.75, 0.04, -1.75))
	_counter_glass(Vector3(13.85, 0.04, -0.55))
	# bảng phấn trên hông nhà, nhìn ra góc lò
	_on(Vector3(10.0, 2.35, -1.55), PI * 0.5, func() -> void:
		_box3("wood", Vector3(-1.05, -0.62, 0.0), Vector3(1.05, 0.62, 0.05), DARK_OAK)
		_face_q("plain", -0.98, 0.98, -0.55, 0.55, 0.056, Color("1f2422"))
		_ink("PizzaHouse", LOBSTER, Vector3(0, 0.33, 0.07), 0.24, 1.7, Color("ffd76a"), 30.0)
		for i in 4:
			_ink(["Margherita", "Hải sản Cát Bà", "Pepperoni", "Bốn loại phô mai"][i], CHALK, Vector3(-0.35, 0.08 - 0.155 * i, 0.07), 0.11, 1.1, Color("f4f4ee"), 16.0)
			_ink(["149k", "189k", "169k", "179k"][i], CHALK, Vector3(0.68, 0.08 - 0.155 * i, 0.07), 0.11, 0.5, Color("ffb27a"), 16.0))
	_light(Vector3(12.6, 3.0, -0.9), 6.5, Color("ffb566"))


## Lò vòm khảm cam xanh, ống khói, củi xếp dưới bệ.
func _oven(p: Vector3) -> void:
	_on(p, 0.0, func() -> void:
		_on(Vector3(0, 0, 0.95), 0.0, func() -> void: _masonry(-0.95, 0.95, 0.0, 0.92, 0.0, [[-0.6, 0.6, 0.12, 0.72]], STONES, 0.26, Color("5f574c")))
		for s: float in [-1.0, 1.0]:
			_on(Vector3(0.95 * s, 0, 0.0), PI * 0.5 * s, func() -> void: _masonry(-0.95, 0.95, 0.0, 0.92, 0.0, [], STONES, 0.26, Color("5f574c")))
		_box3("slab", Vector3(-1.02, 0.90, -0.95), Vector3(1.02, 1.0, 1.05), Color("a8a196"))
		_box3("trim", Vector3(-0.6, 0.12, 0.30), Vector3(0.6, 0.72, 0.32), Color("15120f")) # hốc củi
		_top_q("trim", -0.6, 0.6, 0.3, 0.95, 0.12, Color("2a221c"))
		for r in 4:
			for k in 8:
				var x := -0.52 + 0.148 * k + 0.05 * (r % 2)
				_tube(Vector3(x, 0.19 + 0.13 * r, 0.33), Vector3(x, 0.19 + 0.13 * r, 0.84 + 0.05 * ((k * 5 + r) % 3)), 0.062, 0.062, Color("8a6242").darkened(0.12 * ((k + r) % 3)), "wood", 7)
		var prof := []
		for k in 11:
			var a := PI * 0.5 * k / 10.0
			prof.append([0.92 * cos(a) if k < 10 else 0.0, 1.0 + 0.86 * sin(a)])
		var hues := [Color("e07a26"), Color("2f6db4"), Color("ef9a3a"), Color("4b93cf"), Color("e8dcc0")]
		_turned("tile", Vector3(0, 0, -0.02), prof, 34, Color.WHITE, func(a: float, y: float) -> Color:
			var band := int((y - 1.0) / 0.12)
			return (hues[(int(a * 34.0) * 3 + band * 7 + int(sin(a * 40.0 + band) * 2.0) + 20) % 5] as Color).darkened(0.12 * fposmod(sin(a * 91.0 + y * 37.0) * 43.7, 1.0)))
		# miệng lò: vành gạch, lòng tối, than hồng
		for k in 12:
			var a := PI * k / 12.0
			var b := PI * (k + 1) / 12.0
			var u := Vector3(cos(a), sin(a), 0)
			var v := Vector3(cos(b), sin(b), 0)
			var c := Vector3(0, 1.0, 0.98)
			_quad("brick", c + u * 0.36, c + v * 0.36, c + v * 0.5, c + u * 0.5, Vector3.BACK, Color("a8573c"))
			_quad("brick", c + u * 0.5, c + v * 0.5, c + v * 0.5 - Vector3(0, 0, 0.5), c + u * 0.5 - Vector3(0, 0, 0.5), u, Color("93492f"))
			_quad("trim", c + u * 0.36, c + v * 0.36, c + v * 0.36 - Vector3(0, 0, 0.4), c + u * 0.36 - Vector3(0, 0, 0.4), -u, Color("241a14"))
			_tri("trim", c - Vector3(0, 0, 0.4), c + u * 0.36 - Vector3(0, 0, 0.4), c + v * 0.36 - Vector3(0, 0, 0.4), Vector3.BACK, Color("140e0a"))
		for k in 6:
			_box3("bulb", Vector3(-0.28 + 0.09 * k, 1.0, 0.62), Vector3(-0.21 + 0.09 * k, 1.05 + 0.05 * (k % 3), 0.72), Color("ff7a24") if k % 2 else Color("ffb23c"))
		_tube(Vector3(0, 1.8, 0.35), Vector3(0, 3.6, 0.35), 0.11, 0.11, Color("4a4d50"), "steel", 12)
		_tube(Vector3(0, 3.6, 0.35), Vector3(0, 5.1, 0.35), 0.11, 0.11, Color("4a4d50"), "steel", 12)
		_turned("steel", Vector3(0, 5.15, 0.35), [[0.24, 0.0], [0.0, 0.16]], 12, Color("3a3d40"))
		_hit3(Vector3(-0.98, 0, -0.95), Vector3(0.98, 1.85, 1.02)))
	_strut(p + Vector3(-1.25, 0.02, 0.75), p + Vector3(-1.15, 1.95, 0.35), 0.03, Color("8a6242")) # xẻng pizza
	_box3("steel", p + Vector3(-1.32, 1.85, 0.3), p + Vector3(-1.0, 2.2, 0.33), Color("b9bec1"))


## Quầy kính "Fresh Pizza": chân gỗ cháy, mái ngói nhỏ.
func _counter_glass(p: Vector3) -> void:
	_on(p, 0.0, func() -> void:
		for k in 9:
			var x := -1.1 + 0.245 * k
			_box3("wood", Vector3(x, 0.0, -0.32), Vector3(x + 0.235, 0.92, 0.34), Color("2b211b").lightened(0.05 * (k % 3)))
		_box3("wood", Vector3(-1.16, 0.92, -0.38), Vector3(1.16, 0.98, 0.42), Color("8a6242"))
		_box3("clear", Vector3(-1.05, 0.98, 0.28), Vector3(1.05, 1.42, 0.30), Color.WHITE)
		_box3("steel", Vector3(-1.07, 1.42, -0.1), Vector3(1.07, 1.45, 0.31), Color("b9bec1"))
		for k in 4: # pizza trên khay
			var c := Vector3(-0.78 + 0.52 * k, 1.0, 0.04)
			_turned("trim", c, [[0.21, 0.0], [0.22, 0.025], [0.19, 0.035], [0.0, 0.03]], 16, Color("d8a659"))
			_turned("trim", c + Vector3(0, 0.012, 0), [[0.175, 0.022], [0.0, 0.024]], 16, Color("c8492a") if k % 2 else Color("e0b04a"))
			for h in 7:
				var a := h * 0.9
				_box3("trim", c + Vector3(cos(a) * 0.1 - 0.02, 0.035, sin(a) * 0.1 - 0.02), c + Vector3(cos(a) * 0.1 + 0.02, 0.045, sin(a) * 0.1 + 0.02), Color("8f2a1c") if h % 2 else Color("4f7a35"))
		for x: float in [-1.12, 1.12]:
			_box3("wood", Vector3(x - 0.04, 0.0, -0.36), Vector3(x + 0.04, 2.35, -0.28), DARK_OAK)
			_box3("wood", Vector3(x - 0.04, 0.98, 0.32), Vector3(x + 0.04, 2.2, 0.40), DARK_OAK)
		for r in 4:
			for k in 10:
				var x := -1.3 + 0.262 * k
				_quad("wood", Vector3(x, 2.62 - 0.11 * r, -0.4 + 0.27 * r), Vector3(x + 0.25, 2.62 - 0.11 * r, -0.4 + 0.27 * r), Vector3(x + 0.25, 2.53 - 0.11 * r, -0.1 + 0.27 * r), Vector3(x, 2.53 - 0.11 * r, -0.1 + 0.27 * r), Vector3(0, 0.94, 0.33), Color("7a573d").darkened(0.12 * ((k * 3 + r) % 4)))
		_top_q("wood", -1.3, 1.3, -0.4, 0.7, 2.18, Color("4a3425"), -1.0)
		_box3("trim", Vector3(-0.85, 1.92, 0.42), Vector3(0.85, 2.18, 0.46), TERRA)
		_ink("Fresh Pizza", LOBSTER, Vector3(0, 2.06, 0.47), 0.2, 1.5, Color("fff0cf"), 45.0)
		_box3("bulb", Vector3(-0.9, 1.86, 0.3), Vector3(0.9, 1.89, 0.34), Color("ffd9a0"))
		_hit3(Vector3(-1.16, 0, -0.38), Vector3(1.16, 1.42, 0.42)))


## Nhà bếp mái tôn xám sau lò pizza, và tường chắn phía sau khu đất.
func _kitchen() -> void:
	_lot()
	const X0 := 10.0
	const X1 := 15.5
	const Z0 := -12.6
	const Z1 := -3.3
	var wall := Color("cfc6b4")
	_holed("wall", X0, X1, -0.3, 4.5, Z1, 1.0, [[10.35, 11.0, 1.5, 2.6]], wall, true)
	_on(Vector3(10.675, 0, Z1), 0.0, _win.bind(0.0, 1.5, 0.65, 1.1, 0.12, {"cols": 1, "frame": DARK_OAK, "reveal": wall, "lit": 1.0}))
	_on(Vector3(X1, 0, (Z0 + Z1) * 0.5), PI * 0.5, func() -> void:
		var h := (Z1 - Z0) * 0.5
		_holed("wall", -h, h, -0.4, 4.1, 0.0, 1.0, [[-2.6, -1.4, 1.5, 2.5], [1.4, 2.6, 1.5, 2.5]], wall, true)
		for x: float in [-2.0, 2.0]:
			_win(x, 1.5, 1.2, 1.0, 0.12, {"cols": 2, "frame": Color("5d6368"), "reveal": wall, "lit": 0.7, "grille": true})
		for x: float in [-0.35, 0.45]: # cục nóng điều hòa
			_box3("trim", Vector3(x - 0.36, 2.7, 0.0), Vector3(x + 0.36, 3.25, 0.3), Color("d9dbda"))
			_disc("trim", Vector3(x - 0.06, 2.97, 0.305), 0.0, 0.21, Color("8d9296"), 18))
	_on(Vector3((X0 + X1) * 0.5, 0, Z0), PI, func() -> void:
		_holed("wall", -(X1 - X0) * 0.5, (X1 - X0) * 0.5, -0.4, 4.1, 0.0, 1.0, [], wall, true))
	_quad("sheet", Vector3(X0, 4.75, Z0 - 0.3), Vector3(X1 + 0.3, 4.15, Z0 - 0.3), Vector3(X1 + 0.3, 4.15, Z1 + 0.15), Vector3(X0, 4.75, Z1 + 0.15), Vector3(0.1, 1, 0).normalized(), Color("8d9296"))
	_solid(Vector3(X0, 4.75, Z0 - 0.3), Vector3(X1 + 0.3, 4.15, Z0 - 0.3), Vector3(X1 + 0.3, 4.15, Z1 + 0.15), Vector3(X0, 4.75, Z1 + 0.15))
	for z: float in [Z0 - 0.3, Z1 + 0.15]:
		_quad("wall", Vector3(X0, 4.05, z), Vector3(X1 + 0.3, 4.05, z), Vector3(X1 + 0.3, 4.15, z), Vector3(X0, 4.75, z), Vector3(0, 0, 1.0 if z > -5.0 else -1.0), wall.darkened(0.15))
	_box3("steel", Vector3(12.6, 4.4, -9.4), Vector3(13.3, 6.2, -8.7), Color("a9adab")) # ống hút khói
	_box3("steel", Vector3(12.45, 6.2, -9.55), Vector3(13.45, 6.3, -8.55), Color("8d9296"))
	_retain(info.back, float(info.y), "concrete", Color("9a958b"), Color("b5b0a6"), Color("a39e94"))


# ---------- tầng trệt ----------

## Khung mặt trong từng tường: 0 trái, 1 phải, 2 sau, 3 trước; gốc giữa tường, mặt quay vào phòng.
func _inside(k: int, make: Callable) -> void:
	var at: Array = [[Vector3(WALL, 0, -D * 0.5), PI * 0.5], [Vector3(W - WALL, 0, -D * 0.5), -PI * 0.5], [Vector3(W * 0.5, 0, -D + WALL), 0.0], [Vector3(W * 0.5, 0, -WALL), PI]][k]
	_on(at[0], at[1], make)


func _ground_floor() -> void:
	_lot()
	_on(Vector3(0, F1, 0), 0.0, _ground_room)


func _ground_room() -> void:
	const H := 5.45 # sàn tới trần
	var x0 := WALL
	var x1 := W - WALL
	_top_q("marble", x0, x1, -D + WALL, 0.0, 0.0, Color("c9b28e"))
	_solid(Vector3(0, 0, -D), Vector3(W, 0, -D), Vector3(W, 0, 0.02), Vector3(0, 0, 0.02))
	for i in 14: # thảm gạch hoa đen trắng giữa phòng
		for j in 10:
			var x := 1.5 + 0.4 * i
			var z := -1.3 - 0.4 * j
			_top_q("marble", x, x + 0.4, z - 0.4, z, 0.004, Color("f1ede2") if (i + j) % 2 else Color("211d1a"))
			if (i + j) % 2:
				_quad("marble", Vector3(x + 0.2, 0.007, z - 0.33), Vector3(x + 0.33, 0.007, z - 0.2), Vector3(x + 0.2, 0.007, z - 0.07), Vector3(x + 0.07, 0.007, z - 0.2), Vector3.UP, Color("3a3c40"))
	# tường: đá bên trái, gỗ tối bên phải và sau quầy
	var len := (D - WALL * 2.0) * 0.5
	_inside(0, func() -> void:
		_masonry(-len, len, 0.0, 3.0, 0.0, [], STONES, 0.42, Color("6a6054"))
		_face_q("wall", -len, len, 3.0, H, 0.0, Color("e7dcc4"))
		_box3("trim", Vector3(-len, 2.98, 0.0), Vector3(len, 3.1, 0.06), DARK_OAK)
		for k in 5:
			_picture(-3.6 + 1.7 * k, 3.85 + 0.15 * (k % 2), 0.8 if k % 2 else 1.05, 0.7, k)
		for x: float in [-3.4, 0.0, 3.4]:
			_sconce(x, 2.2))
	_inside(1, func() -> void:
		_planks(-len, len, 0.0, 3.0, 0.0)
		_face_q("wall", -len, len, 3.0, H, 0.0, Color("e7dcc4"))
		_box3("trim", Vector3(-len, 2.98, 0.0), Vector3(len, 3.1, 0.06), DARK_OAK)
		_picture(2.6, 3.9, 1.3, 0.85, 6)
		_sconce(1.0, 2.2)
		_sconce(3.9, 2.2)
		_box3("trim", Vector3(1.6, 1.75, 0.02), Vector3(3.2, 2.7, 0.09), INK) # tivi lớn
		_face_q("pane", 1.65, 3.15, 1.80, 2.65, 0.095, Color("6fa8dc")))
	_inside(2, func() -> void:
		_planks(-4.75, 4.75, 0.0, H, 0.0))
	_inside(3, func() -> void:
		var gaps := []
		for q: Array in DOORS:
			gaps.append([5.0 - float(q[1]), 5.0 - float(q[0]), 0.0, 2.6])
		gaps.append([-4.7, 4.7, 4.05, H])
		_holed("wall", -4.75, 4.75, 0.0, H, 0.0, 1.0, gaps, Color("d8c9ac"), false)
		for g: Array in gaps.slice(0, 2): # má cửa
			for x: float in [g[0], g[1]]:
				_quad("trim", Vector3(x, 0, 0), Vector3(x, 0, -WALL), Vector3(x, 2.6, -WALL), Vector3(x, 2.6, 0), Vector3(1.0 if x == g[0] else -1.0, 0, 0), DARK_OAK))
	# trần ô cờ trắng, đèn chùm vàng, quạt
	# chừa lỗ cầu thang lên tầng pub: trước đây trần phủ kín lỗ nên lên thang là đầu chui qua trần
	for q: Array in [[x0, WELL[0], -D + WALL, -WALL], [WELL[0], x1, WELL[1], -WALL]]:
		_top_q("wall", q[0], q[1], q[2], q[3], H, Color("f0ece2"), -1.0)
	for k in 5:
		var x := lerpf(x0, x1, k / 4.0)
		if k > 0 and k < 4:
			_box3("trim", Vector3(x - 0.12, H - 0.28, -D + WALL if x < 7.0 else -5.0), Vector3(x + 0.12, H, -WALL), Color("f4f1e8"))
	for k in 5:
		var z := lerpf(-WALL, -D + WALL, k / 4.0)
		if k > 0 and k < 4:
			_box3("trim", Vector3(x0, H - 0.26, z - 0.12), Vector3(x1 if z > -5.0 else 7.3, H, z + 0.12), Color("f4f1e8"))
	_chandelier(Vector3(5.0, H, -3.95))
	_fan(2.6, H - 0.2, -6.5, 0.3)
	_fan(7.4, H - 0.2, -2.6, 0.9)
	_ground_bar()
	# nghệ sĩ guitar cạnh cửa phải: loa, đàn, micro, ghế
	_box3("trim", Vector3(9.2, 0.0, -1.0), Vector3(9.65, 1.0, -0.6), INK)
	_disc("trim", Vector3(9.42, 0.3, -0.595), 0.0, 0.16, Color("3a3d40"), 18)
	_disc("trim", Vector3(9.42, 0.72, -0.595), 0.0, 0.1, Color("3a3d40"), 14)
	_hit3(Vector3(9.2, 0, -1.0), Vector3(9.7, 1.0, -0.6))
	_guitar(Vector3(9.3, 0.0, -1.75), -1.1)
	_strut(Vector3(8.6, 0.0, -1.2), Vector3(8.6, 1.45, -1.2), 0.02, Color("3a3d40"))
	_strut(Vector3(8.6, 1.45, -1.2), Vector3(8.85, 1.52, -1.35), 0.018, Color("3a3d40"))
	_box3("trim", Vector3(8.83, 1.49, -1.4), Vector3(8.89, 1.56, -1.3), INK)
	_light(Vector3(3.0, 3.6, -3.0), 8.0, Color("ffd096"))
	_light(Vector3(4.0, 2.6, -7.4), 6.0, Color("ffb864"))


func _planks(xa: float, xb: float, ya: float, yb: float, z: float) -> void:
	var n := roundi((xb - xa) / 0.17)
	for k in n:
		_face_q("trim", lerpf(xa, xb, float(k) / n) + 0.004, lerpf(xa, xb, float(k + 1) / n) - 0.004, ya, yb, z + 0.01, DARK_OAK.darkened(_rng.randf() * 0.32).lightened(_rng.randf() * 0.07))
	_face_q("trim", xa, xb, ya, yb, z, Color("1d1410"))


## Tranh treo: cảnh vịnh, thuyền, chân dung cách điệu; hình tự vẽ.
func _picture(x: float, y: float, w: float, h: float, k: int) -> void:
	_box3("trim", Vector3(x - w * 0.5, y - h * 0.5, 0.0), Vector3(x + w * 0.5, y + h * 0.5, 0.05), [Color("b88b4a"), DARK_OAK, INK][k % 3])
	var a := x - w * 0.5 + 0.05
	var b := x + w * 0.5 - 0.05
	var lo := y - h * 0.5 + 0.05
	var hi := y + h * 0.5 - 0.05
	_face_q("plain", a, b, lerpf(lo, hi, 0.4), hi, 0.055, [Color("e9b27a"), Color("9cc4d8"), Color("d9cbb0")][k % 3])
	_face_q("plain", a, b, lo, lerpf(lo, hi, 0.4), 0.055, [Color("8a5a5a"), Color("3f7f88"), Color("7a6a58")][k % 3])
	for q in 4:
		var c := lerpf(a, b, 0.15 + 0.23 * q)
		var ww := (b - a) * (0.10 + 0.03 * ((q + k) % 3))
		var hh := (hi - lo) * (0.24 + 0.09 * ((q * 2 + k) % 3))
		var y0 := lerpf(lo, hi, 0.38)
		_poly("plain", PackedVector2Array([Vector2(c - ww, y0), Vector2(c + ww, y0), Vector2(c + ww * 0.7, y0 + hh * 0.7), Vector2(c + ww * 0.1, y0 + hh), Vector2(c - ww * 0.6, y0 + hh * 0.8)]), Vector2.ZERO, 1.0, 0.06 + 0.001 * q, Color("4a5a50").lightened(0.08 * q))


func _sconce(x: float, y: float) -> void:
	_box3("steel", Vector3(x - 0.04, y - 0.12, 0.0), Vector3(x + 0.04, y + 0.12, 0.06), Color("b88b4a"))
	for s: float in [-1.0, 1.0]:
		_strut(Vector3(x, y, 0.05), Vector3(x + 0.12 * s, y + 0.05, 0.12), 0.018, Color("b88b4a"))
		_turned("bulb", Vector3(x + 0.12 * s, y + 0.06, 0.12), [[0.035, 0.0], [0.06, 0.11], [0.0, 0.12]], 8, Color("ffd9a0"))


func _chandelier(p: Vector3) -> void:
	var gold := Color("c89b45")
	_strut(p, p - Vector3(0, 1.0, 0), 0.03, gold)
	_turned("steel", p - Vector3(0, 1.45, 0), [[0.0, 0.0], [0.09, 0.08], [0.05, 0.22], [0.11, 0.32], [0.03, 0.46]], 12, gold)
	for ring: Array in [[0.62, 1.35, 10], [0.36, 1.12, 6]]:
		for k in int(ring[2]):
			var a: float = TAU * k / float(ring[2])
			var e := p + Vector3(cos(a) * float(ring[0]), -float(ring[1]), sin(a) * float(ring[0]))
			var mid := p + Vector3(cos(a) * float(ring[0]) * 0.55, -float(ring[1]) - 0.14, sin(a) * float(ring[0]) * 0.55)
			_strut(p - Vector3(0, float(ring[1]), 0), mid, 0.02, gold)
			_strut(mid, e, 0.02, gold)
			_turned("steel", e, [[0.05, 0.0], [0.05, 0.02], [0.018, 0.02], [0.018, 0.1]], 6, gold)
			_turned("bulb", e + Vector3(0, 0.1, 0), [[0.022, 0.0], [0.03, 0.035], [0.0, 0.1]], 6, Color("ffe2a8"))


func _guitar(p: Vector3, yaw: float) -> void:
	_on(p, yaw, func() -> void:
		var body := _smooth_ring([Vector2(0, 0.12), Vector2(0.2, 0.2), Vector2(0.17, 0.38), Vector2(0.12, 0.46), Vector2(0.15, 0.58), Vector2(0, 0.66), Vector2(-0.15, 0.58), Vector2(-0.12, 0.46), Vector2(-0.17, 0.38), Vector2(-0.2, 0.2)], 4)
		for i in body.size():
			var a := body[i]
			var b := body[(i + 1) % body.size()]
			var o := (a + b) * 0.5 - Vector2(0, 0.38)
			_quad("trim", Vector3(a.x, a.y, -0.09), Vector3(b.x, b.y, -0.09), Vector3(b.x, b.y, 0.0), Vector3(a.x, a.y, 0.0), Vector3(o.x, o.y, 0).normalized(), Color("7a4a26"))
		_poly("trim", body, Vector2.ZERO, 1.0, 0.0, Color("d19a55"))
		_disc("trim", Vector3(0, 0.47, 0.004), 0.0, 0.05, INK, 14)
		_box3("trim", Vector3(-0.028, 0.55, -0.02), Vector3(0.028, 1.12, 0.012), DARK_OAK)
		_box3("trim", Vector3(-0.04, 1.12, -0.03), Vector3(0.04, 1.28, 0.0), DARK_OAK)
		_strut(Vector3(0.12, 0, -0.2), Vector3(0, 0.5, -0.1), 0.02, INK)
		_strut(Vector3(-0.12, 0, -0.2), Vector3(0, 0.5, -0.1), 0.02, INK)
		_strut(Vector3(0, 0.0, 0.12), Vector3(0, 0.12, -0.08), 0.02, INK))


func _bottles(x0: float, x1: float, y: float, z: float, n: int) -> void:
	var hues := [Color("3f6b3a"), Color("7a3d1c"), Color("c8a05a"), Color("d9e2dc"), Color("7a1f24"), Color("2c4f7a"), Color("e2b32e"), Color("2b2b2e")]
	for k in n:
		var c := Vector3(lerpf(x0, x1, (k + 0.5) / n) + _rng.randf_range(-0.01, 0.01), y, z + _rng.randf_range(-0.03, 0.03))
		var col: Color = hues[_rng.randi() % hues.size()]
		var h := _rng.randf_range(0.19, 0.25)
		var r := _rng.randf_range(0.032, 0.042)
		_turned("glass", c, [[r, 0.0], [r, h * 0.68], [r * 0.34, h], [r * 0.34, h + 0.07], [0.0, h + 0.075]], 6, col)
		_turned("trim", c, [[r + 0.002, h * 0.18], [r + 0.002, h * 0.5]], 6, Color("f0e6cf") if k % 3 else Color("c8322b"))


func _barstool(p: Vector3, col: Color, h := 0.74) -> void:
	_turned("trim", p, [[0.17, h - 0.06], [0.18, h - 0.03], [0.17, h], [0.0, h + 0.012]], 12, col)
	for k in 4:
		var u := Vector3(cos(TAU * (k + 0.5) / 4.0), 0, sin(TAU * (k + 0.5) / 4.0))
		var v := Vector3(cos(TAU * (k + 1.5) / 4.0), 0, sin(TAU * (k + 1.5) / 4.0))
		_strut(p + u * 0.2, p + u * 0.12 + Vector3(0, h - 0.05, 0), 0.025, INK)
		_strut(p + u * 0.175 + Vector3(0, 0.24, 0), p + v * 0.175 + Vector3(0, 0.24, 0), 0.018, INK)
	_post_hit(p, 0.15, h)


## Quầy bar tầng trệt: mặt đen, thân đỏ sẫm vẽ hình nét vàng, kệ rượu, bảng phấn lớn.
func _ground_bar() -> void:
	var gold := Color("d9a94a")
	_box3("trim", Vector3(1.0, 0.0, -7.75), Vector3(6.3, 1.08, -7.2), Color("5e1a1a"))
	_box3("granite", Vector3(0.9, 1.08, -7.85), Vector3(6.4, 1.14, -7.05), Color("1b1c1e"))
	_hit3(Vector3(0.9, 0, -7.85), Vector3(6.4, 1.14, -7.05))
	_on(Vector3(0, 0, -7.195), 0.0, func() -> void:
		for x: float in [1.06, 6.18]:
			_face_q("trim", x, x + 0.05, 0.08, 1.0, 0.0, gold)
		for y: float in [0.08, 0.96]:
			_face_q("trim", 1.06, 6.23, y, y + 0.035, 0.0, gold)
		for k in 6: # người nhảy múa bằng nét vàng
			var c := Vector2(1.6 + 0.84 * k, 0.5)
			var s := 1.0 if k % 2 else -1.0
			_disc("trim", Vector3(c.x, c.y + 0.27, 0.001), 0.0, 0.05, gold, 12)
			for q: Array in [[0, 0.21, 0.02 * s, -0.02], [0.02 * s, -0.02, 0.13, -0.32], [0.02 * s, -0.02, -0.11 * s, -0.31], [0, 0.17, 0.17 * s, 0.30], [0, 0.17, -0.16 * s, 0.06], [-0.16 * s, 0.06, -0.09 * s, -0.04]]:
				var a := Vector3(c.x + float(q[0]), c.y + float(q[1]), 0.0)
				var b := Vector3(c.x + float(q[2]), c.y + float(q[3]), 0.0)
				var o := (b - a).cross(Vector3.BACK).normalized() * 0.014
				_quad("trim", a - o, b - o, b + o, a + o, Vector3.BACK, gold))
	for k in 5:
		_barstool(Vector3(1.55 + 1.05 * k, 0, -6.6), Color("2a2c2e"))
	# kệ sau quầy
	const ZB := -10.2
	_box3("trim", Vector3(1.0, 0.0, ZB), Vector3(6.3, 0.95, ZB + 0.45), DARK_OAK)
	_hit3(Vector3(1.0, 0, ZB), Vector3(6.3, 2.6, ZB + 0.45))
	for y: float in [1.35, 1.75, 2.15]:
		_box3("trim", Vector3(1.05, y - 0.03, ZB), Vector3(6.25, y, ZB + 0.26), Color("6b4528"))
		_box3("bulb", Vector3(1.05, y - 0.045, ZB + 0.22), Vector3(6.25, y - 0.03, ZB + 0.25), Color("ffcf7a"))
		_bottles(1.15, 6.15, y, ZB + 0.13, 30)
	_bottles(1.2, 3.6, 0.95, ZB + 0.2, 12)
	_box3("steel", Vector3(4.2, 0.95, ZB + 0.05), Vector3(4.9, 1.3, ZB + 0.42), Color("b9bec1")) # máy pha cà phê
	for k in 3: # vòi bia
		var x := 5.3 + 0.16 * k
		_tube(Vector3(x, 1.14, -7.45), Vector3(x, 1.52, -7.45), 0.022, 0.022, Color("c89b45"), "steel", 8)
		_strut(Vector3(x, 1.46, -7.45), Vector3(x, 1.42, -7.33), 0.022, Color("c89b45"))
		_box3("trim", Vector3(x - 0.025, 1.52, -7.47), Vector3(x + 0.025, 1.68, -7.43), PAINTED[k])
	_on(Vector3(3.65, 3.55, -D + WALL + 0.02), 0.0, func() -> void: # bảng phấn lớn trên quầy
		_box3("trim", Vector3(-2.5, -0.85, 0.0), Vector3(2.5, 0.85, 0.05), Color("6b4528"))
		_face_q("plain", -2.4, 2.4, -0.75, 0.75, 0.056, Color("1f2422"))
		_ink("Small Man Bar", LOBSTER, Vector3(0, 0.50, 0.07), 0.34, 2.8, GLOW, 30.0)
		var cols := [["Bia Hà Nội 35k", "Bia tươi 40k", "Tiger 40k", "Rượu vang 90k"], ["Mojito 120k", "Margarita 130k", "Long Island 150k", "Cát Bà Sunset 140k"], ["Trà chanh 30k", "Cà phê sữa đá 35k", "Sinh tố xoài 50k", "Nước dừa 40k"]]
		for i in 3:
			_ink(["BEER & WINE", "COCKTAIL", "SOFT DRINK"][i], SUEZ, Vector3(-1.55 + 1.55 * i, 0.20, 0.07), 0.11, 1.35, [Color("ffd76a"), Color("ff9a6a"), Color("8fd3ff")][i], 20.0)
			for j in 4:
				_ink(cols[i][j], CHALK, Vector3(-1.55 + 1.55 * i, -0.02 - 0.185 * j, 0.07), 0.13, 1.35, Color("f4f4ee"), 16.0))


# ---------- cầu thang ----------

func _stairwell() -> void:
	_lot()
	const MID := 3.675
	const XA := 7.4
	const XB := 8.6
	const XC := 9.75
	const ZL := -9.05
	var ab := (XC - XB) * 0.5
	_stairs((XA + XB) * 0.5, (XB - XA) * 0.5, (XB - XA) * 0.5, ZL, MID, -5.0, F1, 16, "trim", Color("6b4528"), Color("8a6242"), F1)
	_on(Vector3((XB + XC) * 0.5, 0, ZL), PI, func() -> void:
		_stairs(0.0, ab, ab, -4.05, F2, 0.0, MID, 16, "trim", Color("6b4528"), Color("8a6242"), F1))
	_box3("trim", Vector3(XA, F1, -D + WALL), Vector3(XC, MID, ZL), Color("7a573d"), true)
	_on(Vector3((XB + XC) * 0.5, 0, -5.0), 0.0, func() -> void: # vách dưới vế thang trên: cửa kho
		_face_q("trim", -ab, ab, F1, F2 - 0.4, 0.0, DARK_OAK)
		_solid(Vector3(-ab, F1, 0), Vector3(ab, F1, 0), Vector3(ab, F2 - 0.4, 0), Vector3(-ab, F2 - 0.4, 0))
		_on(Vector3(0, F1, 0), 0.0, _leaf_door.bind(0.0, 0.0, 0.8, 2.0, Color("5e1a1a"), "TOILET", false)))
	for q: Array in [[Vector3(XA + 0.04, F1 + 0.1, -4.9), Vector3(XA + 0.04, MID + 0.05, ZL), 1.0], [Vector3(XA + 0.04, MID, ZL), Vector3(XA + 0.04, MID, -D + WALL), 1.0], [Vector3(XB, MID + 0.1, ZL), Vector3(XB, F2 + 0.05, -5.0), 1.0]]:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		_rod3("trim", a + Vector3(0, 0.92, 0), b + Vector3(0, 0.92, 0), 0.06, DARK_OAK)
		var n := maxi(2, roundi(a.distance_to(b) / 0.4))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			_rod3("steel", p, p + Vector3(0, 0.9, 0), 0.022, INK)
		_solid(a, b, b + Vector3(0, 1.0, 0), a + Vector3(0, 1.0, 0))
	# sàn tầng pub quanh lỗ thang (dày 0,4 m)
	for q: Array in [[WALL, XA, -D + WALL, -0.1], [XA, XC, -5.0, -0.1]]:
		_top_q("marble", q[0], q[1], q[2], q[3], F2, Color("3b3433"))
		_solid(Vector3(q[0], F2, q[2]), Vector3(q[1], F2, q[2]), Vector3(q[1], F2, q[3]), Vector3(q[0], F2, q[3]))
	_quad("wall", Vector3(XA, F2 - 0.4, -D + WALL), Vector3(XA, F2 - 0.4, -5.0), Vector3(XA, F2, -5.0), Vector3(XA, F2, -D + WALL), Vector3.RIGHT, Color("d8c9ac"))
	_quad("wall", Vector3(XA, F2 - 0.4, -5.0), Vector3(XC, F2 - 0.4, -5.0), Vector3(XC, F2, -5.0), Vector3(XA, F2, -5.0), Vector3.FORWARD, Color("d8c9ac"))
	for q: Array in [[Vector3(XA, F2, -D + WALL), Vector3(XA, F2, -5.0)], [Vector3(XA, F2, -5.0), Vector3(XB, F2, -5.0)]]:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		for h: float in [0.5, 1.0]:
			_rod3("steel", a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.04, INK)
		var n := roundi(a.distance_to(b) / 0.3)
		for k in n + 1:
			_rod3("steel", a.lerp(b, float(k) / n), a.lerp(b, float(k) / n) + Vector3(0, 1.0, 0), 0.02, INK)
		_solid(a, b, b + Vector3(0, 1.1, 0), a + Vector3(0, 1.1, 0))
	for q: Array in [[Vector3(XC, 0, -D + WALL), Vector3(XC, 0, -5.0), Vector3.LEFT], [Vector3(XA, 0, -D + WALL + 0.01), Vector3(XC, 0, -D + WALL + 0.01), Vector3.BACK]]:
		var lo := Vector3(0, F1 + 5.4, 0)
		var hi := Vector3(0, F2 + 0.01, 0)
		_quad("trim", q[0] + lo, q[1] + lo, q[1] + hi, q[0] + hi, q[2], DARK_OAK)
	_ink("Pub tầng 3", LOBSTER, Vector3(9.17, F1 + 2.75, -4.97), 0.2, 1.6, GLOW, 20.0)
	_light(Vector3(8.6, 6.0, -8.4), 6.5, Color("ffb070"))


# ---------- tầng pub ----------

func _pub() -> void:
	_lot()
	_on(Vector3(0, F2, 0), 0.0, _pub_room)


func _pub_room() -> void:
	const H := 3.45
	var len := (D - WALL * 2.0) * 0.5
	var black := Color("1a181b")
	_top_q("wall", WALL, W - WALL, -D + WALL, -0.1, H, black, -1.0)
	for k in 26: # đĩa sơn màu trên trần đen
		var c := Vector3(_rng.randf_range(0.8, 9.2), H - 0.01, _rng.randf_range(-9.8, -0.8))
		var r := _rng.randf_range(0.14, 0.38)
		for ring in 3:
			var rr := r * (1.0 - 0.32 * ring)
			for i in 14:
				_tri("trim", c - Vector3(0, 0.002 * ring, 0), c + Vector3(cos(TAU * i / 14.0) * rr, -0.002 * ring, sin(TAU * i / 14.0) * rr), c + Vector3(cos(TAU * (i + 1) / 14.0) * rr, -0.002 * ring, sin(TAU * (i + 1) / 14.0) * rr), Vector3.DOWN, PAINTED[(k + ring * 3) % PAINTED.size()])
	_inside(0, func() -> void:
		_face_q("wall", -len, len, 0.0, H, 0.0, Color("4a2326"))
		_box3("trim", Vector3(-0.7, 1.7, 0.02), Vector3(0.7, 2.5, 0.08), INK)
		_face_q("pane", -0.65, 0.65, 1.75, 2.45, 0.085, Color("7fb0d8"))
		for k in 4:
			_picture(-3.9 + (1.1 * k if k < 2 else 1.1 * k + 3.3), 2.0, 0.7, 0.55, k + 2))
	_inside(1, func() -> void:
		_holed("wall", -len, len, 0.0, H, 0.0, 1.0, [], Color("2b2a33"), false)
		_dartboard(2.0, 1.73)
		_ink("Rock & Roll", LOBSTER, Vector3(3.6, 2.2, 0.02), 0.34, 1.6, Color("ff7ac0"), 25.0))
	_inside(2, _mural.bind(H))
	_inside(3, func() -> void: _holed("wall", -4.75, 4.75, 0.0, H, 0.0, 1.0, [[-4.7, 4.7, 0.2, H]], black, false))
	for x: float in [3.3, 6.6]: # cột ốp đá sơn nhiều màu
		_on(Vector3(x, 0, -4.55), 0.0, func() -> void:
			for k in 4:
				_on(Vector3(0, 0, 0), PI * 0.5 * k, func() -> void: _on(Vector3(0, 0, 0.24), 0.0, _masonry.bind(-0.24, 0.24, 0.0, H, 0.0, [], PAINTED, 0.2, Color("2a2628")))
			)
			_hit3(Vector3(-0.25, 0, -0.25), Vector3(0.25, H, 0.25)))
	_pub_bar()
	_pool_table(Vector3(3.7, 0, -7.1))
	_foosball(Vector3(7.7, 0, -2.2))
	# ghế băng da đỏ sát tường trái, bàn thấp
	for z: float in [-4.6, -6.3, -8.0]:
		_box3("trim", Vector3(WALL, 0.0, z - 0.78), Vector3(0.95, 0.24, z + 0.78), INK)
		_box3("trim", Vector3(WALL, 0.24, z - 0.78), Vector3(0.95, 0.45, z + 0.78), LEATHER)
		_box3("trim", Vector3(WALL, 0.45, z - 0.78), Vector3(0.45, 1.05, z + 0.78), LEATHER.darkened(0.12))
		for k in 4:
			_box3("trim", Vector3(0.45, 0.5, z - 0.76 + 0.385 * k), Vector3(0.47, 1.0, z - 0.40 + 0.385 * k), LEATHER.lightened(0.05))
		_hit3(Vector3(WALL, 0, z - 0.78), Vector3(0.95, 1.0, z + 0.78))
	# bàn DJ
	_on(Vector3(6.1, 0, -9.35), 0.0, _dj_booth)
	# đèn rọi, đèn tuýp tím dọc trần, tia sáng
	for q: Array in [[1.5, -3.6], [5.0, -3.4], [8.3, -3.6], [1.8, -8.6], [5.4, -8.2]]:
		_box3("steel", Vector3(float(q[0]) - 0.02, H - 0.12, float(q[1]) - 0.02), Vector3(float(q[0]) + 0.02, H, float(q[1]) + 0.02), INK)
		_tube(Vector3(q[0], H - 0.1, q[1]), Vector3(float(q[0]) + 0.08, H - 0.3, float(q[1]) + 0.05), 0.05, 0.065, INK, "steel", 10)
		_box3("bulb", Vector3(float(q[0]) + 0.05, H - 0.32, float(q[1]) + 0.02), Vector3(float(q[0]) + 0.11, H - 0.3, float(q[1]) + 0.08), Color("fff0d0"))
	for q: Array in [[WALL + 0.05, -9.9, -0.6], [W - WALL - 0.1, -9.9, -0.6]]:
		_box3("bulb", Vector3(q[0], H - 0.07, q[1]), Vector3(float(q[0]) + 0.05, H - 0.02, q[2]), Color("a35cff"))
	var src := Vector3(6.1, H - 0.25, -8.6)
	_turned("steel", src - Vector3(0, 0.12, 0), [[0.0, -0.14], [0.10, -0.10], [0.14, 0.0], [0.10, 0.10], [0.0, 0.14]], 12, Color("d8dde0"))
	for k in 8: # mỗi tia chạy tới khi chạm sàn hoặc tường
		var a := 0.45 + 2.3 * k / 7.0
		var dir := Vector3(cos(a), -0.32 - 0.16 * (k % 3), sin(a) * 1.2)
		var t := (src.y - 0.03) / -dir.y
		t = minf(t, ((W - WALL if dir.x > 0.0 else WALL) - src.x) / dir.x if absf(dir.x) > 0.01 else t)
		t = minf(t, (-WALL - src.z) / dir.z)
		_rod3("laser", src, src + dir * t, 0.008, [Color("b04dff"), Color("37d1ff"), Color("5bff6a")][k % 3])
	_light(Vector3(3.7, 2.3, -7.1), 6.0, Color("ffd9a0"))
	_light(Vector3(6.6, 2.7, -7.6), 8.0, Color("9a4dff"))
	_light(Vector3(3.0, 2.6, -2.6), 6.5, Color("ff7a4a"))
	_light(Vector3(8.2, 2.7, -2.6), 6.0, Color("4a7dff"))


## Tranh tường "Cat Ba Island": trời chiều, núi đá, thuyền buồm, cờ; tự vẽ theo chủ đề của bức tranh thật.
func _mural(h: float) -> void:
	_face_q("plain", -4.75, 4.75, 0.0, h, 0.0, Color("2b2a33"))
	const X0 := -4.6
	const X1 := -0.1
	for k in 6:
		_face_q("plain", X0, X1, lerpf(1.25, 3.2, k / 6.0), lerpf(1.25, 3.2, (k + 1) / 6.0), 0.01, Color("f2a65a").lerp(Color("4f7fb8"), k / 5.0))
	for k in 4:
		_face_q("plain", X0, X1, lerpf(0.5, 1.25, k / 4.0), lerpf(0.5, 1.25, (k + 1) / 4.0), 0.01, Color("1f6f78").lerp(Color("6fb8b0"), k / 3.0))
	_disc("plain", Vector3(-1.2, 1.75, 0.012), 0.0, 0.3, Color("ffe08a"), 24)
	for q: Array in [[-4.0, 0.62, 1.35, "35584a"], [-3.1, 0.5, 0.9, "4a6f5a"], [-2.3, 0.42, 1.1, "2f5145"], [-1.35, 0.34, 0.6, "5a7f68"], [-0.55, 0.42, 1.2, "35584a"]]:
		var c := float(q[0])
		var ww := float(q[1])
		var hh := float(q[2])
		_poly("plain", _smooth_ring([Vector2(c - ww, 1.2), Vector2(c - ww * 0.9, 1.2 + hh * 0.55), Vector2(c - ww * 0.35, 1.2 + hh), Vector2(c + ww * 0.25, 1.2 + hh * 0.92), Vector2(c + ww * 0.85, 1.2 + hh * 0.5), Vector2(c + ww, 1.2)], 4), Vector2.ZERO, 1.0, 0.014 + 0.001 * absf(c), Color(q[3]))
	_poly("plain", PackedVector2Array([Vector2(-2.2, 0.85), Vector2(-1.5, 0.85), Vector2(-1.4, 0.98), Vector2(-2.3, 0.98)]), Vector2.ZERO, 1.0, 0.025, Color("5a3a26"))
	for q: Array in [[-2.05, 0.5], [-1.72, 0.62]]:
		_poly("plain", PackedVector2Array([Vector2(q[0], 1.0), Vector2(float(q[0]) + 0.26, 1.05), Vector2(float(q[0]) + 0.2, 1.0 + float(q[1])), Vector2(float(q[0]) - 0.02, 0.95 + float(q[1]))]), Vector2.ZERO, 1.0, 0.026, Color("c8492a"))
	_ink("Cat Ba Island", LOBSTER, Vector3(-2.35, 2.88, 0.04), 0.42, 3.6, Color("fff6dc"), 30.0)
	for k in 9:
		_flaglet(Vector3(-4.4 + 0.5 * k, 3.36, 0.05), k + 2)


func _dartboard(x: float, y: float) -> void:
	_disc("trim", Vector3(x, y, 0.02), 0.0, 0.42, Color("15130f"), 30)
	for k in 20:
		var a := TAU * (k - 0.5) / 20.0
		var b := TAU * (k + 0.5) / 20.0
		for q: Array in [[0.02, 0.225, Color("1c1b19") if k % 2 else Color("e9dcb8")], [0.12, 0.135, Color("c8322b") if k % 2 else Color("2f8a4a")], [0.21, 0.225, Color("c8322b") if k % 2 else Color("2f8a4a")]]:
			var c := Vector3(x, y, 0.026 if q[0] == 0.02 else 0.029)
			var u := Vector3(cos(a), sin(a), 0)
			var v := Vector3(cos(b), sin(b), 0)
			_quad("trim", c + u * float(q[0]), c + v * float(q[0]), c + v * float(q[1]), c + u * float(q[1]), Vector3.BACK, q[2])
	_disc("trim", Vector3(x, y, 0.031), 0.0, 0.016, Color("c8322b"), 10)
	_disc("trim", Vector3(x, y, 0.030), 0.016, 0.034, Color("2f8a4a"), 12)


func _pub_bar() -> void:
	# quầy trước cửa kính: mặt vẽ hoa văn mandala, kệ gỗ cành cây
	const X0 := 0.7
	const X1 := 5.7
	const Z := -2.35
	_box3("trim", Vector3(X0, 0.0, Z), Vector3(X1, 1.06, Z + 0.5), Color("231a2c"))
	_box3("trim", Vector3(X0 - 0.08, 1.06, Z - 0.12), Vector3(X1 + 0.08, 1.12, Z + 0.56), Color("7a4a26"))
	_hit3(Vector3(X0 - 0.08, 0, Z - 0.12), Vector3(X1 + 0.08, 1.12, Z + 0.56))
	_on(Vector3((X0 + X1) * 0.5, 0.53, Z - 0.004), PI, func() -> void:
		for m in 5:
			var c := Vector3(-1.96 + 0.98 * m, 0.0, 0.0)
			for ring in 5:
				var r0 := 0.06 + 0.085 * ring
				var n := 8 + 4 * ring
				var col: Color = PAINTED[(m + ring * 2) % PAINTED.size()]
				for k in n:
					var a := TAU * k / n
					var u := Vector3(cos(a), sin(a), 0)
					var v := Vector3(-sin(a), cos(a), 0)
					var ww := PI * r0 / n * 0.86
					var z := Vector3(0, 0, 0.001 * ring)
					_tri("trim", c + u * r0 * 0.86 - v * ww + z, c + u * r0 * 0.86 + v * ww + z, c + u * (r0 + 0.085) + z, Vector3.BACK, col if k % 2 else col.lightened(0.25))
			_disc("trim", c + Vector3(0, 0, 0.002), 0.0, 0.05, Color("ffe08a"), 12))
	for k in 6:
		_barstool(Vector3(1.05 + 0.86 * k, 0, Z - 0.52), PAINTED[k % PAINTED.size()])
	# giá cành cây trước cửa kính
	for x: float in [0.9, 2.5, 4.1, 5.6]:
		_hose([Vector3(x, 0.0, -0.42), Vector3(x + 0.05, 0.8, -0.40), Vector3(x - 0.06, 1.6, -0.42), Vector3(x + 0.04, 2.7, -0.40)], 0.035, Color("6b4a30"))
		_hose([Vector3(x - 0.05, 1.5, -0.42), Vector3(x + 0.25, 1.9, -0.40), Vector3(x + 0.5, 2.5, -0.40)], 0.02, Color("6b4a30"))
	for y: float in [0.95, 1.4, 1.85]:
		_box3("trim", Vector3(0.75, y - 0.035, -0.55), Vector3(5.75, y, -0.28), Color("8a6242"))
		_bottles(0.85, 5.65, y, -0.42, 26)
	_box3("steel", Vector3(5.0, 0.0, -0.7), Vector3(5.7, 0.86, -0.25), Color("9fa6a9")) # tủ mát
	_hit3(Vector3(0.7, 0, -0.7), Vector3(5.75, 2.0, -0.25))


func _pool_table(p: Vector3) -> void:
	_on(p, 0.0, func() -> void:
		const HX := 1.35
		const HZ := 0.72
		_top_q("plain", -HX + 0.1, HX - 0.1, -HZ + 0.1, HZ - 0.1, 0.80, Color("a5161c"))
		for q: Array in [[-HX, HX, -HZ, -HZ + 0.13], [-HX, HX, HZ - 0.13, HZ], [-HX, -HX + 0.13, -HZ, HZ], [HX - 0.13, HX, -HZ, HZ]]:
			_box3("trim", Vector3(q[0], 0.62, q[2]), Vector3(q[1], 0.86, q[3]), Color("6b3a22"))
		for x: float in [-HX + 0.11, 0.0, HX - 0.11]:
			for z: float in [-HZ + 0.10, HZ - 0.10]:
				_turned("trim", Vector3(x, 0.0, z), [[0.065, 0.863], [0.0, 0.864]], 12, Color("0d0c0c"))
		for x: float in [-1.05, 1.05]:
			for z: float in [-0.5, 0.5]:
				_turned("trim", Vector3(x, 0, z), [[0.06, 0.0], [0.09, 0.1], [0.06, 0.3], [0.10, 0.62]], 10, Color("5a2f1c"))
		var hues := [Color("e2b32e"), Color("2c4f9a"), Color("c8322b"), Color("5a2f8a"), Color("e07a26"), Color("2f8a4a"), Color("7a1f24"), Color("1a1a1a"), Color("f4f1e6")]
		var ball := func(c: Vector3, col: Color) -> void: _turned("glass", c, [[0.0, -0.028], [0.02, -0.02], [0.028, 0.0], [0.02, 0.02], [0.0, 0.028]], 10, col)
		for k in 9:
			ball.call(Vector3([-0.7, 0.45, 0.62, 0.2, -0.2, 0.8, -0.95, 0.52, 0.0][k], 0.828, [0.1, 0.22, -0.18, -0.42, 0.38, 0.3, -0.35, 0.02, -0.1][k]), hues[k])
		_rod3("trim", Vector3(-0.15, 0.885, -0.02), Vector3(-1.35, 0.93, 0.25), 0.018, Color("d8b27a"))
		_hit3(Vector3(-HX, 0, -HZ), Vector3(HX, 0.88, HZ))
		for x: float in [-0.75, 0.0, 0.75]: # ba đèn thả
			_strut(Vector3(x, 3.45, 0), Vector3(x, 2.15, 0), 0.015, INK)
			_turned("trim", Vector3(x, 1.9, 0), [[0.24, 0.0], [0.09, 0.2], [0.05, 0.27]], 14, Color("8e1f22"))
			_turned("bulb", Vector3(x, 1.9, 0), [[0.0, 0.0], [0.08, 0.03], [0.05, 0.12]], 10, Color("ffe6b8")))
	_box3("trim", Vector3(5.35, 0.0, -10.2), Vector3(5.4, 1.5, -10.1), DARK_OAK)


func _foosball(p: Vector3) -> void:
	_on(p, 0.0, func() -> void:
		_box3("trim", Vector3(-0.72, 0.62, -0.38), Vector3(0.72, 0.9, -0.34), Color("2f6db4"))
		_box3("trim", Vector3(-0.72, 0.62, 0.34), Vector3(0.72, 0.9, 0.38), Color("2f6db4"))
		_box3("trim", Vector3(-0.72, 0.62, -0.38), Vector3(-0.66, 0.9, 0.38), Color("2f6db4"))
		_box3("trim", Vector3(0.66, 0.62, -0.38), Vector3(0.72, 0.9, 0.38), Color("2f6db4"))
		_box3("trim", Vector3(-0.66, 0.62, -0.34), Vector3(0.66, 0.7, 0.34), Color("2f8a4a"))
		_face_q("trim", -0.004, 0.004, 0.0, 0.0, 0.0, Color.WHITE)
		_top_q("trim", -0.006, 0.006, -0.34, 0.34, 0.702, Color.WHITE)
		for x: float in [-0.62, 0.62]:
			for z: float in [-0.3, 0.3]:
				_box3("trim", Vector3(x - 0.05, 0.0, z - 0.05), Vector3(x + 0.05, 0.62, z + 0.05), INK)
		for k in 8:
			var x := -0.56 + 0.16 * k
			_rod3("steel", Vector3(x, 0.84, -0.6), Vector3(x, 0.84, 0.6), 0.016, Color("c3c8ca"))
			var s := 1.0 if k in [0, 1, 3, 5] else -1.0
			_tube(Vector3(x, 0.84, 0.55 * s), Vector3(x, 0.84, 0.68 * s), 0.02, 0.02, INK, "trim", 8)
			for m in [1, 2, 5, 3, 3, 5, 2, 1][k]:
				var n: int = [1, 2, 5, 3, 3, 5, 2, 1][k]
				var z := 0.0 if n == 1 else lerpf(-0.24, 0.24, float(m) / (n - 1))
				_box3("trim", Vector3(x - 0.012, 0.73, z - 0.018), Vector3(x + 0.012, 0.89, z + 0.018), Color("c8322b") if s > 0.0 else Color("f0f0ea"))
		_hit3(Vector3(-0.72, 0, -0.5), Vector3(0.72, 0.9, 0.5)))


func _dj_booth() -> void:
	_box3("trim", Vector3(-0.85, 0.0, -0.1), Vector3(0.85, 1.0, 0.35), INK)
	_hit3(Vector3(-0.85, 0, -0.1), Vector3(0.85, 1.05, 0.35))
	for k in 17: # mặt trước: cột đèn nhạc
		var h := 0.18 + 0.6 * absf(sin(k * 0.9))
		_box3("bulb", Vector3(-0.8 + 0.095 * k, 0.1, 0.35), Vector3(-0.73 + 0.095 * k, 0.1 + h, 0.365), Color("b04dff").lerp(Color("37a1ff"), k / 16.0))
	for x: float in [-0.5, 0.5]:
		_box3("trim", Vector3(x - 0.2, 1.0, -0.05), Vector3(x + 0.2, 1.06, 0.3), Color("2e3134"))
		_turned("trim", Vector3(x, 1.06, 0.12), [[0.14, 0.0], [0.14, 0.015], [0.0, 0.016]], 18, Color("0f1012"))
		_turned("bulb", Vector3(x, 1.076, 0.12), [[0.05, 0.0], [0.0, 0.002]], 10, Color("b04dff"))
	_box3("trim", Vector3(-0.16, 1.0, 0.0), Vector3(0.16, 1.07, 0.3), Color("3a3d40"))
	_box3("trim", Vector3(-0.17, 1.07, -0.02), Vector3(0.17, 1.3, 0.0), Color("1d2023"))
	for x: float in [-1.15, 1.02]:
		_box3("trim", Vector3(x, 0.0, -0.5), Vector3(x + 0.26, 1.7, -0.1), INK)
		for y: float in [0.45, 1.05]:
			_disc("trim", Vector3(x + 0.13, y, -0.095), 0.0, 0.11, Color("3a3d40"), 16)


# ---------- bưu điện bên trái ----------

func _post_office() -> void:
	_lot()
	const X0 := -6.5
	const HT := 7.6
	const DP := 12.9 # sâu tới tường chắn
	var wall := Color("e9c765")
	var white := Color("f3f0e6")
	var st := {"wall": wall, "sill": 0.85, "h": 1.7, "frame": Color("3c5a4a"), "cols": 3, "ledge": white, "reveal": wall}
	_holed("wall", X0, 0.0, 0.0, 3.7, 0.0, 1.0, [[-5.9, -4.1, 0.15, 2.9], [-3.4, -0.6, 0.15, 2.9]], wall, true)
	for q: Array in [[-5.0, 1.8, 2], [-2.0, 2.8, 4]]:
		_on(Vector3(q[0], 0.15, 0), 0.0, _win.bind(0.0, 0.0, q[1], 2.75, 0.18, {"cols": q[2], "frame": Color("3c5a4a"), "reveal": wall, "transom": 0.78, "lit": 1.0}))
	_hit3(Vector3(X0 + 0.1, 0, -0.24), Vector3(-0.1, 3.7, -0.18))
	_on(Vector3(0, 0, 0), 0.0, _elev.bind(X0, 0.0, 3.7, 1, HT - 3.7, [[-5.3, 1.3], [-3.25, 1.3], [-1.2, 1.3]], st))
	_on(Vector3(X0, 0, -DP * 0.5), -PI * 0.5, func() -> void:
		_elev(-DP * 0.5, DP * 0.5, -0.4, 1, 4.1, [], st)
		_elev(-DP * 0.5, DP * 0.5, 3.7, 1, HT - 3.7, [[-3.2, 1.3], [0.0, 1.3], [3.2, 1.3]], st)
		_solid(Vector3(-DP * 0.5, -0.4, 0), Vector3(DP * 0.5, -0.4, 0), Vector3(DP * 0.5, HT, 0), Vector3(-DP * 0.5, HT, 0)))
	_on(Vector3(X0 * 0.5, 0, -DP), PI, func() -> void:
		_face_q("wall", X0 * 0.5, -X0 * 0.5, -0.4, HT, 0.0, wall.darkened(0.08))
		_solid(Vector3(X0 * 0.5, -0.4, 0), Vector3(-X0 * 0.5, -0.4, 0), Vector3(-X0 * 0.5, HT, 0), Vector3(X0 * 0.5, HT, 0)))
	_top_q("concrete", X0, 0, -DP, 0, HT, Color("8d8a84"))
	_solid(Vector3(X0, HT, -DP), Vector3(0, HT, -DP), Vector3(0, HT, 0), Vector3(X0, HT, 0))
	_box3("wall", Vector3(X0 - 0.12, HT, -0.2), Vector3(0.0, HT + 0.75, 0.14), wall)
	_box3("wall", Vector3(X0 - 0.12, HT, -DP), Vector3(X0 + 0.1, HT + 0.75, -0.2), wall)
	for y: float in [3.62, HT - 0.06, HT + 0.7]:
		_box3("trim", Vector3(X0 - 0.2, y, -0.1), Vector3(0.0, y + 0.14, 0.24), white)
	for x: float in [X0, -3.9, -0.36]: # trụ ốp
		_box3("trim", Vector3(x - 0.02, 0.0, 0.0), Vector3(x + 0.36, HT, 0.08), white)
	_box3("wall", Vector3(X0 + 0.2, 3.15, 0.0), Vector3(-0.2, 3.27, 1.35), white, true) # mái che cửa
	_face_q("trim", X0 + 0.4, -0.4, HT + 0.1, HT + 0.62, 0.146, Color("1f4f9a"))
	_label("BƯU ĐIỆN CÁT BÀ", Vector3(X0 * 0.5, HT + 0.36, 0.17), Vector3.BACK, 0.34, 5.4, Color("ffe27a"), 220.0, 6)
	_sign(-3.3, 3.21, 1.35, 3.0, 0.36, "CAFÉ BƯU ĐIỆN", Color("5a3a26"), Color("fff0cf"), 70.0)
	_box3("slab", Vector3(X0, -0.1, 0.0), Vector3(-0.02, 0.15, 1.3), Color("a39e94"))
	_solid(Vector3(X0, 0.15, 0.0), Vector3(-0.02, 0.15, 0.0), Vector3(-0.02, 0.15, 1.25), Vector3(X0, 0.15, 1.25))
	_solid(Vector3(X0, 0.15, 1.25), Vector3(-0.02, 0.15, 1.25), Vector3(-0.02, 0.0, 1.6), Vector3(X0, 0.0, 1.6))
	_box3("trim", Vector3(-5.95, 0.15, 0.95), Vector3(-5.5, 1.35, 1.25), Color("e2b32e")) # thùng thư
	_label("THƯ", Vector3(-5.72, 1.0, 1.26), Vector3.BACK, 0.14, 0.36, Color("1f4f9a"), 30.0, 4)
	_hit3(Vector3(-5.95, 0.15, 0.95), Vector3(-5.5, 1.35, 1.25))
	_light(Vector3(-3.2, 2.8, 1.0), 6.0, Color("ffe2b0"))


# ---------- bàn ghế, xe, người, lối đi thử ----------

## [x, y sàn, z, quay] từng bộ bàn bốn ghế.
const TABLES := [[1.0, 0.02, 3.55, 0.0], [2.75, 0.02, 3.6, 0.0], [7.0, 0.02, 3.55, 0.0], [8.75, 0.02, 3.6, 0.0], [1.0, 0.02, 5.75, 0.0], [2.75, 0.02, 5.8, 0.0], [7.0, 0.02, 5.75, 0.0], [8.75, 0.02, 5.8, 0.0], [11.6, 0.02, 3.3, 0.0], [13.4, 0.02, 3.3, 0.0],
	[1.25, F1, -2.2, 0.0], [1.25, F1, -4.6, 0.0], [3.25, F1, -4.4, 0.0], [6.1, F1, -4.4, 0.0]]


func _tables_all() -> void:
	var oak := Color("5a2f22")
	var set_ := _proto(func() -> void:
		_box3("_", Vector3(-0.62, 0.70, -0.38), Vector3(0.62, 0.745, 0.38), oak)
		for x: float in [-0.54, 0.54]:
			for z: float in [-0.3, 0.3]:
				_box3("_", Vector3(x - 0.03, 0.0, z - 0.03), Vector3(x + 0.03, 0.70, z + 0.03), oak.darkened(0.25))
		for x: float in [-0.12, 0.02]: # lọ gia vị, thực đơn
			_box3("_", Vector3(x, 0.745, -0.05), Vector3(x + 0.06, 0.87, 0.01), Color("c8322b") if x < 0.0 else Color("e2b32e"))
		_box3("_", Vector3(0.15, 0.745, -0.02), Vector3(0.32, 0.97, 0.0), Color("f0e6cf"))
		for x: float in [-0.31, 0.31]:
			for s: float in [-1.0, 1.0]:
				var z := 0.62 * s
				_box3("_", Vector3(x - 0.21, 0.43, z - 0.21), Vector3(x + 0.21, 0.47, z + 0.21), Color("26272a"))
				for lx: float in [-0.18, 0.18]:
					_box3("_", Vector3(x + lx - 0.016, 0.0, z - 0.19 * s - 0.016), Vector3(x + lx + 0.016, 0.43, z - 0.19 * s + 0.016), INK)
					_box3("_", Vector3(x + lx - 0.016, 0.0, z + 0.19 * s - 0.016), Vector3(x + lx + 0.016, 0.90, z + 0.19 * s + 0.016), INK)
				for y: float in [0.60, 0.74, 0.86]:
					_box3("_", Vector3(x - 0.18, y, z + 0.19 * s - 0.01), Vector3(x + 0.18, y + 0.07, z + 0.19 * s + 0.01), Color("26272a")))
	var out := []
	var body := StaticBody3D.new()
	body.name = "BarTableBody"
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(1.24, 0.8, 1.6)
	for q: Array in TABLES:
		var o := _w(q[0], q[1], q[2])
		var f := _w(q[0], q[1], float(q[2]) + 1.0) - o
		var t := Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), o) * Transform3D(Basis(Vector3.UP, float(q[3])), Vector3.ZERO)
		out.append(t)
		var c := CollisionShape3D.new()
		c.shape = box
		c.transform = t.translated_local(Vector3(0, 0.4, 0))
		body.add_child(c)
	_multi("BarTables", set_, out, 60.0, 0.0, 130.0, true, PackedColorArray(), PackedColorArray(), _mats.trim)


func _vehicles() -> void:
	var bikes := []
	for q: Array in [[11.2, 6.3, 0.10], [11.95, 6.25, -0.06], [12.7, 6.3, 0.04], [13.45, 6.25, 0.12], [14.2, 6.3, -0.08], [14.95, 6.3, 0.05], [-1.6, 5.8, 0.15], [-2.4, 5.9, 0.0], [-3.2, 5.8, -0.1], [-5.4, 5.9, 0.08]]:
		var y := maxf(_h_at(q[0], q[1]), 0.0)
		var o := _w(q[0], y, q[1])
		var f := (_w(float(q[0]) + sin(q[2]), y, float(q[1]) + cos(q[2])) - o).normalized()
		bikes.append(Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), o))
	_bikes_fine(bikes, car_mat, "BarBikes")


## Cao độ mặt đất tại điểm khung, so với nền quán.
func _h_at(x: float, z: float) -> float:
	var p := _w(x, 0, z)
	return _h(Vector2(p.x, p.z)) - float(info.y)


func _folk() -> void:
	var out := atan2(float(info.out[0]), -float(info.out[1])) + PI
	var stand := func(kind: String, x: float, y: float, z: float, a: float, shirt: Color, talk := false) -> void: # a: 0 nhìn ra phố
		Crowd.add(kind, PackedVector3Array([_w(x, y, z)]), out + a, talk, shirt)
	stand.call("nam_so_mi", 3.3, F1, -8.5, 0.0, Color("1d1f22")) # pha chế tầng trệt
	stand.call("nu_tre", 4.0, F1, -6.55, PI + 0.5, Color("d59ab0"), true)
	stand.call("nam_tre", 8.9, F1, -1.9, -0.35, Color("4a4c50"), true) # người đàn hát
	stand.call("nu_vay", 5.0, F1, -1.2, 0.0, Color("8e1f22")) # đón khách
	stand.call("nam_so_mi", 11.4, 0.05, 0.05, PI + 0.3, Color("f2f2ee")) # thợ lò
	stand.call("nu_tre", 13.9, 0.05, -1.35, 0.0, Color("c8322b"))
	stand.call("nam_tre", 13.2, 0.03, 0.75, PI, Color("3f6b8a"), true)
	stand.call("nam_so_mi", 4.35, 0.03, 4.4, 1.3, Color("a9c0d2"), true)
	stand.call("nu_vay", 5.2, 0.03, 4.55, -1.4, Color("e0b04a"), true)
	stand.call("nam_so_mi", 2.6, F2, -1.25, PI, Color("1d1f22")) # pha chế tầng pub
	stand.call("nam_tre", 1.75, F2, -8.1, 2.4, Color("2f6db4"))
	stand.call("nu_tre", 5.4, F2, -6.4, -1.9, Color("7a4aa8"), true)
	stand.call("nam_tre", 5.75, F2, -7.1, -1.3, Color("c8a05a"), true)
	stand.call("nam_tre", 6.1, F2, -9.8, 0.0, Color("17181a")) # DJ
	stand.call("nam_so_mi", 7.7, F2, -1.35, PI, Color("5c8f6c"))
	stand.call("nu_vay", 7.6, F2, -3.05, 0.0, Color("d0241c"))
	stand.call("co_cho", -4.6, 0.17, 0.7, 0.4, Color("7c5a86"))
	Crowd.add("nu_tre", PackedVector3Array([_w(-5.0, _h_at(-5.0, 8.0), 8.0), _w(4.0, _h_at(4.0, 8.0), 8.0), _w(17.0, _h_at(17.0, 8.0), 8.0)]), 0.0, false, Color("5c8f6c"))


## Lối đi thử (tests/check_catco.gd -- --part=bar).
func _routes() -> void:
	var path := func(name_: String, pts: Array) -> void:
		var out := PackedVector3Array()
		for q: Array in pts:
			out.append(_w(q[0], float(q[2]) if q.size() > 2 else _h_at(q[0], q[1]) + 0.03, q[1]))
		walk_paths.append([name_, out])
	path.call("Small Man Bar: phố -> sân -> bậc -> cửa trái -> quầy bar", [[4.9, 9.0], [4.9, 5.0], [4.5, 2.6], [2.9, 1.9, 0.12], [2.5, 0.4, F1], [2.4, -1.0, F1], [2.3, -3.0, F1], [2.25, -5.6, F1]])
	path.call("Small Man Bar: cửa phải -> cầu thang -> chiếu nghỉ -> tầng pub", [[7.4, 2.4, 0.03], [7.4, 0.4, F1], [7.6, -2.0, F1], [8.0, -4.4, F1], [8.0, -9.6, 3.7], [9.2, -9.6, 3.7], [9.2, -4.4, F2], [8.4, -3.75, F2]])
	path.call("Small Man Bar: tầng pub quanh bàn bi-a", [[9.2, -4.0, F2], [6.6, -3.6, F2], [4.9, -4.2, F2], [4.9, -5.6, F2], [1.7, -5.6, F2], [1.7, -8.6, F2], [4.6, -8.6, F2], [6.6, -7.6, F2], [6.6, -5.6, F2]])
	path.call("Small Man Bar: dọc sân -> góc lò pizza", [[-0.2, 2.5], [4.9, 2.5], [10.9, 2.0], [10.6, 0.9, 0.05], [12.6, 0.9, 0.05], [15.1, 1.0, 0.05]])
	path.call("Small Man Bar: vỉa hè trước quán, bưu điện", [[16.0, 8.2], [5.0, 8.2], [-4.2, 7.6], [-4.2, 3.0], [-3.2, 0.9, 0.17]])
