class_name CharFigure
extends Node3D
## Một người dựng từ bộ dữ liệu ngoại hình (CharLook): thân nền nam hoặc nữ + tóc, râu, quần áo, phụ kiện rời, cùng một bộ xương.
## Nét mặt, dáng người là blend shape; khớp xương dời theo dáng nên động tác cũ dùng được cho mọi vóc người.

const BASE := {"nam": "res://characters/male/male_base.glb", "nu": "res://characters/female/female_base.glb"}
const SHARED := "res://characters/shared/"
const HIDE := {"ao": "hide_a", "dam": "hide_a", "quan": "hide_b", "giay": "hide_c"} # ô -> mặt nạ da bị che
const HIP := 0.932 # m: độ cao xương hông của bộ động tác gốc (characters/player.glb)

var look := {}
var skeleton: Skeleton3D
var model: Node3D
var info := {} # base.json: khớp xương gốc và độ dời theo từng nét
var skin: Skin
var parts := {} # ô -> MeshInstance3D
var head_warp := Transform3D.IDENTITY
var tall := 1.7 # m: chiều cao hiện tại
var live := {} # nét cử động (chớp mắt, cười), không lưu
var lift := 0.0 # m: đế giày nâng người lên
var thick := 0.0 # áo dày bao nhiêu (0..1): dây chuyền, túi đẩy ra ngoài theo
var _sex := ""
var _rest: Array[Basis] = []
var _mats := {}
var _file := {} # ô -> tệp đang mặc
var ink: CharTattoos
var ink_px := 2048 # cỡ ảnh hình xăm; trong game dùng nhỏ hơn
var flat_hair := false # đang đội mũ bảo hiểm: ép tóc sát đầu
var gives := false # chỉ dựng để nướng lưới (CharBody): không vẽ
var _inked := ""
var hair_skin: Skin # tóc, mũ: đi theo hình đầu bằng phép affine
static var _json := {}


static func read(path: String) -> Variant:
	if not _json.has(path):
		_json[path] = JSON.parse_string(FileAccess.get_file_as_string(path))
	return _json[path]


## Dựng hoặc sửa người cho khớp `to`. Chỉ nạp lại những phần thay đổi.
func apply(to: Dictionary) -> void:
	look = to
	if String(to.gender) != _sex:
		_make_base(to.gender)
	_hair()
	_wear()
	_colour()
	_tattoo()
	shape()


## Gắn một món (tệp GLB có cùng bộ xương) vào ô `slot`. Rỗng: tháo ra.
func _put(slot: String, path: String, mat: Callable, on_head := false) -> void:
	if _file.get(slot, "") == path:
		return
	_file[slot] = path
	if parts.has(slot):
		parts[slot].queue_free()
		parts.erase(slot)
	if path == "":
		return
	var scene: Node = (load(path) as PackedScene).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	mi.owner = null
	mi.get_parent().remove_child(mi)
	scene.free()
	mi.name = slot
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	parts[slot] = mi
	mi.skin = hair_skin if on_head else skin
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.extra_cull_margin = 0.6
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, mat.call(mi.mesh.surface_get_material(s).resource_name))


func _hair() -> void:
	var d := "res://characters/"
	var h := CharLook.item("toc_" + _sex, look.hairstyle)
	_put("toc", d + h.tep if h.has("tep") else "", func(_n: String) -> Material: return _strands(_mats, "toc"), true)
	var r := CharLook.item("rau", look.beard if _sex == "nam" else "khong")
	_put("rau", d + r.tep if r.has("tep") else "", func(_n: String) -> Material: return _strands(_mats, "rau"))
	var b := CharLook.item("may", look.brow)
	_put("long_may", d + (b.tep as String) % ("male" if _sex == "nam" else "female") if b.has("tep") else "", _brow_mat)
	if b.has("anh") and _mats.has("long_may"):
		(_mats.long_may as StandardMaterial3D).albedo_texture = load(d + b.anh)
	var head: ShaderMaterial = _mats.da_dau
	head.set_shader_parameter("scalp_shadow", float(h.get("bong", 0.0)))
	head.set_shader_parameter("beard_shadow", float(r.get("bong", 0.0)))


