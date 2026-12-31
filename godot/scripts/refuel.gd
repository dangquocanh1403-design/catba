class_name Refuel
extends Node3D
## Tự tay đổ xăng, sạc pin: đứng cạnh trụ bơm bấm phím nhặt đồ (G) để nhấc vòi, kéo tới nắp bình của xe, bấm để cắm, giữ phím để bơm, đầy thì tự ngắt, bấm để rút rồi treo vòi lên trụ.
## Vòi, dây: scripts/petrol_kit.gd ghi chỗ treo vào `holsters` lúc dựng trụ. Bảng số tiền, số lít: scripts/hud_pump.gd. Tay cầm vòi: RidePose.
## ESTIMATED: chỗ nắp bình, dung tích bình, tốc độ bơm (nhanh hơn thật cho đỡ chờ). Treo vòi lên trụ thì trả tiền (scripts/wallet.gd); hết tiền thì máy tự ngắt.

enum {HUNG, HELD, PLUGGED}

## Giá Petrolimex vùng 1 áp dụng từ 15 giờ 24/12/2026 (đ/lít); điện: giá trạm V-Green 2026 (đ/kWh). Đổi giá thì sửa ở đây.
const PRICE := {"E10 RON95-III": 18630, "E5 RON92-II": 17900, "E10 RON95-V": 20930, "DO 0,001S-V": 24450, "SẠC ĐIỆN": 3858}
const RATE := {"xang": 12.0, "dau": 10.0, "dien": 7.0} # % bình mỗi giây
const NAMES := {"xang": "xăng", "dau": "dầu DO", "dien": "điện"}
## Nắp bình từng xe (hệ xe: x phải, z về đuôi): at chỗ nắp, out hướng ra ngoài, tank lít (xe điện: kWh), fuel loại nhiên liệu.
const CAPS := {
	"oto_gam_cao": {"at": Vector3(0.87, 0.90, 1.50), "out": Vector3.RIGHT, "tank": 50.0, "fuel": "xang"},
	"oto_bon_cua": {"at": Vector3(0.845, 0.85, 1.61), "out": Vector3.RIGHT, "tank": 47.0, "fuel": "xang"},
	"oto_nho": {"at": Vector3(0.775, 0.87, 1.28), "out": Vector3.RIGHT, "tank": 35.0, "fuel": "xang"},
	"oto_taxi": {"at": Vector3(0.87, 0.85, 1.48), "out": Vector3.RIGHT, "tank": 42.0, "fuel": "dien"},
	"oto_ban_tai": {"at": Vector3(0.93, 0.95, 1.70), "out": Vector3.RIGHT, "tank": 80.0, "fuel": "dau"},
	"xe_16_cho": {"at": Vector3(0.98, 0.85, 1.30), "out": Vector3.RIGHT, "tank": 80.0, "fuel": "dau"},
	"xe_khach": {"at": Vector3(1.25, 0.90, 0.90), "out": Vector3.RIGHT, "tank": 300.0, "fuel": "dau"},
	"xe_buyt_hong": {"at": Vector3(1.22, 0.80, 1.10), "out": Vector3.RIGHT, "tank": 150.0, "fuel": "dau"},
	"xe_buyt_kem": {"at": Vector3(1.03, 0.80, 0.95), "out": Vector3.RIGHT, "tank": 95.0, "fuel": "dau"},
	"xe_buyt_xanh": {"at": Vector3(1.245, 0.80, 1.60), "out": Vector3.RIGHT, "tank": 160.0, "fuel": "dien"},
	"xe_tai": {"at": Vector3(0.77, 0.55, 0.15), "out": Vector3.RIGHT, "tank": 70.0, "fuel": "dau"},
	"xe_dien": {"at": Vector3(0.745, 0.65, 1.62), "out": Vector3.RIGHT, "tank": 10.0, "fuel": "dien"},
	"xe_tay_ga": {"at": Vector3(0, 0.62, -0.385), "out": Vector3.BACK, "tank": 5.5, "fuel": "xang"},
	"xe_ga_co": {"at": Vector3(0, 0.62, -0.34), "out": Vector3.BACK, "tank": 7.0, "fuel": "xang"},
	"xe_so": {"at": Vector3(0, 0.61, -0.08), "out": Vector3.UP, "tank": 4.0, "fuel": "xang"},
	"xe_con_tay": {"at": Vector3(0, 0.72, -0.12), "out": Vector3.UP, "tank": 5.4, "fuel": "xang"},
	"xe_cao_cao": {"at": Vector3(0, 0.96, -0.22), "out": Vector3.UP, "tank": 7.8, "fuel": "xang"},
	"xe_ga_lon": {"at": Vector3(0, 0.68, -0.15), "out": Vector3.UP, "tank": 13.0, "fuel": "xang"},
}
const REACH_GUN := 1.35 # m: đứng cách vòi chừng này thì nhấc được
const REACH_CAP := 1.35 # m: đứng cách nắp bình
const LONG := {"xang": 6.4, "dau": 6.4, "dien": 7.6} # m: dây dài
const TAP := 0.25 # giây: nhả phím sớm hơn mức này là rút vòi
const GRIP := Vector3(0, -0.005, 0.235) # chỗ tay nắm trên vòi
const KNOTS := 20 # số nút của dây


