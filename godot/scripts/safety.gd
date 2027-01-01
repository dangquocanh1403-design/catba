class_name SafetyGear
extends Node3D
## Mũ bảo hiểm (xe máy) và dây an toàn (ô tô, xe điện) của người chơi: động tác đội, thắt, tháo; chưa xong thì Vehicle không cho xe chạy.
## Nằm trong khung xương của nhân vật nên mũ theo đầu, dây ôm theo thân ở mọi tư thế, kể cả lúc văng khỏi xe.
## Hình dáng dựng theo ảnh mũ nửa đầu bán ở Việt Nam và hình hướng dẫn thắt dây ba điểm (nguồn: vehicles/NGUON.md); kích thước vừa đầu, vừa thân mô hình. Không ghi nhãn hiệu.

const HELMET_ON := 2.3 # giây đội mũ, cài quai
const HELMET_OFF := 1.6
const BELT_ON := 1.8 # giây kéo dây, cài khóa
const BELT_OFF := 1.1
const KEEP := 20.0 # giây còn đội mũ sau khi văng khỏi xe máy, rồi cất
const SPARE_HELMET := 0.7 # phần đau còn lại khi có đội mũ
const SPARE_BELT := 0.7 # như trên, có thắt dây
const MID := Vector3(0, 1.645, 0.047) # tâm mũ trên người đứng thẳng (hệ khung xương, mặt nhìn về +Z)
const ROUND := Vector3(0.124, 0.130, 0.148) # nửa kích thước vỏ mũ, m
const PEAK := 0.044 # m: lưỡi trai nhô ra (QCVN 2:2021 không cho quá 50 mm)
const MIRROR := Vector3(0.279, 0.355, 0.062) # gương phải tính từ cổ lái, giống nhau ở mọi xe máy: mũ úp lên đây lúc xe đậu
const WEB := 0.047 # m: bề rộng dây an toàn
## Tính từ hông người lái (hệ xe): chỗ dây ra khỏi cột cửa, chỗ neo dưới, khóa.
const RING := Vector3(-0.27, 0.60, 0.34)
const FLOOR_END := Vector3(-0.235, -0.10, 0.14)
const LATCH := Vector3(0.20, -0.035, 0.05)

static var _hats := {} # màu -> lưới mũ
static var _path := {} # dây ôm thân: tính từ lưới người, làm lại khi sửa nhân vật

var car: Vehicle # xe đang ngồi
var worn := false # mũ đang trên đầu mà không ngồi xe máy nào
var _home: Vehicle # xe máy có chiếc mũ đang đội
var _u := 0.0 # 0 chưa, 1 xong
var _way := 0
var _played := {}
var _age := 0.0
var _nag := 0.0
var _skip := 0
var _hat: MeshInstance3D
var _belt: MeshInstance3D
var _strip := ArrayMesh.new()
var _sk: Skeleton3D
var _worn_on := -1 # đời của thân người mà mũ, dây đang theo
var _head := -1
var _fit := Transform3D.IDENTITY # từ xương đầu tới tâm mũ
var _head_at := Transform3D.IDENTITY
var _carry := Transform3D.IDENTITY # mũ lúc đang cầm trên tay, hệ xe


static func of(p: Player) -> SafetyGear:
	if p.gear == null:
		var g := SafetyGear.new()
		g._sk = p._body.find_children("*", "Skeleton3D", true, false)[0]
		g._sk.add_child(g)
		g._setup()
		p.gear = g
	return p.gear


func _setup() -> void:
	_head = _sk.find_bone("head")
	_measure()
	_hat = MeshInstance3D.new()
	_hat.visible = false
	CharBody.cover(_sk, "bao_hiem", false)
	add_child(_hat)
	_belt = MeshInstance3D.new()
	_belt.mesh = _strip
	_belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_belt.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.2, 2))
	_belt.visible = false
	add_child(_belt)
	_sk.skeleton_updated.connect(_follow)


## Đo lại chỗ đội mũ, đường dây theo vóc người hiện tại.
func _measure() -> void:
	var age := int(_sk.get_meta("tuoi", 0))
	if age == _worn_on:
		return
	_worn_on = age
	_fit = CharBody.place(_sk, "head", Transform3D(Basis.IDENTITY, MID))
	_head_at = _sk.get_bone_global_rest(_head) * _fit
	_path = {}


