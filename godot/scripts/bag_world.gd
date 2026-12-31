class_name BagWorld
extends Node3D
## Balo ngoài thế giới (người chơi muốn không đeo balo trên lưng): nón đội đầu, đồ cầm tay, ăn uống, đồ bỏ dưới đất, quầy phát đồ, ống nhòm.

const REACH := 2.0 # m: với tới đồ dưới đất
const STAND_REACH := 2.6
const MAX_DROPS := 60
## Quầy phát đồ miễn phí (chưa có tiền trong game). at: tọa độ Godot, turn: độ. Vị trí quầy là trang trí, đặt cạnh lối đi có thật trong map.
const STANDS := [
	{"id": "cho", "name": "quầy chợ Cát Bà", "sign": "CHỢ CÁT BÀ", "at": Vector3(-48.1, 5.8, -12.92), "turn": 135.0, "items": ["banh_mi_cay", "chuoi", "cam", "khoai_lang", "mat_ong", "nuoc_suoi"]},
	{"id": "cho_cong", "name": "quầy trước cổng chợ", "sign": "ĐỒ ĂN · NƯỚC", "at": Vector3(-74.0, 5.68, -10.0), "turn": 315.0, "items": ["banh_mi_cay", "khoai_lang", "nuoc_suoi", "dua", "non_la"]},
	{"id": "xang25", "name": "cây xăng Hà Sen", "sign": "ĐỒ ĐI ĐƯỜNG", "at": Vector3(-135.53, 25.52, -504.3), "turn": 0.0, "items": ["nuoc_suoi", "sua", "ca_hop", "bang_gac", "den_pin"]},
	{"id": "xang69", "name": "cây xăng Hùng Sơn", "sign": "ĐỒ ĐI ĐƯỜNG", "at": Vector3(-1665.56, 5.32, -1222.0), "turn": 32.3, "items": ["nuoc_suoi", "sua", "ca_hop", "bang_gac", "den_pin"]},
	{"id": "benh_vien", "name": "quầy thuốc bệnh viện", "sign": "QUẦY THUỐC", "at": Vector3(-487.53, 10.9, -859.3), "turn": 0.0, "items": ["hop_y_te", "bang_gac", "nuoc_suoi", "sua"]},
	{"id": "ben_beo", "name": "nhà chờ Bến Bèo", "sign": "ĐỒ ĐI BIỂN", "at": Vector3(1126.91, 2.86, -501.77), "turn": 150.7, "items": ["nuoc_suoi", "banh_mi_cay", "dua", "mu_vai", "ong_nhom"]},
	{"id": "cai_vieng", "name": "nhà chờ Cái Viềng", "sign": "ĐỒ ĐI ĐƯỜNG", "at": Vector3(-14036.15, 3.15, -9859.77), "turn": 135.0, "items": ["nuoc_suoi", "banh_mi_cay", "ca_hop", "ban_do", "mu_vai"]},
	{"id": "vuon", "name": "Vườn quốc gia", "sign": "ĐỒ ĐI RỪNG", "at": Vector3(-6038.4, 32.608, -7355.6), "turn": 0.0, "items": ["nuoc_suoi", "ca_hop", "bang_gac", "den_pin", "ong_nhom", "ban_do"]},
	{"id": "tung_thu", "name": "chòi Tùng Thu", "sign": "NƯỚC DỪA", "at": Vector3(-792.31, 3.257, -369.44), "turn": 90.0, "items": ["dua", "nuoc_suoi", "chuoi", "mu_vai", "non_la"]},
	{"id": "cat_co_3", "name": "bãi Cát Cò 3", "sign": "NƯỚC DỪA", "at": Vector3(254.11, 2.9, 1314.89), "turn": 0.0, "items": ["dua", "nuoc_suoi", "chuoi", "mu_vai", "non_la"]},
	{"id": "gia_luan", "name": "bến Gia Luận", "sign": "CAM GIA LUẬN", "at": Vector3(-6919.08, 2.12, -14392.38), "turn": 0.0, "items": ["cam", "mat_ong", "nuoc_suoi", "banh_mi_cay"]},
	{"id": "dao_khi", "name": "Đảo Khỉ", "sign": "NƯỚC DỪA", "at": Vector3(3212.95, 2.85, -242.05), "turn": 45.0, "items": ["dua", "nuoc_suoi", "chuoi", "ong_nhom", "mu_vai"]},
]

