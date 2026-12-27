class_name Vehicle
extends CharacterBody3D
## Xe người chơi lái được: ô tô, xe máy, xe điện du lịch. Đầu xe quay về -Z, gốc ở mặt đường giữa hai trục bánh.
## Bốn (hai) bánh dò mặt đất bằng tia nên xe nghiêng theo dốc, leo gờ thấp, rơi khi hết đường; thân là khối lồi va chạm với nhà, tường, xe khác.
## Lên xe: đi tới bên cửa, mở cửa, ngồi vào, đóng cửa, nổ máy. Xuống xe làm ngược lại. Tốc độ, độ bám: ESTIMATED, chỉnh cho dễ lái.
## Danh sách xe trên bản đồ, phím bấm, đèn đêm: scripts/fleet.gd. Mẫu xe: scripts/vehicle_models.gd.

enum {PARKED, COMING, ENTERING, DRIVING, LEAVING}

## Kích thước (m) khớp với tools/make-vehicles.py. top: tốc độ tối đa (km/h, theo yêu cầu 27/12/2026: ô tô 170, xe số và xe ga thường 125, còn lại tuỳ loại); push: gia tốc; grip: gia tốc ngang tối đa khi cua.
## hips: hông người lái; feet: cổ chân; ajar: góc mở cửa; stand: chỗ đứng trước khi lên (hệ xe).
## box: thân vuông tới nóc; tilt: độ ngả vô lăng; climb: bước lên cao thêm chừng này khi vào xe.
const KINDS := {
	"oto_gam_cao": {"name": "ô tô gầm cao", "bike": false, "top": 170, "back": 5.0, "push": 7.6, "brake": 12, "grip": 9.0, "steer": 0.58,
		"axle": [-1.29, 1.29], "track": 0.768, "r": 0.335, "half": Vector3(0.89, 1.60, 2.10), "hips": Vector3(-0.37, 0.64, 0.10), "feet": [Vector3(-0.27, 0.36, -0.74), Vector3(-0.47, 0.36, -0.70)],
		"wheel": 0.185, "lean": -0.16, "stand": Vector3(-1.38, 0, 0.12), "door": true, "cam": 6.6, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.62, 0.72, -2.0), Vector3(0.62, 0.72, -2.0)], "roof": 1.62},
	"oto_bon_cua": {"name": "ô tô bốn cửa", "bike": false, "top": 170, "back": 5.0, "push": 8.2, "brake": 12.5, "grip": 9.8, "steer": 0.56,
		"axle": [-1.34, 1.34], "track": 0.771, "r": 0.32, "half": Vector3(0.885, 1.42, 2.30), "hips": Vector3(-0.37, 0.52, 0.14), "feet": [Vector3(-0.27, 0.30, -0.76), Vector3(-0.47, 0.30, -0.72)],
		"wheel": 0.185, "lean": -0.26, "stand": Vector3(-1.38, 0, 0.12), "door": true, "cam": 6.4, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.62, 0.66, -2.2), Vector3(0.62, 0.66, -2.2)], "roof": 1.45},
	"xe_dien": {"name": "xe điện", "bike": false, "top": 60, "back": 2.5, "push": 3.2, "brake": 8, "grip": 5.5, "steer": 0.62,
		"axle": [-1.42, 1.42], "track": 0.655, "r": 0.29, "half": Vector3(0.755, 2.05, 2.50), "hips": Vector3(-0.38, 0.92, -1.20), "feet": [Vector3(-0.28, 0.49, -1.72), Vector3(-0.48, 0.49, -1.70)],
		"wheel": 0.20, "lean": -0.02, "stand": Vector3(-1.22, 0, -1.55), "door": false, "box": true, "tilt": -0.75, "climb": 0.16, "cam": 7.6, "sound": "may_xe_dien", "start": "", "horn": "coi_xe_may", "lamps": [Vector3(-0.5, 0.75, -2.5), Vector3(0.5, 0.75, -2.5)], "roof": 2.10},
	"xe_tay_ga": {"name": "xe tay ga", "bike": true, "top": 125, "back": 1.4, "push": 6.4, "brake": 10.5, "grip": 8.0, "steer": 0.62,
		"axle": [-0.635, 0.625], "track": 0.0, "r": 0.26, "half": Vector3(0.24, 1.10, 0.86), "hips": Vector3(0, 0.88, 0.26), "feet": [Vector3(0.10, 0.415, -0.17), Vector3(-0.10, 0.415, -0.17)],
		"grips": Vector3(0.300, 0.19, 0.115), "lean": 0.12, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.6, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.72)], "roof": 1.7},
	"xe_so": {"name": "xe số", "bike": true, "top": 125, "back": 1.4, "push": 6.4, "brake": 10, "grip": 8.0, "steer": 0.62,
		"axle": [-0.645, 0.58], "track": 0.0, "r": 0.29, "half": Vector3(0.24, 1.10, 0.88), "hips": Vector3(0, 0.86, 0.24), "feet": [Vector3(0.21, 0.285, 0.13), Vector3(-0.21, 0.285, 0.13)],
		"grips": Vector3(0.300, 0.16, 0.105), "lean": 0.14, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.6, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.72)], "roof": 1.7},
	"oto_nho": {"name": "ô tô nhỏ", "bike": false, "top": 155, "back": 5.0, "push": 7.2, "brake": 12, "grip": 9.2, "steer": 0.6,
		"axle": [-1.19, 1.19], "track": 0.7, "r": 0.285, "half": Vector3(0.8, 1.5, 1.83), "hips": Vector3(-0.34, 0.53, 0.16), "feet": [Vector3(-0.24, 0.31, -0.74), Vector3(-0.44, 0.31, -0.70)],
		"wheel": 0.185, "lean": -0.24, "stand": Vector3(-1.3, 0, 0.12), "door": true, "cam": 5.8, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.55, 0.62, -1.75), Vector3(0.55, 0.62, -1.75)], "roof": 1.52},
	"oto_taxi": {"name": "taxi điện", "bike": false, "top": 150, "back": 5.0, "push": 8.0, "brake": 12, "grip": 9.2, "steer": 0.58,
		"axle": [-1.3, 1.3], "track": 0.768, "r": 0.33, "half": Vector3(0.885, 1.6, 2.12), "hips": Vector3(-0.37, 0.54, 0.13), "feet": [Vector3(-0.27, 0.32, -0.77), Vector3(-0.47, 0.32, -0.73)],
		"wheel": 0.185, "lean": -0.22, "stand": Vector3(-1.38, 0, 0.12), "door": true, "cam": 6.5, "sound": "may_xe_dien", "start": "", "horn": "coi_oto", "lamps": [Vector3(-0.62, 0.7, -2.0), Vector3(0.62, 0.7, -2.0)], "roof": 1.62},
	"oto_ban_tai": {"name": "xe bán tải", "bike": false, "top": 170, "back": 5.0, "push": 7.4, "brake": 11.5, "grip": 8.8, "steer": 0.56,
		"axle": [-1.61, 1.61], "track": 0.79, "r": 0.385, "half": Vector3(0.935, 1.82, 2.62), "hips": Vector3(-0.37, 0.82, 0.03), "feet": [Vector3(-0.27, 0.6, -0.87), Vector3(-0.47, 0.6, -0.83)],
		"wheel": 0.185, "lean": -0.14, "stand": Vector3(-1.44, 0, 0.04), "door": true, "climb": 0.10, "cam": 7.4, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.65, 0.85, -2.5), Vector3(0.65, 0.85, -2.5)], "roof": 1.84},
	"xe_16_cho": {"name": "xe 16 chỗ", "bike": false, "top": 140, "back": 5.0, "push": 5.8, "brake": 11, "grip": 8.2, "steer": 0.56,
		"axle": [-1.86, 1.86], "track": 0.865, "r": 0.335, "half": Vector3(0.985, 2.38, 2.86), "hips": Vector3(-0.46, 0.97, -0.84), "feet": [Vector3(-0.36, 0.67, -1.72), Vector3(-0.56, 0.67, -1.68)],
		"wheel": 0.185, "lean": -0.02, "stand": Vector3(-1.5, 0, -0.8), "door": true, "box": true, "climb": 0.12, "cam": 8.6, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.65, 0.8, -2.75), Vector3(0.65, 0.8, -2.75)], "roof": 2.4},
	"xe_khach": {"name": "xe khách", "bike": false, "top": 120, "back": 3.5, "push": 4.2, "brake": 9.5, "grip": 6.8, "steer": 0.6,
		"axle": [-2.95, 2.95], "track": 1.085, "r": 0.49, "half": Vector3(1.245, 3.35, 5.3), "hips": Vector3(-0.62, 0.96, -3.80), "feet": [Vector3(-0.52, 0.68, -4.62), Vector3(-0.72, 0.68, -4.58)],
		"wheel": 0.22, "lean": -0.02, "stand": Vector3(-1.78, 0, -3.86), "door": true, "box": true, "tilt": -0.80, "climb": 0.26, "cam": 13.5, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.95, 0.75, -5.2), Vector3(0.95, 0.75, -5.2)], "roof": 3.4},
	"xe_tai": {"name": "xe tải nhỏ", "bike": false, "top": 115, "back": 4.0, "push": 4.8, "brake": 10, "grip": 7.2, "steer": 0.58,
		"axle": [-1.36, 1.36], "track": 0.745, "r": 0.335, "half": Vector3(0.89, 2.6, 2.6), "hips": Vector3(-0.42, 1.0, -1.28), "feet": [Vector3(-0.32, 0.74, -2.06), Vector3(-0.52, 0.74, -2.02)],
		"wheel": 0.2, "lean": -0.02, "stand": Vector3(-1.42, 0, -1.36), "door": true, "box": true, "tilt": -0.75, "climb": 0.22, "cam": 8.6, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.62, 0.85, -2.5), Vector3(0.62, 0.85, -2.5)], "roof": 2.65},
	"xe_con_tay": {"name": "xe côn tay", "bike": true, "top": 150, "back": 1.4, "push": 7.6, "brake": 11, "grip": 8.6, "steer": 0.62,
		"axle": [-0.665, 0.625], "track": 0.0, "r": 0.295, "half": Vector3(0.24, 1.1, 0.95), "hips": Vector3(0, 0.9, 0.22), "feet": [Vector3(0.215, 0.37, 0.2), Vector3(-0.215, 0.37, 0.2)],
		"grips": Vector3(0.31, 0.167, 0.099), "lean": -0.02, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.7, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.75)], "roof": 1.7},
	"xe_cao_cao": {"name": "xe cào cào", "bike": true, "top": 135, "back": 1.4, "push": 7.4, "brake": 10, "grip": 8.2, "steer": 0.62,
		"axle": [-0.735, 0.635], "track": 0.0, "r": 0.335, "half": Vector3(0.26, 1.15, 1.02), "hips": Vector3(0, 1.02, 0.2), "feet": [Vector3(0.205, 0.355, 0.16), Vector3(-0.205, 0.355, 0.16)],
		"grips": Vector3(0.355, 0.16, 0.11), "lean": 0.06, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.8, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.75)], "roof": 1.7},
	"xe_ga_co": {"name": "xe ga cổ", "bike": true, "top": 125, "back": 1.4, "push": 6.2, "brake": 10, "grip": 7.8, "steer": 0.62,
		"axle": [-0.63, 0.62], "track": 0.0, "r": 0.25, "half": Vector3(0.24, 1.1, 0.88), "hips": Vector3(0, 0.87, 0.28), "feet": [Vector3(0.1, 0.385, -0.1), Vector3(-0.1, 0.385, -0.1)],
		"grips": Vector3(0.3, 0.15, 0.115), "lean": 0.12, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.6, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.7)], "roof": 1.7},
	"xe_ga_lon": {"name": "xe ga phân khối lớn", "bike": true, "top": 160, "back": 1.4, "push": 7.8, "brake": 11.5, "grip": 8.8, "steer": 0.62,
		"axle": [-0.775, 0.735], "track": 0.0, "r": 0.3, "half": Vector3(0.27, 1.15, 1.05), "hips": Vector3(0, 0.91, 0.28), "feet": [Vector3(0.2, 0.39, -0.16), Vector3(-0.2, 0.39, -0.16)],
		"grips": Vector3(0.328, 0.157, 0.148), "lean": 0.12, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 5.0, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.95)], "roof": 1.7},
}
const BOOST := 1.55 # giữ Shift: đạp hết ga, lên tốc độ nhanh hơn chừng này lần
const STRIDE := 0.42 # m: chạy nhanh thì chia bước tính để bánh dò mặt đường dày như lúc chạy chậm
const REACH := 2.4 # m: đứng cách thân xe chừng này thì lên được
const RAKE := 0.45 # rad: cổ lái xe máy ngả ra sau
const FOLD := -1.35 # rad: chân chống gập lên
const PARK_LEAN := 0.10 # rad: xe máy dựng chân chống nghiêng trái
const FORD := 0.45 # m: nước sâu quá mức này thì không cho xuống

