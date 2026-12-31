extends SceneTree
## Chụp ảnh nhỏ của từng món cho màn hình tạo nhân vật, từ chính mô hình trong game.
##   godot --path godot --script tools/nhan_vat/chup_anh_nho.gd -- [--only=qa_ao_nam,toc_nu] [--share=1/3] [--new]
const OUT := "res://characters/thumbs/%s/%s.webp"
const N := 220
var a := {}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1] if p.size() > 1 else "1"
	go.call_deferred()


func jobs() -> Array:
	var out := []
	var plain := {"nam": {"ao": {"id": "ao_phong", "color": "6d7076"}, "quan": {"id": "jean"}}, "nu": {"ao": {"id": "ao_phong", "color": "6d7076"}, "quan": {"id": "jean"}}}
	for g in ["nam", "nu"]:
		var base := CharLook.fresh(g)
		out.append(["gioi_tinh", g, CharLook.fresh(g).merged({"clothing": {"ao": {"id": "ao_khoac" if g == "nam" else "ao_kieu"}, "quan": {"id": "jean"}, "giay": {"id": "sneaker" if g == "nam" else "bup_be"}}}, true), "ca"])
		for it in CharLook.items("mat_" + g):
			out.append(["mat_" + g, it.id, base.merged({"face": it.net, "skin_color": it.da, "eye_color": it.mat, "brow": it.may, "hairstyle": "short" if g == "nam" else "dai_thang", "clothing": plain[g]}, true), "mat"])
		for it in CharLook.items("toc_" + g):
			out.append(["toc_" + g, it.id, base.merged({"hairstyle": it.id, "hair_color": "3a261a", "clothing": plain[g]}, true), "toc"])
		for slot in CharLook.items("nhom_quan_ao"):
			for it in CharLook.items("qa_%s_%s" % [slot.id, g]):
				var c := {slot.id: {"id": it.id}}
				if it.has("hoa_san"):
					c[slot.id].merge({"pattern": it.hoa_san})
				if slot.id == "quan":
					c.ao = {"id": "ao_phong", "color": "6d7076"} if g == "nam" else {"id": "croptop", "color": "6d7076"}
				elif slot.id == "ao":
					c.quan = {"id": "jean", "color": "3c3f45"}
				elif slot.id == "giay":
					c.quan = {"id": "short_jean"}
				out.append(["qa_%s_%s" % [slot.id, g], it.id, base.merged({"clothing": c}, true), {"ao": "ao", "quan": "quan", "dam": "dam", "giay": "giay"}[slot.id]])
	var m := CharLook.fresh("nam").merged({"clothing": plain.nam, "hairstyle": "short"}, true)
	for it in CharLook.items("rau"):
		out.append(["rau", it.id, m.merged({"beard": it.id}, true), "ham"])
	for it in CharLook.items("may"):
		out.append(["may", it.id, m.merged({"brow": it.id}, true), "may"])
	for slot in CharLook.items("nhom_phu_kien"):
		for it in CharLook.items("pk_" + slot.id):
			var acc := {slot.id: {"id": it.id}}
			if slot.id == "mat_day":
				acc.day_co = {"id": "day_manh"}
			out.append(["pk_" + slot.id, it.id, m.merged({"accessories": acc, "hairstyle": "buzz_cut" if slot.id == "tai" else "short"}, true), slot.id])
	return out


