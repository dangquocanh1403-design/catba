class_name Resort
extends MeshKit
## Công trình quanh Cát Cò 1 dựng theo hai video người dùng gửi và ảnh Esri (data/cat_co_buildings.json): mặt ngoài ba tòa
## Flamingo (dải ban công lượn, cây rủ, cột màu), nhà hàng tròn ba tầng, mái che sọc màu, xe điện vàng, hàng xe máy.
## Footprint và 17 tầng là dữ liệu OSM; dáng lượn, màu, cây, đồ trên mái là HỌA TIẾT theo khung hình video.

const FLOOR := Buildings.FLOOR
const GLASS := Color("2b4d63")
const WHITE := Color("ece9e1")

var _leaf := SurfaceTool.new()
var _leaf_count := 0


func build(data: Dictionary, towers: Array, leaf_mat: Material) -> void:
	var mats := {
		"plain": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.35, 0.7, true),
		"band": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.35, 0.7), # dải ban công: thân tòa nhà đã đổ bóng, dải khỏi đổ thêm
		"glass": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.05, 0.16),
		"sett": Pbr.surface(6.0, 1.9, 0.8, 0.85),
		"concrete": Pbr.surface(12.0, 2.6, 0.7, 0.9),
		"tile": Pbr.surface(Pbr.L_ROOF, 3.2, 0.8, 0.8, true),
		"straw": Pbr.surface(Pbr.L_PALM_BARK, 0.7, 1.0, 0.95, true),
	}
	_begin(mats.keys())
	_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in towers:
		if t[0].custom == "perle":
			_perle(t[1], t[3], t[4])
		else:
			_flamingo(t[0], t[1], t[3], t[4])
	_restaurant(data.restaurant)
	_canopy(data.canopy)
	_finish(mats, "Resort", 3200.0, ["band"])
	_leaf.index()
	var mesh := _leaf.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, leaf_mat)
		var mi := MeshInstance3D.new()
		mi.name = "HangingPlants"
		mi.mesh = mesh
		mi.visibility_range_end = 800.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# ---------- Flamingo ----------

## Đường viền kín cách tường `d` m, góc bo tròn, chia đều `gap` m. Trả về mảng [điểm, pháp tuyến ra ngoài, mét dọc viền].
func _outline(ring: PackedVector2Array, d: float, gap: float) -> Array:
	var off := Geometry2D.offset_polygon(ring, d, Geometry2D.JOIN_ROUND)
	if off.is_empty():
		return []
	var r: PackedVector2Array = off[0]
	if Geometry2D.is_polygon_clockwise(r) != Geometry2D.is_polygon_clockwise(ring):
		r.reverse()
	var total := 0.0
	for i in r.size():
		total += r[i].distance_to(r[(i + 1) % r.size()])
	var n := maxi(8, roundi(total / gap))
	var pts := PackedVector2Array()
	var run := 0.0
	for i in r.size():
		var a := r[i]
		var b := r[(i + 1) % r.size()]
		var len := a.distance_to(b)
		while pts.size() < n and total / n * pts.size() < run + len:
			pts.append(a.lerp(b, (total / n * pts.size() - run) / maxf(len, 0.0001)))
		run += len
	var out := []
	for i in pts.size():
		var t := (pts[(i + 1) % pts.size()] - pts[(i - 1 + pts.size()) % pts.size()]).normalized()
		var nrm := Vector2(t.y, -t.x)
		if Geometry2D.is_point_in_polygon(pts[i] + nrm * 0.4, r):
			nrm = -nrm
		out.append([pts[i], nrm, total / n * i])
	return out


