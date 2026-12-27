class_name Fort
extends Landmarks
## Pháo đài Thần công (cứ điểm 177) trên đồi phía đông thị trấn Cát Bà: hai hố pháo 138 mm, hào, hầm chữ U, kho đạn, phòng truyền thống,
## khu trưng bày đạn, sân bay quân sự, các đài ngắm cảnh.
## Vị trí: OSM và ảnh Esri (tools/fort.py -> data/fort_ground.json). Hình dáng, màu, chữ trên biển: theo hơn 40 ảnh chụp công khai (chỉ để xem).
## ESTIMATED: hướng nòng, độ sâu hố, kích thước nhà, chiều dài hào, chiều cao. TRANG TRÍ: hiện vật nhỏ, bàn ghế, bụi cây, ụ pháo phòng không.

const RUST := Color("61493c")
const OLIVE := Color("6d6636")
const IRON := Color("54402f")
const CONC := Color("b3aea2")
const STAIN := Color("55534c")
const STONE := Color("7a726c")
const MAROON := Color("5c2b28")
const BOARD := Color("7a4630")
const GREEN_PAINT := Color("2f4a37")
const BOX_GREEN := Color("4d6b45")

var fort := {}
var _rng := RandomNumberGenerator.new()


static func load_fort() -> Dictionary:
	if not FileAccess.file_exists("res://data/fort_ground.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/fort_ground.json"))


## Nhà vẽ bằng mô hình riêng, dạng {id, ring}: để cây và đồ đường phố tránh ra.
static func footprints(d: Dictionary) -> Array:
	var out := []
	for key in ["museum", "tank"]:
		var c := Vector2(d[key].c[0], d[key].c[1])
		var u := Vector2(d[key].u[0], d[key].u[1]).normalized() * float(d[key].l) * 0.5
		var n := u.normalized().orthogonal() * float(d[key].w) * 0.5
		var ring := []
		for p: Vector2 in [c - u - n, c + u - n, c + u + n, c - u + n]:
			ring.append([p.x, p.y])
		out.append({"id": "fort/" + key, "ring": ring})
	return out


func raise_fort(leaf_mat: Material, noise: Texture2D) -> void:
	fort = load_fort()
	if fort.is_empty():
		return
	_rng.seed = 177
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/bulb.gdshader")
	night_mats = [glow]
	var sheet := ShaderMaterial.new()
	sheet.shader = load("res://shaders/sheet_metal.gdshader")
	sheet.set_shader_parameter("noise_tex", noise)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.85, 0.85, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	var old := ShaderMaterial.new()
	old.shader = Pbr.shader("old_concrete")
	old.set_shader_parameter("noise_tex", noise)
	var cast: ShaderMaterial = old.duplicate()
	cast.set_shader_parameter("grime", 0.42)
	_mats = {
		"earth": Pbr.surface(4.0, 2.6, 0.9, 0.95), # đất nện
		"cast": cast, # bê tông nhà, cột, mái: ít ố hơn thành hố pháo
		"rust": Pbr.surface(Pbr.L_ROCK, 0.9, 0.55, 0.62),
		"concrete": old,
		"rubble": Pbr.surface(11.0, 2.3, 1.0, 0.9),
		"flag": Pbr.surface(11.0, 2.6, 0.65, 0.92), # đá lát sân, đường hào
		"gravel": Pbr.surface(Pbr.L_ROCK, 1.4, 0.8, 0.95),
		"wall": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.45, 0.85),
		"plain": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.3, 0.75, true),
		"trim": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.2, 0.6),
		"wood": Pbr.surface(Pbr.L_BARK, 0.9, 0.6, 0.85),
		"steel": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.4, true),
		"stone": Pbr.surface(Pbr.L_PLASTER, 2.0, 0.12, 0.28), # biển đá đen
		"glass": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.05, 0.14),
		"case": glass,
		"bulb": glow,
		"sheet": sheet,
		"leaf": Pbr.surface(Pbr.L_FOLIAGE, 0.8, 0.5, 0.8, true),
	}
	_part("Gun1", _gun_pit_1)
	_part("Gun2", _gun_pit_2)
	_part("Tunnel", _tunnel)
	_part("Depot", _depot)
	_part("Museum", _museum)
	_part("Summit", _summit)
	_part("East", _east)
	_part("West", _west)
	_soldiers()
	_plants_around(leaf_mat)
	_walk_lines()
	_visitors()


func _part(prefix: String, make: Callable) -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	make.call()
	_finish(_mats, prefix, 1500.0, ["trim", "bulb", "stone", "glass", "case", "flag", "gravel", "earth"])
	for c in get_children():
		if c is MeshInstance3D and str(c.name).begins_with(prefix + "_"):
			var k := str(c.name).trim_prefix(prefix + "_")
			if k in ["trim", "bulb", "case", "glass", "stone", "leaf"]:
				c.visibility_range_end = 260.0
			elif k in ["steel", "wood", "gravel"]:
				c.visibility_range_end = 600.0


# ---------- khối cơ bản ----------

static func _az(deg: float) -> Vector2: # phương vị (0 = bắc, thuận kim đồng hồ) -> hướng Godot (x, z)
	return Vector2(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)))


static func _g(p: Array) -> Vector2:
	return Vector2(p[0], -float(p[1]))


## Tứ giác có màu riêng từng đỉnh.
func _qc(mat: String, p: Array, n: Vector3, c: Array) -> void:
	var st: SurfaceTool = _st[mat]
	var flip: bool = (Vector3(p[1]) - Vector3(p[0])).cross(Vector3(p[2]) - Vector3(p[0])).dot(n) > 0.0
	for k: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
		st.set_color(c[k])
		st.set_normal(n)
		st.add_vertex(p[k])


## Hộp đặt theo khung bất kỳ (tâm tại gốc khung).
func _cube(mat: String, t: Transform3D, size: Vector3, col: Color, solid := false) -> void:
	var h := size * 0.5
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var c := n * h[axis]
			var q := [t * (c - u - v), t * (c + u - v), t * (c + u + v), t * (c - u + v)]
			_quad(mat, q[0], q[1], q[2], q[3], (t.basis * n).normalized(), col)
			if solid:
				_solid(q[0], q[1], q[2], q[3])


## Khối tròn xoay quanh a -> b; prof = [[mét dọc trục, bán kính], …], hai mục cùng mét là một bậc vuông.
func _tube(mat: String, a: Vector3, b: Vector3, prof: Array, col: Color, sides := 14, shade := 0.0) -> void:
	var st: SurfaceTool = _st[mat]
	var up := (b - a).normalized()
	var x := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := up.cross(x)
	for i in prof.size() - 1:
		var t0: float = prof[i][0]
		var t1: float = prof[i + 1][0]
		var r0: float = prof[i][1]
		var r1: float = prof[i + 1][1]
		var tone := col.darkened(shade * _rng.randf()) if shade > 0.0 else col
		for k in sides:
			var d0 := x * cos(TAU * k / sides) + z * sin(TAU * k / sides)
			var d1 := x * cos(TAU * (k + 1) / sides) + z * sin(TAU * (k + 1) / sides)
			var q := [a + up * t0 + d0 * r0, a + up * t0 + d1 * r0, a + up * t1 + d1 * r1, a + up * t1 + d0 * r1]
			var lean := up * (r0 - r1)
			var n0 := (d0 * maxf(t1 - t0, 0.0) + lean).normalized()
			var n1 := (d1 * maxf(t1 - t0, 0.0) + lean).normalized()
			var ns := [n0, n1, n1, n0]
			var order := [0, 1, 2, 0, 2, 3]
			if (Vector3(q[1]) - Vector3(q[0])).cross(Vector3(q[2]) - Vector3(q[0])).dot(n0) > 0.0 or (Vector3(q[2]) - Vector3(q[0])).cross(Vector3(q[3]) - Vector3(q[0])).dot(n0) > 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for e: int in order:
				st.set_color(tone)
				st.set_normal(ns[e])
				st.add_vertex(q[e])


## Tấm thép dày cắt theo hình (đa giác trong mặt phẳng XY của khung).
func _plate(mat: String, t: Transform3D, poly: PackedVector2Array, thick: float, col: Color) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	for s: float in [-0.5, 0.5]:
		var n := (t.basis.z * s).normalized()
		for k in range(0, idx.size(), 3):
			var v := []
			for q in 3:
				var p := poly[idx[k + q]]
				v.append(t * Vector3(p.x, p.y, thick * s))
			_tri(mat, v[0], v[1], v[2], n, col)
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		var o := (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + o * 0.01, poly):
			o = -o
		_quad(mat, t * Vector3(a.x, a.y, -thick * 0.5), t * Vector3(b.x, b.y, -thick * 0.5), t * Vector3(b.x, b.y, thick * 0.5), t * Vector3(a.x, a.y, thick * 0.5), (t.basis * Vector3(o.x, o.y, 0)).normalized(), col.darkened(0.12))


func _disc_at(mat: String, c: Vector2, r: float, y: float, col: Color, solid := true, sides := 40, inner := 0.0) -> void:
	for k in sides:
		var u := Vector2.from_angle(TAU * k / sides)
		var v := Vector2.from_angle(TAU * (k + 1) / sides)
		if inner > 0.0:
			_quad(mat, _v(c + u * inner, y), _v(c + v * inner, y), _v(c + v * r, y), _v(c + u * r, y), Vector3.UP, col)
			if solid:
				_solid(_v(c + u * inner, y), _v(c + v * inner, y), _v(c + v * r, y), _v(c + u * r, y))
		else:
			_tri(mat, _v(c, y), _v(c + u * r, y), _v(c + v * r, y), Vector3.UP, col)
			if solid:
				_hit.append_array([_v(c, y), _v(c + u * r, y), _v(c + v * r, y)])


## Màu bê tông cũ: mảng vữa sáng, vệt nước đen chảy từ mép trên xuống.
func _aged(p: Vector3, k: float) -> Color: # k: 0 chân tường, 1 mép trên
	var n := sin(p.x * 2.1 + p.z * 1.3) * sin(p.z * 2.7 - p.x * 0.9 + p.y * 1.7) * 0.5 + 0.5
	var m := sin(p.x * 5.3 + p.z * 4.1) * 0.5 + 0.5
	return CONC.lerp(STAIN, clampf(0.30 * k * m + 0.18 * n, 0.0, 0.5)).lerp(Color("5d6349"), 0.30 * (1.0 - k) * n)


## Mặt tường đứng từ a tới b, có vết ố; `y1` là hai cao độ mép trên.
func _old_wall(mat: String, a: Vector2, b: Vector2, y0a: float, y0b: float, y1a: float, y1b: float, n: Vector2, tone := Color.WHITE, solid := true) -> void:
	var rows := maxi(1, ceili((maxf(y1a - y0a, y1b - y0b)) / 0.6))
	for r in rows:
		var k0 := float(r) / rows
		var k1 := float(r + 1) / rows
		var p := [_v(a, lerpf(y0a, y1a, k0)), _v(b, lerpf(y0b, y1b, k0)), _v(b, lerpf(y0b, y1b, k1)), _v(a, lerpf(y0a, y1a, k1))]
		var c := []
		for i in 4:
			c.append(_aged(p[i], k0 if i < 2 else k1) * tone)
		_qc(mat, p, _d3(n), c)
	if solid:
		_solid(_v(a, y0a), _v(b, y0b), _v(b, y1b), _v(a, y1a))


func _ammo_box(c: Vector2, d: Vector2, y: float, orange := false) -> void:
	var col := BOX_GREEN.darkened(_rng.randf() * 0.25)
	_block("trim", c, d, 0.62, 0.34, y, y + 0.22, col)
	for s: float in [-0.2, 0.2]:
		_block("trim", c + d * s, d, 0.05, 0.36, y - 0.005, y + 0.235, Color("b5653a") if orange else col.darkened(0.3))


## Biển gỗ hai dòng treo tường hoặc trên cọc; `post` > 0 thì có hai cọc cao chừng đó.
func _wood_sign(c: Vector2, y: float, out: Vector2, w: float, h: float, lines: Array, post := 0.0) -> void:
	var d := out.orthogonal()
	_block("wood", c, d, w, 0.05, y, y + h, BOARD)
	_block("wood", c + out * 0.004, d, w + 0.06, 0.05, y - 0.03, y + 0.03, BOARD.darkened(0.25))
	_block("wood", c + out * 0.004, d, w + 0.06, 0.05, y + h - 0.03, y + h + 0.03, BOARD.darkened(0.25))
	for k in lines.size():
		var lh := h / (lines.size() + 0.5)
		_label(lines[k], _v(c + out * 0.034, y + h - lh * (k + 0.75)), _d3(out), lh * (0.72 if k == 0 else 0.55), w * 0.9, Color("f0dfae"), 60.0, 6 if k == 0 else 0)
	if post > 0.0:
		for s: float in [-0.36, 0.36]:
			_post(c + d * w * s - out * 0.06, y - post, y + h, 0.09, DARK_WOOD)
			_wall_hit(_v(c + d * w * s, y - post), _v(c + d * (w * s + 0.09), y - post), post)


## Biển đá đen khắc chữ trắng, viền trắng.
func _black_plaque(c: Vector3, out: Vector2, w: float, h: float, lines: Array) -> void:
	var o := Vector2(c.x, c.z)
	var d := out.orthogonal()
	_block("stone", o, d, w, 0.05, c.y - h * 0.5, c.y + h * 0.5, Color("1d1e21"))
	var f := o + out * 0.028
	for s: float in [-1.0, 1.0]:
		_panel("trim", f + d * (s * (w * 0.5 - 0.035) - 0.006), f + d * (s * (w * 0.5 - 0.035) + 0.006), c.y - h * 0.5 + 0.03, c.y + h * 0.5 - 0.03, out, Color("dcdcd8"))
		_panel("trim", f - d * (w * 0.5 - 0.035), f + d * (w * 0.5 - 0.035), c.y + s * (h * 0.5 - 0.035) - 0.006, c.y + s * (h * 0.5 - 0.035) + 0.006, out, Color("dcdcd8"))
	var total := 0.0
	for l: Array in lines:
		total += float(l[1])
	var y := c.y + h * 0.5 - 0.06
	for l: Array in lines:
		var lh: float = (h - 0.12) * float(l[1]) / total
		if l[0] != "":
			_label(l[0], _v(f + out * 0.004, y - lh * 0.5), _d3(out), lh * 0.62, w * 0.84, Color("f2f2ee"), 40.0, 5 if float(l[1]) > 1.0 else 0)
		y -= lh


## Ống lan can sơn xanh sẫm: hai thanh ngang tròn, cọc cách 1,5 m.
func _pipe_rail(line: PackedVector2Array, y: float, col := GREEN_PAINT, h := 1.05) -> void:
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var n := maxi(1, roundi(a.distance_to(b) / 1.5))
		for k in n + (1 if i == line.size() - 2 else 0):
			var p := a.lerp(b, float(k) / n)
			_tube("steel", _v(p, y - 0.1), _v(p, y + h), [[0.0, 0.028], [h + 0.1, 0.028]], col, 6)
		for t: float in [0.5, 1.0]:
			_tube("steel", _v(a, y + h * t), _v(b, y + h * t), [[0.0, 0.026], [a.distance_to(b), 0.026]], col, 6)
		_wall_hit(_v(a, y - 0.1), _v(b, y - 0.1), h + 0.15)


func _lamp(p: Vector3, reach: float, energy: float, col := Color("ffdca6")) -> void:
	_tube("steel", p + Vector3.UP * 0.6, p + Vector3.UP * 0.1, [[0.0, 0.008], [0.42, 0.008], [0.42, 0.05], [0.5, 0.13]], Color("2f3530"), 8)
	_tube("bulb", p + Vector3.UP * 0.1, p - Vector3.UP * 0.02, [[0.0, 0.03], [0.05, 0.05], [0.1, 0.035], [0.12, 0.0]], Color("ffd98a"), 8)
	var l := OmniLight3D.new()
	l.position = p - Vector3.UP * 0.15
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	add_child(l)


# ---------- hố pháo và hào ----------

func _trench_of(id: String) -> Dictionary:
	for t in fort.trench:
		if t.id == id:
			return t
	return {}


