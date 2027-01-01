class_name Fight
extends Node
## Đánh tay không kiểu GTA V. Chuột trái: đấm, bấm liên tiếp ra một trong các liên hoàn COMBOS; giữ: đá thẳng hất ngã, sát người thì lên gối;
## vừa bấm vừa đi ngang: móc, giữ là đá vòng; vừa bấm vừa lùi: móc lên, giữ là đá thấp; đang chạy nhanh: lao vào đấm.
## Vừa đấm, vừa thủ thế vừa đi được mọi hướng (chân bước riêng: scripts/fight_steps.gd); lúc đá chỉ nhích theo đà.
## Giữ chuột phải gần đối thủ: thủ thế, khóa mặt vào đối thủ và đỡ đòn phía trước; Space lúc thủ thế: né, đấm ngay sau khi né là phản đòn (mạnh gấp đôi).
## Các con số là luật chơi tự đặt.

## Đòn cuối của mỗi liên hoàn hất ngã đối thủ.
const COMBOS := [["dam_trai", "dam_phai", "moc_trai", "da"], ["dam_trai", "dam_phai", "moc_trai", "moc_len"], ["dam_trai", "da_thap", "dam_phai", "da_vong"], ["dam_phai", "moc_trai", "len_goi", "moc_len"], ["dam_trai", "dam_trai", "dam_phai", "da_vong"]]
## động tác -> [tốc độ phát, giây tới lúc chạm, giây cả cú, máu mất, tầm với m, khoảng cách đẹp nhất m]
const MOVES := {"dam_trai": [1.25, 0.15, 0.36, 11.0, 1.35, 0.85], "dam_phai": [1.25, 0.20, 0.46, 15.0, 1.4, 0.85],
	"moc_trai": [1.15, 0.20, 0.44, 17.0, 1.25, 0.72], "moc_len": [1.1, 0.26, 0.55, 20.0, 1.2, 0.66], "len_goi": [1.1, 0.27, 0.62, 20.0, 1.1, 0.66],
	"da": [1.1, 0.33, 0.78, 26.0, 1.75, 1.05], "da_vong": [1.1, 0.35, 0.82, 28.0, 1.6, 0.92], "da_thap": [1.15, 0.24, 0.55, 14.0, 1.45, 0.95]}
const CLOSE := 0.95 # m: gần hơn mức này thì giữ chuột là lên gối
const HOLD := 0.28 # giây giữ nút thì thành cú đá
const SEEK := 3.2 # m: tự quay về đối thủ trong tầm này
const GUARD := 0.15 # phần máu còn mất khi đỡ được
const COUNTER := 0.8 # giây sau khi né còn phản đòn được
const MOVING := 2.6 # m/s: đi được trong lúc đấm, thủ thế
const KICKING := 1.3 # m/s: nhích theo trong lúc đá
const FIST_DOWN := 5.0 # giây không đánh thì buông tay

var player: Player
var crowd: Crowd
var rivals := Callable() # người chơi khác đang ở gần (scripts/net/goods.gd)
var guarding := false
var heat := 0.0 # giây còn đứng thế thủ
var _steps: FightSteps
var _step := 0
var _combo: Array = COMBOS[0]
var _last := false # đòn chót của liên hoàn
var _want := Vector3.ZERO # hướng đang bấm đi
var _busy := 0.0
var _contact := -1.0
var _move := ""
var _striking := false # đang ra đòn (không phải đang đau, đang né)
var _power := 1.0
var _held := -1.0
var _queued := false
var _chain := 0.0
var _dodge := 0.0
var _lucky := 0.0
var _slide := Vector3.ZERO
var _aim: Vector3 = Vector3.ZERO


func _init(p: Player) -> void:
	player = p
	p.fight = self
	p._anim.add_animation_library("danh", load("res://characters/fight.res"))
	_steps = FightSteps.new()
	p.ragdoll.get_parent().add_child(_steps)
	p.ragdoll.get_parent().move_child(_steps, p.ragdoll.get_index()) # trước Ragdoll để ngã vẫn đè lên
	_steps.setup(p._anim.get_animation("di"))