# ---------- luật ----------

func attach(v: Vehicle) -> void:
	_measure()
	_way = 0
	_nag = 0.0
	if worn and (not v.spec.bike or v.pedalled()):
		_put_away()
	if worn:
		if _home != v and is_instance_valid(_home) and _home != null: # sang xe khác: mũ đi theo người, xe cũ có lại mũ của nó
			_home.show_hat(true)
		v.show_hat(false)
		_home = v
	car = v
	_u = 1.0 if worn else 0.0
	worn = false
	if v.spec.bike:
		_hat.mesh = hat(v.hat_colour)
	elif _path.is_empty():
		_path = _drape(_sk)


## Rời xe. Văng ra, nhảy ra mà mũ đang trên đầu thì vẫn đội.
func detach() -> void:
	if car == null:
		return
	var v := car
	car = null
	_belt.visible = false
	if v.spec.bike and _u > 0.72:
		worn = true
		_home = v
		_age = 0.0
	else:
		_hat.visible = false
		CharBody.cover(_sk, "bao_hiem", false)
		v.show_hat(true)
	_u = 0.0
	_way = 0


## Ngồi sau xe máy: đội mũ bác tài đưa cho, không phải tự làm động tác.
func lend(colour: Color) -> void:
	_measure()
	if not worn:
		_hat.mesh = hat(colour)
		_home = null
	worn = true
	_age = -INF
	CharBody.cover(_sk, "bao_hiem", true)


## Xuống xe thì trả mũ; văng khỏi xe (`keep`) thì còn đội một lúc rồi mới cất.
func give_back(keep := false) -> void:
	_age = 0.0
	if worn and not keep:
		_put_away()


func _put_away() -> void:
	worn = false
	_hat.visible = false
	CharBody.cover(_sk, "bao_hiem", false)
	if _home != null and is_instance_valid(_home):
		_home.show_hat(true)
	_home = null


## Đã đội mũ, thắt dây xong: xe được nổ máy, chạy.
func ready_to_go() -> bool:
	return car != null and (car.pedalled() or _u >= 1.0 and _way >= 0)


func off() -> bool:
	return _u <= 0.0


func busy() -> bool:
	return _way != 0


func helmeted() -> bool:
	return worn or car != null and bool(car.spec.bike) and _u > 0.72


func belted() -> bool:
	return car != null and not car.spec.bike and _u > 0.76


func start(on: bool) -> void:
	var way := 1 if on else -1
	if car == null or _way == way or on and _u >= 1.0 or not on and _u <= 0.0:
		return
	_way = way
	_played.clear()


## Phím đội mũ / thắt dây. Chỉ để đội, thắt; lúc xuống xe thì tự tháo, nên lỡ bấm thêm lần nữa cũng không sao.
func press() -> void:
	if car == null or _way != 0:
		return
	if car.pedalled():
		car.say("Đi xe đạp không cần đội mũ bảo hiểm", 1.5)
		return
	if _u < 1.0:
		start(true)
	else:
		car.say("Đã %s" % ("đội mũ bảo hiểm" if car.spec.bike else "thắt dây an toàn"), 1.5)


## Người chơi nhấn ga khi chưa đội mũ, chưa thắt dây.
func nag() -> void:
	if _nag > 0.0 or _way != 0 or _u >= 1.0:
		return
	_nag = 1.1
	Sounds.play("chuong_day" if not car.spec.bike else "ui_loi", "DongCo", 0.7)


func want() -> String:
	return "ĐỘI MŨ BẢO HIỂM" if car.spec.bike else "THẮT DÂY AN TOÀN"


func words() -> String:
	if _way > 0:
		return "Đang đội mũ, cài quai…" if car.spec.bike else "Đang thắt dây an toàn…"
	if _way < 0:
		return "Đang tháo mũ…" if car.spec.bike else "Đang tháo dây an toàn…"
	return "" if _u >= 1.0 else "%s: %s rồi mới chạy được" % [Keys.text("an_toan"), want()]


