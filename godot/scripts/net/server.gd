class_name NetServer
extends Node
## Máy chủ game, chạy không màn hình: godot --headless --path godot res://scenes/server.tscn -- --config=server/may-chu.cfg
## Không dựng map 3D nên rất nhẹ. Giữ danh sách người chơi, kiểm tra mọi thứ máy khách gửi, chuyển tới người ở gần, lưu nhân vật qua Backend.
## Dừng an toàn: tạo tệp `dung-lai` trong thư mục dữ liệu (server/dung-may-chu). Tắt ngang thì mất nhiều nhất `save_every` giây.

const SEE := Vector2(320.0, 380.0) # m: vào tầm, ra khỏi tầm
const CLEAR := Vector2(80.0, 160.0) # m: gần hơn thì gửi đủ 15 lần mỗi giây, rồi một nửa, xa nữa thì một phần tư
const WALK_TOP := 11.0 # m/s: chạy nhanh 8,5, cộng phần dốc và mạng chậm
const RIDE_TOP := 50.0 # m/s: xe nhanh nhất 140 km/h và phần xuống dốc
const BUS_TOP := 22.0 # m/s: ngồi xe buýt, xe NPC
const SLACK := 1.5 # giây quãng đường được dồn khi mạng giật
const HOSPITAL := Vector2(-443.5, -866.0) # Godot x, z: chỗ tỉnh lại khi kiệt sức (main.gd _faint)
const EDGE := 25000.0 # m
const HIGH := Vector2(-60.0, 1500.0)
const RATES := {"move": [40.0, 25.0], "travel": [5.0, 0.5], "dress": [4.0, 0.2], "chat": [5.0, 1.0], "voice": [60.0, 50.0], "ready": [2.0, 0.1], "car": [12.0, 2.0], "goods": [20.0, 5.0], "body": [8.0, 4.0], "hit": [6.0, 4.0], "book": [6.0, 0.5], "npc": [40.0, 30.0], "npc_do": [20.0, 12.0]} # dồn được, mỗi giây

var cfg := ConfigFile.new()
var cars := NetGarage.new(self)
var ledger := NetLedger.new(self)
var stage := NetStage.new(self)
var net: NetNode
var folk := {} # peer -> người
var _slots := {} # slot -> peer
var _next := 1
var _busy := {} # peer đang chờ Backend
var _late := {} # id nhân vật -> gói lưu chưa gửi được
var _tick := 0.0
var _count := 0
var _beat := 0.0
var _save := 0.0
var _soon := 0.0
var _say := 0.0
var _worst := 0
var _log: FileAccess
var _stop := ""
var _closing := false


func _ready() -> void:
	net = get_node("/root/Net")
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--config="):
			path = a.get_slice("=", 1)
	if path != "" and cfg.load(_place(path)) != OK:
		_die("Không đọc được cấu hình " + path)
		return
	var dir := _place(str(_opt("du_lieu", "dir", "user://may-chu")))
	DirAccess.make_dir_recursive_absolute(dir)
	_stop = dir.path_join("dung-lai")
	DirAccess.remove_absolute(_stop)
	_log = FileAccess.open(dir.path_join("game-%s.log" % Time.get_date_string_from_system()), FileAccess.READ_WRITE)
	if _log == null:
		_log = FileAccess.open(dir.path_join("game-%s.log" % Time.get_date_string_from_system()), FileAccess.WRITE)
	else:
		_log.seek_end()
	net.server = self
	if not OS.has_environment("CATBA_BACKEND"): # có thì net.gd đã đọc rồi
		net.api.url = str(_opt("backend", "url", "http://127.0.0.1:8787")).trim_suffix("/")
	net.api.key = OS.get_environment("CATBA_SERVER_KEY")
	if net.api.key == "":
		net.api.key = FileAccess.get_file_as_string(_place(str(_opt("backend", "key_file", dir.path_join("khoa-may-chu.txt"))))).strip_edges()
	if net.api.key == "":
		_die("Chưa có khóa máy chủ. Chạy Backend trước, nó tự tạo khoa-may-chu.txt")
		return
	net.world.clock = Time.get_unix_time_from_datetime_string(NetProto.CLOCK_START) - 7 * 3600.0
	net.world.most = int(_opt("may_chu", "max_players", 50))
	var api := multiplayer as SceneMultiplayer
	api.server_relay = false # máy khách không nói chuyện thẳng với nhau, không biết địa chỉ nhau
	var port := int(_opt("may_chu", "port", 24600))
	var got := NetLink.listen(port, str(_opt("may_chu", "bind", "*")), net.world.most + 8, _place(str(_opt("may_chu", "cert", ""))), _place(str(_opt("may_chu", "cert_key", ""))))
	if got[1] != OK:
		_die("Không mở được cổng %d: %s" % [port, error_string(got[1])])
		return
	net.peer = got[0]
	multiplayer.multiplayer_peer = net.peer
	multiplayer.peer_connected.connect(_came)
	multiplayer.peer_disconnected.connect(_went)
	note("Máy chủ mở ở cổng UDP %d, tối đa %d người" % [port, net.world.most])


