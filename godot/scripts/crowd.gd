class_name Crowd
extends Node3D
## Người đi dạo, người chợ, học sinh (TRANG TRÍ, không phải dữ liệu). Các phần khác của bản đồ gọi Crowd.add() lúc dựng,
## main.gd gọi build() một lần. Mỗi kiểu người có ba bản lưới, mỗi bản là một MultiMesh; người nào dùng bản nào tính lại
## theo khoảng cách tới camera, người ngoài khung hình không vẽ. Dựng lại lưới: tools/make-crowd.py.

const RANGES := [11.0, 38.0, 130.0] # m: bản gần, vừa, xa
## [bản lưới, tên, đổ bóng]. Bóng dùng bản lưới nhẹ hơn một bậc: nhìn như nhau mà bớt nhiều tam giác.
const PARTS := [[0, "gan", 0], [1, "vua", 0], [2, "xa", 0], [1, "bong_gan", 3], [2, "bong_vua", 3]]
const PAUSE := 1.3 # m: người đi dạo dừng lại khi nhân vật đứng chắn trước mặt
const SHY := 0.75 # m: khoảng tránh thêm hai bên khi có xe chạy tới
const SHIRTS := [Color("f2f2ee"), Color("b23a3a"), Color("35689f"), Color("d8b04a"), Color("4a4c50"), Color("d59ab0"), Color("5c8f6c"), Color("a9c0d2"), Color("7c5a86")]

const ADULTS := ["nam_tre", "nu_tre", "nam_so_mi", "nu_vay", "nam_tre", "nu_tre", "co_cho"]

const POLICE := ["ca_nam", "ca_nu", "csgt"]
const CALLED := 22.0 # m: công an trong tầm này chạy tới can thiệp khi có đánh nhau
## Công an đi tuần trong phố: [kiểu, x, z (thế giới)]. Người đi dạo gần điểm đó nhất đổi thành công an, nên lối đi đã thử sẵn và không thêm người nào.
const BEAT := [["ca_nam", -90.8, 591.1], ["ca_nu", 50.5, 447.4], ["ca_nam", -17.1, 864.4], ["ca_nam", 185.7, 346.1], # trục Xanh ra biển, đài phun nước
	["csgt", -673.7, -1086.9], ["csgt", -704.9, -235.1], ["ca_nu", -869.4, -305.8], ["ca_nam", 1132.4, -500.4]] # Cái Giá, Tùng Thu, bãi Tùng Thu, Bến Bèo

## Xe tông người đi đường (v101, luật tự đặt). Học sinh, trẻ em luôn tránh kịp, không bao giờ bị tông.
const RUSH := 4.5 # m/s (16 km/h): xe chạy chậm hơn thì người lớn vẫn bước tránh kịp
const LEAP := 2.4 # m/s: người lớn giật mình nhảy tránh xe chạy nhanh
const HIT_MOST := 14 # nhiều nhất bấy nhiêu người tách riêng khi có xe tông

static var _queue: Array = []

const CROWDED := 9 # nhiều nhất bấy nhiêu người tách riêng cùng lúc

var player: Node3D
var brawlers: Array[Brawler] = [] # người đang đánh nhau, bỏ chạy
var shared: NetScene # chơi mạng: người đi dạo theo giờ chung, người tách riêng báo cho máy khác
var fleet: Object # scripts/fleet.gd, main.gd gán; chưa có thì xe không tông được ai
var fast: Array[Vehicle] = [] # xe đang lao nhanh có thể tông người, tính lại mỗi nhịp vật lý
var _people: Array[Dictionary] = []
var _meshes := {} # kiểu -> MultiMeshInstance3D theo PARTS
var _info: Dictionary
var _held := [] # giữ sẵn trong bộ nhớ, khỏi đọc lại từ đĩa mỗi lần tách một người
var _tick := 0
var _last_eye := Vector3.INF
var _near: Array[int] = [] # người trong tầm nhìn, cập nhật vài lần mỗi giây


## path: một điểm thì đứng yên quay mặt theo yaw, từ hai điểm thì đi tới lui. talk: đứng nói chuyện.
## yaw theo Godot: 0 nhìn về -Z. bag: màu cặp cho học sinh (áo học sinh luôn trắng).
static func add(kind: String, path: PackedVector3Array, yaw := 0.0, talk := false, color := Color.WHITE, scale := 1.0) -> void:
	_queue.append([kind, path, yaw, talk, color, scale])


