extends SceneTree
## Ma nơ canh của cửa hàng quần áo (scripts/style_shops.gd): lấy đúng quần áo trong trình tạo nhân vật, dựng sẵn thành lưới tĩnh một vật liệu, màu ở đỉnh.
## Chạy: godot --headless --path . --script tools/nhan_vat/ma_no_canh.gd   -> characters/ma_no_canh/*.res

const WHITE := "e9e6e0"
const LOOKS := {
	"nam_1": ["nam", {"ao": {"id": "so_mi_ngan", "color": "7fb0d8"}, "quan": {"id": "short_kaki", "color": "d8c39a"}, "giay": {"id": "sandal"}}, {"mu": {"id": "tai_beo"}}],
	"nam_2": ["nam", {"ao": {"id": "hoodie", "color": "1d2b52"}, "quan": {"id": "jean"}, "giay": {"id": "sneaker"}}, {}],
	"nu_1": ["nu", {"dam": {"id": "dam_xoe", "color": "d8603a"}, "giay": {"id": "sandal"}}, {}],
	"nu_2": ["nu", {"ao": {"id": "croptop", "color": "f2f1ed"}, "quan": {"id": "vay_dai", "color": "2f6f73"}, "giay": {"id": "dep_le"}}, {}],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://characters/ma_no_canh"))
	for id: String in LOOKS:
		var l: Array = LOOKS[id]
		var look := CharLook.fresh(l[0]).merged({"hairstyle": "troc", "skin_color": WHITE, "clothing": l[1], "accessories": l[2]}, true)
		var man: Node3D = (load("res://characters/player.glb") as PackedScene).instantiate()
		root.add_child(man)
		var sk: Skeleton3D = man.find_children("*", "Skeleton3D", true, false)[0]
		CharBody.wear(sk, look, CharBody.OTHERS)
		var anim: AnimationPlayer = man.find_children("*", "AnimationPlayer", true, false)[0]
		anim.play("dung")
		anim.seek(0.0, true)
		await process_frame
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := man.global_transform.affine_inverse() * sk.global_transform
		var low := INF
		for n in ["than", "mu"]:
			var mi := sk.get_node_or_null(n) as MeshInstance3D
			if mi == null:
				continue
			var pose: Array[Transform3D] = []
			for b in mi.skin.get_bind_count():
				var i := mi.skin.get_bind_bone(b)
				if i < 0:
					i = sk.find_bone(mi.skin.get_bind_name(b))
				pose.append(base * sk.get_bone_global_pose(i) * mi.skin.get_bind_pose(b))
			for s in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(s)
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				if ix.size() > 2400: # ma nơ canh chỉ cần nét vừa đủ
					var lods := CharBody._lods({"arrays": a}, false)
					if not lods.is_empty():
						ix = CharBody._pick(lods, 0.006)
				var m := mi.mesh.surface_get_material(s) as ShaderMaterial
				var col := Color(WHITE)
				if m and m.get_shader_parameter("tint") != null:
					col = m.get_shader_parameter("tint")
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var per := w.size() / v.size()
				for i in ix:
					var p := Vector3.ZERO
					var q := Vector3.ZERO
					for k in per:
						var t := pose[int(a[Mesh.ARRAY_BONES][i * per + k])]
						p += t * v[i] * w[i * per + k]
						q += t.basis * nn[i] * w[i * per + k]
					low = minf(low, p.y)
					st.set_color(col)
					st.set_normal(q.normalized())
					st.add_vertex(p)
		var mesh := CharBody._with_lods(st)
		mesh.set_meta("chan", low)
		ResourceSaver.save(mesh, "res://characters/ma_no_canh/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
		print(id, " ", mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, " tam giác ", mesh.get_aabb())
		man.free()
	quit()
