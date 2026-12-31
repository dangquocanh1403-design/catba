class_name Solids
extends Node3D
## Va chạm cho những thứ nhìn thấy mà trước v82 còn đi xuyên qua được: thân cây trồng bằng MultiMesh, cột, biển báo, tường, khối nhà vẽ gộp.
## Cây: nơi trồng gọi Solids.trunks(...) ngay lúc dựng map. Phần vẽ gộp: data/solids.json do tools/solids.py dò trên map thật.
## Mỗi mục trong solids.json gắn với một lưới (đường dẫn node, mặt, số đỉnh, khung bao); lưới đã sửa hay đã xóa thì mục đó tự bỏ qua, không để lại khối vô hình.

const CELL := 48.0 # m, mỗi ô một thân tĩnh
const TALL := 3.4 # m: thân cây chắn tới đây, tán lá phía trên vẫn chui qua được

const REACH := 80.0 # m quanh người chơi có thân cây thật; ngoài tầm thì chỉ nhớ vị trí (cả đảo có hơn 370.000 cây)
const KEEP := 140.0 # m: xa hơn thì gỡ

static var _wood := {} # ô -> PackedFloat32Array [x, y, z gốc, bán kính, cao] từng cây
static var _posts := {} # ô -> PackedFloat32Array [x, z, bán kính, cao độ gốc] cột, bảng nhỏ trong solids.json
static var _live := {} # ô -> StaticBody3D đang có va chạm
static var _sticks := {} # (bán kính, cao) đã làm tròn -> CylinderShape3D

var main: Node
var trunk_count := 0
var part_count := 0
var stale := PackedStringArray() # lưới đã đổi so với solids.json: chạy lại tools/solids.py
var _at := Vector2i(1 << 20, 0)


## Gọi một lần ở đầu main._ready: các danh sách là static nên phải dọn khi dựng lại cảnh.
static func reset() -> void:
	_wood.clear()
	_posts.clear()
	_live.clear()


## Đăng ký thân cây. `radius`: bán kính thân ở tầm ngực, `height`: chiều cao thân, đều ở cỡ 1 (nhân theo cỡ từng cây).
static func trunks(list: Array, radius: float, height := 5.0) -> void:
	for t: Transform3D in list:
		var o := t.origin
		var key := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
		if not _wood.has(key):
			_wood[key] = PackedFloat32Array()
		_wood[key].append_array([o.x, o.y, o.z, radius * t.basis.x.length(), minf(height * t.basis.y.length(), TALL)])


## Gắn một thân cây vào `body`. `foot`: gốc cây theo hệ của body.
static func add_trunk(body: StaticBody3D, foot: Vector3, radius: float, height: float) -> void:
	var key := Vector2i(clampi(roundi(radius / 0.04), 2, 30), clampi(roundi(height / 0.4), 3, 9))
	if not _sticks.has(key):
		var c := CylinderShape3D.new()
		c.radius = key.x * 0.04
		c.height = key.y * 0.4
		_sticks[key] = c
	var id := body.create_shape_owner(body)
	body.shape_owner_set_transform(id, Transform3D(Basis.IDENTITY, foot + Vector3.UP * (key.y * 0.2 - 0.1)))
	body.shape_owner_add_shape(id, _sticks[key])


## Thân cây quanh một điểm: camera của người chơi bỏ qua để không giật mỗi khi có cái cây lọt vào giữa.
static func near(p: Vector3) -> Array[RID]:
	var out: Array[RID] = []
	for x in range(floori((p.x - 9.0) / CELL), floori((p.x + 9.0) / CELL) + 1):
		for z in range(floori((p.z - 9.0) / CELL), floori((p.z + 9.0) / CELL) + 1):
			if _live.has(Vector2i(x, z)):
				out.append((_live[Vector2i(x, z)] as StaticBody3D).get_rid())
	return out


