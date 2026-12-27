class_name Animals
extends Node3D
## Chó, mèo, gà, khỉ, chim đi lại trên bản đồ (TRANG TRÍ, không phải dữ liệu: vị trí và số con là đặt cho sinh động).
## Lưới, lông, động tác: tools/make-animals.py (tự dựng, không dùng mô hình có sẵn). Vẽ giống scripts/crowd.gd: mỗi loài một MultiMesh cho mỗi
## bản lưới, uốn trong shaders/animal.gdshader. Con ở xa không tính, con ngoài khung hình không vẽ.
## Thú và chim dưới đất tự chọn đường quanh "nhà" của mình bằng tia dò va chạm: không xuyên tường, không leo dốc đứng, không xuống nước, tránh lòng đường.
## Các phần khác của bản đồ có thể gọi Animals.add() lúc dựng; main.gd gọi build() một lần, sau khi mọi va chạm đã có.

const ALL_PARTS := [[0, "gan", 0], [1, "vua", 0], [2, "xa", 0], [1, "bong_gan", 3], [2, "bong_vua", 3]]
## range: bản gần, vừa, xa (m). shy: khoảng cách người chơi làm nó tránh. step: gờ cao nhất tự bước qua. roam: bán kính đi lại.
## acts: việc hay làm và trọng số; stay: số giây ngắn nhất, dài nhất cho việc đứng yên.
const KINDS := {
	"cho": {"range": [11.0, 32.0, 130.0], "shy": 2.0, "step": 0.24, "h": 0.3, "wide": 0.16, "acts": {"di": 60, "ngui": 16, "dung": 8, "ngoi": 9, "nam": 7}, "sleep": "nam"},
	"meo": {"range": [8.0, 22.0, 90.0], "shy": 1.9, "step": 0.26, "h": 0.17, "wide": 0.09, "acts": {"di": 52, "dung": 8, "ngoi": 17, "liem": 13, "nam": 10}, "sleep": "nam"},
	"khi": {"range": [13.0, 36.0, 170.0], "shy": 2.3, "step": 0.45, "h": 0.25, "wide": 0.14, "acts": {"di": 44, "chay": 7, "dung": 6, "ngoi": 15, "an": 17, "gai": 11}, "sleep": "ngoi"},
	"gatrong": {"range": [8.0, 22.0, 90.0], "shy": 1.5, "step": 0.18, "h": 0.2, "wide": 0.1, "acts": {"di": 52, "mo": 30, "dung": 8, "gay": 10}, "sleep": "dung"},
	"gamai": {"range": [8.0, 22.0, 90.0], "shy": 1.4, "step": 0.18, "h": 0.2, "wide": 0.1, "acts": {"di": 50, "mo": 42, "dung": 8}, "sleep": "dung"},
	"bocau": {"range": [6.0, 17.0, 75.0], "shy": 2.4, "step": 0.16, "h": 0.12, "wide": 0.06, "acts": {"di": 52, "mo": 40, "dung": 8}, "sleep": "dung", "fly": "bocau_bay", "pace": 10.0, "loop": 26.0, "top": 13.0, "mid": 0.115},
	"se": {"range": [4.5, 12.0, 48.0], "shy": 3.6, "step": 0.16, "h": 0.06, "wide": 0.03, "acts": {"di": 50, "mo": 40, "dung": 10}, "sleep": "dung", "fly": "se_bay", "pace": 7.5, "loop": 7.0, "top": 4.5, "mid": 0.05},
	"co": {"range": [10.0, 30.0, 190.0], "shy": 8.0, "step": 0.3, "h": 0.3, "wide": 0.08, "acts": {"di": 30, "mo": 24, "dung": 46}, "sleep": "dung", "fly": "co_bay", "pace": 7.5, "loop": 30.0, "top": 12.0, "mid": 0.35, "wade": 0.18},
}
const SKY := {"bocau_bay": [9.0, 26.0, 190.0], "se_bay": [6.0, 15.0, 60.0], "co_bay": [22.0, 65.0, 800.0], "dieu_bay": [35.0, 100.0, 1000.0]}
const TURN := {"cho": 5.0, "meo": 6.5, "khi": 6.0}
const STAY := {"ngoi": [6.0, 14.0], "nam": [12.0, 26.0], "liem": [4.0, 9.0], "an": [6.0, 14.0], "gai": [3.0, 6.0], "mo": [2.6, 7.8], "gay": [2.6, 2.6], "dung": [2.0, 6.0]}
const FADE := 0.28 # giây: trộn động tác cũ sang động tác mới
const PLANS := 2 # số con được dò đường trong một khung hình

