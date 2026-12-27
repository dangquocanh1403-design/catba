class_name PortDetails
extends CaiVieng
## Đồ vật và dấu vết nhỏ của bến phà Cái Viềng, dựng theo 128 ảnh người dân đăng trên Google Maps (2024–12/2026, chỉ xem, không đưa ảnh vào game):
## rào đỏ trắng, chốt gác, biển P 60, quầy dù bán nước, thùng xốp, cột và dây điện, máng nước, ổ điện, bình nước, dây neo, rong rêu, vết nứt, vệt bánh xe.
## Thứ có trong ảnh nhưng không đo được chỗ đứng chính xác: vị trí ESTIMATED. Hàng hóa, chữ trên bảng nhỏ: TRANG TRÍ.

const OFF := Color("ecebe4")
var _dec: SurfaceTool


func raise_details(noise: Texture2D) -> void:
	site = load_site()
	if site.is_empty():
		return
	_rng.seed = 97
	_y = float(site.pave)
	_mats = materials(noise)
	night_mats = [_mats.bulb]
	_part("Props", _yard_props, 420.0)
	_part("Stalls", _stalls, 420.0)
	_part("HallFit", _hall_fit, 420.0)
	_part("ShopFit", _shop_fit, 420.0)
	_part("RampFit", _ramp_fit, 420.0)
	_part("Wires", _wires, 900.0)
	_ground_marks(noise)


# ---------- dấu vết trên mặt sân ----------

## Vết phẳng quanh tâm c, trục u và v (thế giới, đã nhân nửa cỡ). kind: 0 loang, 1 vệt bánh, 2 nứt, 3 mảng vá, 4 rong rêu.
func _decal(c: Vector3, u: Vector3, v: Vector3, kind: int, tone: float, strength: float) -> void:
	var col := Color(tone, kind / 4.0, _rng.randf(), strength)
	var n := v.cross(u).normalized()
	if n.y < 0.0:
		n = -n
	var p := [c - u - v, c + u - v, c + u + v, c - u + v]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var order := [0, 1, 2, 0, 2, 3]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		_dec.set_color(col)
		_dec.set_normal(n)
		_dec.set_uv(uv[i])
		_dec.set_uv2(Vector2(u.length(), v.length()))
		_dec.add_vertex(p[i])


func _on_yard(d: float, o: float) -> bool:
	return Geometry2D.is_point_in_polygon(_lane(d, o), _yard_ring)


var _yard_ring := PackedVector2Array()


func _ground_marks(noise: Texture2D) -> void:
	_dec = SurfaceTool.new()
	_dec.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in site.yard[0]:
		_yard_ring.append(_g(p))
	var a := _d3((LANE1 - LANE0).normalized())
	var b := Vector3(-a.z, 0, a.x)
	var put := func(d: float, o: float, half_l: float, half_w: float, ang: float, kind: int, tone: float, k: float, lift: float) -> void:
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: # nằm gọn trong mặt nhựa
			var q := Vector2(e.x * half_l, e.y * half_w).rotated(ang) * 0.9
			if not _on_yard(d + q.x, o + q.y):
				return
		_decal(_v(_lane(d, o), _y + lift), (a * cos(ang) + b * sin(ang)) * half_l, (b * cos(ang) - a * sin(ang)) * half_w, kind, tone, k)
	for k in 14: # mảng nhựa vá
		put.call(_rng.randf_range(-15, 138), _rng.randf_range(-19, 11), _rng.randf_range(1.2, 4.5), _rng.randf_range(0.8, 2.2), 0.0, 3, _rng.randf_range(0.16, 0.42), 0.55, 0.008)
	for k in 46: # loang dầu, nước đọng khô, bụi cát
		var dusty := k % 3 == 0
		var r := _rng.randf_range(0.35, 2.6)
		put.call(_rng.randf_range(-15, 140), _rng.randf_range(-20, 12), r, r * _rng.randf_range(0.5, 1.0), _rng.randf() * PI, 0, 0.62 if dusty else 0.12, 0.30 if dusty else _rng.randf_range(0.35, 0.65), 0.011)
	for k in 30: # vết nứt
		put.call(_rng.randf_range(-15, 140), _rng.randf_range(-19, 11), _rng.randf_range(2.0, 7.0), _rng.randf_range(0.5, 1.3), _rng.randf() * PI, 2, 0.10, 0.85, 0.013)
	for o: float in [-0.7, 3.0, 6.6, -5.0]: # vệt bánh dọc làn, đậm trên vạch
		for s: float in [-0.74, 0.74]:
			for k in 6:
				put.call(16.0 + 22.0 * k + _rng.randf_range(-2, 2), o + s + _rng.randf_range(-0.12, 0.12), 13.0, 0.17, _rng.randf_range(-0.006, 0.006), 1, 0.10, 0.42, 0.028)
	for k in 9: # vệt vòng ra dốc
		put.call(126.0 + _rng.randf_range(-6, 6), _rng.randf_range(-14, 8), 9.0, 0.16, _rng.randf_range(-0.35, 0.35), 1, 0.08, 0.40, 0.028)
	# dốc phà: vệt bánh hướng về mũi phà, rong rêu sát mép nước, mảng ướt
	_ramp_frame()
	var w: float = site.ramp.width
	var on := func(s: float, t: float, hs: float, ht: float, ang: float, kind: int, tone: float, k: float) -> void:
		var y0 := _ramp_y(t) + 0.03
		var along := Vector3(_n.x, _ramp_y(1.0) - _ramp_y(0.0), _n.y).normalized()
		var across := _d3(_u)
		_decal(_q(s, t, y0), (along * cos(ang) + across * sin(ang)) * ht, (across * cos(ang) - along * sin(ang)) * hs, kind, tone, k)
	for k in 7: # từng đôi vệt song song, hướng về cầu dẫn
		var s0 := 31.6 + 1.75 * k
		var turn := _rng.randf_range(-0.025, 0.025)
		for g: float in [-0.75, 0.75]:
			on.call(s0 + g, 14.0, 0.2, 11.0, turn, 1, 0.10, 0.45)
	for k in 26:
		on.call(_rng.randf_range(2.0, w - 2.0), _rng.randf_range(19.5, 25.5), _rng.randf_range(1.0, 2.6), _rng.randf_range(0.6, 1.8), _rng.randf_range(-0.3, 0.3), 4, _rng.randf_range(0.28, 0.42), 0.75)
	for k in 14:
		on.call(_rng.randf_range(2.0, w - 2.0), _rng.randf_range(2.0, 17.0), _rng.randf_range(0.8, 2.4), _rng.randf_range(0.8, 2.6), _rng.randf() * PI, 0, 0.16, 0.38)
	for k in 12:
		on.call(_rng.randf_range(4.0, w - 4.0), _rng.randf_range(3.0, 16.0), _rng.randf_range(0.5, 1.2), _rng.randf_range(2.0, 5.0), _rng.randf() * PI, 2, 0.10, 0.8)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground_decal.gdshader")
	mat.set_shader_parameter("noise_tex", noise)
	_dec.index()
	var mi := MeshInstance3D.new()
	mi.name = "GroundMarks"
	mi.mesh = _dec.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 260.0
	add_child(mi)