func _flamingo(b: Dictionary, ring: PackedVector2Array, base: float, top: float) -> void:
	var band := Color.html(str(b.band))
	var under := Color.html(str(b.under))
	var floors := roundi((top - base) / FLOOR)
	var wide: Array = b.wide.map(func(v): return int(v))
	var line := _outline(ring, 0.35, 1.7)
	var n := line.size()
	var perimeter: float = line[n - 1][2] + 1.7
	var waves := maxf(2.0, roundf(perimeter / 15.0)) * TAU / perimeter
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(b.id))
	var phase := rng.randf() * TAU
	for f in range(1, floors + 1):
		var y := base + f * FLOOR
		var is_wide := wide.has(f)
		var last := f == floors
		phase += rng.randf_range(0.7, 1.5) * (1.0 if f % 2 else -0.6)
		var lo := y - 0.28
		var hi := y + (1.0 if is_wide or last else 0.72)
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in n:
			var p: Vector2 = line[i][0]
			var nrm: Vector2 = line[i][1]
			var d := 1.75 if is_wide else (1.35 if last else 1.0 + 0.62 * sin(line[i][2] * waves + phase))
			outer.append(p + nrm * d)
			inner.append(p - nrm * 0.45)
		for i in n:
			var j := (i + 1) % n
			var nm := ((line[i][1] + line[j][1]) as Vector2).normalized()
			var nn := Vector3(nm.x, 0, nm.y)
			var a := outer[i]
			var c := outer[j]
			var e := inner[j]
			var g := inner[i]
			_quad("band", _v(a, lo), _v(c, lo), _v(c, hi), _v(a, hi), nn, band)
			_quad("band", _v(a, lo), _v(c, lo), _v(e, lo), _v(g, lo), Vector3.DOWN, under)
			_quad("band", _v(a, hi), _v(c, hi), _v(c - nm * 0.32, hi), _v(a - nm * 0.32, hi), Vector3.UP, band.darkened(0.08))
			if not last:
				_quad("band", _v(a - nm * 0.3, y + 0.04), _v(c - nm * 0.3, y + 0.04), _v(e, y + 0.04), _v(g, y + 0.04), Vector3.UP, Color("8e8a82"))
			_solid(_v(a, lo), _v(c, lo), _v(c, hi), _v(a, hi))
			# Cây rủ từ bồn dọc mép ban công; tầng rộng (sân ngắm, bể bơi) để trống như video.
			if not is_wide and rng.randf() < (0.35 if last else 0.80):
				_plant(_v(a.lerp(c, rng.randf()) + nm * 0.08, hi - rng.randf_range(0.05, 0.4)), nn, rng, 1.0 if last else rng.randf_range(0.8, 1.25))
			# Mảng cột màu giữa hai tầng.
			if not last and i % 4 == 0 and rng.randf() < (0.55 if is_wide else 0.14):
				var w: Vector2 = line[i][0] + line[i][1] * 0.12
				var t := Vector2(-line[i][1].y, line[i][1].x) * 0.45
				_quad("band", _v(w - t, y), _v(w + t, y), _v(w + t, y + FLOOR - 0.28), _v(w - t, y + FLOOR - 0.28), Vector3(line[i][1].x, 0, line[i][1].y), Color.html(str(b.accents[rng.randi() % b.accents.size()])))
	# Đồ trên mái: khối kính có mái xám (sân thượng), bồn nước trắng.
	for r in b.get("roof", []):
		var c := Vector2(r[0], -float(r[1]))
		var axis := _long_axis(ring)
		_block("glass", c, axis, float(r[2]) - 1.2, float(r[3]) - 1.2, top, top + 2.9, GLASS.lightened(0.15))
		_block("plain", c, axis, float(r[2]), float(r[3]), top + 2.9, top + 3.25, Color("9aa1a6"))
		for k in 5:
			var q := c + axis * (float(r[2]) * 0.5 + 3.0 + 2.1 * k)
			if Geometry2D.is_point_in_polygon(q, ring):
				_block("plain", q, axis, 1.6, 1.6, top, top + 2.0, Color("d8dadb"))


func _long_axis(ring: PackedVector2Array) -> Vector2:
	var best := Vector2.RIGHT
	var len := 0.0
	for i in ring.size():
		var d := ring[(i + 1) % ring.size()] - ring[i]
		if d.length() > len:
			len = d.length()
			best = d.normalized()
	return best


