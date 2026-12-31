extends SceneTree
## Tìm chỗ đậu xe sát lề đường quanh các địa danh, ghi data/vehicles.json (scripts/fleet.gd đọc lúc mở game).
## Chỉ nhận chỗ phẳng, không đụng khối va chạm, không trùng xe máy đậu, người đứng, có chỗ mở cửa. Xem ảnh lại trước khi dùng: đồ trang trí không có khối va chạm thì công cụ này không thấy.
## Sau khi xem ảnh, chỗ nào không đẹp thì tìm lại riêng: --again=4,8 (giữ nguyên các xe khác, né chỗ cũ).
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/find_parking.gd -- [--out=res://data/vehicles.json]
## --clear-lanes dời xe lấn làn NPC hoặc vướng cây, --clear-trees chỉ dời xe vướng cây.
## --slide=37,48 trượt các xe này dọc chỗ cũ cho khỏi vướng làn NPC, đường xe buýt và cửa xe buýt ở trạm.
const WANT := [ # [địa danh, bán kính tìm, [[kiểu, màu], ...]]
	["xanh-square", 90.0, [["xe_tay_ga", "#2f6fb0"], ["xe_dien", "xanh"]]],
	["xanh-square", 90.0, [["xe_dien", "vang"], ["xe_tay_ga", "#b3161b"], ["oto_gam_cao", "#e8e8e4"], ["xe_dien", "xanh"]]],
	["town", 70.0, [["xe_so", "#2f6fb0"], ["xe_tay_ga", "#e8e8e4"], ["oto_bon_cua", "#9aa0a5"]]],
	["cat-co-1", 90.0, [["xe_tay_ga", "#7fb8c9"], ["xe_dien", "xanh"]]],
	["cat-co-2", 140.0, [["xe_dien", "vang"], ["xe_so", "#b3161b"]]],
	["cat-co-3", 200.0, [["xe_tay_ga", "#d8b04a"]]],
	["cho-cat-ba", 70.0, [["xe_so", "#1d1f22"], ["xe_tay_ga", "#b3161b"], ["xe_so", "#2f6fb0"]]],
	["small-man-bar", 60.0, [["xe_tay_ga", "#1d1f22"], ["oto_bon_cua", "#1d1f22"]]],
	["th-nguyen-van-troi", 70.0, [["xe_tay_ga", "#e8e8e4"]]],
	["thcs-cat-ba", 70.0, [["xe_so", "#b3161b"]]],
	["thpt-cat-ba", 70.0, [["xe_tay_ga", "#2f6fb0"]]],
	["san-van-dong", 90.0, [["oto_gam_cao", "#1f4f8f"], ["xe_so", "#2f6fb0"]]],
	["khu-khe-sau", 90.0, [["oto_gam_cao", "#8c1f1f"], ["xe_so", "#1d1f22"]]],
	["to-dan-pho-3", 90.0, [["xe_so", "#b3161b"]]],
	["cai-beo", 110.0, [["xe_dien", "vang"], ["xe_tay_ga", "#e8e8e4"], ["oto_bon_cua", "#e8e8e4"]]],
	["phao-dai-than-cong", 160.0, [["xe_tay_ga", "#b3161b"]]],
	["tung-thu", 120.0, [["xe_dien", "xanh"], ["xe_so", "#2f6fb0"]]],
	["duong-ven-bien", 80.0, [["xe_so", "#b3161b"], ["oto_gam_cao", "#e8e8e4"]]],
	["cong-an-cat-hai", 80.0, [["oto_bon_cua", "#1f4f8f"]]],
	["benh-vien-cat-ba", 80.0, [["xe_tay_ga", "#7fb8c9"], ["oto_gam_cao", "#9aa0a5"]]],
	["cay-xang-25", 70.0, [["xe_so", "#1d1f22"]]],
	["cay-xang-69", 70.0, [["oto_bon_cua", "#8c1f1f"]]],
	["cai-vieng", 160.0, [["xe_dien", "vang"], ["oto_gam_cao", "#e8e8e4"], ["xe_so", "#2f6fb0"]]],
	["ben-gia-luan", 160.0, [["oto_gam_cao", "#1d1f22"], ["xe_so", "#b3161b"]]],
	["vuon-quoc-gia", 120.0, [["xe_dien", "xanh"], ["xe_so", "#2f6fb0"]]],
	["tru-so-vuon-quoc-gia", 120.0, [["xe_tay_ga", "#e8e8e4"]]],
	["hang-quan-y", 120.0, [["xe_so", "#1d1f22"]]],
	["deo-ang-soi", 120.0, [["xe_so", "#b3161b"]]],
]
const CYCLES := [ # xe đạp v97: --xe-dap giữ nguyên các xe đã có, tìm thêm chỗ cho danh sách này
	["xanh-square", 110.0, [["xe_dap", "#7fb8c9"], ["xe_dap_dia_hinh", "#c81f1a"], ["xe_dap", "#e9dfc4"]]],
	["town", 90.0, [["xe_dap", "#e8e8e4"], ["xe_dap_dia_hinh", "#1d1f22"]]],
	["cat-co-1", 110.0, [["xe_dap", "#8fc3b4"]]],
	["cat-co-2", 160.0, [["xe_dap_dia_hinh", "#1f58b5"]]],
	["cho-cat-ba", 90.0, [["xe_dap", "#2f6fb0"]]],
	["thcs-cat-ba", 90.0, [["xe_dap", "#c98fa0"], ["xe_dap_dia_hinh", "#2f8f5b"]]],
	["thpt-cat-ba", 90.0, [["xe_dap", "#e8e8e4"], ["xe_dap", "#7fb8c9"]]],
	["to-dan-pho-3", 110.0, [["xe_dap", "#b3161b"]]],
	["khu-khe-sau", 110.0, [["xe_dap", "#8fc3b4"]]],
	["cai-beo", 160.0, [["xe_dap_dia_hinh", "#e3bd1c"]]],
	["tung-thu", 140.0, [["xe_dap", "#e9dfc4"], ["xe_dap_dia_hinh", "#c81f1a"]]],
	["duong-ven-bien", 110.0, [["xe_dap_dia_hinh", "#1f58b5"]]],
	["cai-vieng", 180.0, [["xe_dap", "#2f6fb0"]]],
	["vuon-quoc-gia", 140.0, [["xe_dap_dia_hinh", "#2f8f5b"], ["xe_dap_dia_hinh", "#1d1f22"]]],
]
const MORE := [ # đợt xe v61: --more giữ nguyên các xe đã có, tìm thêm chỗ cho danh sách này
	["xanh-square", 160.0, [["oto_taxi", "#1fa9a0"], ["xe_khach", "#c3271f"], ["xe_ga_lon", "#3b4046"], ["oto_taxi", "#1fa9a0"]]],
	["town", 110.0, [["xe_con_tay", "#1f58b5"], ["xe_ga_co", "#8fc3b4"], ["oto_nho", "#e3bd1c"], ["xe_16_cho", "#e8e8e4"]]],
	["cat-co-1", 160.0, [["oto_taxi", "#1fa9a0"], ["xe_ga_co", "#e9dfc4"]]],
	["cat-co-2", 200.0, [["oto_nho", "#b3161b"]]],
	["cat-co-3", 200.0, [["xe_cao_cao", "#c81f1a"]]],
	["cho-cat-ba", 130.0, [["xe_tai", "#e8e8e4"], ["xe_con_tay", "#1d1f22"], ["oto_ban_tai", "#d9701a"]]],
	["small-man-bar", 100.0, [["xe_ga_lon", "#e8e8e4"], ["xe_ga_co", "#b3161b"]]],
	["san-van-dong", 160.0, [["xe_khach", "#1f6f8f"], ["xe_ga_lon", "#7c1c20"]]],
	["khu-khe-sau", 120.0, [["oto_ban_tai", "#3b4046"], ["oto_nho", "#e8e8e4"]]],
	["cai-beo", 200.0, [["oto_taxi", "#1fa9a0"], ["xe_16_cho", "#9aa0a5"], ["xe_cao_cao", "#1f58b5"]]],
	["phao-dai-than-cong", 200.0, [["xe_cao_cao", "#e3bd1c"]]],
	["tung-thu", 160.0, [["oto_nho", "#2f8f5b"], ["xe_ga_co", "#8fc3b4"]]],
	["duong-ven-bien", 140.0, [["xe_ga_lon", "#1d1f22"]]],
	["cong-an-cat-hai", 120.0, [["xe_con_tay", "#e8e8e4"]]],
	["benh-vien-cat-ba", 120.0, [["oto_taxi", "#1fa9a0"]]],
	["cay-xang-25", 110.0, [["xe_con_tay", "#c81f1a"]]],
	["cay-xang-69", 120.0, [["xe_tai", "#2f6fb0"], ["xe_ga_lon", "#1f4f8f"]]],
	["cai-vieng", 220.0, [["xe_khach", "#c3271f"], ["xe_16_cho", "#e8e8e4"], ["oto_taxi", "#1fa9a0"], ["xe_con_tay", "#1f58b5"]]],
	["ben-gia-luan", 220.0, [["xe_khach", "#1f6f8f"], ["oto_ban_tai", "#e8e8e4"], ["xe_cao_cao", "#c81f1a"]]],
	["vuon-quoc-gia", 160.0, [["xe_16_cho", "#e8e8e4"], ["xe_cao_cao", "#2f8f5b"]]],
	["tru-so-vuon-quoc-gia", 160.0, [["oto_ban_tai", "#2f5f3f"]]],
	["hang-quan-y", 160.0, [["xe_con_tay", "#1f58b5"]]],
]
var _m: Node
var _bikes: Array[Vector3] = []
var _near_lines: Array = []
var _taken: Array = [] # [Vector2, bán kính]


func _initialize() -> void:
	_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)
	_run()


