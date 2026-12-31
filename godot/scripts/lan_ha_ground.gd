class_name LanHaGround
extends Node3D
## Mặt đất vịnh Lan Hạ (data/lan_ha.bin, tools/lan_ha/build.py): lưới 3,75 m chia khối 240 m, nạp dần quanh người chơi.
## Thay các ô DEM 30 m thuộc vịnh; mép ngoài trùng lưới 30 m. Vách, khe đá, đáy biển là ESTIMATED (DEM 30 m không đo được vách).
## Ba mức: khối gần 3,75 m kèm hàm ếch sát nước và va chạm, khối vừa 7,5 m, mảng xa 960 m vẽ lưới 15 m.

const N := 64
const STEP := 3.75
const SIZE := 240.0
const BLOCK := 4 # khối mỗi mảng xa
const SEA := -0.25
const NEAR := 300.0 # m: lưới 3,75 m
const MID := 1100.0 # m: lưới 7,5 m
const SOLID := 230.0 # m: có va chạm
const KEEP := 70.0 # m: khoảng trễ để khối không đổi qua đổi lại

class Chunk:
	var ci := 0
	var cj := 0
	var own := PackedByteArray() # 8 byte = 64 bit, ô 30 m
	var h := PackedByteArray() # u16: (cao độ + 12) * 250
	var rock := PackedByteArray()
	var sand := PackedByteArray()
	var pave := PackedByteArray()
	var trees := PackedByteArray() # 4 x u16: x cm, z cm, cao độ, cỡ * 30000
	var state := 3 # mức đang vẽ: 0, 1, 3 = chưa có (mảng xa vẽ thay)
	var want := 3
	var solid := false
	var want_solid := false
	var job := -1
	var made := {} # kết quả của luồng phụ
	var node: Node3D
	var body: StaticBody3D

class Block:
	var key := Vector2i.ZERO
	var chunks: Array[Chunk] = []
	var mesh: MeshInstance3D
	var trees: MultiMeshInstance3D
	var job := -1
	var made := {}
	var fine := false

var x0 := 0.0
var z_top := 0.0
var ncx := 0
var ncz := 0
var material: ShaderMaterial
var tree_meshes: Array = [] # [gần, vừa, xa, rất xa]
var tunnels: Array = [] # {a, b: Vector2 (Godot x, z), half, top}
var tree_scale := 1.0 # tầm cây theo mức đồ họa
var _chunks: Array[Chunk] = []
var _grid: Array = [] # ncx * ncz, null nếu biển sâu
var _blocks := {}
var _noise := FastNoiseLite.new()
var _last := Vector3.INF
var _wait := 0.0


static func open() -> LanHaGround:
	if not FileAccess.file_exists("res://data/lan_ha.bin"):
		return null
	var g := LanHaGround.new()
	g._load(FileAccess.get_file_as_bytes("res://data/lan_ha.bin"))
	return g


func _load(raw: PackedByteArray) -> void:
	ncx = raw.decode_u32(4)
	ncz = raw.decode_u32(8)
	var count := raw.decode_u32(12)
	x0 = raw.decode_float(16)
	z_top = raw.decode_float(20)
	_grid.resize(ncx * ncz)
	_noise.seed = 44
	_noise.frequency = 0.075
	_noise.fractal_octaves = 2
	var v := (N + 1) * (N + 1)
	for k in count:
		var o := 24 + k * 20
		var c := Chunk.new()
		c.ci = raw.decode_u16(o)
		c.cj = raw.decode_u16(o + 2)
		var at := raw.decode_u32(o + 12)
		var data := raw.slice(at, at + raw.decode_u32(o + 16)).decompress(raw.decode_u32(o + 8), FileAccess.COMPRESSION_DEFLATE)
		c.own = data.slice(0, 8)
		c.h = data.slice(8, 8 + v * 2)
		c.rock = data.slice(8 + v * 2, 8 + v * 3)
		c.sand = data.slice(8 + v * 3, 8 + v * 4)
		c.pave = data.slice(8 + v * 4, 8 + v * 5)
		c.trees = data.slice(8 + v * 5)
		_chunks.append(c)
		_grid[c.cj * ncx + c.ci] = c
		var key := Vector2i(c.ci / BLOCK, c.cj / BLOCK)
		if not _blocks.has(key):
			_blocks[key] = Block.new()
			_blocks[key].key = key
		_blocks[key].chunks.append(c)


