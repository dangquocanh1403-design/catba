class_name Brawler
extends CharacterBody3D
## Một người đi đường tách khỏi đám đông (scripts/crowd.gd) khi bị đánh, bị xe tông hoặc thấy đánh nhau: đánh trả, bỏ chạy, ngã, ngất, tỉnh dậy rồi về chỗ cũ.
## Dùng xương và động tác của nhân vật chính, lưới và ảnh của đúng kiểu người đó. Học sinh, trẻ em chỉ bỏ chạy, không bị đánh trúng, không bị xe tông.
## Luật chơi (tự đặt) nằm ở các hằng bên dưới.

enum {FIGHT, FLEE, DOWN, HOME}
const FULL := 100.0
const BRAVE := {"nam_tre": 0.75, "nam_so_mi": 0.6, "nu_tre": 0.2, "nu_vay": 0.12, "co_cho": 0.4,
	"ca_nam": 1.0, "ca_nu": 1.0, "csgt": 1.0, "bs_nam": 0.1, "bs_nu": 0.05, "dieu_duong": 0.05} # khả năng đánh trả thay vì bỏ chạy
## đòn đánh trả: [động tác, giây tới lúc chạm, giây cả cú, máu người chơi mất, tầm với m, nặng, trúng bụng hoặc chân, độ hay dùng]
const ATTACKS := [["dam_trai", 0.18, 0.55, 5.0, 1.25, false, false, 5.0], ["dam_phai", 0.24, 0.75, 8.0, 1.25, true, false, 3.0], ["moc_trai", 0.24, 0.62, 8.0, 1.15, true, false, 2.0],
	["da_thap", 0.28, 0.74, 6.0, 1.35, false, true, 2.0], ["da", 0.37, 0.95, 9.0, 1.5, true, true, 1.0], ["len_goi", 0.30, 0.80, 8.0, 1.05, true, true, 1.0]]
const REACH := 1.25 # m
const GIVE_UP := 16.0 # m: người chơi chạy xa hơn thì thôi không đuổi
const NAP := 14.0 # giây nằm ngất
const CRASH := 0.85 # máu mất khi bị xe tông = (tốc độ m/s - 3)^2 x số này: khoảng 50 km/h trở lên thì ngất. Không ai chết, không máu me.
const RUN := 5.2
const STRIDE := {"di": 1.6, "chay_cham": 4.2, "chay": 8.5}

static var _shapes := {} # kiểu người -> {mesh, skin, rests, scale}

var crowd: Crowd
var who := {} # dòng của người này trong Crowd._people
var player: Player
var mood := FLEE
var health := FULL
var child := false
var puppet := false # máy khác đang giữ người này (scripts/net/scene.gd)
var _anim: AnimationPlayer
var _body: Node3D
var _doll: Ragdoll
var _busy := 0.0 # giây còn vướng trong một động tác (đang đánh, đang đau)
var _strike := -1.0 # giây tới lúc cú đánh chạm; âm là không đánh
var _blow: Array = ATTACKS[0]
var _wait := 0.0
var _push := Vector3.ZERO
var _calm := 0.0
var _nap := 0.0
var _side := 1.0
var _detour := 0.0
var _hit_t := 9.0 # giây từ lần bị xe tông gần nhất


func setup(c: Crowd, person: Dictionary, p: Player) -> void:
	crowd = c
	who = person
	player = p
	child = bool(c._info.people[person.kind].pupil)
	collision_layer = 0 # không chắn đường xe, người; tự đẩy nhau ra trong _physics_process
	collision_mask = 1
	floor_snap_length = 0.5
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26
	cap.height = 1.5
	col.shape = cap
	col.position.y = 0.8
	add_child(col)
	_body = Node3D.new()
	add_child(_body)
	_figure()
	_body.rotation.y = person.yaw
	_side = 1.0 if randf() < 0.5 else -1.0