## Vehicle gọi mỗi nhịp vật lý khi đang ngồi trên xe.
func tick(delta: float) -> void:
	_nag -= delta
	if _way == 0:
		return
	var bike: bool = car.spec.bike
	var was := _u
	var time := (HELMET_ON if _way > 0 else HELMET_OFF) if bike else (BELT_ON if _way > 0 else BELT_OFF)
	_u = clampf(_u + _way * delta / time, 0.0, 1.0)
	if bike:
		_cue(was, 0.86, "mu_cai")
		_cue(was, 0.62, "mu_doi")
	else:
		_cue(was, 0.24 if _way > 0 else 0.70, "day_keo")
		_cue(was, 0.76, "day_cai")
	if _u >= 1.0:
		_way = 0
		if car.spec.start != "" and car.can_run():
			Sounds.play(car.spec.start, "DongCo", 0.8)
	elif _u <= 0.0:
		_way = 0


func _cue(was: float, at: float, clip: String) -> void:
	if (was - at) * (_u - at) <= 0.0 and not _played.has(clip):
		_played[clip] = true
		Sounds.play(clip, "DongCo", 0.8)


## Xong ngay, không diễn động tác (bài thử, chụp ảnh).
func finish() -> void:
	_u = 1.0
	_way = 0


func _process(delta: float) -> void:
	if worn and car == null:
		_age += delta
		if _age > KEEP:
			_put_away()


# ---------- tay ----------

static func _s(u: float, a: float, b: float) -> float:
	return smoothstep(a, b, u)


## Chồng lên tư thế ngồi lái: tay rời tay lái, vô lăng đi lấy mũ, kéo dây.
func hands(pose: RidePose) -> void:
	if _u <= 0.0 or _u >= 1.0:
		return
	if car.spec.bike:
		_hat_hands(pose)
	else:
		_belt_hands(pose)


func _move(pose: RidePose, k: int, w: float, at: Vector3, fingers: Vector3, palm: Vector3) -> void:
	pose.hands[k] = (pose.hands[k] as Vector3).lerp(at, w)
	pose.reach[k] = (pose.reach[k] as Vector3).normalized().lerp(fingers.normalized(), w)
	pose.press[k] = (pose.press[k] as Vector3).normalized().lerp(palm.normalized(), w)


func _hat_hands(pose: RidePose) -> void:
	var on := pose.frame.affine_inverse() * _head_at
	on.basis = on.basis.orthonormalized()
	var hung := car.hat_rest()
	var over := on.translated(Vector3(0, 0.17, -0.05)) # đưa qua khỏi đỉnh đầu rồi mới úp xuống
	var lift := _s(_u, 0.18, 0.46)
	var down := _s(_u, 0.44, 0.66)
	_carry = hung.interpolate_with(over, lift).interpolate_with(on, down)
	_carry.origin += Vector3(0.0, 0.10, 0.0) * sin(lift * PI)
	pose.lean += 0.24 * _s(_u, 0.02, 0.17) * (1.0 - _s(_u, 0.20, 0.42))
	var leave := _s(_u, 0.93, 1.0)
	var chin := _s(_u, 0.67, 0.78)
	for k in 2:
		var s := -1.0 if k == 0 else 1.0 # hệ mũ: bên phải người đội là -X
		var hold := _carry * Vector3(s * 0.128, -0.015, 0.0)
		var fingers := _carry.basis * Vector3(-s * 0.25, 1.0, 0.25)
		var palm := _carry.basis * Vector3(-s, 0.0, 0.0)
		if k == 0: # lấy mũ trên gương: nắm từ phía sau rồi trượt sang bên
			var side := _s(_u, 0.24, 0.44)
			hold = (_carry * Vector3(0.0, 0.055, -0.140)).lerp(hold, side)
			fingers = (_carry.basis * Vector3(0.0, 1.0, 0.6)).lerp(fingers, side)
			palm = (_carry.basis * Vector3(0.0, 0.0, 1.0)).lerp(palm, side)
		var knot := on * Vector3(s * 0.030 + 0.040, -0.172, 0.045) # khóa quai nằm bên trái cằm
		hold = hold.lerp(knot, chin)
		fingers = fingers.lerp(on.basis * Vector3(-s * 0.8, 0.75, -0.1), chin)
		palm = palm.lerp(on.basis * Vector3(-s * 0.35, 0.45, -1.0), chin)
		var come := _s(_u, 0.0, 0.17) if k == 0 else _s(_u, 0.26, 0.42)
		_move(pose, k, come * (1.0 - leave), hold, fingers, palm)


