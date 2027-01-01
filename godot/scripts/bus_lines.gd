class_name BusLines
extends Node3D
## Hệ thống xe buýt (người chơi yêu cầu 31/12/2026): ba tuyến chạy vòng khép kín theo data/bus.json, bus.f32 (tools/bus.py).
## Mỗi tuyến có nhiều xe chạy đều theo giờ. Xe ở xa chỉ là một con số giờ chạy; tới gần người chơi thì thành xe thật (scripts/bus.gd), đi xa lại trở về con số.
## Người chơi đứng ở trạm, bấm phím xe để lên; bảng trạm: scripts/hud_bus.gd. Trạm chờ: scripts/bus_stops.gd. Đi xe: scripts/bus_ride.gd.

const KIND := {"14": "xe_buyt_hong", "VQG": "xe_buyt_kem", "BIEN": "xe_buyt_xanh"}
const PAINT := {"14": "cf3f86", "VQG": "efe7cd", "BIEN": "79b93a"}
const HUE := {"14": Color("cf3f86"), "VQG": Color("d8362c"), "BIEN": Color("5f9e2b")}
const NAME := {"14": "Tuyến 14", "VQG": "Tuyến Vườn quốc gia", "BIEN": "Tuyến ven biển"}
## Giá vé, trả tiền mặt lúc lên xe: 14 theo catbaduky.vn, quangthangcatba.com; Vườn quốc gia theo catbaexpress.com; ven biển ESTIMATED.
const FARE := {"14": "13.000", "VQG": "30.000", "BIEN": "10.000"}
const HEADWAY := 210.0 # giây giữa hai chuyến (thật là 34 tới 45 phút, rút ngắn cho hợp trò chơi)
const POOL := {"14": 3, "VQG": 2, "BIEN": 3}
const NEAR := 175.0 # m: gần hơn thì chỉ hiện ở chỗ khuất
const WIDE := 245.0
const LOST := 330.0
const AT_STOP := 7.5 # m: đứng cách trạm chừng này thì hiện bảng

var main: Node
var player: Player
var traffic: Traffic
var lines: Array[Dictionary] = []
var places: Array[Dictionary] = [] # trạm: {name, at, lines: [[tuyến, thứ tự trạm]]}
var ride: BusRide
var _grid := {} # ô 64 m -> điểm trên tuyến, như Traffic._grid
var _wait := 0.0
var _last := Vector3.INF
var _turn := 0
var _dots := [] # xe buýt trên bản đồ, tính lại mỗi giây
var _dots_wait := 0.0
var _busy := false # màn hình đang tối


static func read() -> Dictionary:
	if not FileAccess.file_exists("res://data/bus.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/bus.json"))


func build(root: Node, on: Traffic) -> void:
	main = root
	player = root.player
	traffic = on
	var d := read()
	if d.is_empty() or traffic.segs.is_empty():
		return
	var fits: bool = d.traffic == FileAccess.get_md5("res://data/traffic.json")
	if not fits:
		push_warning("data/traffic.json đã đổi: chạy lại tools/bus.py để xe buýt nhường đường đúng ở ngã tư")
	var raw := FileAccess.get_file_as_bytes("res://data/bus.f32").to_float32_array()
	var all := raw.size() / 5
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://vehicles/xe_buyt.json"))
	for r: Dictionary in d.routes:
		lines.append(_lay(r, raw, all, fits))
	traffic.bus_grid = _grid
	var i := 0
	for l in lines:
		for k in int(POOL[l.id]):
			var c := Bus.new()
			c.name = "XeBuyt_%s_%d" % [l.id, k]
			c.lines = self
			c.line = l
			c.info = info[KIND[l.id]]
			c.traffic = traffic
			c.terrain = root.terrain
			c.road_dist = root._road_dist
			c.sea_level = player.sea_level
			c.launch(KIND[l.id], Color(PAINT[l.id]), Transform3D(Basis.IDENTITY, Vector3(0, -520, 0)))
			add_child(c)
			c.crew(traffic.crowd, i)
			c.stow()
			l.pool.append(c)
			i += 1
	_find_places()
	print("Xe buýt: %d tuyến, %d trạm, %d xe đang chạy" % [lines.size(), places.size(), lines.reduce(func(n: int, l: Dictionary) -> int: return n + (l.units as Array).size(), 0)])