## Bụi lá: ba thẻ lá (ảnh lá thật) rủ ra ngoài mép bồn.
func _plant(p: Vector3, n: Vector3, rng: RandomNumberGenerator, s: float) -> void:
	var side := n.cross(Vector3.UP).normalized()
	for k in 2:
		var tilt := rng.randf_range(-0.35, 0.35)
		var u := (side + n * tilt).normalized() * s * rng.randf_range(0.85, 1.15)
		var up := (Vector3.UP + n * (0.35 - 0.5 * k)).normalized() * s * (0.62 if k == 0 else 0.72)
		var c := p + n * (0.10 + 0.12 * k) + Vector3.UP * (0.32 - 0.62 * k) * s + side * rng.randf_range(-0.4, 0.4)
		var q := 0.92 if k == 0 else 0.6
		var out := (n + Vector3.UP * 0.5).normalized()
		for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			_leaf.set_color(Color(q, q, q))
			_leaf.set_normal(out)
			_leaf.set_uv(v * 0.5 + Vector2(0.5, 0.5))
			_leaf.set_uv2(Vector2(1.0, float((_leaf_count + k) % 3)))
			_leaf.add_vertex(c + u * v.x + up * v.y)
	_leaf_count += 1


# ---------- Hôtel Perle d'Orient (Cát Cò 3) ----------

