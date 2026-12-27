extends "res://scripts/park_houses.gd"
## Khu trụ sở Ban quản lý Vườn quốc gia Cát Bà, phía tây đường xuyên đảo (v49): cổng, nhà bảo vệ, bậc gạch, sân, nhà trụ sở, hội trường, vườn tròn và nhà vườn.
## Mặt bằng: ảnh vệ tinh Google 2026 và Esri z18 (tools/national_park.py). Hình dáng: ảnh khách chụp trên Google Maps (chỉ xem): cổng nhìn từ đường,
## mặt tiền trụ sở, sân nhìn về hai phía, hai nhà vườn mái đỏ và mái xám.
## ESTIMATED: mọi chiều cao, số bậc, mặt sau và hông nhà, nhà không có ảnh (h4, h5, h6, h11, nhà để xe, chòi). TRANG TRÍ: người, xe, chậu cây nhỏ.

const CREAM_Y := Color("ecd9a6") # vàng kem mảng nhô, cột, diềm mái
const CREAM_L := Color("f0e8d0") # tường trong hiên
const PURE := Color("e4e2d8")
const STONE_RED := Color("6e4636") # trụ cổng giả đá đỏ nâu
const POT_RED := Color("5e2f2b")
const LAMP_GREEN := Color("1f5a45")
const TILE_GREY := Color("5d6670")
const TILE_RED := Color("8e443c")

var _palm_at: Array = []
var _bike_at: Array = []


var topiary: Array[Transform3D] = [] # cây cảnh lá nhỏ sẫm trước nhà trụ sở


func raise(from: NationalPark, leaves: Material, noise_tex: Texture2D) -> void:
	park = from
	ready_kit(from.ground, leaves, noise_tex)
	_rng.seed = 1986 * 48
	leaf_mat = leaves.duplicate()
	(leaf_mat as ShaderMaterial).set_shader_parameter("tint", Vector3(0.44, 0.50, 0.46)) # cây cảnh, hàng rào lá sẫm (ảnh)
	_group("HGate", _hq_gate, 900.0, 300.0)
	_group("HSteps", _brick_steps, 600.0)
	_group("HMain", _headquarters, 900.0, 320.0)
	_group("HYard", _yard, 500.0, 220.0)
	_group("HHall", _assembly_hall, 900.0)
	_group("HGarden", _round_garden, 700.0, 220.0)
	_group("HBack", _back_houses, 800.0, 200.0)
	_finish_bushes("POfficeBush")
	var dark := leaf_mat.duplicate() as ShaderMaterial
	dark.set_shader_parameter("tint", Vector3(0.27, 0.33, 0.33))
	_multi("POfficeTopiary", _shrub_mesh(), topiary, 60.0, 0.0, 170.0, false, PackedColorArray(), PackedColorArray(), dark)
	_plant_palms()
	_bikes_fine(_bike_at, park.car_mat, "HBikes")
	_staff()
	_walks()


## Khung trụ sở: gốc giữa mặt tiền, x sang phải (tây bắc), z ra cổng; y = 0 ở mặt sân.
func _hq() -> Dictionary:
	return _at_house("tru_so")


func _hq_g(x: float, z: float) -> Vector2:
	var h: Dictionary = site.houses.tru_so
	var p := _stand(_g(h.c), Vector2(h.u[0], -float(h.u[1])), 0.0) * Vector3(x, 0, z)
	return Vector2(p.x, p.z)


## Độ cao mặt đất tại (x, z) của khung hiện tại, tính từ gốc khung.
func _lie(x: float, z: float) -> float:
	return _drop3(Vector3(x, 0, z))


# ---------- cổng ----------

func _hq_gate() -> void:
	var at: Array = site.hq.gate
	var e := _hq()
	var keep := _xf
	_xf = keep * Transform3D(Basis.IDENTITY, Vector3(at[0], 0, at[1]))
	_xf.origin.y = _h(Vector2(_xf.origin.x, _xf.origin.z))
	var dark := STONE_RED.darkened(0.22)
	var slab_at := func(x0: float, x1: float, h: float, z: float, cap: float) -> void:
		_box3("trim", Vector3(x0, -0.6, -z), Vector3(x1, h, z), STONE_RED, true)
		_box3("trim", Vector3(x0 - 0.05, h, -z - 0.05), Vector3(x1 + 0.05, h + cap, z + 0.05), dark)
		for k in int((x1 - x0) / 0.055): # vân gỗ chạy dọc trụ, đậm nhạt xen nhau
			var x := x0 + 0.03 + 0.055 * k
			var y0 := _rng.randf_range(0.0, 0.4) * h
			var y1 := minf(y0 + _rng.randf_range(0.35, 0.7) * h, h - 0.02)
			var u := _rng.randf_range(-0.02, 0.02)
			for s: float in [-1.0, 1.0]:
				_quad("trim", Vector3(x - 0.007, y0, s * (z + 0.004)), Vector3(x + 0.007, y0, s * (z + 0.004)), Vector3(clampf(x + u, x0, x1) + 0.004, y1, s * (z + 0.004)), Vector3(clampf(x + u, x0, x1) - 0.004, y1, s * (z + 0.004)), Vector3(0, 0, s), STONE_RED.darkened(0.22) if k % 3 else STONE_RED.lightened(0.08))
	for s: float in [-1.0, 1.0]:
		var put := func(a: float, b: float, h: float, z: float, cap: float) -> void:
			slab_at.call(minf(a * s, b * s), maxf(a * s, b * s), h, z, cap)
		put.call(3.30, 3.70, 5.10, 0.26, 0.16) # trụ chính
		put.call(3.72, 4.18, 1.86, 0.44, 0.24)
		put.call(3.32, 3.70, 1.86, 0.42, 0.24)
		put.call(3.80, 4.28, 2.62, 0.34, 0.18)
		put.call(3.86, 4.12, 4.22, 0.20, 0.13)
		put.call(4.24, 4.52, 4.22, 0.20, 0.13)
		put.call(4.44, 5.02, 3.28, 0.30, 0.17)
		put.call(4.44, 5.02, 1.60, 0.36, 0.0)
		# tay đỡ dưới biển
		_box3("trim", Vector3(minf(2.55 * s, 3.3 * s), 3.72, -0.2), Vector3(maxf(2.55 * s, 3.3 * s), 3.98, 0.2), dark)
		for k in 5:
			var a := PI * 0.5 * k / 5.0
			var b := PI * 0.5 * (k + 1) / 5.0
			var p := Vector3(s * (2.86 + 0.44 * sin(b)), 3.72 - 0.52 * (1.0 - cos(b)), 0)
			var q := Vector3(s * (2.86 + 0.44 * sin(a)), 3.72 - 0.52 * (1.0 - cos(a)), 0)
			for f: float in [-0.16, 0.16]:
				_quad("trim", p + Vector3(0, 0, f), q + Vector3(0, 0, f), Vector3(s * 3.31, q.y, f), Vector3(s * 3.31, p.y, f), Vector3(0, 0, signf(f)), dark)
			_quad("trim", p + Vector3(0, 0, -0.16), p + Vector3(0, 0, 0.16), q + Vector3(0, 0, 0.16), q + Vector3(0, 0, -0.16), Vector3(-s, -0.6, 0).normalized(), dark)
		# dầm ngang nối ra trụ ngoài, tường biển thấp
		_box3("trim", Vector3(minf(4.5 * s, 13.9 * s), 3.62, -0.13), Vector3(maxf(4.5 * s, 13.9 * s), 3.88, 0.13), STONE_RED)
		var x0 := minf(5.02 * s, 13.6 * s)
		var x1 := maxf(5.02 * s, 13.6 * s)
		_box3("wall", Vector3(x0, -1.0, -0.13), Vector3(x1, 1.36, 0.13), Color("e9e6da"), true)
		_box3("trim", Vector3(x0, 1.36, -0.2), Vector3(x1, 1.56, 0.2), dark)
		put.call(13.5, 13.95, 4.1, 0.24, 0.12)
	_solid_label("VƯỜN QUỐC GIA CÁT BÀ", Vector3(9.3, 0.94, 0.15), 0.52, 7.6, Color("b98a2c"))
	# khung thép và tấm biển xám đen (mặt biển hiện để trống, đúng như ảnh)
	_box3("plain", Vector3(-3.3, 4.12, -0.22), Vector3(3.3, 5.06, 0.22), Color("33363a"))
	_box3("steel", Vector3(-3.3, 4.02, -0.24), Vector3(3.3, 4.12, 0.24), Color("8a7a4a"))
	for k in 22:
		_box3("steel", Vector3(-3.2 + 0.3 * k, 3.92, -0.22), Vector3(-3.17 + 0.3 * k, 4.02, 0.22), Color("6d5a44"))
	for z: float in [-0.2, 0.2]:
		_box3("steel", Vector3(-3.3, 3.89, z - 0.03), Vector3(3.3, 3.95, z + 0.03), Color("6d5a44"))
	for z: float in [0.226, -0.226]:
		for k in 4:
			_box3("plain", Vector3(-3.3 + 1.32 * (k + 1) - 0.012, 4.13, z - 0.004), Vector3(-3.3 + 1.32 * (k + 1) + 0.012, 5.05, z + 0.004), Color("26282b"))
	# cổng xếp inox chạy ray, kéo gần kín như ảnh, chừa lối 3,2 m cho xe
	var steel := Color("5d6365")
	_box3("steel", Vector3(-3.3, -0.02, -0.02), Vector3(3.3, 0.035, 0.02), Color("6c6f70"))
	const N := 17
	const X0 := -3.22
	const PITCH := 0.165
	for k in N:
		var x := X0 + PITCH * k
		for z: float in [-0.17, 0.17]:
			_box3("steel", Vector3(x - 0.02, 0.08, z - 0.012), Vector3(x + 0.02, 1.42 if k % 2 else 1.52, z + 0.012), steel)
			if k < N - 1:
				for m in 3:
					var y := 0.18 + 0.42 * m
					_rod3("steel", Vector3(x, y, z), Vector3(x + PITCH, y + 0.42, z), 0.02, steel.darkened(0.1))
					_rod3("steel", Vector3(x, y + 0.42, z), Vector3(x + PITCH, y, z), 0.02, steel.darkened(0.1))
		if k % 2 == 0: # đầu uốn vòm
			for m in 4:
				var a := PI * m / 4.0
				var b := PI * (m + 1) / 4.0
				_rod3("steel", Vector3(x, 1.5 + 0.17 * sin(a), -0.17 * cos(a)), Vector3(x, 1.5 + 0.17 * sin(b), -0.17 * cos(b)), 0.04, Color("a4a9aa"))
			for z: float in [-0.17, 0.17]:
				_turned("trim", Vector3(x, 0, z), [[0.05, 0.0], [0.05, 0.08], [0.0, 0.09]], 8, Color("26282a"))
	var gx := X0 + PITCH * N
	_solid(Vector3(X0, 0, 0), Vector3(gx + 0.4, 0, 0), Vector3(gx + 0.4, 1.5, 0), Vector3(X0, 1.5, 0))
	_box3("steel", Vector3(gx, 0.06, -0.24), Vector3(gx + 0.42, 1.46, 0.24), Color("9ba0a2"), true)
	for z: float in [0.245, -0.245]:
		_box3("plain", Vector3(gx + 0.05, 0.38, z - 0.004), Vector3(gx + 0.37, 0.66, z + 0.004), Color("24479a"))
		_box3("plain", Vector3(gx + 0.12, 0.86, z - 0.004), Vector3(gx + 0.30, 0.94, z + 0.004), Color("24479a"))
	_turned("bulb", Vector3(gx + 0.21, 1.46, 0), [[0.05, 0.0], [0.06, 0.05], [0.045, 0.14], [0.0, 0.16]], 9, Color("e04a30"))
	# đèn đường xanh vươn ra ngoài cổng
	var lamp := Vector3(14.9, 0, 1.2)
	lamp.y = _lie(lamp.x, lamp.z)
	_tube(lamp + Vector3.UP * -0.2, lamp + Vector3.UP * 7.2, 0.09, 0.055, Color("9aa09e"), "steel", 9)
	_tube(lamp + Vector3.UP * 7.15, lamp + Vector3(-1.5, 7.6, 1.2), 0.045, 0.035, Color("9aa09e"), "steel", 7)
	_rod3("trim", lamp + Vector3(-1.35, 7.58, 1.08), lamp + Vector3(-2.0, 7.72, 1.6), 0.2, LAMP_GREEN)
	_rod3("bulb", lamp + Vector3(-1.45, 7.47, 1.16), lamp + Vector3(-1.95, 7.58, 1.56), 0.1, Color("fff3da"))
	_light(lamp + Vector3(-1.7, 7.2, 1.36), 15.0)
	_post_hit(lamp, 0.09, 3.0)
	_guard_house()
	var patch := func(ring: Array, n: int, h: float) -> void:
		_grass_patch(ring.map(func(q: Array) -> Array:
			var p := _hq_g(q[0], q[1])
			return [p.x, -p.y]), n, h)
	patch.call([[8.0, 48.2], [17.0, 48.2], [17.0, 50.6], [8.6, 52.4]], 90, 1.0)
	patch.call([[-0.4, 48.2], [-9.4, 48.2], [-9.4, 51.0], [-0.8, 53.2]], 90, 1.0)
	patch.call([[7.2, 46.8], [7.0, 38.0], [9.6, 38.0], [9.8, 46.8]], 40, 0.6)


