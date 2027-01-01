class_name XanhAxis
extends MeshKit
## Trục trung tâm Xanh Island: đài phun lòng chảo, vườn tròn có khán đài, chòi mái nâu, sân lượn sóng, quảng trường quạt,
## lối dạo dù lá (data/xanh_axis.json, tools/xanh_axis.py). VỊ TRÍ vẽ trên ảnh Esri z18; DÁNG theo ảnh flycam công khai 06/2026.
## Tất cả ESTIMATED. TRANG TRÍ: từng cây dừa, bụi, dù, bàn ghế, quầy nhỏ, dây đèn, người đi dạo.
## Mặt nền không dựng ở đây: shaders/axis_paint.gdshaderinc tô lên đất và đường.

const KERB := Color("e4e0d6")
const BRICK_WALL := Color("987660")
const SHINGLE := Color("8e6c57")
const SLATE := Color("34373a")
const GRANITE := Color("a6a7a5")
const WARM := Color("ffd9a0")

static var _cache := {}
static var _blocks: Array[PackedVector2Array] = []
var data := {}
var night_mats: Array[ShaderMaterial] = []
var walk_paths: Array = [] # [tên, PackedVector3Array] cho tests/check_walk.gd
var _mats := {}


static func load_data() -> Dictionary:
	if _cache.is_empty() and FileAccess.file_exists("res://data/xanh_axis.json"):
		_cache = JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_axis.json"))
		for b in _cache.blocks:
			_blocks.append(_line(b))
	return _cache


## Trong mặt bằng trục trung tâm (tọa độ Godot): cây rải tự động nhường cho cây vẽ theo ảnh.
static func covers(p: Vector2) -> bool:
	load_data()
	for b in _blocks:
		if Geometry2D.is_point_in_polygon(p, b):
			return true
	return false


## Gắn ảnh mặt lát cho vật liệu đất và đường.
static func apply(mat: ShaderMaterial) -> void:
	var d := load_data()
	if d.is_empty():
		return
	mat.set_shader_parameter("axis_tex", load("res://data/xanh_axis.png"))
	mat.set_shader_parameter("axis_rect", Vector4(d.png.west, d.png.north, d.png.width, d.png.height))


## Hố lòng chảo khoét khỏi lưới đất (tâm Godot, bán kính).
static func pit() -> Vector3:
	var d := load_data()
	return Vector3(d.bowl.center[0], -float(d.bowl.center[1]), float(d.bowl.top)) if not d.is_empty() else Vector3.ZERO


static func _dir(deg: float) -> Vector2:
	return Vector2(cos(deg_to_rad(deg)), -sin(deg_to_rad(deg)))


func build(artworks: Array, pool_mat: Material, leaf_mat: Material) -> void:
	data = load_data()
	if data.is_empty():
		return
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/bulb.gdshader")
	var pane := ShaderMaterial.new()
	pane.shader = load("res://shaders/pane.gdshader")
	night_mats = [glow, pane]
	_mats = {
		"concrete": Pbr.surface(12.0, 2.6, 0.7, 0.85, true),
		"granite": Pbr.surface(7.0, 2.4, 1.0, 0.75),
		"slate": Pbr.surface(11.0, 1.6, 0.9, 0.55),
		"brick": Pbr.surface(15.0, 1.6, 0.9, 0.85),
		"clad": Pbr.surface(15.0, 1.1, 0.5, 0.8), # tường ốp gạch nâu
		"shingle": Pbr.surface(6.0, 1.5, 0.75, 0.9),
		"plain": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.35, 0.7, true),
		"steel": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.4),
		"wood": Pbr.surface(Pbr.L_BARK, 1.1, 0.7, 0.9),
		"tile": Pbr.surface(Pbr.L_ROOF, 3.0, 0.8, 0.8, true),
		"soil": Pbr.surface(Pbr.L_FOLIAGE, 1.3, 1.0, 0.95),
		"glass": pane,
		"bulb": glow,
		"pool": pool_mat.duplicate(),
	}
	_mats.pool.set_shader_parameter("tint", Vector3(0.036, 0.066, 0.034)) # nước đài phun xanh rêu sẫm (Esri, ảnh)
	_begin(_mats.keys())
	_bowl()
	_garden()
	_kerbs()
	_oval()
	for k in data.kiosks:
		_kiosk(k)
	_jetty()
	for b in data.booths:
		_booth(Vector2(b[0], -float(b[1])), int(b[2]))
	for f in data.floods:
		_flood(Vector2(f[0], -float(f[1])))
	for a in artworks:
		_gate(Vector2(a.position[0], -float(a.position[1])))
	_waves()
	_shell()
	_strings()
	_mats.pool.set_shader_parameter("mirror", 0.35)
	_finish(_mats, "Axis", 1600.0, ["bulb", "pool", "glass"])
	_copies(leaf_mat)
	_test_walks()


func _g(p: Vector2) -> float:
	return terrain.surface_at(p.x, p.y)


# ---------- đài phun lòng chảo ----------

## Vành phẳng/dốc giữa hai bán kính, chừa bậc thang: góc cắt ở mỗi bán kính giữ khoảng hở `gap` m.
func _arc_band(mat: String, c: Vector2, a0: float, a1: float, r0: float, y0: float, r1: float, y1: float, gap: float, col: Color, solid := true) -> void:
	var n := maxi(3, ceili((a1 - a0) / 4.0))
	var e0 := rad_to_deg(asin(clampf(gap / r0, 0.0, 1.0)))
	var e1 := rad_to_deg(asin(clampf(gap / r1, 0.0, 1.0)))
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var p0 := c + _dir(lerpf(a0 + e0, a1 - e0, t0)) * r0
		var p1 := c + _dir(lerpf(a0 + e0, a1 - e0, t1)) * r0
		var q0 := c + _dir(lerpf(a0 + e1, a1 - e1, t0)) * r1
		var q1 := c + _dir(lerpf(a0 + e1, a1 - e1, t1)) * r1
		var A := _v(p0, y0)
		var B := _v(p1, y0)
		var C := _v(q1, y1)
		var D := _v(q0, y1)
		var out := _dir(lerpf(a0, a1, (t0 + t1) * 0.5))
		var nrm := Vector3.UP
		if absf(r1 - r0) < 0.001:
			nrm = Vector3(out.x, 0, out.y) * (1.0 if y0 < y1 else -1.0) # y0 < y1: mặt quay ra ngoài
		elif absf(y1 - y0) > 0.001:
			var s := (y1 - y0) / (r1 - r0)
			nrm = Vector3(-out.x * s, 1.0, -out.y * s).normalized()
		_quad(mat, A, B, C, D, nrm, col)
		if solid:
			_solid(A, B, C, D)


