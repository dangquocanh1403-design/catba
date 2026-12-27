class_name IslandRoad
extends CoastRoad
## Đường xuyên đảo Cát Bà (Đường Hùng Sơn): nhánh A ngã ba Áng Sỏi -> đèo -> Trân Châu -> Hang Quân Y -> Vườn quốc gia; nhánh B vườn -> Hiền Hào.
## Mỗi nhánh là một nút IslandRoad, dùng lại rào, bồn, cột, vách đá của đường ven biển (coast_road.gd) với bề rộng thay đổi theo mặt cắt.
##
## Đường vườn quốc gia - Gia Luận (tools/gia_luan_road.py -> data/gia_luan_*) dùng chung lớp này: load_set("gia_luan").
##
## Số liệu: tools/island_road.py -> data/island_*. Tim và bề rộng đường: OSM + ảnh Esri. Cao độ, taluy, vị trí từng cọc, cột, rào: ESTIMATED.

const VERGE := 0.9 # m: lề sỏi đất
const APRON := 1.7 # m: dải bê tông sát đường trong làng

var arm := {}


## `set_name`: "island" (đường xuyên đảo) hoặc "gia_luan" (đường ra bến phà Gia Luận).
static func load_set(set_name: String) -> Dictionary:
	var path := "res://data/%s_road.json" % set_name
	if not FileAccess.file_exists(path):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func load_island() -> Dictionary:
	return load_set("island")


## Nhà dọc đường (footprint OSM/Overture), để main.gd đưa vào lớp nhà chung.
static func island_houses(set_name := "island") -> Array:
	var path := "res://data/%s_buildings.json" % set_name
	if not FileAccess.file_exists(path):
		return []
	return JSON.parse_string(FileAccess.get_file_as_string(path)).buildings


static func island_trees(set_name := "island") -> PackedFloat32Array:
	var path := "res://data/%s_trees.f32" % set_name
	if not FileAccess.file_exists(path):
		return PackedFloat32Array()
	return FileAccess.get_file_as_bytes(path).to_float32_array()


## Dựng nhánh thứ `which`. Đường nhánh và mảng nhựa ngã ba gắn vào nhánh đầu.
func raise_arm(base_mats: Dictionary, info: Dictionary, which: int, leaf_mat: Material, noise: Texture2D, lamp_head: Material) -> void:
	arm = info.arms[which]
	road = arm.duplicate()
	road.merge({"side": info.side if which == 0 else [], "km": [], "stops": []})
	half_w = float(arm.half)
	items_path = "res://data/%s_items_%s.f32" % [info.get("set", "island"), str(arm.name).to_lower()]
	_rng.seed = 483 + which
	_noise.seed = 483
	_noise.frequency = 0.16
	_noise.fractal_octaves = 3
	_mats = base_mats.duplicate()
	var asphalt := ShaderMaterial.new()
	asphalt.shader = Pbr.shader("island_road")
	asphalt.set_shader_parameter("noise_tex", noise)
	var rock := ShaderMaterial.new()
	rock.shader = Pbr.shader("coast_rock")
	rock.set_shader_parameter("noise_tex", noise)
	_mats["road"] = asphalt
	_mats["rock"] = rock
	var m: Array = road.main
	var n := m.size() / 3
	for k in n:
		_pt.append(Vector3(m[k * 3], m[k * 3 + 2], -float(m[k * 3 + 1])))
	for k in n:
		var d := _pt[mini(k + 1, n - 1)] - _pt[maxi(k - 1, 0)]
		d.y = 0.0
		d = d.normalized()
		_fwd.append(d)
		_left.append(Vector3(d.z, 0, -d.x))
	for a in range(0, n - 1, CHUNK):
		_part("Island%d" % (a / CHUNK), _segment_all.bind(a, mini(a + CHUNK, n - 1)), ["road", "concrete", "rock"], {"road": 9000.0, "rock": 2600.0, "concrete": 900.0})
	_side_roads()
	if road.has("bridge"):
		_bridge_gia_luan(road.bridge)
	if which == 0:
		for k in info.junctions.size():
			_part("IslandJunction%d" % k, _junction.bind(info.junctions[k]), ["road", "concrete", "grass", "trim"], {"road": 6000.0})
	_things(leaf_mat, lamp_head)
	for a in range(10, n - 34, 150): # tests/check_catco.gd: mỗi đoạn 120 m, rải đều cả nhánh
		var line := PackedVector3Array()
		for k in range(a, a + 30):
			line.append(_e(k, 1.0, 1.6))
		walk_paths.append(["%s %s s=%d m" % ["đường Gia Luận nhánh" if info.get("set", "") == "gia_luan" else "đường xuyên đảo nhánh", arm.name, a * 4], line])