## Nhà bảo vệ trắng, mái bằng vươn rộng, sau trụ cổng bên trái.
func _guard_house() -> void:
	var e := _at_house("gac_vp")
	var w: float = e.w * 0.5
	var d: float = e.d
	const H := 3.05
	_box3("wall", Vector3(-w, -0.8, -d), Vector3(w, H, 0), PURE, true)
	_box3("trim", Vector3(-w - 0.03, -0.8, -d - 0.03), Vector3(w + 0.03, 0.22, 0.03), Color("a9a59a"))
	_box3("slab", Vector3(-w - 0.85, H, -d - 0.85), Vector3(w + 0.85, H + 0.16, 0.85), Color("cfcabb"))
	_box3("ramp", Vector3(-w - 0.85, H + 0.16, -d - 0.85), Vector3(w + 0.85, H + 0.34, 0.85), Color("8f8b80"))
	for x: float in [-1.25, 1.05]:
		_box3("trim", Vector3(x - 0.88, 0.86, 0), Vector3(x + 0.88, 2.44, 0.03), PURE)
		_pane(x, 0.95, 1.6, 1.4, 0.03, 1.0, 3, Color("f7f7f3"))
	_box3("plain", Vector3(-2.3, 2.5, 0.0), Vector3(-1.75, 2.72, 0.02), Color("24479a"))
	var keep := _turn_to(1.0, w * 2.0, d)
	_door3s(-0.6, 0.1, 0.95, 2.1, 0.0, Color("e9e9e4"))
	_pane(0.9, 1.0, 1.0, 1.2, 0.0, 1.0, 2, Color("f7f7f3"))
	_xf = keep
	keep = _turn_to(-1.0, w * 2.0, d)
	_pane(0.0, 1.0, 1.4, 1.2, 0.0, 1.0, 2, Color("f7f7f3"))
	_xf = keep
	_light(Vector3(0, H - 0.3, 0.7), 8.0)


# ---------- bậc gạch lên sân ----------

const FLIGHTS := [[15.4, 3, 2.9], [20.4, 3, 2.8], [25.6, 4, 2.4], [31.4, 4, 2.3]] # [z bắt đầu xuống, số bậc, nửa bề rộng]
const TREAD := 0.36

func _brick_steps() -> void:
	_hq()
	var total := 0
	for f: Array in FLIGHTS:
		total += int(f[1])
	var rise := (float(site.hq.top) - float(site.hq.low)) / total
	var red := Color("6f4a42")
	var y := 0.0
	const CX := 0.3
	_box3("brick", Vector3(CX - 3.1, -0.9, 13.9), Vector3(CX + 3.1, 0.065, 15.4), red)
	for i in FLIGHTS.size():
		var z: float = FLIGHTS[i][0]
		var n: int = FLIGHTS[i][1]
		var w: float = FLIGHTS[i][2]
		var wn: float = FLIGHTS[mini(i + 1, FLIGHTS.size() - 1)][2]
		for k in n:
			var a := z + TREAD * k
			var top := y - rise * (k + 1)
			_box3("brick", Vector3(CX - w, top - 0.8, a), Vector3(CX + w, top, a + TREAD + 0.02), red.lightened(0.04 * (k % 2)))
			_box3("trim", Vector3(CX - w, top + rise - 0.045, a - 0.03), Vector3(CX + w, top + rise + 0.004, a + 0.035), Color("5a3c36"))
		var z1 := z + TREAD * n
		var low := y - rise * n
		_solid(Vector3(CX - w, y, z), Vector3(CX + w, y, z), Vector3(CX + w, low, z1), Vector3(CX - w, low, z1))
		var next: float = FLIGHTS[i + 1][0] if i + 1 < FLIGHTS.size() else z1 + 0.9
		_box3("brick", Vector3(CX - wn, low - 0.9, z1), Vector3(CX + wn, low + (0.0 if i + 1 < FLIGHTS.size() else 0.06), next), red.darkened(0.05), true)
		# bó vỉa hai bên, đậy đá xám
		for s: float in [-1.0, 1.0]:
			var x := CX + s * (w + 0.13)
			var p := Vector3(x, y + 0.12, z - (0.4 if i == 0 else 0.0))
			var q := Vector3(x, low + 0.12, z1)
			for g: Array in [[p, q], [q, Vector3(x, low + 0.12, next)]]:
				var a: Vector3 = g[0]
				var b: Vector3 = g[1]
				var o := Vector3(0.13, 0, 0)
				var dn := Vector3.DOWN * 1.1
				_quad("slab", a - o, a + o, b + o, b - o, Vector3(0, 1, 0.2).normalized(), Color("a7a296"))
				_quad("brick", a - o, b - o, b - o + dn, a - o + dn, Vector3.LEFT, red.darkened(0.1))
				_quad("brick", a + o, b + o, b + o + dn, a + o + dn, Vector3.RIGHT, red.darkened(0.1))
				_solid(a, b, b + dn, a + dn)
		y = low


# ---------- nhà trụ sở ----------

const HF := 0.8 # nền nhà cao hơn sân
const H2 := 4.55 # sàn tầng hai
const HE := 8.3 # mặt dưới mái bằng

## Ba cửa sổ cao đứng sát nhau trong mảng trắng (cánh nhà, hông nhà).
func _trio(x: float, y: float, z: float, h := 2.0, w := 0.58, gap := 0.86) -> void:
	for k in 3:
		_pane(x + gap * (k - 1), y, w, h, z, 1.0, 1, Color("fafaf7"), Color("4d5c61"), false)
		for m in int(h * 0.64 / 0.17): # lá chớp trong khung
			_box3("steel", Vector3(x + gap * (k - 1) - w * 0.5 + 0.07, y + 0.12 + 0.17 * m, z + 0.058), Vector3(x + gap * (k - 1) + w * 0.5 - 0.07, y + 0.145 + 0.17 * m, z + 0.066), Color("aab2b3"))


func _iron_rail(x0: float, x1: float, y: float, z: float, h := 0.95, col := Color("4a3a30")) -> void:
	_box3("trim", Vector3(x0, y + h - 0.06, z - 0.04), Vector3(x1, y + h, z + 0.04), col)
	for v: float in [0.1, h - 0.2]:
		_box3("steel", Vector3(x0, y + v, z - 0.015), Vector3(x1, y + v + 0.03, z + 0.015), col)
	var n := maxi(2, int((x1 - x0) / 0.13))
	for k in n + 1:
		var x := lerpf(x0, x1, float(k) / n)
		var g := 0.022 if k % 8 == 0 else 0.009
		_box3("steel", Vector3(x - g, y + (0.0 if k % 8 == 0 else 0.1), z - g), Vector3(x + g, y + h - 0.05, z + g), col)
	_solid(Vector3(x0, y, z), Vector3(x1, y, z), Vector3(x1, y + h, z), Vector3(x0, y + h, z))


