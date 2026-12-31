class_name Smash
extends Node3D
## Đồ vật ngoài phố đổ vỡ được và các hiệu ứng va chạm: tông gãy cột đèn, hất xe đậu trang trí, mảnh kính, tia lửa, khói, vệt lốp, vụ nổ.
## Nơi khác gọi thẳng hàm static (như Sounds.play); chưa dựng Smash (phép thử không có bản đồ) thì các hàm không làm gì.
## Đồ vẽ bằng MultiMesh: khi bị tông thì ẩn đúng một cái và thả ra một vật rơi thật, sau RESET giây người chơi đi xa thì dựng lại.

const MAX_LOOSE := 26 # số vật rời cùng lúc, quá thì bỏ cái cũ nhất
const RESET := 150.0 # giây
const MARKS := 420 # số đoạn vệt lốp giữ lại
const BLAST := 9.0 # m: tầm vụ nổ

static var _one: Smash

var main: Object # main.gd (phép thử đưa vào vật thay thế có player, walking, fleet)
var _loose: Array[Node3D] = []
var _broken := [] # đồ đã đổ, chờ dựng lại
var _marks: MultiMesh
var _mark_at := 0
var _sparks: Array[CPUParticles3D] = []
var _spark_turn := 0
var _wait := 0.0
var _trails := {} # khóa bánh -> điểm cuối của vệt

static var _soft: GradientTexture2D


func _init(root: Object = null) -> void:
	main = root
	_one = self


static func on() -> bool:
	return is_instance_valid(_one) and _one.is_inside_tree()


func _ready() -> void:
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_colors = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.03, 0.03, 1.0)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.render_priority = 2
	plane.material = m
	_marks.mesh = plane
	_marks.instance_count = MARKS
	for i in MARKS:
		_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _marks
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-20000, -100, -20000), Vector3(40000, 1000, 40000))
	add_child(mmi)
	for i in 4:
		var p := _spray(26, 0.45, Color(1.0, 0.55, 0.16))
		add_child(p)
		_sparks.append(p)


# ---------- đồ vật đổ được ----------

## Đăng ký một vật: `shape` là khối va chạm tĩnh của nó. `info`: tough (m/s để đổ), mass (kg), carry (phần đà nhận), box, center, at (gốc vật),
## pics [[MultiMesh, chỉ số, vật liệu, có vẽ khi rơi], ...], light (đèn đi kèm, có thể không có).
static func breakable(shape: CollisionShape3D, info: Dictionary) -> void:
	shape.set_meta("smash", info)


## Xe chạm vào vật tĩnh: nếu là đồ đổ được và đâm đủ mạnh thì nó văng ra. Trả về khối lượng (kg) của vật, 0 nếu là tường thật.
static func strike(hit: KinematicCollision3D, vel: Vector3) -> float:
	if not on():
		return 0.0
	var s := hit.get_collider_shape() as CollisionShape3D
	if s == null or not s.has_meta("smash"):
		return 0.0
	var info: Dictionary = s.get_meta("smash")
	if vel.length() < float(info.tough):
		return 0.0
	_one._topple(s, info, vel, hit.get_position())
	return float(info.mass)


func _topple(s: CollisionShape3D, info: Dictionary, vel: Vector3, at: Vector3) -> void:
	if s.disabled:
		return
	s.disabled = true
	var box: BoxShape3D = info.box
	var b := RigidBody3D.new()
	b.mass = info.mass
	b.collision_layer = 2 # xe, người đi xuyên qua mảnh rơi; mảnh vẫn chạm đất, tường
	b.collision_mask = 1
	var pics := []
	for pic: Array in info.pics:
		var mm: MultiMesh = pic[0]
		var xf := mm.get_instance_transform(pic[1])
		pics.append([mm, pic[1], xf])
		if pic.size() > 3 and not pic[3]: # bản lưới nhìn xa: chỉ ẩn
			mm.set_instance_transform(pic[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), xf.origin))
			continue
		var one := MultiMesh.new() # một bản lẻ, giữ nguyên màu riêng của vật
		one.transform_format = MultiMesh.TRANSFORM_3D
		one.use_custom_data = mm.use_custom_data
		one.mesh = mm.mesh
		one.instance_count = 1
		one.set_instance_transform(0, Transform3D(Basis.IDENTITY, -(info.center as Vector3)))
		if mm.use_custom_data:
			one.set_instance_custom_data(0, mm.get_instance_custom_data(pic[1]))
		var show_ := MultiMeshInstance3D.new()
		show_.multimesh = one
		show_.material_override = pic[2] if pic.size() > 2 else null
		b.add_child(show_)
		mm.set_instance_transform(pic[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), xf.origin))
	if info.get("light") != null:
		(info.light as OmniLight3D).set_meta("broken", true)
		(info.light as OmniLight3D).visible = false
	var col := CollisionShape3D.new()
	col.shape = box
	b.add_child(col)
	add_child(b)
	var base: Transform3D = info.at
	b.global_transform = base.translated_local(info.center)
	b.linear_velocity = vel * float(info.get("carry", 0.7)) + Vector3.UP * minf(vel.length() * 0.12, 2.5)
	var arm := at - b.global_position
	b.angular_velocity = (arm.cross(vel) / maxf(arm.length_squared() + 1.0, 1.0)).limit_length(5.0)
	_keep(b)
	_broken.append({"shape": s, "pics": pics, "light": info.get("light"), "at": base.origin, "t": RESET})
	sparks(at, -vel.normalized() + Vector3.UP, 1.0)


