class_name BeoBay
extends BenBeo
## Mặt nước trước bến Bèo: nhà hàng nổi, bè cá làng chài Cái Bèo, tàu thuyền neo, phao luồng, cây trên hai đảo đá.
## Vị trí, hướng, cỡ, màu mái: lần theo ảnh Esri z18 (tools/ben_beo_rafts.txt, tools/ben_beo_islets.py -> data/beo_dao.json); phao: OpenStreetMap.
## Kiểu nhà bè, nhà hàng, tàu: ảnh khách chụp (chỉ để nhìn). ESTIMATED: chiều cao nhà nổi, chỗ bước chân. TRANG TRÍ: đồ đạc trên bè, người, thuyền nhỏ buộc cạnh bè.

const LEVEL := -0.25 # mực nước
const RAFT := 0.42 # mặt ván bè trên nước
const FLOOR := 0.62 # sàn nhà hàng nổi trên nước
const HUES := {"do": "96544a", "xam": "8d9494", "xanh": "54709c", "la": "3f7759", "ngoc": "5ba99c", "trang": "e4e4de", "kem": "d2c7a8", "cam": "b8663c", "tim": "958bab", "go": "7a6048", "nau": "6c4032"}
const WALLS := ["6f9fb4", "c9d3c2", "8fb39a", "d9cfae", "7f97b8", "b7a48a", "a9c2cc", "cfd4d2"]
## Nhà hàng nổi: tâm [x, bắc], góc trục dài (độ), dài, rộng, mái, nóc, điểm bờ của cầu dẫn, điểm chạm sàn.
const HOUSES := [
	{"c": [1183.5, 379.4], "a": -31.2, "l": 19.3, "w": 21.5, "roof": "46699a", "top": "39434a", "from": [1146.4, 385.4, 2.3], "to": [1174.2, 384.6]},
	{"c": [1163.0, 322.5], "a": -40.0, "l": 22.6, "w": 21.0, "roof": "8c4a3f", "top": "8e2f25", "from": [1134.6, 357.4, 2.3], "to": [1149.6, 334.0]},
	{"c": [1133.2, 310.0], "a": -53.0, "l": 23.4, "w": 10.2, "roof": "8a4d40", "top": "8a4d40", "from": [1119.4, 351.4, 2.3], "to": [1126.0, 318.8]},
	{"c": [1226.0, 647.5], "a": 90.0, "l": 28.0, "w": 27.0, "roof": "8c4a3f", "top": "9fc4d4", "from": [1193.4, 637.4, 2.44], "to": [1212.8, 640.0]},
	{"c": [1220.5, 617.0], "a": 0.0, "l": 30.0, "w": 21.0, "roof": "a5653a", "top": "a5653a", "from": [1189.6, 622.0, 2.44], "to": [1205.8, 619.4], "open": true},
]
## Tàu thuyền: mẫu, x, bắc, hướng mũi (đông, bắc).
const FLEET := [
	["go_do", 1203.6, 454.6, 27.0, -8.0], ["go_nau", 1217.4, 465.0, 16.0, -12.0], ["mui_trang", 1205.0, 444.6, 1.0, 0.05], ["mui_la", 1191.0, 448.4, 1.0, -0.06], ["ca_no_do", 1166.0, 451.4, 0.35, 1.0], ["ca_no", 1184.4, 476.6, 1.0, 0.24],
	["mui_la", 1175.4, 554.6, 0.45, 1.0], ["mui_xanh", 1183.6, 545.4, 1.0, 0.1],
	["trang_la", 1309.6, 416.5, 0.0, 1.0], ["go_cam", 1318.8, 417.0, 0.02, 1.0], ["trang_do", 1328.6, 445.0, -0.03, -1.0], ["du_thuyen", 1403.5, 406.5, 17.0, -43.0], ["ca_no", 1413.6, 421.0, 1.0, 0.4],
	["trang_xanh", 1257.0, 340.0, 12.0, 40.0], ["trang_la", 1279.6, 335.0, 0.12, 1.0], ["trang_xanh", 1303.5, 323.5, 23.0, -29.0], ["go_do", 1333.0, 341.0, 14.0, 32.0], ["trang_la", 1358.0, 313.0, 16.0, 28.0],
	["trang_xanh", 1284.0, 641.0, 14.0, 22.0], ["trang_la", 1329.0, 579.0, 18.0, 32.0], ["du_thuyen", 1359.0, 770.0, 42.0, 23.0],
	["trang_xanh", 1508.4, 721.0, 0.02, 1.0], ["trang_la", 1516.4, 721.0, 0.02, 1.0], ["trang_xanh", 1524.4, 721.0, 0.02, 1.0], ["go_nau", 1570.4, 715.4, 0.16, 1.0], ["trang_xanh", 1578.6, 716.0, 0.16, 1.0],
	["mui_trang", 1184.0, 306.6, 1.0, 0.8], ["mui_xanh", 1218.6, 690.2, 0.9, 0.2], ["mui_trang", 1230.6, 693.6, 1.0, 0.3], ["mui_la", 1281.0, 437.0, 0.4, 1.0], ["go_nau", 1378.0, 318.0, 0.5, 1.0],
	["mui_la", 1351.0, 801.0, 1.0, 0.5], ["mui_xanh", 1343.6, 1010.0, 0.0, -1.0], ["mui_trang", 1565.6, 1177.0, 0.05, 1.0], ["mui_trang", 1512.0, 1164.0, 1.0, -0.35], ["mui_la", 1339.6, 1177.4, -0.3, 1.0], ["go_nau", 1578.3, 862.0, 1.0, -0.05], ["mui_xanh", 1702.0, 1131.0, 0.5, 1.0],
	["thuyen_nan", 1303.0, 822.0, 0.1, 1.0], ["thuyen_nan", 1270.6, 1276.0, 0.6, -1.0], ["thuyen_nan", 1288.6, 1247.4, 0.6, -1.0], ["thuyen_nan", 1592.0, 923.0, 1.0, -0.6], ["thuyen_nan", 1634.0, 1098.6, 1.0, -0.3],
]

## Thuyền người chơi lái được, đậu hai bên phao: mẫu, x, bắc, hướng mũi.
const PLAYABLE := [["mui_xanh", 1182.9, 458.4, -0.219, -0.976], ["ca_no", 1194.1, 468.0, 0.245, 0.970]]

var fleet: Array = []
var yard: BoatModels
var isle := {}
var _berths: Array = [] # [mẫu, tâm Godot, hướng, nửa dài, nửa rộng]
var _late := {} # chi tiết nhỏ của từng cụm: [khung, hàm]
var _cell := ""
var _feasts: Array = []
var _stands: Array = [] # chỗ người đứng trên bè, tàu


