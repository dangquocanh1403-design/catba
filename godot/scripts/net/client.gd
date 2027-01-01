class_name NetClient
extends Node
## Phía máy khách khi đã vào game: gửi vị trí, động tác của mình; dựng và dời người chơi khác; giờ game theo máy chủ.

const RETRY := 5.0 # giây giữa hai lần tự nối lại
const TRIES := 24

var main: Node
var net: NetNode
var people := {} # slot -> NetPerson
var cars: NetCars
var goods: NetGoods
var boats: NetBoats
var scene: NetScene
var _wait := 0.0
var _list: PackedStringArray
var _was := Vector3.INF
var _look := ""
var _look_wait := 0.0
var _again := 0
var _clip_at := 0.0
var _queue: Array[NetPerson] = [] # chờ mặc quần áo, mỗi lúc một người cho khỏi khựng
var _dressing := false
var _back := -1.0 # đếm tới lần nối lại
var _tries := 0
var _clock_keep := true


func start(root: Node) -> void:
	main = root
	net = get_node("/root/Net")
	net.client = self
	net.changed.connect(_changed)
	cars = NetCars.new(root, net)
	add_child(cars)
	boats = NetBoats.new(root, net)
	add_child(boats)
	scene = NetScene.new(root, net)
	add_child(scene)
	goods = NetGoods.new(root, net)
	add_child(goods)
	add_child(NetScreen.new(net, self))
	_go()


## Cần đã đăng nhập và máy chủ đã có nhân vật, thiếu thì bổ sung rồi vào.
func _go() -> void:
	var look := CharStore.clean(main.player.look)
	if net.token == "" and not await net.quick(look):
		return
	if not net.character: # vừa tạo nhân vật ở màn hình đăng nhập
		var r := await net.call_api("PUT", "/v1/character", {"name": look.name, "look": look})
		if not r.ok:
			net.leave(NetNode.LOST if r.error == "network" else NetNode.REFUSED, str(r.message))
			return
		net.character = true
	net.join()


func _exit_tree() -> void:
	if net:
		net.leave()
		net.client = null


## Máy chủ đã nhận: về chỗ đứng lần trước, lấy giờ chung.
func enter(info: Dictionary) -> void:
	var p: Player = main.player
	_list = NetPerson.clips(p._anim)
	var look := CharStore.unpack(info.look)
	if JSON.stringify(look) != JSON.stringify(CharStore.clean(p.look)):
		p.wear(look)
	_look = JSON.stringify(CharStore.clean(p.look))
	if info.pos.is_finite():
		_stand(info.pos)
		p.yaw = info.yaw
		p._body.rotation.y = info.yaw
		p.snap_camera()
		_was = info.pos
	else:
		_was = Vector3.INF
	cars.begin(info.slot, info.cars)
	goods.begin(info)
	scene.begin(info.slot)
	_clock_keep = main.day_night.keep
	main.day_night.keep = false
	await get_tree().process_frame


func _stand(at: Vector3) -> void:
	var p: Player = main.player
	if p.riding:
		p.riding.release()
	p.stand_now()
	if main.terrain.bay != null and main.terrain.bay.material != null:
		main.terrain.bay.follow(at, 0.0)
	p.global_position = at + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.snap_camera()
	if p.vitals:
		p.vitals.placed()


func stop() -> void:
	if is_instance_valid(main) and main.is_inside_tree() and cars != null:
		cars.end()
		boats.end()
		scene.end()
	for k: int in people.keys():
		on_out(k)
	if is_instance_valid(main) and is_instance_valid(main.day_night):
		main.day_night.keep = _clock_keep


func _changed(state: int, _text: String) -> void:
	if state == NetNode.LIVE:
		_tries = 0
		_back = -1.0
	elif state in [NetNode.OFF, NetNode.REFUSED]:
		_back = -1.0
	elif state in [NetNode.LOST, NetNode.FULL, NetNode.MAINTENANCE]:
		_back = RETRY * (1.0 if state == NetNode.LOST else 3.0) if _tries < TRIES else -1.0


func retry_in() -> float:
	return _back


func again() -> void:
	_back = -1.0
	_go()


