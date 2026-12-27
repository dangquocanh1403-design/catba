extends ParkKit
## Nhà trong Vườn quốc gia Cát Bà: nhà chính, nhà điều hành, bảo tàng (vào được), nhà mở, chuồng hươu, quán hai bên đường, khu nhà phía tây.
## Nền nhà đo trên ảnh vệ tinh Esri; mặt tiền nhà chính, bảo tàng, nhà mở theo ảnh khách chụp. Chiều cao, mặt sau, nội thất: ESTIMATED.
## v49: nhà chính dựng lại theo ảnh chính diện 2025; nhà cạnh bên là nhà trệt mái tôn (trước đây nhầm với nhà trụ sở). Khu trụ sở phía tây: park_office.gd.
## Quán xa không có ảnh rõ: dựng đơn giản theo màu mái trên ảnh vệ tinh.

const CREAM_WALL := Color("ece3cc")
const BROWN_WOOD := Color("5d3f28")

var park: NationalPark


func raise(from: NationalPark, leaves: Material, noise_tex: Texture2D) -> void:
	park = from
	ready_kit(from.ground, leaves, noise_tex)
	_group("PMain", _main_house, 900.0)
	_group("POffice", _office, 900.0)
	_group("PMuseum", _museum, 900.0)
	_group("PMuseumIn", _museum_inside, 60.0, 45.0)
	_group("POpenHall", _open_hall, 700.0)
	_group("PSmall", _small_houses, 600.0, 200.0)
	_group("PDeer", _deer_yard, 260.0, 120.0)
	_group("PRoadside", _roadside, 700.0, 180.0)
	_finish_bushes("PHouseBush")
	_people()
	var m: Dictionary = site.houses.bao_tang
	var f := _stand(_g(m.c), Vector2(m.u[0], -float(m.u[1])), float(m.y) + 0.2)
	walk_paths.append(["bao_tang", [f * Vector3(0, 0, 3.5), f * Vector3(0, 0, -1.0), f * Vector3(0, 0, -4.4), f * Vector3(-6.0, 0, -6.6), f * Vector3(-6.0, 0, -11.0), f * Vector3(6.0, 0, -13.4)]])
	m = site.houses.nha_sang
	f = _stand(_g(m.c), Vector2(m.u[0], -float(m.u[1])), float(m.y) + 0.5)
	walk_paths.append(["nha_mo", [f * Vector3(0, -0.4, 2.6), f * Vector3(0, 0, -1.3), f * Vector3(2.15, 0, -1.5), f * Vector3(2.15, 0, -4.45), f * Vector3(8.0, 0, -4.45), f * Vector3(-8.0, 0, -4.45)]])


# ---------- mẫu chung ----------

## Xoay khung sang mặt hông (s = 1 phải, -1 trái) hoặc mặt sau (s = 0): x chạy dọc mặt đó, z hướng ra ngoài.
func _turn_to(s: float, w: float, d: float) -> Transform3D:
	var keep := _xf
	if s == 0.0:
		_xf = keep * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -d))
	else:
		_xf = keep * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * w * 0.5, 0, -d * 0.5))
	return keep


## Lan can con tiện trắng chạy dọc trục x.
func _baluster(x0: float, x1: float, y: float, z: float, col := WHITE_TRIM, h := 0.85) -> void:
	_box3("trim", Vector3(x0, y, z - 0.09), Vector3(x1, y + 0.1, z + 0.09), col)
	_box3("trim", Vector3(x0, y + h - 0.1, z - 0.1), Vector3(x1, y + h, z + 0.1), col)
	var n := maxi(1, int((x1 - x0) / 0.24))
	for k in n:
		var x := lerpf(x0, x1, (k + 0.5) / n)
		_turned("trim", Vector3(x, y, z), [[0.035, 0.1], [0.062, 0.24], [0.03, 0.42], [0.045, h - 0.1]], 6, col)
	_solid(Vector3(x0, y, z), Vector3(x1, y, z), Vector3(x1, y + h, z), Vector3(x0, y + h, z))


func _column(x: float, z: float, y0: float, y1: float, r: float, col := WHITE_TRIM) -> void:
	_box3("trim", Vector3(x - r * 1.4, y0, z - r * 1.4), Vector3(x + r * 1.4, y0 + 0.22, z + r * 1.4), col)
	_turned("trim", Vector3(x, 0, z), [[r * 1.2, y0 + 0.22], [r, y0 + 0.34], [r * 0.9, y1 - 0.4], [r * 1.25, y1 - 0.24], [r * 1.25, y1 - 0.2]], 12, col)
	_box3("trim", Vector3(x - r * 1.45, y1 - 0.2, z - r * 1.45), Vector3(x + r * 1.45, y1, z + r * 1.45), col)
	_post_hit(Vector3(x, y0, z), r, y1 - y0)


## Bậc tam cấp rộng: n bậc lên tới cao `h`, mép trên sát z.
func _stairs(x0: float, x1: float, h: float, z: float, n: int, col: Color, mat := "granite") -> void:
	for k in n:
		var y := h * (n - k) / n
		_box3(mat, Vector3(x0, -0.3, z), Vector3(x1, y, z + 0.32 * (k + 1)), col, false)
	var L := 0.32 * n
	_solid(Vector3(x0, -0.05, z + L + 0.1), Vector3(x1, -0.05, z + L + 0.1), Vector3(x1, h, z), Vector3(x0, h, z))
	for s: float in [x0, x1]:
		_solid(Vector3(s, -0.2, z + L), Vector3(s, -0.2, z), Vector3(s, h, z), Vector3(s, 0.0, z + L))


## Tường hai mặt có ô trống, dày 0,2 m.
func _wall2(x0: float, x1: float, y0: float, y1: float, z: float, gaps: Array, out: Color, inside: Color) -> void:
	_holed("wall", x0, x1, y0, y1, z, 1.0, gaps, out)
	_holed("plain", x0, x1, y0, y1, z - 0.2, -1.0, gaps, inside)
	for g: Array in gaps:
		for x: float in [g[0], g[1]]:
			_quad("plain", Vector3(x, g[2], z - 0.2), Vector3(x, g[2], z), Vector3(x, g[3], z), Vector3(x, g[3], z - 0.2), Vector3(1 if x == g[0] else -1, 0, 0), inside)
		_quad("plain", Vector3(g[0], g[3], z - 0.2), Vector3(g[1], g[3], z - 0.2), Vector3(g[1], g[3], z), Vector3(g[0], g[3], z), Vector3.DOWN, inside)
		_quad("plain", Vector3(g[0], g[2], z - 0.2), Vector3(g[1], g[2], z - 0.2), Vector3(g[1], g[2], z), Vector3(g[0], g[2], z), Vector3.UP, inside)


## Nhà nhỏ: khối tường, cửa đi, cửa sổ đều hai bên, mái theo kiểu.
func _hut(id: String, h: float, wall: Color, roof: Color, style: String, title := "", rise := 1.4, over := 0.5, porch := 0.0) -> Dictionary:
	var e := _at_house(id)
	var w: float = float(e.w) * 0.5 - 0.15
	var d: float = float(e.d) - 0.3
	var z := -porch
	_box3("wall", Vector3(-w, -0.5, -d), Vector3(w, h, z), wall, true)
	_box3("ramp", Vector3(-w - 0.04, -0.5, -d - 0.04), Vector3(w + 0.04, 0.32, z + 0.04), wall.darkened(0.35))
	_box3("slab", Vector3(-w - 0.2, -0.4, z), Vector3(w + 0.2, 0.12, 0.35 if porch > 0 else z + 0.9), Color("a19d92"), true)
	var door := 1.0 if w < 4.0 else 1.5
	_door3s(0.0 if w > 2.4 else -w * 0.35, 0.12, door, 2.15, z)
	var n := maxi(1, int((w - door * 0.5 - 0.5) / 2.1))
	for s: float in [-1.0, 1.0]:
		if w <= 2.4 and s < 0.0:
			continue
		for k in n:
			var x: float = s * lerpf(door * 0.5 + 0.55, w - 0.35, (k + 0.5) / n) if w > 2.4 else w * 0.5
			_pane(x, 1.0, 1.15 if w > 2.4 else 0.9, 1.25, z, 1.0, 2)
	var keep := _turn_to(0.0, w * 2.0, d)
	for k in maxi(1, int(w * 2.0 / 3.4)):
		_pane(lerpf(-w, w, (k + 0.5) / maxi(1, int(w * 2.0 / 3.4))), 1.0, 1.1, 1.2, 0.0, 1.0, 2)
	_xf = keep
	for s: float in [-1.0, 1.0]:
		keep = _turn_to(s, w * 2.0, d)
		for k in maxi(1, int(d / 4.0)):
			_pane(lerpf(-d * 0.5, d * 0.5, (k + 0.5) / maxi(1, int(d / 4.0))), 1.0, 1.1, 1.2, 0.0, 1.0, 2)
		_xf = keep
	if porch > 0.0:
		for k in maxi(2, int(w * 2.0 / 3.2) + 1):
			var x := lerpf(-w + 0.1, w - 0.1, float(k) / (maxi(2, int(w * 2.0 / 3.2) + 1) - 1))
			_box3("trim", Vector3(x - 0.1, 0.1, -0.12), Vector3(x + 0.1, h, 0.08), wall.lightened(0.25))
			_post_hit(Vector3(x, 0, 0), 0.1, 2.3)
	match style:
		"hip":
			_hip_roof("roof", -w - over, w + over, -d - over, over, h, rise, roof)
		"sheet":
			_gable_roof("sheet", -w - over, w + over, -d - over, over + 0.25, h, rise, roof, wall)
		"tile":
			_gable_roof("roof", -w - over, w + over, -d - over, over + 0.25, h, rise, roof, wall)
		"flat":
			_box3("slab", Vector3(-w - over, h, -d - over), Vector3(w + over, h + 0.18, over), Color("a8a397"))
			_box3("wall", Vector3(-w - over, h + 0.18, over - 0.12), Vector3(w + over, h + 0.75, over), wall)
	if title != "":
		var tw := minf(w * 1.6, 5.4)
		_box3("plain", Vector3(-tw * 0.5, h - 0.62, z + 0.03 if porch == 0.0 else 0.1), Vector3(tw * 0.5, h - 0.08, z + 0.1 if porch == 0.0 else 0.16), Color("1f6a3a") if title.length() % 2 else Color("9c2f25"))
		_label(title, Vector3(0, h - 0.35, (z + 0.12) if porch == 0.0 else 0.18), Vector3.BACK, 0.30, tw - 0.3, Color("fff0c8"), 80.0, 3)
	_light(Vector3(0, h - 0.45, z + 0.7), 9.0)
	return e


## Cửa gỗ pa nô nhiều cánh.
func _door3s(x: float, y: float, w: float, h: float, z: float, col := BROWN_WOOD) -> void:
	_box3("trim", Vector3(x - w * 0.5 - 0.09, y, z - 0.03), Vector3(x + w * 0.5 + 0.09, y + h + 0.09, z + 0.045), WHITE_TRIM)
	var n := maxi(1, int(round(w / 0.75)))
	for k in n:
		var a := x - w * 0.5 + w * k / n + 0.015
		var b := x - w * 0.5 + w * (k + 1) / n - 0.015
		_box3("wood", Vector3(a, y, z), Vector3(b, y + h, z + 0.07), col)
		_box3("wood", Vector3(a + 0.1, y + 0.15, z + 0.05), Vector3(b - 0.1, y + h * 0.42, z + 0.085), col.lightened(0.06))
		_quad("glass", Vector3(a + 0.1, y + h * 0.48, z + 0.075), Vector3(b - 0.1, y + h * 0.48, z + 0.075), Vector3(b - 0.1, y + h - 0.12, z + 0.075), Vector3(a + 0.1, y + h - 0.12, z + 0.075), Vector3.BACK, Color("33434a"))


# ---------- nhà chính vàng nhạt ----------

const GROOVE := Color("dcd8d0") # tấm ốp trắng xẻ rãnh ngang
const FRAME_W := Color("f4f4f0")


