extends SceneTree
## Dựng characters/fight.res: động tác đấm, đá, thủ thế, trúng đòn cho bộ xương của characters/player.glb.
## Nguồn: Universal Animation Library (Quaternius, CC0); cú đá, thủ thế và né tự đặt từ các dáng đó.
## Chạy: godot --headless --path . -s res://tools/make-fight-anims.gd -- --anims=THƯ_MỤC/AnimationLibrary_Godot_Standard.gltf
const TAKE := {"dam_trai": "Punch_Jab", "dam_phai": "Punch_Cross", "dau_nguc": "Hit_Chest", "dau_dau": "Hit_Head"}
const FPS := 30.0
var _map := {"pelvis": "DEF-hips", "spine_01": "DEF-spine.001", "spine_02": "DEF-spine.002", "spine_03": "DEF-spine.003", "neck_01": "DEF-neck", "head": "DEF-head"}
var _sk: Skeleton3D
var _src: Skeleton3D
var _fix := {} # xương -> phép bù hướng giữa hai bộ xương lúc nghỉ
var _path := ""
var _lib := AnimationLibrary.new()


func _initialize() -> void:
	var file := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anims="):
			file = a.substr(8)
	for e: Array in [["l", "L"], ["r", "R"]]:
		var s: String = e[0]
		var u: String = e[1]
		_map.merge({"clavicle_" + s: "DEF-shoulder." + u, "upperarm_" + s: "DEF-upper_arm." + u, "lowerarm_" + s: "DEF-forearm." + u, "hand_" + s: "DEF-hand." + u,
			"thigh_" + s: "DEF-thigh." + u, "calf_" + s: "DEF-shin." + u, "foot_" + s: "DEF-foot." + u, "ball_" + s: "DEF-toe." + u})
		for f: String in ["index", "middle", "ring", "pinky", "thumb"]:
			for i in [1, 2, 3]:
				_map["%s_0%d_%s" % [f, i, s]] = "DEF-%s%s.0%d.%s" % ["" if f == "thumb" else "f_", f, i, u]
	var me: Node = load("res://characters/player.glb").instantiate()
	root.add_child(me)
	_sk = me.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = me.find_children("*", "AnimationPlayer", true, false)[0]
	_path = str(ap.get_animation("di").track_get_path(0)).get_slice(":", 0)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(file, st)
	var other := doc.generate_scene(st)
	root.add_child(other)
	_src = other.find_children("*", "Skeleton3D", true, false)[0]
	var op: AnimationPlayer = other.find_children("*", "AnimationPlayer", true, false)[0]
	_map = _checked(_map)
	for s: String in ["l", "r"]:
		var chains := [["upperarm_", "lowerarm_", "hand_", "middle_01_"], ["thigh_", "calf_", "foot_"]]
		for f: String in ["index", "middle", "ring", "pinky", "thumb"]:
			chains.append([f + "_01_", f + "_02_", f + "_03_"])
		for c: Array in chains:
			for i in c.size() - 1:
				_fix[c[i] + s] = Quaternion(_way(_src, _map[c[i] + s], _map[c[i + 1] + s]), _way(_sk, c[i] + s, c[i + 1] + s))
	await process_frame # bộ phát động tác chỉ chạy khi đã vào cây
	for n: String in TAKE:
		_bake(n, op, TAKE[n])
	var guard := _pose(op, "Punch_Jab", 0.0)
	_made("thu_the", guard)
	_save(guard)
	quit()


func _checked(m: Dictionary) -> Dictionary:
	var out := {}
	for b: String in m:
		var o: String = m[b]
		for n: String in [o, o.replace(".", "_"), o.replace(".", "")]:
			if _src.find_bone(n) >= 0:
				out[b] = n
				break
		if not out.has(b):
			print("THIẾU XƯƠNG ", o)
	return out


static func _spot(sk: Skeleton3D, b: String) -> Vector3:
	return sk.get_bone_global_rest(sk.find_bone(b)).origin


func _way(sk: Skeleton3D, a: String, b: String) -> Vector3:
	return (_spot(sk, b) - _spot(sk, a)).normalized()


## Dáng ở giây t: {xương: hướng quay toàn cục (hệ bộ xương)}, "hong": độ dời hông.
func _pose(ap: AnimationPlayer, clip: String, t: float) -> Dictionary:
	ap.play(clip)
	ap.seek(t, true)
	var out := {}
	for b: String in _map:
		var i := _src.find_bone(_map[b])
		var turn := _src.get_bone_global_pose(i).basis.get_rotation_quaternion() * _src.get_bone_global_rest(i).basis.get_rotation_quaternion().inverse()
		out[b] = turn * (_fix.get(b, Quaternion.IDENTITY) as Quaternion).inverse()
	var h := _src.find_bone(_map.pelvis)
	out["hong"] = (_src.get_bone_global_pose(h).origin - _src.get_bone_global_rest(h).origin) * _spot(_sk, "pelvis").y / _spot(_src, _map.pelvis).y
	return out


