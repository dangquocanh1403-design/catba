extends SceneTree
## Chụp các cảnh va chạm trên sân trống, không nạp bản đồ.
## Chạy: xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/view_physics.gd -- --out=/tmp/va [--only=tên]
var _out := "/tmp/va"
var _only := ""
var _stage: Node3D
var _cam: Camera3D
var _p: Player
var walking := true
var player: Player
var fleet := Garage.new()


class Garage extends RefCounted:
	var cars: Array[Vehicle] = []
	var extra: Array[Vehicle] = [] # như Fleet.extra


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	_run()


func _fresh() -> void:
	if _stage:
		_stage.free()
	_stage = Node3D.new()
	root.add_child(_stage)
	fleet.cars.clear()
	load("res://tests/view_vehicles.gd").yard(_stage)
	_stage.add_child(Smash.new(self))
	_p = Player.new()
	_p.sea_level = -50.0
	_p.vitals = Vitals.new()
	_stage.add_child(_p.vitals)
	_stage.add_child(_p)
	player = _p
	_cam = Camera3D.new()
	_cam.fov = 42
	_stage.add_child(_cam)
	_cam.make_current()
	await physics_frame


func _wall(size: Vector3, at: Vector3, col := Color("a59b8a")) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	(mi.mesh as BoxMesh).size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	b.add_child(mi)
	b.position = at
	_stage.add_child(b)


func _car(kind: String, col: Variant, at := Vector3.ZERO, yaw := 0.0, drive := true) -> Vehicle:
	var v := Vehicle.new()
	_stage.add_child(v)
	fleet.cars.append(v)
	v.launch(kind, col, Transform3D(Basis(Vector3.UP, yaw), at))
	await physics_frame
	v.settle()
	if drive:
		_p.global_position = at + Vector3(-1.5, 0.1, 0)
		v.board(_p)
		v.state = Vehicle.ENTERING
		v._u = 0.98
		_p.gear.finish()
		await _wait(0.2)
	return v


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _shot(name_: String, from: Vector3, to: Vector3) -> void:
	_cam.look_at_from_position(from, to)
	_cam.make_current()
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name_], 0.9)
	print("ảnh ", name_)


func _run() -> void:
	Keys.setup({})
	seed(3)
	for t: String in ["mop", "lech", "xe_may", "nga", "chay", "treo", "vet"]:
		if _only == "" or _only == t:
			await call("_v_" + t)
	quit()


func _v_mop() -> void:
	for e: Array in [["oto_bon_cua", Color("c9ccd0"), 60.0], ["oto_gam_cao", Color("b5231f"), 95.0], ["oto_bon_cua", Color("2a5fa8"), 150.0], ["xe_so", Color("1f4fa3"), 40.0]]:
		await _fresh()
		_wall(Vector3(12, 1.6, 0.6), Vector3(0, 0.8, -9.0))
		var v := await _car(e[0], e[1])
		v.speed = float(e[2]) / 3.6
		await _wait(0.65)
		await _wait(1.2)
		v.speed = 0.0
		var c := v.global_position + Vector3(0, 0.6, 0)
		if v.loose == null and not v.fallen: # lùi ra cho thấy đầu xe
			v.global_position.z += 3.0
			v._now = v.global_transform
			v._was = v._now
			c.z += 3.0
		await _shot("mop_%s_%d" % [e[0], e[2]], c + Vector3(-3.6, 1.6, -4.4), c + Vector3(0, 0, -0.6))


func _v_lech() -> void:
	await _fresh()
	var a := await _car("oto_taxi", Color("19b5b0"), Vector3(0.6, 0, -13), PI * 0.5, false)
	var v := await _car("oto_ban_tai", Color("d06a1a"))
	v.speed = 22.0
	await _wait(0.55)
	await _shot("dam_ngang_1", Vector3(-7, 3.2, -16), Vector3(0.5, 0.6, -12))
	await _wait(1.6)
	await _shot("dam_ngang_2", a.global_position + Vector3(-5.5, 3.0, 5.5), a.global_position + Vector3.UP * 0.5)