## Tấm trắng xẻ rãnh ngang mỗi 36 cm.
func _grooved(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	_box3("wall", Vector3(x0, y0, z), Vector3(x1, y1, z + 0.05), GROOVE)
	for k in int((y1 - y0) / 0.36):
		var y := y0 + 0.36 * (k + 1)
		if y < y1 - 0.05:
			_quad("plain", Vector3(x0, y - 0.018, z + 0.053), Vector3(x1, y - 0.018, z + 0.053), Vector3(x1, y + 0.018, z + 0.053), Vector3(x0, y + 0.018, z + 0.053), Vector3.BACK, Color("a09c92"))


## Mảng tôn vàng lượn sóng trên và dưới cửa sổ.
func _ribs(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	_box3("plain", Vector3(x0, y0, z), Vector3(x1, y1, z + 0.02), Color("cdbf82"))
	for k in int((x1 - x0) / 0.13):
		var x := x0 + 0.065 + 0.13 * k
		_box3("plain", Vector3(x - 0.03, y0, z + 0.02), Vector3(x + 0.03, y1, z + 0.05), Color("e3d69c"))


## Phù điêu giữa hai tầng: khung vuông bo góc, vòng tròn, bốn nan.
func _relief(x: float, y: float, z: float, r := 0.46) -> void:
	var ring := func(q: float, w: float, square: bool) -> void:
		for k in 16:
			var a := TAU * k / 16.0
			var b := TAU * (k + 1) / 16.0
			var u := Vector3(cos(a), sin(a), 0)
			var v := Vector3(cos(b), sin(b), 0)
			if square:
				u *= 1.0 / maxf(absf(u.x), absf(u.y)) * 0.5 + 0.5
				v *= 1.0 / maxf(absf(v.x), absf(v.y)) * 0.5 + 0.5
			_rod3("trim", Vector3(x, y, z + 0.02) + u * q, Vector3(x, y, z + 0.02) + v * q, w, WHITE_TRIM)
	ring.call(r, 0.05, true)
	ring.call(r * 0.42, 0.05, false)
	for a: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
		_rod3("trim", Vector3(x, y, z + 0.02) + a * r * 0.44, Vector3(x, y, z + 0.02) + a * r, 0.05, WHITE_TRIM)


## Khối tường đứng theo đa giác lồi (mặt bằng x, z): các mặt bên và nắp, có va chạm.
func _prism(mat: String, pts: Array, y0: float, y1: float, col: Color, solid := true) -> void:
	var c := Vector2.ZERO
	for q: Vector2 in pts:
		c += q / pts.size()
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var n := Vector2(b.y - a.y, a.x - b.x).normalized()
		if n.dot((a + b) * 0.5 - c) < 0.0:
			n = -n
		_quad(mat, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), Vector3(n.x, 0, n.y), col)
		if solid:
			_solid(Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))
		_tri(mat, Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(c.x, y1, c.y), Vector3.UP, col)
		_tri(mat, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(c.x, y0, c.y), Vector3.DOWN, col)


## Đổi khung sang một mặt tường từ điểm a tới b (x, z), mặt ngoài quay về phía người xem; trả về khung cũ.
func _facet(a: Vector2, b: Vector2) -> Transform3D:
	var keep := _xf
	var d := (b - a).normalized()
	_xf = keep * Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5))
	return keep


## Một ô cửa sổ hai tầng của nhà chính: cửa trên, phù điêu, cửa dưới có mái hắt, hai mảng tôn sóng.
func _window_bay(x: float, z: float, f: float, top: float, w := 1.5) -> void:
	_ribs(x - w * 0.5 - 0.02, x + w * 0.5 + 0.02, f + 6.45, top, z)
	_box3("trim", Vector3(x - w * 0.5 - 0.16, f + 6.32, z), Vector3(x + w * 0.5 + 0.16, f + 6.45, z + 0.32), WHITE_TRIM)
	_pane(x, f + 4.68, w, 1.62, z + 0.02, 1.0, 3, FRAME_W, Color("5a6a63"), false)
	_relief(x, f + 3.72, z)
	_box3("trim", Vector3(x - w * 0.5 - 0.16, f + 2.8, z), Vector3(x + w * 0.5 + 0.16, f + 2.92, z + 0.32), WHITE_TRIM)
	_pane(x, f + 1.02, w, 1.68, z + 0.02, 1.0, 3, FRAME_W, Color("33403f"), false)
	_ribs(x - w * 0.5 - 0.02, x + w * 0.5 + 0.02, f + 0.1, f + 0.9, z)