func raise_part(leaf_mat: Material, noise: Texture2D, car_mat: Material) -> void:
	if not _setup(leaf_mat, noise, car_mat) or not FileAccess.file_exists("res://data/beo_dao.json"):
		return
	_rng.seed = 5150
	isle = JSON.parse_string(FileAccess.get_file_as_string("res://data/beo_dao.json"))
	var net := StandardMaterial3D.new() # lưới che lồng cá: tấm mỏng trong mờ, sẫm
	net.vertex_color_use_as_albedo = true
	net.vertex_color_is_srgb = true
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.cull_mode = BaseMaterial3D.CULL_DISABLED
	net.roughness = 0.9
	net.render_priority = 1 # vẽ sau mặt nước (nước cũng thuộc lớp trong suốt)
	_mats["net"] = net
	yard = BoatModels.new()
	yard.setup()
	night_mats.append_array(yard.night_mats)
	for i in HOUSES.size():
		_cell = "House%d" % i
		_part(_cell, _restaurant.bind(HOUSES[i], i), 2600.0)
	var groups := {}
	for r: Array in isle.rafts + [[1169.5, 357.0, 8.0, 24.0, 21.0, [["xanh", -0.55, 0.1, 6.0, 6.0]]], [1204.0, 586.0, -4.0, 26.0, 20.0, [["xanh", -0.72, 0.1, 6.0, 7.0]]]]:
		var key := "%d_%d" % [floori(float(r[0]) / 130.0), floori(float(r[1]) / 130.0)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(r)
	for key: String in groups:
		_cell = "Raft" + key
		_part(_cell, _village.bind(groups[key]), 2600.0)
	_cell = "Dock"
	_part("Dock", _beach_dock, 1400.0)
	_part("Marks", _channel_marks, 2600.0)
	for key: String in _late:
		_part(key + "Fit", _fit.bind(_late[key]), 260.0)
	_boats()
	for key: String in ["net"]:
		for c in get_children():
			if str(c.name).ends_with("_" + key):
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				c.visibility_range_end = 700.0
	for c in get_children(): # sàn bè sát mặt nước: bóng đổ không thấy được, bỏ cho nhẹ
		if c is MeshInstance3D and str(c.name).begins_with("BeoRaft") and str(c.name).get_slice("_", 1) in ["wood", "glass", "trim"]:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_multi("BeoFeast", _proto(_feast), _feasts, 60.0, 0.0, 150.0, false, PackedColorArray(), PackedColorArray(), _mats.trim)
	_jungle()
	_people_afloat()
	yard.clear()
	yard.free()


func _fit(list: Array) -> void:
	for e: Array in list:
		_xf = e[0]
		(e[1] as Callable).call()


## Hoãn việc vẽ chi tiết nhỏ sang khối chỉ hiện khi tới gần.
func _later(make: Callable) -> void:
	if not _late.has(_cell):
		_late[_cell] = []
	_late[_cell].append([_xf, make])


func _afloat(c: Array, deg: float) -> Transform3D:
	var a := deg_to_rad(deg)
	return _stand(_g(c), Vector2(cos(a), -sin(a)), LEVEL)


# ---------- khối dùng chung trên nước ----------

## Mái hai dốc có nóc chạy theo trục x (hoặc z), kèm trán hồi.
func _gable(lo: Vector2, hi: Vector2, y: float, rise: float, over: float, along_x: bool, roof: Color, wall: Color) -> void:
	var a := lo - Vector2(over, over)
	var b := hi + Vector2(over, over)
	var m := (a + b) * 0.5
	var p := func(s: float, t: float, h: float) -> Vector3: return Vector3(s, h, t) if along_x else Vector3(t, h, s)
	var s0 := a.x if along_x else a.y
	var s1 := b.x if along_x else b.y
	var t0 := a.y if along_x else a.x
	var t1 := b.y if along_x else b.x
	var mid := m.y if along_x else m.x
	var drop := rise * over / maxf(mid - t0, 0.1)
	for g: float in [-1.0, 1.0]:
		var t := t0 if g < 0.0 else t1
		var n: Vector3 = (p.call(0.0, g * (rise + drop), mid - t0) as Vector3).normalized()
		n = Vector3(n.x, absf(n.y), n.z)
		_quad("sheet", p.call(s0, t, y - drop), p.call(s1, t, y - drop), p.call(s1, mid, y + rise), p.call(s0, mid, y + rise), n, roof)
		_bar("trim", p.call(s0, t, y - drop - 0.05), p.call(s1, t, y - drop - 0.05), 0.05, 0.10, roof.darkened(0.25))
	var w0 := lo.y if along_x else lo.x
	var w1 := hi.y if along_x else hi.x
	for e: Array in [[lo.x if along_x else lo.y, -1.0], [hi.x if along_x else hi.y, 1.0]]:
		_tri("wall", p.call(e[0], w0, y), p.call(e[0], w1, y), p.call(e[0], mid, y + rise * 0.96), p.call(e[1], 0.0, 0.0), wall)
	_solid(p.call(s0, t0, y - drop), p.call(s1, t0, y - drop), p.call(s1, mid, y + rise), p.call(s0, mid, y + rise))
	_solid(p.call(s0, t1, y - drop), p.call(s1, t1, y - drop), p.call(s1, mid, y + rise), p.call(s0, mid, y + rise))


## Phuy nhựa nằm ngang làm phao, dọc theo trục x hoặc z.
func _drum(c: Vector3, along_x: bool, col: Color, l := 0.92, r := 0.29) -> void:
	var d := Vector3(l * 0.5, 0, 0) if along_x else Vector3(0, 0, l * 0.5)
	_tube(c - d, c + d, r, r, col, "trim", 8)
	_tube(c + d, c - d, r * 0.98, r * 0.98, col, "trim", 8)


func _lantern(p: Vector3, col: Color) -> void:
	for k in 3:
		_tube(p + Vector3.UP * (0.22 - 0.15 * k), p + Vector3.UP * (0.07 - 0.15 * k), [0.08, 0.17, 0.17][k], [0.17, 0.17, 0.08][k], col, "bulb", 8, false)
	_strut(p + Vector3.UP * 0.22, p + Vector3.UP * 0.5, 0.012, Color("3a2a20"))


func _feast() -> void: # bàn tròn khăn trắng, sáu ghế gỗ, bát đĩa
	_lathe(Vector3.ZERO, Vector3(0, 0.76, 0), [[0.0, 0.30], [0.05, 0.10], [0.72, 0.09], [0.72, 0.74], [0.97, 0.76], [1.0, 0.74], [1.0, 0.0]], Color("efece2"), 1.0, 14)
	_lathe(Vector3(0, 0.76, 0), Vector3(0, 0.83, 0), [[0.0, 0.36], [1.0, 0.36], [1.0, 0.0]], Color("8a4a2c"), 1.0, 12)
	for k in 6:
		var a := TAU * k / 6.0
		var o := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-o.z, 0, o.x)
		_lathe(o * 0.56 + Vector3.UP * 0.76, o * 0.56 + Vector3.UP * 0.79, [[0.0, 0.08], [1.0, 0.12], [1.0, 0.0]], Color("f7f7f4"), 1.0, 7)
		var c := o * 1.08
		var col := Color("6e4128")
		_quad("_", c - t * 0.21 - o * 0.2 + Vector3.UP * 0.45, c + t * 0.21 - o * 0.2 + Vector3.UP * 0.45, c + t * 0.21 + o * 0.2 + Vector3.UP * 0.45, c - t * 0.21 + o * 0.2 + Vector3.UP * 0.45, Vector3.UP, col.lightened(0.12))
		for s: float in [-0.19, 0.19]:
			_limb(c + t * s - o * 0.18, c + t * s - o * 0.18 + Vector3.UP * 0.45, 0.022, 0.022, col)
			_limb(c + t * s + o * 0.19, c + t * s + o * 0.24 + Vector3.UP * 0.98, 0.022, 0.018, col)
		for g: float in [1.0, -1.0]:
			_quad("_", c - t * 0.2 + o * 0.215 + Vector3.UP * 0.62, c + t * 0.2 + o * 0.215 + Vector3.UP * 0.62, c + t * 0.2 + o * 0.24 + Vector3.UP * 0.98, c - t * 0.2 + o * 0.24 + Vector3.UP * 0.98, -o * g, col)


# ---------- nhà hàng nổi ----------