func _bowl() -> void:
	var b: Dictionary = data.bowl
	var c := Vector2(b.center[0], -float(b.center[1]))
	var y := _g(c + Vector2(34, 0))
	var low := y - float(b.depth) + 0.15 # mặt vành quanh hồ
	var cap := y + 0.42
	var r_top := float(b.top)
	var r_wall := float(b.wall)
	var r_ring := float(b.ring)
	var r_pool := float(b.pool)
	var half := float(b.stair_width) * 0.5
	var stairs: Array = b.stairs.duplicate()
	stairs = stairs.map(func(a: float) -> float: return fposmod(a, 360.0))
	stairs.sort()
	var blush := Color("c49a86")
	for i in stairs.size():
		var a0: float = stairs[i]
		var a1: float = stairs[(i + 1) % stairs.size()] + (360.0 if i == stairs.size() - 1 else 0.0)
		# Gờ đá đen, tường nước dốc ốp đá phiến, rãnh nước dưới chân.
		_arc_band("slate", c, a0, a1, r_top, y - 0.2, r_top, cap, half + 0.35, SLATE)
		_arc_band("granite", c, a0, a1, r_wall - 0.25, cap, r_top, cap, half + 0.35, Color("4a4d50"))
		_arc_band("slate", c, a0, a1, r_wall - 0.25, cap, r_wall - 0.25, cap - 0.12, half + 0.35, SLATE)
		_arc_band("slate", c, a0, a1, r_ring + 1.3, low - 0.25, r_wall - 0.2, cap - 0.12, half + 0.35, Color("5a564f"))
		_arc_band("pool", c, a0, a1, r_ring, low - 0.12, r_ring + 1.5, low - 0.12, half + 0.35, Color.WHITE, false)
		# Thành bậc thang hai bên bằng đá đen.
		for s: float in [-1.0, 1.0]:
			var d := _dir(a0)
			var o := Vector2(-d.y, d.x) * s
			var p0 := c + d * r_top + o * half
			var p1 := c + d * (r_ring + 0.2) + o * half
			for w: float in [0.0, 0.38]:
				var q0 := p0 + o * w
				var q1 := p1 + o * w
				var n := Vector3(o.x, 0, o.y) * (1.0 if w > 0.0 else -1.0)
				_quad("slate", _v(q0, low - 0.4), _v(q1, low - 0.4), _v(q1, low + 0.35), _v(q0, cap), n, SLATE)
				_solid(_v(q0, low - 0.4), _v(q1, low - 0.4), _v(q1, low + 0.35), _v(q0, cap))
			_quad("granite", _v(p0, cap), _v(p1, low + 0.35), _v(p1 + o * 0.38, low + 0.35), _v(p0 + o * 0.38, cap), Vector3.UP, Color("4a4d50"))
			_quad("slate", _v(p1, low - 0.4), _v(p1 + o * 0.38, low - 0.4), _v(p1 + o * 0.38, low + 0.35), _v(p1, low + 0.35), Vector3(-d.x, 0, -d.y), SLATE)
			_quad("slate", _v(p0, y - 0.2), _v(p0 + o * 0.38, y - 0.2), _v(p0 + o * 0.38, cap), _v(p0, cap), Vector3(d.x, 0, d.y), SLATE)
		# Mười bậc đá xám (số bậc theo OSM step_count).
		var dir := _dir(a0)
		var side := Vector2(-dir.y, dir.x) * half
		var top := c + dir * (r_top + 0.05)
		var foot := c + dir * (r_ring - 0.1)
		for k in 10:
			var s0 := top.lerp(foot, k / 10.0)
			var s1 := top.lerp(foot, (k + 1) / 10.0)
			var h0 := lerpf(y, low, k / 10.0)
			var h1 := lerpf(y, low, (k + 1) / 10.0)
			_quad("granite", _v(s0 - side, h0), _v(s0 + side, h0), _v(s0 + side, h1), _v(s0 - side, h1), Vector3(-dir.x, 0, -dir.y), GRANITE.darkened(0.25))
			_quad("granite", _v(s0 - side, h1), _v(s0 + side, h1), _v(s1 + side, h1), _v(s1 - side, h1), Vector3.UP, GRANITE)
		_solid(_v(top - side, y), _v(top + side, y), _v(foot + side, low), _v(foot - side, low))
	# Vành đá hồng đi được quanh hồ, đáy hồ nông, mặt nước.
	_arc_band("concrete", c, 0.0, 360.0, r_pool, low, r_ring, low, 0.0, blush)
	_arc_band("concrete", c, 0.0, 360.0, r_ring, low - 0.6, r_ring, low, 0.0, blush.darkened(0.2))
	_arc_band("concrete", c, 0.0, 360.0, r_pool, low, r_pool, low - 0.3, 0.0, blush.darkened(0.3))
	_arc_band("slate", c, 0.0, 360.0, 0.01, low - 0.28, r_pool, low - 0.28, 0.0, Color("3d4438"))
	_arc_band("pool", c, 0.0, 360.0, 0.01, low - 0.10, r_pool, low - 0.10, 0.0, Color.WHITE, false)
	# Vòng ống và đầu phun (ảnh flycam: vòng lớn, vòng giữa, năm vòng nhỏ nối trên vòng lớn).
	var pipe := Color("8d9088")
	var wy := low - 0.09
	var rings := [[Vector2.ZERO, 11.0, 48], [Vector2.ZERO, 5.6, 28], [Vector2.ZERO, 2.6, 16]]
	for k in 5:
		rings.append([_dir(72.0 * k + 18.0) * 11.0, 1.9, 12])
	for r in rings:
		var rc: Vector2 = c + r[0]
		_arc_band("steel", rc, 0.0, 360.0, float(r[1]) - 0.06, wy, float(r[1]) + 0.06, wy, 0.0, pipe, false)
		for k in int(r[2]):
			var p: Vector2 = rc + _dir(360.0 * k / int(r[2])) * float(r[1])
			_bar("plain", _v(p - Vector2(0.09, 0), wy), _v(p + Vector2(0.09, 0), wy), 0.18, 0.14, Color("eceae4"))


# ---------- vườn tròn ----------

func _garden() -> void:
	var g: Dictionary = data.garden
	var c := Vector2(g.center[0], -float(g.center[1]))
	var y := _g(c)
	for s in g.seats:
		var a0 := float(s[0])
		var a1 := float(s[1])
		# Bốn bậc ngồi đá xám dâng ra ngoài, tường trắng sau lưng, bồn cây thoải xuống bó trắng (ảnh flycam).
		for k in 4:
			var r := 17.5 + 0.82 * k
			_arc_band("granite", c, a0, a1, r, y + 0.4 * k - 0.1, r, y + 0.4 * (k + 1), 0.0, GRANITE.darkened(0.2))
			var sgn_fix := r # mặt bậc quay vào tâm
			_arc_band("granite", c, a0, a1, sgn_fix, y + 0.4 * (k + 1), r + 0.82, y + 0.4 * (k + 1), 0.0, GRANITE.lightened(0.06 * (k % 2)))
		_arc_band("concrete", c, a0, a1, 20.78, y + 1.95, 20.78, y + 1.6, 0.0, KERB)
		_arc_band("concrete", c, a0, a1, 20.78, y + 1.95, 21.05, y + 1.95, 0.0, KERB)
		_arc_band("concrete", c, a0, a1, 21.05, y + 1.4, 21.05, y + 1.95, 0.0, KERB)
		_arc_band("soil", c, a0, a1, 21.05, y + 1.5, 26.1, y + 0.45, 0.0, Color("4d6a30"))
		_arc_band("concrete", c, a0, a1, 26.1, y + 0.55, 26.35, y + 0.55, 0.0, KERB)
		_arc_band("concrete", c, a0, a1, 26.35, y - 0.1, 26.35, y + 0.55, 0.0, KERB)
		# Tường trắng bịt hai đầu.
		for e in 2:
			var a: float = [a0, a1][e]
			var d := _dir(a)
			var o := Vector2(-d.y, d.x) * (1.0 if e == 1 else -1.0) # hướng ra khỏi khán đài
			o = o if o.dot(_dir(a + (2.0 if e == 1 else -2.0)) - d) > 0.0 else -o
			var prof := [[17.4, 0.45], [18.3, 0.85], [19.1, 1.25], [20.0, 1.65], [20.8, 2.0], [21.1, 1.95], [26.35, 0.6]]
			for i in prof.size() - 1:
				var p := c + d * float(prof[i][0])
				var q := c + d * float(prof[i + 1][0])
				var hp := y + float(prof[i][1])
				var hq := y + float(prof[i + 1][1])
				for w: float in [0.0, 0.22]:
					_quad("concrete", _v(p + o * w, y - 0.1), _v(q + o * w, y - 0.1), _v(q + o * w, hq), _v(p + o * w, hp), Vector3(o.x, 0, o.y) * (1.0 if w > 0.0 else -1.0), KERB)
				_quad("concrete", _v(p, hp), _v(q, hq), _v(q + o * 0.22, hq), _v(p + o * 0.22, hp), Vector3.UP, KERB)
				_solid(_v(p, y), _v(q, y), _v(q, hq), _v(p, hp))
			# Bồn trắng tròn trồng dừa ở đầu khán đài.
			var pot := c + _dir(a + (4.6 if e == 1 else -4.6)) * 19.2
			_pot(pot, 1.25, y, 0.95)
	# Bốn dải phiến đá bắc qua vành cỏ.
	for a: float in g.gaps:
		var d := _dir(a)
		for k in 7:
			_block("granite", c + d * (7.9 + k * 0.74), Vector2(-d.y, d.x), 2.7, 0.46, y - 0.05, y + 0.07, GRANITE.lightened(0.1))
	_arc_band("steel", c, 0.0, 360.0, 7.35, y + 0.035, 7.5, y + 0.035, 0.0, Color("2f3133"), false)


