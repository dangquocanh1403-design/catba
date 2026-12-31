class_name Ragdoll
extends SkeletonModifier3D
## Thân người buông theo vật lý khi bị văng khỏi xe, ngã cao, trúng vụ nổ (kiểu ragdoll của GTA V), rồi tự chống tay đứng dậy.
## 13 khớp chính là 13 hạt nối bằng thanh cứng (khớp tính theo vị trí, chạy ổn định ở mọi tốc độ), dò mặt đất, tường bằng tia nên lăn theo đúng địa hình.
## Đang bay thì người co lại, tay che đầu; chạm đất thì trượt, lăn, mềm dần. Player gọi start(), step() mỗi nhịp vật lý, stop().

const HIP_L := 0
const HIP_R := 1
const SH_L := 2
const SH_R := 3
const HEAD := 4
const EL_L := 5
const EL_R := 6
const HA_L := 7
const HA_R := 8
const KN_L := 9
const KN_R := 10
const AN_L := 11
const AN_R := 12
const JOINTS := ["thigh_l", "thigh_r", "upperarm_l", "upperarm_r", "head", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "calf_l", "calf_r", "foot_l", "foot_r"]
const SIZE := [0.12, 0.12, 0.10, 0.10, 0.12, 0.05, 0.05, 0.05, 0.05, 0.065, 0.065, 0.065, 0.065] # m, bán kính quanh mỗi khớp
const LIGHT := [0.6, 0.6, 0.7, 0.7, 1.2, 2.0, 2.0, 2.6, 2.6, 1.2, 1.2, 1.7, 1.7] # nghịch đảo khối lượng
## Thanh cứng giữa các khớp: [khớp, khớp, độ cứng].
const RODS := [[0, 1, 1.0], [2, 3, 1.0], [0, 2, 0.9], [1, 3, 0.9], [0, 3, 0.6], [1, 2, 0.6], [4, 2, 0.9], [4, 3, 0.9], [4, 0, 0.25], [4, 1, 0.25],
	[2, 5, 1.0], [5, 7, 1.0], [3, 6, 1.0], [6, 8, 1.0], [0, 9, 1.0], [9, 11, 1.0], [1, 10, 1.0], [10, 12, 1.0]]
## Không cho hai khớp gần nhau hơn mức này: [khớp, khớp, m].
const APART := [[0, 11, 0.34], [1, 12, 0.34], [2, 7, 0.22], [3, 8, 0.22], [9, 10, 0.13], [11, 12, 0.13], [7, 0, 0.16], [8, 1, 0.16], [9, 2, 0.46], [10, 3, 0.46], [11, 2, 0.55], [12, 3, 0.55], [9, 4, 0.42], [10, 4, 0.42]]
const LIMBS := [["upperarm_l", 2, 5, "lowerarm_l"], ["lowerarm_l", 5, 7, "hand_l"], ["upperarm_r", 3, 6, "lowerarm_r"], ["lowerarm_r", 6, 8, "hand_r"],
	["thigh_l", 0, 9, "calf_l"], ["calf_l", 9, 11, "foot_l"], ["thigh_r", 1, 10, "calf_r"], ["calf_r", 10, 12, "foot_r"]]
const STEPS := 2 # chia nhỏ mỗi nhịp vật lý
const SLIDE := 9.0 # m/s²: ma sát tại từng khớp chạm đất
const DRAG := 7.0 # m/s²: cả người chậm lại khi trượt, lăn trên mặt đất
const HARD := 6.0 # m/s: chạm mạnh hơn mức này mới đau
const RISE := 1.15 # giây đứng dậy
const LONGEST := 9.0 # giây nằm tối đa

var falling := false # đang ngã (hoặc đang đứng dậy)
var rising := false
var limp := false # ngất: không co người, không đứng dậy
var time := 0.0
var speed := 0.0
var struck := 0.0 # cú chạm mạnh nhất chưa tính vào máu, m/s; player.gd đọc rồi xóa
var struck_head := false
var skip: Array[RID] = []
var loose_from: CollisionObject3D # xe vừa văng ra: chưa va chạm lại trong nửa giây đầu
var loose_for := 0.5 # giây chưa va lại xe vừa văng ra
var weight := 0.0
var lift := 0.0
var grounded := 0.0 # phần cơ thể đang chạm đất 0..1
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _shown := PackedVector3Array() # vị trí nhịp trước, để vẽ mượt giữa hai nhịp
var _len := PackedFloat32Array()
var _b := {}
var _rest := {}
var _still := 0.0
var _up := 0.0
var _seen := PackedVector3Array() # khớp của hình đang vẽ, cập nhật mỗi khung


