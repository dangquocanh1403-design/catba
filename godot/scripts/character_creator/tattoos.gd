class_name CharTattoos
extends SubViewport
## In các hình xăm đang bật vào một ảnh theo uv của da, nên hình luôn dính vào da và cử động cùng cơ thể.
## Mỗi hình: {"zone": vị trí, "id": mẫu, "size": 0.5..2, "x", "y": dời (m), "turn": độ}. Một vị trí có thể mang nhiều hình.

signal printed(tex: Texture2D)

const HOME := {"tay": Vector2(0.25, -0.13), "chan": Vector2(0.2, -0.21), "nguc": Vector2(0.0, 0.0), "vai": Vector2.ZERO, "co": Vector2(0.0, -0.035)} # chỗ đặt mặc định (góc rad hoặc m, dọc m)

var _zones := {} # tay_trai -> PackedFloat32Array (u, v, ngang, bán kính, dọc) * 3 đỉnh mỗi tam giác
var _sex := ""
var _run := 0


func _init() -> void:
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	size = Vector2i(2048, 2048)


func _load(sex: String) -> void:
	if sex == _sex:
		return
	_sex = sex
	_zones.clear()
	var f := FileAccess.open("res://characters/%s/vung_xam.bin" % ("male" if sex == "nam" else "female"), FileAccess.READ)
	var n := f.get_32()
	var head: Dictionary = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	var at := f.get_position()
	for z: String in head:
		f.seek(at + int(head[z][0]) * 20)
		_zones[z] = f.get_buffer(int(head[z][1]) * 20).to_float32_array()


## In lại. Ảnh xong (có mipmap) được báo qua tín hiệu printed; danh sách rỗng thì báo null.
func print_all(sex: String, list: Array, px := 2048) -> void:
	_load(sex)
	_run += 1
	var run := _run
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if list.is_empty():
		printed.emit(null)
		return
	size = Vector2i(px, px)
	for t: Dictionary in list:
		_add(t, px)
	render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	render_target_update_mode = SubViewport.UPDATE_ONCE
	if not is_inside_tree():
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if run != _run or not is_inside_tree():
		return
	var im := get_texture().get_image()
	if im == null or im.is_empty(): # chạy không có màn hình
		return
	im.generate_mipmaps()
	printed.emit(ImageTexture.create_from_image(im))


func _add(t: Dictionary, px: int) -> void:
	var item := CharLook.item("hinh_xam", t.id)
	if item.is_empty() or not _zones.has(t.zone):
		return
	var a: PackedFloat32Array = _zones[t.zone]
	var part := (t.zone as String).get_slice("_", 0)
	var home: Vector2 = HOME.get(part, Vector2.ZERO)
	var side := -1.0 if (t.zone as String).ends_with("phai") else 1.0
	var limb := part in ["tay", "chan", "co"]
	var s := float(t.get("size", 1.0))
	var ring := int(item.vong) == 1 and limb
	var cx := home.x * side + float(t.get("x", 0.0))
	var cy := home.y + float(t.get("y", 0.0))
	var c := cos(deg_to_rad(float(t.get("turn", 0.0))))
	var d := sin(deg_to_rad(float(t.get("turn", 0.0))))
	var w := maxf(float(item.rong), 0.05) * s
	var h := w * float(item.ti_le)
	var n := a.size() / 5
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	pts.resize(n)
	uvs.resize(n)
	idx.resize(n)
	var circ := (0.26 if part == "tay" else 0.38 if part == "chan" else 0.36) # chu vi lấy để giữ tỉ lệ vòng
	for i in n:
		var k := i * 5
		pts[i] = Vector2(a[k], a[k + 1]) * px
		idx[i] = i
		var x := a[k + 2]
		var y := a[k + 4] - cy
		if ring:
			var full := h_ring(item, part)
			uvs[i] = Vector2(x / TAU, 0.5 - (a[k + 4] if full else y) / (circ * float(item.ti_le) * (1.0 if full else s)))
		else:
			if limb:
				x = wrapf(x - (cx if absf(x - cx) <= PI else cx + TAU * signf(x - cx)), -TAU, TAU) * a[k + 3]
			else:
				x -= cx
			uvs[i] = Vector2(0.5 + (x * c + y * d) / w, 0.5 - (y * c - x * d) / h)
	var node := Node2D.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tattoo_print.gdshader")
	m.set_shader_parameter("art", load("res://characters/" + item.anh))
	m.set_shader_parameter("ring", ring)
	node.material = m
	node.draw.connect(func() -> void: RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(), idx, pts, PackedColorArray([Color.WHITE]), uvs))
	add_child(node)


func h_ring(item: Dictionary, _part: String) -> bool: # kín tay: phủ cả chi, không theo vị trí đặt
	return float(item.ti_le) > 1.2
