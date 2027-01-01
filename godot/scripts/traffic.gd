class_name Traffic
extends Node3D
## Xe NPC chạy trong thành phố, có người lái (người chơi yêu cầu 30/12/2026). Xe chạy theo làn đo sẵn trong data/traffic.json, traffic.f32
## (tools/traffic.py), đi bên phải, nhường nhau ở ngã tư, dừng khi có người hay xe chắn trước mặt. Từng chiếc: scripts/traffic_car.gd.
## Có một đội xe dựng sẵn lúc nạp map; chiếc nào ra xa người chơi thì được đưa về đoạn đường khác quanh đó, nên không phải tạo xe giữa lúc chơi.
## Bỏ xe NPC để so độ nặng: thêm --no-traffic.

const COUNT := [14, 22, 30] # số xe chạy cùng lúc theo mức đồ họa
const NIGHT := 0.45 # ban đêm thưa đi còn chừng này
const FULL_KM := 2.2 # quanh người chơi có ít km làn hơn mức này thì bớt xe theo tỉ lệ
const NEAR := 75.0 # m: không hiện xe gần hơn mức này
const WIDE := 215.0
const LOST := 300.0 # m: xa hơn thì cất xe
const CELL := 64.0
const BIKE := 1
const CAR := 2
const BIG := 4
## Đội xe: [kiểu, màu]. Quá nửa là xe máy, như phố thật ở Cát Bà.
const ROSTER := [["xe_tay_ga", "a8201f"], ["oto_taxi", "1fa9a0"], ["xe_so", "1f3f7a"], ["xe_tay_ga", "e4e4df"], ["xe_dien", "vang"], ["xe_so", "a8201f"],
	["oto_gam_cao", "e8e8e4"], ["xe_tay_ga", "23262b"], ["xe_con_tay", "1f4f9a"], ["oto_nho", "b3261e"], ["xe_so", "23262b"], ["xe_ga_co", "8fc0b4"],
	["xe_khach", "2f7d4f"], ["xe_tay_ga", "3a5a86"], ["oto_bon_cua", "23262b"], ["xe_so", "2f6b45"], ["xe_16_cho", "e8e8e4"], ["xe_ga_lon", "5b6066"],
	["xe_tay_ga", "c9a23a"], ["xe_tai", "2f5f9e"], ["xe_cao_cao", "d0601e"], ["oto_ban_tai", "6b7076"], ["xe_dien", "xanh"], ["xe_con_tay", "23262b"],
	["oto_taxi", "1fa9a0"], ["xe_tay_ga", "7a2230"], ["xe_so", "3a5a86"], ["xe_tay_ga", "c9ccd0"], ["oto_gam_cao", "2b3b52"],
	["xe_so", "7c5a2e"], ["xe_ga_co", "d9c8a0"], ["xe_tay_ga", "2f6b45"], ["oto_nho", "e8e8e4"], ["xe_ga_lon", "23262b"], ["xe_so", "a8201f"], ["xe_tay_ga", "1f3f7a"]]

var main: Node
var player: Player
var crowd: Crowd
var segs: Array = []
var pts := PackedVector3Array() # điểm giữa làn
var side := PackedVector3Array() # hướng sang phải
var lat := PackedFloat32Array() # xe máy đi lệch phải chừng này
var room := PackedFloat32Array() # còn lấn sang trái được
var limit := PackedFloat32Array() # m/s
var dip := PackedFloat32Array() # mặt đường chỗ xe máy cao hơn giữa làn
var run := PackedFloat32Array() # m từ đầu đoạn
var fleet: Array[TrafficCar] = [] # cả đội
var cars: Array[TrafficCar] = [] # đang ở ngoài đường
var things: Array = [] # vật cản quanh người chơi: [hệ tọa độ nghịch, nửa rộng, nửa dài, vận tốc, vật, tâm]
var held := {} # lối rẽ -> các xe đang giữ
var _grid := {} # ô 64 m -> điểm làn (đoạn * 4096 + thứ tự)
var _tick := 0
var _wait := 0.0
var _last := Vector3.INF
var _engines: Array[AudioStreamPlayer3D] = []
var _horns: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var night := false
var shared: NetScene # chơi mạng: người khác dẫn thì máy này chỉ vẽ theo
var bus_grid := {} # như _grid, cho các tuyến xe buýt (scripts/bus_lines.gd)