func _setup() -> void:
	var sk := get_skeleton()
	for i in sk.get_bone_count():
		_b[sk.get_bone_name(i)] = i
		_rest[sk.get_bone_name(i)] = sk.get_bone_global_rest(i)
	var r := PackedVector3Array()
	for n: String in JOINTS:
		r.append((_rest[n] as Transform3D).origin)
	r[HEAD] += Vector3(0, 0.09, 0.02)
	_rest["joints"] = r
	for e: Array in RODS:
		_len.append(r[e[0]].distance_to(r[e[1]]))


## Buông người với vận tốc `vel` và độ quay `spin` (rad/s), giữ nguyên tư thế đang có.
func start(vel: Vector3, spin: Vector3, from: CollisionObject3D) -> void:
	if _b.is_empty():
		_setup()
	var world := get_skeleton().global_transform
	_p.resize(13)
	_v.resize(13)
	if _seen.size() == 13:
		for i in 13:
			_p[i] = _seen[i]
	elif not falling: # đang ngã dở mà bị hất tiếp thì giữ nguyên tư thế
		for i in 13:
			_p[i] = world * (_rest["joints"] as PackedVector3Array)[i]
	var mid := (_p[HIP_L] + _p[HIP_R] + _p[SH_L] + _p[SH_R]) * 0.25
	for i in 13:
		_v[i] = vel + spin.cross(_p[i] - mid)
	_shown = _p.duplicate()
	loose_from = from
	loose_for = 0.5
	falling = true
	rising = false
	limp = false
	time = 0.0
	struck = 0.0
	struck_head = false
	weight = 1.0
	lift = 1.0
	_still = 0.0
	_up = 0.0


func stop() -> void:
	falling = false
	rising = false
	weight = 0.0
	lift = 0.0


func centre() -> Vector3:
	return (_p[HIP_L] + _p[HIP_R]) * 0.5


func velocity() -> Vector3:
	return (_v[HIP_L] + _v[HIP_R] + _v[SH_L] + _v[SH_R]) * 0.25


## Hướng trước mặt của hông.
func _facing() -> Vector3:
	var up := (_p[SH_L] + _p[SH_R] - _p[HIP_L] - _p[HIP_R]).normalized()
	return (_p[HIP_L] - _p[HIP_R]).normalized().cross(up).normalized()


## Góc quay (quanh trục đứng) hợp với hướng đang nằm, để lúc đứng dậy không bị xoay người. 0 nhìn về -Z.
func lying_yaw() -> float:
	var up := _p[SH_L] + _p[SH_R] - _p[HIP_L] - _p[HIP_R]
	var f := _facing()
	var way := up if f.y < 0.0 else -up # nằm sấp thì đứng lên nhìn về phía đầu, nằm ngửa thì nhìn về phía chân
	if absf(up.normalized().y) > 0.8:
		way = f
	return atan2(-way.x, -way.z)


## Đã nằm yên, đứng dậy được.
func resting() -> bool:
	return not limp and time > 0.9 and (_still > 0.45 or time > LONGEST)


## Người ngất đã nằm im hẳn: chốt hình lại, không cần tính tiếp.
func settled() -> bool:
	if _still < 1.0 or time < loose_for:
		return false
	_shown = _p.duplicate()
	return true


func rise() -> void:
	rising = true
	_up = 0.0


