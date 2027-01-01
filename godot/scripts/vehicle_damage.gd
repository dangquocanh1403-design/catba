class_name VehicleDamage
extends Node3D
## Hư hỏng của một chiếc xe, theo kiểu GTA V: máy và thân mỗi thứ 1000 điểm, móp đúng chỗ bị đâm, vỡ đèn, vỡ kính, rụng cửa, rụng bánh,
## bốc khói trắng rồi khói đen, chết máy, cháy, cuối cùng là nổ. Chỉ tạo ra khi xe bị đâm lần đầu (scripts/vehicle.gd crash()).
## Các mốc điểm là luật chơi tự đặt, chỉnh ở các hằng bên dưới.

const FULL := 1000.0
const SOFT := 4.0 # m/s: đâm nhẹ hơn mức này chỉ trầy, không tính hỏng
const STEAM := 550.0 # máy còn dưới mức này: hơi trắng
const SMOKE := 280.0 # khói đen, xe yếu hẳn
const DEAD := 90.0 # chết máy, không nổ lại được
const FUSE := 9.0 # giây từ lúc cháy tới lúc nổ
const MAX_PUSH := 0.32 # m: vỏ xe lún sâu nhất so với lúc mới
const WEAR := 0.30 # điểm hỏng = (lực đâm - SOFT)^2 x số này: 60 km/h mất khoảng 5 %, 100 km/h 17 %, 170 km/h 55 %; tăng lên thì xe dễ hỏng hơn
const STALL := 22.0 # m/s: cú đâm mạnh thế này thì tắt máy một lúc

var car: Vehicle
var engine := FULL
var body := FULL
var burning := false
var burnt := false
var fuse := 0.0
var stalled := 0.0 # giây còn tắt máy
var pull := 0.0 # tay lái tự kéo về một bên (-1..1) vì cong bánh
var lost := {} # tên bộ phận đã rụng -> true
var _wheel := {} # tên bánh -> độ mòn 0..1 vì bị đâm trúng, đủ 1 mới rụng
var sag := Vector2.ZERO # thân xệ (dọc, ngang) vì mất bánh
var glass := 0 # 0 lành, 1 rạn, 2 vỡ
var _skins := [] # {node, base, now: mảng mỗi bề mặt, task}
var _task := -1
var _jobs := []
var _smoke: CPUParticles3D
var _fire: CPUParticles3D
var _light: OmniLight3D
var _seed := 0.0


func setup(v: Vehicle) -> void:
	car = v
	_seed = fposmod(v.get_instance_id() * 0.61803, 100.0)
	for n: String in ["than", "cua", "cua_sau_t", "cua_sau_p", "co_lai"]:
		if v._parts.has(n) and v._parts[n] is MeshInstance3D:
			_skins.append({"node": v._parts[n], "base": [], "now": []})


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Máy còn kéo được bao nhiêu phần sức, 0 là không chạy.
func power() -> float:
	if burnt or engine <= DEAD or stalled > 0.0:
		return 0.0
	var k := clampf(remap(engine, DEAD, 650.0, 0.45, 1.0), 0.45, 1.0)
	return k * (0.45 if _wheels_gone() > 0 else 1.0)


func _wheels_gone() -> int:
	var n := 0
	for k: String in lost:
		if k.begins_with("banh"):
			n += 1
	return n


## Dòng chữ cho người lái biết xe đang thế nào.
func words() -> String:
	if burnt:
		return "XE CHÁY RỤI"
	if burning:
		return "XE CHÁY, SẮP NỔ! Bấm %s nhảy ra" % Keys.text("xe")
	if engine <= DEAD:
		return "Chết máy. Đổi xe khác, hoặc đẩy tới cây xăng để sửa"
	if stalled > 0.0:
		return "Tắt máy, đang đề lại…"
	if engine < SMOKE:
		return "Máy sắp hỏng, đem tới cây xăng sửa"
	if engine < STEAM or body < 400.0:
		return "Xe hỏng nặng"
	return "Xe móp" if body < 850.0 else ""


## Một cú đâm. `dv`: m/s bị mất đột ngột; `at`: chỗ chạm (hệ bản đồ); `n`: hướng vật cản đẩy vào xe.
func hit(dv: float, at: Vector3, n: Vector3) -> void:
	if dv <= SOFT or burnt:
		return
	var inv := car.global_transform.affine_inverse()
	var p := inv * at
	var d := (inv.basis * n).normalized()
	var h: Vector3 = car.spec.half
	var front := smoothstep(-0.1 * h.z, -0.75 * h.z, p.z) # máy nằm phía đầu xe
	var hurt := pow(dv - SOFT, 2.0) * WEAR
	body = maxf(body - hurt * 0.9, 0.0)
	var before := engine
	if not car.pedalled(): # xe đạp không có máy để hỏng, để cháy
		engine -= hurt * lerpf(0.42, 1.0, front if not car.spec.bike else 0.7)
	if before > SMOKE: # một cú đâm làm chết máy chứ không cháy ngay; đâm tiếp khi đã hỏng nặng mới cháy
		engine = maxf(engine, DEAD * 0.6)
	if dv > STALL and engine > DEAD and not car.pedalled():
		stalled = maxf(stalled, 1.3)
	if engine <= 0.0 and not burning:
		ignite()
	_dent(p, d, dv)
	_break(p, dv)
	_puffs()