## Cột chữ nhật cao hai tầng: hai lá vàng kem kẹp khe trắng, cổ trắng nhỏ đỡ mái, ống thoát nước.
func _tall_column(x: float, pipe := false) -> void:
	for s: float in [-1.0, 1.0]:
		_box3("wall", Vector3(x + minf(0.07 * s, 0.33 * s), 0.0, -0.78), Vector3(x + maxf(0.07 * s, 0.33 * s), 7.5, 0.0), CREAM_Y)
	_box3("trim", Vector3(x - 0.07, 0.0, -0.72), Vector3(x + 0.07, 7.42, -0.06), Color("e9edf2"))
	_box3("trim", Vector3(x - 0.19, 7.4, -0.62), Vector3(x + 0.19, HE, -0.16), PURE)
	_post_hit(Vector3(x, 0, -0.39), 0.33, 7.5)
	if pipe:
		var o := x + signf(x) * 0.12
		_tube(Vector3(o, 7.0, 0.05), Vector3(o, HE - 0.34, 0.05), 0.045, 0.045, Color("8d9090"), "steel", 7)
		_tube(Vector3(o, HE - 0.34, 0.05), Vector3(o, HE + 0.02, -0.1), 0.045, 0.06, Color("8d9090"), "steel", 7)


## Cây cảnh lớn trong chậu tròn đỏ trên đế đỏ: `full` tán chóp dày, ngược lại tán thưa lệch.
func _great_pot(x: float, z: float, full: bool) -> void:
	var c := Vector3(x, 0, z)
	_turned("trim", c, [[0.66, 0.0], [0.80, 0.05], [0.80, 0.16], [0.62, 0.24], [0.70, 0.36], [0.0, 0.37]], 26, POT_RED.lightened(0.05))
	_turned("trim", c, [[0.48, 0.36], [0.70, 0.5], [0.88, 0.78], [0.97, 1.0], [1.04, 1.03], [1.04, 1.1], [0.9, 1.1], [0.88, 1.0]], 32, POT_RED)
	_turned("soil", c, [[0.9, 1.0], [0.0, 1.05]], 16, Color("4a3829"))
	_post_hit(c, 0.9, 1.6)
	if full:
		_tube(c + Vector3.UP * 1.0, c + Vector3.UP * 3.9, 0.09, 0.03, BARK_BROWN, "wood", 7, false)
		for k in 9:
			var r := [0.95, 0.95, 0.9, 0.8, 0.72, 0.6, 0.5, 0.38, 0.26][k] as float
			var y := 1.05 + 0.33 * k
			var n := 5 + int(r * 14.0)
			for m in n:
				var a := TAU * m / n + k * 0.7
				var out := r * (0.95 if m % 3 else 0.5)
				_sprig(c + Vector3(cos(a) * out, y + 0.12 * (m % 3), sin(a) * out), 0.42)
	else:
		var tip := c + Vector3.UP * 1.0
		for g: Array in [[Vector3(0.12, 0.8, 0.05), 0.09], [Vector3(-0.22, 1.5, 0.0), 0.075], [Vector3(0.08, 2.2, 0.05), 0.055], [Vector3(-0.05, 2.9, 0.0), 0.035]]:
			var p := c + Vector3.UP * 1.0 + (g[0] as Vector3)
			_tube(tip, p, float(g[1]) + 0.02, g[1], BARK_BROWN, "wood", 7, false)
			tip = p
		for g: Array in [[0.5, 1.15, 0.2, 0.85], [-0.55, 1.2, 0.1, 0.8], [0.0, 1.1, -0.4, 0.8], [0.75, 1.75, 0.0, 0.42], [-0.45, 2.3, 0.0, 0.7], [0.35, 2.35, 0.2, 0.62], [0.0, 2.8, 0.0, 0.85], [-0.4, 3.1, 0.1, 0.62], [0.35, 3.25, 0.0, 0.6], [0.0, 3.6, 0.0, 0.62], [0.95, 1.05, -0.1, 0.75], [-0.9, 1.05, 0.2, 0.7], [0.1, 1.55, 0.35, 0.6], [-0.15, 1.95, -0.25, 0.55], [0.55, 2.75, -0.1, 0.55]]:
			for m in 9:
				var a := TAU * m / 9.0
				var out: float = float(g[3]) * (0.62 if m % 2 else 0.35)
				_sprig(c + Vector3(float(g[0]) + cos(a) * out, float(g[1]) + 0.13 * (m % 3), float(g[2]) + sin(a) * out), 0.36)


func _sprig(p: Vector3, k: float) -> void:
	topiary.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * k * _rng.randf_range(0.85, 1.15)), _xf * p))


## Bồn gạch đỏ chân nhà, mép xám, bụi lá dài.
func _brick_bed(x0: float, x1: float, z0: float, z1: float, h: float, step := 0.62, size := 0.62) -> void:
	_box3("brick", Vector3(x0, -0.4, z0), Vector3(x1, h, z1), Color("6e4438"), true)
	_box3("trim", Vector3(x0 - 0.05, h, z0), Vector3(x1 + 0.05, h + 0.09, z1 + 0.06), Color("b5b0a2"))
	_box3("soil", Vector3(x0 + 0.12, h + 0.02, z0 + 0.1), Vector3(x1 - 0.12, h + 0.1, z1 - 0.1), Color("4a3829"))
	var n := maxi(1, int((x1 - x0) / step))
	for k in n * 5:
		_sprig(Vector3(lerpf(x0 + 0.2, x1 - 0.2, (k + 0.5) / (n * 5)), h + 0.02 + 0.2 * (k % 3), (z0 + z1) * 0.5 + _rng.randf_range(-0.3, 0.3)), size * 0.75)