func _pot(p: Vector2, r: float, y: float, h: float) -> void:
	_arc_band("concrete", p, 0.0, 360.0, r, y - 0.1, r, y + h, 0.0, KERB)
	_arc_band("concrete", p, 0.0, 360.0, r - 0.18, y + h, r, y + h, 0.0, KERB)
	_arc_band("soil", p, 0.0, 360.0, 0.01, y + h - 0.06, r - 0.18, y + h - 0.06, 0.0, Color("4d6a30"))


# ---------- bồn cây ----------

func _kerbs() -> void:
	for b in data.beds:
		var h := float(b.kerb)
		if h <= 0.0:
			continue
		var ring := _line(b.ring)
		if Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		var y := _g(ring[0])
		_curb(ring, y, h, 0.16 if h < 0.25 else 0.26)
	for p in data.planters:
		var c := Vector2(p[0], -float(p[1]))
		var y := _g(c)
		_arc_band("granite", c, 0.0, 360.0, float(p[2]), y - 0.05, float(p[2]), y + 0.14, 0.0, Color("6d5a4c"), false)
		_arc_band("granite", c, 0.0, 360.0, float(p[2]) - 0.14, y + 0.14, float(p[2]), y + 0.14, 0.0, Color("7d6858"), false)


## Bó bồn: dải trắng chạy quanh, mép ngoài trùng đường vẽ.
func _curb(ring: PackedVector2Array, y: float, h: float, w: float) -> void:
	var n := ring.size()
	var inner := PackedVector2Array()
	for i in n:
		var a := ring[(i - 1 + n) % n]
		var b := ring[i]
		var c := ring[(i + 1) % n]
		var n1 := _outward(ring, a, b)
		var n2 := _outward(ring, b, c)
		inner.append(b - (n1 + n2).normalized() * w)
	for i in n:
		var j := (i + 1) % n
		var o := _outward(ring, ring[i], ring[j])
		var nr := Vector3(o.x, 0, o.y)
		_quad("concrete", _v(ring[i], y - 0.1), _v(ring[j], y - 0.1), _v(ring[j], y + h), _v(ring[i], y + h), nr, KERB)
		_quad("concrete", _v(inner[i], y - 0.1), _v(inner[j], y - 0.1), _v(inner[j], y + h), _v(inner[i], y + h), -nr, KERB.darkened(0.08))
		_quad("concrete", _v(ring[i], y + h), _v(ring[j], y + h), _v(inner[j], y + h), _v(inner[i], y + h), Vector3.UP, KERB)
		if h > 0.2:
			_solid(_v(ring[i], y), _v(ring[j], y), _v(ring[j], y + h), _v(ring[i], y + h))


func _oval() -> void:
	var o: Dictionary = data.oval
	var a := Vector2(o.a[0], -float(o.a[1]))
	var b := Vector2(o.b[0], -float(o.b[1]))
	var ax := (b - a).normalized()
	var r := float(o.r)
	var ring := PackedVector2Array()
	for k in 25:
		ring.append(b + ax.rotated(-PI * 0.5 + PI * k / 24.0) * r)
	for k in 25:
		ring.append(a + ax.rotated(PI * 0.5 + PI * k / 24.0) * r)
	_curb(ring, _g(a), 0.45, 0.62)


# ---------- chòi, nhà hàng ----------

## Mái dốc cụt: bốn mặt dốc lên một ô phẳng nhỏ hơn.
func _hip_cut(mat: String, c: Vector2, ax: Vector2, l: float, w: float, y: float, h: float, k: float, col: Color) -> void:
	var o := ax.orthogonal()
	var lo: Array[Vector2] = []
	var hi: Array[Vector2] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		lo.append(c + ax * s.x * l * 0.5 + o * s.y * w * 0.5)
		hi.append(c + ax * s.x * (l * 0.5 - w * 0.5 * (1.0 - k)) + o * s.y * w * 0.5 * k)
	for i in 4:
		var j := (i + 1) % 4
		var n := ((lo[i] + lo[j]) * 0.5 - c).normalized()
		_quad(mat, _v(lo[i], y), _v(lo[j], y), _v(hi[j], y + h), _v(hi[i], y + h), Vector3(n.x * h, w * 0.5 * (1.0 - k), n.y * h).normalized(), col.darkened(0.04 * (i % 2)))
		_quad(mat, _v(lo[i], y - 0.35), _v(lo[j], y - 0.35), _v(lo[j], y), _v(lo[i], y), Vector3(n.x, 0, n.y), col.darkened(0.12))
	_quad(mat, _v(hi[0], y + h), _v(hi[1], y + h), _v(hi[2], y + h), _v(hi[3], y + h), Vector3.UP, col)
	_quad("wood", _v(lo[0], y - 0.35), _v(lo[1], y - 0.35), _v(lo[2], y - 0.35), _v(lo[3], y - 0.35), Vector3.DOWN, DARK_WOOD)


