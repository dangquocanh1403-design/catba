class_name Beaches
extends MeshKit
## Đồ vật ba bãi tắm Cát Cò (data/cat_co_beach.json, tools/cat_co_beach.py).
## ĐO TRÊN ẢNH ESRI: hồ bơi uốn lượn, sân lát, hồ trẻ em, ao và nhà chòi gỗ ở Cát Cò 2; kè cong phía tây, nhà chòi hai tầng,
## chòi mái đỏ, lối gạch, quầy hàng sau hàng dừa ở Cát Cò 3. DÁNG theo ảnh chụp công khai và video người dùng gửi.
## TRANG TRÍ: từng chiếc dù, ghế, cờ, phao, thuyền, mô tô nước, người tắm.

const STONE := Color("8f8c85")
const CAP := Color("d9d3c5")
const CONCRETE := Color("bfb6a5")
const TILE := Color("bf553c")
const WHITE := Color("efede6")
const TURQUOISE := Color("4fb5ac")

var data := {}
var glow: ShaderMaterial # bóng đèn dây, sáng ban đêm
var walk_paths: Array = [] # [tên, PackedVector3Array] cho tests/check_catco.gd
var _mats := {}


static func load_data() -> Dictionary:
	if not FileAccess.file_exists("res://data/cat_co_beach.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/cat_co_beach.json"))


func build(beaches: Array, coastline: Array, pool_mat: Material, leaf_mat: Material) -> void:
	data = load_data()
	if data.is_empty() or terrain.fine.is_empty():
		return
	glow = ShaderMaterial.new()
	glow.shader = load("res://shaders/bulb.gdshader")
	_mats = {
		"concrete": Pbr.surface(12.0, 2.6, 0.9, 0.9),
		"sett": Pbr.surface(6.0, 1.9, 1.0, 0.85),
		"brick": Pbr.surface(15.0, 1.6, 0.9, 0.85),
		"stone": Pbr.surface(11.0, 2.4, 1.0, 0.92),
		"plain": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.45, 0.7, true),
		"steel": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.35),
		"wood": Pbr.surface(Pbr.L_BARK, 1.1, 0.7, 0.9),
		"tile": Pbr.surface(Pbr.L_ROOF, 3.0, 0.8, 0.8, true),
		"straw": Pbr.surface(Pbr.L_PALM_BARK, 0.6, 1.0, 0.95, true),
		"bulb": glow,
		"pool": pool_mat.duplicate(),
	}
	_mats.pool.set_shader_parameter("tint", Vector3(0.05, 0.33, 0.29)) # hồ Cát Cò 2: xanh ngọc lục (Esri)
	_begin(_mats.keys())
	_test_walks()
	_quay3()
	_brick_walk()
	_pavilion3()
	_hut3()
	_stalls3()
	_small_pool()
	_deck2()
	_playground()
	_pavilion2()
	_beach1()
	_finish(_mats, "Beach", 1800.0, ["bulb", "pool"])
	_umbrellas(beaches)
	_sea_things(beaches)
	_bathers(beaches)
	_hedges(leaf_mat)


## Tuyến đi thử cho tests/check_catco.gd: mặt kè và lối gạch Cát Cò 3; cát, sân hồ Cát Cò 2.
func _test_walks() -> void:
	var y := float(data.path3)
	var quay := PackedVector3Array()
	for w in _walk(_line(data.quay3), 2.0, 4.0):
		var n := Vector2(-w[1].y, w[1].x)
		if n.x > 0.0:
			n = -n
		quay.append(_v(w[0] + n * 1.0, y))
	walk_paths.append(["Cát Cò 3 mặt kè phía tây", quay])
	var brick := PackedVector3Array()
	for w in _walk(_round_line(_line(data.brick3)), 2.0, 1.0):
		if w[0].x < 325.0:
			brick.append(_v(w[0], y + 0.05))
	walk_paths.append(["Cát Cò 3 lối gạch", brick])
	var deck := PackedVector3Array()
	for w in _walk(PackedVector2Array([Vector2(760, 920), Vector2(772, 903), Vector2(784, 897.5)]), 2.0):
		deck.append(_v(w[0], _ground(_v(w[0], 0))))
	walk_paths.append(["Cát Cò 2 bãi nam", deck])
	var north := PackedVector3Array()
	for w in _walk(PackedVector2Array([Vector2(832, 846), Vector2(838, 838), Vector2(840, 828.5), Vector2(839, 822.5), Vector2(829, 818), Vector2(812, 813.5), Vector2(796, 822)]), 2.0):
		var ring := _round(_line(data.deck2_ring), 1)
		north.append(_v(w[0], float(data.deck2) if Geometry2D.is_point_in_polygon(w[0], ring) else _ground(_v(w[0], 0))))
	walk_paths.append(["Cát Cò 2 bãi bắc lên sân hồ", north])


# ---------- tiện ích ----------

# ---------- Cát Cò 3 ----------

## Kè đá cong phía tây bãi (Esri: dải xám; ảnh: tường đá sẫm chân, mặt kè bê tông, phía sau là dừa).
func _quay3() -> void:
	var y := float(data.path3)
	var line := PackedVector3Array()
	for w in _walk(_line(data.quay3), 1.5):
		line.append(_v(w[0], y))
	line.append(_v(_line(data.quay3)[-1], y))
	var w := float(data.quay3_w)
	var e := _edges(line, 0.01)
	for i in range(1, line.size()):
		# phía tây = bên phải hướng đi (từ bắc xuống nam) trong tọa độ game
		var na: Vector3 = (e[1][i - 1] - line[i - 1]).normalized()
		var nb: Vector3 = (e[1][i] - line[i]).normalized()
		var a := line[i - 1]
		var b := line[i]
		var ia := a + na * w
		var ib := b + nb * w
		_quad("concrete", a, b, ib, ia, Vector3.UP, CONCRETE)
		_solid(a, b, ib, ia)
		var n := -(na + nb).normalized()
		var fa := minf(_ground(a - na * 1.2), 0.6) - 0.7
		var fb := minf(_ground(b - nb * 1.2), 0.6) - 0.7
		var ba := a - na * (y - fa) * 0.16
		var bb := b - nb * (y - fb) * 0.16
		_quad("concrete", a, b, b - Vector3.UP * 0.35 - nb * 0.06, a - Vector3.UP * 0.35 - na * 0.06, n, CAP.darkened(0.08))
		var ma := a.lerp(Vector3(ba.x, fa, ba.z), 0.62)
		var mb := b.lerp(Vector3(bb.x, fb, bb.z), 0.62)
		_quad("stone", a - Vector3.UP * 0.35 - na * 0.06, b - Vector3.UP * 0.35 - nb * 0.06, mb, ma, (n + Vector3.UP * 0.16).normalized(), STONE)
		_quad("stone", ma, mb, Vector3(bb.x, fb, bb.z), Vector3(ba.x, fa, ba.z), (n + Vector3.UP * 0.16).normalized(), STONE.darkened(0.42))
		_solid(a, b, Vector3(bb.x, fb, bb.z), Vector3(ba.x, fa, ba.z))
		_quad("concrete", a, b, b + nb * 0.35 + Vector3.UP * 0.13, a + na * 0.35 + Vector3.UP * 0.13, (n + Vector3.UP).normalized(), CAP)
		_quad("concrete", a + na * 0.35 + Vector3.UP * 0.13, b + nb * 0.35 + Vector3.UP * 0.13, b + nb * 0.5, a + na * 0.5, (-n + Vector3.UP).normalized(), CAP)