## Nắn bộ xương của nhân vật chính theo vóc người này: vị trí khớp suy ra từ các ma trận động tác đã nướng cho đám đông.
func _shape(sk: Skeleton3D) -> Dictionary:
	if _shapes.has(who.kind):
		return _shapes[who.kind]
	var info: Dictionary = crowd._info
	var raw := FileAccess.get_file_as_bytes("res://data/crowd.u8")
	var mat := Crowd._cut(raw, info.matrix.data).to_float32_array()
	var wide := int(info.matrix.width) * 4
	var person: Dictionary = info.people[who.kind]
	var k := float(person.height) / 1.73
	var names: Array = info.bones
	var spot := {}
	for b: String in names:
		var guess := sk.get_bone_global_rest(sk.find_bone(b)).origin * Vector3(-k, k, -k) # hệ của đám đông: mặt nhìn về -Z
		var up := sk.get_bone_name(sk.get_bone_parent(sk.find_bone(b)))
		if not up in names:
			spot[b] = guess
			continue
		# Khớp là điểm đứng yên giữa hai xương ở mọi hình: (A - B)·h = b - a, giải bình phương tối thiểu, chỗ thiếu dữ liệu thì theo điểm đoán.
		var n := Basis.from_scale(Vector3.ONE * 0.002)
		var r := guess * 0.002
		var one := names.find(b) * 12
		var two := names.find(up) * 12
		for clip: Array in person.clips.values():
			for f in range(int(clip[0]), int(clip[0]) + int(clip[1]), 3):
				for row in 3:
					var i := f * wide + one + row * 4
					var j := f * wide + two + row * 4
					var a := Vector3(mat[i] - mat[j], mat[i + 1] - mat[j + 1], mat[i + 2] - mat[j + 2])
					var e := mat[j + 3] - mat[i + 3]
					n.x += a * a.x
					n.y += a * a.y
					n.z += a * a.z
					r += a * e
		spot[b] = n.inverse() * r
	var skin := Skin.new()
	var rests := {}
	for b: String in names:
		var s: Vector3 = spot[b]
		rests[b] = Transform3D(sk.get_bone_global_rest(sk.find_bone(b)).basis.orthonormalized(), Vector3(-s.x, s.y, -s.z))
		skin.add_named_bind(b, (rests[b] as Transform3D).affine_inverse())
	var lod: Dictionary = person.lods[0]
	var m := crowd._mesh(raw, lod)
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] = Vector3(-v[i].x, v[i].y, -v[i].z)
		nr[i] = Vector3(-nr[i].x, nr[i].y, -nr[i].z)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nr
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for x in Crowd._cut(raw, lod.bi):
		bones.append(x)
	for x in Crowd._cut(raw, lod.bw):
		weights.append(x / 255.0)
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	a[Mesh.ARRAY_CUSTOM0] = null
	a[Mesh.ARRAY_CUSTOM1] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	_shapes[who.kind] = {"mesh": mesh, "skin": skin, "rests": rests, "tall": (spot.pelvis as Vector3).y / sk.get_bone_global_rest(sk.find_bone("pelvis")).origin.y}
	return _shapes[who.kind]


func _figure() -> void:
	var model: Node3D = (load("res://characters/player.glb") as PackedScene).instantiate()
	model.rotation.y = PI
	model.scale = Vector3.ONE * float(who.scale)
	_body.add_child(model)
	for mi: Node in model.find_children("*", "MeshInstance3D", true, false):
		mi.free()
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var s := _shape(sk)
	var was := {}
	for i in sk.get_bone_count():
		was[i] = sk.get_bone_global_rest(i)
	for i in sk.get_bone_count():
		if (s.rests as Dictionary).has(sk.get_bone_name(i)):
			was[i] = s.rests[sk.get_bone_name(i)]
		elif sk.get_bone_parent(i) >= 0:
			was[i] = (was[sk.get_bone_parent(i)] as Transform3D) * sk.get_bone_rest(i)
	for i in sk.get_bone_count():
		var up := sk.get_bone_parent(i)
		sk.set_bone_rest(i, (was[up] as Transform3D).affine_inverse() * (was[i] as Transform3D) if up >= 0 else was[i])
	sk.reset_bone_poses()
	sk.motion_scale = s.tall
	var mi := MeshInstance3D.new()
	mi.mesh = s.mesh
	mi.skin = s.skin
	mi.material_override = paint()
	mi.extra_cull_margin = 0.8
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.add_animation_library("danh", load("res://characters/fight.res"))
	_anim.play("dung")
	_doll = Ragdoll.new()
	sk.add_child(_doll)


func paint() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crowd_solo.gdshader")
	mat.set_shader_parameter("atlas", load("res://characters/crowd_%s.webp" % who.kind))
	mat.set_shader_parameter("shirt", Vector3(who.color.r, who.color.g, who.color.b))
	mat.set_shader_parameter("uniform_shirt", child)
	return mat