func _headquarters() -> void:
	var e := _hq()
	var w: float = e.w * 0.5
	var d: float = e.d
	const WING := -2.2 # mặt mảng vàng nhô của hai cánh
	const BACK := -2.6 # mặt tường trắng của hai cánh
	const CX := 7.0 # nửa bề rộng khối giữa
	# ----- khối tường -----
	for s: float in [-1.0, 1.0]:
		var a := func(p: float, q: float) -> Array: return [minf(p * s, q * s), maxf(p * s, q * s)]
		var r: Array = a.call(CX, w - 0.25)
		_box3("wall", Vector3(r[0], -0.6, -d + 0.25), Vector3(r[1], HE, BACK), PURE, true)
		r = a.call(9.1, w)
		_box3("wall", Vector3(r[0], -0.6, -d), Vector3(r[1], 5.0, WING), CREAM_Y, true) # tầng dưới vàng, nhô ra
		_box3("trim", Vector3(r[0] - 0.12, 5.0, -d - 0.12), Vector3(r[1] + 0.12, 5.2, WING + 0.12), PURE)
		r = a.call(12.35, 12.75) # lưng tường giữa hai cụm cửa sổ
		_box3("wall", Vector3(r[0], 5.2, BACK - 0.1), Vector3(r[1], HE, BACK + 0.12), CREAM_Y)
		for x: float in [10.75, 14.1]:
			_trio(x * s, 5.45, BACK + 0.05, 2.05)
			_box3("trim", Vector3(x * s - 1.62, 5.28, BACK), Vector3(x * s + 1.62, 5.42, BACK + 0.2), PURE)
			_box3("trim", Vector3(x * s - 1.3, 0.62, WING), Vector3(x * s + 1.3, 3.82, WING + 0.07), PURE)
			_box3("trim", Vector3(x * s - 1.4, 3.82, WING), Vector3(x * s + 1.4, 3.96, WING + 0.24), PURE)
			_trio(x * s, 1.42, WING + 0.12, 2.1)
		# khe tường trắng cạnh cột: cửa sổ hẹp cao, hiên nhỏ có lan can
		for y: float in [1.45, 4.95]:
			_pane(8.1 * s, y, 0.62, 2.5, BACK + 0.05, 1.0, 1, Color("fafaf7"), Color("4d5c61"))
		r = a.call(CX - 0.4, 9.1)
		_box3("granite", Vector3(r[0], -0.5, BACK), Vector3(r[1], HF, 0.3), Color("a9a59b"), true)
		r = a.call(6.62, 9.05)
		_iron_rail(r[0], r[1], HF, -0.35)
		# bồn gạch
		r = a.call(2.98, 9.0)
		_brick_bed(r[0], r[1], 0.32, 1.34, 0.74)
		r = a.call(9.1, w)
		_brick_bed(r[0], r[1], WING, WING + 0.72, 0.5, 0.7, 0.5)
	_box3("wall", Vector3(-CX, HF, -d + 0.25), Vector3(CX, HE, -5.0), CREAM_L, true)
	_box3("granite", Vector3(-CX, -0.6, -d + 0.2), Vector3(CX, HF, 0.36), Color("b4aa94"), true) # nền hiên lát gạch bóng
	# gian hai bên cửa vào tầng dưới và tường tầng hai lùi 3,6 m
	for s: float in [-1.0, 1.0]:
		_box3("wall", Vector3(minf(2.9 * s, CX * s), HF, -5.0), Vector3(maxf(2.9 * s, CX * s), H2 - 0.5, -2.9), CREAM_L, true)
		_box3("trim", Vector3(minf(2.9 * s, 2.98 * s), HF, -5.0), Vector3(maxf(2.9 * s, 2.98 * s), H2 - 0.5, -2.88), PURE)
		_pane(4.65 * s, HF + 0.75, 1.3, 2.0, -2.9, 1.0, 2, Color("fafaf7"), Color("4d5c61"))
		_box3("trim", Vector3(2.92 * s - 0.14, H2 - 0.86, -5.0), Vector3(2.92 * s + 0.14, H2 - 0.5, -0.45), PURE) # dầm
		_box3("trim", Vector3(2.92 * s - 0.2, HF, -0.7), Vector3(2.92 * s + 0.2, HF + 1.05, -0.3), PURE)
	_box3("wall", Vector3(-CX, H2, -5.2), Vector3(CX, HE, -3.6), Color("efe0b6"), true)
	# cửa vào: khung vàng dày, hai cánh kính, ô kính trên
	_box3("wall", Vector3(-1.62, HF, -5.0), Vector3(1.62, HF + 3.25, -4.9), CREAM_Y)
	_box3("glass", Vector3(-1.2, HF + 0.02, -4.92), Vector3(1.2, HF + 2.85, -4.86), Color("27343a"))
	for x: float in [-1.2, 0.0, 1.2]:
		_box3("steel", Vector3(x - 0.025, HF, -4.87), Vector3(x + 0.025, HF + 2.85, -4.83), Color("9ea4a5"))
	_box3("steel", Vector3(-1.2, HF + 2.3, -4.87), Vector3(1.2, HF + 2.34, -4.83), Color("9ea4a5"))
	for x: float in [-0.12, 0.12]:
		_tube(Vector3(x, HF + 0.8, -4.76), Vector3(x, HF + 1.5, -4.76), 0.018, 0.018, Color("d5d8d8"), "steel", 6)
	_box3("plain", Vector3(-0.7, HF + 0.004, -4.6), Vector3(0.7, HF + 0.018, -3.8), Color("2f7a55"))
	# ----- ban công -----
	_box3("trim", Vector3(-CX + 0.05, H2 - 0.5, -3.7), Vector3(CX - 0.05, H2, -0.5), PURE)
	_box3("trim", Vector3(-2.4, H2 - 0.56, -0.5), Vector3(2.4, H2 + 0.05, -0.22), PURE)
	_solid(Vector3(-CX, H2, -3.7), Vector3(CX, H2, -3.7), Vector3(CX, H2, -0.3), Vector3(-CX, H2, -0.3))
	_iron_rail(-2.36, 2.36, H2 + 0.05, -0.32)
	for s: float in [-1.0, 1.0]:
		_iron_rail(minf(3.04 * s, 5.92 * s), maxf(3.04 * s, 5.92 * s), H2, -0.6)
		_door3s(4.65 * s, H2, 1.35, 2.1, -3.6, Color("f4f4f0"))
		_box3("glass", Vector3(4.65 * s - 0.66, H2 + 2.2, -3.6), Vector3(4.65 * s + 0.66, H2 + 2.62, -3.55), Color("4d5c61"))
	_door3s(0.0, H2, 2.2, 2.25, -3.6, Color("f4f4f0"))
	for q: Array in [[-6.3, 5.65], [-1.75, 7.0], [2.45, 7.0], [6.3, 5.45]]:
		_aircon(Vector3(q[0], q[1], -3.6))
	for q: Array in [[-1.6, "e0559c", 0], [-0.85, "c5281f", 0], [0.0, "e6cf2e", 0], [0.75, "c9281f", 1], [1.65, "7fd6a0", 0]]:
		_small_flag(Vector3(q[0], H2 + 0.85, -0.26), Color(q[1]), 1.2, q[2] == 1)
	_box3("granite", Vector3(-0.75, H2 + 0.12, -1.25), Vector3(0.75, H2 + 0.62, -0.7), Color("8d8c86")) # chậu đá trên ban công
	for x: float in [-0.5, 0.5]:
		_box3("granite", Vector3(x - 0.12, H2, -1.2), Vector3(x + 0.12, H2 + 0.12, -0.75), Color("7a7974"))
	_tube(Vector3(0, H2 + 0.6, -0.98), Vector3(0.05, H2 + 2.0, -0.98), 0.07, 0.045, BARK_BROWN, "wood", 7, false)
	for g: Array in [[0.0, 1.3, 0.95], [-0.6, 1.5, 0.8], [0.6, 1.45, 0.8], [-0.35, 1.95, 0.8], [0.45, 2.0, 0.75], [0.0, 2.35, 0.7], [-0.9, 1.9, 0.45], [0.95, 2.05, 0.45]]:
		_bush(_xf * Vector3(g[0], H2 + g[1] - 0.35, -0.98), g[2])
	_turned("trim", Vector3(4.4, H2, -1.0), [[0.2, 0.0], [0.32, 0.26], [0.34, 0.3], [0.0, 0.28]], 12, Color("8b8a84"))
	_bush(_xf * Vector3(4.4, H2 + 0.25, -1.0), 0.75)
	for x: float in [-6.25, -2.7, 2.7, 6.25]:
		_tall_column(x, absf(x) > 3.0)
	# ----- mái: tấm bằng dày loang mốc, khối giữa vươn ra trước, phía sau là mái ngói xám bốn dốc -----
	_flat_eave(-w - 1.2, w + 1.2, -d - 1.2, WING + 1.2, HE, 0.46)
	_flat_eave(-CX - 0.8, CX + 0.8, -4.0, 1.15, HE, 0.46)
	_hip_roof("roof", -w - 0.5, w + 0.5, -d - 0.5, WING + 0.5, HE + 0.46, 2.25, Color("6c6d70"))
	for x: float in [-3.6, 0.0, 3.6]: # đèn ốp trần tròn
		_turned("bulb", Vector3(x, HE - 0.05, -1.8), [[0.0, 0.0], [0.11, 0.015], [0.13, 0.05]], 14, Color("e9dfc4"))
	_turned("bulb", Vector3(0, H2 - 0.55, -2.4), [[0.0, 0.0], [0.11, 0.015], [0.13, 0.05]], 14, Color("e9dfc4"))
	_light(Vector3(0, H2 - 0.8, -2.4), 9.0)
	_light(Vector3(-4.6, HE - 0.4, -1.4), 11.0)
	_light(Vector3(4.6, HE - 0.4, -1.4), 11.0)
	# ----- bậc đá, hai chậu cây lớn -----
	const N := 5
	for k in N:
		var y := HF * (N - k) / N
		_box3("granite", Vector3(-2.94, -0.3, 0.36), Vector3(2.94, y, 0.36 + 0.34 * (k + 1)), Color("7d7f82"))
		_box3("trim", Vector3(-2.94, y - 0.045, 0.36 + 0.34 * (k + 1) - 0.02), Vector3(2.94, y + 0.004, 0.36 + 0.34 * (k + 1) + 0.03), Color("97999b"))
	_solid(Vector3(-2.94, 0, 0.36 + 0.34 * N), Vector3(2.94, 0, 0.36 + 0.34 * N), Vector3(2.94, HF, 0.36), Vector3(-2.94, HF, 0.36))
	_great_pot(-4.75, 2.45, true)
	_great_pot(4.75, 2.45, false)
	# ----- hông và mặt sau -----
	for s: float in [-1.0, 1.0]:
		var keep := _turn_to(s, w * 2.0, d - WING)
		_xf = _xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0))
		for k in 3:
			var x := lerpf(-d * 0.5 + 0.6, d * 0.5 - 0.6, (k + 0.5) / 3.0)
			_trio(x, 5.45, -0.2, 2.05)
			_box3("trim", Vector3(x - 1.3, 0.62, 0), Vector3(x + 1.3, 3.82, 0.07), PURE)
			_box3("trim", Vector3(x - 1.4, 3.82, 0), Vector3(x + 1.4, 3.96, 0.24), PURE)
			_trio(x, 1.42, 0.12, 2.1)
		_box3("brick", Vector3(-d * 0.5 + 1.2, -0.4, 0), Vector3(d * 0.5 - 1.2, 0.5, 0.1), Color("80483c"))
		_xf = keep
	var keep2 := _turn_to(0.0, w * 2.0, d)
	for k in 9:
		var x := lerpf(-w + 0.6, w - 0.6, (k + 0.5) / 9.0)
		if k == 4:
			_box3("trim", Vector3(-1.1, -0.1, 0), Vector3(1.1, 3.4, 0.05), PURE)
			_door3s(0.0, 0.3, 1.8, 2.4, 0.05, Color("f4f4f0"))
			_box3("granite", Vector3(-1.6, -0.3, 0), Vector3(1.6, 0.3, 1.4), Color("a9a59b"), true)
			_pane(0.0, 5.45, 1.6, 1.9, -0.2, 1.0, 2, Color("fafaf7"))
			continue
		_pane(x, 1.5, 1.7, 1.9, 0.02, 1.0, 2, Color("fafaf7"))
		_pane(x, 5.45, 1.7, 1.9, -0.2, 1.0, 2, Color("fafaf7"))
	for x: float in [-9.0, -3.4, 5.2, 11.4]:
		_aircon(Vector3(x, 4.1, 0.0))
	_box3("steel", Vector3(3.2, HE + 1.2, -4.6), Vector3(4.4, HE + 2.6, -3.4), Color("c9cdce")) # bồn nước inox trên mái (chấm trắng ở ảnh vệ tinh)
	_xf = keep2


# ---------- sân ----------

func _globe_lamp(p: Vector2, lit := true, h := 2.75) -> void:
	_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p)))
	_turned("trim", Vector3.ZERO, [[0.20, -0.1], [0.20, 0.10], [0.15, 0.16], [0.16, 0.42], [0.11, 0.5], [0.07, 0.6], [0.055, 1.2], [0.075, 1.24], [0.05, 1.3], [0.042, h - 0.16], [0.09, h - 0.06], [0.09, h]], 10, LAMP_GREEN)
	_turned("bulb", Vector3(0, h, 0), [[0.07, 0.0], [0.16, 0.05], [0.21, 0.17], [0.21, 0.24], [0.15, 0.36], [0.0, 0.41]], 12, Color("f4efe4"))
	_post_hit(Vector3.ZERO, 0.16, h)
	if lit:
		_light(Vector3(0, h + 0.1, 0), 11.0)