func _chunk_at(x: float, z: float) -> Chunk:
	var i := floori((x - x0) / SIZE)
	var j := floori((z + z_top) / SIZE)
	if i < 0 or j < 0 or i >= ncx or j >= ncz:
		return null
	return _grid[j * ncx + i]


## Ô 30 m chứa điểm Godot (x, z) thuộc vịnh.
func owns(x: float, z: float) -> bool:
	var c := _chunk_at(x, z)
	if c == null: # biển sâu ngoài lưới DEM cũ
		return x > x0 and x < x0 + ncx * SIZE and z > -z_top and z < -z_top + ncz * SIZE and (x > 6420.0 or z > 1720.0)
	var a := int((x - x0 - c.ci * SIZE) / 30.0)
	var b := int((z + z_top - c.cj * SIZE) / 30.0)
	return (c.own[b] >> a) & 1 == 1


## Hạ mặt đất xuống `floor_y` trong khung game [x tây, z bắc, x đông, z nam] và bỏ cây ở đó: DEM 30 m kéo núi lấn qua chỗ đã vẽ riêng (hai đảo trước bến Bèo).
func sink(r: Array, floor_y := -8.0) -> void:
	var top := int((floor_y + 12.0) * 250.0)
	for c in _chunks:
		var o := Vector2(x0 + c.ci * SIZE, z_top - c.cj * SIZE)
		if o.x > float(r[2]) or o.x + SIZE < float(r[0]) or o.y < float(r[3]) or o.y - SIZE > float(r[1]):
			continue
		for j in N + 1:
			for i in N + 1:
				var p := Vector2(o.x + i * STEP, o.y - j * STEP)
				var q := (j * (N + 1) + i) * 2
				if p.x > float(r[0]) and p.x < float(r[2]) and p.y < float(r[1]) and p.y > float(r[3]) and c.h.decode_u16(q) > top:
					c.h.encode_u16(q, top)
		var kept := PackedByteArray()
		for q in range(0, c.trees.size(), 8):
			var p := Vector2(o.x + c.trees.decode_u16(q) * 0.01, o.y - c.trees.decode_u16(q + 2) * 0.01)
			if not (p.x > float(r[0]) and p.x < float(r[2]) and p.y < float(r[1]) and p.y > float(r[3])):
				kept.append_array(c.trees.slice(q, q + 8))
		c.trees = kept


func height(x: float, z: float) -> float:
	for t: Dictionary in tunnels: # trong lòng hang: đáy nước, không phải đỉnh núi phía trên
		var p := Vector2(x, z)
		if absf(p.x - t.a.x) < 160.0 and absf(p.y - t.a.y) < 160.0 and p.distance_to(Geometry2D.get_closest_point_to_segment(p, t.a, t.b)) < t.half:
			return minf(-5.0, surface(x, z))
	return surface(x, z)


## Mặt núi, kể cả phía trên hang xuyên nước.
func surface(x: float, z: float) -> float:
	var c := _chunk_at(x, z)
	if c == null:
		return -12.0
	var u := (x - x0 - c.ci * SIZE) / STEP
	var v := (z + z_top - c.cj * SIZE) / STEP
	var i := mini(int(u), N - 1)
	var j := mini(int(v), N - 1)
	var k := j * (N + 1) + i
	var a := _y(c, k)
	var b := _y(c, k + 1)
	var d := _y(c, k + N + 1)
	var e := _y(c, k + N + 2)
	u -= i
	v -= j
	if u + v <= 1.0:
		return a + (b - a) * u + (d - a) * v
	return e + (d - e) * (1.0 - u) + (b - e) * (1.0 - v)