# ---------- sân ----------

func _fence_panel(c: Vector2, d: Vector2, k: int) -> void:
	_xf = _stand(c, d, _y)
	_fence_local(k)
	_xf = Transform3D.IDENTITY


func _buoy(c: Vector3, n: Vector3) -> void:
	var x := n.cross(Vector3.UP).normalized()
	for k in 16:
		var col := OFF if k % 4 == 0 else Color("e2602a")
		var e := []
		for q in 2:
			var a := TAU * (k + q) / 16.0
			e.append(x * cos(a) + Vector3.UP * sin(a))
		for r: Array in [[0.36, 0.0, 0.33, 0.06], [0.33, 0.06, 0.24, 0.06], [0.24, 0.06, 0.21, 0.0]]:
			_quad("trim", c + e[0] * r[0] + n * r[1], c + e[1] * r[0] + n * r[1], c + e[1] * r[2] + n * r[3], c + e[0] * r[2] + n * r[3], (n + (e[0] + e[1]) * (0.5 if r[0] > 0.35 else (-0.5 if r[0] < 0.25 else 0.0))).normalized(), col)


## Biển tròn, biển chữ nhật trên cột sọc đỏ trắng.
func _sign_post(p: Vector2, h: float) -> void:
	for k in 8:
		_tube(_v(p, _y + h * k / 8.0), _v(p, _y + h * (k + 1) / 8.0), 0.04, 0.04, RED if k % 2 else OFF, "trim", 8, false)
	_block("wall", p, Vector2.RIGHT, 0.4, 0.4, _y, _y + 0.10, Color("a9a598"))
	_wall_hit(_v(p + Vector2(-0.06, 0), _y), _v(p + Vector2(0.06, 0), _y), 2.0)


func _yard_props() -> void:
	var a := (LANE1 - LANE0).normalized()
	var b := Vector2(-a.y, a.x)
	# rào tách làn xe máy với làn ô tô, chừa lối đi bộ
	for k in 12:
		_fence_panel(_lane(98.5 + 2.02 * k, 8.75), a, k)
	for k in 3:
		_fence_panel(_lane(64.6, -9.6 - 2.02 * k), b, k)
	# chốt gác cạnh dốc: nhà tôn đen mái xanh, cần chắn, phao cứu sinh (ảnh 05/2026)
	_xf = _stand(_lane(138.4, 13.4), a, _y)
	_box3("wall", Vector3(-1.3, 0, -1.1), Vector3(1.3, 0.12, 1.1), Color("a9a598"))
	_box3("trim", Vector3(-1.15, 0.12, -0.95), Vector3(1.15, 1.05, 0.95), Color("2a2d31"), true)
	_box3("glass", Vector3(-1.12, 1.05, -0.92), Vector3(1.12, 2.0, 0.92), Color("202c33"))
	for q: Vector2 in [Vector2(-1.12, -0.92), Vector2(1.12, -0.92), Vector2(-1.12, 0.92), Vector2(1.12, 0.92), Vector2(0, -0.94), Vector2(0, 0.94)]:
		_box3("trim", Vector3(q.x - 0.04, 1.05, q.y - 0.04), Vector3(q.x + 0.04, 2.0, q.y + 0.04), Color("2a2d31"))
	_box3("trim", Vector3(-1.15, 2.0, -0.95), Vector3(1.15, 2.35, 0.95), Color("2a2d31"))
	_hip("sheet", Vector2.ZERO, Vector2.RIGHT, 3.2, 2.7, 2.36, 0.55, SHEET_BLUE)
	_box3("trim", Vector3(-1.05, 1.35, -1.0), Vector3(1.05, 1.95, -0.96), BANNER)
	_label("TRẠM ĐIỀU HÀNH", Vector3(0, 1.77, -1.02), Vector3.FORWARD, 0.17, 1.9, Color("f6f5ef"), 70.0, 4)
	_label("XE DỪNG CHỜ HIỆU LỆNH", Vector3(0, 1.52, -1.02), Vector3.FORWARD, 0.11, 1.9, Color("f3d34a"), 50.0, 2)
	_buoy(Vector3(-1.2, 1.0, 0.35), Vector3.LEFT)
	_xf = Transform3D.IDENTITY
	var gate := _lane(136.0, 11.4)
	_block("trim", gate, a, 0.36, 0.3, _y, _y + 1.0, Color("c9392e"))
	_wall_hit(_v(gate - a * 0.2, _y), _v(gate + a * 0.2, _y), 1.0)
	for i in 9:
		var up := (Vector3.UP * 0.985 + _d3(b) * 0.17).normalized()
		_tube(_v(gate, _y + 0.9) + up * 0.5 * i, _v(gate, _y + 0.9) + up * 0.5 * (i + 1), 0.045, 0.045, RED if i % 2 else OFF, "trim", 6, false)
	# biển làn: ô tô chờ, tốc độ, mũi tên thấp (ảnh)
	var p := _lane(131.5, 9.4)
	_sign_post(p, 3.4)
	_xf = _stand(p, b, _y)
	var g := signf((_xf.basis * Vector3(0, 0, 1)).dot(-_d3(a)))
	_box3("trim", Vector3(-0.48, 1.95, -0.03), Vector3(0.48, 3.5, 0.03), Color("1c4f96"))
	_box3("trim", Vector3(-0.44, 1.99, minf(0.03 * g, 0.036 * g)), Vector3(0.44, 3.46, maxf(0.03 * g, 0.036 * g)), Color("235fae"))
	_label("P", Vector3(0, 3.0, 0.05 * g), Vector3(0, 0, g), 0.72, 0.8, OFF, 140.0, 12)
	_label("60", Vector3(0, 2.3, 0.05 * g), Vector3(0, 0, g), 0.44, 0.8, OFF, 140.0, 8)
	_xf = Transform3D.IDENTITY
	for q: Array in [[121.8, -4.2, 1.0], [121.8, 1.4, 1.0], [26.0, -4.6, -1.0]]: # mũi tên trắng nền xanh trên chân thấp
		_xf = _stand(_lane(q[0], q[1]), b, _y)
		var f := signf((_xf.basis * Vector3(0, 0, 1)).dot(-_d3(a) * float(q[2])))
		_box3("trim", Vector3(-0.75, 0.42, -0.025), Vector3(0.75, 0.92, 0.025), Color("1f5fae"))
		_box3("trim", Vector3(-0.45, 0.60, minf(0.025 * f, 0.03 * f)), Vector3(0.35, 0.74, maxf(0.025 * f, 0.03 * f)), OFF)
		var tip := 0.62 if f > 0.0 else -0.62
		_tri("trim", Vector3(tip, 0.67, 0.031 * f), Vector3(tip * 0.5, 0.48, 0.031 * f), Vector3(tip * 0.5, 0.86, 0.031 * f), Vector3(0, 0, f), OFF)
		for x: float in [-0.6, 0.6]:
			_strut(Vector3(x, 0.03, -0.28), Vector3(x, 0.5, 0), 0.04, Color("8b9194"))
			_strut(Vector3(x, 0.03, 0.28), Vector3(x, 0.5, 0), 0.04, Color("8b9194"))
		_xf = Transform3D.IDENTITY
	# dây xích nối các cọc tiêu, nắp cống, rãnh thoát nước sát bó vỉa
	for k in 6:
		var c := _lane(12.0 + 23.0 * k, [9.6, -1.2, 10.2, 9.9, 9.6, -12.0][k])
		if not Geometry2D.is_point_in_polygon(c, _line(site.yard[0])):
			continue
		_disc(c, 0.38, _y + 0.012, Color("55524c"))
		_disc(c, 0.31, _y + 0.018, Color("3b3936"))
		for s in 3:
			_block("steel", c + b * (-0.14 + 0.14 * s), a, 0.42, 0.035, _y + 0.018, _y + 0.024, Color("6b6862"))
	for k in 16:
		var c := _lane(22.0 + 2.7 * k, 10.95 + 0.055 * k)
		_block("steel", c, a, 0.9, 0.36, _y + 0.004, _y + 0.014, Color("2b2a28"))
		for s in 8:
			_block("steel", c + a * (-0.38 + 0.108 * s), b, 0.34, 0.045, _y + 0.012, _y + 0.022, Color("6d6b66"))
	# loa, camera trên cột cờ hiệu; bảng nội quy lớn
	_board(_lane(92.4, 14.0), -b, 2.6, 1.7, "NỘI QUY BẾN PHÀ", 7)
	_board(_lane(28.0, 16.6), -b, 2.2, 1.4, "GIÁ VÉ QUA PHÀ", 6)
	# thùng đá, bao cát chặn rào
	for q: Array in [[97.6, 8.75], [122.4, 8.75], [64.6, -8.2]]:
		var c := _lane(q[0], q[1])
		for m in 3:
			_sack(_v(c + a * (0.12 * (m - 1)) + b * (0.1 * (m % 2)), _y + 0.15 * m), a, Color("b9ad93"))