## Đường dẫn tương đối tính từ thư mục chứa `godot/` và `server/`: Godot tự chuyển vào thư mục dự án khi chạy với --path.
func _place(path: String) -> String:
	return path if path == "" or path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join("..").path_join(path).simplify_path()


func _opt(part: String, key: String, other: Variant) -> Variant:
	return cfg.get_value(part, key, other)


func _die(text: String) -> void:
	note("LỖI: " + text)
	get_tree().quit(1)


func note(text: String) -> void:
	var line := "%s %s" % [Time.get_datetime_string_from_system(), text]
	print(line)
	if _log:
		_log.store_line(line)
		_log.flush()


# ---------- vào, ra ----------

func _came(who: int) -> void:
	NetLink.patience(net.peer, who)
	folk[who] = {"live": false, "since": Time.get_ticks_msec(), "char": "", "use": {}, "strikes": 0.0, "ip": NetLink.address(net.peer, who)}


func _went(who: int) -> void:
	_busy.erase(who)
	if not folk.has(who):
		return
	var p: Dictionary = folk[who]
	folk.erase(who)
	if p.char == "":
		return
	_slots.erase(p.slot)
	cars.left(p)
	_keep(p)
	ledger.close(p)
	ledger.tell_people()
	for o: int in folk:
		if folk[o].get("near", {}).has(p.slot):
			folk[o].near.erase(p.slot)
			net.person_out.rpc_id(o, p.slot)
	if p.live:
		_tell("%s đã rời thế giới" % p.name)
	note("RA %s %s, còn %d người" % [p.char, p.account, _online()])
	_flush()


func _online() -> int:
	return _slots.size()


func kick(who: int, state: int, text: String) -> void:
	if not folk.has(who):
		return
	note("NGẮT %s: %s" % [folk[who].get("char", folk[who].ip) if folk[who].char != "" else folk[who].ip, text])
	net.refuse.rpc_id(who, state, text)
	NetLink.cut(net.peer, who)