## Đội mũ bảo hiểm cho người vừa rời xe máy.
func wear(paint: Color) -> Node3D:
	var sk := _doll.get_parent() as Skeleton3D
	var on := BoneAttachment3D.new()
	on.bone_name = "head"
	sk.add_child(on)
	var hat := MeshInstance3D.new()
	hat.mesh = Rider._helmet()
	hat.material_override = Rider._paint(paint)
	hat.transform = (_shapes[who.kind].rests.head as Transform3D).affine_inverse() * Transform3D(Basis.from_scale(Vector3(-1, 1, -1)), Vector3.ZERO) * Rider.hat_on(who.kind)
	on.add_child(hat)
	return on


func standing() -> bool:
	return mood != DOWN and not _doll.falling


## Trúng đòn của người chơi. `hard`: cú đá, cú kết liên hoàn, hất ngã. `move`: đòn nào, để ngã và đau đúng hướng.
func struck(harm: float, from: Vector3, hard: bool, move := "") -> void:
	if puppet:
		crowd.shared.hit_man(self, harm, from, hard, move)
		return
	health -= harm
	var way := global_position - from
	way.y = 0.0
	way = way.normalized()
	var ahead := way
	var left := Vector3.UP.cross(way)
	if move == "da_vong": # quất từ phải sang trái
		way = (way * 0.75 + left * 0.8).normalized()
	elif move == "moc_trai":
		way = (way * 0.8 - left * 0.6).normalized()
	_strike = -1.0
	_calm = 0.0
	if health <= 0.0 or hard:
		_doll.skip = [get_rid(), player.get_rid()]
		var up := 2.6 if move == "moc_len" else 1.8
		var out := 2.0 if move == "moc_len" else 3.4
		var spin := Vector3.UP.cross(way) * (3.5 if hard else 1.5)
		if move == "da_vong":
			spin += Vector3.UP * 3.0
		_doll.start(way * (out if hard else 1.6) + Vector3.UP * (up if hard else 0.4), spin, null)
		_nap = NAP if health <= 0.0 else 0.0
		mood = DOWN
		return
	_busy = 0.42
	_body.rotation.y = atan2(ahead.x, ahead.z)
	_anim.stop()
	if move in ["da_thap", "len_goi", "da"]: # gập người
		_busy = 0.45 if move == "da_thap" else 0.65
		_push = way * (0.8 if move == "da_thap" else 1.2)
		_play("danh/dau_bung", 0.05, 1.5 if move == "da_thap" else 1.1)
	else:
		_push = way * 1.8
		_play("danh/" + ("dau_dau" if move.begins_with("moc") or randf() < 0.6 else "dau_nguc"), 0.05, 0.9)
	if mood != FIGHT:
		mood = FIGHT if randf() < float(BRAVE.get(who.kind, 0.0)) and health > 30.0 else FLEE
	elif health < 28.0 and randf() < 0.4 and not Crowd.is_police(who.kind): # đau quá thì bỏ chạy
		mood = FLEE


func _play(clip: String, blend := 0.2, speed := 1.0) -> void:
	_anim.speed_scale = speed
	if _anim.current_animation != clip:
		_anim.play(clip, blend)