## Theo ảnh khách chụp chính diện 2025: khối giữa vát góc, hai cánh thấp lùi sau, sảnh cột tròn, ban công cong, biển xanh, đầu hồi vát.
func _main_house() -> void:
	var e := _at_house("nha_chinh")
	var w: float = e.w * 0.5
	var d: float = e.d
	const F := 0.75
	const CW := 8.5 # nửa bề rộng khối giữa
	const TOP := F + 7.1
	const WT := F + 6.3
	const WZ := -3.0
	const REC := -1.7 # tường trong sảnh
	var stone := Color("6d7073")
	for s: float in [-1.0, 1.0]:
		var pts := [Vector2(3.0 * s, -d), Vector2(CW * s, -d), Vector2(CW * s, -1.0), Vector2((CW - 1.0) * s, 0), Vector2(3.0 * s, 0)]
		_prism("wall", pts, -0.5, TOP, YELLOW)
		_prism("stonework", pts.map(func(q: Vector2) -> Vector2: return Vector2(q.x + (0.08 * s if absf(q.x) > 4.0 else 0.0), q.y + (0.08 if q.y > -2.0 else -0.05))), -0.5, F, stone, false)
		var wing := [Vector2((CW - 0.5) * s, -d + 3.0), Vector2(w * s, -d + 3.0), Vector2(w * s, WZ - 0.8), Vector2((w - 0.8) * s, WZ), Vector2((CW - 0.5) * s, WZ)]
		_prism("wall", wing, -0.5, WT, YELLOW)
		_prism("stonework", wing.map(func(q: Vector2) -> Vector2: return Vector2(q.x + (0.08 * s if absf(q.x) > w - 1.0 else 0.0), q.y + (0.08 if q.y > -5.0 else -0.05))), -0.5, F, stone, false)
		# khối giữa: tấm ốp trắng xẻ rãnh, hai loại cửa sổ
		_grooved(minf(4.76 * s, 5.8 * s), maxf(4.76 * s, 5.8 * s), F, TOP, 0.0)
		_window_bay(6.66 * s, 0.0, F, TOP, 1.44)
		for y: float in [1.02, 4.68]:
			_pane(4.02 * s, F + y, 0.96, 1.68, 0.02, 1.0, 2, FRAME_W, Color("33403f") if y < 2.0 else Color("5a6a63"), false)
		_aircon(Vector3(4.1 * s, F + 6.55, 0.0))
		_aircon(Vector3(4.2 * s, F + 3.05, 0.0) if s > 0.0 else Vector3(-11.9, F + 3.3, WZ))
		var keep := _facet(Vector2(-CW, -1.0), Vector2(-CW + 1.0, 0)) if s < 0.0 else _facet(Vector2(CW - 1.0, 0), Vector2(CW, -1.0))
		_grooved(-0.7, 0.7, F, TOP, 0.0)
		_xf = keep
		# cánh: hai ô cửa sổ, góc vát ốp trắng
		for x: float in [10.2, 13.2]:
			_pane(x * s, F + 4.35, 1.5, 1.5, WZ + 0.02, 1.0, 3, FRAME_W, Color("5a6a63"), false)
			_box3("trim", Vector3(x * s - 0.92, F + 5.95, WZ), Vector3(x * s + 0.92, F + 6.07, WZ + 0.3), WHITE_TRIM)
			_relief(x * s, F + 3.55, WZ, 0.42)
			_box3("trim", Vector3(x * s - 0.92, F + 2.72, WZ), Vector3(x * s + 0.92, F + 2.84, WZ + 0.3), WHITE_TRIM)
			_pane(x * s, F + 1.05, 1.5, 1.6, WZ + 0.02, 1.0, 3, FRAME_W, Color("33403f"), false)
		_grooved(minf(11.2 * s, 12.2 * s), maxf(11.2 * s, 12.2 * s), F, WT, WZ)
		_grooved(minf(14.15 * s, (w - 0.8) * s), maxf(14.15 * s, (w - 0.8) * s), F, WT, WZ)
		keep = _facet(Vector2(-w, WZ - 0.8), Vector2(-w + 0.8, WZ)) if s < 0.0 else _facet(Vector2(w - 0.8, WZ), Vector2(w, WZ - 0.8))
		_grooved(-0.56, 0.56, F, WT, 0.0)
		_xf = keep
		_aircon(Vector3(11.7 * s, F + 5.7, WZ + 0.05))
		# hông nhà
		keep = _turn_to(s, w * 2.0, d)
		var off := 0.7 * s
		for x: float in [-1.8 + off, 1.8 + off]:
			_pane(x, F + 1.05, 1.5, 1.6, 0.02, 1.0, 3, FRAME_W, Color("33403f"), false)
			_pane(x, F + 4.35, 1.5, 1.5, 0.02, 1.0, 3, FRAME_W, Color("5a6a63"), false)
			for y: float in [2.72, 5.95]:
				_box3("trim", Vector3(x - 0.92, F + y, 0), Vector3(x + 0.92, F + y + 0.12, 0.3), WHITE_TRIM)
		_grooved(-0.7 + off, 0.7 + off, F, WT, 0.0)
		_xf = keep
	# giữa: tường sảnh
	_box3("wall", Vector3(-3.05, -0.5, -d), Vector3(3.05, TOP, REC), YELLOW, true)
	for s: float in [-1.0, 1.0]:
		_grooved(minf(1.55 * s, 3.0 * s), maxf(1.55 * s, 3.0 * s), F, F + 3.2, REC)
		_pane(2.32 * s, F + 4.72, 0.95, 1.55, REC + 0.02, 1.0, 1, FRAME_W, Color("5a6a63"), false)
	_box3("glass", Vector3(-1.42, F, REC), Vector3(1.42, F + 2.72, REC + 0.04), Color("1c2324"))
	for x: float in [-1.42, -1.0, 1.0, 1.42]:
		_box3("steel", Vector3(x - 0.035, F, REC + 0.02), Vector3(x + 0.035, F + 2.45, REC + 0.09), Color("8c7a55"))
	_box3("steel", Vector3(-1.42, F + 2.42, REC + 0.02), Vector3(1.42, F + 2.5, REC + 0.09), Color("8c7a55"))
	for k in 10: # vòm nhẹ trên cửa và trên cửa sổ ban công
		var a := lerpf(-1.45, 1.45, k / 10.0)
		var b := lerpf(-1.45, 1.45, (k + 1) / 10.0)
		var h := func(x: float) -> float: return 0.30 * (1.0 - pow(x / 1.45, 2.0))
		_quad("glass", Vector3(a, F + 2.7, REC + 0.045), Vector3(b, F + 2.7, REC + 0.045), Vector3(b, F + 2.7 + h.call(b), REC + 0.045), Vector3(a, F + 2.7 + h.call(a), REC + 0.045), Vector3.BACK, Color("1c2324"))
		_rod3("trim", Vector3(a, F + 2.72 + h.call(a), REC + 0.05), Vector3(b, F + 2.72 + h.call(b), REC + 0.05), 0.07, Color("d9cd9a"))
		_quad("glass", Vector3(a, F + 6.2, REC + 0.045), Vector3(b, F + 6.2, REC + 0.045), Vector3(b, F + 6.2 + h.call(b), REC + 0.045), Vector3(a, F + 6.2 + h.call(a), REC + 0.045), Vector3.BACK, Color("5a6a63"))
		_rod3("trim", Vector3(a, F + 6.22 + h.call(a), REC + 0.05), Vector3(b, F + 6.22 + h.call(b), REC + 0.05), 0.08, FRAME_W)
	_pane(0.0, F + 3.8, 2.9, 2.42, REC + 0.02, 1.0, 4, FRAME_W, Color("5a6a63"), false)
	_aircon(Vector3(-1.9, F + 6.45, REC))
	# nền sảnh, bậc thềm: giữa sơn đỏ
	_box3("granite", Vector3(-3.05, -0.5, REC), Vector3(3.05, F, 1.75), Color("a39e92"), true)
	const N := 5
	for k in N:
		var y := F * (N - k) / N
		var g := 3.05 + 0.02 * k
		var z := 1.75 + 0.32 * (k + 1)
		_box3("granite", Vector3(-g, -0.3, 1.75 - 0.3), Vector3(g, y, z), Color("a29d92"))
		_box3("trim", Vector3(-g, y - 0.05, z - 0.03), Vector3(g, y + 0.004, z + 0.025), Color("c4c0b6"))
		_box3("trim", Vector3(-1.2, y - F / N + 0.004, z - 0.02), Vector3(1.2, y + 0.012, z + 0.032), Color("6c2a27"))
		_quad("trim", Vector3(-1.2, y + 0.014, z - 0.34), Vector3(1.2, y + 0.014, z - 0.34), Vector3(1.2, y + 0.014, z + 0.03), Vector3(-1.2, y + 0.014, z + 0.03), Vector3.UP, Color("6f2c28"))
	_quad("trim", Vector3(-1.2, F + 0.012, REC + 0.2), Vector3(1.2, F + 0.012, REC + 0.2), Vector3(1.2, F + 0.012, 1.8), Vector3(-1.2, F + 0.012, 1.8), Vector3.UP, Color("6f2c28"))
	_solid(Vector3(-3.1, 0, 1.75 + 0.32 * N), Vector3(3.1, 0, 1.75 + 0.32 * N), Vector3(3.1, F, 1.75), Vector3(-3.1, F, 1.75))
	# cột tròn hai tầng
	for x: float in [-1.9, 1.9]:
		_tube(Vector3(x, F, 0.95), Vector3(x, F + 3.3, 0.95), 0.2, 0.2, Color("ece2b8"), "trim", 14, false)
		_tube(Vector3(x, F + 3.7, 0.95), Vector3(x, TOP, 0.95), 0.19, 0.19, Color("ece2b8"), "trim", 14, false)
		_box3("trim", Vector3(x - 0.27, F, 0.68), Vector3(x + 0.27, F + 0.09, 1.22), WHITE_TRIM)
		_post_hit(Vector3(x, F, 0.95), 0.2, 3.2)
	# ban công mặt trước cong
	var edge := [Vector2(-3.2, REC), Vector2(-3.2, 0.9), Vector2(-2.95, 1.75), Vector2(-1.5, 2.12), Vector2(0, 2.24), Vector2(1.5, 2.12), Vector2(2.95, 1.75), Vector2(3.2, 0.9), Vector2(3.2, REC)]
	_prism("wall", edge, F + 3.28, F + 3.72, Color("e6dcb4"), false)
	_prism("wall", edge.map(func(q: Vector2) -> Vector2: return q * Vector2(0.93, 0.93)), F + 3.14, F + 3.28, Color("dcd2ac"), false)
	_solid(Vector3(-3.4, F + 3.72, REC), Vector3(3.4, F + 3.72, REC), Vector3(3.4, F + 3.72, 1.9), Vector3(-3.4, F + 3.72, 1.9))
	for i in range(1, 7):
		var keep := _facet(edge[i], edge[i + 1])
		var L: float = (edge[i] as Vector2).distance_to(edge[i + 1])
		_baluster(-L * 0.5, L * 0.5, F + 3.72, -0.12, Color("d9d3bd"), 1.0)
		_xf = keep
	# biển xanh lá hai huy hiệu tròn
	_box3("plain", Vector3(-2.96, F + 3.55, 2.28), Vector3(2.96, F + 4.45, 2.36), Color("1b6a34"))
	for s: float in [-1.0, 1.0]:
		_quad("plain", Vector3(2.96 * s, F + 3.55, 2.36), Vector3(3.22 * s, F + 3.55, 1.4), Vector3(3.22 * s, F + 4.45, 1.4), Vector3(2.96 * s, F + 4.45, 2.36), Vector3(s, 0, 0.24).normalized(), Color("186a32"))
		var c := Vector3(2.58 * s, F + 4.0, 2.365)
		for k in 24:
			var a := TAU * k / 24.0
			var b := TAU * (k + 1) / 24.0
			var u := Vector3(cos(a), sin(a), 0)
			var v := Vector3(cos(b), sin(b), 0)
			_tri("plain", c, c + u * 0.36, c + v * 0.36, Vector3.BACK, Color("e8d23c") if s < 0.0 else Color("f1f1ea"))
			_tri("plain", c + Vector3(0, 0, 0.004), c + u * 0.24 + Vector3(0, 0, 0.004), c + v * 0.24 + Vector3(0, 0, 0.004), Vector3.BACK, (Color("eef4ea") if v.y > 0.1 else Color("2f8ea0")) if s < 0.0 else Color("8cc63f") if k % 6 < 3 else Color("3f9a45"))
		if s < 0.0: # bóng voọc
			_tri("plain", c + Vector3(-0.13, -0.12, 0.008), c + Vector3(0.13, -0.12, 0.008), c + Vector3(0.02, 0.14, 0.008), Vector3.BACK, Color("23282a"))
	for q: Array in [["VƯỜN QUỐC GIA CÁT BÀ", 0.33, 0.15, "ffe14a"], ["CAT BA NATIONAL PARK", 0.17, 0.10, "ffe14a"], ["TRUNG TÂM GIÁO DỤC MÔI TRƯỜNG VÀ DỊCH VỤ MÔI TRƯỜNG RỪNG", -0.05, 0.22, "f4f6f4"], ["CENTER FOR ENVIRONMENTAL EDUCATION AND FOREST ENVIRONMENT SERVICES", -0.30, 0.12, "f4f6f4"]]:
		_label(q[0], Vector3(0, F + 4.0 + float(q[1]), 2.38), Vector3.BACK, q[2], 4.3, Color(q[3]), 110.0, 5 if float(q[2]) > 0.18 else 2)
	for q: Array in [[-2.4, "d8c02c", 0], [-1.15, "9a70c0", 0], [0.0, "c9281f", 1], [1.2, "b8261e", 0], [2.45, "84c47e", 0]]:
		_small_flag(Vector3(q[0], F + 4.42, 2.2), Color(q[1]), 1.3 if q[2] == 1 else 0.9, q[2] == 1)
	# mái bằng loang mốc của khối giữa và hai cánh, mái tôn xám thấp phía sau
	var worn := Color("c2bca8")
	for s: float in [-1.0, 1.0]:
		var pts := [Vector2(2.4 * s, -d - 0.5), Vector2((CW + 0.6) * s, -d - 0.5), Vector2((CW + 0.6) * s, -0.7), Vector2((CW - 0.7) * s, 0.85), Vector2(2.4 * s, 0.85)]
		_prism("slab", pts, TOP, TOP + 0.72, Color("bab5a6"), false)
		var a := [Vector2(pts[2].x, pts[2].y), Vector2(pts[3].x, pts[3].y), Vector2(pts[4].x, pts[4].y)]
		for i in 2:
			var p: Vector2 = a[i]
			var q: Vector2 = a[i + 1]
			var keep := _facet(p if p.x < q.x else q, q if p.x < q.x else p)
			var L := p.distance_to(q)
			_streaked(-L * 0.5, L * 0.5, TOP, 0.72, 0.02, worn)
			_xf = keep
		_flat_eave(minf((CW + 0.4) * s, (w + 0.6) * s), maxf((CW + 0.4) * s, (w + 0.6) * s), -d + 2.4, WZ + 0.75, WT, 0.62, worn)
	_hip_roof("sheet", -CW + 0.2, CW - 0.2, -d + 0.4, -0.4, TOP + 0.72, 1.5, Color("9aa3a2"))
	_quad("sheet", Vector3(2.2, TOP + 1.60, -d + 3.0), Vector3(5.0, TOP + 1.60, -d + 3.0), Vector3(5.0, TOP + 0.80, -d + 0.45), Vector3(2.2, TOP + 0.80, -d + 0.45), Vector3(0, 1, -0.3).normalized(), Color("8a4a3a")) # tấm tôn gỉ đỏ (ảnh vệ tinh)
	for s: float in [-1.0, 1.0]:
		_hip_roof("sheet", minf((CW + 0.7) * s, (w + 0.2) * s), maxf((CW + 0.7) * s, (w + 0.2) * s), -d + 2.8, WZ + 0.3, WT + 0.62, 1.0, Color("9aa3a2"))
	# đầu hồi vát trước sảnh: tường bậc, hõm tam giác, tấm vuông trắng khoét lỗ tròn, lam đen, dãy ô trống
	const PZ := 1.75
	var white := Color("d3cfc1")
	var T := TOP + 0.12
	_box3("slab", Vector3(-3.6, TOP - 0.02, -0.5), Vector3(3.6, TOP + 0.14, PZ), Color("d5d0c0"))
	for x: float in [-1.9, 1.9]: # dầm đỡ vươn ra
		_box3("trim", Vector3(x - 0.13, TOP - 0.3, REC), Vector3(x + 0.13, TOP, PZ - 0.1), white)
	for x: float in [-0.62, 0.62]:
		_box3("trim", Vector3(x - 0.05, TOP - 0.16, 0.1), Vector3(x + 0.05, TOP, PZ - 0.1), white)
	_box3("trim", Vector3(-3.36, T + 0.02, PZ - 0.55), Vector3(3.36, T + 0.16, PZ - 0.1), white)
	_box3("plain", Vector3(-3.17, T + 0.1, PZ - 0.62), Vector3(3.17, T + 1.9, PZ - 0.56), Color("b9b4a6"))
	for k in 9: # nan đứng của dãy ô trống
		var x := lerpf(-3.0, 3.0, k / 8.0)
		_box3("trim", Vector3(x - 0.07, T + 0.14, PZ - 0.5), Vector3(x + 0.07, T + 0.36, PZ - 0.16), white)
	_box3("trim", Vector3(-3.36, T + 0.36, PZ - 0.55), Vector3(3.36, T + 0.47, PZ - 0.1), white)
	for s: float in [-1.0, 1.0]:
		_tri("plain", Vector3(0.66 * s, T + 0.52, PZ - 0.5), Vector3(2.2 * s, T + 0.52, PZ - 0.5), Vector3(0.66 * s, T + 0.98, PZ - 0.5), Vector3.BACK, Color("23282c"))
		# viền dốc dày hai bên hõm
		var lo := [Vector3(3.6 * s, T + 0.05, PZ), Vector3(3.6 * s, T + 0.62, PZ), Vector3(0, T + 1.52, PZ), Vector3(0, T + 1.06 + 0.24, PZ)]
		_quad("wall", lo[0], Vector3(0, T + 1.30, PZ), Vector3(0, T + 1.95, PZ), Vector3(3.6 * s, T + 1.38, PZ), Vector3.BACK, white)
		_quad("wall", Vector3(3.6 * s, T + 0.05, PZ - 0.62), Vector3(0, T + 1.30, PZ - 0.62), Vector3(0, T + 1.30, PZ), Vector3(3.6 * s, T + 0.05, PZ), Vector3(-0.3 * s, -1, 0).normalized(), Color("c9c4b5"))
		_box3("wall", Vector3(minf(1.9 * s, 3.6 * s), T + 0.62, PZ - 0.9), Vector3(maxf(1.9 * s, 3.6 * s), T + 1.38, PZ - 0.01), white)
		_box3("wall", Vector3(minf(3.4 * s, 3.6 * s), T - 0.1, -0.5), Vector3(maxf(3.4 * s, 3.6 * s), T + 1.38, PZ - 0.01), white)
	_box3("wall", Vector3(-1.9, T + 1.2, PZ - 0.9), Vector3(1.9, T + 1.72, PZ - 0.01), white)
	for s: float in [-1.0, 1.0]:
		_quad("wall", Vector3(1.9 * s, T + 1.72, PZ), Vector3(0, T + 1.72, PZ), Vector3(0, T + 1.95, PZ), Vector3(1.9 * s, T + 1.74, PZ), Vector3.BACK, white)
		_quad("ramp", Vector3(1.95 * s, T + 1.73, PZ + 0.02), Vector3(0, T + 1.95, PZ + 0.02), Vector3(0, T + 1.95, PZ - 0.9), Vector3(1.95 * s, T + 1.73, PZ - 0.9), Vector3.UP, Color("8d887b"))
		_box3("ramp", Vector3(minf(1.9 * s, 3.65 * s), T + 1.38, PZ - 0.94), Vector3(maxf(1.9 * s, 3.65 * s), T + 1.44, PZ + 0.03), Color("8d887b"))
		_streaked(minf(1.95 * s, 3.57 * s), maxf(1.95 * s, 3.57 * s), T + 0.9, 0.48, PZ + 0.004, white)
	var c := Vector3(0, T + 0.98, PZ + 0.03) # tấm vuông khoét lỗ tròn
	for k in 24:
		var a := TAU * k / 24.0
		var b := TAU * (k + 1) / 24.0
		var u := Vector3(cos(a), sin(a), 0)
		var v := Vector3(cos(b), sin(b), 0)
		var sq := func(q: Vector3) -> Vector3: return q * 0.58 / maxf(absf(q.x), absf(q.y))
		_quad("wall", c + u * 0.27, sq.call(u) + c, sq.call(v) + c, c + v * 0.27, Vector3.BACK, Color("eceae2"))
		_tri("plain", c + Vector3(0, 0, -0.1), c + u * 0.28 + Vector3(0, 0, -0.1), c + v * 0.28 + Vector3(0, 0, -0.1), Vector3.BACK, Color("20262a"))
		_quad("trim", c + u * 0.27, c + v * 0.27, c + v * 0.27 + Vector3(0, 0, -0.1), c + u * 0.27 + Vector3(0, 0, -0.1), -(u + v).normalized(), Color("cfcbbf"))
	_box3("wall", Vector3(-0.58, T + 0.06, PZ - 0.5), Vector3(0.58, T + 0.40, PZ + 0.03), Color("eceae2"))
	for s: float in [-1.0, 1.0]:
		_box3("wall", Vector3(minf(0.5 * s, 0.58 * s), T + 0.40, PZ - 0.5), Vector3(maxf(0.5 * s, 0.58 * s), T + 1.56, PZ + 0.028), Color("eceae2"))
	# đèn
	for x: float in [-3.0, 3.0]:
		_light(Vector3(x, F + 2.8, 0.4), 9.0)
	_turned("bulb", Vector3(0, F + 3.04, 1.2), [[0.0, 0.0], [0.15, 0.02], [0.18, 0.09]], 12, Color("fff3da"))
	_light(Vector3(0, F + 6.8, 0.2), 8.0)
	# mặt sau
	var keep := _turn_to(0.0, w * 2.0, d)
	for k in 5:
		var x := lerpf(-CW + 0.6, CW - 0.6, (k + 0.5) / 5.0)
		for y: float in [1.12, 4.62]:
			_pane(x, F + y, 1.5, 1.6, 0.02, 1.0, 3, FRAME_W, Color("3b4947"), false)
	for x: float in [-13.2, -10.2, 10.2, 13.2]:
		for y: float in [1.05, 4.35]:
			_pane(x, F + y, 1.5, 1.55, -3.0 + 0.02, 1.0, 3, FRAME_W, Color("3b4947"), false)
	_xf = keep
	_main_yard()