var kind := "xe_tay_ga"
var spec := {}
var paint: Variant
var terrain: IslandTerrain
var sea_level := -0.25
var home := Transform3D.IDENTITY
var rider: Player
var state := PARKED
var speed := 0.0 # m/s dọc thân, dương là tới
var braking := false
var grounded := true
var settled := false # đã đặt bánh đúng mặt đất
var lights_on := false
var said := ""
var bumps := 0
var away := 0.0 # giây bị bỏ lại xa người chơi
var _said_until := 0.0
var _clock := 0.0
var _u := 0.0 # tiến độ lên/xuống xe 0..1
var _path: Array = []
var _exit := Vector3.INF
var _stand := Transform3D.IDENTITY # chỗ người đứng lúc bắt đầu bước lên / lúc xuống xong
var _wants_out := false
var _helm := 0.0 # tay lái đã làm mượt -1..1
var _spin := 0.0 # rad/s quay thân
var _pitch := 0.0
var _roll := 0.0
var _fall := 0.0
var _step := 0.0 # bậc cao nhất trước bánh ở chỗ đang đứng
var _bank := 0.0
var _dive := 0.0
var _hop := 0.0 # nhún
var _hop_v := 0.0
var _prop := 1.0 # chân chống: 1 dựng, 0 gập
var _door := 0.0
var _turned := 0.0 # góc bánh xe đã quay
var _was := Transform3D.IDENTITY
var _now := Transform3D.IDENTITY
var _shell: Node3D
var _parts := {}
var _rest := {}
var _lamps: Array[SpotLight3D] = []
var _front_lights: Array = []
var _rear_lights: Array = []
var _tail_level := -1
var _pose: RidePose
var _old_cam := 6.0
var _foot_down := 0.0
var _played := {}