## Khách sạn trắng cạnh bãi Cát Cò 3 theo ảnh chụp: tầng trệt vòm cuốn, tầng hai cửa vòm, tám tầng phòng với lưới cột và
## ban công trắng, diềm mái ngói đỏ chìa ra, trên sân thượng có khối kỹ thuật trắng và các chòi đan hình chum.
func _perle(ring: PackedVector2Array, base: float, top: float) -> void:
	var rail := Color("5b5d60")
	var tile := Color("c4573d")
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var length := a.distance_to(b)
		if length < 1.0:
			continue
		var nm := _outward(ring, a, b)
		var n := Vector3(nm.x, 0, nm.y)
		var t := (b - a) / length
		var bays := maxi(1, roundi(length / 3.4))
		var w := length / bays
		var solid_every := 4 if bays > 6 else 99 # mảng tường đặc chia mặt dài thành ba khối (ảnh)
		# Tầng trệt vòm cuốn chìa ra 2,4 m, mái của nó là sân hiên tầng hai.
		var o := 2.4
		var y1 := base + FLOOR + 0.15
		for k in bays:
			var p := a + t * (w * k)
			var q := a + t * (w * (k + 1))
			_arch(p + nm * o, q + nm * o, base - 0.4, y1, n, WHITE)
			_quad("glass", _v(p + nm * 0.05, base), _v(q + nm * 0.05, base), _v(q + nm * 0.05, y1), _v(p + nm * 0.05, y1), n, Color("4b4038"))
			_arch(p + nm * 0.28, q + nm * 0.28, base + FLOOR + 0.1, base + 2.0 * FLOOR, n, WHITE)
		_quad("sett", _v(a, y1 + 0.12), _v(b, y1 + 0.12), _v(b + nm * o, y1 + 0.12), _v(a + nm * o, y1 + 0.12), Vector3.UP, Color("c9b9a2"))
		_quad("band", _v(a, y1 - 0.2), _v(b, y1 - 0.2), _v(b + nm * o, y1 - 0.2), _v(a + nm * o, y1 - 0.2), Vector3.DOWN, WHITE.darkened(0.15))
		_bar("plain", _v(a + nm * (o - 0.05), y1 - 0.2), _v(b + nm * (o - 0.05), y1 - 0.2), 0.34, 0.36, WHITE)
		_bar("plain", _v(a + nm * (o - 0.1), y1 + 0.92), _v(b + nm * (o - 0.1), y1 + 0.92), 0.12, 0.1, WHITE)
		for k in bays * 3 + 1:
			var p := a + t * (length * k / (bays * 3.0)) + nm * (o - 0.1)
			_bar("plain", _v(p - t * 0.05, y1 + 0.1), _v(p + t * 0.05, y1 + 0.1), 0.1, 0.84, WHITE)
		_solid(_v(a + nm * o, base - 1.0), _v(b + nm * o, base - 1.0), _v(b + nm * o, y1), _v(a + nm * o, y1))
		for e: Vector2 in [a, b]: # bít hai đầu hiên ở góc nhà
			_quad("plain", _v(e, base - 0.4), _v(e + nm * o, base - 0.4), _v(e + nm * o, y1), _v(e, y1), Vector3(t.x, 0, t.y), WHITE)
		# Tám tầng phòng: sàn ban công, cột đứng, lan can sẫm.
		for f in range(2, 10):
			var y := base + f * FLOOR
			for k in bays:
				if k % solid_every == solid_every - 1:
					continue
				var p := a + t * (w * k)
				var q := a + t * (w * (k + 1))
				_quad("band", _v(p, y + 0.02), _v(q, y + 0.02), _v(q + nm * 1.05, y + 0.02), _v(p + nm * 1.05, y + 0.02), Vector3.UP, Color("cfc9bd"))
				_quad("band", _v(p + nm * 1.05, y - 0.24), _v(q + nm * 1.05, y - 0.24), _v(q + nm * 1.05, y + 0.06), _v(p + nm * 1.05, y + 0.06), n, WHITE)
				_quad("band", _v(p, y - 0.24), _v(q, y - 0.24), _v(q + nm * 1.05, y - 0.24), _v(p + nm * 1.05, y - 0.24), Vector3.DOWN, WHITE.darkened(0.2))
				_quad("glass", _v(p + nm * 1.0, y + 0.12), _v(q + nm * 1.0, y + 0.12), _v(q + nm * 1.0, y + 0.92), _v(p + nm * 1.0, y + 0.92), n, rail)
		for k in bays + 1:
			var p := a + t * (w * k)
			var solid := k < bays and k % solid_every == solid_every - 1
			if solid:
				var q := a + t * (w * (k + 1))
				_quad("band", _v(p + nm * 0.62, base + 2.0 * FLOOR), _v(q + nm * 0.62, base + 2.0 * FLOOR), _v(q + nm * 0.62, top), _v(p + nm * 0.62, top), n, WHITE)
			_bar("band", _v(p + nm * 0.02, base + 2.0 * FLOOR), _v(p + nm * 1.12, base + 2.0 * FLOOR), 0.3, 8.0 * FLOOR, WHITE)
	# Diềm mái ngói đỏ chìa 2,3 m quanh đỉnh nhà.
	var out := Geometry2D.offset_polygon(ring, 2.3, Geometry2D.JOIN_MITER)
	var inn := Geometry2D.offset_polygon(ring, -1.6, Geometry2D.JOIN_MITER)
	if out.size() == 1 and inn.size() == 1 and out[0].size() == inn[0].size():
		var m := out[0].size()
		for i in m:
			var j := (i + 1) % m
			var nm := _outward(out[0], out[0][i], out[0][j])
			_quad("tile", _v(out[0][i], top + 0.1), _v(out[0][j], top + 0.1), _near(inn[0], out[0][j], top + 1.9), _near(inn[0], out[0][i], top + 1.9), Vector3(nm.x, 1.6, nm.y).normalized(), tile)
			_quad("plain", _v(out[0][i], top - 0.12), _v(out[0][j], top - 0.12), _v(out[0][j], top + 0.12), _v(out[0][i], top + 0.12), Vector3(nm.x, 0, nm.y), WHITE)
		_flat("plain", out[0], top - 0.1, WHITE.darkened(0.12), false)
	# Khối kỹ thuật và các chòi đan hình chum (mặt bằng theo ảnh Esri: khối tối giữa mái).
	var c := Vector2(154.0, 1356.5)
	var axis := Vector2(1, -1).normalized()
	_block("plain", c, axis, 17.0, 11.0, top, top + 4.4, WHITE)
	_block("plain", c, axis, 17.8, 11.8, top + 4.4, top + 4.75, WHITE.darkened(0.08))
	for q: Array in [[Vector2(140, 1372), 2.5], [Vector2(136, 1368), 2.1], [Vector2(143.5, 1376), 1.9], [Vector2(163, 1354), 2.7], [Vector2(159.5, 1361.5), 2.6], [Vector2(164, 1347), 2.1]]:
		_jar(q[0], top + 1.2, q[1])


