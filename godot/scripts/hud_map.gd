class_name MiniMap
extends Control
## Minimap góc dưới bên trái: khung vát góc viền đôi (shaders/minimap_frame.gdshader), xoay theo hướng nhìn, mũi thoi chữ N chỉ hướng bắc chạy trên viền, chấm hồng là địa danh.
## Bờ nước và núi: data/minimap_*.png (tools/minimap.py). Đường, nhà: vẽ thẳng từ dữ liệu main.gd đã nạp, nên map thêm nhà hay đường thì minimap có theo.
## Chỉ vẽ lại khi người chơi di chuyển hoặc xoay.

const CELL := 600.0 # m: chia nhà, đường thành ô để chỉ vẽ ô quanh người chơi
const SIZE := Vector2(270, 170)
const CUT := 24.0 # góc trên trái, dưới phải vát sâu; hai góc kia vát NICK
const NICK := 6.0
const PIVOT := Vector2(0.5, 0.62) # chỗ người chơi đứng trong khung: lệch xuống để thấy phía trước nhiều hơn
const AREA := Color("505369")
const HOUSE := Color("83839a")
const PATH := Color("77798f")
const ROAD := Color("aeadbf")
const MAIN := Color("d3d1de")
const PINK := Color("ff86bb")
const ROUTE := Color("ff5fa5")

var unit := 1.0
var _view: SubViewport
var _world: Node2D
var _cells := {} # Vector2i -> {thứ tự lớp -> [đỉnh, màu, UV, chỉ số]}, đổi thành MeshInstance2D khi tới gần
var _nodes := {}
var _shape: ShaderMaterial
var _grounds: Array[ShaderMaterial] = []
var _frame: TextureRect
var _over: Control
var _arrow: ImageTexture
var _north: ImageTexture
var _dot: ImageTexture
var _boat: ImageTexture
var _places: Array = [] # Vector2 trên mặt bằng Godot (X, Z)
var _boats: Array = []
var cars: Array = [] # chỗ xe đậu lái được (Vector2), main.gd đặt trước khi gọi follow
var _car: ImageTexture
var stops: Array = [] # trạm xe buýt
var atms: Array = [] # cây ATM (scripts/atm.gd)
var buses: Array = [] # xe buýt đang chạy: [chỗ, màu tuyến]
var _stop: ImageTexture
var _atm: ImageTexture
var _pose := []
var _at := Vector2.ZERO
var _facing := 0.0
var _span := 200.0 # bề ngang khung ứng với chừng này mét
var _to_view := Transform2D()
var lines: Array = [] # [điểm, bề rộng, là lối nhỏ, tên]: mạng đường cho navigator.gd và tên phố trên bản đồ lớn
var goal := Vector2.INF # điểm đến đang đánh dấu
var _goal_pin: ImageTexture
var _route: MeshInstance2D
var _route_mat: ShaderMaterial


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.msaa_2d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_world = Node2D.new()
	_view.add_child(_world)
	_shape = ShaderMaterial.new()
	_shape.shader = load("res://shaders/minimap_shape.gdshader")
	_route_mat = ShaderMaterial.new()
	_route_mat.shader = _shape.shader
	_route = MeshInstance2D.new()
	_route.material = _route_mat
	_route.z_index = 8
	_world.add_child(_route)
	_frame = TextureRect.new()
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.texture = _view.get_texture()
	_frame.material = ShaderMaterial.new()
	_frame.material.shader = load("res://shaders/minimap_frame.gdshader")
	add_child(_frame)
	_over = Control.new()
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_marks)
	add_child(_over)
	_make_ground()


