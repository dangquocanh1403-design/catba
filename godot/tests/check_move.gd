extends SceneTree
## Thử cảm giác chạy, nhảy, lộn, ngồi (v85) trên sân trống, không nạp bản đồ, vài giây.
## Chạy: godot --headless --fixed-fps 60 --path . -s res://tests/check_move.gd [-- --only=tên]
## Chụp dải hình lúc chơi thật (cần xvfb-run, bỏ --headless): thêm --out=thư_mục
var _bad := 0
var _only := ""
var _out := ""
var _stage: Node3D
var _p: Player
var _shots: Array[Image] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
		elif a.begins_with("--out="):
			_out = a.substr(6)
	RenderingServer.render_loop_enabled = false # chỉ vẽ lúc chụp; cần --fixed-fps
	Keys.setup({})
	for t: String in ["phim", "lay_da", "dung_lai", "re", "quay_nguoc", "nhay_dung", "nhay_chay", "lien_tiep", "lon", "nang", "ngoi", "gam", "lot_tuong", "nga"]:
		if _only == "" or _only == t:
			await call("_t_" + t)
	print("%d lỗi" % _bad)
	quit(_bad)


func _ok(what: String, good: bool, note := "") -> void:
	_bad += 0 if good else 1
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])


func _slab(size: Vector3, at: Vector3, col := Color(0.62, 0.62, 0.6)) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	(m.mesh as BoxMesh).size = size
	m.material_override = StandardMaterial3D.new()
	(m.material_override as StandardMaterial3D).albedo_color = col
	b.add_child(m)
	b.position = at
	_stage.add_child(b)


func _fresh(at := Vector3.ZERO) -> void:
	for k: String in ["move_forward", "move_back", "move_left", "move_right", "chay_nhanh", "nhay", "di_bo"]:
		Input.action_release(k)
	if _stage:
		_stage.free()
	_stage = Node3D.new()
	root.add_child(_stage)
	_slab(Vector3(400, 1, 400), Vector3(0, -0.5, 0))
	if _out != "":
		for i in 60: # vạch mỗi mét để thấy quãng đường
			var m := MeshInstance3D.new()
			m.mesh = BoxMesh.new()
			(m.mesh as BoxMesh).size = Vector3(6, 0.01, 0.03)
			m.position = Vector3(0, 0.005, -i)
			_stage.add_child(m)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color("b9c8d2")
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.45
		_stage.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 40, 0)
		sun.shadow_enabled = true
		_stage.add_child(sun)
	_p = Player.new()
	_p.sea_level = -50.0
	_p.position = at
	_stage.add_child(_p)
	await _wait(0.4)


func _wait(s: float) -> void:
	for i in int(round(s * 60.0)):
		await physics_frame


func _flat() -> Vector2:
	return Vector2(_p.velocity.x, _p.velocity.z)


## Chụp một khung: camera chạy theo từ bên hông (turn 90) hoặc phía sau.
func _snap(turn := 90.0, far := 3.4) -> void:
	if _out == "":
		return
	var c := Camera3D.new()
	_stage.add_child(c)
	c.fov = 45.0
	var mid := _p.global_position + Vector3.UP * 0.9
	c.global_position = mid + Vector3(0, 0.35, far).rotated(Vector3.UP, deg_to_rad(turn))
	c.look_at(mid)
	c.make_current()
	RenderingServer.render_loop_enabled = true
	paused = true
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	_shots.append(root.get_texture().get_image())
	RenderingServer.render_loop_enabled = false
	paused = false
	_p.camera.make_current()
	c.queue_free()