func on_hello(who: int, version: int, ticket: String) -> void:
	if not folk.has(who) or folk[who].char != "" or _busy.has(who):
		return
	if version != NetProto.VERSION:
		kick(who, NetNode.REFUSED, "Phiên bản game khác máy chủ, hãy cập nhật game")
		return
	if bool(_opt("may_chu", "maintenance", false)) or _closing:
		kick(who, NetNode.MAINTENANCE, NetNode.WORDS[NetNode.MAINTENANCE])
		return
	_busy[who] = true
	var r: Dictionary = await net.api.send("POST", "/v1/server/redeem", {"ticket": ticket.left(100)})
	if not _busy.has(who) or not folk.has(who): # đã bỏ đi trong lúc chờ
		return
	_busy.erase(who)
	if not r.ok:
		kick(who, NetNode.REFUSED, str(r.message))
		return
	for o: int in folk.keys(): # một tài khoản chỉ vào một nơi
		if folk[o].get("account", "") == r.account.id:
			kick(o, NetNode.REFUSED, "Tài khoản vừa vào game ở nơi khác")
			r.character.state = _state(folk[o]) # chỗ đứng mới nhất, chưa kịp lưu
			_went(o)
	if _online() >= net.world.most:
		kick(who, NetNode.FULL, "Máy chủ đầy người (%d/%d)" % [_online(), net.world.most])
		return
	if _late.has(r.character.id):
		r.character.state = _late[r.character.id].state
	while _slots.has(_next) or _next == 0:
		_next = (_next + 1) % 40000
	var p: Dictionary = folk[who]
	var old: Variant = r.character.state.get("pos")
	var at := Vector3.INF
	if old is Array and old.size() == 3:
		at = Vector3(float(old[0]), float(old[1]), float(old[2]))
	if not _inside(at):
		at = Vector3.INF
	p.merge({"slot": _next, "account": str(r.account.id), "admin": r.account.get("admin") == true, "char": str(r.character.id), "name": NetProto.tidy(str(r.character.name), 20), "look": CharStore.pack(r.character.look),
		"pos": at, "yaw": float(r.character.state.get("yaw", 0.0)), "rec": PackedByteArray(), "near": {}, "pace": {}, "budget": 0.0, "at": 0, "dirty": false}, true)
	ledger.open(p, r.character.state)
	_slots[_next] = who
	_next = (_next + 1) % 40000
	note("VÀO %s %s slot %d, %d người" % [p.char, p.account, p.slot, _online()])
	var info := ledger.welcome(p)
	info.merge({"slot": p.slot, "account": p.account, "id": p.char, "admin": p.admin, "name": p.name, "look": p.look, "pos": p.pos, "yaw": p.yaw, "clock": net.world.clock, "uptime": net.world.uptime, "cars": cars.list(), "online": _online(), "most": net.world.most})
	p.knew = ledger.drops.keys()
	net.welcome.rpc_id(who, info)


func on_ready(who: int) -> void:
	if not _may(who, "ready") or folk[who].live:
		return
	folk[who].live = true
	ledger.tell_people()
	for k: int in ledger.drops:
		if not folk[who].knew.has(k):
			net.drop_is.rpc_id(who, k, ledger.drops[k])
	for c: Dictionary in cars.list(): # xe đổi chỗ trong lúc người này đang tải
		net.car_is.rpc_id(who, c)
	folk[who].at = Time.get_ticks_msec()
	net.world.online = _online()
	net.world.sync.set_visibility_for(who, true)
	_tell("%s đã vào thế giới" % folk[who].name)


func on_bye(who: int) -> void:
	if folk.has(who):
		NetLink.cut(net.peer, who)


# ---------- kiểm tra ----------

## Người này đã xác thực và chưa gọi `what` quá dày.
func _may(who: int, what: String) -> bool:
	var p: Variant = folk.get(who)
	if p == null or p.char == "":
		return false
	var now := Time.get_ticks_msec()
	var r: Array = RATES[what]
	var u: Array = p.use.get(what, [r[0], now])
	u[0] = minf(r[0], u[0] + (now - u[1]) * 0.001 * r[1])
	u[1] = now
	p.use[what] = u
	if u[0] < 1.0:
		_strike(who, 0.2, "gửi %s quá dày" % what)
		return false
	u[0] -= 1.0
	return true


## Cộng điểm bất thường, tự giảm 1 điểm mỗi 3 giây; quá 20 thì ngắt.
func _strike(who: int, n: float, why: String) -> void:
	var p: Dictionary = folk[who]
	if p.strikes < 1.0:
		note("BẤT THƯỜNG %s: %s" % [p.char, why])
	p.strikes += n
	if p.strikes > 20.0:
		kick(who, NetNode.REFUSED, "Bị ngắt vì dữ liệu gửi lên bất thường")


func _inside(at: Vector3) -> bool:
	return at.is_finite() and absf(at.x) < EDGE and absf(at.z) < EDGE and at.y > HIGH.x and at.y < HIGH.y