func launch(which: String, colour: Variant, at: Transform3D) -> void:
	kind = which
	spec = KINDS[which]
	paint = colour
	home = at
	transform = at
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	safe_margin = 0.02
	process_priority = -5 # người và camera tính sau xe
	_shell = VehicleModels.make(which, colour)
	_shell.top_level = true
	add_child(_shell)
	for n: String in ["than", "cua", "volang", "co_lai", "chan_chong", "banh_truoc_t", "banh_truoc_p", "banh_sau_t", "banh_sau_p", "banh_truoc_g", "banh_sau_g"]:
		var part := _shell.find_child(n, true, false) as Node3D
		if part:
			_parts[n] = part
			_rest[n] = part.transform
	for mi: MeshInstance3D in _shell.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 260.0 if not spec.bike else 170.0
		mi.visibility_range_end_margin = 8.0
		if mi.name in ["volang", "chan_chong"]:
			mi.visibility_range_end = 60.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_front_lights = VehicleModels.lights_of(_shell, "den_truoc")
	_rear_lights = VehicleModels.lights_of(_shell, "den_sau")
	add_child(_hull())
	_now = at
	_was = at
	_prop = 1.0
	_draw(1.0)
	_asleep(true)


## Khối va chạm: đáy cao hơn mặt đường 0,36 m để leo gờ, dốc; vát ở mũi, đuôi và nóc.
func _hull() -> CollisionShape3D:
	var h: Vector3 = spec.half
	var pts := PackedVector3Array()
	var rows := [[0.36, 0.80, 0.93], [0.62, 1.0, 1.0], [0.95, 1.0, 0.98], [h.y, 0.78, 0.55 if not spec.bike else 0.6]]
	if spec.has("box"):
		rows = [[0.36, 0.85, 0.93], [0.62, 1.0, 1.0], [1.0, 1.0, 0.98], [h.y, 0.98, 0.86]]
	for r: Array in rows:
		for z: float in [-1.0, 1.0]:
			for x: float in [-1.0, 1.0]:
				pts.append(Vector3(x * h.x * float(r[1]), r[0], z * h.z * float(r[2]) * 0.86))
				pts.append(Vector3(x * h.x * float(r[1]) * 0.72, r[0], z * h.z * float(r[2])))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var col := CollisionShape3D.new()
	col.shape = shape
	return col


func forward() -> Vector3:
	return -global_basis.z


func title() -> String:
	return spec.name


func say(text: String, seconds: float) -> void:
	said = text
	_said_until = _clock + seconds


func _asleep(on: bool) -> void:
	set_physics_process(not on)
	set_process(not on)


# ---------- lên, xuống xe ----------

## Khoảng cách từ điểm tới hộp thân xe, tính theo mặt bằng.
func gap(p: Vector3) -> float:
	var q := to_local(p)
	var h: Vector3 = spec.half
	if absf(q.y) > 2.2:
		return INF
	return Vector2(maxf(absf(q.x) - h.x, 0.0), maxf(absf(q.z) - h.z, 0.0)).length()