func _disc(c: Vector2, r: float, y: float, col: Color) -> void:
	for k in 16:
		_tri("steel", _v(c, y), _v(c + Vector2.from_angle(TAU * k / 16.0) * r, y), _v(c + Vector2.from_angle(TAU * (k + 1) / 16.0) * r, y), Vector3.UP, col)


func _sack(c: Vector3, d: Vector2, col: Color) -> void:
	var u := _d3(d)
	_tube(c + Vector3.UP * 0.11 - u * 0.28, c + Vector3.UP * 0.11, 0.07, 0.15, col, "wall", 8, false)
	_tube(c + Vector3.UP * 0.11, c + Vector3.UP * 0.11 + u * 0.28, 0.15, 0.07, col.darkened(0.06), "wall", 8)


## Bảng thông báo hai chân, dòng chữ nhỏ vẽ bằng gạch.
func _board(c: Vector2, n: Vector2, w: float, h: float, title: String, lines: int) -> void:
	_xf = _stand(c, n.orthogonal(), _y + 0.12)
	var g := signf((_xf.basis * Vector3(0, 0, 1)).dot(_d3(n)))
	for x: float in [-w * 0.42, w * 0.42]:
		_tube(Vector3(x, 0, 0), Vector3(x, 1.05 + h, 0), 0.035, 0.035, Color("9aa0a4"), "trim", 8)
	_box3("trim", Vector3(-w * 0.5, 0.95, -0.03), Vector3(w * 0.5, 0.95 + h, 0.03), Color("e9e9e4"))
	_box3("trim", Vector3(-w * 0.5, 0.95 + h - 0.36, minf(0.0, 0.036 * g)), Vector3(w * 0.5, 0.95 + h, maxf(0.0, 0.036 * g)), BANNER)
	_label(title, Vector3(0, 0.95 + h - 0.19, 0.045 * g), Vector3(0, 0, g), 0.22, w * 0.9, OFF, 90.0, 5)
	for k in lines:
		var y := 0.95 + h - 0.52 - (h - 0.62) * k / lines
		var e := _rng.randf_range(0.55, 0.88)
		_box3("trim", Vector3(-w * 0.44, y - 0.018, minf(0.0, 0.034 * g)), Vector3(w * (-0.44 + e), y + 0.018, maxf(0.0, 0.034 * g)), Color("5b6b80") if k % 3 else Color("b5382f"))
	_wall_hit(Vector3(-w * 0.45, 0, 0), Vector3(w * 0.45, 0, 0), 2.0)
	_xf = Transform3D.IDENTITY


# ---------- quầy dù bán nước ----------

func _stalls() -> void:
	var a := (LANE1 - LANE0).normalized()
	var b := Vector2(-a.y, a.x)
	var hues := [Color("2f74bd"), Color("d8568a"), Color("2f8a5a"), Color("cf4433"), Color("e0b53a"), Color("2f74bd"), Color("d8568a")]
	for k in 6:
		_stall(_lane(30.5 + 4.4 * k, 17.4 + 0.22 * (k % 2)), a, -b, hues[k], k)
	_stall(_lane(88.6, 15.4), a, -b, hues[1], 7)
	_stall(_lane(-6.0, 14.4), a, -b, hues[5], 8)