func _restaurant(e: Dictionary, k: int) -> void:
	_xf = _afloat(e.c, e.a)
	var frame := _xf
	var hl := float(e.l) * 0.5
	var hw := float(e.w) * 0.5
	var y := FLOOR
	var roof := Color(e.roof)
	var beam := Color("5a3a26")
	var open: bool = e.get("open", false)
	# sàn gỗ, dầm, phao
	_quad("wood", Vector3(-hl, y, -hw), Vector3(hl, y, -hw), Vector3(hl, y, hw), Vector3(-hl, y, hw), Vector3.UP, Color("8f7352"))
	for i in int(hl * 2.0 / 0.5): # khe ván
		var x := -hl + 0.5 * (i + 1)
		_quad("wood", Vector3(x - 0.012, y + 0.004, -hw), Vector3(x + 0.012, y + 0.004, -hw), Vector3(x + 0.012, y + 0.004, hw), Vector3(x - 0.012, y + 0.004, hw), Vector3.UP, Color("4a3a2b"))
	for s: float in [-1.0, 1.0]:
		_box3("wood", Vector3(-hl, y - 0.22, minf(s * hw, s * (hw - 0.16))), Vector3(hl, y - 0.004, maxf(s * hw, s * (hw - 0.16))), beam)
		_box3("wood", Vector3(minf(s * hl, s * (hl - 0.16)), y - 0.22, -hw), Vector3(maxf(s * hl, s * (hl - 0.16)), y - 0.004, hw), beam)
	_solid(Vector3(-hl, y, -hw), Vector3(hl, y, -hw), Vector3(hl, y, hw), Vector3(-hl, y, hw))
	for q: Array in [[Vector3(-hl, 0, -hw), Vector3(hl, 0, -hw)], [Vector3(hl, 0, -hw), Vector3(hl, 0, hw)], [Vector3(hl, 0, hw), Vector3(-hl, 0, hw)], [Vector3(-hl, 0, hw), Vector3(-hl, 0, -hw)]]:
		_solid(q[0] + Vector3.UP * y, q[1] + Vector3.UP * y, q[1] - Vector3.UP * 0.9, q[0] - Vector3.UP * 0.9)
	_later(func() -> void:
		for s: float in [-1.0, 1.0]:
			for i in int(hl * 2.0 / 1.15):
				_drum(Vector3(-hl + 0.7 + 1.15 * i, 0.10, s * (hw - 0.34)), true, Color("2f62a8") if (i + k) % 4 else Color("d9dcda"))
			for i in int(hw * 2.0 / 1.15):
				_drum(Vector3(s * (hl - 0.34), 0.10, -hw + 0.7 + 1.15 * i), false, Color("2f62a8") if (i + k) % 5 else Color("d9dcda")))
	# chỗ cầu dẫn chạm sàn và bậc lên thuyền: chừa lan can
	var hit := frame.affine_inverse() * _v(_g(e.to), LEVEL)
	var ex := Vector2(clampf(hit.x, -hl, hl), clampf(hit.z, -hw, hw))
	var edge := 0 # 0: x-, 1: x+, 2: z-, 3: z+
	var far := [hit.x + hl, hl - hit.x, hit.z + hw, hw - hit.z]
	for i in 4:
		if far[i] < far[edge]:
			edge = i
	var opp: int = [1, 0, 3, 2][edge]
	var corners := [[Vector3(-hl, y, -hw), Vector3(-hl, y, hw)], [Vector3(hl, y, -hw), Vector3(hl, y, hw)], [Vector3(-hl, y, -hw), Vector3(hl, y, -hw)], [Vector3(-hl, y, hw), Vector3(hl, y, hw)]]
	var inn := [Vector3(0.1, 0, 0), Vector3(-0.1, 0, 0), Vector3(0, 0, 0.1), Vector3(0, 0, -0.1)]
	for i in 4:
		var a: Vector3 = corners[i][0] + inn[i]
		var b: Vector3 = corners[i][1] + inn[i]
		var gap := -1.0
		if i == edge:
			gap = (ex.y + hw) / (2.0 * hw) if i < 2 else (ex.x + hl) / (2.0 * hl)
		elif i == opp:
			gap = 0.5
		var g := 1.15 / a.distance_to(b)
		var runs := [[0.0, 1.0]] if gap < 0.0 else [[0.0, gap - g], [gap + g, 1.0]]
		for r: Array in runs:
			if float(r[1]) - float(r[0]) < 0.02:
				continue
			var p := a.lerp(b, r[0])
			var q := a.lerp(b, r[1])
			_wall_hit(p, q, 1.0)
			_later(_balustrade.bind(p, q, Color("7a4c30") if k % 2 else Color("e9e6da")))
	if gap_step(opp, hl, hw) != Vector3.ZERO: # bậc gỗ xuống thuyền ở mép ngoài
		var c := gap_step(opp, hl, hw)
		var o := Vector3(signf(c.x) if opp < 2 else 0.0, 0, signf(c.z) if opp > 1 else 0.0)
		_box3("wood", c + o * 0.35 - Vector3(0.7, 0.14, 0.7) + Vector3(0, y - 0.24, 0), c + o * 0.35 + Vector3(0.7, 0.0, 0.7) + Vector3(0, y - 0.24, 0), Color("7d654d"), true)
	# cột
	var cx := maxi(3, roundi(hl * 2.0 / 4.2))
	var cz := maxi(2, roundi(hw * 2.0 / 4.4))
	var px := hl - 1.1
	var pz := hw - 1.1
	var eave := y + 2.75
	var shade_to := px if not open else px * 0.1 # nhà hàng có sân trời: mái chỉ phủ nửa phía bờ
	for i in cx + 1:
		for j in cz + 1:
			var x := lerpf(-px, shade_to, float(i) / cx)
			var z := lerpf(-pz, pz, float(j) / cz)
			var rim := i in [0, cx] or j in [0, cz]
			if not rim and (i + j) % 2:
				continue
			_box3("wood", Vector3(x - 0.09, y, z - 0.09), Vector3(x + 0.09, eave + (0.0 if rim else 1.1), z + 0.09), beam)
			_box3("wood", Vector3(x - 0.15, y, z - 0.15), Vector3(x + 0.15, y + 0.12, z + 0.15), beam.darkened(0.2))
			_wall_hit(Vector3(x - 0.1, y, z), Vector3(x + 0.1, y, z), 2.6)
	for s: float in [-1.0, 1.0]:
		_bar("wood", Vector3(-px, eave - 0.18, s * pz), Vector3(shade_to, eave - 0.18, s * pz), 0.14, 0.2, beam)
		_bar("wood", Vector3(-px if s < 0 else shade_to, eave - 0.18, -pz), Vector3(-px if s < 0 else shade_to, eave - 0.18, pz), 0.14, 0.2, beam)
	# mái bốn dốc hai tầng, giữa có cổ lầu lấy sáng
	var lo := Vector2(-px - 0.9, -pz - 0.9)
	var hi := Vector2(shade_to + 0.9, pz + 0.9)
	var mid := (lo + hi) * 0.5
	var half := (hi - lo) * 0.5
	var core := half * 0.46
	var y1 := eave + minf(half.x, half.y) * 0.54 * 0.46
	_skirt(mid, half, core, eave - 0.12, y1, roof)
	var y2 := y1 + 0.62
	for q: Array in [[Vector3(-1, 0, 0)], [Vector3(1, 0, 0)], [Vector3(0, 0, -1)], [Vector3(0, 0, 1)]]: # vách kính cổ lầu
		var o: Vector3 = q[0]
		var t := Vector3(-o.z, 0, o.x)
		var c := Vector3(mid.x, 0, mid.y) + o * (core.x if o.x != 0.0 else core.y)
		var l := core.y if o.x != 0.0 else core.x
		_quad("clear", c - t * l + Vector3.UP * (y1 - 0.05), c + t * l + Vector3.UP * (y1 - 0.05), c + t * l + Vector3.UP * y2, c - t * l + Vector3.UP * y2, o, Color("cfdadb"))
		for i in 5:
			var p := c - t * l + t * l * 0.5 * i
			_box3("wood", p + Vector3(-0.05, y1 - 0.05, -0.05), p + Vector3(0.05, y2, 0.05), beam)
	_skirt(mid, core + Vector2(0.55, 0.55), Vector2(maxf(core.x - core.y, 0.05), maxf(core.y - core.x, 0.05)), y2 - 0.08, y2 + minf(core.x, core.y) * 0.5, Color(e.top))
	# dây đèn quanh diềm, lồng đèn dưới mái
	for s: float in [-1.0, 1.0]:
		for i in int(half.x * 2.0 / 0.8):
			_box3_at(Vector3(lo.x + 0.4 + 0.8 * i, eave - 0.22, mid.y + s * half.y), Vector3(0.04, 0.05, 0.04), Color("ffd98c"), "bulb")
		for i in int(half.y * 2.0 / 0.8):
			_box3_at(Vector3(mid.x + s * half.x, eave - 0.22, lo.y + 0.4 + 0.8 * i), Vector3(0.04, 0.05, 0.04), Color("ffd98c"), "bulb")
	_later(func() -> void:
		for i in 4:
			for j in 3:
				_lantern(Vector3(lerpf(lo.x + 2.2, hi.x - 2.2, i / 3.0), eave - 0.35, lerpf(lo.y + 2.4, hi.y - 2.4, j / 2.0)), Color("d8392c") if (i + j + k) % 3 else Color("f0b63a")))
	# bếp và quầy ở phía xa cầu dẫn (theo trục x), bàn tiệc trong sảnh
	var kx := -px if edge != 0 else (shade_to - 3.6)
	_kitchen(-px if edge != 0 else shade_to, 1.0 if edge != 0 else -1.0, pz, y, eave, k)
	var n := maxi(2, int((shade_to + px - 4.4) / 3.3))
	var m := maxi(1, int(pz * 2.0 / 3.5))
	var bx := kx + 3.6 if edge != 0 else -px
	for i in n:
		for j in m:
			var p := Vector3(bx + 1.9 + 3.3 * i, y, lerpf(-pz + 1.9, pz - 1.9, float(j) / maxf(m - 1, 1)) if m > 1 else 0.0)
			if p.x < (shade_to if edge != 0 else kx) - 1.2 and Vector2(p.x, p.z).distance_to(ex) > 3.4:
				_feasts.append(frame * Transform3D(Basis(Vector3.UP, 0.4 * (i * 3 + j)), p))
	if open: # sân trời: dù, bàn, chậu cây
		for i in 3:
			for j in 3:
				var p := Vector3(lerpf(shade_to + 3.0, hl - 2.4, i / 2.0), y, lerpf(-hw + 2.8, hw - 2.8, j / 2.0))
				_feasts.append(frame * Transform3D(Basis(Vector3.UP, i + 0.5 * j), p))
				_later(_parasol.bind(p, [Color("d9dcd6"), Color("c9502f"), Color("2f6f93")][(i + j) % 3]))
	# chậu cây dọc lan can
	_later(func() -> void:
		for s: float in [-1.0, 1.0]:
			for i in 6:
				var q := Vector3(lerpf(-hl + 0.8, hl - 0.8, i / 5.0), y, s * (hw - 0.45))
				if Vector2(q.x, q.z).distance_to(ex) > 2.2:
					_bush_pot(q, i + k))
	# biển trên diềm mái, nhìn từ bờ và từ biển
	for i in [edge, opp]:
		var o: Vector3 = -(inn[i] as Vector3).normalized()
		var c := Vector3(mid.x, eave + 0.42, mid.y) + o * ((half.x if i < 2 else half.y) + 0.06)
		_sign_local(c, o, 7.6, 0.95, "NHÀ HÀNG NỔI", "HẢI SẢN TƯƠI SỐNG · FLOATING RESTAURANT", [Color("8f2a22"), Color("23558c"), Color("1f6b52")][k % 3])
	_xf = Transform3D.IDENTITY
	_night(frame * Vector3(-px * 0.4, eave - 0.4, 0), 15.0)
	_night(frame * Vector3(shade_to * 0.6, eave - 0.4, 0), 15.0)
	_bridge(e.from, frame * Vector3(ex.x, y, ex.y) + frame.basis * -(inn[edge] as Vector3).normalized() * 0.02, frame.basis * (inn[edge] as Vector3).normalized())
	_stands.append_array([[frame * Vector3(ex.x, y, ex.y) + frame.basis * (inn[edge] as Vector3).normalized() * 2.0, 2], [frame * Vector3(shade_to * 0.5, y, pz - 1.0), 2]])


