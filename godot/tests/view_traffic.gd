extends SceneTree
## Chụp xe NPC trên map thật.
## Chạy: godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/view_traffic.gd -- --new-bag --out=thư_mục [--only=0,3] [--time=19]
## Mỗi cảnh: [tên, tới đâu (đông, bắc), cách làn đường bao nhiêu m, chờ mấy giây, chiều cao mắt]
const SHOTS := [["pho-cat-ba", Vector2(230, -350), -9.0, 8.0, 2.2], ["trung-tam", Vector2(100, -230), 7.0, 6.0, 5.0], ["pho-cu", Vector2(140, -700), 5.0, 6.0, 2.0], ["nui-ngoc", Vector2(400, -315), 5.5, 6.0, 2.0], ["ben-beo", Vector2(960, 420), 7.0, 6.0, 2.6], ["ven-bien", Vector2(-860, 500), 8.0, 7.0, 3.0]]
var _args := {}


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false # chỉ vẽ vài khung trước mỗi ảnh; cần --fixed-fps
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			_args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	_run()


func _run() -> void:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	while m.get("built") != true:
		await process_frame
	var t: Traffic = m.traffic
	var p: Player = m.player
	seed(5)
	t._rng.seed = 5
	m.day_night.override_hours = float(_args.get("time", "15"))
	m.day_night.apply()
	m.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 58
	root.add_child(cam)
	var only: PackedStringArray = str(_args.get("only", "")).split(",", false)
	if _args.has("gan"): # đi kèm từng kiểu xe: --gan=xe_tay_ga,xe_dien
		for kind: String in str(_args.gan).split(","):
			await _beside(t, p, cam, kind)
		quit()
		return
	for i in SHOTS.size():
		if not only.is_empty() and not str(i) in only:
			continue
		var s: Array = SHOTS[i]
		var g: Vector2 = s[1]
		var on := t.snap(Vector3(g.x, m.terrain.surface_at(g.x, -g.y), -g.y), Vector3.FORWARD, 1, 70.0, -1.0)
		var k := t.index(on[0], on[1])
		var at := t.pts[k] + t.side[k] * float(s[2])
		p.global_position = at + Vector3.UP * 0.5
		p.velocity = Vector3.ZERO
		p._body.visible = false
		cam.current = true
		for f in int(float(s[3]) * 60.0):
			await physics_frame
		var best: TrafficCar = null
		for f in 1500: # chờ có xe tới gần
			await physics_frame
			for c in t.cars:
				if c.global_position.distance_to(at) < 17.0 and c.mode == TrafficCar.RAIL:
					best = c
			if best:
				break
		var to := best.global_position + Vector3.UP * 0.8 if best else t.pts[k] + Vector3.UP
		cam.look_at_from_position(p.global_position + Vector3.UP * float(s[4]), to)
		for f in 4:
			await process_frame
		RenderingServer.render_loop_enabled = true
		for f in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_jpg("%s/xe_%s%s.jpg" % [_args.get("out", "."), s[0], "_" + str(_args.time) if _args.has("time") else ""], 0.92)
		RenderingServer.render_loop_enabled = false
		print("chụp %s, xe gần nhất %s, %d xe" % [s[0], best.kind if best else "-", t.cars.size()])
	quit()


## Chụp cận một xe NPC kiểu `kind` lúc đang chạy.
func _beside(t: Traffic, p: Player, cam: Camera3D, kind: String) -> void:
	p.global_position = Vector3(196, 6, 330)
	p._body.visible = false
	var c: TrafficCar = null
	for f in 3000:
		await physics_frame
		for o in t.cars:
			if o.kind == kind and o.mode == TrafficCar.RAIL and o.speed > 4.0 and o.global_position.distance_to(p.global_position) < 200.0 and absf(o._turn_v) < 0.05:
				c = o
		if c:
			break
	if c == null:
		print("không gặp ", kind)
		return
	var size := maxf(c.span(), 2.6)
	cam.fov = 45
	var side := c.global_basis.x * (-1.0 if not c.spec.bike else 1.0)
	cam.look_at_from_position(c.global_position - c.global_basis.z * size * 0.95 + side * size * 0.9 + Vector3.UP * 1.7, c.global_position + Vector3.UP * 0.8)
	cam.current = true
	for f in 2:
		await process_frame
	c.set_physics_process(false)
	RenderingServer.render_loop_enabled = true
	for f in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_jpg("%s/gan_%s%s.jpg" % [_args.get("out", "."), kind, "_" + str(_args.time) if _args.has("time") else ""], 0.92)
	RenderingServer.render_loop_enabled = false
	c.set_physics_process(true)
	print("chụp gần ", kind)