## Chỗ cái chốt dây đang ở, hệ xe.
func _tongue() -> Vector3:
	var h: Vector3 = car.spec.hips
	var rest := h + _stow(0.62)
	var end := h + LATCH + Vector3(0, 0.03, 0)
	var t := _s(_u, 0.22, 0.76)
	return rest.lerp(end, t) + Vector3(0.02, 0.10, -0.30) * sin(t * PI)


## Dây lúc chưa thắt: buông dọc cột cửa. t: 0 ở trên, 1 ở dưới.
static func _stow(t: float) -> Vector3:
	return RING.lerp(FLOOR_END, t) + Vector3(0.015, 0, -0.03) * sin(t * PI)


func _belt_hands(pose: RidePose) -> void:
	var w := _s(_u, 0.0, 0.20) * (1.0 - _s(_u, 0.82, 1.0))
	var t := _s(_u, 0.22, 0.76)
	_move(pose, 1, w, _tongue() + Vector3(-0.03, 0.02, -0.02), Vector3(0.55, -0.2, 0.75).lerp(Vector3(0.85, -0.65, 0.25), t), Vector3(0.7, 0.0, 0.7).lerp(Vector3(0.1, -0.8, 0.5), t))
	var twist := 0.20 * w * (1.0 - _s(_u, 0.25, 0.55)) - 0.08 * w * _s(_u, 0.4, 0.7)
	pose.turn += twist # ngoái sang trái lấy dây, rồi cúi về phía khóa


# ---------- hình ----------

## Khung xương vừa tính xong tư thế cuối cùng.
func _follow() -> void:
	_head_at = _sk.get_bone_global_pose(_head) * _fit
	if car != null and car._pose != null:
		if car.spec.bike:
			var shown := _u > 0.0
			_hat.visible = shown
			CharBody.cover(_sk, "bao_hiem", shown)
			car.show_hat(not shown)
			_hat.transform = _head_at if _u > 0.66 or not shown else car._pose.frame * _carry
		else:
			_belt.visible = car.state in [Vehicle.DRIVING, Vehicle.LEAVING, Vehicle.ENTERING] and car._pose.w_hips > 0.6 and not car.ruined()
			_skip = (_skip + 1) % 4
			if _belt.visible and (_u < 1.0 or _skip == 0): # đã thắt thì người gần như ngồi yên, bốn khung hình dựng lại một lần
				_weave(car._pose.frame)
	elif worn:
		_hat.visible = true
		CharBody.cover(_sk, "bao_hiem", true)
		_hat.transform = _head_at


## Mũ vừa đầu, dùng chung cho mọi xe máy có cùng màu mũ.
static func hat(c: Color) -> ArrayMesh:
	if not _hats.has(c):
		_hats[c] = HelmetMesh.build(c)
	return _hats[c]


## Đường dây ôm thân trên người đứng thẳng: mỗi điểm bám vào các xương của chỗ áo gần nhất.
static func _drape(sk: Skeleton3D) -> Dictionary:
	var k := sk.motion_scale # cao thấp so với người gốc
	var v := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var skin: Skin
	for mi: MeshInstance3D in sk.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.name in ["than", "quan_ao"]):
		skin = mi.skin
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bo.size() / p.size()
			for i in p.size():
				if absf(p[i].x) < 0.20 and p[i].y > 0.9 * k and p[i].y < 1.5 * k: # chỉ phần thân trên
					v.append(p[i])
					for e in 4:
						bones.append(bo[i * per + e])
						weights.append(we[i * per + e])
	var each := 4
	var chest := []
	# Từ sau vai trái, qua giữa xương đòn, chéo ngực xuống hông phải (trái của người là +X).
	for e: Array in [[Vector3(0.112, 1.40, -0.055), Vector3(0, 1, -0.7)], [Vector3(0.108, 1.42, -0.02), Vector3(0, 1, 0)], [Vector3(0.102, 1.41, 0.03), Vector3(0, 1, 0.6)], [Vector3(0.092, 1.375, 0.07), Vector3(0, 0.45, 1)],
			[Vector3(0.076, 1.33, 0.1), Vector3(0, 0.15, 1)], [Vector3(0.055, 1.28, 0.1), Vector3(0, 0, 1)], [Vector3(0.030, 1.225, 0.1), Vector3(0, 0, 1)], [Vector3(0.003, 1.17, 0.1), Vector3(0, 0, 1)],
			[Vector3(-0.026, 1.115, 0.1), Vector3(0, 0, 1)], [Vector3(-0.056, 1.065, 0.1), Vector3(0, 0, 1)], [Vector3(-0.090, 1.025, 0.09), Vector3(-0.2, 0, 1)], [Vector3(-0.125, 1.0, 0.07), Vector3(-0.7, 0, 1)]]:
		chest.append(_touch(v, bones, weights, each, skin, sk, (e[0] as Vector3) * Vector3(1, k, 1), e[1]))
	var lap := []
	for e: Array in [[-0.182, 1.010, 0.010], [-0.158, 1.062, 0.066], [-0.108, 1.092, 0.126], [-0.054, 1.078, 0.166], [0.0, 1.066, 0.176], [0.054, 1.078, 0.166], [0.108, 1.092, 0.126], [0.158, 1.062, 0.066], [0.182, 1.010, 0.010]]:
		# Vòng qua xương hông, trên gốc đùi lúc ngồi: bám xương chậu, không trượt theo đùi, theo bụng.
		lap.append([Vector3(e[0], float(e[1]) * k, e[2]), Vector3(float(e[0]) * 5.0, 0.75, 1.0).normalized(), [[sk.find_bone("pelvis"), 1.0]]])
	return {"nguc": chest, "hong": lap}