## Lối gạch đỏ phía sau hai hàng dừa (vệt nâu đỏ trên ảnh Esri).
func _brick_walk() -> void:
	var y := float(data.path3) + 0.05
	var line := PackedVector3Array()
	for w in _walk(_round_line(_line(data.brick3)), 1.5):
		line.append(_v(w[0], y))
	var e := _edges(line, 0.95)
	for i in range(1, line.size()):
		_quad("brick", e[0][i - 1], e[1][i - 1], e[1][i], e[0][i], Vector3.UP, Color("9c6350"))
		_solid(e[0][i - 1], e[1][i - 1], e[1][i], e[0][i])
		for s in 2:
			_bar("concrete", e[s][i - 1] - Vector3.UP * 0.1, e[s][i] - Vector3.UP * 0.1, 0.12, 0.17, CAP.darkened(0.15))


static func _round_line(line: PackedVector2Array) -> PackedVector2Array:
	for pass_i in 2:
		var r := PackedVector2Array([line[0]])
		for i in range(1, line.size()):
			r.append(line[i - 1].lerp(line[i], 0.25))
			r.append(line[i - 1].lerp(line[i], 0.75))
		r.append(line[-1])
		line = r
	return line


## Nhà chòi hai tầng giữa bãi: tầng dưới quầy gỗ tối, sàn trên viền ngói đỏ, lan can, mái phẳng trắng nửa tây,
## mái ngói bán nguyệt phía sau (Esri + ảnh). Lối đi sau bãi chui qua tầng dưới.
func _pavilion3() -> void:
	var o: Dictionary = data.pavilion3
	var x0 := float(o.x[0])
	var x1 := float(o.x[1])
	var z0 := -float(o.z[1]) # mép bắc (Godot)
	var z1 := -float(o.z[0]) # mép nam, sát cát
	var y := float(data.path3)
	var y1 := y + 3.25
	var c := Vector2(x0 + x1, z0 + z1) * 0.5
	var ax := Vector2.RIGHT
	_block("wood", c, ax, x1 - x0 - 0.6, z1 - z0 - 0.6, y - 0.4, y + 0.06, Color("6d5442"))
	for i in 6:
		for j in 4:
			var p := Vector2(lerpf(x0 + 0.5, x1 - 0.5, i / 5.0), [z0 + 0.5, z0 + 4.6, z1 - 3.7, z1 - 0.35][j])
			_post(p, y - 0.6, y1, 0.26, DARK_WOOD)
			_solid(_v(p - Vector2(0.13, 0), y), _v(p + Vector2(0.13, 0), y), _v(p + Vector2(0.13, 0), y1), _v(p - Vector2(0.13, 0), y1))
	# Quầy bếp, tường gỗ phía sau.
	_block("wood", Vector2(c.x, z0 + 0.4), ax, x1 - x0 - 1.0, 0.16, y, y1, DARK_WOOD, true)
	_block("wood", Vector2(c.x - 1.0, z0 + 3.4), ax, 9.0, 0.75, y, y + 1.08, Color("6b4d38"), true)
	_block("plain", Vector2(c.x - 1.0, z0 + 3.35), ax, 9.3, 0.95, y + 1.08, y + 1.15, Color("d8d2c4"))
	for k in 5:
		_block("plain", Vector2(c.x - 4.6 + k * 1.8, z0 + 0.62), ax, 1.3, 0.3, y + 1.2, y + 1.9, [Color("c9583f"), Color("e4b03a"), Color("3f7fa8"), Color("6ea65a"), Color("d8d2c4")][k])
	# Sàn trên và diềm ngói đỏ quanh ba mặt.
	_block("wood", c, ax, x1 - x0, z1 - z0, y1, y1 + 0.3, Color("6a5242"), true)
	_block("sett", Vector2(c.x, c.y), ax, x1 - x0 - 0.3, z1 - z0 - 0.3, y1 + 0.3, y1 + 0.33, Color("a9a49c"))
	for s: Array in [[Vector2(x0, z1), Vector2(x1, z1)], [Vector2(x0, z0), Vector2(x0, z1)], [Vector2(x1, z1), Vector2(x1, z0)]]:
		var mid: Vector2 = (s[0] + s[1]) * 0.5
		var n := (mid - c).normalized().snapped(Vector2.ONE)
		var t: Vector2 = (s[1] - s[0]).normalized()
		var ea: Vector2 = s[0] - t * 1.0
		var eb: Vector2 = s[1] + t * 1.0
		_quad("tile", _v(ea + n * 1.25, y1 - 0.42), _v(eb + n * 1.25, y1 - 0.42), _v(s[1], y1 + 0.3), _v(s[0], y1 + 0.3), Vector3(n.x, 1.5, n.y).normalized(), TILE)
		_quad("wood", _v(ea + n * 1.25, y1 - 0.5), _v(eb + n * 1.25, y1 - 0.5), _v(s[1], y1 + 0.02), _v(s[0], y1 + 0.02), Vector3.DOWN, WOOD)
		_bulbs(_v(ea + n * 1.1, y1 - 0.5), _v(eb + n * 1.1, y1 - 0.5))
	var yt := y1 + 0.33
	_railing(Vector2(x0 + 0.2, z1 - 0.2), Vector2(x1 - 0.2, z1 - 0.2), yt, WOOD)
	_railing(Vector2(x0 + 0.2, z0 + 0.3), Vector2(x0 + 0.2, z1 - 0.2), yt, WOOD)
	_railing(Vector2(x1 - 0.2, z1 - 0.2), Vector2(x1 - 0.2, z0 + 5.0), yt, WOOD)
	# Mái phẳng trắng trên nửa phía biển.
	var cx := x0 + 6.4
	for p: Vector2 in [Vector2(x0 + 0.6, z1 - 0.6), Vector2(cx + 5.6, z1 - 0.6), Vector2(x0 + 0.6, z0 + 5.4), Vector2(cx + 5.6, z0 + 5.4), Vector2(cx, z1 - 0.6)]:
		_post(p, yt, yt + 2.7, 0.14, WHITE, "steel")
	_block("plain", Vector2(cx, (z1 + z0 + 4.8) * 0.5), ax, 13.4, z1 - z0 - 3.4, yt + 2.7, yt + 2.92, Color("dfe0dd"))
	_block("plain", Vector2(cx, (z1 + z0 + 4.8) * 0.5), ax, 13.0, z1 - z0 - 3.8, yt + 2.64, yt + 2.7, Color("8c6a50"))
	for i in 4:
		for j in 2:
			_table(Vector2(x0 + 2.2 + i * 3.0, z1 - 2.0 - j * 2.7), yt)
	# Mái ngói bán nguyệt phía sau, có giếng cầu thang.
	var r := float(o.roof[2])
	var rc := Vector2(float(o.roof[0]), -float(o.roof[1]))
	for k in 12:
		var a0 := PI + PI * k / 12.0
		var a1 := PI + PI * (k + 1) / 12.0
		var u := Vector2(cos(a0), sin(a0))
		var v := Vector2(cos(a1), sin(a1))
		var m := (u + v).normalized()
		_quad("tile", _v(rc + u * r, yt + 2.0), _v(rc + v * r, yt + 2.0), _v(rc + v * 1.5, yt + 3.7), _v(rc + u * 1.5, yt + 3.7), Vector3(m.x, 2.2, m.y).normalized(), TILE.darkened(0.06 * (k % 2)))
		_quad("wood", _v(rc + u * r, yt + 1.94), _v(rc + v * r, yt + 1.94), _v(rc + v * 1.5, yt + 3.6), _v(rc + u * 1.5, yt + 3.6), Vector3.DOWN, WOOD)
		if k % 2 == 0:
			_post(rc + u * (r - 0.5), yt, yt + 2.1, 0.14, DARK_WOOD)
	# Cầu thang gỗ lên sàn trên, phía đông.
	var n_step := 18
	for k in n_step:
		var sx := x1 + 1.0
		var sz := lerpf(z0 + 5.2, z0 - 0.2, float(k) / n_step)
		_block("wood", Vector2(sx, sz), Vector2.DOWN, 0.34, 1.4, y + (k + 1) * (y1 + 0.3 - y) / n_step - 0.07, y + (k + 1) * (y1 + 0.3 - y) / n_step, WOOD)
	_solid(_v(Vector2(x1 + 0.3, z0 + 5.4), y), _v(Vector2(x1 + 1.7, z0 + 5.4), y), _v(Vector2(x1 + 1.7, z0 - 0.4), y1 + 0.3), _v(Vector2(x1 + 0.3, z0 - 0.4), y1 + 0.3))
	_block("wood", Vector2(x1 + 0.4, z0 - 0.9), ax, 2.6, 1.3, y1 + 0.12, y1 + 0.3, WOOD, true)