func on_move(who: int, data: PackedByteArray) -> void:
	if not _may(who, "move") or not folk[who].live:
		return
	var p: Dictionary = folk[who]
	if not NetProto.valid(data):
		_strike(who, 2.0, "gói vị trí sai dạng")
		return
	var at := NetProto.at(data)
	var now := Time.get_ticks_msec()
	if not _inside(at):
		_strike(who, 2.0, "ra ngoài bản đồ")
		return
	if data[0] == NetProto.AWAY:
		if not p.admin:
			_strike(who, 0.5, "bay mà không phải admin")
			return
		data.encode_s32(6, roundi(p.pos.x * 100.0) if p.pos.is_finite() else 0) # bay xem map: không lộ, không đổi chỗ đứng
		p.rec = data
		p.at = now
		return
	if data[0] in [NetProto.RIDE, NetProto.SEAT] and not cars.allows(who, data, at):
		return
	if p.pos.is_finite():
		var top := RIDE_TOP if data[0] != NetProto.WALK or now < int(p.get("flung", 0)) else WALK_TOP
		if data[0] in [NetProto.RIDE, NetProto.SEAT] and data.decode_u16(18) >= NetProto.NPC:
			top = BUS_TOP
		if data[0] != NetProto.WALK:
			p.flung = now + 4000 # vừa văng, vừa nhảy khỏi xe còn đà
		p.budget = minf(p.budget + top * (now - p.at) * 0.001, top * SLACK)
		var way := Vector2(at.x - p.pos.x, at.z - p.pos.z).length()
		if way > p.budget + 1.0 or at.y - p.pos.y > 15.0 + p.budget:
			p.at = now
			_strike(who, 1.0, "nhảy %.0f m" % way)
			if now - int(p.get("back", 0)) > 500:
				p.back = now
				net.place.rpc_id(who, p.pos, "")
			return
		p.budget -= way
		p.odo += way
	p.at = now
	p.pos = at
	p.yaw = data.decode_u16(16) / 65535.0 * TAU
	p.rec = data
	cars.moved(p, data, at)
	ledger.watch(p, data)
	p.dirty = true


## Người thường chỉ được: chỗ xuất hiện lần đầu, tỉnh lại ở bệnh viện (mỗi phút một lần). Admin đi đâu cũng được. Quyền lấy từ Backend.
func on_travel(who: int, at: Vector3) -> void:
	if not _may(who, "travel") or not folk[who].live or not _inside(at):
		return
	var p: Dictionary = folk[who]
	if p.pos.is_finite() and not p.admin:
		var now := Time.get_ticks_msec()
		if Vector2(at.x, at.z).distance_to(HOSPITAL) > 30.0 or p.body[0] > 0.0 or now - int(p.get("faint", -20000)) < 20000:
			_strike(who, 1.0, "dịch chuyển mà không phải admin")
			net.place.rpc_id(who, p.pos, "Chỉ tài khoản admin được dịch chuyển")
			return
		p.faint = now
	if p.body[0] <= 0.0:
		ledger.wake(who)
	p.pos = at
	p.budget = WALK_TOP
	p.at = Time.get_ticks_msec()
	p.dirty = true


func on_dress(who: int, look: PackedByteArray) -> void:
	if not _may(who, "dress") or look.size() > 8192:
		return
	var p: Dictionary = folk[who]
	var fresh := CharStore.unpack(look) # clean() bỏ mọi thứ lạ, tên sai thì thành rỗng
	p.look = CharStore.pack(fresh)
	if fresh.name != "":
		p.name = fresh.name
	p.dressed = true
	p.dirty = true
	for o: int in folk:
		if folk[o].get("near", {}).has(p.slot):
			net.person_in.rpc_id(o, p.slot, _card(p))


func on_chat(who: int, text: String) -> void:
	if not _may(who, "chat") or not folk[who].live:
		return
	text = NetProto.tidy(text, NetProto.CHAT_MAX)
	if text != "":
		for o: int in folk:
			if folk[o].live:
				net.chat_line.rpc_id(o, folk[who].slot, folk[who].name, text)


func on_voice(who: int, data: PackedByteArray) -> void:
	if data.size() > NetProto.VOICE_MAX or not _may(who, "voice") or not folk[who].live:
		return
	var at: Vector3 = folk[who].pos
	for o: int in folk:
		if o != who and folk[o].live and folk[o].pos.distance_to(at) < 35.0:
			net.voice_line.rpc_id(o, folk[who].slot, data)