func _kiosk(k: Dictionary) -> void:
	var ring := _line(k.ring)
	var c := (ring[0] + ring[1] + ring[2] + ring[3]) * 0.25
	var u := ring[1] - ring[0]
	var v := ring[2] - ring[1]
	var ax := u.normalized() if u.length() >= v.length() else v.normalized()
	var l := maxf(u.length(), v.length())
	var w := minf(u.length(), v.length())
	var o := ax.orthogonal()
	var y := _g(c)
	var roof := str(k.roof)
	var two := int(k.floors) == 2
	var white := roof == "tile"
	var wall := Color("ece5d6") if white else (Color("7e7468") if roof == "flat" else BRICK_WALL)
	var skin := "plain" if white or roof == "flat" else "clad"
	var h1 := 3.3
	var top := h1 + (3.3 if two else 0.55)
	_block("granite", c, ax, l + 0.7, w + 0.7, y - 0.2, y + 0.14, GRANITE, true)
	# Lõi kính tối (sáng đèn ban đêm), trụ gạch ở góc và cách 3,2 m, dải gạch phía trên.
	_block("glass", c, ax, l - 0.7, w - 0.7, y + 0.14, y + h1, WARM)
	for side in 4:
		var d: Vector2 = [ax, o, -ax, -o][side]
		var t := Vector2(-d.y, d.x)
		var half := (l if side % 2 == 0 else w) * 0.5
		var span := w if side % 2 == 0 else l
		var n := maxi(1, roundi(span / 3.2))
		for i in n + 1:
			var p := c + d * (half - 0.28) + t * (span - 0.56) * (float(i) / n - 0.5)
			_block(skin, p, t, 0.56, 0.56, y + 0.14, y + h1, wall)
			if i < n:
				var q := c + d * (half - 0.34) + t * (span - 0.56) * ((i + 0.5) / n - 0.5)
				_block("steel", q, t, 0.07, 0.1, y + 0.14, y + h1 - 0.5, Color("2c2a28"))
				_block("steel", q, t, span / n, 0.1, y + 2.45, y + 2.55, Color("2c2a28"))
				if two: # cửa kính tầng hai
					var pw := span / n - 1.1
					_block("glass", c + d * (half - 0.02) + t * (span - 0.56) * ((i + 0.5) / n - 0.5), t, pw, 0.1, y + h1 + 0.75, y + top - 0.5, WARM)
					_block("steel", c + d * half + t * (span - 0.56) * ((i + 0.5) / n - 0.5), t, pw + 0.16, 0.14, y + h1 + 0.66, y + h1 + 0.75, Color("2c2a28"))
	_block(skin, c, ax, l, w, y + h1 - 0.5, y + top, wall.darkened(0.03))
	_solid_box(c, ax, l, w, y, y + top)
	var yt := y + top
	match roof:
		"hip":
			_hip_cut("shingle", c, ax, l + 0.5, w + 0.5, yt + 0.35, w * 0.19, 0.42, SHINGLE)
			# Ô kính lấy sáng trên đỉnh mái (Esri: ô xanh ở chòi tây vườn tròn).
			var blue := str(k.id) == "axis/b-tay"
			_hip_cut("steel", c, ax, (l - w) + w * 0.34, w * 0.34, yt + 0.62 + w * 0.19, 0.55, 0.3, Color("2f6fd0") if blue else Color("9fb8bd"))
		"tile":
			_block("plain", c, ax, l + 0.5, w + 0.5, yt, yt + 0.18, Color("f4f0e6"))
			_hip("tile", c, ax, l + 0.9, w + 0.9, yt + 0.32, w * 0.27, Color("c4704e"))
		"flat":
			_block("plain", c, ax, l + 0.6, w + 0.6, yt, yt + 0.22, Color("55565a"))
			for i in 3:
				_block("steel", c + ax * (i - 1) * 1.7 + o * w * 0.18, ax, 1.0, 0.7, yt + 0.22, yt + 0.95, Color("d8d8d4"))
		"terrace":
			_block("concrete", c, ax, l - 0.1, w - 0.1, yt, yt + 0.06, Color("b9b3a6"))
			for i in 4:
				var p: Vector2 = [c - ax * l * 0.5 - o * w * 0.5, c + ax * l * 0.5 - o * w * 0.5, c + ax * l * 0.5 + o * w * 0.5, c - ax * l * 0.5 + o * w * 0.5][i]
				var q: Vector2 = [c + ax * l * 0.5 - o * w * 0.5, c + ax * l * 0.5 + o * w * 0.5, c - ax * l * 0.5 + o * w * 0.5, c - ax * l * 0.5 - o * w * 0.5][i]
				var m := (c - (p + q) * 0.5).normalized() * 0.12
				_bar("steel", _v(p + m, yt + 0.95), _v(q + m, yt + 0.95), 0.07, 0.07, Color("33302d"))
				var cnt := roundi(p.distance_to(q) / 1.2)
				for j in cnt:
					_post(p.lerp(q, float(j) / cnt) + m, yt, yt + 0.95, 0.05, Color("33302d"), "steel")
			# Giàn che trên sân thượng (vệt trắng trên ảnh Esri).
			_block("plain", c + o * w * 0.12, ax, l * 0.82, w * 0.26, yt + 2.5, yt + 2.62, Color("f3f0e8"))
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					_post(c + o * w * 0.12 + ax * sx * l * 0.38 + o * sy * w * 0.1, yt, yt + 2.5, 0.1, Color("e9e5da"), "plain")
	# Mái hiên vải: đỏ quanh chòi nam vườn tròn (Esri + ảnh), nâu/xanh nhạt nơi khác (trang trí).
	if roof != "flat":
		var cloth := Color("c8342c") if str(k.get("awning", "")) == "red" else (Color("2f7fc2") if str(k.id) == "axis/b-tay" else Color("8a5a3c"))
		for side in 4:
			if side == (hash(k.id) % 4) or (cloth.r < 0.7 and side % 2 == 1 and not two):
				continue
			var d: Vector2 = [ax, o, -ax, -o][side]
			var t := Vector2(-d.y, d.x)
			var half := (l if side % 2 == 0 else w) * 0.5
			var span := (w if side % 2 == 0 else l) - 1.2
			var a := c + d * half - t * span * 0.5
			var b := c + d * half + t * span * 0.5
			var out := d * 1.35
			var nrm := Vector3(d.x * 0.5, 1.0, d.y * 0.5).normalized()
			_quad("plain", _v(a, y + 3.05), _v(b, y + 3.05), _v(b + out, y + 2.5), _v(a + out, y + 2.5), nrm, cloth)
			_quad("plain", _v(a, y + 3.03), _v(b, y + 3.03), _v(b + out, y + 2.48), _v(a + out, y + 2.48), -nrm, cloth.darkened(0.35))
			_quad("plain", _v(a + out, y + 2.24), _v(b + out, y + 2.24), _v(b + out, y + 2.5), _v(a + out, y + 2.5), Vector3(d.x, 0, d.y), cloth.lightened(0.12))
			_bulbs(_v(a + out * 0.96, y + 2.42), _v(b + out * 0.96, y + 2.42))


func _solid_box(c: Vector2, ax: Vector2, l: float, w: float, y0: float, y1: float) -> void:
	var o := ax.orthogonal()
	var p: Array[Vector2] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		p.append(c + ax * s.x * l * 0.5 + o * s.y * w * 0.5)
	for i in 4:
		var j := (i + 1) % 4
		_solid(_v(p[i], y0), _v(p[j], y0), _v(p[j], y1), _v(p[i], y1))
	_solid(_v(p[0], y1), _v(p[1], y1), _v(p[2], y1), _v(p[3], y1))


# ---------- bậc ngồi ven kênh ----------

const JETTY_FOOT := -3.0 # m: chân bến cắm dưới đáy kênh (-2,75), ngắn hơn thì thấy đáy trụ lơ lửng dưới nước