func board(p: Player) -> void:
	if rider or state != PARKED:
		return
	settle()
	rider = p
	p.riding = self
	add_collision_exception_with(p)
	p.velocity = Vector3.ZERO
	p.swimming = false
	_old_cam = p.cam_distance
	_wants_out = false
	_played.clear()
	if _pose == null:
		_pose = RidePose.new()
	var sk: Skeleton3D = p._body.find_children("*", "Skeleton3D", true, false)[0]
	if _pose.get_parent() != sk:
		sk.add_child(_pose)
		sk.move_child(_pose, 0) # tính trước, để tay cầm đồ ăn (ArmPose) chồng lên sau
	_u = 0.0
	away = 0.0
	_path = _way_round(p.global_position)
	state = COMING
	_asleep(false)


## Đường đi bộ vòng quanh đầu (đuôi) xe tới chỗ đứng bên trái.
func _way_round(from: Vector3) -> Array:
	var h: Vector3 = spec.half
	var q := to_local(from)
	var out := []
	var goal: Vector3 = spec.stand
	if q.x > -h.x and absf(q.z) < h.z + 0.4 or q.x > h.x * 0.5:
		var s := -1.0 if q.z < goal.z else 1.0
		if q.x > h.x * 0.5:
			out.append(Vector3(h.x + 0.5, 0, s * (h.z + 0.45)))
		out.append(Vector3(-h.x - 0.45, 0, s * (h.z + 0.45)))
	out.append(goal)
	var last := from + Vector3.UP * 0.9
	var path := []
	for v: Vector3 in out:
		var w := to_global(v)
		w.y = _floor_at(w)
		var ray := PhysicsRayQueryParameters3D.create(last, w + Vector3.UP * 0.9, 1, [get_rid(), rider.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return [_ground_point(goal)] # vướng tường: tới thẳng cửa
		path.append(w)
		last = w + Vector3.UP * 0.9
	return path


func _ground_point(v: Vector3) -> Vector3:
	var w := to_global(v)
	w.y = _floor_at(w)
	return w


func _floor_at(w: Vector3) -> float:
	var g := _ray(w, 1.0, 1.6)
	return g if is_finite(g) else global_position.y


func leave() -> void:
	match state:
		COMING, ENTERING:
			if state == COMING:
				release()
		DRIVING:
			if absf(speed) > 1.2:
				_wants_out = true
				say("Đang dừng xe để xuống", 2.0)
			else:
				_step_out()


func _step_out() -> void:
	_wants_out = false
	var spot := exit_spot()
	if spot == Vector3.INF:
		say("Chỗ này chật quá, không mở được cửa. Nhích xe ra một chút", 3.0)
		return
	speed = 0.0
	_exit = spot
	_stand = Transform3D(Basis(Vector3.UP, _yaw()), spot)
	_u = 0.0
	_played.clear()
	state = LEAVING


## Chỗ đứng trống gần cửa nhất: bên trái, bên phải, rồi sau và trước xe.
func exit_spot() -> Vector3:
	var h: Vector3 = spec.half
	var s: Vector3 = spec.stand
	var space := get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.30
	body.height = 1.7
	var skip: Array[RID] = [get_rid()]
	if rider:
		skip.append(rider.get_rid())
	for v: Vector3 in [s, s + Vector3(0, 0, 0.9), s - Vector3(0, 0, 0.9), s + Vector3(-0.5, 0, 0), Vector3(-s.x, 0, s.z), Vector3(-s.x, 0, s.z + 0.9), Vector3(-s.x + 0.5, 0, s.z - 0.8), Vector3(0, 0, h.z + 0.55), Vector3(0, 0, -h.z - 0.55), Vector3(-h.x - 0.6, 0, h.z + 0.6), Vector3(h.x + 0.6, 0, h.z + 0.6)]:
		var w := to_global(v)
		var g := _ray(w, 1.0, 2.0)
		if not is_finite(g) or absf(g - global_position.y) > 1.3 or g < _water(w) - 0.9:
			continue
		var o := PhysicsShapeQueryParameters3D.new()
		o.shape = body
		o.transform = Transform3D(Basis.IDENTITY, Vector3(w.x, g + 0.95, w.z))
		o.exclude = skip
		if space.intersect_shape(o, 1).is_empty():
			return Vector3(w.x, g + 0.03, w.z)
	return Vector3.INF


## Thả người lái ngay tại chỗ (dịch chuyển nhanh, chuyển sang bay, ngất).
func release() -> void:
	if rider == null:
		return
	var p := rider
	rider = null
	p.riding = null
	remove_collision_exception_with(p)
	p.cam_distance = _old_cam
	p.camera.fov = Settings.number("goc_nhin")
	p.velocity = Vector3.ZERO
	var yaw := p._body.global_rotation.y
	p._body.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	if _pose:
		_pose.w_hips = 0.0
		_pose.w_feet = [0.0, 0.0]
		_pose.w_hands = [0.0, 0.0]
	p._play("dung", 0.2)
	state = PARKED
	_wants_out = false
	braking = false
	set_lights(false)


func _yaw() -> float:
	var f := forward()
	return atan2(-f.x, -f.z)


# ---------- lái ----------

func _physics_process(delta: float) -> void:
	_clock += delta
	_was = _now
	match state:
		COMING:
			_come(delta)
		ENTERING:
			_u += delta / _enter_time()
			_cues(true)
			if _u >= 1.0:
				_u = 1.0
				state = DRIVING
				rider.cam_distance = spec.cam
				say("%s/%s: ga, lùi   %s: tăng tốc mạnh   %s/%s: lái   %s: phanh   %s: còi   %s: đèn   %s: xuống xe" % [Keys.text("move_forward"), Keys.text("move_back"), Keys.text("chay_nhanh"), Keys.text("move_left"), Keys.text("move_right"), Keys.text("nhay"), Keys.text("coi"), Keys.text("den_xe"), Keys.text("xe")], 7.0)
		LEAVING:
			_u += delta / _enter_time()
			_cues(false)
			if _u >= 1.0:
				var p := rider
				var spot := _exit
				release()
				p.global_position = spot
				p.yaw = p._smooth_yaw
	var gas := 0.0
	var helm := 0.0
	var hold := state != DRIVING
	var rush := false
	if state == DRIVING and not rider.busy:
		if _wants_out:
			hold = true
			if absf(speed) < 0.4:
				_step_out()
		else:
			gas = Input.get_axis("move_back", "move_forward")
			hold = Input.is_action_pressed("nhay")
			rush = Input.is_action_pressed("chay_nhanh")
		helm = Input.get_axis("move_left", "move_right")
	drive(delta, gas, helm, rush, hold)
	if rider:
		rider.velocity = forward() * speed if state == DRIVING else Vector3.ZERO
	elif absf(speed) < 0.01 and grounded and _door < 0.01 and _prop > 0.99 and absf(_hop) < 0.002 and absf(_bank) < 0.002:
		speed = 0.0
		_was = _now
		_draw(1.0)
		_asleep(true)


func _enter_time() -> float:
	return 1.75 if spec.door else (1.45 if spec.bike else 1.35)


func _come(delta: float) -> void:
	var p := rider
	var to: Vector3 = _path[0]
	var way := to - p.global_position
	var flat := Vector2(way.x, way.z)
	var pace := 3.4
	if flat.length() < pace * delta + 0.02:
		p.global_position = to
		_path.pop_front()
		if _path.is_empty():
			_stand = Transform3D(Basis(Vector3.UP, p._body.global_rotation.y), p.global_position)
			_u = 0.0
			state = ENTERING
			p._play("dung", 0.2)
		return
	p.global_position += way * minf(pace * delta / flat.length(), 1.0)
	p._body.global_rotation = Vector3(0, lerp_angle(p._body.global_rotation.y, atan2(-way.x, -way.z), minf(1.0, delta * 12.0)), 0)
	p._play("chay_cham", 0.15, pace / float(Player.STRIDE["chay_cham"]))


## Tiếng cửa, tiếng nổ máy đúng lúc trong động tác.
func _cues(entering: bool) -> void:
	var list := []
	if spec.door:
		list = [["cua_xe_mo", 0.06], ["cua_xe_dong", 0.80], [spec.start, 0.86]] if entering else [["cua_xe_mo", 0.05], ["cua_xe_dong", 0.84]]
	elif spec.start != "" and entering:
		list = [[spec.start, 0.80]]
	for c: Array in list:
		if _u >= float(c[1]) and not _played.has(c[0]):
			_played[c[0]] = true
			Sounds.play(c[0], "DongCo", 0.8)


## Một bước lái. `gas`, `helm` từ -1 tới 1 (helm dương: rẽ phải); `hold`: phanh.
func drive(delta: float, gas: float, helm: float, rush := false, hold := false) -> void:
	var before := speed
	braking = false
	var top := float(spec.top) / 3.6
	var push := float(spec.push) * (BOOST if rush else 1.0)
	if hold:
		speed = move_toward(speed, 0.0, float(spec.brake) * delta)
		braking = true
	elif gas > 0.0 and speed > -0.2:
		if speed < top:
			speed = minf(speed + gas * push * (1.0 - pow(maxf(speed, 0.0) / top, 2.0) * 0.92) * delta, top)
		else:
			speed = move_toward(speed, top, 2.2 * delta)
	elif gas < 0.0 and speed < 0.2:
		speed = move_toward(speed, gas * float(spec.back), float(spec.push) * 0.7 * delta)
	elif gas != 0.0: # bấm ngược chiều đang chạy: phanh
		speed = move_toward(speed, 0.0, float(spec.brake) * absf(gas) * delta)
		braking = true
	else:
		speed = move_toward(speed, 0.0, (0.9 + absf(speed) * 0.06) * delta)
	if grounded and (absf(speed) > 0.25 or gas != 0.0) and not hold:
		speed -= 9.8 * sin(_pitch) * 0.42 * delta
	if not grounded:
		speed = before
	_dive = lerpf(_dive, clampf((speed - before) / maxf(delta, 0.001), -9.0, 5.0) * (0.006 if not spec.bike else 0.004), 1.0 - exp(-delta * 7.0))
	# Tay lái: càng nhanh góc lái càng nhỏ để không văng.
	_helm = move_toward(_helm, helm, delta * (3.0 if helm != 0.0 else 4.5))
	var base: float = spec.axle[1] - spec.axle[0]
	var limit := minf(float(spec.steer), atan(float(spec.grip) * base / maxf(speed * speed, 0.01)))
	_spin = -speed * tan(_helm * limit) / base if grounded else _spin
	var still := absf(speed) < 0.001 and grounded and settled
	if not still:
		var steps := maxi(1, ceili(absf(speed) * delta / STRIDE))
		for i in steps:
			_travel(delta / steps)
	_bank = lerpf(_bank, (clampf(atan(speed * _spin / 9.8) * 0.9, -0.62, 0.62) if spec.bike else clampf(-speed * _spin * 0.0065, -0.05, 0.05)) if grounded else _bank, 1.0 - exp(-delta * 7.0))
	_hop_v += (-_hop * 190.0 - _hop_v * 17.0) * delta
	_hop = clampf(_hop + _hop_v * delta, -0.07, 0.07)
	_turned = fposmod(_turned + speed * delta / float(spec.r), TAU * 20.0)
	var idle := state == PARKED
	_prop = move_toward(_prop, 1.0 if idle or (state == LEAVING and _u > 0.15) or state == COMING or (state == ENTERING and _u < 0.62) else 0.0, delta * 3.5)
	_foot_down = move_toward(_foot_down, 1.0 if absf(speed) < 0.9 else 0.0, delta * 4.5)
	_now = global_transform


func _travel(delta: float) -> void:
	var from := global_transform
	var was := [_pitch, _roll, _fall, _step]
	if _spin != 0.0:
		global_basis = Basis(Vector3.UP, _spin * delta) * global_basis
		if test_move(global_transform, Vector3.ZERO) and not test_move(from, Vector3.ZERO):
			global_basis = from.basis
			_spin = 0.0
	var motion := forward() * speed * delta
	for i in 4:
		var hit := move_and_collide(motion, false, 0.02)
		if hit == null:
			break
		var n := hit.get_normal()
		if n.y > 0.72: # bụng xe chạm dốc: trượt theo mặt dốc
			motion = hit.get_remainder().slide(n)
			continue
		n = Vector3(n.x, 0, n.z).normalized()
		var dir := Vector3(motion.x, 0, motion.z).normalized()
		var head_on := clampf(-dir.dot(n), 0.0, 1.0)
		if head_on * absf(speed) > 1.8:
			_bump(head_on * absf(speed))
		speed *= clampf(1.0 - head_on * 1.15, 0.0, 1.0) if head_on > 0.25 else 1.0 - head_on * 0.12
		motion = hit.get_remainder().slide(n) if head_on < 0.85 else Vector3.ZERO
		motion.y = 0.0
	if not _follow_ground(delta):
		global_transform = from
		_pitch = was[0]
		_roll = was[1]
		_fall = was[2]
		_step = was[3]
		if absf(speed) > 1.8:
			_bump(absf(speed))
		speed = -signf(speed) * minf(absf(speed) * 0.15, 0.6)
		return
	var moved := (global_position - from.origin).dot(forward()) / maxf(delta, 0.0001)
	if absf(speed) - absf(moved) > 0.6 + absf(speed) * 0.2: # đang tì vào vật cản: kim tốc độ theo quãng đường thật
		speed = clampf(moved, minf(speed, 0.0), maxf(speed, 0.0))


func _bump(force: float) -> void:
	if _played.get("bump", -9.0) < _clock - 0.35:
		_played["bump"] = _clock
		bumps += 1
		Sounds.play("va_cham", "DongCo", clampf(force / 9.0, 0.15, 1.0), randf_range(0.9, 1.1))
		_hop_v += clampf(force * 0.05, 0.0, 0.6)


## Đặt bánh lên mặt đất; trả về false nếu phía trước là bậc quá cao, dốc quá đứng hoặc nước sâu.
func _follow_ground(delta: float) -> bool:
	var yaw := _yaw()
	var flat := Basis(Vector3.UP, yaw)
	var o := global_position
	var base: float = spec.axle[1] - spec.axle[0]
	var w := [] # cao độ mặt đất dưới từng bánh: trước trái, trước phải, sau trái, sau phải
	var sides := [-float(spec.track), float(spec.track)] if not spec.bike else [0.0]
	var worst := 0.0
	var misses := 0
	for k in 2:
		for x: float in sides:
			var level := -sin(_pitch) * float(spec.axle[k]) + sin(_roll) * x
			var at := o + flat * Vector3(x, 0, spec.axle[k])
			at.y = o.y + level
			var g := _ray(at, 0.85, 1.2)
			if not is_finite(g):
				misses += 1
				g = -INF
			else:
				worst = maxf(worst, g - at.y)
			w.append(g)
	if grounded and settled and worst > (0.34 if not spec.bike else 0.28) and worst > _step + 0.004: # đang tì vào bậc thì vẫn lùi ra được
		return false
	_step = worst
	if misses == w.size(): # hết đường: rơi
		grounded = false
		_fall -= 9.8 * delta
		global_position.y += _fall * delta
		if terrain and global_position.y < terrain.height_at(o.x, o.z) - 6.0 and not _under_cover():
			global_position.y = terrain.surface_at(o.x, o.z) + 0.1
			_fall = 0.0
		return true
	var known: Array = w.filter(func(g: float) -> bool: return is_finite(g))
	var low: float = known.min()
	for i in w.size():
		if not is_finite(w[i]):
			w[i] = low - 0.5
	var fore: float = (w[0] + w[1]) * 0.5 if w.size() == 4 else w[0]
	var aft: float = (w[2] + w[3]) * 0.5 if w.size() == 4 else w[1]
	var pitch := atan2(fore - aft, base)
	var roll := 0.0
	if w.size() == 4:
		roll = atan2((w[1] + w[3] - w[0] - w[2]) * 0.5, float(spec.track) * 2.0)
	var y := lerpf(fore, aft, -float(spec.axle[0]) / base)
	if settled and (absf(pitch) > 0.70 and absf(pitch) > absf(_pitch) or absf(roll) > 0.62 and absf(roll) > absf(_roll)):
		return false
	if y < _water(o) - FORD and y < o.y + 0.001 and speed != 0.0:
		say("Nước sâu quá, xe không lội được", 2.0)
		return false
	var drop := o.y - y
	if drop > 0.06 + absf(speed) * delta * 0.7:
		_fall -= 9.8 * delta
		o.y = maxf(o.y + _fall * delta, y)
		grounded = o.y <= y + 0.001
	else:
		if _fall < -1.5:
			_hop_v += clampf(_fall * 0.12, -1.0, 0.0)
			if _fall < -4.0:
				_bump(-_fall)
		_fall = 0.0
		grounded = true
		_hop_v -= clampf((y - o.y) / maxf(delta, 0.001) * 0.02, -0.12, 0.12)
		o.y = lerpf(o.y, y, 1.0 - exp(-delta * 26.0))
	var k := 1.0 - exp(-delta * 13.0)
	_pitch = lerpf(_pitch, pitch, k)
	_roll = lerpf(_roll, roll, k)
	global_transform = Transform3D(flat * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, _roll), o)
	return true


## Trong hang, dưới cầu: mặt đất thật nằm dưới địa hình là bình thường.
func _under_cover() -> bool:
	return global_position.y > -30.0 and is_finite(_ray(global_position, 0.5, 40.0))


func _ray(at: Vector3, up: float, down: float) -> float:
	var skip: Array[RID] = [get_rid()]
	if rider:
		skip.append(rider.get_rid())
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * up, at - Vector3.UP * down, 1, skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return -INF if hit.is_empty() or (hit.normal as Vector3).y < 0.35 else (hit.position as Vector3).y


func _water(p: Vector3) -> float:
	return maxf(sea_level, terrain.lake_level_at(p.x, p.z)) if terrain else sea_level


## Đặt xe đang đậu xuống đúng mặt đất (đất ở xa chỉ có khi người chơi tới gần). Trả về false nếu chưa có mặt đất.
func settle() -> bool:
	if settled:
		return true
	var g := _ray(global_position, 2.5, 6.0)
	if not is_finite(g):
		return false
	global_position.y = g
	for i in 40:
		_follow_ground(0.05)
	settled = true
	_fall = 0.0
	grounded = true
	_hop = 0.0
	_hop_v = 0.0
	_now = global_transform
	_was = _now
	_draw(1.0)
	return true


## Trả xe về chỗ đậu ban đầu.
func go_home() -> void:
	global_transform = home
	speed = 0.0
	_pitch = 0.0
	_roll = 0.0
	_bank = 0.0
	settled = false
	away = 0.0
	_now = home
	_was = home
	_draw(1.0)


# ---------- hình ảnh: thân, bánh, cửa, người ----------

func _process(delta: float) -> void:
	_draw(Engine.get_physics_interpolation_fraction())
	if rider:
		_figure(delta)
		_follow_camera(delta)


func _draw(t: float) -> void:
	var at := _was.interpolate_with(_now, t)
	var tilt := _bank + (PARK_LEAN * _prop if spec.bike else 0.0)
	at = at * Transform3D(Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, _dive if not spec.bike else 0.0), Vector3(0, 0.0 if spec.bike else _hop, 0))
	_shell.global_transform = at
	var steer := _steer_angle()
	for n: String in ["banh_truoc_t", "banh_truoc_p", "banh_sau_t", "banh_sau_p", "banh_truoc_g", "banh_sau_g"]:
		if _parts.has(n):
			var turn := Basis(Vector3.UP, -steer if n in ["banh_truoc_t", "banh_truoc_p"] else 0.0) * Basis(Vector3.RIGHT, -_turned)
			var o: Vector3 = (_rest[n] as Transform3D).origin
			if not spec.bike: # thân nhún, bánh vẫn dính đường
				o.y -= _hop
			(_parts[n] as Node3D).transform = Transform3D(turn, o)
	if _parts.has("co_lai"):
		var axis := Vector3(0, cos(RAKE), sin(RAKE))
		var a := -steer * 0.8 + 0.42 * _prop
		(_parts.co_lai as Node3D).transform = Transform3D(Basis(axis, a), (_rest.co_lai as Transform3D).origin)
	if _parts.has("volang"):
		(_parts.volang as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, spec.get("tilt", -0.40)) * Basis(Vector3.BACK, -_helm * 1.5), (_rest.volang as Transform3D).origin)
	if _parts.has("chan_chong"):
		(_parts.chan_chong as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, FOLD * (1.0 - _prop)), (_rest.chan_chong as Transform3D).origin)
	if _parts.has("cua"):
		(_parts.cua as Node3D).transform = Transform3D(Basis(Vector3.UP, -1.12 * _door), (_rest.cua as Transform3D).origin)
	_tail(2 if braking and state == DRIVING else (1 if lights_on else 0))