func resize_to(scale_: float) -> void:
	unit = scale_
	size = (SIZE * unit).round()
	_view.size = Vector2i(size)
	_frame.size = size
	_frame.material.set_shader_parameter("size", size)
	_frame.material.set_shader_parameter("cut", CUT * unit)
	_frame.material.set_shader_parameter("nick", NICK * unit)
	_frame.material.set_shader_parameter("unit", unit)
	_over.size = size
	_arrow = HudKit.svg('<path d="M12 2.500 20 20.500 12 16.400 4 20.500z" fill="#ffffff" stroke="#14172a" stroke-width="1.800" stroke-linejoin="round"/>', 24.0, 24.0 * unit)
	_north = HudKit.svg('<path d="M12 .900 23.100 12 12 23.100 .900 12z" fill="#ffd083" stroke="#0f1721" stroke-width="1.600" stroke-linejoin="round"/><path d="M8.400 16.200V7.800h1.900l3.500 5.300V7.800h1.800v8.400h-1.800l-3.600-5.400v5.400z" fill="#0f1721"/>', 24.0, 24.0 * unit)
	_dot = HudKit.svg('<circle cx="12" cy="12" r="8" fill="#ff86bb" stroke="#1a1626" stroke-width="2.600"/>', 24.0, 24.0 * unit)
	_boat = HudKit.svg('<circle cx="12" cy="12" r="10.500" fill="#171a2b" fill-opacity="0.850"/><path d="M4.500 13.500h15l-2.400 4.500H6.900zM11.300 4.500v7.700H6.200zM12.700 6.300l4.700 5.900h-4.700z" fill="#ffffff"/>', 24.0, 24.0 * unit)
	_car = car_icon(24.0 * unit)
	_stop = stop_icon(24.0 * unit)
	_atm = atm_icon(24.0 * unit)
	_goal_pin = goal_pin(24.0 * unit)
	_pose = []


static func car_icon(pixels: float) -> ImageTexture:
	return HudKit.svg('<circle cx="12" cy="12" r="10.500" fill="#171a2b" fill-opacity="0.850"/><path d="M5 11.800 6.800 7.600q.4-.9 1.400-.9h7.600q1 0 1.400.9L19 11.800v5.400h-2.500v-1.500h-9v1.500H5zM7.200 11h9.600l-1.100-2.600H8.300z" fill="#8fe3ff" fill-rule="evenodd"/>', 24.0, pixels)


## Gộp các chỗ đứng gần nhau dưới `gap` mét thành một dấu: [[chỗ, số lượng], ...]. Dấu nằm ở chỗ đầu tiên của nhóm nên không nhảy khi người chơi đi.
static func huddle(spots: Array, gap: float) -> Array:
	var out := []
	for s: Vector2 in spots:
		var joined := false
		for g: Array in out:
			if s.distance_squared_to(g[0]) < gap * gap:
				g[1] += 1
				joined = true
				break
		if not joined:
			out.append([s, 1])
	return out


## Trạm xe buýt: ô vuông xanh có hình xe.
static func stop_icon(px: float) -> ImageTexture:
	return HudKit.svg('<rect x="2" y="2" width="20" height="20" rx="4" fill="#1f57a6" stroke="#ffffff" stroke-width="1.6"/><path fill="#ffffff" fill-rule="evenodd" d="M7 5.500h10a1.500 1.500 0 0 1 1.500 1.500v9.500h-1.300v1.500h-2.200v-1.500H9v1.500H6.800v-1.500H5.500V7A1.500 1.500 0 0 1 7 5.500zM7.200 8v4.500h9.600V8z"/>', 24.0, px)


## Cây ATM: ô vuông xanh lá có tờ tiền.
static func atm_icon(px: float) -> ImageTexture:
	return HudKit.svg('<rect x="2" y="2" width="20" height="20" rx="4" fill="#1f8a4c" stroke="#ffffff" stroke-width="1.6"/><path fill="#ffffff" fill-rule="evenodd" d="M4.500 7.500h15v9h-15zM12 9.200a2.800 2.800 0 1 0 0 5.600 2.800 2.800 0 0 0 0-5.600z"/>', 24.0, px)


static func bus_mark(on: Control, at: Vector2, hue: Color, u: float) -> void:
	on.draw_set_transform(Vector2.ZERO)
	on.draw_circle(at, 5.6 * u, Color.WHITE)
	on.draw_circle(at, 4.2 * u, hue)


## Số lượng ở góc dưới phải của một dấu gộp.
static func count_tag(on: Control, at: Vector2, n: int, scale_: float) -> void:
	if n < 2:
		return
	on.draw_set_transform(Vector2.ZERO)
	var font := ThemeDB.fallback_font
	var px := roundi(11.0 * scale_)
	var p := (at + Vector2(4.5, 10.0) * scale_).round()
	on.draw_string_outline(font, p, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(4.0 * scale_), Color("0f1721"))
	on.draw_string(font, p, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)