## Nhóm 2-3 người lớn đứng quay mặt vào nhau nói chuyện.
static func add_group(at: Vector3, n: int, rng: RandomNumberGenerator, kinds := ADULTS) -> void:
	var turn := rng.randf() * TAU
	for i in n:
		var a := turn + TAU * i / n + rng.randf_range(-0.25, 0.25)
		var p := at + Vector3(sin(a), 0, cos(a)) * (0.5 if n == 2 else 0.62)
		add(kinds[rng.randi() % kinds.size()], PackedVector3Array([p]), a, rng.randf() < 0.6, SHIRTS[rng.randi() % SHIRTS.size()])


static func is_police(kind: String) -> bool:
	return kind in POLICE


static func _post_police() -> void:
	for b: Array in BEAT:
		var best := -1
		var near := 40.0
		for i in _queue.size():
			var path: PackedVector3Array = _queue[i][1]
			var walks := path[0].distance_to(path[-1]) > 6.0
			var d := Vector2(path[0].x - b[1], path[0].z - b[2]).length()
			if d < near and walks and _queue[i][0] in ADULTS and _queue[i][5] == 1.0:
				near = d
				best = i
		if best >= 0:
			_queue[best][0] = b[0]
			_queue[best][4] = Color.WHITE


func build() -> void:
	_post_police()
	_info = JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json"))
	var raw := FileAccess.get_file_as_bytes("res://data/crowd.u8")
	var mx: Dictionary = _info.matrix
	var bones := ImageTexture.create_from_image(Image.create_from_data(int(mx.width), int(mx.height), false, Image.FORMAT_RGBAF, _cut(raw, mx.data)))
	var total := {}
	for q in _queue:
		total[q[0]] = int(total.get(q[0], 0)) + 1
	for kind: String in total:
		var sets := []
		var lods := {}
		for part: Array in PARTS:
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/crowd.gdshader")
			mat.set_shader_parameter("atlas", load("res://characters/crowd_%s.webp" % kind))
			mat.set_shader_parameter("bones", bones)
			mat.set_shader_parameter("smooth_pose", part[0] == 0)
			mat.set_shader_parameter("uniform_shirt", bool(_info.people[kind].pupil))
			if not lods.has(part[0]):
				lods[part[0]] = _mesh(raw, _info.people[kind].lods[part[0]])
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = lods[part[0]]
			mm.instance_count = total[kind]
			mm.visible_instance_count = 0
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%s" % [kind, part[1]]
			mmi.multimesh = mm
			mmi.material_override = mat
			mmi.cast_shadow = part[2]
			mmi.visible = false
			add_child(mmi)
			sets.append(mmi)
		_meshes[kind] = sets
	var rng := RandomNumberGenerator.new()
	rng.seed = 3107
	for q in _queue:
		var path := Solids.dodge(q[1])
		var kind: Dictionary = _info.people[q[0]]
		var pace := rng.randf_range(0.85, 1.12)
		var len_ := 0.0
		for i in path.size() - 1:
			len_ += path[i].distance_to(path[i + 1])
		_people.append({kind = q[0], path = path, len = len_, d = rng.randf() * len_, way = 1.0 if rng.randf() < 0.5 else -1.0, yaw = float(q[2]), pos = path[0],
			scale = float(q[5]) * rng.randf_range(0.97, 1.03), color = q[4], pace = pace, phase = rng.randf(), rest = "noi" if q[3] else "dung",
			d0 = 0.0, lag = 0.0, walking = len_ > 0.5, speed = float(kind.speed) * pace, clips = kind.clips})
	for p in _people:
		p.d0 = p.d if p.way > 0.0 else 2.0 * p.len - p.d
		var box_ := AABB(p.path[0], Vector3.ZERO)
		for q: Vector3 in p.path:
			box_ = box_.expand(q)
		p.mid = box_.get_center()
		p.reach = box_.size.length() * 0.5
	_queue.clear()


## Dựng sẵn hình người tách riêng của mọi kiểu lúc còn nạp map (khoảng 0,1 giây), khỏi khựng lúc xe tông vào nhóm đông.
func prepare() -> void:
	_held = [load("res://characters/player.glb"), load("res://characters/fight.res")]
	for kind: String in _meshes:
		var b := Brawler.new()
		b.setup(self, {"kind": kind, "scale": 1.0, "color": Color.WHITE, "yaw": 0.0}, player as Player)
		if not has_node("MauNguoi"): # vật mẫu ẩn cho scripts/warm_up.gd dịch sẵn shader
			var mi := MeshInstance3D.new()
			mi.name = "MauNguoi"
			mi.mesh = Brawler._shapes[kind].mesh
			mi.material_override = b.paint()
			mi.visible = false
			add_child(mi)
		b.free()