## Ghế đá giả thân cây: chân gốc cây trắng đen, mặt và lưng giả gỗ nâu đỏ.
func _log_bench(p: Vector2, face: Vector2) -> void:
	_facing(p, face)
	for x: float in [-0.48, 0.48]:
		for z: float in [-0.16, 0.2]:
			_tube(Vector3(x, -0.05, z), Vector3(x * 0.96, 0.4, z), 0.085, 0.06, Color("d8d4c8"), "wood", 7)
			_box3("wood", Vector3(x - 0.09, 0.12, z - 0.02), Vector3(x + 0.09, 0.2, z + 0.02), Color("2f2a26"))
		_tube(Vector3(x, 0.36, -0.2), Vector3(x * 0.96, 0.8, -0.3), 0.06, 0.05, Color("d8d4c8"), "wood", 7)
	_box3("wood", Vector3(-0.68, 0.4, -0.2), Vector3(0.68, 0.47, 0.28), Color("a5695a"), true)
	for k in 5:
		var h := [0.86, 0.94, 0.9, 0.97, 0.88][k] as float
		_box3("wood", Vector3(-0.62 + 0.25 * k, 0.56, -0.33), Vector3(-0.39 + 0.25 * k, h, -0.26), Color("a5695a").lightened(0.05 * (k % 2)))


func _bowl(p: Vector2, r: float, h: float, col: Color, plant: float) -> void:
	_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p)))
	_turned("trim", Vector3.ZERO, [[r * 0.55, 0.0], [r * 0.6, h * 0.1], [r * 0.85, h * 0.6], [r, h * 0.92], [r * 1.05, h], [r * 0.86, h], [r * 0.84, h * 0.88]], 14, col)
	_turned("soil", Vector3.ZERO, [[r * 0.86, h * 0.86], [0.0, h * 0.9]], 12, Color("4a3829"))
	_bush(Vector3(p.x, _h(p) + h * 0.8, p.y), plant)
	_post_hit(Vector3.ZERO, r * 0.8, h)


func _tree_box(x: float, z: float) -> void:
	_hq()
	for g: Array in [[-0.85, 0.85, 0.67, 0.85], [-0.85, 0.85, -0.85, -0.67], [-0.85, -0.67, -0.67, 0.67], [0.67, 0.85, -0.67, 0.67]]:
		_box3("slab", Vector3(x + g[0], -0.2, z + g[2]), Vector3(x + g[1], 0.24, z + g[3]), Color("9c988c"), true)
	_box3("soil", Vector3(x - 0.67, -0.1, z - 0.67), Vector3(x + 0.67, 0.1, z + 0.67), Color("4a3829"))
	_palm_at.append([_hq_g(x, z), 1.05])


func _edge_kerbs() -> void:
	_xf = Transform3D.IDENTITY
	for run: Array in site.hq.kerbs:
		for i in run.size() - 1:
			var a := Vector3(run[i][0], run[i][2], -run[i][1])
			var b := Vector3(run[i + 1][0], run[i + 1][2], -run[i + 1][1])
			if a.distance_to(b) > 4.0 or a.distance_to(b) < 0.02:
				continue
			var n := (b - a).cross(Vector3.UP).normalized() * 0.08
			var h := Vector3.UP * 0.16
			var dn := Vector3.UP * -0.25
			_quad("ramp", a - n + h, b - n + h, b + n + h, a + n + h, Vector3.UP, Color("a5a196"))
			_quad("ramp", a - n + dn, b - n + dn, b - n + h, a - n + h, -n.normalized(), Color("8f8b80"))
			_quad("ramp", a + n + dn, b + n + dn, b + n + h, a + n + h, n.normalized(), Color("8f8b80"))
			_solid(a + dn, b + dn, b + h, a + h)


## Cây bụi lớn tán sát đất (long não, trang vàng...): nhiều cụm lá xếp thành khối tròn cao `h`, bán kính `r`.
func _round_tree(p: Vector2, h: float, r: float) -> void:
	var c := _v(p, _h(p))
	_xf = Transform3D.IDENTITY
	_tube(c - Vector3.UP * 0.2, c + Vector3.UP * h * 0.6, 0.12, 0.06, BARK_BROWN, "wood", 7, false)
	_post_hit(c, 0.25, 2.0)
	var rows := maxi(2, int(h / 0.95))
	for j in rows:
		var f := (j + 0.5) / rows
		var w := r * sqrt(maxf(1.0 - pow(f * 1.7 - 0.75, 2.0) * 0.82, 0.05))
		var n := maxi(3, int(w * 4.2))
		for k in n:
			var a := TAU * k / n + j * 0.8
			_bush(c + Vector3(cos(a) * w * 0.72, f * h - 0.35, sin(a) * w * 0.72), _rng.randf_range(1.15, 1.5) * clampf(r * 0.62, 0.7, 1.25))
	_bush(c + Vector3.UP * (h - 0.75), 1.1)


## Dải bụi rậm theo đoạn thẳng trong khung trụ sở.
func _thicket(x0: float, z0: float, x1: float, z1: float, size: float, gap := 0.8) -> void:
	var a := Vector2(x0, z0)
	var b := Vector2(x1, z1)
	for k in int(a.distance_to(b) / gap) + 1:
		var q := a.lerp(b, minf((k + _rng.randf() * 0.5) * gap / a.distance_to(b), 1.0))
		var p := _hq_g(q.x + _rng.randf_range(-0.25, 0.25), q.y + _rng.randf_range(-0.25, 0.25))
		_bush(_v(p, _h(p) - 0.1), size * _rng.randf_range(0.8, 1.25))


func _hedges() -> void:
	for q: Array in [[-6.3, 18.6, 4.4, 1.5], [-5.9, 23.6, 4.0, 1.5], [-6.4, 28.8, 4.6, 1.7], [6.7, 19.4, 4.4, 1.5], [6.4, 24.4, 3.9, 1.5], [7.0, 29.4, 4.7, 1.7], [9.2, 42.4, 3.6, 1.5], [9.4, 38.4, 4.0, 1.6], [-0.6, 38.1, 4.0, 1.2], [-7.4, 39.4, 2.6, 1.2], [-6.4, 46.0, 4.4, 1.9], [-30.2, 4.6, 3.4, 1.6], [-30.6, 8.0, 3.9, 1.7], [-30.2, 11.6, 3.3, 1.6], [-29.6, 15.0, 3.7, 1.7]]:
		_round_tree(_hq_g(q[0], q[1]), q[2], q[3])
	for q: Array in [[-6345.4, 7363.4, 4.6, 2.1], [-6340.0, 7361.4, 3.6, 1.6], [-6333.4, 7351.2, 2.4, 1.2], [-6276.0, 7364.6, 1.7, 0.9], [-6271.4, 7369.6, 1.7, 0.9], [-6282.6, 7359.0, 1.6, 0.8]]:
		_round_tree(_g(q), q[2], q[3])
	_thicket(-27.6, 5.0, -27.6, 14.4, 1.9, 0.9)
	_thicket(-27.0, 14.8, -4.6, 14.4, 1.35)
	_thicket(-28.6, 8.0, -28.6, 15.6, 2.2, 1.2)
	_thicket(-25.0, 16.2, -9.0, 16.0, 1.7, 1.1)
	_thicket(6.0, 11.9, 27.0, 11.6, 1.25)
	_thicket(12.0, 13.4, 33.0, 12.2, 1.7, 1.1)
	_thicket(28.4, 2.2, 33.0, 2.0, 1.4)
	_thicket(27.6, -20.0, 27.6, 1.0, 1.3)


func _yard() -> void:
	_hedges()
	_edge_kerbs()
	_hq()
	for g: Array in [[-15.4, -3.3], [3.9, 17.2]]: # vạch trắng dọc sân
		_quad("paint", Vector3(g[0], 0.07, 4.35), Vector3(g[1], 0.07, 4.35), Vector3(g[1], 0.07, 4.53), Vector3(g[0], 0.07, 4.53), Vector3.UP, Color("e3e2da"))
	for q: Array in [[9.4, 9.9, 1], [20.6, 9.75, 1], [31.4, 8.75, 1], [-11.4, 12.9, 1], [-22.6, 13.1, 1], [30.6, 3.8, 0]]:
		_globe_lamp(_hq_g(q[0], q[1]), q[2] == 1)
	var out: Vector2 = (_hq_g(0, 1) - _hq_g(0, 0)).normalized()
	for q: Array in [[7.0, 9.3, -1.0], [16.0, 9.2, -1.0], [-7.4, 11.7, -1.0], [-18.6, 12.8, -1.0], [22.2, 3.0, 1.0]]:
		_log_bench(_hq_g(q[0], q[1]), out * q[2])
	for q: Array in [[-14.4, 2.2], [14.4, 2.2], [19.2, 2.4]]:
		_tree_box(q[0], q[1])
	_bowl(_hq_g(-12.2, 2.4), 0.62, 0.62, POT_RED, 0.8)
	_bowl(_hq_g(12.0, 2.4), 0.62, 0.62, POT_RED, 0.8)
	for q: Array in [[-13.4, 3.7, 0.28], [-11.0, 3.5, 0.32], [-10.2, 3.2, 0.26], [11.0, 3.4, 0.3], [9.9, 3.3, 0.26], [-9.4, 1.9, 0.3], [9.4, 1.9, 0.3]]:
		_bowl(_hq_g(q[0], q[1]), q[2], 0.42, Color("dcd9cf"), 0.62)
	# biển nhỏ màu cam cạnh bồn cây phía hội trường
	_facing(_hq_g(24.6, 3.2), out)
	_box3("slab", Vector3(-0.32, 0, -0.08), Vector3(0.32, 0.72, 0.08), Color("d9c9a6"), true)
	for k in 3:
		_box3("plain", Vector3(-0.2, 0.22 + 0.15 * k, 0.082), Vector3(0.2, 0.28 + 0.15 * k, 0.088), Color("b4552f"))
	_xf = Transform3D.IDENTITY


# ---------- hội trường ----------

