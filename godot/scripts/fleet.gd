class_name Fleet
extends Node3D
## Đội xe đậu quanh đảo cho người chơi lái (data/vehicles.json: [kiểu, màu, x, bắc, hướng đầu xe theo độ, tên chỗ]).
## Phím F lên/xuống xe gần nhất. Xe bỏ lại xa thì tự về chỗ cũ để lần sau vẫn có xe.

const LOST := 900.0 # m: cách người chơi hơn mức này
const LOST_TIME := 60.0 # giây

var cars: Array[Vehicle] = []
var main: Node
var player: Player
var _wait := 0.0
var _hand := 0 # đèn: 0 tự động theo trời tối, 1 luôn bật, -1 luôn tắt


func build(root: Node, list: Array) -> void:
	main = root
	player = root.player
	var terrain: IslandTerrain = root.terrain
	for e: Array in list:
		var x := float(e[2])
		var z := -float(e[3])
		var y := maxf(terrain.surface_at(x, z), float(e[6]) if e.size() > 6 else -INF)
		var v := Vehicle.new()
		v.name = "Xe_%d_%s" % [cars.size(), e[0]]
		v.terrain = terrain
		v.sea_level = player.sea_level
		v.launch(e[0], Color(str(e[1])) if str(e[1]).begins_with("#") else e[1], Transform3D(Basis(Vector3.UP, -deg_to_rad(float(e[4]))), Vector3(x, y, z)))
		add_child(v)
		cars.append(v)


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
	for v in cars:
		if v.global_position.distance_squared_to(player.global_position) > 60.0:
			continue
		var g := v.gap(player.global_position)
		if g < far:
			far = g
			best = v
	return best


## Phím lên / xuống xe. Trả về false nếu quanh đây không có xe.
func toggle() -> bool:
	var v := riding()
	if v:
		v.leave()
		return true
	v = nearest()
	if v == null:
		return false
	v.board(player)
	return true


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
	return "" if v == null else "%s: LÊN %s" % [Keys.text("xe"), v.title().to_upper()]


## Chỗ các xe đang đậu, cho bản đồ nhỏ.
func spots() -> Array:
	var out := []
	for v in cars:
		if v.rider == null:
			out.append(Vector2(v.global_position.x, v.global_position.z).snappedf(0.5))
	return out


func _process(delta: float) -> void:
	var v := riding()
	if v:
		var dark: bool = main.day_night.night > 0.35 or v.global_position.y < v.terrain.height_at(v.global_position.x, v.global_position.z) - 3.0
		v.set_lights(v.state in [Vehicle.DRIVING, Vehicle.LEAVING] and (_hand > 0 or (_hand == 0 and dark)))
	else:
		_hand = 0
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.4
	var at := player.global_position if main.walking else (main.camera as Node3D).global_position
	for c in cars:
		if c.rider:
			continue
		var far := c.global_position.distance_to(at)
		if far < 280.0 and not c.settled:
			c.settle()
		if c.global_position.distance_to(c.home.origin) > 25.0 and far > LOST and c.home.origin.distance_to(at) > 60.0:
			c.away += 0.4
			if c.away > LOST_TIME:
				c.go_home()
		else:
			c.away = 0.0
