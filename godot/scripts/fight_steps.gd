class_name FightSteps
extends SkeletonModifier3D
## Vừa đánh vừa đi: thân trên giữ động tác đánh, hai chân bước theo động tác "di" xoay về đúng hướng đang đi (tới, lùi, ngang).

const STRIDE := 1.6 # m/s ứng với động tác "di" ở tốc độ thường
var go := Vector2.ZERO # vận tốc theo thân người: x sang phải, y về trước (m/s)
var on := false
var _w := 0.0
var _t := 0.0
var _yaw := 0.0
var _clip: Animation
var _tracks := {} # xương -> số thứ tự track xoay
var _hip := -1
var _ahead := Vector3.BACK
var _right := Vector3.LEFT


func setup(clip: Animation) -> void:
	_clip = clip
	for i in clip.get_track_count():
		var b := str(clip.track_get_path(i)).get_slice(":", 1)
		if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			_tracks[b] = i
		elif clip.track_get_type(i) == Animation.TYPE_POSITION_3D and b == "pelvis":
			_hip = i
	var sk := get_skeleton()
	_ahead = Vector3(0, 0, signf(sk.get_bone_global_rest(sk.find_bone("ball_l")).origin.z - sk.get_bone_global_rest(sk.find_bone("foot_l")).origin.z))
	_right = Vector3(signf(sk.get_bone_global_rest(sk.find_bone("thigh_r")).origin.x), 0, 0)


func tick(delta: float) -> void:
	var fast := go.length()
	_w = move_toward(_w, 1.0 if on and fast > 0.25 else 0.0, delta * 8.0)
	if fast > 0.25:
		var way := atan2(go.x, go.y) # 0 là đi tới, dương là sang phải
		var back := absf(way) > PI * 0.5 + 0.1 # lùi: bước ngược lại
		if back:
			way = wrapf(way + PI, -PI, PI)
		_yaw = lerpf(_yaw, way, 1.0 - exp(-delta * 12.0))
		_t = fposmod(_t + delta * fast / STRIDE * (-1.0 if back else 1.0), _clip.length)


func _process_modification() -> void:
	if _w <= 0.0 or _clip == null:
		return
	var sk := get_skeleton()
	var hips := sk.find_bone("pelvis")
	var root_turn := sk.get_bone_global_pose(sk.get_bone_parent(hips)).basis.get_rotation_quaternion()
	if _hip >= 0: # đứng thẳng gối hơn thế thủ để chân bước không lún đất
		var p := sk.get_bone_pose_position(hips)
		sk.set_bone_pose_position(hips, p.lerp(_clip.position_track_interpolate(_hip, _t) * sk.motion_scale, _w * 0.8))
	# Nửa góc xoay cả chân, nửa còn lại chỉ xoay mặt phẳng bước, nhìn không bị vặn hông.
	var turn := Quaternion(Vector3.UP, _yaw * 0.5 * (1.0 if _ahead.cross(_right).y > 0.0 else -1.0))
	var pelvis := root_turn * _clip.rotation_track_interpolate(_tracks.pelvis, _t)
	for s: String in ["l", "r"]:
		var walk := pelvis
		var up := sk.get_bone_global_pose(hips).basis.get_rotation_quaternion()
		for b: String in ["thigh_", "calf_", "foot_"]:
			var i := sk.find_bone(b + s)
			walk = walk * _clip.rotation_track_interpolate(_tracks[b + s], _t)
			var rest := sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
			var full := turn * turn * (walk * rest.inverse()) * turn.inverse() * rest
			var mine := up * sk.get_bone_pose_rotation(i)
			var now := mine.normalized().slerp(full.normalized(), _w)
			sk.set_bone_pose_rotation(i, (up.inverse() * now).normalized())
			up = now
	# Bàn chân nào lún thì nâng cả người lên cho vừa chạm đất.
	var floor_y := sk.get_bone_global_rest(sk.find_bone("foot_l")).origin.y - 0.02
	var low := minf(sk.get_bone_global_pose(sk.find_bone("foot_l")).origin.y, sk.get_bone_global_pose(sk.find_bone("foot_r")).origin.y)
	if low < floor_y:
		var base := sk.get_bone_global_pose(sk.get_bone_parent(hips)).basis
		sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) + base.inverse() * Vector3.UP * (floor_y - low) * _w)