func mask(x: float, z: float, what: String) -> int:
	var c := _chunk_at(x, z)
	if c == null:
		return 0
	var i := roundi((x - x0 - c.ci * SIZE) / STEP)
	var j := roundi((z + z_top - c.cj * SIZE) / STEP)
	return (c.get(what) as PackedByteArray)[j * (N + 1) + i]


static func _y(c: Chunk, k: int) -> float:
	return c.h.decode_u16(k * 2) * 0.004 - 12.0


## Cao độ theo chỉ số lưới của khối, sang được khối bên cạnh.
func _yy(c: Chunk, i: int, j: int) -> float:
	if i >= 0 and j >= 0 and i <= N and j <= N:
		return c.h.decode_u16((j * (N + 1) + i) * 2) * 0.004 - 12.0
	var a := c.ci + (-1 if i < 0 else 1 if i > N else 0)
	var b := c.cj + (-1 if j < 0 else 1 if j > N else 0)
	if a >= 0 and b >= 0 and a < ncx and b < ncz:
		var o: Chunk = _grid[b * ncx + a]
		if o != null:
			return o.h.decode_u16(((j - (b - c.cj) * N) * (N + 1) + i - (a - c.ci) * N) * 2) * 0.004 - 12.0
		return -12.0
	return c.h.decode_u16((clampi(j, 0, N) * (N + 1) + clampi(i, 0, N)) * 2) * 0.004 - 12.0


## Dựng mảng xa ngay (chạy song song), phần gần nạp trong follow().
func build(terrain_material: ShaderMaterial, meshes: Array) -> void:
	material = terrain_material
	tree_meshes = meshes
	var list: Array = _blocks.values()
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void: _make_block(list[k]), list.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for b: Block in list:
		var mi := MeshInstance3D.new()
		mi.name = "Xa_%d_%d" % [b.key.x, b.key.y]
		mi.mesh = _mesh_of([b.made.arrays], b.made.lods)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(x0 + (b.key.x + 0.5) * BLOCK * SIZE, 0.0, -z_top + (b.key.y + 0.5) * BLOCK * SIZE)
		b.mesh = mi
		b.made = {}
		add_child(mi)


func _make_block(b: Block) -> void:
	var out := _new_arrays()
	var center := Vector3(x0 + (b.key.x + 0.5) * BLOCK * SIZE, 0.0, -z_top + (b.key.y + 0.5) * BLOCK * SIZE)
	for c in b.chunks:
		_grid_mesh(c, 4, out, center, 9.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out[0]
	arrays[Mesh.ARRAY_NORMAL] = out[1]
	arrays[Mesh.ARRAY_COLOR] = out[2]
	arrays[Mesh.ARRAY_INDEX] = out[3]
	b.made = {"arrays": out, "lods": MeshLod.of(arrays)}


static func _new_arrays() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]


func _mesh_of(parts: Array, lods := {}) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for p: Array in parts:
		if p[3].is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = p[0]
		arrays[Mesh.ARRAY_NORMAL] = p[1]
		arrays[Mesh.ARRAY_COLOR] = p[2]
		arrays[Mesh.ARRAY_INDEX] = p[3]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


func corner(c: Chunk) -> Vector3:
	return Vector3(x0 + c.ci * SIZE, 0.0, -z_top + c.cj * SIZE)