func _steer_angle() -> float:
	var base: float = spec.axle[1] - spec.axle[0]
	return _helm * minf(float(spec.steer), atan(float(spec.grip) * base / maxf(speed * speed, 0.01)) * 1.5)


static func _ease(u: float, a: float, b: float) -> float:
	return smoothstep(a, b, u)


## Người lái: chỗ đứng <-> chỗ ngồi, tay chân đặt đúng chỗ.
func _figure(_delta: float) -> void:
	var p := rider
	if state == COMING:
		_door = 0.0
		return
	var u := 1.0
	if state == ENTERING:
		u = _u
	elif state == LEAVING:
		u = 1.0 - _u
	var going := _ease(u, 0.22, 0.66) if spec.door else (_ease(u, 0.12, 0.72))
	var sit := _ease(u, 0.24, 0.60) if spec.door else _ease(u, 0.22 if spec.bike else 0.30, 0.74)
	var hands := _ease(u, 0.70, 0.92) if not spec.bike else _ease(u, 0.05, 0.35)
	if spec.door:
		_door = _ease(u, 0.02, 0.22) * (1.0 - _ease(u, 0.66, 0.84))
	var hips: Vector3 = spec.hips
	var seat := _shell.global_transform * Transform3D(Basis.IDENTITY, Vector3(hips.x, 0, hips.z))
	# Quay mặt vào xe rồi mới xoay về phía trước.
	var face := _yaw() + (0.0 if spec.bike else -PI * 0.5) * (1.0 if u < 1.0 else 0.0)
	var yaw := lerp_angle(_stand.basis.get_euler().y, face, _ease(u, 0.0, 0.20))
	var from := Transform3D(Basis(Vector3.UP, yaw), _stand.origin)
	var body := from.interpolate_with(seat, going)
	if spec.has("climb"): # bước lên sàn cao
		body.origin.y += sin(going * PI) * float(spec.climb)
	p._body.global_transform = body
	p._body.visible = p._dist > 0.85
	if state == DRIVING or p._anim.current_animation != "dung":
		p._play("dung", 0.2)
	var anchor := _shell.global_transform * Vector3(hips.x * 0.4, 0, 0)
	p.global_position = _stand.origin.lerp(anchor, going) if u < 1.0 else anchor
	p._body.global_transform = body
	# Tư thế, tính theo hệ xe.
	var sk := _pose.get_skeleton()
	_pose.frame = sk.global_transform.affine_inverse() * _shell.global_transform
	_pose.hips = hips
	_pose.lean = float(spec.lean) + (0.10 * clampf(speed * 3.6 / float(spec.top), 0.0, 1.0) if spec.bike else 0.0) + (sin(sit * PI) * 0.75 if spec.door else 0.0)
	_pose.turn = -_helm * (0.10 if spec.bike else 0.04)
	_pose.spread = 0.30 if spec.bike else 0.14
	_pose.w_hips = sit
	_pose.w_hands = [hands, hands]
	var foot_r: Vector3 = spec.feet[0]
	var foot_l: Vector3 = spec.feet[1]
	var step_r := _ease(u, 0.30, 0.62)
	var step_l := _ease(u, 0.44, 0.76)
	if spec.bike:
		step_r = _ease(u, 0.14, 0.66)
		step_l = _ease(u, 0.70, 0.95)
		# Dừng xe thì chống chân trái, hai chân nếu dừng hẳn lâu.
		var down := _foot_down if state == DRIVING else 1.0
		var floor_l := _shell.to_local(Vector3(_shell.global_position.x, _now.origin.y, _shell.global_position.z)).y + 0.075
		foot_l = foot_l.lerp(Vector3(-0.30, floor_l, 0.02), down)
		if u < 1.0 and step_r < 1.0: # chân phải vắt qua yên
			foot_r = foot_r + Vector3(-0.10, 0.62, 0.52) * sin(step_r * PI)
			var stand_r := _shell.to_local(_stand * Vector3(0.10, 0.07, 0.0))
			foot_r = stand_r.lerp(spec.feet[0], step_r) + Vector3(0, 0.80, 0.62) * sin(step_r * PI)
			step_r = 1.0 if u > 0.14 else 0.0
	elif step_r < 1.0:
		foot_r.y += sin(step_r * PI) * 0.22
	_pose.feet = [foot_r, foot_l]
	_pose.w_feet = [step_r, step_l]
	if spec.bike:
		var bar: Transform3D = (_parts.co_lai as Node3D).transform
		var g: Vector3 = spec.grips
		for k in 2:
			var s := 1.0 if k == 0 else -1.0
			_pose.hands[k] = bar * Vector3(s * g.x, g.y, g.z)
			_pose.reach[k] = bar.basis * Vector3(-s * 0.25, -0.12, -1.0)
			_pose.press[k] = bar.basis * Vector3(0, -1.0, 0.15)
	else:
		var wheel: Transform3D = (_parts.volang as Node3D).transform
		var tilt := Basis(Vector3.RIGHT, wheel.basis.get_euler().x)
		for k in 2:
			var s := 1.0 if k == 0 else -1.0
			var a := -_helm * 0.75 + (0.35 if k == 0 else PI - 0.35)
			_pose.hands[k] = wheel.origin + tilt * Vector3(cos(a), sin(a), 0) * float(spec.wheel)
			_pose.reach[k] = tilt * Vector3(-s * 0.35, 0.55, -0.75)
			_pose.press[k] = tilt * Vector3(-s * 1.0, 0.0, -0.45)