## Hai lớp mái bằng chồng nhau, giữa thụt vào, mái tôn xám xanh bốn dốc trên cùng; chân ốp đá hộc; bậc rộng ở đầu hồi đông bắc.
func _assembly_hall() -> void:
	var e := _at_house("h1")
	var w: float = e.w * 0.5
	var d: float = e.d
	const F := 1.05
	const H := 6.1
	var x1 := w - 1.3
	var z0 := -d + 1.3
	const Z1 := -2.6
	var white := Color("efeee8")
	_box3("wall", Vector3(-x1, -0.6, z0), Vector3(x1, H, Z1), white, true)
	_box3("stonework", Vector3(-x1 - 0.12, -0.8, z0 - 0.12), Vector3(x1 + 0.12, F, Z1 + 0.1), Color("8d8a84"))
	_box3("granite", Vector3(-x1, -0.6, Z1), Vector3(x1, F, -0.3), Color("a7a39a"), true)
	# bậc rộng
	const N := 7
	for k in N:
		var y := F * (N - k) / N
		_box3("granite", Vector3(-5.4, -0.4, -0.3), Vector3(5.4, y, -0.3 + 0.32 * (k + 1)), Color("9f9d97").lightened(0.03 * (k % 2)))
	_solid(Vector3(-5.4, 0, -0.3 + 0.32 * N), Vector3(5.4, 0, -0.3 + 0.32 * N), Vector3(5.4, F, -0.3), Vector3(-5.4, F, -0.3))
	for s: float in [-1.0, 1.0]:
		_box3("stonework", Vector3(minf(5.4 * s, 6.0 * s), -0.6, -0.3), Vector3(maxf(5.4 * s, 6.0 * s), F + 0.1, 2.1), Color("8d8a84"), true)
		_box3("stonework", Vector3(minf(6.0 * s, x1 * s), -0.6, -0.4), Vector3(maxf(6.0 * s, x1 * s), F, 0.0), Color("8d8a84"), true)
	# mái: hai tầng diềm bê tông
	var grey := Color("98948a")
	_flat_eave(-w, w, -d, 0.0, H, 0.34, grey)
	_box3("wall", Vector3(-x1 - 0.2, H + 0.34, z0 - 0.2), Vector3(x1 + 0.2, H + 1.05, -1.1), Color("e6ddd0"))
	_flat_eave(-w + 0.15, w - 0.15, -d + 0.15, -0.15, H + 1.05, 0.62, grey)
	_hip_roof("sheet", -w + 3.0, w - 3.0, -d + 4.2, -4.2, H + 1.67, 2.1, Color("a9b8ae"))
	for z: float in [-4.2 - (w - 3.0), -d + 4.2 + (w - 3.0)]:
		_turned("trim", Vector3(0, H + 3.7, z), [[0.12, 0.0], [0.16, 0.1], [0.05, 0.22], [0.03, 0.5], [0.0, 0.62]], 8, Color("7f8c86"))
	_box3("plain", Vector3(-1.8, H + 0.34, -0.14), Vector3(1.8, H + 0.86, -0.07), Color("24479a"))
	_label("HỘI TRƯỜNG", Vector3(0, H + 0.61, -0.04), Vector3.BACK, 0.34, 3.2, Color.WHITE, 90.0, 4)
	# mặt trước: bốn trụ vuông, ba bộ cửa kính
	for x: float in [-7.6, -4.0, 4.0, 7.6]:
		_box3("wall", Vector3(x - 0.32, F, -0.95), Vector3(x + 0.32, H, -0.35), white)
		_post_hit(Vector3(x, F, -0.65), 0.32, 4.0)
	for x: float in [-3.4, 0.0, 3.4]:
		_box3("trim", Vector3(x - 1.35, F, Z1), Vector3(x + 1.35, F + 3.4, Z1 + 0.05), PURE)
		_door3s(x, F, 2.3, 2.5, Z1 + 0.05, Color("7a4a2d"))
		_box3("glass", Vector3(x - 1.15, F + 2.62, Z1 + 0.05), Vector3(x + 1.15, F + 3.25, Z1 + 0.09), Color("33434a"))
	for x: float in [-6.6, 6.6]:
		_pane(x, F + 0.9, 1.6, 2.2, Z1, 1.0, 2, Color("fafaf7"))
	# hai hông: sườn tường trắng nhô, giữa là cửa kính cao
	for s: float in [-1.0, 1.0]:
		var keep := _turn_to(s, x1 * 2.0, d)
		var a := -(d * 0.5) + 1.4 if s > 0 else -(d * 0.5) + 2.7
		var L := d - 4.1
		for k in 8:
			var x := a + L * k / 7.0
			_box3("wall", Vector3(x - 0.2, F, 0), Vector3(x + 0.2, H, 0.75), white)
			_post_hit(Vector3(x, 0, 0.4), 0.2, 3.0)
			if k in [0, 6]:
				_pane(x + L / 14.0, F + 1.2, 0.9, 1.6, 0.0, 1.0, 1, Color("fafaf7"))
			elif k < 7:
				var m := x + L / 14.0
				_box3("glass", Vector3(m - 1.45, F + 0.9, 0), Vector3(m + 1.45, H - 0.5, 0.05), Color("2c3a40"))
				for q in 4:
					_box3("trim", Vector3(m - 1.45 + 2.9 * q / 3.0 - 0.04, F + 0.9, 0.02), Vector3(m - 1.45 + 2.9 * q / 3.0 + 0.04, H - 0.5, 0.09), PURE)
				for y: float in [F + 0.9, F + 2.4, H - 0.54]:
					_box3("trim", Vector3(m - 1.49, y - 0.04, 0.02), Vector3(m + 1.49, y + 0.04, 0.09), PURE)
		_xf = keep
	var keep2 := _turn_to(0.0, x1 * 2.0, d - 1.3)
	for x: float in [-5.4, 0.0, 5.4]:
		_pane(x, F + 1.4, 1.8, 1.8, 0.0, 1.0, 2, Color("fafaf7"))
	_door3s(2.8, 0.3, 1.0, 2.1, 0.0, Color("7a4a2d"))
	_xf = keep2
	for x: float in [-5.5, 0.0, 5.5]:
		_light(Vector3(x, H - 0.5, -1.4), 11.0)
	# bụi cây cắt tròn sẫm màu ở góc sân, bồn đất hông nhà
	var c := _hq_g(37.6, 3.2)
	_xf = Transform3D(Basis.IDENTITY, _v(c, _h(c)))
	for k in 16:
		var a := TAU * k / 8.0 + (0.4 if k > 7 else 0.0)
		_bush(_v(c, _h(c) + (0.1 if k < 8 else 0.75)) + Vector3(cos(a), 0, sin(a)) * (0.8 if k < 8 else 0.5), 1.0)
	_bush(_v(c, _h(c) + 1.2), 1.0)


# ---------- vườn tròn, nhà vườn ----------