## Nối đường của một tuyến vào sau các làn xe NPC, để xe buýt dùng chung cách chạy của xe NPC.
func _lay(r: Dictionary, raw: PackedFloat32Array, all: int, fits: bool) -> Dictionary:
	var t := traffic
	var l := {"id": r.id, "bit": int(r.bit), "base": t.segs.size(), "len": float(r.len), "stops": r.stops, "begin": PackedFloat32Array(), "at": PackedFloat32Array(), "time": PackedFloat32Array(),
		"lap": 0.0, "units": [], "pool": [], "fare": FARE[r.id], "end": r.end, "hub": r.hub, "pts": PackedVector3Array()}
	var first := int(r.at)
	var pts := PackedVector3Array()
	for i in range(first, first + int(r.n)):
		pts.append(Vector3(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2]))
	l.pts = pts
	var m: int = (r.segs as Array).size()
	var way := 0.0
	var begin := PackedFloat32Array()
	var ats := PackedFloat32Array()
	var times := PackedFloat32Array()
	for j in m:
		var a := int(r.segs[j][0])
		var b := int(r.segs[j][1])
		var k := t.segs.size()
		var hit := PackedInt32Array()
		if fits:
			for h: float in r.segs[j][2]:
				hit.append(int(h))
				var other: PackedInt32Array = t.segs[int(h)].hit
				other.append(k)
				t.segs[int(h)].hit = other
		begin.append(way)
		var at := t.pts.size()
		for i in range(a, b + 1):
			var step := pts[i].distance_to(pts[i - 1]) if i > a else 0.0
			var e := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
			t.pts.append(pts[i])
			t.side.append(Vector3(-e.z, 0, e.x).normalized())
			t.lat.append(0.0)
			t.dip.append(0.0)
			t.room.append(raw[all * 4 + first + i])
			t.limit.append(raw[(first + i) * 4 + 3])
			t.run.append(0.0 if i == a else t.run[-1] + step)
			if (i - a) % 5 == 0:
				var c := Traffic._cell(pts[i])
				if not _grid.has(c):
					_grid[c] = PackedInt32Array()
				_grid[c].append(k * 4096 + i - a)
			if i > a or j == 0:
				ats.append(way + t.run[-1])
		t.segs.append({"at": at, "n": b - a + 1, "ok": l.bit, "w": 0.0, "len": t.run[-1], "next": PackedInt32Array([int(l.base) + (j + 1) % m]), "hit": hit, "turn": 0.0})
		way += t.run[-1]
	l.len = way
	# Bảng giờ: mỗi điểm tới lúc giây thứ mấy, tính cả lúc đỗ trạm.
	var clock := 0.0
	var stop := 0
	var stops: Array = l.stops
	for i in pts.size():
		if i > 0:
			clock += pts[i].distance_to(pts[i - 1]) / maxf(raw[(first + i) * 4 + 3] * 0.86, 1.0)
		times.append(clock)
		while stop < stops.size() and i >= int(stops[stop].i):
			stops[stop].time = clock
			stops[stop].s = float(ats[i])
			clock += Bus.STAY + 5.0 # đỗ và hãm, lấy đà
			stop += 1
	l.lap = clock
	l.begin = begin
	l.at = ats
	l.time = times
	var n := maxi(roundi(clock / HEADWAY), 2)
	for i in n:
		(l.units as Array).append({"t": clock * i / n + 20.0, "t0": clock * i / n + 20.0, "bus": null})
	return l


func _find_places() -> void:
	for n in lines.size():
		var stops: Array = lines[n].stops
		for i in stops.size():
			var st: Dictionary = stops[i]
			var at := pole(lines[n], i)
			var here := {}
			for p in places:
				if p.name == st.name and (p.at as Vector3).distance_to(at) < 14.0:
					here = p
			if here.is_empty():
				here = {"name": st.name, "at": at, "lines": []}
				places.append(here)
			here.lines.append([n, i])
	var stands := BusStops.new()
	stands.name = "BusStops"
	add_child(stands)
	stands.build(self)