## Lưới của một khối với bước w ô, nối vào `out`; `skirt` = diềm dọc mép che khe giữa hai mức.
func _grid_mesh(c: Chunk, w: int, out: Array, origin: Vector3, skirt: float) -> void:
	var verts: PackedVector3Array = out[0]
	var norms: PackedVector3Array = out[1]
	var cols: PackedColorArray = out[2]
	var idx: PackedInt32Array = out[3]
	var base := verts.size()
	var o := corner(c) - origin
	var world := corner(c)
	var m := N / w
	var row := m + 1
	var s := STEP * w
	var hs := PackedFloat32Array()
	hs.resize(row * row)
	for j in row:
		for i in row:
			hs[j * row + i] = _y(c, j * w * (N + 1) + i * w)
	for j in row:
		for i in row:
			var k := j * row + i
			var h := hs[k]
			var l := hs[k - 1] if i > 0 else _yy(c, -w, j * w)
			var r := hs[k + 1] if i < m else _yy(c, N + w, j * w)
			var t := hs[k - row] if j > 0 else _yy(c, i * w, -w)
			var b := hs[k + row] if j < m else _yy(c, i * w, N + w)
			var g := Vector2((r - l) / (2.0 * s), (b - t) / (2.0 * s))
			var q := (j * w * (N + 1)) + i * w
			var rock := c.rock[q] / 255.0
			var p := Vector3(o.x + i * s, h, o.z + j * s)
			if w == 1 and h > 1.5 and rock > 0.3: # vách lồi lõm theo chiều ngang, có chỗ hơi ngả ra ngoài
				var steep := g.length()
				if steep > 0.9:
					var d := _noise.get_noise_3d(world.x + i * s, h * 0.55, world.z + j * s) * 3.4 * rock * clampf((steep - 0.9) * 1.2, 0.0, 1.0) * clampf((h - 1.5) / 4.0, 0.0, 1.0)
					p.x += g.x / steep * d
					p.z += g.y / steep * d
			verts.append(p)
			norms.append(Vector3(-g.x, 1.0, -g.y).normalized())
			cols.append(Color(c.sand[q] / 255.0, rock, c.pave[q] / 255.0, 1.0))
	var per := 8 / w # số bước lưới trong một ô 30 m
	var full := true
	for v in c.own:
		full = full and v == 255
	var cuts := _cuts_of(c)
	for j in m:
		for i in m:
			var a := j * row + i
			if hs[a] < -11.9 and hs[a + 1] < -11.9 and hs[a + row] < -11.9 and hs[a + row + 1] < -11.9:
				continue
			if not full and (c.own[j / per] >> (i / per)) & 1 == 0:
				continue
			if not cuts.is_empty() and _is_cut(cuts, Vector2(world.x + (i + 0.5) * s, world.z + (j + 0.5) * s), minf(minf(hs[a], hs[a + 1]), minf(hs[a + row], hs[a + row + 1])), maxf(maxf(hs[a], hs[a + 1]), maxf(hs[a + row], hs[a + row + 1]))):
				continue
			a += base
			idx.append_array([a, a + 1, a + row, a + 1, a + row + 1, a + row])
	# Diềm bốn mép (chỉ phần trên mặt nước).
	for side in 4:
		for i in m:
			var a := i
			var b := i + 1
			if side == 1:
				a = (i + 1) * row - 1 + 0
				b = a + row
			elif side == 2:
				a = m * row + i + 1
				b = a - 1
			elif side == 3:
				a = (i + 1) * row
				b = a - row
			if maxf(hs[a], hs[b]) < -4.0:
				continue
			if not full:
				var ii := clampi((mini(a % row, b % row)) / per, 0, 7)
				var jj := clampi((mini(a / row, b / row)) / per, 0, 7)
				if (c.own[jj] >> ii) & 1 == 0:
					continue
			var n := verts.size()
			for q: int in [a, b]:
				verts.append(verts[base + q])
				norms.append(norms[base + q])
				cols.append(cols[base + q])
				verts.append(verts[base + q] + Vector3.DOWN * skirt)
				norms.append(norms[base + q])
				cols.append(cols[base + q])
			idx.append_array([n, n + 1, n + 2, n + 2, n + 1, n + 3])
	out[0] = verts
	out[1] = norms
	out[2] = cols
	out[3] = idx