func _keep(b: Node3D) -> void:
	_loose.append(b)
	while _loose.size() > MAX_LOOSE:
		var old := _loose.pop_front() as Node3D
		if is_instance_valid(old):
			old.queue_free()


## Cửa, bánh rời khỏi xe.
static func loose_part(part: Node3D, vel: Vector3, wheel: bool) -> void:
	if not on() or not part is MeshInstance3D:
		return
	var src := part as MeshInstance3D
	var b := RigidBody3D.new()
	b.mass = 18.0
	b.collision_layer = 2
	b.collision_mask = 1
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	for i in src.mesh.get_surface_count():
		mi.set_surface_override_material(i, src.get_surface_override_material(i))
	var box := src.mesh.get_aabb()
	mi.position = -box.get_center()
	b.add_child(mi)
	var col := CollisionShape3D.new()
	if wheel:
		var c := CylinderShape3D.new()
		c.radius = box.size.y * 0.5
		c.height = box.size.x
		col.shape = c
		col.rotation.z = PI * 0.5
	else:
		var c := BoxShape3D.new()
		c.size = box.size.max(Vector3.ONE * 0.08)
		col.shape = c
	b.add_child(col)
	_one.add_child(b)
	b.global_transform = Transform3D(src.global_basis.orthonormalized(), src.global_transform * box.get_center())
	b.linear_velocity = vel
	b.angular_velocity = (src.global_basis.x * -vel.length() / maxf(box.size.y * 0.5, 0.2)).limit_length(25.0) if wheel else Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	_one._keep(b)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	if main == null:
		return
	var eye := get_viewport().get_camera_3d()
	for i in range(_broken.size() - 1, -1, -1):
		var e: Dictionary = _broken[i]
		e.t -= 1.0
		if e.t > 0.0 or eye == null or eye.global_position.distance_to(e.at) < 120.0:
			continue
		(e.shape as CollisionShape3D).disabled = false
		for pic: Array in e.pics:
			(pic[0] as MultiMesh).set_instance_transform(pic[1], pic[2])
		if e.light != null:
			(e.light as OmniLight3D).remove_meta("broken")
		_broken.remove_at(i)


## Trả mọi thứ về như cũ (dùng khi thử).
func restore() -> void:
	for e: Dictionary in _broken:
		e.t = 0.0


# ---------- hạt: tia lửa, kính, khói, lửa ----------

static func puff_texture() -> GradientTexture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.width = 64
		_soft.height = 64
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(0.98, 0.5)
	return _soft


static func _card(size: float, glow: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.albedo_texture = puff_texture()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glow else BaseMaterial3D.BLEND_MODE_MIX
	q.material = m
	return q


static func _fade(from: float, to: float) -> Curve:
	var c := Curve.new()
	c.max_value = maxf(maxf(from, to), 1.0)
	c.add_point(Vector2(0, from))
	c.add_point(Vector2(1, to))
	return c


static func smoke_maker() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _card(0.75, false)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 26
	p.lifetime = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = Vector3(0.5, 0.5, 0.2)
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 1.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.scale_amount_curve = _fade(0.35, 1.0)
	p.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.15, 1.0])
	return p


static func fire_maker() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _card(0.8, true)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 30
	p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 2.5, 0)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _fade(1.0, 0.2)
	p.color_ramp = _ramp([Color(1.0, 0.85, 0.4, 0.9), Color(1.0, 0.4, 0.08, 0.7), Color(0.4, 0.05, 0.0, 0.0)], [0.0, 0.45, 1.0])
	return p


static func _ramp(cols: Array, at: Array) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray(cols)
	g.offsets = PackedFloat32Array(at)
	return g


static func _spray(n: int, life: float, col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3(0.012, 0.09, 0.012)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.8
	bit.material = m
	p.mesh = bit
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = n
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.particle_flag_align_y = true
	p.spread = 45.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 8.0
	return p


static func sparks(at: Vector3, dir: Vector3, power: float) -> void:
	if not on():
		return
	var p := _one._sparks[_one._spark_turn]
	_one._spark_turn = (_one._spark_turn + 1) % _one._sparks.size()
	p.global_position = at
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.initial_velocity_max = 4.0 + 6.0 * clampf(power, 0.0, 1.0)
	p.restart()


## Mảnh kính vụn bay theo đà xe.
static func shards(at: Vector3, vel: Vector3, n: int) -> void:
	if not on():
		return
	var p := _spray(n, 1.1, Color(0.75, 0.9, 0.92))
	var bit := PrismMesh.new()
	bit.size = Vector3(0.05, 0.05, 0.006)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.85, 0.86, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.9
	bit.material = m
	p.mesh = bit
	p.particle_flag_align_y = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = (vel + Vector3.UP * 2.0).normalized()
	p.initial_velocity_min = vel.length() * 0.4
	p.initial_velocity_max = vel.length() * 0.9 + 3.0
	p.angular_velocity_max = 600.0
	_one._burst(p, at, 1.4)


func _burst(p: CPUParticles3D, at: Vector3, life: float) -> void:
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)


