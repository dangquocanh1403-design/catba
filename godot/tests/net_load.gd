extends SceneTree
## Người chơi giả cho bài thử tải (tests/check_load.sh): mỗi người một kết nối ENet thật, một vé vào game thật, gửi vị trí 15 lần mỗi giây; không dựng map.
## Chỉ để đo máy chủ, không bao giờ dùng trong game. Một phần tư đi xe máy, còn lại đi bộ; tất cả quanh một chỗ (trường hợp nặng nhất) hoặc rải ra (--wide).

const STEP := 12.0 # giây mỗi bậc, 7 giây cuối mới đo


class Bot extends Node:
	var net: NetNode
	var cars := self
	var goods := self
	var scene := self
	var people := {}
	var got := 0
	var bytes := 0
	var pulled := 0
	var at := Vector3.ZERO
	var mid := Vector3.ZERO
	var turn := 0.0
	var wheels := false
	var wait := 0.0
	var list: PackedByteArray

	func enter(_i: Dictionary) -> void: pass
	func stop() -> void: people.clear()
	func on_in(w: int, _i: Dictionary) -> void: people[w] = true
	func on_out(w: int) -> void: people.erase(w)
	func on_car(_c: Dictionary) -> void: pass
	func on_gone(_i: int) -> void: pass
	func on_no(_i: int, _w: String) -> void: pass
	func on_purse(_s: int, _c: int, _b: int, _w: String, _r: Dictionary) -> void: pass
	func on_bag(_d: Dictionary) -> void: pass
	func on_drop(_k: int, _d: Dictionary) -> void: pass
	func on_drop_gone(_k: int) -> void: pass
	func on_body(_b: Array) -> void: pass
	func on_struck(_s: int, _h: float, _d: bool, _k: String, _b: bool) -> void: pass
	func on_npc(_s: int, d: PackedByteArray) -> void: bytes += d.size()
	func on_ask(_s: int, _w: Array) -> void: pass
	func on_lead(slot: int, _n: int) -> void: lead = slot == int(net.me.slot) and _n > 0
	var lead := false
	func on_place(_a: Vector3, _w: String) -> void: pulled += 1

	func on_snap(d: PackedByteArray) -> void:
		bytes += d.size()
		var i := 0
		while i + 2 + NetProto.SIZE <= d.size():
			i += 2 + NetProto.SIZE + NetProto.EXTRA[d[i + 2] & 3]
			got += 1

	func _process(delta: float) -> void:
		if not net.live:
			return
		wait -= delta
		if wait > 0.0:
			return
		if at == Vector3.ZERO:
			at = mid
			net.travel.rpc_id(1, at)
			if wheels:
				net.car_take.rpc_id(1, NetProto.OWN + int(net.me.slot), "xe_so", "do", Transform3D(Basis.IDENTITY, at))
			wait = 1.5
			return
		wait = maxf(wait + 1.0 / NetProto.TICK, 0.0)
		turn += (0.45 if wheels else 0.3) / NetProto.TICK
		at = mid + Vector3(sin(turn), 0, cos(turn) - 1.0) * (20.0 if wheels else 8.0)
		var b := NetProto.person(NetProto.RIDE if wheels else NetProto.WALK, 3, 1.0, 0, Time.get_ticks_msec(), at, turn)
		if wheels:
			b.append_array(PackedByteArray([0, 0, 0, 0, 0, 0, 0, 20, 1, 0]))
			b.encode_u16(18, NetProto.OWN + int(net.me.slot))
		net.move.rpc_id(1, b)
		if lead and Engine.get_process_frames() % 2 == 0: # gói xe NPC nặng như thật
			var c := PackedByteArray()
			c.resize(3 + 18 * 30)
			net.npc.rpc_id(1, c)


var bots: Array[Bot] = []


func _initialize() -> void:
	var tokens := FileAccess.get_file_as_string(OS.get_environment("CATBA_TOKENS")).strip_edges().split("\n")
	var wide := OS.get_cmdline_user_args().has("--wide")
	var steps := Array(OS.get_environment("CATBA_STEPS").split(" ")).map(func(t: String) -> int: return int(t))
	await process_frame
	for most: int in steps:
		while bots.size() < most:
			var i := bots.size()
			var home := Node.new()
			home.name = "May%d" % i
			root.add_child(home)
			set_multiplayer(SceneMultiplayer.new(), home.get_path())
			var b := Bot.new()
			b.wheels = i % 4 == 0
			var r := (1500.0 if wide else 60.0) * sqrt(fposmod(i * 0.618, 1.0))
			b.mid = Vector3(r * cos(i * 2.4), 5.0, 500.0 + r * sin(i * 2.4))
			b.turn = 0.0
			b.net = NetNode.new()
			home.add_child(b.net)
			home.add_child(b)
			b.net.client = b
			b.net.token = tokens[i]
			b.net.join()
			bots.append(b)
			await create_timer(0.11).timeout # Backend nhận 10 lần gọi mỗi giây từ một địa chỉ
		await create_timer(STEP - 7.0).timeout
		for b in bots:
			b.got = 0
			b.bytes = 0
			b.pulled = 0
		print("ĐO %d" % most)
		var t := Time.get_ticks_usec()
		var slow := 0
		var last := t
		while Time.get_ticks_usec() - t < 7_000_000:
			await process_frame
			slow = maxi(slow, Time.get_ticks_usec() - last)
			last = Time.get_ticks_usec()
		var live := bots.filter(func(b: Bot) -> bool: return b.net.live)
		var got := 0
		var bytes := 0
		var seen := 0
		var pulled := 0
		for b: Bot in live:
			got += b.got
			bytes += b.bytes
			seen += b.people.size()
			pulled += b.pulled
		print("BẬC %d: vào được %d, mỗi người thấy %.0f người, nhận %.1f lần/giây mỗi người thấy, tải về %.0f KB/giây mỗi người, tổng máy chủ gửi %.1f Mbit/giây, bị kéo lại %d lần, máy thử khựng nhất %d ms" % [most, live.size(), seen / maxf(live.size(), 1), got / 7.0 / maxf(seen, 1), bytes / 7168.0 / maxf(live.size(), 1), bytes * 8.0 / 7.0e6, pulled, slow / 1000])
	for b in bots:
		b.net.leave()
	await create_timer(0.5).timeout
	quit()