## Tâm khoảng hở ở mép ngoài (chỗ thuyền cập).
func gap_step(i: int, hl: float, hw: float) -> Vector3:
	return [Vector3(-hl, 0, 0), Vector3(hl, 0, 0), Vector3(0, 0, -hw), Vector3(0, 0, hw)][i]


## Mái dốc bốn phía từ hình chữ nhật ngoài lên hình chữ nhật trong.
func _skirt(m: Vector2, a: Vector2, b: Vector2, y0: float, y1: float, col: Color) -> void:
	var s := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in 4:
		var u: Vector2 = s[i]
		var v: Vector2 = s[(i + 1) % 4]
		var p0 := Vector3(m.x + a.x * u.x, y0, m.y + a.y * u.y)
		var p1 := Vector3(m.x + a.x * v.x, y0, m.y + a.y * v.y)
		var p2 := Vector3(m.x + b.x * v.x, y1, m.y + b.y * v.y)
		var p3 := Vector3(m.x + b.x * u.x, y1, m.y + b.y * u.y)
		var n := (p1 - p0).cross(p3 - p0).normalized()
		_quad("sheet", p0, p1, p2, p3, n if n.y > 0.0 else -n, col)
		_solid(p0, p1, p2, p3)
		_bar("trim", p0 - Vector3.UP * 0.14, p1 - Vector3.UP * 0.14, 0.06, 0.16, col.darkened(0.3))
		_strut(p0 + Vector3.UP * 0.05, p3 + Vector3.UP * 0.05, 0.16, col.darkened(0.15))


func _balustrade(a: Vector3, b: Vector3, col: Color) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.7))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_box3("trim", p - Vector3(0.055, 0, 0.055), p + Vector3(0.055, 1.02, 0.055), col)
	for q: float in [0.16, 0.92]:
		_bar("trim", a + Vector3.UP * q, b + Vector3.UP * q, 0.07, 0.08, col)
	for k in n: # chữ X giữa hai trụ
		var p := a.lerp(b, float(k) / n)
		var q := a.lerp(b, float(k + 1) / n)
		_strut(p + Vector3.UP * 0.22, q + Vector3.UP * 0.92, 0.045, col)
		_strut(p + Vector3.UP * 0.92, q + Vector3.UP * 0.22, 0.045, col)


func _bush_pot(p: Vector3, k: int) -> void:
	var clay: Color = [Color("a5583c"), Color("d9d6cc"), Color("35506b")][k % 3]
	_tube(p, p + Vector3.UP * 0.42, 0.17, 0.25, clay, "wall", 9, false)
	_tube(p + Vector3.UP * 0.42, p + Vector3.UP * 0.46, 0.27, 0.27, clay, "wall", 9)
	for q in 14:
		var a := TAU * q / 14.0 + k
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x) * 0.09
		var h := 0.35 + 0.45 * float((q * 5) % 7) / 6.0
		var b := p + Vector3.UP * 0.45
		var t := b + o * (0.42 - 0.2 * h) + Vector3.UP * h
		var col: Color = Color("c4487a") if k % 4 == 1 and q % 3 == 0 else Color("47783a").darkened(0.12 * (q % 3))
		_quad("plain", b - side * 0.3, b + side * 0.3, t + side, t - side, (o * 0.5 + Vector3.UP).normalized(), col)


func _parasol(p: Vector3, col: Color) -> void:
	_tube(p, p + Vector3.UP * 2.55, 0.03, 0.03, Color("d8d8d2"), "trim", 6)
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var u := Vector3(cos(a), 0, sin(a)) * 1.55 + Vector3.UP * 2.12
		var v := Vector3(cos(b), 0, sin(b)) * 1.55 + Vector3.UP * 2.12
		var c := col if k % 2 else Color("f1efe6")
		_tri("plain", p + Vector3.UP * 2.58, p + u, p + v, ((u + v) * 0.3).normalized(), c)
		_quad("plain", p + u, p + v, p + v - Vector3.UP * 0.16, p + u - Vector3.UP * 0.16, Vector3(u.x + v.x, 0, u.z + v.z).normalized(), c.darkened(0.08))


## Hộp mà hai đầu x, z viết theo thứ tự nào cũng được.
func _slab(mat: String, x: Vector2, y: Vector2, z: Vector2, col: Color, solid := false) -> void:
	_box3(mat, Vector3(minf(x.x, x.y), y.x, minf(z.x, z.y)), Vector3(maxf(x.x, x.y), y.y, maxf(z.x, z.y)), col, solid)


## Bếp cuối sảnh: vách sau ở `xw`, quầy quay vào sảnh theo hướng `g`; tủ kính, bể kính cá sống, két bia, bảng món.
func _kitchen(xw: float, g: float, pz: float, y: float, eave: float, k: int) -> void:
	var wall := Color("e6dcc2") if k % 2 else Color("cfdadd")
	var x1 := xw + g * 3.2
	_slab("wall", Vector2(xw, xw + g * 0.1), Vector2(y, eave - 0.1), Vector2(-pz, pz), wall)
	_wall_hit(Vector3(xw, y, -pz), Vector3(xw, y, pz), 2.6)
	for s: float in [-1.0, 1.0]:
		_slab("wall", Vector2(xw, x1), Vector2(y, eave - 0.1), Vector2(s * pz, s * (pz - 0.1)), wall)
		_wall_hit(Vector3(xw, y, s * pz), Vector3(x1, y, s * pz), 2.6)
	_slab("wood", Vector2(x1 - g * 0.6, x1), Vector2(y, y + 1.05), Vector2(-pz * 0.55, pz * 0.55), Color("7a4a2e"), true)
	_slab("trim", Vector2(x1 - g * 0.68, x1 + g * 0.08), Vector2(y + 1.05, y + 1.10), Vector2(-pz * 0.57, pz * 0.57), Color("d9d2c0"))
	_slab("wood", Vector2(x1 - g * 0.12, x1), Vector2(y + 2.15, eave - 0.1), Vector2(-pz, pz), Color("6b4229"))
	_label("BẾP · QUẦY GỌI MÓN", Vector3(x1 + g * 0.03, y + 2.36, 0), Vector3(g, 0, 0), 0.24, pz, Color("ffe2a0"), 60.0, 4)
	_later(func() -> void:
		for s: float in [-1.0, 1.0]: # bể kính cá sống hai tầng khung nhôm
			for i in 2:
				for j in 2:
					var c := Vector3(x1 + g * 0.45, y + 0.15 + 0.72 * j, s * (pz * 0.55 + 0.75 + 1.25 * i))
					if absf(c.z) > pz - 0.5:
						continue
					_box3("glass", c - Vector3(0.28, 0, 0.55), c + Vector3(0.28, 0.42, 0.55), Color("4f93a3"))
					_box3("trim", c + Vector3(-0.30, 0.42, -0.57), c + Vector3(0.30, 0.47, 0.57), Color("c9cdce"))
					_box3("trim", c + Vector3(-0.30, -0.06, -0.57), c + Vector3(0.30, 0.0, 0.57), Color("c9cdce"))
		for i in 4:
			_beer(Vector3(x1 - g * 0.35, y + 1.10, -pz * 0.4 + 0.5 * i), [Color("2f6b43"), Color("b8322a"), Color("e0b53a"), Color("2f6b43")][i])
		for i in 3: # tủ lạnh sau quầy, kệ chai
			_slab("trim", Vector2(xw + g * 0.15, xw + g * 0.75), Vector2(y, y + 1.85), Vector2(-pz * 0.5 + 1.1 * i, -pz * 0.5 + 1.1 * i + 0.8), Color("e8eaea") if i % 2 else Color("b8322a"))
		for h: float in [1.2, 1.65]:
			_slab("wood", Vector2(xw + g * 0.1, xw + g * 0.4), Vector2(y + h, y + h + 0.04), Vector2(pz * 0.1, pz * 0.75), Color("6b4229"))
			for i in 10:
				var c := Vector3(xw + g * 0.25, y + h + 0.04, lerpf(pz * 0.13, pz * 0.72, i / 9.0))
				_tube(c, c + Vector3.UP * 0.2, 0.035, 0.03, [Color("35603b"), Color("8a5a22"), Color("c9d6d8"), Color("7a2323")][(i * 3 + k) % 4], "trim", 6)
				_tube(c + Vector3.UP * 0.2, c + Vector3.UP * 0.29, 0.015, 0.012, Color("d9c9a0"), "trim", 5))