## Nắn tuyến người đi bộ (crowd.gd) vòng qua gốc cây, chân cột; người đứng yên thì nhích ra. `wide`: nửa bề ngang người.
static func dodge(path: PackedVector3Array, wide := 0.3) -> PackedVector3Array:
	var seen := {}
	var near_ := PackedFloat32Array() # mọi vật quanh tuyến, để lối vòng không đâm vào vật bên cạnh
	var hits := PackedFloat32Array() # vật nằm ngay trên tuyến
	for i in path.size():
		var a := path[i]
		var b := path[mini(i + 1, path.size() - 1)]
		for list: PackedFloat32Array in _around(a, b):
			for k in range(0, list.size(), 4):
				var c := Vector2(list[k], list[k + 1])
				if absf(list[k + 3] - a.y) > 2.5 and absf(list[k + 3] - b.y) > 2.5:
					continue
				var room := list[k + 2] + wide
				var gap := Geometry2D.get_closest_point_to_segment(c, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(c)
				if gap < room + 2.0 and not seen.has(c):
					seen[c] = false
					near_.append_array(list.slice(k, k + 4))
				if gap < room and not seen[c]:
					seen[c] = true
					hits.append_array(list.slice(k, k + 4))
	for k in range(0, hits.size(), 4):
		path = _bend(path, Vector2(hits[k], hits[k + 1]), hits[k + 2] + wide, near_, wide)
	return path


## Thay phần tuyến nằm trong vòng tròn (c, room) bằng cung bao ngoài, chọn phía thoáng hơn rồi mới tới phía ngắn hơn.
static func _bend(path: PackedVector3Array, c: Vector2, room: float, others: PackedFloat32Array, wide: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var enter := Vector3.INF # chỗ tuyến bắt đầu lọt vào vòng
	var last := path.size() - 1
	if Vector2(path[0].x, path[0].z).distance_to(c) < room:
		enter = _push(path[0], c, room, path[mini(1, last)])
	else:
		out.append(path[0])
	for i in last:
		var a := Vector2(path[i].x, path[i].z)
		var d := Vector2(path[i + 1].x, path[i + 1].z) - a
		var qa := d.length_squared()
		var qb := (a - c).dot(d)
		var disc := qb * qb - qa * ((a - c).length_squared() - room * room)
		if qa > 1e-8 and disc > 0.0:
			var t0 := (-qb - sqrt(disc)) / qa
			var t1 := (-qb + sqrt(disc)) / qa
			if enter == Vector3.INF and t0 >= 0.0 and t0 < 1.0:
				enter = path[i].lerp(path[i + 1], t0)
			if enter != Vector3.INF and t1 > 0.0 and t1 <= 1.0:
				out.append_array(_arc(enter, path[i].lerp(path[i + 1], t1), c, room, others, wide))
				enter = Vector3.INF
		if enter == Vector3.INF:
			out.append(path[i + 1])
	if enter != Vector3.INF: # tuyến kết thúc trong vòng: dừng ở mép
		if last == 0:
			out.append(enter)
		else:
			out.append_array(_arc(enter, _push(path[last], c, room, path[last - 1]), c, room, others, wide))
	return out


static func _push(p: Vector3, c: Vector2, room: float, toward: Vector3) -> Vector3:
	var away := Vector2(p.x, p.z) - c
	if away.length() < 0.02:
		away = Vector2(toward.x - p.x, toward.z - p.z)
	if away.length() < 0.02:
		away = Vector2.RIGHT
	var q := c + away.normalized() * (room + 0.05)
	return Vector3(q.x, p.y, q.y)


static func _arc(from: Vector3, to: Vector3, c: Vector2, room: float, others: PackedFloat32Array, wide: float) -> PackedVector3Array:
	var a0 := (Vector2(from.x, from.z) - c).angle()
	var short := angle_difference(a0, (Vector2(to.x, to.z) - c).angle())
	var best := PackedVector3Array()
	var best_bad := 1 << 20
	for turn: float in [short, short - signf(short) * TAU if short != 0.0 else TAU]:
		var n := maxi(1, ceili(absf(turn) / (PI / 5.0)))
		var line := PackedVector3Array([from])
		var bad := 0
		for k in n: # đỉnh đa giác ngoại tiếp: đoạn thẳng nối hai đỉnh vẫn nằm ngoài vòng
			var out := Vector2.from_angle(a0 + turn * (k + 0.5) / n)
			var p := c + out * (room / cos(turn / n * 0.5) + 0.05)
			for m in 6: # vật đứng sát nhau: lùi thêm tới khi thoát cả cụm
				if not _tight(p, others, wide):
					break
				p += out * 0.12
			if _tight(p, others, wide):
				bad += 1
			line.append(Vector3(p.x, lerpf(from.y, to.y, (k + 0.5) / n), p.y))
		line.append(to)
		if bad < best_bad:
			best = line
			best_bad = bad
	return best


static func _tight(p: Vector2, list: PackedFloat32Array, wide: float) -> bool:
	for k in range(0, list.size(), 4):
		if Vector2(list[k], list[k + 1]).distance_to(p) < list[k + 2] + wide:
			return true
	return false


## Các danh sách [x, z, bán kính, cao độ gốc] ở những ô mà đoạn a-b đi qua.
static func _around(a: Vector3, b: Vector3) -> Array:
	var out := []
	for x in range(floori((minf(a.x, b.x) - 1.5) / CELL), floori((maxf(a.x, b.x) + 1.5) / CELL) + 1):
		for z in range(floori((minf(a.z, b.z) - 1.5) / CELL), floori((maxf(a.z, b.z) + 1.5) / CELL) + 1):
			var key := Vector2i(x, z)
			if _posts.has(key):
				out.append(_posts[key])
			if _wood.has(key):
				var w: PackedFloat32Array = _wood[key]
				var l := PackedFloat32Array()
				for i in range(0, w.size(), 5):
					l.append_array([w[i], w[i + 2], w[i + 3], w[i + 1]])
				out.append(l)
	return out


## `root`: main, để tìm lưới theo đường dẫn trong solids.json và biết người chơi ở đâu.
func build(root: Node, parts := true) -> void:
	main = root
	process_physics_priority = -100 # trước nhân vật và xe: nhảy tới chỗ mới là có cây chắn ngay
	for key: Vector2i in _wood:
		trunk_count += _wood[key].size() / 5
	if parts and FileAccess.file_exists("res://data/solids.json"):
		_parts(root, JSON.parse_string(FileAccess.get_file_as_string("res://data/solids.json")).meshes)


func _physics_process(_delta: float) -> void:
	if main.player == null:
		return
	follow(main.player.global_position)


## Dựng thân cây quanh `p`, gỡ ở nơi đã xa. Chỉ làm việc khi sang ô khác.
func follow(p: Vector3) -> void:
	var step := Vector2i(floori(p.x / 12.0), floori(p.z / 12.0))
	if step == _at:
		return
	_at = step
	var n := ceili(REACH / CELL)
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for x in range(c.x - n, c.x + n + 1):
		for z in range(c.y - n, c.y + n + 1):
			var key := Vector2i(x, z)
			if _wood.has(key) and not _live.has(key) and _gap(key, p) < REACH:
				grow(key)
	for key: Vector2i in _live.keys():
		if _gap(key, p) > KEEP:
			_live[key].queue_free()
			_live.erase(key)


static func _gap(key: Vector2i, p: Vector3) -> float:
	var lo := Vector2(key) * CELL
	return Vector2(p.x, p.z).distance_to(Vector2(p.x, p.z).clamp(lo, lo + Vector2(CELL, CELL)))


func grow(key: Vector2i) -> void:
	var body := StaticBody3D.new()
	body.name = "Trunks_%d_%d" % [key.x, key.y]
	var w: PackedFloat32Array = _wood[key]
	for i in range(0, w.size(), 5):
		add_trunk(body, Vector3(w[i], w[i + 1], w[i + 2]), w[i + 3], w[i + 4])
	_live[key] = body
	add_child(body)


## Lưới còn nằm đúng chỗ lúc dò không (khung bao [thấp nhất, cao nhất], m).
static func _same(mi: MeshInstance3D, box: Array) -> bool:
	var b := mi.global_transform * mi.mesh.get_aabb()
	return b.position.distance_to(Vector3(box[0], box[1], box[2])) < 0.03 and b.end.distance_to(Vector3(box[3], box[4], box[5])) < 0.03


## Hai mảnh sát nhau (biển chữ A gồm hai tấm) gộp thành một vòng tròn, nếu không người đi bị nắn vào giữa hai tấm.
static func _add_post(list: PackedFloat32Array, at: Vector2, r: float, y: float) -> void:
	for k in range(0, list.size(), 4):
		var c := Vector2(list[k], list[k + 1])
		var gap := c.distance_to(at)
		if gap < 0.5 and absf(list[k + 3] - y) < 1.0:
			var big := maxf(maxf(list[k + 2], r), (gap + list[k + 2] + r) * 0.5)
			var mid := (c + at) * 0.5 if gap + minf(r, list[k + 2]) > maxf(r, list[k + 2]) else (c if list[k + 2] > r else at)
			list[k] = mid.x
			list[k + 1] = mid.y
			list[k + 2] = big
			return
	list.append_array([at.x, at.y, r, y])


func _parts(root: Node, list: Array) -> void:
	var old := {} # lưới -> đã có mục khớp
	for m: Dictionary in list:
		var mi := root.get_node_or_null(NodePath(str(m.path))) as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh.get_surface_count() <= int(m.surface) or not mi.is_visible_in_tree() \
				or (mi.mesh as ArrayMesh).surface_get_array_len(int(m.surface)) != int(m.verts) or not _same(mi, m.box):
			if not old.has(m.path + ":" + str(int(m.surface))):
				old[m.path + ":" + str(int(m.surface))] = false
			continue
		old[m.path + ":" + str(int(m.surface))] = true # một lưới có thể có mục cho hai phiên bản: chỉ cần một mục khớp
		var body := StaticBody3D.new()
		body.name = "Solid_" + str(mi.name).validate_node_name()
		for b: Array in m.get("boxes", []): # x, z, góc, nửa dài, nửa rộng, đáy, đỉnh
			var box := BoxShape3D.new()
			box.size = Vector3(float(b[3]) * 2.0, float(b[6]) - float(b[5]), float(b[4]) * 2.0)
			var id := body.create_shape_owner(body)
			body.shape_owner_set_transform(id, Transform3D(Basis(Vector3.UP, float(b[2])), Vector3(b[0], (float(b[5]) + float(b[6])) * 0.5, b[1])))
			body.shape_owner_add_shape(id, box)
			if float(b[3]) < 0.5:
				var key := Vector2i(floori(float(b[0]) / CELL), floori(float(b[1]) / CELL))
				if not _posts.has(key):
					_posts[key] = PackedFloat32Array()
				_add_post(_posts[key], Vector2(b[0], b[1]), Vector2(b[3], b[4]).length(), b[5])
			part_count += 1
		if m.has("tris"): # khối lõm (cổng vòm, chòi, tượng): dùng đúng tam giác nhìn thấy
			var faces := PackedVector3Array()
			var v: Array = m.tris
			for i in range(0, v.size(), 3):
				faces.append(Vector3(v[i], v[i + 1], v[i + 2]))
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			var id := body.create_shape_owner(body)
			body.shape_owner_add_shape(id, shape)
			part_count += 1
		add_child(body)
	for key: String in old:
		if not old[key]:
			stale.append(key)
	if not stale.is_empty():
		print("Va chạm: %d lưới đã đổi, chạy lại tools/solids.py: %s" % [stale.size(), ", ".join(stale.slice(0, 4))])