func _cuts_of(c: Chunk) -> Array:
	var o := corner(c)
	var box := Rect2(o.x, o.z, SIZE, SIZE).grow(12.0)
	return tunnels.filter(func(t: Dictionary) -> bool: return box.intersects(Rect2(t.a, Vector2.ZERO).expand(t.b).grow(8.0)))


func _is_cut(cuts: Array, p: Vector2, lo: float, hi: float) -> bool:
	for t: Dictionary in cuts:
		if lo < t.top + 0.5 and hi > -1.6 and p.distance_to(Geometry2D.get_closest_point_to_segment(p, t.a - (t.b - t.a).normalized() * 14.0, t.b + (t.b - t.a).normalized() * 14.0)) < t.half + 1.2:
			return true
	return false


## Mép vách sát nước: gờ đá nhô ra, phía dưới lõm vào (hàm ếch), dọc theo đường mực nước của lưới gần.
func _notches(c: Chunk, out: Array) -> void:
	var o := corner(c)
	var cuts := _cuts_of(c)
	for j in N:
		for i in N:
			var k := j * (N + 1) + i
			var h := [_y(c, k) - SEA, _y(c, k + 1) - SEA, _y(c, k + N + 1) - SEA, _y(c, k + N + 2) - SEA]
			var wet := int(h[0] < 0.0) + int(h[1] < 0.0) + int(h[2] < 0.0) + int(h[3] < 0.0)
			if wet == 0 or wet == 4 or (c.own[j / 8] >> (i / 8)) & 1 == 0:
				continue
			if c.sand[k] > 90 or c.pave[k] > 60 or c.pave[k + N + 2] > 60:
				continue
			var at := [Vector2(i, j), Vector2(i + 1, j), Vector2(i, j + 1), Vector2(i + 1, j + 1)]
			for tri: Array in [[0, 1, 2], [1, 3, 2]]:
				var pts: Array[Vector2] = []
				var inside := Vector2.ZERO
				for e in 3:
					var a: int = tri[e]
					var b: int = tri[(e + 1) % 3]
					if h[a] >= 0.0:
						inside = at[a]
					if (h[a] < 0.0) != (h[b] < 0.0):
						pts.append(at[a].lerp(at[b], h[a] / (h[a] - h[b])))
				if pts.size() == 2:
					if (pts[1] - pts[0]).cross(inside - pts[0]) < 0.0:
						pts.reverse()
					if not cuts.is_empty() and _is_cut(cuts, Vector2(o.x + pts[0].x * STEP, o.z + pts[0].y * STEP), 0.0, 1.0):
						continue
					_lip(c, o, pts[0], pts[1], out)


func _lip(c: Chunk, o: Vector3, p: Vector2, q: Vector2, out: Array) -> void:
	var a := _profile(c, o, p)
	var b := _profile(c, o, q)
	if a.is_empty() or b.is_empty():
		return
	var verts: PackedVector3Array = out[0]
	var norms: PackedVector3Array = out[1]
	var cols: PackedColorArray = out[2]
	var idx: PackedInt32Array = out[3]
	for s in 4:
		var n := verts.size()
		for prof: Array in [a, b]:
			for e in 2:
				verts.append(prof[0][s + e])
				norms.append(prof[1][s + e])
				cols.append(Color(0.0, 1.0, 0.0, [1.0, 1.0, 1.0, 0.75, 0.25][s + e]))
		# n, n+1 của a; n+2, n+3 của b; đất nằm bên phải hướng a -> b
		idx.append_array([n, n + 1, n + 2, n + 2, n + 1, n + 3])
	out[0] = verts
	out[1] = norms
	out[2] = cols
	out[3] = idx