## Chỗ bậc ngồi ven kênh che mất tường kè: tường chỉ được cao tới mức này để không đâm xuyên bậc. INF nếu nằm ngoài bậc.
static func quay_cap(p: Vector2) -> float:
	var d := load_data()
	if d.is_empty():
		return INF
	var v := p - Vector2(d.jetty.c[0], -float(d.jetty.c[1]))
	var a := fposmod(rad_to_deg(atan2(-v.y, v.x)), 360.0)
	if a < float(d.jetty.a0) or a > float(d.jetty.a1) or v.length() > 26.4 or v.length() < 17.2:
		return INF
	return 0.5 if v.length() < 21.9 else (1.6 if v.length() < 22.75 else 2.05)


func _jetty() -> void:
	var j: Dictionary = data.jetty
	var c := Vector2(j.c[0], -float(j.c[1]))
	var a0 := float(j.a0)
	var a1 := float(j.a1)
	var y := 2.12
	var deck := 0.62
	var red := Color("b5785c")
	_arc_band("brick", c, a0, a1, 22.7, y + 0.01, 26.4, y + 0.01, 0.0, red)
	for k in 4:
		var r := 22.7 - 0.8 * k
		var h0 := y + 0.01 - 0.37 * k
		_arc_band("brick", c, a0, a1, r, h0, r, h0 - 0.37, 0.0, red.darkened(0.25)) # cổ bậc quay về phía nước
		if k < 3:
			_arc_band("granite", c, a0, a1, r - 0.8, h0 - 0.37, r, h0 - 0.37, 0.0, GRANITE.darkened(0.1))
	_arc_band("brick", c, a0, a1, 17.2, deck, 20.3, deck, 0.0, red)
	_arc_band("concrete", c, a0, a1, 17.2, deck, 17.2, JETTY_FOOT, 0.0, Color("8c8276"))
	var tip := Vector2(j.tip[0], -float(j.tip[1]))
	var tr := float(j.tip_r)
	_arc_band("brick", tip, 0.0, 360.0, 0.01, deck + 0.015, tr, deck + 0.015, 0.0, red)
	_arc_band("concrete", tip, 0.0, 360.0, tr, JETTY_FOOT, tr, deck + 0.015, 0.0, Color("8c8276"))
	for a: float in [a0, a1]:
		var d := _dir(a)
		var o := Vector2(-d.y, d.x) * (1.0 if a == a0 else -1.0)
		o = -o if o.dot(_dir((a0 + a1) * 0.5) - d) > 0.0 else o
		for f: float in [1.0, -1.0]: # tường đầu bậc, thấy từ cả hai phía
			_quad("concrete", _v(c + d * 17.2, JETTY_FOOT), _v(c + d * 22.7, JETTY_FOOT), _v(c + d * 22.7, y), _v(c + d * 17.2, deck), Vector3(o.x, 0, o.y) * f, Color("8c8276"))
			_quad("concrete", _v(c + d * 22.7, JETTY_FOOT), _v(c + d * 26.4, JETTY_FOOT), _v(c + d * 26.4, y), _v(c + d * 22.7, y), Vector3(o.x, 0, o.y) * f, Color("8c8276")) # bịt khe giữa bến và kè
		_solid(_v(c + d * 17.2, -1.6), _v(c + d * 26.4, -1.6), _v(c + d * 26.4, y + 0.9), _v(c + d * 17.2, deck + 0.9))
	# Lan can gỗ quanh mũi tròn phía mặt nước (trang trí, an toàn cho người chơi).
	var inward := (tip - c).normalized()
	var prev := Vector2.INF
	for k in 13:
		var p := tip + (-inward).rotated(lerpf(-1.9, 1.9, k / 12.0)) * (tr - 0.15)
		if prev != Vector2.INF:
			_bar("wood", _v(prev, deck + 0.9), _v(p, deck + 0.9), 0.09, 0.08, DARK_WOOD)
			_bar("wood", _v(prev, deck + 0.45), _v(p, deck + 0.45), 0.06, 0.06, DARK_WOOD)
			_wall_hit(_v(prev, deck), _v(p, deck), 1.0)
		_post(p, deck, deck + 0.95, 0.09, DARK_WOOD)
		prev = p


# ---------- quầy, cột đèn, tượng ----------

const BOOTH := [["d9b98a", "3a6a4b"], ["2f8f5b", "f2f0ea"], ["d95f2f", "f2f0ea"], ["2f76b8", "f6d25a"]]

## Quầy nhỏ nhiều màu có mái gập và quầy hở (ảnh Vui-Fest; kiểu dáng chung, không nhãn hiệu).
func _booth(p: Vector2, kind: int) -> void:
	var y := _g(p)
	var ax := Vector2.RIGHT.rotated(0.73 + kind * PI * 0.5)
	var o := ax.orthogonal()
	var body := Color(BOOTH[kind][0])
	var trim := Color(BOOTH[kind][1])
	_block("plain", p, ax, 2.6, 2.2, y - 0.05, y + 1.05, body, true)
	_block("wood", p + o * 1.15, ax, 2.5, 0.42, y + 1.05, y + 1.12, Color("a97b4f"))
	for sx: float in [-1.0, 1.0]:
		_block("plain", p + ax * sx * 1.18, o, 2.2, 0.24, y + 1.05, y + 2.5, body)
	_block("plain", p - o * 1.0, ax, 2.4, 0.2, y + 1.05, y + 2.5, body.darkened(0.12))
	_block("glass", p, ax, 1.9, 1.4, y + 1.12, y + 1.6, WARM)
	for s: float in [-1.0, 1.0]:
		var e := p + o * s * 1.75
		var nrm := Vector3(o.x * s * 0.6, 1.0, o.y * s * 0.6).normalized()
		_quad("plain", _v(p - ax * 1.6, y + 3.5), _v(p + ax * 1.6, y + 3.5), _v(e + ax * 1.6, y + 2.45), _v(e - ax * 1.6, y + 2.45), nrm, trim)
		_quad("plain", _v(p - ax * 1.6, y + 3.44), _v(p + ax * 1.6, y + 3.44), _v(e + ax * 1.6, y + 2.39), _v(e - ax * 1.6, y + 2.39), -nrm, trim.darkened(0.35))
		_tri("plain", _v(p + ax * s * 1.3 - o * 1.2, y + 2.45), _v(p + ax * s * 1.3 + o * 1.2, y + 2.45), _v(p + ax * s * 1.3, y + 3.2), Vector3(ax.x, 0, ax.y) * s, body)
	_bulbs(_v(p + o * 1.6 - ax * 1.4, y + 2.42), _v(p + o * 1.6 + ax * 1.4, y + 2.42))


## Cột đèn pha cao, vành tròn mang đèn (ảnh flycam).
func _flood(p: Vector2) -> void:
	var y := _g(p)
	const H := 13.0
	for k in 6:
		var a := TAU * k / 6.0
		var b := TAU * (k + 1) / 6.0
		var u := Vector2(cos(a), sin(a))
		var v := Vector2(cos(b), sin(b))
		var m := (u + v).normalized()
		_quad("steel", _v(p + u * 0.16, y), _v(p + v * 0.16, y), _v(p + v * 0.09, y + H), _v(p + u * 0.09, y + H), Vector3(m.x, 0, m.y), Color("7d8488"))
		_bar("steel", _v(p + u * 0.95, y + H - 0.1), _v(p + v * 0.95, y + H - 0.1), 0.09, 0.1, Color("6b7276"))
		_bar("steel", _v(p, y + H - 0.1), _v(p + u * 0.95, y + H - 0.1), 0.05, 0.06, Color("6b7276"))
		_block("bulb", p + u * 1.0, Vector2(-u.y, u.x), 0.42, 0.12, y + H - 0.42, y + H - 0.12, Color("fff0d0"))
	_wall_hit(_v(p - Vector2(0.15, 0), y), _v(p + Vector2(0.15, 0), y), 3.0)
	_wall_hit(_v(p - Vector2(0, 0.15), y), _v(p + Vector2(0, 0.15), y), 3.0)