func _strip(name_: String) -> void:
	if _shots.is_empty():
		return
	var w := _shots[0].get_width()
	var h := _shots[0].get_height()
	var cols := mini(_shots.size(), 5)
	var all := Image.create(w * cols, h * int(ceil(_shots.size() / float(cols))), false, _shots[0].get_format())
	for i in _shots.size():
		all.blit_rect(_shots[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	all.save_jpg(_out.path_join(name_ + ".jpg"), 0.88)
	_shots.clear()


func _sprint(seconds := 2.2) -> void:
	Input.action_press("move_forward")
	Input.action_press("chay_nhanh")
	await _wait(seconds)


# ---------- các mục thử ----------

func _t_phim() -> void:
	var clash := []
	for r: Array in Keys.LIST:
		if Keys.clash(r[0], Keys.code(r[0])) != "":
			clash.append(r[0])
	_ok("C là ngồi, dấu phẩy đi chợ, không phím nào trùng", Keys.code("ngoi") == KEY_C and Keys.code("den_cho") == KEY_COMMA and clash.is_empty(), str(clash))
	Keys.setup({"an": KEY_C}) # người chơi đã tự đặt C cho việc khác từ bản trước
	_ok("Phím C người chơi tự đặt trước đó được giữ", Keys.code("an") == KEY_C and Keys.code("ngoi") == 0)
	Keys.setup({})


func _t_lay_da() -> void:
	await _fresh()
	Input.action_press("move_forward")
	var jog := 0.0
	while _flat().length() < Player.WALK * 0.95 and jog < 3.0:
		await physics_frame
		jog += 1.0 / 60.0
	await _wait(0.6)
	_ok("Chạy bước nhỏ đúng tốc độ", absf(_flat().length() - Player.WALK) < 0.05, "%.2f m/s, lấy đà %.2f giây" % [_flat().length(), jog])
	Input.action_press("chay_nhanh")
	var up := 0.0
	var lean := 0.0
	while _flat().length() < Player.RUN * 0.95 and up < 3.0:
		await physics_frame
		up += 1.0 / 60.0
		lean = maxf(lean, _p.feel.ahead)
		if int(up * 60) % 8 == 0:
			await _snap()
	_ok("Lên chạy nhanh từ từ", up > 0.4 and up < 1.1, "%.2f giây" % up)
	await _wait(1.0)
	_ok("Chạy nhanh đúng tốc độ", absf(_flat().length() - Player.RUN) < 0.05 and _p._anim.current_animation == "chay", "%.2f m/s" % _flat().length())
	_ok("Lấy đà thì chúi người", lean > 0.04, "%.0f độ" % rad_to_deg(lean))
	_ok("Góc nhìn mở ra khi chạy nhanh", _out != "" or _p._wide > 3.0, "%.1f độ" % _p._wide)
	_strip("lay_da")


func _t_dung_lai() -> void:
	await _fresh()
	await _sprint()
	Input.action_release("move_forward")
	Input.action_release("chay_nhanh")
	var from := _p.global_position
	var seen := false
	for i in 60:
		await physics_frame
		seen = seen or _p._anim.current_animation == "phanh"
		if i % 6 == 1 and i < 58:
			await _snap()
	var d := from.distance_to(_p.global_position)
	_ok("Đang chạy nhanh buông phím: chống chân, trượt một đoạn", seen and d > 1.2 and d < 2.8 and _flat().length() < 0.05, "%.2f m" % d)
	_strip("dung_lai")
	await _wait(0.5)
	_ok("Dừng xong thì đứng thẳng", _p._anim.current_animation == "dung", _p._anim.current_animation)


func _t_re() -> void:
	await _fresh()
	await _sprint()
	Input.action_release("move_forward")
	Input.action_press("move_right")
	var from := _p.global_position
	var lean := 0.0
	var slow := 99.0
	for i in 60:
		await physics_frame
		lean = minf(lean, _p.feel.side)
		slow = minf(slow, _flat().length())
		if i % 5 == 1 and i < 48:
			await _snap(rad_to_deg(_p._body.rotation.y), 4.0)
	var d := _p.global_position - from
	_ok("Rẽ vuông góc lúc chạy nhanh: đi vòng cung, ngả vào trong", -d.z > 0.7 and -d.z < 2.6 and lean < -0.1 and slow > 5.0, "lấn tới %.2f m, ngả %.0f độ, chậm nhất %.1f m/s" % [-d.z, rad_to_deg(-lean), slow])
	_ok("Rẽ xong đúng hướng", absf(_flat().angle_to(Vector2.RIGHT)) < 0.02 and absf(wrapf(_p._body.rotation.y + PI * 0.5, -PI, PI)) < 0.05)
	_strip("re")


func _t_quay_nguoc() -> void:
	await _fresh()
	await _sprint()
	Input.action_release("move_forward")
	Input.action_press("move_back")
	var t := 0.0
	var from := _p.global_position.z
	var most := 0.0
	while _p.velocity.z < 4.0 and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
		most = maxf(most, from - _p.global_position.z)
		if int(t * 60) % 6 == 1:
			await _snap()
	_ok("Quay ngược lúc chạy nhanh: hãm rồi chạy lại", t > 0.35 and t < 0.9 and most > 0.7 and most < 2.0, "%.2f giây, lấn %.2f m" % [t, most])
	_strip("quay_nguoc")


func _jump(run: bool, shots := false) -> Dictionary:
	var out := {"wait": 0.0, "high": 0.0, "air": 0.0, "far": 0.0, "clips": {}}
	var y := _p.global_position.y
	Input.action_press("nhay")
	while _p.is_on_floor() and out.wait < 1.0:
		await physics_frame
		out.wait += 1.0 / 60.0
	Input.action_release("nhay")
	var from := _p.global_position
	var i := 0
	while (not _p.is_on_floor() or out.air < 0.1) and out.air < 4.0:
		await physics_frame
		out.air += 1.0 / 60.0
		out.high = maxf(out.high, _p.global_position.y - y)
		out.clips[_p._anim.current_animation] = true
		i += 1
		if shots and i % 6 == 1:
			await _snap()
	out.far = Vector2(_p.global_position.x - from.x, _p.global_position.z - from.z).length()
	if shots:
		for k in 5:
			await _wait(0.08)
			await _snap()
	return out


func _t_nhay_dung() -> void:
	await _fresh()
	var r: Dictionary = await _jump(false, true)
	_ok("Nhảy tại chỗ: nhún rồi bật", r.wait > 0.06 and r.wait < 0.2 and r.high > 1.05 and r.high < 1.25 and r.air < 0.95, "nhún %.2f giây, cao %.2f m, trên không %.2f giây" % [r.wait, r.high, r.air])
	_strip("nhay_dung")


func _t_nhay_chay() -> void:
	await _fresh()
	await _sprint()
	var r: Dictionary = await _jump(true, true)
	_ok("Nhảy lúc chạy: sải chân, giữ đà", (r.clips.has("nhay_chay_t") or r.clips.has("nhay_chay_p")) and not r.clips.has("roi") and _flat().length() > 8.0 and r.wait < 0.12, "xa %.1f m, cao %.2f m, %s" % [r.far, r.high, r.clips.keys()])
	_strip("nhay_chay")
	await _wait(0.3)
	_ok("Đáp xuống chạy tiếp ngay", _p._anim.current_animation == "chay", _p._anim.current_animation)
	# Buông phím giữa không trung vẫn bay theo đà.
	Input.action_press("nhay")
	await _wait(0.2)
	for k: String in ["nhay", "move_forward", "chay_nhanh"]:
		Input.action_release(k)
	await _wait(0.3)
	_ok("Trên không không dừng lại giữa chừng", not _p.is_on_floor() and _flat().length() > 8.0, "%.1f m/s" % _flat().length())


func _t_lien_tiep() -> void:
	await _fresh()
	Input.action_press("nhay")
	var ups := 0
	var was := true
	for i in 360:
		await physics_frame
		if was and not _p.is_on_floor():
			ups += 1
		was = _p.is_on_floor()
	_ok("Giữ Space: nhảy lại có nhịp nghỉ", ups >= 4 and ups <= 6, "%d cú trong 6 giây" % ups)


func _t_lon() -> void:
	await _fresh()
	_slab(Vector3(6, 4, 12), Vector3(0, 2, 0), Color(0.5, 0.56, 0.6))
	_p.global_position = Vector3(0, 4.05, 4)
	await _wait(0.3)
	Input.action_press("move_forward")
	var rolled := false
	var least := 99.0
	var i := 0
	var after := -1
	var flail := false
	while i < 260 and after != 0:
		await physics_frame
		i += 1
		flail = flail or _p._anim.current_animation == "roi_cao"
		if _p._roll > 0.0:
			if not rolled:
				after = 66
			rolled = true
			least = minf(least, _flat().length())
		after -= 1 if after > 0 else 0
		if after > 0 and after % 7 == 3:
			await _snap()
	_ok("Chạy rơi khỏi bậc 4 m: lộn một vòng, không khựng", rolled and least > 3.4 and not _p.fallen(), "chậm nhất %.1f m/s" % least)
	_ok("Lộn xong chạy tiếp", _p._anim.current_animation == "chay_cham" and absf(_flat().length() - Player.WALK) < 0.3, "%s %.1f m/s" % [_p._anim.current_animation, _flat().length()])
	_strip("lon")


func _t_nang() -> void:
	await _fresh()
	_p.global_position = Vector3(0, 4.0, 0)
	var flail := false
	for i in 90:
		await physics_frame
		flail = flail or _p._anim.current_animation == "roi_cao"
		if _p.is_on_floor():
			break
	await _wait(0.1)
	_ok("Rơi thẳng 4 m: tay quạt, khuỵu gối, không ngã", flail and _p._reel > 0.0 and _p._roll <= 0.0 and not _p.fallen(), _p._anim.current_animation)


func _t_ngoi() -> void:
	await _fresh()
	_p.toggle_crouch()
	await _wait(0.5)
	await _snap(60.0, 3.0)
	_ok("Bấm C: ngồi xuống", _p.crouching and _p._anim.current_animation == "ngoi" and is_equal_approx((_p._col.shape as CapsuleShape3D).height, Player.LOW))
	Input.action_press("move_forward")
	await _wait(1.0)
	for k in 3:
		await _wait(0.2)
		await _snap(80.0, 3.0)
	_ok("Đang ngồi vẫn đi khom được", _p._anim.current_animation == "ngoi_di" and absf(_flat().length() - Player.SNEAK) < 0.05, "%.2f m/s" % _flat().length())
	Input.action_press("chay_nhanh")
	await _wait(1.6)
	_ok("Chạy nhanh thì tự đứng lên", not _p.crouching and _flat().length() > 7.5)
	Input.action_release("chay_nhanh")
	Input.action_release("move_forward")
	await _wait(1.2)
	_p.toggle_crouch()
	await _wait(0.4)
	Input.action_press("nhay")
	await _wait(0.1)
	Input.action_release("nhay")
	await _wait(0.4)
	_ok("Space lúc ngồi là đứng lên, không nhảy", not _p.crouching and _p.is_on_floor() and _p._anim.current_animation == "dung", _p._anim.current_animation)
	_strip("ngoi")


func _t_gam() -> void:
	await _fresh()
	_slab(Vector3(6, 0.2, 3), Vector3(0, 1.35, -4), Color(0.6, 0.4, 0.3)) # gầm cao 1,25 m
	Input.action_press("move_forward")
	await _wait(2.0)
	var stopped := _p.global_position.z
	_p.toggle_crouch()
	await _wait(1.6)
	var under := _p.global_position.z
	_p.toggle_crouch()
	await _wait(0.2)
	var kept := _p.crouching
	await _snap(90.0, 4.0)
	await _wait(2.5)
	_p.toggle_crouch()
	await _wait(0.3)
	_ok("Chui gầm thấp: đứng thì vướng, ngồi thì qua", stopped > -2.6 and under < -3.0 and _p.global_position.z < -5.9, "%.1f, %.1f, %.1f" % [stopped, under, _p.global_position.z])
	_ok("Trong gầm không đứng lên được, ra ngoài thì được", kept and not _p.crouching)
	_strip("gam")


func _t_lot_tuong() -> void:
	await _fresh()
	_slab(Vector3(0.6, 3, 8), Vector3(0, 1.5, 0))
	_p.global_position = Vector3(0, 0.02, 0)
	Input.action_press("move_forward")
	await _wait(4.0)
	_ok("Lỡ lọt vào trong tường thì tự ra được", _p.global_position.length() > 1.0 and _flat().length() > 3.0, str(_p.global_position.snappedf(0.1)))


func _t_nga() -> void:
	await _fresh()
	_p.toggle_crouch()
	await _wait(0.3)
	_p.fall_down(Vector3(3, 2, 0), null)
	await _wait(6.0)
	_ok("Đang ngồi bị hất ngã: đứng dậy bình thường", not _p.fallen() and not _p.crouching and not _p._col.disabled and is_equal_approx((_p._col.shape as CapsuleShape3D).height, Player.TALL))
	Input.action_press("move_forward")
	await _wait(1.0)
	_ok("Rồi chạy được", absf(_flat().length() - Player.WALK) < 0.05)