## Đồ quanh nhà chính: chậu lục bình xanh, chậu đá, bồn cây viền đá, bảng xanh dương, cột ăng ten, tháp nước, đèn năm bóng.
func _main_yard() -> void:
	const F := 0.75
	for s: float in [-1.0, 1.0]:
		_turned("trim", Vector3(2.8 * s, F, 1.45), [[0.2, 0.0], [0.2, 0.06], [0.08, 0.14], [0.1, 0.22], [0.26, 0.42], [0.3, 0.55], [0.36, 0.58], [0.3, 0.6], [0.0, 0.56]], 14, Color("3c5f78"))
		_bush(_xf * Vector3(2.8 * s, F + 0.5, 1.45), 0.3)
		_turned("granite", Vector3(3.85 * s, 0, 3.3), [[0.42, 0.0], [0.42, 0.12], [0.3, 0.2], [0.5, 0.6], [0.6, 0.82], [0.52, 0.84], [0.0, 0.78]], 8, Color("8b8a86"))
		for k in 6:
			_bush(_xf * Vector3(3.85 * s + 0.32 * cos(k * 1.05), 0.68, 3.3 + 0.32 * sin(k * 1.05)), 0.3)
		_post_hit(Vector3(3.85 * s, 0, 3.3), 0.45, 0.8)
	for q: Array in [[-9.0, -4.5, 2.3, 3.7], [4.4, 6.4, 1.9, 3.5], [6.5, 9.2, 2.3, 3.9]]:
		_box3("slab", Vector3(q[0], -0.2, q[2]), Vector3(q[1], 0.17, q[3]), Color("85827a"), true)
		_box3("soil", Vector3(q[0] + 0.14, 0.0, q[2] + 0.14), Vector3(q[1] - 0.14, 0.2, q[3] - 0.14), Color("4a3829"))
		for k in int((q[1] - q[0]) / 0.16):
			_bush(_xf * Vector3(q[0] + 0.25 + 0.16 * k, 0.12, lerpf(q[2], q[3], 0.2 + 0.2 * (k * 2 % 4))), 0.27)
	# hai cây dáng cong thưa lá, cây bên phải có cọc chống
	for q: Array in [[-6.0, 3.0, 1.0], [5.3, 2.7, -1.0]]:
		var b := Vector3(q[0], 0.1, q[1])
		var tip := b
		for g: Vector3 in [Vector3(0.10, 0.9, 0), Vector3(-0.18, 1.6, 0.1), Vector3(0.22, 2.3, 0), Vector3(0.05, 3.0, 0)]:
			var n := b + Vector3(g.x * q[2], g.y, g.z)
			_tube(tip, n, 0.10 - 0.02 * g.y, 0.08 - 0.02 * g.y, Color("8a7a66"), "wood", 7, false)
			tip = n
		for g: Vector3 in [Vector3(0.7, 2.5, 0.1), Vector3(-0.6, 2.7, 0.2), Vector3(0.2, 3.2, -0.3), Vector3(0.9, 3.0, -0.2), Vector3(-0.3, 3.3, 0.3)]:
			var n := b + Vector3(g.x * q[2], g.y, g.z)
			_tube(b + Vector3(0, 2.0, 0), n, 0.04, 0.02, Color("8a7a66"), "wood", 5, false)
			for v in 5:
				_bush(_xf * (n + Vector3(0.28 * cos(v * 1.26), -0.2 + 0.12 * (v % 2), 0.28 * sin(v * 1.26))), 0.36)
		if q[2] < 0.0:
			for a: float in [0.4, 2.5, 4.6]:
				_tube(b + Vector3(cos(a) * 1.0, -0.1, sin(a) * 0.8), b + Vector3(0, 2.0, 0), 0.045, 0.04, Color("b59a6a"), "wood", 6, false)
		_post_hit(b, 0.14, 2.0)
	# bảng xanh dương lớn bên trái
	var keep := _xf
	_xf = keep * Transform3D(Basis(Vector3.UP, 0.35), Vector3(-11.3, 0, 0.2))
	_board2(3.6, 0.5, 1.9, Color("1f6fc0"), Color("9a9d9c"), [["VƯỜN QUỐC GIA CÁT BÀ", 0.24, Color("ffe27a")], ["TUYẾN THAM QUAN · VISITOR TRAILS", 0.14, Color.WHITE], ["Trung Trang · Kim Giao · Ngự Lâm · Ao Ếch · Việt Hải", 0.12, Color.WHITE]])
	for k in 6:
		_quad("plain", Vector3(-1.6 + 1.1 * (k % 3), 0.62, 0.1), Vector3(-0.65 + 1.1 * (k % 3), 0.62, 0.1), Vector3(-0.65 + 1.1 * (k % 3), 1.0, 0.1), Vector3(-1.6 + 1.1 * (k % 3), 1.0, 0.1), Vector3.BACK, [Color("7fb24a"), Color("d9e6ea"), Color("4e8a3c")][k % 3])
	_xf = keep
	# cột ăng ten lưới thép phía sau bên trái (hướng ngắm từ ảnh chính diện), dây neo; chiều cao: ESTIMATED
	var m := Vector3(-17.0, 0, -22.7)
	const H := 45.0
	var leg := [Vector3(0.26, 0, 0.15), Vector3(-0.26, 0, 0.15), Vector3(0, 0, -0.3)]
	for k in 3:
		_rod3("steel", m + leg[k], m + leg[k] + Vector3.UP * H, 0.045, Color("8b8f90"))
		for j in 60:
			var y := H * j / 60.0
			_rod3("steel", m + leg[k] + Vector3.UP * y, m + leg[(k + 1) % 3] + Vector3.UP * (y + H / 60.0 * (1.0 if j % 2 else 0.0)), 0.022, Color("8b8f90"))
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		for y: float in [15.0, 30.0, 43.0]:
			var g := m + Vector3(cos(a), 0, sin(a)) * 7.0
			g.y = _drop3(g) + 0.1
			_rod3("steel", m + Vector3.UP * y, g, 0.012, Color("6f7374"))
	for k in 3:
		_box3("trim", m + Vector3(-0.42 + 0.3 * k, H - 1.6 - 0.5 * k, 0.2), m + Vector3(-0.24 + 0.3 * k, H - 0.4 - 0.5 * k, 0.32), Color("d9dbd8"))
	_post_hit(m, 0.35, 4.0)
	# tháp nước bê tông tám cột bên phải nhà
	var p := _g([-6000.0, 7317.0])
	_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p)))
	var old := Color("7d7a72")
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var u := Vector3(cos(a), 0, sin(a)) * 1.55
		var v := Vector3(cos(b), 0, sin(b)) * 1.55
		_rod3("ramp", u + Vector3.DOWN * 0.3, u + Vector3.UP * 8.3, 0.24, old.lightened(0.12))
		_post_hit(u, 0.12, 3.0)
		for y: float in [2.6, 5.2]:
			_rod3("ramp", u + Vector3.UP * y, v + Vector3.UP * y, 0.18, old)
	_turned("ramp", Vector3.UP * 8.2, [[0.0, 0.0], [1.95, 0.02], [1.95, 0.24], [1.8, 0.24], [1.8, 1.9], [1.92, 1.92], [1.92, 2.06], [0.0, 2.3]], 18, old)
	for q: Array in [[-6031.0, 7289.0], [-6012.6, 7294.2]]:
		_cluster_lamp(_g(q))


## Đèn sân vườn cột gang xanh, năm bóng cầu.
func _cluster_lamp(p: Vector2) -> void:
	_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p)))
	var green := Color("1f5a45")
	_turned("trim", Vector3.ZERO, [[0.26, -0.1], [0.26, 0.12], [0.2, 0.2], [0.2, 0.7], [0.12, 0.8], [0.09, 1.0], [0.06, 1.6], [0.09, 1.66], [0.05, 1.75], [0.042, 3.3], [0.1, 3.36], [0.05, 3.5], [0.04, 3.75]], 12, green)
	_turned("bulb", Vector3(0, 3.72, 0), [[0.07, 0.0], [0.17, 0.07], [0.2, 0.2], [0.14, 0.34], [0.0, 0.4]], 12, Color("f0ece0"))
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var o := Vector3(cos(a), 0, sin(a))
		_tube(Vector3(0, 3.1, 0), o * 0.3 + Vector3(0, 3.02, 0), 0.028, 0.025, green, "trim", 6, false)
		_tube(o * 0.3 + Vector3(0, 3.02, 0), o * 0.48 + Vector3(0, 3.24, 0), 0.025, 0.03, green, "trim", 6, false)
		_turned("bulb", o * 0.48 + Vector3(0, 3.24, 0), [[0.07, 0.0], [0.17, 0.07], [0.2, 0.2], [0.14, 0.34], [0.0, 0.4]], 12, Color("f0ece0"))
	_post_hit(Vector3.ZERO, 0.2, 3.0)
	_light(Vector3(0, 3.5, 0), 12.0)