## Quầy: dù lớn có diềm, bàn phủ khăn, tủ kính, chai nước, thùng xốp, thùng đá xanh, ghế nhựa, túi treo. `out` = phía khách đứng.
func _stall(c: Vector2, d: Vector2, out: Vector2, hue: Color, k: int) -> void:
	_xf = _stand(c, d, _y + 0.03)
	var g := signf((_xf.basis * Vector3(0, 0, 1)).dot(_d3(out)))
	var P := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z * g)
	# dù 10 múi, cán, đế bê tông
	_tube(Vector3(0, 0, -0.35 * g), Vector3(0, 2.75, -0.35 * g), 0.025, 0.025, Color("d9dadb"), "trim", 6)
	_tube(Vector3(0, 0, -0.35 * g), Vector3(0, 0.16, -0.35 * g), 0.24, 0.22, Color("a7a398"), "wall", 10)
	const M := 10
	var top := Vector3(0, 2.78, -0.35 * g)
	for q in M:
		var u := Vector3(cos(TAU * q / M), 0, sin(TAU * q / M))
		var v := Vector3(cos(TAU * (q + 1) / M), 0, sin(TAU * (q + 1) / M))
		var col := hue if q % 2 else (OFF if k % 3 else hue.lightened(0.25))
		var n := ((u + v) * 0.5 + Vector3.UP * 1.8).normalized()
		var m0 := top + u * 0.8 - Vector3.UP * 0.20
		var m1 := top + v * 0.8 - Vector3.UP * 0.20
		var e0 := top + u * 1.45 - Vector3.UP * 0.56
		var e1 := top + v * 1.45 - Vector3.UP * 0.56
		_tri("plain", top, m0, m1, n, col)
		_quad("plain", m0, m1, e1, e0, n, col)
		_quad("plain", e0, e1, e1 - Vector3.UP * 0.17, e0 - Vector3.UP * 0.17, (u + v).normalized(), col.darkened(0.08))
		_strut(top - Vector3.UP * 0.45 + u * 0.05, top + u * 0.95 - Vector3.UP * 0.31, 0.016, Color("c9ccce"))
	# bàn, khăn phủ, tủ kính
	_box3("wood", P.call(-0.95, 0.0, 0.05 if g > 0 else 0.65), P.call(0.95, 0.74, 0.65 if g > 0 else 0.05), Color("8a6a4c") if k % 2 else hue.darkened(0.15), true)
	_box3("trim", P.call(-1.0, 0.74, 0.0 if g > 0 else 0.70), P.call(1.0, 0.78, 0.70 if g > 0 else 0.0), Color("d9d7cf"))
	_box3("glass", P.call(-0.9, 0.78, 0.18 if g > 0 else 0.58), P.call(-0.05, 1.22, 0.58 if g > 0 else 0.18), Color("6f8f98"))
	_box3("trim", P.call(-0.92, 1.22, 0.16 if g > 0 else 0.60), P.call(-0.03, 1.25, 0.60 if g > 0 else 0.16), Color("c9cccd"))
	var drink := [Color("c23a2c"), Color("3a8f4a"), Color("d98a2b"), Color("d8e6ea"), Color("5a3a22"), Color("d8e6ea")]
	for r in 2:
		for q in 8:
			var at: Vector3 = P.call(0.06 + 0.11 * q, 0.78, 0.18 + 0.16 * r)
			var col: Color = drink[(q + r + k) % drink.size()]
			_tube(at, at + Vector3.UP * 0.17, 0.032, 0.032, col, "trim", 6, false)
			_tube(at + Vector3.UP * 0.17, at + Vector3.UP * 0.23, 0.03, 0.012, col, "trim", 6)
	for q in 6: # túi bánh treo trên dây
		var at: Vector3 = P.call(-0.85 + 0.34 * q, 1.95, 0.45)
		_box3("plain", at + Vector3(-0.09, -0.30, -0.03), at + Vector3(0.09, 0.0, 0.03), [Color("d94a3a"), Color("e8c23c"), Color("4a9a5a"), Color("e88a3a")][(q + k) % 4])
	_strut(P.call(-1.0, 1.97, 0.45), P.call(1.0, 1.97, 0.45), 0.012, Color("55585a"))
	for x: float in [-1.0, 1.0]:
		_tube(P.call(x, 0.0, 0.45), P.call(x, 1.98, 0.45), 0.014, 0.014, Color("8d9396"), "trim", 5)
	# thùng đá xanh nắp trắng, thùng xốp, két nhựa
	_box3("trim", P.call(1.15, 0.0, -0.05 if g > 0 else 0.42), P.call(1.85, 0.42, 0.42 if g > 0 else -0.05), Color("2a6fc4"))
	_box3("trim", P.call(1.12, 0.42, -0.08 if g > 0 else 0.45), P.call(1.88, 0.50, 0.45 if g > 0 else -0.08), Color("e6ecef"))
	_box3("wall", P.call(-1.75, 0.0, 0.05 if g > 0 else 0.50), P.call(-1.15, 0.36, 0.50 if g > 0 else 0.05), Color("ecece6"))
	_box3("wall", P.call(-1.77, 0.36, 0.03 if g > 0 else 0.52), P.call(-1.13, 0.41, 0.52 if g > 0 else 0.03), Color("f3f3ee"))
	for q in 3:
		_beer(P.call(-1.42, 0.27 * q, -0.45), [RED, Color("2f6fb8"), Color("e0b53a")][(q + k) % 3])
	for q in 3: # ghế nhựa thấp
		var at: Vector3 = P.call(-0.8 + 0.8 * q, 0.0, 1.35 + 0.2 * (q % 2))
		_stool(at, [RED, Color("2f6fb8"), RED][q])
	Crowd.add(Crowd.ADULTS[k % Crowd.ADULTS.size()], PackedVector3Array([_xf * Vector3(0.25, 0, -0.9 * g)]), atan2(_d3(out).x, _d3(out).z), k % 2 == 0, Crowd.SHIRTS[(k * 3) % Crowd.SHIRTS.size()])
	_xf = Transform3D.IDENTITY


func _stool(at: Vector3, col: Color) -> void:
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_strut(at + Vector3(e.x * 0.15, 0, e.y * 0.15), at + Vector3(e.x * 0.11, 0.28, e.y * 0.11), 0.035, col)
	_box3("trim", at + Vector3(-0.14, 0.28, -0.14), at + Vector3(0.14, 0.31, 0.14), col)


## Két nhựa: bốn thành có rãnh, cổ chai nhô lên.
func _beer(at: Vector3, col: Color) -> void:
	_box3("trim", at + Vector3(-0.21, 0, -0.15), at + Vector3(0.21, 0.25, 0.15), col)
	for s: float in [-1.0, 1.0]:
		_box3("trim", at + Vector3(-0.17, 0.09, s * 0.151 - 0.003), at + Vector3(0.17, 0.15, s * 0.151 + 0.003), col.darkened(0.4))
	for q in 6:
		_tube(at + Vector3(-0.14 + 0.14 * (q % 3), 0.25, -0.07 + 0.14 * (q / 3)), at + Vector3(-0.14 + 0.14 * (q % 3), 0.30, -0.07 + 0.14 * (q / 3)), 0.02, 0.015, Color("4a3520"), "trim", 5)


