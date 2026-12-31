class_name CharBody
## Đưa một ngoại hình (CharLook) lên bộ xương đang dùng trong game, ở dạng nhẹ: nét mặt, dáng người nướng thẳng vào lưới
## (không còn blend shape), da dưới quần áo bỏ hẳn, mỗi bề mặt có vài mức chi tiết theo khoảng cách, từ FAR mét chỉ còn một lưới một màu mỗi mảng.
## Bộ xương, động tác, các tư thế lái xe, đánh nhau, cầm đồ giữ nguyên: chỉ vị trí khớp đổi theo vóc người.

enum {OWN, OTHERS} # người đang chơi: đủ chi tiết; người chơi khác: bắt đầu từ mức chi tiết thấp hơn
const FAR := [32.0, 18.0] # m: theo OWN, OTHERS
const SMALL := 14.0 # m: lông mi, lông mày, giác mạc chỉ vẽ ở gần
const SMALL_MATS := ["long_mi", "giac_mac", "long_may", "kinh", "kinh_ram"]
const HEAD := {"nam": 1.0, "nu": 0.955} # cỡ đầu so với người gốc của game (characters/player.glb)


## Mặc `look` cho bộ xương `sk`. `keep`: những lưới của bộ xương không đụng tới. Xong hẳn (kể cả hình xăm) thì trả về.
static func wear(sk: Skeleton3D, look: Dictionary, who := OWN) -> void:
	var f := CharFigure.new()
	f.visible = false
	f.ink_px = 2048 if who == OWN else 1024
	f.gives = true
	sk.get_parent().add_child(f)
	f.apply(CharStore.clean(look))
	if not sk.has_meta("goc"): # lần đầu: nhớ tư thế gốc (chỗ đặt mũ, dây an toàn đo theo nó), bỏ các lưới cũ
		var rest: Array[Transform3D] = []
		for i in sk.get_bone_count():
			rest.append(sk.get_bone_global_rest(i))
		sk.set_meta("goc", rest)
		sk.set_meta("nguoi", sk.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D))
	var had: Array = sk.get_meta("nguoi", [])
	for mi: Node in had:
		if is_instance_valid(mi):
			sk.remove_child(mi)
			mi.queue_free()
	_joints(f, sk)
	var made := _bake(f, sk, who)
	sk.set_meta("nguoi", made)
	_cover(sk)
	sk.set_meta("dau", head_fit(f, sk))
	sk.set_meta("cao", f.tall)
	sk.set_meta("nang", f.lift)
	sk.set_meta("tuoi", int(sk.get_meta("tuoi", 0)) + 1) # số lần thay người, cho các phần gắn theo biết mà làm lại
	if not look.get("tattoos", []).is_empty() and DisplayServer.get_name() != "headless":
		await f.ink.printed
	f.queue_free()


## Phép đưa một điểm trên đầu người gốc sang đầu người này (hệ khung xương, tư thế gốc).
static func head_fit(f: CharFigure, sk: Skeleton3D) -> Transform3D:
	var was: Vector3 = (sk.get_meta("goc")[sk.find_bone("head")] as Transform3D).origin
	var k: Array = f.info.khop[f.skeleton.find_bone("head")]
	var z: float = HEAD[f.look.gender]
	return f.head_warp * Transform3D(Basis.from_scale(Vector3.ONE * z), Vector3(k[0], k[1], k[2]) - was * z)


## Chỗ đặt `at` (đo trên người gốc của game) trong hệ của xương `bone`, đã theo vóc người hiện tại.
static func place(sk: Skeleton3D, bone: String, at: Transform3D) -> Transform3D:
	var i := sk.find_bone(bone)
	var now := sk.get_bone_global_rest(i)
	if not sk.has_meta("goc"):
		return now.affine_inverse() * at
	if bone == "head" and sk.has_meta("dau"):
		return now.affine_inverse() * (sk.get_meta("dau") as Transform3D) * at
	return (sk.get_meta("goc")[i] as Transform3D).affine_inverse() * at


static func _joints(f: CharFigure, sk: Skeleton3D) -> void:
	for i in sk.get_bone_count():
		var j := f.skeleton.find_bone(sk.get_bone_name(i))
		if j < 0:
			continue
		sk.set_bone_rest(i, f.skeleton.get_bone_rest(j))
		sk.set_bone_pose_position(i, f.skeleton.get_bone_pose_position(j))
	sk.motion_scale = f.skeleton.motion_scale