## Cổng vòm trắng đứng một mình trên đế tròn đen, lòng vòm có đĩa đỏ (ảnh flycam; vị trí OSM tourism=artwork).
func _gate(p: Vector2) -> void:
	var y := _g(p)
	var away := (Vector2(data.fan.center[0], -float(data.fan.center[1])) - Vector2(data.oval.a[0], -float(data.oval.a[1]))).normalized() # nhìn dọc trục ra biển
	var ax := away.orthogonal()
	_arc_band("slate", p, 0.0, 360.0, 3.3, y - 0.05, 3.3, y + 0.28, 0.0, Color("2f3335"))
	_arc_band("granite", p, 0.0, 360.0, 0.01, y + 0.28, 3.3, y + 0.28, 0.0, Color("3f4446"))
	var white := Color("f3f2ee")
	var line: Array = [] # nửa bề rộng, cao
	const R := 1.75
	const HL := 5.6
	line.append(Vector2(-R, 0.28))
	for k in 17:
		var t := PI - PI * k / 16.0
		line.append(Vector2(cos(t) * R, HL + sin(t) * R))
	line.append(Vector2(R, 0.28))
	const TH := 0.62
	const RIBS := 7 # gân dọc: các lớp trắng so le tạo rãnh
	for r in RIBS:
		var z0 := -1.5 + 3.0 * r / RIBS
		var z1 := z0 + 3.0 / RIBS * 0.72
		var grow := 0.0 if r % 2 == 0 else -0.08
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var na := Vector2(a.x, maxf(a.y - HL, 0.0)).normalized()
			var nb := Vector2(b.x, maxf(b.y - HL, 0.0)).normalized()
			var ao := a + na * (TH + grow)
			var bo := b + nb * (TH + grow)
			var f := func(q: Vector2, z: float) -> Vector3: return Vector3(p.x + ax.x * q.x + away.x * z, y + q.y, p.y + ax.y * q.x + away.y * z)
			var n2 := (na + nb).normalized()
			var n3 := Vector3(ax.x * n2.x, n2.y, ax.y * n2.x)
			_quad("plain", f.call(ao, z0), f.call(bo, z0), f.call(bo, z1), f.call(ao, z1), n3, white)
			_quad("plain", f.call(a, z0), f.call(b, z0), f.call(b, z1), f.call(a, z1), -n3, white.darkened(0.08))
			_quad("plain", f.call(a, z0), f.call(b, z0), f.call(bo, z0), f.call(ao, z0), Vector3(-away.x, 0, -away.y), white.darkened(0.05))
			_quad("plain", f.call(a, z1), f.call(b, z1), f.call(bo, z1), f.call(ao, z1), Vector3(away.x, 0, away.y), white.darkened(0.05))
	for s: float in [-1.0, 1.0]:
		var q := p + ax * s * (R + TH * 0.5)
		_solid_box(q, away, 3.0, TH, y, y + 3.0)
	# Đĩa đỏ bầu dục treo trong lòng vòm.
	for s: float in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		for k in 25:
			var t := TAU * k / 24.0
			var e := Vector3(p.x + ax.x * cos(t) * 0.98 + away.x * 0.09 * s, y + 5.4 + sin(t) * 1.45, p.y + ax.y * cos(t) * 0.98 + away.y * 0.09 * s)
			if k > 0:
				_tri("plain", Vector3(p.x + away.x * 0.09 * s, y + 5.4, p.y + away.y * 0.09 * s), prev, e, Vector3(away.x, 0, away.y) * s, Color("8e1f33"))
			prev = e


## Tấm cắt hình sóng nhiều màu ở đầu bồn cỏ dài (ảnh flycam; chữ trên tấm thật không chép lại).
func _waves() -> void:
	var a := Vector2(data.oval.a[0], -float(data.oval.a[1]))
	var b := Vector2(data.oval.b[0], -float(data.oval.b[1]))
	var ax := (a - b).normalized()
	var o := ax.orthogonal()
	var c := a + ax * (float(data.oval.r) + 2.2)
	var y := _g(c)
	# Đường viền dãy núi: [vị trí ngang, chiều cao] (m); các lớp màu bên trong thu nhỏ dần và lượn sóng.
	var rim := [[-5.2, 0.0], [-4.7, 1.2], [-4.0, 1.9], [-3.3, 2.7], [-2.6, 3.1], [-1.9, 2.7], [-1.2, 1.8], [-0.5, 1.2],
		[0.2, 1.7], [0.9, 2.6], [1.5, 3.3], [2.0, 3.5], [2.5, 4.2], [3.0, 4.6], [3.5, 4.3], [3.9, 4.4], [4.4, 3.7], [4.8, 2.6], [5.2, 1.7], [5.5, 0.0]]
	var line := PackedVector2Array()
	for r in rim:
		line.append(Vector2(r[0], r[1]))
	var cols := [Color("1746a0"), Color("2f8fd0"), Color("7fd0c0"), Color("f0c843"), Color("e6622f"), Color("b9dfe6"), Color("1746a0")]
	var height := func(x: float) -> float:
		for i in line.size() - 1:
			if x >= line[i].x and x <= line[i + 1].x:
				return lerpf(line[i].y, line[i + 1].y, smoothstep(line[i].x, line[i + 1].x, x))
		return 0.0
	const STEPS := 54
	for k in cols.size():
		var prev := Vector2.ZERO
		for i in STEPS + 1:
			var x := lerpf(-5.2, 5.5, float(i) / STEPS)
			var h: float = height.call(x)
			if k > 0:
				h = maxf(0.0, h - 0.50 * k - 0.16 * sin(x * 2.6 + k * 1.3) - 0.10 * sin(x * 5.3 - k))
			if i > 0 and (h > 0.0 or prev.y > 0.0):
				for f: float in [-1.0, 1.0]:
					var off := ax * f * (0.22 + 0.025 * k)
					_quad("plain", _v(c + o * prev.x + off, y), _v(c + o * x + off, y), _v(c + o * x + off, y + h), _v(c + o * prev.x + off, y + prev.y), Vector3(ax.x, 0, ax.y) * f, cols[k])
				if k == 0: # cạnh dày của tấm
					var w := ax * 0.22
					_quad("plain", _v(c + o * prev.x - w, y + prev.y), _v(c + o * x - w, y + h), _v(c + o * x + w, y + h), _v(c + o * prev.x + w, y + prev.y), Vector3.UP, cols[0].darkened(0.25))
			prev = Vector2(x, h)
	_wall_hit(_v(c - o * 5.0, y), _v(c + o * 5.2, y), 2.4)


