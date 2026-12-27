class_name Guide
extends Node3D
## Dẫn đường tới điểm đánh dấu: giữ điểm đến, tính đường (scripts/navigator.gd), cập nhật vệt hồng và lời dẫn, tính lại khi đi lạc, báo khi tới nơi.

signal arrived(title: String)
signal changed # vừa có đường mới, vừa đi thêm một quãng hoặc vừa bỏ dấu

const EVERY := 0.2
const LOST_FOOT := 28.0 # m: rời đường xa hơn mức này thì tính lại
const LOST_BOAT := 140.0
const REACHED := 9.0

var nav: Navigator
var map: MiniMap
var terrain: IslandTerrain
var goal := Vector2.INF
var title := ""
var way := {} # kết quả Navigator.route()
var left := 0.0 # m còn lại
var tip := "" # lời dẫn kế tiếp
var icon := "" # "left" | "right" | "ahead" | "boat" | "land" | "none"
var _at := 0 # đoạn đang đi
var _dist := PackedFloat32Array() # m từ đầu tới từng điểm
var _done := 0.0
var _wait := 0.0
var _retry := 0.0
var driving := false # đang lái xe trên bộ (main.gd đặt)
var _drove := false
var _riding := false
var _drawn := Vector2.INF
var _beam: MeshInstance3D


func _init(land: IslandTerrain, minimap: MiniMap) -> void:
	terrain = land
	map = minimap
	nav = Navigator.new()
	nav.build(map.lines, land)
	_beam = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.1
	tube.bottom_radius = 1.1
	tube.height = 60.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 20
	tube.rings = 1
	_beam.mesh = tube
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/goal_beam.gdshader")
	_beam.material_override = mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visibility_range_end = 1200.0
	_beam.visible = false
	add_child(_beam)


func set_goal(to: Vector2, name_: String, from: Vector2, riding: bool, boats: Array) -> void:
	goal = to
	title = name_
	map.goal = to
	_beam.position = Vector3(to.x, maxf(terrain.height_at(to.x, to.y), -0.25) + 29.0, to.y)
	_beam.visible = true
	_plan(from, riding, boats)


func clear() -> void:
	goal = Vector2.INF
	title = ""
	way = {}
	tip = ""
	icon = ""
	map.goal = Vector2.INF
	map.show_route(PackedVector2Array())
	_beam.visible = false
	changed.emit()


func _plan(from: Vector2, riding: bool, boats: Array) -> void:
	_riding = riding
	_retry = 2.0
	_at = 0
	_done = 0.0
	_drawn = Vector2.INF
	_drove = driving
	nav.drive(driving)
	way = nav.route(from, goal, riding, boats)
	_dist = PackedFloat32Array()
	if not way.is_empty():
		var sum := 0.0
		for i in way.points.size():
			if i > 0:
				sum += (way.points[i] as Vector2).distance_to(way.points[i - 1])
			_dist.append(sum)
	_follow(from)
	changed.emit()


## main.gd gọi mỗi khung. `free`: đang bay xem map, chỉ giữ dấu, không tính lại đường.
func track(at: Vector2, riding: bool, free: bool, boats: Array, delta: float) -> void:
	if goal == Vector2.INF:
		return
	_wait -= delta
	_retry -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	if free:
		return
	if at.distance_to(goal) < (45.0 if riding and nav.wet(goal) else REACHED):
		var name_ := title
		clear()
		arrived.emit(name_)
		return
	if (riding != _riding or driving != _drove) and _retry <= 0.0:
		_plan(at, riding, boats)
		return
	var off := _follow(at)
	if off > (LOST_BOAT if riding else LOST_FOOT) and _retry <= 0.0:
		_plan(at, riding, boats)
	elif at.distance_to(_drawn) > 1.0:
		changed.emit()


## Chiếu chỗ đứng lên đường đi, cập nhật quãng còn lại và lời dẫn. Trả về khoảng cách tới đường.
func _follow(at: Vector2) -> float:
	if way.is_empty() or way.points.size() < 2:
		left = at.distance_to(goal)
		tip = "Không có đường tới đây, đi theo hướng chấm hồng"
		icon = "none"
		map.show_route(PackedVector2Array())
		return 0.0 if _retry > -8.0 else INF # thỉnh thoảng thử lại
	var pts: PackedVector2Array = way.points
	var best := INF
	var on := pts[0]
	var seg := _at
	for i in range(maxi(_at - 2, 0), pts.size() - 1):
		if _dist[i] > _done + 160.0 and i > _at + 1: # chỉ dò quãng gần, khỏi nhảy sang khúc đường cong phía trên
			break
		var q := Geometry2D.get_closest_point_to_segment(at, pts[i], pts[i + 1])
		if q.distance_to(at) < best - 0.01:
			best = q.distance_to(at)
			on = q
			seg = i
	_at = seg
	_done = _dist[seg] + on.distance_to(pts[seg])
	left = _dist[-1] - _done
	if at.distance_to(_drawn) > 1.0:
		_drawn = at
		var rest := PackedVector2Array([on])
		rest.append_array(pts.slice(seg + 1))
		map.show_route(rest)
	_say()
	return best


func _say() -> void:
	var sea: Array = way.sea
	if not sea.is_empty() and _done < sea[1] - 1.0:
		if _riding or _done >= sea[0]:
			icon = "ahead" if _riding else "boat"
			var over: float = sea[1] - _done
			var ends_here: bool = way.points.size() > 0 and _dist[-1] - float(sea[1]) < 1.0
			tip = ("Lái thuyền theo vệt hồng" if ends_here else "Lái thuyền tới bến, còn %s" % metres(over)) if _riding else "Lên thuyền (tới sát thuyền)"
			return
	for t: Array in way.turns:
		var d := float(t[0]) - _done
		if d < -2.0:
			continue
		if not sea.is_empty() and _done < sea[0] and float(t[0]) > sea[0]:
			break
		if d > 400.0:
			break
		icon = "right" if t[1] > 0 else "left"
		var side := "phải" if t[1] > 0 else "trái"
		tip = "Rẽ %s" % side if d < 12.0 else "Rẽ %s sau %s" % [side, metres(d)]
		return
	icon = "ahead"
	if not sea.is_empty() and _done < sea[0]:
		tip = "Đi tới chỗ thuyền, còn %s" % metres(float(sea[0]) - _done)
	else:
		tip = "Đi thẳng theo đường"


static func metres(d: float) -> String:
	if d < 1000.0:
		return "%d m" % (roundi(d / 10.0) * 10 if d >= 100.0 else maxi(roundi(d / 5.0) * 5, 5))
	return ("%.1f km" % (d / 1000.0)).replace(".", ",")


## Tóm tắt cho bảng bên trái của bản đồ lớn.
func summary() -> String:
	if goal == Vector2.INF:
		return ""
	if way.is_empty():
		return "Không tìm được đường đi tới đây."
	if way.sea_m > 0.0:
		return "%s đi thuyền, %s đi bộ" % [metres(way.sea_m), metres(way.land_m)] if way.land_m > 5.0 else "%s đi thuyền" % metres(way.sea_m)
	return "%s đi bộ" % metres(left)