## Phụ kiện: look.accessories = {ô: {"id": mã, "color": màu}}; mỗi ô gắn riêng, đổi màu không phải nạp lại.
func _wear() -> void:
	var d := "male" if _sex == "nam" else "female"
	for g: Dictionary in CharLook.items("nhom_phu_kien"):
		var on: Dictionary = look.accessories.get(g.id, {})
		var it := CharLook.item("pk_" + g.id, on.get("id", ""))
		_dress_item("pk_" + g.id, it, on, d)


	# quần áo: mỗi món một ô; mặc đầm (áo dài, bộ liền) thì thay cho áo và quần
	var one := worn("dam")
	lift = 0.0
	thick = 0.0
	for g: Dictionary in CharLook.items("nhom_quan_ao"):
		var it := {} if not one.is_empty() and g.id in ["ao", "quan"] else worn(g.id)
		_dress_item("qa_" + g.id, it, look.clothing.get(g.id, {}), d)
		lift = maxf(lift, float(it.get("nang", 0.0)))
		thick = maxf(thick, float(it.get("day", 0.0)))
		if HIDE.has(g.id) and not (g.id == "dam" and one.is_empty()) and not (g.id == "ao" and not one.is_empty()):
			(_mats.da_than as ShaderMaterial).set_shader_parameter(HIDE[g.id], load("res://characters/" + it.che) if it.has("che") else null)
	model.position.y = lift
	(_mats.da_than as ShaderMaterial).set_shader_parameter("under_amount", 0.0 if one.has("vay") or worn("ao").get("ho", false) else 1.0) # quai áo lót không lộ ra ngoài vải
	# áo trùm ngoài quần: phần quần dưới áo ẩn đi, khỏi lòi ra lúc cử động; váy xòe thì ngược lại, áo bỏ trong cạp
	var hem: Variant = worn("ao").get("gau")
	var belt := float(worn("quan").get("cap", -1.0))
	_each("qa_quan", "tuck", Vector2(hem[0], hem[1]) if hem is Array and belt < 0.0 else Vector2(9, 9))
	_each("qa_ao", "belt", belt)


func _each(slot: String, key: String, value: Variant) -> void:
	if not parts.has(slot):
		return
	var mi: MeshInstance3D = parts[slot]
	for s in mi.mesh.get_surface_count():
		var m := mi.get_surface_override_material(s) as ShaderMaterial
		if m:
			var v: Variant = value
			if key == "tuck" and v.x < 5.0 and mi.mesh.surface_get_material(s).resource_name.ends_with("_r"):
				v = Vector2(v.x - 0.02, v.x - 0.05) # cúc, đinh, dây rút dưới áo: ẩn hẳn, vì nhỏ và nổi nên hay lòi ra
			m.set_shader_parameter(key, v)


## Món đang mặc ở ô quần áo `slot` (mục trong catalog), rỗng nếu không mặc.
func worn(slot: String) -> Dictionary:
	return CharLook.item("qa_%s_%s" % [slot, _sex], String(look.clothing.get(slot, {}).get("id", "")))


func _dress_item(slot: String, it: Dictionary, on: Dictionary, d: String) -> void:
	var c := Color(String(on.get("color", ""))) if String(on.get("color", "")) != "" else Color(String(it.get("mau", "ffffff")) if it.get("mau", "") != "" else "ffffff")
	_put(slot, "res://characters/" + String(it.tep).replace("%s", d) if it.has("tep") else "", func(n: String) -> Material: return CharMats.make(n, c, it), bool(it.get("dau", false)))
	if not parts.has(slot):
		return
	var mi: MeshInstance3D = parts[slot]
	for s in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(s).resource_name.trim_suffix("_r").ends_with("_m") and mi.get_surface_override_material(s) is ShaderMaterial:
			CharMats.dye(mi.get_surface_override_material(s), c, on)


func _strands(mats: Dictionary, key: String) -> ShaderMaterial:
	if not mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/char_hair.gdshader")
		m.set_shader_parameter("strand_tex", load("res://characters/hair/soi_toc.webp"))
		mats[key] = m
	return mats[key]


