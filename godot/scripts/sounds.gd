class_name Sounds
extends Node
## Âm thanh trong game: sóng biển, chim, dế, gió, gà gáy theo chỗ đứng và giờ; bước chân theo mặt đất; máy thuyền, máy xe theo ga; ăn, uống, nút bấm.
## Tệp ở sounds/ (nguồn: sounds/NGUON.md, dựng lại bằng tools/make-sounds.py). Âm lượng từng nhóm do người chơi chỉnh (scripts/settings.gd).

const LOOPS := {"bien": "MoiTruong", "chim": "MoiTruong", "de": "MoiTruong", "gio": "MoiTruong", "may_thuyen": "DongCo", "may_ca_no": "DongCo",
	"may_oto": "DongCo", "may_xe_may": "DongCo", "may_xe_dien": "DongCo", "lip_xe_dap": "DongCo", "may_bom_xang": "HanhDong", "lan_banh": "DongCo", "truot_banh": "DongCo", "chay_xe": "DongCo"}
const PEAK := {"bien": 0.75, "chim": 0.8, "de": 0.7, "gio": 0.7, "may_thuyen": 0.9, "may_ca_no": 0.8, "may_oto": 0.75, "may_xe_may": 0.7, "may_xe_dien": 0.6, "lip_xe_dap": 0.5, "may_bom_xang": 0.6, "lan_banh": 0.7, "truot_banh": 0.6, "chay_xe": 0.75} # độ to nhất (tuyến tính)
const RINGS := [[12.0, 0.4], [35.0, 0.3], [80.0, 0.2], [160.0, 0.1]] # nghe sóng: [bán kính dò nước m, trọng số]
const RAYS := 12
## Lúc bàn chân chạm đất trong mỗi vòng động tác (đo từ xương bàn chân của characters/player.glb).
const TOUCH := {"di": [0.99, 0.49], "chay_cham": [0.02, 0.52], "chay": [0.02, 0.52], "ngoi_di": [0.02, 0.52]}

static var _one: Sounds # để nơi khác gọi Sounds.play("...")

var main: Node
var player: Player
var terrain: IslandTerrain
var _loops := {}
var _goal := {}
var _clips := {}
var _voices: Array[AudioStreamPlayer] = []
var _turn := 0
var _wait := 0.0
var _ring := 0
var _wet := [0.0, 0.0, 0.0, 0.0]
var _houses := 0.0
var _phase := 0.0
var _gait := ""
var _swim := 0.0
var _air := 0.0 # giây chân đã rời đất
var _crow := 8.0
var _paved: Image # nền lát trong thị trấn (data/paved.png)
var _paved_box := Rect2() # mép tây, mép bắc, rộng, cao (m, tọa độ game)
var _axis: Image # khu trung tâm Xanh Island (data/xanh_axis.png)
var _axis_box := Rect2()
var _was_loud := {}
var _rng := RandomNumberGenerator.new()


## Phát một tiếng ngắn. `bus`: "HanhDong" (ăn, uống, bước chân) hoặc "GiaoDien" (nút bấm).
static func play(clip: String, bus := "HanhDong", volume := 1.0, pitch := 1.0) -> void:
	if is_instance_valid(_one):
		_one._shot(clip, bus, volume, pitch)


func _init(root: Node) -> void:
	main = root
	player = root.player
	terrain = root.terrain
	process_mode = Node.PROCESS_MODE_ALWAYS # logo mở đầu, tạo nhân vật dừng game nhưng tiếng nền vẫn chạy
	_one = self