func _hut3() -> void:
	var h: Array = data.hut3
	var y := float(data.path3)
	var c := Vector2(h[0], -float(h[1]))
	var ax := Vector2.from_angle(0.12)
	var ay := ax.orthogonal()
	_block("wood", c, ax, h[2] - 0.6, h[3] - 0.6, y - 0.3, y + 0.08, WOOD)
	for i in 3:
		for j in 2:
			_post(c + ax * (i - 1) * (h[2] * 0.5 - 0.5) + ay * (j * 2 - 1) * (h[3] * 0.5 - 0.5), y, y + 2.5, 0.16, DARK_WOOD)
	_block("wood", c - ay * 1.9 * signf(ay.y), ax, h[2] - 1.2, 0.12, y, y + 2.4, Color("7a5b45"), true)
	_block("wood", c + ay * 1.6 * signf(ay.y), ax, h[2] - 1.6, 0.6, y, y + 1.05, Color("8a6a4e"), true)
	_hip("tile", c, ax, h[2] + 0.4, h[3] + 0.4, y + 2.5, 1.5, TILE)
	_bulbs(_v(c - ax * 3 + ay * 2.9 * signf(ay.y), y + 2.35), _v(c + ax * 3 + ay * 2.9 * signf(ay.y), y + 2.35))
	# Phao cứu sinh, biển báo cờ ở chân chòi (ảnh: phao cam treo, ô xanh).
	_block("plain", c + ax * 3.0 + ay * 2.6 * signf(ay.y), ax, 0.7, 0.08, y + 1.0, y + 1.7, Color("e2622e"))


## Quầy hàng sau hàng dừa: hướng mở về lối gạch. Kiểu 0 mái tôn xám, 1 mái lá, 2 mái ngói đỏ.
func _stalls3() -> void:
	for s in data.stalls3:
		var c := Vector2(s[0], -float(s[1]))
		var y := maxf(float(data.path3), _ground(_v(c, 0))) - 0.02
		var l := float(s[2])
		var w := float(s[3])
		var kind := int(s[4])
		_block("concrete", c, Vector2.RIGHT, l, w, y - 0.8, y + 0.1, CONCRETE, true)
		_block("wood", c - Vector2(0, w * 0.5 - 0.15), Vector2.RIGHT, l - 0.3, 0.12, y, y + 2.35, Color("8a6f56"), true)
		_block("wood", c + Vector2(0, w * 0.5 - 0.35), Vector2.RIGHT, l - 0.8, 0.5, y, y + 1.0, [Color("5f7f8a"), Color("a8855c"), Color("8b5a42")][kind], true)
		for i in 2:
			for j in 2:
				_post(c + Vector2((i * 2 - 1) * (l * 0.5 - 0.15), (j * 2 - 1) * (w * 0.5 - 0.15)), y, y + 2.4, 0.13, DARK_WOOD)
		for k in int(l / 1.1):
			_block("plain", c + Vector2(-l * 0.5 + 0.8 + k * 1.1, -w * 0.5 + 0.35), Vector2.RIGHT, 0.7, 0.3, y + 0.9, y + 1.5, [Color("c65a44"), Color("e2b24a"), Color("5b8fa8"), Color("d9d2c2"), Color("7f9e62")][int(k + c.x) % 5])
		if kind == 0:
			_hip("steel", c, Vector2.RIGHT, l + 0.8, w + 1.0, y + 2.4, 0.5, Color("a7adb0"))
		else:
			_hip("straw" if kind == 1 else "tile", c, Vector2.RIGHT, l + 0.8, w + 0.9, y + 2.4, 1.3, STRAW if kind == 1 else TILE)


## Hồ nhỏ sau kè phía tây (Esri: mảng xanh ngọc cạnh ô trắng).
func _small_pool() -> void:
	var y := float(data.path3)
	var ring := _round(_line(data.pool3), 2)
	var out := Geometry2D.offset_polygon(ring, 3.0, Geometry2D.JOIN_ROUND)
	for piece in Geometry2D.clip_polygons(out[0], ring):
		_flat_ring(out[0], ring, "sett", y + 0.03, Color("c7bda9"))
		break
	_water(ring, y - 0.12, y - 1.35, Color("63b7b8"))
	# Hàng ghế xanh ngọc và ô xanh trên mặt kè (ảnh).
	for w in _walk(_line(data.quay3), 1.35, 24.0):
		if w[2] > 40.0:
			break
		var n := Vector2(-w[1].y, w[1].x)
		if n.x > 0:
			n = -n
		var p: Vector2 = w[0] + n * 2.2
		_block("plain", p, n, 1.8, 0.62, y + 0.22, y + 0.34, Color("4fa9ad"))
		_block("plain", p + n * 0.75, n, 0.5, 0.62, y + 0.34, y + 0.62, Color("4fa9ad"))


## Vành phẳng giữa hai vòng (cắt thành dải để tránh đa giác có lỗ).
func _flat_ring(outer: PackedVector2Array, inner: PackedVector2Array, mat: String, y: float, col: Color) -> void:
	_deck_cells(outer, [inner], mat, y, col)


func _deck_cells(outer: PackedVector2Array, holes: Array, mat: String, y: float, col: Color) -> void:
	var lo := outer[0]
	var hi := outer[0]
	for p in outer:
		lo = lo.min(p)
		hi = hi.max(p)
	var x := lo.x
	while x < hi.x:
		var z := lo.y
		while z < hi.y:
			var cell := PackedVector2Array([Vector2(x, z), Vector2(x + 6.0, z), Vector2(x + 6.0, z + 6.0), Vector2(x, z + 6.0)])
			var pieces: Array = Geometry2D.intersect_polygons(cell, outer)
			for h in holes:
				var rest := []
				for q in pieces:
					rest.append_array(Geometry2D.clip_polygons(q, h))
				pieces = rest
			for q in pieces:
				if q.size() >= 3 and not Geometry2D.is_polygon_clockwise(q):
					_flat(mat, q, y, col)
				elif q.size() >= 3 and holes.is_empty():
					_flat(mat, q, y, col)
			z += 6.0
		x += 6.0