static func _bake(f: CharFigure, sk: Skeleton3D, who: int) -> Array:
	var hide: Array[Image] = []
	for h in ["hide_a", "hide_b", "hide_c"]:
		var t: Texture2D = (f._mats.da_than as ShaderMaterial).get_shader_parameter(h)
		if t:
			var im := t.get_image()
			if im.is_compressed():
				im.decompress()
			hide.append(im)
	var body := []
	var small := []
	var hair := []
	var flat := []
	var cap := []
	for slot: String in f.parts:
		var mi: MeshInstance3D = f.parts[slot]
		if slot == "toc":
			hair = _surfaces(mi, f, [])
			var i := mi.find_blend_shape_by_name("ep+")
			if i >= 0 and mi.get_blend_shape_value(i) == 0.0: # bản tóc bị mũ ép, để sẵn
				mi.set_blend_shape_value(i, 1.0)
				flat = _surfaces(mi, f, [])
			continue
		for s: Dictionary in _surfaces(mi, f, hide if slot == "than" else []):
			(cap if slot == "pk_mu" else small if s.name in SMALL_MATS else body).append(s)
	var skin := f.skin.duplicate() as Skin
	var out := []
	var far := SurfaceTool.new()
	far.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cast := SurfaceTool.new() # một lưới chung chỉ để đổ bóng: mỗi người một lệnh vẽ bóng thay vì cả chục
	cast.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for set_: Array in [["than", body], ["toc", hair], ["nho", small], ["mu", cap], ["toc_ep", flat]]:
		if (set_[1] as Array).is_empty():
			continue
		var mesh := ArrayMesh.new()
		for s: Dictionary in set_[1]:
			var lods := _lods(s, set_[0].begins_with("toc"))
			var arrays: Array = s.arrays
			if who == OTHERS and not lods.is_empty():
				var keys := lods.keys()
				keys.sort()
				arrays = _compact(arrays, _pick(lods, 0.02 if set_[0].begins_with("toc") else 0.004))
				lods = _lods({"arrays": arrays}, set_[0].begins_with("toc"))
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
			mesh.surface_set_material(mesh.get_surface_count() - 1, s.mat)
			if set_[0] in ["than", "toc", "mu"]:
				var last := lods.keys()
				last.sort()
				_far_add(far, arrays, _pick(lods, 0.02 if set_[0] == "toc" else 9.0) if not last.is_empty() else arrays[Mesh.ARRAY_INDEX], _flat_colour(s, f))
				_far_add(cast, arrays, _pick(lods, 0.02 if set_[0] == "toc" else 0.004) if not lods.is_empty() else arrays[Mesh.ARRAY_INDEX], Color.WHITE)
				any = true
		if set_[0] == "toc_ep":
			for n: MeshInstance3D in out:
				if n.name == "toc":
					n.set_meta("ep", mesh)
			continue
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.name = set_[0]
		if set_[0] == "nho":
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_end = SMALL
		else:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_end = FAR[who]
			n.visibility_range_end_margin = 2.0
		out.append(n)
	if any:
		var c := MeshInstance3D.new()
		c.name = "bong"
		c.mesh = _with_lods(cast)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		c.visibility_range_end = FAR[who]
		out.append(c)
		var n := MeshInstance3D.new()
		n.name = "xa"
		n.mesh = _with_lods(far)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.85
		m.metallic_specular = 0.25
		n.material_override = m
		n.visibility_range_begin = FAR[who]
		n.visibility_range_begin_margin = 2.0
		out.append(n)
	for n: MeshInstance3D in out:
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.extra_cull_margin = 0.6
		sk.add_child(n)
		n.skin = skin
		n.skeleton = NodePath("..")
	return out