func _ray(x: float, z: float, y: float) -> Dictionary:
	return _m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 4.0, z), Vector3(x, y - 4.0, z), 1))


## Khoảng cách tới mép đường (âm: trong lòng đường). Ngoài thị trấn lấy từ mạng đường của bản đồ.
func _dist(p: Vector2) -> float:
	var d: float = _m._road_dist(p)
	if is_finite(d) and d < 60.0:
		return d
	d = 999.0
	for s: Array in _near_lines:
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p) - float(s[2]))
	return d


func _gather(at: Vector2, reach: float) -> void:
	_near_lines.clear()
	for l: Array in _m.hud.map.lines:
		if l[2] or float(l[1]) < 4.0:
			continue
		var q: PackedVector2Array = l[0]
		for i in q.size() - 1:
			if Geometry2D.get_closest_point_to_segment(at, q[i], q[i + 1]).distance_to(at) < reach + 20.0:
				_near_lines.append([q[i], q[i + 1], float(l[1]) * 0.5])


## Trả về [điểm, hướng tới] nếu đậu được, rỗng nếu không.
func _try(p: Vector2, spec: Dictionary) -> Array:
	var h: Vector3 = spec.half
	var d := _dist(p)
	var need := -(h.x + 0.12)
	if d > need + 0.12 or d < need - 0.35:
		return []
	var e := 0.4
	var g := Vector2(_dist(p + Vector2(e, 0)) - _dist(p - Vector2(e, 0)), _dist(p + Vector2(0, e)) - _dist(p - Vector2(0, e)))
	if g.length() < 0.5 * e:
		return []
	g = g.normalized()
	p += g * clampf(need - d, -0.4, 0.4) # sát lề
	d = _dist(p)
	var f := Vector2(g.y, -g.x)
	for s: float in [-h.z - 1.5, -h.z, h.z, h.z + 1.5]:
		if absf(_dist(p + f * s) - d) > 0.3:
			return []
	if _dist(p - g * 1.7) > d - 1.5: # đường quá hẹp thì chắn lối
		return []
	for b in _bikes:
		if Vector2(b.x, b.z).distance_to(p) < h.z + 1.3:
			return []
	return _room(p, f, spec)