## Mặt nước, đáy và thành hồ.
func _water(ring: PackedVector2Array, y: float, bottom: float, tint: Color, wall := true) -> void:
	_flat("pool", ring, y, Color.WHITE, false)
	_flat("plain", ring, bottom, tint)
	if not wall:
		return
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := _outward(ring, a, b)
		_quad("plain", _v(a, y + 0.2), _v(b, y + 0.2), _v(b, bottom), _v(a, bottom), Vector3(-n.x, 0, -n.y), tint.lightened(0.25))
		_quad("concrete", _v(a, y + 0.2), _v(b, y + 0.2), _v(b + n * 0.45, y + 0.2), _v(a + n * 0.45, y + 0.2), Vector3.UP, CAP)


# ---------- Cát Cò 2 ----------

func _deck2() -> void:
	var y := float(data.deck2)
	var deck := _round(_line(data.deck2_ring), 1)
	var lagoon := _round(_line(data.lagoon), 2)
	var pond := _round(_line(data.pond), 1)
	var splash := _round(_line(data.splash), 1)
	_deck_cells(deck, [lagoon, pond, splash], "sett", y + 0.02, Color("b7ab98"))
	_water(lagoon, float(data.water2), y - 1.3, TURQUOISE.lightened(0.15))
	_water(pond, float(data.water2) - 0.05, y - 0.75, Color("5d8f86"))
	_water(splash, y - 0.1, y - 0.38, Color("6fb4dc"))
	# Mép sân: chỗ đất hoặc cát thấp hơn thì có tường đá; mỏm chạm biển kê thêm đá tảng.
	var rocks: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	for i in deck.size():
		var a := deck[i]
		var b := deck[(i + 1) % deck.size()]
		var n := _outward(deck, a, b)
		var g := minf(_ground(_v(a + n * 1.6, 0)), _ground(_v(b + n * 1.6, 0)))
		if g > y - 0.12:
			continue
		var nn := Vector3(n.x, 0, n.y)
		_quad("concrete", _v(a, y + 0.02), _v(b, y + 0.02), _v(b, y - 0.22), _v(a, y - 0.22), nn, CAP)
		_quad("stone", _v(a, y - 0.22), _v(b, y - 0.22), _v(b + n * 0.25, g - 0.8), _v(a + n * 0.25, g - 0.8), nn, STONE)
		_solid(_v(a, y), _v(b, y), _v(b + n * 0.25, g - 0.8), _v(a + n * 0.25, g - 0.8))
		if g < 0.8:
			for k in ceili(a.distance_to(b) / 1.1):
				var p := a.lerp(b, rng.randf()) + n * rng.randf_range(0.8, 3.2)
				var s := rng.randf_range(0.5, 1.25)
				rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), Vector3(p.x, maxf(_ground(_v(p, 0)), -0.5) + 0.1 * s, p.y)))
	# Đá cuội viền hồ uốn lượn (Esri: viền sáng không đều).
	for i in lagoon.size():
		var a := lagoon[i]
		var b := lagoon[(i + 1) % lagoon.size()]
		var n := _outward(lagoon, a, b)
		for k in ceili(a.distance_to(b) / 1.5):
			if rng.randf() < 0.55:
				var p := a.lerp(b, rng.randf()) + n * rng.randf_range(0.3, 0.8)
				var s := rng.randf_range(0.18, 0.42)
				rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), _v(p, y + 0.05)))
	var rock_mat := Pbr.surface(Pbr.L_ROCK, 2.0, 1.0, 0.92)
	_instances("LagoonRocks", CatCo._rock_mesh(11), rocks, rock_mat, Color("a9a59b"), 500.0)


## Hồ trẻ em: sàn chơi vàng uốn lượn, tháp và hai máng trượt vàng đổ xuống vũng cuối (Esri; dáng tháp ESTIMATED).
func _playground() -> void:
	var y := float(data.deck2)
	var yel := Color("f0b929")
	var ring := _round(_line(data.yellow), 2)
	_flat("plain", ring, y + 0.12, yel)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := _outward(ring, a, b)
		_quad("plain", _v(a, y - 0.38), _v(b, y - 0.38), _v(b, y + 0.12), _v(a, y + 0.12), Vector3(n.x, 0, n.y), yel.darkened(0.12))
	var c := Vector2(831.5, 806.0)
	for d: Vector2 in [Vector2(-1.5, -1.5), Vector2(1.5, -1.5), Vector2(1.5, 1.5), Vector2(-1.5, 1.5)]:
		_post(c + d, y - 0.3, y + 5.2, 0.2, Color("3c8fc4"), "steel")
	_block("plain", c, Vector2.RIGHT, 3.4, 3.4, y + 2.6, y + 2.75, yel, true)
	# Lan can chừa đầu bậc lên (tây) và hai miệng máng (đông, nam).
	for d: Array in [[Vector2(-1.5, -1.5), Vector2(1.5, -1.5)], [Vector2(-1.5, 1.5), Vector2(-1.5, 0.65)], [Vector2(-1.5, -0.65), Vector2(-1.5, -1.5)], [Vector2(1.5, -1.5), Vector2(1.5, -0.1)], [Vector2(-1.5, 1.5), Vector2(-0.35, 1.5)], [Vector2(1.15, 1.5), Vector2(1.5, 1.5)]]:
		_railing(c + d[0], c + d[1], y + 2.75, Color("d8443a"), "steel")
	_hip("plain", c, Vector2.RIGHT, 4.2, 4.2, y + 5.2, 1.6, Color("d8443a"))
	var low := c + Vector2(-5.45, 0) # cầu thang 16 bậc có má bậc, tay vịn; đi lên được
	var high := c + Vector2(-1.65, 0)
	for k in 16:
		_block("plain", low.lerp(high, (k + 0.5) / 16.0), Vector2.RIGHT, 0.27, 1.1, y + 2.75 * (k + 1) / 16.0 - 0.06, y + 2.75 * (k + 1) / 16.0, Color("e9e6de"))
	for s: float in [-0.58, 0.58]:
		var o := Vector2(0, s)
		_strut(_v(low + o, y + 0.02), _v(high + o, y + 2.62), 0.16, Color("3c8fc4"))
		_strut(_v(low + o, y + 1.0), _v(high + o, y + 3.7), 0.06, Color("d8443a"))
		for k in 4:
			var q := low.lerp(high, k / 3.0) + o
			_strut(_v(q, y + 2.75 * k / 3.0), _v(q, y + 1.0 + 2.7 * k / 3.0), 0.06, Color("d8443a"))
		_solid(_v(low + o, y), _v(high + o, y + 2.75), _v(high + o, y + 3.8), _v(low + o, y + 1.05))
	_solid(_v(low + Vector2(-0.12, -0.58), y), _v(high + Vector2(0.2, -0.58), y + 2.75), _v(high + Vector2(0.2, 0.58), y + 2.75), _v(low + Vector2(-0.12, 0.58), y))
	for s: Array in [[Vector2(1.6, 0.6), Vector2(838.0, 811.5), Vector2(842.0, 813.4), Vector2(845.5, 817.6), Vector2(848.6, 820.4)], [Vector2(0.4, 1.7), Vector2(832.6, 813.0), Vector2(836.6, 817.0), Vector2(841.6, 819.0), Vector2(846.0, 821.8)]]:
		var line := PackedVector3Array()
		for k in s.size():
			var p: Vector2 = c + s[k] if k == 0 else s[k]
			line.append(_v(p, lerpf(y + 2.75, y - 0.15, pow(k / float(s.size() - 1), 0.85))))
		_slide(line, 0.55, yel if s[1].x > 835 else Color("f39a2c"))
	walk_paths.append(["Cát Cò 2 thang cầu trượt trẻ em", PackedVector3Array([_v(low + Vector2(-1.2, 0), y), _v(low, y + 0.1), _v(low.lerp(high, 0.5), y + 1.4), _v(high, y + 2.75), _v(c, y + 2.75)])])
	# Nấm phun nước.
	for p: Vector2 in [Vector2(815.5, 802.5), Vector2(838.5, 796.5), Vector2(807.5, 798.0)]:
		_post(p, y - 0.35, y + 2.0, 0.16, WHITE, "steel")
		for k in 10:
			var u := Vector2.from_angle(TAU * k / 10.0) * 1.1
			var v := Vector2.from_angle(TAU * (k + 1) / 10.0) * 1.1
			_tri("plain", _v(p + u, y + 1.95), _v(p + v, y + 1.95), _v(p, y + 2.5), Vector3(u.x + v.x, 1.6, u.y + v.y).normalized(), Color("e0503f") if k % 2 else WHITE)


