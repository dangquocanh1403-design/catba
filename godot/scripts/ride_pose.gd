class_name RidePose
extends SkeletonModifier3D
## Tư thế ngồi xe chồng lên động tác đang chạy: hông về chỗ ngồi, bàn chân lên sàn (để chân), tay nắm vô lăng hoặc tay lái.
## Các điểm đích tính theo hệ của xe, `frame` đổi sang hệ khung xương. Độ mạnh từng phần 0..1 nên lên xuống xe chuyển mềm.
## Mô hình nhìn về +Z, tay phải ở -X (như scripts/arm_pose.gd).

const SIDES := ["r", "l"]
const FINGERS := ["index", "middle", "ring", "pinky"]

var frame := Transform3D.IDENTITY # hệ xe -> hệ khung xương
var hips := Vector3.ZERO
var feet := [Vector3.ZERO, Vector3.ZERO] # cổ chân phải, trái
var hands := [Vector3.ZERO, Vector3.ZERO] # chỗ nắm phải, trái
var reach := [Vector3.FORWARD, Vector3.FORWARD] # hướng ngón tay khi nắm
var press := [Vector3.DOWN, Vector3.DOWN] # hướng lòng bàn tay ép vào
var lean := 0.0 # rad, gập người tới trước
var turn := 0.0 # rad, xoay người (dương: sang trái)
var nod := 0.0 # rad, cúi đầu thêm để mắt nhìn thẳng khi xe ngửa lên
var toes := [0.0, 0.0] # rad, mũi chân phải, trái chúc xuống
var stoop := 0.0 # rad, đứng cúi người với tay xuống thấp (không cần w_hips)
var spread := 0.2 # đầu gối mở ra ngoài
var w_hips := 0.0
var w_feet := [0.0, 0.0]
var w_hands := [0.0, 0.0]
var _b := {}


func _process_modification() -> void:
	if w_hips < 0.004 and maxf(maxf(w_feet[0], w_feet[1]), maxf(w_hands[0], w_hands[1])) < 0.004:
		return
	var sk := get_skeleton()
	if _b.is_empty():
		for i in sk.get_bone_count():
			_b[sk.get_bone_name(i)] = i
	# Bàn chân, lòng bàn tay lúc đứng: giữ lại trước khi hông dời đi.
	var ankles := []
	var soles := []
	for s: String in SIDES:
		var f := sk.get_bone_global_pose(_b["foot_" + s])
		ankles.append(f.origin)
		soles.append(f.basis)
	var p := sk.get_bone_global_pose(_b.pelvis)
	p.origin = p.origin.lerp(frame * hips, w_hips)
	sk.set_bone_global_pose(_b.pelvis, p)
	_tilt("spine_01", lean * w_hips, turn * w_hips * 0.5)
	_tilt("spine_03", lean * w_hips * 0.35, turn * w_hips * 0.5)
	_tilt("neck_01", (nod - lean * 1.1) * w_hips, 0.0)
	if stoop > 0.004:
		_tilt("spine_01", stoop * 0.65, 0.0)
		_tilt("spine_03", stoop * 0.35, 0.0)
		_tilt("neck_01", -stoop * 0.25, 0.0)
	for k in 2:
		if w_hips < 0.004 and w_feet[k] < 0.004: # chỉ dùng tay (cầm vòi xăng): chân giữ nguyên động tác
			continue
		var s: String = SIDES[k]
		var out := -1.0 if k == 0 else 1.0
		var goal: Vector3 = (ankles[k] as Vector3).lerp(frame * (feet[k] as Vector3), w_feet[k])
		_reach(["thigh_" + s, "calf_" + s, "foot_" + s], goal, Vector3(out * spread, 0.55, 1.0), 1.0)
		var f := sk.get_bone_global_pose(_b["foot_" + s])
		f.basis = Basis(Vector3.RIGHT, toes[k]) * soles[k]
		sk.set_bone_global_pose(_b["foot_" + s], f)
	for k in 2:
		if w_hands[k] < 0.004:
			continue
		var s: String = SIDES[k]
		var out := -1.0 if k == 0 else 1.0
		var hand := sk.get_bone_global_pose(_b["hand_" + s])
		var along := (sk.get_bone_global_pose(_b["middle_01_" + s]).origin - hand.origin).normalized()
		var thumb := sk.get_bone_global_pose(_b["index_01_" + s]).origin - sk.get_bone_global_pose(_b["pinky_01_" + s]).origin
		var palm := along.cross(thumb).normalized() * out # lòng bàn tay
		var fore := (frame.basis * (reach[k] as Vector3)).normalized()
		var down := (frame.basis * (press[k] as Vector3)).normalized()
		var was := _axes(along, palm)
		var want := _axes(fore, down)
		var wrist: Vector3 = frame * (hands[k] as Vector3) - want.z * 0.092 - want.y * 0.028
		var w: float = w_hands[k]
		_reach(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], hand.origin.lerp(wrist, w), Vector3(out * 0.75, -1.0, -0.3), 1.0)
		var h := sk.get_bone_global_pose(_b["hand_" + s])
		h.basis = Basis(Quaternion((was * was.inverse() * hand.basis).orthonormalized()).slerp(Quaternion((want * was.inverse() * hand.basis).orthonormalized()), w)).scaled(hand.basis.get_scale())
		sk.set_bone_global_pose(_b["hand_" + s], h)
		# Ngón tay cuộn quanh tay nắm.
		var axis := want.z.cross(want.y).normalized()
		for name_: String in FINGERS:
			for j in 3:
				var id: int = _b.get("%s_0%d_%s" % [name_, j + 1, s], -1)
				if id >= 0:
					var q := sk.get_bone_global_pose(id)
					q.basis = Basis(axis, [0.75, 0.85, 0.55][j] * w) * q.basis
					sk.set_bone_global_pose(id, q)