## Có thân cây nào trong khung xe không. Thân cây chỉ có va chạm quanh người chơi nên phải hỏi danh sách của Solids.
func _wooded(p: Vector2, f: Vector2, h: Vector3, room: float) -> bool:
	var o := Vector3(p.x, _m.terrain.surface_at(p.x, p.y), p.y)
	var e := Vector3(h.z + 1.0, 0.0, h.z + 1.0)
	for list: PackedFloat32Array in Solids._around(o - e, o + e):
		for k in range(0, list.size(), 4):
			var r := Vector2(list[k], list[k + 1]) - p
			var wide := list[k + 2] + room
			if absf(list[k + 3] - o.y) < 3.0 and absf(r.dot(f)) < h.z + wide and absf(r.dot(f.orthogonal())) < h.x + wide:
				return true
	return false


## Trước mũi xe còn thoáng để lái ra. Xe dài thì hai bên cũng phải thoáng, không chui vào ngõ.
func _open(p: Vector2, f: Vector2, spec: Dictionary) -> bool:
	var ways := [f * 2.5]
	if (spec.half as Vector3).z > 4.0:
		ways += [f * 7.0, f.orthogonal() * 1.2, -f.orthogonal() * 1.2]
	for w: Vector2 in ways:
		if _room(p + w, f, spec).is_empty():
			return false
	return true