## Hố tròn: sàn bê tông rạn, thành có vết ố, gờ miệng sáng. `gaps`: [phương vị giữa, nửa góc] của các cửa hào;
## `niche`: [phương vị, nửa góc] hốc để đạn.
func _pit(g: Dictionary, gaps: Array, niches: Array) -> void:
	var c := _g(g.c)
	var r := float(g.r)
	var y0 := float(g.floor)
	var top := float(g.rim)
	_disc_at("concrete", c, r + 0.1, y0, Color("a59d8c"), true, 48)
	for k in 15: # vết nứt trên sàn
		var a := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.5, r - 0.4)
		var d := Vector2.from_angle(_rng.randf() * TAU)
		for s in 5:
			var b := a + d * _rng.randf_range(0.25, 0.7)
			if b.distance_to(c) > r - 0.05:
				break
			var o := d.orthogonal() * _rng.randf_range(0.004, 0.011)
			_quad("concrete", _v(a - o, y0 + 0.006), _v(a + o, y0 + 0.006), _v(b + o, y0 + 0.006), _v(b - o, y0 + 0.006), Vector3.UP, Color("4d483e"))
			a = b
			d = d.rotated(_rng.randf_range(-0.9, 0.9))
	const N := 72
	var inside := func(list: Array, az: float) -> bool:
		for e: Array in list:
			if absf(angle_difference(deg_to_rad(az), deg_to_rad(float(e[0])))) < deg_to_rad(float(e[1])):
				return true
		return false
	var marks: Array[float] = []
	for k in N + 1:
		marks.append(360.0 * k / N)
	for e: Array in gaps + niches:
		marks.append(fposmod(float(e[0]) - float(e[1]), 360.0))
		marks.append(fposmod(float(e[0]) + float(e[1]), 360.0))
	marks.sort()
	for k in marks.size() - 1:
		var a0 := marks[k]
		var a1 := marks[k + 1]
		var mid := (a0 + a1) * 0.5
		if a1 - a0 < 0.02:
			continue
		if inside.call(gaps, mid):
			continue
		var p := c + _az(a0) * r
		var q := c + _az(a1) * r
		var n := -_az(mid)
		if inside.call(niches, mid):
			_old_wall("concrete", p, q, y0, y0, y0 + 0.85, y0 + 0.85, n)
			_old_wall("concrete", p, q, y0 + 1.62, y0 + 1.62, top, top, n)
			var bp := p - n * 0.55
			var bq := q - n * 0.55
			_quad("concrete", _v(p, y0 + 0.85), _v(q, y0 + 0.85), _v(bq, y0 + 0.85), _v(bp, y0 + 0.85), Vector3.UP, Color("8b8678"))
			_quad("concrete", _v(p, y0 + 1.62), _v(q, y0 + 1.62), _v(bq, y0 + 1.62), _v(bp, y0 + 1.62), Vector3.DOWN, Color("3b3933"))
			_quad("concrete", _v(bp, y0 + 0.85), _v(bq, y0 + 0.85), _v(bq, y0 + 1.62), _v(bp, y0 + 1.62), _d3(n), Color("45433c"))
			for e: Array in [[a0, p, bp, 1.0], [a1, q, bq, -1.0]]:
				if not inside.call(niches, a0 - 0.5 if float(e[3]) > 0.0 else a1 + 0.5):
					_quad("concrete", _v(e[1], y0 + 0.85), _v(e[2], y0 + 0.85), _v(e[2], y0 + 1.62), _v(e[1], y0 + 1.62), _d3((q - p).normalized() * float(e[3])), Color("5d5a50"))
			_solid(_v(p, y0 + 0.85), _v(q, y0 + 0.85), _v(q, y0 + 1.62), _v(p, y0 + 1.62))
		else:
			_old_wall("concrete", p, q, y0, y0, top, top, n)
		# Gờ miệng hố: mòn sáng, mép trong hơi nhô.
		var lift := top + 0.10
		var pale := Color("c9c1ae").darkened(0.05 * _rng.randf())
		var pi := c + _az(a0) * (r - 0.05)
		var qi := c + _az(a1) * (r - 0.05)
		var po := c + _az(a0) * (r + 0.42)
		var qo := c + _az(a1) * (r + 0.42)
		_quad("concrete", _v(pi, lift), _v(qi, lift), _v(qo, lift - 0.03), _v(po, lift - 0.03), Vector3.UP, pale)
		_quad("concrete", _v(pi, top - 0.12), _v(qi, top - 0.12), _v(qi, lift), _v(pi, lift), _d3(n), pale.darkened(0.3))
		_quad("concrete", _v(po, top - 0.3), _v(qo, top - 0.3), _v(qo, lift - 0.03), _v(po, lift - 0.03), _d3(-n), pale.darkened(0.2))
		_solid(_v(pi, lift), _v(qi, lift), _v(qo, lift), _v(po, lift))
		_solid(_v(po, top - 0.3), _v(qo, top - 0.3), _v(qo, lift), _v(po, lift))
		_solid(_v(pi, top - 0.12), _v(qi, top - 0.12), _v(qi, lift), _v(pi, lift))


## Cửa hào trên thành hố: phương vị hai mép, đúng chỗ thành hào gặp vòng tròn.
func _gap(g: Dictionary, t: Dictionary) -> Array:
	var c := _g(g.c)
	var p := _g(t.p[0])
	var d := (_g(t.p[1]) - p).normalized()
	var az := []
	for s: float in [-1.0, 1.0]:
		var q := p + d.orthogonal() * s * float(t.w) * 0.5 - c
		var b := q.dot(d)
		q += d * (-b + sqrt(maxf(0.0, b * b - q.length_squared() + float(g.r) * float(g.r))))
		az.append(fposmod(rad_to_deg(atan2(q.x, -q.y)), 360.0))
	if angle_difference(deg_to_rad(az[0]), deg_to_rad(az[1])) < 0.0:
		az.reverse()
	var half := rad_to_deg(angle_difference(deg_to_rad(az[0]), deg_to_rad(az[1]))) * 0.5
	return [fposmod(az[0] + half, 360.0), half]


## Hào: hai thành, sàn dốc hoặc bậc. `from`: tâm và bán kính hố nối vào (thành hào bắt đầu từ mép hố).
func _trench(t: Dictionary, mat: String, tone: Color, from: Dictionary, skip_right := 999.0) -> void:
	var pts := PackedVector3Array()
	for k in t.p.size():
		pts.append(_v(_g(t.p[k]), float(t.floor[k])))
	var back := (pts[0] - pts[1]) * Vector3(1, 0, 1)
	pts.insert(0, pts[0] + back.normalized() * 1.4) # kéo vào lòng hố rồi cắt đúng tại thành hố
	var dense := PackedVector3Array([pts[0]])
	for k in pts.size() - 1:
		var n := maxi(1, ceili(pts[k].distance_to(pts[k + 1]) / 0.6))
		for i in range(1, n + 1):
			dense.append(pts[k].lerp(pts[k + 1], float(i) / n))
	var e := _edges(dense, float(t.w) * 0.5)
	var c := _g(from.c)
	var r := float(from.r)
	var run := 0.0
	for k in dense.size() - 1:
		var step := dense[k].distance_to(dense[k + 1])
		run += step
		for s in 2:
			var a: Vector3 = e[s][k]
			var b: Vector3 = e[s][k + 1]
			var pa := Vector2(a.x, a.z)
			var pb := Vector2(b.x, b.z)
			if pb.distance_to(c) < r:
				continue
			if pa.distance_to(c) < r:
				var x := Geometry2D.segment_intersects_circle(pa, pb, c, r)
				if x >= 0.0:
					pa = pa.lerp(pb, x)
					a.y = lerpf(a.y, b.y, x)
			var n := Vector2(dense[k].x - a.x, dense[k].z - a.z)
			n = (Vector2(dense[k + 1].x - b.x, dense[k + 1].z - b.z) + n).normalized()
			if s == 1 and run > skip_right:
				continue # phía này là vách nhà đá
			var ya := maxf(terrain.surface_at(pa.x - n.x * 0.35, pa.y - n.y * 0.35), a.y) + 0.12
			var yb := maxf(terrain.surface_at(pb.x - n.x * 0.35, pb.y - n.y * 0.35), b.y) + 0.12
			_old_wall(mat, pa, pb, a.y - 0.3, b.y - 0.3, ya, yb, n, tone)
			var oa := pa - n * 0.38
			var ob := pb - n * 0.38
			var cap := Color("b9b09c").darkened(0.2 * _rng.randf()) * tone.lerp(Color.WHITE, 0.6)
			_quad(mat, _v(pa, ya), _v(pb, yb), _v(ob, yb), _v(oa, ya), Vector3.UP, cap)
			_quad(mat, _v(oa, ya), _v(ob, yb), _v(ob, yb - 1.3), _v(oa, ya - 1.3), _d3(-n), cap.darkened(0.25))
			if k == dense.size() - 2: # đầu tường xây kín
				var f := (pb - pa).normalized()
				_quad(mat, _v(pb, b.y - 1.0), _v(ob, b.y - 1.0), _v(ob, yb), _v(pb, yb), _d3(f), cap.darkened(0.15))
				_quad(mat, _v(pb - f * 0.7, b.y - 1.0), _v(pb, b.y - 1.0), _v(pb, b.y), _v(pb - f * 0.7, b.y), _d3(n), cap.darkened(0.3))
			_solid(_v(pa, ya), _v(pb, yb), _v(ob, yb), _v(oa, ya))
			_solid(_v(oa, ya), _v(ob, yb), _v(ob, yb - 0.5), _v(oa, ya - 0.5))
	for k in range(1, pts.size() - 1):
		_ramp(pts[k], pts[k + 1], float(t.w) + 0.1, "flag", Color("8a8171"))
	# Mép sàn cuối hào chôn xuống đất.
	var last := pts[pts.size() - 1]
	var fw := (Vector2(last.x, last.z) - Vector2(pts[pts.size() - 2].x, pts[pts.size() - 2].z)).normalized()
	var so := _d3(fw.orthogonal()) * (float(t.w) * 0.5 + 0.05)
	_quad("flag", last - so + Vector3.DOWN * 0.8, last + so + Vector3.DOWN * 0.8, last + so, last - so, _d3(fw), Color("6f6759"))


## Mặt dốc hoặc bậc thang thẳng từ a tới b.
func _ramp(a: Vector3, b: Vector3, w: float, mat: String, col: Color) -> void:
	var run := Vector2(b.x - a.x, b.z - a.z)
	var rise := b.y - a.y
	var o2 := run.normalized().orthogonal() * w * 0.5
	var o := Vector3(o2.x, 0, o2.y)
	if absf(rise) / run.length() < 0.16:
		_quad(mat, a - o, a + o, b + o, b - o, (Vector3.UP - _d3(run.normalized()) * rise / run.length()).normalized(), col)
		_solid(a - o, a + o, b + o, b - o)
		return
	var n := ceili(absf(rise) / 0.19)
	var f := _d3(run.normalized())
	for k in n:
		var p := a.lerp(b, float(k) / n)
		var q := a.lerp(b, float(k + 1) / n)
		var y := q.y if rise > 0.0 else p.y
		var lo := p.y if rise > 0.0 else q.y
		var tone := col.darkened(0.16 * _rng.randf())
		p.y = y
		q.y = y
		_quad(mat, p - o, p + o, q + o, q - o, Vector3.UP, tone)
		_solid(p - o, p + o, q + o, q - o)
		var face := p if rise > 0.0 else q
		_quad(mat, face - o - Vector3.UP * (y - lo), face + o - Vector3.UP * (y - lo), face + o, face - o, -f if rise > 0.0 else f, tone.darkened(0.35))
		_solid(face - o - Vector3.UP * (y - lo), face + o - Vector3.UP * (y - lo), face + o, face - o)
		for s: float in [-1.0, 1.0]: # má bậc chôn vào đất
			_quad(mat, p + o * s, q + o * s, q + o * s + Vector3.DOWN * 1.4, p + o * s + Vector3.DOWN * 1.4, o.normalized() * s, tone.darkened(0.3))


## Hàng đinh tán quanh trống.
func _rivets(c: Vector3, r: float, y: float, n: int, size: float, col: Color) -> void:
	for k in n:
		var u := Vector2.from_angle(TAU * k / n)
		var t := Transform3D(Basis(Vector3.UP, atan2(u.x, u.y)), c + Vector3(u.x * r, y, u.y * r))
		_cube("rust", t, Vector3(size, size, size * 0.8), col)


## Nòng pháo rỗng, miệng sứt mẻ. o = tâm trục quay, f = hướng nòng.
func _barrel(o: Vector3, f: Vector3, prof: Array, col: Color, bore: float) -> void:
	_tube("rust", o, o + f, prof, col, 20, 0.12)
	var tip: float = prof[-1][0]
	var r1: float = prof[-1][1]
	var x := f.cross(Vector3.UP).normalized()
	var u := x.cross(f)
	for k in 20:
		var a := TAU * k / 20.0
		var b := TAU * (k + 1) / 20.0
		var da := x * cos(a) + u * sin(a)
		var db := x * cos(b) + u * sin(b)
		var ja := 0.05 * absf(sin(k * 2.7)) + 0.02
		var jb := 0.05 * absf(sin(((k + 1) % 20) * 2.7)) + 0.02
		var e := o + f * tip
		_quad("rust", e + da * r1, e + db * r1, e + db * r1 * 0.97 + f * jb, e + da * r1 * 0.97 + f * ja, (da + db).normalized(), col.darkened(0.1))
		_quad("rust", e + da * r1 * 0.97 + f * ja, e + db * r1 * 0.97 + f * jb, e + db * bore, e + da * bore, f, col.darkened(0.35))
		_quad("rust", e + da * bore, e + db * bore, e + db * bore - f * 0.9, e + da * bore - f * 0.9, -(da + db).normalized(), Color("17120f"))
		_tri("rust", e - f * 0.9, e + da * bore - f * 0.9, e + db * bore - f * 0.9, f, Color("0d0a08"))


## Lỗ bầu dục tối trên mặt phẳng khung t (XZ), có gờ.
func _oval(t: Transform3D, a: float, b: float, col: Color) -> void:
	const N := 14
	for k in N:
		var u := Vector2.from_angle(TAU * k / N)
		var v := Vector2.from_angle(TAU * (k + 1) / N)
		_tri("rust", t * Vector3(0, 0.004, 0), t * Vector3(u.x * a, 0.004, u.y * b), t * Vector3(v.x * a, 0.004, v.y * b), t.basis.y, Color("100d0a"))
		_quad("rust", t * Vector3(u.x * a, 0.008, u.y * b), t * Vector3(v.x * a, 0.008, v.y * b), t * Vector3(v.x * a * 1.2, 0.003, v.y * b * 1.2), t * Vector3(u.x * a * 1.2, 0.003, u.y * b * 1.2), t.basis.y, col)


## Bản xuất nòng + khóa nòng theo khung nghiêng: X = ngang phải, Y = lên, Z = -hướng nòng.
func _gun_frame(c: Vector2, y: float, az: float, elev: float) -> Transform3D:
	var h := _d3(_az(az))
	var f := (h * cos(elev) + Vector3.UP * sin(elev)).normalized()
	var x := h.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, x.cross(f), -f), _v(c, y))