static var _queue: Array = []

class Beast:
	var kind: String
	var home: Vector3
	var roam: float
	var flock: int
	var pos: Vector3
	var yaw := 0.0
	var tilt := 0.0
	var coat := 0
	var size := 1.0
	var tint := Color.WHITE
	var act := ""
	var left := 0.0 # giây còn lại của việc đứng yên
	var path := PackedVector3Array()
	var at := 0
	var row := 0.0
	var was_row := 0.0
	var fade := 0.0
	var phase := 0.0
	var state := 0 # 0 chưa đặt xuống đất, 1 đang sống, 2 không có chỗ đứng
	var air := PackedVector3Array() # đường bay: 4 điểm Bezier
	var air_t := 0.0
	var air_len := 1.0
	var bank := 0.0
	var sky: Dictionary # chim chỉ bay trên trời
	var tries := 0
	var fixed := false # đứng một chỗ (đậu trên tường, mỏm đá)

var player: Node3D
var terrain: IslandTerrain
var road_dist: Callable
var night := false
var reach := 1.0 # tầm nhìn theo mức đồ họa
var view: Camera3D # để trống thì lấy camera đang dùng
var _beasts: Array[Beast] = []
var _flocks: Array = []
var _near: Array[int] = []
var _sets := {}
var _clips := {}
var _coats := {}
var _tick := 0
var _last_eye := Vector3.INF
var _plans := 0
var _was_player := Vector3.INF
var _player_speed := 0.0
var _rng := RandomNumberGenerator.new()
var _params := PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D


## Thả một nhóm cùng loài quanh điểm at (tọa độ Godot x, z). y: cao độ mặt đứng nếu biết (đậu trên tường, sàn), NAN thì tự dò.
## opts: roam bán kính đi lại, spread độ rải lúc đầu, coat bộ lông (-1 ngẫu nhiên), size tỉ lệ, fixed đứng nguyên chỗ, yaw.
static func add(kind: String, at: Vector2, n := 1, opts := {}, y := NAN) -> void:
	_queue.append([kind, at, n, opts, y])


func build() -> void:
	_rng.seed = 90210
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/animals.json"))
	var raw := FileAccess.get_file_as_bytes("res://data/animals.u8")
	for q: Array in _queue:
		var fl := _flocks.size()
		_flocks.append([])
		for k in int(q[2]):
			var b := Beast.new()
			var o: Dictionary = q[3]
			b.kind = q[0]
			b.flock = fl
			b.roam = float(o.get("roam", 9.0))
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * float(o.get("spread", 0.0))
			b.home = Vector3(q[1].x + cos(a) * d, q[4], q[1].y + sin(a) * d)
			b.pos = b.home if not is_nan(q[4]) else Vector3(b.home.x, terrain.surface_at(b.home.x, b.home.z), b.home.z)
			b.yaw = float(o.yaw) if o.has("yaw") else _rng.randf() * TAU
			b.fixed = o.get("fixed", false)
			b.sky = o.get("sky", {}).duplicate()
			if not b.sky.is_empty():
				b.sky.slot = k
				b.state = 1
			var n_coat: int = int(info.kinds[b.kind].coats)
			b.coat = int(o.get("coat", -1))
			if b.coat < 0:
				b.coat = _rng.randi() % n_coat
			b.size = float(o.get("size", 1.0)) * _rng.randf_range(0.93, 1.07)
			var g := _rng.randf_range(0.88, 1.06)
			b.tint = Color(g, g * _rng.randf_range(0.97, 1.02), g * _rng.randf_range(0.94, 1.02))
			b.phase = _rng.randf()
			_flocks[fl].append(_beasts.size())
			_beasts.append(b)
	_queue.clear()
	var need := {}
	for b in _beasts:
		need[b.kind] = int(need.get(b.kind, 0)) + 1
		var up: String = KINDS[b.kind].get("fly", "") if KINDS.has(b.kind) else ""
		if up != "":
			need[up] = int(need.get(up, 0)) + 1
	for kind: String in need:
		_make_kind(kind, need[kind], info.kinds[kind], raw)