static func _surfaces(mi: MeshInstance3D, f: CharFigure, hide: Array) -> Array:
	var out := []
	var baked: ArrayMesh = mi.bake_mesh_from_current_blend_shape_mix() if (mi.mesh as ArrayMesh).get_blend_shape_count() > 0 else mi.mesh
	for s in baked.get_surface_count():
		var a := baked.surface_get_arrays(s)
		if a.is_empty() or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		if mi.skin == f.hair_skin: # tóc, mũ: phép co giãn theo đầu nằm ở Skin, đưa thẳng vào đỉnh
			a[Mesh.ARRAY_VERTEX] = f.head_warp * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		if a[Mesh.ARRAY_INDEX] == null:
			var all := PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
			a[Mesh.ARRAY_INDEX] = all
		if not hide.is_empty():
			a = _compact(a, _seen(a, hide))
		a[Mesh.ARRAY_CUSTOM0] = null
		var m := mi.get_surface_override_material(s) if mi.get_surface_override_material(s) else baked.surface_get_material(s)
		a = _trim(a, m)
		if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		out.append({"arrays": a, "mat": _lighter(m), "name": mi.mesh.surface_get_material(s).resource_name})
	return out


## Bỏ các tam giác da nằm hẳn dưới quần áo.
static func _seen(a: Array, hide: Array) -> PackedInt32Array:
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var off := PackedByteArray()
	off.resize(uv.size())
	for im: Image in hide:
		var w := im.get_width()
		var h := im.get_height()
		for i in uv.size():
			if off[i] == 0 and im.get_pixel(clampi(int(uv[i].x * w), 0, w - 1), clampi(int(uv[i].y * h), 0, h - 1)).r < 0.5:
				off[i] = 1
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		if off[ix[t]] == 0 or off[ix[t + 1]] == 0 or off[ix[t + 2]] == 0:
			keep.append(ix[t])
			keep.append(ix[t + 1])
			keep.append(ix[t + 2])
	return keep


## Chỉ giữ các đỉnh còn dùng.
static func _compact(a: Array, ix: PackedInt32Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var to := PackedInt32Array()
	to.resize(v.size())
	to.fill(-1)
	var from := PackedInt32Array()
	var nix := PackedInt32Array()
	nix.resize(ix.size())
	for i in ix.size():
		var k := ix[i]
		if to[k] < 0:
			to[k] = from.size()
			from.append(k)
		nix[i] = to[k]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for c in Mesh.ARRAY_MAX:
		if a[c] == null or c == Mesh.ARRAY_INDEX:
			continue
		var src: Variant = a[c]
		var per: int = src.size() / v.size()
		var dst: Variant = src.duplicate()
		dst.resize(from.size() * per)
		for i in from.size():
			for p in per:
				dst[i * per + p] = src[from[i] * per + p]
		out[c] = dst
	out[Mesh.ARRAY_INDEX] = nix
	return out


## Các mức chi tiết: {sai số m: chỉ số tam giác}. Tóc là nhiều lọn xếp ngẫu nhiên nên chỉ cần bớt lọn.
static func _lods(s: Dictionary, hair: bool) -> Dictionary:
	var ix: PackedInt32Array = s.arrays[Mesh.ARRAY_INDEX]
	if hair:
		var out := {}
		for e: Array in [[0.0032, 0.55], [0.014, 0.28], [0.035, 0.12]]:
			out[e[0]] = ix.slice(0, int(ix.size() * float(e[1]) / 3.0) * 3)
		return out
	if ix.size() < 600:
		return {}
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, s.arrays)
	im.generate_lods(25.0, 60.0, [])
	var lods := {}
	for i in im.get_surface_lod_count(0):
		lods[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	return lods


## Mức chi tiết thô nhất mà sai số chưa quá `most` mét.
static func _pick(lods: Dictionary, most: float) -> PackedInt32Array:
	var keys := lods.keys()
	keys.sort()
	var best: float = keys[0]
	for k: float in keys:
		if k <= most:
			best = k
	return lods[best]


static func _with_lods(st: SurfaceTool) -> ArrayMesh:
	st.index()
	var a := st.commit_to_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], _lods({"arrays": a}, false))
	return m


static var _lite := {}

## Trong game phần quần dưới áo, áo dưới cạp váy đã cắt khỏi lưới: dùng bản shader không có lệnh bỏ điểm ảnh, vẽ nhanh hơn.
static func _lighter(m: Material) -> Material:
	var sm := m as ShaderMaterial
	if sm == null or not sm.shader.resource_path.ends_with("char_cloth.gdshader"):
		return m
	if not _lite.has("vai"):
		var sh := Shader.new()
		var code := sm.shader.code
		while code.contains("//<cat>"):
			var i := code.find("//<cat>")
			code = code.erase(i, code.find("//</cat>") + 8 - i)
		sh.code = code
		_lite.vai = sh
	var out := sm.duplicate() as ShaderMaterial
	out.shader = _lite.vai
	for u: Dictionary in sm.shader.get_shader_uniform_list():
		var v: Variant = sm.get_shader_parameter(u.name)
		if v != null:
			out.set_shader_parameter(u.name, v)
	return out


