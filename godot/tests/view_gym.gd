extends SceneTree
## Phòng gym Quốc Fitness dựng riêng (không cần cả map): thử từng máy, cơ to đúng nhóm, vé, lưu; chụp ảnh tư thế.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/view_gym.gd      Có ảnh: xvfb-run -a godot --path . --resolution 900x700 --fixed-fps 60 -s res://tests/view_gym.gd -- --out=/tmp/gym [--only=day_nguc,xa_don] [--room]

class Hall: # đủ những gì GymVisit cần ở main.gd
	extends Node3D
	var player: Player
	var vitals := Vitals.new()
	var walking := true
	var day_night := Clock.new()
	var hud := Hud.new()
	func _process(_d: float) -> void:
		vitals.tick(_d, false, false)

class Clock:
	var now := 1.8e9
	func unix_now() -> float:
		return now

class Hud:
	extends CanvasLayer
	var modal: Control
	var _unit := 0.8
	var last := ""
	func say(t: String, _s: float) -> void:
		last = t

class Flat:
	extends IslandTerrain
	func surface_at(_x: float, _z: float) -> float: return 0.0
	func height_at(_x: float, _z: float) -> float: return 0.0

var _out := ""
var _bad := 0


func _ok(what: String, good: bool) -> void:
	print("ĐẠT   " if good else "HỎNG  ", what)
	_bad += 0 if good else 1


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false # cần --fixed-fps
	_run.call_deferred()


func _shot(n: String) -> void:
	if _out == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, n], 0.9)
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	var only := []
	var room := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
		room = room or a == "--room"
	CharStore.file = "user://gym-thu.json"
	for tail in ["", ".cu", ".moi"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CharStore.file + tail))
	Keys.setup({})
	Pbr.setup()
	var hall := Hall.new()
	root.add_child(hall)
	hall.add_child(hall.hud)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb6c8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.75
	hall.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 60, 0)
	hall.add_child(sun)
	var noise := FastNoiseLite.new()
	var tex := ImageTexture.create_from_image(noise.get_image(64, 64))
	var gym := QuocGym.new()
	gym.terrain = Flat.new()
	gym.raise_gym(QuocGym.load_gym(), StandardMaterial3D.new(), tex, StandardMaterial3D.new())
	hall.add_child(gym)
	for l in gym.lamps:
		if l is Light3D and l.get_parent() == null:
			hall.add_child(l)
			l.light_energy = 0.7
	var purse := Wallet.new()
	hall.add_child(purse)
	purse.start(false)
	var p := Player.new()
	hall.player = p
	p.vitals = hall.vitals
	hall.add_child(p)
	p.camera.make_current()
	var v := GymVisit.new()
	hall.add_child(v)
	v.setup(hall, gym, false)
	for i in 5:
		await process_frame
	if room and _out != "":
		p.set_physics_process(false)
		p.hide()
		var cam := Camera3D.new()
		cam.fov = 70.0
		hall.add_child(cam)
		cam.make_current()
		for q: Array in [["mat-tien", 0.0, 2.6, 12.0, 0.0, 3.6, 0.0], ["phong-1", 0.9, 2.4, -0.9, -0.6, 1.2, -9.0], ["phong-2", 0.0, 2.6, -10.0, 0.0, 1.0, -19.0], ["trai", 2.2, 2.0, -7.5, -4.0, 0.8, -8.5], ["phai", -2.0, 2.0, -11.0, 4.0, 0.8, -10.0], ["phai-2", -1.6, 2.0, -16.5, 4.0, 0.7, -16.8]]:
			cam.global_position = gym._w(QuocGym.GYM, q[1], q[2], q[3])
			cam.look_at(gym._w(QuocGym.GYM, q[4], q[5], q[6]))
			await _shot(q[0])
		quit()
		return
	var seen := {}
	for s: Dictionary in gym.stations:
		if seen.has(s.kind) or (not only.is_empty() and s.kind not in only):
			continue
		seen[s.kind] = true
		p.global_position = s.out
		p.velocity = Vector3.ZERO
		for i in 3:
			await physics_frame
		var was: Dictionary = p.look.get("gym", {}).duplicate()
		var ok_near: bool = v.near().get("kind", "") == s.kind
		_ok("%s: đứng cạnh thì mời tập (%s)" % [s.kind, v.prompt()], ok_near)
		if not ok_near:
			continue
		var press := InputEventAction.new()
		press.action = "nhat_do"
		press.pressed = true
		v.take(press)
		for i in 30:
			await process_frame
		p.snap_camera()
		p._probe_camera()
		await _shot(s.kind + "-0")
		if _out != "" and not p._body.visible:
			print("KHÔNG THẤY NGƯỜI %s, camera cách %.2f" % [s.kind, p._dist])
		Input.action_press("nhay")
		var pics := false
		for i in 420:
			await process_frame
			if not pics and v._pose.t > 0.97 and (s.kind != "chay_bo" or i > 40):
				pics = true
				await _shot(s.kind + "-1")
		Input.action_release("nhay")
		for i in 200:
			await process_frame
		var n := v.reps
		v.take(press)
		for i in 20:
			await physics_frame
		var up := []
		for g: String in p.look.gym:
			if float(p.look.gym[g]) > float(was.get(g, 0.0)):
				up.append(g)
		var want: Array = QuocGym.KINDS[s.kind].work.keys()
		up.sort()
		want.sort()
		_ok("%s: %d lần, chỉ to đúng %s, đứng ra được" % [s.kind, n, up], n >= 2 and up == want and p.riding == null and p.global_position.distance_to(s.out) < 0.4)
		hall.vitals.stamina = 100.0
		hall.vitals.winded = false
	if only.is_empty():
		_ok("chỉ trả vé một lần", purse.cash + purse.bank == Wallet.START_CASH + Wallet.START_BANK - GymVisit.TICKET)
		var l: Dictionary = CharStore.unpack(CharStore.pack(p.look))
		_ok("cơ đi theo gói lưu nhân vật", l.gym.hash() == p.look.gym.hash() and CharStore.clean({"gym": {"nguc": 9, "la": 1}}).gym == {"nguc": 1.0})
	print("%d lỗi" % _bad)
	quit(1 if _bad else 0)