## [điểm trên mặt áo, hướng ra ngoài, [[xương, trọng số], ...]].
static func _touch(v: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, each: int, skin: Skin, sk: Skeleton3D, near: Vector3, way: Vector3) -> Array:
	var d := way.normalized()
	var best := -1
	var far := -INF
	for i in v.size():
		var q := v[i] - near
		var along := q.dot(d)
		if along > far and (q - d * along).length() < 0.030 and absf(along) < 0.16:
			far = along
			best = i
	var list := []
	if best < 0: # người rất gầy hoặc rất mập: không thấy áo ở chỗ này thì bám lồng ngực
		return [near, d, [[sk.find_bone("spine_03"), 1.0]]]
	for k in each:
		var w := weights[best * each + k]
		if w > 0.02:
			var bind := bones[best * each + k]
			var b := skin.get_bind_bone(bind)
			list.append([b if b >= 0 else sk.find_bone(skin.get_bind_name(bind)), w])
	return [near + d * (far + 0.008), d, list]


func _posed(q: Array, now: Dictionary) -> Array:
	var at := Vector3.ZERO
	var out := Vector3.ZERO
	var sum := 0.0
	for e: Array in q[2]:
		if not now.has(e[0]):
			now[e[0]] = _sk.get_bone_global_pose(e[0]) * _sk.get_bone_global_rest(e[0]).affine_inverse()
		var m: Transform3D = now[e[0]]
		at += m * (q[0] as Vector3) * float(e[1])
		out += m.basis * (q[1] as Vector3) * float(e[1])
		sum += float(e[1])
	return [at / sum, out.normalized()]