## Mặt cắt gờ đá tại một điểm mép nước: [các điểm từ trên xuống, pháp tuyến].
func _profile(c: Chunk, o: Vector3, p: Vector2) -> Array:
	var i := int(p.x)
	var j := int(p.y)
	var f := p - Vector2(i, j)
	var g := Vector2.ZERO
	for t: Array in [[0, 0, (1.0 - f.x) * (1.0 - f.y)], [1, 0, f.x * (1.0 - f.y)], [0, 1, (1.0 - f.x) * f.y], [1, 1, f.x * f.y]]:
		if t[2] > 0.0:
			g += Vector2(_yy(c, i + t[0] + 1, j + t[1]) - _yy(c, i + t[0] - 1, j + t[1]), _yy(c, i + t[0], j + t[1] + 1) - _yy(c, i + t[0], j + t[1] - 1)) * t[2] / (2.0 * STEP)
	var steep := g.length()
	if steep < 0.35:
		return []
	var up := g / steep # hướng vào đất
	var w := Vector2(o.x + p.x * STEP, o.z + p.y * STEP)
	var big := smoothstep(0.35, 1.1, steep) * clampf(0.78 + _noise.get_noise_2d(w.x * 0.5, w.y * 0.5) * 0.9, 0.12, 1.35)
	var n1 := _noise.get_noise_2d(w.x * 2.2 + 90.0, w.y * 2.2)
	var n2 := _noise.get_noise_2d(w.x * 4.0, w.y * 4.0 + 50.0)
	var prof := [Vector2(2.9, 2.9 * steep + 0.1), Vector2(0.7 - n1 * 0.6, 3.5 + n1), Vector2(-1.0 - n2 * 0.7, 2.35 + n1 * 0.5), Vector2(-0.75 - n1 * 0.5, 1.25 + n2 * 0.55), Vector2(1.5, 0.95)]
	prof[0].y = maxf(prof[0].y, 2.5)
	var pts := PackedVector3Array()
	var ns := PackedVector3Array()
	for v: Vector2 in prof:
		var d := v.x * (big if v.x < 0.0 else maxf(big, 0.6))
		pts.append(Vector3(w.x + up.x * d - o.x, SEA + v.y * maxf(big, 0.35), w.y + up.y * d - o.z))
	for v: Vector2 in [Vector2(-0.75, 0.66), Vector2(-0.9, 0.45), Vector2(-1.0, 0.0), Vector2(-0.6, -0.8), Vector2(-0.1, -1.0)]:
		ns.append(Vector3(up.x * v.x, v.y, up.y * v.x).normalized())
	return [pts, ns]


## Phần nặng của một khối, chạy ở luồng phụ.
func _make(c: Chunk, lod: int, solid: bool) -> void:
	var made := {"lod": lod, "solid": solid}
	var ground := _new_arrays()
	_grid_mesh(c, 1 if lod == 0 else 2, ground, corner(c), 1.5 if lod == 0 else 4.0)
	made.arrays = ground
	if lod == 0:
		var lip := _new_arrays()
		_notches(c, lip)
		made.lip = lip
		if solid:
			var faces := PackedVector3Array()
			for part: Array in [ground, lip]:
				var v: PackedVector3Array = part[0]
				for k: int in part[3]:
					faces.append(v[k])
			if not faces.is_empty():
				var shape := ConcavePolygonShape3D.new()
				shape.set_faces(faces)
				made.shape = shape
	made.trees = _tree_buffer([c], corner(c), 1, 1.0)
	c.made = made