## Một nhịp vật lý. Trả về false khi đã đứng dậy xong.
func step(delta: float, space: PhysicsDirectSpaceState3D) -> bool:
	time += delta
	if rising:
		_up += delta / RISE
		weight = 1.0 - smoothstep(0.0, 0.72, _up) # dựng thân trước
		lift = 1.0 - smoothstep(0.30, 1.0, _up) # rồi mới duỗi chân đứng lên
		_shown = _p.duplicate()
		if _up >= 1.0:
			stop()
			return false
		return true
	_shown = _p.duplicate()
	var dt := delta / STEPS
	var touch := 0
	var rids := skip.duplicate()
	if time < loose_for and is_instance_valid(loose_from):
		rids.append(loose_from.get_rid())
	for s in STEPS:
		var old := _p.duplicate()
		var brace := 0.0 if limp else (1.0 - smoothstep(0.0, 0.5, grounded)) * minf(time * 3.0, 1.0)
		var calm := _facing()
		var chest := (_p[SH_L] + _p[SH_R]) * 0.5
		var spine := (chest - centre()).normalized()
		for i in 13:
			_v[i].y -= 9.8 * dt
			var run := Vector2(_v[i].x, _v[i].z).move_toward(Vector2.ZERO, DRAG * clampf(grounded * 5.0, 0.0, 1.0) * dt)
			_v[i] = Vector3(run.x, _v[i].y, run.y)
		if brace > 0.01: # tay ôm đầu, chân co: lực bên trong nên trừ lại ở thân, không tự bay được
			var pulls := [[HA_L, chest + spine * 0.22 + calm * 0.20, 60.0], [HA_R, chest + spine * 0.22 + calm * 0.20, 60.0], [KN_L, centre() + calm * 0.30 - spine * 0.22, 20.0], [KN_R, centre() + calm * 0.26 - spine * 0.28, 20.0]]
			for e: Array in pulls:
				var a: Vector3 = ((e[1] as Vector3) - _p[e[0]]).limit_length(0.6) * float(e[2]) * brace
				_v[e[0]] += a * dt
				for t in 4:
					_v[t] -= a * dt * 0.1
		for i in 13:
			_v[i] = _v[i].limit_length(60.0)
			_p[i] += _v[i] * dt
		for it in 7:
			for k in RODS.size():
				var e: Array = RODS[k]
				var a: int = e[0]
				var b: int = e[1]
				var d := _p[b] - _p[a]
				var l := maxf(d.length(), 0.0001)
				var c := d * ((l - _len[k]) / l * float(e[2]) / (float(LIGHT[a]) + float(LIGHT[b])))
				_p[a] += c * float(LIGHT[a])
				_p[b] -= c * float(LIGHT[b])
			for e: Array in APART:
				var a: int = e[0]
				var b: int = e[1]
				var d := _p[b] - _p[a]
				var l := maxf(d.length(), 0.0001)
				if l < float(e[2]):
					var c := d * ((l - float(e[2])) / l / (float(LIGHT[a]) + float(LIGHT[b])))
					_p[a] += c * float(LIGHT[a])
					_p[b] -= c * float(LIGHT[b])
		_hinge(HIP_L, KN_L, AN_L, calm)
		_hinge(HIP_R, KN_R, AN_R, calm)
		_hinge(SH_L, EL_L, HA_L, -calm)
		_hinge(SH_R, EL_R, HA_R, -calm)
		for i in 13:
			var move := _p[i] - old[i]
			var far := move.length()
			var dir := move / far if far > 0.00001 else Vector3.DOWN
			var r: float = SIZE[i]
			var q := PhysicsRayQueryParameters3D.create(old[i] - dir * 0.02, _p[i] + dir * r, 1, rids)
			q.hit_from_inside = false
			var hit := space.intersect_ray(q)
			var n := Vector3.ZERO
			if not hit.is_empty():
				n = hit.normal
				if n.dot(dir) > 0.0:
					n = -n
				_p[i] += n * maxf(r - (_p[i] - (hit.position as Vector3)).dot(n), 0.0)
			var v := (_p[i] - old[i]) / dt
			if n != Vector3.ZERO:
				var into := -(_v[i].dot(n))
				if into > struck:
					struck = into
					struck_head = i == HEAD
				var out := v.dot(n)
				var flat := v - n * out
				flat = flat.move_toward(Vector3.ZERO, SLIDE * (1.0 if i != HEAD else 0.4) * dt)
				flat *= exp(-dt * 2.5)
				v = flat + n * clampf(into * 0.22 if into > 2.5 else 0.0, 0.0, 3.0)
				touch += 1
			_v[i] = v
	grounded = lerpf(grounded, clampf(touch / (4.0 * STEPS), 0.0, 1.0), 0.3)
	speed = velocity().length()
	_still = _still + delta if speed < 0.55 and grounded > 0.3 else 0.0
	return true