func _v_xe_may() -> void:
	await _fresh()
	_wall(Vector3(10, 0.9, 0.6), Vector3(0, 0.45, -9.0))
	var v := await _car("xe_con_tay", Color("1c56b8"))
	v.speed = 21.0
	while _p.riding:
		await physics_frame
	for i in 9:
		await _wait([0.05, 0.12, 0.15, 0.2, 0.25, 0.4, 0.8, 0.9, 0.35][i])
		var c := _p.ragdoll.centre() if _p.fallen() and not _p.ragdoll.rising else _p.global_position + Vector3.UP * 0.6
		await _shot("xe_may_%d" % i, c + Vector3(-4.4, 1.1, -1.4), c)
	await _shot("xe_may_xe", v.global_position + Vector3(-2.4, 1.6, -2.0), v.global_position + Vector3.UP * 0.3)


func _v_nga() -> void:
	await _fresh()
	_wall(Vector3(4, 0.4, 4), Vector3(0, 6.8, 0))
	_p.vitals._grace = 0.0
	_p.global_position = Vector3(0, 7.0, -1.8)
	_p.velocity = Vector3(0, 0, -5)
	var i := 0
	for tries in 60:
		if i >= 8:
			break
		await _wait(0.12)
		if _p.fallen():
			await _wait([0.0, 0.1, 0.25, 0.4, 0.7, 0.4, 0.25, 0.25][i])
			var c := _p.global_position + Vector3.UP * 0.5
			await _shot("nga_%d" % i, c + Vector3(-3.6, 1.0, -1.6), c)
			i += 1
		elif i > 0:
			break


func _v_chay() -> void:
	await _fresh()
	var near := await _car("oto_nho", Color("e3c21c"), Vector3(3.4, 0, 0.6), 0.1, false)
	var v := await _car("oto_bon_cua", Color("e8e8e4"))
	v.damage.engine = 400.0
	v.damage._puffs()
	await _wait(2.0)
	await _shot("khoi_trang", Vector3(-5, 2.4, -6), Vector3(0.6, 0.9, 0))
	v.damage.engine = 200.0
	v.damage._puffs()
	await _wait(2.0)
	await _shot("khoi_den", Vector3(-5, 2.4, -6), Vector3(0.6, 0.9, 0))
	v.damage.ignite()
	v.release()
	_p.global_position = Vector3(-14, 0, 6)
	await _wait(3.0)
	await _shot("chay", Vector3(-5, 2.4, -6), Vector3(0.6, 0.9, 0))
	v.damage.fuse = 0.02
	await _wait(0.18)
	await _shot("no_1", Vector3(-10, 4, -12), Vector3(0.6, 1.5, 0))
	await _wait(0.4)
	await _shot("no_2", Vector3(-10, 4, -12), Vector3(0.6, 1.5, 0))
	await _wait(0.6)
	await _shot("no_3", Vector3(-10, 4, -12), Vector3(0.6, 1.5, 0))
	await _wait(5.0)
	await _shot("xac_xe", Vector3(-7, 3.4, -8), near.global_position * 0.4 + v.global_position * 0.6)


func _v_treo() -> void:
	await _fresh()
	_wall(Vector3(8, 1.7, 4), Vector3(0, 0.85, -3.4))
	_p.global_position = Vector3(0, 0.02, -0.95)
	_p.yaw = 0.0
	await _wait(0.4)
	_p._start_climb(_p._ledge(Vector3(0, 0, -1)))
	for i in 4:
		await _wait(0.2)
		await _shot("treo_%d" % i, Vector3(-3.4, 1.9, 1.6), Vector3(0, 1.2, -1.1))


func _v_vet() -> void:
	await _fresh()
	var v := await _car("oto_bon_cua", Color("b5231f"))
	v.speed = 25.0
	Input.action_press("nhay")
	Input.action_press("move_right")
	await _wait(0.75)
	await _shot("truot_duoi", v.global_position + Vector3(-7, 4.5, 6), v.global_position)
	await _wait(1.2)
	Input.action_release("nhay")
	Input.action_release("move_right")
	await _shot("vet_lop", v.global_position + Vector3(-9, 7, 9), v.global_position + Vector3(-3, 0, 6))