func _brow_mat(_n: String) -> Material:
	if not _mats.has("long_may"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.7
		m.metallic_specular = 0.2
		_mats.long_may = m
	return _mats.long_may


func _make_base(sex: String) -> void:
	_sex = sex
	if model:
		remove_child(model)
		model.queue_free()
	parts.clear()
	_file.clear()
	_inked = ""
	model = (load(BASE[sex]) as PackedScene).instantiate()
	model.name = "NguoiMau"
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	info = read((BASE[sex] as String).get_base_dir() + "/base.json")
	_rest.clear()
	for i in skeleton.get_bone_count():
		_rest.append(skeleton.get_bone_global_rest(i).basis)
	skin = Skin.new()
	for i in skeleton.get_bone_count():
		skin.add_named_bind(skeleton.get_bone_name(i), skeleton.get_bone_global_rest(i).affine_inverse())
	hair_skin = skin.duplicate()
	_mats = {"da_dau": _skin_mat("dau"), "da_than": _skin_mat("than")}
	var eye := ShaderMaterial.new()
	eye.shader = load("res://shaders/char_eye.gdshader")
	eye.set_shader_parameter("albedo_tex", load(SHARED + "mat.webp"))
	_mats["mat"] = eye
	var glass := StandardMaterial3D.new() # giác mạc, tuyến lệ: trong suốt, chỉ có ánh phản chiếu
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(1, 1, 1, 0.03)
	glass.roughness = 0.02
	glass.metallic_specular = 0.9
	_mats["giac_mac"] = glass
	var lash := StandardMaterial3D.new()
	lash.albedo_texture = load(SHARED + ("long_mi_01.webp" if sex == "nam" else "long_mi_03.webp"))
	lash.albedo_color = Color(0.35, 0.33, 0.33)
	lash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	lash.cull_mode = BaseMaterial3D.CULL_DISABLED
	lash.roughness = 0.8
	_mats["long_mi"] = lash
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		parts[String(mi.name)] = mi
		_dress(mi)


func _skin_mat(part: String) -> ShaderMaterial:
	var dir := (BASE[_sex] as String).get_base_dir() + "/" + part
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/char_skin.gdshader")
	m.set_shader_parameter("albedo_tex", load(dir + "_da.webp"))
	m.set_shader_parameter("normal_tex", load(dir + "_n.webp"))
	m.set_shader_parameter("orm_tex", load(dir + "_orm.webp"))
	m.set_shader_parameter("mask_tex", load(dir + "_mat_na.webp"))
	m.set_shader_parameter("pore_tex", load(SHARED + "lo_chan_long_n.webp"))
	m.set_shader_parameter("is_head", part == "dau")
	m.set_shader_parameter("pore_scale", 22.0 if part == "dau" else 34.0)
	var c: Array = read((BASE[_sex] as String).get_base_dir() + "/da.json").mau_da_goc
	m.set_shader_parameter("skin_ref", Color(c[0], c[1], c[2]))
	return m


func _dress(mi: MeshInstance3D) -> void:
	mi.skin = skin
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.extra_cull_margin = 0.6
	for s in mi.mesh.get_surface_count():
		var n := mi.mesh.surface_get_material(s).resource_name
		if _mats.has(n):
			mi.set_surface_override_material(s, _mats[n])


func _tattoo() -> void:
	var key := _sex + JSON.stringify(look.tattoos)
	if key == _inked or (_inked == "" and look.tattoos.is_empty()):
		return
	_inked = key
	if ink == null:
		ink = CharTattoos.new()
		add_child(ink)
		ink.printed.connect(func(t: Texture2D) -> void:
			var m: ShaderMaterial = _mats.da_than
			m.set_shader_parameter("tattoo_tex", t)
			m.set_shader_parameter("tattoo_amount", 1.0 if t else 0.0))
	ink.print_all(_sex, look.tattoos, ink_px)


func _colour() -> void:
	for n in ["da_dau", "da_than"]:
		var m: ShaderMaterial = _mats[n]
		m.set_shader_parameter("skin_tone", Color(look.skin_color))
		m.set_shader_parameter("hair_color", Color(look.hair_color))
	var hc := Color(look.hair_color)
	if _mats.has("toc"):
		_mats.toc.set_shader_parameter("hair_color", hc)
		_mats.toc.set_shader_parameter("tip_color", Color(look.hair_tip) if look.hair_tip != "" else hc)
		_mats.toc.set_shader_parameter("tip_amount", 1.0 if look.hair_tip != "" else 0.0)
	if _mats.has("rau"):
		_mats.rau.set_shader_parameter("hair_color", Color(look.beard_color) if look.beard_color != "" else hc)
	if _mats.has("long_may"):
		_mats.long_may.albedo_color = (Color(look.brow_color) if look.brow_color != "" else hc.lerp(Color(0.1, 0.08, 0.07), 0.25)) * 1.0
	(_mats["mat"] as ShaderMaterial).set_shader_parameter("iris_color", Color(look.eye_color))


## Trọng số của từng nét: "ten" từ -1 tới 1 thành "ten-" hoặc "ten+".
func weights() -> Dictionary:
	var w := {}
	for group in [look.face, look.body, live]:
		for k: String in group:
			var v := float(group[k])
			if absf(v) > 0.001:
				w[k + ("+" if v > 0.0 else "-")] = absf(v)
	if CharLook.item("pk_mu", look.accessories.get("mu", {}).get("id", "")).has("ep") or flat_hair:
		w["ep+"] = 1.0
	if thick > 0.0:
		w["do_ao+"] = thick
	return w


## Áp nét mặt, dáng người lên mọi lưới đang mặc và bộ xương.
func shape() -> void:
	var w := weights()
	for k: String in parts:
		if (parts[k] as MeshInstance3D).skin != hair_skin and k not in ["dau", "long_may", "rau"]:
			CharMuscle.grow(parts[k], look.get("gym", {}), info) # cơ tập gym
		_blend(parts[k], w)
	_fit_bones(w)


## Chỉ cập nhật nét cử động (chớp mắt, cười) trên mặt: nhẹ, gọi được mỗi khung hình.
func live_face() -> void:
	for k: String in parts:
		var mi: MeshInstance3D = parts[k]
		for n: String in live:
			var i := mi.find_blend_shape_by_name(n + "+")
			if i >= 0:
				mi.set_blend_shape_value(i, live[n])


func _blend(mi: MeshInstance3D, w: Dictionary) -> void:
	var m := mi.mesh as ArrayMesh
	if m == null:
		return
	for i in m.get_blend_shape_count():
		mi.set_blend_shape_value(i, w.get(String(m.get_blend_shape_name(i)), 0.0))


func _fit_bones(w: Dictionary) -> void:
	var n := skeleton.get_bone_count()
	var at := PackedVector3Array()
	at.resize(n)
	for i in n:
		var p: Array = info.khop[i]
		at[i] = Vector3(p[0], p[1], p[2])
	tall = info.cao
	for k: String in w:
		if info.net.has(k):
			var d: Array = info.net[k].khop
			var f: float = w[k]
			tall += float(info.net[k].cao) * f
			for i in n:
				at[i] += Vector3(d[i][0], d[i][1], d[i][2]) * f
	head_warp = Transform3D.IDENTITY # hình đầu co giãn theo nét mặt, dáng người
	for k: String in w:
		if info.dau.has(k):
			var a: Array = info.dau[k]
			var f: float = w[k]
			head_warp.basis.x += Vector3(a[0][0], a[1][0], a[2][0]) * f
			head_warp.basis.y += Vector3(a[0][1], a[1][1], a[2][1]) * f
			head_warp.basis.z += Vector3(a[0][2], a[1][2], a[2][2]) * f
			head_warp.origin += Vector3(a[0][3], a[1][3], a[2][3]) * f
	for i in n: # base.json xếp theo đúng thứ tự xương của GLB
		var p := skeleton.get_bone_parent(i)
		var origin := at[i] if p < 0 else _rest[p].inverse() * (at[i] - at[p])
		var local := _rest[i] if p < 0 else _rest[p].inverse() * _rest[i]
		skeleton.set_bone_rest(i, Transform3D(local, origin))
		skeleton.set_bone_pose_position(i, origin)
		skin.set_bind_pose(i, Transform3D(_rest[i], at[i]).affine_inverse())
		hair_skin.set_bind_pose(i, skin.get_bind_pose(i) * head_warp)
	skeleton.motion_scale = at[skeleton.find_bone("pelvis")].y / HIP