func build(root: Node, folk: Crowd) -> void:
	main = root
	player = root.player
	crowd = folk
	_read()
	_rng.randomize()
	if segs.is_empty():
		return
	for i in ROSTER.size():
		var paint: Variant = ROSTER[i][1] if ROSTER[i][0] == "xe_dien" else Color(ROSTER[i][1])
		var c := TrafficCar.new()
		c.name = "XeNPC_%d_%s" % [i, ROSTER[i][0]]
		c.traffic = self
		c.terrain = root.terrain
		c.road_dist = root._road_dist
		c.sea_level = player.sea_level
		c.launch(ROSTER[i][0], paint, Transform3D(Basis.IDENTITY, Vector3(0, -500, 0)))
		add_child(c)
		c.crew(crowd, i)
		c.stow()
		fleet.append(c)
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.bus = "DongCo"
		p.unit_size = 5.0
		p.max_distance = 70.0
		add_child(p)
		_engines.append(p)
	for i in 2:
		var p := AudioStreamPlayer3D.new()
		p.bus = "DongCo"
		p.unit_size = 14.0
		p.max_distance = 160.0
		add_child(p)
		_horns.append(p)


func _read() -> void:
	if not FileAccess.file_exists("res://data/traffic.json"):
		return
	segs = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic.json")).segs
	var raw := FileAccess.get_file_as_bytes("res://data/traffic.f32").to_float32_array()
	var n := raw.size() / 7
	pts.resize(n)
	side.resize(n)
	lat.resize(n)
	room.resize(n)
	limit.resize(n)
	dip.resize(n)
	run.resize(n)
	for i in n:
		pts[i] = Vector3(raw[i * 7], raw[i * 7 + 1], raw[i * 7 + 2])
		lat[i] = raw[i * 7 + 3]
		room[i] = raw[i * 7 + 4]
		limit[i] = raw[i * 7 + 5]
		dip[i] = raw[i * 7 + 6]
	for k in segs.size():
		var s: Dictionary = segs[k]
		for key: String in ["at", "n", "ok"]:
			s[key] = int(s[key])
		for key: String in ["next", "hit"]:
			s[key] = PackedInt32Array(s[key])
		var a: int = s.at
		var b: int = a + int(s.n) - 1
		for i in range(a, b + 1):
			run[i] = 0.0 if i == a else run[i - 1] + pts[i].distance_to(pts[i - 1])
			var d := pts[mini(i + 1, b)] - pts[maxi(i - 1, a)]
			side[i] = Vector3(-d.z, 0, d.x).normalized()
		s.len = run[b]
		if s.w > 0.0:
			for i in range(a, b + 1, 5):
				var c := _cell(pts[i])
				if not _grid.has(c):
					_grid[c] = PackedInt32Array()
				_grid[c].append(k * 4096 + i - a)


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


## Chỉ số điểm đứng ngay trước quãng `d` trong đoạn `k`.
func index(k: int, d: float) -> int:
	var s: Dictionary = segs[k]
	var a: int = s.at
	var last: int = a + int(s.n) - 2
	var i := clampi(a + int(d / maxf(s.len, 0.01) * (int(s.n) - 1)), a, last)
	while i < last and run[i + 1] < d:
		i += 1
	while i > a and run[i] > d:
		i -= 1
	return i


# ---------- mỗi nhịp ----------

func eye() -> Vector3:
	return player.global_position if main.walking else (main.camera as Node3D).global_position


func _physics_process(delta: float) -> void:
	_tick += 1
	if _tick % 6 == 0: # 10 lần mỗi giây
		_look_round()
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		_keep()
		_warn_people()
		_lamps()
		_sound_who()


func _process(_delta: float) -> void:
	for p in _engines:
		var c: TrafficCar = p.get_meta("xe") if p.has_meta("xe") else null
		if c == null:
			continue
		if not c in cars or not c.running():
			p.stop()
			p.remove_meta("xe")
			continue
		p.global_position = c.global_position + Vector3.UP * 0.6
		var v := absf(c.speed)
		p.pitch_scale = 0.72 + 0.75 * (fposmod(v, 4.5) / 4.5 * 0.45 + v / 18.0) if not c.electric() else 0.7 + v / 18.0
		p.volume_db = linear_to_db(0.28 + 0.4 * clampf(v / 12.0, 0.0, 1.0))


## Mọi thứ có thể chắn đường xe NPC, tính một lần cho cả đội.
func _look_round() -> void:
	things.clear()
	var at := eye()
	for c in cars:
		_thing(c)
	for v: Vehicle in main.fleet.cars:
		if v.global_position.distance_squared_to(at) < 320.0 * 320.0:
			_thing(v)
	if main.walking and player.riding == null:
		_person(player, player.velocity)
	for b in crowd.brawlers:
		_person(b, Vector3.ZERO)
	if shared != null:
		for p: NetPerson in shared.others():
			if p.standing():
				_person(p, p.velocity)
		for v: Vehicle in shared.net.client.cars.ghosts():
			_thing(v)