static func goal_pin(pixels: float) -> ImageTexture:
	return HudKit.svg('<path d="M12 22.500C7 16.500 4.200 13.300 4.200 9.400a7.800 7.800 0 0 1 15.600 0c0 3.900-2.800 7.100-7.800 13.100z" fill="#ff5fa5" stroke="#ffffff" stroke-width="1.600"/><circle cx="12" cy="9.400" r="3" fill="#ffffff"/>', 24.0, pixels)


## Bản đồ lớn nhìn cùng một thế giới 2D với minimap (cùng nhà, đường, nền), chỉ khác khung nhìn.
func share(view: SubViewport) -> void:
	view.world_2d = _view.world_2d


func refresh() -> void:
	_pose = []


## Nét đường, lớp hiện theo độ thu phóng (mét mỗi điểm ảnh).
func set_zoom(mpp: float) -> void:
	_shape.set_shader_parameter("grow", maxf(0.0, 0.55 * unit * mpp - 0.4))
	_route_mat.set_shader_parameter("grow", 2.1 * unit * mpp)
	for g in _grounds:
		g.set_shader_parameter("metres_per_pixel", mpp)
	var hide := {2: mpp > 5.0, 3: mpp > 9.0, 4: mpp > 24.0}
	if hide == _hide:
		return
	_hide = hide
	for key: Vector2i in _nodes:
		_apply_hide(_nodes[key])


var _hide := {}


func _apply_hide(holder: Node2D) -> void:
	for mi: MeshInstance2D in holder.get_children():
		mi.visible = not _hide.get(mi.z_index, false)


## Vệt đường đi màu hồng; quãng ngoài đường và đi thuyền cũng vẽ liền để dễ theo.
func show_route(pts: PackedVector2Array) -> void:
	_pose = []
	if pts.size() < 2:
		_route.mesh = null
		return
	var v := PackedVector2Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var ids := PackedInt32Array()
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		if a.distance_squared_to(b) < 0.0025:
			continue
		var f := (b - a).normalized()
		var n := f.orthogonal()
		var k := v.size()
		# mỗi đoạn là một thanh sáu cạnh: đầu nhọn chồng lên nhau nên góc cua không hở
		v.append_array(PackedVector2Array([a, a, a, b, b, b]))
		u.append_array(PackedVector2Array([-n, -f, n, n, f, -n]))
		for q in 6:
			c.append(ROUTE)
		ids.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3, k, k + 3, k + 5, k + 3, k + 4, k + 5]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = u
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	if not v.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_route.mesh = mesh


func set_places(places: Array) -> void:
	_places.clear()
	for loc: Dictionary in places:
		_places.append(Vector2(loc.game[0], -float(loc.game[1])))


## `at`: vị trí trên mặt bằng (X, Z), `yaw`: hướng nhìn, `facing`: hướng thân người, `span`: bề ngang muốn thấy (m).
func follow(at: Vector2, yaw: float, facing: float, span: float, delta: float, boats: Array = []) -> void:
	_span = lerpf(_span, span, 1.0 - exp(-delta * 2.5)) if _pose.size() > 0 and at.distance_to(_at) < 80.0 else span
	var pose := [at.snappedf(0.05), snappedf(yaw, 0.002), snappedf(facing, 0.01), snappedf(_span, 0.5), boats, cars, buses]
	if pose == _pose:
		return
	_pose = pose
	_at = at
	_facing = facing - yaw
	_boats = boats
	var px := size.x / _span
	_to_view = Transform2D(yaw, Vector2(px, px), 0.0, size * PIVOT) * Transform2D(0.0, -at)
	_view.canvas_transform = _to_view
	set_zoom(1.0 / px)
	load_cells(_at, Vector2.ONE * _span * 0.75)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_over.queue_redraw()


## Chấm ở ngoài khung thì ghim lên viền, đúng hướng.
func _pin(p: Vector2, margin: float) -> Vector2:
	var from := size * PIVOT
	var d := p - from
	var lo := Vector2(margin, margin) - from
	var hi := size - Vector2(margin, margin) - from
	var k := 1.0
	if absf(d.x) > 0.001:
		k = minf(k, (hi.x if d.x > 0.0 else lo.x) / d.x)
	if absf(d.y) > 0.001:
		k = minf(k, (hi.y if d.y > 0.0 else lo.y) / d.y)
	# Góc vát: đẩy vào cho nằm đúng trên cạnh xéo.
	for s: float in [1.0, -1.0]:
		var bevel := Vector2(s, s).normalized()
		var reach := (size * 0.5 - Vector2(margin, margin)).dot(Vector2.ONE * 0.70711) - CUT * unit * 0.70711
		var along := d.dot(bevel)
		if along > 0.001:
			k = minf(k, (reach - (from - size * 0.5).dot(bevel)) / along)
	return from + d * k