## Biển chữ dựng theo khung của nhà nổi.
func _sign_local(c: Vector3, o: Vector3, w: float, h: float, big: String, small: String, bg: Color) -> void:
	var t := Vector3(-o.z, 0, o.x)
	var p := [c - t * w * 0.5 - Vector3.UP * h * 0.5, c + t * w * 0.5 - Vector3.UP * h * 0.5, c + t * w * 0.5 + Vector3.UP * h * 0.5, c - t * w * 0.5 + Vector3.UP * h * 0.5]
	_quad("trim", p[0], p[1], p[2], p[3], o, bg)
	_quad("trim", p[0] - o * 0.08, p[1] - o * 0.08, p[2] - o * 0.08, p[3] - o * 0.08, -o, bg.darkened(0.3))
	for i in 4:
		_strut(p[i], p[(i + 1) % 4], 0.08, Color("e6c25a"))
	_label(big, c + o * 0.03 + Vector3.UP * h * 0.14, o, h * 0.52, w * 0.9, Color("fff3d0"), 520.0, 6)
	_label(small, c + o * 0.03 - Vector3.UP * h * 0.30, o, h * 0.20, w * 0.9, Color("fff3d0"), 160.0, 3)


## Cầu dẫn gỗ từ bờ ra nhà nổi: ván ngang, tay vịn dây, phao đỡ. `to`: mép sàn (Godot), `into`: hướng vào trong nhà.
func _bridge(from: Array, to: Vector3, into: Vector3) -> void:
	var end := Vector2(to.x, to.z)
	var a2 := _g(from)
	var far := INF
	for line: Array in [spec.quay, spec.quayN]: # điểm cắt mép bờ kè
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(_g(from), _g(line[i]), _g(line[i + 1]))
			if q.distance_to(_g(from)) < far:
				far = q.distance_to(_g(from))
				a2 = q
	var out := (end - a2).normalized()
	var deck := float(from[2])
	var a := _v(a2 + out * 0.12, deck + 0.19) # vượt gờ bờ kè
	var b := to + into * 0.15 + Vector3.UP * 0.02
	var d := b - a
	var u := Vector3(d.x, 0, d.z).normalized()
	var side := Vector3(-u.z, 0, u.x) * 0.95
	var lip := a - u * 0.8
	_block("wood", Vector2((lip.x + a.x) * 0.5, (lip.z + a.z) * 0.5), Vector2(u.x, u.z), 0.8, 1.9, deck - 0.02, a.y, Color("8a7355"), true)
	# đoạn đầu dốc xuống, sau đó nằm sát nước rồi vào sàn
	var fall := clampf((a.y - b.y) / 0.30, 2.0, Vector2(d.x, d.z).length() * 0.8)
	var m := a + u * fall
	m.y = b.y
	var pts := [a, m, b]
	for i in 2:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i + 1]
		_solid(p - side, q - side, q + side, p + side)
		var n := maxi(1, roundi(p.distance_to(q) / 0.24))
		for k in n: # ván ngang
			var c := p.lerp(q, (k + 0.5) / n)
			var half := (q - p) / n * 0.44
			_quad("wood", c - side - half, c + side - half, c + side + half, c - side + half, Vector3.UP, Color("8a7355").darkened(0.12 * (k % 3)))
		for s: float in [-0.8, 0.8]:
			_strut(p + side * s - Vector3.UP * 0.09, q + side * s - Vector3.UP * 0.09, 0.14, Color("5d4a37"))
		for s: float in [-1.0, 1.0]:
			_wall_hit(p + side * s, q + side * s, 0.95)
			var r := maxi(1, roundi(p.distance_to(q) / 1.9))
			for k in r + 1:
				var c := p.lerp(q, float(k) / r) + side * s
				_box3("trim", c - Vector3(0.035, 0.1, 0.035), c + Vector3(0.035, 0.98, 0.035), Color("e6e3d8"))
				if k < r:
					var e := p.lerp(q, float(k + 1) / r) + side * s
					for h: float in [0.5, 0.94]:
						_strut(c + Vector3.UP * h, e + Vector3.UP * h, 0.03, Color("d9c9a0"))
	var f := maxi(1, roundi(m.distance_to(b) / 2.2))
	for k in f:
		var c: Vector3 = m.lerp(b, (k + 0.4) / f)
		_tube(c - side * 0.95 + Vector3.UP * (LEVEL + 0.04 - c.y), c + side * 0.95 + Vector3.UP * (LEVEL + 0.04 - c.y), 0.29, 0.29, Color("2f62a8"), "trim", 9)
	walk_paths.append(["Bến Bèo: cầu dẫn ra nhà hàng nổi %d" % (walk_paths.size() + 1), PackedVector3Array([_v(a2 - out * 2.0, deck), lip, a, m, b, b + into * 2.4])])


# ---------- bè cá ----------

func _village(list: Array) -> void:
	for r: Array in list:
		_raft(r)


func _raft(r: Array) -> void:
	_xf = _afloat([r[0], r[1]], r[2])
	var frame := _xf
	var hl := float(r[3]) * 0.5
	var hw := float(r[4]) * 0.5
	var y := RAFT
	var rng := RandomNumberGenerator.new()
	rng.seed = int(float(r[0]) * 31.0 + float(r[1]) * 17.0)
	var plank: Color = [Color("9a8c78"), Color("83735f"), Color("a89b86"), Color("6f8f93"), Color("8d7656")][rng.randi() % 5]
	var nx := maxi(2, roundi(hl * 2.0 / 3.4))
	var nz := maxi(2, roundi(hw * 2.0 / 3.4))
	for i in nx + 1:
		var x := lerpf(-hl + 0.32, hl - 0.32, float(i) / nx)
		var w := 0.32 if i in [0, nx] else 0.21
		_box3("wood", Vector3(x - w, y - 0.12, -hw), Vector3(x + w, y - 0.02, hw), plank.darkened(rng.randf() * 0.12), true)
	for j in nz + 1:
		var z := lerpf(-hw + 0.32, hw - 0.32, float(j) / nz)
		var w := 0.32 if j in [0, nz] else 0.21
		_box3("wood", Vector3(-hl, y - 0.10, z - w), Vector3(hl, y, z + w), plank.darkened(rng.randf() * 0.12), true)
	# lưới che lồng, cọc giăng lưới
	var nets := []
	for i in nx:
		for j in nz:
			if rng.randf() < 0.55:
				nets.append(Vector2i(i, j))
				var a := Vector2(lerpf(-hl + 0.32, hl - 0.32, float(i) / nx), lerpf(-hw + 0.32, hw - 0.32, float(j) / nz))
				var b := Vector2(lerpf(-hl + 0.32, hl - 0.32, float(i + 1) / nx), lerpf(-hw + 0.32, hw - 0.32, float(j + 1) / nz))
				_quad("net", Vector3(a.x, y - 0.13, a.y), Vector3(b.x, y - 0.13, a.y), Vector3(b.x, y - 0.13, b.y), Vector3(a.x, y - 0.13, b.y), Vector3.UP, Color(0.05, 0.12, 0.10, 0.62) if rng.randf() < 0.75 else Color(0.10, 0.22, 0.26, 0.6))
	var sd := rng.randi()
	_later(_raft_fit.bind(hl, hw, nx, nz, nets, sd))
	for h: Array in r[5]:
		var l := minf(float(h[3]), hl * 2.0 - 0.4) * 0.5
		var w := minf(float(h[4]), hw * 2.0 - 0.4) * 0.5
		var c := Vector2(clampf(float(h[1]) * hl, -hl + l + 0.1, hl - l - 0.1), clampf(-float(h[2]) * hw, -hw + w + 0.1, hw - w - 0.1))
		_raft_house(c, l, w, Color(HUES[h[0]]), rng)
		_stands.append([frame * Vector3(c.x + (l - 0.5) * (1.0 if c.x < 0.0 else -1.0), y + 0.08, c.y), 1])


