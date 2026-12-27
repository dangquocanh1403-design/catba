extends SceneTree
## Chụp từng thẻ của bảng Cài đặt mà không dựng hình 3D.
## Chạy: godot --path . --resolution 1600x900 -s res://tests/view_settings.gd -- --out=thư_mục [--back=ảnh_nền.png]

var _main: Node
var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	root.disable_3d = true
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_go()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [_args.out, name])


func _go() -> void:
	await process_frame
	await process_frame
	if _args.has("back"):
		var layer := CanvasLayer.new()
		layer.layer = -1
		var pic := TextureRect.new()
		pic.texture = ImageTexture.create_from_image(Image.load_from_file(_args.back))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.size = root.get_visible_rect().size
		layer.add_child(pic)
		root.add_child(layer)
	await _shot("choi")
	_main.hud.help.visible = true
	_main._update_hud()
	await _shot("f1")
	_main.hud.help.visible = false
	_main.open_settings()
	var panel: SettingsPanel = _main.settings_panel
	for page: Array in SettingsPanel.PAGES:
		panel._show_page(page[0])
		await _shot(page[0])
	panel._show_page("phim")
	Keys.bind("nhay", KEY_J)
	panel._catch("an")
	await _shot("doi_phim")
	panel._catching = ""
	panel._scroll.scroll_vertical = 900
	await _shot("phim_duoi")
	quit()
