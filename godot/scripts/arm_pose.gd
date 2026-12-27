class_name ArmPose
extends SkeletonModifier3D
## Đưa bàn tay phải tới một điểm (đưa đồ ăn lên miệng, cầm đèn pin phía trước), chồng lên động tác đang chạy. IK hai khúc xương.

var target := Vector3.ZERO # trong hệ của khung xương
var weight := 0.0
var _bones := PackedInt32Array()


func _process_modification() -> void:
	if weight < 0.005:
		return
	var sk := get_skeleton()
	if _bones.is_empty():
		for n in ["upperarm_r", "lowerarm_r", "hand_r"]:
			_bones.append(sk.find_bone(n))
	var up := sk.get_bone_global_pose(_bones[0])
	var low := sk.get_bone_global_pose(_bones[1])
	var hand := sk.get_bone_global_pose(_bones[2])
	var a := up.origin.distance_to(low.origin)
	var b := low.origin.distance_to(hand.origin)
	var goal := hand.origin.lerp(target, weight)
	var way := goal - up.origin
	var d := clampf(way.length(), absf(a - b) + 0.01, a + b - 0.005)
	var dir := way.normalized()
	# Khuỷu tay gập xuống dưới, hơi ra ngoài và ra sau (mô hình nhìn về +Z, tay phải ở -X).
	var pole := Vector3(-0.55, -1.0, -0.25)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var elbow := up.origin + dir * along + pole * sqrt(maxf(a * a - along * along, 0.0))
	elbow = up.origin + (low.origin.lerp(elbow, weight) - up.origin).normalized() * a
	var q1 := Quaternion((low.origin - up.origin).normalized(), (elbow - up.origin).normalized())
	sk.set_bone_global_pose(_bones[0], Transform3D(Basis(q1) * up.basis, up.origin))
	low = sk.get_bone_global_pose(_bones[1])
	hand = sk.get_bone_global_pose(_bones[2])
	var q2 := Quaternion((hand.origin - low.origin).normalized(), (goal - low.origin).normalized())
	sk.set_bone_global_pose(_bones[1], Transform3D(Basis(q2) * low.basis, low.origin))