func _ready() -> void:
	_rng.randomize()
	for n: String in LOOPS:
		var s := _load(n) as AudioStreamOggVorbis
		if s == null:
			continue
		s.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = LOOPS[n]
		p.volume_db = -80.0
		add_child(p)
		_loops[n] = p
		_goal[n] = 0.0
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	if FileAccess.file_exists("res://data/paved.json") and ResourceLoader.exists("res://data/paved.png"):
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/paved.json"))
		_paved_box = Rect2(m.west, m.north, float(m.width) * float(m.resolution), float(m.height) * float(m.resolution))
		_paved = _picture("res://data/paved.png")
	var d := XanhAxis.load_data()
	if not d.is_empty() and ResourceLoader.exists("res://data/xanh_axis.png"):
		_axis_box = Rect2(d.png.west, d.png.north, d.png.width, d.png.height)
		_axis = _picture("res://data/xanh_axis.png")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Settings.apply_sound(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Settings.apply_sound(false)


func _load(clip: String) -> AudioStream:
	if not _clips.has(clip):
		var path := "res://sounds/%s.ogg" % clip
		_clips[clip] = load(path) if ResourceLoader.exists(path) else null
		if _clips[clip] == null:
			push_warning("Thiếu âm thanh: " + path)
	return _clips[clip]


func _shot(clip: String, bus: String, volume: float, pitch: float) -> void:
	var s := _load(clip)
	if s == null:
		return
	var p := _voices[_turn]
	_turn = (_turn + 1) % _voices.size()
	p.stream = s
	p.bus = bus
	p.volume_db = linear_to_db(maxf(volume, 0.001))
	p.pitch_scale = pitch
	p.play()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.12
		_listen()
	for n: String in _loops:
		var p: AudioStreamPlayer = _loops[n]
		var fast := n.begins_with("may") or n == "lan_banh" or n == "truot_banh"
		var now := move_toward(float(_was_loud.get(n, 0.0)), _goal[n], delta * (5.0 if n == "truot_banh" else 1.8 if fast else 0.45))
		_was_loud[n] = now
		if now > 0.004:
			p.volume_db = linear_to_db(now * PEAK[n])
			if not p.playing:
				p.play(0.0 if fast else _rng.randf() * p.stream.get_length())
		elif p.playing:
			p.stop()
	if get_tree().paused:
		return
	_engine(delta)
	if main.walking and player.riding == null:
		_feet(delta)
	_crow -= delta
	if _crow <= 0.0:
		_crow = _rng.randf_range(14.0, 40.0)
		var hour: float = fposmod(main.day_night.unix_now() / 3600.0 + Geo.UTC_OFFSET_HOURS, 24.0)
		if hour > 4.5 and hour < 7.5 and _houses > 0.15:
			play("ga_%d" % _rng.randi_range(1, 2), "MoiTruong", _rng.randf_range(0.08, 0.25), _rng.randf_range(0.94, 1.05))


## Dò quanh chỗ nghe, mỗi lượt một vòng cho nhẹ máy.
func _listen() -> void:
	var at: Vector3 = player.global_position if main.walking else main.camera.global_position
	var hits := 0
	for k in RAYS:
		var a := TAU * (k + 0.5 * (_ring % 2)) / RAYS
		var x := at.x + cos(a) * float(RINGS[_ring][0])
		var z := at.z + sin(a) * float(RINGS[_ring][0])
		if terrain.height_at(x, z) < player.sea_level - 0.15 and terrain.lake_level_at(x, z) == -INF:
			hits += 1
	_wet[_ring] = float(hits) / RAYS
	_ring = (_ring + 1) % RINGS.size()
	if _ring == 0:
		var full := 0
		var cell := Vector2i(floori(at.x / 10.0), floori(at.z / 10.0))
		for i in range(-4, 5):
			for j in range(-4, 5):
				if main._house_cells.has(cell + Vector2i(i, j)):
					full += 1
		_houses = clampf(full / 40.0, 0.0, 1.0)
	var sea := 0.0
	for i in RINGS.size():
		sea += float(_wet[i]) * float(RINGS[i][1])
	var land := 1.0 - smoothstep(0.35, 1.0, sea)
	var high := maxf(at.y - maxf(terrain.height_at(at.x, at.z), player.sea_level), 0.0) if not main.walking else 0.0
	var hush := 1.0 / (1.0 + high / 60.0) # bay cao thì tiếng dưới đất nhỏ dần
	var night: float = main.day_night.night
	var under := _covered(at)
	_goal["bien"] = pow(clampf(sea * 2.2, 0.0, 1.0), 0.6) * hush * under
	_goal["chim"] = (1.0 - night) * land * (1.0 - 0.75 * _houses) * hush * under
	_goal["de"] = night * land * (1.0 - 0.55 * _houses) * hush * under
	_goal["gio"] = clampf(0.10 + at.y / 260.0 + (0.12 if sea > 0.3 else 0.0), 0.08, 1.0) * under


## Trong hang, dưới mặt đất: tiếng ngoài trời gần như tắt.
func _covered(at: Vector3) -> float:
	return 0.15 if at.y < terrain.height_at(at.x, at.z) - 3.0 else 1.0


func _engine(delta: float) -> void:
	_goal["may_thuyen"] = 0.0
	_goal["may_ca_no"] = 0.0
	for n: String in ["may_oto", "may_xe_may", "may_xe_dien", "lip_xe_dap", "lan_banh", "truot_banh", "chay_xe"]:
		_goal[n] = 0.0
	_goal["chay_xe"] = _burning()
	if player.riding == null:
		return
	if player.riding is GymVisit: # đang tập gym
		return
	if player.riding is Vehicle:
		_car(player.riding, delta)
		return
	if not player.riding is Boat: # xe buýt: tiếng máy phát từ chính chiếc xe (scripts/traffic.gd), ở đây chỉ thêm tiếng bánh lăn
		var fast := absf(float(player.riding.get("speed")))
		_goal["lan_banh"] = 0.6 * pow(clampf(fast / 38.0, 0.0, 1.0), 1.3)
		return
	var b := player.riding as Boat
	var n := "may_ca_no" if b.key == "ca_no" else "may_thuyen"
	if not _loops.has(n):
		return
	var pull := clampf(absf(b.speed) / float(Boat.KINDS[b.key].rush), 0.0, 1.0)
	_goal[n] = 0.35 + 0.65 * pull
	var p: AudioStreamPlayer = _loops[n]
	p.pitch_scale = lerpf(p.pitch_scale, 0.85 + 0.85 * pull, 1.0 - exp(-delta * 3.0))


## Máy xe: cao độ tăng theo vòng tua, có sang số (xe điện thì tăng đều); tiếng bánh lăn theo tốc độ.
func _car(v: Vehicle, delta: float) -> void:
	_goal["truot_banh"] = v.squeal
	(_loops["truot_banh"] as AudioStreamPlayer).pitch_scale = (1.12 if v.spec.bike else 0.92) + 0.12 * v.squeal
	var on := v.state == Vehicle.DRIVING or (v.state == Vehicle.ENTERING and v._u > 0.95)
	var n: String = v.spec.sound
	if not on or not _loops.has(n):
		return
	if v.pedalled(): # líp kêu tách tách khi thôi đạp mà bánh còn lăn; đang đạp thì chỉ nghe tiếng xích rất khẽ
		var run := absf(v.speed)
		var tick: AudioStreamPlayer = _loops[n]
		tick.pitch_scale = clampf(run / 5.0, 0.35, 2.2)
		_goal[n] = clampf(run / 2.5, 0.0, 1.0) * (0.12 if v._cadence > 0.5 else 0.8) if v.grounded else 0.0
		_goal["lan_banh"] = 0.5 * pow(clampf(run / 20.0, 0.0, 1.0), 1.2) if v.grounded else 0.0
		(_loops["lan_banh"] as AudioStreamPlayer).pitch_scale = 1.1
		return
	var dead := v.sunk or v.fuel <= 0.0 or v.damage.power() <= 0.0 or not player.gear.ready_to_go() # chết máy: chỉ còn tiếng bánh lăn
	var fast := absf(v.speed)
	var gas := 0.0 if player.busy else absf(Input.get_axis("move_back", "move_forward"))
	var pull := clampf(fast * 3.6 / float(v.spec.top), 0.0, 1.0)
	var turns := pull
	if n != "may_xe_dien":
		const GEARS := [0.0, 4.5, 10.0, 17.0, 25.0, 34.0, 52.0]
		for g in GEARS.size() - 1:
			if fast >= float(GEARS[g]) and fast < float(GEARS[g + 1]):
				turns = lerpf(0.15 if g == 0 else 0.38, 0.95, (fast - float(GEARS[g])) / (float(GEARS[g + 1]) - float(GEARS[g])))
				break
		turns = turns if n == "may_oto" else pull * 0.95
	var p: AudioStreamPlayer = _loops[n]
	var low := 0.8 if n != "may_xe_dien" else 0.55
	p.pitch_scale = lerpf(p.pitch_scale, low + (1.05 if n != "may_xe_dien" else 1.1) * turns + 0.08 * gas, 1.0 - exp(-delta * 6.0))
	_goal[n] = 0.32 + 0.33 * turns + 0.35 * gas if n != "may_xe_dien" else clampf(0.12 + pull * 0.6 + gas * 0.3, 0.0, 1.0) * (1.0 if fast > 0.1 or gas > 0.0 else 0.2)
	if dead:
		_goal[n] = 0.0
	_goal["lan_banh"] = pow(clampf(fast / 38.0, 0.0, 1.0), 1.3) if v.grounded else 0.0
	var r: AudioStreamPlayer = _loops["lan_banh"]
	r.pitch_scale = 0.75 + 0.5 * clampf(fast / 38.0, 0.0, 1.0)


## Xe đang cháy gần chỗ nghe nhất: to dần khi lại gần, ngoài 45 m thì tắt.
func _burning() -> float:
	if main.fleet == null:
		return 0.0
	var ear: Vector3 = player.global_position if main.walking else main.camera.global_position
	var loud := 0.0
	for v: Vehicle in main.fleet.cars + main.fleet.extra:
		if v.damage != null and (v.damage.burning or v.damage.burnt):
			loud = maxf(loud, (1.0 if v.damage.burning else 0.45) * clampf(1.0 - v.global_position.distance_to(ear) / 45.0, 0.0, 1.0) ** 1.5)
	return loud


func _feet(delta: float) -> void:
	if player.swimming:
		var pace := Vector2(player.velocity.x, player.velocity.z).length()
		_swim -= delta * (clampf(pace / Player.SWIM, 1.0, 1.75) if pace > 0.4 else 0.35)
		if _swim <= 0.0:
			_swim = 0.95
			play("nuoc_%d" % _rng.randi_range(1, 3), "HanhDong", 0.7 if pace > 0.4 else 0.3, _rng.randf_range(0.9, 1.1))
		_air = 0.0
		return
	var air := not player.is_on_floor()
	if not air and _air > 0.25: # vừa đáp xuống
		_step(1.0)
	_air = _air + delta if air else 0.0
	var clip := player._anim.current_animation
	if air or not TOUCH.has(clip) or player.velocity.length() < 0.4:
		_gait = ""
		return
	var now := player._anim.current_animation_position / player._anim.current_animation_length
	if clip == _gait:
		for t: float in TOUCH[clip]:
			if fposmod(now - t, 1.0) < fposmod(_phase - t, 1.0) and fposmod(now - _phase, 1.0) < 0.5:
				_step({"di": 0.4, "chay_cham": 0.6, "chay": 0.85, "ngoi_di": 0.16}[clip])
	_gait = clip
	_phase = now


func _step(volume: float) -> void:
	play("chan_%s_%d" % [ground(), _rng.randi_range(1, 5)], "HanhDong", volume, _rng.randf_range(0.93, 1.07))


## Mặt dưới chân người chơi, để nơi khác hỏi (bụi lúc tiếp đất). Không có map thì coi như nền cứng.
static func under() -> String:
	return _one.ground() if is_instance_valid(_one) and is_instance_valid(_one.player) else "da"


## Mặt đang giẫm: da (đường, sân, bậc), co (cỏ, đất rừng), cat (bãi cát), go (cầu phao, bè, sàn thuyền).
func ground() -> String:
	var p := player.global_position
	if terrain.height_at(p.x, p.z) < player.sea_level - 0.3 and p.y < 2.0:
		return "go"
	var floor_body: Object = null
	for i in player.get_slide_collision_count():
		var hit := player.get_slide_collision(i)
		if hit.get_normal().y > 0.6:
			floor_body = hit.get_collider()
	if floor_body != null and main.beaches != null and main.beaches.is_ancestor_of(floor_body) and p.y < 2.5:
		return "cat"
	if floor_body == null or not (terrain.is_ancestor_of(floor_body) or (terrain.bay != null and terrain.bay.is_ancestor_of(floor_body))):
		return "da"
	if terrain.is_sand(p.x, p.z) or (terrain.bay != null and terrain.bay.is_ancestor_of(floor_body) and p.y < 1.8):
		return "cat"
	var game := Vector2(p.x, -p.z)
	var lot := _pixel(_paved, _paved_box, game)
	var tiles := _pixel(_axis, _axis_box, game) # đá lát, thảm cỏ khu trung tâm Xanh Island (kênh B = cỏ)
	if tiles.a > 0.25:
		return "co" if tiles.b > 0.5 else "da"
	if maxf(lot.r, lot.g) > 0.5:
		return "da"
	return "da" if main._road_dist(Vector2(p.x, p.z)) < 0.0 else "co"


static func _pixel(img: Image, box: Rect2, game: Vector2) -> Color:
	if img == null:
		return Color(0, 0, 0, 0)
	var c := Vector2i(int((game.x - box.position.x) / box.size.x * img.get_width()), int((box.position.y - game.y) / box.size.y * img.get_height()))
	if game.x < box.position.x or game.y > box.position.y or c.x >= img.get_width() or c.y >= img.get_height():
		return Color(0, 0, 0, 0)
	return img.get_pixelv(c)


static func _picture(path: String) -> Image:
	var img := (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	return img
