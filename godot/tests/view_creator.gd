extends SceneTree
## Chụp màn hình tạo nhân vật ở từng mục.
##   godot --script tests/view_creator.gd -- [--look=tep.json] [--shots=gioi,mat:Mũi,quan_ao:quan] [--size=1600x900] [--out=/tmp/ui]
var a := {}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1] if p.size() > 1 else "1"
	go.call_deferred()


func go() -> void:
	var px: PackedStringArray = a.get("size", "1600x900").split("x")
	root.size = Vector2i(int(px[0]), int(px[1]))
	var look: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a.look)) if a.has("look") else CharLook.fresh()
	var c := CharCreator.open(root, look)
	for i in 6:
		await process_frame
	var ids := CharCreator.STEPS.map(func(s: Array) -> String: return s[0])
	for shot: String in a.get("shots", "gioi,mat,toc,dang,xam,phu_kien,quan_ao").split(","):
		var p := shot.split(":")
		if p.size() > 1:
			c.panel._tab[p[0]] = p[1]
		RenderingServer.render_loop_enabled = false
		c.go(ids.find(p[0]))
		if p.size() > 1 and p[0] == "xam":
			c.aim(p[1])
		if p.size() > 2:
			c.aim(p[2])
		c._now = c._aim.duplicate()
		c._yaw = c._yaw_to
		for i in 4:
			await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png" % [a.get("out", "/tmp/ui"), shot.replace(":", "_").validate_filename()])
	quit()
