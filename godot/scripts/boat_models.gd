class_name BoatModels
extends PortDetails
## Thuyền của vịnh Lan Hạ, dựng một lần thành mẫu rồi nhân bản (chung lưới, nhẹ máy): tàu gỗ hai tầng, tàu trắng hai tầng, du thuyền ba tầng, thuyền mui bạt,
## ca nô, kayak, thuyền nan. Kiểu dáng xem từ ảnh khách chụp ở bến Bèo và ảnh vệ tinh (chỉ để nhìn); kích thước tàu: đo mái trên ảnh Esri (±1 m).
## ESTIMATED: cao độ các tầng, bố trí khoang, bàn ghế. TRANG TRÍ: màu từng chiếc, đồ trên boong. Không ghi tên thuyền thật.
## Dùng:  var yard := BoatModels.new(); yard.setup();  var n := yard.boat("go_do")   # gốc ở mớn nước, mũi về +x; đặt bằng `n.transform = yard.berth(p, d)`

const D := 1.2 # m trên mặt nước: sàn boong chính của tàu hai tầng
const U := 3.62 # sàn boong trên
const RED_FLAG := Color("d02a22")

## Bộ màu và kiểu từng mẫu. `kind`: tour (hai tầng), cruise (ba tầng), launch (mui bạt), cano, kayak, sampan.
const STYLES := {
	"go_do": {"kind": "tour", "L": 28.0, "hull": "5b2a1c", "lower": "3a1c14", "house": "6d3422", "trim": "8a4a2c", "deck": "8c6a48", "roof": "7a3324", "stripe": "d9b23c", "wood": true, "masts": true, "canopy": 1.0},
	"go_nau": {"kind": "tour", "L": 23.0, "hull": "4a2f20", "lower": "2f1d15", "house": "5b3b28", "trim": "7d5736", "deck": "7f6246", "roof": "5e4632", "stripe": "c9913a", "wood": true, "masts": false, "canopy": 0.8},
	"go_cam": {"kind": "tour", "L": 33.0, "hull": "8f4d22", "lower": "55301a", "house": "a05c2c", "trim": "b8783f", "deck": "9a734b", "roof": "a9622f", "stripe": "f0e2bd", "wood": true, "masts": true, "canopy": 0.55},
	"trang_la": {"kind": "tour", "L": 33.0, "hull": "e9eae6", "lower": "2d5f49", "house": "eceded", "trim": "f3f3f0", "deck": "4f8a4d", "roof": "eef0ee", "stripe": "2f7d4c", "wood": false, "masts": false, "canopy": 0.6},
	"trang_do": {"kind": "tour", "L": 36.0, "hull": "ecece8", "lower": "8f2a22", "house": "eeeeea", "trim": "f3f3f0", "deck": "a7462f", "roof": "e9e6df", "stripe": "c23a2c", "wood": false, "masts": true, "canopy": 0.7},
	"trang_xanh": {"kind": "tour", "L": 30.0, "hull": "e8ebec", "lower": "23558c", "house": "e9edef", "trim": "f2f4f4", "deck": "6f93ad", "roof": "3f78b0", "stripe": "2b69ae", "wood": false, "masts": false, "canopy": 1.0},
	"du_thuyen": {"kind": "cruise", "L": 44.0},
	"mui_xanh": {"kind": "launch", "L": 11.0, "hull": "2f6f9a", "lower": "7b3324", "deck": "8a6f52", "roof": "2f66a4"},
	"mui_la": {"kind": "launch", "L": 9.6, "hull": "7a4b2e", "lower": "4a2c1c", "deck": "8a6f52", "roof": "3b7d53"},
	"mui_trang": {"kind": "launch", "L": 12.4, "hull": "e7e8e4", "lower": "2b5b86", "deck": "9a8a72", "roof": "e6e3d8"},
	"ca_no": {"kind": "cano", "L": 8.4, "hull": "eeefec", "lower": "1f5fa8", "roof": "26436b"},
	"ca_no_do": {"kind": "cano", "L": 7.6, "hull": "eeefec", "lower": "b6332a", "roof": "e8e6de"},
	"kayak_cam": {"kind": "kayak", "hull": "e2702a"},
	"kayak_vang": {"kind": "kayak", "hull": "e7b92f"},
	"thuyen_nan": {"kind": "sampan"},
}
## Chỗ người lái đứng (tọa độ thuyền) và nửa dài, nửa rộng vỏ của thuyền lái được.
const HELM := {"mui_xanh": Vector3(2.35, 0.42, 0.0), "ca_no": Vector3(0.55, 0.40, 0.0)}

var _made := {} # tên mẫu -> Node3D gốc
var _small := false # đang vẽ chi tiết nhỏ: chỉ hiện khi tới gần


func setup() -> void:
	_rng.seed = 771
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/bulb.gdshader")
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.85
	cloth.backlight_enabled = true
	cloth.backlight = Color(0.16, 0.16, 0.16)
	var pane := StandardMaterial3D.new()
	pane.vertex_color_use_as_albedo = true
	pane.vertex_color_is_srgb = true
	pane.roughness = 0.08
	pane.metallic_specular = 0.7
	_mats = {"trim": paint(8.0, 2.5, 0.25, 0.42, 0.0), "wood": paint(10.0, 1.1, 0.42, 0.55, 0.17), "plain": cloth, "glass": pane, "bulb": glow}
	_mats["fine"] = _mats.trim
	_mats["steel"] = _mats.trim
	night_mats = [glow]


