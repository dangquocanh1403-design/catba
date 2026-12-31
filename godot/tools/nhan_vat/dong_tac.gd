extends SceneTree
## Thêm động tác cho bộ xương nhân vật từ Universal Animation Library (Quaternius, CC0): ngồi ghế, ngồi xuống, đứng dậy, nói chuyện, nhảy múa, bước xoay tại chỗ.
##   godot --headless --path godot --script tools/nhan_vat/dong_tac.gd -- --anims=<AnimationLibrary_Godot_Standard.gltf>
## Ghi characters/animations/them.res. Động tác chỉ xoay khớp (hông có thêm độ dời) nên dùng chung cho mọi vóc người.
const OUT := "res://characters/animations/them.res"
const CLIPS := {"ngoi_ghe": "Sitting_Idle_Loop", "ngoi_xuong": "Sitting_Enter", "dung_day": "Sitting_Exit", "noi_chuyen": "Idle_Talking_Loop", "nhay_mua": "Dance_Loop"}
const FPS := 30.0
var _target: Skeleton3D


func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	var from := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anims="):
			from = a.trim_prefix("--anims=")
	var st := GLTFState.new()
	var doc := GLTFDocument.new()
	assert(doc.append_from_file(from, st) == OK)
	var src := doc.generate_scene(st)
	root.add_child(src)
	var sk: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	var body: Node3D = (load("res://characters/player.glb") as PackedScene).instantiate()
	root.add_child(body)
	await process_frame
	var tk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	_target = tk
	var tp: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false)[0]
	var map := {}
	for i in tk.get_bone_count():
		var n := _name(tk.get_bone_name(i))
		var j := sk.find_bone(n)
		if j < 0: # bộ nhập của Godot đổi dấu chấm thành gạch dưới
			j = sk.find_bone(n.replace(".", "_"))
		if j >= 0:
			map[i] = j
	print("khớp ", map.size(), "/", tk.get_bone_count())
	# xoay hướng xương đích về hướng xương nguồn ở tư thế gốc
	var align := {}
	for i: int in map:
		align[i] = Quaternion(_way(tk, i, map, true), _way(sk, map[i], map, false))
	var k := tk.get_bone_global_rest(tk.find_bone("pelvis")).origin.y / sk.get_bone_global_rest(map[tk.find_bone("pelvis")]).origin.y
	var lib := AnimationLibrary.new()
	var path := String(tp.get_node(tp.root_node).get_path_to(tk))
	for out: String in CLIPS:
		var name_: String = CLIPS[out]
		if not ap.has_animation(name_):
			name_ = name_.trim_suffix("_Loop")
		var a := ap.get_animation(name_)
		var made := _empty(tk, path, a.length, out in ["ngoi_ghe", "noi_chuyen", "nhay_mua"])
		ap.play(name_)
		for f in int(round(a.length * FPS)) + 1:
			var t := minf(f / FPS, a.length)
			ap.seek(t, true)
			ap.advance(0)
			var world := {}
			for i in tk.get_bone_count():
				var p := tk.get_bone_parent(i)
				var up: Quaternion = world.get(p, Quaternion.IDENTITY)
				if map.has(i):
					var s: int = map[i]
					var turn := sk.get_bone_global_pose(s).basis.get_rotation_quaternion() * sk.get_bone_global_rest(s).basis.get_rotation_quaternion().inverse()
					world[i] = turn * align[i] * tk.get_bone_global_rest(i).basis.get_rotation_quaternion()
				else:
					world[i] = up * tk.get_bone_rest(i).basis.get_rotation_quaternion()
				made.rotation_track_insert_key(i, t, (up.inverse() * world[i]).normalized())
			var h := map[tk.find_bone("pelvis")] as int
			var move := (sk.get_bone_global_pose(h).origin - sk.get_bone_global_rest(h).origin) * k
			var pel := tk.find_bone("pelvis")
			var par := tk.get_bone_parent(pel)
			var at := tk.get_bone_global_rest(pel).origin + move
			made.position_track_insert_key(tk.get_bone_count(), t, tk.get_bone_global_rest(par).affine_inverse() * at if par >= 0 else at)
		lib.add_animation(out, made)
	lib.add_animation("xoay", _step(tk, tp, path))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	print(ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS), " ", lib.get_animation_list())
	quit()