## Nhà vườn một tầng: hai gian nhô có cửa kính ô trắng và hiên lan can con tiện, giữa là sảnh lùi; mái ngói bốn dốc nhiều chóp, đầu hồi nhỏ trắng.
func _villa(id: String, roof: Color, wall := Color("f1e4de"), title := "") -> void:
	var e := _at_house(id)
	var w: float = e.w * 0.5
	var d: float = e.d
	const F := 0.55
	const H := 3.45
	var bay := clampf(w * 0.52, 2.4, 4.6) # bề rộng gian nhô
	var inner := w - bay
	const TER := 1.3 # hiên trước gian nhô
	var low := minf(_lie(-w, 0.0), minf(_lie(w, 0.0), minf(_lie(-w, -d), _lie(w, -d)))) - 0.5
	_box3("wall", Vector3(-w, minf(low, -0.4), -d), Vector3(w, H, -2.3 - TER), wall, true)
	_box3("brick", Vector3(-w - 0.05, low, -d - 0.05), Vector3(w + 0.05, F - 0.06, 0.0), Color("80503f"), true)
	_box3("tile", Vector3(-w, F - 0.06, -2.4 - TER), Vector3(w, F, 0.02), Color("a86a52"))
	for s: float in [-1.0, 1.0]:
		var a := minf(inner * s, w * s)
		var b := maxf(inner * s, w * s)
		var m := (a + b) * 0.5
		_box3("wall", Vector3(a, F, -2.4 - TER), Vector3(b, H, -TER), wall.lightened(0.3), true)
		for x: float in [a + 0.02, b - 0.02]: # trụ góc trắng, đèn lồng đen
			_box3("trim", Vector3(x - 0.24, F, -TER - 0.2), Vector3(x + 0.24, H - 0.25, -TER + 0.14), PURE)
			_box3("trim", Vector3(x - 0.3, H - 0.75, -TER - 0.22), Vector3(x + 0.3, H - 0.65, -TER + 0.2), PURE)
			_box3("bulb", Vector3(x - 0.05, F + 2.0, -TER + 0.16), Vector3(x + 0.05, F + 2.2, -TER + 0.26), Color("ffe7b0"))
			_box3("steel", Vector3(x - 0.07, F + 2.2, -TER + 0.14), Vector3(x + 0.07, F + 2.24, -TER + 0.28), Color("2a2622"))
		# cửa kính ô trắng ba phần
		var gw := bay - 0.95
		_box3("glass", Vector3(m - gw * 0.5, F, -TER), Vector3(m + gw * 0.5, F + 2.35, -TER + 0.03), Color("3b474c"))
		for k in 5:
			var x := m - gw * 0.5 + gw * k / 4.0
			_box3("trim", Vector3(x - 0.045, F, -TER + 0.01), Vector3(x + 0.045, F + 2.35, -TER + 0.07), PURE)
		for y: float in [F + 0.04, F + 0.75, F + 1.45, F + 1.8, F + 2.33]:
			_box3("trim", Vector3(m - gw * 0.5, y - 0.035, -TER + 0.01), Vector3(m + gw * 0.5, y + 0.035, -TER + 0.065), PURE)
		# hiên có lan can con tiện
		_baluster(a, b, F, -0.08, PURE, 0.72)
		var keep := _xf
		_xf = keep * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(b if s > 0 else a, 0, -TER * 0.5))
		_baluster(-TER * 0.5, TER * 0.5, F, 0.0, PURE, 0.72)
		_xf = keep
		for x: float in [a + 0.16, b - 0.16]:
			_box3("trim", Vector3(x - 0.16, F, -0.26), Vector3(x + 0.16, F + 0.85, 0.06), PURE)
		_bush(_xf * Vector3(m, low * 0.0 + _lie(m, 0.7), 0.7), 0.7)
		# hông
		keep = _turn_to(s, w * 2.0, d + 2.3 + TER)
		for k in 2:
			_pane(lerpf(-(d - 4.0) * 0.5, (d - 4.0) * 0.5, (k + 0.5) / 2.0), F + 0.75, 1.25, 1.45, 0.0, 1.0, 2, Color("fafaf7"))
		_xf = keep
	# sảnh giữa
	var iw := inner
	for x: float in [-iw * 0.5, iw * 0.5]:
		_door3s(x, F, minf(1.15, iw * 0.7), 2.3, -2.3 - TER, Color("f4f4f0"))
	for x: float in ([-0.0] if iw < 2.0 else [-iw + 0.9, iw - 0.9]):
		_box3("trim", Vector3(x - 0.26, F, -0.62), Vector3(x + 0.26, H - 0.15, -0.1), PURE)
		_box3("trim", Vector3(x - 0.34, H - 0.42, -0.7), Vector3(x + 0.34, H - 0.3, -0.02), PURE)
		_post_hit(Vector3(x, F, -0.36), 0.26, 2.6)
	const N := 3
	var foot := _lie(0.0, 1.1)
	for k in N:
		_box3("tile", Vector3(-iw + 0.2, foot - 0.4, 0.0), Vector3(iw - 0.2, lerpf(F, foot, float(k + 1) / (N + 1)), 0.34 * (k + 1)), Color("a86a52"))
	_solid(Vector3(-iw + 0.2, foot, 0.34 * N + 0.2), Vector3(iw - 0.2, foot, 0.34 * N + 0.2), Vector3(iw - 0.2, F, -0.02), Vector3(-iw + 0.2, F, -0.02))
	var back := _turn_to(0.0, w * 2.0, d)
	for k in maxi(2, int(w / 1.9)):
		_pane(lerpf(-w, w, (k + 0.5) / maxi(2, int(w / 1.9))), F + 0.75, 1.2, 1.4, 0.0, 1.0, 2, Color("fafaf7"))
	_xf = back
	# mái
	var over := 0.62
	_box3("trim", Vector3(-w - over, H - 0.1, -d - over), Vector3(w + over, H + 0.02, 0.35), PURE)
	var side := minf((d + 0.35 + over) * 0.5, bay)
	_hip_roof("roof", -w - over, w + over, -d - over, 0.35, H + 0.02, side * 0.62, roof, PURE)
	_hip_roof("roof", -iw - 0.6, iw + 0.6, -minf(d + over, (iw + 0.6) * 2.0 + 1.0), 0.62, H + 0.03, (iw + 0.6) * 0.74, roof.lightened(0.03), PURE)
	var apex := Vector3(0, H + 0.03 + (iw + 0.6) * 0.74, (0.62 - minf(d + over, (iw + 0.6) * 2.0 + 1.0)) * 0.5)
	_turned("trim", apex + Vector3.UP * -0.05, [[0.13, 0.0], [0.17, 0.12], [0.06, 0.24], [0.07, 0.34], [0.02, 0.44], [0.0, 0.72]], 8, roof.darkened(0.25))
	for s: float in [-1.0, 1.0]: # đầu hồi nhỏ trắng, lam đen
		var gx := s * (w - bay * 0.5)
		var gz := -0.55
		var gy := H + 0.02 + 0.9 * 0.62 - 0.05
		var g := minf(bay * 0.36, 1.15)
		_tri("trim", Vector3(gx - g, gy, gz + 0.02), Vector3(gx + g, gy, gz + 0.02), Vector3(gx, gy + g * 0.68, gz + 0.02), Vector3.BACK, PURE)
		_tri("plain", Vector3(gx - g * 0.7, gy + 0.08, gz + 0.035), Vector3(gx + g * 0.7, gy + 0.08, gz + 0.035), Vector3(gx, gy + g * 0.52, gz + 0.035), Vector3.BACK, Color("2b2a2c"))
		for f: float in [-1.0, 1.0]:
			_quad("roof", Vector3(gx + f * (g + 0.12), gy - 0.06, gz + 0.12), Vector3(gx, gy + g * 0.68 + 0.05, gz + 0.12), Vector3(gx, gy + g * 0.68 + 0.05, gz - 1.6), Vector3(gx + f * (g + 0.12), gy - 0.06, gz - 0.2), Vector3(f * 0.6, 0.8, 0).normalized(), roof)
			_rod3("trim", Vector3(gx + f * (g + 0.1), gy - 0.05, gz + 0.06), Vector3(gx, gy + g * 0.68, gz + 0.06), 0.13, PURE)
	if title != "":
		_box3("plain", Vector3(-iw + 0.3, H - 0.62, 0.36), Vector3(iw - 0.3, H - 0.08, 0.42), Color("1f6a3a"))
		_label(title, Vector3(0, H - 0.35, 0.44), Vector3.BACK, 0.26, iw * 2.0 - 0.9, Color("fff6dc"), 70.0, 3)
	_light(Vector3(0, H - 0.5, -1.6), 9.0)


## Cọ quạt lùn lá vàng xanh ven lối gạch.
func _fan_palm(p: Vector2, k: float) -> void:
	_xf = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * k), _v(p, _h(p)))
	_tube(Vector3(0, -0.1, 0), Vector3(0, 0.35, 0), 0.12, 0.09, Color("6d5844"), "wood", 7)
	for m in 11:
		var a := TAU * m / 11.0
		var tilt := 0.35 + 0.5 * float((m * 5) % 3) / 2.0
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x)
		var up := (o * cos(tilt) + Vector3.UP * sin(tilt)).normalized()
		var b := Vector3(0, 0.3, 0) + up * 0.5
		_rod3("plain", Vector3(0, 0.3, 0), b, 0.022, Color("7f9440"))
		var n := side.cross(up).normalized()
		var col := Color("b0a234") if m % 3 == 0 else Color("6d8c36")
		for q in 13: # phiến quạt xẻ
			var f := lerpf(-1.5, 1.5, q / 12.0)
			var dir := (up * cos(f) + side * sin(f)).normalized()
			var t := b + dir * (0.62 - 0.1 * absf(f)) - Vector3.UP * 0.10 * absf(f)
			var s := n.cross(dir).normalized() * 0.04
			for g: float in [-1.0, 1.0]:
				_quad("plain", b, b.lerp(t, 0.55) - s, t, b.lerp(t, 0.55) + s, n * g, col.darkened(0.08 * (q % 2)))


## Bụi cỏ cao (sả, cỏ tranh) lá cong: vệ cổng và vườn tròn để cỏ mọc cao.
func _tall_grass(p: Vector2, h: float, n := 22) -> void:
	_xf = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), _v(p, _h(p)))
	for m in n:
		var a := TAU * m / n + _rng.randf_range(-0.2, 0.2)
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x) * 0.021
		var b := o * _rng.randf_range(0.03, 0.22)
		var g := h * _rng.randf_range(0.7, 1.1)
		var q := b + o * 0.22 * g + Vector3.UP * g * 0.70
		var t := b + o * _rng.randf_range(0.5, 0.95) * g + Vector3.UP * g * _rng.randf_range(0.45, 0.95)
		var col := Color("4f7a30").lerp(Color("8aa348"), _rng.randf() * 0.7)
		for s: float in [-1.0, 1.0]:
			_quad("plain", b - side, b + side, q + side, q - side, (o * s + Vector3.UP * 0.6).normalized(), col.darkened(0.18))
			_tri("plain", q - side, q + side, t, (o * 0.4 * s + Vector3.UP).normalized(), col)


func _grass_patch(ring: Array, count: int, h: float) -> void:
	var poly := PackedVector2Array()
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for q: Array in ring:
		var p := _g(q)
		poly.append(p)
		lo = lo.min(p)
		hi = hi.max(p)
	var left := count
	for k in count * 8:
		var p := Vector2(_rng.randf_range(lo.x, hi.x), _rng.randf_range(lo.y, hi.y))
		if Geometry2D.is_point_in_polygon(p, poly):
			_tall_grass(p, h * _rng.randf_range(0.7, 1.2))
			left -= 1
			if left <= 0:
				break


func _round_garden() -> void:
	_villa("h7", TILE_GREY)
	_villa("h8", TILE_RED)
	_villa("h9", TILE_GREY)
	_villa("h13", TILE_GREY)
	_villa("h14", TILE_GREY)
	for q: Array in [[-6341.6, 7349.4, 1.1], [-6338.2, 7355.6, 1.0], [-6331.6, 7356.6, 1.2], [-6328.4, 7365.4, 1.0], [-6344.6, 7356.2, 1.15], [-6317.0, 7361.4, 1.0], [-6315.6, 7365.8, 1.1], [-6343.8, 7342.0, 1.05], [-6337.0, 7336.4, 1.1], [-6326.0, 7330.6, 1.0], [-6315.0, 7337.0, 1.1], [-6349.6, 7349.4, 1.0], [-6312.2, 7354.4, 1.0], [-6349.4, 7339.6, 1.1]]:
		_fan_palm(_g(q), q[2] * 0.85)
	for q: Array in [[-6337.4, 7351.4], [-6316.4, 7364.4], [-6312.2, 7333.4], [-6341.2, 7332.6], [-6350.4, 7355.6]]:
		_globe_lamp(_g(q), true)
	_grass_patch([[-6344.0, 7349.6], [-6338.0, 7350.6], [-6332.0, 7353.4], [-6327.4, 7358.4], [-6324.0, 7361.6], [-6322.0, 7352.0], [-6334.0, 7343.0], [-6343.4, 7343.0]], 90, 1.25)
	_grass_patch([[-6349.6, 7356.0], [-6342.0, 7355.6], [-6336.0, 7358.0], [-6331.0, 7363.0], [-6328.6, 7367.4], [-6338.0, 7367.4], [-6352.0, 7362.0]], 110, 1.35)
	_grass_patch([[-6322.0, 7333.0], [-6312.0, 7339.4], [-6310.6, 7351.0], [-6315.4, 7358.6], [-6321.0, 7360.0]], 50, 1.0)
	var c := _g([-6329.6, 7352.8])
	_log_bench(c, Vector2(0.2, -1.0))
	_log_bench(_g([-6331.0, 7331.4]), Vector2(0.0, -1.0))
	_xf = Transform3D.IDENTITY