static func paint(layer: float, metres: float, strength: float, rough: float, plank: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Pbr.shader("boat_paint")
	for e: Array in [["layer", layer], ["metres", metres], ["strength", strength], ["rough", rough], ["plank", plank]]:
		m.set_shader_parameter(e[0], e[1])
	return m


func _tri(mat: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	super("fine" if _small and mat == "trim" else mat, a, b, c, n, col)


## Chỗ đậu: p là điểm Godot (x, z), d hướng mũi thuyền trên mặt bằng Godot.
func berth(p: Vector2, d: Vector2, heel := 0.0) -> Transform3D:
	return _stand(p, d, -0.25) * Transform3D(Basis(Vector3.RIGHT, heel), Vector3.ZERO)


## Một chiếc thuyền theo mẫu `key` (nhân bản, chung lưới và va chạm). `ghost`: bỏ thân va chạm tĩnh (thuyền lái được tự có thân riêng).
func boat(key: String, ghost := false) -> Node3D:
	if not _made.has(key):
		_made[key] = _build(key)
	var n: Node3D = (_made[key] as Node3D).duplicate()
	if ghost:
		for c in n.get_children():
			if c is StaticBody3D:
				n.remove_child(c)
				c.free()
	return n


## Xong việc: bỏ các mẫu gốc (bản nhân đã dùng chung lưới nên vẫn còn).
func clear() -> void:
	for k in _made:
		(_made[k] as Node3D).free()
	_made.clear()


func _build(key: String) -> Node3D:
	var o: Dictionary = STYLES[key]
	_hit = PackedVector3Array()
	_xf = Transform3D.IDENTITY
	_small = false
	_begin(_mats.keys())
	match String(o.kind):
		"tour": _tour(o)
		"cruise": _cruise(o)
		"launch": _launch(o)
		"cano": _cano(o)
		"kayak": _kayak(Color(o.hull))
		"sampan": _nan()
	_small = false
	var big := float(o.get("L", 4.0)) > 20.0
	_finish(_mats, "M", 3600.0 if big else 1500.0, ["fine", "steel", "bulb", "glass"])
	var root := Node3D.new()
	root.name = key
	for c in get_children():
		remove_child(c)
		root.add_child(c)
		if c is MeshInstance3D:
			match String(c.name).trim_prefix("M_"):
				"fine", "steel": c.visibility_range_end = 330.0 if big else 160.0
				"bulb": c.visibility_range_end = 900.0
	return root


# ---------- vỏ, boong ----------

## Nửa rộng của vỏ ở cao độ y tại mặt cắt q.
func _beam_at(q: Array, y: float) -> float:
	return lerpf(q[2], q[1], sqrt(clampf((y - float(q[4])) / maxf(float(q[3]) - float(q[4]), 0.01), 0.0, 1.0)))


## Mặt cắt nội suy tại x.
func _cut_at(st: Array, x: float) -> Array:
	for i in st.size() - 1:
		if x <= float(st[i + 1][0]) or i == st.size() - 2:
			var t := clampf((x - float(st[i][0])) / (float(st[i + 1][0]) - float(st[i][0])), 0.0, 1.0)
			return range(5).map(func(k: int) -> float: return lerpf(st[i][k], st[i + 1][k], t))
	return st[0]


## Vỏ tàu có mạn chắn, nẹp mép, sàn boong, vạch sơn, va chạm. `floor_y`: sàn giữa tàu; `rail`: lan can trên mạn; `gates`: x các cửa lên xuống.
func _shell(st: Array, hull: Color, lower: Color, belt: float, floor_y: float, deck: Color, trim: Color, stripe: Color, wood: bool, rail: float, gates: Array) -> void:
	var skin := "wood" if wood else "trim"
	_hull(st, hull, lower, belt, skin)
	for i in st.size() - 1:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		var ya := maxf(floor_y, float(a[3]) - 0.42)
		var yb := maxf(floor_y, float(b[3]) - 0.42)
		var wa := _beam_at(a, ya) - 0.05
		var wb := _beam_at(b, yb) - 0.05
		_quad("wood", Vector3(a[0], ya, -wa), Vector3(b[0], yb, -wb), Vector3(b[0], yb, wb), Vector3(a[0], ya, wa), Vector3.UP, deck)
		_solid(Vector3(a[0], ya, -wa), Vector3(b[0], yb, -wb), Vector3(b[0], yb, wb), Vector3(a[0], ya, wa))
		for s: float in [-1.0, 1.0]:
			var e0 := Vector3(a[0], a[3], s * float(a[1]))
			var e1 := Vector3(b[0], b[3], s * float(b[1]))
			# mặt trong mạn chắn, nẹp mép
			_quad(skin, Vector3(a[0], ya, s * wa), Vector3(b[0], yb, s * wb), e1 - Vector3(0, 0, s * 0.07), e0 - Vector3(0, 0, s * 0.07), Vector3(0, 0, -s), trim)
			_strip(e0, e1, 0.17, 0.09, trim, skin)
			var m0 := Vector3(a[0], float(a[3]) - 0.36, s * (_beam_at(a, float(a[3]) - 0.36) + 0.02))
			var m1 := Vector3(b[0], float(b[3]) - 0.36, s * (_beam_at(b, float(b[3]) - 0.36) + 0.02))
			_strip(m0, m1, 0.10, 0.12, stripe, "trim")
			var g := gates.filter(func(x: float) -> bool: return x > float(a[0]) and x < float(b[0]))
			var stops := [0.0, 1.0]
			if not g.is_empty(): # cửa mạn: chừa 1,5 m lối bước sang cầu tàu
				var t: float = (float(g[0]) - float(a[0])) / (float(b[0]) - float(a[0]))
				var half := 0.8 / (float(b[0]) - float(a[0]))
				stops = [0.0, t - half, t + half, 1.0]
			for k in range(0, stops.size(), 2):
				var r0 := e0.lerp(e1, stops[k])
				var r1 := e0.lerp(e1, stops[k + 1])
				if rail > 0.0:
					_small = true
					_rail_run(r0, r1, rail, trim)
					_small = false
				_wall_hit(r0, r1, maxf(rail, 0.5))
			_solid(Vector3(a[0], -0.9, s * _beam_at(a, 0.0)), Vector3(b[0], -0.9, s * _beam_at(b, 0.0)), e1, e0)
	var z0: Array = st[0]
	_solid(Vector3(z0[0], -0.9, -z0[2]), Vector3(z0[0], -0.9, z0[2]), Vector3(z0[0], z0[3], z0[1]), Vector3(z0[0], z0[3], -z0[1]))


## Nẹp chữ nhật nằm dọc mép.
func _strip(a: Vector3, b: Vector3, w: float, h: float, col: Color, mat: String) -> void:
	_bar(mat, a - Vector3.UP * h * 0.5, b - Vector3.UP * h * 0.5, w, h, col)


## Lan can: cọc 1,3 m một chiếc, hai thanh ngang.
func _rail_run(a: Vector3, b: Vector3, h: float, col: Color) -> void:
	var len := a.distance_to(b)
	if len < 0.3:
		return
	var n := maxi(1, roundi(len / 1.3))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_box3("trim", p - Vector3(0.025, 0, 0.025), p + Vector3(0.025, h, 0.025), col)
	for q: float in ([0.45, 1.0] if h < 0.7 else [0.30, 0.65, 1.0]):
		_bar("trim", a + Vector3.UP * (h * q - 0.03), b + Vector3.UP * (h * q - 0.03), 0.05 if q < 1.0 else 0.075, 0.045, col)


## Lan can con tiện gỗ quanh boong trên.
func _turned_run(a: Vector3, b: Vector3, h: float, col: Color) -> void:
	var len := a.distance_to(b)
	var n := maxi(2, roundi(len / 0.42))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		var big := k % 5 == 0
		var w := 0.045 if big else 0.026
		_box3("trim", p - Vector3(w, 0, w), p + Vector3(w, h if big else h - 0.05, w), col)
	for q: float in [0.10, h - 0.05]:
		_bar("trim", a + Vector3.UP * q, b + Vector3.UP * q, 0.09, 0.06, col)


func _solid_rail(a: Vector3, b: Vector3, h := 1.0) -> void:
	_wall_hit(a, b, h)


# ---------- đồ trên boong ----------

func _lounger(p: Vector3, col: Color) -> void:
	_box3("trim", p + Vector3(-0.95, 0.24, -0.32), p + Vector3(0.45, 0.32, 0.32), Color("d8cdb6"))
	_box3("trim", p + Vector3(-0.92, 0.32, -0.30), p + Vector3(0.42, 0.40, 0.30), col)
	var a := p + Vector3(0.42, 0.34, 0)
	var b := p + Vector3(0.95, 0.82, 0)
	_quad("trim", a - Vector3(0, 0, 0.3), a + Vector3(0, 0, 0.3), b + Vector3(0, 0, 0.3), b - Vector3(0, 0, 0.3), Vector3(-0.67, 0.74, 0), col)
	_quad("trim", a - Vector3(0, 0.07, 0.3), a + Vector3(0, -0.07, 0.3), b + Vector3(0, -0.07, 0.3), b - Vector3(0, 0.07, 0.3), Vector3(0.67, -0.74, 0), Color("d8cdb6"))
	for x: float in [-0.85, 0.35]:
		for z: float in [-0.27, 0.27]:
			_box3("trim", p + Vector3(x - 0.03, 0, z - 0.03), p + Vector3(x + 0.03, 0.25, z + 0.03), Color("cbbfa6"))


## Bàn ăn chữ nhật và hai ghế băng (dọc trục x).
func _mess_table(p: Vector3, l: float, wood: Color, cloth: Color) -> void:
	_box3("trim", p + Vector3(-l * 0.5, 0.70, -0.36), p + Vector3(l * 0.5, 0.75, 0.36), cloth)
	_box3("trim", p + Vector3(-l * 0.38, 0, -0.05), p + Vector3(l * 0.38, 0.70, 0.05), wood)
	for s: float in [-1.0, 1.0]:
		_box3("trim", p + Vector3(-l * 0.5, 0.40, minf(s * 0.52, s * 0.86)), p + Vector3(l * 0.5, 0.45, maxf(s * 0.52, s * 0.86)), wood.lightened(0.08))
		for x: float in [-0.42, 0.42]:
			_box3("trim", p + Vector3(x * l - 0.03, 0, minf(s * 0.55, s * 0.82)), p + Vector3(x * l + 0.03, 0.40, maxf(s * 0.55, s * 0.82)), wood)
	for k in 4: # bát đĩa, ly
		var q := p + Vector3(lerpf(-l * 0.36, l * 0.36, k / 3.0), 0.75, 0.2 if k % 2 else -0.2)
		_tube(q, q + Vector3.UP * 0.03, 0.05, 0.09, Color("f4f4f0"), "trim", 7)
		_tube(q + Vector3(0.14, 0, 0.05), q + Vector3(0.14, 0.12, 0.05), 0.03, 0.035, Color("cfe0e4"), "trim", 5)


func _coil(p: Vector3, r: float, col: Color) -> void:
	for k in 3:
		for j in 10:
			var a := TAU * j / 10.0
			var b := TAU * (j + 1) / 10.0
			var q := r * (1.0 - 0.22 * k)
			_tube(p + Vector3(cos(a) * q, 0.04 + 0.05 * k, sin(a) * q), p + Vector3(cos(b) * q, 0.04 + 0.05 * k, sin(b) * q), 0.035, 0.035, col, "trim", 4, false)


func _bitt(p: Vector3) -> void:
	for x: float in [-0.14, 0.14]:
		_tube(p + Vector3(x, 0, 0), p + Vector3(x, 0.32, 0), 0.05, 0.05, Color("33383b"), "trim", 7)
	_bar("trim", p + Vector3(-0.22, 0.22, 0), p + Vector3(0.22, 0.22, 0), 0.06, 0.05, Color("33383b"))


func _ensign(p: Vector3, h: float, w: float) -> void:
	var was := _xf
	_flag(Vector2(p.x, p.z), p.y, h, Vector2(-1, 0), w, RED_FLAG, true)
	_xf = was


# ---------- tàu hai tầng (gỗ hoặc trắng) ----------

func _tour(o: Dictionary) -> void:
	var L: float = o.L
	var h := L * 0.5
	var B := L * 0.075 + 1.15 # nửa bề ngang
	var wood: bool = o.wood
	var skin := "wood" if wood else "trim"
	var hull := Color(o.hull)
	var house := Color(o.house)
	var trim := Color(o.trim)
	var deck := Color(o.deck)
	var st := [[-h, B * 0.80, B * 0.58, 1.72, -0.25], [-h * 0.84, B * 0.94, B * 0.74, 1.62, -0.75], [-h * 0.25, B, B * 0.82, 1.56, -0.95], [h * 0.30, B * 0.98, B * 0.76, 1.60, -0.95],
		[h * 0.58, B * 0.83, B * 0.50, 1.82, -0.85], [h * 0.78, B * 0.58, B * 0.24, 2.16, -0.5], [h * 0.92, B * 0.27, B * 0.07, 2.52, 0.15], [h * 1.02, 0.07, 0.03, 2.92, 1.35]]
	var gate := h * 0.44
	_shell(st, hull, Color(o.lower), 0.30, D, deck, trim, Color(o.stripe), wood, 0.52, [-h * 0.80, gate])
	# sống mũi và bánh lái
	_strut(Vector3(h * 0.93, -0.2, 0), Vector3(h * 1.05, 3.15, 0), 0.16, trim)
	# nhà khoang tầng dưới
	var c0 := -h * 0.60
	var c1 := h * 0.36
	var W := B - 0.74
	var bays := maxi(4, roundi((c1 - c0) / 1.55))
	var top := U - 0.12
	for s: float in [-1.0, 1.0]:
		for k in bays:
			var x0 := lerpf(c0, c1, float(k) / bays)
			var x1 := lerpf(c0, c1, float(k + 1) / bays)
			var z0 := minf(s * W, s * (W - 0.07))
			var z1 := maxf(s * W, s * (W - 0.07))
			_box3(skin, Vector3(x0, D, z0), Vector3(x1, D + 0.72, z1), house)
			_box3(skin, Vector3(x0, D + 1.86, z0), Vector3(x1, top, z1), house)
			_box3("trim", Vector3(x0 - 0.06, D + 0.72, minf(s * (W + 0.03), s * (W - 0.10))), Vector3(x0 + 0.06, D + 1.86, maxf(s * (W + 0.03), s * (W - 0.10))), trim)
			if not wood: # kính tối
				_quad("glass", Vector3(x0, D + 0.72, s * (W - 0.03)), Vector3(x1, D + 0.72, s * (W - 0.03)), Vector3(x1, D + 1.86, s * (W - 0.03)), Vector3(x0, D + 1.86, s * (W - 0.03)), Vector3(0, 0, s), Color("26343b"))
			else: # cửa chớp lật lên và rèm
				_small = true
				_quad("plain", Vector3(x0 + 0.08, D + 1.84, s * (W + 0.02)), Vector3(x1 - 0.08, D + 1.84, s * (W + 0.02)), Vector3(x1 - 0.08, D + 1.98, s * (W + 0.50)), Vector3(x0 + 0.08, D + 1.98, s * (W + 0.50)), Vector3(0, 1, 0), trim)
				_quad("plain", Vector3(x0 + 0.08, D + 1.86, s * (W - 0.09)), Vector3(x0 + 0.34, D + 1.86, s * (W - 0.09)), Vector3(x0 + 0.24, D + 0.78, s * (W - 0.09)), Vector3(x0 + 0.08, D + 0.78, s * (W - 0.09)), Vector3(0, 0, s), Color("efe6d2"))
				_small = false
		_box3("trim", Vector3(c0, D + 0.68, minf(s * (W + 0.05), s * (W - 0.1))), Vector3(c1, D + 0.74, maxf(s * (W + 0.05), s * (W - 0.1))), trim)
		_wall_hit(Vector3(c0, D, s * W), Vector3(c1, D, s * W), 2.3)
	for x: float in [c0, c1]: # vách trước, sau: cửa giữa 1,1 m
		for s: float in [-1.0, 1.0]:
			_box3(skin, Vector3(x - 0.04, D, minf(s * 0.55, s * W)), Vector3(x + 0.04, D + 0.85, maxf(s * 0.55, s * W)), house)
			_quad("glass", Vector3(x, D + 0.85, s * 0.62), Vector3(x, D + 0.85, s * (W - 0.1)), Vector3(x, D + 1.86, s * (W - 0.1)), Vector3(x, D + 1.86, s * 0.62), Vector3(signf(x - c0 - 0.1), 0, 0), Color("26343b"))
			_box3("trim", Vector3(x - 0.05, D, minf(s * 0.55, s * 0.64)), Vector3(x + 0.05, top, maxf(s * 0.55, s * 0.64)), trim)
			_wall_hit(Vector3(x, D, s * 0.58), Vector3(x, D, s * W), 2.3)
		_box3(skin, Vector3(x - 0.04, D + 1.95, -W), Vector3(x + 0.04, top, W), house)
	# bên trong: hai dãy bàn ăn, quầy cuối khoang, đèn trần
	_small = true
	var rows := maxi(2, int((c1 - c0 - 3.4) / 2.0))
	for k in rows:
		for s: float in [-1.0, 1.0]:
			_mess_table(Vector3(c1 - 1.5 - 2.0 * k, D, s * (W - 0.98)), 1.35, Color("6b4227"), Color("f2efe6"))
	_box3("trim", Vector3(c0 + 0.5, D, W - 1.0), Vector3(c0 + 2.0, D + 1.0, W - 0.45), Color("7a4b2c"))
	_box3("trim", Vector3(c0 + 0.45, D + 1.0, W - 1.06), Vector3(c0 + 2.05, D + 1.05, W - 0.4), Color("d9d4c6"))
	for k in 5:
		_beer(Vector3(c0 + 0.7 + 0.24 * k, D + 1.05, W - 0.7), [Color("2f6b43"), Color("8a5a22"), Color("c9d6d8")][k % 3])
	_small = false
	for k in rows + 1:
		var p := Vector3(lerpf(c0 + 0.9, c1 - 0.9, float(k) / rows), top - 0.16, 0)
		_box3("bulb", p - Vector3(0.14, 0.05, 0.14), p + Vector3(0.14, 0.03, 0.14), Color("ffe3ad"))
	# boong trên
	var u0 := -h * 0.76
	var u1 := h * 0.47
	var UB := B - 0.10
	_box3("trim", Vector3(u0, U - 0.14, -UB), Vector3(u1, U - 0.02, UB), trim)
	_quad("wood", Vector3(u0 + 0.05, U, -UB + 0.05), Vector3(u1 - 0.05, U, -UB + 0.05), Vector3(u1 - 0.05, U, UB - 0.05), Vector3(u0 + 0.05, U, UB - 0.05), Vector3.UP, deck)
	_solid(Vector3(u0, U, -UB), Vector3(u1, U, -UB), Vector3(u1, U, UB), Vector3(u0, U, UB))
	for s: float in [-1.0, 1.0]: # cột đỡ dọc lối đi mạn
		for k in 6:
			var x := lerpf(u0 + 0.3, u1 - 0.3, k / 5.0)
			_box3("trim", Vector3(x - 0.04, D, s * (UB - 0.12) - 0.04), Vector3(x + 0.04, U - 0.14, s * (UB - 0.12) + 0.04), trim)
	# cầu thang trắng ở đuôi (ảnh): từ boong đuôi lên boong trên
	var sx := u0 - 2.75
	var sz := UB - 1.25
	for k in 9:
		var x := lerpf(sx, u0, k / 9.0)
		var y := lerpf(D, U, (k + 1) / 10.0)
		_box3("trim", Vector3(x, y - 0.05, sz - 0.42), Vector3(x + 0.30, y, sz + 0.42), Color("f2f2ee"))
	for s: float in [-0.44, 0.44]:
		_strut(Vector3(sx, D + 0.05, sz + s), Vector3(u0 + 0.02, U - 0.02, sz + s), 0.10, Color("f2f2ee"))
		_small = true
		for k in 4:
			var q := Vector3(lerpf(sx, u0, k / 3.0), lerpf(D, U, k / 3.0), sz + s)
			_box3("trim", q - Vector3(0.02, 0, 0.02), q + Vector3(0.02, 0.95, 0.02), Color("f2f2ee"))
		_strut(Vector3(sx, D + 0.95, sz + s), Vector3(u0, U + 0.95, sz + s), 0.05, Color("f2f2ee"))
		_small = false
		_solid(Vector3(sx, D, sz + s), Vector3(u0, U, sz + s), Vector3(u0, U + 1.0, sz + s), Vector3(sx, D + 1.0, sz + s))
	_solid(Vector3(sx - 0.1, D - 0.05, sz - 0.42), Vector3(u0 + 0.05, U, sz - 0.42), Vector3(u0 + 0.05, U, sz + 0.42), Vector3(sx - 0.1, D - 0.05, sz + 0.42))
	# lan can boong trên
	_small = true
	var run := _turned_run if wood else _rail_run
	for s: float in [-1.0, 1.0]:
		run.call(Vector3(u0, U, s * (UB - 0.08)), Vector3(u1, U, s * (UB - 0.08)), 0.95, trim if wood else Color("f4f5f3"))
		_wall_hit(Vector3(u0, U, s * (UB - 0.08)), Vector3(u1, U, s * (UB - 0.08)), 1.0)
	run.call(Vector3(u1, U, -UB + 0.08), Vector3(u1, U, UB - 0.08), 0.95, trim if wood else Color("f4f5f3"))
	_wall_hit(Vector3(u1, U, -UB), Vector3(u1, U, UB), 1.0)
	run.call(Vector3(u0, U, -UB + 0.08), Vector3(u0, U, sz - 0.5), 0.95, trim if wood else Color("f4f5f3"))
	_wall_hit(Vector3(u0, U, -UB), Vector3(u0, U, sz - 0.5), 1.0)
	_small = false
	# buồng lái
	var w0 := h * 0.17
	var w1 := h * 0.37
	_wheelhouse(w0, w1, minf(1.35, W * 0.62), house, trim, skin)
	# mái che boong trên
	var roof := Color(o.roof)
	var r0 := u0 + 0.5
	var r1 := lerpf(r0 + 3.0, w0 - 0.25, float(o.canopy))
	_awning(r0, r1, UB - 0.35, roof, trim, wood)
	_small = true
	var under := maxi(2, int((r1 - r0 - 1.0) / 2.1))
	for k in under: # bàn ghế dưới mái
		for s: float in [-1.0, 1.0]:
			_mess_table(Vector3(r0 + 1.4 + 2.1 * k, U, s * (UB - 1.55)), 1.3, Color("6b4227"), Color("f2efe6") if wood else Color("dfe6e8"))
	var bare := w0 - 0.3 - r1
	for k in int(bare / 1.0): # ghế nằm phơi nắng ở phần hở
		for s: float in [-1.0, 1.0]:
			if k % 2 == 0:
				_lounger(Vector3(r1 + 1.1 + 1.05 * k, U, s * (UB - 1.0)), Color("e9e3d2") if k % 4 else Color("5b86a8"))
	for s: float in [-1.0, 1.0]: # phao cứu sinh trên lan can, lốp chống va bên mạn
		for k in 4:
			_buoy(Vector3(lerpf(u0 + 1.4, u1 - 1.4, k / 3.0), U + 0.52, s * (UB - 0.03)), Vector3(0, 0, s))
		for k in 7:
			var x := lerpf(-h * 0.78, h * 0.5, k / 6.0)
			var q := _cut_at(st, x)
			_tire(Vector3(x, 0.72, s * (_beam_at(q, 0.72) - 0.02)), Vector3(0, 0, s), 0.36)
			_strut(Vector3(x, 1.05, s * (_beam_at(q, 1.05) + 0.06)), Vector3(x, float(q[3]) + 0.05, s * float(q[1])), 0.03, Color("8b7a5c"))
	# mũi: tời neo, cọc bích, cuộn dây, chậu cây; đuôi: bếp, thùng nước
	var fy := 1.75
	_tube(Vector3(h * 0.70, fy - 0.1, -0.35), Vector3(h * 0.70, fy - 0.1 + 0.55, -0.35), 0.16, 0.12, Color("42484b"), "trim", 8)
	_tube(Vector3(h * 0.70, fy + 0.18, -0.55), Vector3(h * 0.70, fy + 0.18, 0.35), 0.13, 0.13, Color("5a6063"), "trim", 8)
	_bitt(Vector3(h * 0.80, fy + 0.02, 0))
	_coil(Vector3(h * 0.60, D + 0.22, 0.9), 0.34, Color("c9b27c"))
	for s: float in [-1.0, 1.0]:
		_bitt(Vector3(-h * 0.92, D + 0.02, s * B * 0.55))
	_box3("trim", Vector3(-h * 0.95, D, -B * 0.5), Vector3(-h * 0.80, D + 0.9, -0.2), Color("b9bcb8"))
	_box3("trim", Vector3(-h * 0.95, D + 0.9, -B * 0.52), Vector3(-h * 0.79, D + 0.94, -0.18), Color("dfe0dc"))
	_tank_lying(Vector3(-h * 0.70, U, -UB + 0.9))
	_strut(Vector3(h * 0.97, 2.55, 0), Vector3(h * 1.22, -0.1, 0.25), 0.04, Color("8b7a5c")) # dây neo
	_small = false
	_ensign(Vector3(-h + 0.12, 1.7, 0), 2.3, 1.15)
	if o.masts:
		_mast(Vector3(h * 0.44, U, 0), 7.6 + L * 0.06, Vector3(h * 1.0, 2.9, 0), Vector3(-h * 0.32, U + 2.6, 0), trim)
		_mast(Vector3(-h * 0.32, U, 0), 6.4 + L * 0.05, Vector3(h * 0.30, U + 2.6, 0), Vector3(-h * 0.98, 1.9, 0), trim)


func _tank_lying(p: Vector3) -> void:
	_tube(p + Vector3(-0.7, 0.55, 0), p + Vector3(0.7, 0.55, 0), 0.42, 0.42, Color("3f73b5"), "trim", 12)
	_tube(p + Vector3(0.7, 0.55, 0), p + Vector3(-0.7, 0.55, 0), 0.42, 0.42, Color("3f73b5"), "trim", 12)
	for x: float in [-0.45, 0.45]:
		_box3("trim", p + Vector3(x - 0.05, 0, -0.35), p + Vector3(x + 0.05, 0.2, 0.35), Color("6b6f70"))


func _wheelhouse(x0: float, x1: float, w: float, wall: Color, trim: Color, skin: String) -> void:
	for s: float in [-1.0, 1.0]:
		_box3(skin, Vector3(x0, U, minf(s * w, s * (w - 0.06))), Vector3(x1, U + 0.95, maxf(s * w, s * (w - 0.06))), wall)
		_quad("glass", Vector3(x0 + 0.1, U + 0.95, s * (w - 0.02)), Vector3(x1, U + 0.95, s * (w - 0.02)), Vector3(x1 - 0.12, U + 1.82, s * (w - 0.02)), Vector3(x0 + 0.1, U + 1.82, s * (w - 0.02)), Vector3(0, 0, s), Color("22303a"))
		for x: float in [x0 + 0.05, (x0 + x1) * 0.5, x1 - 0.05]:
			_box3("trim", Vector3(x - 0.05, U, s * w - 0.05), Vector3(x + 0.05, U + 2.0, s * w + 0.05), trim)
		_wall_hit(Vector3(x0, U, s * w), Vector3(x1, U, s * w), 2.0)
	_box3(skin, Vector3(x1 - 0.06, U, -w), Vector3(x1, U + 1.0, w), wall)
	_quad("glass", Vector3(x1 - 0.02, U + 1.0, -w + 0.05), Vector3(x1 - 0.02, U + 1.0, w - 0.05), Vector3(x1 - 0.14, U + 1.85, w - 0.05), Vector3(x1 - 0.14, U + 1.85, -w + 0.05), Vector3(1, 0.1, 0).normalized(), Color("22303a"))
	_box3(skin, Vector3(x0, U, -w), Vector3(x0 + 0.06, U + 2.0, -0.4), wall)
	_box3(skin, Vector3(x0, U + 1.9, -w), Vector3(x0 + 0.06, U + 2.0, w), wall)
	_wall_hit(Vector3(x1, U, -w), Vector3(x1, U, w), 2.0)
	_wall_hit(Vector3(x0, U, -w), Vector3(x0, U, -0.4), 2.0)
	_extrude("trim", PackedVector2Array([Vector2(x0 - 0.35, U + 1.98), Vector2(x1 + 0.45, U + 1.94), Vector2(x1 + 0.25, U + 2.12), Vector2(x0 - 0.25, U + 2.14)]), w + 0.28, trim, 0.12)
	_small = true
	_tube(Vector3(x1 - 0.55, U + 1.05, 0), Vector3(x1 - 0.42, U + 1.10, 0), 0.34, 0.34, Color("5a3a24"), "trim", 12) # vô lăng
	_box3("trim", Vector3(x1 - 0.40, U, -0.6), Vector3(x1 - 0.1, U + 0.95, 0.6), Color("6b4a30"))
	_tube(Vector3((x0 + x1) * 0.5, U + 2.12, 0), Vector3((x0 + x1) * 0.5, U + 3.6, 0), 0.05, 0.035, Color("eeeeea"), "trim", 6)
	_bar("trim", Vector3((x0 + x1) * 0.5, U + 3.0, -0.7), Vector3((x0 + x1) * 0.5, U + 3.0, 0.7), 0.05, 0.05, Color("eeeeea"))
	_box3("trim", Vector3((x0 + x1) * 0.5 - 0.06, U + 3.25, -0.42), Vector3((x0 + x1) * 0.5 + 0.06, U + 3.36, 0.42), Color("f4f4f2"))
	_small = false
	for e: Array in [[0.7, "58d07a"], [-0.7, "e2483a"], [0.0, "ffe9bd"]]: # đèn mạn xanh, đỏ, đèn cột
		var p := Vector3((x0 + x1) * 0.5, U + (3.02 if e[0] != 0.0 else 3.62), e[0])
		_box3("bulb", p - Vector3(0.06, 0.02, 0.06), p + Vector3(0.06, 0.1, 0.06), Color(e[1]))
	if skin == "wood":
		_eyes(x1)


## Hai mắt thuyền vẽ ở mạn mũi (tục ghe thuyền Việt Nam).
func _eyes(x: float) -> void:
	for s: float in [-1.0, 1.0]:
		var c := Vector3(x + 0.02, U + 1.42, s * 0.0)
		if s > 0.0:
			_quad("trim", c + Vector3(0, -0.06, -0.3), c + Vector3(0, -0.06, 0.3), c + Vector3(0.0, 0.0, 0.3), c + Vector3(0.0, 0.0, -0.3), Vector3(1, 0, 0), Color("d9b23c"))


## Mái che: gỗ lợp phẳng có diềm hoặc bạt căng vòm; cột, xà, dây đèn.
func _awning(x0: float, x1: float, w: float, roof: Color, trim: Color, wood: bool) -> void:
	var y := U + 2.28
	var n := maxi(2, roundi((x1 - x0) / 2.4))
	for k in n + 1:
		var x := lerpf(x0 + 0.15, x1 - 0.15, float(k) / n)
		for s: float in [-1.0, 1.0]:
			_box3("trim", Vector3(x - 0.045, U, s * w - 0.045), Vector3(x + 0.045, y, s * w + 0.045), trim)
			_wall_hit(Vector3(x - 0.05, U, s * w), Vector3(x + 0.05, U, s * w), 2.0)
			_small = true
			_strut(Vector3(x, y - 0.35, s * w), Vector3(x, y, s * (w - 0.4)), 0.05, trim)
			_small = false
		_bar("trim", Vector3(x, y - 0.06, -w), Vector3(x, y - 0.06, w), 0.07, 0.08, trim)
	const K := 6
	var rise := 0.34 if wood else 0.46
	var over := w + 0.30
	for k in K: # vòm thoai thoải theo bề ngang
		var a := lerpf(-1.0, 1.0, float(k) / K)
		var b := lerpf(-1.0, 1.0, float(k + 1) / K)
		var ya := y + rise * (1.0 - a * a)
		var yb := y + rise * (1.0 - b * b)
		var nn := Vector3(0, over * (b - a), -(yb - ya)).normalized()
		var p := [Vector3(x0 - 0.3, ya, a * over), Vector3(x1 + 0.3, ya, a * over), Vector3(x1 + 0.3, yb, b * over), Vector3(x0 - 0.3, yb, b * over)]
		var up := Vector3.UP * 0.05
		_quad("trim", p[0] + up, p[1] + up, p[2] + up, p[3] + up, nn, roof)
		_quad("trim", p[0], p[1], p[2], p[3], -nn, roof.lightened(0.18) if wood else Color("e7e5dc"))
		for e: Array in [[p[0], p[3], -1.0], [p[1], p[2], 1.0]]:
			_quad("trim", Vector3(e[0]) - up, Vector3(e[1]) - up, Vector3(e[1]) + up, Vector3(e[0]) + up, Vector3(e[2], 0, 0), trim)
	for s: float in [-1.0, 1.0]:
		_strip(Vector3(x0 - 0.3, y + 0.0, s * over), Vector3(x1 + 0.3, y + 0.0, s * over), 0.05, 0.16, trim, "trim")
		var m := maxi(2, roundi((x1 - x0) / 0.9))
		for k in m + 1: # dây đèn diềm mái
			var p := Vector3(lerpf(x0, x1, float(k) / m), y - 0.16 - 0.05 * (k % 2), s * (over - 0.04))
			_box3("bulb", p - Vector3(0.035, 0.05, 0.035), p + Vector3(0.035, 0.03, 0.035), Color("ffdf9c"))


## Cột buồm gỗ, buồm cuộn, dây chằng.
func _mast(p: Vector3, h: float, fore: Vector3, aft: Vector3, col: Color) -> void:
	var top := p + Vector3.UP * h
	_tube(p, top, 0.13, 0.07, col.darkened(0.15), "trim", 9)
	_tube(top, top + Vector3.UP * 0.16, 0.10, 0.03, Color("d9b23c"), "trim", 8)
	for q: Vector3 in [fore, aft]:
		_strut(top - Vector3.UP * 0.2, q, 0.025, Color("4a4038"))
	_small = true
	for s: float in [-1.0, 1.0]:
		for k in 2:
			_strut(top - Vector3.UP * (0.5 + 0.8 * k), p + Vector3(0.5 * k - 0.3, 0.9, s * 2.6), 0.022, Color("4a4038"))
	var boom := p + Vector3(-0.1, 3.05, 0)
	_tube(boom, boom + Vector3(-3.6, 0.25, 0), 0.06, 0.05, col, "trim", 7)
	for k in 7: # buồm nâu cuộn trên xà
		var a := boom + Vector3(-0.2 - 0.47 * k, 0.17, 0)
		_tube(a, a + Vector3(-0.47, 0.03, 0), 0.13 + 0.03 * (k % 2), 0.16 - 0.03 * (k % 2), Color("8f4a2a"), "trim", 8)
	_small = false


# ---------- du thuyền ba tầng ----------

func _cruise(o: Dictionary) -> void:
	var L: float = o.L
	var h := L * 0.5
	var B := 4.3
	var white := Color("eff1f0")
	var black := Color("23282c")
	var st := [[-h, B * 0.90, B * 0.72, 1.9, -0.4], [-h * 0.80, B, B * 0.84, 1.9, -1.1], [h * 0.35, B, B * 0.78, 2.0, -1.2], [h * 0.60, B * 0.84, B * 0.50, 2.25, -1.1], [h * 0.80, B * 0.55, B * 0.22, 2.6, -0.7],
		[h * 0.94, B * 0.22, B * 0.05, 2.95, 0.2], [h * 1.02, 0.08, 0.03, 3.25, 1.6]]
	_shell(st, white, Color("1c3247"), 0.35, 1.4, Color("a48a68"), white, Color("26323c"), false, 0.5, [h * 0.50])
	# ba tầng: thu dần về đuôi và mũi, dải kính liền, ban công
	var floors := [[-h * 0.90, h * 0.42, B - 0.45, 1.4, 4.0], [-h * 0.82, h * 0.34, B - 0.55, 4.12, 6.6], [-h * 0.40, h * 0.18, B - 1.3, 6.72, 9.0]]
	for i in floors.size():
		var f: Array = floors[i]
		var x0: float = f[0]
		var x1: float = f[1]
		var w: float = f[2]
		var y0: float = f[3]
		var y1: float = f[4]
		_extrude("trim", PackedVector2Array([Vector2(x0, y0), Vector2(x1 + 1.3, y0), Vector2(x1 + 0.9, y0 + 0.62), Vector2(x0, y0 + 0.62)]), w, white)
		_extrude("glass", PackedVector2Array([Vector2(x0 + 0.05, y0 + 0.62), Vector2(x1 + 0.86, y0 + 0.62), Vector2(x1 + 0.1, y1 - 0.42), Vector2(x0 + 0.05, y1 - 0.42)]), w - 0.05, Color("1b262d"))
		_extrude("trim", PackedVector2Array([Vector2(x0 - 0.3, y1 - 0.42), Vector2(x1 + 0.55, y1 - 0.42), Vector2(x1 + 0.2, y1), Vector2(x0 - 0.3, y1)]), w + 0.42, white)
		_extrude("trim", PackedVector2Array([Vector2(x0 - 0.32, y1 - 0.16), Vector2(x1 + 0.36, y1 - 0.16), Vector2(x1 + 0.30, y1 - 0.06), Vector2(x0 - 0.32, y1 - 0.06)]), w + 0.45, black)
		var m := roundi((x1 - x0) / 3.2)
		for s: float in [-1.0, 1.0]:
			for k in m + 1:
				var x := lerpf(x0 + 0.1, x1 - 0.1, float(k) / m)
				_box3("trim", Vector3(x - 0.10, y0 + 0.6, minf(s * (w - 0.06), s * (w + 0.36))), Vector3(x + 0.10, y1 - 0.4, maxf(s * (w - 0.06), s * (w + 0.36))), white)
			_small = true
			if i > 0:
				_rail_run(Vector3(x0, y0, s * (w + 0.36)), Vector3(x1, y0, s * (w + 0.36)), 1.0, Color("d8dcde"))
			_small = false
			_wall_hit(Vector3(x0, y0 - 0.2, s * w), Vector3(x1 + 1.2, y0 - 0.2, s * w), y1 - y0 + 0.4)
			for k in m:
				var p := Vector3(lerpf(x0, x1, (k + 0.5) / m), y1 - 0.45, s * (w + 0.2))
				_box3("bulb", p - Vector3(0.12, 0.03, 0.06), p + Vector3(0.12, 0.01, 0.06), Color("ffe6bb"))
		for x: float in [x0, x1 + 1.0]:
			_wall_hit(Vector3(x, y0 - 0.2, -w), Vector3(x, y0 - 0.2, w), y1 - y0 + 0.4)
		_solid(Vector3(x0, y1, -w), Vector3(x1, y1, -w), Vector3(x1, y1, w), Vector3(x0, y1, w))
	# sàn nắng trên cùng: cỏ nhân tạo, ghế nằm, dù, mái khung, cột ăng ten
	var y: float = 6.62
	_quad("trim", Vector3(-h * 0.80, y, -B + 0.7), Vector3(-h * 0.41, y, -B + 0.7), Vector3(-h * 0.41, y, B - 0.7), Vector3(-h * 0.80, y, B - 0.7), Vector3.UP, Color("5f8f57"))
	_small = true
	for k in 5:
		for s: float in [-1.0, 1.0]:
			_lounger(Vector3(-h * 0.77 + 1.75 * k, y, s * 2.4), Color("f0ead9"))
	for s: float in [-1.0, 1.0]:
		_rail_run(Vector3(-h * 0.80, y, s * (B - 0.6)), Vector3(-h * 0.40, y, s * (B - 0.6)), 1.0, Color("d8dcde"))
		_rail_run(Vector3(-h * 0.38, 9.0, s * (B - 1.4)), Vector3(h * 0.16, 9.0, s * (B - 1.4)), 1.0, Color("d8dcde"))
	_rail_run(Vector3(-h * 0.80, y, -B + 0.6), Vector3(-h * 0.80, y, B - 0.6), 1.0, Color("d8dcde"))
	for k in 4:
		_lounger(Vector3(-h * 0.30 + 2.2 * k, 9.0, 1.6), Color("5b86a8"))
		_lounger(Vector3(-h * 0.30 + 2.2 * k, 9.0, -1.6), Color("f0ead9"))
	_bitt(Vector3(h * 0.80, 2.3, 0))
	_coil(Vector3(h * 0.66, 1.9, 0.8), 0.4, Color("d9d2bd"))
	for s: float in [-1.0, 1.0]:
		for k in 5:
			_buoy(Vector3(lerpf(-h * 0.7, h * 0.25, k / 4.0), 4.75, s * (B - 0.15)), Vector3(0, 0, s))
	_small = false
	_extrude("trim", PackedVector2Array([Vector2(h * 0.02, 9.0), Vector2(h * 0.10, 9.0), Vector2(h * 0.03, 11.6), Vector2(-h * 0.01, 11.6)]), 0.7, black)
	_box3("trim", Vector3(-h * 0.02, 11.6, -0.9), Vector3(h * 0.05, 11.75, 0.9), white)
	_box3("bulb", Vector3(h * 0.01, 11.75, -0.08), Vector3(h * 0.02, 11.95, 0.08), Color("fff1cf"))
	_ensign(Vector3(-h + 0.15, 1.9, 0), 2.6, 1.3)


# ---------- thuyền mui bạt ----------

## Thuyền nhỏ chở khách quanh bến: vỏ gỗ, hai băng ghế dọc, mui bạt, người lái đứng trước; máy ở khoang đuôi.
func _launch(o: Dictionary) -> void:
	var L: float = o.L
	var h := L * 0.5
	var B := L * 0.075 + 0.52
	var hull := Color(o.hull)
	var deck := Color(o.deck)
	var roof := Color(o.roof)
	var f := 0.42
	var st := [[-h, B * 0.80, B * 0.60, 0.98, -0.15], [-h * 0.72, B * 0.95, B * 0.76, 0.92, -0.38], [0.0, B, B * 0.80, 0.90, -0.45], [h * 0.42, B * 0.90, B * 0.60, 1.00, -0.42],
		[h * 0.70, B * 0.62, B * 0.30, 1.22, -0.25], [h * 0.90, B * 0.26, B * 0.08, 1.52, 0.2], [h * 1.03, 0.05, 0.02, 1.86, 1.0]]
	_shell(st, hull, Color(o.lower), 0.22, f, deck, Color("d8cdb0") if hull.v > 0.5 else hull.lightened(0.25), Color("f0ead6"), true, 0.0, [])
	_strut(Vector3(h * 0.92, 0.1, 0), Vector3(h * 1.06, 2.05, 0), 0.10, hull.darkened(0.2))
	for k in 9: # khung sườn
		var x := lerpf(-h * 0.85, h * 0.55, k / 8.0)
		var q := _cut_at(st, x)
		for s: float in [-1.0, 1.0]:
			_bar("trim", Vector3(x, f, s * (_beam_at(q, f) - 0.09)), Vector3(x, float(q[3]) - 0.05, s * (float(q[1]) - 0.09)), 0.07, 0.02, deck.darkened(0.25))
	# hai băng ghế dọc mạn bọc nệm, hộp phao dưới ghế
	var s0 := -h * 0.60
	var s1 := h * 0.32
	for s: float in [-1.0, 1.0]:
		_box3("wood", Vector3(s0, f, minf(s * (B - 0.62), s * (B - 0.20))), Vector3(s1, f + 0.40, maxf(s * (B - 0.62), s * (B - 0.20))), deck.darkened(0.12))
		var n := int((s1 - s0) / 0.62)
		for k in n:
			var x := lerpf(s0, s1, (k + 0.5) / n)
			_box3("trim", Vector3(x - 0.27, f + 0.40, minf(s * (B - 0.66), s * (B - 0.22))), Vector3(x + 0.27, f + 0.47, maxf(s * (B - 0.66), s * (B - 0.22))), Color("7a2f2a") if (k / 2) % 2 else Color("8f3a32"))
			_small = true
			if k % 2 == 0: # áo phao cam vắt trên lưng ghế
				var j := Vector3(x, f + 0.62, s * (B - 0.20))
				_box3("trim", j - Vector3(0.20, 0.10, 0.05), j + Vector3(0.20, 0.34, 0.05), Color("e8722a"))
				_box3("trim", j + Vector3(-0.21, 0.08, -0.06), j + Vector3(0.21, 0.13, 0.06), Color("e9e6da"))
			_small = false
		_solid(Vector3(s0, f + 0.45, s * (B - 0.66)), Vector3(s1, f + 0.45, s * (B - 0.66)), Vector3(s1, f + 0.45, s * B), Vector3(s0, f + 0.45, s * B))
		_wall_hit(Vector3(s0, f, s * (B - 0.66)), Vector3(s1, f, s * (B - 0.66)), 0.45)
	# khoang máy đuôi, ống khói, bánh lái
	_box3("wood", Vector3(-h * 0.92, f, -B * 0.55), Vector3(-h * 0.66, f + 0.62, B * 0.55), hull.lightened(0.12), true)
	_tube(Vector3(-h * 0.80, f + 0.6, B * 0.3), Vector3(-h * 0.80, f + 1.35, B * 0.3), 0.055, 0.055, Color("55504a"), "trim", 8)
	_box3("wood", Vector3(-h - 0.32, -0.45, -0.03), Vector3(-h - 0.02, 0.85, 0.03), hull.darkened(0.25))
	# bệ lái: vô lăng, cần ga, đồng hồ
	var c := h * 0.56
	_box3("wood", Vector3(c - 0.18, f, -0.42), Vector3(c + 0.18, f + 0.92, 0.42), hull.lightened(0.10), true)
	_helm_kit(Vector3(c - 0.20, f + 0.92, 0), 0.24)
	# mui bạt trên khung ống
	var m0 := -h * 0.66
	var m1 := h * 0.46
	var y := f + 2.12
	for k in 5:
		var x := lerpf(m0 + 0.05, m1 - 0.05, k / 4.0)
		var q := _cut_at(st, x)
		var w := float(q[1]) - 0.06
		for s: float in [-1.0, 1.0]:
			_tube(Vector3(x, float(q[3]) - 0.02, s * w), Vector3(x, y, s * (B - 0.10)), 0.026, 0.026, Color("c8cccd"), "trim", 6, false)
		for j in 6:
			var a := lerpf(-1.0, 1.0, j / 6.0)
			var b := lerpf(-1.0, 1.0, (j + 1) / 6.0)
			_strut(Vector3(x, y + 0.26 * (1 - a * a), a * (B - 0.1)), Vector3(x, y + 0.26 * (1 - b * b), b * (B - 0.1)), 0.04, Color("c8cccd"))
	for j in 8:
		var a := lerpf(-1.0, 1.0, j / 8.0)
		var b := lerpf(-1.0, 1.0, (j + 1) / 8.0)
		var ya := y + 0.03 + 0.26 * (1 - a * a)
		var yb := y + 0.03 + 0.26 * (1 - b * b)
		var bw := B + 0.02
		_quad("plain", Vector3(m0 - 0.2, ya, a * bw), Vector3(m1 + 0.25, ya, a * bw), Vector3(m1 + 0.25, yb, b * bw), Vector3(m0 - 0.2, yb, b * bw), Vector3(0, 1, (a + b) * 0.13).normalized(), roof)
	for s: float in [-1.0, 1.0]: # diềm bạt răng cưa, rèm cuộn
		var n := roundi((m1 - m0 + 0.45) / 0.5)
		for k in n:
			var x0 := lerpf(m0 - 0.2, m1 + 0.25, float(k) / n)
			var x1 := lerpf(m0 - 0.2, m1 + 0.25, float(k + 1) / n)
			var z := s * (B + 0.03)
			_quad("plain", Vector3(x0, y + 0.03, z), Vector3(x1, y + 0.03, z), Vector3(x1 - 0.06, y - 0.17, z), Vector3(x0 + 0.06, y - 0.17, z), Vector3(0, 0, s), roof.lightened(0.10) if k % 2 else roof)
	_small = true
	for s: float in [-1.0, 1.0]:
		for x: float in [-h * 0.5, 0.0, h * 0.42]:
			var q := _cut_at(st, x)
			_tire(Vector3(x, 0.42, s * (_beam_at(q, 0.42) - 0.01)), Vector3(0, 0, s), 0.25)
	_buoy(Vector3(m1 - 0.02, y - 0.28, B * 0.55), Vector3(1, 0, 0))
	_coil(Vector3(h * 0.74, 0.86, 0), 0.24, Color("c9b27c"))
	_bitt(Vector3(h * 0.86, 1.10, 0))
	_small = false
	for p: Vector3 in [Vector3(m1, y + 0.12, 0), Vector3(0, y - 0.02, 0), Vector3(-h * 0.45, y - 0.02, 0)]:
		_box3("bulb", p - Vector3(0.06, 0.05, 0.06), p + Vector3(0.06, 0.05, 0.06), Color("fff0cc"))
	_ensign(Vector3(-h + 0.08, 0.95, 0), 1.5, 0.7)


## Vô lăng, cần ga, mặt đồng hồ; c = giữa mép sau mặt bệ lái.
func _helm_kit(c: Vector3, r: float) -> void:
	var n := Vector3(-0.82, 0.57, 0)
	var x := Vector3(0, 0, 1)
	var y := n.cross(x).normalized()
	var hub := c + Vector3(-0.10, 0.10, 0)
	for k in 14:
		var a := TAU * k / 14.0
		var b := TAU * (k + 1) / 14.0
		_strut(hub + (x * cos(a) + y * sin(a)) * r, hub + (x * cos(b) + y * sin(b)) * r, 0.035, Color("2a2a2b"))
	for k in 3:
		var a := TAU * k / 3.0
		_strut(hub, hub + (x * cos(a) + y * sin(a)) * r, 0.025, Color("9a9ea0"))
	_strut(hub, c + Vector3(0.10, 0.0, 0), 0.05, Color("55595b"))
	_box3("trim", c + Vector3(0.02, 0.0, 0.20), c + Vector3(0.16, 0.06, 0.34), Color("2f3436"))
	_strut(c + Vector3(0.09, 0.04, 0.27), c + Vector3(0.02, 0.24, 0.27), 0.03, Color("d5d7d8"))
	for k in 3:
		var p := c + Vector3(0.10, 0.012, -0.30 + 0.13 * k)
		_tube(p - Vector3.UP * 0.01, p + Vector3.UP * 0.006, 0.05, 0.05, Color("f1f1ed") if k != 1 else Color("22282b"), "trim", 10)


# ---------- ca nô ----------

func _cano(o: Dictionary) -> void:
	var L: float = o.L
	var h := L * 0.5
	var B := L * 0.135
	var hull := Color(o.hull)
	var line := Color(o.lower)
	var f := 0.40
	var st := [[-h, B * 0.93, B * 0.78, 0.92, -0.25], [-h * 0.3, B, B * 0.80, 0.92, -0.35], [h * 0.25, B * 0.98, B * 0.70, 0.98, -0.32], [h * 0.58, B * 0.80, B * 0.40, 1.10, -0.18], [h * 0.82, B * 0.46, B * 0.13, 1.24, 0.12], [h * 1.0, 0.06, 0.02, 1.40, 0.75]]
	_shell(st, hull, line, 0.12, f, Color("b9a585"), hull, line, false, 0.0, [])
	_hull([[-h + 0.02, B * 0.945, B * 0.935, 0.56, 0.42], [h * 0.25, B * 0.985, B * 0.965, 0.62, 0.48], [h * 0.58, B * 0.76, B * 0.70, 0.76, 0.62], [h * 0.82, B * 0.40, B * 0.36, 0.96, 0.82]], line, line, 0.0)
	# boong mũi kín
	for i in range(3, st.size() - 1):
		var a: Array = st[i]
		var b: Array = st[i + 1]
		_quad("trim", Vector3(a[0], a[3], -a[1]), Vector3(b[0], b[3], -b[1]), Vector3(b[0], b[3], b[1]), Vector3(a[0], a[3], a[1]), Vector3(-0.1, 1, 0).normalized(), Color("e4e4de"))
	# kính chắn gió, bệ lái, ghế lái, ba hàng ghế khách
	var c := h * 0.36
	_box3("trim", Vector3(c - 0.16, f, -0.46), Vector3(c + 0.26, f + 0.86, 0.46), Color("dfe0dc"), true)
	_helm_kit(Vector3(c - 0.18, f + 0.86, 0), 0.19)
	for s: float in [-1.0, 0.0, 1.0]:
		var z0 := s * B * 0.62 - B * 0.29
		var z1 := s * B * 0.62 + B * 0.29
		_quad("glass", Vector3(c + 0.55, 1.02, z0), Vector3(c + 0.55, 1.02, z1), Vector3(c + 0.20, 1.58, z1), Vector3(c + 0.20, 1.58, z0), Vector3(0.85, 0.53, 0).normalized(), Color("33505c"))
		_quad("glass", Vector3(c + 0.54, 1.02, z0), Vector3(c + 0.54, 1.02, z1), Vector3(c + 0.19, 1.58, z1), Vector3(c + 0.19, 1.58, z0), Vector3(-0.85, -0.53, 0).normalized(), Color("33505c"))
		_strut(Vector3(c + 0.55, 1.0, z1), Vector3(c + 0.19, 1.60, z1), 0.035, Color("d7dadb"))
	for k in 3:
		var x := -h * 0.12 - 1.02 * k
		for s: float in [-1.0, 1.0]:
			var z := s * B * 0.50
			_box3("trim", Vector3(x - 0.25, f, z - B * 0.33), Vector3(x + 0.25, f + 0.36, z + B * 0.33), Color("dcdcd6"), true)
			_box3("trim", Vector3(x - 0.27, f + 0.36, z - B * 0.35), Vector3(x + 0.27, f + 0.46, z + B * 0.35), Color("f1efe6"))
			_box3("trim", Vector3(x - 0.32, f + 0.46, z - B * 0.35), Vector3(x - 0.20, f + 0.92, z + B * 0.35), Color("2f5f95") if line.b > line.r else Color("a13a30"))
	# mui bạt trên khung inox
	var m0 := -h * 0.80
	var m1 := h * 0.30
	var y := f + 2.05
	for x: float in [m0 + 0.1, (m0 + m1) * 0.5, m1 - 0.1]:
		for s: float in [-1.0, 1.0]:
			_tube(Vector3(x, 0.92, s * (B - 0.08)), Vector3(x + 0.05, y, s * (B - 0.22)), 0.022, 0.022, Color("d3d7d9"), "trim", 6, false)
		_strut(Vector3(x + 0.05, y, -B + 0.22), Vector3(x + 0.05, y, B - 0.22), 0.04, Color("d3d7d9"))
	for j in 4:
		var a := lerpf(-1.0, 1.0, j / 4.0)
		var b := lerpf(-1.0, 1.0, (j + 1) / 4.0)
		_quad("plain", Vector3(m0 - 0.1, y + 0.03 + 0.13 * (1 - a * a), a * (B - 0.1)), Vector3(m1 + 0.2, y + 0.03 + 0.13 * (1 - a * a), a * (B - 0.1)), Vector3(m1 + 0.2, y + 0.03 + 0.13 * (1 - b * b), b * (B - 0.1)), Vector3(m0 - 0.1, y + 0.03 + 0.13 * (1 - b * b), b * (B - 0.1)), Vector3.UP, Color(o.roof))
	for z: float in [-0.42, 0.42]: # hai máy đẩy ngoài
		_extrude_at(PackedVector2Array([Vector2(-h - 0.52, 0.55), Vector2(-h - 0.06, 0.55), Vector2(-h - 0.02, 1.18), Vector2(-h - 0.30, 1.32), Vector2(-h - 0.56, 1.12)]), z, 0.19, Color("24282b"))
		_extrude_at(PackedVector2Array([Vector2(-h - 0.40, -0.55), Vector2(-h - 0.18, -0.55), Vector2(-h - 0.12, 0.55), Vector2(-h - 0.42, 0.55)]), z, 0.06, Color("3a3f42"))
	_small = true
	for s: float in [-1.0, 1.0]: # tay vịn mũi
		_strut(Vector3(h * 0.50, 1.46, s * B * 0.80), Vector3(h * 0.80, 1.60, s * B * 0.46), 0.035, Color("d3d7d9"))
		_strut(Vector3(h * 0.80, 1.60, s * B * 0.46), Vector3(h * 0.96, 1.66, 0), 0.035, Color("d3d7d9"))
		for q: Vector3 in [Vector3(h * 0.50, 1.07, B * 0.82), Vector3(h * 0.80, 1.22, B * 0.47)]:
			_strut(Vector3(q.x, q.y, s * q.z), Vector3(q.x, q.y + 0.38, s * q.z), 0.03, Color("d3d7d9"))
	_buoy(Vector3(m0 + 0.02, 1.35, 0), Vector3(-1, 0, 0))
	_coil(Vector3(h * 0.70, 1.17, 0), 0.18, Color("d9d2bd"))
	_small = false
	_box3("bulb", Vector3(m1 + 0.1, y + 0.16, -0.05), Vector3(m1 + 0.2, y + 0.26, 0.05), Color("fff0cc"))
	_ensign(Vector3(-h + 0.10, 0.92, B * 0.7), 1.45, 0.6)


## Khối cạnh bên đặt lệch z.
func _extrude_at(prof: PackedVector2Array, z: float, half: float, col: Color) -> void:
	var was := _xf
	_xf = _xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, z))
	_extrude("trim", prof, half, col)
	_xf = was