func _new(length: float, loop := false) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for b: String in _map:
		a.track_set_path(a.add_track(Animation.TYPE_ROTATION_3D), NodePath("%s:%s" % [_path, b]))
	a.track_set_path(a.add_track(Animation.TYPE_POSITION_3D), NodePath(_path + ":pelvis"))
	return a


func _key(a: Animation, t: float, pose: Dictionary) -> void:
	var glob := {}
	var k := 0
	for i in _sk.get_bone_count(): # đủ thứ tự cha trước con
		var n := _sk.get_bone_name(i)
		if pose.has(n):
			glob[n] = (pose[n] as Quaternion) * _sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
	for n: String in _map:
		var i := _sk.find_bone(n)
		var p := _sk.get_bone_parent(i)
		var up: Quaternion = glob.get(_sk.get_bone_name(p), _sk.get_bone_global_rest(p).basis.get_rotation_quaternion())
		a.rotation_track_insert_key(k, t, (up.inverse() * (glob[n] as Quaternion)).normalized())
		k += 1
	var h := _sk.find_bone("pelvis")
	var rest := _sk.get_bone_global_rest(_sk.get_bone_parent(h))
	a.position_track_insert_key(k, t, rest.affine_inverse() * (_spot(_sk, "pelvis") + (pose.hong as Vector3)))


func _bake(n: String, ap: AnimationPlayer, clip: String) -> void:
	var length := ap.get_animation(clip).length
	var a := _new(length)
	for i in int(length * FPS) + 1:
		_key(a, i / FPS, _pose(ap, clip, i / FPS))
	_lib.add_animation(n, a)
	print(n, " ", length)


func _made(n: String, guard: Dictionary) -> void: # thủ thế: đứng nhún nhẹ, hai tay che mặt
	var a := _new(1.0, true)
	for i in 5:
		var g := guard.duplicate()
		g.hong = (guard.hong as Vector3) + Vector3(0, -0.012 * sin(PI * i / 4.0), 0)
		_key(a, i * 0.25, g)
	_lib.add_animation(n, a)


## Quay một nhánh xương quanh trục toàn cục.
static func _spin(pose: Dictionary, bones: Array, axis: Vector3, deg: float) -> void:
	for b: String in bones:
		pose[b] = Quaternion(axis, deg_to_rad(deg)) * (pose[b] as Quaternion)


func _save(guard: Dictionary) -> void:
	# Mặt nhân vật nhìn về phía nào trong hệ bộ xương (glTF: +Z hoặc -Z).
	var ahead := _spot(_sk, "ball_l") - _spot(_sk, "foot_l")
	var side := Vector3.UP.cross(Vector3(0, 0, signf(ahead.z))) # trục ngang: quay dương thì chân đưa ra sau
	var body := ["spine_01", "spine_02", "spine_03", "neck_01", "head"]
	var arms := []
	for b: String in _map:
		if b.contains("arm") or b.contains("hand") or b.contains("clav") or b.contains("_0") and not b.begins_with("spine") and not b.begins_with("neck"):
			arms.append(b)
	var leg := ["thigh_r", "calf_r", "foot_r", "ball_r"]
	var kick := _new(0.72)
	# [giây, đùi, cẳng chân gập thêm, ngả người ra sau, dời hông]
	for e: Array in [[0.0, 0, 0, 0, 0.0], [0.14, -55, 85, 4, 0.0], [0.26, -92, 8, 20, 0.10], [0.34, -88, 14, 20, 0.10], [0.50, -45, 60, 8, 0.03], [0.72, 0, 0, 0, 0.0]]:
		var p := guard.duplicate()
		var on := 1.0 if float(e[0]) > 0.0 and float(e[0]) < 0.7 else 0.0
		for b: String in leg:
			p[b] = (p[b] as Quaternion).slerp(Quaternion.IDENTITY, on)
		_spin(p, leg, side, e[1])
		_spin(p, leg.slice(1), side, e[2])
		_spin(p, body + arms, side, -float(e[3]))
		p.hong = (guard.hong as Vector3) + Vector3(0, 0, signf(ahead.z)) * float(e[4])
		_key(kick, e[0], p)
	_lib.add_animation("da", kick)
	var duck := _new(0.42) # né: ngả người, chùng gối
	for e: Array in [[0.0, 0.0], [0.12, 1.0], [0.26, 1.0], [0.42, 0.0]]:
		var p := guard.duplicate()
		var w: float = e[1]
		_spin(p, body + arms, side, -20.0 * w)
		for s: String in ["l", "r"]:
			_spin(p, ["thigh_" + s], side, -22.0 * w)
			_spin(p, ["calf_" + s], side, 22.0 * w)
		p.hong = (guard.hong as Vector3) + Vector3(0, -0.07 * w, 0)
		_key(duck, e[0], p)
	_lib.add_animation("ne", duck)
	print("lưu ", ResourceSaver.save(_lib, "res://characters/fight.res", ResourceSaver.FLAG_COMPRESS), " ", _lib.get_animation_list())