func _gun_pit_1() -> void:
	var g: Dictionary = fort.gun1
	var c := _g(g.c)
	var y0 := float(g.floor)
	var t1 := _trench_of("g1-bac")
	var gap := _gap(g, t1)
	_pit(g, [gap], [[285.0, 7.6]])
	_trench(t1, "concrete", Color(0.92, 0.9, 0.86), g)
	var az := float(g.az)
	var h := _d3(_az(az)) # hướng nòng trên mặt bằng
	var x := h.cross(Vector3.UP).normalized() # bên phải
	var o := _v(c, y0)
	# Vành bê tông và trống tán đinh.
	_tube("concrete", o, o + Vector3.UP, [[0.0, 1.62], [0.10, 1.5], [0.12, 1.2], [0.12, 0.0]], Color("a8a08f"), 32)
	_tube("rust", o, o + Vector3.UP, [[0.08, 1.2], [0.14, 1.2], [0.14, 1.12], [0.72, 1.12], [0.72, 1.17], [0.80, 1.17], [0.80, 1.06]], Color("71483a"), 40, 0.1)
	_disc_at("concrete", c, 1.08, y0 + 0.79, Color("9c9384"), false, 36)
	_rivets(o, 1.125, 0.24, 30, 0.045, IRON)
	_rivets(o, 1.125, 0.62, 30, 0.045, IRON)
	for k in 5: # mảng sơn xanh còn sót
		var a := _rng.randf() * TAU
		_cube("rust", Transform3D(Basis(Vector3.UP, a), o + Vector3(sin(a) * 1.10, 0.42, cos(a) * 1.10)), Vector3(0.38, 0.24, 0.05), OLIVE.darkened(0.15))
	for k in 24:
		var a := TAU * k / 24.0
		var b := TAU * (k + 1) / 24.0
		_solid(o + Vector3(cos(a), 0, sin(a)) * 1.17, o + Vector3(cos(b), 0, sin(b)) * 1.17, o + Vector3(cos(b) * 1.17, 0.8, sin(b) * 1.17), o + Vector3(cos(a) * 1.17, 0.8, sin(a) * 1.17))
	_disc_at("concrete", c, 1.17, y0 + 0.8, Color("9c9384"), true, 24)
	# Hai má giá pháo: tấm thép cong cao, gân và bu lông.
	var elev := deg_to_rad(27.0)
	var ty := y0 + 1.86
	var gf := _gun_frame(c, ty, az, elev)
	for s: float in [-1.0, 1.0]:
		var pt := Transform3D(Basis(-h, Vector3.UP, x * s), o + x * s * 0.42)
		if (pt.basis.x.cross(pt.basis.y)).dot(pt.basis.z) < 0.0:
			pt.basis.z = -pt.basis.z
		_plate("rust", pt, PackedVector2Array([Vector2(-0.95, 0.8), Vector2(0.62, 0.8), Vector2(0.72, 1.1), Vector2(0.60, 1.75), Vector2(0.32, 2.05), Vector2(-0.05, 2.28), Vector2(-0.42, 2.34), Vector2(-0.62, 2.12), Vector2(-0.86, 1.3)]), 0.05, OLIVE.lerp(RUST, 0.45))
		_plate("rust", Transform3D(pt.basis, o + x * s * 0.47), PackedVector2Array([Vector2(0.10, 1.0), Vector2(0.55, 1.0), Vector2(0.46, 1.70), Vector2(0.18, 1.86)]), 0.04, OLIVE.darkened(0.1))
		for q: Array in [[-0.8, 0.95], [-0.5, 0.95], [-0.2, 0.95], [0.45, 0.92], [0.5, 1.6], [-0.05, 2.12], [-0.45, 2.2], [-0.7, 1.7]]:
			_cube("rust", Transform3D(pt.basis, pt * Vector3(q[0], q[1], 0.0) + x * s * 0.04), Vector3(0.05, 0.05, 0.03), IRON)
		_tube("rust", o + x * s * 0.36 + Vector3.UP * 1.86, o + x * s * 0.62 + Vector3.UP * 1.86, [[0.0, 0.17], [0.20, 0.17], [0.20, 0.11], [0.26, 0.10], [0.26, 0.0]], RUST, 14) # ngõng trục
	# Tay quay, bánh răng tầm hướng bên phải.
	var wheel := o + x * 0.70 + Vector3.UP * 1.45 - h * 0.45
	for k in 16:
		var a := TAU * k / 16.0
		var b := TAU * (k + 1) / 16.0
		_tube("rust", wheel + (h * cos(a) + Vector3.UP * sin(a)) * 0.19, wheel + (h * cos(b) + Vector3.UP * sin(b)) * 0.19, [[0.0, 0.014], [0.076, 0.014]], IRON, 5)
	for a: float in [0.0, 2.09, 4.19]:
		_tube("rust", wheel, wheel + h * cos(a) + Vector3.UP * sin(a), [[0.0, 0.013], [0.19, 0.013]], IRON, 5)
	_tube("rust", wheel, wheel - x, [[0.0, 0.03], [0.30, 0.03]], IRON, 8)
	# Nòng và máng giật (khung nghiêng).
	var f := -gf.basis.z
	var up := gf.basis.y
	_barrel(gf.origin + f * 1.05, f, [[0.0, 0.225], [0.10, 0.225], [0.10, 0.205], [1.5, 0.185], [1.5, 0.178], [3.35, 0.142], [3.35, 0.15], [3.52, 0.15]], Color("6b594f"), 0.069)
	_cube("rust", gf * Transform3D(Basis(), Vector3(0, 0.05, 0.05)), Vector3(0.44, 0.40, 2.3), OLIVE.lerp(RUST, 0.35)) # hộp máng
	_tube("rust", gf * Vector3(0, 0.16, 1.2), gf * Vector3(0, 0.16, -1.08), [[0.0, 0.235], [2.28, 0.235]], RUST.lightened(0.08), 18, 0.1) # ống bọc nòng
	for k in 6: # gân ngang ôm ống
		var z := 1.05 - 0.40 * k
		_tube("rust", gf * Vector3(0, 0.16, z), gf * Vector3(0, 0.16, z - 0.07), [[0.0, 0.225], [0.0, 0.262], [0.07, 0.262], [0.07, 0.225]], RUST.darkened(0.12), 18)
		for s: float in [-1.0, 1.0]:
			_cube("rust", gf * Transform3D(Basis(), Vector3(0.245 * s, 0.10, z - 0.035)), Vector3(0.05, 0.16, 0.12), OLIVE)
	_cube("rust", gf * Transform3D(Basis(), Vector3(0, 0.40, 0.15)), Vector3(0.20, 0.05, 1.7), RUST.darkened(0.05)) # nẹp lưng
	for k in 9:
		for s: float in [-1.0, 1.0]:
			_cube("rust", gf * Transform3D(Basis(), Vector3(0.08 * s, 0.435, 0.92 - 0.19 * k)), Vector3(0.028, 0.025, 0.028), IRON)
	_cube("rust", gf * Transform3D(Basis(), Vector3(0, 0.20, -1.05)), Vector3(0.62, 0.56, 0.13), OLIVE.lerp(RUST, 0.6)) # cổ trước có tai
	for s: float in [-1.0, 1.0]:
		_cube("rust", gf * Transform3D(Basis(), Vector3(0.24 * s, 0.50, -1.02)), Vector3(0.13, 0.09, 0.22), RUST)
		_tube("rust", gf * Vector3(0.24 * s, 0.50, -0.88), gf * Vector3(0.24 * s, 0.50, -1.18), [[0.0, 0.035], [0.30, 0.035], [0.30, 0.0]], IRON, 8)
		# Lò xo đẩy lùi dưới bụng máng.
		var sa := gf * Vector3(0.20 * s, -0.24, 1.40)
		var prof := []
		for k in 24:
			prof.append([0.052 * k, 0.060])
			prof.append([0.052 * k + 0.018, 0.085])
			prof.append([0.052 * k + 0.036, 0.060])
		_tube("rust", sa, sa + f, prof, Color("5e4c3f"), 10)
		_tube("rust", sa - f * 0.25, sa + f, [[0.0, 0.0], [0.0, 0.035], [1.7, 0.035]], IRON, 8)
		_cube("rust", gf * Transform3D(Basis(), Vector3(0.20 * s, -0.18, 0.10)), Vector3(0.18, 0.26, 0.12), OLIVE.darkened(0.2))
	# Khóa nòng hình hộp, bốn lỗ bầu dục trên lưng.
	var bz := 1.62
	_cube("rust", gf * Transform3D(Basis(), Vector3(0, 0.10, bz)), Vector3(0.60, 0.56, 0.86), OLIVE.lerp(RUST, 0.25))
	_cube("rust", gf * Transform3D(Basis(), Vector3(0, 0.385, bz + 0.02)), Vector3(0.66, 0.03, 0.90), Color("6e5947"))
	var tp := gf * Transform3D(Basis(), Vector3(0, 0.402, bz))
	for q: Array in [[-0.13, 0.27, 0.10, 0.065], [0.10, 0.10, 0.12, 0.08], [-0.13, -0.07, 0.12, 0.08], [0.10, -0.26, 0.10, 0.065]]:
		_oval(tp * Transform3D(Basis(), Vector3(q[0], 0, q[1])), q[2], q[3], Color("8a7058"))
	for s: float in [-1.0, 1.0]:
		for k in 5:
			_cube("rust", tp * Transform3D(Basis(), Vector3(0.29 * s, 0.006, -0.36 + 0.18 * k)), Vector3(0.03, 0.02, 0.03), IRON)
	var be := gf * Vector3(0, 0.12, bz + 0.43)
	_tube("rust", be, be - f, [[0.0, 0.17], [0.05, 0.17], [0.05, 0.12], [0.02, 0.10], [-0.25, 0.09], [-0.25, 0.0]], Color("3a2f27"), 14) # lỗ nạp đạn
	_tube("rust", gf * Vector3(0.16, -0.10, bz + 0.40), gf * Vector3(0.16, -0.10, bz + 0.62), [[0.0, 0.055], [0.14, 0.055], [0.14, 0.035], [0.22, 0.03], [0.22, 0.0]], IRON, 10)
	_tube("rust", gf * Vector3(-0.10, -0.14, bz + 0.40), gf * Vector3(-0.10, -0.14, bz + 0.55), [[0.0, 0.045], [0.15, 0.04], [0.15, 0.0]], IRON, 10)
	# Hai dầm chéo và sàn nạp đạn phía sau.
	for s: float in [-1.0, 1.0]:
		_bar("rust", o - h * 0.75 + x * s * 0.42 + Vector3.UP * 0.55, o - h * 2.55 + x * s * 0.62 + Vector3.UP * 0.02, 0.09, 0.17, RUST.lerp(OLIVE, 0.4))
		_cube("rust", Transform3D(Basis(x, Vector3.UP, h), o - h * 1.25 + x * s * 0.52 + Vector3.UP * 0.62), Vector3(0.12, 0.42, 0.30), OLIVE.darkened(0.1))
	_cube("rust", Transform3D(Basis(x, Vector3.UP, h), o - h * 2.45 + Vector3.UP * 0.05), Vector3(1.35, 0.07, 1.0), Color("7a5a49"), true)
	for k in 9:
		_cube("rust", Transform3D(Basis(x, Vector3.UP, h), o - h * (2.0 + 0.11 * k) + Vector3.UP * 0.092), Vector3(1.3, 0.012, 0.02), IRON)
	# Va chạm khối pháo.
	for z: Array in [[2.05, 0.55], [1.0, 0.4], [0.0, 0.4], [-1.0, 0.3], [-3.2, 0.2]]:
		_cube_hit(gf * Transform3D(Basis(), Vector3(0, 0.05, float(z[0]))), Vector3(float(z[1]), 0.5, 1.05))
	# Hốc đạn, biển gỗ, biển đá, thang thép.
	var nd := _az(285.0)
	for k in 3:
		_ammo_box(c + nd * (float(g.r) + 0.27) + nd.orthogonal() * 0.0, nd.orthogonal(), y0 + 0.86 + 0.23 * k)
	_wood_sign(c + _az(322.0) * (float(g.r) - 0.05), y0 + 1.45, -_az(322.0), 0.95, 0.42, ["KHẨU PHÁO SỐ 1", "Cannon No.1"])
	_block("concrete", c + _az(float(gap[0]) + 21.0) * (float(g.r) - 0.22), _az(float(gap[0]) + 21.0).orthogonal(), 1.35, 0.40, y0, float(g.rim) + 0.05, Color("9b958a"), true)
	_black_plaque(_v(c + _az(float(gap[0]) + 21.0) * (float(g.r) - 0.45), y0 + 1.35), -_az(float(gap[0]) + 21.0), 0.95, 1.2, _gun_text(1))
	_ladder(c, float(g.r), 152.0, y0, float(g.rim))
	# Vành đất nện quanh miệng hố và lối đất ra khỏi hào.
	for half in 2:
		var band := PackedVector2Array()
		for k in 19:
			band.append(c + _az(180.0 * half + 10.0 * k) * (8.1 + 0.35 * sin(k * 1.7 + half)))
		for k in range(18, -1, -1):
			band.append(c + _az(180.0 * half + 10.0 * k) * (float(g.r) + 0.35))
		var parts: Array[PackedVector2Array] = [band]
		for hole in fort.holes:
			var cut := _game_ring(hole)
			if cut[0].distance_to(c) > 16.0:
				continue
			var next: Array[PackedVector2Array] = []
			for q in parts:
				next.append_array(Geometry2D.clip_polygons(q, cut))
			parts = next
		for q in parts:
			_flat("earth", q, float(g.rim) + 0.035, Color("76634e"))
	for r in fort.roads:
		if r.own and r.id != "fort/ho-1":
			var line := PackedVector3Array()
			for q in r.profile:
				line.append(Vector3(q[0], float(q[2]) + 0.04, -float(q[1])))
			var e := _edges(line, float(r.width) * 0.5)
			for k in line.size() - 1:
				_quad("earth", e[0][k], e[1][k], e[1][k + 1], e[0][k + 1], Vector3.UP, Color("76634e"))
				_solid(e[0][k], e[1][k], e[1][k + 1], e[0][k + 1])
	# Quanh miệng hố: biển chỉ đường, chum sành, đá lát.
	var sp := c + _az(205.0) * 9.6
	_arrow_sign(sp, float(g.rim), Vector2(0.2, -1).normalized(), "Đài quan sát phía Tây", "The West Observatory")
	_tube("trim", _v(sp + Vector2(-1.1, -0.4), float(g.rim) - 0.03), _v(sp + Vector2(-1.1, -0.4), float(g.rim) + 1.0), [[0.0, 0.0], [0.0, 0.17], [0.25, 0.26], [0.45, 0.27], [0.62, 0.20], [0.66, 0.22], [0.68, 0.18], [0.45, 0.0]], Color("4e4038"), 16)