## Chỗ đứng chờ của một trạm: cột trạm, không có thì nhà chờ, không có thì mép phải của xe.
func pole(l: Dictionary, i: int) -> Vector3:
	var st: Dictionary = l.stops[i]
	for k: String in ["pole", "shed"]:
		if st.has(k):
			return Vector3(st[k][0], st[k][1], st[k][2])
	return beside(l, i, 2.4)


func beside(l: Dictionary, i: int, off: float) -> Vector3:
	var k := int(l.stops[i].i)
	return (l.pts as PackedVector3Array)[k] + heading(l, k).cross(Vector3.UP).normalized() * off


static func heading(l: Dictionary, k: int) -> Vector3:
	var p: PackedVector3Array = l.pts
	return (p[mini(k + 3, p.size() - 1)] - p[maxi(k - 3, 0)]).normalized()


# ---------- bảng giờ ----------

## Điểm trên tuyến lúc giây `t`: chỉ số và phần lẻ.
func _index(l: Dictionary, t: float) -> int:
	return clampi((l.time as PackedFloat32Array).bsearch(fposmod(t, l.lap)) - 1, 0, (l.time as PackedFloat32Array).size() - 2)


func way_at(l: Dictionary, t: float) -> float:
	var q := fposmod(t, l.lap)
	var i := _index(l, q)
	var a: float = l.time[i]
	var b: float = l.time[i + 1]
	var u := clampf((q - a) / maxf(b - a, 0.001), 0.0, 1.0) if b - a < 6.0 else float(q > b - 0.5) # quãng dài là đang đỗ trạm
	return lerpf(l.at[i], l.at[i + 1], u)


func time_at(l: Dictionary, s: float) -> float:
	var i := clampi((l.at as PackedFloat32Array).bsearch(fposmod(s, l.len)) - 1, 0, (l.at as PackedFloat32Array).size() - 2)
	return l.time[i]


## Trạm đầu tiên ở phía trước quãng `s`.
func after(l: Dictionary, s: float) -> int:
	var stops: Array = l.stops
	for i in stops.size():
		if float(stops[i].s) > s:
			return i
	return 0


## Còn mấy giây thì có xe tới trạm `i`.
func eta(l: Dictionary, i: int) -> float:
	var best := INF
	for u: Dictionary in l.units:
		var b: Bus = u.bus
		if b and (b.mode != TrafficCar.RAIL or b.dwell > 0.0 and b.next == i):
			if b.mode == TrafficCar.RAIL:
				return 0.0
			continue
		best = minf(best, fposmod(float(l.stops[i].time) - float(u.t), l.lap))
	return best


func _physics_process(delta: float) -> void:
	_wait += delta
	if _wait < 0.25:
		return
	var step := _wait
	_wait = 0.0
	_dots_wait -= step
	if _dots_wait <= 0.0:
		_dots_wait = 1.0
		_dots = _count_dots()
	var at := traffic.eye()
	var jumped := _last.distance_to(at) > 200.0
	_last = at
	var net := traffic.shared
	for l in lines:
		if net != null: # chơi mạng: bảng giờ theo giờ chung của máy chủ
			for u: Dictionary in l.units:
				if u.bus != null:
					if not (u.bus as Bus).puppet:
						_mind(l, u, u.bus, at)
					continue
				u.t = fposmod(float(u.t0) + net.now(), l.lap)
				if not net.led():
					_show(l, u, at, jumped)
			continue
		var units: Array = l.units
		var ideal := float(l.lap) / units.size()
		for u: Dictionary in units:
			var b: Bus = u.bus
			if b:
				_mind(l, u, b, at)
				continue
			var gap := INF
			for o: Dictionary in units:
				if o != u:
					gap = minf(gap, fposmod(float(o.t) - float(u.t), l.lap))
			u.t = fposmod(float(u.t) + step * clampf(1.0 + 0.4 * (gap - ideal) / ideal, 0.8, 1.2), l.lap)
			_show(l, u, at, jumped)


