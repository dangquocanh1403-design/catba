class_name NetPerson
extends Player
## Người chơi khác đang trực tuyến: cùng bộ xương, động tác, quần áo với người chơi, nhưng đi theo dữ liệu máy chủ gửi về.

const DELAY := 0.13 # giây xem trễ, để giữa hai gói luôn có chỗ nội suy; người ở xa nhận thưa hơn thì trễ hơn
const FAR_NAME := 30.0 # m

var who_name := ""
var who_look := {}
var dressed := false
var _list: PackedStringArray
var _log := [] # [giờ người gửi (giây), gói đã đọc]
var _base := 0 # giờ 16 bit đã nối dài
var _last_t := -1
var _beat := 1.0 / NetProto.TICK # khoảng cách trung bình giữa hai gói
var _late := DELAY
var _off := INF # giờ máy này trừ giờ người gửi, lấy mức nhỏ nhất
var _again := -1
var _tag: Label3D
var slot := 0
var on_car := -1 # mã xe đang lái
var horn := -1


func _ready() -> void:
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = GIRTH
	shape.height = TALL
	col.shape = shape
	col.position.y = TALL * 0.5
	add_child(col)
	_col = col
	_body = _make_figure()
	add_child(_body)
	_anim.add_animation_library("danh", load("res://characters/fight.res"))
	_list = clips(_anim)
	_tag = Label3D.new()
	_tag.text = who_name
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 48
	_tag.outline_size = 12
	_tag.pixel_size = 0.0036
	_tag.position.y = 2.0
	_tag.visibility_range_end = FAR_NAME
	add_child(_tag)
	visible = false
	set_physics_process(false)


func rename(to: String) -> void:
	who_name = to # _process ghi lên nhãn


static func clips(a: AnimationPlayer) -> PackedStringArray:
	var l := a.get_animation_list()
	l.sort()
	return l


func _unhandled_input(_event: InputEvent) -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass


func snap_camera() -> void:
	pass


## Đánh được: đang đứng trên đất, không ngồi xe.
func standing() -> bool:
	return visible and dressed and not _log.is_empty() and _log[-1][1].mode == NetProto.WALK and not _log[-1][1].flags & NetProto.F_DOWN


func fall_down(_vel: Vector3, _from: CollisionObject3D, _spin := Vector3.INF) -> void:
	pass


func shake(_power: float) -> void:
	pass


func fallen() -> bool:
	return false


func feed(d: Dictionary) -> void:
	var t: int = d.t
	if _last_t >= 0:
		var step := (t - _last_t) & 0xffff
		if step == 0 or step > 0x8000: # gói lặp, gói cũ tới muộn
			return
		_base += step
		_beat = lerpf(_beat, minf(step * 0.001, 0.5), 0.15)
	_last_t = t
	var at := _base * 0.001
	var gap := Time.get_ticks_msec() * 0.001 - at
	_off = gap if gap < _off or gap > _off + 2.0 else lerpf(_off, gap, 0.01)
	_log.append([at, d])
	if _log.size() > 24:
		_log.pop_front()


func _process(delta: float) -> void:
	_late = move_toward(_late, maxf(DELAY, _beat * 1.7), delta * 0.1)
	if _log.is_empty():
		return
	var now := Time.get_ticks_msec() * 0.001 - _off - _late
	while _log.size() > 2 and _log[1][0] <= now:
		_log.pop_front()
	var a: Dictionary = _log[0][1]
	var b: Dictionary = _log[1][1] if _log.size() > 1 else a
	var k := clampf((now - float(_log[0][0])) / maxf(float(_log[1][0]) - float(_log[0][0]), 0.001), 0.0, 1.0) if _log.size() > 1 else 1.0
	if a.at.distance_to(b.at) > 12.0: # vừa dịch chuyển
		k = 1.0
	var was := global_position
	global_position = a.at.lerp(b.at, k)
	var d := b if k > 0.5 or a.mode != b.mode else a
	velocity = (global_position - was) / maxf(delta, 0.001) if visible else Vector3.ZERO
	visible = true
	var cars: NetCars = (get_node("/root/Net") as NetNode).client.cars
	if d.mode == NetProto.RIDE and cars.drive(self, slot, a, b, k, delta) or d.mode == NetProto.SEAT and cars.sit(self, d):
		_tag.text = who_name
		return
	cars.off(self)
	_body.visible = dressed and d.mode != NetProto.RIDE
	_col.disabled = d.mode != NetProto.WALK
	_tag.text = who_name if d.mode == NetProto.WALK else who_name + " (đang đi xe)"
	var down: bool = d.flags & NetProto.F_DOWN
	_body.rotation = Vector3(-PI * 0.5 if down else 0.0, lerp_angle(a.yaw, b.yaw, k), 0.0)
	_body.position.y = 0.2 if down else (-0.5 if d.flags & NetProto.F_SWIM and velocity.length() < 0.4 else 0.0)
	crouching = d.flags & NetProto.F_LOW
	if d.clip < _list.size():
		var clip := _list[d.clip]
		var n: int = d.flags & NetProto.F_AGAIN
		if n != _again and _again >= 0 and _anim.current_animation == clip:
			_anim.stop(true)
		_again = n
		if _anim.current_animation == clip or _anim.assigned_animation != clip or _anim.get_animation(clip).loop_mode != Animation.LOOP_NONE:
			_play(clip, 0.18, d.pace)