func _physics_process(delta: float) -> void:
	if puppet:
		_hit_t += delta
		_hit_by_car()
		return
	if not is_instance_valid(player): # người chơi kia đã thoát
		player = crowd.player as Player
	_hit_t += delta
	if mood == DOWN:
		_lie(delta)
		return
	_busy = maxf(_busy - delta, 0.0)
	_wait -= delta
	var to := player.global_position - global_position
	to.y = 0.0
	var far := to.length()
	var go := Vector3.ZERO
	var look := Vector3.ZERO
	match mood:
		FIGHT:
			look = to
			if far > GIVE_UP or player.riding != null or player.fallen() or (player.vitals != null and player.vitals.health <= 0.0) or player is NetPerson and not (player as NetPerson).standing():
				_calm += delta
				if _calm > 2.5:
					mood = HOME
			else:
				_calm = 0.0
				if _busy <= 0.0:
					var mine := crowd.may_attack(self)
					var room := 0.95 if mine else 2.4 # mỗi lúc chỉ hai người áp sát, người khác đứng vòng ngoài
					if far > room + 0.15:
						go = to.normalized() * (RUN * 0.8 if far > 3.5 else 2.0)
					elif far < room - 0.25:
						go = -to.normalized() * 1.2
					elif not mine:
						go = to.normalized().cross(Vector3.UP) * _side * 0.7
					if mine and far < REACH and _wait <= 0.0:
						_blow = _pick(far)
						_strike = _blow[1]
						_busy = _blow[2]
						_wait = randf_range(1.0, 2.0)
						_anim.stop()
						_play("danh/" + str(_blow[0]), 0.08)
		FLEE:
			_calm += delta
			go = -to.normalized() * RUN
			if far > 28.0 or _calm > 9.0:
				mood = HOME
		HOME:
			var back: Vector3 = who.pos - global_position
			back.y = 0.0
			var driver := who.has("car") # tài xế xe NPC bị văng: đi nhanh về xe, xe hỏng thì đứng cạnh chờ
			go = back.normalized() * (2.6 if driver else 1.5) if back.length() > (1.5 if driver else 0.35) else Vector3.ZERO
			_calm += delta
			if driver and far < 60.0 and (back.length() > 1.7 or not (who.car as TrafficCar).takes_back()):
				pass
			elif (back.length() < (1.7 if driver else 0.4) and _calm > 1.5) or far > 45.0 or _calm > 40.0:
				crowd.rejoin(self)
				return
	if _strike >= 0.0:
		_strike -= delta
		if _strike < 0.0 and far < float(_blow[4]) + 0.25:
			if player is NetPerson:
				crowd.shared.ask((player as NetPerson).slot, ["blow", _blow[3], global_position, _blow[5], _blow[6]])
			else:
				player.fight.taken(_blow[3], global_position, _blow[5], _blow[6])
	if _busy > 0.0:
		go = Vector3.ZERO
	if go != Vector3.ZERO and _detour > 0.0: # vướng tường thì vòng sang bên
		_detour -= delta
		go = go.rotated(Vector3.UP, 1.3 * _side)
	_push = _push.move_toward(Vector3.ZERO, delta * 5.0)
	var press := Vector3.ZERO
	if far < 0.62 and player.riding == null and not player.fallen():
		press = -to.normalized() * (0.62 - far) * 8.0
	for o in crowd.brawlers:
		var d := global_position - o.global_position
		if o != self and d.length() < 0.6 and o.standing():
			press += Vector3(d.x, 0, d.z) * 3.0
	velocity = Vector3(go.x, velocity.y - 18.0 * delta if not is_on_floor() else -0.5, go.z) + _push + press
	_push.y = 0.0
	move_and_slide()
	velocity -= Vector3(_push.x + press.x, 0, _push.z + press.z)
	if is_on_wall() and go != Vector3.ZERO and _detour <= 0.0:
		_side = -_side
		_detour = 0.6
	_hit_by_car()
	if global_position.y < crowd.floor_at(global_position) - 4.0:
		crowd.rejoin(self)
		return
	if look == Vector3.ZERO:
		look = go
	if look.length() > 0.05 and _busy <= 0.0:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-look.x, -look.z), minf(1.0, delta * 9.0))
	if _busy <= 0.0:
		var pace := go.length()
		if pace > 0.2:
			var gait := "di" if pace < 2.4 else "chay_cham"
			_play(gait, 0.2, clampf(pace / float(STRIDE[gait]), 0.5, 1.5))
		else:
			_play("danh/thu_the" if mood == FIGHT else "dung", 0.2)


## Chọn đòn hợp tầm, đòn hay dùng thì dễ ra hơn.
static func _pick(far: float) -> Array:
	var fit := ATTACKS.filter(func(a: Array) -> bool: return far < float(a[4]))
	var sum := 0.0
	for a: Array in fit:
		sum += float(a[7])
	var r := randf() * sum
	for a: Array in fit:
		r -= float(a[7])
		if r <= 0.0:
			return a
	return ATTACKS[0]


## Xe lao trúng người đã tách riêng: đang đứng, đang chạy hoặc còn nằm dưới đường.
func _hit_by_car() -> void:
	for car in crowd.fast:
		if not is_instance_valid(car) or car == who.get("car") or global_position.distance_squared_to(car.global_position) > 100.0:
			continue
		var v := car.planar()
		if child: # học sinh, trẻ em luôn kịp nhảy tránh
			if car.gap(global_position) < 0.35:
				_push = car.global_basis.x * (4.0 if car.to_local(global_position).x > 0.0 else -4.0)
		elif _hit_t > 0.8 and Crowd.in_way(car, v, global_position):
			run_over(car, v)
			return


