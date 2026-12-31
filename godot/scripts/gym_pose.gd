class_name GymPose
extends RidePose
## Tư thế tập ở phòng gym, chồng lên động tác đứng: nội suy giữa hai tư thế đầu và cuối của mỗi máy theo `t` (0..1), rồi đặt đòn tạ, tay máy, khối tạ, cáp theo người.
## Khung như QuocGym: người nhìn +z, tay trái ở +x; điểm ghi cho bên trái, bên phải đối xứng.
##   hip: khớp hông (stand: nhân theo vóc người)   pitch: độ nghiêng cả thân (âm: ngửa)   lean: gập lưng   head: cúi đầu
##   foot: cổ chân   toe: độ xoay bàn chân   knee: hướng gối   hand: chỗ nắm   ha: hướng cẳng tay, 0 xuống, 90 ra trước, 180 lên   hp: 1 ngửa tay, -1 úp tay, 0 hai lòng bàn tay vào nhau
##   rv, pv: hướng ngón tay, lòng bàn tay ghi thẳng   elbow: hướng khuỷu tay

const POSES := {
	"day_nguc": [{"hip": [0, 0.56, 0.32], "pitch": -90, "foot": [0.30, 0.09, 0.66], "knee": [0.3, 1, 0.5], "hand": [0.36, 1.10, -0.16], "ha": 180, "hp": -1, "elbow": [0.9, -0.5, 0.2]}, {"hand": [0.38, 0.75, -0.02], "elbow": [0.9, -0.8, 0.35]}],
	"ganh_ta": [{"stand": 1, "hip": [0, 0.92, 0.0], "lean": 4, "foot": [0.19, 0.09, 0.0], "knee": [0.35, 0, 1], "yoke": [0.40, 0.0, 0.0], "ha": 170, "hp": -1, "elbow": [0.3, -1, -0.4]}, {"hip": [0, 0.50, -0.26], "lean": 36, "head": -14}],
	"keo_ta": [{"stand": 1, "hip": [0, 0.60, -0.30], "lean": 52, "head": -20, "foot": [0.13, 0.09, 0.0], "knee": [0.15, 0, 1], "hand": [0.30, 0.247, 0.12], "ha": 5, "hp": -1, "elbow": [0.6, 0, -1]}, {"hip": [0, 0.93, 0.0], "lean": 0, "head": 0, "hand": [0.27, 0.76, 0.13]}],
	"cuon_tay": [{"hip": [0, 0.57, -0.10], "lean": 20, "foot": [0.24, 0.09, 0.16], "knee": [0.4, 1, 1], "hand": [0.15, 0.70, 0.56], "ha": 62, "hp": 1, "elbow": [0.15, -1, 0.35]}, {"hand": [0.14, 1.12, 0.34], "ha": 165}],
	"ta_don": [{"stand": 1, "hip": [0, 0.925, 0.0], "foot": [0.12, 0.09, 0.0], "knee": [0.1, 0, 1], "hand": [0.27, 0.79, 0.06], "ha": 8, "hp": 1, "elbow": [0.15, -0.4, -1]}, {"hand": [0.24, 1.22, 0.25], "ha": 155, "elbow": [0.1, -1, -0.15], "lean": -3}],
	"gap_bung": [{"hip": [0, 0.70, 0.08], "pitch": -103, "foot": [0.11, 0.60, 0.58], "knee": [0.1, 1, 0.5], "chest": [0.05, 0.36, 0.17], "elbow": [0.8, -0.6, 0.3]}, {"pitch": -48, "lean": 34, "head": 10}],
	"keo_xo": [{"hip": [0, 0.60, 0.0], "lean": -6, "foot": [0.17, 0.09, 0.42], "knee": [0.1, 1, 0.6], "hand": [0.44, 1.60, 0.16], "ha": 178, "hp": -1, "elbow": [0.7, -1, -0.1]}, {"lean": -20, "head": -4, "hand": [0.42, 1.14, 0.12]}],
	"cheo_cap": [{"hip": [0, 0.47, 0.0], "lean": 16, "foot": [0.16, 0.40, 0.72], "toe": -62, "knee": [0.1, 1, 0.2], "hand": [0.10, 0.80, 0.60], "ha": 90, "hp": 0, "elbow": [0.25, -1, -0.2]}, {"lean": -6, "hand": [0.10, 0.74, 0.20]}],
	"ep_nguc": [{"hip": [0, 0.60, 0.0], "lean": -4, "foot": [0.20, 0.09, 0.42], "knee": [0.2, 1, 0.6], "hand": [0.70, 1.08, 0.22], "rv": [0.80, 0.1, 0.6], "pv": [-0.6, 0, 0.8], "elbow": [0.3, -0.8, -0.7]}, {"hand": [0.10, 1.08, 0.50], "rv": [-0.2, 0.1, 1], "pv": [-1, 0, -0.2], "elbow": [1, -0.4, 0]}],
	"day_vai": [{"hip": [0, 0.60, 0.0], "lean": -4, "foot": [0.22, 0.09, 0.42], "knee": [0.2, 1, 0.6], "hand": [0.34, 1.12, 0.12], "ha": 178, "hp": -1, "elbow": [0.8, -1, 0.1]}, {"hand": [0.31, 1.58, 0.06]}],
	"cap_tay_sau": [{"stand": 1, "hip": [0, 0.915, -0.02], "lean": 9, "foot": [0.13, 0.09, 0.0], "knee": [0.1, 0, 1], "hand": [0.15, 1.20, 0.36], "ha": 125, "hp": -1, "elbow": [0.15, -1, -0.6]}, {"hand": [0.17, 0.80, 0.24], "ha": 22, "elbow": [0.15, -0.4, -1]}],
	"dap_dui": [{"hip": [0, 0.42, -0.02], "pitch": -40, "lean": 0, "head": 14, "foot": [0.15, 0.98, 0.52], "toe": -128, "knee": [0.35, 1, -0.4], "hand": [0.33, 0.45, 0.12], "ha": 40, "hp": 0, "elbow": [0.8, -0.3, -0.8]}, {"foot": [0.17, 0.79, 0.33]}],
	"da_dui": [{"hip": [0, 0.62, 0.02], "lean": -5, "foot": [0.12, 0.20, 0.50], "knee": [0.05, 1, 0.8], "hand": [0.28, 0.54, 0.04], "ha": 10, "hp": 0, "elbow": [0.5, 0, -1]}, {"foot": [0.12, 0.58, 0.86], "toe": -62, "lean": -9}],
	"nhon_got": [{"stand": 1, "rise": 0.06, "hip": [0, 0.92, 0.02], "foot": [0.12, 0.165, 0.02], "toe": -12, "knee": [0.05, 0, 1], "yoke": [0.17, 0.02, 0.27], "ha": 130, "hp": 0, "elbow": [0.6, -1, 0]}, {"rise": 0.15, "foot": [0.12, 0.265, 0.06], "toe": 38}],
	"xa_don": [{"hip": [0, 1.28, -0.02], "foot": [0.09, 0.52, -0.22], "toe": 25, "knee": [0.1, 0, 1], "hand": [0.36, 2.33, 0.02], "ha": 180, "hp": -1, "elbow": [1, -0.6, 0.1]}, {"hip": [0, 1.68, -0.10], "lean": -8, "head": -8, "foot": [0.09, 0.93, -0.34], "elbow": [0.7, -1, -0.1]}],
}