var bag: Bag
var counters: Array = [] # quầy có sẵn trong nhà dựng riêng (quán nước ở Hà Sen): cùng dạng với STANDS, không dựng bàn gỗ
var player: Player
var vitals: Vitals
var terrain: IslandTerrain
var hud: GameHud
var panel: BagPanel
var phone_up := false # tay phải đang cầm điện thoại (scripts/phone.gd)
var hands_busy := false # tay đang cầm vòi xăng (scripts/refuel.gd)
var looking := false # đang nhìn qua ống nhòm
var _sk: Skeleton3D
var _arm: ArmPose
var _hand: BoneAttachment3D
var _hat: Node3D
var _hat_id := ""
var _tool: Node3D
var _tool_id := ""
var _bite: Node3D # món đang đưa lên miệng
var _bite_left := 0.0
var _drops: Array[Node3D] = []
var _scope: Camera3D
var _mask: CanvasLayer
var _light: SpotLight3D


func setup(p: Player, v: Vitals, t: IslandTerrain, h: GameHud) -> void:
	player = p
	vitals = v
	terrain = t
	hud = h
	bag = Bag.new()
	bag.name = "Bag"
	add_child(bag)


func start(keep: bool) -> void:
	if not keep:
		bag.path = ""
	if not bag.restore():
		bag.fill_start()
	_sk = player.find_children("*", "Skeleton3D", true, false)[0]
	_arm = ArmPose.new()
	_sk.add_child(_arm)
	_hand = _on_bone("hand_r")
	for i in bag.drops.size():
		_show_drop(bag.drops[i])
	for s: Dictionary in STANDS:
		add_child(BagStand.make(s))
	panel = BagPanel.new()
	panel.world = self
	panel.visible = false
	hud.add_panel(panel)
	bag.changed.connect(_dress)
	_dress()


# ---------- trên người ----------
func _on_bone(bone: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	_sk.add_child(b)
	b.bone_name = bone
	return b


## Gắn vật vào xương sao cho ở tư thế gốc nó nằm đúng `at` trong hệ khung xương.
func _fit(b: BoneAttachment3D, n: Node3D, at: Transform3D) -> void:
	n.transform = _sk.get_bone_global_rest(_sk.find_bone(b.bone_name)).affine_inverse() * at
	b.add_child(n)


const HATS := {"non_la": [Vector3(0.0, 1.665, 0.035), -4.0, 0.98], "mu_vai": [Vector3(0.0, 1.672, 0.045), -4.0, 1.06]} # chỗ đặt, độ ngửa, cỡ
const MOUTH := Vector3(0.0, 1.545, 0.165)


var _hair: MeshInstance3D
var _hair_full: Mesh
var _hair_flat: ArrayMesh


## Tóc bị nón, mũ ép xuống: hạ phần tóc trên trán để không đâm xuyên qua vành và chóp mũ.
func _flatten_hair() -> void:
	if _hair == null:
		_hair = _sk.find_child("toc", true, false)
		_hair_full = _hair.mesh
		_hair_flat = ArrayMesh.new()
		for i in _hair_full.get_surface_count():
			var a := _hair_full.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for k in v.size():
				var up := v[k].y - 1.665
				if up > 0.0:
					var pull := 1.0 - 0.16 * smoothstep(0.0, 0.04, up)
					v[k] = Vector3(v[k].x * pull, 1.665 + up * 0.45, 0.047 + (v[k].z - 0.047) * pull)
			a[Mesh.ARRAY_VERTEX] = v
			_hair_flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _hair_full.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			_hair_flat.surface_set_material(i, _hair_full.surface_get_material(i))
	_hair.mesh = _hair_flat


func _dress() -> void:
	if bag.worn != _hat_id:
		if _hat:
			_hat.get_parent().queue_free()
			_hat = null
		_hat_id = bag.worn
		if _hair:
			_hair.mesh = _hair_full
		if _hat_id != "":
			var h: Array = HATS[_hat_id]
			_hat = Items.model(_hat_id)
			_flatten_hair()
			_fit(_on_bone("head"), _hat, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(h[1])).scaled(Vector3.ONE * float(h[2])), h[0]))
	if bag.held != _tool_id:
		if _tool:
			_tool.queue_free()
			_tool = null
			_light = null
		_tool_id = bag.held
		if _tool_id == "den_pin":
			_tool = Node3D.new()
			var m := Items.model("den_pin")
			m.rotation.y = PI # mô hình chiếu về +Z, người nhìn về -Z
			_tool.add_child(m)
			_light = SpotLight3D.new()
			_light.position.z = -0.14
			_light.spot_range = 45.0
			_light.spot_angle = 26.0
			_light.spot_angle_attenuation = 0.7
			_light.spot_attenuation = 0.8
			_light.light_energy = 9.0
			_light.light_color = Color(1.0, 0.95, 0.84)
			_light.shadow_enabled = false # máy yếu: đổ bóng của đèn pin tốn hơn cả phần còn lại
			_tool.add_child(_light)
			_tool.top_level = true
			add_child(_tool)