func _cube_hit(t: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var v := func(a: float, b: float, c: float) -> Vector3: return t * Vector3(h.x * a, h.y * b, h.z * c)
	_solid(v.call(-1, -1, -1), v.call(-1, 1, -1), v.call(-1, 1, 1), v.call(-1, -1, 1))
	_solid(v.call(1, -1, -1), v.call(1, 1, -1), v.call(1, 1, 1), v.call(1, -1, 1))
	_solid(v.call(-1, 1, -1), v.call(1, 1, -1), v.call(1, 1, 1), v.call(-1, 1, 1))
	_solid(v.call(-1, -1, 1), v.call(1, -1, 1), v.call(1, 1, 1), v.call(-1, 1, 1))
	_solid(v.call(-1, -1, -1), v.call(1, -1, -1), v.call(1, 1, -1), v.call(-1, 1, -1))


func _gun_text(k: int) -> Array:
	return [["KHẨU PHÁO SỐ %d" % k, 1.5], ["CANNON No.%d" % k, 1.2], ["PHÁO ĐỐI HẢI", 1.1], ["- Sản xuất năm 1910 tại Pháp", 0.8], ["- Cỡ nòng: 138 mm", 0.8], ["- Tầm bắn khoảng 40 km", 0.8], ["", 0.3],
		["THE ANTIWARSHIP CANNON", 1.0], ["Barrel 138 mm", 0.75], ["Controlled by maneuvering device", 0.75], ["Maximum range of 40 km", 0.75], ["Made in France", 0.75]]


## Thang thép xanh sẫm tay vịn cong tựa thành hố; leo được bằng mặt dốc va chạm.
func _ladder(c: Vector2, r: float, az: float, y0: float, top: float) -> void:
	var d := _az(az)
	var o := d.orthogonal()
	var foot := c + d * (r - 1.15)
	var head := c + d * (r + 0.05)
	for s: float in [-0.34, 0.34]:
		var a := _v(foot + o * s, y0)
		var b := _v(head + o * s, top + 0.12)
		_tube("steel", a, b, [[0.0, 0.026], [a.distance_to(b), 0.026]], Color("2b4438"), 6)
		var rail := [a + Vector3.UP * 0.75, a.lerp(b, 0.5) + Vector3.UP * 0.95, b + Vector3.UP * 0.95, b + _d3(d) * 0.5 + Vector3.UP * 0.80, b + _d3(d) * 0.75 + Vector3.UP * 0.2, b + _d3(d) * 0.75]
		for k in rail.size() - 1:
			_tube("steel", rail[k], rail[k + 1], [[0.0, 0.02], [Vector3(rail[k]).distance_to(rail[k + 1]), 0.02]], Color("2b4438"), 6)
	for k in 9:
		var p := _v(foot, y0).lerp(_v(head, top + 0.12), (k + 0.6) / 9.3)
		_bar("steel", p - _d3(o) * 0.34, p + _d3(o) * 0.34, 0.14, 0.03, Color("3b5347"))
	# Người chơi đi bộ lên theo các bậc rộng hơn (khung va chạm).
	var n := 10
	for k in n:
		var p := foot.lerp(head + d * 0.1, float(k) / n)
		var q := foot.lerp(head + d * 0.1, float(k + 1) / n)
		var y := lerpf(y0, top + 0.12, float(k + 1) / n)
		_solid(_v(p - o * 0.4, y), _v(p + o * 0.4, y), _v(q + o * 0.4, y), _v(q - o * 0.4, y))
		_solid(_v(p - o * 0.4, y - 0.26), _v(p + o * 0.4, y - 0.26), _v(p + o * 0.4, y), _v(p - o * 0.4, y))


## Cọc gỗ mang tấm biển mũi tên.
func _arrow_sign(p: Vector2, y: float, out: Vector2, line1: String, line2: String) -> void:
	_post(p, y - 0.2, y + 1.55, 0.09, Color("8d7357"))
	var d := out.orthogonal()
	var t := Transform3D(Basis(_d3(d), Vector3.UP, _d3(d).cross(Vector3.UP)), _v(p + out * 0.06, y + 1.28))
	_plate("wood", t, PackedVector2Array([Vector2(-0.46, -0.15), Vector2(0.36, -0.15), Vector2(0.50, 0.0), Vector2(0.36, 0.15), Vector2(-0.46, 0.15), Vector2(-0.40, 0.0)]), 0.04, Color("a4552f"))
	_label(line1, _v(p + out * 0.085, y + 1.33), _d3(out), 0.085, 0.72, Color("f5e4b8"), 30.0, 4)
	_label(line2, _v(p + out * 0.085, y + 1.21), _d3(out), 0.065, 0.66, Color("f5e4b8"), 30.0)


func _gun_pit_2() -> void:
	var g: Dictionary = fort.gun2
	var c := _g(g.c)
	var y0 := float(g.floor)
	var ta := _trench_of("g2-bac")
	var tb := _trench_of("g2-dong")
	var tc := _trench_of("g2-nam")
	var ga := _gap(g, ta)
	var gb := _gap(g, tb)
	var gc := _gap(g, tc)
	_pit(g, [ga, gb, gc], [[float(gc[0]) - 21.0, 7.6]])
	_trench(ta, "concrete", Color(0.85, 0.84, 0.8), g)
	_trench(tb, "rubble", Color(0.72, 0.68, 0.66), g)
	_trench(tc, "rubble", Color(0.95, 0.92, 0.86), g)
	# Hầm trực chiến: đoạn đầu hào bắc có mái bê tông dày và hốc ngồi.
	var p0 := _g(ta.p[0])
	var p1 := _g(ta.p[1])
	var d := (p1 - p0).normalized()
	var mid := (p0 + p1) * 0.5 + d * 0.3
	_block("concrete", mid, d, 3.7, float(ta.w) + 0.9, y0 + 2.12, y0 + 2.42, Color("8f8a7d"), true)
	_quad("concrete", _v(mid - d * 1.85 - d.orthogonal() * 0.76, y0 + 2.12), _v(mid + d * 1.85 - d.orthogonal() * 0.76, y0 + 2.12), _v(mid + d * 1.85 + d.orthogonal() * 0.76, y0 + 2.12), _v(mid - d * 1.85 + d.orthogonal() * 0.76, y0 + 2.12), Vector3.DOWN, Color("4b4840"))
	for k in 2:
		_ammo_box(mid + d.orthogonal() * 0.56 + d * (0.5 - k), d, y0 - 0.05)
		_ammo_box(mid + d.orthogonal() * 0.56 + d * (0.5 - k), d, y0 + 0.18)
	var sa := float(ga[0]) - 17.0
	var sn := -_az(sa)
	var st := Transform3D(Basis(_d3(-sn.orthogonal()), Vector3.UP, _d3(-sn.orthogonal()).cross(Vector3.UP)), _v(c + _az(sa) * (float(g.r) - 0.06), y0 + 1.55))
	_plate("concrete", st, PackedVector2Array([Vector2(-0.62, -0.26), Vector2(-0.2, -0.33), Vector2(0.35, -0.30), Vector2(0.62, -0.18), Vector2(0.58, 0.24), Vector2(0.1, 0.30), Vector2(-0.55, 0.28), Vector2(-0.66, 0.05)]), 0.10, Color("c9c0a4"))
	_label("Hầm Trực Chiến", _v(c + _az(sa) * (float(g.r) - 0.13), y0 + 1.65), _d3(sn), 0.15, 1.05, Color("26241e"), 50.0, 5)
	_label("On-standby bunker", _v(c + _az(sa) * (float(g.r) - 0.13), y0 + 1.45), _d3(sn), 0.12, 1.05, Color("26241e"), 50.0, 3)
	var pa := (float(ga[0]) + float(gb[0])) * 0.5 if float(gb[0]) > float(ga[0]) else (float(ga[0]) - 360.0 + float(gb[0])) * 0.5
	_black_plaque(_v(c + _az(pa) * (float(g.r) - 0.09), y0 + 1.42), -_az(pa), 0.95, 1.2, _gun_text(2))
	# Bệ bê tông thô, vành bu lông, vành răng.
	var o := _v(c, y0)
	var rust := Color("4f3b32")
	_tube("concrete", o, o + Vector3.UP, [[0.0, 1.55], [0.18, 1.47], [0.42, 1.36], [0.42, 0.0]], Color("a29a88"), 18, 0.15)
	_tube("rust", o, o + Vector3.UP, [[0.40, 1.24], [0.52, 1.24], [0.52, 1.10], [0.60, 1.10], [0.60, 1.18], [0.70, 1.18], [0.70, 1.02], [0.98, 1.02], [0.98, 0.94], [0.90, 0.94], [0.72, 0.0]], rust, 40, 0.14)
	_rivets(o, 1.17, 0.53, 30, 0.05, Color("3b2a23"))
	for k in 64:
		var u := Vector2.from_angle(TAU * k / 64.0)
		_cube("rust", Transform3D(Basis(Vector3.UP, atan2(u.x, u.y)), o + Vector3(u.x * 1.13, 0.65, u.y * 1.13)), Vector3(0.05, 0.10, 0.08), Color("452f27"))
	_rivets(o, 1.02, 0.84, 24, 0.04, Color("3b2a23"))
	for k in 20:
		var a := TAU * k / 20.0
		var b := TAU * (k + 1) / 20.0
		_solid(o + Vector3(cos(a), 0, sin(a)) * 1.4, o + Vector3(cos(b), 0, sin(b)) * 1.4, o + Vector3(cos(b) * 1.2, 1.0, sin(b) * 1.2), o + Vector3(cos(a) * 1.2, 1.0, sin(a) * 1.2))
	_disc_at("rust", c, 1.0, y0 + 0.78, Color("3f2d25"), true, 24)
	# Má tam giác thấp, thanh giằng, bu lông.
	var az := float(g.az)
	var h := _d3(_az(az))
	var x := h.cross(Vector3.UP).normalized()
	for s: float in [-1.0, 1.0]:
		var b := Basis(h, Vector3.UP, h.cross(Vector3.UP))
		_plate("rust", Transform3D(b, o + x * s * 0.46), PackedVector2Array([Vector2(-0.85, 0.78), Vector2(0.80, 0.78), Vector2(0.72, 1.30), Vector2(0.45, 1.50), Vector2(-0.25, 1.42), Vector2(-0.62, 1.10)]), 0.05, rust.lightened(0.05))
		_plate("rust", Transform3D(b, o + x * s * 0.53), PackedVector2Array([Vector2(-0.45, 0.80), Vector2(0.55, 0.80), Vector2(0.42, 1.26), Vector2(-0.12, 1.22)]), 0.04, rust.darkened(0.1))
		for q: Array in [[-0.6, 0.88], [-0.3, 0.90], [0.0, 1.32], [0.35, 1.38], [0.62, 1.2], [0.6, 0.9], [0.1, 0.95]]:
			_cube("rust", Transform3D(b, o + x * s * 0.57 + h * float(q[0]) + Vector3.UP * float(q[1])), Vector3(0.055, 0.055, 0.04), Color("36261f"))
		_tube("rust", o + x * s * 0.66 + Vector3.UP * 0.80, o + x * s * 0.66 + Vector3.UP * 1.10, [[0.0, 0.03], [0.22, 0.03], [0.22, 0.045], [0.27, 0.045], [0.27, 0.0]], Color("3b2a23"), 6)
	for e: Array in [[0.55, 1.22, 0.10], [-0.35, 1.0, 0.14], [0.1, 0.92, 0.18]]:
		_cube("rust", Transform3D(Basis(x, Vector3.UP, h), o + h * float(e[0]) + Vector3.UP * float(e[1])), Vector3(0.9, float(e[2]), 0.10), rust.darkened(0.15))
	# Nòng trơ gác trên giá, khóa nòng gục xuống sàn.
	var elev := deg_to_rad(24.0)
	var gf := _gun_frame(c, y0 + 1.42, az, elev)
	var f := -gf.basis.z
	var tube_col := Color("56443b")
	_barrel(gf.origin - f * 2.15 + gf.basis.y * 0.12, f, [[0.0, 0.0], [0.0, 0.25], [1.5, 0.25], [1.5, 0.265], [1.62, 0.265], [1.62, 0.235], [3.1, 0.215], [3.1, 0.235], [3.2, 0.235], [3.2, 0.21], [5.0, 0.175], [5.0, 0.19], [5.07, 0.19], [5.07, 0.175], [5.95, 0.168]], tube_col, 0.075)
	for q: Array in [[0.9, 1.25], [1.35, 1.75], [2.1, 1.45]]: # vết thủng, lỗ gá trên thân nòng
		var rr := lerpf(0.262, 0.215, clampf(float(q[0]) / 3.0, 0.0, 1.0))
		var dir := gf.basis.x * cos(float(q[1])) + gf.basis.y * sin(float(q[1]))
		_oval(Transform3D(Basis(dir.cross(f).normalized(), dir, f), gf.origin + f * (float(q[0]) - 0.6) + gf.basis.y * 0.12 + dir * rr), 0.05, 0.075, tube_col.darkened(0.2))
	_cube("rust", gf * Transform3D(Basis(), Vector3(0.0, 0.36, -0.15)), Vector3(0.16, 0.10, 0.60), rust) # gá trên lưng nòng
	_tube("rust", gf * Vector3(0.12, 0.42, 0.15), gf * Vector3(0.12, 0.42, -0.45), [[0.0, 0.0], [0.0, 0.05], [0.6, 0.05], [0.6, 0.0]], rust.lightened(0.06), 10)
	var bb := gf * Transform3D(Basis(Vector3.FORWARD, 0.10), Vector3(0.0, 0.05, 2.35))
	_cube("rust", bb, Vector3(0.66, 0.60, 0.78), rust.lightened(0.04))
	for q: Array in [[-0.14, 0.2, 0.10, 0.07], [0.12, 0.04, 0.11, 0.08], [-0.12, -0.16, 0.10, 0.07]]:
		_oval(bb * Transform3D(Basis(), Vector3(q[0], 0.302, q[1])), q[2], q[3], rust)
	for q: Array in [[0.0, 0.0, 0.13, 0.16], [0.2, 0.2, 0.05, 0.05], [-0.2, 0.2, 0.05, 0.05]]:
		_oval(bb * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(q[0], q[1], 0.392)), q[2], q[3], rust)
	for z: Array in [[2.3, 0.6], [1.2, 0.45], [-1.2, 0.4], [-3.0, 0.35]]:
		_cube_hit(gf * Transform3D(Basis(), Vector3(0, 0.1, float(z[0]))), Vector3(float(z[1]), 0.5, 1.1))
	# Hốc đạn cạnh hào nam: hòm gỗ xanh xếp chồng.
	var na := float(gc[0]) - 21.0
	var nd := _az(na)
	for k in 3:
		for s: float in [-0.33, 0.33]:
			_ammo_box(c + nd * (float(g.r) + 0.28) + nd.orthogonal() * s, nd.orthogonal(), y0 + 0.86 + 0.23 * k)
	_tank_house()


## Nhà đá có mái bê tông mang bồn nước, cửa gỗ nâu đỏ nhìn ra hào đông.
func _tank_house() -> void:
	var t: Dictionary = fort.tank
	_o = _g(t.c)
	_u = _g(t.u).normalized()
	_n = _u.orthogonal()
	if _n.x > 0.0:
		_n = -_n # n hướng về phía tây (hào)
	var y := float(t.y) - 0.4
	var hl := float(t.l) * 0.5
	var hw := float(t.w) * 0.5
	var top := float(t.y) + 2.75
	var col := Color("7d7078")
	_box("rubble", -hl, hl, -hw, hw, y, top, col, true)
	_box("cast", -hl - 0.18, hl + 0.18, -hw - 0.18, hw + 0.18, top, top + 0.22, Color("a7a294"), true, true)
	for s: float in [1.2, 3.6]:
		_panel("trim", _p(s - 0.55, hw + 0.02), _p(s + 0.55, hw + 0.02), y + 0.55, y + 2.6, _n, MAROON)
		for k in 6:
			_panel("trim", _p(s - 0.5 + 0.18 * k, hw + 0.03), _p(s - 0.36 + 0.18 * k, hw + 0.03), y + 0.62, y + 2.52, _n, MAROON.lightened(0.05 + 0.04 * (k % 2)))
	# Bồn nhựa trắng trong khung thép và bồn thép nằm ngang.
	var b := _p(-3.6, 0.2)
	var yb := top + 0.22
	_block("wall", b, _u, 1.02, 0.98, yb + 0.16, yb + 1.12, Color("e4e6e2"), true)
	_block("rust", b, _u, 1.12, 1.08, yb, yb + 0.12, Color("6b6e70"))
	for k in 7:
		for w: float in [-0.53, 0.53]:
			_post(b + _u * (-0.54 + 0.18 * k) + _n * w, yb + 0.1, yb + 1.18, 0.022, Color("a9adad"), "steel")
			_post(b + _u * w * 1.02 + _n * (-0.52 + 0.173 * k), yb + 0.1, yb + 1.18, 0.022, Color("a9adad"), "steel")
	for k in 5:
		for w: float in [-0.53, 0.53]:
			_bar("steel", _v(b - _u * 0.55 + _n * w, yb + 0.16 + 0.24 * k), _v(b + _u * 0.55 + _n * w, yb + 0.16 + 0.24 * k), 0.022, 0.022, Color("a9adad"))
			_bar("steel", _v(b + _u * w * 1.02 - _n * 0.53, yb + 0.16 + 0.24 * k), _v(b + _u * w * 1.02 + _n * 0.53, yb + 0.16 + 0.24 * k), 0.022, 0.022, Color("a9adad"))
	var s0 := _q(-2.3, 0.2, yb + 0.62)
	_tube("trim", s0, s0 + _d3(_u), [[0.0, 0.0], [0.04, 0.22], [0.12, 0.38], [0.20, 0.42], [1.75, 0.42], [1.83, 0.38], [1.91, 0.22], [1.95, 0.0]], Color("b9c7cc"), 18)
	for k in 2:
		_box("steel", -1.95 + 1.1 * k, -1.87 + 1.1 * k, -0.15, 0.55, yb, yb + 0.35, Color("5f6668"))
	_strut(_q(-4.4, hw + 0.5, float(t.y) + 0.2), _q(-3.9, hw + 0.05, top + 0.6), 0.05, Color("9aa09f"))
	_strut(_q(-3.9, hw + 0.5, float(t.y) + 0.2), _q(-3.4, hw + 0.05, top + 0.6), 0.05, Color("9aa09f"))
	for k in 7:
		_strut(_q(-4.4 + 0.07 * k, hw + 0.45 - 0.06 * k, float(t.y) + 0.5 + 0.36 * k), _q(-3.9 + 0.07 * k, hw + 0.45 - 0.06 * k, float(t.y) + 0.5 + 0.36 * k), 0.035, Color("9aa09f"))
	# Mái tôn hắt che cửa.
	_quad("sheet", _q(0.2, hw, top - 0.02), _q(4.8, hw, top - 0.02), _q(4.8, hw + 1.35, top - 0.35), _q(0.2, hw + 1.35, top - 0.35), Vector3.UP, Color("8f9aa0"))
	_quad("sheet", _q(0.2, hw, top - 0.03), _q(4.8, hw, top - 0.03), _q(4.8, hw + 1.35, top - 0.36), _q(0.2, hw + 1.35, top - 0.36), Vector3.DOWN, Color("6b7378"))


# ---------- hầm chữ U, kho đạn ----------

## Các điểm của vòm cửa rộng w, cao h (ngang, cao) từ chân trái qua đỉnh tới chân phải.
static func _arch(w: float, h: float, n := 10) -> PackedVector2Array:
	var spring := h - w * 0.42
	var r := PackedVector2Array([Vector2(-w * 0.5, 0)])
	for k in n + 1:
		var a := PI - PI * k / n
		r.append(Vector2(cos(a) * w * 0.5, spring + sin(a) * (h - spring)))
	r.append(Vector2(w * 0.5, 0))
	return r


## Tường phẳng có lỗ vòm: c = tâm chân lỗ, d = hướng ngang, n = pháp tuyến, tường từ -left tới right, cao top.
func _arched_wall(mat: String, c: Vector3, d: Vector2, n: Vector2, w: float, h: float, left: float, right: float, top: float, tone: Color) -> void:
	var at := func(a: float, y: float) -> Vector3: return c + _d3(d) * a + Vector3.UP * y
	var put := func(q: Array) -> void:
		var cs := []
		for v: Vector3 in q:
			cs.append(_aged(v, clampf((v.y - c.y) / top, 0, 1)) * tone)
		_qc(mat, q, _d3(n), cs)
		_solid(q[0], q[1], q[2], q[3])
	for e: Array in [[-left, -w * 0.5], [w * 0.5, right]]:
		var cols := maxi(1, ceili((float(e[1]) - float(e[0])) / 0.7))
		for k in cols:
			var a := lerpf(e[0], e[1], float(k) / cols)
			var b := lerpf(e[0], e[1], float(k + 1) / cols)
			for r in 4:
				put.call([at.call(a, top * r / 4.0), at.call(b, top * r / 4.0), at.call(b, top * (r + 1) / 4.0), at.call(a, top * (r + 1) / 4.0)])
	var curve := _arch(w, h)
	for k in range(1, curve.size() - 2):
		put.call([at.call(curve[k].x, curve[k].y), at.call(curve[k + 1].x, curve[k + 1].y), at.call(curve[k + 1].x, top), at.call(curve[k].x, top)])


