extends SceneTree
## Kiểm tra toàn mạng đường: mặt đất có trồi lên trên dải mặt đường/vỉa hè không.
## Chạy: godot --headless --path . -s res://tests/check_roads.gd
## Với mọi điểm hồ sơ cao độ của mọi đường (road_profiles.json), lấy mẫu ngang từ tim tới mép dải phủ
## (lòng đường + vỉa hè nếu có) mỗi 0,5 m; bắn tia thẳng đứng vào va chạm thật của cảnh: lỗi khi mặt đất
## nằm trên dải mặt đường (dải đã nâng/hạ trong roads.gd được tính đúng như hiển thị).

var _main: Node
var _frames := 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 4:
		return false
	var space := (_main as Node3D).get_world_3d().direct_space_state
	var terrain_rids := []
	for c in (_main.terrain as Node).find_children("*", "StaticBody3D", true, false):
		terrain_rids.append(c.get_rid())
	var terrain: IslandTerrain = _main.terrain
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/roads_tex.json"))
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + str(meta.profilesFile)))
	var layers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/focus_layers.json"))
	var tung: Dictionary = terrain.tung # đường quanh bãi Tùng Thu vẽ bằng trắc dọc riêng
	if not tung.is_empty():
		layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return not tung.replaced.has(r.id)) + tung.roads
		for r in tung.roads:
			profiles[r.id] = r.profile
	if terrain.get("beo") is Dictionary and not terrain.beo.is_empty(): # Phố Cái Bèo ra bến Bèo cũng có trắc dọc riêng
		layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return not terrain.beo.replaced.has(r.id)) + terrain.beo.roads
		for r in terrain.beo.roads:
			profiles[r.id] = r.profile
	if not terrain.civic.is_empty(): # lối bộ cạnh trụ sở công an, đường vào bệnh viện
		layers.roads = layers.roads.filter(func(r: Dictionary) -> bool: return not terrain.civic.replaced.has(r.id)) + terrain.civic.roads
		for r in terrain.civic.roads:
			profiles[r.id] = r.profile
	var side_img: Image = (load("res://data/" + str(meta.sidewalksFile)) as Texture2D).get_image()
	var road_img: Image = (load("res://data/roads.png") as Texture2D).get_image()
	var res := float(meta.resolution)
	var rng := float(meta.range)
	var n := 0
	var bad_road := 0
	var bad_side := 0
	var worst := []
	for r in layers.roads:
		if not profiles.has(r.id):
			continue
		# Lối đi bộ nằm trong trục trung tâm Xanh không có dải riêng (scripts/roads.gd): mặt lát là mặt đất, bậc đài phun.
		if r.kind == "path" or str(r.highway) == "steps":
			var inside: int = r.points.filter(func(q: Array) -> bool: return XanhAxis.covers(Vector2(q[0], -float(q[1])))).size()
			if inside * 2 >= r.points.size():
				continue
		var pts: Array = profiles[r.id]
		var half := float(r.width) * 0.5
		var sw := Roads._sidewalk_width(r)
		for i in range(1, pts.size()):
			if pts[i][2] == null or pts[i - 1][2] == null:
				continue
			var a := Vector2(pts[i - 1][0], -float(pts[i - 1][1]))
			var b := Vector2(pts[i][0], -float(pts[i][1]))
			if a.distance_to(b) < 0.01:
				continue
			var c := (a + b) * 0.5
			var h := (float(pts[i][2]) + float(pts[i - 1][2])) * 0.5
			var dir := (b - a).normalized()
			var nrm := Vector2(-dir.y, dir.x)
			for s in [-1.0, 1.0]:
				var e := 0.0
				while e <= half + sw:
					var p: Vector2 = c + nrm * s * e
					e += 0.5
					var u := int((p.x - float(meta.west)) / res)
					var v := int((float(meta.north) + p.y) / res)
					if u < 0 or v < 0 or u >= road_img.get_width() or v >= road_img.get_height():
						continue
					var d := (road_img.get_pixel(u, v).r - 0.5) * 2.0 * rng
					var sd := (side_img.get_pixel(u, v).r - 0.5) * 2.0 * rng
					var visible := d < 0.0 or sd < 0.0
					if not visible:
						continue
					n += 1
					var g := terrain.height_at(p.x, p.y)
					var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, maxf(g, h) + 4.0, p.y), Vector3(p.x, minf(g, h) - 4.0, p.y))
					q.exclude = terrain_rids
					var hit := space.intersect_ray(q)
					if hit.is_empty():
						continue
					h = hit.position.y
					if g > h + 0.02:
						if d < 0.0:
							bad_road += 1
						else:
							bad_side += 1
						if worst.size() < 400:
							worst.append([g - h, r.id, str(r.name), p])
	_check_smooth(space, profiles, layers)
	worst.sort_custom(func(x, y): return x[0] > y[0])
	print("CHECK điểm mẫu: %d, đất trồi trên lòng đường: %d, trên vỉa hè: %d" % [n, bad_road, bad_side])
	for w in worst.slice(0, 12):
		print("  +%.2f m  %s %s  godot(%.0f, %.0f)" % [w[0], w[1], w[2], w[3].x, w[3].y])
	return true


