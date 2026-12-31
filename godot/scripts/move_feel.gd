class_name MoveFeel
extends RidePose
## Sức nặng của thân người lúc chạy, nhảy (kiểu GTA V), chồng lên động tác đang phát: ngả vào trong khi rẽ, chúi tới lúc lấy đà, ngả sau lúc hãm,
## đầu và vai quay trước rồi hông theo sau, chùng gối khi tiếp đất. Mỗi thứ chạy trên một lò xo nên không giật.
## Player gọi tick() mỗi nhịp vật lý, hit() khi vừa chạm đất, calm() khi thân người do việc khác giữ (lái xe, leo tường, ngã).

const BEND := 0.011 # rad cho mỗi m/s² gia tốc ngang (rẽ)
const PUSH := 0.013 # rad cho mỗi m/s² lấy đà, hãm
const MOST := Vector2(0.24, 0.17) # rad: ngả nhiều nhất sang bên, tới lui
const DEEP := 0.30 # m: chùng gối sâu nhất

var side := 0.0 # rad, dương: ngả sang trái
var ahead := 0.0 # rad, dương: chúi tới
var twist := 0.0 # rad, dương: vai quay trái
var drop := 0.0 # m, hông hạ xuống
var _side_v := 0.0
var _ahead_v := 0.0
var _drop_v := 0.0
var _last := Vector2.ZERO


func calm() -> void:
	side = 0.0
	ahead = 0.0
	twist = 0.0
	drop = 0.0
	_side_v = 0.0
	_ahead_v = 0.0
	_drop_v = 0.0
	_last = Vector2.ZERO


## Vừa chạm đất với tốc độ rơi `fall` (m/s).
func hit(fall: float) -> void:
	_drop_v = maxf(_drop_v, clampf(fall * 0.42, 0.0, 4.2))


## `vel`: vận tốc ngang; `yaw`: hướng thân người; `want`: hướng muốn đi (dài 0 nếu đứng); `ground`: đang chạm đất.
func tick(delta: float, vel: Vector2, yaw: float, want: Vector3, ground: bool) -> void:
	var push := ((vel - _last) / delta).limit_length(26.0) if ground else Vector2.ZERO
	_last = vel
	# Hướng trái và trước mặt của thân người trên mặt phẳng (x, z).
	var front := Vector2(-sin(yaw), -cos(yaw))
	var left := Vector2(-cos(yaw), sin(yaw))
	var goal_side := clampf(push.dot(left) * BEND * clampf(vel.length() / 4.0, 0.0, 1.0), -MOST.x, MOST.x)
	var goal_ahead := clampf(push.dot(front) * PUSH, -MOST.y, MOST.y)
	_side_v += ((goal_side - side) * 90.0 - _side_v * 15.0) * delta
	side += _side_v * delta
	_ahead_v += ((goal_ahead - ahead) * 110.0 - _ahead_v * 17.0) * delta
	ahead += _ahead_v * delta
	_drop_v += (-drop * 190.0 - _drop_v * 19.0) * delta
	drop = clampf(drop + _drop_v * delta, -0.02, DEEP)
	var look := 0.0
	if want.length() > 0.1 and ground:
		look = clampf(wrapf(atan2(-want.x, -want.z) - yaw, -PI, PI), -0.75, 0.75)
	twist = lerpf(twist, look, 1.0 - exp(-delta * 12.0))


func _process_modification() -> void:
	if absf(side) + absf(ahead) + absf(twist) + absf(drop) < 0.004:
		return
	var sk := get_skeleton()
	if _b.is_empty():
		for i in sk.get_bone_count():
			_b[sk.get_bone_name(i)] = i
	var soles := []
	for s: String in SIDES:
		soles.append(sk.get_bone_global_pose(_b["foot_" + s]))
	# Cả người ngả quanh bàn chân. Mô hình nhìn về +Z, bên trái là +X.
	var turn_ := Basis(Vector3.BACK, -side) * Basis(Vector3.RIGHT, ahead * 0.5)
	var hip := sk.get_bone_global_pose(_b.pelvis)
	sk.set_bone_global_pose(_b.pelvis, Transform3D(turn_ * hip.basis, turn_ * hip.origin + Vector3.DOWN * maxf(drop, 0.0)))
	var fold := ahead * 0.5 + maxf(drop, 0.0) * 1.1
	_tilt("spine_01", fold * 0.5, twist * 0.2)
	_tilt("spine_03", fold * 0.5, twist * 0.3)
	_tilt("neck_01", -fold * 0.7, twist * 0.2)
	_tilt("head", 0.0, twist * 0.3)
	# Đầu giữ gần thẳng khi thân ngả sang bên.
	var h := sk.get_bone_global_pose(_b.head)
	h.basis = Basis(Vector3.BACK, side * 0.6) * h.basis
	sk.set_bone_global_pose(_b.head, h)
	if drop > 0.004: # bàn chân ở lại chỗ cũ, đầu gối gập
		for k in 2:
			var s: String = SIDES[k]
			var old: Transform3D = soles[k]
			_reach(["thigh_" + s, "calf_" + s, "foot_" + s], turn_ * old.origin, Vector3(0.15 * (1.0 if s == "l" else -1.0), 0.3, 1.0), 1.0)
			var f := sk.get_bone_global_pose(_b["foot_" + s])
			f.basis = turn_ * old.basis
			sk.set_bone_global_pose(_b["foot_" + s], f)