# ---------- nhà phía sau, nhà để xe ----------

## Nhà để xe khung thép mở, mái tôn một dốc.
func _carport(id: String, roof: Color, bikes: int) -> void:
	var e := _at_house(id)
	var w: float = e.w * 0.5
	var d: float = e.d
	_box3("slab", Vector3(-w, -0.9, -d), Vector3(w, 0.07, 0), Color("98948a"), true)
	var n := maxi(2, int(e.w / 3.2) + 1)
	for k in n:
		var x := lerpf(-w + 0.15, w - 0.15, float(k) / (n - 1))
		for q: Array in [[-0.2, 2.45], [-d + 0.2, 2.95]]:
			_tube(Vector3(x, 0, q[0]), Vector3(x, q[1], q[0]), 0.05, 0.05, Color("7d8486"), "steel", 7)
			_post_hit(Vector3(x, 0, q[0]), 0.07, 2.3)
		_rod3("steel", Vector3(x, 2.44, 0.4), Vector3(x, 2.98, -d - 0.3), 0.08, Color("7d8486"))
	for k in 5:
		var f := k / 4.0
		_rod3("steel", Vector3(-w - 0.2, lerpf(2.5, 3.04, f), lerpf(0.4, -d - 0.3, f)), Vector3(w + 0.2, lerpf(2.5, 3.04, f), lerpf(0.4, -d - 0.3, f)), 0.05, Color("7d8486"))
	_quad("sheet", Vector3(-w - 0.3, 2.54, 0.5), Vector3(w + 0.3, 2.54, 0.5), Vector3(w + 0.3, 3.1, -d - 0.4), Vector3(-w - 0.3, 3.1, -d - 0.4), Vector3(0, 1, 0.1).normalized(), roof)
	_quad("plain", Vector3(-w - 0.3, 2.52, 0.5), Vector3(w + 0.3, 2.52, 0.5), Vector3(w + 0.3, 3.08, -d - 0.4), Vector3(-w - 0.3, 3.08, -d - 0.4), Vector3.DOWN, Color("8f938d"))
	var frame := _xf
	for k in bikes:
		_bike_at.append(Transform3D(frame.basis * Basis(Vector3.UP, _rng.randf_range(-0.1, 0.1)), frame * Vector3(-w + 1.0 + 0.8 * k, 0.07, -d * 0.45)))
	_light(Vector3(0, 2.3, -d * 0.5), 9.0)


func _back_houses() -> void:
	_villa("h4", Color("70706f"), Color("efe6d4"))
	_villa("h5", Color("585a5e"), Color("ece6d8"), "CAT BA LANGUR CONSERVATION PROJECT")
	_villa("h6", Color("8f4238"), Color("f0e6d6"))
	_hut("h2", 3.2, Color("ecdfd0"), Color("a4433a"), "tile", "", 1.7, 0.7, 1.5)
	_hut("h11", 5.2, Color("e4e6e4"), Color("d3d8dc"), "sheet", "", 2.0, 0.8)
	_carport("h10", Color("8b98ab"), 9)
	_carport("h12", Color("4f7f8c"), 7)
	# chòi vuông mái chóp nâu, sống mái trắng (ảnh vệ tinh)
	var e := _at_house("choi_vp")
	var w: float = e.w * 0.5
	var d: float = e.d
	_box3("tile", Vector3(-w, -0.8, -d), Vector3(w, 0.18, 0), Color("a9927a"), true)
	for x: float in [-w + 0.35, w - 0.35]:
		for z: float in [-0.35, -d + 0.35]:
			_box3("trim", Vector3(x - 0.14, 0.18, z - 0.14), Vector3(x + 0.14, 2.7, z + 0.14), PURE)
			_post_hit(Vector3(x, 0.18, z), 0.14, 2.5)
	_hip_roof("roof", -w - 0.4, w + 0.4, -d - 0.4, 0.4, 2.7, 1.9, Color("5b4640"))
	var top := Vector3(0, 4.62, -d * 0.5)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_rod3("trim", Vector3(x * (w + 0.4), 2.75, -d * 0.5 + z * (d * 0.5 + 0.4)), top, 0.17, PURE)
	_turned("granite", Vector3(0, 0.18, -d * 0.5), [[0.3, 0.0], [0.12, 0.08], [0.12, 0.62], [0.62, 0.68], [0.62, 0.76], [0.0, 0.77]], 14, Color("a5a196"))
	_post_hit(Vector3(0, 0.18, -d * 0.5), 0.55, 0.76)
	for m in 4:
		var a := TAU * m / 4.0 + 0.785
		_turned("granite", Vector3(cos(a) * 1.15, 0.18, -d * 0.5 + sin(a) * 1.15), [[0.2, 0.0], [0.16, 0.2], [0.2, 0.42], [0.0, 0.43]], 10, Color("a5a196"))


# ---------- cau vua, người, đường đi thử ----------

func _plant_palms() -> void:
	for q: Array in [[-6262.6, 7324.0, 0.9], [-6243.4, 7337.0, 0.85], [-6303.0, 7327.0, 0.95], [-6309.8, 7371.4, 0.9]]:
		_palm_at.append([_g(q), q[2]])
	var list := []
	var body := StaticBody3D.new()
	body.name = "POfficePalmBody"
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = 5.0
	for q: Array in _palm_at:
		var p: Vector2 = q[0]
		var y := _h(p)
		list.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * float(q[1])), _v(p, y - 0.1)))
		var c := CollisionShape3D.new()
		c.shape = shape
		c.position = _v(p, y + 2.5)
		body.add_child(c)
	_multi("POfficePalm", _royal_palm(true), list, 80.0, 0.0, 70.0, true, PackedColorArray(), PackedColorArray(), _mats.plain)
	_multi("POfficePalmFar", _royal_palm(false), list, 80.0, 70.0, 620.0, true, PackedColorArray(), PackedColorArray(), _mats.plain)
	add_child(body)


func _staff() -> void:
	var frame := _stand(_g(site.houses.tru_so.c), Vector2(site.houses.tru_so.u[0], -float(site.houses.tru_so.u[1])), float(site.houses.tru_so.y))
	var yaw := frame.basis.get_euler().y
	var put := func(x: float, z: float, y: float, turn: float, kind: String, col: Color) -> void:
		var p := frame * Vector3(x, 0, z)
		p.y = frame.origin.y + y if y > 0.0 else _h(Vector2(p.x, p.z)) + 0.01
		Crowd.add(kind, PackedVector3Array([p]), yaw + turn, false, col)
	put.call(0.9, -2.0, HF + 0.01, PI + 0.1, "nam_so_mi", Color("a9c3e6")) # cán bộ áo sơ mi xanh ở cửa (ảnh)
	put.call(8.0, 6.6, 0.0, -1.2, "nam_so_mi", Color("4d7a55"))
	put.call(8.9, 6.1, 0.0, 1.6, "nu_tre", Color("f2f2ee"))
	put.call(-1.4, 45.6, 0.0, 0.3, "nam_so_mi", Color("35506e"))
	var a := _hq_g(28.0, 6.8)
	var b := _hq_g(7.0, 6.4)
	Crowd.add("nam_so_mi", PackedVector3Array([_v(a, _h(a) + 0.01), _v(b, _h(b) + 0.01)]), 0.0, false, Color("4d7a55"))


func _walks() -> void:
	var at := func(list: Array) -> Array:
		var out := []
		for q: Array in list:
			var p := _hq_g(q[0], q[1])
			out.append(_v(p, float(q[2]) + float(site.houses.tru_so.y) if q.size() > 2 else _h(p)))
		return out
	var low := float(site.hq.low) - float(site.hq.top)
	walk_paths.append(["Trụ sở vườn: qua cổng, lên bậc gạch, vào hiên", at.call([[5.6, 53.0], [5.6, 45.0], [3.0, 37.0], [0.3, 34.6], [0.3, 30.0, low * 10.0 / 14.0], [0.3, 24.0, low * 6.0 / 14.0], [0.3, 18.4, low * 3.0 / 14.0], [0.3, 13.0], [0.0, 3.4], [0.0, -0.4, HF], [0.0, -3.9, HF]])])
	walk_paths.append(["Trụ sở vườn: dọc hiên", at.call([[0.0, -2.0, HF], [4.6, -1.8, HF], [8.4, -1.4, HF]])])
	walk_paths.append(["Trụ sở vườn: dọc sân gạch", at.call([[-24.0, 9.6], [-9.0, 8.0], [9.0, 7.2], [26.0, 7.0], [34.0, 6.4], [38.6, 8.4]])])
	var h: Dictionary = site.houses.h1
	var f := _stand(_g(h.c), Vector2(h.u[0], -float(h.u[1])), float(h.y))
	var p := f * Vector3(0, 0, 4.6)
	p.y = _h(Vector2(p.x, p.z))
	walk_paths.append(["Hội trường vườn: lên thềm, vào hiên", [p, f * Vector3(0, 1.05, -0.8), f * Vector3(0, 1.05, -1.9), f * Vector3(5.6, 1.05, -1.9)]])
	var ring := []
	for k in range(1, site.hq.ring.size() - 8, 5):
		var q := _g(site.hq.ring[k])
		ring.append(_v(q, _h(q)))
	walk_paths.append(["Vườn tròn: đi một vòng", ring])
