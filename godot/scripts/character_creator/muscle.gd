class_name CharMuscle
## Cơ bắp do tập gym: look.gym = {nhóm cơ: 0..1}. Mỗi nhóm chỉ làm to đúng vùng của nó trên thân và trên quần áo đang mặc.
## Cách làm: lấy độ dời đỉnh của các blend shape cơ có sẵn (nguc+, bap_tay+, co_bap+...) nhân với mặt nạ theo vùng rồi cộng thẳng vào lưới gốc,
## nên dáng người, nét mặt, quần áo, bản nhẹ trong game (CharBody) phía sau dùng như cũ. "tim" (chạy bộ) thì làm eo, bụng thon lại.

const NAMES := {"nguc": "Ngực", "lung": "Lưng, xô", "vai": "Vai", "tay_truoc": "Tay trước", "tay_sau": "Tay sau", "bung": "Bụng", "mong": "Mông", "dui": "Đùi", "bap_chan": "Bắp chân", "tim": "Tim mạch"}
## nhóm -> blend shape và hệ số khi tập tối đa
const FROM := {
	"nguc": {"nguc+": 1.7, "co_bap+": 1.2},
	"lung": {"co_bap+": 2.3, "nguc+": 0.6},
	"vai": {"co_bap+": 1.5, "bap_tay+": 2.0},
	"tay_truoc": {"bap_tay+": 2.6, "co_bap+": 0.9},
	"tay_sau": {"bap_tay+": 2.6, "co_bap+": 0.9},
	"bung": {"co_bap+": 1.5, "eo-": 0.25},
	"mong": {"mong+": 0.9, "co_bap+": 0.6},
	"dui": {"bap_chan+": 1.7, "co_bap+": 0.9},
	"bap_chan": {"bap_chan+": 1.6, "co_bap+": 0.6},
	"tim": {"eo-": 0.6},
}


static func clean(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for k: String in NAMES:
			var v: Variant = raw.get(k)
			if (v is float or v is int) and is_finite(float(v)) and float(v) > 0.0:
				out[k] = snappedf(clampf(float(v), 0.0, 1.0), 0.0001)
	return out


## Làm to các vùng cơ trên một lưới đang mặc. Gọi lại với `gym` khác thì tính từ lưới gốc.
static func grow(mi: MeshInstance3D, gym: Dictionary, info: Dictionary) -> void:
	var key := "" if gym.is_empty() else JSON.stringify(gym)
	if mi.get_meta("gym", "") == key:
		return
	if not mi.has_meta("goc"):
		mi.set_meta("goc", mi.mesh)
	mi.set_meta("gym", key)
	var was: ArrayMesh = mi.get_meta("goc")
	mi.mesh = was
	if key == "" or was.get_blend_shape_count() == 0:
		return
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = was.blend_shape_mode
	var at := {}
	for i in was.get_blend_shape_count():
		var n := was.get_blend_shape_name(i)
		at[String(n)] = i
		mesh.add_blend_shape(n)
	var whole := was.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED # blend shape ghi vị trí tuyệt đối
	var arms := {} # số thứ tự trong Skin -> phần cơ thể
	for i in mi.skin.get_bind_count():
		var b := String(mi.skin.get_bind_name(i))
		arms[i] = "tay" if b.begins_with("upperarm") else "cang" if b.begins_with("lowerarm") else "dui" if b.begins_with("thigh") else "ban" if b.begins_with("calf") else "hong" if b == "pelvis" else "than" if b.begins_with("spine") or b.begins_with("clavicle") else ""
	var size := float(info.cao) / 1.73
	for s in was.get_surface_count():
		var a := was.surface_get_arrays(s)
		var shapes := was.surface_get_blend_shape_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var move := PackedVector3Array()
		move.resize(v.size())
		var bend := PackedVector3Array()
		bend.resize(v.size())
		var masks := _masks(v, a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS], arms, size)
		var sums := {} # blend shape -> hệ số từng đỉnh, gộp mọi nhóm cơ
		for g: String in gym:
			for shape: String in FROM[g]:
				if not at.has(shape):
					continue
				if not sums.has(shape):
					var zero := PackedFloat32Array()
					zero.resize(v.size())
					sums[shape] = zero
				var k: float = float(gym[g]) * float(FROM[g][shape])
				var m: PackedFloat32Array = masks[g]
				var sum: PackedFloat32Array = sums[shape]
				for i in v.size():
					sum[i] += m[i] * k
				sums[shape] = sum
		for shape: String in sums:
			var sv: PackedVector3Array = shapes[at[shape]][Mesh.ARRAY_VERTEX]
			var sn: PackedVector3Array = shapes[at[shape]][Mesh.ARRAY_NORMAL]
			var sum: PackedFloat32Array = sums[shape]
			for i in v.size():
				if sum[i] > 0.0005:
					move[i] += ((sv[i] - v[i]) if whole else sv[i]) * sum[i]
					bend[i] += ((sn[i] - n[i]) if whole else sn[i]) * sum[i]
		for i in v.size():
			v[i] += move[i]
			n[i] = (n[i] + bend[i]).normalized()
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		if whole:
			for b: Array in shapes:
				var bv: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
				var bn: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
				for i in bv.size():
					bv[i] += move[i]
					bn[i] += bend[i]
				b[Mesh.ARRAY_VERTEX] = bv
				b[Mesh.ARRAY_NORMAL] = bn
		var keep := was.surface_get_format(s) & ~(Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.add_surface_from_arrays(was.surface_get_primitive_type(s), a, shapes, {}, keep & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | (0xFFF << Mesh.ARRAY_FORMAT_CUSTOM_BASE)))
		mesh.surface_set_material(s, was.surface_get_material(s))
		mesh.surface_set_name(s, was.surface_get_name(s))
	var over := []
	for s in was.get_surface_count():
		over.append(mi.get_surface_override_material(s))
	mi.mesh = mesh
	for s in over.size():
		mi.set_surface_override_material(s, over[s])