## Mặt phẳng, không vướng gì, có chỗ mở cửa.
func _room(p: Vector2, f: Vector2, spec: Dictionary) -> Array:
	var h: Vector3 = spec.half
	var g := Vector2(-f.y, f.x)
	if _wooded(p, f, h, 0.4):
		return []
	for t: Array in _taken:
		if (t[0] as Vector2).distance_to(p) < float(t[1]) + h.z + 1.6:
			return []
	var y: float = _m.terrain.surface_at(p.x, p.y)
	var low := INF
	var high := -INF
	for c: Array in [[-1, -1], [1, -1], [-1, 1], [1, 1], [0, 0]]:
		var q := p + g * h.x * float(c[0]) + f * h.z * float(c[1])
		var hit := _ray(q.x, q.y, y)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.985 or not (_m.terrain.is_ancestor_of(hit.collider) or absf(hit.position.y - y) < 0.35):
			return []
		low = minf(low, hit.position.y)
		high = maxf(high, hit.position.y)
	if high - low > 0.30 + h.z * 0.10:
		return []
	var box := BoxShape3D.new()
	box.size = Vector3(h.x * 2.0 + 0.3, 1.5, h.z * 2.0 + 0.9)
	var o := PhysicsShapeQueryParameters3D.new()
	o.shape = box
	o.transform = Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.y)), Vector3(p.x, high + 1.05, p.y))
	var space: PhysicsDirectSpaceState3D = _m.get_world_3d().direct_space_state
	if not space.intersect_shape(o, 1).is_empty():
		return []
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.7
	o = PhysicsShapeQueryParameters3D.new()
	o.shape = body
	var st: Vector3 = spec.stand
	var w := p + g * st.x - f * st.z
	o.transform = Transform3D(Basis.IDENTITY, Vector3(w.x, high + 1.05, w.y))
	if not space.intersect_shape(o, 1).is_empty():
		return []
	return [p, f, (low + high) * 0.5]