## Chữ nổi gắn tường (Label3D dày nét).
func _solid_label(text: String, p: Vector3, h: float, w: float, col: Color) -> void:
	_label(text, p + Vector3(0.02, -0.02, 0.0), Vector3.BACK, h, w, col.darkened(0.5), 160.0, 7)
	_label(text, p + Vector3(0, 0, 0.03), Vector3.BACK, h, w, col, 160.0, 7)


func _aircon(p: Vector3) -> void:
	_box3("trim", p + Vector3(-0.42, 0, 0.12), p + Vector3(0.42, 0.56, 0.42), Color("e8e7e0"))
	for k in 12:
		var a := TAU * k / 12.0
		var b := TAU * (k + 1) / 12.0
		var c := p + Vector3(-0.1, 0.28, 0.424)
		_tri("plain", c, c + Vector3(cos(a), sin(a), 0) * 0.2, c + Vector3(cos(b), sin(b), 0) * 0.2, Vector3.BACK, Color("4a4d4e"))
	for x: float in [-0.3, 0.3]:
		_box3("steel", p + Vector3(x - 0.02, -0.05, 0.0), p + Vector3(x + 0.02, 0.0, 0.42), Color("7c8080"))


## Cờ đuôi nheo nhỏ cắm lan can, rủ xuống.
func _small_flag(p: Vector3, col: Color, h := 1.25, star := false) -> void:
	_tube(p, p + Vector3(0, h, 0.12), 0.012, 0.01, Color("d8d6cc"), "steel", 5)
	var t := p + Vector3(0, h - 0.04, 0.12)
	var prev := [t, t + Vector3(0.02, -0.12, 0.05)]
	for k in 5:
		var f := (k + 1) / 5.0
		var a := t + Vector3(0.015 * sin(k * 2.1), -0.82 * f, -0.05 * f)
		var b := t + Vector3(0.20 + 0.05 * sin(k * 1.7) - 0.1 * absf(f - 0.5), -0.12 - 0.78 * f, 0.08 * sin(k * 2.0 + 0.6))
		for s: float in [-1.0, 1.0]:
			_quad("plain", prev[0], prev[1], b, a, Vector3(0.2 * s, 0, s).normalized(), col.darkened(0.10 * (k % 2)))
		prev = [a, b]
	if star:
		_tri("plain", t + Vector3(0.05, -0.42, 0.07), t + Vector3(0.15, -0.42, 0.09), t + Vector3(0.10, -0.32, 0.09), Vector3.BACK, Color("ffd23c"))


## Mái bằng vươn: mặt dưới xám sáng, diềm vàng kem có vệt mốc đen chảy dọc.
func _flat_eave(x0: float, x1: float, z0: float, z1: float, y: float, t: float, col := Color("d8c48e")) -> void:
	_box3("slab", Vector3(x0, y, z0), Vector3(x1, y + t, z1), Color("cfccc4"))
	for g: Array in [[x0, x1, z1, 1.0, true], [x0, x1, z0, -1.0, true], [z0, z1, x1, 1.0, false], [z0, z1, x0, -1.0, false]]:
		var at := func(u: float, v: float, o: float) -> Vector3:
			return Vector3(u, y + v, g[2] + g[3] * o) if g[4] else Vector3(g[2] + g[3] * o, y + v, u)
		var n := Vector3(0, 0, g[3]) if g[4] else Vector3(g[3], 0, 0)
		_quad("wall", at.call(g[0], 0.0, 0.012), at.call(g[1], 0.0, 0.012), at.call(g[1], t, 0.012), at.call(g[0], t, 0.012), n, col)
		_quad("ramp", at.call(g[0], t - 0.09, 0.016), at.call(g[1], t - 0.09, 0.016), at.call(g[1], t, 0.016), at.call(g[0], t, 0.016), n, Color("5b554a"))
		var L: float = g[1] - g[0]
		for k in int(L / 0.23): # vệt mốc
			var u: float = g[0] + 0.23 * (k + _rng.randf())
			var h := _rng.randf_range(0.05, 0.24)
			var b := _rng.randf_range(0.015, 0.05)
			_tri("plain", at.call(u - b, t - 0.08, 0.018), at.call(u + b, t - 0.08, 0.018), at.call(u, t - 0.08 - h, 0.018), n, Color("6d6448"))


## Diềm bê tông đứng loang mốc: mặt phẳng z, từ xa tới xb, chân y, cao t; vệt đen chảy từ mép trên.
func _streaked(xa: float, xb: float, y: float, t: float, z: float, col: Color) -> void:
	_quad("wall", Vector3(xa, y, z), Vector3(xb, y, z), Vector3(xb, y + t, z), Vector3(xa, y + t, z), Vector3.BACK, col)
	_quad("ramp", Vector3(xa, y + t - 0.09, z + 0.004), Vector3(xb, y + t - 0.09, z + 0.004), Vector3(xb, y + t, z + 0.004), Vector3(xa, y + t, z + 0.004), Vector3.BACK, Color("5b554a"))
	for k in int((xb - xa) / 0.23):
		var x := xa + 0.23 * (k + _rng.randf())
		var b := _rng.randf_range(0.015, 0.05)
		_tri("plain", Vector3(x - b, y + t - 0.08, z + 0.006), Vector3(x + b, y + t - 0.08, z + 0.006), Vector3(x, y + t - 0.08 - _rng.randf_range(0.05, 0.35) * t, z + 0.006), Vector3.BACK, Color("6d6448"))


# ---------- nhà một tầng mái tôn cạnh nhà chính ----------

## Ảnh vệ tinh: mái tôn xám xanh nhạt bốn dốc chạy dài; ảnh chính diện nhà chính thấy bên trái là nhà trệt tường trắng ngà, hiên cột vuông, bảng xanh trước cửa.
func _office() -> void:
	var e := _at_house("dieu_hanh")
	var w: float = e.w * 0.5 - 0.4
	var d: float = e.d - 0.4
	const F := 0.4
	const H := 3.75
	const PORCH := -2.2
	var wall := Color("e9e6d8")
	_box3("wall", Vector3(-w, -0.5, -d), Vector3(w, H, PORCH), wall, true)
	_box3("granite", Vector3(-w, -0.5, PORCH), Vector3(w, F, 0.1), Color("a8a49a"), true)
	_box3("stonework", Vector3(-w - 0.06, -0.5, -d - 0.06), Vector3(w + 0.06, F, PORCH + 0.05), Color("77797a"))
	_stairs(-1.7, 1.7, F, 0.1, 3, Color("a8a49a"))
	for k in 6:
		var x := lerpf(-w + 0.25, w - 0.25, k / 5.0)
		_box3("trim", Vector3(x - 0.17, F, -0.3), Vector3(x + 0.17, H, 0.04), WHITE_TRIM)
		_post_hit(Vector3(x, F, -0.13), 0.17, 2.8)
	_box3("wall", Vector3(-w - 0.1, H - 0.55, -0.32), Vector3(w + 0.1, H, 0.06), wall)
	_box3("trim", Vector3(-w - 0.14, H - 0.1, -d - 0.14), Vector3(w + 0.14, H + 0.02, 0.1), WHITE_TRIM)
	_door3s(0.0, F, 2.4, 2.5, PORCH, Color("f0f0ec"))
	for s: float in [-1.0, 1.0]:
		for x: float in [3.0, 6.0]:
			_pane(x * s, F + 0.9, 1.7, 1.6, PORCH, 1.0, 3, Color("f4f4f0"))
		var keep := _turn_to(s, w * 2.0, d)
		for k in 7:
			var x := lerpf(-d * 0.5 + 1.4 + (0.0 if s > 0 else 1.6), d * 0.5 - 1.4 - (1.6 if s > 0 else 0.0), (k + 0.5) / 7.0)
			_pane(x, F + 0.9, 1.7, 1.6, 0.0, 1.0, 3, Color("f4f4f0"))
			_box3("trim", Vector3(x - 1.05, F + 2.62, 0), Vector3(x + 1.05, F + 2.72, 0.35), WHITE_TRIM)
		for x: float in [-6.6, 2.0]:
			_aircon(Vector3(x, 2.9, 0.0))
		_xf = keep
	var keep2 := _turn_to(0.0, w * 2.0, d)
	for x: float in [-5.4, -1.8, 1.8, 5.4]:
		_pane(x, F + 0.9, 1.7, 1.6, 0.0, 1.0, 3, Color("f4f4f0"))
	_xf = keep2
	_hip_roof("sheet", -w - 0.75, w + 0.75, -d - 0.75, 0.75, H + 0.02, 2.4, Color("b4bdb4"))
	for x: float in [-w + 2.2, w - 2.2]:
		_light(Vector3(x, H - 0.5, -1.1), 9.0)
	for q: Array in [[-5.6, 2.6, 0.2], [5.2, 2.8, -0.2]]: # bảng thông tin xanh
		var keep := _xf
		_xf = keep * Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], _drop3(Vector3(q[0], 0, q[1])), q[1]))
		_board2(2.6, 0.8, 1.35, Color("2f7fc4"), Color("8f9394"), [["BẢNG THÔNG TIN", 0.2, Color("fff0a8")], ["INFORMATION BOARD", 0.12, Color.WHITE]])
		_xf = keep


# ---------- bảo tàng ----------

const MF := 0.18
const MH := 3.75