signal struck # vừa bị đánh trúng: điện thoại đang cầm thì cất đi (scripts/phone.gd)
var on_phone := false # đang cầm điện thoại: không đấm, không đỡ


func _able() -> bool:
	return not on_phone and player.is_physics_processing() and player.riding == null and not player.busy and not player.swimming and not player.fallen() and player._rise.is_empty() and (player.vitals == null or player.vitals.health > 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("danh") and _able():
		_held = 0.0
	elif event.is_action_released("danh") and _held >= 0.0:
		_held = -1.0
		punch()


func punch() -> void:
	if _busy > 0.12:
		_queued = true
		return
	if Vector2(player.velocity.x, player.velocity.z).length() > 6.5: # đang chạy nhanh: lao vào
		_step = 0
		_go("dam_phai", 1.6, 5.5)
		return
	if _lucky > 0.0:
		_lucky = 0.0
		_go("dam_phai", 2.0, 2.5)
		_step = 0
		return
	if _chain <= 0.0:
		_step = 0
	if _step == 0: # mỗi lượt một liên hoàn khác lượt trước
		var others := COMBOS.filter(func(c: Array) -> bool: return c != _combo)
		_combo = others.pick_random()
	var end := _step == _combo.size() - 1
	var way := _lean()
	_go(_combo[_step] if way == 0 or end or _step % 2 == 1 else ("moc_trai" if way == 1 else "moc_len"), 1.0, 1.6, end)
	_step = (_step + 1) % _combo.size()


func kick() -> void:
	if _busy <= 0.12:
		_step = 0
		var t := target(SEEK)
		var way := _lean()
		if way != 0:
			_go("da_vong" if way == 1 else "da_thap", 1.0, 1.8)
		elif t and t.global_position.distance_to(player.global_position) < CLOSE:
			_go("len_goi", 1.0, 1.0)
		else:
			_go("da", 1.0, 1.8)


## Đang bấm đi thế nào so với đối thủ: 0 đứng yên, tiến; 1 sang ngang; 2 lùi.
func _lean() -> int:
	var t := target(SEEK)
	if t == null or _want.length() < 0.1:
		return 0
	var to := t.global_position - player.global_position
	var a := Vector2(to.x, to.z).angle_to(Vector2(_want.x, _want.z))
	return 0 if absf(a) < 0.95 else (1 if absf(a) < 2.2 else 2)


func _go(move: String, power: float, lunge: float, last := false) -> void:
	_last = last
	var m: Array = MOVES[move]
	_move = move
	_striking = true
	_power = power
	_busy = m[2]
	_contact = m[1]
	_chain = float(m[2]) + 0.55
	_queued = false
	heat = FIST_DOWN
	var t := target(SEEK)
	_aim = _want.normalized() if _want.length() > 0.1 else -player._body.global_basis.z
	_slide = _aim * lunge * 0.4
	if t:
		_aim = t.global_position - player.global_position
		_aim.y = 0.0
		var gap := _aim.length() - float(m[5])
		_aim = _aim.normalized()
		_slide = _aim * clampf(gap / float(m[1]), -1.0, 9.0) if gap < 1.9 else _aim * lunge
	player._anim.stop(true)
	player._play("danh/" + move, 0.07, m[0])
	Sounds.play("vung_tay", "HanhDong", 0.5, randf_range(0.85, 1.15) * (0.75 if _leg(move) else 1.0))


static func _leg(move: String) -> bool:
	return move.begins_with("da_") or move in ["da", "len_goi"]


## Đối thủ đáng nhắm nhất: gần và ở phía đang nhìn hoặc đang bấm đi tới.
func target(reach: float) -> Node3D:
	if crowd == null:
		return null
	var ahead := -player._body.global_basis.z
	crowd.wake(player.global_position + ahead * 0.9, 1.5) # người đứng ngay trước mặt
	var best: Node3D = null
	var score := INF
	for o: NetPerson in rivals.call() if rivals.is_valid() else []:
		var d := o.global_position - player.global_position
		var turn := ahead.angle_to(Vector3(d.x, 0, d.z)) if d.length() > 0.3 else 0.0
		if o.standing() and absf(d.y) < 1.2 and d.length() < reach and turn < 1.4 and d.length() + turn * 1.6 < score:
			score = d.length() + turn * 1.6
			best = o
	for b in crowd.brawlers:
		if b.child or not b.standing():
			continue
		var d := b.global_position - player.global_position
		if absf(d.y) > 1.2 or d.length() > reach:
			continue
		var turn := ahead.angle_to(Vector3(d.x, 0, d.z)) if d.length() > 0.3 else 0.0
		var s := d.length() + turn * (0.9 if b.mood == Brawler.FIGHT else 1.6)
		if s < score and (turn < 1.4 or b.mood == Brawler.FIGHT):
			score = s
			best = b
	return best


## Trúng đòn của người khác.
func taken(harm: float, from: Vector3, hard: bool, low := false) -> void:
	struck.emit()
	if _dodge > 0.0 or not _able():
		return
	var way := player.global_position - from
	way.y = 0.0
	way = way.normalized()
	heat = FIST_DOWN
	var front := (-player._body.global_basis.z).dot(-way) > 0.2
	if guarding and front:
		player.vitals.hurt(harm * GUARD)
		_slide = way * 0.8
		player.shake(0.08)
		Sounds.play("dam_trung", "HanhDong", 0.35, 1.3)
		return
	player.vitals.hurt(harm)
	player.shake(0.3 if hard else 0.18)
	Sounds.play("dam_trung", "HanhDong", 0.8, randf_range(0.85, 1.0))
	_slide = way * (1.6 if hard else 0.8)
	if hard or _busy <= 0.0: # cú nhẹ không cắt ngang đòn đang đánh
		_contact = -1.0
		_striking = false
		_busy = 0.34 if hard else 0.2
		player._anim.stop(true)
		player._play("danh/" + ("dau_bung" if low else ("dau_dau" if hard else "dau_nguc")), 0.05, 1.8 if low else 1.1)


## Trúng đòn của người chơi khác: máy chủ đã tính xong đỡ, né và số máu mất.
func taken_online(harm: float, from: Vector3, hard: bool, move: String, blocked: bool) -> void:
	struck.emit()
	var way := player.global_position - from
	way.y = 0.0
	way = way.normalized()
	heat = FIST_DOWN
	var on_foot := _able()
	player.vitals.hurt(harm)
	player.shake(0.08 if blocked else (0.3 if hard else 0.18))
	Sounds.play("dam_trung", "HanhDong", 0.35 if blocked else 0.8, 1.3 if blocked else 0.9)
	if blocked or not on_foot or player.vitals.health <= 0.0:
		return
	if hard:
		player.fall_down(way * 3.4 + Vector3.UP * 1.8, null)
		return
	_slide = way * 0.8
	_contact = -1.0
	_striking = false
	_busy = 0.25
	player._anim.stop(true)
	player._play("danh/" + ("dau_bung" if move in ["da_thap", "len_goi", "da"] else ("dau_dau" if move.begins_with("moc") else "dau_nguc")), 0.05, 1.3)


## Player gọi mỗi nhịp vật lý. Nhận hướng muốn đi, trả về [hướng thật, tốc độ tối đa, có được nhảy không].
func steer(dir: Vector3, delta: float) -> Dictionary:
	var way := _steer(dir, delta)
	var v := player._body.global_basis.inverse() * Vector3(player.velocity.x, 0, player.velocity.z)
	_steps.go = Vector2(v.x, -v.z)
	_steps.on = _able() and player.is_on_floor() and (guarding or _busy > 0.0 and _dodge <= 0.0 and not _kicking())
	_steps.tick(delta)
	return way


func _kicking() -> bool:
	return _leg(_move) and _striking


func _steer(dir: Vector3, delta: float) -> Dictionary:
	_want = dir
	_busy = maxf(_busy - delta, 0.0)
	_chain -= delta
	_dodge -= delta
	_lucky -= delta
	heat -= delta
	if not _able():
		_held = -1.0
		_contact = -1.0
		guarding = false
		return {"dir": dir, "top": 99.0, "free": true}
	if _held >= 0.0:
		_held += delta
		if _held > HOLD:
			_held = -1.0
			kick()
	if _queued and _busy <= 0.12:
		punch()
	if _contact >= 0.0:
		_contact -= delta
		if _contact < 0.0:
			_land()
	var foe := target(4.5) if Input.is_action_pressed("do_don") and heat > 0.0 else null
	guarding = foe != null and _busy <= 0.0
	if guarding:
		heat = maxf(heat, 1.0)
		_aim = foe.global_position - player.global_position
		_aim.y = 0.0
		if not player.busy and Input.is_action_just_pressed("nhay") and _dodge < -0.25:
			_dodge = 0.36
			_striking = false
			_busy = 0.36
			_lucky = COUNTER
			_slide = (dir.normalized() if dir.length() > 0.1 else -_aim.normalized()) * 5.0
			player._anim.stop(true)
			player._play("danh/ne", 0.05, 1.1)
			Sounds.play("vung_tay", "HanhDong", 0.3, 0.7)
	_slide = _slide.move_toward(Vector3.ZERO, delta * 14.0)
	if _busy > 0.0:
		if _dodge > 0.0:
			return {"dir": Vector3.ZERO, "top": 99.0, "free": false}
		var top := KICKING if _kicking() else (MOVING if _striking else 1.5)
		if _contact >= 0.0 and dir.dot(_aim) < 0.0: # chưa chạm đòn thì chỉ lùi chậm, khỏi đánh hụt
			top = minf(top, 1.0)
		return {"dir": dir, "top": top, "free": false}
	return {"dir": dir, "top": MOVING if guarding else 99.0, "free": not guarding}


## Phần trượt tới lúc vung đòn, lùi lúc trúng đòn.
func slide() -> Vector3:
	return _slide if _slide.length() > 0.05 else Vector3.ZERO


## Đang phải quay mặt về đâu; ZERO là theo hướng đi như thường.
func facing() -> Vector3:
	return _aim if _busy > 0.0 or guarding else Vector3.ZERO


## True khi đang diễn động tác đánh, player.gd không được đổi động tác.
func acting(flat: float) -> bool:
	if _busy > 0.0:
		return true
	if (guarding or heat > 0.0 and flat < 0.3) and player.is_on_floor():
		player._play("danh/thu_the", 0.18)
		return true
	return false


func _land() -> void:
	var m: Array = MOVES[_move]
	var t: Brawler = null
	var near := INF
	for b in crowd.brawlers if crowd else []:
		var d: Vector3 = b.global_position - player.global_position
		if b.child or not b.standing() or absf(d.y) > 1.2:
			continue
		d.y = 0.0
		if d.length() < float(m[4]) and d.length() < near and (d.length() < 0.4 or _aim.angle_to(d) < 0.9):
			near = d.length()
			t = b
	var hard := _last or _power > 1.5 or _move in ["da", "da_vong"]
	for o: NetPerson in rivals.call() if rivals.is_valid() else []:
		var d: Vector3 = o.global_position - player.global_position
		d.y = 0.0
		if o.standing() and d.length() < minf(near, float(m[4])) and (d.length() < 0.4 or _aim.angle_to(d) < 0.9):
			(player.get_node("/root/Net") as NetNode).hit.rpc_id(1, o.slot, _move, _power, hard)
			player.shake(0.16 if hard else 0.08)
			Sounds.play("dam_trung", "HanhDong", 1.0 if hard else 0.75, 0.9)
			return
	if t == null:
		return
	t.struck(float(m[3]) * _power * randf_range(0.9, 1.1), player.global_position, hard, _move)
	crowd.alarm(t)
	player.shake(0.16 if hard else 0.08)
	Sounds.play("dam_trung", "HanhDong", 1.0 if hard else 0.75, randf_range(0.8, 0.95) if hard else randf_range(0.95, 1.15))


func prompt() -> String:
	if heat <= 0.0 or crowd == null:
		return ""
	for b in crowd.brawlers:
		if b.mood == Brawler.FIGHT and b.global_position.distance_to(player.global_position) < 8.0:
			return "%s: đấm, giữ: đá (thêm đi ngang, lùi: đòn khác)   Giữ %s: đỡ   %s lúc đỡ: né" % [Keys.text("danh"), Keys.text("do_don").to_lower(), Keys.text("nhay")]
	return ""