func _tunnel() -> void:
	var t: Dictionary = fort.tunnel
	var w := float(t.w)
	var h := float(t.h)
	var y0 := float(t.y)
	var y1 := float(t.hall)
	var hc := _g(t.hall_c)
	var hl := float(t.hall_l) * 0.5
	var hw := float(t.hall_w) * 0.5
	var hh := float(t.hall_h)
	var damp := Color(0.86, 0.88, 0.72)
	var doors := []
	_flat("flag", _game_ring(fort.mouths.ring), y0 + 0.035, Color("8a8171"))
	for key: String in ["a", "b"]:
		var p := _g(t[key][0])
		var q := _g(t[key][1])
		var d := (q - p).normalized()
		var o := d.orthogonal()
		var len := p.distance_to(q)
		# Mặt trước: tường bê tông ố rêu, vòm cửa, đá hộc hai cánh, hộp che đất trên cửa.
		_quad("flag", _v(p - o * 3.0 - d * 2.2, y0 + 0.03), _v(p + o * 3.0 - d * 2.2, y0 + 0.03), _v(p + o * 3.0, y0 + 0.03), _v(p - o * 3.0, y0 + 0.03), Vector3.UP, Color("8a8171"))
		_arched_wall("cast", _v(p, y0), o, -d, w, h, 2.7, 2.7, 3.45, Color(0.92, 0.90, 0.82))
		_block("cast", p + d * 0.22, o, 5.6, 0.46, y0 + 3.45, y0 + 3.62, Color("8d887b"), true)
		for s: float in [-1.0, 1.0]:
			_old_wall("rubble", p + o * s * 2.7, p + o * s * 3.3 - d * 1.3, y0 - 0.4, y0 - 0.4, y0 + 3.4, y0 + 0.9, (-d - o * s * 0.6).normalized(), Color(0.9, 0.86, 0.8))
			_old_wall("rubble", p + o * s * 2.7 + d * 0.4, p + o * s * 3.3 - d * 0.9, y0 - 0.4, y0 - 0.4, y0 + 3.4, y0 + 0.9, (d + o * s * 0.6).normalized(), Color(0.9, 0.86, 0.8), false)
			_quad("rubble", _v(p + o * s * 2.7, y0 + 3.4), _v(p + o * s * 3.3 - d * 1.3, y0 + 0.9), _v(p + o * s * 3.3 - d * 0.9, y0 + 0.9), _v(p + o * s * 2.7 + d * 0.4, y0 + 3.4), Vector3.UP, STONE)
			_box_wall(p + o * s * (w * 0.5 + 0.32), d, 3.6, 0.3, y0 - 0.3, y0 + 3.1)
		_block("cast", p + d * 1.85, d, 3.6, w + 0.95, y0 + 2.95, y0 + 3.2, Color("77735f"), true)
		# Lòng hành lang.
		var curve := _arch(w, h)
		var n := ceili(len / 1.1)
		for k in n:
			var a := p.lerp(q, float(k) / n)
			var b := p.lerp(q, float(k + 1) / n)
			var ya := lerpf(y0, y1, float(k) / n)
			var yb := lerpf(y0, y1, float(k + 1) / n)
			var shade0 := clampf(1.0 - 0.10 * k, 0.45, 1.0)
			var shade1 := clampf(1.0 - 0.10 * (k + 1), 0.45, 1.0)
			for i in curve.size() - 1:
				var u := curve[i]
				var v := curve[i + 1]
				var bu := b + o * u.x
				var bv := b + o * v.x
				if k == n - 1: # đầu trong vát theo mặt tường bắc của phòng lớn
					bu += d * ((hc.y - hw - bu.y) / d.y)
					bv += d * ((hc.y - hw - bv.y) / d.y)
				var pts := [_v(a + o * u.x, ya + u.y), _v(a + o * v.x, ya + v.y), _v(bv, yb + v.y), _v(bu, yb + u.y)]
				var nm := (Vector3(pts[1]) - Vector3(pts[0])).cross(Vector3(pts[3]) - Vector3(pts[0])).normalized()
				if nm.dot(_v((a + b) * 0.5, (ya + yb) * 0.5 + 1.2) - (Vector3(pts[0]) + Vector3(pts[2])) * 0.5) < 0.0:
					nm = -nm
				var cs := []
				for e in 4:
					cs.append(_aged(pts[e], 0.35) * damp * (shade0 if e < 2 else shade1))
				_qc("cast", pts, nm, cs)
				_solid(pts[0], pts[1], pts[2], pts[3])
			if k == n - 1:
				b += d * 0.75 # sàn lấn vào phòng lớn cho kín góc xiên
			_quad("cast", _v(a - o * w * 0.5, ya), _v(a + o * w * 0.5, ya), _v(b + o * w * 0.5, yb), _v(b - o * w * 0.5, yb), Vector3.UP, Color("8a8472") * shade0)
			_solid(_v(a - o * w * 0.5, ya), _v(a + o * w * 0.5, ya), _v(b + o * w * 0.5, yb), _v(b - o * w * 0.5, yb))
			_quad("cast", _v(a + o * (w * 0.5 - 0.30), ya + 0.008), _v(a + o * (w * 0.5 - 0.12), ya + 0.008), _v(b + o * (w * 0.5 - 0.12), yb + 0.008), _v(b + o * (w * 0.5 - 0.30), yb + 0.008), Vector3.UP, Color("35332b")) # rãnh nước
		_block("cast", p.lerp(q, 0.62), d, len * 0.85, w + 1.0, y0 + 2.5, y0 + 2.62, Color("55534c")) # nắp chắn nắng, nằm trong đất
		_lamp(_v(p.lerp(q, 0.55), lerpf(y0, y1, 0.55) + 1.75), 6.0, 0.9)
		doors.append([q.x - hc.x, w / maxf(absf(d.y), 0.3), d])
	# Phòng lớn vòm cuốn, trục đông - tây.
	var spring := h + 0.05
	var arc := PackedVector2Array([Vector2(-hw, 0), Vector2(-hw, spring)])
	for k in range(1, 12):
		var a := PI - PI * k / 12.0
		arc.append(Vector2(cos(a) * hw, spring + sin(a) * (hh - spring)))
	arc.append_array([Vector2(hw, spring), Vector2(hw, 0)])
	const M := 10
	for k in M:
		var x0 := lerpf(-hl, hl, float(k) / M)
		var x1 := lerpf(-hl, hl, float(k + 1) / M)
		for i in arc.size() - 1:
			if i == 0:
				continue # tường bắc có hai cửa, xây riêng
			var u := arc[i]
			var v := arc[i + 1]
			var pts := [Vector3(hc.x + x0, y1 + u.y, hc.y + u.x), Vector3(hc.x + x0, y1 + v.y, hc.y + v.x), Vector3(hc.x + x1, y1 + v.y, hc.y + v.x), Vector3(hc.x + x1, y1 + u.y, hc.y + u.x)]
			var m := (u + v) * 0.5
			var nm := Vector3(0, 1.4 - m.y, -m.x)
			if m.y < spring and i == arc.size() - 2:
				nm = Vector3(0, 0, -1)
			var cs := []
			for e in 4:
				cs.append(Color("a9a27f").lerp(_aged(pts[e], 0.3), 0.55) * 0.8)
			_qc("wall", pts, nm.normalized(), cs)
			_solid(pts[0], pts[1], pts[2], pts[3])
	var y_n := hc.y - hw # tường bắc: z Godot nhỏ hơn
	var cuts := [[-hl, float(doors[0][0]) - float(doors[0][1]) * 0.5], [float(doors[0][0]) + float(doors[0][1]) * 0.5, float(doors[1][0]) - float(doors[1][1]) * 0.5], [float(doors[1][0]) + float(doors[1][1]) * 0.5, hl]]
	for e: Array in cuts:
		if float(e[1]) - float(e[0]) > 0.05:
			_old_wall("wall", Vector2(hc.x + float(e[0]), y_n), Vector2(hc.x + float(e[1]), y_n), y1, y1, y1 + spring, y1 + spring, Vector2(0, 1), Color(0.8, 0.8, 0.66))
	for e: Array in doors: # vai vòm trên cửa
		var curve := _arch(float(e[1]), h)
		for i in range(1, curve.size() - 2):
			_quad("wall", Vector3(hc.x + float(e[0]) + curve[i].x, y1 + curve[i].y - 0.02, y_n), Vector3(hc.x + float(e[0]) + curve[i + 1].x, y1 + curve[i + 1].y - 0.02, y_n), Vector3(hc.x + float(e[0]) + curve[i + 1].x, y1 + spring, y_n), Vector3(hc.x + float(e[0]) + curve[i].x, y1 + spring, y_n), Vector3(0, 0, 1), Color("7c785f"))
	for s: float in [-1.0, 1.0]: # hai đầu hồi
		var face := PackedVector2Array(arc)
		var idx := Geometry2D.triangulate_polygon(face)
		for i in range(0, idx.size(), 3):
			var v := []
			for j in 3:
				v.append(Vector3(hc.x + hl * s, y1 + face[idx[i + j]].y, hc.y + face[idx[i + j]].x))
			_tri("wall", v[0], v[1], v[2], Vector3(-s, 0, 0), Color("8f8a70"))
			_hit.append_array(v)
	_quad("cast", Vector3(hc.x - hl, y1, hc.y - hw), Vector3(hc.x + hl, y1, hc.y - hw), Vector3(hc.x + hl, y1, hc.y + hw), Vector3(hc.x - hl, y1, hc.y + hw), Vector3.UP, Color("7f7a68"))
	_solid(Vector3(hc.x - hl, y1, hc.y - hw), Vector3(hc.x + hl, y1, hc.y - hw), Vector3(hc.x + hl, y1, hc.y + hw), Vector3(hc.x - hl, y1, hc.y + hw))
	_block("cast", hc, Vector2.RIGHT, hl * 2.0 + 0.6, hw * 2.0 + 0.6, y1 + hh + 0.05, y1 + hh + 0.3, Color("55534c"))
	for s: float in [-0.62, 0.0, 0.62]:
		_lamp(Vector3(hc.x + hl * s, y1 + 2.65, hc.y), 8.0, 1.0)
	for k in 7: # hòm đạn xếp dọc tường nam, bàn họp giữa phòng
		for r in 3 + (k * 5) % 3:
			_ammo_box(Vector2(hc.x - hl + 0.9 + 0.75 * k, hc.y + hw - 0.38), Vector2.RIGHT, y1 + 0.235 * r)
	_wall_hit(Vector3(hc.x - hl + 0.4, y1, hc.y + hw - 0.62), Vector3(hc.x - hl + 5.8, y1, hc.y + hw - 0.62), 1.0)
	_block("wood", hc + Vector2(2.6, 0.7), Vector2.RIGHT, 2.6, 0.8, y1 + 0.70, y1 + 0.76, Color("6d5038"), true)
	for s: float in [-1.1, 1.1]:
		_block("wood", hc + Vector2(2.6 + s, 0.7), Vector2.DOWN, 0.7, 0.07, y1, y1 + 0.70, DARK_WOOD)
	for s: float in [-0.72, 0.72]:
		_block("wood", hc + Vector2(2.6, 0.7 + s), Vector2.RIGHT, 2.5, 0.26, y1 + 0.40, y1 + 0.45, Color("6d5038"), true)
	for s: float in [-1.0, 1.0]:
		_block("wood", hc + Vector2(-hl + 0.7, 0.9 * s - 0.4), Vector2.DOWN, 1.5, 0.75, y1 + 0.40, y1 + 0.47, Color("7b6248"), true)
	var pa := _g(t.a[0])
	var da := (_g(t.a[1]) - pa).normalized()
	_wood_sign(pa - da * 1.2 + da.orthogonal() * -2.35, y0 + 0.95, -da, 1.35, 0.5, ["Hầm chữ U", "U-shaped tunnel"], 0.95)


## Hộp chỉ vẽ và va chạm, dùng làm má cửa hầm.
func _box_wall(c: Vector2, d: Vector2, l: float, w: float, y0: float, y1: float) -> void:
	_block("cast", c + d * l * 0.5, d, l, w, y0, y1, Color("6f6b5d"), true)


func _depot() -> void:
	var d: Dictionary = fort.depot
	var c := _g(d.c)
	var w := float(d.w)
	var deep := float(d.d)
	var y := float(d.y)
	var hh := 2.3
	# Trong Godot, hướng vào hầm là +z (nam).
	_arched_wall("cast", _v(c, y), Vector2.RIGHT, Vector2(0, -1), 1.5, 2.05, 3.6, 3.6, 2.95, Color(0.95, 0.92, 0.84))
	_quad("flag", _v(c + Vector2(-3.4, -2.2), y + 0.03), _v(c + Vector2(3.4, -2.2), y + 0.03), _v(c + Vector2(3.4, 0), y + 0.03), _v(c + Vector2(-3.4, 0), y + 0.03), Vector3.UP, Color("8a8171"))
	_block("cast", c + Vector2(0, 0.2), Vector2.RIGHT, 7.4, 0.42, y + 2.95, y + 3.12, Color("8d887b"), true)
	for s: float in [-1.0, 1.0]:
		_old_wall("rubble", c + Vector2(3.6 * s, 0), c + Vector2(4.4 * s, -1.6), y - 0.4, y - 0.4, y + 2.9, y + 0.8, Vector2(-0.8 * s, -0.6).normalized(), Color(0.9, 0.86, 0.8))
		_old_wall("rubble", c + Vector2(3.6 * s, 0.35), c + Vector2(4.4 * s, -1.2), y - 0.4, y - 0.4, y + 2.9, y + 0.8, Vector2(0.8 * s, 0.6).normalized(), Color(0.9, 0.86, 0.8), false)
		_quad("rubble", _v(c + Vector2(3.6 * s, 0), y + 2.9), _v(c + Vector2(4.4 * s, -1.6), y + 0.8), _v(c + Vector2(4.4 * s, -1.2), y + 0.8), _v(c + Vector2(3.6 * s, 0.35), y + 2.9), Vector3.UP, STONE)
	_block("cast", c + Vector2(0, 1.95), Vector2.DOWN, 3.9, w + 0.8, y + hh + 0.02, y + hh + 0.28, Color("77735f"), true)
	var a := c + Vector2(-w * 0.5, 0.02)
	var b := c + Vector2(w * 0.5, deep)
	var tone := Color(0.8, 0.8, 0.7)
	_old_wall("cast", a, Vector2(a.x, b.y), y, y, y + hh, y + hh, Vector2.RIGHT, tone)
	_old_wall("cast", Vector2(b.x, a.y), b, y, y, y + hh, y + hh, Vector2.LEFT, tone)
	_old_wall("cast", Vector2(a.x, b.y), b, y, y, y + hh, y + hh, Vector2(0, -1), tone)
	for s: float in [-1.0, 1.0]:
		_old_wall("cast", c + Vector2(s * w * 0.5, 0.04), c + Vector2(s * 0.75, 0.04), y, y, y + hh, y + hh, Vector2(0, 1), tone, false)
	_quad("cast", _v(a, y + hh), _v(Vector2(b.x, a.y), y + hh), _v(b, y + hh), _v(Vector2(a.x, b.y), y + hh), Vector3.DOWN, Color("8a8570"))
	_quad("cast", _v(a, y + 0.02), _v(Vector2(b.x, a.y), y + 0.02), _v(b, y + 0.02), _v(Vector2(a.x, b.y), y + 0.02), Vector3.UP, Color("8a8472"))
	_solid(_v(a, y + 0.02), _v(Vector2(b.x, a.y), y + 0.02), _v(b, y + 0.02), _v(Vector2(a.x, b.y), y + 0.02))
	for s: float in [-1.0, 1.0]: # bệ xếp hòm hai bên
		_block("cast", c + Vector2(s * (w * 0.5 - 0.35), deep * 0.5 + 0.4), Vector2.DOWN, deep - 1.2, 0.7, y, y + 0.35, Color("8f8976"), true)
		for k in 5:
			for r in 2 + (k * 3) % 3:
				_ammo_box(c + Vector2(s * (w * 0.5 - 0.36), 1.6 + 0.75 * k), Vector2.DOWN, y + 0.35 + 0.235 * r, k % 2 == 0)
	for k in 6: # vỏ đạn dựng cuối hầm
		_shell(c + Vector2(-0.9 + 0.36 * k, deep - 0.4), y + 0.02, 0.95, 0.075, RUST.lightened(0.06 * (k % 3)))
	_lamp(_v(c + Vector2(0, deep * 0.55), y + 1.7), 7.0, 1.0)
	_wood_sign(c + Vector2(2.25, -0.06), y + 1.35, Vector2(0, -1), 1.3, 0.5, ["Kho đạn", "Ammunition depot"])


## Đầu đạn dựng đứng.
func _shell(p: Vector2, y: float, h: float, r: float, col: Color) -> void:
	_tube("rust", _v(p, y), _v(p, y + 1.0), [[0.0, r * 0.92], [h * 0.08, r], [h * 0.12, r * 1.05], [h * 0.16, r], [h * 0.58, r], [h * 0.72, r * 0.90], [h * 0.86, r * 0.62], [h * 0.96, r * 0.25], [h, 0.0]], col, 14)


# ---------- phòng truyền thống ----------

## Tường dọc trục s ở t0..t1, chừa các ô [s giữa, rộng, y đáy, y đỉnh].
func _pierced(s0: float, s1: float, t0: float, t1: float, y: float, h: float, holes: Array) -> void:
	var at := s0
	for e: Array in holes:
		var a: float = float(e[0]) - float(e[1]) * 0.5
		var b: float = float(e[0]) + float(e[1]) * 0.5
		_box("rubble", at, a, t0, t1, y - 0.5, y + h, STONE, true)
		if float(e[2]) > 0.05:
			_box("rubble", a, b, t0, t1, y - 0.5, y + float(e[2]), STONE, true)
		_box("rubble", a, b, t0, t1, y + float(e[3]), y + h, STONE.darkened(0.05), false, true)
		at = b
	_box("rubble", at, s1, t0, t1, y - 0.5, y + h, STONE, true)