## Mặt đường có phẳng không: rải điểm 1 m trên lòng đường xe chạy, đo cao độ dải đường bằng tia thẳng đứng.
## Lỗi "bậc" = hai điểm cách 1 m lệch nhau hơn 0,12 m so với độ dốc quanh đó; lỗi "gợn" = độ dốc dọc đường đổi hơn
## 6 % trong 5 m; lỗi "hở" = không có mặt đường.
func _check_smooth(space: PhysicsDirectSpaceState3D, profiles: Dictionary, layers: Dictionary) -> void:
	var road_rid: RID = _main.find_child("RoadSurface", true, false).get_child(0).get_rid()
	var skip: Array[RID] = []
	for c in _main.find_children("*", "StaticBody3D", true, false):
		if c.get_rid() != road_rid:
			skip.append(c.get_rid())
	var n := 0
	var steps := 0
	var waves := 0
	var holes := 0
	var max_slope := 0.0
	var list := []
	for r in layers.roads:
		if r.kind == "path" or str(r.highway) == "steps" or not profiles.has(r.id):
			continue
		var half := float(r.width) * 0.5 - 0.3
		var line := PackedVector2Array()
		for p in profiles[r.id]:
			var v := Vector2(p[0], -float(p[1]))
			if line.is_empty() or line[line.size() - 1].distance_to(v) > 0.05:
				line.append(v)
		var prev := {}
		var centre := PackedFloat32Array()
		for i in range(1, line.size()):
			var len := line[i - 1].distance_to(line[i])
			var dir := (line[i] - line[i - 1]) / len
			var nrm := Vector2(-dir.y, dir.x)
			var m := maxi(1, roundi(len))
			for k in m:
				var c := line[i - 1].lerp(line[i], float(k) / m)
				var row := {}
				for j in range(-int(half), int(half) + 1):
					var q := c + nrm * j
					var ray := PhysicsRayQueryParameters3D.create(Vector3(q.x, 300, q.y), Vector3(q.x, -20, q.y))
					ray.exclude = skip
					var hit := space.intersect_ray(ray)
					n += 1
					if hit.is_empty():
						holes += 1
						continue
					row[j] = hit.position.y
					for near in [row.get(j - 1), prev.get(j)]:
						if near != null and absf(float(near) - hit.position.y) > 0.12 + 0.45 * (len / m):
							steps += 1
							list.append([absf(float(near) - hit.position.y), r.id, str(r.name), q])
					if row.has(j - 1) and absf(float(row[j - 1]) - hit.position.y) > 0.25:
						steps += 1
						list.append([absf(float(row[j - 1]) - hit.position.y), r.id, "ngang đường", q])
				prev = row
				if row.has(0):
					centre.append(row[0])
		for i in range(10, centre.size()):
			var s0 := (centre[i - 5] - centre[i - 10]) / 5.0
			var s1 := (centre[i] - centre[i - 5]) / 5.0
			max_slope = maxf(max_slope, absf(s1))
			if absf(s1 - s0) > 0.06:
				waves += 1
	print("CHECK mặt đường phẳng: %d điểm, bậc: %d, gợn: %d, hở: %d, dốc lớn nhất %.0f %%" % [n, steps, waves, holes, max_slope * 100.0])
	list.sort_custom(func(x, y): return x[0] > y[0])
	for w in list.slice(0, 8):
		print("  bậc %.2f m  %s %s  godot(%.0f, %.0f)" % [w[0], w[1], w[2], w[3].x, w[3].y])