func _half(k: int) -> float:
	return half_w + float(road.wide[k])


## Tứ giác mặt đường có bề rộng thay đổi: UV2.y giữ nửa bề rộng ở từng đầu để vạch mép bám đúng mép nhựa.
func _strip(p: Array, u: Array, s0: float, h0: float, h1: float, kind: float, c0: Color, c1: Color) -> void:
	var st: SurfaceTool = _st["road"]
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var e1: Vector3 = p[t[1]] - p[t[0]]
		var e2: Vector3 = p[t[2]] - p[t[0]]
		if e1.cross(e2).y > 0.0:
			t = [t[0], t[2], t[1]]
		for i: int in t:
			var far := i >= 2
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u[i], s0 + (4.0 if far else 0.0)))
			st.set_uv2(Vector2(kind, h1 if far else h0))
			st.set_color(c1 if far else c0)
			st.add_vertex(p[i])


## Đoạn mặt bê tông xi măng (đường ra Gia Luận qua hai đèo).
func _slab(k: int) -> bool:
	return road.has("slab") and int(road.slab[k]) == 1


func _paint(k: int) -> Color:
	var c := _lane_color(k)
	var village := int(road.kindL[k]) == 4 or int(road.kindR[k]) == 4
	if int(road.paint) == 0: # nhánh Hiền Hào hẹp 5,8 m: không vạch
		return Color(0, 0, 0, 0)
	return Color(c.r if not village else 0.0, c.g, c.b, 1.0 if c.a > 0.9 else 0.0)


func _segment_all(a: int, b: int) -> void:
	for k in range(a, b):
		var h0 := _half(k)
		var h1 := _half(k + 1)
		var p := [_e(k, 1, half_w), _e(k, -1, half_w), _e(k + 1, -1, half_w), _e(k + 1, 1, half_w)]
		_strip(p, [h0, -h0, -h1, h1], k * 4.0, h0, h1, 2.0 if _slab(k) else 0.0, _paint(k), _paint(k + 1))
		_solid(p[0], p[1], p[2], p[3])
		for sg: float in [1.0, -1.0]:
			_shoulder(k, sg)
	for sg: float in [1.0, -1.0]:
		_cliffs(a, b, sg)


## Lề: đèo rải nhựa tới chân rào, làng lát bê tông sát nhà, còn lại là sỏi đất; ngoài cùng vát xuống nền.
func _shoulder(k: int, sg: float) -> void:
	var kind := int((road.kindL if sg > 0 else road.kindR)[k])
	var mouth := int((road.mouthL if sg > 0 else road.mouthR)[k]) == 1
	if kind == 7: # trên cầu: dầm và lan can ở _bridge_gia_luan
		return
	var side := _left[k] * sg
	var w := VERGE
	var surface := 4.0
	var tail := Color("7d735c")
	if mouth:
		w = 2.6
		surface = 1.0
		tail = Color("8d897d")
	elif kind == 6 and k < 9 and int(road.paint) == 1: # trong mảng nhựa ngã ba Áng Sỏi
		return
	elif kind == 4 or kind == 6:
		w = APRON
		surface = 2.0
		tail = Color("8d897d")
	elif k < int(road.new):
		w = 1.2
		surface = 0.0
		tail = Color("8d897d")
	var out := half_w + w
	var drop := -0.03
	var p := [_e(k, sg, half_w), _e(k + 1, sg, half_w), _e(k + 1, sg, out, drop), _e(k, sg, out, drop)]
	var q := [p[0], p[3], p[2], p[1]] # dọc theo tuyến: hai điểm đầu ở mặt cắt k
	var h0 := _half(k)
	var h1 := _half(k + 1)
	_strip(q, [h0 * sg, (h0 + w) * sg, (h1 + w) * sg, h1 * sg], k * 4.0, h0, h1, surface, Color(0, 0, 0, 0), Color(0, 0, 0, 0))
	_solid(p[0], p[1], p[2], p[3])
	_quad("concrete", _e(k, sg, out, drop), _e(k + 1, sg, out, drop), _e(k + 1, sg, out + 0.35, -0.45), _e(k, sg, out + 0.35, -0.45), (side + Vector3.UP).normalized(), tail)
	if kind == 6 and not mouth:
		return
	if (k == 0 or k == _pt.size() - 2): # bịt đầu
		var e := k if k == 0 else k + 1
		_quad("concrete", _e(e, sg, half_w, -0.4), _e(e, sg, out, -0.4), _e(e, sg, out, drop), _e(e, sg, half_w), _fwd[k] * (-1.0 if k == 0 else 1.0), tail)