func _break(p: Vector3, dv: float) -> void:
	var h: Vector3 = car.spec.half
	if dv > 7.0 and absf(p.z) > h.z * 0.6: # vỡ đèn bên bị đâm
		car.break_lamps(p, dv > 20.0)
	var want := 2 if dv > 27.0 or (dv > 14.0 and body < 450.0) else (1 if dv > 14.0 else 0)
	if want > glass:
		glass = want
		car.break_glass(glass)
		if glass == 2:
			Smash.shards(car.to_global(Vector3(0, h.y * 0.75, -h.z * 0.25)), car.planar() * 0.7, 40)
			Sounds.play("vo_kinh_%d" % randi_range(1, 2), "DongCo", 0.9, randf_range(0.9, 1.1))
	if car.spec.bike:
		return
	if car._parts.has("cua") and not lost.has("cua") and dv > 12.0 and body < 500.0 and p.x < -h.x * 0.45 and absf(p.z) < h.z * 0.6:
		drop("cua", Vector3(-1.5, 1.5, 0))
	if dv > 14.0:
		for n: String in ["banh_truoc_t", "banh_truoc_p", "banh_sau_t", "banh_sau_p"]:
			if not car._parts.has(n) or lost.has(n):
				continue
			var o: Vector3 = (car._rest[n] as Transform3D).origin
			var gap := Vector2(o.x - p.x, o.z - p.z).length()
			if gap < 1.15:
				pull = clampf(pull + signf(o.x) * 0.05 * minf(dv / 25.0, 1.5) * (1.0 if o.z < 0.0 else 0.3), -0.2, 0.2)
			if gap > 1.35:
				continue
			_wheel[n] = float(_wheel.get(n, 0.0)) + minf(pow((dv - 12.0) / 35.0, 2.0), 0.45) # một cú không bao giờ đủ làm rụng bánh
			if _wheel[n] >= 1.0 and body < 300.0 and _wheels_gone() < 2:
				drop(n, Vector3(signf(o.x) * 3.0, 2.0, 0))
				sag += Vector2(0.035 * signf(o.z), 0.045 * signf(o.x))
				break


## Bộ phận rời khỏi xe, lăn trên đường.
func drop(n: String, push: Vector3) -> void:
	lost[n] = true
	var part: Node3D = car._parts[n]
	Smash.loose_part(part, car.planar() * 0.8 + car.global_basis * push, n.begins_with("banh"))
	part.visible = false


func ignite() -> void:
	if car.pedalled():
		return
	burning = true
	fuse = FUSE
	engine = minf(engine, 0.0)
	_puffs()


func blow() -> void:
	burning = false
	burnt = true
	engine = 0.0
	body = 0.0
	_puffs()
	car.explode()


