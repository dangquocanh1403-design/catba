class_name Estate
extends RefCounted
## Nền khu đô thị Cái Giá ở Tùng Thu (tools/amatina.py): mặt cao độ trơn lưới 10 m thay cho DEM trong ranh khu, mặt nạ đất / nước / cầu 1 m.
## Địa hình chung ở đó bị dìm xuống đáy kênh; mặt đường, hè, cỏ do scripts/amatina.gd vẽ đúng theo height().

var info := {}
var box := Rect2() # Godot x, z
var _top := PackedFloat32Array()
var _mask := PackedByteArray()
var _x0 := 0.0
var _z1 := 0.0
var _step := 10.0
var _nx := 0
var _nz := 0
var _w := 0


static func open() -> Estate:
	if not FileAccess.file_exists("res://data/amatina.json"):
		return null
	var e := Estate.new()
	e.info = JSON.parse_string(FileAccess.get_file_as_string("res://data/amatina.json"))
	e._x0 = float(e.info.x0)
	e._z1 = float(e.info.z1)
	e._step = float(e.info.step)
	e._nx = int(e.info.nx)
	e._nz = int(e.info.nz)
	e._w = int((e._nx - 1) * e._step)
	e.box = Rect2(e._x0, -e._z1, (e._nx - 1) * e._step, (e._nz - 1) * e._step)
	e._top = FileAccess.get_file_as_bytes("res://data/amatina_top.f32").to_float32_array()
	e._mask = FileAccess.get_file_as_bytes("res://data/amatina_kind.u8")
	if e._top.size() != e._nx * e._nz or e._mask.size() != e._w * int(e.box.size.y):
		push_error("amatina_top.f32 sai kích thước: chạy lại tools/amatina.py")
		return null
	return e


## 0 ngoài khu, 1 đất, 2 mặt nước, 3 cầu. Tọa độ Godot.
func kind(x: float, z: float) -> int:
	if not box.has_point(Vector2(x, z)):
		return 0
	return _mask[int(z + _z1) * _w + int(x - _x0)]


## Có mặt nền khô của khu (kể cả mặt cầu).
func has(x: float, z: float) -> bool:
	return kind(x, z) & 1 == 1


func height(x: float, z: float) -> float:
	var fi := clampf((x - _x0) / _step, 0.0, _nx - 1.001)
	var fj := clampf((z + _z1) / _step, 0.0, _nz - 1.001)
	var i := int(fi)
	var j := int(fj)
	var u := fi - i
	var v := fj - j
	var k := j * _nx + i
	if u + v <= 1.0:
		return _top[k] + (_top[k + 1] - _top[k]) * u + (_top[k + _nx] - _top[k]) * v
	return _top[k + _nx + 1] + (_top[k + _nx] - _top[k + _nx + 1]) * (1.0 - u) + (_top[k + 1] - _top[k + _nx + 1]) * (1.0 - v)


## Nút 5 m của mảnh trung tâm nằm trong và sát ranh khu (NaN = giữ nguyên).
func press(t: IslandTerrain) -> void:
	var raw := FileAccess.get_file_as_bytes("res://data/amatina_nodes.f32").to_float32_array()
	var n: Array = info.nodes
	var ni := int(n[2])
	var nx := int(t.focus.nx)
	if raw.size() != ni * int(n[3]):
		push_error("amatina_nodes.f32 sai kích thước: chạy lại tools/amatina.py")
		return
	for k in raw.size():
		if is_nan(raw[k]):
			continue
		var q := (int(n[1]) + k / ni) * nx + int(n[0]) + k % ni
		t.focus_h[q] = raw[k]
		t.focus_land[q] = 1
		if not t.base_h.is_empty():
			t.base_h[q] = raw[k]
		if not t.bed_h.is_empty():
			t.bed_h[q] = raw[k]
		if not t.ground_s.is_empty():
			t.ground_s[q] = raw[k]