## Đỉnh của vòng `ring` gần điểm p nhất, ở cao độ y.
func _near(ring: PackedVector2Array, p: Vector2, y: float) -> Vector3:
	var best := ring[0]
	for q in ring:
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return _v(best, y)


## Mảng tường trắng có một ô vòm cuốn ở giữa.
func _arch(p: Vector2, q: Vector2, y0: float, y1: float, n: Vector3, col: Color) -> void:
	var w := p.distance_to(q)
	var t := (q - p) / w
	var half := w * 0.36
	var spring := y1 - 0.55 - half * 0.75
	var c := (p + q) * 0.5
	_quad("plain", _v(p, y0), _v(c - t * half, y0), _v(c - t * half, y1), _v(p, y1), n, col)
	_quad("plain", _v(c + t * half, y0), _v(q, y0), _v(q, y1), _v(c + t * half, y1), n, col)
	var prev := c - t * half
	var py := spring
	for k in range(1, 9):
		var a := PI - PI * k / 8.0
		var x := c + t * cos(a) * half
		var y := spring + sin(a) * half * 0.75
		_quad("plain", _v(prev, py), _v(x, y), _v(x, y1), _v(prev, y1), n, col)
		prev = x
		py = y


## Chòi đan hình chum: thân phình, cổ thắt, miệng loe.
func _jar(c: Vector2, y: float, r: float) -> void:
	var prof := [[0.72, 0.0], [1.0, 0.9], [1.0, 1.7], [0.72, 2.6], [0.48, 3.3], [0.56, 3.9]]
	var col := Color("8d7a68")
	for k in 4:
		var d := Vector2.from_angle(PI * 0.5 * k + 0.6) * r * 0.62
		_bar("plain", _v(c + d - Vector2(0.09, 0), y - 1.3), _v(c + d + Vector2(0.09, 0), y - 1.3), 0.18, 1.5, WHITE)
	for s in range(1, prof.size()):
		for k in 12:
			var u := Vector2.from_angle(TAU * k / 12.0)
			var v := Vector2.from_angle(TAU * (k + 1) / 12.0)
			var r0: float = prof[s - 1][0] * r
			var r1: float = prof[s][0] * r
			var mid := (u + v).normalized()
			_quad("straw", _v(c + u * r0, y + prof[s - 1][1]), _v(c + v * r0, y + prof[s - 1][1]), _v(c + v * r1, y + prof[s][1]), _v(c + u * r1, y + prof[s][1]), Vector3(mid.x, 0.2, mid.y).normalized(), col.darkened(0.08 * (k % 2)))


# ---------- nhà hàng tròn ----------

func _restaurant(o: Dictionary) -> void:
	var tier := _smooth(_game_ring(o.tier))
	var leaf := _smooth(_game_ring(o.leaf))
	var y: Array = o.y
	var mid := _shrink(tier, 1.3)
	_tier(tier, y[0], y[1], Color("e6e2d8"), Color("c9b394"), Color("2a6fae"), 1.6)
	_tier(mid, y[1], y[2], WHITE, Color("d2c3a8"), GLASS, 1.5)
	_tier(leaf, y[2], y[3], Color("5d6b7a"), Color("5d6b7a"), Color("2f6fa5"), 1.1)
	_rail(tier, y[1], leaf)
	_rail(mid, y[2], leaf)
	# Dù xanh ngọc trên sân thượng (video).
	var c := Vector3(489.0, y[2], 1060.5)
	_bar("plain", c + Vector3(-0.06, 0, 0), c + Vector3(0.06, 0, 0), 0.12, 2.8, WHITE)
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		_tri("plain", c + Vector3(cos(a) * 2.6, 2.5, sin(a) * 2.6), c + Vector3(cos(b) * 2.6, 2.5, sin(b) * 2.6), c + Vector3.UP * 3.3, Vector3(cos(a + 0.4), 1.6, sin(a + 0.4)).normalized(), Color("5bb0bd").darkened(0.08 * (k % 2)))