## Dựng lại dải dây theo tư thế hiện tại.
func _weave(frame: Transform3D) -> void:
	var now := {}
	var h: Vector3 = car.spec.hips
	var ring := frame * (h + RING)
	var floor_end := frame * (h + FLOOR_END)
	var latch := frame * (h + LATCH)
	var tongue := frame * _tongue()
	var snug := _s(_u, 0.50, 0.84) # dây từ căng thẳng chuyển sang ôm người, vai trước, hông sau
	var lap_only: bool = car.kind == "xe_dien" # xe điện du lịch: dây hai điểm ngang hông
	var up := frame.basis.y.normalized()
	var back := (frame.basis.z).normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	if not lap_only:
		var chest: Array = _path.nguc
		pts.append([ring, -back])
		for i in chest.size():
			var t := (i + 1.0) / (chest.size() + 1.0)
			var q := _posed(chest[i], now)
			# Chưa thắt: buông thẳng cạnh cột cửa. Đang kéo: võng trước ngực.
			var loose := ring.lerp(tongue, t) - back * 0.26 * sin(t * PI) * _s(_u, 0.15, 0.4)
			var hug := _s(_u, 0.20 + 0.36 * t, 0.44 + 0.40 * t)
			pts.append([loose.lerp(q[0], hug) - back * 0.07 * sin(hug * PI), (-back).lerp(q[1], hug).normalized()])
		pts.append([tongue, -back])
		_ribbon(st, _curve(pts), WEB, Color(0.085, 0.088, 0.095))
	pts = [[tongue, -back]]
	var lap: Array = _path.hong
	for i in lap.size():
		var t := (i + 1.0) / (lap.size() + 1.0)
		var q := _posed(lap[i], now)
		pts.append([(tongue.lerp(floor_end, t) - back * 0.12 * sin(t * PI) * _s(_u, 0.15, 0.4)).lerp(q[0], snug), (-back).lerp(q[1], snug).normalized()])
	pts.append([floor_end, -back])
	_ribbon(st, _curve(pts), WEB, Color(0.085, 0.088, 0.095))
	# Chốt kim loại, khóa có nút đỏ, vòng dẫn trên cột cửa.
	var side := frame.basis.x.normalized()
	var way := (latch - tongue).normalized() if tongue.distance_to(latch) > 0.05 else -up
	_box(st, tongue, Basis(side, up, back), Vector3(0.030, 0.012, 0.007), Color(0.10, 0.10, 0.11))
	_box(st, tongue + way * 0.020, Basis(side, up, back), Vector3(0.013, 0.016, 0.0025), Color(0.72, 0.73, 0.75))
	_box(st, latch - up * 0.022, Basis(side, up, back), Vector3(0.017, 0.032, 0.012), Color(0.07, 0.07, 0.075))
	_box(st, latch + up * 0.008 - back * 0.0115, Basis(side, up, back), Vector3(0.012, 0.006, 0.0025), Color(0.80, 0.06, 0.05))
	_ribbon(st, [[latch - up * 0.05, -back], [latch - up * 0.12 + back * 0.03, -back]], 0.022, Color(0.06, 0.06, 0.06))
	if not lap_only:
		_box(st, ring, Basis(side, up, back), Vector3(0.034, 0.010, 0.010), Color(0.10, 0.10, 0.11))
	_strip.clear_surfaces()
	st.set_material(HelmetMesh.trim())
	st.commit(_strip)


## Làm mềm đường gấp khúc: mỗi đoạn chia ba theo Catmull-Rom.
static func _curve(p: Array) -> Array:
	var out := []
	for i in p.size() - 1:
		var a: Array = p[maxi(i - 1, 0)]
		var d: Array = p[mini(i + 2, p.size() - 1)]
		for j in 3:
			var t := j / 3.0
			out.append([(p[i][0] as Vector3).cubic_interpolate(p[i + 1][0], a[0], d[0], t), (p[i][1] as Vector3).lerp(p[i + 1][1], t).normalized()])
	out.append(p[-1])
	return out


static func _ribbon(st: SurfaceTool, p: Array, wide: float, c: Color) -> void:
	var rows := []
	for i in p.size():
		var way: Vector3 = (p[mini(i + 1, p.size() - 1)][0] - p[maxi(i - 1, 0)][0]).normalized()
		var n: Vector3 = p[i][1]
		var s := way.cross(n).normalized() * wide * 0.5
		var o: Vector3 = p[i][0]
		rows.append([o - s, o - s * 0.8 + n * 0.0018, o + s * 0.8 + n * 0.0018, o + s, n])
	for i in rows.size() - 1:
		for k in 3:
			var face: Vector3 = ((rows[i + 1][k + 1] - rows[i][k]) as Vector3).cross(rows[i][k + 1] - rows[i + 1][k])
			for e: Array in ([[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]] if face.dot(rows[i][4]) < 0.0 else [[i, k], [i + 1, k + 1], [i + 1, k], [i, k], [i, k + 1], [i + 1, k + 1]]):
				st.set_color(c.lightened(0.10) if k != 1 else c) # hai mép dệt sáng hơn
				st.set_normal(rows[e[0]][4])
				st.add_vertex(rows[e[0]][e[1]])


static func _box(st: SurfaceTool, at: Vector3, b: Basis, half: Vector3, c: Color) -> void:
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var w := n.cross(u)
			for q: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
				st.set_color(c)
				st.set_normal(b * n)
				st.add_vertex(at + b * ((n + u * q.x + w * q.y) * half))
