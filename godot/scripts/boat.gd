class_name Boat
extends CharacterBody3D
## Thuyền người chơi lái: đậu ở phao bến Bèo, X lên/rời thuyền, W/S ga tới/lùi, A/D bẻ lái, Shift ga mạnh.
## Vỏ là một khối lồi va chạm với bờ, cầu tàu, bè, đảo (lớp 1). Rời thuyền được ở mọi mặt phẳng thấp gần mạn: phao, cầu tàu, bè cá, bãi cát.
## Mặt nước dùng chung tấm "Sea" cao -0,25 m, ra khỏi lưới địa hình thuyền vẫn chạy. Tốc độ, độ nghiêng: ESTIMATED, chỉnh cho dễ lái.
## Bến ghé và tuyến ngoài vịnh đọc từ data/lan_ha.json nếu có ("landings": [{"name", "game": [x, bắc]}]).

const LEVEL := -0.25
const REACH := 5.0 # m: đứng cách mạn chừng này thì lên được thuyền
const KINDS := {
	"mui_xanh": {"name": "thuyền mui bạt", "go": 7.5, "rush": 11.0, "back": 2.5, "push": 0.55, "turn": 0.50, "slip": 1.6, "lift": 0.012, "wake": 1.5, "cam": 13.0},
	"ca_no": {"name": "ca nô", "go": 14.0, "rush": 21.0, "back": 3.0, "push": 0.75, "turn": 0.72, "slip": 1.9, "lift": 0.075, "wake": 1.25, "cam": 11.0},
}

var key := "mui_xanh"
var terrain: IslandTerrain
var rider: Player
var remote := false # người chơi khác đang lái (scripts/net/boats.gd)
var speed := 0.0 # m/s dọc thân
var home := Transform3D.IDENTITY
var foam: Texture2D
var landings: Array = [] # [tên, Vector2 Godot]
var said := "" # lời nhắn cho HUD
var bumps := 0
var _k := {}
var _half := Vector2(5.5, 1.4) # nửa dài, nửa rộng
var _hull: Node3D # phần nhìn thấy, lắc theo sóng và khi cua
var _rudder := 0.0
var _drift := Vector3.ZERO
var _said_until := 0.0
var _track: Array = [] # [vị trí, hướng ngang, tốc độ, tuổi]
var _wake: MeshInstance3D
var _bow: MeshInstance3D
var _old_cam := 6.0
var _clock := 0.0


func launch(yard: BoatModels, which: String, at: Transform3D, noise: Texture2D) -> void:
	key = which
	_k = KINDS[which]
	home = at
	transform = at
	foam = noise
	var st: Dictionary = BoatModels.STYLES[which]
	_half = Vector2(float(st.L) * 0.5, float(st.L) * (0.135 if st.kind == "cano" else 0.075) + (0.1 if st.kind == "cano" else 0.56))
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = deg_to_rad(8.0)
	_hull = yard.boat(which, true)
	add_child(_hull)
	var pts := PackedVector3Array()
	for y: float in [-0.35, 1.0]:
		for e: Array in [[-1.0, 0.82], [-0.7, 1.0], [0.42, 0.95], [0.72, 0.62], [1.02, 0.06]]:
			for s: float in [-1.0, 1.0]:
				pts.append(Vector3(float(e[0]) * _half.x, y, s * float(e[1]) * _half.y * (0.86 if y < 0.0 else 1.0)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/wake.gdshader")
	mat.set_shader_parameter("foam_noise", noise)
	mat.render_priority = 1
	_wake = MeshInstance3D.new()
	_wake.top_level = true
	_wake.mesh = ArrayMesh.new()
	_wake.material_override = mat
	_wake.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 10, 800))
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wake)
	_bow = MeshInstance3D.new()
	_bow.mesh = ArrayMesh.new()
	_bow.material_override = mat
	_bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bow)
	set_physics_process(true)