## Cầu Gia Luận (OSM way 85682288, dài 112 m): bản bê tông, gờ và lan can ống thép, trụ chống xuống khe. Hình dáng, số trụ, độ sâu khe: ESTIMATED.
func _bridge_gia_luan(b: Array) -> void:
	var k0 := ceili(float(b[0]) / 4.0)
	var k1 := ceili(float(b[1]) / 4.0)
	_part("GiaLuanBridge", func() -> void:
		var c := Color("b4afa3")
		for k in range(k0, k1):
			for sg: float in [1.0, -1.0]:
				var w := half_w + 0.85
				var side := _left[k] * sg
				_quad("concrete", _e(k, sg, half_w), _e(k + 1, sg, half_w), _e(k + 1, sg, half_w, 0.18), _e(k, sg, half_w, 0.18), -side, c)
				_quad("concrete", _e(k, sg, half_w, 0.18), _e(k + 1, sg, half_w, 0.18), _e(k + 1, sg, w, 0.18), _e(k, sg, w, 0.18), Vector3.UP, c.lightened(0.08))
				_quad("concrete", _e(k, sg, w, -0.95), _e(k + 1, sg, w, -0.95), _e(k + 1, sg, w, 0.18), _e(k, sg, w, 0.18), side, c.darkened(0.08))
				_solid(_e(k, sg, half_w, 0.18), _e(k + 1, sg, half_w, 0.18), _e(k + 1, sg, w, 0.18), _e(k, sg, w, 0.18))
				_solid(_e(k, sg, half_w), _e(k + 1, sg, half_w), _e(k + 1, sg, half_w, 0.18), _e(k, sg, half_w, 0.18))
				_solid(_e(k, sg, w - 0.15), _e(k + 1, sg, w - 0.15), _e(k + 1, sg, w - 0.15, 1.25), _e(k, sg, w - 0.15, 1.25))
				for z: float in [0.0, 0.5]:
					var p := _e(k, sg, w - 0.15, 0.18).lerp(_e(k + 1, sg, w - 0.15, 0.18), z)
					_bar("concrete", p - _fwd[k] * 0.09, p + _fwd[k] * 0.09, 0.18, 0.85, Color("d8d4c8"))
				for h: float in [0.42, 0.78]:
					_bar("trim", _e(k, sg, w - 0.15, 0.18 + h), _e(k + 1, sg, w - 0.15, 0.18 + h), 0.08, 0.08, Color("c23a30") if (k / 2) % 2 == 0 else Color("e9e7e0"))
			var o := half_w + 0.85
			_quad("concrete", _e(k, 1.0, o, -0.95), _e(k, -1.0, o, -0.95), _e(k + 1, -1.0, o, -0.95), _e(k + 1, 1.0, o, -0.95), Vector3.DOWN, c.darkened(0.2))
		for f: float in [0.36, 0.5, 0.64]:
			var k := int(lerpf(k0, k1, f))
			_bar("concrete", _e(k, 1.0, half_w + 0.4, -1.5), _e(k, -1.0, half_w + 0.4, -1.5), 0.9, 0.6, c)
			for x: float in [-2.4, 2.4]:
				var q := _pt[k] + _left[k] * x
				_drum(Vector2(q.x, q.z), _pt[k].y - 6.5, _pt[k].y - 1.45, 0.4, c.darkened(0.06), "concrete")
		for sg: float in [-1.0, 1.0]:
			_name_board(_board_at(k0, k1, sg)), ["concrete", "trim"], {"concrete": 1200.0, "trim": 350.0})
	for sg: float in [-1.0, 1.0]:
		var t := _board_at(k0, k1, sg)
		_label("CẦU GIA LUẬN", t.origin + t.basis.z * sg * 0.06 + Vector3.UP * 2.1, t.basis.z * sg, 0.24, 1.6, Color.WHITE, 120.0)


func _board_at(k0: int, k1: int, sg: float) -> Transform3D:
	var k := k0 - 2 if sg < 0.0 else k1 + 2
	return Transform3D(Basis(_left[k], Vector3.UP, _fwd[k]), _pt[k] + _left[k] * sg * (_half(k) + 1.9))