## Bước nhỏ tại chỗ lúc xoay người: thân đứng yên, chân nhấc theo nhịp đi thu ngắn.
func _step(tk: Skeleton3D, tp: AnimationPlayer, path: String) -> Animation:
	var walk := tp.get_animation("di")
	var idle := tp.get_animation("dung")
	var made := _empty(tk, path, walk.length, true)
	for f in int(round(walk.length * FPS)) + 1:
		var t := minf(f / FPS, walk.length)
		for i in tk.get_bone_count():
			var n := tk.get_bone_name(i)
			var q0 := _rot(idle, n, 0.0, tk, i)
			var q1 := _rot(walk, n, t, tk, i)
			var leg := n.begins_with("thigh") or n.begins_with("calf") or n.begins_with("foot") or n.begins_with("ball")
			made.rotation_track_insert_key(i, t, q0.slerp(q1, 0.45 if leg else 0.2))
		made.position_track_insert_key(tk.get_bone_count(), t, tk.get_bone_rest(tk.find_bone("pelvis")).origin)
	return made


func _rot(a: Animation, bone: String, t: float, tk: Skeleton3D, i: int) -> Quaternion:
	for k in a.get_track_count():
		if a.track_get_type(k) == Animation.TYPE_ROTATION_3D and String(a.track_get_path(k)).get_slice(":", 1) == bone:
			return a.rotation_track_interpolate(k, t)
	return tk.get_bone_rest(i).basis.get_rotation_quaternion()


func _empty(tk: Skeleton3D, path: String, length: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for i in tk.get_bone_count():
		a.track_set_path(a.add_track(Animation.TYPE_ROTATION_3D), "%s:%s" % [path, tk.get_bone_name(i)])
	a.track_set_path(a.add_track(Animation.TYPE_POSITION_3D), path + ":pelvis")
	return a


## Hướng xương: từ khớp này tới khớp kế trên cùng chuỗi (bàn tay thì tới gốc ngón giữa).
func _way(s: Skeleton3D, i: int, map: Dictionary, target: bool) -> Vector3:
	var tk := _target
	var t: int = i if target else map.find_key(i)
	var n := tk.get_bone_name(t)
	var side := n.right(2)
	var next := {"upperarm": "lowerarm" + side, "lowerarm": "hand" + side, "hand": "middle_01" + side, "thigh": "calf" + side, "calf": "foot" + side}
	var key := n.trim_suffix(side)
	var a := t
	var b := -1
	if next.has(key):
		b = tk.find_bone(next[key])
	elif key.right(2) in ["01", "02"] and not key.begins_with("spine") and not key.begins_with("neck"):
		b = tk.find_bone(key.left(-1) + str(int(key.right(1)) + 1) + side)
	elif key.ends_with("03") and not key.begins_with("spine"):
		a = tk.get_bone_parent(t)
		b = t
	if b < 0: # thân, đầu, bàn chân: hai bộ xương cùng dáng đứng, khỏi chỉnh
		return Vector3.UP
	if target:
		return (s.get_bone_global_rest(b).origin - s.get_bone_global_rest(a).origin).normalized()
	return (s.get_bone_global_rest(map[b]).origin - s.get_bone_global_rest(map[a]).origin).normalized()


func _name(n: String) -> String:
	var fix := {"pelvis": "DEF-hips", "spine_01": "DEF-spine.001", "spine_02": "DEF-spine.002", "spine_03": "DEF-spine.003", "neck_01": "DEF-neck", "head": "DEF-head"}
	if fix.has(n):
		return fix[n]
	var side := "." + n.right(1).to_upper()
	var b := n.left(-2)
	var limb := {"clavicle": "shoulder", "upperarm": "upper_arm", "lowerarm": "forearm", "hand": "hand", "thigh": "thigh", "calf": "shin", "foot": "foot", "ball": "toe"}
	if limb.has(b):
		return "DEF-" + limb[b] + side
	return "DEF-%s%s.%s%s" % ["" if b.begins_with("thumb") else "f_", b.left(-3), b.right(2), side]