## Nhà bè: sàn ván, vách tôn hoặc ván sơn, hiên trước, mái tôn hai dốc.
func _raft_house(c: Vector2, l: float, w: float, roof: Color, rng: RandomNumberGenerator) -> void:
	var y := RAFT + 0.06
	var wall := Color(WALLS[rng.randi() % WALLS.size()])
	_box3("wood", Vector3(c.x - l, y - 0.1, c.y - w), Vector3(c.x + l, y, c.y + w), Color("8d7b62"), true)
	var along := l >= w
	var face := 1.0 if c.x < 0.0 else -1.0 # hiên quay vào giữa bè
	var lo := Vector2(c.x - l + 0.25, c.y - w + 0.25)
	var hi := Vector2(c.x + l - 0.25, c.y + w - 0.25)
	var porch := minf(1.7, l * 0.55)
	var full := [lo, hi]
	if face > 0.0:
		hi.x -= porch
	else:
		lo.x += porch
	var top := y + 2.25
	var thin := minf(l, w) < 2.6 # chòi hở: chỉ có cột và mái
	if not thin:
		for q: Array in [[Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector3(0, 0, -1)], [Vector2(lo.x, hi.y), Vector2(hi.x, hi.y), Vector3(0, 0, 1)], [Vector2(lo.x, lo.y), Vector2(lo.x, hi.y), Vector3(-1, 0, 0)], [Vector2(hi.x, lo.y), Vector2(hi.x, hi.y), Vector3(1, 0, 0)]]:
			var a := Vector3(q[0].x, y, q[0].y)
			var b := Vector3(q[1].x, y, q[1].y)
			var n: Vector3 = q[2]
			_quad("wall", a, b, b + Vector3.UP * 2.3, a + Vector3.UP * 2.3, n, wall)
			_quad("wall", a, b, b + Vector3.UP * 0.35, a + Vector3.UP * 0.35, n, wall.darkened(0.35))
			_wall_hit(a, b, 2.3)
			var len := a.distance_to(b)
			var u := (b - a) / len
			var door := n.x == face
			var m := maxi(1, int(len / 2.6))
			for k in m:
				var p := a + u * len * ((k + 0.5) / m) + n * 0.02
				if door and k == m / 2:
					_quad("glass", p - u * 0.45, p + u * 0.45, p + u * 0.45 + Vector3.UP * 1.95, p - u * 0.45 + Vector3.UP * 1.95, n, Color("241d18"))
					_bar("trim", p - u * 0.52 + Vector3.UP * 1.95, p + u * 0.52 + Vector3.UP * 1.95, 0.06, 0.08, WHITE)
				else:
					_quad("glass", p - u * 0.42 + Vector3.UP * 0.95, p + u * 0.42 + Vector3.UP * 0.95, p + u * 0.42 + Vector3.UP * 1.75, p - u * 0.42 + Vector3.UP * 1.75, n, Color("2a3236"))
					for s: float in [-1.0, 1.0]: # cánh cửa sổ mở
						_quad("plain", p + u * s * 0.42 + Vector3.UP * 0.93, p + u * s * 0.78 + n * 0.16 + Vector3.UP * 0.93, p + u * s * 0.78 + n * 0.16 + Vector3.UP * 1.77, p + u * s * 0.42 + Vector3.UP * 1.77, n, Color("3d7d8f") if wall.r > 0.6 else Color("d9d4c2"))
	for x: float in ([full[0].x, full[1].x] if thin else [full[1].x if face > 0.0 else full[0].x]):
		for z: float in [full[0].y, full[1].y]:
			_box3("wood", Vector3(x - 0.06, y, z - 0.06), Vector3(x + 0.06, top, z + 0.06), Color("6b5a45"))
	_gable(full[0], full[1], top, minf(l, w) * 0.42, 0.32, along, roof, wall)
	_box3("bulb", Vector3(c.x + face * (l - 0.9) - 0.07, top - 0.25, c.y - 0.07), Vector3(c.x + face * (l - 0.9) + 0.07, top - 0.10, c.y + 0.07), Color("ffe2b0"))
	var sd := rng.randi()
	_later(_house_fit.bind(c, l, w, face, y, porch, sd))