func _tree_buffer(chunks: Array, origin: Vector3, every: int, grow: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	for c: Chunk in chunks:
		var o := corner(c) - origin
		var n := c.trees.size() / 8 / every
		var cuts := _cuts_of(c)
		for k in n:
			var q := k * 8
			var tx := c.trees.decode_u16(q)
			var tz := c.trees.decode_u16(q + 2)
			if not cuts.is_empty() and c.trees.decode_u16(q + 4) < 4600 and _is_cut(cuts, Vector2(corner(c).x + tx * 0.01, corner(c).z + tz * 0.01), 0.0, 1.0):
				continue
			var s := c.trees.decode_u16(q + 6) / 30000.0 * grow
			var a := float((tx * 7 + tz * 13) % 628) * 0.01
			var wide := s * 1.22 # cây trên núi đá thấp và xòe, tán sát đất
			var ca := cos(a) * wide
			var sa := sin(a) * wide
			var sy := s * (0.66 + 0.28 * float((tx * 3 + tz) % 100) * 0.01)
			buf.append_array([ca, 0.0, sa, o.x + tx * 0.01, 0.0, sy, 0.0, c.trees.decode_u16(q + 4) * 0.004 - 12.0 - 3.3 * sy, -sa, 0.0, ca, o.z + tz * 0.01])
	return buf


func _trees(mesh: Mesh, buf: PackedFloat32Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = buf.size() / 12
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi


## Bớt cây khi ở xa: giữ 1/every số cây (đã xáo sẵn khi dựng), tán to lên cho rừng vẫn khép.
static func _thin(buf: PackedFloat32Array, every: int, grow: float) -> PackedFloat32Array:
	var out := buf.slice(0, maxi(buf.size() / 12 / every, 1) * 12)
	for k in out.size():
		if k % 4 != 3:
			out[k] *= grow
	return out


func _distance(c: Chunk, p: Vector3) -> float:
	var o := corner(c)
	return Vector2(maxf(maxf(o.x - p.x, p.x - o.x - SIZE), 0.0), maxf(maxf(o.z - p.z, p.z - o.z - SIZE), 0.0)).length()


## Gọi mỗi khung hình với vị trí người xem. Nhảy xa (dịch chuyển) thì dựng xong phần gần ngay trong khung đó.
func follow(p: Vector3, delta: float) -> void:
	var jump := _last == Vector3.INF or p.distance_to(_last) > 150.0
	_wait -= delta
	if jump or _wait <= 0.0:
		_wait = 0.3
		_last = p
		_plan(p)
	_collect(jump)
	_start(p, jump)
	if jump:
		_collect(true)


func _plan(p: Vector3) -> void:
	for b: Block in _blocks.values():
		var o := Vector2(x0 + b.key.x * BLOCK * SIZE, -z_top + b.key.y * BLOCK * SIZE)
		var d := Vector2(maxf(maxf(o.x - p.x, p.x - o.x - BLOCK * SIZE), 0.0), maxf(maxf(o.y - p.z, p.z - o.y - BLOCK * SIZE), 0.0)).length()
		var fine := d < MID + (200.0 if b.fine else 0.0)
		b.fine = fine
		for c in b.chunks:
			if not fine:
				c.want = 3
				c.want_solid = false
				if c.state != 3 and c.job < 0:
					_drop(c)
				continue
			var dc := _distance(c, p)
			c.want = 0 if dc < NEAR + (KEEP if c.state == 0 else 0.0) else 1
			c.want_solid = dc < SOLID + (KEEP if c.solid else 0.0)
		var far := d < 2600.0 * tree_scale
		if far and b.trees == null and b.job < 0:
			b.job = WorkerThreadPool.add_task(func() -> void: b.made = {"trees": _tree_buffer(b.chunks, Vector3(o.x, 0.0, o.y), 4, 1.62)})
		elif not far and b.trees != null and d > 2900.0 * tree_scale:
			b.trees.queue_free()
			b.trees = null


func _start(p: Vector3, all: bool) -> void:
	var list: Array[Chunk] = []
	var busy := 0
	for c in _chunks:
		if c.job >= 0:
			busy += 1
		elif c.want != 3 and (c.want != c.state or (c.want_solid and not c.solid)):
			list.append(c)
	if list.is_empty() or (busy >= 3 and not all):
		return
	list.sort_custom(func(a: Chunk, b: Chunk) -> bool: return _distance(a, p) < _distance(b, p))
	for c: Chunk in list.slice(0, list.size() if all else 3 - busy):
		var lod: int = c.want
		var solid: bool = c.want_solid
		c.job = WorkerThreadPool.add_task(func() -> void: _make(c, lod, solid), true)


func _collect(all: bool) -> void:
	var left := 1000 if all else 2
	for c in _chunks:
		if c.job < 0 or left == 0:
			continue
		if not all and not WorkerThreadPool.is_task_completed(c.job):
			continue
		WorkerThreadPool.wait_for_task_completion(c.job)
		c.job = -1
		left -= 1
		_show(c)
	for b: Block in _blocks.values():
		if b.job >= 0 and (all or WorkerThreadPool.is_task_completed(b.job)):
			WorkerThreadPool.wait_for_task_completion(b.job)
			b.job = -1
			b.trees = _trees(tree_meshes[3], b.made.trees)
			b.made = {}
			b.trees.name = "RungXa_%d_%d" % [b.key.x, b.key.y]
			b.trees.position = Vector3(x0 + b.key.x * BLOCK * SIZE, 0.0, -z_top + b.key.y * BLOCK * SIZE)
			b.trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(b.trees)
		var ready := b.fine
		for c in b.chunks:
			ready = ready and c.state != 3
		b.mesh.visible = not ready
		for c in b.chunks:
			if c.node != null:
				c.node.visible = ready
		if b.trees != null:
			b.trees.visible = not ready


func _drop(c: Chunk) -> void:
	if c.node != null:
		c.node.queue_free()
	c.node = null
	if c.body != null:
		c.body.queue_free()
	c.body = null
	c.solid = false
	c.state = 3


func _show(c: Chunk) -> void:
	var made := c.made
	c.made = {}
	if c.want == 3:
		_drop(c)
		return
	var old := c.node
	var node := Node3D.new()
	node.name = "Khoi_%d_%d" % [c.ci, c.cj]
	node.position = corner(c)
	var parts := [made.arrays]
	if made.has("lip"):
		parts.append(made.lip)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_of(parts)
	node.add_child(mi)
	if not made.trees.is_empty():
		var far := 1000.0 * tree_scale
		if made.lod == 0:
			var ends := [45.0 * tree_scale, 170.0 * tree_scale, far]
			for q in 3:
				var t := _trees(tree_meshes[q], made.trees if q < 2 else _thin(made.trees, 2, 1.26))
				t.visibility_range_begin = 0.0 if q == 0 else ends[q - 1]
				t.visibility_range_end = ends[q]
				if q != 1:
					t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(t)
		else:
			var t := _trees(tree_meshes[2], _thin(made.trees, 2, 1.26))
			t.visibility_range_end = far
			t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(t)
			if made.trees.size() >= 48:
				var f := _trees(tree_meshes[3], _thin(made.trees, 4, 1.62))
				f.visibility_range_begin = far
				f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(f)
	add_child(node)
	if old != null:
		old.queue_free()
	c.node = node
	c.state = made.lod
	if c.body != null:
		c.body.queue_free()
		c.body = null
	c.solid = made.solid
	if made.has("shape"):
		var body := StaticBody3D.new()
		body.name = "Nen_%d_%d" % [c.ci, c.cj]
		body.position = corner(c)
		var col := CollisionShape3D.new()
		col.shape = made.shape
		body.add_child(col)
		_stems(body, made.trees)
		add_child(body)
		c.body = body


## Thân cây trên đảo: gốc mẫu chôn sâu 3,3 (cỡ 1) dưới mặt đất nên chỉ phần nhô lên chắn đường.
func _stems(body: StaticBody3D, buf: PackedFloat32Array) -> void:
	for k in range(0, buf.size(), 12):
		var tall := buf[k + 5]
		Solids.add_trunk(body, Vector3(buf[k + 3], buf[k + 7] + 3.1 * tall, buf[k + 11]), 0.22 * Vector2(buf[k], buf[k + 8]).length(), 2.6 * tall)


func _exit_tree() -> void:
	for c in _chunks:
		if c.job >= 0:
			WorkerThreadPool.wait_for_task_completion(c.job)
			c.job = -1
	for b: Block in _blocks.values():
		if b.job >= 0:
			WorkerThreadPool.wait_for_task_completion(b.job)
			b.job = -1