func _mind(l: Dictionary, u: Dictionary, b: Bus, at: Vector3) -> void:
	if b.rider or b.guest or b.afar > 0.0:
		if b.mode == TrafficCar.RAIL:
			u.t = _clock_of(l, b)
		return
	if b.mode == TrafficCar.RAIL:
		u.t = _clock_of(l, b)
	var far := b.global_position.distance_to(at)
	var hidden := (far > 230.0 or not traffic.seen(b.global_position)) and not traffic._watched(b.global_position, 140.0)
	if far > LOST or hidden and (far > 280.0 or b.stuck > 25.0 and far > 50.0 or b.lost > 30.0 and far > 60.0):
		retire(u)


func _clock_of(l: Dictionary, b: Bus) -> float:
	if b.dwell > 0.0:
		return float(l.stops[b.next].time) + maxf(Bus.STAY - b.dwell, 0.0)
	return time_at(l, b.along())


## Xe thật trở về bảng giờ.
func retire(u: Dictionary) -> void:
	var b: Bus = u.bus
	u.bus = null
	traffic.cars.erase(b)
	(main.fleet as Fleet).extra.erase(b)
	b.unit = {}
	b.afar = 0.0
	b.stow()


func _show(l: Dictionary, u: Dictionary, at: Vector3, jumped: bool) -> void:
	var s := way_at(l, u.t)
	var p: Vector3 = l.pts[clampi((l.at as PackedFloat32Array).bsearch(s), 0, (l.pts as PackedVector3Array).size() - 1)]
	var d := p.distance_to(at)
	if d > WIDE or _busy or not jumped and (d < NEAR and (d < 60.0 or traffic.seen(p)) or traffic._watched(p, 110.0)) or jumped and d < 16.0:
		return
	emerge(l, u, s)


## Đưa một chiếc trong bảng giờ ra đường ở quãng `s` (giữa xe). Trả về null nếu không còn xe hoặc chỗ đó đang có xe khác.
func emerge(l: Dictionary, u: Dictionary, s: float) -> Bus:
	var b: Bus = null
	for c: Bus in l.pool:
		if c.unit.is_empty():
			b = c
			break
	if b == null:
		return null
	var i := clampi((l.at as PackedFloat32Array).bsearch(s), 0, (l.pts as PackedVector3Array).size() - 1)
	if not traffic.free_at(l.pts[i], 13.0 + float(b.spec.half.z)):
		return null
	var front := fposmod(s + absf(float(b.spec.axle[0])), l.len)
	var j := (l.begin as PackedFloat32Array).bsearch(front, false) - 1
	b.unit = u
	u.bus = b
	traffic.cars.append(b)
	(main.fleet as Fleet).extra.append(b)
	b.start(int(l.base) + j, front - float(l.begin[j]))
	return b


func arrived(b: Bus) -> void:
	if b.guest:
		b.guest.arrived(b.next)


# ---------- người chơi ----------

func _able() -> bool:
	return main.walking and player.riding == null and not player.swimming and not player.fallen() and not _busy and main.vitals.health > 0.0


## Xe đang mở cửa ngay trước mặt.
func near_bus() -> Bus:
	if not _able():
		return null
	for l in lines:
		for b: Bus in l.pool:
			if not b.boarding() or b.dwell < 2.0:
				continue
			for i in (b.info.doors as Array).size():
				if b.to_global(b.door_out(i)).distance_to(player.global_position) < 5.0:
					return b
	return null


func near_place() -> Dictionary:
	if not _able():
		return {}
	var best := {}
	var far := AT_STOP
	for p in places:
		var d := (p.at as Vector3).distance_to(player.global_position)
		if d < far:
			far = d
			best = p
	return best


func bound(l: Dictionary, i: int) -> String:
	var stops: Array = l.stops
	for n in stops.size():
		var name_: String = stops[(i + n) % stops.size()].name
		if n > 0 and (name_ == l.hub or name_ == l.end):
			return name_
	return l.end


func prompt() -> String:
	var b := near_bus()
	if b:
		return "%s: LÊN XE BUÝT  %s, đi %s, vé %s đ tiền mặt" % [Keys.text("xe"), NAME[b.line.id], bound(b.line, b.next), b.line.fare]
	var p := near_place()
	if p.is_empty():
		return ""
	var pick: Array = p.lines[_turn % (p.lines as Array).size()]
	return "%s: đợi xe %s tới (qua nhanh thời gian chờ)%s" % [Keys.text("xe"), NAME[lines[pick[0]].id].to_lower().replace("vườn", "Vườn"), "   Bấm lại để đợi tuyến khác" if (p.lines as Array).size() > 1 else ""]