## Bị xe đang chạy với vận tốc `v` tông: đầu xe hất văng tới trước, sườn xe quệt thì ngã sang bên. Càng nhanh càng văng xa, nằm lâu.
func run_over(car: Vehicle, v: Vector3) -> void:
	if puppet:
		_hit_t = 0.0
		crowd.shared.run_man(self, v)
		car.struck_person(global_position + Vector3.UP * 0.8, 0.5)
		return
	var fast := v.length()
	var way := v / fast
	var q := car.to_local(global_position)
	var half: Vector3 = car.spec.half
	var side := car.global_basis.x * (1.0 if q.x > 0.0 else -1.0)
	var graze := not car.fallen and absf(q.x) > half.x - 0.05 and absf(q.z) < half.z - 0.3 # quệt sườn xe
	var down := _doll.falling
	var force := fast * (0.45 if graze else 1.0) * (0.8 if car.spec.bike else 1.0)
	health -= pow(maxf(force - 3.0, 0.0), 2.0) * CRASH
	_strike = -1.0
	_calm = 0.0
	_hit_t = 0.0
	mood = DOWN
	_nap = maxf(_nap, NAP if health <= 0.0 else clampf(force * 0.22, 1.0, 3.5))
	_doll.skip = [get_rid(), player.get_rid()]
	if down: # đang nằm mà bị cán tiếp: chỉ bị đẩy, lăn đi
		_doll.start(way * minf(fast * 0.45, 9.0) + side * 1.5 + Vector3.UP * 0.8, Vector3.UP.cross(way) * 3.0, car)
	else:
		var go := way * minf(force * randf_range(0.62, 0.8), 16.0) + side * clampf(absf(q.x) * 1.6 + (2.0 if graze else 0.0), 0.0, 3.5)
		# chân bị cản trước gạt đi nên người ngả về phía xe, quay thêm quanh trục đứng nếu trúng lệch
		var spin := -Vector3.UP.cross(way) * clampf(force * 0.35, 1.5, 6.0) + Vector3.UP * randf_range(-2.5, 2.5)
		_doll.start(go + Vector3.UP * clampf(1.0 + force * 0.13, 1.4, 4.2), spin, car)
	_doll.loose_for = 1.6
	car.struck_person(global_position + Vector3.UP * 0.8, 0.4 if graze or down else 1.0)


## Nằm dưới đất: chưa ngất thì đứng dậy đánh tiếp hoặc chạy, ngất thì nằm một lúc rồi tỉnh, lảo đảo đi về.
func _lie(delta: float) -> void:
	_nap -= delta
	_doll.limp = _nap > 0.0
	if not _doll.falling:
		_doll.start(Vector3.ZERO, Vector3.ZERO, null)
	if _doll.limp and _doll.settled(): # nằm yên rồi thì thôi tính, cho nhẹ máy
		_hit_by_car()
		return
	if not _doll.step(delta, get_world_3d().direct_space_state):
		velocity = Vector3.ZERO
		_calm = 0.0
		if health <= 0.0:
			health = FULL * 0.5
			mood = HOME if global_position.distance_to(player.global_position) > 8.0 else FLEE
		elif who.has("car"):
			mood = FIGHT if randf() < float(BRAVE.get(who.kind, 0.0)) * 0.4 and player.riding == null and global_position.distance_to(player.global_position) < 6.0 else HOME
		else:
			mood = FIGHT if randf() < float(BRAVE.get(who.kind, 0.0)) and health > 25.0 else FLEE
		return
	_hit_by_car()
	if _doll.rising:
		return
	var at := _doll.centre()
	if _doll.struck > 5.0:
		Sounds.play("nga", "HanhDong", 0.4)
	_doll.struck = 0.0
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at - Vector3.UP * 2.0, 1, [get_rid(), player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	global_position = Vector3(at.x, (hit.position as Vector3).y + 0.01 if not hit.is_empty() else at.y - 0.12, at.z)
	if _doll.resting():
		_body.rotation = Vector3(0, _doll.lying_yaw(), 0)
		_doll.rise()
		_anim.stop()
		_play("tiep_dat", 0.0, 0.75)


## Còn nằm dưới đất và người chơi đã đi xa thì thôi, trả về đám đông.
func far_off() -> bool:
	return not puppet and global_position.distance_to(player.global_position) > (Crowd.RANGES[2] if mood == DOWN else 70.0)