## Máng trượt hở nửa trên, cột đỡ cách đều.
func _slide(line: PackedVector3Array, r: float, col: Color) -> void:
	var pts := PackedVector3Array()
	for i in range(1, line.size()):
		var n := maxi(2, ceili(line[i - 1].distance_to(line[i]) / 0.5))
		for k in n:
			pts.append(line[i - 1].cubic_interpolate(line[i], line[maxi(i - 2, 0)], line[mini(i + 1, line.size() - 1)], float(k) / n))
	pts.append(line[-1])
	_chute(pts, r, col)
	for i in range(7, pts.size() - 4, 8):
		_strut(Vector3(pts[i].x, float(data.deck2) - 0.3, pts[i].z), pts[i] + Vector3.DOWN * 0.06, 0.13, WHITE)


## Nhà chòi gỗ trên đảo cỏ giữa ao (Esri).
func _pavilion2() -> void:
	var y := float(data.deck2)
	var isle := _round(_line(data.isle), 1)
	for i in isle.size(): # bờ đảo
		var a := isle[i]
		var b := isle[(i + 1) % isle.size()]
		var n := _outward(isle, a, b)
		_quad("stone", _v(a, y - 0.8), _v(b, y - 0.8), _v(b, y + 0.1), _v(a, y + 0.1), Vector3(n.x, 0, n.y), STONE)
	var q := _line(data.pavilion2)
	var c := (q[0] + q[1] + q[2] + q[3]) * 0.25
	var ax := (q[2] - q[1]).normalized()
	var l := (q[1].distance_to(q[2]) + q[3].distance_to(q[0])) * 0.5
	var w := (q[0].distance_to(q[1]) + q[2].distance_to(q[3])) * 0.5
	var ay := ax.orthogonal()
	_block("wood", c, ax, l + 1.6, w + 1.6, y - 0.1, y + 0.28, Color("8a6d50"), true)
	for i in 4:
		for j in 3:
			if i in [1, 2] and j == 1:
				continue
			_post(c + ax * lerpf(-l * 0.5 + 0.3, l * 0.5 - 0.3, i / 3.0) + ay * lerpf(-w * 0.5 + 0.3, w * 0.5 - 0.3, j / 2.0), y + 0.28, y + 3.4, 0.24, DARK_WOOD)
	_hip("straw", c, ax, l + 2.4, w + 2.4, y + 3.4, 2.3, Color("8b7457"))
	_hip("straw", c, ax, l * 0.5, w * 0.5, y + 5.2, 1.5, Color("8b7457"))
	for i in 3:
		_table(c + ax * (i - 1) * 3.4, y + 0.28)
	for s in [-1.0, 1.0]:
		_bulbs(_v(c - ax * (l * 0.5 + 0.9) + ay * s * (w * 0.5 + 0.9), y + 3.25), _v(c + ax * (l * 0.5 + 0.9) + ay * s * (w * 0.5 + 0.9), y + 3.25))
	# Chòi cứu hộ trắng ở đầu bắc bãi (ô trắng trên ảnh).
	_rescue(Vector2(881.4, 808.5), Vector2(0.55, 0.83))


## Chòi cứu hộ trắng: ghế cao, mái nhỏ, phao đỏ.
func _rescue(p: Vector2, sea: Vector2) -> void:
	var y := _ground(_v(p, 0))
	sea = sea.normalized()
	var s := sea.orthogonal()
	for a in [-0.75, 0.75]:
		for b in [-0.75, 0.75]:
			_post(p + sea * a + s * b, y - 0.4, y + 3.6, 0.11, WHITE, "steel")
	_block("plain", p, sea, 1.7, 1.7, y + 1.7, y + 1.82, WHITE, true)
	_block("plain", p - sea * 0.3, s, 0.9, 0.5, y + 2.15, y + 2.25, Color("d2402f"))
	_block("plain", p - sea * 0.55, s, 0.9, 0.08, y + 2.25, y + 2.95, Color("d2402f"))
	_hip("plain", p, sea, 2.3, 2.3, y + 3.6, 0.7, Color("d2402f"))
	for k in 6:
		_block("plain", p + sea * (1.05 + 0.02 * k), s, 0.8, 0.07, y + 0.28 * k, y + 0.28 * k + 0.06, WHITE)


# ---------- Cát Cò 1 ----------

## Sàn gỗ dưới hàng dừa trước Flamingo 1 (Esri), cờ vàng và chòi cứu hộ (video).
func _beach1() -> void:
	var ring := _line(data.deck1)
	var y := -INF
	for p in ring:
		y = maxf(y, _ground(_v(p, 0)))
	y += 0.16
	_flat("wood", ring, y, Color("8a6547"))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := _outward(ring, a, b)
		_quad("wood", _v(a, y - 0.9), _v(b, y - 0.9), _v(b, y), _v(a, y), Vector3(n.x, 0, n.y), Color("6d4f39"))
	for t in 3:
		_table(ring[0].lerp(ring[2], 0.22 + 0.27 * t), y)
	_rescue(Vector2(566.0, 1027.5), Vector2(0.62, 0.78))
	# Cờ vàng dọc mép trong bãi.
	var flags := _walk(PackedVector2Array([Vector2(571.6, 1020.5), Vector2(619.6, 1002.7)]), 5.4, 1.0)
	for f in flags:
		var p: Vector2 = f[0]
		var g := _ground(_v(p, 0))
		_post(p, g - 0.3, g + 3.6, 0.05, Color("d8d8d4"), "steel")
		var d: Vector2 = Vector2(0.9, 0.43)
		var pts := [[0.0, 3.55], [0.42, 3.4], [0.62, 2.9], [0.6, 1.6], [0.05, 0.95]]
		for k in range(1, pts.size() - 1):
			_tri("plain", _v(p + d * pts[0][0], g + pts[0][1]), _v(p + d * pts[k][0], g + pts[k][1]), _v(p + d * pts[k + 1][0], g + pts[k + 1][1]), Vector3(-d.y, 0.0, d.x), Color("f1c21f"))