## Phím xe: đang đi thì xuống, cạnh xe mở cửa thì lên, ở trạm thì đợi chuyến kế.
func toggle() -> bool:
	if ride:
		return true
	var b := near_bus()
	if b:
		if Wallet.me and not Wallet.me.pay(fare(b.line), "Vé xe buýt " + str(NAME[b.line.id]), Wallet.CASH): # xe buýt chỉ nhận tiền mặt
			return true
		ride = BusRide.new()
		add_child(ride)
		ride.board(player, b, self)
		return true
	var p := near_place()
	if p.is_empty() or (main.fleet as Fleet).nearest() != null:
		return false
	call_bus(p)
	return true


static func fare(line: Dictionary) -> int:
	return int(str(line.fare).replace(".", ""))


## Đợi ở trạm: tối màn hình một nhịp, chuyến gần nhất chạy tới.
func call_bus(p: Dictionary) -> void:
	var pick: Array = p.lines[_turn % (p.lines as Array).size()]
	_turn += 1
	var l := lines[pick[0]]
	var i: int = pick[1]
	_busy = true
	main.hud.black_out(func() -> void:
		if traffic.shared != null and traffic.shared.led():
			traffic.shared.call_bus(pick[0], i)
		else:
			fetch(l, i)
		_busy = false
	, "Đợi xe %s…" % NAME[l.id].to_lower())


## Chuyến gần nhất tới luôn trạm `i`.
func fetch(l: Dictionary, i: int) -> void:
	var soon: Dictionary = {}
	for u: Dictionary in l.units:
		if u.bus != null and ((u.bus as Bus).guest or (u.bus as Bus).rider or (u.bus as Bus).afar > 0.0):
			continue
		if soon.is_empty() or fposmod(float(l.stops[i].time) - float(u.t), l.lap) < fposmod(float(l.stops[i].time) - float(soon.t), l.lap):
			soon = u
	if not soon.is_empty():
		_bring(l, soon, i)


## Đặt một chiếc ngay trước trạm `i`, dọn xe NPC đứng chỗ đó.
func _bring(l: Dictionary, u: Dictionary, i: int) -> Bus:
	if u.bus != null:
		retire(u)
	if (l.pool as Array).all(func(c: Bus) -> bool: return not c.unit.is_empty()): # hết xe: lấy chiếc xa nhất
		var far: Dictionary = {}
		for o: Dictionary in l.units:
			var c: Bus = o.bus
			if c and not c.guest and not c.rider and (far.is_empty() or c.global_position.distance_to(player.global_position) > (far.bus as Bus).global_position.distance_to(player.global_position)):
				far = o
		if not far.is_empty():
			retire(far)
	for back: float in [32.0, 45.0, 60.0, 20.0, 80.0, 100.0]:
		var s := fposmod(float(l.stops[i].s) - back, l.len)
		var p: Vector3 = l.pts[clampi((l.at as PackedFloat32Array).bsearch(s), 0, (l.pts as PackedVector3Array).size() - 1)]
		for c: TrafficCar in traffic.cars.duplicate():
			if not c is Bus and c.rider == null and c.global_position.distance_to(p) < 24.0:
				traffic._stow(c)
		for o: Dictionary in l.units: # xe cùng tuyến còn chắn chỗ
			if o != u and o.bus != null and not (o.bus as Bus).guest and minf((o.bus as Bus).global_position.distance_to(p), (o.bus as Bus).global_position.distance_to(l.pts[int(l.stops[i].i)])) < 24.0:
				retire(o)
		u.t = time_at(l, s)
		var b := emerge(l, u, s)
		if b:
			return b
	return null