static func _cut(raw: PackedByteArray, at: Array) -> PackedByteArray:
	return raw.slice(int(at[0]), int(at[0]) + int(at[1]))


func _mesh(raw: PackedByteArray, d: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var fv := _cut(raw, d.v).to_float32_array()
	var fn := _cut(raw, d.nrm).to_float32_array()
	var fu := _cut(raw, d.uv).to_float32_array()
	for i in int(d.n):
		v.append(Vector3(fv[i * 3], fv[i * 3 + 1], fv[i * 3 + 2]))
		n.append(Vector3(fn[i * 3], fn[i * 3 + 1], fn[i * 3 + 2]))
		uv.append(Vector2(fu[i * 2], fu[i * 2 + 1]))
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = _cut(raw, d.bi)
	a[Mesh.ARRAY_CUSTOM1] = _cut(raw, d.bw)
	a[Mesh.ARRAY_CUSTOM2] = _cut(raw, d.c)
	a[Mesh.ARRAY_INDEX] = _cut(raw, d.f).to_int32_array()
	var m := ArrayMesh.new()
	var fmt := 0
	for shift in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT]:
		fmt |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << shift
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fmt)
	return m


func count() -> int:
	return _people.size()


func _process(delta: float) -> void:
	if _people.is_empty():
		return
	_tick += 1
	if _tick % 12 == 0 or _eye().distance_squared_to(_last_eye) > 100.0:
		_find_near()
		for b in brawlers.duplicate():
			if b.far_off():
				rejoin(b)
	_step(delta)


## Người nào trong tầm 130 m thì cho đi và ghi vào đúng MultiMesh; ngoài tầm thì đứng im, không tốn gì.
func _find_near() -> void:
	_last_eye = _eye()
	_near.clear()
	for i in _people.size():
		if shared != null and _people[i].walking and not _people[i].has("solo") and (_people[i].mid as Vector3).distance_to(_last_eye) < 145.0 + float(_people[i].reach):
			_walk(_people[i], 0.0)
		if (_people[i].pos as Vector3).distance_squared_to(_last_eye) < 145.0 * 145.0:
			_near.append(i)


func _physics_process(_delta: float) -> void:
	if fleet == null:
		return
	_find_fast()
	for car in fast:
		var v := car.planar()
		for i in _near:
			var p := _people[i]
			if p.has("solo") or bool(_info.people[p.kind].pupil):
				continue
			var at: Vector3 = p.pos + p.get("dodge", Vector3.ZERO)
			if at.distance_squared_to(car.global_position) < 100.0 and in_way(car, v, at) and _room_for_one():
				var b := _solo(p)
				b.run_over(car, v)
				scare(b)


## Xe người chơi lái, xe đang trôi không người lái, xe NPC bị húc văng khỏi làn. Xe NPC chạy đúng làn thì người luôn tránh kịp.
func _find_fast() -> void:
	fast.clear()
	var own: Vehicle = (player as Player).riding as Vehicle if player is Player else null
	if own and _wild(own):
		fast.append(own)
	for list: Array in [fleet.cars, fleet.extra]:
		for v: Vehicle in list:
			if v != own and v.is_physics_processing() and _wild(v):
				fast.append(v)


static func _wild(v: Vehicle) -> bool:
	if v is TrafficCar and v.mode in [TrafficCar.RAIL, TrafficCar.STEER, TrafficCar.STOWED]:
		return false
	return v.planar().length_squared() > RUSH * RUSH


## Xe đang chạy với vận tốc `v` có chạm người đứng ở `at` không (không tính người ở phía sau xe).
static func in_way(car: Vehicle, v: Vector3, at: Vector3) -> bool:
	return car.gap(at) < 0.2 and (at - car.global_position).dot(v) > 0.0


## Đủ người tách riêng rồi thì trả bớt người ở xa người chơi nhất, ưu tiên người đã đứng dậy.
func _room_for_one() -> bool:
	if brawlers.size() < HIT_MOST:
		return true
	var out: Brawler
	var top := 12.0
	for b in brawlers:
		var d := b.global_position.distance_to(player.global_position) + (200.0 if b.standing() else 0.0)
		if not b.puppet and not b.who.has("car") and d > top + (200.0 if b.standing() else 0.0):
			top = d
			out = b
	if out == null:
		return false
	rejoin(out)
	return true