func _museum() -> void:
	var e := _at_house("bao_tang")
	var w: float = e.w * 0.5
	var d: float = e.d
	const H2 := 7.2
	const V := -2.3 # tường lùi sau hiên
	var wall := Color("e3d6b4")
	var inside := Color("e8e6da")
	var orange := Color("c4662c")
	_box3("tile", Vector3(-w, -0.5, -d), Vector3(w, MF, 0), Color("b7a58c"), true)
	_box3("tile", Vector3(-w - 0.3, -0.5, 0), Vector3(w + 0.3, MF * 0.5, 0.42), Color("a39a8a"), true)
	var gaps := [[-1.5, 1.5, MF, 2.95]]
	for k in 6:
		var x: float = [-12.4, -8.9, -5.2, 5.2, 8.9, 12.4][k]
		gaps.append([x - 1.0, x + 1.0, 1.1, 2.75])
	_wall2(-w, w, MF, MH, V, gaps, wall, inside)
	for g: Array in gaps.slice(1):
		_louver((g[0] + g[1]) * 0.5, 1.1, 2.0, 1.65, V - 0.1, orange)
		_solid(Vector3(g[0], 1.0, V), Vector3(g[1], 1.0, V), Vector3(g[1], 2.8, V), Vector3(g[0], 2.8, V))
	for s: float in [-1.0, 1.0]: # cánh cửa mở vào trong
		_box3("wood", Vector3(s * 1.5 - 0.04, MF, V - 1.6), Vector3(s * 1.5 + 0.04, 2.9, V - 0.2), BROWN_WOOD, true)
		_quad("glass", Vector3(s * 1.45, 1.2, V - 1.5), Vector3(s * 1.45, 1.2, V - 0.3), Vector3(s * 1.45, 2.7, V - 0.3), Vector3(s * 1.45, 2.7, V - 1.5), Vector3(-s, 0, 0), Color("51656b"))
	var keep := _turn_to(0.0, w * 2.0, d)
	gaps = []
	for k in 7:
		gaps.append([lerpf(-w, w, (k + 0.5) / 7.0) - 0.9, lerpf(-w, w, (k + 0.5) / 7.0) + 0.9, 1.5, 2.8])
	_wall2(-w, w, -0.4, MH, 0.0, gaps, wall, inside)
	for g: Array in gaps:
		_louver((g[0] + g[1]) * 0.5, 1.5, 1.8, 1.3, -0.1, orange)
		_solid(Vector3(g[0], 1.4, 0), Vector3(g[1], 1.4, 0), Vector3(g[1], 2.9, 0), Vector3(g[0], 2.9, 0))
	for k in 7:
		_louver(lerpf(-w, w, (k + 0.5) / 7.0), MH + 0.95, 1.8, 1.5, 0.03, orange)
	_xf = keep
	for s: float in [-1.0, 1.0]:
		keep = _turn_to(s, w * 2.0, d)
		var a := -d * 0.5 if s < 0 else -d * 0.5 - V # chừa hiên
		var b := d * 0.5 + V if s < 0 else d * 0.5
		_wall2(a, b, MF, MH, 0.0, [], wall, inside)
		for k in 3:
			_louver(lerpf(a, b, (k + 0.5) / 3.0), MH + 0.95, 1.8, 1.5, 0.03, orange)
		_xf = keep
	# tầng hai, hành lang trước, mái ngói nâu xám
	_box3("wall", Vector3(-w, MH, -d), Vector3(w, H2, V), wall)
	_box3("trim", Vector3(-w - 0.1, MH - 0.2, -d - 0.1), Vector3(w + 0.1, MH + 0.02, 0.1), WHITE_TRIM)
	_solid(Vector3(-w, MH, -d), Vector3(w, MH, -d), Vector3(w, MH, 0), Vector3(-w, MH, 0))
	for k in 8:
		var x := lerpf(-w + 0.2, w - 0.2, k / 7.0)
		_box3("trim", Vector3(x - 0.17, MF, -0.4), Vector3(x + 0.17, MH - 0.2, -0.06), WHITE_TRIM)
		_box3("trim", Vector3(x - 0.14, MH, -0.37), Vector3(x + 0.14, H2, -0.09), WHITE_TRIM)
		_post_hit(Vector3(x, MF, -0.23), 0.17, 2.6)
		if k < 7:
			_baluster(x + 0.16, lerpf(-w + 0.2, w - 0.2, (k + 1) / 7.0) - 0.16, MH, -0.23)
			if k == 3:
				_door3s(lerpf(-w + 0.2, w - 0.2, (k + 0.5) / 7.0), MH, 1.8, 2.5, V)
			else:
				_louver(lerpf(-w + 0.2, w - 0.2, (k + 0.5) / 7.0), MH + 0.95, 2.0, 1.6, V + 0.03, orange)
	_hip_roof("roof", -w - 0.9, w + 0.9, -d - 0.9, 0.8, H2, 3.4, Color("75665a"))
	_box3("plain", Vector3(-4.0, MH - 0.98, 0.02), Vector3(4.0, MH - 0.24, 0.1), Color("1d5b39"))
	_label("BẢO TÀNG VƯỜN QUỐC GIA CÁT BÀ", Vector3(0, MH - 0.52, 0.12), Vector3.BACK, 0.34, 7.4, Color("ffe27a"), 110.0, 4)
	_label("CAT BA NATIONAL PARK MUSEUM", Vector3(0, MH - 0.82, 0.12), Vector3.BACK, 0.17, 6.0, Color.WHITE, 60.0, 2)
	for x: float in [-9.0, 0.0, 9.0]:
		_light(Vector3(x, 3.1, -1.1), 9.0)
	for k in 18:
		var x := lerpf(2.4, w, (k % 9 + 0.5) / 9.0) * (1.0 if k < 9 else -1.0)
		_bush(_xf * Vector3(x, 0.0, 1.1), 0.6)


## Cửa chớp gỗ sơn cam: khung và các nan nghiêng.
func _louver(x: float, y: float, w: float, h: float, z: float, col: Color) -> void:
	for a: Array in [[x - w * 0.5, y, x + w * 0.5, y + 0.08], [x - w * 0.5, y + h - 0.08, x + w * 0.5, y + h], [x - w * 0.5, y, x - w * 0.5 + 0.08, y + h], [x + w * 0.5 - 0.08, y, x + w * 0.5, y + h], [x - 0.05, y, x + 0.05, y + h]]:
		_box3("trim", Vector3(a[0], a[1], z - 0.05), Vector3(a[2], a[3], z + 0.05), col)
	var n := int(h / 0.13)
	for k in n:
		var yy := y + 0.08 + (h - 0.16) * (k + 0.5) / n
		_quad("trim", Vector3(x - w * 0.5 + 0.06, yy - 0.045, z + 0.04), Vector3(x + w * 0.5 - 0.06, yy - 0.045, z + 0.04), Vector3(x + w * 0.5 - 0.06, yy + 0.05, z - 0.04), Vector3(x - w * 0.5 + 0.06, yy + 0.05, z - 0.04), Vector3(0, 0.6, 0.8), col.lightened(0.05 * (k % 2)))
		_quad("trim", Vector3(x - w * 0.5 + 0.06, yy - 0.045, z + 0.036), Vector3(x + w * 0.5 - 0.06, yy - 0.045, z + 0.036), Vector3(x + w * 0.5 - 0.06, yy + 0.05, z - 0.044), Vector3(x - w * 0.5 + 0.06, yy + 0.05, z - 0.044), Vector3(0, -0.6, -0.8), col.darkened(0.25))


## Bên trong tầng một: tủ kính thú nhồi, lọ mẫu ngâm, mô hình núi đá có voọc, bảng ảnh.
func _museum_inside() -> void:
	var e := _at_house("bao_tang")
	var w: float = e.w * 0.5
	var d: float = e.d
	_quad("plain", Vector3(-w, MH - 0.22, -d), Vector3(w, MH - 0.22, -d), Vector3(w, MH - 0.22, -2.4), Vector3(-w, MH - 0.22, -2.4), Vector3.DOWN, Color("efeee6"))
	_quad("tile", Vector3(-w, MF + 0.01, -d), Vector3(w, MF + 0.01, -d), Vector3(w, MF + 0.01, -2.4), Vector3(-w, MF + 0.01, -2.4), Vector3.UP, Color("c9c1b0"))
	for x: float in [-7.2, 0.0, 7.2]:
		for z: float in [-6.6, -11.4]:
			if x == 0.0:
				continue
			_box3("trim", Vector3(x - 0.18, MF, z - 0.18), Vector3(x + 0.18, MH - 0.2, z + 0.18), Color("e6e2d5"), true)
	for x: float in [-9.6, -3.2, 3.2, 9.6]:
		for z: float in [-5.6, -10.4]:
			_box3("bulb", Vector3(x - 0.6, MH - 0.27, z - 0.08), Vector3(x + 0.6, MH - 0.23, z + 0.08), Color("fff8e8"))
	for x: float in [-9.0, 0.0, 9.0]:
		var l := OmniLight3D.new() # đèn trần bật suốt giờ mở cửa
		l.position = _xf * Vector3(x, 3.1, -8.6)
		l.light_color = Color("fff0d8")
		l.light_energy = 1.1
		l.omni_range = 9.5
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 32.0
		l.distance_fade_length = 10.0
		add_child(l)
	# mô hình núi đá giữa phòng
	_box3("wood", Vector3(-2.6, MF, -10.4), Vector3(2.6, MF + 0.5, -7.0), BROWN_WOOD, true)
	for q: Array in [[-0.7, -8.8, 1.15, 1.5], [0.9, -8.4, 0.85, 1.05], [0.3, -9.6, 0.9, 1.8], [-1.7, -9.3, 0.6, 0.8]]:
		_turned("rock", Vector3(q[0], MF + 0.5, q[1]), [[q[2], 0.0], [q[2] * 0.82, q[3] * 0.4], [q[2] * 0.55, q[3] * 0.72], [q[2] * 0.32, q[3] * 0.94], [0.0, q[3]]], 8, Color(0.9, 1, 1))
	for q: Array in [[-0.7, 2.18, -8.75, 0.2], [0.9, 1.72, -8.35, -0.4], [0.25, 2.48, -9.55, 0.1], [-1.65, 1.48, -9.2, 0.7]]:
		_langur(Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1], q[2])))
	for q: Array in [[-2.2, -7.5], [2.2, -7.4], [2.1, -9.9], [-2.2, -10.0], [0.0, -7.3]]:
		_turned("leafy", Vector3(q[0], MF + 0.5, q[1]), [[0.05, 0.0], [0.32, 0.18], [0.2, 0.34], [0.0, 0.42]], 7, Color("4c7a35"))
	_label("VOỌC CÁT BÀ · CAT BA LANGUR\nTrachypithecus poliocephalus", Vector3(0, MF + 0.25, -6.98), Vector3.BACK, 0.22, 4.0, Color("ffe9b0"), 14.0)
	# tủ kính dọc tường sau
	for k in 4:
		var x: float = [-11.2, -4.6, 4.6, 11.2][k]
		_case(x - 2.1, x + 2.1, -d + 0.3, -d + 1.9, 2.5)
		match k:
			0:
				_deer(Transform3D(Basis(Vector3.UP, 1.1), Vector3(x - 0.7, MF + 0.42, -d + 1.05)), true)
				_deer(Transform3D(Basis(Vector3.UP, 1.9).scaled(Vector3.ONE * 0.75), Vector3(x + 1.0, MF + 0.42, -d + 1.1)), false, false, Color("8a5a34"))
			1:
				for m in 3:
					_langur(Transform3D(Basis(Vector3.UP, 0.3 * m - 0.3), Vector3(x - 1.2 + 1.2 * m, MF + 0.42 + 0.35 * (m % 2), -d + 1.0)), [Color("3a322d"), Color("6f5a42"), Color("7d6a55")][m], [Color("d9ab55"), Color("8a7353"), Color("a08a6c")][m])
			2:
				for m in 5: # chim trên cành
					var c := Vector3(x - 1.6 + 0.8 * m, MF + 1.1 + 0.4 * (m % 2), -d + 1.0)
					var col: Color = [Color("2c5c8a"), Color("c4662c"), Color("3d6b35"), Color("e2dccb"), Color("51402f")][m]
					_blob("plain", Transform3D(Basis(Vector3.BACK, 0.5), c), Vector3(0.14, 0.08, 0.075), col, 8, 6, col.lightened(0.4))
					_blob("plain", Transform3D(Basis.IDENTITY, c + Vector3(0.14, 0.1, 0)), Vector3(0.05, 0.05, 0.045), col.darkened(0.1), 7, 5)
					_tube(c + Vector3(0.18, 0.1, 0), c + Vector3(0.25, 0.09, 0), 0.016, 0.003, Color("d9a93a"), "plain", 5)
					_quad("plain", c + Vector3(-0.1, -0.02, -0.03), c + Vector3(-0.1, -0.02, 0.03), c + Vector3(-0.34, -0.14, 0.04), c + Vector3(-0.34, -0.14, -0.04), Vector3.UP, col.darkened(0.2))
					_rod3("wood", c + Vector3(-0.3, -0.1, 0), c + Vector3(0.3, -0.1, 0), 0.03, Color("6d5338"))
			3:
				for m in 2: # cầy, sóc
					var c := Vector3(x - 0.9 + 1.7 * m, MF + 0.42, -d + 1.05)
					var col: Color = [Color("6b5a47"), Color("8a4a2a")][m]
					_blob("plain", Transform3D(Basis.IDENTITY, c + Vector3(0, 0.27, 0)), Vector3(0.36, 0.13, 0.12), col, 9, 6, col.lightened(0.3))
					_blob("plain", Transform3D(Basis.IDENTITY, c + Vector3(0.42, 0.34, 0)), Vector3(0.12, 0.08, 0.08), col)
					_tube(c + Vector3(-0.32, 0.28, 0), c + Vector3(-0.95, 0.22, 0), 0.06, 0.03, col.darkened(0.25), "plain", 7)
					for s: float in [-0.24, 0.24]:
						for t: float in [-0.07, 0.07]:
							_tube(c + Vector3(s, 0.22, t), c + Vector3(s, 0.0, t), 0.035, 0.022, col.darkened(0.2), "plain", 6)
	# kệ lọ mẫu ngâm bên trái, bên phải
	for s: float in [-1.0, 1.0]:
		var keep := _xf
		_xf = keep * Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * (w - 0.35), 0, -8.4))
		_box3("wood", Vector3(-3.6, MF, -0.1), Vector3(3.6, MF + 0.9, 0.55), BROWN_WOOD, true)
		for y: float in [1.55, 2.1]:
			_box3("wood", Vector3(-3.6, y, -0.1), Vector3(3.6, y + 0.04, 0.35), BROWN_WOOD)
		for y: float in [MF + 0.9, 1.59, 2.14]:
			for k in 17:
				if (k * 7 + int(y * 10.0)) % 5 == 0:
					continue
				var c := Vector3(-3.35 + 0.42 * k, y, 0.12)
				_turned("glass", c, [[0.085, 0.0], [0.085, 0.26], [0.06, 0.3]], 8, [Color("c9b06a"), Color("bfc6a0"), Color("d6c79a")][k % 3])
				_turned("trim", c, [[0.07, 0.3], [0.07, 0.35], [0.0, 0.36]], 8, Color("3a3b3a"))
		_box3("plain", Vector3(-3.4, 2.7, -0.12), Vector3(3.4, 3.35, -0.06), Color("23603c"))
		_label("TIÊU BẢN ĐỘNG VẬT RỪNG VÀ BIỂN" if s < 0 else "HỆ THỰC VẬT ĐẢO CÁT BÀ", Vector3(0, 3.02, -0.04), Vector3.BACK, 0.28, 6.2, Color("fff0c8"), 24.0, 2)
		_xf = keep
	# bảng ảnh trên tường trước, tấm kính bàn trưng bày
	for k in 4:
		var x: float = [-10.6, -3.3, 3.3, 10.6][k]
		var z := -2.53
		_box3("wood", Vector3(x - 0.72, 1.3, z - 0.05), Vector3(x + 0.72, 2.5, z), BROWN_WOOD)
		_quad("plain", Vector3(x - 0.66, 1.36, z - 0.055), Vector3(x + 0.66, 1.36, z - 0.055), Vector3(x + 0.66, 2.44, z - 0.055), Vector3(x - 0.66, 2.44, z - 0.055), Vector3.FORWARD, [Color("a7cbd6"), Color("cfe0b8"), Color("e6d6ae"), Color("b8cfe0")][k])
		_quad("plain", Vector3(x - 0.66, 1.36, z - 0.058), Vector3(x + 0.66, 1.36, z - 0.058), Vector3(x + 0.66, 1.8, z - 0.058), Vector3(x - 0.66, 1.8, z - 0.058), Vector3.FORWARD, [Color("2f7f8b"), Color("3f6f35"), Color("7a5b35"), Color("41684a")][k])
	for x: float in [-4.4, 4.4]:
		_box3("wood", Vector3(x - 1.1, MF, -8.4), Vector3(x + 1.1, MF + 0.75, -7.2), BROWN_WOOD, true)
		_box3("glass", Vector3(x - 1.06, MF + 0.75, -8.36), Vector3(x + 1.06, MF + 0.95, -7.24), Color("86a0a4"))
		for k in 6:
			_blob("plain", Transform3D(Basis(Vector3.UP, k), Vector3(x - 0.8 + 0.32 * k, MF + 0.96, -7.8 + 0.18 * (k % 3))), Vector3(0.08, 0.03, 0.06), [Color("e6d9c2"), Color("c98f6a"), Color("d8c9b0")][k % 3], 7, 5)