func repair() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_jobs.clear()
	engine = FULL
	body = FULL
	burning = false
	burnt = false
	stalled = 0.0
	pull = 0.0
	sag = Vector2.ZERO
	_wheel.clear()
	glass = 0
	for n: String in lost:
		(car._parts[n] as Node3D).visible = true
	lost.clear()
	for s: Dictionary in _skins:
		if not (s.base as Array).is_empty():
			for i in s.base.size():
				s.now[i][Mesh.ARRAY_VERTEX] = (s.base[i][Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
				s.now[i][Mesh.ARRAY_NORMAL] = (s.base[i][Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
			_show(s)
	_puffs()


func _process(delta: float) -> void:
	if stalled > 0.0:
		stalled -= delta
		if stalled <= 0.0 and engine > DEAD and car.rider and car.spec.start != "":
			Sounds.play(car.spec.start, "DongCo", 0.8)
	if burning:
		fuse -= delta
		if _light:
			_light.light_energy = 2.4 + sin(Time.get_ticks_msec() * 0.023) * 0.6 + randf() * 0.4
		if fuse <= 0.0:
			blow()
	elif engine < SMOKE and engine > DEAD and car.rider and absf(car.speed) > 8.0: # cố chạy khi máy đã hỏng thì hỏng thêm, như GTA
		engine = maxf(engine - 4.0 * delta, DEAD)
		if engine <= DEAD:
			_puffs()
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for s: Dictionary in _skins:
			_show(s)
	if _task < 0 and not _jobs.is_empty():
		var jobs := _jobs
		_jobs = []
		_task = WorkerThreadPool.add_task(_crumple.bind(jobs))


# ---------- móp vỏ ----------

## Lấy lưới gốc ra để nắn. Làm sẵn lúc người chơi ngồi vào xe để cú đâm đầu tiên không khựng hình.
func ready_mesh() -> void:
	for s: Dictionary in _skins:
		if not (s.base as Array).is_empty():
			continue
		var m: Mesh = (s.node as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			var b := a.duplicate()
			b[Mesh.ARRAY_VERTEX] = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			b[Mesh.ARRAY_NORMAL] = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
			s.base.append(a)
			s.now.append(b)


func _dent(p: Vector3, d: Vector3, dv: float) -> void:
	ready_mesh()
	var size := 0.75 if not car.spec.bike else 0.35
	var depth := clampf((dv - SOFT) * 0.011, 0.02, MAX_PUSH) * (1.0 if not car.spec.bike else 0.45)
	_jobs.append([p, d, depth, size * (0.8 + depth * 1.6)])


## Chạy ở luồng phụ: đẩy các đỉnh gần chỗ chạm vào trong, nhàu nát ngẫu nhiên nhưng hai đỉnh trùng chỗ luôn đi cùng nhau nên vỏ không rách.
func _crumple(jobs: Array) -> void:
	for s: Dictionary in _skins:
		var off: Vector3 = (car._rest[s.node.name] as Transform3D).origin
		for i in s.now.size():
			var v: PackedVector3Array = s.now[i][Mesh.ARRAY_VERTEX]
			var nr: PackedVector3Array = s.now[i][Mesh.ARRAY_NORMAL]
			var v0: PackedVector3Array = s.base[i][Mesh.ARRAY_VERTEX]
			for j: Array in jobs:
				var p: Vector3 = j[0] - off
				var d: Vector3 = j[1]
				var depth: float = j[2]
				var r: float = j[3]
				# Vùng lún dẹt: rộng theo mặt bị đâm, nông theo hướng đâm.
				var wide := r * 1.35
				var deep := r * 0.95
				var reach := maxf(wide, deep)
				for k in v.size():
					var o := v[k]
					var q := o - p
					if absf(q.x) > reach or absf(q.y) > reach or absf(q.z) > reach:
						continue
					var along := q.dot(d)
					var side := (q - d * along).length() / wide
					var f := 1.0 - sqrt(side * side + along * along / (deep * deep))
					if f <= 0.0:
						continue
					f = f * f * (3.0 - 2.0 * f)
					var g := v0[k] # nhiễu theo vị trí gốc
					var n1 := sin(g.x * 11.3 + _seed) * sin(g.y * 13.7 + g.z * 4.1) + 0.6 * sin(g.z * 23.0 + g.x * 9.0 + _seed)
					var n2 := sin(g.z * 12.1 + _seed * 2.0) * sin(g.x * 15.1 + g.y * 5.3)
					var n3 := sin(g.y * 17.9 + g.x * 7.7 + _seed * 3.0)
					var w := o + d * depth * f * (1.0 + 0.45 * n1) + Vector3(n2, n3 * 0.7, n1) * depth * f * 0.16
					var far := w - g
					if far.length() > MAX_PUSH:
						w = g + far.normalized() * MAX_PUSH
					v[k] = w
					nr[k] = (nr[k] + Vector3(n2, n3, n1) * minf(f * depth * 4.0, 0.75)).normalized()
			s.now[i][Mesh.ARRAY_VERTEX] = v
			s.now[i][Mesh.ARRAY_NORMAL] = nr


func _show(s: Dictionary) -> void:
	if (s.now as Array).is_empty():
		return
	var mi: MeshInstance3D = s.node
	var old := mi.mesh
	var m := ArrayMesh.new()
	for i in s.now.size():
		m.add_surface_from_arrays(old.surface_get_primitive_type(i), s.now[i])
		m.surface_set_material(i, old.surface_get_material(i))
	var worn := []
	for i in old.get_surface_count():
		worn.append(mi.get_surface_override_material(i))
	mi.mesh = m
	for i in worn.size():
		mi.set_surface_override_material(i, worn[i])


# ---------- khói, lửa ----------

func _puffs() -> void:
	var h: Vector3 = car.spec.half
	var at := Vector3(0, minf(h.y * 0.6, 1.0), -h.z * 0.72) if not car.spec.bike else Vector3(0, 0.45, 0.0)
	var smoky := burnt or burning or engine < STEAM
	if smoky and _smoke == null:
		_smoke = Smash.smoke_maker()
		_smoke.position = at
		add_child(_smoke)
	if _smoke:
		_smoke.emitting = smoky
		var black := burnt or burning or engine < SMOKE
		_smoke.color = Color(0.05, 0.05, 0.05, 0.62) if black else Color(0.92, 0.93, 0.95, 0.32)
		_smoke.scale_amount_max = 2.4 if black else 1.3
		_smoke.initial_velocity_max = 2.4 if black else 1.6
	if burning and _fire == null:
		_fire = Smash.fire_maker()
		_fire.position = at
		add_child(_fire)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.55, 0.2)
		_light.omni_range = 9.0
		_light.position = at + Vector3(0, 0.6, 0)
		add_child(_light)
	if _fire:
		_fire.emitting = burning or burnt
		_light.visible = burning