func _stamp(tex: Texture2D, at: Vector2, side: float, turn := 0.0) -> void:
	_over.draw_set_transform(at, turn)
	_over.draw_texture_rect(tex, Rect2(-Vector2(side, side) * 0.5, Vector2(side, side)), false)


## Trong khung, không tính viền và hai góc vát sâu.
func _seen(p: Vector2) -> bool:
	var q := p - size * 0.5
	var edge := 6.0 * unit
	return absf(q.x) < size.x * 0.5 - edge and absf(q.y) < size.y * 0.5 - edge and absf(q.x + q.y) < (size.x + size.y) * 0.5 - CUT * unit - edge * 1.4


func _draw_marks() -> void:
	if _arrow == null:
		return
	var best := -1
	var far := INF
	for i in _places.size():
		var d := _at.distance_to(_places[i])
		if d < far:
			far = d
			best = i
	for i in _places.size():
		var p: Vector2 = _to_view * (_places[i] as Vector2)
		if _seen(p) and i != best:
			_stamp(_dot, p, 12.0 * unit)
	for b: Vector2 in _boats:
		var p := _to_view * b
		if _seen(p):
			_stamp(_boat, p, 17.0 * unit)
	for s: Vector2 in stops:
		var p := _to_view * s
		if _seen(p):
			_stamp(_stop, p, 13.0 * unit)
	for s: Vector2 in atms:
		var p := _to_view * s
		if _seen(p):
			_stamp(_atm, p, 15.0 * unit)
	for b: Array in buses:
		var p: Vector2 = _to_view * (b[0] as Vector2)
		if _seen(p):
			bus_mark(_over, p, b[1], unit)
	for g: Array in huddle(cars, 17.0 * unit * _span / size.x):
		var p: Vector2 = _to_view * (g[0] as Vector2)
		if _seen(p):
			_stamp(_car, p, 15.0 * unit)
			count_tag(_over, p, g[1], unit)
	if best >= 0:
		var p: Vector2 = _to_view * (_places[best] as Vector2)
		_stamp(_dot, p if _seen(p) else _pin(p, 6.0 * unit), 14.0 * unit)
	if goal != Vector2.INF:
		var p := _to_view * goal
		if not _seen(p):
			p = _pin(p, 6.0 * unit)
		_stamp(_goal_pin, p - Vector2(0, 9.0 * unit), 21.0 * unit)
	_stamp(_north, _pin(size * PIVOT + _to_view.basis_xform(Vector2(0, -1)).normalized() * 9999.0, 1.5 * unit), 21.0 * unit)
	_stamp(_arrow, size * PIVOT, 19.0 * unit, -_facing)


# ---- Nền: bờ nước, núi ----

func _make_ground() -> void:
	if not FileAccess.file_exists("res://data/minimap.json"):
		return
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/minimap.json"))
	for id: String in sheets:
		var s: Dictionary = sheets[id]
		var a := Vector2(s.west, -float(s.north))
		var b := a + Vector2(s.nx, s.nz) * float(s.step)
		var mesh := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance2D.new()
		mi.mesh = mesh
		mi.texture = load("res://data/minimap_%s.png" % id)
		mi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/minimap_ground.gdshader")
		mat.set_shader_parameter("reach", float(s.reach))
		mi.material = mat
		_grounds.append(mat)
		_world.add_child(mi)


# ---- Nhà, đường ----

func _bucket(p: Vector2, layer: int) -> Array:
	var key := Vector2i((p / CELL).floor())
	if not _cells.has(key):
		_cells[key] = {}
	var c: Dictionary = _cells[key]
	if not c.has(layer):
		c[layer] = [PackedVector2Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array()]
	return c[layer]