# ---------- nhà chờ ----------

func _hall_fit() -> void:
	var L := _frame_line([-14060.3, 9877.1], [-14027.3, 9852.2], [0.6023, 0.7983])
	const W := 11.0
	var f := _y + 0.15
	var bw := L / 7.0
	var N3 := -_face()
	var zinc := Color("8f979b")
	# máng và ống thoát nước, dây điện, tủ điện, bình chữa cháy ở chân cột
	_box("steel", -1.3, L + 1.3, -2.16, -2.02, f + 2.98, f + 3.09, zinc, false, true)
	for i in 8:
		var s := clampf(bw * i, 0.15, L - 0.15)
		if i % 2 == 0:
			_tube(_q(s + 0.2, -2.08, f + 3.0), _q(s + 0.2, -0.22, f + 2.72), 0.045, 0.045, Color("dfe2e2"), "trim", 6, false)
			_tube(_q(s + 0.2, -0.22, f + 2.74), _q(s + 0.2, -0.22, f), 0.045, 0.045, Color("dfe2e2"), "trim", 6, false)
		_tube(_q(s - 0.16, 0.0, f + 0.4), _q(s - 0.16, 0.0, f + 4.0), 0.012, 0.012, Color("e8e8e4"), "trim", 5, false)
		if i % 3 == 1:
			_box("trim", s + 0.14, s + 0.24, -0.12, 0.12, f + 1.35, f + 1.75, Color("c9cdcf"))
			_tube(_q(s + 0.26, 0.28, f + 0.02), _q(s + 0.26, 0.28, f + 0.48), 0.075, 0.07, RED, "trim", 10)
			_tube(_q(s + 0.26, 0.28, f + 0.48), _q(s + 0.26, 0.28, f + 0.56), 0.025, 0.02, Color("2a2a2a"), "trim", 6)
	# bạt xanh che nắng hông tây, buộc dây (ảnh 05/2026)
	for k in 8:
		var t0 := 0.4 + 1.3 * k
		var z0 := 0.10 * sin(k * 2.1)
		var z1 := 0.10 * sin((k + 1) * 2.1)
		_quad("plain", _q(-0.22 - z0, t0, f + 3.3), _q(-0.22 - z1, t0 + 1.3, f + 3.3), _q(-0.30 + z1, t0 + 1.3, f + 2.75), _q(-0.30 + z0, t0, f + 2.75), -_d3(_u), Color("2a62ad").darkened(0.10 * (k % 2)))
	# loa phóng thanh, camera dưới mái, đèn báo thoát
	for s: float in [bw, bw * 3.0, bw * 5.0]:
		_tube(_q(s, -0.35, f + 3.35), _q(s, -0.75, f + 3.30), 0.05, 0.16, Color("d9dcdc"), "trim", 10, false)
		_box("trim", s + 0.35, s + 0.45, -0.45, -0.18, f + 3.25, f + 3.36, Color("f1f2f1"))
	# quầy bán đồ ăn trong nhà chờ: tủ kính, tủ mát, giá gói bánh, thùng đá (ảnh)
	var s0 := bw * 3.0 + 0.6
	_box("wood", s0, s0 + 3.6, 9.2, 9.8, f, f + 0.92, Color("9a6b45"), true)
	_box("trim", s0 - 0.05, s0 + 3.65, 9.12, 9.86, f + 0.92, f + 0.97, Color("ddd9cd"))
	_box("glass", s0 + 0.1, s0 + 1.5, 9.25, 9.7, f + 0.97, f + 1.42, Color("7f9aa2"))
	_box("trim", s0 + 3.9, s0 + 4.6, 9.9, 10.7, f, f + 1.95, Color("2b6cc0"), true)
	_box("glass", s0 + 3.98, s0 + 4.52, 9.86, 9.9, f + 0.3, f + 1.7, Color("9dbcc5"))
	for r in 4:
		_box("wood", s0, s0 + 3.6, 10.55, 10.85, f + 0.5 + 0.42 * r, f + 0.53 + 0.42 * r, Color("a37c55"))
		var x := s0 + 0.05
		while x < s0 + 3.4:
			var w := _rng.randf_range(0.12, 0.26)
			_box("trim", x, x + w, 10.55, 10.78, f + 0.53 + 0.42 * r, f + 0.53 + 0.42 * r + _rng.randf_range(0.16, 0.34), Color.from_hsv(_rng.randf(), 0.65, 0.82))
			x += w + 0.03
	_box("trim", s0, s0 + 3.6, 9.05, 9.10, f + 2.25, f + 2.7, RED)
	_label("NƯỚC GIẢI KHÁT - MÌ TÔM", _q(s0 + 1.8, 9.03, f + 2.48), N3, 0.24, 3.4, Color("ffe9a0"), 60.0, 4)
	for e: float in [s0, s0 + 3.6]:
		_box("trim", e - 0.03, e + 0.03, 9.04, 9.12, f + 0.95, f + 2.7, zinc)
	for k in 5:
		_beer(_q(s0 + 5.3, 10.1, f + 0.27 * k), [RED, Color("2f6fb8"), Color("2f8a5a")][k % 3])
		_tube(_q(s0 - 0.6 - 0.32 * (k % 3), 10.5, f + (0.42 if k > 2 else 0.0)), _q(s0 - 0.6 - 0.32 * (k % 3), 10.5, f + (0.80 if k > 2 else 0.38)), 0.14, 0.14, Color("7fb4d6"), "trim", 10) # bình nước 20 l
	# áp phích, bảng tin trên tường sau và vách phòng vé, đồng hồ tròn
	for k in 5:
		var s := bw * k + 0.5
		_box("trim", s, s + 0.62, W - 0.13, W - 0.10, f + 1.35, f + 2.2, [Color("e9e4d2"), Color("cfe0ea"), Color("e8cfc2")][k % 3])
		for r in 4:
			_box("trim", s + 0.07, s + 0.07 + _rng.randf_range(0.25, 0.48), W - 0.137, W - 0.13, f + 1.45 + 0.13 * r, f + 1.49 + 0.13 * r, Color("5e6d80"))
		_box("trim", s + 0.07, s + 0.55, W - 0.137, W - 0.13, f + 2.0, f + 2.13, RED)
	var ck := _q(L - 6.45, 7.4, f + 2.5)
	for k in 16:
		var p := _d3(_n) * cos(TAU * k / 16.0) + Vector3.UP * sin(TAU * k / 16.0)
		var q := _d3(_n) * cos(TAU * (k + 1) / 16.0) + Vector3.UP * sin(TAU * (k + 1) / 16.0)
		_tri("trim", ck - _d3(_u) * 0.03, ck - _d3(_u) * 0.03 + p * 0.22, ck - _d3(_u) * 0.03 + q * 0.22, -_d3(_u), OFF)
		_quad("trim", ck - _d3(_u) * 0.04 + p * 0.22, ck - _d3(_u) * 0.04 + q * 0.22, ck - _d3(_u) * 0.04 + q * 0.26, ck - _d3(_u) * 0.04 + p * 0.26, -_d3(_u), Color("2a2d31"))
	_strut(ck - _d3(_u) * 0.05, ck - _d3(_u) * 0.05 + Vector3.UP * 0.17, 0.018, Color("1c1c1c"))
	_strut(ck - _d3(_u) * 0.05, ck - _d3(_u) * 0.05 + _d3(_n) * 0.11, 0.022, Color("1c1c1c"))
	# hành lý khách để cạnh ghế
	for k in 7:
		var s := 4.4 + 4.3 * k
		var t: float = [4.0, 5.9, 7.8][k % 3]
		var col: Color = [Color("2b2d33"), Color("b0452f"), Color("3f6a8f"), Color("5d4a3a")][k % 4]
		_box("trim", s, s + 0.4, t, t + 0.25, f + 0.05, f + 0.65, col)
		_box("trim", s + 0.08, s + 0.32, t + 0.10, t + 0.13, f + 0.65, f + 0.95, Color("6d7174"))
		_box("trim", s + 0.05, s + 0.35, t - 0.012, t, f + 0.18, f + 0.24, col.lightened(0.18))
	# phía sau: ống nước, cục nóng điều hòa
	for s: float in [3.2, 9.6, 14.4]:
		_ac(_p(s, W + 6.4), _n, _y + 2.5)
	# chậu cây trước nhà ga tàu cao tốc, thùng rác xanh (ảnh)
	for k in 5:
		_plant(_p(43.0 + 0.95 * k, 6.6), _y + 0.05, k)