## Vỏ sò xanh ngọc trên bệ nước tròn giữa quảng trường quạt (ảnh flycam, vị trí ước theo ảnh).
func _shell() -> void:
	var f := Vector2(data.fan.center[0], -float(data.fan.center[1]))
	var d := _dir(45.0)
	var c := f + d * 28.0
	var y := _g(c)
	var jade := Color("49c3bd")
	_arc_band("plain", c, 0.0, 360.0, 3.1, y - 0.05, 3.1, y + 0.5, 0.0, jade.darkened(0.15))
	_arc_band("plain", c, 0.0, 360.0, 2.7, y + 0.5, 3.1, y + 0.5, 0.0, jade)
	_arc_band("plain", c, 0.0, 360.0, 0.01, y + 0.36, 2.7, y + 0.36, 0.0, Color("8fe0da"))
	# Hai mảnh vỏ: mảnh sau dựng đứng, mảnh trước nằm; mỗi mảnh là quạt gân phồng, mép lượn.
	var o := Vector2(-d.y, d.x)
	const RIBS := 9
	const SUB := 4 # điểm trên mỗi gân
	const RINGS := 5
	for half: Array in [[1.32, 2.75, 1.0], [0.12, 2.2, 0.8]]: # [góc ngẩng, bán kính, độ phồng]
		var tilt: float = half[0]
		var up := Vector3(-d.x * cos(tilt), sin(tilt), -d.y * cos(tilt)) if tilt > 0.7 else Vector3(d.x * cos(tilt), sin(tilt), d.y * cos(tilt))
		var side := Vector3(o.x, 0, o.y)
		var face := side.cross(up).normalized()
		if face.dot(Vector3(d.x, 0.6, d.y)) < 0.0:
			face = -face
		var root := _v(c - d * 0.9, y + 0.62)
		var at := func(ring: int, i: int) -> Vector3:
			var u := float(i) / (RIBS * SUB)
			var t := lerpf(-1.35, 1.35, u)
			var f2 := float(ring) / RINGS
			var rib := absf(sin(PI * u * RIBS))
			var r: float = half[1] * f2 * (0.93 + 0.07 * rib) * (0.82 + 0.18 * cos(t))
			# Lòng vỏ lõm: mép hất về phía trước, gân phồng ra sau.
			return root + (side * sin(t) + up * cos(t)) * r + face * (0.55 * f2 * f2 * half[2] - 0.16 * rib * f2)
		for ring in RINGS:
			for i in RIBS * SUB:
				var p0: Vector3 = at.call(ring, i)
				var p1: Vector3 = at.call(ring, i + 1)
				var p2: Vector3 = at.call(ring + 1, i + 1)
				var p3: Vector3 = at.call(ring + 1, i)
				var k := absf(sin(PI * (i + 0.5) / SUB))
				var col := Color("2ba7a6").lerp(Color("9be4dc"), 0.25 + 0.65 * k * float(ring + 1) / RINGS)
				for s: float in [1.0, -1.0]:
					if ring > 0:
						_tri("plain", p0, p1, p2, face * s, col)
					_tri("plain", p0, p2, p3, face * s, col)


## Dây đèn bóng tròn bắc qua sân lượn sóng và phố chợ (ảnh đêm t2; trang trí).
func _strings() -> void:
	var nw := [[-60, -562], [-45, -549], [-30, -536], [-14, -523]]
	var se := [[-17, -598], [-3, -585], [10, -575], [24, -563]]
	var mid := [[-39, -580], [-24, -567], [-9, -554], [5, -543]]
	for row in [nw, se, mid]:
		for q in row:
			var p := Vector2(q[0], -float(q[1]))
			_post(p, _g(p), _g(p) + 4.6, 0.09, Color("2d2b29"), "steel")
	for i in 4:
		var m := Vector2(mid[i][0], -float(mid[i][1]))
		for row in [nw, se]:
			for j in [i, i + 1]:
				if j < 4:
					var e := Vector2(row[j][0], -float(row[j][1]))
					_bulbs(_v(m, _g(m) + 4.55), _v(e, _g(e) + 4.55))


# ---------- bản sao: dù, bụi, bàn ghế, người ----------

func _square_parasol() -> void:
	_bar("_", Vector3(-0.04, 0, 0), Vector3(0.04, 0, 0), 0.08, 2.9, Color("6b5a48"))
	for k in 4:
		var u := Vector3([-1, 1, 1, -1][k] * 1.6, 2.35, [-1, -1, 1, 1][k] * 1.6)
		var v := Vector3([1, 1, -1, -1][k] * 1.6, 2.35, [-1, 1, 1, -1][k] * 1.6)
		var m := (u + v) * 0.5
		_tri("_", u, v, Vector3(0, 2.95, 0), Vector3(m.x, 4.0, m.z).normalized(), Color.WHITE.darkened(0.05 * (k % 2)))
		_quad("_", u, v, v - Vector3.UP * 0.18, u - Vector3.UP * 0.18, Vector3(m.x, 0, m.z).normalized(), Color.WHITE.darkened(0.1))


## Cụm dù lá nâu của lối dạo: một cột mang bốn đĩa lá tròn so le, vòng ống cong nối (ảnh flycam c7).
func _straw_cluster() -> void:
	var brown := Color("7b6251")
	_bar("_", Vector3(-0.11, 0, 0), Vector3(0.11, 0, 0), 0.22, 3.0, Color("5a4334"))
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var c := Vector3(cos(a) * 2.15, 2.62 + 0.16 * (k % 2), sin(a) * 2.15)
		var mid := Vector3(cos(a) * 1.1, 3.75, sin(a) * 1.1)
		for s in 2:
			var p: Vector3 = [Vector3(0, 2.9, 0), mid][s]
			var q: Vector3 = [mid, c + Vector3.UP * 0.3][s]
			_bar("_", p, q, 0.07, 0.07, Color("5a4334"))
		for i in 18:
			var u := Vector3(cos(TAU * i / 18.0), 0, sin(TAU * i / 18.0)) * 2.25
			var v := Vector3(cos(TAU * (i + 1) / 18.0), 0, sin(TAU * (i + 1) / 18.0)) * 2.25
			var n := ((u + v).normalized() + Vector3.UP * 4.0).normalized()
			var shade := brown.lightened(0.05 * (i % 3))
			_tri("_", c + Vector3.UP * 0.42, c + u, c + v, n, shade)
			_tri("_", c + Vector3.UP * 0.25, c + u - Vector3.UP * 0.12, c + v - Vector3.UP * 0.12, -n, shade.darkened(0.4))
			_quad("_", c + u, c + v, c + v - Vector3.UP * 0.12, c + u - Vector3.UP * 0.12, (u + v).normalized(), shade.darkened(0.2))


func _table_set() -> void:
	_bar("_", Vector3(-0.42, 0.7, 0), Vector3(0.42, 0.7, 0), 0.84, 0.05, Color("d9cfbd"))
	_bar("_", Vector3(-0.04, 0, 0), Vector3(0.04, 0, 0), 0.08, 0.7, Color("3a3532"))
	for k in 4:
		var a := TAU * k / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-d.z, 0, d.x) * 0.21
		_bar("_", d * 0.86 - t + Vector3.UP * 0.42, d * 0.86 + t + Vector3.UP * 0.42, 0.42, 0.05, Color("2f7f86"))
		_bar("_", d * 1.06 - t + Vector3.UP * 0.47, d * 1.06 + t + Vector3.UP * 0.47, 0.04, 0.4, Color("2f7f86"))
		for s: float in [-0.8, 0.8]:
			_bar("_", d * 0.86 + t * s, d * 0.86 + t * s + d * 0.03, 0.03, 0.42, Color("3a3532"))


