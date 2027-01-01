class_name NetNode
extends Node
## Autoload "Net": cửa ngõ duy nhất của phần chơi mạng. Cùng một tệp ở máy khách và máy chủ vì RPC phải khớp hai đầu.
## Máy khách: join() -> NetClient (scripts/net/client.gd). Máy chủ: scenes/server.tscn đặt `server` (scripts/net/server.gd).
## Không có địa chỉ Backend thì online() = false và game chạy một mình như cũ.

signal changed(state: int, text: String)
signal chat_got(who: int, who_name: String, text: String) # who 0: thông báo của máy chủ
signal voice_got(who: int, data: PackedByteArray)

enum {OFF, CONNECTING, CHECKING, LOADING, LIVE, LOST, MAINTENANCE, FULL, REFUSED}
const WORDS := {OFF: "", CONNECTING: "Đang kết nối…", CHECKING: "Đang xác thực…", LOADING: "Đang tải thế giới…", LIVE: "Kết nối thành công",
	LOST: "Mất kết nối với máy chủ", MAINTENANCE: "Máy chủ bảo trì", FULL: "Máy chủ đầy người", REFUSED: "Không vào được máy chủ"}
const CONFIG := ["res://may_chu.cfg", "user://may_chu.cfg"]

var state := OFF
var live := false
var token := "" # mã phiên đăng nhập, không bao giờ ghi ra log
var character := false # tài khoản đã có nhân vật trên máy chủ
var me := {} # slot, id, name, state: máy chủ báo lúc vào
var api := NetApi.new()
var world := NetWorld.new()
var server: Node # NetServer, chỉ có ở máy chủ
var client: Node # NetClient, chỉ có ở máy khách
var dtls := false
var peer: MultiplayerPeer
var _account: NetAccount
var _wait := 0.0
var _tries := 0
var _why := [] # lời từ chối của máy chủ, tới trước lúc bị ngắt


func _init() -> void:
	name = "Net"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_child(api)
	add_child(world)
	for path: String in CONFIG:
		var cfg := ConfigFile.new()
		if cfg.load(path) == OK:
			api.url = str(cfg.get_value("backend", "url", api.url)).trim_suffix("/")
			dtls = bool(cfg.get_value("backend", "dtls", dtls))
	if OS.has_environment("CATBA_BACKEND"):
		api.url = OS.get_environment("CATBA_BACKEND").trim_suffix("/")
	if api.url != "" and OS.get_environment("CATBA_USER") == "":
		_account = NetAccount.new(self) # giữ lại: Callable không giữ hộ
		Account.remote = _account.ask # màn hình đăng nhập hỏi máy chủ
	multiplayer.connected_to_server.connect(_linked)
	multiplayer.connection_failed.connect(_dropped)
	multiplayer.server_disconnected.connect(_dropped)


## Có khai báo máy chủ hay không.
func online() -> bool:
	return api.url != "" and server == null


func call_api(method: String, path: String, body := {}) -> Dictionary:
	return await api.send(method, path, body, token)


func _say(to: int, text := "") -> void:
	state = to
	live = to == LIVE
	changed.emit(to, text if text != "" else str(WORDS[to]))


# ---------- máy khách: vào, ra ----------

var _ticket := ""


## Gọi khi đã đăng nhập (token) và map đã dựng xong. true nếu đã đứng trong thế giới chung.
func join() -> bool:
	if not online() or state in [CONNECTING, CHECKING, LOADING, LIVE]:
		return live
	_why = []
	_say(CONNECTING)
	var r := await call_api("POST", "/v1/join")
	if state != CONNECTING:
		return false
	if not r.ok:
		_say({"maintenance": MAINTENANCE, "offline": MAINTENANCE, "full": FULL, "network": LOST}.get(r.error, REFUSED), str(r.message))
		return false
	var host := str(r.host)
	if host == "": # máy chủ game nằm cùng máy với Backend
		host = api.url.get_slice("://", 1).get_slice("/", 0).get_slice(":", 0)
	connect_to(host, int(r.port), str(r.ticket))
	while state in [CONNECTING, CHECKING, LOADING]:
		await get_tree().process_frame
	return live


## Chỉ để chạy thử khi chưa có màn hình đăng nhập: biến môi trường CATBA_USER, CATBA_PASS. Chưa có tài khoản thì đăng ký, chưa có nhân vật thì lấy ngoại hình đang mang.
func quick(look: Dictionary) -> bool:
	var who := {"username": OS.get_environment("CATBA_USER"), "password": OS.get_environment("CATBA_PASS")}
	if who.username == "":
		return false
	_say(CHECKING)
	_wait = 30.0
	var r := await api.send("POST", "/v1/login", who)
	if not r.ok and r.error == "wrong":
		var made := await api.send("POST", "/v1/register", who)
		r = made if made.ok or made.error != "taken" else r
	if r.ok:
		token = r.token
		character = true
		if r.character == null:
			r = await call_api("PUT", "/v1/character", {"name": OS.get_environment("CATBA_NAME"), "look": look})
	_say(OFF if r.ok else REFUSED, "" if r.ok else str(r.message))
	return r.ok