var st := {} # chỗ tập, rỗng là không tập
var t := 0.0
var hold := 0.0 # 0..1: vào tư thế dần
var hands_at := [Vector3.ZERO, Vector3.ZERO] # phải, trái, khung máy
var feet_at := Vector3.ZERO
var yoke_at := Vector3.ZERO


## Tư thế lúc `k`: số thì nội suy, thiếu ở tư thế cuối thì giữ như đầu.
static func blend(kind: String, k: float) -> Dictionary:
	var a: Dictionary = POSES[kind][0]
	var b: Dictionary = POSES[kind][1]
	var out := {}
	for key: String in a.keys() + b.keys():
		var x: Variant = a.get(key, 0.0 if key != "elbow" else a.elbow)
		var y: Variant = b.get(key, x)
		out[key] = Vector3(x[0], x[1], x[2]).lerp(Vector3(y[0], y[1], y[2]), k) if x is Array else lerpf(float(x), float(y), k)
	return out


func _process_modification() -> void:
	if st.is_empty() or not POSES.has(st.kind):
		return
	var sk := get_skeleton()
	if _b.is_empty():
		for i in sk.get_bone_count():
			_b[sk.get_bone_name(i)] = i
	frame = sk.global_transform.affine_inverse() * (st.xf as Transform3D)
	var p := blend(st.kind, t)
	var tall := sk.get_bone_global_rest(_b.pelvis).origin.y / 0.932
	var soles := [sk.get_bone_global_pose(_b.foot_r).basis, sk.get_bone_global_pose(_b.foot_l).basis]
	var ankle := sk.get_bone_global_rest(_b.foot_l).origin.y
	var hip: Vector3 = p.hip
	if p.has("stand"):
		hip.y = hip.y * tall + float(p.get("rise", 0.0))
	var pel := sk.get_bone_global_pose(_b.pelvis)
	pel.origin = pel.origin.lerp(frame * hip, hold)
	pel.basis = Basis(Vector3.RIGHT, deg_to_rad(p.get("pitch", 0.0)) * hold) * pel.basis
	sk.set_bone_global_pose(_b.pelvis, pel)
	var bow := deg_to_rad(p.get("lean", 0.0)) * hold
	if absf(bow) > 0.001:
		if p.has("stand"): # đứng gập người: hông gập trước, lưng thẳng
			pel.basis = Basis(Vector3.RIGHT, bow * 0.7) * pel.basis
			sk.set_bone_global_pose(_b.pelvis, pel)
			_tilt("spine_01", bow * 0.2, 0.0)
			_tilt("spine_03", bow * 0.1, 0.0)
		else:
			_tilt("spine_01", bow * 0.7, 0.0)
			_tilt("spine_03", bow * 0.3, 0.0)
	_tilt("neck_01", deg_to_rad(p.get("head", 0.0)) * hold, 0.0)
	feet_at = p.foot
	feet_at.x = 0.0
	var neck := frame.affine_inverse() * sk.get_bone_global_pose(_b.neck_01).origin
	yoke_at = Vector3(0, neck.y - 0.045, neck.z - 0.105) # đòn nằm trên cơ thang sau gáy
	if st.kind == "nhon_got":
		yoke_at = Vector3(0, neck.y - 0.03, neck.z - 0.02)
	for k in 2:
		var s: String = SIDES[k]
		var out := -1.0 if k == 0 else 1.0
		var side := Vector3(out, 1, 1)
		var foot: Vector3 = p.foot * side
		if foot.y < 0.12: # cổ chân cao thấp theo người
			foot.y = ankle
		var now := sk.get_bone_global_pose(_b["foot_" + s]).origin
		_reach(["thigh_" + s, "calf_" + s, "foot_" + s], now.lerp(frame * foot, hold), p.knee * side, 1.0)
		var f := sk.get_bone_global_pose(_b["foot_" + s])
		f.basis = Basis(Vector3.RIGHT, deg_to_rad(p.get("toe", 0.0)) * hold) * (soles[k] as Basis)
		sk.set_bone_global_pose(_b["foot_" + s], f)
		var a := deg_to_rad(p.get("ha", 90.0))
		var fore := Vector3(0, -cos(a), sin(a))
		var palm := Vector3(0, sin(a), cos(a)) * float(p.get("hp", 0.0)) + Vector3(-1, 0, 0) * (1.0 - absf(float(p.get("hp", 0.0))))
		if p.has("rv"):
			fore = p.rv
			palm = p.pv
		var at: Vector3
		if p.has("yoke"):
			at = yoke_at + p.yoke
		elif p.has("chest"): # hai tay ôm trước ngực, đi theo thân
			var c: Vector3 = p.chest
			var torso := sk.get_bone_global_pose(_b.spine_03)
			var up := (sk.get_bone_global_pose(_b.neck_01).origin - torso.origin).normalized()
			var face := Vector3.RIGHT.cross(up)
			at = frame.affine_inverse() * (sk.get_bone_global_pose(_b.neck_01).origin - up * 0.10 + face * c.z) + Vector3(-c.x, 0, 0)
			fore = Vector3(-1, 0, 0) + up * 0.6
			palm = -face
		else:
			at = p.hand
		at *= side
		hands_at[k] = at
		_hold(k, at, fore * side, palm * side, p.elbow * side)