## Cục nóng điều hòa gắn tường: lồng quạt, giá đỡ, ống đồng.
func _ac(p: Vector2, n: Vector2, y: float) -> void:
	_xf = _stand(p + n * 0.24, n.orthogonal(), y)
	var g := signf((_xf.basis * Vector3(0, 0, 1)).dot(_d3(n)))
	_box3("trim", Vector3(-0.4, 0, -0.15), Vector3(0.4, 0.55, 0.15), Color("e4e5e1"))
	for k in 14:
		var a := TAU * k / 14.0
		var b := TAU * (k + 1) / 14.0
		_tri("trim", Vector3(-0.1, 0.28, 0.156 * g), Vector3(-0.1 + cos(a) * 0.22, 0.28 + sin(a) * 0.22, 0.156 * g), Vector3(-0.1 + cos(b) * 0.22, 0.28 + sin(b) * 0.22, 0.156 * g), Vector3(0, 0, g), Color("3a3e41") if k % 2 else Color("4c5154"))
	for x: float in [-0.3, 0.3]:
		_strut(Vector3(x, -0.02, -0.24 * g), Vector3(x, -0.02, 0.15 * g), 0.04, Color("8b8f92"))
	_tube(Vector3(0.42, 0.1, 0), Vector3(0.46, -1.4, -0.18 * g), 0.025, 0.025, Color("d9d6cb"), "trim", 5, false)
	_xf = Transform3D.IDENTITY


func _plant(p: Vector2, y: float, k: int) -> void:
	var clay: Color = [Color("a5583c"), Color("d9d6cc"), Color("3f6f8f")][k % 3]
	_tube(_v(p, y), _v(p, y + 0.42), 0.19, 0.27, clay, "wall", 12, false)
	_tube(_v(p, y + 0.42), _v(p, y + 0.48), 0.30, 0.30, clay, "wall", 12)
	for q in 16: # khóm lá dài cong
		var a := TAU * q / 16.0 + k
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x) * 0.05
		var h := 0.55 + 0.25 * float((q * 7) % 5) / 4.0
		var b := _v(p, y + 0.46) + o * 0.05
		var m := b + o * 0.22 + Vector3.UP * h
		var t := b + o * 0.50 + Vector3.UP * (h * 0.85)
		var col := Color("4d7d35").darkened(0.15 * (q % 3))
		_quad("plain", b - side * 0.5, b + side * 0.5, m + side, m - side, (o * 0.4 + Vector3.UP).normalized(), col)
		_tri("plain", m - side, m + side, t, (o + Vector3.UP).normalized(), col.lightened(0.08))


# ---------- dãy quán ----------

func _shop_fit() -> void:
	var k := 0
	for r: Array in SHOP_ROWS:
		var d := (Vector2(r[1][0], r[1][1]) - Vector2(r[0][0], r[0][1])).normalized()
		_frame_line(r[0], r[1], [d.y, -d.x])
		for q: Array in r[2]:
			_shop_front(q[0], q[1], q[3], k)
			k += 1