# ---------- dù và ghế ----------

## Ghế nằm: khung, đệm, lưng ngả; đầu ghế ở phía -Z (nhìn ra +Z).
func _lounger(x: float, col: Color, frame: Color) -> void:
	var y := 0.32
	_bar("_", Vector3(x, y, -0.45), Vector3(x, y, 0.95), 0.66, 0.1, col)
	for s in [-0.28, 0.28]:
		_bar("_", Vector3(x + s, 0, -0.4), Vector3(x + s, 0, -0.32), 0.07, y, frame)
		_bar("_", Vector3(x + s, 0, 0.8), Vector3(x + s, 0, 0.88), 0.07, y, frame)
	var a := Vector3(x, y + 0.05, -0.42)
	var b := Vector3(x, y + 0.62, -1.02)
	var w := Vector3(0.33, 0, 0)
	_quad("_", a - w, a + w, b + w, b - w, Vector3(0, 0.72, 0.69), col)
	_quad("_", a - w - Vector3(0, 0.07, 0), a + w - Vector3(0, 0.07, 0), b + w - Vector3(0, 0.07, 0), b - w - Vector3(0, 0.07, 0), Vector3(0, -0.72, -0.69), frame)


func _umbrellas(beaches: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var straw: Array[Transform3D] = []
	var dark: Array[Transform3D] = []
	var white: Array[Transform3D] = []
	var yellow: Array[Transform3D] = []
	var light: Array[Transform3D] = []
	# Cát Cò 3: hàng dù lá nối liền trên thềm sau tường thấp, dọc cả bãi (ảnh), chừa nhà chòi và chòi mái đỏ.
	var path := PackedVector2Array()
	for p in [[333, -1330.5], [312, -1327.6], [285, -1325.4], [250, -1325.0]] + _reversed_wall():
		path.append(Vector2(p[0], -float(p[1])))
	for row in 2:
		for w in _walk(path, 3.9, 6.0 + row * 1.9):
			var inland := Vector2(w[1].y, -w[1].x)
			if inland.y > 0.0 or (w[0].x < 206.0 and inland.x > 0.0):
				inland = -inland
			var p: Vector2 = w[0] + inland * (3.7 + row * 3.0)
			if (p.x > 247.5 and p.x < 274.5) or p.x > 316.0 or p.x < 203.0 or (row == 1 and rng.randf() < 0.25):
				continue
			var y := float(data.path3) - 0.06
			straw.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.92, 1.06)), _v(p, y)))
			dark.append(_place(p - inland * 0.5, -inland, y))
	# Cát Cò 2: hai hàng dù dọc mép trong nửa nam (chấm sẫm đều trên ảnh Esri), dù trắng thưa ở nửa bắc.
	for l: Array in [[Vector2(766.5, 896.5), Vector2(746.5, 924.0), 0.0], [Vector2(770.0, 899.5), Vector2(750.5, 927.0), 1.9]]:
		for w in _walk(PackedVector2Array([l[0], l[1]]), 3.8, l[2]):
			straw.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _v(w[0], _ground(_v(w[0], 0)))))
			light.append(_place(w[0], Vector2(0.82, 0.57), _ground(_v(w[0], 0))))
	for w in _walk(PackedVector2Array([Vector2(823, 840.5), Vector2(832, 834.5), Vector2(845, 831.5), Vector2(861, 830.0), Vector2(873, 825.0)]), 4.6, 1.0):
		var p: Vector2 = w[0] + Vector2(0.4, 0.9) * 2.6
		white.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _v(p, _ground(_v(p, 0)))))
		light.append(_place(p, Vector2(0.42, 0.9), _ground(_v(p, 0))))
	# Cát Cò 1: hai hàng ngay dưới hàng dừa; trắng ở giữa (ảnh), vàng hai đầu (video).
	for row in 2:
		for w in _walk(PackedVector2Array([Vector2(576, 1022.6), Vector2(618.5, 1007.4)]), 4.3, 0.6 + 2.1 * row):
			var p: Vector2 = w[0] + Vector2(0.337, 0.941) * (1.6 + 3.7 * row)
			var y := _ground(_v(p, 0))
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _v(p, y))
			if w[2] > 12.0 and w[2] < 33.0:
				white.append(t)
			else:
				yellow.append(t)
			light.append(_place(p, Vector2(0.337, 0.941), y))
	var cloth := Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.85, true)
	_instances("StrawUmbrella", _proto(_straw_umbrella), straw, _mats.straw, Color.WHITE, 700.0)
	_instances("CanvasWhite", _proto(_canvas_umbrella), white, cloth, Color("f6f4ee"), 700.0)
	_instances("CanvasYellow", _proto(_canvas_umbrella), yellow, cloth, Color("f3c22c"), 700.0)
	var pair := func(col: Color, frame: Color) -> Callable:
		return func() -> void:
			_lounger(-0.62, col, frame)
			_lounger(0.62, col, frame)
			_bar("_", Vector3(-0.2, 0, -0.3), Vector3(0.2, 0, -0.3), 0.36, 0.42, frame)
	_instances("LoungersDark", _proto(pair.call(Color("4d4038"), Color("33291f"))), dark, _mats.wood, Color.WHITE, 260.0)
	_instances("LoungersLight", _proto(pair.call(Color("f0ede4"), Color("a48a6b"))), light, cloth, Color.WHITE, 260.0)


func _reversed_wall() -> Array:
	return data.wall3


# ---------- mặt nước ----------

## Mép nước của một bãi: [điểm, pháp tuyến ra biển] cách đều.
func _shore(b: Dictionary, gap: float) -> Array:
	var ring := _line(b.polygon)
	var line := PackedVector2Array()
	var n := ring.size()
	var start := 0
	for i in n:
		if b.seaward[i] and not b.seaward[(i - 1 + n) % n]:
			start = i
	for k in n + 1:
		var i := (start + k) % n
		line.append(ring[i])
		if not b.seaward[i]:
			break
	var out := []
	for w in _walk(line, gap, gap * 0.5):
		var nm := Vector2(-w[1].y, w[1].x)
		if terrain.height_at(w[0].x + nm.x * 6.0, w[0].y + nm.y * 6.0) > terrain.height_at(w[0].x - nm.x * 6.0, w[0].y - nm.y * 6.0):
			nm = -nm
		out.append([w[0], nm])
	return out


