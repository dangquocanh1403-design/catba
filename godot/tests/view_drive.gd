extends SceneTree
## Chụp cảnh người chơi đang lái, đang lên xe trên map thật, có giao diện, camera của người chơi.
## Chạy: xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/view_drive.gd -- --new-bag --no-animals --time=10:00 --out=/tmp/lai
## Tắt vẽ giữa các ảnh (render_loop_enabled) cần chạy cùng --fixed-fps.
var _m: Node
var _p: Player
var _out := "/tmp/lai"
var _only := "" # --only=tên ảnh,tên ảnh
## [tên ảnh, địa danh, kiểu xe, giây chạy, tay lái, xoay camera (độ), lên xe dở (0..1) hoặc -1]
const SCENES := [
	["len-xe-dien", "xanh-square", "xe_dien", 0.0, 0.0, 40.0, 0.42],
	["lai-xe-dien", "cat-co-1", "xe_dien", 2.5, 0.0, 150.0, -1.0],
	["len-o-to", "town", "oto_bon_cua", 0.0, 0.0, 55.0, 0.5],
	["lai-o-to", "town", "oto_bon_cua", 4.0, 0.0, 0.0, -1.0],
	["lai-xe-so", "town", "xe_so", 1.6, 0.4, -140.0, -1.0],
	["lai-tay-ga", "small-man-bar", "xe_tay_ga", 2.0, 0.0, 0.0, -1.0],
	["bai-xe-dien", "cat-co-1", "xe_dien", -1.0, 0.0, 0.0, -1.0],
]
const NEW := [ # các kiểu xe v61: --moi
	["xe-con-tay", "town", "xe_con_tay", 1.6, 0.0, 145.0, -1.0],
	["xe-ga-co", "small-man-bar", "xe_ga_co", 2.2, 0.0, 140.0, -1.0],
	["xe-ga-phan-khoi-lon", "duong-ven-bien", "xe_ga_lon", 5.0, 0.0, 30.0, -1.0],
	["xe-cao-cao", "vuon-quoc-gia", "xe_cao_cao", 1.2, 0.0, 140.0, -1.0],
	["taxi-dien", "benh-vien-cat-ba", "oto_taxi", 1.8, 0.0, 145.0, -1.0],
	["xe-tai", "cho-cat-ba", "xe_tai", 0.0, 0.0, 120.0, 0.5],
	["ban-tai", "cho-cat-ba", "oto_ban_tai", 1.5, 0.0, 145.0, -1.0],
	["oto-nho", "tung-thu", "oto_nho", 0.8, 0.0, 145.0, -1.0],
	["xe-khach", "cai-vieng", "xe_khach", 0.0, 0.0, 130.0, 0.55],
	["xe-16-cho", "cai-beo", "xe_16_cho", 2.0, 0.0, 145.0, -1.0],
	["oto-toc-do", "duong-ven-bien", "oto_gam_cao", 5.0, 0.0, 12.0, -1.0],
]

const SAFE := [ # mũ bảo hiểm, dây an toàn: --an-toan; cột cuối là tiến độ đội mũ, thắt dây
	["chua-doi-mu", "town", "xe_so", 0.0, 0.0, 25.0, -1.0, 0.0],
	["dang-doi-mu", "small-man-bar", "xe_tay_ga", 0.0, 0.0, 150.0, -1.0, 0.56],
	["cai-quai", "small-man-bar", "xe_tay_ga", 0.0, 0.0, 150.0, -1.0, 0.84],
	["da-doi-mu", "small-man-bar", "xe_tay_ga", 2.0, 0.0, 145.0, -1.0, 1.0],
	["chua-that-day", "town", "oto_bon_cua", 0.0, 0.0, 20.0, -1.0, 0.0],
	["da-that-day", "cat-co-1", "xe_dien", 0.0, 0.0, 165.0, -1.0, 1.0],
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)
	_run()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _run() -> void:
	await _wait(0.2)
	_p = _m.player
	for s: Array in SAFE if "--an-toan" in OS.get_cmdline_user_args() else (NEW if "--moi" in OS.get_cmdline_user_args() else SCENES):
		if _only != "" and s[0] not in _only.split(","):
			continue
		_m.teleport(s[1])
		await _wait(1.5)
		var v: Vehicle = null
		for c: Vehicle in _m.fleet.cars:
			if c.kind == s[2] and (v == null or c.global_position.distance_to(_p.global_position) < v.global_position.distance_to(_p.global_position)):
				v = c
		_p.global_position = v.to_global(Vector3(-v.spec.half.x - 0.7, 0.3, 0.6))
		_p.velocity = Vector3.ZERO
		await _wait(0.6)
		_p.cam_distance = maxf(6.0, float(v.spec.cam)) if s.size() < 8 else 3.4
		if s[3] >= 0.0:
			v.board(_p)
			while v.state == Vehicle.COMING or (v.state == Vehicle.ENTERING and (s[6] < 0.0 or v._u < s[6])):
				await physics_frame
			if v.state == Vehicle.DRIVING:
				if s.size() < 8 or s[7] >= 1.0:
					_p.gear.finish()
				elif s[7] > 0.0:
					_p.gear.start(true)
					while _p.gear._u < s[7]:
						await physics_frame
				if s.size() > 7:
					_p.cam_distance = 3.4 # ngồi xong xe tự đẩy camera ra xa
			if s[3] > 0.0:
				Input.action_press("move_forward")
				if s[4] > 0.0:
					Input.action_press("move_right", s[4])
				await _wait(s[3])
		_p.yaw = v._yaw() + deg_to_rad(s[5])
		_p.pitch = -0.18
		_p.look_age = 0.0
		_p.snap_camera()
		_p._probe_camera()
		_p.snap_camera()
		for i in 3:
			await physics_frame
		_m._update_hud()
		RenderingServer.render_loop_enabled = true
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, s[0]], 0.92)
		print("ảnh ", s[0], " ", Time.get_ticks_msec())
		Input.action_release("move_forward")
		Input.action_release("move_right")
		if _p.riding:
			_p.riding.release()
	quit()