## Camera tự về sau lưng xe khi người chơi thôi xoay chuột; chạy nhanh thì góc nhìn rộng ra.
func _follow_camera(delta: float) -> void:
	var p := rider
	if state != DRIVING:
		return
	var turn := _spin * delta if absf(speed) > 0.05 else 0.0
	p.yaw += turn
	p._smooth_yaw += turn
	if p.look_age > 1.4 and absf(speed) > 1.5:
		var back := _yaw() + (PI if speed < -1.5 else 0.0)
		var k := 1.0 - exp(-delta * clampf(absf(speed) * 0.22, 0.4, 2.6))
		p.yaw = lerp_angle(p.yaw, back, k)
		p.pitch = lerpf(p.pitch, -0.20 - _pitch * -0.5, k * 0.6)
	var wide := 14.0 * smoothstep(12.0, 42.0, absf(speed))
	p.camera.fov = lerpf(p.camera.fov, Settings.number("goc_nhin") + wide, 1.0 - exp(-delta * 3.0))


# ---------- đèn, còi, dòng chữ ----------

func honk() -> void:
	if state == DRIVING and _played.get("horn", -9.0) < _clock - 0.3:
		_played["horn"] = _clock
		Sounds.play(spec.horn, "DongCo", 0.9)


func set_lights(on: bool) -> void:
	if on == lights_on:
		return
	lights_on = on
	if on and _lamps.is_empty():
		for at: Vector3 in spec.lamps:
			var s := SpotLight3D.new()
			s.position = at
			s.rotation.x = -0.10
			s.spot_range = 34.0 if not spec.bike else 26.0
			s.spot_angle = 34.0
			s.spot_attenuation = 0.8
			s.light_color = Color(1.0, 0.94, 0.82)
			s.light_energy = 5.0 if not spec.bike else 6.5
			s.light_specular = 0.3
			s.shadow_enabled = false
			_shell.add_child(s)
			_lamps.append(s)
	for s in _lamps:
		s.visible = on
	for f: Array in _front_lights:
		(f[0] as MeshInstance3D).set_surface_override_material(f[1], VehicleModels.lamp(on))


func _tail(level: int) -> void:
	if level == _tail_level:
		return
	_tail_level = level
	for f: Array in _rear_lights:
		(f[0] as MeshInstance3D).set_surface_override_material(f[1], VehicleModels.tail(level))


func status() -> String:
	if state == COMING or state == ENTERING:
		return "Đang lên %s" % spec.name
	if state == LEAVING:
		return "Đang xuống xe"
	var text := "%s  %.0f km/h%s   %s: xuống xe" % [str(spec.name).to_upper(), absf(speed) * 3.6, "  LÙI" if speed < -0.3 else "", Keys.text("xe")]
	return text + ("\n" + said if _clock < _said_until else "")