## Đang ngồi trên xe: tới luôn trạm `i`.
func jump(r: BusRide, i: int) -> void:
	if _busy or r.bus.puppet:
		return
	_busy = true
	var l := r.bus.line
	main.hud.black_out(func() -> void:
		_busy = false
		if not is_instance_valid(r) or r.player == null or r.player.riding != r:
			return
		var b := r.bus
		for back: float in [30.0, 42.0, 56.0, 75.0, 100.0, 20.0]:
			var s := fposmod(float(l.stops[i].s) - back, l.len)
			var p: Vector3 = l.pts[clampi((l.at as PackedFloat32Array).bsearch(s), 0, (l.pts as PackedVector3Array).size() - 1)]
			for c: TrafficCar in traffic.cars.duplicate():
				if c == b or c.rider or minf(c.global_position.distance_to(p), c.global_position.distance_to(l.pts[int(l.stops[i].i)]) + (0.0 if c is Bus else 99.0)) > 24.0:
					continue
				if c is Bus:
					retire((c as Bus).unit)
				else:
					traffic._stow(c)
			var clear := not traffic.cars.any(func(c: TrafficCar) -> bool: return c != b and c.global_position.distance_to(p) < 16.0) and not (main.fleet as Fleet).cars.any(func(v: Vehicle) -> bool: return v.global_position.distance_to(p) < 9.0)
			if not clear:
				continue
			traffic.release(b)
			var front := fposmod(s + absf(float(b.spec.axle[0])), l.len)
			var j := (l.begin as PackedFloat32Array).bsearch(front, false) - 1
			if main.terrain.bay != null and main.terrain.bay.material != null:
				main.terrain.bay.follow(p, 0.0)
			b.start(int(l.base) + j, front - float(l.begin[j]))
			b.seat_free(r.seat)
			r.pick = 0
			r._yaw_was = INF
			r._process(0.0)
			player.yaw = b._yaw()
			player.snap_camera()
			_last = player.global_position
			return
	, "Đang tới %s…" % l.stops[i].name)


## Nội dung bảng góc phải (scripts/hud_bus.gd): {title, sub, hue, rows: [[chữ, chữ bên phải, sáng, đã chọn]]}.
func board() -> Dictionary:
	if ride and ride.phase in [BusRide.SIT, BusRide.RIDE]:
		var l := ride.bus.line
		var rows := []
		var from := clampi(ride.pick - 3, 0, maxi((l.stops as Array).size() - 7, 0))
		var here := ride.bus.along()
		for n in range(from, mini(from + 7, (l.stops as Array).size())):
			var i := ride.ahead(n)
			var left := fposmod(float(l.stops[i].s) - here, l.len)
			if left > float(l.len) - 6.0:
				left = 0.0
			rows.append([l.stops[i].name, "đang đỗ" if n == 0 and ride.bus.dwell > 0.0 else ("%d m" % (roundi(left / 10.0) * 10) if left < 1000.0 else "%.1f km" % (left / 1000.0)).replace(".", ","), n == ride.pick, i == ride.goal])
		return {"title": NAME[l.id], "sub": "đi " + bound(l, ride.bus.next), "hue": HUE[l.id], "rows": rows}
	var p := near_place()
	if p.is_empty():
		return {}
	var rows := []
	var list: Array = p.lines
	for n in list.size():
		var l := lines[list[n][0]]
		var t := eta(l, list[n][1])
		rows.append(["%s → %s" % [{"14": "14", "VQG": "Vườn quốc gia", "BIEN": "Ven biển"}[l.id], bound(l, list[n][1])], "đang đỗ" if t < 3.0 else ("%d giây" % (ceili(t / 10.0) * 10) if t < 60.0 else "%d phút" % roundi(t / 60.0)), n == _turn % list.size() and list.size() > 1, false])
	return {"title": "Trạm " + str(p.name), "sub": "Chuyến kế tiếp", "hue": HUE[lines[list[0][0]].id], "rows": rows}


## Chỗ các trạm, xe buýt đang chạy, cho bản đồ.
func dots() -> Array:
	return places.map(func(p: Dictionary) -> Vector2: return Vector2(p.at.x, p.at.z))


func moving() -> Array:
	return _dots


func _count_dots() -> Array:
	var out := []
	for l in lines:
		for u: Dictionary in l.units:
			var p: Vector3 = (u.bus as Bus).global_position if u.bus else l.pts[clampi((l.at as PackedFloat32Array).bsearch(way_at(l, u.t)), 0, (l.pts as PackedVector3Array).size() - 1)]
			out.append([Vector2(p.x, p.z).snappedf(1.0), HUE[l.id]])
	return out
