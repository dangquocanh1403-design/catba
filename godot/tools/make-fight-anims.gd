extends SceneTree
## Dựng characters/fight.res: động tác đấm, đá, thủ thế, trúng đòn cho bộ xương của characters/player.glb.
## Nguồn: Universal Animation Library (Quaternius, CC0); các cú đá, lên gối, móc, móc lên, thủ thế và né tự đặt: ghi quỹ đạo bàn chân, nắm tay, hông, vai rồi giải khớp gối, khuỷu (_moves).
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
	_moves(guard)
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
	print("chân với hụt nhiều nhất %.3f m" % get_meta("thieu", 0.0))
	print("lưu ", ResourceSaver.save(_lib, "res://characters/fight.res", ResourceSaver.FLAG_COMPRESS), " ", _lib.get_animation_list())


# ---------- đòn tự đặt ----------
# Hệ của nhân vật: x sang phải, y lên, z về trước (m). Chân trụ luôn đứng yên trên đất, hông và vai xoay theo đòn.
# hong: dời hông; xoay: hông quay trái (độ, đẩy bên phải ra trước); vai: vai quay thêm; nga: ngả ra sau; nghieng: nghiêng sang trái
# chan_p, chan_t: cổ chân; goi_p: hướng đầu gối phải; mui_p: duỗi mũi chân phải; tru: xoay bàn chân trụ
# tay_p, tay_t: nắm tay (hệ của vai, tính từ dáng thủ thế); cui_p, cui_t: hướng khuỷu tay
const MOVES := {
	"da": [0.95, [ # đá thẳng: co gối lên cao, hông đẩy tới, đạp gót, rút gối về rồi mới đặt chân
		[0.12, {"hong": Vector3(-0.05, -0.03, 0.02), "xoay": 4, "nga": -5, "chan_p": Vector3(0.12, 0.22, -0.16), "mui_p": 35}],
		[0.25, {"hong": Vector3(-0.08, 0.0, 0.05), "xoay": 14, "nga": 7, "chan_p": Vector3(0.10, 0.70, 0.20), "mui_p": 5, "tru": 18, "vai": -8}],
		[0.36, {"hong": Vector3(-0.07, 0.01, 0.17), "xoay": 32, "nga": 24, "chan_p": Vector3(0.03, 1.02, 0.98), "mui_p": -12, "tru": 32, "vai": -24, "tay_p": Vector3(0.10, -0.30, -0.22), "tay_t": Vector3(0.02, 0.0, 0.02)}],
		[0.43, {"hong": Vector3(-0.07, 0.01, 0.18), "xoay": 33, "nga": 25, "chan_p": Vector3(0.03, 1.01, 0.99), "mui_p": -10, "tru": 32, "vai": -24, "tay_p": Vector3(0.10, -0.32, -0.24)}],
		[0.58, {"hong": Vector3(-0.07, 0.0, 0.10), "xoay": 16, "nga": 9, "chan_p": Vector3(0.09, 0.66, 0.32), "mui_p": 12, "tru": 20, "vai": -10, "tay_p": Vector3(0.05, -0.12, -0.08)}],
		[0.76, {"hong": Vector3(-0.02, -0.04, 0.03), "xoay": 4, "nga": -3, "chan_p": Vector3(0.13, 0.20, -0.02), "mui_p": 15, "tru": 5}]]],
	"da_vong": [1.0, [ # đá vòng cầu: xoay chân trụ, mở hông, cẳng chân quất ngang mạng sườn
		[0.12, {"hong": Vector3(-0.05, -0.04, 0.03), "xoay": -8, "vai": -10, "nga": -4, "chan_p": Vector3(0.20, 0.20, -0.24), "mui_p": 30, "tru": 25}],
		[0.26, {"hong": Vector3(-0.09, 0.0, 0.07), "xoay": 38, "vai": -14, "nga": 5, "nghieng": 14, "chan_p": Vector3(0.52, 0.72, -0.10), "goi_p": Vector3(0.35, 0.35, 1.0), "mui_p": 40, "tru": 62, "tay_p": Vector3(0.08, -0.10, -0.05)}],
		[0.38, {"hong": Vector3(-0.09, 0.02, 0.13), "xoay": 82, "vai": -26, "nga": 8, "nghieng": 27, "chan_p": Vector3(0.16, 1.10, 0.92), "goi_p": Vector3(-1.0, 0.15, 0.25), "mui_p": 45, "tru": 88, "tay_p": Vector3(0.20, -0.48, -0.30), "tay_t": Vector3(0.03, 0.05, -0.02)}],
		[0.47, {"hong": Vector3(-0.09, 0.01, 0.13), "xoay": 100, "vai": -20, "nga": 7, "nghieng": 25, "chan_p": Vector3(-0.30, 1.02, 0.84), "goi_p": Vector3(-1.0, 0.15, 0.1), "mui_p": 45, "tru": 92, "tay_p": Vector3(0.20, -0.46, -0.32)}],
		[0.64, {"hong": Vector3(-0.08, 0.0, 0.09), "xoay": 58, "vai": -10, "nga": 4, "nghieng": 13, "chan_p": Vector3(0.02, 0.60, 0.42), "goi_p": Vector3(-0.3, 0.3, 1.0), "mui_p": 30, "tru": 60, "tay_p": Vector3(0.08, -0.18, -0.10)}],
		[0.82, {"hong": Vector3(-0.02, -0.04, 0.03), "xoay": 14, "nga": -2, "chan_p": Vector3(0.16, 0.18, 0.02), "mui_p": 15, "tru": 18}]]],
	"da_thap": [0.74, [ # đá tạt vào đùi: thấp và nhanh
		[0.10, {"hong": Vector3(-0.05, -0.04, 0.02), "xoay": -4, "vai": -6, "chan_p": Vector3(0.24, 0.20, -0.20), "mui_p": 25, "tru": 22}],
		[0.19, {"hong": Vector3(-0.08, -0.03, 0.06), "xoay": 28, "vai": -10, "nghieng": 9, "chan_p": Vector3(0.42, 0.40, 0.08), "goi_p": Vector3(0.1, 0.2, 1.0), "mui_p": 35, "tru": 48, "tay_p": Vector3(0.08, -0.12, -0.08)}],
		[0.28, {"hong": Vector3(-0.08, -0.03, 0.10), "xoay": 58, "vai": -20, "nga": 4, "nghieng": 14, "chan_p": Vector3(0.08, 0.44, 0.84), "goi_p": Vector3(-0.9, 0.2, 0.4), "mui_p": 40, "tru": 62, "tay_p": Vector3(0.16, -0.36, -0.22)}],
		[0.35, {"hong": Vector3(-0.08, -0.03, 0.10), "xoay": 66, "vai": -16, "nga": 4, "nghieng": 13, "chan_p": Vector3(-0.16, 0.42, 0.80), "goi_p": Vector3(-0.9, 0.2, 0.4), "mui_p": 40, "tru": 62, "tay_p": Vector3(0.16, -0.34, -0.22)}],
		[0.52, {"hong": Vector3(-0.05, -0.03, 0.05), "xoay": 24, "vai": -6, "nghieng": 4, "chan_p": Vector3(0.10, 0.28, 0.24), "mui_p": 20, "tru": 28, "tay_p": Vector3(0.05, -0.10, -0.05)}]]],
	"len_goi": [0.80, [ # ghì hai tay xuống, thúc gối vào bụng
		[0.12, {"hong": Vector3(-0.04, -0.04, 0.0), "nga": -7, "chan_p": Vector3(0.12, 0.22, -0.26), "mui_p": 35, "tay_p": Vector3(0.0, 0.05, 0.16), "tay_t": Vector3(0.0, 0.05, 0.12)}],
		[0.29, {"hong": Vector3(-0.08, 0.02, 0.17), "xoay": 24, "vai": -12, "nga": 13, "chan_p": Vector3(0.10, 0.66, 0.36), "goi_p": Vector3(0.0, 0.6, 1.0), "mui_p": 45, "tru": 22, "tay_p": Vector3(0.02, -0.26, 0.04), "tay_t": Vector3(-0.02, -0.26, 0.02)}],
		[0.36, {"hong": Vector3(-0.08, 0.02, 0.18), "xoay": 25, "vai": -12, "nga": 13, "chan_p": Vector3(0.10, 0.68, 0.37), "goi_p": Vector3(0.0, 0.6, 1.0), "mui_p": 45, "tru": 22, "tay_p": Vector3(0.02, -0.28, 0.02), "tay_t": Vector3(-0.02, -0.28, 0.0)}],
		[0.58, {"hong": Vector3(-0.03, -0.03, 0.05), "xoay": 6, "chan_p": Vector3(0.13, 0.26, 0.06), "mui_p": 20, "tru": 6}]]],
	"moc_trai": [0.62, [ # móc ngang tay trái: vai xoay trước, khuỷu ngang vai
		[0.11, {"hong": Vector3(-0.05, -0.05, 0.02), "xoay": 12, "vai": 16, "nga": -3, "tay_t": Vector3(-0.12, -0.02, -0.06), "cui_t": Vector3(-1, -0.4, 0)}],
		[0.22, {"hong": Vector3(0.03, -0.03, 0.06), "xoay": -20, "vai": -30, "nga": -3, "tay_t": Vector3(0.02, 0.06, 0.20), "cui_t": Vector3(-1, 0.25, 0.1), "chan_t_got": 25}],
		[0.29, {"hong": Vector3(0.05, -0.03, 0.06), "xoay": -28, "vai": -46, "nga": -3, "tay_t": Vector3(0.18, 0.05, 0.12), "cui_t": Vector3(-1, 0.2, 0.3), "chan_t_got": 28}],
		[0.44, {"hong": Vector3(0.02, -0.03, 0.03), "xoay": -8, "vai": -14, "tay_t": Vector3(0.05, 0.0, 0.03), "chan_t_got": 8}]]],
	"moc_len": [0.70, [ # móc lên tay phải: chùng gối rồi bật cả người
		[0.15, {"hong": Vector3(0.04, -0.13, 0.0), "xoay": -8, "vai": -14, "nga": -13, "nghieng": -7, "tay_p": Vector3(0.05, -0.34, -0.06), "cui_p": Vector3(0.3, -0.6, -1)}],
		[0.27, {"hong": Vector3(-0.03, 0.0, 0.10), "xoay": 24, "vai": 26, "nga": 5, "tay_p": Vector3(-0.10, 0.02, 0.22), "cui_p": Vector3(0.2, -1, -0.1), "chan_p_got": 30}],
		[0.35, {"hong": Vector3(-0.03, 0.02, 0.11), "xoay": 30, "vai": 32, "nga": 9, "tay_p": Vector3(-0.12, 0.24, 0.16), "cui_p": Vector3(0.2, -1, 0.1), "chan_p_got": 34}],
		[0.52, {"hong": Vector3(0.0, -0.03, 0.04), "xoay": 8, "vai": 8, "tay_p": Vector3(-0.03, 0.03, 0.05), "chan_p_got": 8}]]],
	"dau_bung": [0.75, [ # trúng bụng: gập người
		[0.08, {"hong": Vector3(0, -0.07, -0.10), "nga": -26, "tay_p": Vector3(-0.02, -0.18, -0.02), "tay_t": Vector3(0.02, -0.18, -0.02)}],
		[0.24, {"hong": Vector3(0, -0.11, -0.13), "nga": -40, "tay_p": Vector3(-0.05, -0.34, -0.08), "tay_t": Vector3(0.05, -0.34, -0.08)}],
		[0.48, {"hong": Vector3(0, -0.07, -0.06), "nga": -22, "tay_p": Vector3(-0.03, -0.20, -0.04), "tay_t": Vector3(0.03, -0.20, -0.04)}]]],
}
const CHEST := ["spine_01", "spine_02", "spine_03", "neck_01", "head"]
var _ax: Basis # hệ của nhân vật trong hệ bộ xương