func _process(delta: float) -> void:
	if _sk == null or player == null:
		return
	if looking:
		_follow_scope(delta)
	var on := player.visible and player.is_physics_processing()
	_bite_left -= delta
	if _bite and _bite_left <= 0.0:
		_bite.queue_free()
		_bite = null
	var can := on and not player.swimming and not phone_up and not hands_busy
	var want := 0.0
	if _bite and can:
		# Đưa lên miệng, nhích ra vào hai lần rồi hạ xuống.
		want = 1.0 if _bite_left > 0.35 else 0.0
		_arm.target = _mouth(Vector3(-0.105, -0.085, 0.065 + 0.03 * sin(_bite_left * 7.0)))
	elif _tool and can:
		want = 1.0
		_arm.target = Vector3(-0.235, 1.12, 0.30)
	_arm.weight = move_toward(_arm.weight, want, delta * 4.5)
	if _bite:
		_bite.visible = on and player._body.visible
		_hold_bite()
	if _tool:
		_tool.visible = can and _bite == null and player._body.visible
		var yaw_ := Basis(Vector3.UP, player._body.global_rotation.y)
		var grip := _hand.global_position + yaw_ * Vector3(0.0, -0.02, -0.07)
		var aim := clampf(player._smooth_pitch * 0.6 + 0.02, -0.7, 0.4)
		_tool.global_transform = Transform3D(yaw_ * Basis(Vector3.RIGHT, aim), grip)
		if _light:
			_light.visible = can


## Điểm quanh miệng, trong hệ khung xương, theo đầu đang cử động.
func _mouth(off: Vector3) -> Vector3:
	var b := _sk.find_bone("head")
	return _sk.get_bone_global_pose(b) * _sk.get_bone_global_rest(b).affine_inverse() * (MOUTH + off)


## Đặt món đang ăn uống giữa lòng bàn tay và miệng; chai thì nghiêng miệng chai vào môi.
func _hold_bite() -> void:
	var palm := (_sk.get_bone_global_pose(_hand.bone_idx).origin + _sk.get_bone_global_pose(_sk.find_bone("middle_01_r")).origin) * 0.5
	var lips := _mouth(Vector3.ZERO)
	var tall: float = {"nuoc_suoi": 0.2225, "mat_ong": 0.15, "sua": 0.2, "dua": 0.17}.get(_bite.get_meta("id"), 0.0)
	var near := clampf((_arm.weight - 0.5) * 2.0, 0.0, 1.0)
	var t: Transform3D
	if tall > 0.0:
		var up := Vector3(0, 1, 0.12).lerp(Vector3(0.0, 0.22, -1.0), near).normalized()
		var right := up.cross(Vector3(0, 0.6, 0.5)).normalized()
		var b := Basis(right, up, right.cross(up)).orthonormalized()
		t = Transform3D(b, (palm - up * tall * 0.45).lerp(lips - up * tall * 0.97, near))
	else:
		t = Transform3D(Basis(Vector3.UP, 1.2), (palm + Vector3(0.0, 0.0, 0.03)).lerp(lips + Vector3(-0.02, -0.035, 0.055), near))
	_bite.global_transform = _sk.global_transform * t


