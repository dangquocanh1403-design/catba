class_name FlyCamera
extends Camera3D
## Camera bay tự do để xem bản đồ.
## Rê chuột để xoay (Z hiện con trỏ). WASD di chuyển, E/Q lên/xuống, Shift nhanh x5,
## lăn chuột đổi tốc độ. Camera không chui xuống dưới mặt đất.

var speed := 40.0
var yaw := 0.0
var pitch := -0.2
var terrain: IslandTerrain
var busy := false # đang mở bảng: không nhận phím
var _captured := false # con trỏ đang ẩn, chuột xoay camera; main.gd (_rule_mouse) quyết định
var free_mouse := false # người chơi tự bật con trỏ (Z)
var dragging := false # con trỏ đang hiện mà giữ chuột phải: xoay tạm


func _ready() -> void:
	_sync_angles()


func _sync_angles() -> void:
	rotation = Vector3(pitch, yaw, 0.0)


func look_toward(target: Vector3) -> void:
	var d := (target - global_position).normalized()
	yaw = atan2(-d.x, -d.z)
	pitch = asin(clampf(d.y, -1.0, 1.0))
	_sync_angles()


func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			dragging = mb.pressed and (dragging or not _captured)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 1.25, 2000.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 1.25, 2.0)
	elif event.is_action_pressed("xoay_chuot"):
		free_mouse = not free_mouse
	elif event is InputEventMouseMotion and _captured:
		var mm := event as InputEventMouseMotion
		var turn := Settings.look(mm.relative)
		yaw -= turn.x
		pitch = clampf(pitch - turn.y, -1.5, 1.5)
		_sync_angles()


func _set_captured(on: bool) -> void:
	_captured = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if busy:
		return
	var dir := Vector3.ZERO
	dir -= global_basis.z * Input.get_axis("move_back", "move_forward")
	dir += global_basis.x * Input.get_axis("move_left", "move_right")
	dir.y += Input.get_axis("move_down", "move_up")
	if dir == Vector3.ZERO:
		return
	var v := speed * (5.0 if Input.is_action_pressed("chay_nhanh") else 1.0)
	global_position += dir.normalized() * v * delta
	if terrain:
		var ground := maxf(terrain.height_at(global_position.x, global_position.z), 0.0)
		global_position.y = maxf(global_position.y, ground + 1.7)