func _moves(guard: Dictionary) -> void:
	var f := Vector3(0, 0, signf((_spot(_sk, "ball_l") - _spot(_sk, "foot_l")).z))
	_ax = Basis(Vector3(signf(_spot(_sk, "thigh_r").x), 0, 0), Vector3.UP, f)
	var at := _joints(guard)
	var chest: Quaternion = guard.spine_03
	var zero := {"hong": Vector3.ZERO, "goi_p": Vector3(0, 0, 1), "tay_p": Vector3.ZERO, "tay_t": Vector3.ZERO, "chan_p": _mine(at.foot_r), "chan_t": _mine(at.foot_l)}
	for n: String in ["xoay", "vai", "nga", "nghieng", "mui_p", "tru", "chan_t_got", "chan_p_got"]:
		zero[n] = 0.0
	for s: String in ["l", "r"]: # hướng khuỷu trong dáng thủ thế
		var line: Vector3 = (at["hand_" + s] - at["upperarm_" + s]).normalized()
		var out: Vector3 = at["lowerarm_" + s] - at["upperarm_" + s]
		zero["cui_p" if s == "r" else "cui_t"] = _mine((out - line * out.dot(line)).normalized())
	for n: String in MOVES:
		var length: float = MOVES[n][0]
		var keys: Array = [[0.0, zero]]
		for k: Array in MOVES[n][1]:
			keys.append([k[0], zero.merged(k[1], true)])
		keys.append([length, zero])
		var a := _new(length)
		for i in int(round(length * FPS)) + 1:
			var t := minf(i / FPS, length)
			_key(a, t, _solve(guard, at, chest, _between(keys, t)))
		_lib.add_animation(n, a)