## Tủ kính: chân gỗ, khung nhôm, kính chỉ vẽ mép cho dễ nhìn vật bên trong.
func _case(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	_box3("wood", Vector3(x0, MF, z0), Vector3(x1, MF + 0.4, z1), BROWN_WOOD, true)
	_box3("plain", Vector3(x0 + 0.03, MF + 0.4, z0), Vector3(x1 - 0.03, MF + 0.42, z1 - 0.03), Color("6f7f4c"))
	_quad("plain", Vector3(x0, MF + 0.4, z0 + 0.02), Vector3(x1, MF + 0.4, z0 + 0.02), Vector3(x1, h, z0 + 0.02), Vector3(x0, h, z0 + 0.02), Vector3.BACK, Color("7fa9b4"))
	for k in 4:
		var a := lerpf(x0, x1, k / 4.0)
		_tri("plain", Vector3(a, MF + 0.4, z0 + 0.03), Vector3(a + 1.05, MF + 0.4, z0 + 0.03), Vector3(a + 0.5, MF + 1.1 + 0.25 * (k % 2), z0 + 0.03), Vector3.BACK, Color("4d7a55"))
	for x: float in [x0, x1]:
		_box3("steel", Vector3(x - 0.025, MF + 0.4, z1 - 0.05), Vector3(x + 0.025, h, z1), Color("c3c7c6"))
	_box3("steel", Vector3(x0, h - 0.05, z0), Vector3(x1, h, z1), Color("c3c7c6"))
	_box3("bulb", Vector3(x0 + 0.2, h - 0.08, z1 - 0.3), Vector3(x1 - 0.2, h - 0.055, z1 - 0.2), Color("fff8e8"))
	_solid(Vector3(x0, MF, z1), Vector3(x1, MF, z1), Vector3(x1, h, z1), Vector3(x0, h, z1))
	for x: float in [x0, x1]:
		_solid(Vector3(x, MF, z0), Vector3(x, MF, z1), Vector3(x, h, z1), Vector3(x, h, z0))


# ---------- nhà mở mái xanh ----------

func _open_hall() -> void:
	var e := _at_house("nha_sang")
	var w: float = e.w * 0.5
	var d: float = e.d
	const F := 0.48
	_box3("tile", Vector3(-w, -0.5, -d), Vector3(w, F, 0), Color("b1a48f"), true)
	_stairs(-4.0, 4.0, F, 0.0, 3, Color("a59a8c"))
	for k in 6:
		var x := lerpf(-w + 0.6, w - 0.6, k / 5.0)
		for z: float in [-0.6, -d + 0.6]:
			_column(x, z, F, 3.7, 0.19)
		if k < 5 and k != 2:
			_baluster(x + 0.3, lerpf(-w + 0.6, w - 0.6, (k + 1) / 5.0) - 0.3, F, -0.6)
		if k < 5:
			_baluster(x + 0.3, lerpf(-w + 0.6, w - 0.6, (k + 1) / 5.0) - 0.3, F, -d + 0.6)
	_box3("trim", Vector3(-w + 0.2, 3.7, -d + 0.2), Vector3(w - 0.2, 4.05, -0.2), WHITE_TRIM)
	_hip_roof("roof", -w - 0.9, w + 0.9, -d - 0.9, 0.9, 4.02, 2.7, Color("5f7f72"))
	for r in 2: # dãy bàn ghế dài
		for k in 5:
			var x := lerpf(-8.6, 8.6, k / 4.0)
			var z := -2.9 - 3.1 * r
			_box3("wood", Vector3(x - 0.95, F + 0.68, z - 0.36), Vector3(x + 0.95, F + 0.74, z + 0.36), Color("8a5f3a"), true)
			for s: float in [-0.8, 0.8]:
				_box3("wood", Vector3(x + s - 0.04, F, z - 0.3), Vector3(x + s + 0.04, F + 0.68, z + 0.3), BROWN_WOOD)
			for s: float in [-0.72, 0.72]:
				_box3("wood", Vector3(x - 0.95, F + 0.40, z + s - 0.13), Vector3(x + 0.95, F + 0.45, z + s + 0.13), Color("9a6d44"))
				for q: float in [-0.75, 0.75]:
					_box3("wood", Vector3(x + q - 0.03, F, z + s - 0.1), Vector3(x + q + 0.03, F + 0.40, z + s + 0.1), BROWN_WOOD)
	for x: float in [-6.0, 0.0, 6.0]:
		_box3("bulb", Vector3(x - 0.55, 3.62, -d * 0.5 - 0.06), Vector3(x + 0.55, 3.68, -d * 0.5 + 0.06), Color("fff6e2"))
		_light(Vector3(x, 3.4, -d * 0.5), 9.5)


# ---------- nhà nhỏ ----------

func _small_houses() -> void:
	# mái che xe máy
	var e := _at_house("xe_may")
	var w: float = e.w * 0.5
	var d: float = e.d
	_box3("slab", Vector3(-w, -0.4, -d), Vector3(w, 0.05, 0), Color("a09c91"), true)
	for k in 8:
		var x := lerpf(-w + 0.2, w - 0.2, k / 7.0)
		for z: float in [-0.25, -d + 0.25]:
			_tube(Vector3(x, 0, z), Vector3(x, 2.35 if z > -1 else 2.75, z), 0.045, 0.045, Color("7d8486"), "steel", 7)
			_post_hit(Vector3(x, 0, z), 0.06, 2.2)
		_rod3("steel", Vector3(x, 2.33, 0.2), Vector3(x, 2.77, -d - 0.1), 0.07, Color("7d8486"))
	_quad("sheet", Vector3(-w - 0.3, 2.38, 0.35), Vector3(w + 0.3, 2.38, 0.35), Vector3(w + 0.3, 2.84, -d - 0.25), Vector3(-w - 0.3, 2.84, -d - 0.25), Vector3(0, 1, 0.1).normalized(), Color("8b4636"))
	_quad("plain", Vector3(-w - 0.3, 2.36, 0.35), Vector3(w + 0.3, 2.36, 0.35), Vector3(w + 0.3, 2.82, -d - 0.25), Vector3(-w - 0.3, 2.82, -d - 0.25), Vector3.DOWN, Color("8f938d"))
	_box3("plain", Vector3(-2.2, 1.85, 0.3), Vector3(2.2, 2.4, 0.34), Color("1b57a6"))
	_label("GỬI XE MÁY  5.000 ĐỒNG", Vector3(0, 2.12, 0.36), Vector3.BACK, 0.27, 4.1, Color.WHITE, 60.0, 3)
	_light(Vector3(-7, 2.2, -2.0), 9.0)
	_light(Vector3(7, 2.2, -2.0), 9.0)
	# nhà vệ sinh
	e = _hut("ve_sinh", 3.0, Color("dcd9cc"), Color("6c7a6e"), "hip", "NHÀ VỆ SINH · TOILET", 1.6)
	# nhà đỏ bắc, nhà mái trắng, chòi
	_hut("nha_do_bac", 3.2, CREAM_WALL, Color("8f3f32"), "tile", "", 1.7, 0.6, 1.4)
	_hut("nha_mai_trang", 3.0, Color("e6e2d2"), Color("c9cbc6"), "sheet", "", 1.5, 0.6, 1.5)
	_hut("choi_vang", 2.7, Color("e0c878"), Color("a4522f"), "hip", "", 1.5, 0.7)
	_hut("choi_ho1", 2.7, Color("cbb488"), Color("8a6f45"), "hip", "NHÀ HÀNG NHÀ SÀN", 1.7, 0.8)
	_hut("choi_ho2", 2.6, Color("b89a68"), Color("8a6f45"), "hip", "", 1.5, 0.7)
	_hut("quan_dau_duong", 2.9, Color("d8c79a"), Color("8b4636"), "sheet", "QUÁN NƯỚC ĐẦU ĐƯỜNG MÒN", 1.6, 0.7, 3.4)
	_hut("quan_dau_duong2", 2.8, Color("c9d3c2"), Color("587a86"), "sheet", "TRẠM KIỂM LÂM", 1.3, 0.6, 1.6)
	# nhà hàng bên hồ: sàn mở cột gỗ, mái lớn
	e = _at_house("nha_hang_ho")
	w = e.w * 0.5
	d = e.d
	_box3("tile", Vector3(-w, -0.5, -d), Vector3(w, 0.2, 0), Color("a9927a"), true)
	_box3("wall", Vector3(-w + 0.3, 0.2, -d + 0.2), Vector3(w - 0.3, 3.3, -d + 4.2), CREAM_WALL, true)
	for x: float in [-w + 0.4, -w / 3.0, w / 3.0, w - 0.4]:
		for z: float in [-0.4, -5.4]:
			_tube(Vector3(x, 0.2, z), Vector3(x, 3.3, z), 0.13, 0.12, BROWN_WOOD, "wood", 9)
			_post_hit(Vector3(x, 0.2, z), 0.13, 2.6)
	_box3("wood", Vector3(-w, 3.2, -d), Vector3(w, 3.4, 0), BROWN_WOOD)
	_hip_roof("roof", -w - 0.9, w + 0.9, -d - 0.9, 0.9, 3.4, 3.6, Color("8d8578"))
	_door3s(0, 0.2, 1.6, 2.2, -d + 4.2)
	for x: float in [-4.4, 4.4]:
		_pane(x, 1.1, 1.8, 1.3, -d + 4.2, 1.0, 3)
	for k in 6:
		var c := Vector3(-4.6 + 4.6 * (k % 3), 0.2, -2.6 - 4.4 * (k / 3))
		_turned("wood", c, [[0.3, 0.0], [0.06, 0.08], [0.06, 0.68], [0.7, 0.7], [0.7, 0.75], [0.0, 0.76]], 14, Color("8a5f3a"))
		_post_hit(c, 0.6, 0.75)
		for m in 4:
			var a := TAU * m / 4.0 + 0.6
			_turned("wood", c + Vector3(cos(a), 0, sin(a)) * 1.05, [[0.17, 0.0], [0.15, 0.42], [0.18, 0.45], [0.0, 0.46]], 9, Color("9a6d44"))
	for x: float in [-4.0, 4.0]:
		_light(Vector3(x, 3.0, -4.0), 10.0)
	_label("NHÀ HÀNG", Vector3(0, 3.02, 0.12), Vector3.BACK, 0.34, 4.0, Color("f6e7c1"), 70.0, 4)


# ---------- chuồng hươu ----------

func _deer_yard() -> void:
	var e := _at_house("chuong_huou")
	var w: float = e.w * 0.5
	var d: float = e.d
	_box3("slab", Vector3(-w, -0.4, -d), Vector3(w, 0.1, 0), Color("a09c91"), true)
	_box3("wall", Vector3(-w, 0.1, -d), Vector3(w, 2.6, -d + 0.2), Color("d9cda9"), true)
	for k in 5:
		var x := lerpf(-w + 0.1, w - 0.1, k / 4.0)
		_box3("wood", Vector3(x - 0.08, 0.1, -0.2), Vector3(x + 0.08, 2.75, -0.04), BROWN_WOOD)
		_post_hit(Vector3(x, 0, -0.1), 0.1, 2.4)
		if k in [1, 2, 3]:
			_box3("wall", Vector3(x - 0.07, 0.1, -d + 0.2), Vector3(x + 0.07, 1.5, -1.6), Color("d9cda9"), true)
	_gable_roof("roof", -w - 0.6, w + 0.6, -d - 0.5, 0.6, 2.7, 1.5, Color("8a4a38"), Color("d9cda9"))
	_box3("wood", Vector3(-w + 0.5, 0.1, -d + 0.5), Vector3(w - 0.5, 0.45, -d + 0.95), Color("8a5f3a"), true)
	# sân đất rào lưới, hươu đứng ăn
	_xf = Transform3D.IDENTITY
	var ring := [[-5924.0, 7297.0], [-5905.4, 7303.6], [-5866.0, 7313.8], [-5862.0, 7300.8], [-5881.0, 7285.0], [-5912.0, 7281.4], [-5923.0, 7284.6]]
	for i in ring.size():
		var a := _g(ring[i])
		var b := _g(ring[(i + 1) % ring.size()])
		var n := int(a.distance_to(b) / 2.4)
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var q := a.lerp(b, float(k + 1) / n)
			var c := _v(p, _h(p))
			var f := _v(q, _h(q))
			_box3("slab", c + Vector3(-0.06, -0.3, -0.06), c + Vector3(0.06, 1.75, 0.06), Color("a8a498"))
			for h: float in [0.3, 0.7, 1.1, 1.6]:
				_rod3("steel", c + Vector3.UP * h, f + Vector3.UP * h, 0.018, Color("8c9290"))
			for m in 5:
				var g := c.lerp(f, m / 5.0)
				_rod3("steel", g + Vector3.UP * 0.1, c.lerp(f, minf(m / 5.0 + 0.36, 1.0)) + Vector3.UP * 1.6, 0.010, Color("8c9290"))
				_rod3("steel", g + Vector3.UP * 1.6, c.lerp(f, minf(m / 5.0 + 0.36, 1.0)) + Vector3.UP * 0.1, 0.010, Color("8c9290"))
			_solid(c, f, f + Vector3.UP * 1.75, c + Vector3.UP * 1.75)
	for q: Array in [[-5906.0, 7294.0, 0.4, 1, 0], [-5900.6, 7296.6, 2.0, 0, 1], [-5897.4, 7291.8, 3.4, 0, 0], [-5889.0, 7299.4, 1.2, 0, 1], [-5884.0, 7296.0, 4.4, 1, 1], [-5876.4, 7302.0, 5.4, 0, 0], [-5912.0, 7288.8, 5.0, 0, 1]]:
		var p := _g(q)
		_deer(Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * (1.05 if q[3] else 0.92)), _v(p, _h(p))), q[3] == 1, q[4] == 1)
	for q: Array in [[-5893.0, 7302.0], [-5903.0, 7287.4]]: # máng cỏ
		var p := _g(q)
		_xf = Transform3D(Basis(Vector3.UP, 0.6), _v(p, _h(p)))
		_box3("wood", Vector3(-1.1, 0.25, -0.3), Vector3(1.1, 0.62, 0.3), Color("7a5a3a"), true)
		_box3("leafy", Vector3(-1.0, 0.6, -0.24), Vector3(1.0, 0.72, 0.24), Color("7f9a45"))
		for x: float in [-0.95, 0.95]:
			_box3("wood", Vector3(x - 0.05, -0.1, -0.28), Vector3(x + 0.05, 0.3, 0.28), BROWN_WOOD)
	_facing(_g([-5922.0, 7300.2]), Vector2(-0.35, 0.94) * -1.0)
	_board2(1.5, 1.0, 0.7, SIGN_GREEN, Color("6b4a2f"), [["HƯƠU SAO · SIKA DEER", 0.14, Color.WHITE], ["Không cho thú ăn", 0.11, Color("f4e07a")]])