func _thing(v: Vehicle) -> void:
	var h: Vector3 = v.spec.half
	var t := v.global_transform.orthonormalized()
	if v.fallen or v.loose: # nằm nghiêng: lấy hình tròn
		t = Transform3D(Basis.IDENTITY, t.origin)
		h = Vector3(minf(h.z, 1.6), h.y, minf(h.z, 1.6))
	things.append([t.affine_inverse(), h.x, h.z, v.planar(), v, t.origin])


func _person(p: Node3D, v: Vector3) -> void:
	things.append([Transform3D(Basis.IDENTITY, -p.global_position), 0.55, 0.55, Vector3(v.x, 0, v.z), p, p.global_position])


## Người đi bộ trong đám đông né xe NPC như né xe người chơi.
func _warn_people() -> void:
	var at := eye()
	var close: Array[TrafficCar] = []
	for c in cars:
		if absf(c.speed) > 0.5 and c.global_position.distance_squared_to(at) < 120.0 * 120.0:
			close.append(c)
	for i in crowd._near:
		var p: Dictionary = crowd._people[i]
		p.erase("beware")
		for c in close:
			if c.global_position.distance_squared_to(p.pos) < 18.0 * 18.0:
				p["beware"] = c
				break


## Đêm bật đèn cả đội; chỉ ba chiếc gần nhất chiếu sáng thật xuống đường cho nhẹ máy.
func _lamps() -> void:
	night = main.day_night.night > 0.35
	var at := eye()
	var by := cars.duplicate()
	by.sort_custom(func(a: TrafficCar, b: TrafficCar) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for i in by.size():
		(by[i] as TrafficCar).glow(night and (by[i] as TrafficCar).running(), i < 3)


func _sound_who() -> void:
	var at := eye()
	var want := cars.filter(func(c: TrafficCar) -> bool: return c.running() and c.global_position.distance_to(at) < 65.0)
	want.sort_custom(func(a: TrafficCar, b: TrafficCar) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	want.resize(mini(want.size(), _engines.size()))
	var idle: Array[AudioStreamPlayer3D] = []
	for p in _engines:
		if p.has_meta("xe") and p.get_meta("xe") in want:
			want.erase(p.get_meta("xe"))
		else:
			idle.append(p)
	for p in idle:
		if want.is_empty():
			p.stop()
			if p.has_meta("xe"):
				p.remove_meta("xe")
			continue
		var c: TrafficCar = want.pop_front()
		var s := load("res://sounds/%s.ogg" % c.spec.sound) as AudioStreamOggVorbis
		s.loop = true
		p.stream = s
		p.set_meta("xe", c)
		p.global_position = c.global_position
		p.play(randf() * s.get_length())


func honk(c: TrafficCar) -> void:
	var p := _horns[0] if not _horns[0].playing else _horns[1]
	p.global_position = c.global_position + Vector3.UP * 0.6
	p.stream = load("res://sounds/%s.ogg" % c.spec.horn)
	p.play()


# ---------- cho xe ra, cất xe ----------

func seen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and (cam.is_position_in_frustum(p + Vector3.UP) or cam.is_position_in_frustum(p + cam.global_basis.x * 5.0) or cam.is_position_in_frustum(p - cam.global_basis.x * 5.0))


func _spots(at: Vector3) -> PackedInt32Array:
	var out := PackedInt32Array()
	var o := _cell(at)
	for i in range(-4, 5):
		for j in range(-4, 5):
			if _grid.has(o + Vector2i(i, j)):
				out.append_array(_grid[o + Vector2i(i, j)])
	return out


## Người chơi khác ở gần hơn `reach`.
func _watched(p: Vector3, reach: float) -> bool:
	return shared != null and shared.others().any(func(o: NetPerson) -> bool: return o.global_position.distance_to(p) < reach)


func _keep() -> void:
	var at := eye()
	for c: TrafficCar in cars.duplicate():
		if c.rider or c is Bus or c.puppet: # xe buýt do bus_lines.gd lo
			continue
		var far := c.global_position.distance_to(at)
		var hidden := (far > 190.0 or not seen(c.global_position)) and not _watched(c.global_position, 120.0)
		if far > LOST or hidden and (far > 220.0 or c.stuck > 20.0 and far > 40.0 or c.lost > 25.0 and far > 60.0):
			_stow(c)
	var jumped := _last.distance_to(at) > 200.0 # vừa vào game hoặc vừa dịch chuyển: cho xe hiện sẵn cả ở gần
	_last = at
	if shared != null and shared.led():
		return
	var spots := _spots(at)
	var km := spots.size() * 0.01
	var goal := int(ceilf(COUNT[clampi(main.quality_level, 0, 2)] * (NIGHT if night else 1.0) * clampf(km / FULL_KM, 0.0, 1.0)))
	var tries := 60 if jumped else 6
	var busses := cars.filter(func(c: TrafficCar) -> bool: return c is Bus).size()
	while cars.size() - busses < goal and tries > 0 and not spots.is_empty():
		tries -= 1
		var pick := spots[_rng.randi() % spots.size()]
		var k := pick / 4096
		var i: int = int(segs[k].at) + pick % 4096
		var p := pts[i]
		var d := p.distance_to(at)
		if d > WIDE or d < (22.0 if jumped else NEAR) or not jumped and (d < 175.0 and seen(p) or _watched(p, 110.0)):
			continue
		var c := _idle(int(segs[k].ok))
		if c == null or not free_at(p, 14.0 + float(c.spec.half.z)):
			continue
		cars.append(c)
		(main.fleet as Fleet).extra.append(c)
		c.start(k, run[i])


func _idle(ok: int) -> TrafficCar:
	var from := _rng.randi() % fleet.size()
	for n in fleet.size():
		var c := fleet[(from + n) % fleet.size()]
		if not c in cars and c.need() & ok and not (shared != null and shared.lent(c)):
			return c
	return null


func free_at(p: Vector3, gap: float) -> bool:
	for c in cars:
		if c.global_position.distance_to(p) < gap:
			return false
	for v: Vehicle in main.fleet.cars:
		if v.global_position.distance_to(p) < gap * 0.6:
			return false
	if shared != null and shared.net.client.cars.ghosts().any(func(v: Vehicle) -> bool: return v.global_position.distance_to(p) < gap):
		return false
	return true


func _stow(c: TrafficCar) -> void:
	cars.erase(c)
	(main.fleet as Fleet).extra.erase(c)
	c.stow()


# ---------- làn đường ----------

## Làn gần nhất cùng chiều với `way`. Trả về [đoạn, quãng, khoảng cách] hoặc [].
func snap(at: Vector3, way: Vector3, need: int, reach: float, dot := 0.7) -> Array:
	var best := []
	var far := reach
	var o := _cell(at)
	var grid := bus_grid if need > BIG else _grid
	for i in range(-1, 2):
		for j in range(-1, 2):
			for pick: int in grid.get(o + Vector2i(i, j), PackedInt32Array()):
				var k := pick / 4096
				if not int(segs[k].ok) & need:
					continue
				var a: int = int(segs[k].at) + pick % 4096
				if pts[a].distance_squared_to(at) > (reach + 11.0) * (reach + 11.0):
					continue
				for m in range(a, mini(a + 5, int(segs[k].at) + int(segs[k].n) - 1)):
					var d := pts[m].distance_to(at)
					if d < far + 1.0 and absf(pts[m].y - at.y) < 2.5:
						var dir := (pts[m + 1] - pts[m]).normalized()
						if dir.dot(way) < dot:
							continue
						var along := clampf((at - pts[m]).dot(dir), 0.0, run[m + 1] - run[m])
						var off := (pts[m] + dir * along).distance_to(at)
						if off < far:
							far = off
							best = [k, run[m] + along, off]
	return best


## Đi đâu tiếp sau đoạn `k`: ngẫu nhiên, thích đi thẳng hơn rẽ.
func choose(k: int, need: int) -> int:
	var sum := 0.0
	var open := []
	for n: int in segs[k].next:
		if int(segs[n].ok) & need:
			var w := 1.0 if absf(float(segs[n].turn)) < 30.0 else (0.8 if absf(float(segs[n].turn)) < 120.0 else 0.15)
			open.append([n, w])
			sum += w
	var r := _rng.randf() * sum
	for o: Array in open:
		r -= float(o[1])
		if r <= 0.0:
			return o[0]
	return open[-1][0] if not open.is_empty() else -1


## Xin qua ngã tư: không ai đang ở lối cắt ngang và phía bên kia còn chỗ.
func reserve(c: TrafficCar, k: int, after: int, force: bool) -> bool:
	var wait_out: Array[TrafficCar] = []
	for h: int in segs[k].hit:
		for o: TrafficCar in held.get(h, []):
			if o == c:
				continue
			if o.where(h) + float(o.spec.half.z) + float(o.spec.axle[0]) < -0.3 and (o.speed < 0.3 or force): # giữ chỗ mà còn đứng chờ ngoài vạch: phải xin lại
				wait_out.append(o)
			elif not force:
				return false
	if not force:
		for o in cars:
			if o != c and o.mode == TrafficCar.RAIL and absf(o.speed) < 1.0 and after in o.route:
				var back := o.where(after) - o.span()
				if back < c.span() + 1.5 and back > -2.0:
					return false
	for o in wait_out:
		for h: int in segs[k].hit:
			release(o, h)
	if not held.has(k):
		held[k] = []
	if not c in held[k]:
		held[k].append(c)
	return true


func release(c: TrafficCar, k := -1) -> void:
	for h: int in ([k] if k >= 0 else held.keys()):
		if held.has(h):
			held[h].erase(c)
			if held[h].is_empty():
				held.erase(h)