static func read_landings() -> Array:
	var out := []
	if FileAccess.file_exists("res://data/lan_ha.json"):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/lan_ha.json"))
		if d is Dictionary:
			for l: Dictionary in d.get("landings", []):
				out.append([str(l.get("name", "")), Vector2(l.game[0], -float(l.game[1]))])
	return out


func wake_material() -> ShaderMaterial:
	return _wake.material_override


func forward() -> Vector3:
	return global_basis.x


## Phím X: đang lái thì rời thuyền, đứng gần thì lên thuyền. `jump`: nhảy xuống nước khi không có chỗ đặt chân.
static func toggle(player: Player, fleet: Array, jump := false) -> void:
	if player.riding:
		(player.riding as Boat).leave(jump)
		return
	var b := nearest(player, fleet)
	if b:
		b.board(player)


## Thuyền trống gần người chơi nhất trong tầm bước, null nếu không có.
static func nearest(player: Player, fleet: Array) -> Boat:
	var best: Boat = null
	var far := REACH
	for b: Boat in fleet:
		if b.rider:
			continue
		var q := b.to_local(player.global_position)
		var gap := Vector2(maxf(absf(q.x) - b._half.x, 0.0), maxf(absf(q.z) - b._half.y, 0.0)).length()
		if gap < far and absf(q.y) < 3.0:
			far = gap
			best = b
	return best


func board(p: Player) -> void:
	rider = p
	p.riding = self
	add_collision_exception_with(p)
	p.velocity = Vector3.ZERO
	_old_cam = p.cam_distance
	p.cam_distance = _k.cam
	p.yaw = _yaw_of(forward())
	p.pitch = -0.24
	_seat()
	say("Đã lên %s. %s/%s ga, %s/%s lái, %s ga mạnh, %s rời thuyền" % [_k.name, Keys.text("move_forward"), Keys.text("move_back"), Keys.text("move_left"), Keys.text("move_right"), Keys.text("chay_nhanh"), Keys.text("thuyen")], 6.0)


## Thả người lái ra ngay tại chỗ (khi bay tự do hoặc dịch chuyển nhanh).
func release() -> void:
	if rider:
		rider.riding = null
		remove_collision_exception_with(rider)
		rider.cam_distance = _old_cam
		rider = null


func leave(jump := false) -> void:
	var spot := landing_spot()
	if spot == Vector3.INF:
		if not jump:
			say("Chưa có chỗ bước lên. Lại gần cầu tàu, bè hoặc bãi cát hơn, hay %s+%s để nhảy xuống nước" % [Keys.text("chay_nhanh"), Keys.text("thuyen")], 4.0)
			return
		spot = global_position + global_basis.z * (_half.y + 1.2)
		spot.y = LEVEL - 0.9
	var p := rider
	release()
	p.global_position = spot + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.snap_camera()


## Chỗ bước lên gần nhất quanh mạn: mặt phẳng cao từ sát nước tới 1,6 m, đủ chỗ cho người đứng.
func landing_spot() -> Vector3:
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = [get_rid()]
	if rider:
		skip.append(rider.get_rid())
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.7
	for ring: float in [0.7, 1.4, 2.2, 3.2, 4.4, 5.6]:
		var best := Vector3.INF
		var score := INF
		for k in 28:
			var side := -1.0 if k % 2 else 1.0
			var x := lerpf(-_half.x, _half.x, float(k / 2) / 13.0)
			var p := to_global(Vector3(x, 0, side * (_half.y + ring)))
			if k / 2 == 13: # trước mũi, sau lái
				p = to_global(Vector3(side * (_half.x + ring), 0, 0))
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 3.6, p.z), Vector3(p.x, LEVEL - 0.4, p.z), 1, skip)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or hit.collider is Boat or (hit.normal as Vector3).y < 0.78 or hit.position.y > 1.75 or hit.position.y < LEVEL - 0.35:
				continue
			var o := PhysicsShapeQueryParameters3D.new()
			o.shape = body
			o.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.95)
			o.exclude = skip
			if not space.intersect_shape(o, 1).is_empty():
				continue
			var s := absf(float(k / 2) / 13.0 - 0.6) + absf(hit.position.y - 0.4) * 0.3
			if s < score:
				score = s
				best = hit.position
		if best != Vector3.INF:
			return best
	return Vector3.INF