func _make_kind(kind: String, n: int, d: Dictionary, raw: PackedByteArray) -> void:
	_clips[kind] = d.clips
	_coats[kind] = int(d.coats)
	var mx: Dictionary = d.matrix
	var bones := ImageTexture.create_from_image(Image.create_from_data(int(mx.width), int(mx.height), false, Image.FORMAT_RGBAF, Crowd._cut(raw, mx.data)))
	var lods := []
	for l: Dictionary in d.lods:
		lods.append(_mesh(raw, l))
	var sets := []
	for part: Array in ALL_PARTS:
		if part[2] == 3 and SKY.has(kind):
			continue
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/animal.gdshader")
		mat.set_shader_parameter("atlas", load("res://characters/animal_%s.webp" % kind))
		mat.set_shader_parameter("bones", bones)
		mat.set_shader_parameter("coats", float(d.coats))
		mat.set_shader_parameter("smooth_pose", part[0] < 2)
		mat.set_shader_parameter("sheen", 0.0 if kind in ["cho", "meo", "khi"] else 1.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = lods[part[0]]
		mm.instance_count = n
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%s" % [kind, part[1]]
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = part[2]
		mmi.visible = false
		add_child(mmi)
		sets.append(mmi)
	_sets[kind] = sets


static func _mesh(raw: PackedByteArray, d: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var fv := Crowd._cut(raw, d.v).to_float32_array()
	var fn := Crowd._cut(raw, d.nrm).to_float32_array()
	var fu := Crowd._cut(raw, d.uv).to_float32_array()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in int(d.n):
		v.append(Vector3(fv[i * 3], fv[i * 3 + 1], fv[i * 3 + 2]))
		n.append(Vector3(fn[i * 3], fn[i * 3 + 1], fn[i * 3 + 2]))
		uv.append(Vector2(fu[i * 2], fu[i * 2 + 1]))
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = Crowd._cut(raw, d.bi)
	a[Mesh.ARRAY_CUSTOM1] = Crowd._cut(raw, d.bw)
	a[Mesh.ARRAY_INDEX] = Crowd._cut(raw, d.f).to_int32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	return m


func count(kind := "") -> int:
	return _beasts.size() if kind == "" else _beasts.filter(func(b: Beast) -> bool: return b.kind == kind).size()


func _eye() -> Vector3:
	var cam := view if view != null else (get_viewport().get_camera_3d() if is_inside_tree() else null)
	return cam.global_position if cam else Vector3.ZERO


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if _beasts.is_empty() or not is_inside_tree():
		return
	_space = get_world_3d().direct_space_state
	if _tick == 0 and player is CollisionObject3D:
		var skip: Array[RID] = [player.get_rid()]
		_params.exclude = skip
	_tick += 1
	_plans = PLANS
	var eye := _eye()
	if _tick % 12 == 0 or eye.distance_squared_to(_last_eye) > 100.0:
		_last_eye = eye
		_near.clear()
		for i in _beasts.size():
			var b := _beasts[i]
			var far: float = (SKY[b.kind][2] + float(b.sky.get("r", 0.0)) * 2.0 if not b.sky.is_empty() else float(KINDS[b.kind].range[2]) + 25.0) * reach
			if (b.sky.at if not b.sky.is_empty() else b.pos).distance_squared_to(eye) < far * far:
				_near.append(i)
	var who := Vector3.INF
	if player and player.visible and player.is_inside_tree():
		who = player.global_position
		_player_speed = lerpf(_player_speed, who.distance_to(_was_player) / maxf(delta, 0.001) if _was_player != Vector3.INF else 0.0, 0.2)
	_was_player = who
	for i in _near:
		var b := _beasts[i]
		b.fade = maxf(0.0, b.fade - delta / FADE)
		if not b.sky.is_empty():
			_soar(b, delta)
		elif not b.air.is_empty():
			_fly(b, delta)
		elif b.state == 0:
			_settle(b)
		elif b.state == 1:
			_live(b, delta, who)


func _process(_delta: float) -> void:
	_draw_all()


# ---------- dò mặt đất ----------
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	_params.from = a
	_params.to = b
	return _space.intersect_ray(_params)


## Mặt đứng được gần cao độ y, NAN nếu không có (dốc, nước, hụt).
func _stand(x: float, z: float, y: float, up: float, down: float, wade := 0.0) -> float:
	var hit := _ray(Vector3(x, y + up, z), Vector3(x, y - down, z))
	if hit.is_empty() or hit.normal.y < 0.72:
		return NAN
	var water := maxf(-0.25, terrain.lake_level_at(x, z)) if terrain != null else -0.25
	if hit.position.y < water + 0.05 - wade:
		return NAN
	return hit.position.y


func _open(p: Vector3, b: Beast) -> bool:
	var k: Dictionary = KINDS[b.kind]
	var r: float = k.wide * b.size + 0.28 # chừa chỗ cho thân dài khi xoay
	var c := p + Vector3.UP * (float(k.h) * b.size)
	for q: Vector3 in [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		if not _ray(c, c + q).is_empty() or not _ray(c + q, c).is_empty():
			return false
	return true


func _off_road(x: float, z: float, slack: float) -> bool:
	if not road_dist.is_valid():
		return true
	var d: float = road_dist.call(Vector2(x, z))
	return d != INF and d > -slack


## Đặt con vật xuống đất lần đầu khi người chơi tới gần: lúc đó mới chắc chắn có va chạm (vịnh Lan Hạ nạp đất dần).
func _settle(b: Beast) -> void:
	if _plans <= 0:
		return
	_plans -= 1
	var k: Dictionary = KINDS[b.kind]
	if b.fixed:
		var base: float = b.home.y if not is_nan(b.home.y) else terrain.surface_at(b.home.x, b.home.z)
		var top := _stand(b.home.x, b.home.z, base, 1.6, 1.2)
		b.pos = Vector3(b.home.x, top if not is_nan(top) else base, b.home.z)
		b.state = 1
		b.home = b.pos
		_begin(b, "")
		return
	for t in 5:
		var d := 0.0 if b.tries == 0 and t == 0 else minf(b.roam * 0.5, 1.0 + 0.5 * b.tries)
		var a := _rng.randf() * TAU
		var x := b.home.x + cos(a) * d
		var z := b.home.z + sin(a) * d
		var y0: float = b.home.y if not is_nan(b.home.y) else terrain.surface_at(x, z)
		var y := _stand(x, z, y0, 1.4, 1.8, float(k.get("wade", 0.0)))
		if is_nan(y) or not _off_road(x, z, 0.0):
			continue
		var p := Vector3(x, y, z)
		if not _open(p, b):
			continue
		b.pos = p
		b.home = p
		b.state = 1
		_begin(b, "")
		b.left *= _rng.randf()
		return
	b.tries += 1
	if b.tries > 8:
		b.state = 2


# ---------- sinh hoạt ----------
func _set_act(b: Beast, act: String, kind := "") -> void:
	if kind == "":
		kind = b.kind
	if act == b.act:
		return
	b.was_row = b.row
	b.fade = 1.0 if b.act != "" and b.air.is_empty() else 0.0
	b.act = act
	b.phase = _rng.randf() if act in ["dung", "ngoi", "nam"] else 0.0


## Chọn việc kế tiếp. want: ép việc cụ thể.
func _begin(b: Beast, want: String, away := Vector3.INF) -> void:
	var k: Dictionary = KINDS[b.kind]
	var act := want
	if act == "":
		if night and _rng.randf() < 0.3:
			act = k.sleep
		else:
			var sum := 0
			for a: String in k.acts:
				sum += int(k.acts[a])
			var pick := _rng.randi() % sum
			for a: String in k.acts:
				pick -= int(k.acts[a])
				if pick < 0:
					act = a
					break
	if act in ["di", "ngui", "chay"]:
		if b.fixed or _plans <= 0:
			act = "dung" if b.act == "" or b.act in ["di", "ngui", "chay"] else b.act
			b.left = _rng.randf_range(0.2, 0.7) if not b.fixed else 4.0
			_set_act(b, act)
			return
		_plans -= 1
		if _plan(b, act == "chay", away):
			_set_act(b, act)
			return
		act = "dung"
		b.left = 1.0
		_set_act(b, act)
		return
	var span: Array = STAY[act]
	b.left = _rng.randf_range(span[0], span[1]) * (1.5 if night else 1.0)
	_set_act(b, act)


## Tìm một đoạn đi được từ chỗ đứng: thử vài hướng, dò từng nửa mét. away: chạy tránh xa điểm này.
func _plan(b: Beast, fast: bool, away: Vector3) -> bool:
	var k: Dictionary = KINDS[b.kind]
	var h: float = float(k.h) * b.size
	for t in 7:
		var a: float
		var d := _rng.randf_range(2.5, 11.0 if k.wide > 0.12 else 7.0) * (1.5 if fast else 1.0) * (0.5 if k.has("fly") else 1.0)
		if away != Vector3.INF:
			var out := b.pos - away
			a = atan2(out.z, out.x) + _rng.randf_range(-0.35, 0.35) * (t + 1)
			d = maxf(d, 4.0)
		else:
			a = _rng.randf() * TAU
			var goal := Vector2(b.pos.x + cos(a) * d, b.pos.z + sin(a) * d)
			if goal.distance_to(Vector2(b.home.x, b.home.z)) > b.roam:
				var back := b.home - b.pos
				a = atan2(back.z, back.x) + _rng.randf_range(-0.6, 0.6)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * (float(k.wide) * b.size)
		var line := PackedVector3Array([b.pos])
		var p := b.pos
		var n := ceili(d / 0.5)
		for i in n:
			var q := p + dir * 0.5
			var y := _stand(q.x, q.z, p.y, float(k.step) + 0.02, float(k.step) + 0.02, float(k.get("wade", 0.0)))
			if is_nan(y) or not _off_road(q.x, q.z, 1.0):
				break
			q.y = y
			var up := Vector3.UP * (h + maxf(0.0, y - p.y))
			var ahead := dir * (0.35 * b.size)
			if not _ray(p + up + side, q + up + side + ahead).is_empty() or not _ray(p + up - side, q + up - side + ahead).is_empty():
				break
			line.append(q)
			p = q
		if line.size() >= (4 if away == Vector3.INF else 3):
			line.remove_at(line.size() - 1) # chừa đầu khỏi chạm tường
			b.path = line
			b.at = 0
			return true
	return false


func _live(b: Beast, delta: float, who: Vector3) -> void:
	var k: Dictionary = KINDS[b.kind]
	var gap := who.distance_to(b.pos) if who != Vector3.INF else 1e9
	if gap < 10.0:
		var shy: float = float(k.shy) * (1.5 if _player_speed > 6.0 else 1.0)
		if gap < shy:
			if k.has("fly"):
				_scatter(b, who)
				return
			if b.kind == "cho": # chó dừng lại, quay nhìn, vẫy đuôi
				if b.act != "dung" and b.act != "nam" and b.act != "ngoi":
					b.path.clear()
					b.left = 2.5
					_set_act(b, "dung")
				if b.act == "dung":
					b.left = maxf(b.left, 1.0)
					var to := who - b.pos
					b.yaw = lerp_angle(b.yaw, atan2(-to.x, -to.z), minf(1.0, delta * 2.5))
			elif b.act != "chay" and not b.fixed:
				_begin(b, "chay", who)
	var c: Array = _clips[b.kind][b.act]
	if b.act in ["di", "ngui", "chay"] and not b.path.is_empty():
		if b.at >= b.path.size() - 1:
			b.path.clear()
			b.left = 0.0
			_begin(b, "" if b.act != "chay" else "dung")
		else:
			var goal := b.path[b.at + 1]
			var to := Vector2(goal.x - b.pos.x, goal.z - b.pos.z)
			var want := atan2(-to.x, -to.y)
			var off := angle_difference(b.yaw, want)
			b.yaw += clampf(off, -1.0, 1.0) * minf(1.0, delta * float(TURN.get(b.kind, 7.0)))
			var slow := clampf(cos(off), 0.12, 1.0)
			var go: float = float(c[3]) * b.size * slow * delta
			b.phase = fposmod(b.phase + float(c[2]) * delta * slow, 1.0)
			var left := to.length()
			if go >= left:
				b.pos = goal
				b.at += 1
			else:
				b.pos.x += to.x / left * go
				b.pos.z += to.y / left * go
				b.pos.y = lerpf(b.pos.y, goal.y, go / left)
			if not k.has("fly") and b.at + 1 < b.path.size():
				var rise := (b.path[b.at + 1].y - b.path[b.at].y) / 0.5
				b.tilt = lerpf(b.tilt, clampf(atan(rise), -0.5, 0.5), minf(1.0, delta * 5.0))
	else:
		b.phase = fposmod(b.phase + float(c[2]) * delta, 1.0)
		if b.act in ["dung", "nam"]:
			b.tilt = lerpf(b.tilt, 0.0, minf(1.0, delta * 1.5))
		b.left -= delta
		if b.left <= 0.0:
			_begin(b, "")
	c = _clips[b.kind][b.act]
	b.row = float(c[0]) + b.phase * float(c[1])


## Cả đàn bay lên, lượn một vòng rồi đáp xuống chỗ khác quanh đó.
func _scatter(b: Beast, who: Vector3) -> void:
	for i: int in _flocks[b.flock]:
		var q := _beasts[i]
		if q.state != 1 or not q.air.is_empty() or q.pos.distance_to(b.pos) > 14.0:
			continue
		var k: Dictionary = KINDS[q.kind]
		var land := q.pos
		for t in 6:
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * q.roam
			var x := q.home.x + cos(a) * d
			var z := q.home.z + sin(a) * d
			if Vector2(x - who.x, z - who.z).length() < float(k.shy) * 2.2:
				continue
			var y := _stand(x, z, q.home.y, 1.2, 1.5, float(k.get("wade", 0.0)))
			if not is_nan(y) and _off_road(x, z, 0.5) and _open(Vector3(x, y, z), q):
				land = Vector3(x, y, z)
				break
		var out := q.pos - who
		out.y = 0.0
		out = out.normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)) * float(k.loop) * _rng.randf_range(0.8, 1.15)
		var top: float = float(k.top) * _rng.randf_range(0.85, 1.2)
		var lift := Vector3.UP * (float(k.mid) * q.size)
		q.air = PackedVector3Array([q.pos + lift, q.pos + out * 0.9 + Vector3.UP * top * 1.4, land + out.rotated(Vector3.UP, 0.9) * 0.9 + Vector3.UP * top * 1.3, land + lift])
		q.air_t = -_rng.randf_range(0.0, 0.03)
		q.air_len = 0.0
		for j in 12:
			q.air_len += q.air[0].bezier_interpolate(q.air[1], q.air[2], q.air[3], j / 12.0).distance_to(q.air[0].bezier_interpolate(q.air[1], q.air[2], q.air[3], (j + 1) / 12.0))
		q.path.clear()
		q.act = "bay"
		q.fade = 0.0
		q.phase = _rng.randf()


func _fly(b: Beast, delta: float) -> void:
	var k: Dictionary = KINDS[b.kind]
	b.air_t += delta * float(k.pace) / b.air_len
	var t := clampf(b.air_t, 0.0, 1.0)
	if t >= 1.0:
		b.pos = b.air[3] - Vector3.UP * (float(k.mid) * b.size)
		b.air = PackedVector3Array()
		b.act = ""
		b.tilt = 0.0
		b.left = 1.0
		_begin(b, "dung")
		b.row = float(_clips[b.kind]["dung"][0])
		return
	var p := b.air[0].bezier_interpolate(b.air[1], b.air[2], b.air[3], t)
	var v := b.air[0].bezier_derivative(b.air[1], b.air[2], b.air[3], maxf(t, 0.01))
	b.pos = p
	var want := atan2(-v.x, -v.z)
	var turn := angle_difference(b.yaw, want)
	b.yaw += turn * minf(1.0, delta * 9.0)
	b.bank = lerpf(b.bank, clampf(turn * 2.0, -0.8, 0.8), minf(1.0, delta * 4.0))
	b.tilt = clampf(atan2(v.y, Vector2(v.x, v.z).length()) * 0.6, -0.5, 0.7) + 0.5 * smoothstep(0.93, 1.0, t)
	var c: Array = _clips[k.fly]["bay"]
	b.phase = fposmod(b.phase + float(c[2]) * delta * (1.25 if t < 0.15 else 1.0), 1.0)
	b.row = float(c[0]) + b.phase * float(c[1])


## Chim bay mãi trên trời: "r" có thì lượn vòng (diều hâu), "route" có thì bay theo đường khép kín thành đàn chữ V (cò).
func _soar(b: Beast, delta: float) -> void:
	var s := b.sky
	var slot := int(s.slot)
	var flap := true
	if s.has("route"):
		var line: PackedVector3Array = s.route
		s.d = fposmod(float(s.get("d", 0.0)) + float(s.v) * delta, float(s.len))
		var side := float((slot + 1) / 2) * (1.0 if slot % 2 else -1.0)
		var p := _along(line, s.d - absf(side) * 1.9)
		var f := _along(line, s.d - absf(side) * 1.9 + 2.0) - p
		var right := Vector3(-f.z, 0, f.x).normalized()
		var was := b.yaw
		b.yaw = lerp_angle(b.yaw, atan2(-f.x, -f.z), minf(1.0, delta * 2.0))
		b.bank = lerpf(b.bank, clampf(angle_difference(was, b.yaw) / maxf(delta, 0.001) * 1.2, -0.5, 0.5), minf(1.0, delta * 2.0))
		b.tilt = clampf(atan2(f.y, 2.0), -0.3, 0.3)
		b.pos = p + right * side * 1.5 + Vector3.UP * (0.35 * sin(float(s.d) * 0.05 + slot * 1.7))
	else:
		s.a = float(s.get("a", slot * 2.4)) + float(s.v) / float(s.r) * float(s.way) * delta
		s.w = float(s.get("w", slot * 3.0)) + delta
		var wob := 1.0 + 0.18 * sin(float(s.w) * 0.07 + slot)
		var c: Vector3 = s.at + Vector3(sin(float(s.w) * 0.011 + slot) * 40.0, 0, cos(float(s.w) * 0.013) * 40.0)
		b.pos = c + Vector3(cos(s.a) * s.r * wob, 9.0 * sin(float(s.w) * 0.045 + slot * 2.0) + slot * 6.0, sin(s.a) * s.r * wob)
		b.yaw = atan2(sin(s.a) * float(s.way), -cos(s.a) * float(s.way))
		b.bank = 0.42 * -float(s.way)
		b.tilt = 0.04
		flap = fposmod(float(s.w), 17.0) < 2.4
	var act := "bay" if flap else "luon"
	if act != b.act:
		b.was_row = b.row
		b.fade = 1.0 if b.act != "" else 0.0
		b.act = act
	var c2: Array = _clips[b.kind][act]
	b.phase = fposmod(b.phase + float(c2[2]) * delta, 1.0)
	b.row = float(c2[0]) + b.phase * float(c2[1])


static func _along(line: PackedVector3Array, d: float) -> Vector3:
	var n := line.size()
	var step := 20.0 # các điểm cách đều 20 m
	var f := fposmod(d / step, float(n))
	var i := int(f)
	return line[i % n].lerp(line[(i + 1) % n], f - i)


## Đường bay khép kín trơn qua các điểm [x, z, cao] (Godot), chia đều 20 m.
static func route(points: Array) -> Dictionary:
	var c := Curve3D.new()
	var n := points.size()
	for i in n + 1:
		var a: Vector3 = points[(i + n - 1) % n]
		var b: Vector3 = points[(i + 1) % n]
		var t := (b - a) / 6.0
		c.add_point(points[i % n], -t, t)
	var total := c.get_baked_length()
	var m := maxi(4, roundi(total / 20.0))
	var out := PackedVector3Array()
	for i in m:
		out.append(c.sample_baked(total * i / m, true))
	return {"route": out, "len": m * 20.0}


# ---------- vẽ ----------
func _draw_all() -> void:
	if _sets.is_empty() or not is_inside_tree():
		return
	var cam := view if view != null else get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var used := {}
	var box := {}
	for i in _near:
		var b := _beasts[i]
		if b.state != 1 or (night and not b.sky.is_empty()):
			continue
		var flying := not b.air.is_empty()
		var kind: String = KINDS[b.kind].fly if flying else b.kind
		var reaches: Array = SKY[kind] if SKY.has(kind) else KINDS[kind].range
		var far := b.pos.distance_to(eye)
		if far > float(reaches[2]) * reach:
			continue
		var lv := 0 if far < reaches[0] else (1 if far < float(reaches[1]) * reach else 2)
		var seen := far < 4.0 or cam.is_position_in_frustum(b.pos + Vector3.UP * 0.2)
		var basis := Basis(Vector3.UP, b.yaw)
		if absf(b.tilt) > 0.005 or b.bank != 0.0:
			basis = basis * Basis(Vector3.RIGHT, b.tilt)
			if flying or not b.sky.is_empty():
				basis = basis * Basis(Vector3.BACK, b.bank)
		var tr := Transform3D(basis.scaled(Vector3.ONE * b.size), b.pos)
		var custom := Color(b.row, b.was_row, b.fade * b.fade * (3.0 - 2.0 * b.fade), float(mini(b.coat, _coats[kind] - 1)))
		if not used.has(kind):
			used[kind] = [0, 0, 0, 0, 0]
			box[kind] = [AABB(), AABB(), AABB(), AABB(), AABB()]
		var around := AABB(b.pos - Vector3(1, 0.6, 1), Vector3(2, 1.8, 2))
		for part: int in ([lv, 3 + lv] if lv < 2 and not SKY.has(kind) else [lv]):
			if part < 3 and not seen:
				continue
			var mm: MultiMesh = _sets[kind][part].multimesh
			var slot: int = used[kind][part]
			used[kind][part] = slot + 1
			box[kind][part] = around if slot == 0 else (box[kind][part] as AABB).merge(around)
			mm.set_instance_transform(slot, tr)
			mm.set_instance_color(slot, b.tint)
			mm.set_instance_custom_data(slot, custom)
	for kind: String in _sets:
		for part in (_sets[kind] as Array).size():
			var mmi: MultiMeshInstance3D = _sets[kind][part]
			var n: int = used[kind][part] if used.has(kind) else 0
			mmi.visible = n > 0
			if n > 0:
				mmi.multimesh.visible_instance_count = n
				mmi.custom_aabb = box[kind][part]