## Một vòi ở trụ bơm hoặc một súng sạc.
class Gun:
	var fuel := "xang"
	var grade := ""
	var home := Transform3D.IDENTITY # lúc treo trên trụ
	var top := Vector3.ZERO # chỗ dây ra khỏi trụ
	var rest := PackedVector3Array() # dây lúc vòi treo
	var show: Array = [] # số tiền, số lít trên mặt trụ
	var state := HUNG
	var node: MeshInstance3D
	var hose: MeshInstance3D
	var from := Transform3D.IDENTITY # vị trí lúc bắt đầu chuyển trạng thái
	var ease := 1.0
	var car: Vehicle
	var car_at := Vector3.ZERO
	var seat := Transform3D.IDENTITY # chỗ cắm, hệ xe
	var litres := 0.0
	var done := false
	var pts := PackedVector3Array()
	var old := PackedVector3Array()
	var floors := PackedFloat32Array()
	var slack := 1.0
	var still := true # dây đang treo gọn, không phải tính


	func price() -> int:
		return PRICE.get(grade, 0)

	func money() -> int:
		return roundi(litres * price() / 10.0) * 10


var guns: Array[Gun] = []
var main: Node
var player: Player
var flow := 0.0 # vòi đang chảy 0..1, cho tiếng bơm
var _held: Gun
var _press := -1.0 # giây đã giữ phím ở vòi đang cắm
var _on: Gun # vòi đang bấm
var _fresh := false # vừa cắm trong lần bấm này: nhả ra không rút
var _pose: RidePose
var _cap: Node3D # nắp bình đang mở
var _cap_car: Vehicle
var _cap_open := 0.0
var _flap: Node3D
var _tag: Label3D
var _turn := 0
var _scan := 0.0
var _near: Vehicle # xe gần nhất có thể đổ khi đang cầm vòi