## Có người bị xe tông: người quanh đó bỏ chạy, công an đứng lại.
func scare(hit: Brawler) -> void:
	for i in _near:
		if brawlers.size() >= CROWDED:
			return
		var p := _people[i]
		if not p.has("solo") and not is_police(p.kind) and (p.pos as Vector3).distance_to(hit.global_position) < 8.0 and not fast.any(func(c: Vehicle) -> bool: return c.gap(p.pos) < 1.5):
			_solo(p).mood = Brawler.FLEE


## Xe chạy tới thì người bước tránh sang bên, xe qua rồi trở lại chỗ cũ. Trả về true khi đang bước.
## Xe lao nhanh (trong `fast`) thì người lớn chỉ kịp giật mình nhảy tránh, ai để ý muộn là bị tông.
func _make_way(p: Dictionary, car: Vehicle, delta: float) -> bool:
	var was: Vector3 = p.get("dodge", Vector3.ZERO)
	var want := Vector3.ZERO
	var hurry := 1.4
	if car:
		var q: Vector3 = car.to_local(p.pos)
		var h: Vector3 = car.spec.half
		var late := car in fast and not bool(_info.people[p.kind].pupil)
		var sees := 0.05 + 0.4 * float(p.phase) if late else 1.3 # giây trước khi xe tới
		var ahead := h.z + (0.3 if late else 0.6) + maxf(car.speed, 0.0) * sees
		var behind := h.z + 0.6 + maxf(-car.speed, 0.0) * sees
		var clear := h.x + SHY
		if q.z > -ahead and q.z < behind and absf(q.x) < clear and absf(q.y) < 2.5:
			var s := signf((car.to_local(p.pos + was)).x)
			want = car.global_basis.x * ((s if s != 0.0 else 1.0) * clear - q.x)
			want.y = 0.0
			hurry = LEAP if late else clampf(absf(car.speed) * 0.5, 3.0, 9.0)
	var now := was.move_toward(want, hurry * delta)
	if now == Vector3.ZERO:
		p.erase("dodge")
		return false
	p["dodge"] = now
	return now != was


func _eye() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam else Vector3.ZERO


func _step(delta: float) -> void:
	var eye := _eye()
	var cam := get_viewport().get_camera_3d()
	var used := {}
	var box := {}
	for kind in _meshes:
		used[kind] = [0, 0, 0, 0, 0]
		box[kind] = [AABB(), AABB(), AABB(), AABB(), AABB()]
	var blocker := player.global_position if player and player.visible else Vector3.INF
	var car: Vehicle = (player as Player).riding as Vehicle if player is Player else null
	for i in _near:
		var p := _people[i]
		if p.has("solo"):
			continue
		var moving: bool = p.walking
		if moving:
			var ahead := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
			var gap: Vector3 = blocker - p.pos
			if gap.length_squared() < PAUSE * PAUSE and gap.dot(ahead) > 0.0:
				moving = false
				p.lag += delta
			else:
				_walk(p, delta)
		var by: Vehicle = p.get("beware") # xe NPC đang tới gần (scripts/traffic.gd)
		if car and (by == null or car.global_position.distance_squared_to(p.pos) < by.global_position.distance_squared_to(p.pos)):
			by = car
		if by or p.has("dodge"):
			moving = _make_way(p, by, delta) or moving
		var pos: Vector3 = p.pos + p.get("dodge", Vector3.ZERO)
		var far := pos.distance_to(eye)
		if far > RANGES[2]:
			continue
		var lv := 0 if far < RANGES[0] else (1 if far < RANGES[1] else 2)
		var seen := far < 4.0 or (cam != null and (cam.is_position_in_frustum(pos + Vector3.UP * 0.2) or cam.is_position_in_frustum(pos + Vector3.UP * 1.5)))
		var tr := Transform3D(Basis(Vector3.UP, p.yaw).scaled(Vector3.ONE * p.scale), pos)
		var clip: Array = p.clips["di" if moving else p.rest]
		var custom := Color(clip[0], clip[1], p.phase, float(clip[2]) * p.pace)
		var around := AABB(pos - Vector3(1, 0.3, 1), Vector3(2, 2.6, 2))
		for part in ([lv, 3 + lv] if lv < 2 else [2]):
			if part < 3 and not seen:
				continue
			var mm: MultiMesh = _meshes[p.kind][part].multimesh
			var slot: int = used[p.kind][part]
			used[p.kind][part] = slot + 1
			box[p.kind][part] = around if slot == 0 else (box[p.kind][part] as AABB).merge(around)
			mm.set_instance_transform(slot, tr)
			mm.set_instance_color(slot, p.color)
			mm.set_instance_custom_data(slot, custom)
	for kind in _meshes:
		for part in PARTS.size():
			var mmi: MultiMeshInstance3D = _meshes[kind][part]
			mmi.visible = used[kind][part] > 0
			if mmi.visible:
				mmi.multimesh.visible_instance_count = used[kind][part]
				mmi.custom_aabb = box[kind][part]