func say(text: String, seconds: float) -> void:
	said = text
	_said_until = _clock + seconds


## Dòng HUD khi đang lái.
func status() -> String:
	var d := forward()
	const WINDS := ["Đông", "Đông Bắc", "Bắc", "Tây Bắc", "Tây", "Tây Nam", "Nam", "Đông Nam"]
	var head: String = WINDS[posmod(roundi(atan2(-d.z, d.x) / (PI / 4.0)), 8)]
	var text := "LÁI THUYỀN (%s)  %.0f km/h, hướng %s   %s/%s: ga  %s/%s: lái  %s: ga mạnh  %s: rời thuyền" % [_k.name, absf(speed) * 3.6, head, Keys.text("move_forward"), Keys.text("move_back"), Keys.text("move_left"), Keys.text("move_right"), Keys.text("chay_nhanh"), Keys.text("thuyen")]
	var near := ""
	var far := INF
	for l: Array in landings:
		var g: Vector2 = l[1] - Vector2(global_position.x, global_position.z)
		if g.length() < far:
			far = g.length()
			near = "\nBến ghé gần nhất: %s, %.0f m về phía %s" % [l[0], far, WINDS[posmod(roundi(atan2(-g.y, g.x) / (PI / 4.0)), 8)]]
	return text + near + ("\n" + said if _clock < _said_until else "")