func _mine(v: Vector3) -> Vector3:
	return _ax.transposed() * v


## Nội suy mượt giữa các mốc; đạo hàm bằng không ở hai đầu.
static func _between(keys: Array, t: float) -> Dictionary:
	var i := 0
	while i < keys.size() - 2 and t > float(keys[i + 1][0]):
		i += 1
	var t0: float = keys[i][0]
	var span: float = float(keys[i + 1][0]) - t0
	var w := clampf((t - t0) / span, 0.0, 1.0)
	var out := {}
	for n: String in keys[0][1]:
		var v := []
		for j in [i - 1, i, i + 1, i + 2]:
			var x: Variant = keys[clampi(j, 0, keys.size() - 1)][1][n]
			v.append(x if x is Vector3 else float(x))
		var before: float = float(keys[i - 1][0]) - t0 if i > 0 else -span
		var after: float = float(keys[i + 2][0]) - t0 if i + 2 < keys.size() else span * 2.0
		if v[0] is Vector3:
			out[n] = (v[1] as Vector3).cubic_interpolate_in_time(v[2], v[0], v[3], w, span, before, after)
		else:
			out[n] = cubic_interpolate_in_time(v[1], v[2], v[0], v[3], w, span, before, after)
	return out


## Vị trí các khớp khi các xương quay theo `pose`.
func _joints(pose: Dictionary) -> Dictionary:
	var at := {}
	for i in _sk.get_bone_count():
		var n := _sk.get_bone_name(i)
		if not pose.has(n):
			continue
		var up := _sk.get_bone_name(_sk.get_bone_parent(i))
		if n == "pelvis":
			at[n] = _spot(_sk, n) + (pose.hong as Vector3)
		else:
			at[n] = (at[up] as Vector3) + (pose[up] as Quaternion) * (_spot(_sk, n) - _spot(_sk, up))
	return at