func _tell(text: String) -> void:
	for o: int in folk:
		if folk[o].live:
			net.chat_line.rpc_id(o, 0, "", text)


# ---------- mỗi nhịp ----------

func _card(p: Dictionary) -> Dictionary:
	return {"name": p.name, "look": p.look}


func _process(delta: float) -> void:
	if net == null or net.peer == null:
		return
	net.world.uptime += delta
	net.world.clock += delta * NetProto.CLOCK_RATE
	_tick += delta
	if _tick >= 1.0 / NetProto.TICK:
		_tick = fmod(_tick, 1.0 / NetProto.TICK)
		var t := Time.get_ticks_usec()
		_count += 1
		if _count % 4 == 0:
			_look_round()
		if _count % NetProto.TICK == 0:
			stage.choose()
		_send()
		_worst = maxi(_worst, Time.get_ticks_usec() - t)
	_beat -= delta
	if _beat <= 0.0:
		_beat = 4.0
		_each_beat()
	_save += delta
	if _save >= float(_opt("du_lieu", "save_every", 60.0)):
		_save = 0.0
		for o: int in folk:
			if folk[o].get("dirty", false):
				_keep(folk[o])
		_flush()
	_soon += delta
	if _soon >= 3.0: # vừa có giao dịch tiền, đồ: lưu sớm
		_soon = 0.0
		var hot := folk.values().filter(func(q: Dictionary) -> bool: return q.get("soon", false))
		for q: Dictionary in hot:
			_keep(q)
		if not hot.is_empty():
			_flush()
	_say += delta
	if _say >= float(_opt("du_lieu", "stats_every", 60.0)):
		_say = 0.0
		note("SỐ LIỆU người %d, nhịp nặng nhất %.1f ms, RAM %s, CPU %.0f%%" % [_online(), _worst / 1000.0, _ram(), _cpu()])
		_worst = 0


## Ai thấy ai. Chỉ người trong tầm mới nhận dữ liệu của nhau.
func _look_round() -> void:
	for a: int in folk:
		var p: Dictionary = folk[a]
		if not p.live or not p.pos.is_finite():
			continue
		for b: int in folk:
			var q: Dictionary = folk[b]
			if a == b or not q.live or not q.pos.is_finite():
				continue
			var had: bool = p.near.has(q.slot)
			var seen: bool = q.rec.size() > 0 and q.rec[0] != NetProto.AWAY and p.pos.distance_squared_to(q.pos) < pow(SEE.y if had else SEE.x, 2.0)
			if seen:
				var far: float = p.pos.distance_to(q.pos)
				p.pace[q.slot] = 1 if far < CLEAR.x else (2 if far < CLEAR.y else 4)
			if seen and not had:
				p.near[q.slot] = b
				net.person_in.rpc_id(a, q.slot, _card(q))
			elif had and not seen:
				p.near.erase(q.slot)
				net.person_out.rpc_id(a, q.slot)


func _send() -> void:
	var head := PackedByteArray([0, 0])
	for a: int in folk:
		var p: Dictionary = folk[a]
		if not p.live or p.near.is_empty():
			continue
		var out := PackedByteArray()
		for s: int in p.near:
			var q: Variant = folk.get(p.near[s])
			if q == null or (_count + s) % int(p.pace.get(s, 1)) != 0:
				continue
			head.encode_u16(0, s)
			out.append_array(head)
			out.append_array(q.rec)
			if out.size() > 1100: # vừa một gói UDP
				net.snap.rpc_id(a, out)
				out = PackedByteArray()
		if not out.is_empty():
			net.snap.rpc_id(a, out)