func connect_to(host: String, port: int, ticket: String) -> void:
	_ticket = ticket
	_say(CONNECTING)
	var got := NetLink.reach(host, port, dtls)
	if got[1] != OK:
		_say(LOST, "Không mở được kết nối: " + error_string(got[1]))
		return
	peer = got[0]
	multiplayer.multiplayer_peer = peer
	_wait = 12.0


func _linked() -> void:
	NetLink.patience(peer, 1)
	_say(CHECKING)
	_wait = 15.0
	hello.rpc_id(1, NetProto.VERSION, _ticket)
	_ticket = ""


func leave(to := OFF, text := "") -> void:
	if peer != null:
		var was := peer
		var polite := live and to == OFF
		peer = null # trước khi đóng: poll(), close() tự phát server_disconnected, _dropped() phải bỏ qua
		state = OFF
		live = false
		if polite:
			bye.rpc_id(1)
			multiplayer.poll()
		was.close()
		multiplayer.multiplayer_peer = null
	if client:
		client.stop()
	_say(to, text)


func _dropped() -> void:
	if server or state == OFF:
		return
	var why := _why
	leave(why[0] if not why.is_empty() else LOST, why[1] if not why.is_empty() else "")


func _process(delta: float) -> void:
	if state in [CONNECTING, CHECKING, LOADING] and peer != null:
		_wait -= delta
		if _wait <= 0.0:
			leave(LOST, "Máy chủ không trả lời")


func send_chat(text: String) -> void:
	if live:
		chat.rpc_id(1, NetProto.tidy(text, NetProto.CHAT_MAX))


func send_voice(data: PackedByteArray) -> void:
	if live and data.size() <= NetProto.VOICE_MAX:
		voice.rpc_id(1, data)


func name_of(who: int) -> String:
	var p: Variant = client.people.get(who) if client else null
	return p.who_name if p != null else "Người chơi"


## Hình của người chơi khác, null nếu đang ở xa.
func person(who: int) -> Node3D:
	return client.people.get(who) if client else null


# ---------- RPC máy khách -> máy chủ ----------
# Người gửi luôn lấy từ get_remote_sender_id(), không tin số nào do máy khách tự khai.

func _from() -> int:
	return multiplayer.get_remote_sender_id()


@rpc("any_peer", "call_remote", "reliable", 0)
func hello(version: int, ticket: String) -> void:
	if server: server.on_hello(_from(), version, ticket)

@rpc("any_peer", "call_remote", "reliable", 0)
func ready_now() -> void:
	if server: server.on_ready(_from())

@rpc("any_peer", "call_remote", "reliable", 0)
func bye() -> void:
	if server: server.on_bye(_from())

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func move(data: PackedByteArray) -> void:
	if server: server.on_move(_from(), data)

@rpc("any_peer", "call_remote", "reliable", 0)
func travel(at: Vector3) -> void:
	if server: server.on_travel(_from(), at)


@rpc("any_peer", "call_remote", "reliable", 0)
func dress(look: PackedByteArray) -> void:
	if server: server.on_dress(_from(), look)

@rpc("any_peer", "call_remote", "reliable", 2)
func chat(text: String) -> void:
	if server: server.on_chat(_from(), text)

@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
func voice(data: PackedByteArray) -> void:
	if server: server.on_voice(_from(), data)


# Ví, balo, máu, đánh nhau: scripts/net/ledger.gd.

@rpc("any_peer", "call_remote", "reliable", 0)
func pay(seq: int, tx: Dictionary) -> void:
	if server: server.ledger.on_pay(_from(), seq, tx)

@rpc("any_peer", "call_remote", "reliable", 0)
func bag_put(slots: Array, worn: String, held: String) -> void:
	if server: server.ledger.on_bag(_from(), slots, worn, held)

@rpc("any_peer", "call_remote", "reliable", 0)
func drop(id: String, n: int, at: Vector3, turn: float) -> void:
	if server: server.ledger.on_drop(_from(), id, n, at, turn)

@rpc("any_peer", "call_remote", "reliable", 0)
func pick(key: int) -> void:
	if server: server.ledger.on_pick(_from(), key)

@rpc("any_peer", "call_remote", "reliable", 0)
func body(data: PackedByteArray) -> void:
	if server: server.ledger.on_body(_from(), data)

@rpc("any_peer", "call_remote", "reliable", 0)
func hit(slot: int, kind: String, power: float, hard: bool) -> void:
	if server: server.ledger.on_hit(_from(), slot, kind, power, hard)

@rpc("any_peer", "call_remote", "reliable", 0)
func book(what: String, text: String) -> void:
	if server: server.ledger.on_book(_from(), what, text)


# Xe NPC, xe buýt, người tách khỏi đám đông: scripts/net/scene.gd.