func _solve(guard: Dictionary, old: Dictionary, chest: Quaternion, m: Dictionary) -> Dictionary:
	var p := guard.duplicate()
	var r := _ax.x
	var f := _ax.z
	var turn := func(yaw: float, back: float, left: float) -> Quaternion:
		return Quaternion(Vector3.UP, deg_to_rad(yaw) * (1.0 if (Basis(Vector3.UP, 0.1) * r).dot(f) > 0.0 else -1.0)) * Quaternion(r, deg_to_rad(back) * (1.0 if (Basis(r, 0.1) * Vector3.UP).dot(f) < 0.0 else -1.0)) * Quaternion(f, deg_to_rad(left) * (1.0 if (Basis(f, 0.1) * Vector3.UP).dot(r) < 0.0 else -1.0))
	p.hong = (guard.hong as Vector3) + _ax * (m.hong as Vector3)
	var hips: Quaternion = turn.call(m.xoay, float(m.nga) * 0.45, float(m.nghieng) * 0.5)
	p.pelvis = hips * (guard.pelvis as Quaternion)
	var top: Quaternion = turn.call(float(m.xoay) + float(m.vai), m.nga, m.nghieng)
	for i in CHEST.size():
		var w: float = [0.35, 0.7, 1.0, 0.7, 0.25][i] # đầu vẫn nhìn đối thủ
		var part: Quaternion = hips.slerp(top, w) if i < 3 else Quaternion.IDENTITY.slerp(top, w)
		p[CHEST[i]] = part * (guard[CHEST[i]] as Quaternion)
	for b: String in p:
		if b != "hong" and (b.contains("arm") or b.contains("hand") or b.contains("clav") or b.contains("_0") and not b in CHEST):
			p[b] = top * (guard[b] as Quaternion)
	var at := _joints(p)
	for s: String in ["l", "r"]:
		var right := s == "r"
		# chân
		var foot := _ax * (m["chan_p" if right else "chan_t"] as Vector3)
		var lift: float = m["chan_p_got" if right else "chan_t_got"]
		foot += Vector3.UP * sin(deg_to_rad(lift)) * 0.13
		var knee: Vector3 = _ax * (m.goi_p as Vector3) if right else (turn.call(float(m.tru) * 0.8, 0.0, 0.0) as Quaternion) * f
		var rest := {}
		for b: String in ["thigh_", "calf_", "foot_"]:
			rest[b] = _spot(_sk, b + s)
		var end := _limb(p, ["thigh_" + s, "calf_" + s], at["thigh_" + s], foot, knee, [rest.thigh_, rest.calf_, rest.foot_], f, {})
		var tip: Quaternion = turn.call(0.0, 0.0, 0.0)
		if right:
			# rời đất thì bàn chân theo cẳng chân, chạm đất thì nằm như dáng thủ thế
			var air := smoothstep(0.0, 0.16, foot.y - (old.foot_r as Vector3).y) if lift <= 0.0 else 0.0
			var shin: Quaternion = p.calf_r
			var bent := shin * Quaternion(r, deg_to_rad(float(m.mui_p)) * (1.0 if (Basis(r, 0.1) * f).y < 0.0 else -1.0))
			tip = (guard.foot_r as Quaternion).slerp(bent, air)
		else:
			tip = (turn.call(m.tru, 0.0, 0.0) as Quaternion) * (guard.foot_l as Quaternion)
		if lift > 0.0: # kiễng gót
			tip = Quaternion(tip * r, deg_to_rad(lift) * (1.0 if (Basis(r, 0.1) * f).y < 0.0 else -1.0)) * tip
		p["foot_" + s] = tip
		p["ball_" + s] = tip if lift <= 0.0 else tip.slerp(guard["ball_" + s], 0.8)
		if end > 0.02:
			set_meta("thieu", maxf(get_meta("thieu", 0.0), end))
		# tay
		var side := "p" if right else "t"
		if (m["tay_" + side] as Vector3).length() < 0.001:
			continue
		var base: Vector3 = old["hand_" + s] - old["upperarm_" + s]
		var fist: Vector3 = (at["upperarm_" + s] as Vector3) + top * (base + _ax * (m["tay_" + side] as Vector3))
		_limb(p, ["upperarm_" + s, "lowerarm_" + s], at["upperarm_" + s], fist, top * (_ax * (m["cui_" + side] as Vector3)), [old["upperarm_" + s], old["lowerarm_" + s], old["hand_" + s]], Vector3.ZERO, guard)
		var follow: Quaternion = (p["lowerarm_" + s] as Quaternion) * (guard["lowerarm_" + s] as Quaternion).inverse()
		for b: String in _map:
			if b.ends_with("_" + s) and (b.begins_with("hand") or b.contains("_0") and not b.begins_with("spine")):
				p[b] = follow * (guard[b] as Quaternion)
	return p