func _run() -> void:
	for i in 20:
		await physics_frame
	for v: Vehicle in _m.fleet.cars: # xe của lần tìm trước
		v.free()
	_m.fleet.cars.clear()
	var out := []
	for mmi: MultiMeshInstance3D in _m.find_children("ParkedBikes*", "MultiMeshInstance3D", true, false):
		for i in mmi.multimesh.instance_count:
			_bikes.append(mmi.global_transform * mmi.multimesh.get_instance_transform(i).origin)
	for p: Dictionary in _m.find_child("Crowd", true, false)._people:
		if not p.walking:
			_bikes.append(p.pos)
	var again := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--again="):
			again = a.substr(8)
	if again != "":
		await _again(again)
		return
	if "--clear-lanes" in OS.get_cmdline_user_args():
		await _clear_lanes()
		return
	if "--clear-trees" in OS.get_cmdline_user_args():
		await _clear_lanes(true)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--slide="):
			await _clear_lanes(true, Array(a.substr(8).split(",")).map(func(t: String) -> int: return int(t)))
			return
	var cycles := "--xe-dap" in OS.get_cmdline_user_args()
	var more := "--more" in OS.get_cmdline_user_args() or cycles
	if more:
		out = Fleet.read()
		for e: Array in out:
			_taken.append([Vector2(e[2], -float(e[3])), (Vehicle.KINDS[e[0]].half as Vector3).z])
	# Bốn chỗ xe điện ở sân quay xe Cát Cò 1 (thay các khối vàng dựng tạm trước đây).
	for s: Array in [] if more else JSON.parse_string(FileAccess.get_file_as_string("res://data/cat_co_buildings.json")).buses.spots:
		var a := deg_to_rad(float(s[2]))
		var f := Vector2(cos(a), sin(a)) # đông, bắc
		out.append(["xe_dien", ["vang", "xanh"][out.size() % 2], s[0], s[1], snappedf(rad_to_deg(atan2(f.x, f.y)), 0.1), "cat-co-1", 14.52])
		_taken.append([Vector2(s[0], -float(s[1])), 2.6])
	for w: Array in CYCLES if cycles else (MORE if more else WANT):
		var at := Vector2.INF
		for loc: Dictionary in _m.locations:
			if loc.get("id", "") == w[0]:
				at = Vector2(loc.game[0], -float(loc.game[1]))
		if at == Vector2.INF:
			print("KHÔNG CÓ địa danh ", w[0])
			continue
		_gather(at, w[1])
		_m.teleport(w[0])
		for i in 40:
			await physics_frame
		for c: Array in w[2]:
			var spec: Dictionary = Vehicle.KINDS[c[0]]
			var found := []
			var r := 7.0
			while r < float(w[1]) and found.is_empty():
				var n := int(r * TAU / 0.7)
				for k in n:
					found = _try(at + Vector2.from_angle(TAU * k / n) * r, spec)
					if not found.is_empty():
						break
				r += 0.3
			if found.is_empty():
				print("HẾT CHỖ %s %s" % [w[0], c[0]])
				continue
			var p: Vector2 = found[0]
			var f: Vector2 = found[1]
			_taken.append([p, (spec.half as Vector3).z])
			out.append([c[0], c[1], snappedf(p.x, 0.01), snappedf(-p.y, 0.01), snappedf(rad_to_deg(atan2(f.x, -f.y)), 0.1), w[0]])
			print("%-22s %-12s cách %.0f m, cao %.2f" % [w[0], c[0], p.distance_to(at), found[2]])
	_save(out)
	quit()


func _again(which: String) -> void:
	var list := Fleet.read()
	for e: Array in list:
		_taken.append([Vector2(e[2], -float(e[3])), (Vehicle.KINDS[e[0]].half as Vector3).z + (4.0 if str(list.find(e)) in which.split(",") else 0.0)])
	for n: String in which.split(","):
		var e: Array = list[int(n)]
		var at := Vector2.INF
		for loc: Dictionary in _m.locations:
			if loc.get("id", "") == e[5]:
				at = Vector2(loc.game[0], -float(loc.game[1]))
		_gather(at, 120.0)
		_m.teleport(e[5])
		for i in 40:
			await physics_frame
		var found := []
		var r := 12.0
		while r < 120.0 and found.is_empty():
			var k := 0.0
			while k < TAU and found.is_empty():
				found = _try(at + Vector2.from_angle(k) * r, Vehicle.KINDS[e[0]])
				k += 0.7 / r
			r += 0.3
		if found.is_empty():
			print("HẾT CHỖ ", e)
			continue
		e[2] = snappedf(found[0].x, 0.01)
		e[3] = snappedf(-found[0].y, 0.01)
		e[4] = snappedf(rad_to_deg(atan2(found[1].x, -found[1].y)), 0.1)
		_taken.append([found[0], (Vehicle.KINDS[e[0]].half as Vector3).z])
		print("đổi ", n, " ", e)
	_save(list)
	quit()