## Đồ đạc quanh nhà bè: phuy nước, bếp, võng, dây phơi, chậu cây, ăng ten, pin mặt trời.
func _house_fit(c: Vector2, l: float, w: float, face: float, y: float, porch: float, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var x := c.x + face * (l - porch * 0.5 - 0.2)
	for k in 2 + rng.randi() % 3:
		var p := Vector3(x + rng.randf_range(-0.3, 0.3), y, c.y - w + 0.6 + 0.7 * k)
		_tube(p, p + Vector3.UP * 0.86, 0.28, 0.28, [Color("2f62a8"), Color("2f62a8"), Color("d5d8d6"), Color("3c7a55")][rng.randi() % 4], "trim", 10)
	if rng.randf() < 0.7: # võng
		var a := Vector3(x, y + 1.35, c.y + w - 0.5)
		var b := Vector3(x, y + 1.35, c.y + w - 2.9)
		for k in 6:
			var p := a.lerp(b, k / 6.0) - Vector3.UP * 3.0 * (k / 6.0) * (1.0 - k / 6.0)
			var q := a.lerp(b, (k + 1) / 6.0) - Vector3.UP * 3.0 * ((k + 1) / 6.0) * (1.0 - (k + 1) / 6.0)
			_quad("plain", p - Vector3(0.24, 0, 0), p + Vector3(0.24, 0, 0), q + Vector3(0.24, 0, 0), q - Vector3(0.24, 0, 0), Vector3.UP, Color("3d7a9a"))
	else:
		_stool(Vector3(x, y, c.y + 0.6), Color("c23a2c"))
		_stool(Vector3(x, y, c.y + 1.3), Color("2f6fb0"))
	var line := [Vector3(c.x - l * 0.7, y + 1.7, c.y + w + 0.05), Vector3(c.x + l * 0.7, y + 1.7, c.y + w + 0.05)] # dây phơi
	_strut(line[0], line[1], 0.012, Color("d8d8d2"))
	for k in 5:
		if rng.randf() < 0.75:
			var p: Vector3 = line[0].lerp(line[1], (k + 0.5) / 5.0)
			var h := rng.randf_range(0.45, 0.8)
			_quad("plain", p - Vector3(0.24, 0, 0), p + Vector3(0.24, 0, 0), p + Vector3(0.22, -h, 0.03), p + Vector3(-0.22, -h, 0.03), Vector3(0, 0, 1), [Color("c94a3a"), Color("e9e6da"), Color("3f6fa3"), Color("d9a93a"), Color("6f8f5c")][rng.randi() % 5])
	for k in 1 + rng.randi() % 3: # cây trong thùng xốp
		var p := Vector3(c.x + face * (l - 0.25), y, c.y - w * 0.2 + 0.62 * k)
		_box3("trim", p - Vector3(0.18, 0, 0.26), p + Vector3(0.18, 0.28, 0.26), Color("eceee9"))
		for q in 7:
			var a := TAU * q / 7.0
			var o := Vector3(cos(a), 0, sin(a))
			_tri("plain", p + Vector3.UP * 0.26 + o.cross(Vector3.UP) * 0.07, p + Vector3.UP * 0.26 - o.cross(Vector3.UP) * 0.07, p + o * 0.26 + Vector3.UP * rng.randf_range(0.5, 0.8), (o + Vector3.UP).normalized(), Color("4d7d35"))
	var t := y + 2.25 + minf(l, w) * 0.42
	if rng.randf() < 0.6: # ăng ten xương cá
		var p := Vector3(c.x - face * l * 0.4, t - 0.1, c.y)
		_tube(p, p + Vector3.UP * 1.8, 0.02, 0.02, Color("b8bcbe"), "trim", 5)
		for k in 5:
			_strut(p + Vector3(0.0, 1.7, 0) + Vector3(0.16 * k - 0.32, 0, -0.3 + 0.04 * k), p + Vector3(0.0, 1.7, 0) + Vector3(0.16 * k - 0.32, 0, 0.3 - 0.04 * k), 0.015, Color("c9cdcf"))
	if rng.randf() < 0.45:
		var p := Vector3(c.x + face * (l - 0.1), y, c.y + w - 0.2)
		_tube(p, p + Vector3.UP * 3.6, 0.025, 0.02, Color("b9a07a"), "trim", 5)
		for s: float in [1.0, -1.0]:
			_quad("plain", p + Vector3(0.02, 3.55, 0.004 * s), p + Vector3(0.72, 3.48, 0.004 * s), p + Vector3(0.70, 3.02, 0.004 * s), p + Vector3(0.02, 3.08, 0.004 * s), Vector3(0, 0, s), Color("cf2a22"))
			_disc_star(p + Vector3(0.37, 3.28, 0.01 * s), s)


func _disc_star(c: Vector3, s: float) -> void:
	for k in 5:
		var a := TAU * k / 5.0
		_tri("plain", c + Vector3(sin(a), cos(a), 0) * 0.14, c + Vector3(sin(a + 2.2), cos(a + 2.2), 0) * 0.055, c + Vector3(sin(a - 2.2), cos(a - 2.2), 0) * 0.055, Vector3(0, 0, s), Color("ffd23c"))


## Phao phuy, xốp, dây neo, giỏ, vợt, cọc đèn, chồng lưới.
func _raft_fit(hl: float, hw: float, nx: int, nz: int, nets: Array, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i in nx + 1:
		var x := lerpf(-hl + 0.32, hl - 0.32, float(i) / nx)
		var n := int(hw * 2.0 / (1.25 if i in [0, nx] else 2.4))
		for j in n:
			var c := Vector3(x, 0.03, lerpf(-hw + 0.6, hw - 0.6, float(j) / maxf(n - 1, 1)))
			if rng.randf() < 0.24:
				_box3("trim", c - Vector3(0.28, 0.22, 0.45), c + Vector3(0.28, 0.26, 0.45), Color("e6e8e2"))
			else:
				_drum(c, false, Color("2f62a8") if rng.randf() < 0.7 else Color("3b6f8f"))
	for s: float in [-1.0, 1.0]:
		var n := int(hl * 2.0 / 1.35)
		for j in n:
			_drum(Vector3(lerpf(-hl + 1.2, hl - 1.2, float(j) / maxf(n - 1, 1)), 0.03, s * (hw - 0.32)), true, Color("2f62a8") if rng.randf() < 0.7 else Color("d9dcda"))
	for c: Vector2i in nets: # mép lưới: dây viền và phao con
		var a := Vector2(lerpf(-hl + 0.32, hl - 0.32, float(c.x) / nx), lerpf(-hw + 0.32, hw - 0.32, float(c.y) / nz))
		var b := Vector2(lerpf(-hl + 0.32, hl - 0.32, float(c.x + 1) / nx), lerpf(-hw + 0.32, hw - 0.32, float(c.y + 1) / nz))
		for q: Array in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]:
			var p0 := Vector3(q[0].x, RAFT + 0.03, q[0].y)
			var p1 := Vector3(q[1].x, RAFT + 0.03, q[1].y)
			_strut(p0, p1, 0.04, Color("2f5a4a"))
	for k in 3 + rng.randi() % 4: # giỏ, chậu, cuộn lưới trên lối đi
		var i := rng.randi() % (nx + 1)
		var p := Vector3(lerpf(-hl + 0.32, hl - 0.32, float(i) / nx), RAFT, rng.randf_range(-hw + 0.6, hw - 0.6))
		match rng.randi() % 3:
			0: _tube(p, p + Vector3.UP * 0.26, 0.19, 0.26, [Color("c23a2c"), Color("2f6fb0"), Color("3c8a55")][rng.randi() % 3], "trim", 10, false)
			1: _tube(p, p + Vector3.UP * 0.20, 0.30, 0.10, Color("3f7a66"), "trim", 8)
			2: _box3("trim", p - Vector3(0.22, 0, 0.32), p + Vector3(0.22, 0.24, 0.32), Color("eceee9"))
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: # cọc góc và dây neo
		var p := Vector3(e.x * (hl - 0.25), RAFT, e.y * (hw - 0.25))
		_tube(p, p + Vector3.UP * 0.75, 0.06, 0.05, Color("5b4a38"), "trim", 6)
		_strut(p + Vector3.UP * 0.4, p + Vector3(e.x * 2.2, -0.75, e.y * 2.2), 0.035, Color("9a8f78"))
	if rng.randf() < 0.6:
		var p := Vector3(-hl + 0.32, RAFT, 0.0)
		_tube(p, p + Vector3.UP * 3.0, 0.035, 0.03, Color("8d8a80"), "trim", 6)
		_box3("bulb", p + Vector3(-0.08, 2.95, -0.08), p + Vector3(0.08, 3.12, 0.08), Color("eef4ff"))


# ---------- phao khối ở bãi cát, phao luồng ----------

func _beach_dock() -> void:
	_xf = _afloat([1002.0, 186.0], 47.0)
	for i in 26:
		for j in 5:
			if j < 2 and i > 7 and i < 19:
				continue
			var p := Vector3(-13.0 + i * 1.0, 0.0, -2.5 + j * 1.0)
			_box3("trim", p + Vector3(0.02, -0.12, 0.02), p + Vector3(0.98, 0.32, 0.98), Color("2f5f9f") if (i * 3 + j * 5) % 7 else Color("3b74b8"))
	for q: Array in [[-13.0, -2.5, 13.0, 2.5]]:
		_solid(Vector3(q[0], 0.32, q[1]), Vector3(q[2], 0.32, q[1]), Vector3(q[2], 0.32, q[3]), Vector3(q[0], 0.32, q[3]))
		for e: Array in [[Vector3(q[0], 0, q[1]), Vector3(q[2], 0, q[1])], [Vector3(q[2], 0, q[1]), Vector3(q[2], 0, q[3])], [Vector3(q[2], 0, q[3]), Vector3(q[0], 0, q[3])], [Vector3(q[0], 0, q[3]), Vector3(q[0], 0, q[1])]]:
			_solid(e[0] - Vector3.UP * 0.6, e[1] - Vector3.UP * 0.6, e[1] + Vector3.UP * 0.32, e[0] + Vector3.UP * 0.32)
	for i in 6:
		var p := Vector3(-12.6 + 5.0 * i, 0.32, 2.3)
		_tube(p, p + Vector3.UP * 0.95, 0.035, 0.035, Color("e4e6e4"), "trim", 6)
		if i < 5:
			_hang(p + Vector3.UP * 0.9, p + Vector3(5.0, 0.9, 0), 0.22, 0.03, Color("d9c9a0"), 6)
	_stands.append([_xf * Vector3(-6.0, 0.32, 0.6), 2])


func _channel_marks() -> void:
	for e: Array in [[1521.4, 797.6, "c23327"], [1301.2, 818.9, "2f7d4c"], [1391.3, 762.6, "d9b23c"]]:
		_xf = _afloat([e[0], e[1]], 12.0)
		var col := Color(e[2])
		_tube(Vector3(0, -0.5, 0), Vector3(0, 0.55, 0), 1.0, 1.0, col, "trim", 14)
		_tube(Vector3(0, 0.55, 0), Vector3(0, 0.75, 0), 1.0, 0.7, col.lightened(0.08), "trim", 14)
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0
			var b := TAU * (k + 1.5) / 4.0
			var u := Vector3(cos(a), 0, sin(a))
			var v := Vector3(cos(b), 0, sin(b))
			_tube(u * 0.62 + Vector3.UP * 0.7, u * 0.22 + Vector3.UP * 3.0, 0.045, 0.04, col, "trim", 6, false)
			for h: float in [0.35, 0.7]:
				_strut(u * lerpf(0.62, 0.22, h) + Vector3.UP * lerpf(0.7, 3.0, h), v * lerpf(0.62, 0.22, h) + Vector3.UP * lerpf(0.7, 3.0, h), 0.05, col)
			_quad("plain", u * 0.40 + Vector3.UP * 1.9, v * 0.40 + Vector3.UP * 1.9, v * 0.28 + Vector3.UP * 2.65, u * 0.28 + Vector3.UP * 2.65, (u + v).normalized(), col)
		_tube(Vector3(0, 3.0, 0), Vector3(0, 3.12, 0), 0.3, 0.3, Color("33383b"), "trim", 10)
		_tube(Vector3(0, 3.12, 0), Vector3(0, 3.42, 0), 0.12, 0.10, Color("ffe9b0") if col.g > 0.5 and col.r > 0.5 else col.lightened(0.35), "bulb", 9)
		for k in 6:
			var a := TAU * k / 6.0
			var b := TAU * (k + 1) / 6.0
			_solid(Vector3(cos(a), -0.8, sin(a)), Vector3(cos(b), -0.8, sin(b)), Vector3(cos(b), 1.4, sin(b)), Vector3(cos(a), 1.4, sin(a)))


# ---------- tàu thuyền ----------

func _moor(key: String, p: Vector2, d: Vector2, lift := 0.0, turn := 0.0) -> void:
	var n := yard.boat(key)
	n.name = "%s_%d" % [key, _berths.size()]
	n.transform = yard.berth(p, d, turn) * Transform3D(Basis.IDENTITY, Vector3(0, lift, 0))
	add_child(n)
	var o: Dictionary = BoatModels.STYLES[key]
	var l := float(o.get("L", 5.2 if o.kind == "sampan" else 3.9))
	_berths.append([key, p, d.normalized(), l * 0.5, {"tour": l * 0.075 + 1.25, "cruise": 4.5, "launch": l * 0.075 + 0.6, "cano": l * 0.14, "kayak": 0.4, "sampan": 0.8}[o.kind]])


func _boats() -> void:
	for e: Array in FLEET:
		_moor(e[0], _g([e[1], e[2]]), Vector2(e[3], -float(e[4])))
	for e: Array in PLAYABLE:
		var b := Boat.new()
		b.name = "Lai_" + str(e[0])
		b.terrain = terrain
		b.landings = Boat.read_landings()
		b.launch(yard, e[0], yard.berth(_g([e[1], e[2]]), Vector2(e[3], -float(e[4]))), _noise)
		night_mats.append(b.wake_material())
		add_child(b)
		fleet.append(b)
		var l := float(BoatModels.STYLES[e[0]].L)
		_berths.append([e[0], _g([e[1], e[2]]), Vector2(e[3], -float(e[4])).normalized(), l * 0.5, b._half.y])
	# thuyền nhỏ buộc cạnh bè, kayak trên bè và ở phao khối
	var small := ["thuyen_nan", "mui_la", "thuyen_nan", "ca_no_do", "thuyen_nan", "mui_xanh"]
	var k := 0
	for r: Array in isle.rafts:
		k += 1
		if k % 3 == 0:
			continue
		var f := _afloat([r[0], r[1]], r[2])
		var key: String = small[k % small.size()]
		var side := 1.0 if k % 2 else -1.0
		var off := float(r[4]) * 0.5 + (1.05 if key == "thuyen_nan" else 1.75)
		var t := f * Vector3(float(r[3]) * 0.18 * (1.0 if k % 4 < 2 else -1.0), 0, side * off)
		var p := Vector2(t.x, t.z)
		var d := Vector2(f.basis.x.x, f.basis.x.z) * (1.0 if k % 5 else -1.0)
		if _free_water(p, d, 4.2 if key == "thuyen_nan" else 6.4, 1.6):
			_moor(key, p, d)
	var dock := _afloat([1002.0, 186.0], 47.0)
	for i in 5:
		var p := dock * Vector3(-10.4 + 5.0 * i, 0, 1.2)
		_moor(["kayak_cam", "kayak_vang"][i % 2], Vector2(p.x, p.z), Vector2(dock.basis.x.x, dock.basis.x.z), 0.40)
	for i in 4:
		var p := dock * Vector3(-3.6 + 2.0 * i, 0, -1.6)
		_moor(["kayak_vang", "kayak_cam"][i % 2], Vector2(p.x, p.z), Vector2(dock.basis.z.x, dock.basis.z.z))


## Chỗ nước trống cho thuyền: không chạm bè, tàu, đất.
func _free_water(p: Vector2, d: Vector2, half: float, wide: float) -> bool:
	d = d.normalized()
	for s: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var q := p + d * half * s
		if terrain.height_at(q.x, q.y) > -1.0:
			return false
		for r: Array in isle.rafts:
			var f := _afloat([r[0], r[1]], r[2]).affine_inverse() * _v(q, LEVEL)
			if absf(f.x) < float(r[3]) * 0.5 + wide * 0.45 and absf(f.z) < float(r[4]) * 0.5 + wide * 0.45:
				return false
		for b: Array in _berths:
			var g: Vector2 = q - b[1]
			if absf(g.dot(b[2])) < float(b[3]) + wide and absf(g.dot((b[2] as Vector2).orthogonal())) < float(b[4]) + wide:
				return false
	return true


## Tàu chạm nhau, chạm bè hoặc mắc cạn (dùng trong bài thử).
func clashes() -> Array:
	var out := []
	var box := func(b: Array) -> PackedVector2Array:
		var u: Vector2 = b[2] * b[3]
		var v: Vector2 = (b[2] as Vector2).orthogonal() * float(b[4])
		return PackedVector2Array([b[1] - u * 0.96 - v, b[1] + u * 0.55 - v, b[1] + u * 0.98, b[1] + u * 0.55 + v, b[1] - u * 0.96 + v])
	for i in _berths.size():
		if float(_berths[i][3]) < 2.0:
			continue
		var a: PackedVector2Array = box.call(_berths[i])
		for j in i:
			if float(_berths[j][3]) > 2.0 and not Geometry2D.intersect_polygons(a, box.call(_berths[j])).is_empty():
				out.append("%s chạm %s ở (%.0f, %.0f)" % [_berths[i][0], _berths[j][0], _berths[i][1].x, -_berths[i][1].y])
		for r: Array in isle.rafts + HOUSES.map(func(h: Dictionary) -> Array: return [h.c[0], h.c[1], h.a, h.l, h.w]):
			var f := _afloat([r[0], r[1]], r[2])
			var q := PackedVector2Array()
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := f * Vector3(e.x * float(r[3]) * 0.5, 0, e.y * float(r[4]) * 0.5)
				q.append(Vector2(p.x, p.z))
			if not Geometry2D.intersect_polygons(a, q).is_empty():
				out.append("%s chạm bè (%.0f, %.0f)" % [_berths[i][0], r[0], r[1]])
		for p in a:
			if terrain.height_at(p.x, p.y) > -0.8:
				out.append("%s mắc cạn ở (%.0f, %.0f), đáy %.1f" % [_berths[i][0], p.x, -p.y, terrain.height_at(p.x, p.y)])
				break
	for r: Array in isle.rafts + HOUSES.map(func(h: Dictionary) -> Array: return [h.c[0], h.c[1], h.a, h.l, h.w]):
		var f := _afloat([r[0], r[1]], r[2])
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := f * Vector3(e.x * float(r[3]) * 0.5, 0, e.y * float(r[4]) * 0.5)
			if terrain.height_at(p.x, p.z) > -0.7:
				out.append("bè (%.0f, %.0f) nằm trên đất %.1f" % [r[0], r[1], terrain.height_at(p.x, p.z)])
				break
	return out


# ---------- cây và đá trên hai đảo ----------

func _jungle() -> void:
	var bark := Pbr.bark(false, Color("75604c"))
	var trees := []
	for e: Array in isle.trees:
		var k := _rng.randf_range(0.62, 1.05)
		trees.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(k, k * _rng.randf_range(0.7, 0.95), k)), Vector3(e[0], float(e[2]) - 2.7 * k, -float(e[1]))))
	for lod in 4:
		_multi("BeoIsle%d" % lod, Vegetation._tree_mesh(lod, bark, _leaf_mat, 0), trees, 120.0, [0.0, 60.0, 240.0, 900.0][lod], [60.0, 240.0, 900.0, 5200.0][lod], lod < 2)
	var low := []
	for e: Array in isle.shrubs:
		low.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.3, 2.7)), Vector3(e[0], float(e[2]) - 0.1, -float(e[1]))))
	_multi("BeoIsleShrubs", _shrub_mesh(), low, 120.0, 0.0, 480.0, false, PackedColorArray(), PackedColorArray(), _leaf_mat)
	# tảng đá, mỏm đá chân vách: ngấn nước lõm sẫm nên thu nhỏ phần sát nước
	var rocks := []
	for ring: Array in isle.rings:
		var line := PackedVector2Array(ring.map(func(q: Array) -> Vector2: return _g(q)))
		line.append(line[0])
		for q: Array in _walk(line, 2.4, 0.0):
			var out := _outward(line.slice(0, line.size() - 1), q[0] - q[1], q[0] + q[1])
			for m in 2:
				if _rng.randf() < 0.35:
					continue
				var s := _rng.randf_range(1.4, 3.0) if m == 0 else _rng.randf_range(0.7, 1.5)
				var p: Vector2 = q[0] + out * _rng.randf_range(-1.2, 1.8 if m else 0.6)
				if _gh(p) > 1.6:
					continue
				var y := LEVEL + s * _rng.randf_range(-0.05, 0.22)
				rocks.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.6), s)), _v(p, y)))
	var stone := Pbr.surface(Pbr.L_ROCK, 2.4, 1.0, 0.92)
	stone.set_shader_parameter("tint", Color(0.60, 0.61, 0.63))
	for k in 2:
		_multi("BeoIsleRocks%d" % k, _rock_mesh(90 + k), rocks.filter(func(t: Transform3D) -> bool: return (int(absf(t.origin.x) * 10.0) & 1) == k), 120.0, 0.0, 1100.0, false, PackedColorArray(), PackedColorArray(), stone)


# ---------- người ----------

func _people_afloat() -> void:
	for e: Array in _stands:
		if int(e[1]) > 1:
			Crowd.add_group(e[0], e[1], _rng)
		elif _rng.randf() < 0.45:
			Crowd.add(["nam_tre", "nam_so_mi", "co_cho", "nu_tre"][_rng.randi() % 4], PackedVector3Array([e[0]]), _rng.randf() * TAU, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	# khách trên hai tàu gỗ cập phao
	for b: Array in _berths.slice(0, 2):
		var t := _stand(b[1], b[2], LEVEL)
		var h := float(b[3])
		Crowd.add_group(t * Vector3(h * 0.46, BoatModels.D + 0.02, 0.6), 2, _rng)
		Crowd.add_group(t * Vector3(-h * 0.1, BoatModels.U, float(b[4]) - 1.1), 2, _rng)
		Crowd.add("nam_so_mi", PackedVector3Array([t * Vector3(h * 0.6, BoatModels.D + 0.15, -0.5)]), _rng.randf() * TAU, false, Color("35689f"))