func _process(delta: float) -> void:
	if _back > 0.0:
		_back -= delta
		if _back <= 0.0:
			_tries += 1
			_go()
	if not net.live:
		return
	main.day_night.time_scale = 0.0
	main.day_night.clock = net.world.clock + (Time.get_ticks_msec() - net.world.fresh) * 0.001 * NetProto.CLOCK_RATE
	_dress_next()
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0 / NetProto.TICK
		_tell()
	_look_wait -= delta
	if _look_wait <= 0.0: # đổi quần áo, tóc, hình xăm
		_look_wait = 1.0
		var now := JSON.stringify(CharStore.clean(main.player.look))
		if now != _look:
			_look = now
			net.dress.rpc_id(1, CharStore.pack(main.player.look))


func _tell() -> void:
	var p: Player = main.player
	var at := p.global_position
	var mode := NetProto.WALK if main.walking else NetProto.AWAY
	var yaw := p._body.global_rotation.y
	var extra := PackedByteArray()
	if main.walking and p.riding:
		var r := cars.record()
		mode = r[0]
		extra = r[1]
		at = r[2]
		yaw = r[3]
	if main.walking and (not _was.is_finite() or Vector2(at.x - _was.x, at.z - _was.z).length() > 40.0): # phím địa danh, xe cứu thương, chỗ xuất hiện lần đầu
		net.travel.rpc_id(1, at)
	if main.walking:
		_was = at
	var clip: String = p._anim.current_animation if p._anim.current_animation != "" else p._anim.assigned_animation
	var now := p._anim.current_animation_position if p._anim.current_animation != "" else INF
	if p._anim.has_animation(clip) and p._anim.get_animation(clip).loop_mode == Animation.LOOP_NONE and now < _clip_at:
		_again = (_again + 1) % 4
	_clip_at = now
	var flags := _again << 6
	flags |= NetProto.F_LOW if p.crouching else 0
	flags |= NetProto.F_SWIM if p.swimming else 0
	flags |= NetProto.F_DOWN if p.fallen() else 0
	flags |= NetProto.F_GUARD if p.fight.guarding else 0
	flags |= NetProto.F_DODGE if p.fight._dodge > 0.0 else 0
	var out := NetProto.person(mode, maxi(_list.find(clip), 0), p._anim.speed_scale, flags, Time.get_ticks_msec(), at, yaw)
	out.append_array(extra)
	net.move.rpc_id(1, out)


# ---------- máy chủ báo ----------

func on_in(who: int, info: Dictionary) -> void:
	var p: NetPerson = people.get(who)
	if p == null:
		p = NetPerson.new()
		p.name = "Nguoi_%d" % who
		p.terrain = main.terrain
		p.sea_level = main.player.sea_level
		p.who_name = str(info.name)
		p.slot = who
		people[who] = p
		main.add_child(p)
	p.rename(str(info.name))
	p.who_look = CharStore.unpack(info.look)
	if not p in _queue:
		_queue.append(p)


func _dress_next() -> void:
	if _dressing or _queue.is_empty():
		return
	_dressing = true
	var p: NetPerson = _queue.pop_front()
	if is_instance_valid(p):
		p.look = p.who_look
		await CharBody.wear(p._bones, p.who_look, CharBody.OTHERS)
		if is_instance_valid(p):
			p._model.position.y = float(p._bones.get_meta("nang", 0.0))
			p.dressed = true
	await get_tree().create_timer(0.15).timeout
	_dressing = false


func on_out(who: int) -> void:
	var p: NetPerson = people.get(who)
	people.erase(who)
	if is_instance_valid(p):
		if cars.is_inside_tree():
			cars.off(p, true)
		_queue.erase(p)
		p.queue_free()


func on_snap(data: PackedByteArray) -> void:
	var i := 0
	while i + 2 + NetProto.SIZE <= data.size():
		var size: int = NetProto.SIZE + NetProto.EXTRA[data[i + 2] & 3]
		if i + 2 + size > data.size():
			return
		var p: NetPerson = people.get(data.decode_u16(i))
		if p:
			p.feed(NetProto.read(data, i + 2))
		i += 2 + size


## Máy chủ không nhận chỗ đứng vừa gửi: về chỗ cũ.
func on_place(at: Vector3, why: String) -> void:
	_was = at
	_stand(at)
	if why != "":
		main.hud.say(why, 3.0)