func _hold(k: int, at: Vector3, fore: Vector3, palm: Vector3, pole: Vector3) -> void:
	var sk := get_skeleton()
	var s: String = SIDES[k]
	var out := -1.0 if k == 0 else 1.0
	var hand := sk.get_bone_global_pose(_b["hand_" + s])
	var along := (sk.get_bone_global_pose(_b["middle_01_" + s]).origin - hand.origin).normalized()
	var thumb := sk.get_bone_global_pose(_b["index_01_" + s]).origin - sk.get_bone_global_pose(_b["pinky_01_" + s]).origin
	var was := _axes(along, along.cross(thumb).normalized() * out)
	var want := _axes(frame.basis * fore, frame.basis * palm)
	var wrist: Vector3 = frame * at - want.z * 0.088 - want.y * 0.028
	_reach(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], hand.origin.lerp(wrist, hold), pole, 1.0)
	var h := sk.get_bone_global_pose(_b["hand_" + s])
	h.basis = Basis(Quaternion((was * was.inverse() * hand.basis).orthonormalized()).slerp(Quaternion((want * was.inverse() * hand.basis).orthonormalized()), hold)).scaled(hand.basis.get_scale())
	sk.set_bone_global_pose(_b["hand_" + s], h)
	var axis := want.z.cross(want.y).normalized()
	for name_: String in FINGERS:
		for j in 3:
			var id: int = _b.get("%s_0%d_%s" % [name_, j + 1, s], -1)
			if id >= 0:
				var q := sk.get_bone_global_pose(id)
				q.basis = Basis(axis, [0.95, 1.05, 0.6][j] * hold) * q.basis
				sk.set_bone_global_pose(id, q)