func setup(root: Node, holsters: Array, kit: PetrolKit) -> void:
	main = root
	player = root.player
	process_priority = 10 # sau người, xe
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.42
	mat.metallic_specular = 0.5
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("1b1c1f")
	rubber.roughness = 0.7
	var made := {}
	for h: Dictionary in holsters:
		var g := Gun.new()
		g.fuel = h.fuel
		g.grade = h.grade
		g.home = h.at
		g.top = h.hose[-1]
		g.show = h.get("show", [])
		g.rest = _smooth(h.hose)
		var key := "%s%s" % [h.fuel == "dien", h.hue]
		if not made.has(key):
			made[key] = kit._proto(_plug_shape.bind(kit) if h.fuel == "dien" else _gun_shape.bind(kit, h.hue))
			(made[key] as ArrayMesh).surface_set_material(0, mat)
		g.node = MeshInstance3D.new()
		g.node.mesh = made[key]
		g.node.transform = g.home
		g.node.visibility_range_end = 70.0
		add_child(g.node)
		g.hose = MeshInstance3D.new()
		g.hose.mesh = ArrayMesh.new()
		g.hose.material_override = rubber
		g.hose.visibility_range_end = 70.0
		add_child(g.hose)
		_draw_hose(g, g.rest)
		guns.append(g)
	_pose = RidePose.new()
	(player.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(_pose)
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.fixed_size = true
	_tag.pixel_size = 0.0011
	_tag.font_size = 30
	_tag.outline_size = 9
	_tag.shaded = false
	_tag.visible = false
	add_child(_tag)
	_make_cap()


# ---------- hình ----------

## Vòi bơm: đầu vòi ở gốc, chĩa về -Z; thân nhựa màu, cò và vòng chắn phía dưới, dây nối ở đuôi.
static func _gun_shape(kit: PetrolKit, hue: Color) -> void:
	var metal := Color("c9cdd0")
	var dark := Color("26292c")
	kit._tube(Vector3(0, 0.005, -0.07), Vector3(0, 0.0, 0.05), 0.0115, 0.0125, metal, "_", 10)
	kit._tube(Vector3(0, 0.0, 0.05), Vector3(0, 0.022, 0.125), 0.0125, 0.015, metal, "_", 10)
	kit._tube(Vector3(0, 0.017, 0.108), Vector3(0, 0.026, 0.14), 0.030, 0.030, dark, "_", 12) # vành chắn bắn
	kit._tube(Vector3(0, 0.024, 0.135), Vector3(0, 0.030, 0.205), 0.027, 0.031, hue, "_", 12)
	kit._tube(Vector3(0, 0.030, 0.205), Vector3(0, 0.0, 0.33), 0.029, 0.021, hue, "_", 12) # tay cầm
	kit._tube(Vector3(0, 0.0, 0.33), Vector3(0, -0.012, 0.375), 0.021, 0.017, metal.darkened(0.2), "_", 10)
	kit._tube(Vector3(0, -0.012, 0.375), Vector3(0, -0.03, 0.43), 0.019, 0.015, dark, "_", 10)
	kit._rod3("_", Vector3(0, 0.008, 0.175), Vector3(0, -0.028, 0.215), 0.012, dark) # cò
	kit._rod3("_", Vector3(0, -0.028, 0.215), Vector3(0, -0.036, 0.29), 0.013, dark)
	var guard := [Vector3(0, 0.0, 0.155), Vector3(0, -0.055, 0.185), Vector3(0, -0.068, 0.25), Vector3(0, -0.055, 0.31), Vector3(0, -0.004, 0.335)]
	for i in 4:
		kit._rod3("_", guard[i], guard[i + 1], 0.011, hue.darkened(0.12))
	kit._box3("_", Vector3(-0.014, 0.052, 0.155), Vector3(0.014, 0.062, 0.2), Color("f2f3f1")) # tem loại xăng


## Súng sạc CCS2: đầu cắm to, tay cầm cong, nút bấm.
static func _plug_shape(kit: PetrolKit) -> void:
	var dark := Color("1f2225")
	var pale := Color("e9ecec")
	kit._tube(Vector3(0, 0.0, -0.045), Vector3(0, 0.0, 0.05), 0.030, 0.032, dark, "_", 14)
	kit._tube(Vector3(0, -0.045, -0.045), Vector3(0, -0.045, 0.045), 0.020, 0.022, dark, "_", 10)
	kit._tube(Vector3(0, -0.012, 0.045), Vector3(0, 0.004, 0.14), 0.048, 0.034, pale, "_", 14)
	kit._tube(Vector3(0, 0.004, 0.14), Vector3(0, 0.026, 0.21), 0.034, 0.024, pale, "_", 12)
	kit._tube(Vector3(0, 0.026, 0.21), Vector3(0, -0.012, 0.32), 0.024, 0.021, dark, "_", 12)
	kit._tube(Vector3(0, -0.012, 0.32), Vector3(0, -0.045, 0.40), 0.021, 0.016, dark, "_", 10)
	kit._box3("_", Vector3(-0.012, 0.036, 0.15), Vector3(0.012, 0.052, 0.19), Color("2f9bd8"))


## Nắp bình mở: hốc tối, miệng ống, cánh nắp vuông (ô tô) hoặc nắp vặn (xe máy).
func _make_cap() -> void:
	_cap = Node3D.new()
	_cap.visible = false
	add_child(_cap)
	for q: Array in [[0.052, 0.004, Color("121315"), 0.002], [0.026, 0.012, Color("8f9598"), 0.004], [0.0165, 0.014, Color("050506"), 0.0045]]:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = q[0]
		c.bottom_radius = q[0]
		c.height = q[1]
		c.radial_segments = 20
		m.mesh = c
		m.position.y = q[3]
		m.material_override = _plain(q[2])
		m.visibility_range_end = 30.0
		_cap.add_child(m)
	_flap = Node3D.new()
	_cap.add_child(_flap)
	for q: Array in [["canh", BoxMesh.new()], ["van", CylinderMesh.new()]]:
		var m := MeshInstance3D.new()
		m.name = q[0]
		m.mesh = q[1]
		m.visibility_range_end = 30.0
		_flap.add_child(m)
	var lid: BoxMesh = (_flap.get_node("canh") as MeshInstance3D).mesh
	lid.size = Vector3(0.13, 0.006, 0.14)
	(_flap.get_node("canh") as MeshInstance3D).position = Vector3(0, 0, -0.07)
	var screw: CylinderMesh = (_flap.get_node("van") as MeshInstance3D).mesh
	screw.top_radius = 0.026
	screw.bottom_radius = 0.029
	screw.height = 0.022
	(_flap.get_node("van") as MeshInstance3D).material_override = _plain(Color("1b1d20"))


static func _plain(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.5
	return m


static func _smooth(ctrl: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in ctrl.size() - 1:
		for k in 4:
			out.append((ctrl[i] as Vector3).cubic_interpolate(ctrl[i + 1], ctrl[maxi(i - 1, 0)], ctrl[mini(i + 2, ctrl.size() - 1)], k / 4.0))
	out.append(ctrl[-1])
	return out


func _draw_hose(g: Gun, p: PackedVector3Array) -> void:
	const SIDES := 6
	var r := 0.017 if g.fuel != "dien" else 0.019
	var n := p.size()
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var idx := PackedInt32Array()
	var side := Vector3.RIGHT
	for i in n:
		var t := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized()
		side = side - t * side.dot(t)
		side = side.normalized() if side.length() > 0.05 else t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := t.cross(side)
		for k in SIDES:
			var a := TAU * k / SIDES
			var d := side * cos(a) + up * sin(a)
			nm.append(d)
			v.append(p[i] + d * r)
		if i > 0:
			var b := i * SIDES
			for k in SIDES:
				var e := (k + 1) % SIDES
				idx.append_array([b - SIDES + k, b - SIDES + e, b + e, b - SIDES + k, b + e, b + k])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := g.hose.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


# ---------- phím ----------

func _able() -> bool:
	return main.walking and player.riding == null and not player.swimming and not player.fallen() and player._rise.is_empty() and main.vitals.health > 0.0


func holding() -> bool:
	return _held != null


## Nhận phím trước các việc khác. Trả về true nếu phím đã được dùng hoặc bị chặn vì đang cầm vòi.
func take(event: InputEvent) -> bool:
	if not _able():
		return false
	if event.is_action_pressed("nhat_do"):
		return act()
	if event.is_action_pressed("xe"):
		if _held:
			main.hud.say("Treo %s lên trụ rồi hãy lên xe" % _word(_held), 2.5)
			return true
		var v: Vehicle = main.fleet.nearest()
		if v and gun_in(v):
			main.hud.say("Rút %s khỏi xe rồi hãy lên xe" % _word(gun_in(v)), 2.5)
			return true
	if _held:
		if event.is_action_pressed("dien_thoai"):
			main.hud.say("Cây xăng cấm dùng điện thoại, treo vòi lên trụ đã", 2.5)
			return true
		for a: String in ["an", "uong", "balo"]:
			if event.is_action_pressed(a):
				main.hud.say("Tay đang cầm %s, treo lên trụ đã" % _word(_held), 2.5)
				return true
	return false


static func _big(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func _word(g: Gun) -> String:
	return "súng sạc" if g.fuel == "dien" else "vòi"


## Vòi đang cắm vào xe này (null nếu không có).
func gun_in(v: Vehicle) -> Gun:
	for g in guns:
		if g.state == PLUGGED and g.car == v:
			return g
	return null


func act() -> bool:
	if _held:
		var v := _target()
		if v:
			var why := refuse(_held, v)
			if why == "":
				_plug(_held, v)
			else:
				main.hud.say(why, 3.0)
				Sounds.play("ui_loi", "GiaoDien", 0.7)
		elif _flat(_held.home.origin) < REACH_GUN + 0.4:
			_hang(_held)
		else:
			main.hud.say("Kéo %s tới nắp bình của xe, hoặc quay lại trụ để treo" % _word(_held), 2.5)
		return true
	var g := _plugged_near()
	if g:
		_on = g
		_press = 0.0
		_fresh = false
		if g.done or g.fuel == "dien":
			_pull(g)
		return true
	g = _hung_near()
	if g == null:
		return false
	var i: int = main.bag_world._near_drop()
	if i >= 0 and main.bag_world._drops[i].global_position.distance_to(player.global_position) < 0.9: # đồ rơi ngay dưới chân: nhặt đồ trước
		return false
	if main.phone != null and main.phone.up:
		main.hud.say("Cây xăng cấm dùng điện thoại, cất máy đã", 2.5)
		return true
	_lift(g)
	return true


## Vì sao không đổ được cho xe này; "" là đổ được.
func refuse(g: Gun, v: Vehicle) -> String:
	var need: String = CAPS[v.kind].fuel
	if need != g.fuel:
		if need == "dien":
			return "%s chạy điện, phải cắm ở trạm sạc" % _big(v.title())
		if g.fuel == "dien":
			return "%s không chạy điện" % _big(v.title())
		return "%s chạy %s, đừng đổ nhầm %s. Treo vòi này lên, lấy vòi %s" % [_big(v.title()), NAMES[need], NAMES[g.fuel], NAMES[need]]
	if gun_in(v):
		return "Xe này đang có vòi khác cắm"
	if v.fallen or v.loose != null:
		return "Dựng xe lên đã"
	if v.damage != null and v.damage.burning:
		return "Xe đang cháy!"
	if _broke():
		return "Không đủ tiền. Ra cây ATM rút thêm hoặc đợi có tiền nhé"
	if v.fuel >= 99.5:
		return "Bình đầy rồi" if g.fuel != "dien" else "Pin đầy rồi"
	return ""


func _shift(g: Gun, state: int) -> void:
	g.from = g.node.global_transform
	g.ease = 0.0
	g.state = state


func _lift(g: Gun) -> void:
	_shift(g, HELD)
	_held = g
	g.car = null
	g.litres = 0.0
	g.done = false
	if g.still:
		g.still = false
		g.pts = PackedVector3Array()
		for i in KNOTS:
			var at := float(i) / (KNOTS - 1) * (g.rest.size() - 1)
			g.pts.append(g.rest[int(at)].lerp(g.rest[mini(int(at) + 1, g.rest.size() - 1)], fmod(at, 1.0)))
		g.old = g.pts.duplicate()
		g.floors.resize(KNOTS)
		g.floors.fill(-INF)
		g.slack = 1.6
	player.fight.on_phone = true # tay bận: không đấm, không đỡ
	main.bag_world.hands_busy = true
	Sounds.play("voi_nhac", "HanhDong", 0.8)
	_print(g)


func _free_hands() -> void:
	_held = null
	player.fight.on_phone = main.phone != null and main.phone.up
	main.bag_world.hands_busy = false


func _hang(g: Gun) -> void:
	if g == _held:
		_free_hands()
	_shift(g, HUNG)
	g.car = null
	_bill(g)
	Sounds.play("voi_nhac", "HanhDong", 0.9, 0.85)


## Trả tiền lúc treo vòi.
func _bill(g: Gun) -> void:
	var cost := g.money()
	g.litres = 0.0
	if cost <= 0 or Wallet.me == null:
		return
	var paid := Wallet.me.settle(cost, "%s %s" % ["Sạc" if g.fuel == "dien" else "Đổ", NAMES[g.fuel]])
	main.hud.say("Đã trả %s tiền %s" % [Wallet.vnd(paid), NAMES[g.fuel]], 4.0)


## Còn đủ tiền cho phần đã bơm ở mọi vòi không.
func _broke() -> bool:
	if Wallet.me == null:
		return false
	var due := 0
	for g in guns:
		if g.state != HUNG:
			due += g.money()
	return due + 300 > Wallet.me.most()


func _plug(g: Gun, v: Vehicle) -> void:
	_free_hands()
	_shift(g, PLUGGED)
	g.car = v
	g.car_at = v.global_position
	g.done = false
	g.seat = _seat(v)
	_on = g
	_press = 0.0
	_fresh = true
	Sounds.play("voi_cam", "HanhDong", 0.9)
	if g.fuel == "dien":
		main.hud.say("Đang sạc. Pin đầy sẽ tự ngắt", 3.0)


func _pull(g: Gun) -> void:
	_on = null
	_press = -1.0
	_shift(g, HELD)
	_held = g
	g.car = null
	player.fight.on_phone = true
	main.bag_world.hands_busy = true
	Sounds.play("voi_cam", "HanhDong", 0.7, 1.15)


## Chỗ vòi cắm vào nắp bình, hệ xe: đuôi vòi hướng ra ngoài, hơi chếch lên; nắp nằm ngang thì vòi ngả về phía người đứng.
func _seat(v: Vehicle) -> Transform3D:
	var c: Dictionary = CAPS[v.kind]
	var back: Vector3 = c.out + Vector3.UP * 0.32
	if (c.out as Vector3).y > 0.5:
		var s := signf((v._shell.global_transform.affine_inverse() * player.global_position).x)
		back = Vector3(0.75 * (s if s != 0.0 else -1.0), 0.9, 0.15)
	elif (c.out as Vector3).z > 0.5:
		var s := signf((v._shell.global_transform.affine_inverse() * player.global_position).x)
		back = Vector3(0.45 * (s if s != 0.0 else -1.0), 0.55, 0.75)
	return Transform3D(_frame(back), c.at)


static func _frame(back: Vector3) -> Basis:
	var z := back.normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Basis(x, z.cross(x), z)


func _cap_point(v: Vehicle) -> Vector3:
	return v._shell.global_transform * (CAPS[v.kind].at as Vector3)


func _flat(p: Vector3) -> float:
	var d := p - player.global_position
	return Vector2(d.x, d.z).length() if absf(d.y - 1.0) < 1.6 else INF


func _parked(v: Vehicle) -> bool:
	return v.rider == null and absf(v.speed) < 0.3 and not v.ruined() and not v.sunk and not (v is TrafficCar and not (v as TrafficCar).open())


## Xe có nắp bình trong tầm tay.
func _target() -> Vehicle:
	var best: Vehicle = null
	var far := REACH_CAP
	for v: Vehicle in main.fleet.cars + main.fleet.extra:
		if v.global_position.distance_squared_to(player.global_position) > 80.0 or not _parked(v):
			continue
		var d := _flat(_cap_point(v))
		if d < far:
			far = d
			best = v
	return best


func _plugged_near() -> Gun:
	var best: Gun = null
	var far := REACH_CAP + 0.25
	for g in guns:
		if g.state == PLUGGED and _flat(g.node.global_position) < far:
			far = _flat(g.node.global_position)
			best = g
	return best


func _hung_near() -> Gun:
	var best: Gun = null
	var far := REACH_GUN
	for g in guns:
		if g.state != HUNG or g.home.origin.distance_squared_to(player.global_position) > 9.0:
			continue
		var d := _flat(g.home.origin)
		if d < far:
			far = d
			best = g
	return best


## Dòng nhắc phía dưới màn hình.
func prompt() -> String:
	if not _able():
		return ""
	var k := Keys.text("nhat_do")
	if _held:
		var v := _target()
		if v:
			var why := refuse(_held, v)
			return "%s: cắm %s vào %s" % [k, _word(_held), v.title()] if why == "" else why + ("" if _flat(_held.home.origin) > REACH_GUN + 0.4 else "   %s: treo" % k)
		if _flat(_held.home.origin) < REACH_GUN + 0.4:
			return "%s: treo %s lên trụ%s" % [k, _word(_held), ", trả " + Wallet.vnd(_held.money()) if _held.money() > 0 else ""]
		return "Kéo %s tới nắp bình của xe" % _word(_held) if _near else "Đậu xe gần trụ hơn, dây chỉ dài %d m" % int(LONG[_held.fuel])
	var g := _plugged_near()
	if g:
		if g.fuel == "dien":
			return "%s: rút súng sạc%s" % [k, "" if g.done else " (đang sạc)"]
		return ("Đầy bình rồi" if g.car.fuel >= 100.0 else "Máy đã ngắt") + "   %s: rút vòi" % k if g.done else "Giữ %s: bơm %s   Bấm nhanh %s: rút vòi" % [k, NAMES[g.fuel], k]
	g = _hung_near()
	if g:
		var text := "%s: lấy súng sạc" % k if g.fuel == "dien" else "%s: nhấc vòi %s %s" % [k, NAMES[g.fuel], g.grade.trim_prefix("DO ")]
		return text + ("   " + main.fleet.prompt() if main.fleet.nearest() else "")
	return ""


## Vòi cần hiện số trên bảng: đang cầm, hoặc đang cắm ở gần.
func shown() -> Gun:
	if not _able():
		return null
	if _held:
		return _held
	for g in guns:
		if g.state == PLUGGED and _flat(g.node.global_position) < 4.0:
			return g
	return null


# ---------- từng khung hình ----------

func _process(delta: float) -> void:
	if _held and (not _able() or _held.top.distance_to(player.global_position + Vector3.UP) > float(LONG[_held.fuel]) + 0.6):
		if _able() and _held.top.distance_to(player.global_position) < 15.0:
			main.hud.say("Hết tầm dây, %s tự rút về trụ" % _word(_held), 3.0)
		_hang(_held)
	_pump(delta)
	_hand(delta)
	for g in guns:
		_move(g, delta)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.15
		_near = _look_around() if _held else null
	_mark()
	_open_cap(delta)
	if Sounds._one and is_instance_valid(Sounds._one):
		Sounds._one._goal["may_bom_xang"] = flow


func _pump(delta: float) -> void:
	var run := false
	var down := Input.is_action_pressed("nhat_do") and not player.busy
	if _on:
		if _on.state != PLUGGED or not _able():
			_on = null
			_press = -1.0
		elif down:
			_press += delta
			run = _on.fuel != "dien" and not _on.done and (_fresh or _press > TAP) and _flat(_on.node.global_position) < REACH_CAP + 0.5
		else:
			var g := _on
			var quick := _press < TAP and not _fresh
			_on = null
			_press = -1.0
			if quick:
				_pull(g)
	flow = move_toward(flow, 1.0 if run else 0.0, delta * 5.0)
	for g in guns:
		if g.state != PLUGGED:
			continue
		if not is_instance_valid(g.car) or g.car.global_position.distance_to(g.car_at) > 0.4 or g.car.ruined() or g.car.loose != null: # xe bị đẩy, nổ: vòi tuột ra
			_hang(g)
			main.hud.say("%s tuột khỏi xe, tự rút về trụ" % _big(_word(g)), 3.0)
			continue
		if g.done or not (run and g == _on or g.fuel == "dien" and g.ease >= 1.0):
			continue
		var had := g.car.fuel
		g.car.fuel = minf(had + float(RATE[g.fuel]) * delta, 100.0)
		g.litres += (g.car.fuel - had) / 100.0 * float(CAPS[g.car.kind].tank)
		if g.car.fuel < 100.0 and _broke():
			g.done = true
			main.hud.say("Hết tiền rồi, máy tự ngắt", 3.0)
			Sounds.play("voi_ngat", "HanhDong", 1.0)
		if g.car.fuel >= 100.0: # đầy: cò tự nhả
			g.done = true
			if _flat(g.node.global_position) < 25.0:
				Sounds.play("voi_ngat", "HanhDong", 1.0)
		_print(g)


## Số trên mặt trụ bơm thật.
func _print(g: Gun) -> void:
	if g.show.size() < 2:
		return
	(g.show[0] as Label3D).text = digits(g.money())
	(g.show[1] as Label3D).text = ("%.2f" % g.litres).replace(".", ",")


static func digits(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(-3)
	return s + out


## Tay phải nắm vòi: vòi đi theo người, tay đưa tới vòi.
func _hand(delta: float) -> void:
	var g := _held
	var busy := _on != null and _on.state == PLUGGED
	if busy:
		g = _on
	var w := 1.0 if g and _able() else 0.0
	_pose.w_hands[0] = move_toward(_pose.w_hands[0], w, delta * 5.0) if _able() else 0.0
	_pose.stoop = lerpf(_pose.stoop, _stoop(g) if busy else 0.0, 1.0 - exp(-delta * 9.0)) if _able() else 0.0
	if g == null:
		return
	if busy and Vector2(player.velocity.x, player.velocity.z).length() < 0.3: # quay mặt về nắp bình, đứng xa thì nhích lại gần
		var d := g.node.global_transform * GRIP - player.global_position
		d.y = 0.0
		if d.length() > 0.62:
			player.move_and_collide(d.normalized() * minf(delta * 1.1, d.length() - 0.62))
		player._body.rotation.y = lerp_angle(player._body.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-delta * 9.0))
	var sk := _pose.get_skeleton()
	var t := g.node.global_transform
	_pose.frame = sk.global_transform.affine_inverse()
	_pose.hands[0] = t * GRIP
	var from := player.global_position + Vector3.UP * 1.3 - t * GRIP
	var over := t.basis.x * signf(t.basis.x.dot(-from)) # ngón tay vòng qua lưng vòi, từ phía người đứng
	_pose.reach[0] = (over * 0.62 - t.basis.z * 0.78).normalized()
	_pose.press[0] = -t.basis.y


## Phải cúi bao nhiêu để tay phải với tới vòi: thử dần từ đứng thẳng.
func _stoop(g: Gun) -> float:
	var q := Basis(Vector3.UP, player._body.global_rotation.y).inverse() * (g.node.global_transform * GRIP - player.global_position)
	for k in 12:
		var s := k * 0.1
		if Vector3(0.18, 1.0 + 0.42 * cos(s), -0.42 * sin(s)).distance_to(q) < 0.55:
			return s
	return 1.1


func _held_at() -> Transform3D:
	var b := Basis(Vector3.UP, player._body.global_rotation.y)
	var back := b * Vector3(0.16, 0.30, 1.0)
	return Transform3D(_frame(back), player.global_position + b * Vector3(0.21, 1.02 + player._lift, -0.50))


func _move(g: Gun, delta: float) -> void:
	if g.still:
		return
	g.ease = minf(g.ease + delta / (0.55 if g.state == HUNG else 0.35), 1.0)
	var to := g.home
	if g.state == HELD:
		to = _held_at()
	elif g.state == PLUGGED:
		to = g.car._shell.global_transform * g.seat
	g.node.global_transform = g.from.interpolate_with(to, smoothstep(0.0, 1.0, g.ease)) if g.ease < 1.0 else to
	if g.state == HUNG and g.ease >= 1.0:
		g.slack -= delta * 4.0 # dây cuốn gọn lại
		if g.slack < -1.0 or g.top.distance_to(player.global_position) > 30.0:
			g.still = true
			_draw_hose(g, g.rest)
			return
	if g.top.distance_squared_to((main.view_camera() as Node3D).global_position) < 3600.0:
		_swing(g, delta)


## Dây mềm: các nút rơi theo trọng lực, giữ khoảng cách, nằm lên mặt đất, không xuyên thân xe.
func _swing(g: Gun, delta: float) -> void:
	var n := KNOTS
	var tail := g.node.global_transform * (Vector3(0, -0.03, 0.43) if g.fuel != "dien" else Vector3(0, -0.045, 0.40))
	var straight := tail.distance_to(g.top)
	var want := minf(maxf(straight * 1.22, 2.0), maxf(float(LONG[g.fuel]), straight)) # trụ tự cuốn, nhả dây
	if g.state != HUNG:
		g.slack = lerpf(g.slack, want, 1.0 - exp(-delta * 6.0))
	var part := (g.slack if g.state != HUNG else maxf(straight, 1.6)) / (n - 1)
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = [player.get_rid()]
	var car: Vehicle = g.car if g.car else (_near if g == _held else null)
	if car:
		skip.append(car.get_rid())
	for k in 3:
		_turn = (_turn + 1) % n
		var q := PhysicsRayQueryParameters3D.create(g.pts[_turn] + Vector3.UP * 0.5, g.pts[_turn] + Vector3.DOWN * 3.0, 1, skip)
		var hit := space.intersect_ray(q)
		g.floors[_turn] = (hit.position as Vector3).y if not hit.is_empty() else -INF
	var dt := minf(delta, 0.033)
	for i in range(1, n - 1):
		var p := g.pts[i]
		g.pts[i] = p + (p - g.old[i]) * 0.93 + Vector3.DOWN * 9.8 * dt * dt
		g.old[i] = p
	g.pts[0] = tail
	g.pts[n - 1] = g.top
	var h := Vector3.ZERO
	var inv := Transform3D.IDENTITY
	if car:
		h = car.spec.half
		inv = car._shell.global_transform.affine_inverse()
	for round_ in 10:
		for i in n - 1:
			var d := g.pts[i + 1] - g.pts[i]
			var l := d.length()
			if l < 0.0001:
				continue
			var fix := d * ((l - part) / l)
			var a := 0.0 if i == 0 else 0.5
			var b := 0.0 if i == n - 2 else 0.5
			if a + b < 0.9:
				a *= 2.0
				b *= 2.0
			g.pts[i] += fix * a
			g.pts[i + 1] -= fix * b
		if round_ % 3 != 2:
			continue
		for i in range(1, n - 1):
			if g.pts[i].y < g.floors[i] + 0.02:
				g.pts[i].y = g.floors[i] + 0.02
				g.old[i] = g.old[i].lerp(g.pts[i], 0.4) # ma sát với nền
			if car and i > 1:
				var q := inv * g.pts[i]
				var gx := h.x + 0.03 - absf(q.x)
				var gz := h.z + 0.03 - absf(q.z)
				var gy := h.y + 0.02 - q.y
				if gx > 0.0 and gz > 0.0 and gy > 0.0 and q.y > 0.15:
					if gx <= gz and gx <= gy:
						q.x = signf(q.x) * (h.x + 0.03)
					elif gy <= gz:
						q.y = h.y + 0.02
					else:
						q.z = signf(q.z) * (h.z + 0.03)
					g.pts[i] = car._shell.global_transform * q
	_draw_hose(g, _smooth(Array(g.pts)))


## Xe đang đậu gần đầu dây nhất.
func _look_around() -> Vehicle:
	var best: Vehicle = null
	var far := float(LONG[_held.fuel])
	for v: Vehicle in main.fleet.cars + main.fleet.extra:
		if v.global_position.distance_squared_to(player.global_position) > 200.0 or v.pedalled() or not _parked(v):
			continue
		if _cap_point(v).distance_to(_held.top) > float(LONG[_held.fuel]) + 0.3:
			continue
		var d := _cap_point(v).distance_to(player.global_position) + (4.0 if CAPS[v.kind].fuel != _held.fuel else 0.0)
		if d < far + 4.0 and (best == null or d < far):
			far = d
			best = v
	return best


## Chữ nổi chỉ chỗ nắp bình.
func _mark() -> void:
	_tag.visible = _held != null and is_instance_valid(_near)
	if not _tag.visible:
		return
	var good: bool = CAPS[_near.kind].fuel == _held.fuel
	_tag.text = ("Nắp bình %s\n▼" % ("xăng" if _held.fuel == "xang" else "dầu") if _held.fuel != "dien" else "Cổng sạc\n▼") if good else "Xe này chạy %s\n▼" % NAMES[CAPS[_near.kind].fuel]
	_tag.modulate = Color("e6f08a") if good else Color("ff8a7a")
	_tag.global_position = _cap_point(_near) + Vector3.UP * (0.27 + 0.02 * sin(Time.get_ticks_msec() * 0.005))


## Nắp bình mở ra khi mang đúng vòi lại gần, đóng khi rút vòi đi.
func _open_cap(delta: float) -> void:
	var want: Vehicle = null
	if _held and is_instance_valid(_near) and CAPS[_near.kind].fuel == _held.fuel and _flat(_cap_point(_near)) < REACH_CAP + 0.4:
		want = _near
	var g := _plugged_near() if not _held else null
	if g:
		want = g.car
	elif want == null and is_instance_valid(_cap_car) and gun_in(_cap_car):
		want = _cap_car
	if want and want != _cap_car and _cap_open <= 0.0:
		_cap_car = want
		_dress_cap(want)
	var had := _cap_open
	_cap_open = move_toward(_cap_open, 1.0 if want and want == _cap_car else 0.0, delta * 3.5)
	_cap.visible = _cap_open > 0.0 and is_instance_valid(_cap_car)
	if had > 0.0 and _cap_open <= 0.0:
		_cap_car = null
	if not _cap.visible:
		return
	var c: Dictionary = CAPS[_cap_car.kind]
	var up: Vector3 = c.out
	var fore := Vector3.FORWARD if absf(up.z) < 0.5 else Vector3.UP
	var side := up.cross(-fore).normalized()
	_cap.global_transform = _cap_car._shell.global_transform * Transform3D(Basis(side, up, -fore), c.at)
	var e := smoothstep(0.0, 1.0, _cap_open)
	if _cap_car.spec.bike: # nắp vặn nhấc ra, để cạnh miệng bình
		_flap.transform = Transform3D(Basis(Vector3.BACK, -0.5 * e), Vector3(0.0, 0.016 + 0.05 * sin(e * PI), 0.0).lerp(Vector3(0.062, 0.012, 0.035), e))
	else: # cánh nắp bật ra quanh bản lề phía trước
		_flap.transform = Transform3D(Basis(Vector3.RIGHT, 1.95 * e), Vector3(0, 0.006, -0.068))


func _dress_cap(v: Vehicle) -> void:
	var bike: bool = v.spec.bike
	var lid := _flap.get_node("canh") as MeshInstance3D
	lid.visible = not bike
	(_flap.get_node("van") as MeshInstance3D).visible = bike
	lid.position.z = 0.07
	lid.material_override = _plain(v.paint if v.paint is Color else Color("e9e6dc"))