func _show_bite(id: String) -> void:
	if _bite:
		_bite.queue_free()
	_bite = Node3D.new()
	var m := Items.model(id)
	var big: float = {"chuoi": 0.55, "cam": 0.6, "banh_mi_cay": 0.8}.get(id, 1.0)
	m.scale = Vector3.ONE * big
	_bite.add_child(m)
	_bite.set_meta("id", id)
	add_child(_bite)
	_hold_bite()
	_bite_left = 1.9


# ---------- dùng đồ ----------
## Phím ăn, uống: lấy món đầu tiên cùng loại trong balo.
func quick(kind: String) -> void:
	var i := bag.find(kind)
	if i < 0:
		hud.say("Balo hết đồ ăn. Ra chợ hoặc quầy phát đồ để lấy thêm." if kind == "an" else "Balo hết nước. Ra chợ hoặc quầy phát đồ để lấy thêm.", 4.0)
		return
	use(i)


func use(slot: int) -> bool:
	var s: Variant = bag.slots[slot]
	if s == null:
		return false
	var id: String = s.id
	var it: Dictionary = Items.LIST[id]
	match it.kind:
		"an", "uong", "thuoc":
			var no := vitals.take(it)
			if no != "":
				hud.say(no, 2.5)
				return false
			if player.visible:
				_show_bite(id)
			Sounds.play("uong" if it.kind == "uong" else ("an" if it.kind == "an" else "ui_bam"))
			bag.remove(slot, 1)
			hud.say("%s %s" % ["Đã dùng" if it.kind == "thuoc" else ("Đã uống" if it.kind == "uong" else "Đã ăn"), it.name.to_lower()], 2.0)
		"cam_tay":
			bag.held = "" if bag.held == id else id
			bag._touch()
		"doi":
			bag.worn = "" if bag.worn == id else id
			bag._touch()
		"mo":
			hud.close_modal()
			if id == "ong_nhom":
				look(true)
			elif get_parent().has_method("toggle_map"):
				get_parent().call("toggle_map")
	return true


# ---------- đồ dưới đất ----------
func drop(slot: int, n: int) -> bool:
	var s: Variant = bag.slots[slot]
	if s == null:
		return false
	if player.riding != null or player.swimming or not player.is_on_floor():
		hud.say("Đứng trên đất mới bỏ đồ xuống được.", 2.5)
		return false
	n = mini(n, s.n)
	var turn := randf() * TAU
	var spot := _free_spot()
	if spot == Vector3.INF:
		hud.say("Chỗ này chật quá, không đặt đồ xuống được.", 2.5)
		return false
	var d := {"id": s.id, "n": n, "at": [spot.x, spot.y, spot.z], "turn": turn}
	bag.drops.append(d)
	_show_drop(d)
	if bag.drops.size() > MAX_DROPS:
		bag.drops.pop_front()
		_drops.pop_front().queue_free()
	bag.remove(slot, n)
	return true


## Chỗ đặt đồ trước mặt: có mặt đất, không xuyên tường, không dưới nước, không chồng lên món khác.
func _free_spot() -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := player.global_position + Vector3.UP * 0.9
	for k in 12:
		var a: float = player._body.rotation.y + [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2, 2.8, -2.8, PI][k]
		for far: float in [0.75, 1.1]:
			var to := from + Vector3(-sin(a), 0, -cos(a)) * far
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [player.get_rid()])).is_empty():
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 1.7, 0xFFFFFFFF, [player.get_rid()]))
			if hit.is_empty() or hit.normal.y < 0.75:
				continue
			var p: Vector3 = hit.position
			if p.y < maxf(player.sea_level, terrain.lake_level_at(p.x, p.z)) + 0.05:
				continue
			if _drops.all(func(n: Node3D) -> bool: return n.global_position.distance_to(p) > 0.32):
				return p
	return Vector3.INF


func _show_drop(d: Dictionary) -> void:
	var n := Node3D.new()
	var m := Items.model(d.id)
	# Đặt đáy mô hình lên mặt đất.
	var low := INF
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var t := mi.transform
		var up := mi.get_parent()
		while up != m and up is Node3D:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		low = minf(low, (t * mi.get_aabb()).position.y)
	m.position.y = -low
	n.add_child(m)
	n.position = Vector3(d.at[0], d.at[1], d.at[2])
	n.rotation.y = d.turn
	add_child(n)
	_drops.append(n)