## Đồ bày trước và quanh một quán: túi treo, tủ kính, két chồng, bình nước, ghế xếp, bảng thực đơn, đồng hồ điện, cục nóng, bồn nước mái.
func _shop_front(s0: float, s1: float, depth: float, k: int) -> void:
	var y := _y + 0.12
	var h := 3.2 + 0.25 * float(k % 3)
	var w := s1 - s0
	var N3 := -_face()
	# giàn túi bánh, đồ chơi biển, mũ treo dưới mái hiên
	var n := int(w / 0.34)
	for q in n:
		if (q * 7 + k) % 5 == 0:
			continue
		var s := s0 + 0.35 + 0.34 * q
		if s > s1 - 0.4:
			break
		var hh := _rng.randf_range(0.22, 0.42)
		var col := Color.from_hsv(_rng.randf(), _rng.randf_range(0.45, 0.8), _rng.randf_range(0.6, 0.92))
		_box("plain", s, s + 0.2, -0.62, -0.56, y + 2.35 - hh, y + 2.35, col)
		_box("plain", s + 0.03, s + 0.17, -0.625, -0.62, y + 2.35 - hh * 0.65, y + 2.35 - hh * 0.35, OFF)
	_strut(_q(s0 + 0.2, -0.59, y + 2.38), _q(s1 - 0.2, -0.59, y + 2.38), 0.02, Color("77797b"))
	# hiên bên trái: két bia, bình nước 20 l
	for q in 4 + k % 3:
		_beer(_q(s0 + 0.5, -0.4, y + 0.27 * q), [RED, Color("2f8a5a"), Color("e0b53a"), Color("2f6fb8")][(q + k) % 4])
	for q in 3:
		_tube(_q(s0 + 1.05 + 0.33 * q, -0.35, y), _q(s0 + 1.05 + 0.33 * q, -0.35, y + 0.38), 0.14, 0.14, Color("7fb4d6"), "trim", 10, false)
		_tube(_q(s0 + 1.05 + 0.33 * q, -0.35, y + 0.38), _q(s0 + 1.05 + 0.33 * q, -0.35, y + 0.47), 0.14, 0.04, Color("a8cfe4"), "trim", 10)
	# chồng ghế nhựa
	for q in 6:
		var c := _q(s1 - 0.55, -0.35, y + 0.075 * q)
		_box("trim", s1 - 0.72, s1 - 0.38, -0.52, -0.18, y + 0.36 + 0.075 * q, y + 0.40 + 0.075 * q, RED if k % 2 else Color("2f6fb8"))
		if q == 0:
			for e: Vector2 in [Vector2(-0.15, -0.15), Vector2(0.15, -0.15), Vector2(-0.15, 0.15), Vector2(0.15, 0.15)]:
				_strut(c + _d3(_u) * e.x + _d3(_n) * e.y, c + _d3(_u) * e.x * 0.85 + _d3(_n) * e.y * 0.85 + Vector3.UP * 0.38, 0.03, RED if k % 2 else Color("2f6fb8"))
	# bảng thực đơn chữ A
	var m := s0 + w * 0.42
	_xf = _stand(_p(m, -2.75), _u, y)
	for g: float in [-1.0, 1.0]:
		_quad("trim", Vector3(-0.32, 0.02, 0.26 * g), Vector3(0.32, 0.02, 0.26 * g), Vector3(0.32, 0.95, 0.03 * g), Vector3(-0.32, 0.95, 0.03 * g), Vector3(0, 0.25, g).normalized(), Color("2d4f3c") if k % 2 else Color("23272b"))
		for q in 5:
			var yy := 0.78 - 0.14 * q
			var zz := lerpf(0.265, 0.035, (yy - 0.02) / 0.93) * g + 0.008 * g
			var x1 := -0.25 + _rng.randf_range(0.28, 0.48)
			_quad("trim", Vector3(-0.25, yy, zz), Vector3(x1, yy, zz), Vector3(x1, yy + 0.05, zz - 0.012 * g), Vector3(-0.25, yy + 0.05, zz - 0.012 * g), Vector3(0, 0.25, g).normalized(), Color("e9d27a") if q == 0 else OFF)
	_xf = Transform3D.IDENTITY
	# đồng hồ điện, ống luồn dây, đèn tuýp dưới hiên, quạt treo
	_box("trim", s1 - 0.22, s1 - 0.02, -0.14, -0.01, y + 1.55, y + 1.85, Color("c9cdcc"))
	_box("glass", s1 - 0.19, s1 - 0.05, -0.15, -0.14, y + 1.68, y + 1.80, Color("9bb0b6"))
	_tube(_q(s1 - 0.12, -0.05, y + 1.85), _q(s1 - 0.12, -0.05, y + h + 0.5), 0.015, 0.015, Color("e8e8e4"), "trim", 5, false)
	_box("bulb", s0 + w * 0.3, s0 + w * 0.3 + 1.2, -1.25, -1.20, y + 2.36, y + 2.41, Color("fff6e0"), false, true)
	# cục nóng ở tường sau, bồn nước inox trên giá
	_ac(_p(s0 + w * 0.8, depth), _n, y + 1.9)
	if k % 2 == 0:
		var c := _p(s0 + w * 0.3, depth - 1.6)
		for e: float in [-0.45, 0.45]:
			_strut(_v(c + _u * e - _n * 0.4, y + h - 0.5), _v(c + _u * e - _n * 0.4, y + h + 0.75), 0.05, Color("7d8286"))
			_strut(_v(c + _u * e + _n * 0.4, y + h - 0.6), _v(c + _u * e + _n * 0.4, y + h + 0.75), 0.05, Color("7d8286"))
		_tube(_v(c - _u * 0.75, y + h + 1.15), _v(c + _u * 0.75, y + h + 1.15), 0.42, 0.42, Color("c3c8ca"), "steel", 14)
		_tube(_v(c + _u * 0.75, y + h + 1.15), _v(c - _u * 0.76, y + h + 1.15), 0.42, 0.42, Color("c3c8ca"), "steel", 14)
	if k % 3 == 0: # bể cá hải sản sống
		var c := s0 + w * 0.62
		for r in 2:
			_box("glass", c, c + 1.1, -0.75, -0.25, y + 0.15 + 0.62 * r, y + 0.62 + 0.62 * r, Color("3f7f8f"))
			_box("trim", c - 0.03, c + 1.13, -0.78, -0.22, y + 0.10 + 0.62 * r, y + 0.16 + 0.62 * r, Color("2f5f9f"))
			_box("trim", c - 0.03, c + 1.13, -0.78, -0.22, y + 0.60 + 0.62 * r, y + 0.65 + 0.62 * r, Color("2f5f9f"))


# ---------- dốc phà, kè ----------