func _smooth(ring: PackedVector2Array) -> PackedVector2Array:
	for pass_i in 2:
		var r := PackedVector2Array()
		for i in ring.size():
			r.append(ring[i].lerp(ring[(i + 1) % ring.size()], 0.25))
			r.append(ring[i].lerp(ring[(i + 1) % ring.size()], 0.75))
		ring = r
	return ring


func _shrink(ring: PackedVector2Array, d: float) -> PackedVector2Array:
	var off := Geometry2D.offset_polygon(ring, -d, Geometry2D.JOIN_ROUND)
	return ring if off.is_empty() else off[0]


## Một tầng: tường kính lùi vào, cột trắng ngoài mép, sàn mái trắng chìa hết footprint, móng xuống đất.
func _tier(ring: PackedVector2Array, y0: float, y1: float, slab: Color, roof: Color, glass: Color, setback: float) -> void:
	var wall := _shrink(ring, setback)
	var line := _outline(wall, 0.01, 2.2)
	for i in line.size():
		var j := (i + 1) % line.size()
		var a: Vector2 = line[i][0]
		var b: Vector2 = line[j][0]
		var nm: Vector2 = ((line[i][1] + line[j][1]) as Vector2).normalized()
		var n := Vector3(nm.x, 0, nm.y)
		_quad("glass", _v(a, y0 + 0.5), _v(b, y0 + 0.5), _v(b, y1 - 0.4), _v(a, y1 - 0.4), n, glass.darkened(0.12 * (i % 2)))
		_quad("plain", _v(a, y0 - 0.1), _v(b, y0 - 0.1), _v(b, y0 + 0.5), _v(a, y0 + 0.5), n, WHITE)
		_bar("plain", _v(a, y0), _v(a + nm * 0.12, y0), 0.12, y1 - y0 - 0.4, WHITE)
		_solid(_v(a, y0 - 0.5), _v(b, y0 - 0.5), _v(b, y1), _v(a, y1))
	var edge := _outline(_shrink(ring, 0.4), 0.01, 4.2)
	for e in edge:
		_bar("plain", _v(e[0] - e[1] * 0.14, y0 - 0.2), _v(e[0] + e[1] * 0.14, y0 - 0.2), 0.28, y1 - y0 - 0.2, WHITE)
	_flat("sett" if roof != slab else "plain", ring, y1, roof)
	var under := Geometry2D.triangulate_polygon(ring)
	for t in range(0, under.size(), 3):
		_tri("plain", _v(ring[under[t]], y1 - 0.45), _v(ring[under[t + 1]], y1 - 0.45), _v(ring[under[t + 2]], y1 - 0.45), Vector3.DOWN, slab.darkened(0.12))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		if a.distance_to(b) < 0.02:
			continue
		var nm := _outward(ring, a, b)
		var n := Vector3(nm.x, 0, nm.y)
		_quad("plain", _v(a, y1 - 0.45), _v(b, y1 - 0.45), _v(b, y1), _v(a, y1), n, slab)
		var g := minf(minf(terrain.height_at(a.x, a.y), terrain.height_at(b.x, b.y)) - 0.6, y0 - 0.3)
		if y0 - g < 5.0: # bệ móng tầng dưới cùng, tầng trên thì nằm trong mái tầng dưới
			_quad("concrete", _v(a, g), _v(b, g), _v(b, y0), _v(a, y0), n, Color("b9b3a6"))
			_quad("sett", _v(a, y0), _v(b, y0), _v(b - nm * setback * 1.1, y0), _v(a - nm * setback * 1.1, y0), Vector3.UP, Color("bfae92"))