## Thêm mảng kín; `ring` là [[x, z], ...] tọa độ game.
func add_ring(ring: Array, color: Color, layer: int) -> void:
	var pts := PackedVector2Array()
	for p: Array in ring:
		var q := Vector2(p[0], -float(p[1]))
		if pts.is_empty() or (q.distance_squared_to(pts[-1]) > 0.0001 and q.distance_squared_to(pts[0]) > 0.0001):
			pts.append(q)
	if pts.size() < 3:
		return
	var tri := Geometry2D.triangulate_polygon(pts)
	if tri.is_empty(): # vòng tự cắt nhẹ: lấy bao lồi còn hơn bỏ trống
		pts = Geometry2D.convex_hull(pts)
		pts.remove_at(pts.size() - 1)
		tri = Geometry2D.triangulate_polygon(pts)
	var b := _bucket(pts[0], layer)
	var base: int = b[0].size()
	b[0].append_array(pts)
	for i in pts.size():
		b[1].append(color)
		b[2].append(Vector2.ZERO)
	for i in tri:
		b[3].append(base + i)


## Nhà khai bằng tâm, trục, bề rộng, bề sâu (dữ liệu vườn quốc gia).
func add_box(h: Dictionary, color: Color, layer: int) -> void:
	var c := Vector2(h.c[0], h.c[1])
	var u := Vector2(h.u[0], h.u[1]) * float(h.w) * 0.5
	var v := Vector2(-float(h.u[1]), h.u[0]) * float(h.d) * 0.5
	add_ring([c - u - v, c + u - v, c + u + v, c - u + v].map(func(p: Vector2) -> Array: return [p.x, p.y]), color, layer)


## Dải đường theo tim; `pts` là các điểm mặt bằng Godot (X, Z).
func add_line(pts: PackedVector2Array, width: float, color: Color, layer: int, title := "") -> void:
	var line := PackedVector2Array()
	for p in pts:
		if line.is_empty() or p.distance_squared_to(line[-1]) > 0.04:
			line.append(p)
	if line.size() < 2:
		return
	lines.append([line, width, layer == 2, title])
	var k := 0
	while k < line.size() - 1: # cắt khúc để mỗi ô chỉ giữ phần đường của mình
		var b := _bucket(line[k], layer)
		var base: int = b[0].size()
		var n := 0
		var start := line[k]
		while true:
			var i := k + n
			var a := (line[i] - line[i - 1]).normalized() if i > 0 else Vector2.ZERO
			var c := (line[i + 1] - line[i]).normalized() if i < line.size() - 1 else Vector2.ZERO
			var side := (a + c).normalized().orthogonal() if (a + c).length() > 0.1 else a.orthogonal()
			var stretch := 1.0 / maxf(absf(side.dot((a if i > 0 else c).orthogonal())), 0.6)
			var at := line[i]
			if i == 0: # đầu mút dài thêm nửa bề rộng cho ngã ba liền nhau
				at -= c * width * 0.4
			elif i == line.size() - 1:
				at += a * width * 0.4
			for s: float in [1.0, -1.0]:
				b[0].append(at + side * s * stretch * width * 0.5)
				b[1].append(color)
				b[2].append(side * s)
			if n > 0:
				var q := base + n * 2
				b[3].append_array(PackedInt32Array([q - 2, q - 1, q, q, q - 1, q + 1]))
			n += 1
			if i == line.size() - 1 or (n > 1 and line[i].distance_to(start) > CELL * 0.4):
				break
		k += n - 1


## Danh sách phẳng [x, z, ...] cách `stride`, hoặc danh sách [[x, z, ...], ...] -> điểm mặt bằng Godot.
static func plan(src: Array, stride := 0) -> PackedVector2Array:
	var out := PackedVector2Array()
	if stride > 0:
		for i in range(0, src.size() - 1, stride):
			out.append(Vector2(src[i], -float(src[i + 1])))
	else:
		for p: Array in src:
			out.append(Vector2(p[0], -float(p[1])))
	return out


## Ô trong tầm khung: dựng lưới lần đầu tới gần, ngoài tầm thì ẩn.
func load_cells(at: Vector2, reach: Vector2) -> void:
	reach += Vector2.ONE * CELL * 0.45
	var lo := Vector2i(((at - reach) / CELL).floor())
	var hi := Vector2i(((at + reach) / CELL).floor())
	var near := Rect2i(lo, hi - lo + Vector2i.ONE)
	for key: Vector2i in _nodes:
		_nodes[key].visible = near.has_point(key)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var key := Vector2i(x, y)
			if _cells.has(key):
				_nodes[key] = _make_cell(_cells[key])
				_apply_hide(_nodes[key])
				_cells.erase(key)