func _near_drop() -> int:
	var best := -1
	var far := REACH
	for i in _drops.size():
		var d := _drops[i].global_position.distance_to(player.global_position)
		if d < far:
			far = d
			best = i
	return best


func near_stand() -> Dictionary:
	for s: Dictionary in STANDS + counters:
		if (s.at as Vector3).distance_to(player.global_position) < STAND_REACH:
			return s
	return {}


func key_open() -> String:
	return Keys.text("balo")


func key_pick() -> String:
	return Keys.text("nhat_do")


## Phím mở balo.
func toggle() -> void:
	if looking:
		look(false)
	elif hud.modal == panel:
		hud.close_modal()
	elif hud.modal == null and vitals.health > 0.0:
		open()


## Phím nhặt đồ: đồ dưới đất trước, rồi tới quầy.
func pick_up() -> void:
	if looking:
		look(false)
		return
	if hud.modal != null or player.riding != null:
		return
	var i := _near_drop()
	if i >= 0:
		var d: Dictionary = bag.drops[i]
		var left := bag.add(d.id, d.n)
		if left == d.n:
			hud.say("Balo đầy rồi, chỉ đựng được %d món." % Bag.CAPACITY, 2.5)
			return
		hud.say("Đã nhặt %s ×%d" % [Items.title(d.id).to_lower(), d.n - left], 2.0)
		if left > 0:
			d.n = left
		else:
			bag.drops.remove_at(i)
			_drops[i].queue_free()
			_drops.remove_at(i)
		bag._touch()
		return
	var s := near_stand()
	if not s.is_empty():
		open(s)


func open(stand := {}) -> void:
	look(false)
	panel.stand = stand
	hud.open_modal(panel)


## Dòng nhắc phía dưới màn hình.
func prompt() -> String:
	var key := key_pick()
	if looking:
		return "Lăn chuột: phóng to, thu nhỏ   %s: cất ống nhòm" % key
	if player.riding != null:
		return ""
	var i := _near_drop()
	if i >= 0:
		var d: Dictionary = bag.drops[i]
		return "%s: nhặt %s%s" % [key, Items.title(d.id).to_lower(), " ×%d" % d.n if d.n > 1 else ""]
	var s := near_stand()
	return "" if s.is_empty() else "%s: lấy đồ ở %s" % [key, s.name]


# ---------- ống nhòm ----------
func look(on: bool) -> void:
	if on == looking:
		return
	looking = on
	if on:
		if _scope == null:
			_scope = Camera3D.new()
			_scope.near = 0.3
			_scope.far = 30000.0
			add_child(_scope)
			_mask = CanvasLayer.new()
			_mask.layer = 0
			var r := ColorRect.new()
			r.set_anchors_preset(Control.PRESET_FULL_RECT)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/binoculars.gdshader")
			r.material = m
			_mask.add_child(r)
			add_child(_mask)
		_scope.fov = 12.0
		_follow_scope(1.0)
	_mask.visible = on
	_scope.current = on
	if not on:
		player.camera.current = true
	player._body.visible = not on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	player._captured = on


func _follow_scope(delta: float) -> void:
	_scope.global_position = player.global_position + Vector3(0, 1.62, 0)
	var t := Time.get_ticks_msec() * 0.001
	var sway := Vector2(sin(t * 0.9) + 0.5 * sin(t * 2.1), sin(t * 1.3 + 1.0)) * 0.0006 # tay người hơi rung
	var q := Quaternion.from_euler(Vector3(player.pitch + sway.y, player.yaw + sway.x, 0))
	_scope.quaternion = _scope.quaternion.slerp(q, 1.0 - exp(-delta * 18.0)) if delta < 1.0 else q


func _input(event: InputEvent) -> void:
	if not looking:
		return
	if event is InputEventMouseMotion: # phóng to bao nhiêu thì chuột chậm lại bấy nhiêu
		var mm := event as InputEventMouseMotion
		var turn := Settings.look(mm.relative) * _scope.fov / 68.0
		player.yaw -= turn.x
		player.pitch = clampf(player.pitch - turn.y, -1.3, 0.9)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scope.fov = maxf(_scope.fov * 0.85, 3.5)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scope.fov = minf(_scope.fov / 0.85, 26.0)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		look(false)
		get_viewport().set_input_as_handled()