func _spot(p: Vector2, yaw := 0.0, s := 1.0, lift := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), _v(p, _g(p) + lift))


func _copies(leaf_mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var cloth := Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.85, true)
	var cream: Array[Transform3D] = []
	for p in data.parasols:
		cream.append(_spot(Vector2(p[0], -float(p[1])), 0.73))
	_instances("AxisParasols", _proto(_square_parasol), cream, cloth, Color("f2ecdc"), 500.0)
	var clusters: Array[Transform3D] = []
	for p in data.straw:
		clusters.append(_spot(Vector2(p[0], -float(p[1])), rng.randf() * TAU))
	_instances("StrawClusters", _proto(_straw_cluster), clusters, Pbr.surface(Pbr.L_PALM_BARK, 0.6, 1.0, 0.95, true), Color.WHITE, 900.0)
	# Bàn ghế ngoài trời cạnh các chòi, dưới dù kem.
	var sets: Array[Transform3D] = []
	var blue: Array[Transform3D] = []
	for t in cream:
		sets.append(t)
	var rects: Array[PackedVector2Array] = []
	for k in data.kiosks:
		rects.append(_line(k.ring))
	for r in rects:
		var c := (r[0] + r[2]) * 0.5
		for i in 4:
			var m := (r[i] + r[(i + 1) % 4]) * 0.5
			var d := (m - c).normalized()
			var t := d.orthogonal()
			for s: float in [-2.2, 2.2]:
				var p := m + d * 3.6 + t * s
				if not covers(p) or _busy(p, rects):
					continue
				sets.append(_spot(p, rng.randf() * TAU))
				if rng.randf() < 0.55:
					blue.append(_spot(p, rng.randf() * TAU))
	_instances("AxisTables", _proto(_table_set), sets, cloth, Color.WHITE, 160.0)
	_instances("AxisUmbrellas", _proto(_canvas_umbrella), blue, cloth, Color("2c5fae"), 420.0)
	# Bụi cây trong bồn; bồn sau khán đài dốc nên bụi nằm theo mặt đất dốc.
	var gc := Vector2(data.garden.center[0], -float(data.garden.center[1]))
	var bushes: Array[Transform3D] = []
	for s in data.shrubs:
		var p := Vector2(s[0], -float(s[1]))
		var lift := -0.05
		if float(s[2]) > 0.4:
			lift = lerpf(1.42, 0.4, clampf((p.distance_to(gc) - 21.05) / 5.05, 0.0, 1.0))
		bushes.append(_spot(p, rng.randf() * TAU, rng.randf_range(0.75, 1.3), lift))
	_instances("Shrubs", _shrub_mesh(), bushes, leaf_mat, Color.WHITE, 170.0)
	# Người đi dạo.
	var beds: Array[PackedVector2Array] = []
	for b in data.beds:
		beds.append(_line(b.ring))
	var bowl := Vector2(data.bowl.center[0], -float(data.bowl.center[1]))
	var tries := 0
	var made := 0
	var free := func(p: Vector2) -> bool:
		if not covers(p) or p.distance_to(bowl) < 27.5 or _busy(p, rects) or terrain.lake_level_at(p.x, p.y) > -INF:
			return false
		if p.distance_to(gc) > 17.0 and p.distance_to(gc) < 27.0:
			return false
		for q in beds:
			if Geometry2D.is_point_in_polygon(p, q):
				return false
		return true
	while made < 120 and tries < 3000:
		tries += 1
		var b: PackedVector2Array = _blocks[rng.randi() % 7]
		var p := b[rng.randi() % b.size()].lerp(b[rng.randi() % b.size()], rng.randf())
		if not free.call(p):
			continue
		var shirt: Color = Crowd.SHIRTS[rng.randi() % Crowd.SHIRTS.size()]
		var kind: String = Crowd.ADULTS[rng.randi() % Crowd.ADULTS.size()]
		var at := _spot(p, 0.0, 1.0).origin
		if made % 5 < 2: # đi dạo: đoạn thẳng trống, bám mặt sân từng mét
			var way := Vector2.from_angle(rng.randf() * TAU)
			var path := PackedVector3Array([at])
			for m in range(1, 21):
				var q := p + way * m
				if not free.call(q):
					break
				var next := _spot(q, 0.0, 1.0).origin
				if absf(next.y - path[-1].y) > 0.12:
					break
				path.append(next)
			if path.size() > 5:
				Crowd.add(kind, path, 0.0, false, shirt)
				made += 1
				continue
		if made % 5 == 2:
			Crowd.add_group(at, 2 + rng.randi() % 2, rng)
			made += 2
		else:
			Crowd.add(kind, PackedVector3Array([at]), rng.randf() * TAU, false, shirt)
			made += 1


func _busy(p: Vector2, rects: Array[PackedVector2Array]) -> bool:
	for r in rects:
		var c := (r[0] + r[2]) * 0.5
		if p.distance_to(c) < r[0].distance_to(r[2]) * 0.5 + 0.6:
			for q in Geometry2D.offset_polygon(r, 1.2):
				if Geometry2D.is_point_in_polygon(p, q):
					return true
	return false


## Tuyến đi thử: xuống bậc lòng chảo, vòng quanh hồ, lên phía bên kia; dọc trục qua vườn tròn ra quảng trường quạt; bậc ven kênh.
func _test_walks() -> void:
	var c := Vector2(data.bowl.center[0], -float(data.bowl.center[1]))
	var y := _g(c + Vector2(34, 0))
	var low := y - float(data.bowl.depth) + 0.15
	var a: Array = data.bowl.stairs
	var run := PackedVector3Array([_v(c + _dir(a[1]) * 30.0, y), _v(c + _dir(a[1]) * 25.7, y), _v(c + _dir(a[1]) * 20.4, low), _v(c + _dir(a[1]) * 18.4, low)])
	for k in range(1, 12):
		run.append(_v(c + _dir(lerpf(a[1], a[2], k / 11.0)) * 18.4, low))
	run.append(_v(c + _dir(a[2]) * 20.4, low))
	run.append(_v(c + _dir(a[2]) * 25.7, y))
	run.append(_v(c + _dir(a[2]) * 30.0, y))
	walk_paths.append(["Đài phun: xuống bậc bắc, lên bậc tây", run])
	var g := Vector2(data.garden.center[0], -float(data.garden.center[1]))
	var spine := PackedVector3Array()
	for p: Vector2 in [g + _dir(34.0) * 29.0, g + _dir(34.0) * 15.0, g + _dir(34.0) * 9.0, g, g + _dir(221.0) * 9.0, g + _dir(221.0) * 15.0, g + _dir(221.0) * 29.0]:
		spine.append(_v(p, _g(p)))
	walk_paths.append(["Vườn tròn: đi xuyên qua giữa", spine])
	var j: Dictionary = data.jetty
	var jc := Vector2(j.c[0], -float(j.c[1]))
	var d := (Vector2(j.tip[0], -float(j.tip[1])) - jc).normalized()
	walk_paths.append(["Bậc ngồi ven kênh", PackedVector3Array([_v(jc + d * 26.0, 2.12), _v(jc + d * 22.9, 2.12), _v(jc + d * 19.5, 0.62), _v(jc + d * 17.0, 0.64)])])