func _make_cell(layers: Dictionary) -> Node2D:
	var holder := Node2D.new()
	var order := layers.keys()
	order.sort()
	for layer: int in order:
		var b: Array = layers[layer]
		if b[3].is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b[0]
		arrays[Mesh.ARRAY_COLOR] = b[1]
		arrays[Mesh.ARRAY_TEX_UV] = b[2]
		arrays[Mesh.ARRAY_INDEX] = b[3]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance2D.new()
		mi.mesh = mesh
		mi.material = _shape
		mi.z_index = layer # đường của ô bên cạnh vẫn nằm trên nhà của ô này
		holder.add_child(mi)
	_world.add_child(holder)
	return holder


## Gom nhà, đường từ các phần map mà main.gd đã dựng.
func gather(layers: Dictionary, main: Node) -> void:
	var t0 := Time.get_ticks_msec()
	var yards := ["cho", "pt", "cs", "cs-loi-vao", "nv-low", "nv", "svd", "svd-co", "svd-tennis", "svd/cong"] # khoảnh sân trong data/landmarks.json, không phải nhà
	for b: Dictionary in layers.buildings:
		var id := str(b.get("id", ""))
		var ground := id.begins_with("civic/") or id.begins_with("petrol/") or id.begins_with("clear/") or yards.has(id)
		add_ring(b.polygons[0][0], AREA if ground else HOUSE, 1 if ground else 3)
	for b: Dictionary in layers.get("modelled", []): # nhà dựng riêng (bệnh viện, công an, cây xăng): hình bao gốc OSM
		add_ring(b.polygons[0][0], HOUSE, 3)
	for r: Dictionary in layers.get("map_lines", []): # đường của khu dựng riêng, không nằm trong layers.roads: {"points": [[x, z], ...], "width": m}
		add_line(plan(r.points), float(r.width), ROAD, 4)
	for r: Dictionary in layers.roads:
		if layers.get("gone_roads", []).has(r.id):
			continue
		var kind := str(r.get("kind", "street"))
		var foot := kind == "path"
		add_line(plan(r.points), maxf(float(r.get("width", 3.0)), 1.6), PATH if foot else (ROAD if kind == "street" else MAIN), 2 if foot else (4 if kind == "street" else 5), "" if r.get("name") == null else str(r.name))
	if layers.get("xanhSquare") != null:
		add_ring(layers.xanhSquare.plaza.polygon, AREA, 1)
	if main.coast != null:
		add_line(plan(main.coast.road.main, 3), float(main.coast.road.half) * 2.0, MAIN, 5, "Đường ven biển Cát Bà")
		_sides(main.coast.road.side)
	for arm in main.island_roads:
		add_line(plan(arm.arm.main, 3), float(arm.arm.half) * 2.0, MAIN, 5, "Đường xuyên đảo")
		_sides(arm.road.side)
	for o in main.terrain.outposts:
		if o is ParkGround:
			_park(o.info)
	if main.cai_vieng != null:
		var port := CaiVieng.load_site()
		for ring: Array in port.yard:
			add_ring(ring, AREA, 1)
		add_line(plan(port.road), 11.0, MAIN, 5)
		var quay := [Vector2(-14060.3, 9877.1), Vector2(-14027.3, 9852.2), 1.0] # cùng số với scripts/cai_vieng.gd
		for q: Array in [[-0.7, 42.0, -0.4, 11.5], [28.6, 42.4, 13.2, 21.0], [48.6, 52.4, 3.8, 7.0]]:
			_block(quay, q)
		_block([Vector2(-14003.6, 9851.6), Vector2(-13984.0, 9838.2), 1.0], [0.0, 23.7, 0.6, 13.0])
		_block([Vector2(-13999.4, 9877.6), Vector2(-13991.6, 9870.0), 1.0], [0.0, 10.4, -1.6, 2.2])
		for row: Array in CaiVieng.SHOP_ROWS:
			for shop: Array in row[2]:
				_block([Vector2(row[0][0], row[0][1]), Vector2(row[1][0], row[1][1]), -1.0], [shop[0], shop[1], 0.0, shop[3]])
	if main.gia_luan != null:
		var north := GiaLuan.load_port()
		add_ring(north.lot, AREA, 1)
		add_line(plan(north.app), 5.0, ROAD, 4)
		add_line(plan(north.wharf), 7.0, ROAD, 4)
		var c := Vector2(GiaLuan.HALL_C.x, -GiaLuan.HALL_C.y)
		var u := Vector2(GiaLuan.HALL_D.x, -GiaLuan.HALL_D.y).normalized() * GiaLuan.HALL_L * 0.5
		var half := GiaLuan.HALL_W * 0.5
		_block([c - u, c + u, 1.0], [0.0, GiaLuan.HALL_L, -half, half])
		for q: Array in [[-6917.2, -6913.3, 14421.6, 14449.2], [-6934.6, -6924.6, 14285.5, 14292.5], [-6952.5, -6947.5, 14263.1, 14270.1], [-6919.1, -6915.3, 14376.4, 14380.8]]: # cùng số với scripts/gia_luan.gd
			_block([Vector2(0, 0), Vector2(1, 0), 1.0], q)
	for d: Dictionary in [main.terrain.beo, main.terrain.tung]:
		for key: String in ["yard", "concrete", "jetty"]:
			if d.has(key):
				add_ring(d[key], AREA, 1)
		for key: String in ["track", "side", "lane"]:
			if d.has(key):
				add_line(plan(d[key].p), float(d[key].w), ROAD, 4)
	if main.lan_ha != null:
		add_line(plan(main.lan_ha.bay.road), float(main.lan_ha.bay.road_w), ROAD, 4)
		for t: Array in main.lan_ha.bay.trails:
			add_line(plan(t), 1.8, PATH, 2)
		for r: Dictionary in main.lan_ha.bay.rafts: # bè cá: mỗi ô lồng một ô vuông
			_raft(r)
	if FileAccess.file_exists("res://data/harbour.json"):
		for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/harbour.json")).piers:
			add_line(plan(p.line), float(p.width), ROAD, 4)
	print("Minimap: %d ô, gom trong %d ms" % [_cells.size(), Time.get_ticks_msec() - t0])


