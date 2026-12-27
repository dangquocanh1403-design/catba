extends SceneTree
## Xem nhanh HUD, minimap ở nhiều chỗ mà không dựng hình 3D (máy không có card đồ họa vẫn chạy được).
## Chạy: godot --path . --resolution 1600x900 -s res://tests/view_hud.gd -- --out=thư_mục [--back=ảnh_nền.png]
## --back: ảnh chụp game (chụp với --no-hud) đặt sau HUD để xem chữ, màu có rõ không.

## [tên tệp, x, z (tọa độ game), hướng nhìn (độ), hướng người (độ), bề ngang thấy (m)]
const SPOTS := [
	["xanh", 46.0, -512.0, 25.0, 25.0, 200.0], ["pho-cat-ba", 30.0, -224.0, 60.0, 20.0, 260.0], ["cho", -60.0, -40.0, 0.0, 0.0, 200.0],
	["cong-an", 80.0, 382.0, 90.0, 90.0, 200.0], ["benh-vien", -455.0, 830.0, 60.0, 60.0, 200.0], ["tdp3", -420.0, 700.0, -40.0, -40.0, 260.0],
	["ben-beo", 1150.0, 500.0, -90.0, -90.0, 260.0], ["thuyen", 1900.0, -150.0, -70.0, -70.0, 620.0], ["vuon", -6050.0, 7270.0, 0.0, 0.0, 260.0],
	["cai-vieng", -13980.0, 9820.0, 120.0, 120.0, 260.0], ["gia-luan", -6930.0, 14270.0, 0.0, 0.0, 260.0], ["be-ca", 8296.0, 8973.0, 10.0, 10.0, 620.0],
	["gia-luan-nha", -6930.0, 14400.0, 0.0, 0.0, 260.0], ["cay-xang", -110.0, 515.0, 90.0, 90.0, 200.0], ["bay-cao", 0.0, 0.0, 0.0, 0.0, 2600.0], ["tran-chau", -3900.0, 3000.0, 45.0, 45.0, 620.0],
	["khe-sau", -1880.0, 3760.0, 0.0, 0.0, 260.0],
]

var _main: Node
var _n := 0
var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	root.disable_3d = true
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_n += 1
	var hud: GameHud = _main.hud
	if _n == 2:
		var t0 := Time.get_ticks_usec()
		for i in 600: # chi phí mỗi khung: xoay minimap, thanh trạng thái
			hud.map.follow(Vector2(30.0, 224.0), i * 0.01, 0.0, 200.0, 0.016)
		print("Minimap: %.3f ms CPU mỗi lần xoay" % ((Time.get_ticks_usec() - t0) / 600000.0))
		_main.set_process(false)
		_main.player.set_physics_process(false)
		if _args.has("back"):
			var layer := CanvasLayer.new()
			layer.layer = -1
			var pic := TextureRect.new()
			pic.texture = ImageTexture.create_from_image(Image.load_from_file(_args.back))
			layer.add_child(pic)
			root.add_child(layer)
	if _n == 2 and _args.has("help-text"):
		_main._update_hud()
	if _n < 3:
		return false
	var k := (_n - 3) / 4
	var step := (_n - 3) % 4
	if k >= SPOTS.size():
		quit()
		return true
	var s: Array = SPOTS[k]
	if step == 0:
		var t := Time.get_ticks_usec()
		hud.map.follow(Vector2(s[1], -s[2]), deg_to_rad(s[3]), deg_to_rad(s[4]), s[5], 0.016, _main.ben_beo.boats.map(func(b: Node3D) -> Vector2: return Vector2(b.global_position.x, b.global_position.z)))
		print("%s: đổi chỗ %.1f ms" % [s[0], (Time.get_ticks_usec() - t) / 1000.0])
		if s[0] == "cho":
			for q: Array in [["health", 72.0], ["stamina", 34.0], ["food", 58.0], ["drink", 18.0]]:
				_main.vitals.set(q[0], q[1])
				hud.bars._shown = [72.0, 34.0, 58.0, 18.0]
			hud._toast_left = 0.0
			hud.set_prompt("", true)
	elif step == 3:
		var img := root.get_texture().get_image()
		if k > 2:
			img = img.get_region(Rect2i(0, 660, 420, 240))
		img.save_png("%s/%s.png" % [_args.out, s[0]])
	return false
