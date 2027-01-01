class_name Fleet
extends Node3D
## Đội xe đậu quanh đảo cho người chơi lái (data/vehicles.json: [kiểu, màu, x, bắc, hướng đầu xe theo độ, tên chỗ]).
## Phím F lên/xuống xe gần nhất. Xe bỏ lại xa thì tự về chỗ cũ để lần sau vẫn có xe.

const LOST := 900.0 # m: cách người chơi hơn mức này
const LOST_TIME := 60.0 # giây
const WRECK_TIME := 60.0 # giây: xe cháy, chìm, chết máy thì sau chừng này (và khuất mắt) có xe mới ở chỗ đậu cũ
const GARAGE := 16.0 # m quanh cây xăng: dừng xe ở đây thì được sửa
const HOLD := 0.35 # giây giữ phím xe để ngồi ghế sau
const REPAIR := 3.0 # giây đứng yên

var cars: Array[Vehicle] = []
var extra: Array[Vehicle] = [] # xe NPC đang ở ngoài đường (scripts/traffic.gd)
var shared: Node # NetCars khi đang ở thế giới chung: máy chủ lo việc trả xe về chỗ cũ
var main: Node
var player: Player
var garages: Array[Vector3] = [] # hai cây xăng nhận sửa xe, main.gd điền
var _fixing := 0.0
var _wait := 0.0
var _held := -1.0 # giây đã giữ phím xe, âm là không giữ
var _hand := 0 # đèn: 0 tự động theo trời tối, 1 luôn bật, -1 luôn tắt


func build(root: Node, list: Array) -> void:
	main = root
	player = root.player
	var terrain: IslandTerrain = root.terrain
	for e: Array in list:
		var x := float(e[2])
		var z := -float(e[3])
		var y := maxf(terrain.surface_at(x, z), float(e[6]) if e.size() > 6 else -INF)
		var v := put(e[0], Color(str(e[1])) if str(e[1]).begins_with("#") else e[1], Transform3D(Basis(Vector3.UP, -deg_to_rad(float(e[4]))), Vector3(x, y, z)))
		if not v.pedalled():
			v.fuel = 70.0 + fposmod((cars.size() - 1) * 13.7, 30.0) # mỗi xe đậu sẵn còn 70 tới 100 % bình


## Thêm một chiếc xe vào đội: xe đậu sẵn, xe người chơi mua hoặc thuê (scripts/jobs.gd).
func put(kind: String, colour: Variant, at: Transform3D) -> Vehicle:
	var v := Vehicle.new()
	v.name = "Xe_%d_%s" % [cars.size(), kind]
	v.terrain = main.terrain
	v.road_dist = main._road_dist
	v.sea_level = player.sea_level
	v.launch(kind, colour, at)
	add_child(v, true)
	if v.spec.bike and not v.pedalled():
		v.keep_hat(Rider.HELMETS[(cars.size() * 5 + 2) % Rider.HELMETS.size()])
	cars.append(v)
	return v


## Dừng xe ở cây xăng: xe hỏng thì được sửa như mới. Đổ xăng, sạc pin thì xuống xe tự làm (scripts/refuel.gd), ở đây chỉ nhắc.
func _service(v: Vehicle, delta: float) -> void:
	var near := garages.any(func(g: Vector3) -> bool: return Vector2(g.x - v.global_position.x, g.z - v.global_position.z).length() < GARAGE)
	var hurt := v.damage != null and (v.damage.body < 999.0 or v.damage.engine < 999.0)
	var thirsty := v.fuel < 97.0 and not v.pedalled()
	if not near or v.damage != null and v.damage.burning or v.ruined() or not hurt and not thirsty:
		_fixing = 0.0
		return
	var how := ""
	if thirsty:
		how = "Sạc pin: tới trạm sạc phía sau cây xăng Hùng Sơn, xuống xe lấy súng sạc" if v.electric() else "Đổ xăng: đậu cạnh trụ bơm, xuống xe (%s) rồi nhấc vòi (%s)" % [Keys.text("xe"), Keys.text("nhat_do")]
		if Refuel.CAPS[v.kind].fuel == "dau":
			how = how.replace("Đổ xăng", "Đổ dầu")
	if absf(v.speed) > 0.6:
		_fixing = 0.0
		if hurt:
			how = "Dừng xe ở đây để sửa xe" + ("\n" + how if thirsty else "")
		if absf(v.speed) < 9.0:
			v.say(how, 0.6)
		return
	if not hurt:
		v.say(how, 0.6)
		return
	_fixing += delta
	v.say("Đang sửa xe… %d%%" % int(minf(_fixing / REPAIR, 1.0) * 100.0), 0.6)
	if _fixing >= REPAIR:
		_fixing = 0.0
		v.repair()
		v.say("Xe đã sửa như mới", 3.0)
		Sounds.play("cua_xe_dong", "DongCo", 0.8)


## Xe không người lái đang trôi, lăn trúng người đi bộ thì hất ngã.
func _run_over() -> void:
	if not main.walking or player.riding != null or player.fallen():
		return
	for c: Vehicle in cars + extra + (shared.ghosts() if shared else []):
		if not c.is_physics_processing() and not c.remote:
			continue
		var v := c.planar()
		if v.length() < 4.5 or c.gap(player.global_position) > 0.45:
			continue
		var way := player.global_position - c.global_position
		way.y = 0.0
		if way.dot(v) < 0.0:
			continue
		if player.vitals:
			player.vitals.knock(Vehicle.body_blow(v.length()) * 1.5)
		player.fall_down(v * 0.8 + way.normalized() * 1.5 + Vector3.UP * minf(1.0 + v.length() * 0.15, 4.0), c)
		player.padded = 0.35
		return