## Mặt nạ 0..1 của từng nhóm cơ, theo xương và vị trí đỉnh lúc đứng chuẩn (mặt nhìn +Z, m).
static func _masks(v: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, part: Dictionary, size: float) -> Dictionary:
	var out := {}
	for g: String in NAMES:
		var m := PackedFloat32Array()
		m.resize(v.size())
		out[g] = m
	var per := weights.size() / maxi(v.size(), 1)
	for i in v.size():
		var w := {"tay": 0.0, "cang": 0.0, "dui": 0.0, "ban": 0.0, "hong": 0.0, "than": 0.0, "": 0.0}
		for p in per:
			w[part.get(bones[i * per + p], "")] += weights[i * per + p]
		var x := absf(v[i].x) / size
		var y := v[i].y / size
		var z := v[i].z / size
		var delt := smoothstep(0.17, 0.08, Vector3(x, y, z).distance_to(Vector3(0.215, 1.365, 0.005))) * (float(w.tay) + float(w.than))
		var fore := smoothstep(-0.02, 0.045, z)
		var core := float(w.than) + float(w.hong)
		out.vai[i] = delt
		out.tay_truoc[i] = float(w.tay) * smoothstep(-0.015, 0.04, z) * (1.0 - delt) + float(w.cang) * 0.45
		out.tay_sau[i] = float(w.tay) * smoothstep(0.035, -0.02, z) * (1.0 - delt) + float(w.cang) * 0.15
		out.nguc[i] = float(w.than) * fore * smoothstep(1.13, 1.20, y) * smoothstep(1.43, 1.37, y) * (1.0 - delt)
		out.bung[i] = core * smoothstep(-0.06, 0.03, z) * smoothstep(0.92, 1.0, y) * smoothstep(1.21, 1.14, y)
		out.lung[i] = float(w.than) * maxf(1.0 - fore, smoothstep(0.10, 0.15, x) * 0.7) * smoothstep(1.02, 1.14, y) * (1.0 - delt)
		var seat := smoothstep(0.03, -0.05, z) * smoothstep(0.72, 0.82, y) * smoothstep(1.06, 0.97, y)
		out.mong[i] = (float(w.hong) + float(w.dui) + float(w.than)) * seat
		out.dui[i] = float(w.dui) * (1.0 - seat * 0.8)
		out.bap_chan[i] = float(w.ban)
		out.tim[i] = core * smoothstep(0.88, 0.98, y) * smoothstep(1.24, 1.12, y)
	return out