## Tách một người thành nhân vật riêng.
func _solo(p: Dictionary) -> Brawler:
	var b := Brawler.new()
	p["solo"] = true
	if shared != null:
		p["left_at"] = shared.now()
	add_child(b)
	b.setup(self, p, player as Player)
	b.global_position = p.pos + p.get("dodge", Vector3.ZERO) + Vector3.UP * 0.03
	p.erase("dodge")
	load("res://scripts/park_cave.gd").light_people([b]) # đèn trong hang chỉ soi lớp hình của người
	brawlers.append(b)
	return b


## Tách những người đứng quanh `at` ra để có thể bị đánh trúng.
func wake(at: Vector3, reach: float) -> void:
	for i in _near:
		var p := _people[i]
		if not p.has("solo") and brawlers.size() < CROWDED and (p.pos as Vector3).distance_to(at) < reach and not bool(_info.people[p.kind].pupil):
			_solo(p).mood = Brawler.HOME


## Có người vừa bị đánh: ai ở gần thì bỏ chạy, đàn ông đứng cạnh có khi xông vào can thiệp.
func alarm(hit: Brawler) -> void:
	for i in _near:
		var p := _people[i]
		if p.has("solo") or brawlers.size() >= CROWDED:
			continue
		var d := (p.pos as Vector3).distance_to(hit.global_position)
		if d < (CALLED if is_police(p.kind) else 9.0):
			var b := _solo(p)
			var help: bool = is_police(p.kind) or (not b.child and d < 5.0 and String(p.kind).begins_with("nam") and randf() < 0.35 and _angry() < 3)
			b.mood = Brawler.FIGHT if help else Brawler.FLEE
	for b in brawlers:
		if b != hit and b.mood == Brawler.HOME and b.standing() and b.global_position.distance_to(hit.global_position) < 9.0:
			b.mood = Brawler.FIGHT if is_police(b.who.kind) else Brawler.FLEE
			b._calm = 0.0


func _angry() -> int:
	return brawlers.filter(func(b: Brawler) -> bool: return b.mood == Brawler.FIGHT).size()


## Hai người gần nhất được áp sát, còn lại đứng vòng ngoài.
func may_attack(who: Brawler) -> bool:
	var closer := 0
	var d := who.global_position.distance_to(player.global_position)
	for b in brawlers:
		if b != who and b.mood == Brawler.FIGHT and b.global_position.distance_to(player.global_position) < d:
			closer += 1
	return closer < 2


func rejoin(b: Brawler) -> void:
	if b.who.has("left_at"): # chơi mạng: nhập lại chỗ vừa rời, rồi đi nhanh hơn cho kịp giờ chung
		b.who["lag"] = float(b.who.get("lag", 0.0)) + (shared.now() - float(b.who.left_at) if shared != null else 0.0)
		b.who.erase("left_at")
	if b.who.has("car") and not b.puppet: # tài xế xe NPC về tới xe
		(b.who.car as TrafficCar).back(b)
	b.who.erase("solo")
	brawlers.erase(b)
	b.queue_free()


func floor_at(p: Vector3) -> float:
	var t := (player as Player).terrain
	return t.height_at(p.x, p.z) if t else -50.0


func _walk(p: Dictionary, delta: float) -> void:
	if shared != null:
		p.lag = maxf(p.lag - delta * 0.4, 0.0)
		var go := fposmod(p.d0 + p.speed * p.scale * (shared.now() - p.lag), 2.0 * p.len)
		p.way = 1.0 if go <= p.len else -1.0
		p.d = go if go <= p.len else 2.0 * p.len - go
	else:
		p.d += p.way * p.speed * p.scale * delta
	if p.d > p.len or p.d < 0.0:
		p.d = clampf(p.d, 0.0, p.len)
		p.way = -p.way
	var path: PackedVector3Array = p.path
	var left: float = p.d
	for k in path.size() - 1:
		var seg := path[k].distance_to(path[k + 1])
		if left <= seg or k == path.size() - 2:
			p.pos = path[k].lerp(path[k + 1], clampf(left / maxf(seg, 0.001), 0.0, 1.0))
			var dir: Vector3 = (path[k + 1] - path[k]) * p.way
			p.yaw = lerp_angle(p.yaw, atan2(-dir.x, -dir.z), minf(1.0, delta * 3.5) if delta > 0.0 else 1.0)
			return
		left -= seg