static func _yaw_of(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func _seat() -> void:
	var seat: Vector3 = BoatModels.HELM[key]
	rider.global_position = _hull.to_global(seat)
	rider._body.rotation = Vector3(0, _yaw_of(forward()), 0)
	rider._play("dung", 0.3)
	rider._body.position.y = 0.0
	rider._body.visible = true


func _physics_process(delta: float) -> void:
	_clock += delta
	if remote:
		_sway(delta, 1.0 if speed > 1.0 else 0.0, -_rudder * float(_k.turn) * clampf(absf(speed) / 3.5, 0.0, 1.0))
		_foam(delta)
		return
	var gas := 0.0
	var helm := 0.0
	if rider and not rider.busy:
		gas = Input.get_axis("move_back", "move_forward")
		helm = Input.get_axis("move_left", "move_right")
	drive(delta, gas, helm, rider != null and not rider.busy and Input.is_action_pressed("chay_nhanh"))


## Một bước lái: `gas`, `helm` từ -1 tới 1 (helm dương: rẽ phải).
func drive(delta: float, gas: float, helm: float, rush := false) -> void:
	var want := 0.0
	if gas > 0.0:
		want = gas * (float(_k.rush) if rush else float(_k.go))
	elif gas < 0.0:
		want = gas * float(_k.back)
	speed = lerpf(speed, want, 1.0 - exp(-delta * (float(_k.push) if absf(want) > absf(speed) else (1.2 if gas != 0.0 and signf(want) != signf(speed) else 0.42))))
	if absf(speed) < 0.03 and gas == 0.0:
		speed = 0.0
	_rudder = move_toward(_rudder, helm, delta * 2.6)
	var bite := clampf(absf(speed) / 3.5, 0.0, 1.0) * (1.0 - 0.35 * clampf(absf(speed) / float(_k.rush), 0.0, 1.0))
	var spin := -_rudder * float(_k.turn) * maxf(bite, 0.28 * absf(gas)) * (1.0 if speed > -0.2 else -1.0)
	var idle := speed == 0.0 and absf(spin) < 0.0001 and _drift.length() < 0.02
	if not idle:
		_turn(spin * delta)
		var f := forward()
		_drift = _drift.lerp(Vector3.ZERO, 1.0 - exp(-delta * float(_k.slip)))
		velocity = f * speed + _drift
		velocity.y = 0.0
		var before := global_position
		move_and_slide()
		global_position.y = LEVEL
		if get_slide_collision_count() > 0:
			var n := get_slide_collision(0).get_normal()
			n.y = 0.0
			var hit := -velocity.normalized().dot(n.normalized()) if n.length() > 0.05 else 0.0
			var moved := (global_position - before).dot(f) / maxf(delta, 0.0001)
			if absf(speed) > 1.5 and hit > 0.5:
				bumps += 1
				say("Va chạm! Lùi lại (%s) rồi bẻ lái" % Keys.text("move_back"), 2.0)
				_drift = n.normalized() * minf(absf(speed) * 0.35, 2.0)
			speed = clampf(moved, minf(speed, 0.0), maxf(speed, 0.0))
		if _aground():
			global_position = before
			_drift = -f * signf(speed) * 0.6
			speed = 0.0
			say("Mắc cạn: chỗ này nước nông. Lùi ra (%s)" % Keys.text("move_back"), 2.0)
		_drift += global_basis.z * spin * speed * delta * 0.5 # văng nhẹ khi cua
		if rider:
			rider.yaw += spin * delta
			rider._smooth_yaw += spin * delta
	_sway(delta, gas, spin)
	_foam(delta)
	if rider:
		_seat()


## Quay thân; vướng thì trả lại hướng cũ.
func _turn(a: float) -> void:
	if a == 0.0:
		return
	var was := global_transform
	global_basis = global_basis.rotated(Vector3.UP, a)
	if test_move(global_transform, Vector3.ZERO):
		var hit := KinematicCollision3D.new()
		if test_move(was, Vector3.ZERO): # đã kẹt từ trước: cứ cho quay để thoát ra
			return
		global_transform = was


## Đáy dưới thân nông hơn 0,5 m (chỉ xét nơi có địa hình).
func _aground() -> bool:
	if terrain == null:
		return false
	for e: Vector2 in [Vector2(0.95, 0), Vector2(0.4, 0.8), Vector2(0.4, -0.8), Vector2(-0.9, 0.7), Vector2(-0.9, -0.7)]:
		var p := to_global(Vector3(e.x * _half.x, 0, e.y * _half.y))
		if terrain.height_at(p.x, p.z) > LEVEL - 0.5:
			return true
	return false


## Độ cao sóng dài tại điểm (cùng công thức với water.gdshader, lệch pha không đáng kể).
func _swell(p: Vector3) -> float:
	const DIRS := [Vector2(0.80, 0.60), Vector2(0.28, 0.96), Vector2(-0.55, 0.83), Vector2(0.98, -0.20)]
	const LENS := [23.0, 13.0, 8.5, 17.0]
	const AMPS := [0.42, 0.24, 0.13, 0.21]
	var t := Time.get_ticks_msec() / 1000.0
	var y := 0.0
	for i in 4:
		var w := TAU / float(LENS[i])
		y += float(AMPS[i]) * sin((DIRS[i] as Vector2).dot(Vector2(p.x, p.z)) * w + t * sqrt(9.8 * w) * 0.8)
	return y * 0.16


func _sway(delta: float, gas: float, spin: float) -> void:
	var fore := _swell(to_global(Vector3(_half.x * 0.7, 0, 0)))
	var aft := _swell(to_global(Vector3(-_half.x * 0.7, 0, 0)))
	var port := _swell(to_global(Vector3(0, 0, -_half.y)))
	var star := _swell(to_global(Vector3(0, 0, _half.y)))
	var fast := clampf(absf(speed) / float(_k.rush), 0.0, 1.0)
	var pitch := atan2(fore - aft, _half.x * 1.4) * 0.8 + float(_k.lift) * smoothstep(0.15, 0.6, fast) * (1.0 + 0.4 * gas) + 0.010 * fast * sin(_clock * 7.3)
	var roll := atan2(star - port, _half.y * 2.0) * 0.45 + clampf(spin * speed * 0.022, -0.16, 0.16)
	var k := 1.0 - exp(-delta * 3.2)
	_hull.rotation.z = lerpf(_hull.rotation.z, pitch, k)
	_hull.rotation.x = lerpf(_hull.rotation.x, -roll, k)
	_hull.position.y = lerpf(_hull.position.y, (fore + aft) * 0.35 + float(_k.lift) * 1.6 * smoothstep(0.3, 0.8, fast), k)


# ---------- vệt nước ----------

func _foam(delta: float) -> void:
	const LIFE := 7.0
	for q in _track:
		q[3] += delta
	while not _track.is_empty() and float(_track[0][3]) > LIFE:
		_track.pop_front()
	var at := global_position - forward() * (_half.x * 0.86)
	at.y = LEVEL + 0.05
	if absf(speed) > 0.8 and (_track.is_empty() or at.distance_to(_track[-1][0]) > 0.35 + absf(speed) * 0.05):
		_track.append([at, global_basis.z, absf(speed), 0.0])
	var mesh: ArrayMesh = _wake.mesh
	mesh.clear_surfaces()
	_wake.global_transform = Transform3D(Basis.IDENTITY, global_position)
	if _track.size() > 1:
		var v := PackedVector3Array()
		var u := PackedVector2Array()
		var c := PackedColorArray()
		var ids := PackedInt32Array()
		var list := _track.duplicate()
		if absf(speed) > 0.8:
			list.append([at, global_basis.z, absf(speed), 0.0])
		for i in list.size():
			var q: Array = list[i]
			var age := float(q[3])
			var half := float(_k.wake) * (0.75 + 0.34 * age * clampf(float(q[2]) / 6.0, 0.4, 1.6))
			var a := clampf(float(q[2]) / 7.0, 0.0, 1.0) * pow(1.0 - age / LIFE, 1.4) * (1.0 if i < list.size() - 1 else 0.8)
			for s: float in [-1.0, 0.0, 1.0]:
				v.append(q[0] + q[1] * half * s - global_position)
				u.append(Vector2(s, age))
				c.append(Color(1, 1, 1, a))
			if i > 0:
				var b := i * 3
				ids.append_array([b - 3, b - 2, b, b, b - 2, b + 1, b - 2, b - 1, b + 1, b + 1, b - 1, b + 2])
		_strip(mesh, v, u, c, ids)
	# bọt rẽ hai bên mũi
	var bow: ArrayMesh = _bow.mesh
	bow.clear_surfaces()
	var f := clampf((speed - 1.2) / 6.0, 0.0, 1.0)
	if f > 0.02:
		var v := PackedVector3Array()
		var u := PackedVector2Array()
		var c := PackedColorArray()
		var ids := PackedInt32Array()
		for s: float in [-1.0, 1.0]:
			var o := v.size()
			for e: Array in [[0.88, 0.16, 0.0, 0.0], [0.70, 0.55, 0.25, 0.9], [0.42, 0.98, 0.5, 1.0], [-0.2, 1.06, 0.8, 0.8], [-0.95, 1.0, 1.0, 0.5], [-1.5, 0.95, 1.25, 0.0]]: # [dọc, ngang, độ xòe, độ đậm]
				var x := float(e[0]) * _half.x
				var z0 := float(e[1]) * _half.y - 0.12
				var wide := lerpf(0.25, 1.5, float(e[2])) * (0.4 + 0.6 * f)
				v.append(Vector3(x, 0.06, s * z0))
				v.append(Vector3(x - 0.3, 0.05, s * (z0 + wide)))
				u.append(Vector2(0.0, x))
				u.append(Vector2(1.0, x))
				c.append(Color(1, 1, 1, f * float(e[3])))
				c.append(Color(1, 1, 1, f * float(e[3])))
			for i in 5:
				var b := o + i * 2
				ids.append_array([b, b + 1, b + 2, b + 2, b + 1, b + 3])
		_strip(bow, v, u, c, ids)


func _strip(mesh: ArrayMesh, v: PackedVector3Array, u: PackedVector2Array, c: PackedColorArray, ids: PackedInt32Array) -> void:
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = u
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = ids
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