## Cắt phần khuất của món mặc trong: cùng cách tính với shader char_cloth (tuck, belt), nhưng làm thẳng trên lưới.
static func _trim(a: Array, m: Material) -> Array:
	var sm := m as ShaderMaterial
	if sm == null or a[Mesh.ARRAY_COLOR] == null:
		return a
	var tuck: Vector2 = sm.get_shader_parameter("tuck") if sm.get_shader_parameter("tuck") != null else Vector2(9, 9)
	var belt := float(sm.get_shader_parameter("belt")) if sm.get_shader_parameter("belt") != null else -1.0
	if tuck.x > 5.0 and belt <= 0.0:
		return a
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var gone := PackedByteArray()
	gone.resize(v.size())
	for i in v.size():
		var y := c[i].a * 1.4
		if belt > 0.0:
			v[i] -= n[i] * 0.010 * (1.0 - smoothstep(belt - 0.01, belt + 0.05, y))
			gone[i] = 1 if y < belt - 0.02 else 0
		if tuck.x < 5.0:
			v[i] -= n[i] * 0.014 * smoothstep(tuck.x - 0.05, tuck.x - 0.01, y)
			gone[i] = 1 if y > tuck.y else gone[i]
	a[Mesh.ARRAY_VERTEX] = v
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		if gone[ix[t]] == 0 or gone[ix[t + 1]] == 0 or gone[ix[t + 2]] == 0:
			keep.append_array([ix[t], ix[t + 1], ix[t + 2]])
	return _compact(a, keep)


static func _flat_colour(s: Dictionary, f: CharFigure) -> Color:
	var m := s.mat as ShaderMaterial
	var n: String = s.name
	if n.begins_with("da_dau") or n == "da_than":
		return Color(f.look.skin_color)
	if n == "toc" or n == "rau":
		return Color(f.look.hair_color)
	if m and m.get_shader_parameter("tint") != null:
		var c: Color = m.get_shader_parameter("tint")
		if float(m.get_shader_parameter("pattern_size") if m.get_shader_parameter("pattern_size") != null else 0.0) > 0.0:
			c = c.lerp(m.get_shader_parameter("tint2"), 0.35)
		return c
	return Color(0.75, 0.75, 0.75) if n == "mat" else Color(0.3, 0.3, 0.3)


static func _far_add(st: SurfaceTool, a: Array, ix: PackedInt32Array, colour: Color) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var b: Variant = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := w.size() / v.size()
	for i in ix:
		var bb := PackedInt32Array()
		var ww := PackedFloat32Array()
		for p in 4:
			bb.append(b[i * per + p])
			ww.append(w[i * per + p])
		st.set_color(colour)
		st.set_normal(n[i])
		st.set_bones(bb)
		st.set_weights(ww)
		st.add_vertex(v[i])


## Đội, bỏ mũ của game (nón, mũ bảo hiểm): tóc ép sát đầu, mũ thời trang cất đi. `what`: tên chiếc mũ, để hai loại không lẫn nhau.
static func cover(sk: Skeleton3D, what: String, on: bool) -> void:
	var worn: Dictionary = sk.get_meta("mu_game", {})
	if worn.has(what) == on:
		return
	if on:
		worn[what] = true
	else:
		worn.erase(what)
	sk.set_meta("mu_game", worn)
	_cover(sk)


static func _cover(sk: Skeleton3D) -> void:
	var on := not (sk.get_meta("mu_game", {}) as Dictionary).is_empty()
	var cap := sk.get_node_or_null("mu") as MeshInstance3D
	if cap:
		cap.visible = not on
	var h := sk.get_node_or_null("toc") as MeshInstance3D
	if h == null or not h.has_meta("ep"):
		return
	if not h.has_meta("day_du"):
		h.set_meta("day_du", h.mesh)
	h.mesh = h.get_meta("ep") if on else h.get_meta("day_du")