## Đầu gối chỉ gập ra trước, khuỷu tay chỉ gập ra sau.
func _hinge(a: int, m: int, b: int, way: Vector3) -> void:
	var line := _p[b] - _p[a]
	var l := line.length_squared()
	if l < 0.0001:
		return
	var t := clampf((_p[m] - _p[a]).dot(line) / l, 0.0, 1.0)
	var out := (_p[m] - (_p[a] + line * t)).dot(way)
	if out < 0.0:
		_p[m] -= way * out * 0.35


static func _frame(right: Vector3, up: Vector3) -> Basis:
	var y := up.normalized()
	var z := right.cross(y).normalized()
	return Basis(y.cross(z).normalized(), y, z)


func _process_modification() -> void:
	var sk := get_skeleton()
	if _b.is_empty():
		_setup()
	var world := sk.global_transform
	if not falling or lift <= 0.001:
		_seen.resize(13)
		for i in 13:
			var t := sk.get_bone_global_pose(_b[JOINTS[i]])
			_seen[i] = world * (t.origin if i != HEAD else t * Vector3(0, 0.09, 0.02))
		return
	var inv := world.affine_inverse()
	var f := 1.0 if rising else Engine.get_physics_interpolation_fraction()
	var p := PackedVector3Array()
	for i in 13:
		p.append(inv * _shown[i].lerp(_p[i], f))
	_seen.clear() # lần ngã sau lấy lại từ hình đang vẽ
	var r: PackedVector3Array = _rest["joints"]
	var hips := (p[HIP_L] + p[HIP_R]) * 0.5
	var chest := (p[SH_L] + p[SH_R]) * 0.5
	var hips0 := (r[HIP_L] + r[HIP_R]) * 0.5
	var chest0 := (r[SH_L] + r[SH_R]) * 0.5
	var turn_h := _frame(p[HIP_L] - p[HIP_R], chest - hips) * _frame(r[HIP_L] - r[HIP_R], chest0 - hips0).inverse()
	var turn_c := _frame(p[SH_L] - p[SH_R], chest - hips) * _frame(r[SH_L] - r[SH_R], chest0 - hips0).inverse()
	var qh := turn_h.get_rotation_quaternion()
	var qc := turn_c.get_rotation_quaternion()
	var root := hips + turn_h * ((_rest.pelvis as Transform3D).origin - hips0)
	_turn(sk, "pelvis", qh, root)
	_turn(sk, "spine_01", qh.slerp(qc, 0.35))
	_turn(sk, "spine_02", qh.slerp(qc, 0.7))
	_turn(sk, "spine_03", qc)
	var nod0 := qc * (r[HEAD] - chest0)
	var nod := Quaternion(nod0.normalized(), (p[HEAD] - chest).normalized())
	_turn(sk, "neck_01", Quaternion.IDENTITY.slerp(nod, 0.5) * qc)
	_turn(sk, "head", nod * qc)
	var parent := {}
	for l: Array in LIMBS:
		var base: Quaternion = parent.get(l[0], qc if l[0].begins_with("upper") else qh)
		var was := (base * (r[l[2]] - r[l[1]])).normalized()
		var now := (p[l[2]] - p[l[1]]).normalized()
		var q := Quaternion(was, now) * base
		_turn(sk, l[0], q)
		parent[l[3]] = q
	for n: String in ["hand_l", "hand_r", "foot_l", "foot_r"]:
		_turn(sk, n, parent[n])


## Xoay xương theo thân đang ngã, trộn với động tác bình thường theo `weight` (lúc đứng dậy).
func _turn(sk: Skeleton3D, bone: String, q: Quaternion, at := Vector3.INF) -> void:
	var id: int = _b[bone]
	var now := sk.get_bone_global_pose(id)
	var goal := q * (_rest[bone] as Transform3D).basis.get_rotation_quaternion()
	var size := now.basis.get_scale()
	var mixed := now.basis.get_rotation_quaternion().slerp(goal, weight)
	var o := now.origin if at == Vector3.INF else now.origin.lerp(at, lift)
	sk.set_bone_global_pose(id, Transform3D(Basis(mixed).scaled(size), o))