## Lan can trắng thấp quanh mép sân, chừa đoạn dính khối `solid_ring` và chỗ ngang sân quay xe.
func _rail(ring: PackedVector2Array, y: float, solid_ring: PackedVector2Array) -> void:
	for e in _outline(ring, -0.2, 1.5):
		var p: Vector2 = e[0]
		if Geometry2D.is_point_in_polygon(p, solid_ring) or terrain.height_at(p.x + e[1].x * 1.5, p.y + e[1].y * 1.5) > y - 0.6:
			continue
		var t := Vector2(-e[1].y, e[1].x) * 0.78
		_bar("plain", _v(p - t, y + 0.78), _v(p + t, y + 0.78), 0.16, 0.12, WHITE)
		for k in [-0.5, 0.0, 0.5]:
			var q: Vector2 = p + t * float(k) * 1.3
			_bar("plain", _v(q - e[1] * 0.05, y), _v(q + e[1] * 0.05, y), 0.1, 0.78, WHITE)
		_solid(_v(p - t, y), _v(p + t, y), _v(p + t, y + 1.1), _v(p - t, y + 1.1))


# ---------- mái che sọc màu ở sảnh Flamingo 1 ----------

func _canopy(o: Dictionary) -> void:
	var q := _game_ring(o.ring)
	var y := float(o.top)
	var f := float(o.floor)
	var colors := [Color("f1efe8"), Color("e79a52"), Color("f1efe8"), Color("6fb6cf"), Color("f1efe8"), Color("e8c76a")]
	var nu := 6
	var nv := 9
	var at := func(u: float, v: float) -> Vector2:
		return q[0].lerp(q[1], u).lerp(q[3].lerp(q[2], u), v)
	for i in nu:
		for j in nv:
			var a: Vector2 = at.call(float(i) / nu, float(j) / nv)
			var b: Vector2 = at.call(float(i + 1) / nu, float(j) / nv)
			var c: Vector2 = at.call(float(i + 1) / nu, float(j + 1) / nv)
			var d: Vector2 = at.call(float(i) / nu, float(j + 1) / nv)
			var col: Color = colors[(j + (i % 2) * 3) % colors.size()]
			_quad("plain", _v(a, y), _v(b, y), _v(c, y), _v(d, y), Vector3.UP, col)
			_quad("plain", _v(a, y - 0.3), _v(b, y - 0.3), _v(c, y - 0.3), _v(d, y - 0.3), Vector3.DOWN, Color("cfd2d2"))
	for i in 4:
		var a := q[i]
		var b := q[(i + 1) % 4]
		var nm := _outward(q, a, b)
		_quad("plain", _v(a, y - 0.3), _v(b, y - 0.3), _v(b, y), _v(a, y), Vector3(nm.x, 0, nm.y), WHITE)
		for t in [0.06, 0.5]:
			var p := a.lerp(b, t) - nm * 0.5
			var g := minf(terrain.height_at(p.x, p.y), f) - 0.6
			_bar("concrete", _v(p - nm * 0.3, g), _v(p + nm * 0.3, g), 0.6, y - 0.3 - g, Color("c2c0b9"))
			_solid(_v(p - nm * 0.3, g), _v(p + nm * 0.3, g), _v(p + nm * 0.3, y), _v(p - nm * 0.3, y))
	# Sàn sảnh ngang sân quay xe, dầm bê tông đỡ phía dốc.
	_flat("sett", q, f, Color("6f747a"))
	for i in 4:
		var a := q[i]
		var b := q[(i + 1) % 4]
		var nm := _outward(q, a, b)
		_quad("concrete", _v(a, f - 0.7), _v(b, f - 0.7), _v(b, f), _v(a, f), Vector3(nm.x, 0, nm.y), Color("b5b2aa"))