func _ramp_fit() -> void:
	_ramp_frame()
	var w: float = site.ramp.width
	# lốp treo dọc gờ hông, dây chão, vòng neo
	for q in 5:
		var t := 9.0 + 3.6 * q
		for side: float in [0.0, w]:
			var n := -_d3(_u) if side == 0.0 else _d3(_u)
			_tire(_q(side, t, _ramp_y(t) + 0.0), n, 0.42)
			_strut(_q(side, t, _ramp_y(t) + 0.40), _q(side + (0.3 if side == 0.0 else -0.3), t, _ramp_y(t) + 0.36), 0.03, Color("c2b48a"))
	for c: Vector2 in [Vector2(3.4, 11.0), Vector2(w - 3.2, 13.0)]: # cuộn chão
		var y := _ramp_y(c.y) + 0.05
		for r in 3:
			for k in 14:
				var e0 := Vector2.from_angle(TAU * k / 14.0) * (0.5 - 0.09 * r)
				var e1 := Vector2.from_angle(TAU * (k + 1) / 14.0) * (0.5 - 0.09 * r)
				_strut(_q(c.x + e0.x, c.y + e0.y, y + 0.045 * r), _q(c.x + e1.x, c.y + e1.y, y + 0.045 * r), 0.055, Color("b9a878").darkened(0.08 * r))
	# dây neo từ phà vào cột neo trên dốc
	var axis := Vector2(-0.819, -0.573).normalized()
	var dock := _p(37.2, 25.6) + axis * 7.8
	for q: Array in [[Vector2(w - 1.6, 21.0), 6.2], [Vector2(w - 1.6, 12.0), 6.2]]:
		var from := _v(_p(q[0].x, q[0].y), _ramp_y(q[0].y) + 0.5)
		var to := _v(dock + axis.orthogonal() * (float(q[1]) if axis.orthogonal().dot(_u) > 0.0 else -float(q[1])), 1.9)
		_hang(from, to, 0.35, 0.05, Color("c2b48a"))
	# mép dốc phía nam vỡ: tấm bê tông trượt nghiêng, đá hộc (ảnh nhìn từ biển)
	for q: Array in [[-1.6, 21.0, 0.32, 0.5], [-2.6, 23.6, -0.4, 0.35], [-1.2, 25.4, 0.7, 0.2], [-3.2, 18.6, 0.2, 0.55]]:
		_xf = Transform3D(Basis.from_euler(Vector3(q[2] * 0.6, q[2] * 2.0, q[2])), _q(q[0], q[1], _ramp_y(q[1]) - 0.15))
		_box3("ramp", Vector3(-1.1, -0.14, -0.7), Vector3(1.1, 0.14, 0.7), Color("9d998c"))
		_xf = Transform3D.IDENTITY
	# hà bám: dải trắng xám trên gờ quanh mực nước
	for side: float in [0.31, w - 0.31]:
		for k in 30:
			var t := lerpf(17.0, 27.0, k / 30.0)
			var s := side + (-0.30 if side < 1.0 else 0.30)
			var c := _q(s, t + _rng.randf_range(-0.1, 0.1), _ramp_y(t) + _rng.randf_range(-0.5, 0.05))
			var n := -_d3(_u) if side < 1.0 else _d3(_u)
			var r := _rng.randf_range(0.05, 0.13)
			_tri("ramp", c + _d3(_n) * r + n * 0.01, c - _d3(_n) * r + n * 0.01, c + Vector3.UP * r + n * 0.05, n, Color("c9c4b4"))
	# cọc tiêu đèn hai mép dốc
	for q: Vector2 in [Vector2(0.3, 3.0), Vector2(w - 0.3, 3.0), Vector2(0.3, 15.0), Vector2(w - 0.3, 15.0)]:
		var y := _ramp_y(q.y) + 0.35
		for k in 4:
			_tube(_q(q.x, q.y, y + 0.3 * k), _q(q.x, q.y, y + 0.3 * (k + 1)), 0.05, 0.05, RED if k % 2 else OFF, "trim", 8, false)
		_tube(_q(q.x, q.y, y + 1.2), _q(q.x, q.y, y + 1.34), 0.06, 0.05, Color("ffd98a"), "bulb", 8)


## Dây võng từ a tới b.
func _hang(a: Vector3, b: Vector3, sag: float, w: float, col: Color, steps := 10) -> void:
	var prev := a
	for k in range(1, steps + 1):
		var t := float(k) / steps
		var p := a.lerp(b, t) - Vector3.UP * 4.0 * t * (1.0 - t) * sag
		_strut(prev, p, w, col)
		prev = p


# ---------- cột và dây điện ----------

func _wires() -> void:
	var road := _line(site.road)
	var spots := []
	for q: Array in _walk(road, 37.0, 6.0):
		var n: Vector2 = (q[1] as Vector2).orthogonal()
		n *= -1.0 if n.x > 0.0 else 1.0 # phía đối diện hàng đèn
		if (q[0] as Vector2).distance_to(_g(site.arch.c)) > 21.0:
			spots.append([q[0] + n * 9.1, q[1]])
	for q: Vector2 in [Vector2(-22.0, 15.2), Vector2(14.0, 17.8), Vector2(56.4, 18.8), Vector2(89.6, 19.2)]:
		spots.append([_lane(q.x, q.y), (LANE1 - LANE0).normalized()])
	var gap := spots.size() - 4
	var conc := Color("a8a59b")
	var arch := _g(site.arch.c)
	for i in spots.size():
		var p: Vector2 = spots[i][0]
		var d: Vector2 = spots[i][1]
		var o := d.orthogonal()
		var y := terrain.height_at(p.x, p.y)
		_tube(_v(p, y - 0.4), _v(p, _y + 8.6), 0.17, 0.10, conc, "wall", 10)
		_wall_hit(_v(p - d * 0.15, y), _v(p + d * 0.15, y), 3.5)
		_strut(_v(p - o * 0.8, _y + 8.1), _v(p + o * 0.8, _y + 8.1), 0.09, Color("7e858a"))
		_strut(_v(p - o * 0.55, _y + 7.4), _v(p + o * 0.1, _y + 8.05), 0.05, Color("7e858a"))
		for e: float in [-0.7, 0.0, 0.7]:
			_tube(_v(p + o * e, _y + 8.14), _v(p + o * e, _y + 8.34), 0.05, 0.035, Color("7a3f2c"), "trim", 7)
		_box3("trim", _v(p, _y + 2.2) + Vector3(-0.2, 0, -0.2), _v(p, _y + 2.2) + Vector3(0.2, 0.5, 0.2), Color("c9cdcc"))
		var by_arch := i > 0 and Geometry2D.get_closest_point_to_segment(arch, spots[i - 1][0], p).distance_to(arch) < 20.0
		if by_arch: # qua cổng chào dây đi ngầm: ống xuống đất ở hai cột đầu cổng
			for q: Vector2 in [spots[i - 1][0], p]:
				_tube(_v(q + o * 0.2, terrain.height_at(q.x, q.y) - 0.1), _v(q + o * 0.2, _y + 7.9), 0.055, 0.055, Color("6d7478"), "trim", 7, false)
		if i > 0 and i != gap and not by_arch:
			var l: Vector2 = spots[i - 1][0]
			var lo: Vector2 = (spots[i - 1][1] as Vector2).orthogonal()
			for e: float in [-0.7, 0.0, 0.7]:
				_hang(_v(l + lo * e, _y + 8.34), _v(p + o * e, _y + 8.34), l.distance_to(p) * 0.018, 0.022, Color("26282a"))
			_hang(_v(l, _y + 6.6), _v(p, _y + 6.6), l.distance_to(p) * 0.022, 0.045, Color("1f2022")) # cáp viễn thông
	# dây băng ngang sân tới dãy quán (ảnh)
	var shop := _lane(36.0, -9.6)
	_hang(_v(spots[-2][0], _y + 7.2), _v(_lane(58.0, -15.6), _y + 4.4), 0.8, 0.03, Color("1f2022"), 14)
	_hang(_v(spots[-3][0], _y + 7.2), _v(_lane(9.0, -5.2), _y + 4.4), 0.6, 0.03, Color("1f2022"), 14)