# ---------- quán hai bên đường ----------

func _roadside() -> void:
	var walls := [Color("e6dcc0"), Color("cfdcd2"), Color("e2cfa8"), Color("d9d6cb"), Color("e9d9b8"), Color("c9d6dd")]
	var tile := Color("8d4433")
	_hut("nha_hang", 3.4, Color("e8d3a4"), Color("a0452f"), "hip", "NHÀ HÀNG VƯỜN QUỐC GIA", 3.0, 1.0, 2.6)
	_hut("q1", 3.0, walls[0], tile, "tile", "TẠP HÓA", 1.6, 0.5, 1.5)
	_hut("q2", 3.0, walls[1], Color("8c5a48"), "tile", "PHỞ · BÚN · CƠM", 1.7, 0.5, 1.6)
	_hut("q3", 2.8, walls[2], Color("6f8f86"), "sheet", "", 1.2)
	_hut("q4", 3.0, walls[3], tile, "tile", "HOMESTAY TRUNG TRANG", 1.6, 0.5, 1.4)
	_hut("q5", 2.8, walls[4], Color("587a86"), "sheet", "", 1.1)
	_hut("q6", 3.3, walls[5], Color("93503d"), "hip", "NHÀ NGHỈ", 3.2, 0.8, 1.6)
	_hut("q7", 2.9, walls[2], Color("9b9d98"), "sheet", "RỬA XE · VÁ LỐP", 1.2, 0.5, 1.6)
	_hut("q8", 2.8, walls[0], Color("c9cbc6"), "sheet", "", 1.0)
	_hut("q9", 3.0, walls[1], tile, "tile", "", 1.7, 0.5, 1.4)
	_hut("cafe", 3.0, Color("6f5a48"), Color("4f5a4c"), "sheet", "CÀ PHÊ RỪNG", 1.3, 0.8, 2.6)
	_hut("nha_canh_duong", 3.0, walls[3], Color("a0523a"), "tile", "", 1.7)
	# bàn ghế, dù trước quán; bình nước, chậu cây
	for q: Array in [["cafe", -2.4, 1.8, "e6e2d4"], ["cafe", 2.2, 2.0, "2f8a5a"], ["q2", -2.4, 1.9, "c8392e"], ["nha_hang", -3.4, 2.2, "e6e2d4"], ["nha_hang", 3.2, 2.4, "c8392e"]]:
		_at_house(q[0])
		var c := Vector3(q[1], _drop3(Vector3(q[1], 0, q[2])), q[2])
		for k in 4:
			var a := TAU * k / 4.0 + 0.5
			_turned("trim", c + Vector3(cos(a), 0, sin(a)) * 0.8, [[0.16, 0.0], [0.13, 0.42], [0.0, 0.43]], 8, Color("c8392e"))
		_turned("trim", c, [[0.35, 0.0], [0.05, 0.1], [0.05, 0.6], [0.5, 0.64], [0.5, 0.68], [0.0, 0.69]], 12, Color("e9e8e2"))
		_tube(c, c + Vector3.UP * 2.4, 0.025, 0.025, Color("8d9091"), "steel", 6)
		for k in 8:
			var a := TAU * k / 8.0
			var b := TAU * (k + 1) / 8.0
			var p := c + Vector3(cos(a) * 1.4, 2.05, sin(a) * 1.4)
			var r := c + Vector3(cos(b) * 1.4, 2.05, sin(b) * 1.4)
			var n := ((p + r) * 0.5 - c - Vector3.UP).normalized()
			_tri("plain", p, r, c + Vector3.UP * 2.55, n, Color(q[3]).darkened(0.12 * (k % 2)))
			_tri("plain", p - Vector3.UP * 0.02, r - Vector3.UP * 0.02, c + Vector3.UP * 2.52, -n, Color(q[3]).darkened(0.35))


func _drop3(p: Vector3) -> float:
	var w := _xf * p
	return ground.height(w.x, w.z) - _xf.origin.y


func _people() -> void:
	var put := func(id: String, x: float, z: float, y: float, yaw: float, kind: String, col: Color) -> void:
		var h: Dictionary = site.houses[id]
		var f := _stand(_g(h.c), Vector2(h.u[0], -float(h.u[1])), float(h.y))
		var p := f * Vector3(x, 0, z)
		p.y = float(h.y) + y if y > 0.0 else _h(Vector2(p.x, p.z)) + 0.01
		Crowd.add(kind, PackedVector3Array([p]), f.basis.get_euler().y + yaw, false, col)
	put.call("bao_tang", -4.6, -12.4, MF + 0.02, 0.0, "nam_tre", Color("35689f"))
	put.call("bao_tang", -3.9, -12.2, MF + 0.02, 0.2, "nu_tre", Color("d59ab0"))
	put.call("bao_tang", 0.6, -5.8, MF + 0.02, 0.0, "nam_so_mi", Color("4d7a55"))
	put.call("bao_tang", 11.0, -11.6, MF + 0.02, 0.3, "nu_vay", Color("d8b04a"))
	put.call("nha_chinh", 1.0, 0.4, 0.77, PI, "nam_so_mi", Color("4d7a55"))
	put.call("nha_chinh", -9.4, 8.2, 0.0, PI * 0.9, "nu_tre", Color("f2f2ee"))
	put.call("dieu_hanh", 2.0, -1.0, 0.42, PI, "nam_so_mi", Color("4d7a55"))
	put.call("nha_sang", -5.0, -4.4, 0.5, 0.4, "co_cho", Color("5c8f6c"))
	put.call("nha_sang", 6.0, -5.0, 0.5, 2.0, "nam_tre", Color("b23a3a"))
	put.call("cafe", -1.4, 2.8, 0.0, 1.0, "nu_vay", Color("a9c0d2"))
	put.call("quan_dau_duong", 1.0, -1.4, 0.14, PI, "co_cho", Color("d8b04a"))
	put.call("quan_dau_duong", -2.6, 1.8, 0.0, 0.5, "nam_tre", Color("35689f"))