func _museum() -> void:
	var m: Dictionary = fort.museum
	_o = _g(m.c)
	_u = _g(m.u).normalized()
	_n = _u.orthogonal()
	if _n.y > 0.0:
		_n = -_n # n hướng bắc: hiên nhìn xuống vịnh
	var y := float(m.y) + 0.18
	var hl := float(m.l) * 0.5
	var back := -float(m.w) * 0.5
	var front := 1.3
	var eave := float(m.w) * 0.5
	var hh := 2.95
	var th := 0.35
	_box("cast", -hl, hl, back, eave, y - 0.6, y, Color("9b9484"), true) # nền
	var doors := [-5.2, 0.0, 5.2]
	var holes := [[-7.8, 1.2, 0.95, 2.15], [-5.2, 1.25, 0.0, 2.2], [-2.6, 1.2, 0.95, 2.15], [0.0, 1.25, 0.0, 2.2], [2.6, 1.2, 0.95, 2.15], [5.2, 1.25, 0.0, 2.2], [7.8, 1.2, 0.95, 2.15]]
	_pierced(-hl, hl, front - th, front, y, hh, holes)
	_pierced(-hl, hl, back, back + th, y, hh, [[-6.5, 1.2, 1.15, 2.15], [0.0, 1.2, 1.15, 2.15], [6.5, 1.2, 1.15, 2.15]])
	for s: float in [-1.0, 1.0]:
		_box("rubble", minf(s * hl, s * (hl - th)), maxf(s * hl, s * (hl - th)), back + th, front - th, y - 0.5, y + hh, STONE, true)
	_box("cast", -hl - 0.35, hl + 0.35, back - 0.35, eave + 0.35, y + hh, y + hh + 0.24, Color("a39d8d"), true, true)
	_box("cast", -hl - 0.35, hl + 0.35, eave + 0.05, eave + 0.35, y + hh - 0.16, y + hh, Color("8f897a"), false, true)
	for k in 7: # cột hiên vuông ố vệt nước
		var s := lerpf(-hl + 0.2, hl - 0.2, k / 6.0)
		var c := _p(s, eave - 0.18)
		for side in 4:
			var d := _u.rotated(PI * 0.5 * side)
			_old_wall("cast", c + d * 0.16 - d.orthogonal() * 0.16, c + d * 0.16 + d.orthogonal() * 0.16, y, y, y + hh, y + hh, d)
	# Cửa đi hai cánh mở, cửa sổ chớp nâu đỏ có song sắt.
	for s: float in doors:
		for e: float in [-1.0, 1.0]:
			var hinge := _p(s + e * 0.62, front + 0.02)
			var leaf := hinge + (_u * e * 0.35 + _n * 0.94).normalized() * 0.60
			var ln := (leaf - hinge).normalized()
			_block("trim", (hinge + leaf) * 0.5, ln, 0.60, 0.05, y + 0.03, y + 2.15, MAROON)
			for r in 7:
				_block("trim", (hinge + leaf) * 0.5, ln, 0.46, 0.065, y + 1.0 + 0.15 * r, y + 1.08 + 0.15 * r, MAROON.lightened(0.10))
	for e: Array in [[-7.8, front], [-2.6, front], [2.6, front], [7.8, front], [-6.5, back], [0.0, back], [6.5, back]]:
		var out := 1.0 if float(e[1]) > 0.0 else -1.0
		var lo := 0.95 if out > 0.0 else 1.15
		for k in 7:
			_post(_p(float(e[0]) - 0.51 + 0.17 * k, float(e[1]) - out * 0.18), y + lo, y + 2.15, 0.025, Color("3a3532"), "steel")
		for w: float in [-1.0, 1.0]:
			_box("trim", float(e[0]) + w * 0.92 - 0.29, float(e[0]) + w * 0.92 + 0.29, float(e[1]) + minf(out * 0.0, out * 0.05), float(e[1]) + maxf(out * 0.0, out * 0.05), y + lo, y + 2.15, MAROON)
			for r in 7:
				_panel("trim", _p(float(e[0]) + w * 0.92 - 0.23, float(e[1]) + out * 0.056), _p(float(e[0]) + w * 0.92 + 0.23, float(e[1]) + out * 0.056), y + lo + 0.08 + 0.155 * r, y + lo + 0.17 + 0.155 * r, _n * out, MAROON.lightened(0.14))
	# Trong phòng: tường vôi kem, nền đá ghép, trần sáng.
	var i0 := -hl + th
	var i1 := hl - th
	var j0 := back + th
	var j1 := front - th
	var cream := Color("e6dcb6")
	for e: Array in [[_p(i0, j0), _p(i0, j1), _u], [_p(i1, j0), _p(i1, j1), -_u]]:
		_panel("wall", e[0] + e[2] * 0.012, e[1] + e[2] * 0.012, y, y + hh, e[2], cream)
	for row: Array in [[j0 + 0.012, 1.0, [[-6.5, 1.2, 1.15, 2.15], [0.0, 1.2, 1.15, 2.15], [6.5, 1.2, 1.15, 2.15]]], [j1 - 0.012, -1.0, holes]]:
		var at := i0
		for e: Array in row[2]:
			var a: float = float(e[0]) - float(e[1]) * 0.5
			var b: float = float(e[0]) + float(e[1]) * 0.5
			_panel("wall", _p(at, row[0]), _p(a, row[0]), y, y + hh, _n * float(row[1]), cream)
			_panel("wall", _p(a, row[0]), _p(b, row[0]), y, y + float(e[2]), _n * float(row[1]), cream)
			_panel("wall", _p(a, row[0]), _p(b, row[0]), y + float(e[3]), y + hh, _n * float(row[1]), cream)
			at = b
		_panel("wall", _p(at, row[0]), _p(i1, row[0]), y, y + hh, _n * float(row[1]), cream)
	_quad("flag", _q(i0, j0, y + 0.012), _q(i1, j0, y + 0.012), _q(i1, j1, y + 0.012), _q(i0, j1, y + 0.012), Vector3.UP, Color("958a77"))
	_quad("flag", _q(-hl, front, y + 0.012), _q(hl, front, y + 0.012), _q(hl, eave, y + 0.012), _q(-hl, eave, y + 0.012), Vector3.UP, Color("8c8271"))
	_quad("wall", _q(i0, j0, y + hh - 0.012), _q(i1, j0, y + hh - 0.012), _q(i1, j1, y + hh - 0.012), _q(i0, j1, y + hh - 0.012), Vector3.DOWN, Color("e9e4d2"))
	for s: float in [-6.0, 0.0, 6.0]:
		_lamp(_q(s, (j0 + j1) * 0.5, y + 2.25), 6.5, 0.8)
	_exhibits(y, i0, i1, j0, j1)
	# Bậc thềm, biển gỗ, đèn hiên.
	for s: float in doors:
		_box("flag", s - 1.1, s + 1.1, eave, eave + 0.45, y - 0.5, y - 0.09, Color("a49a88"), true)
	_wood_sign(_p(0.0, eave + 0.42), y + hh - 0.62, _n, 2.6, 0.5, ["Phòng Truyền Thống", "Historical Objects Showroom"])
	_lamp(_q(-2.6, 2.2, y + 2.2), 4.0, 0.5)
	_lamp(_q(2.6, 2.2, y + 2.2), 4.0, 0.5)


## Hiện vật trong phòng (theo ảnh chụp; cách bày là TRANG TRÍ).
func _exhibits(y: float, i0: float, i1: float, j0: float, j1: float) -> void:
	for e: Array in [[-4.0, 2.2], [3.2, 2.4]]: # bàn phủ khăn đỏ bày máy vô tuyến, điện thoại
		var s: float = e[0]
		var l: float = e[1]
		_box("plain", s - l * 0.5, s + l * 0.5, j0 + 0.12, j0 + 0.85, y + 0.02, y + 0.78, Color("a32722"), true)
		for k in 3:
			var x := s - l * 0.5 + 0.38 + 0.72 * k
			_box("trim", x - 0.24, x + 0.24, j0 + 0.25, j0 + 0.58, y + 0.78, y + 1.08, Color("4c5a43").darkened(0.1 * k))
			_panel("trim", _p(x - 0.2, j0 + 0.585), _p(x + 0.06, j0 + 0.585), y + 0.86, y + 1.02, _n, Color("232622"))
			for r in 3:
				_tube("trim", _q(x + 0.13, j0 + 0.58, y + 0.86 + 0.08 * r), _q(x + 0.13, j0 + 0.63, y + 0.86 + 0.08 * r), [[0.0, 0.026], [0.03, 0.026], [0.03, 0.0]], Color("d8d2bd"), 8)
		_box("trim", s + 0.25, s + 0.5, j0 + 0.62, j0 + 0.80, y + 0.78, y + 0.88, Color("1c1b1a")) # điện thoại quay số
		_tube("trim", _q(s + 0.24, j0 + 0.71, y + 0.93), _q(s + 0.52, j0 + 0.71, y + 0.93), [[0.0, 0.035], [0.05, 0.035], [0.05, 0.016], [0.23, 0.016], [0.23, 0.035], [0.28, 0.035]], Color("1c1b1a"), 8)
	for k in 9: # tranh ảnh khung gỗ trên tường sau
		var s := -8.6 + 2.15 * k
		if absf(s) < 1.0 or absf(absf(s) - 6.5) < 1.05:
			continue
		var w := 0.85 if k % 2 else 0.62
		_box("wood", s - w * 0.5, s + w * 0.5, j0 + 0.01, j0 + 0.05, y + 1.35, y + 2.0, Color("5b3b26"))
		_panel("trim", _p(s - w * 0.5 + 0.05, j0 + 0.056), _p(s + w * 0.5 - 0.05, j0 + 0.056), y + 1.40, y + 1.62, _n, Color("6f7a5c").darkened(0.05 * (k % 3)))
		_panel("trim", _p(s - w * 0.5 + 0.05, j0 + 0.056), _p(s + w * 0.5 - 0.05, j0 + 0.056), y + 1.62, y + 1.95, _n, Color("c9c3a9").darkened(0.06 * (k % 4)))
	_label("Chiến trận ác liệt", _q(-4.0, j0 + 0.03, y + 2.42), _d3(_n), 0.26, 3.2, Color("a32722"), 30.0, 5)
	for r in 3: # hòm đạn góc đông
		for k in 3 - r:
			_ammo_box(_p(i1 - 0.55, j0 + 0.6 + 0.70 * k + 0.35 * r), _n, y + 0.02 + 0.235 * r, r == 1)
	# Tủ kính đựng cây đàn.
	var g := _p(0.0, j0 + 0.55)
	_block("wood", g, _u, 1.5, 0.6, y + 0.02, y + 0.62, Color("5b3b26"), true)
	for side in 4:
		var d := _u.rotated(PI * 0.5 * side)
		var a := 0.73 if side % 2 == 0 else 0.28
		var b := 0.28 if side % 2 == 0 else 0.73
		_panel("case", g + d * a - d.orthogonal() * b, g + d * a + d.orthogonal() * b, y + 0.62, y + 1.12, d, Color.WHITE)
	_quad("case", _v(g - _u * 0.73 - _n * 0.28, y + 1.12), _v(g + _u * 0.73 - _n * 0.28, y + 1.12), _v(g + _u * 0.73 + _n * 0.28, y + 1.12), _v(g - _u * 0.73 + _n * 0.28, y + 1.12), Vector3.UP, Color.WHITE)
	var gy := y + 0.70
	for e: Array in [[-0.32, 0.17], [-0.10, 0.13]]:
		_tube("trim", _v(g + _u * float(e[0]), gy - 0.05), _v(g + _u * float(e[0]), gy + 0.04), [[0.0, float(e[1])], [0.09, float(e[1])], [0.09, 0.0]], Color("b9824a"), 16)
	_disc_at("trim", g - _u * 0.16, 0.045, gy + 0.045, Color("241a12"), false, 12)
	_block("wood", g + _u * 0.28, _u, 0.62, 0.05, gy, gy + 0.05, DARK_WOOD)
	# Giường tre trải chiếu, bàn viết.
	_box("wood", 6.4, 8.3, j0 + 0.15, j0 + 1.05, y + 0.36, y + 0.42, Color("8b6d48"), true)
	_box("plain", 6.45, 8.25, j0 + 0.2, j0 + 1.0, y + 0.42, y + 0.44, Color("c9b27a"))
	_box("plain", 7.85, 8.2, j0 + 0.3, j0 + 0.85, y + 0.44, y + 0.54, Color("5d6b46"))
	for e: Array in [[6.45, 0.2], [8.25, 0.2], [6.45, 1.0], [8.25, 1.0]]:
		_post(_p(e[0], j0 + float(e[1])), y, y + 0.36, 0.07, DARK_WOOD)
	_box("wood", -8.9, -7.7, j0 + 0.2, j0 + 0.8, y + 0.72, y + 0.77, Color("6d4a30"), true)
	for e: Array in [[-8.85, 0.25], [-7.75, 0.25], [-8.85, 0.75], [-7.75, 0.75]]:
		_post(_p(e[0], j0 + float(e[1])), y, y + 0.72, 0.06, DARK_WOOD)
	_box("trim", -8.5, -8.2, j0 + 0.4, j0 + 0.6, y + 0.77, y + 0.80, Color("e4dfcc"))
	_tube("trim", _q(-7.95, j0 + 0.45, y + 0.77), _q(-7.95, j0 + 0.45, y + 1.2), [[0.0, 0.06], [0.05, 0.06], [0.05, 0.03], [0.14, 0.045], [0.28, 0.02], [0.28, 0.0]], Color("b8a25c"), 10)


# ---------- sân bay, trưng bày đạn, nhà xe, ụ pháo phòng không ----------

func _summit() -> void:
	var a: Dictionary = fort.airport
	var c := _g(a.c)
	var r := float(a.r)
	var y := float(a.y) + 0.05
	_disc_at("gravel", c, r, y, Color("8d8272"), true, 56)
	_disc_at("cast", c, r + 0.45, y + 0.03, Color("bdb5a2"), true, 56, r - 0.02)
	for k in 90: # vết bê tông vá, sỏi sáng
		var p := c + Vector2.from_angle(_rng.randf() * TAU) * r * sqrt(_rng.randf()) * 0.93
		var s := _rng.randf_range(0.25, 1.1)
		_disc_at("gravel", p, s, y + 0.004 + 0.00004 * k, Color("9c917f").darkened(_rng.randf() * 0.28), false, 8)
	# Biển đá nghiêng ở mép tây, cạnh đường lên.
	var out := _az(238.0)
	var sp := c + _az(262.0) * (r - 1.6)
	var d := out.orthogonal()
	_block("rubble", sp, d, 2.5, 0.9, y - 0.2, y + 0.38, STONE, true)
	var b0 := sp + out * 0.42
	var b1 := sp - out * 0.32
	var n := (_d3(out) * 0.95 + Vector3.UP * 0.74).normalized()
	_quad("stone", _v(b0 - d * 1.15, y + 0.40), _v(b0 + d * 1.15, y + 0.40), _v(b1 + d * 1.15, y + 1.35), _v(b1 - d * 1.15, y + 1.35), n, Color("23252a"))
	_quad("stone", _v(b1 - d * 1.15, y + 0.38), _v(b1 + d * 1.15, y + 0.38), _v(b1 + d * 1.15, y + 1.35), _v(b1 - d * 1.15, y + 1.35), _d3(-out), Color("23252a"))
	for s: float in [-1.0, 1.0]:
		_tri("stone", _v(b0 + d * 1.15 * s, y + 0.38), _v(b1 + d * 1.15 * s, y + 0.38), _v(b1 + d * 1.15 * s, y + 1.35), _d3(d * s), Color("1d1f23"))
	_solid(_v(b0 - d * 1.15, y), _v(b0 + d * 1.15, y), _v(b0 + d * 1.15, y + 1.3), _v(b0 - d * 1.15, y + 1.3))
	var lines := [["SÂN BAY QUÂN SỰ", 0.19, 6], ["MILITARY AIRPORT", 0.14, 5], ["Xây dựng trong kháng chiến chống Mỹ,", 0.085, 0], ["để máy bay trực thăng chở người và hàng", 0.085, 0], ["Built during the war against the US,", 0.075, 0], ["for helicopters carrying people and goods", 0.075, 0]]
	for k in lines.size():
		var h: float = [0.88, 0.70, 0.53, 0.40, 0.27, 0.15][k]
		_label(lines[k][0], _v(b0.lerp(b1, h), y + 0.40 + 0.95 * h) + n * 0.008, n, lines[k][1], 2.0, Color("f0efe8"), 60.0, lines[k][2])
	_showroom()
	for st in fort.stairs:
		for k in st.p.size() - 1:
			_ramp(_v(_g(st.p[k]), float(st.y[k])), _v(_g(st.p[k + 1]), float(st.y[k + 1])), float(st.w), "flag", Color("8d8474"))
		_disc_at("flag", _g(st.p[1]).lerp(_g(st.p[2]), 0.5), 0.62, float(st.y[1]) + 0.01, Color("8a8171"), false, 12) # chiếu nghỉ
	# Chỗ quay xe rải đá và nhà để xe máy mái tôn.
	var turn: Dictionary = fort.turn
	_flat("gravel", _game_ring(turn.ring), float(turn.y) + 0.045, Color("9a8f7d"))
	var ring := _game_ring(fort.shelter.ring)
	var ys := float(fort.shelter.y)
	for p in ring:
		_tube("steel", _v(p, ys - 0.2), _v(p, ys + 2.5), [[0.0, 0.05], [2.7, 0.05]], Color("6d7577"), 8)
		_wall_hit(_v(p, ys), _v(p + Vector2(0.1, 0), ys), 2.4)
	var m := (ring[0] + ring[1] + ring[2] + ring[3]) * 0.25
	var roof: Array[Vector2] = []
	for p in ring:
		roof.append(m + (p - m) * 1.12)
	for e: Array in [[Vector3.UP, 0.0], [Vector3.DOWN, -0.02]]:
		_quad("sheet", _v(roof[0], ys + 2.75 + float(e[1])), _v(roof[1], ys + 2.45 + float(e[1])), _v(roof[2], ys + 2.45 + float(e[1])), _v(roof[3], ys + 2.75 + float(e[1])), e[0], Color("7d8d96"))
	for k in 4:
		_bar("steel", _v(ring[k], ys + 2.36), _v(ring[(k + 1) % 4], ys + 2.36), 0.06, 0.09, Color("6d7577"))
	_arrow_sign(_g([657.2, -482.6]), 133.4, Vector2(0.4, 0.9).normalized(), "Khẩu pháo số 1", "Cannon No.1")
	for nest in fort.nests:
		_nest(nest)