static func dust(at: Vector3, power: float, col := Color(0.62, 0.56, 0.47, 0.4)) -> void:
	if not on():
		return
	var p := smoke_maker()
	p.amount = 10
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.9
	p.color = col
	p.spread = 80.0
	p.gravity = Vector3.ZERO
	p.scale_amount_max = 0.8 + power
	p.initial_velocity_max = 1.0 + power * 2.0
	_one._burst(p, at, 1.0)


# ---------- vệt lốp ----------

## Một bánh đang trượt để lại vệt từ điểm trước tới `at`. `key`: phân biệt từng bánh.
static func skid(key: String, at: Vector3, up: Vector3, width: float, dark: float) -> void:
	if not on():
		return
	var last: Vector3 = _one._trails.get(key, Vector3.INF)
	if last == Vector3.INF or last.distance_to(at) > 2.5:
		_one._trails[key] = at
		return
	var way := at - last
	if way.length() < 0.38:
		return
	_one._trails[key] = at
	var z := way.normalized()
	var x := up.cross(z).normalized()
	var b := Basis(x * width, z.cross(x), z * (way.length()))
	_one._marks.set_instance_transform(_one._mark_at, Transform3D(b, (last + at) * 0.5 + up * 0.022))
	_one._marks.set_instance_color(_one._mark_at, Color(1, 1, 1, clampf(dark, 0.0, 1.0) * 0.6))
	_one._mark_at = (_one._mark_at + 1) % MARKS


static func lift(key: String) -> void:
	if is_instance_valid(_one):
		_one._trails.erase(key)


# ---------- nổ ----------

static func explosion(at: Vector3, from: Vehicle) -> void:
	Sounds.play("no", "DongCo", 1.0)
	if not on():
		return
	_one._explode(at, from)


func _explode(at: Vector3, from: Vehicle) -> void:
	var ball := fire_maker()
	ball.amount = 60
	ball.lifetime = 0.9
	ball.one_shot = true
	ball.explosiveness = 0.92
	ball.spread = 180.0
	ball.initial_velocity_min = 2.0
	ball.initial_velocity_max = 9.0
	ball.damping_min = 5.0
	ball.damping_max = 8.0
	ball.scale_amount_min = 2.0
	ball.scale_amount_max = 4.5
	ball.scale_amount_curve = _fade(0.5, 1.0)
	_burst(ball, at + Vector3.UP * 0.8, 1.2)
	var cloud := smoke_maker()
	cloud.amount = 40
	cloud.lifetime = 4.0
	cloud.one_shot = true
	cloud.explosiveness = 0.9
	cloud.emission_sphere_radius = 1.4
	cloud.damping_min = 1.5
	cloud.damping_max = 3.0
	cloud.scale_amount_curve = _fade(0.6, 1.3)
	cloud.spread = 70.0
	cloud.color = Color(0.06, 0.055, 0.05, 0.7)
	cloud.initial_velocity_max = 6.0
	cloud.scale_amount_min = 2.0
	cloud.scale_amount_max = 4.5
	_burst(cloud, at + Vector3.UP * 1.2, 4.5)
	sparks(at + Vector3.UP, Vector3.UP, 1.0)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.7, 0.35)
	flash.light_energy = 14.0
	flash.omni_range = 26.0
	add_child(flash)
	flash.global_position = at + Vector3.UP * 1.5
	var t := flash.create_tween()
	t.tween_property(flash, "light_energy", 0.0, 0.55)
	t.tween_callback(flash.queue_free)
	if main == null:
		return
	var p: Player = main.player
	var away := p.global_position + Vector3.UP * 0.8 - at
	p.shake(1.6 * clampf(1.0 - away.length() / 60.0, 0.0, 1.0))
	if main.walking and p.riding == null and away.length() < BLAST:
		var k := 1.0 - away.length() / BLAST
		if p.vitals:
			p.vitals.hurt(130.0 * k)
		p.fall_down(p.velocity + (away.normalized() + Vector3.UP * 0.6) * (4.0 + 9.0 * k), null)
	if main.fleet:
		for v: Vehicle in main.fleet.cars + main.fleet.extra:
			if v == from:
				continue
			var gap := v.global_position + Vector3.UP * 0.6 - at
			if gap.length() < BLAST:
				var k := 1.0 - gap.length() / BLAST
				v.blasted(gap.normalized(), k)