## Giải hai khúc xương từ `from` tới `to`, khớp giữa chĩa về `pole`. `ref`: ba khớp ở dáng gốc; `ahead`: mặt trước của khớp ở dáng gốc (ZERO thì lấy theo chỗ gập). Trả về phần với không tới (m).
func _limb(p: Dictionary, bones: Array, from: Vector3, to: Vector3, pole: Vector3, ref: Array, ahead: Vector3, base: Dictionary) -> float:
	var a := (ref[1] as Vector3).distance_to(ref[0])
	var b := (ref[2] as Vector3).distance_to(ref[1])
	var line := to - from
	var full := line.length()
	var d := clampf(full, absf(a - b) + 0.01, (a + b) * 0.995)
	line = line.normalized()
	var out := (pole - line * pole.dot(line)).normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var mid := from + line * x + out * sqrt(maxf(a * a - x * x, 0.0))
	var hinge := line.cross(out)
	var was := (ref[2] as Vector3) - (ref[0] as Vector3)
	var hinge0 := was.cross(ahead if ahead != Vector3.ZERO else (ref[1] as Vector3) - (ref[0] as Vector3)).normalized()
	for i in 2:
		var now := (mid - from).normalized() if i == 0 else (from + line * d - mid).normalized()
		var then := ((ref[i + 1] as Vector3) - (ref[i] as Vector3)).normalized()
		var h0 := (hinge0 - then * hinge0.dot(then)).normalized()
		var swing := (Basis(now, hinge, now.cross(hinge)) * Basis(then, h0, then.cross(h0)).transposed()).orthonormalized().get_rotation_quaternion()
		p[bones[i]] = swing * (base.get(bones[i], Quaternion.IDENTITY) as Quaternion)
	return full - d