static func read() -> Array:
	if not FileAccess.file_exists("res://data/vehicles.json"):
		return []
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles.json")).vehicles


func riding() -> Vehicle:
	return player.riding as Vehicle


func nearest() -> Vehicle:
	var best: Vehicle = null
	var far := Vehicle.REACH
	if player.riding != null or player.swimming:
		return null
	for v: Vehicle in cars + extra:
		if v.global_position.distance_squared_to(player.global_position) > 60.0:
			continue
		if v is TrafficCar and not (v as TrafficCar).open(): # đang có người lái
			continue
		if v.sunk or v.loose or v.ruined() or v.rider != null or not v.visible or v.has_meta("hong"):
			continue
		var g := v.gap(player.global_position)
		if g < far:
			far = g
			best = v
	return best


## Phím lên / xuống xe. Trả về false nếu quanh đây không có xe.
func toggle() -> bool:
	if player.riding is BackSeat:
		(player.riding as BackSeat).leave()
		return true
	var v := riding()
	if v:
		v.leave()
		return true
	v = nearest()
	if v == null:
		v = hitch()
		return v != null and v.take_guest(player) != null
	v.board(player)
	_held = 0.0
	return true


## Xe NPC có người lái đang dừng sát bên, còn ghế sau trống: đi nhờ được.
func hitch() -> Vehicle:
	if player.riding != null or player.swimming or player.fallen():
		return null
	if shared:
		var friend: Vehicle = shared.lift(player)
		if friend != null:
			return friend
	for v: Vehicle in extra:
		var c := v as TrafficCar
		if c and not c is Bus and c.mode == TrafficCar.RAIL and c.speed < 0.6 and c._aboard() and c.global_position.distance_squared_to(player.global_position) < 60.0 and c.gap(player.global_position) < 1.8 and c.free_seat() >= 0:
			return c
	return null


## Giữ phím xe: thay vì ghế lái thì ngồi ghế sau.
func _hold(delta: float) -> void:
	if _held < 0.0:
		return
	_held += delta
	var v := riding()
	if v == null or not v.state in [Vehicle.COMING, Vehicle.ENTERING] or not Input.is_action_pressed("xe"):
		_held = -1.0
	elif _held > HOLD:
		_held = -1.0
		if v.free_seat() >= 0:
			v.release()
			v.take_guest(player)


## Phím đội mũ bảo hiểm, thắt dây an toàn.
func secure() -> void:
	if riding() and riding().state == Vehicle.DRIVING:
		player.gear.press()


func honk() -> void:
	if riding():
		riding().honk()


func switch_lights() -> void:
	var v := riding()
	if v:
		_hand = -1 if v.lights_on else 1
		v.say("Đèn: %s" % ("bật" if _hand > 0 else "tắt"), 1.5)


func prompt() -> String:
	var v := nearest()
	if v == null:
		v = hitch()
		return "" if v == null else "%s: ĐI NHỜ GHẾ SAU %s" % [Keys.text("xe"), v.title().to_upper()]
	return "%s: %s %s%s" % [Keys.text("xe"), "DỰNG VÀ LÊN" if v.fallen else "LÊN", v.title().to_upper(), "   Giữ %s: NGỒI GHẾ SAU" % Keys.text("xe") if not v.fallen and v.free_seat() >= 0 else ""]


## Chỗ các xe đang đậu, cho bản đồ nhỏ.
func spots() -> Array:
	var out := []
	for v in cars:
		if v.rider == null:
			out.append(Vector2(v.global_position.x, v.global_position.z).snappedf(0.5))
	return out


func _process(delta: float) -> void:
	_hold(delta)
	var v := riding()
	if v:
		var dark: bool = main.day_night.night > 0.35 or v.global_position.y < v.terrain.height_at(v.global_position.x, v.global_position.z) - 3.0
		v.set_lights(v.state in [Vehicle.DRIVING, Vehicle.LEAVING] and (_hand > 0 or (_hand == 0 and dark)))
	else:
		_hand = 0
	if v and v.state == Vehicle.DRIVING:
		_service(v, delta)
	_run_over()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.4
	var at := player.global_position if main.walking else (main.camera as Node3D).global_position
	for c in cars:
		if c.rider:
			continue
		var far := c.global_position.distance_to(at)
		if c.ruined() or c.sunk or c.damage != null and c.damage.engine <= VehicleDamage.DEAD and not c.damage.burning:
			if shared:
				continue
			c.wrecked += 0.4
			if c.wrecked > WRECK_TIME and far > 60.0 and c.home.origin.distance_to(at) > 60.0:
				c.go_home()
			continue
		if far < 280.0 and not c.settled:
			c.settle()
		if shared == null and c.global_position.distance_to(c.home.origin) > 25.0 and far > LOST and c.home.origin.distance_to(at) > 60.0:
			c.away += 0.4
			if c.away > LOST_TIME:
				c.go_home()
		else:
			c.away = 0.0