func go() -> void:
	RenderingServer.render_loop_enabled = false # chỉ vẽ khung cần chụp
	var v := SubViewport.new()
	v.size = Vector2i(N * 2, N * 2)
	v.transparent_bg = true
	v.own_world_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	root.size = Vector2i(64, 64)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.85, 0.95)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	v.add_child(env)
	for l: Array in [[Vector3(-30, -35, 0), 0.95, Color(1, 0.96, 0.9)], [Vector3(-15, 55, 0), 0.4, Color(0.8, 0.88, 1)], [Vector3(-25, 165, 0), 0.8, Color(0.85, 0.93, 1)]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		v.add_child(d)
	var cam := Camera3D.new()
	cam.near = 0.02
	cam.fov = 20
	v.add_child(cam)
	var list := jobs()
	if a.has("only"):
		var keep: PackedStringArray = a.only.split(",")
		list = list.filter(func(j: Array) -> bool: return keep.has(j[0]))
	if a.has("new"):
		list = list.filter(func(j: Array) -> bool: return not FileAccess.file_exists(OUT % [j[0], j[1]]))
	if a.has("share"):
		var k: PackedStringArray = a.share.split("/")
		var n := 0
		var mine := []
		for j in list:
			if n % int(k[1]) == int(k[0]) - 1:
				mine.append(j)
			n += 1
		list = mine
	var clips := CharCreator.library()
	var figs := {}
	for j in list:
		var g: String = j[2].gender
		if not figs.has(g):
			figs[g] = CharFigure.new()
			v.add_child(figs[g])
			figs[g].apply(j[2])
			var ap := AnimationPlayer.new()
			figs[g].model.add_child(ap)
			ap.add_animation_library("", clips)
			ap.play("dung")
			ap.seek(0.5, true)
			ap.pause()
		for o in figs:
			figs[o].visible = o == g
		var f: CharFigure = figs[g]
		f.apply(j[2])
		for i in 2:
			await process_frame
		var hd := f.tall * 0.925 + f.lift
		var hand := f.skeleton.global_transform * f.skeleton.get_bone_global_pose(f.skeleton.find_bone("hand_l")).origin
		var hand_r := f.skeleton.global_transform * f.skeleton.get_bone_global_pose(f.skeleton.find_bone("hand_r")).origin
		var s: Array = {
			"ca": [Vector3(0, f.tall * 0.51, 0), 5.7, 12.0], "mat": [Vector3(0, hd, 0.03), 0.92, 14.0], "toc": [Vector3(0, hd - 0.03, 0), 1.25, 32.0], "ham": [Vector3(0, hd - 0.05, 0.05), 0.62, 25.0], "may": [Vector3(0, hd + 0.02, 0.08), 0.42, 0.0],
			"ao": [Vector3(0, f.tall * 0.70, 0), 2.35, 18.0], "quan": [Vector3(0, f.tall * 0.32, 0), 3.2, 18.0], "dam": [Vector3(0, f.tall * 0.46, 0), 4.4, 18.0], "giay": [Vector3(0, 0.09, 0.04), 1.35, 40.0],
			"mu": [Vector3(0, hd + 0.03, 0), 1.15, 30.0], "kinh": [Vector3(0, hd, 0.05), 0.72, 22.0], "tai": [Vector3(0.05, hd - 0.02, 0.035), 0.62, 62.0], "khau_trang": [Vector3(0, hd - 0.01, 0.04), 0.85, 25.0],
			"day_co": [Vector3(0, hd - 0.27, 0.05), 1.05, 10.0], "mat_day": [Vector3(0, hd - 0.33, 0.08), 0.62, 8.0], "dong_ho": [hand, 0.55, 70.0], "vong_tay": [hand_r, 0.55, -70.0], "nhan": [hand + Vector3(0, -0.07, 0.01), 0.42, 70.0],
			"tui": [Vector3(0, f.tall * 0.68, 0), 2.7, 25.0 if j[1] != "ba_lo" else 150.0], "khan": [Vector3(0, hd - 0.18, 0), 1.3, 20.0]}[j[3]]
		var yaw := deg_to_rad(s[2])
		cam.position = s[0] + Vector3(sin(yaw), 0.06, cos(yaw)) * float(s[1])
		cam.look_at(s[0])
		RenderingServer.render_loop_enabled = true
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var im := v.get_texture().get_image()
		var w := N
		if j[3] == "ca": # tấm cao cho ô chọn giới tính
			im = im.get_region(Rect2i(int(N * 0.55), 0, int(N * 0.9), N * 2))
		else:
			im.resize(w, w, Image.INTERPOLATE_LANCZOS)
		var path := ProjectSettings.globalize_path(OUT % [j[0], j[1]])
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		im.save_webp(path, true, 0.86)
	print("đã chụp ", list.size())
	quit()