## Ụ tròn đá xếp thấp của trận địa phòng không: vành đá, bệ bê tông có bu lông (súng không còn).
func _nest(e: Dictionary) -> void:
	var c := _g(e.c)
	var r := float(e.r)
	var y := float(e.y)
	_disc_at("gravel", c, r, y + 0.04, Color("85796a"), true, 24)
	const N := 26
	for k in N:
		if k < 3:
			continue # lối vào
		var a := c + Vector2.from_angle(TAU * k / N + r) * r
		var b := c + Vector2.from_angle(TAU * (k + 1) / N + r) * r
		var h := 0.72 + 0.14 * sin(k * 2.3) + 0.08 * _rng.randf()
		_block("rubble", (a + b) * 0.5, (b - a).normalized(), a.distance_to(b) + 0.07, 0.46, y - 0.3, y + h, STONE.darkened(0.18 * _rng.randf()), true)
	_tube("cast", _v(c, y), _v(c, y + 1.0), [[0.0, 0.62], [0.16, 0.58], [0.16, 0.0]], Color("9b9484"), 16)
	for k in 8:
		var u := Vector2.from_angle(TAU * k / 8.0) * 0.38
		_tube("rust", _v(c + u, y + 0.14), _v(c + u, y + 0.3), [[0.0, 0.022], [0.14, 0.022], [0.14, 0.0]], IRON, 6)


## Bồn tròn bê tông đựng đá hộc, một quả đạn cao giữa vòng đạn nhỏ.
func _showroom() -> void:
	var s: Dictionary = fort.show
	var c := _g(s.c)
	var r := float(s.r)
	var y := float(s.y)
	_disc_at("flag", c, r, y + 0.03, Color("8f8675"), true, 36)
	const N := 28
	_tube("cast", _v(c, y), _v(c, y + 1.0), [[0.0, 1.30], [0.42, 1.30], [0.45, 1.27], [0.45, 1.03], [0.30, 1.03], [0.30, 0.0]], Color("d3cfc4"), N)
	for k in N:
		var a := c + Vector2.from_angle(TAU * k / N) * 1.30
		var b := c + Vector2.from_angle(TAU * (k + 1) / N) * 1.30
		_wall_hit(_v(a, y), _v(b, y), 1.3)
	for k in 34: # đá hộc trong bồn
		var p := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.2, 0.92)
		var z := _rng.randf_range(0.12, 0.26)
		_cube("rubble", Transform3D(Basis(Vector3(_rng.randf(), 1, _rng.randf()).normalized(), _rng.randf() * TAU), _v(p, y + 0.33)), Vector3(z * 1.4, z, z), STONE.darkened(_rng.randf() * 0.25))
	_shell(c, y + 0.36, 1.95, 0.19, Color("6a4b3b"))
	for k in 5:
		_shell(c + _az(72.0 * k + 20.0) * 1.12, y + 0.45, [0.62, 0.80, 0.55, 0.72, 0.60][k], 0.065, Color("7a5847").darkened(0.1 * (k % 3)))
	# Tường đá thấp phía nam, chừa lối bậc lên sân bay và lối ra vườn.
	for k in 40:
		var az := 9.0 * k
		if az > 235.0 or az < 95.0:
			continue
		var a := c + _az(az) * (r - 0.05)
		var b := c + _az(az + 9.0) * (r - 0.05)
		var ga := maxf(terrain.surface_at(c.x + _az(az).x * (r + 0.7), c.y + _az(az).y * (r + 0.7)), y + 0.45) + 0.1
		_block("rubble", (a + b) * 0.5, (b - a).normalized(), a.distance_to(b) + 0.04, 0.38, y - 0.3, minf(ga, y + 1.5), STONE.darkened(0.12 * _rng.randf()), true)
	_wood_sign(c + _az(142.0) * (r - 0.6), y + 1.0, -_az(142.0), 1.7, 0.6, ["Khu trưng bày đạn", "Ammunition Showroom"], 1.0)


# ---------- sân đông, đài tròn ----------

func _east() -> void:
	var t: Dictionary = fort.terrace
	var y := float(t.y) + 0.04
	_flat("cast", _game_ring(t.ring), y, Color("a7a297"))
	var ring: Array = t.ring
	var pts := _game_ring(ring)
	# Chân kè và lan can quanh mép nhìn ra vịnh.
	for k in range(1, 5):
		var a := pts[k]
		var b := pts[k + 1] if k < 4 else pts[5]
		_old_wall("cast", a, b, y - 2.6, y - 2.6, y, y, _outward(pts, a, b))
	_pipe_rail(PackedVector2Array([_g([750.2, -404.0]), pts[1], pts[2], pts[3], _g([780.9, -402.6])]), y, Color("3a4247"))
	_pipe_rail(PackedVector2Array([_g([780.9, -406.0]), pts[4], _g([775.8, -419.5])]), y, Color("3a4247"))
	# Mái tôn che dãy bàn, quầy nước mái bằng.
	var c0 := _g([761.0, -404.6])
	_hip_canopy(c0, 15.0, 4.8, y)
	for k in 4:
		_cafe_table(c0 + Vector2(-5.4 + 3.6 * k, 0.1), y, Color("5a4030"))
	_kiosk(_g([765.8, -398.9]), y, 8.4, 3.2)
	# Sân dã ngoại: bàn trắng, dù trắng gập, xích đu.
	for e: Array in [[773.0, -404.5], [777.4, -406.8], [773.4, -410.4], [777.6, -412.6]]:
		var p := _g(e)
		_picnic(p, y)
		_folded_umbrella(p + Vector2(1.25, -0.4), y)
	for e: Array in [[779.2, -409.6, 90.0], [772.2, -416.4, 200.0], [777.2, -417.4, 160.0]]:
		_swing(_g([e[0], e[1]]), y, float(e[2]))
	for e: Array in [[756.0, -398.9, 350.0], [777.0, -397.3, 10.0]]:
		_binocular(_g([e[0], e[1]]), y, float(e[2]))
	# Đài tròn nhìn ra vịnh Lan Hạ.
	var o: Dictionary = fort.ring
	var c := _g(o.c)
	var r := float(o.r)
	var yr := float(o.y) + 0.05
	_disc_at("cast", c, r, yr, Color("a89f8c"), true, 40)
	_disc_at("cast", c, r + 0.3, yr + 0.05, Color("d0c8b6"), true, 40, r - 0.35)
	var loop := PackedVector2Array()
	for k in 25:
		loop.append(c + _az(298.0 + 324.0 * k / 24.0) * r)
	for k in loop.size() - 1:
		_old_wall("cast", loop[k], loop[k + 1], yr - 2.6, yr - 2.6, yr + 0.05, yr + 0.05, (loop[k] + loop[k + 1] - c * 2.0).normalized(), Color.WHITE, false)
	_pipe_rail(loop, yr + 0.05, Color("3a4247"))
	for e: float in [20.0, 80.0, 150.0]:
		_binocular(c + _az(e) * (r - 0.75), yr, e)
	for e: float in [350.0, 50.0, 115.0, 200.0]:
		_round_set(c + _az(e) * (r - 2.4), yr)
	_label("ĐÀI QUAN SÁT PHÍA ĐÔNG", _v(c + _az(258.0) * (r - 0.9), yr + 1.18), _d3(_az(262.0)), 0.16, 1.7, Color("f0dfae"), 60.0, 5)
	_label("The East Observatory", _v(c + _az(258.0) * (r - 0.9), yr + 0.96), _d3(_az(262.0)), 0.12, 1.5, Color("f0dfae"), 60.0)
	_block("wood", c + _az(258.0) * (r - 0.9) - _az(262.0) * 0.05, _az(262.0).orthogonal(), 1.95, 0.06, yr + 0.82, yr + 1.36, BOARD)
	for s: float in [-0.7, 0.7]:
		_post(c + _az(258.0) * (r - 0.9) - _az(262.0) * 0.1 + _az(262.0).orthogonal() * s, yr, yr + 1.36, 0.08, DARK_WOOD)
	# Nhà vệ sinh nhỏ giữa hai miệng hầm.
	var w := _g([695.9, -429.5])
	var yw := float(fort.mouths.y)
	_block("wall", w, Vector2.RIGHT, 4.2, 2.0, yw - 0.3, yw + 2.5, Color("d9d0b6"), true)
	_block("cast", w, Vector2.RIGHT, 4.7, 2.5, yw + 2.5, yw + 2.66, Color("9c9584"), true)
	for s: float in [-1.0, 1.0]:
		_panel("trim", w + Vector2(s - 0.42, -1.012), w + Vector2(s + 0.42, -1.012), yw + 0.05, yw + 2.0, Vector2(0, -1), MAROON)
		_label("NAM" if s > 0.0 else "NỮ", _v(w + Vector2(s, -1.03), yw + 2.2), Vector3(0, 0, -1), 0.16, 0.7, Color("3a3532"), 40.0, 4)


func _hip_canopy(c: Vector2, l: float, w: float, y: float) -> void:
	for k in 5:
		for s: float in [-1.0, 1.0]:
			var p := c + Vector2(lerpf(-l * 0.5 + 0.3, l * 0.5 - 0.3, k / 4.0), s * (w * 0.5 - 0.25))
			_tube("steel", _v(p, y), _v(p, y + 2.6), [[0.0, 0.05], [2.6, 0.05]], Color("6d7577"), 8)
			_wall_hit(_v(p, y), _v(p + Vector2(0.08, 0), y), 2.0)
	for s: float in [-1.0, 1.0]:
		var a := c + Vector2(-l * 0.5, 0)
		var b := c + Vector2(l * 0.5, 0)
		var o := Vector2(0, s * w * 0.5)
		var n := Vector3(0, 1, s * 0.28).normalized()
		_quad("sheet", _v(a, y + 3.2), _v(b, y + 3.2), _v(b + o, y + 2.6), _v(a + o, y + 2.6), n, Color("a9b2b4"))
		_quad("sheet", _v(a, y + 3.18), _v(b, y + 3.18), _v(b + o, y + 2.58), _v(a + o, y + 2.58), -n, Color("7c8588"))
		_bar("steel", _v(a + o * 0.92, y + 2.5), _v(b + o * 0.92, y + 2.5), 0.06, 0.08, Color("6d7577"))


func _kiosk(c: Vector2, y: float, l: float, w: float) -> void:
	_block("wall", c, Vector2.RIGHT, l, w, y - 0.4, y + 2.8, Color("d8d2c2"), true)
	_block("cast", c, Vector2.RIGHT, l + 0.7, w + 0.8, y + 2.8, y + 2.98, Color("b9b4a6"), true)
	var f := c + Vector2(0, w * 0.5 + 0.012)
	for k in 2:
		var p := f + Vector2(-2.2 + 2.9 * k, 0)
		_panel("trim", p - Vector2(1.15, 0), p + Vector2(1.15, 0), y + 1.0, y + 2.25, Vector2(0, 1), Color("3b3a36"))
		_block("wood", p + Vector2(0, 0.2), Vector2.RIGHT, 2.5, 0.42, y + 0.94, y + 1.0, Color("7b5a42"))
		for b in 9:
			var q := p + Vector2(-0.95 + 0.24 * b, 0.12)
			var bottle: Color = [Color("8fb7c9"), Color("b5793a"), Color("5f8c52"), Color("c94f42")][b % 4]
			_tube("trim", _v(q, y + 1.0), _v(q, y + 2.0), [[0.0, 0.035], [0.15, 0.035], [0.20, 0.014], [0.25, 0.014], [0.25, 0.0]], bottle, 7)
	_panel("trim", f + Vector2(2.6, 0), f + Vector2(3.5, 0), y, y + 2.1, Vector2(0, 1), MAROON)
	_wood_sign(f + Vector2(-0.7, 0.04), y + 2.33, Vector2(0, 1), 1.8, 0.4, ["Nước giải khát"])


func _cafe_table(p: Vector2, y: float, col: Color) -> void:
	_block("wood", p, Vector2.RIGHT, 1.5, 0.75, y + 0.70, y + 0.75, col, true)
	for s: float in [-0.62, 0.62]:
		_block("wood", p + Vector2(s, 0), Vector2.DOWN, 0.6, 0.06, y, y + 0.70, col.darkened(0.2))
	for s: float in [-0.68, 0.68]:
		_block("wood", p + Vector2(0, s), Vector2.RIGHT, 1.4, 0.30, y + 0.42, y + 0.47, col, true)
		for e: float in [-0.55, 0.55]:
			_block("wood", p + Vector2(e, s), Vector2.DOWN, 0.28, 0.05, y, y + 0.42, col.darkened(0.2))


func _picnic(p: Vector2, y: float) -> void:
	_cafe_table(p, y, Color("e8e6df"))


func _folded_umbrella(p: Vector2, y: float) -> void:
	_tube("cast", _v(p, y), _v(p, y + 1.0), [[0.0, 0.26], [0.09, 0.24], [0.09, 0.0]], Color("b7b2a6"), 12)
	_tube("steel", _v(p, y), _v(p, y + 3.0), [[0.0, 0.025], [2.85, 0.025]], Color("d9d9d4"), 6)
	_tube("plain", _v(p, y + 1.15), _v(p, y + 3.0), [[0.0, 0.05], [0.10, 0.13], [0.75, 0.10], [0.80, 0.085], [0.88, 0.11], [1.55, 0.03], [1.62, 0.0]], Color("eceae2"), 9)


func _swing(p: Vector2, y: float, az: float) -> void:
	var f := _az(az)
	var d := f.orthogonal()
	var white := Color("e9e9e4")
	for s: float in [-1.0, 1.0]:
		for e: float in [-0.55, 0.55]:
			_strut(_v(p + d * s * 0.95 + f * e, y), _v(p + d * s * 0.85, y + 2.0), 0.06, white)
		_strut(_v(p + d * s * 0.6 - f * 0.05, y + 0.5), _v(p + d * s * 0.6, y + 1.95), 0.02, Color("8a8f90"))
	_strut(_v(p - d * 0.95, y + 2.0), _v(p + d * 0.95, y + 2.0), 0.07, white)
	_block("wood", p, d, 1.25, 0.45, y + 0.45, y + 0.50, white, true)
	for k in 4:
		_block("wood", p - f * (0.24 + 0.02 * k), d, 1.25, 0.03, y + 0.56 + 0.13 * k, y + 0.65 + 0.13 * k, white)
	_quad("plain", _v(p - d * 0.95 - f * 0.6, y + 2.02), _v(p + d * 0.95 - f * 0.6, y + 2.02), _v(p + d * 0.95 + f * 0.6, y + 2.14), _v(p - d * 0.95 + f * 0.6, y + 2.14), Vector3.UP, Color("d9ded7"))


## Ống nhòm bỏ xu trên trụ.
func _binocular(p: Vector2, y: float, az: float) -> void:
	var f := _d3(_az(az))
	var x := f.cross(Vector3.UP)
	var col := Color("52656b")
	_tube("steel", _v(p, y), _v(p, y + 1.3), [[0.0, 0.17], [0.05, 0.16], [0.06, 0.055], [1.05, 0.055], [1.06, 0.11], [1.16, 0.11], [1.16, 0.0]], col, 12)
	var o := _v(p, y + 1.33)
	_cube("trim", Transform3D(Basis(x, Vector3.UP, -f), o), Vector3(0.34, 0.24, 0.24), col.lightened(0.1))
	for s: float in [-0.085, 0.085]:
		_tube("trim", o + x * s - f * 0.26, o + x * s + f * 0.4, [[0.0, 0.0], [0.0, 0.035], [0.12, 0.04], [0.12, 0.065], [0.55, 0.075], [0.55, 0.06], [0.52, 0.0]], col, 10)
	_wall_hit(_v(p, y) - x * 0.1, _v(p, y) + x * 0.1, 1.4)