func _sides(list: Array) -> void:
	for s: Dictionary in list:
		var dirt: bool = s.get("dirt", false)
		add_line(plan(s.p, 3), float(s.w), PATH if dirt else ROAD, 2 if dirt else 4)


func _park(info: Dictionary) -> void:
	add_line(plan(info.highway), 6.0, MAIN, 5, "Đường xuyên đảo") # đoạn qua vườn quốc gia, nối ba nhánh đường xuyên đảo
	add_line(plan(info.service), 5.0, ROAD, 4)
	add_line(plan(info.lake_road), 4.0, ROAD, 4)
	for id: String in info.trails:
		add_line(plan(info.trails[id]), 2.0, PATH, 2)
	for id: String in info.cave_walk:
		add_line(plan(info.cave_walk[id]), 2.0, PATH, 2)
	for w: Array in info.walks:
		add_line(plan(w), 2.0, PATH, 2)
	add_ring(info.hq.plaza, AREA, 1)
	for id: String in info.houses:
		add_box(info.houses[id], HOUSE, 3)


## Khối nhà trong khung [điểm đầu, điểm cuối, chiều vuông góc] (tọa độ game): `q` = [dọc từ, tới, ngang từ, tới] m.
func _block(axis: Array, q: Array) -> void:
	var u: Vector2 = ((axis[1] as Vector2) - (axis[0] as Vector2)).normalized()
	var n := Vector2(-u.y, u.x) * float(axis[2])
	var ring := []
	for k: Array in [[0, 2], [1, 2], [1, 3], [0, 3]]:
		var p: Vector2 = (axis[0] as Vector2) + u * float(q[k[0]]) + n * float(q[k[1]])
		ring.append([p.x, p.y])
	add_ring(ring, HOUSE, 3)


func _raft(r: Dictionary) -> void:
	var o := Vector2(r.at[0], r.at[1])
	var turn := deg_to_rad(float(r.a))
	for c: Array in r.cells:
		var m := Vector2(c[0], c[1]) * LanHa.CELL
		var ring := []
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := o + (m + q * LanHa.CELL * 0.46).rotated(turn)
			ring.append([p.x, p.y])
		add_ring(ring, PATH, 1)