# ---------- kayak, thuyền nan ----------

func _kayak(col: Color) -> void:
	const H := 1.95
	var st := [[-H, 0.05, 0.03, 0.26, 0.10], [-H * 0.75, 0.24, 0.15, 0.22, -0.04], [0.0, 0.38, 0.26, 0.20, -0.08], [H * 0.75, 0.24, 0.15, 0.24, -0.04], [H, 0.05, 0.03, 0.32, 0.14]]
	_hull(st, col, col.darkened(0.15), 0.02)
	for i in st.size() - 1:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		_quad("trim", Vector3(a[0], a[3], -a[1]), Vector3(b[0], b[3], -b[1]), Vector3(b[0], b[3], b[1]), Vector3(a[0], a[3], a[1]), Vector3.UP, col.lightened(0.05))
	for x: float in [-0.75, 0.55]:
		_box3("trim", Vector3(x - 0.40, 0.20, -0.25), Vector3(x + 0.40, 0.235, 0.25), Color("2a2c2e"))
		_box3("trim", Vector3(x - 0.42, 0.23, -0.20), Vector3(x - 0.35, 0.52, 0.20), Color("33373a"))
	_strut(Vector3(-0.9, 0.27, 0.30), Vector3(1.1, 0.27, 0.22), 0.03, Color("d8d8d2"))
	for x: float in [-0.95, 1.15]:
		_box3("trim", Vector3(x - 0.2, 0.25, 0.16), Vector3(x + 0.2, 0.28, 0.36), Color("e9c23a"))


func _nan() -> void:
	_hull([[-2.6, 0.62, 0.45, 0.55, -0.1], [0.0, 0.8, 0.55, 0.45, -0.2], [1.8, 0.6, 0.35, 0.55, -0.1], [2.9, 0.12, 0.05, 0.85, 0.25]], Color("4f7f9a"), Color("7a4a34"), 0.05, "wood")
	_box3("wood", Vector3(-2.4, 0.18, -0.55), Vector3(1.9, 0.24, 0.55), Color("7d654d"))
	_box3("wood", Vector3(-0.2, 0.32, -0.66), Vector3(0.1, 0.38, 0.66), Color("8d7358"))
	_strut(Vector3(-1.9, 0.42, 0.4), Vector3(1.7, 0.50, 0.3), 0.045, Color("b49a6c"))
	_solid(Vector3(-2.4, 0.24, -0.6), Vector3(1.9, 0.24, -0.6), Vector3(1.9, 0.24, 0.6), Vector3(-2.4, 0.24, 0.6))