func _each_beat() -> void:
	var now := Time.get_ticks_msec()
	for o: int in folk.keys():
		var p: Dictionary = folk[o]
		p.strikes = maxf(p.strikes - 4.0 / 3.0, 0.0)
		if p.char == "" and now - p.since > 15000 or p.char != "" and not p.live and now - p.since > 300000:
			kick(o, NetNode.LOST, "Quá giờ xác thực")
	net.world.online = _online()
	cars.tidy()
	ledger.tidy()
	if FileAccess.file_exists(_stop):
		shut("Máy chủ tắt để bảo trì")
		return
	var r: Dictionary = await net.api.send("POST", "/v1/server/beat", _status("bao_tri" if bool(_opt("may_chu", "maintenance", false)) else "mo"))
	if not r.ok:
		note("Backend không trả lời: " + str(r.message))
	elif r.get("world") is Dictionary and net.world.uptime < 30.0: # vừa khởi động: giờ game chạy tiếp từ lần trước
		net.world.clock = maxf(net.world.clock, float(r.world.get("clock", 0.0)))


func _status(state: String) -> Dictionary:
	var s := {"name": str(_opt("may_chu", "name", "cat-ba-1")), "host": str(_opt("may_chu", "public_host", "")), "port": int(_opt("may_chu", "port", 24600)), "online": _online(), "max": net.world.most, "state": state}
	if net.world.uptime > 30.0 or state == "tat":
		s.world = {"clock": net.world.clock}
	return s


# ---------- lưu ----------

func _state(p: Dictionary) -> Dictionary:
	var s := ledger.state(p) if p.get("purse") != null else {}
	if not p.pos.is_finite():
		return s
	s.merge({"pos": [snappedf(p.pos.x, 0.01), snappedf(p.pos.y, 0.01), snappedf(p.pos.z, 0.01)], "yaw": snappedf(p.yaw, 0.001)}, true)
	return s


func _keep(p: Dictionary) -> void:
	p.dirty = false
	p.soon = false
	if p.get("purse") == null:
		return
	var s := {"id": p.char, "state": _state(p)}
	if p.get("dressed", false):
		s.look = CharStore.unpack(p.look)
		s.name = p.name
	_late[p.char] = s


## Gửi mọi gói đang chờ. Backend tắt thì giữ lại, lần sau gửi tiếp.
func _flush() -> void:
	if _late.is_empty():
		return
	var sent := _late.duplicate()
	var r: Dictionary = await net.api.send("POST", "/v1/server/save", {"characters": sent.values()})
	if not r.ok:
		note("CHƯA LƯU ĐƯỢC %d nhân vật: %s" % [sent.size(), r.message])
		return
	for id: String in sent:
		if is_same(_late.get(id), sent[id]):
			_late.erase(id)


func shut(text: String) -> void:
	if _closing:
		return
	_closing = true
	note("Đang dừng: " + text)
	for o: int in folk.keys():
		if folk[o].char != "":
			_keep(folk[o])
		kick(o, NetNode.MAINTENANCE, text)
	await _flush()
	await net.api.send("POST", "/v1/server/beat", _status("tat"))
	net.peer.close()
	DirAccess.remove_absolute(_stop)
	note("Đã dừng")
	get_tree().quit()


## Tệp trong /proc báo độ dài 0 nên get_file_as_string đọc ra rỗng, phải đọc thẳng. Không phải Linux thì rỗng.
func _proc(what: String) -> String:
	var f := FileAccess.open("/proc/self/" + what, FileAccess.READ)
	return f.get_buffer(4096).get_string_from_utf8() if f != null else ""


func _ram() -> String:
	for line in _proc("status").split("\n"):
		if line.begins_with("VmRSS:"):
			return "%d MB" % (int(line.get_slice(":", 1)) / 1024)
	return "%d MB" % (OS.get_static_memory_usage() / 1048576)


var _cpu_was := [0, 0]


## % một nhân CPU từ lần hỏi trước (chỉ Linux).
func _cpu() -> float:
	var f := _proc("stat").get_slice(") ", 1).split(" ")
	if f.size() < 14:
		return 0.0
	var used := int(f[11]) + int(f[12]) # 1/100 giây
	var now := Time.get_ticks_msec()
	var out := (used - int(_cpu_was[0])) * 1000.0 / maxf(now - int(_cpu_was[1]), 1.0)
	_cpu_was = [used, now]
	return out