func _sea_things(beaches: Array) -> void:
	var buoys: Array[Transform3D] = []
	var kayaks := {"blue": [] as Array[Transform3D], "red": [] as Array[Transform3D]}
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var sea_y := -0.25
	for b in beaches:
		if b.id == "unnamed-1274769686":
			continue
		# Phao quây vùng tắm, cách mép nước chừng 42 m.
		var pts := []
		for s in _shore(b, 7.0):
			pts.append(s[0] + s[1] * 42.0)
		for i in pts.size():
			var a: Vector2 = pts[maxi(i - 3, 0)]
			var c: Vector2 = pts[mini(i + 3, pts.size() - 1)]
			var p: Vector2 = (pts[i] + a + c) / 3.0
			if terrain.height_at(p.x, p.y) < -0.6:
				buoys.append(Transform3D(Basis(Vector3.UP, i * 1.7), _v(p, sea_y)))
	var orange := buoys.filter(func(t: Transform3D) -> bool: return int(t.origin.x * 3.0) % 2 == 0)
	var pale := buoys.filter(func(t: Transform3D) -> bool: return int(t.origin.x * 3.0) % 2 != 0)
	var gloss := Pbr.surface(Pbr.L_PLASTER, 3.0, 0.1, 0.35, true)
	var ball := SphereMesh.new()
	ball.radius = 0.3
	ball.height = 0.56
	ball.radial_segments = 10
	ball.rings = 5
	var st := SurfaceTool.new()
	st.append_from(ball, 0, Transform3D(Basis(), Vector3(0, 0.08, 0)))
	st.index()
	var ball_mesh := st.commit()
	var o1: Array[Transform3D] = []
	o1.assign(orange)
	var o2: Array[Transform3D] = []
	o2.assign(pale)
	_instances("BuoysOrange", _coloured(ball_mesh), o1, gloss, Color("e8602c"), 420.0)
	_instances("BuoysWhite", _coloured(ball_mesh), o2, gloss, Color("f2f1ec"), 420.0)
	# Kayak xếp trên cát và vài chiếc dưới nước (ảnh: kayak xanh dương trước Cát Cò 1).
	for k in 5:
		var p := Vector2(560.5, 1033.0) + Vector2(1.5, 0.9) * k
		kayaks["blue" if k % 2 == 0 else "red"].append(Transform3D(Basis(Vector3.UP, 0.75), _v(p, _ground(_v(p, 0)) + 0.05)))
	for p: Vector2 in [Vector2(577, 1082), Vector2(603, 1071), Vector2(842, 877), Vector2(279, 1391)]:
		kayaks.blue.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _v(p, sea_y + 0.02)))
	for p: Vector2 in [Vector2(610, 1078), Vector2(820, 893)]:
		kayaks.red.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _v(p, sea_y + 0.02)))
	_instances("KayakBlue", _proto(_kayak), kayaks.blue, gloss, Color("2458c9"), 420.0)
	_instances("KayakRed", _proto(_kayak), kayaks.red, gloss, Color("d23b2c"), 420.0)
	var banana: Array[Transform3D] = []
	for p: Vector2 in [Vector2(590, 1094), Vector2(232, 1404)]:
		banana.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _v(p, sea_y + 0.05)))
	_instances("Banana", _proto(_banana), banana, gloss, Color.WHITE, 600.0)
	var ski: Array[Transform3D] = []
	for p: Vector2 in [Vector2(301, 1372), Vector2(250, 1421), Vector2(624, 1066), Vector2(800, 905)]:
		ski.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _v(p, sea_y + 0.03)))
	_instances("JetSki", _proto(_jet_ski), ski, gloss, Color.WHITE, 420.0)


## Gắn màu trắng cho lưới chưa có màu đỉnh (màu thật lấy từ từng bản sao).
func _coloured(mesh: ArrayMesh) -> ArrayMesh:
	var ar := mesh.surface_get_arrays(0)
	var c := PackedColorArray()
	c.resize(ar[Mesh.ARRAY_VERTEX].size())
	c.fill(Color.WHITE)
	ar[Mesh.ARRAY_COLOR] = c
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return out


## Thân thuyền thon hai đầu: các mặt cắt [z, nửa rộng, đáy, mép].
func _hull(sections: Array, col: Color, inside: Color) -> void:
	for i in range(1, sections.size()):
		var a: Array = sections[i - 1]
		var b: Array = sections[i]
		for s: float in [-1.0, 1.0]:
			var al := Vector3(a[1] * s, a[3], a[0])
			var bl := Vector3(b[1] * s, b[3], b[0])
			var ab := Vector3(a[1] * 0.45 * s, a[2], a[0])
			var bb := Vector3(b[1] * 0.45 * s, b[2], b[0])
			_quad("_", ab, bb, bl, al, Vector3(s, -0.3, 0).normalized(), col)
			_quad("_", al, bl, Vector3(b[1] * 0.72 * s, b[3] + 0.02, b[0]), Vector3(a[1] * 0.72 * s, a[3] + 0.02, a[0]), Vector3.UP, col)
		_quad("_", Vector3(-a[1] * 0.72, a[3] - 0.12, a[0]), Vector3(a[1] * 0.72, a[3] - 0.12, a[0]), Vector3(b[1] * 0.72, b[3] - 0.12, b[0]), Vector3(-b[1] * 0.72, b[3] - 0.12, b[0]), Vector3.UP, inside)


func _kayak() -> void:
	_hull([[-1.75, 0.02, 0.16, 0.34], [-1.1, 0.26, 0.02, 0.27], [0.0, 0.37, -0.03, 0.24], [1.1, 0.26, 0.02, 0.27], [1.75, 0.02, 0.16, 0.34]], Color.WHITE, Color(0.35, 0.35, 0.35))


func _banana() -> void:
	for x in [-0.62, 0.62]: # hai phao đỡ
		for i in 6:
			var z0 := -1.9 + i * 0.63
			_bar("_", Vector3(x, 0.0, z0), Vector3(x, 0.0, z0 + 0.63), 0.42, 0.34, Color("e9b51f"))
	for i in 9: # thân chuối cong
		var t := i / 9.0
		var z0 := lerpf(-2.6, 2.6, t)
		var z1 := lerpf(-2.6, 2.6, t + 1.0 / 9.0)
		var y0 := 0.22 + 0.55 * pow(absf(t * 2.0 - 1.0), 2.2)
		var y1 := 0.22 + 0.55 * pow(absf((t + 1.0 / 9.0) * 2.0 - 1.0), 2.2)
		_bar("_", Vector3(0, y0, z0), Vector3(0, y1, z1), 0.52, 0.42, Color("f4c725") if i % 3 else Color("2d2d2d").lerp(Color("f4c725"), 0.75))
	for i in 5:
		_bar("_", Vector3(-0.2, 0.68, -1.5 + i * 0.75), Vector3(0.2, 0.68, -1.5 + i * 0.75), 0.06, 0.16, Color("26282c"))


func _jet_ski() -> void:
	_hull([[-1.45, 0.42, 0.05, 0.36], [-0.4, 0.5, -0.06, 0.4], [0.7, 0.42, 0.0, 0.46], [1.5, 0.04, 0.3, 0.55]], Color("f0f0ec"), Color("2a2d30"))
	_bar("_", Vector3(0, 0.38, -1.25), Vector3(0, 0.46, 0.25), 0.36, 0.34, Color("26292d"))
	_quad("_", Vector3(-0.34, 0.45, 0.2), Vector3(0.34, 0.45, 0.2), Vector3(0.2, 0.92, 0.45), Vector3(-0.2, 0.92, 0.45), Vector3(0, 0.4, -1).normalized(), Color("4fae3a"))
	_quad("_", Vector3(-0.2, 0.92, 0.45), Vector3(0.2, 0.92, 0.45), Vector3(0.1, 0.55, 1.35), Vector3(-0.1, 0.55, 1.35), Vector3(0, 0.9, 0.4).normalized(), Color("4fae3a"))
	_bar("_", Vector3(-0.42, 0.95, 0.4), Vector3(0.42, 0.95, 0.4), 0.06, 0.06, Color("1c1d1f"))