## Xe đậu lấn vào làn ô tô của xe NPC (data/traffic.f32, tính lúc coi như không có xe đậu) thì dời sang chỗ gần nhất không lấn:
## sát lề đường rộng hoặc trên nền đã lát cạnh đường. Xe bị cây mọc xuyên qua cũng dời; `trees`: chỉ dời những xe đó.
func _clear_lanes(trees := false, only := []) -> void:
	var list := Fleet.read()
	var raw := FileAccess.get_file_as_bytes("res://data/traffic.f32").to_float32_array()
	var lane := {} # ô 8 m -> [x, z, hẹp hơn ô tô bao nhiêu] điểm làn
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic.json")).segs:
		var first := int(s.at)
		var last := first + int(s.n) - 1
		for i in range(first, last + 1):
			var c := Vector2(raw[i * 7], raw[i * 7 + 2])
			var b := mini(i + 1, last) * 7
			var a := maxi(i - 1, first) * 7
			var way := Vector2(raw[b] - raw[a], raw[b + 2] - raw[a + 2]).normalized()
			for q: Vector3 in ([Vector3(c.x, c.y, 0.0)] if int(s.ok) & 2 else []) + ([Vector3(c.x - way.y * raw[i * 7 + 3], c.y + way.x * raw[i * 7 + 3], -0.5)] if int(s.ok) & 1 else []): # xe máy chạy lệch phải và hẹp hơn ô tô
				var key := Vector2i((Vector2(q.x, q.y) / 8.0).floor())
				if not lane.has(key):
					lane[key] = []
				lane[key].append(q)
	var bus := BusLines.read()
	if not bus.is_empty():
		var b32 := FileAccess.get_file_as_bytes("res://data/bus.f32").to_float32_array()
		for r: Dictionary in bus.routes:
			var doors := {}
			for st: Dictionary in r.stops:
				doors[int(st.i)] = true
			for i in int(r.n):
				var c := Vector2(b32[(int(r.at) + i) * 4], b32[(int(r.at) + i) * 4 + 2])
				var b := (int(r.at) + mini(i + 1, int(r.n) - 1)) * 4
				var a := (int(r.at) + maxi(i - 1, 0)) * 4
				var way := Vector2(b32[b] - b32[a], b32[b + 2] - b32[a + 2]).normalized()
				var spots := [Vector3(c.x, c.y, 0.55)]
				if doors.has(i):
					for m: float in [-3.5, -1.5, 0.5, 2.5, 4.0]:
						var w := c + way * m + way.orthogonal() * -2.4
						spots.append(Vector3(w.x, w.y, -0.4))
						for st: Dictionary in r.stops: # chỗ đứng chờ: không để với tới xe đậu, phím F ở đó là để đợi xe buýt
							if int(st.i) == i:
								var wait := c + way.orthogonal() * -2.6
								spots.append(Vector3(wait.x, wait.y, 2.0))
								if st.has("pole"):
									spots.append(Vector3(st.pole[0], st.pole[2], 2.0))
				for q: Vector3 in spots:
					var key := Vector2i((Vector2(q.x, q.y) / 8.0).floor())
					if not lane.has(key):
						lane[key] = []
					lane[key].append(q)
	var inside := func(p: Vector2, f: Vector2, h: Vector3, room: float) -> bool:
		var c := Vector2i((p / 8.0).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for q: Vector3 in lane.get(c + Vector2i(x, y), []):
					var r := Vector2(q.x, q.y) - p
					if absf(r.dot(f)) < h.z + 1.2 and absf(r.dot(f.orthogonal())) < h.x + room + q.z:
						return true
		return false
	var bad := []
	for i in list.size():
		var e: Array = list[i]
		var h: Vector3 = Vehicle.KINDS[e[0]].half
		var p := Vector2(e[2], -float(e[3]))
		var a := deg_to_rad(float(e[4]))
		var f := Vector2(sin(a), -cos(a))
		if i in only or only.is_empty() and (_wooded(p, f, h, 0.0) or not trees and inside.call(p, f, h, 1.0)):
			bad.append(i)
		else:
			_taken.append([p, h.z])
	print("vướng cây: " if trees and only.is_empty() else "trượt: " if trees else "lấn làn, vướng cây: ", bad)
	for i: int in bad:
		var e: Array = list[i]
		var spec: Dictionary = Vehicle.KINDS[e[0]]
		var h: Vector3 = spec.half
		var at := Vector2(e[2], -float(e[3]))
		_gather(at, 170.0)
		_m.player.global_position = Vector3(at.x, _m.terrain.surface_at(at.x, at.y) + 1.0, at.y)
		for k in 30:
			await physics_frame
		var found := []
		if trees: # trượt dọc theo chỗ cũ, giữ nguyên hướng đậu
			var a := deg_to_rad(float(e[4]))
			var f := Vector2(sin(a), -cos(a))
			var best := INF
			for along in range(-80, 81):
				for side in range(-8, 9):
					var go := Vector2(along, side) * 0.3
					if go.length() + absf(go.y) >= best: # ngang tính gấp đôi: thà tiến lùi còn hơn lệch khỏi hàng
						continue
					var p := at + f * go.x + Vector2(-f.y, f.x) * go.y
					var got := _room(p, f, spec)
					if not got.is_empty() and _open(p, f, spec) and not inside.call(p, f, h, 1.25): # trước mũi xe cũng phải thoáng để còn lái ra
						found = got
						best = go.length() + absf(go.y)
		var r := 0.5
		while r < 170.0 and found.is_empty():
			var k := 0.0
			while k < TAU and found.is_empty():
				var p := at + Vector2.from_angle(k) * r
				k += 0.9 / r
				var d := _dist(p)
				if d < -h.x - 0.3 or d > 7.0:
					continue
				var got := _try(p, spec) if d < 0.0 else _beside(p, d, spec)
				if not got.is_empty() and _open(got[0], got[1], spec) and not inside.call(got[0], got[1], h, 1.25):
					found = got
			r += 0.4
		if found.is_empty():
			print("HẾT CHỖ ", i, " ", e)
			continue
		print("dời %d %s %.0f m" % [i, e[0], at.distance_to(found[0])], "" if _dist(found[0]) < 0.0 else " (cạnh đường)")
		e[2] = snappedf(found[0].x, 0.01)
		e[3] = snappedf(-found[0].y, 0.01)
		e[4] = snappedf(rad_to_deg(atan2(found[1].x, -found[1].y)), 0.1)
		_taken.append([found[0], h.z])
	_save(list)
	quit()


## Chỗ trên nền đã lát ngay cạnh lòng đường, xe song song với đường.
func _beside(p: Vector2, d: float, spec: Dictionary) -> Array:
	var h: Vector3 = spec.half
	if d < h.x + 0.25:
		return []
	var g := Vector2(_dist(p + Vector2(0.4, 0)) - _dist(p - Vector2(0.4, 0)), _dist(p + Vector2(0, 0.4)) - _dist(p - Vector2(0, 0.4)))
	if g.length() < 0.4:
		return []
	var f := g.normalized().orthogonal()
	for s: float in [-h.z, 0.0, h.z]:
		var q := p + f * s
		var c: Color = Sounds._pixel(_m.sounds._paved, _m.sounds._paved_box, Vector2(q.x, -q.y))
		if maxf(c.r, c.g) < 0.5 or _dist(q) < h.x + 0.1:
			return []
	for b in _bikes:
		if Vector2(b.x, b.z).distance_to(p) < h.z + 1.3:
			return []
	return _room(p, f, spec)


func _save(out: Array) -> void:
	var text := "{\n\"_ghi_chu\": \"Xe lái được: [kiểu, màu, x, bắc, hướng đầu xe (độ, 0 là bắc, theo chiều kim đồng hồ), địa danh, cao độ tối thiểu]. Vị trí đậu là TRANG TRÍ, tìm bằng tests/find_parking.gd\",\n\"vehicles\": [\n"
	for i in out.size():
		text += JSON.stringify(out[i]) + (",\n" if i < out.size() - 1 else "\n")
	text += "]}\n"
	var file := "res://data/vehicles.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			file = a.substr(6)
	FileAccess.open(file, FileAccess.WRITE).store_string(text)
	print("%d xe" % out.size())