## Hệ trục: z dọc ngón tay, y hướng lòng bàn tay.
static func _axes(along: Vector3, palm: Vector3) -> Basis:
	var z := along.normalized()
	var y := (palm - z * palm.dot(z)).normalized()
	return Basis(y.cross(z), y, z)


func _tilt(bone: String, forward: float, side: float) -> void:
	var sk := get_skeleton()
	var p := sk.get_bone_global_pose(_b[bone])
	p.basis = Basis(Vector3.UP, side) * Basis(Vector3.RIGHT, forward) * p.basis
	sk.set_bone_global_pose(_b[bone], p)


## IK hai khúc xương: đầu khúc cuối tới `goal`, khớp giữa gập về phía `pole`.
func _reach(names: Array, goal: Vector3, pole: Vector3, w: float) -> void:
	var sk := get_skeleton()
	var up := sk.get_bone_global_pose(_b[names[0]])
	var low := sk.get_bone_global_pose(_b[names[1]])
	var tip := sk.get_bone_global_pose(_b[names[2]])
	var a := up.origin.distance_to(low.origin)
	var b := low.origin.distance_to(tip.origin)
	var way := tip.origin.lerp(goal, w) - up.origin
	var d := clampf(way.length(), absf(a - b) + 0.02, a + b - 0.004)
	var dir := way.normalized()
	var side := pole - dir * pole.dot(dir)
	if side.length() < 0.01:
		return
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var mid := up.origin + dir * x + side.normalized() * sqrt(maxf(a * a - x * x, 0.0))
	var q1 := Quaternion((low.origin - up.origin).normalized(), (mid - up.origin).normalized())
	sk.set_bone_global_pose(_b[names[0]], Transform3D(Basis(q1) * up.basis, up.origin))
	low = sk.get_bone_global_pose(_b[names[1]])
	tip = sk.get_bone_global_pose(_b[names[2]])
	var q2 := Quaternion((tip.origin - low.origin).normalized(), (up.origin + dir * d - low.origin).normalized())
	sk.set_bone_global_pose(_b[names[1]], Transform3D(Basis(q2) * low.basis, low.origin))