@rpc("any_peer", "call_remote", "unreliable", 1)
func npc(data: PackedByteArray) -> void:
	if server: server.stage.on_npc(_from(), data)

@rpc("any_peer", "call_remote", "reliable", 0)
func npc_do(slot: int, what: Array) -> void:
	if server: server.stage.on_do(_from(), slot, what)

@rpc("any_peer", "call_remote", "reliable", 0)
func npc_keep(on: bool) -> void:
	if server: server.stage.on_keep(_from(), on)


# Xe: xin lái, báo chỗ đậu, bỏ xe riêng.

@rpc("any_peer", "call_remote", "reliable", 0)
func car_take(id: int, kind: String, paint: String, at: Transform3D) -> void:
	if server: server.cars.on_take(_from(), id, kind, paint, at)

@rpc("any_peer", "call_remote", "reliable", 0)
func car_park(id: int, at: Transform3D, fuel: float, dead: bool) -> void:
	if server: server.cars.on_park(_from(), id, at, fuel, dead)

@rpc("any_peer", "call_remote", "reliable", 0)
func car_drop() -> void:
	if server: server.cars.on_drop(_from())


# ---------- RPC máy chủ -> máy khách ----------

@rpc("authority", "call_remote", "reliable", 0)
func purse_is(seq: int, cash: int, bank: int, why: String, row: Dictionary) -> void:
	if client and live: client.goods.on_purse(seq, cash, bank, why, row)

@rpc("authority", "call_remote", "reliable", 0)
func bag_is(d: Dictionary) -> void:
	if client and live: client.goods.on_bag(d)

@rpc("authority", "call_remote", "reliable", 0)
func drop_is(key: int, d: Dictionary) -> void:
	if client and live: client.goods.on_drop(key, d)

@rpc("authority", "call_remote", "reliable", 0)
func drop_gone(key: int) -> void:
	if client and live: client.goods.on_drop_gone(key)

@rpc("authority", "call_remote", "reliable", 0)
func body_is(b: Array) -> void:
	if client and live: client.goods.on_body(b)

@rpc("authority", "call_remote", "reliable", 0)
func struck(slot: int, harm: float, hard: bool, kind: String, blocked: bool) -> void:
	if client and live: client.goods.on_struck(slot, harm, hard, kind, blocked)

@rpc("authority", "call_remote", "reliable", 0)
func people_are(all: Dictionary) -> void:
	Wallet.folk = all

@rpc("authority", "call_remote", "unreliable", 1)
func npc_is(slot: int, data: PackedByteArray) -> void:
	if client and live: client.scene.on_npc(slot, data)

@rpc("authority", "call_remote", "reliable", 0)
func npc_ask(slot: int, what: Array) -> void:
	if client and live: client.scene.on_ask(slot, what)

@rpc("authority", "call_remote", "reliable", 0)
func lead_is(slot: int, guests: int) -> void:
	if client and live: client.scene.on_lead(slot, guests)

@rpc("authority", "call_remote", "reliable", 0)
func car_is(c: Dictionary) -> void:
	if client and live: client.cars.on_car(c)

@rpc("authority", "call_remote", "reliable", 0)
func car_gone(id: int) -> void:
	if client and live: client.cars.on_gone(id)

@rpc("authority", "call_remote", "reliable", 0)
func car_no(id: int, why: String) -> void:
	if client and live: client.cars.on_no(id, why)

@rpc("authority", "call_remote", "reliable", 0)
func refuse(to: int, text: String) -> void:
	_why = [to, text]

@rpc("authority", "call_remote", "reliable", 0)
func welcome(info: Dictionary) -> void:
	me = info
	Account.ruled = AccountStore.ADMIN if info.admin else AccountStore.PLAYER
	world.clock = info.clock
	world.uptime = info.uptime
	world.fresh = Time.get_ticks_msec()
	_say(LOADING)
	_wait = 60.0
	if client:
		await client.enter(info)
	if state == LOADING:
		ready_now.rpc_id(1)
		_say(LIVE)

@rpc("authority", "call_remote", "reliable", 0)
func person_in(who: int, info: Dictionary) -> void:
	if client: client.on_in(who, info)

@rpc("authority", "call_remote", "reliable", 0)
func person_out(who: int) -> void:
	if client: client.on_out(who)

@rpc("authority", "call_remote", "unreliable", 1)
func snap(data: PackedByteArray) -> void:
	if client: client.on_snap(data)


@rpc("authority", "call_remote", "reliable", 0)
func place(at: Vector3, why: String) -> void:
	if client: client.on_place(at, why)


@rpc("authority", "call_remote", "reliable", 2)
func chat_line(who: int, who_name: String, text: String) -> void:
	chat_got.emit(who, who_name, text)

@rpc("authority", "call_remote", "unreliable_ordered", 3)
func voice_line(who: int, data: PackedByteArray) -> void:
	voice_got.emit(who, data)