## Đặt các phần cử động theo tay, chân, vai hiện tại. Gọi sau khi khung xương đã tính xong tư thế.
func carry() -> void:
	var mid: Vector3 = (hands_at[0] + hands_at[1]) * 0.5
	for q: Dictionary in st.parts:
		var to: Transform3D = q.idle
		match String(q.how):
			"tay":
				to = Transform3D(Basis.IDENTITY, mid)
				if st.kind == "cap_tay_sau":
					to.origin.y += 0.01
			"trai":
				to = Transform3D(Basis.IDENTITY, hands_at[1])
			"phai":
				to = Transform3D(Basis.IDENTITY, hands_at[0])
			"vai":
				to = Transform3D(Basis.IDENTITY, yoke_at)
			"chan":
				to = Transform3D(Basis.IDENTITY, feet_at)
			"goi":
				to.basis = Basis(Vector3.RIGHT, deg_to_rad(float(q.turn)) * t)
			"len":
				to.origin.y += float(q.rise) * t
			"tay_don":
				var d: Vector3 = hands_at[1 if q.side > 0.0 else 0] - to.origin
				to.basis = Basis(Vector3.UP, atan2(d.x, d.z))
			"bang":
				to.origin.z = -fposmod(t, 0.25)
		q.now = (q.idle as Transform3D).interpolate_with(to, hold) if q.how != "bang" else to
	_put(st)


static func settle(s: Dictionary) -> void:
	for q: Dictionary in s.parts:
		q.now = q.idle
	_put(s)


static func _put(s: Dictionary) -> void:
	for q: Dictionary in s.parts:
		if q.how == "cap":
			var a: Vector3 = q.from
			var b: Vector3 = (s.parts[q.to].now as Transform3D) * (q.hook as Vector3)
			var d := b - a
			var y := d.normalized()
			var x := (Vector3.RIGHT - y * y.x).normalized()
			q.now = Transform3D(Basis(x, d, x.cross(y)), a)
		(q.node as Node3D).transform = (s.xf as Transform3D) * (q.now as Transform3D)