# ---------- người tắm ----------

## Người đơn giản nhưng đủ dáng: thân thon, tay chân, đầu tóc. Dưới nước chỉ nhô từ ngực trở lên.
func _bathers(beaches: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var stand: Array = [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	var count := {"cat-co-1": 70, "cat-co-2": 18, "cat-co-2-bac": 24, "cat-co-3": 58}
	for b in beaches:
		if not count.has(b.id):
			continue
		var shore := _shore(b, 1.0)
		if shore.is_empty():
			continue
		for k in int(count[b.id]):
			var s: Array = shore[rng.randi() % shore.size()]
			var d := rng.randf_range(2.0, 22.0) if rng.randf() < 0.62 else -rng.randf_range(1.0, 14.0)
			var p: Vector2 = s[0] + s[1] * d + Vector2(rng.randfn(), rng.randfn()) * 1.5
			var g := _ground(_v(p, 0))
			if g > 2.3 or (d < 0.0 and terrain.fine_mask(p.x, p.y, 1) < 128):
				continue
			g = maxf(g, -1.35)
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.86, 1.05)), _v(p, g))
			stand[rng.randi() % 3].append(t)
	var skin := Pbr.surface(Pbr.L_PLASTER, 3.0, 0.1, 0.75)
	var suits := [Color("d2433a"), Color("2c62b8"), Color("27292e")]
	for i in 3:
		_instances("Bathers%d" % i, _proto(_person.bind(suits[i])), stand[i], skin, Color.WHITE, 170.0)


# ---------- cây ----------

## Vị trí dừa ven bãi cho scripts/palms.gd (Godot x, z): hai hàng dày sau dù lá và một hàng sau lối gạch ở Cát Cò 3,
## sau kè phía tây; quanh hồ Cát Cò 2 theo các cụm cây trên ảnh Esri.
static func palm_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var d := load_data()
	if d.is_empty():
		return out
	var brick := _round_line(_line(d.brick3))
	for row: Array in [[2.4, 3.1, 0.6], [5.2, 3.4, 2.0], [-3.0, 4.6, 1.0]]:
		for w in _walk(brick, row[1], row[2]):
			var n := Vector2(-w[1].y, w[1].x) # về phía biển
			if n.y < 0.0:
				n = -n
			var p: Vector2 = w[0] + n * float(row[0])
			if p.x > 248.0 and p.x < 274.5 and row[0] > 0.0:
				continue
			if p.x > 317.0 or (row[0] < 0.0 and _near_stall(d, p)):
				continue
			out.append(p + Vector2(sin(p.x * 3.1), cos(p.x * 2.3)) * 0.35)
	for row: Array in [[6.2, 4.4, 5.0], [10.5, 5.2, 7.0]]:
		for w in _walk(_line(d.quay3), row[1], row[2]):
			var n := Vector2(-w[1].y, w[1].x)
			if n.x > 0.0:
				n = -n
			var p: Vector2 = w[0] + n * float(row[0])
			if Geometry2D.is_point_in_polygon(p, _line(d.pool3)) or p.distance_to(Vector2(173.5, 1380.5)) < 7.5:
				continue
			out.append(p)
	for q in [[832, -818], [834, -822.5], [836, -827], [838.5, -815], [843, -803], [844.5, -808], [840.5, -811.5], [802, -806], [799, -812], [806, -813], [811, -810.5],
			[797, -818], [803, -820], [852, -812], [856, -817.5], [866, -818.5], [876.5, -811], [753, -907.5], [749.5, -913], [745, -919], [757, -901.5], [733, -905], [731, -911],
			[735.5, -917.5], [738, -899], [741, -894], [780, -888], [787, -886], [772, -889.5], [806.5, -858], [804, -866], [800.5, -873], [860, -781], [851, -786], [874, -788], [850, -797]]:
		out.append(Vector2(q[0], -float(q[1])))
	return out


static func _near_stall(d: Dictionary, p: Vector2) -> bool:
	for s in d.stalls3:
		if absf(p.x - float(s[0])) < float(s[2]) * 0.5 + 1.2 and absf(p.y + float(s[1])) < float(s[3]) * 0.5 + 1.2:
			return true
	return false


## Bụi cây thấp: dải xanh giữa hai hàng dừa Cát Cò 3, quanh hồ Cát Cò 2, trước sàn gỗ Cát Cò 1.
func _hedges(leaf_mat: Material) -> void:
	var spots: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for w in _walk(_round_line(_line(data.brick3)), 1.5, 0.5):
		var n := Vector2(-w[1].y, w[1].x)
		if n.y < 0.0:
			n = -n
		for off in [1.7, 3.8, -1.7]:
			var p: Vector2 = w[0] + n * (float(off) + rng.randf_range(-0.3, 0.3))
			if (p.x > 247.0 and p.x < 274.5 and off > 0.0) or p.x > 316.0 or rng.randf() < 0.3 or _near_stall(data, p):
				continue
			spots.append(p)
	for w in _walk(_line(data.quay3), 1.6, 4.0):
		var n := Vector2(-w[1].y, w[1].x)
		if n.x > 0.0:
			n = -n
		spots.append(w[0] + n * (float(data.quay3_w) + 0.7))
	var lagoon := _round(_line(data.lagoon), 2)
	var deck := _round(_line(data.deck2_ring), 1)
	for w in _walk(deck + PackedVector2Array([deck[0]]), 1.7):
		var p: Vector2 = w[0]
		if terrain.height_at(p.x, p.y) < float(data.deck2) - 0.4 or terrain.fine_mask(p.x, p.y, 1) > 60:
			continue
		var c := p.lerp(Vector2(812, 830), 0.02)
		if rng.randf() < 0.75 and not Geometry2D.is_point_in_polygon(c, lagoon) and _shore_gap(p) > 4.0:
			spots.append(c)
	for w in _walk(PackedVector2Array([Vector2(570, 1016.5), Vector2(584.5, 1010), Vector2(604, 1002.5)]), 1.4):
		if rng.randf() < 0.7:
			spots.append(w[0] + Vector2(0.4, 0.9) * rng.randf_range(-0.4, 0.4))
	var list: Array[Transform3D] = []
	for p: Vector2 in spots:
		var s := rng.randf_range(0.8, 1.35)
		if _on_path(p): # không mọc trên lối đi, bậc thang
			continue
		list.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), _v(p, maxf(terrain.surface_at(p.x, p.y), terrain.height_at(p.x, p.y)) - 0.05)))
	_instances("Shrubs", _shrub_mesh(), list, leaf_mat, Color.WHITE, 260.0)


## Điểm có nằm trên (hoặc sát mép) lối đi ven biển, bậc thang (data/cat_co_walk.json) không.
func _on_path(p: Vector2) -> bool:
	for g: Dictionary in terrain.fine.segments:
		var reach := float(g.width) * 0.5 + 0.6
		for q: Array in g.pts:
			if absf(float(q[0]) - p.x) < reach and Vector2(float(q[0]), -float(q[1])).distance_to(p) < reach:
				return true
	return false


func _shore_gap(p: Vector2) -> float:
	for r in [2.0, 4.0]:
		for k in 8:
			var q := p + Vector2.from_angle(TAU * k / 8.0) * float(r)
			if terrain.fine_mask(q.x, q.y, 1) > 60 or terrain.height_at(q.x, q.y) < 0.3:
				return r
	return 9.0