## Bàn tròn và ba ghế nan sẫm.
func _round_set(p: Vector2, y: float) -> void:
	_tube("wood", _v(p, y), _v(p, y + 1.0), [[0.0, 0.22], [0.03, 0.20], [0.04, 0.05], [0.68, 0.05], [0.69, 0.42], [0.73, 0.42], [0.73, 0.0]], DARK_WOOD, 16)
	_wall_hit(_v(p - Vector2(0.3, 0), y), _v(p + Vector2(0.3, 0), y), 0.73)
	for k in 3:
		var d := Vector2.from_angle(TAU * k / 3.0 + p.x)
		var q := p + d * 0.88
		_block("wood", q, d, 0.48, 0.50, y + 0.40, y + 0.45, Color("4d3a30"), true)
		for s in 5:
			_block("wood", q + d * 0.25 + d.orthogonal() * (-0.2 + 0.1 * s), d, 0.03, 0.05, y + 0.45, y + 0.92, Color("4d3a30"))
		_block("wood", q + d * 0.25, d, 0.04, 0.52, y + 0.88, y + 0.94, Color("3d2e27"))
		for s: float in [-0.2, 0.2]:
			_block("wood", q + d.orthogonal() * s, d, 0.46, 0.04, y, y + 0.40, Color("3d2e27"))


# ---------- đài quan sát phía tây ----------

func _west() -> void:
	var w: Dictionary = fort.west
	var c := _g(w.c)
	var r := float(w.r)
	var y := float(w.y) + 0.05
	_disc_at("gravel", c, r, y, Color("94886f"), true, 32)
	var rail := PackedVector2Array()
	for k in 15:
		rail.append(c + _az(158.0 + 222.0 * k / 14.0) * (r - 0.1))
	_pipe_rail(rail, y)
	for k in 26: # đá tai mèo quanh mép vực
		var az := _rng.randf_range(160.0, 385.0)
		var p := c + _az(az) * _rng.randf_range(r + 0.3, r + 2.6)
		var s := _rng.randf_range(0.45, 1.25)
		_boulder(_v(p, terrain.surface_at(p.x, p.y) + s * 0.15), s)
	for az: float in [215.0, 262.0, 312.0]:
		var p := c + _az(az) * (r - 1.35)
		var d := _az(az).orthogonal()
		for k in 3:
			_block("wood", p + _az(az) * (-0.15 + 0.15 * k), d, 1.6, 0.12, y + 0.42, y + 0.46, GREEN_PAINT.lightened(0.12))
			_block("wood", p - _az(az) * 0.27, d, 1.6, 0.03, y + 0.54 + 0.14 * k, y + 0.64 + 0.14 * k, GREEN_PAINT.lightened(0.12))
		for s: float in [-0.68, 0.68]:
			_block("steel", p + d * s, d, 0.05, 0.44, y, y + 0.42, GREEN_PAINT.darkened(0.2))
			_block("steel", p + d * s - _az(az) * 0.24, d, 0.05, 0.05, y, y + 0.95, GREEN_PAINT.darkened(0.2))
		_solid(_v(p - d * 0.8 - _az(az) * 0.2, y + 0.45), _v(p + d * 0.8 - _az(az) * 0.2, y + 0.45), _v(p + d * 0.8 + _az(az) * 0.2, y + 0.45), _v(p - d * 0.8 + _az(az) * 0.2, y + 0.45))
	_binocular(c + _az(238.0) * (r - 0.75), y, 262.0)
	_wood_sign(c + _az(20.0) * (r - 0.9), y + 1.15, _az(70.0), 2.1, 0.62, ["ĐÀI QUAN SÁT PHÍA TÂY", "The West Observatory"], 1.15)
	var sp := c + _az(152.0) * (r - 0.7)
	_block("rubble", sp, _az(40.0).orthogonal(), 1.5, 0.45, y - 0.2, y + 0.55, STONE, true)
	_black_plaque(_v(sp, y + 1.0), _az(40.0), 1.3, 0.85, [["CỨ ĐIỂM 177", 1.4], ["Pháo đài Thần công Cát Bà", 1.0], ["", 0.3], ["Nhìn ra cảng, thị trấn", 0.8], ["và vịnh Cát Bà", 0.8]])


func _boulder(p: Vector3, s: float) -> void:
	var turn := _rng.randf() * TAU
	var rings := [[-0.5, 0.55], [-0.1, 0.62], [0.45, 0.45], [0.85, 0.16]]
	const N := 7
	var pts := []
	for e: Array in rings:
		var row := []
		for k in N:
			var a := turn + TAU * k / N
			var q := float(e[1]) * _rng.randf_range(0.78, 1.18)
			row.append(p + Vector3(cos(a) * q, float(e[0]) * _rng.randf_range(0.85, 1.1), sin(a) * q * 0.8) * s)
		pts.append(row)
	var col := Color("85827b").darkened(_rng.randf() * 0.25)
	for i in rings.size() - 1:
		for k in N:
			var a: Vector3 = pts[i][k]
			var b: Vector3 = pts[i][(k + 1) % N]
			var c: Vector3 = pts[i + 1][(k + 1) % N]
			var d: Vector3 = pts[i + 1][k]
			for t: Array in [[a, b, c], [a, c, d]]:
				var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
				if n.dot((t[0] + t[1] + t[2]) / 3.0 - p) < 0.0:
					n = -n
				_tri("gravel", t[0], t[1], t[2], n, col.darkened(0.1 * _rng.randf()))
				_hit.append_array(t)
	for k in range(1, N - 1):
		_tri("gravel", pts[-1][0], pts[-1][k], pts[-1][k + 1], Vector3.UP, col.lightened(0.05))


# ---------- tượng, cây bụi, đường thử ----------

func _soldiers() -> void:
	var scene: PackedScene = load("res://characters/fort_soldiers.glb")
	if scene == null:
		return
	var src := scene.instantiate()
	var paint := StandardMaterial3D.new() # sơn dầu trên xi măng
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.42
	var g: Dictionary = fort.gun1
	var c := _g(g.c)
	var y := float(g.floor)
	var h := _az(float(g.az))
	var x := -h.orthogonal() if (-h.orthogonal()).dot(Vector2(_d3(h).cross(Vector3.UP).x, _d3(h).cross(Vector3.UP).z)) > 0.0 else h.orthogonal()
	var breech := c - h * 1.95
	var list := [
		["nap_dan", breech - h * 1.35 - x * 0.35, y + 0.08, h * 0.95 + x * 0.25],
		["ngam", c + x * 0.80 - h * 0.30, y + 0.80, h],
		["phat_co", c - x * 0.86 + h * 0.10, y + 0.80, h * 0.8 - x * 0.3],
		["tro_phao", c - x * 1.05 - h * 1.45, y, x * 0.8 + h * 0.7],
		["kinh", c + x * 3.35 + h * 1.5, y, x * 0.55 + h * 0.8],
	]
	var m: Dictionary = fort.museum
	_o = _g(m.c)
	_u = _g(m.u).normalized()
	_n = _u.orthogonal() if _u.orthogonal().y < 0.0 else -_u.orthogonal()
	list.append(["dung", _p(-1.75, -2.3), float(m.y) + 0.19, _n])
	list.append(["dung", _p(5.2, -2.3), float(m.y) + 0.19, _n + _u * 0.2])
	for e: Array in list:
		var node := src.find_child(e[0], true, false) as MeshInstance3D
		if node == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Statue_" + str(e[0])
		mi.mesh = node.mesh
		mi.material_override = paint
		var f: Vector2 = Vector2(e[3]).normalized()
		mi.transform = Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)), _v(e[1], e[2]))
		mi.visibility_range_end = 260.0
		add_child(mi)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cap := CylinderShape3D.new()
		cap.radius = 0.26
		cap.height = 1.75
		shape.shape = cap
		shape.position = Vector3.UP * 0.88
		body.add_child(shape)
		mi.add_child(body)
	src.free()


## Bụi cây và dứa dại quanh hố pháo, hào, nhà: để trống lối đi.
func _plants_around(leaf_mat: Material) -> void:
	var clear: Array[PackedVector2Array] = []
	for h in fort.holes:
		clear.append_array(Geometry2D.offset_polygon(_game_ring(h), 0.75))
	for key in ["terrace", "turn", "shelter", "mouths"]:
		clear.append_array(Geometry2D.offset_polygon(_game_ring(fort[key].ring), 0.5))
	for k in footprints(fort):
		clear.append_array(Geometry2D.offset_polygon(_game_ring(k.ring), 0.7))
	var lines := []
	for r in fort.roads:
		lines.append([_game_ring(r.points), float(r.width) * 0.5 + 0.55])
	for s in fort.stairs:
		lines.append([_game_ring(s.p), float(s.w) * 0.5 + 0.55])
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://data/focus_layers.json")).roads:
		if r.id == "way/627332723:0":
			lines.append([_game_ring(r.points), float(r.width) * 0.5 + 0.8])
	var rounds := [[fort.airport.c, float(fort.airport.r) + 1.0], [fort.show.c, float(fort.show.r) + 0.5], [fort.west.c, float(fort.west.r) + 0.4], [fort.ring.c, float(fort.ring.r) + 0.8]]
	for n in fort.nests:
		rounds.append([n.c, float(n.r) + 0.7])
	var ok := func(p: Vector2) -> bool:
		for e: Array in rounds:
			if p.distance_to(_g(e[0])) < float(e[1]):
				return false
		for poly in clear:
			if Geometry2D.is_point_in_polygon(p, poly):
				return false
		for e: Array in lines:
			var l: PackedVector2Array = e[0]
			for i in l.size() - 1:
				if Geometry2D.get_closest_point_to_segment(p, l[i], l[i + 1]).distance_to(p) < float(e[1]):
					return false
		return true
	var shrubs: Array[Transform3D] = []
	var spiky: Array[Transform3D] = []
	var zones := [[fort.gun1.c, 6.0, 16.0, 150], [fort.gun2.c, 6.6, 15.0, 190], [fort.show.c, 5.0, 10.0, 50], [fort.airport.c, 14.6, 20.0, 150], [fort.museum.c, 4.0, 17.0, 120], [[697.0, -433.0], 2.0, 15.0, 130],
		[fort.depot.c, 3.0, 11.0, 70], [fort.west.c, 5.8, 11.0, 70], [fort.ring.c, 7.4, 12.0, 60], [[772.0, -424.0], 1.0, 12.0, 90], [[640.0, -478.0], 1.0, 18.0, 90], [[600.0, -480.0], 1.0, 22.0, 150]]
	for z: Array in zones:
		for k in int(z[3]):
			var p := _g(z[0]) + Vector2.from_angle(_rng.randf() * TAU) * sqrt(lerpf(float(z[1]) * float(z[1]), float(z[2]) * float(z[2]), _rng.randf()))
			if not ok.call(p):
				continue
			var s := _rng.randf_range(0.7, 1.6)
			var t := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), _v(p, terrain.surface_at(p.x, p.y) - 0.08))
			if _rng.randf() < 0.13:
				spiky.append(t)
			else:
				shrubs.append(t)
	_instances("Shrubs", _shrub_mesh(), shrubs, leaf_mat, Color(0.60, 0.68, 0.55), 190.0)
	_instances("Pandanus", _proto(_pandanus), spiky, _mats["leaf"], Color("7d9c55"), 190.0)


func _pandanus() -> void:
	for k in 22:
		var a := TAU * k / 22.0 * 2.62
		var lean := 0.35 + 0.045 * k
		var u := Vector3(cos(a), 0, sin(a))
		var o := u.cross(Vector3.UP) * 0.045
		var p0 := Vector3(0, 0.12, 0)
		var p1 := u * 0.45 * lean + Vector3.UP * (1.05 - 0.25 * lean)
		var p2 := u * 1.15 * lean + Vector3.UP * (1.25 - 0.85 * lean)
		var n := (Vector3.UP + u * 0.4).normalized()
		_quad("_", p0 - o, p0 + o, p1 + o, p1 - o, n, Color(0.75, 0.8, 0.7))
		_tri("_", p1 - o, p1 + o, p2, n, Color.WHITE)


## Đường cho tests/check_catco.gd đi thử: mọi lối đi, bốn đoạn hào, hầm chữ U, kho đạn, bậc lên sân bay, phòng truyền thống.
func _walk_lines() -> void:
	for r in fort.roads:
		var p := PackedVector3Array()
		for q in r.profile:
			p.append(Vector3(q[0], float(q[2]) + 0.05, -float(q[1])))
		walk_paths.append(["lối " + str(r.id), p])
	var at := func(list: Array) -> PackedVector3Array:
		var p := PackedVector3Array()
		for q: Array in list:
			p.append(Vector3(q[0], q[2], -float(q[1])))
		return p
	var tr := func(id: String, back := false) -> Array:
		var t := _trench_of(id)
		var p := []
		for k in t.p.size():
			p.append([t.p[k][0], t.p[k][1], t.floor[k]])
		if back:
			p.reverse()
		return p
	var g1: Dictionary = fort.gun1
	var g2: Dictionary = fort.gun2
	var ring := func(g: Dictionary, r: float, a0: float, a1: float) -> Array:
		var p := []
		var n := ceili(absf(a1 - a0) / 15.0)
		for k in n + 1:
			var d := _az(lerpf(a0, a1, float(k) / n))
			p.append([g.c[0] + d.x * r, g.c[1] - d.y * r, g.floor])
		return p
	walk_paths.append(["hào bắc -> hố pháo 1", at.call(tr.call("g1-bac", true) + ring.call(g1, 3.4, 10.0, 70.0))])
	walk_paths.append(["hào bắc -> hố pháo 2 -> hào đông", at.call(tr.call("g2-bac", true) + ring.call(g2, 3.7, 0.0, 45.0) + tr.call("g2-dong"))])
	walk_paths.append(["hào đông -> hố pháo 2 -> hào nam -> khu trưng bày đạn", at.call(tr.call("g2-dong", true) + ring.call(g2, 3.7, 50.0, 160.0) + tr.call("g2-nam") + [[751.6, -442.6, fort.show.y]])])
	var s: Dictionary = fort.stairs[0]
	walk_paths.append(["khu trưng bày đạn -> bậc -> sân bay", at.call([[752.4, -443.0, s.y[0]], [s.p[0][0], s.p[0][1], s.y[0]], [s.p[1][0], s.p[1][1], s.y[1]], [s.p[2][0], s.p[2][1], s.y[2]], [s.p[3][0], s.p[3][1], s.y[3]], [736.0, -446.0, fort.airport.y]])])
	var t: Dictionary = fort.tunnel
	walk_paths.append(["hầm chữ U", at.call([[688.0, -426.6, t.y], [t.a[0][0], t.a[0][1], t.y], [t.a[1][0], t.a[1][1], t.hall], [694.6, -438.4, t.hall], [700.6, -438.0, t.hall], [t.b[1][0], t.b[1][1], t.hall], [t.b[0][0], t.b[0][1], t.y], [703.2, -425.4, t.y]])])
	var d: Dictionary = fort.depot
	walk_paths.append(["kho đạn", at.call([[d.c[0], d.c[1] + 2.4, d.y], [d.c[0], d.c[1] - 4.2, d.y]])])
	_o = _g(fort.museum.c)
	_u = _g(fort.museum.u).normalized()
	_n = _u.orthogonal() if _u.orthogonal().y < 0.0 else -_u.orthogonal()
	var m := PackedVector3Array()
	var ym := float(fort.museum.y)
	for q: Array in [[-5.2, 4.7, 0.0], [-5.2, 3.6, 0.09], [-5.2, 2.2, 0.18], [-5.2, 0.0, 0.18], [5.2, 0.0, 0.18], [5.2, 2.2, 0.18], [5.2, 3.6, 0.09], [5.2, 4.7, 0.0]]:
		m.append(_q(q[0], q[1], ym + float(q[2])))
	walk_paths.append(["phòng truyền thống", m])


func _visitors() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1910
	for e: Array in [[fort.gun1.c, 6.3, 60.0, fort.gun1.rim, 2], [fort.gun2.c, 3.9, 205.0, fort.gun2.floor, 2], [fort.airport.c, 5.0, 40.0, fort.airport.y, 3], [fort.ring.c, 2.2, 260.0, fort.ring.y, 2], [fort.west.c, 1.0, 90.0, fort.west.y, 2], [fort.show.c, 2.7, 30.0, fort.show.y, 2]]:
		var p := _g(e[0]) + _az(float(e[2])) * float(e[1])
		Crowd.add_group(_v(p, float(e[3]) + 0.05), int(e[4]), rng, ["nam_tre", "nu_tre", "nam_so_mi", "nu_vay"])
