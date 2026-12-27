class_name AnimalHomes
extends RefCounted
## Chỗ ở của động vật (TRANG TRÍ). Chó, mèo, gà, chim sẻ đặt cạnh nhà đang hiển thị; bồ câu ở quảng trường; khỉ ở Đảo Khỉ (mia.vn ghi
## khoảng 20-30 con, ảnh Sun Paradise Land và mia.vn cho thấy khỉ vàng ngồi trên bãi đá, bậc đá); cò, diều hâu ven biển, trên vịnh.
## Tọa độ viết theo game (x đông, z bắc) rồi đổi dấu z sang Godot.

const TOWN := Vector2(60, 250) # tâm thị trấn (Godot x, z)


static func fill(houses: Array, terrain: IslandTerrain, road_dist: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	_by_houses(houses, road_dist, rng)
	_square()
	_shore(terrain)
	_sky(terrain)
	monkey_island()


## Mỗi căn nhà có thể có một điểm trước cửa; mỗi loài cách nhau một khoảng để không dồn cục.
static func _by_houses(houses: Array, road_dist: Callable, rng: RandomNumberGenerator) -> void:
	var order := range(houses.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: int = order[i]
		order[i] = order[j]
		order[j] = t
	# [loài, cách nhau trong phố, ngoài phố, tối đa trong phố, tối đa ngoài phố]
	var plans := [["cho", 42.0, 70.0, 75, 85], ["meo", 42.0, 85.0, 70, 45], ["ga", 1e9, 120.0, 0, 42], ["se", 65.0, 150.0, 34, 26]]
	var grids := {}
	var made := {}
	for i: int in order:
		var b: Dictionary = houses[i]
		if b.get("model", false) or not b.has("polygons"):
			continue
		var ring: Array = b.polygons[0][0]
		var poly := PackedVector2Array()
		for p: Array in ring:
			poly.append(Vector2(p[0], -float(p[1])))
		if poly.size() < 3:
			continue
		var in_town := poly[0].distance_to(TOWN) < 800.0
		for plan: Array in plans:
			var key: String = plan[0] + ("P" if in_town else "N")
			if int(made.get(key, 0)) >= int(plan[3] if in_town else plan[4]):
				continue
			var gap: float = plan[1] if in_town else plan[2]
			if _crowded(grids.get(plan[0], []), poly[0], gap):
				continue
			var at := _doorstep(poly, road_dist, rng)
			if at == Vector2.INF:
				continue
			if not grids.has(plan[0]):
				grids[plan[0]] = []
			grids[plan[0]].append(poly[0])
			made[key] = int(made.get(key, 0)) + 1
			match plan[0]:
				"cho":
					Animals.add("cho", at, 2 if rng.randf() < 0.16 else 1, {"roam": 13.0, "spread": 1.5})
				"meo":
					Animals.add("meo", at, 1, {"roam": 8.0})
				"ga":
					Animals.add("gatrong", at, 1, {"roam": 7.0})
					Animals.add("gamai", at, 2 + rng.randi() % 4, {"roam": 6.5, "spread": 3.0})
				"se":
					Animals.add("se", at, 4 + rng.randi() % 4, {"roam": 6.0, "spread": 2.6})
			break # mỗi nhà một thứ


static func _crowded(list: Array, p: Vector2, gap: float) -> bool:
	for q: Vector2 in list:
		if q.distance_squared_to(p) < gap * gap:
			return true
	return false


static func _doorstep(poly: PackedVector2Array, road_dist: Callable, rng: RandomNumberGenerator) -> Vector2:
	var n := poly.size()
	var start := rng.randi() % n
	for k in n:
		var a := poly[(start + k) % n]
		var b := poly[(start + k + 1) % n]
		if a.distance_to(b) < 2.5:
			continue
		var out := (b - a).orthogonal().normalized()
		var m := a.lerp(b, rng.randf_range(0.3, 0.7))
		if Geometry2D.is_point_in_polygon(m + out * 0.3, poly):
			out = -out
		var p := m + out * 1.7
		var d: float = road_dist.call(p)
		if d != INF and d > 0.25:
			return p
	return Vector2.INF


static func _g(x: float, z: float) -> Vector2:
	return Vector2(x, -z)


## Bồ câu ở hai quảng trường, sân chợ, sân trường; chim sẻ ở công viên và bãi tắm.
static func _square() -> void:
	for q: Array in [[207, -352, 20, 9.0], [232, -392, 12, 7.0], [46, -511, 16, 9.0], [-83, 8, 5, 3.0], [-434, 720, 6, 5.0], [-309, 736, 8, 6.0], [1160, 538, 8, 6.0], [20, 478, 7, 6.0]]:
		Animals.add("bocau", _g(q[0], q[1]), q[2], {"roam": q[3] + 4.0, "spread": q[3] * 0.6})
	for q: Array in [[185, -320], [240, -410], [20, -480], [70, -540], [585, -1010], [815, -815], [270, -1320], [-847, 322], [1175, 530], [-456, 866], [69, 386], [-7010, 12219], [-6925, 14366], [3204, 232]]:
		Animals.add("se", _g(q[0], q[1]), 6, {"roam": 6.0, "spread": 2.5})
	Animals.add("cho", _g(214, -362), 1, {"roam": 16.0, "coat": 0})
	Animals.add("cho", _g(560, -1016), 1, {"roam": 18.0, "coat": 4})
	Animals.add("cho", _g(-840, 318), 2, {"roam": 18.0, "spread": 3.0})
	Animals.add("cho", _g(1156, 545), 1, {"roam": 14.0, "coat": 3})
	Animals.add("cho", _g(3212, 238), 1, {"roam": 12.0, "coat": 0}) # chó của nhà hàng trên bãi Cát Dứa
	Animals.add("meo", _g(-83, 8), 2, {"roam": 9.0, "spread": 4.0})
	Animals.add("meo", _g(1168, 552), 1, {"roam": 8.0, "coat": 1})


static func _shore(terrain: IslandTerrain) -> void:
	for q: Array in [[-13760, 9760], [-13690, 9640], [-13800, 9560], [-6960, 14330], [-6890, 14360], [-7105, 13470], [-860, 296], [3158, 236], [3308, 452], [1640, 3726], [5784, 7030]]:
		Animals.add("co", _g(q[0], q[1]), 2, {"roam": 9.0, "spread": 5.0})
	for lk: Dictionary in terrain.lakes: # cò đứng mép hồ
		var ring: PackedVector2Array = lk.ring
		var n := mini(7, ring.size())
		for k in n:
			var p := ring[(k * ring.size()) / n]
			Animals.add("co", Vector2(p.x, -p.y), 1, {"roam": 8.0, "spread": 2.0})


static func _top(terrain: IslandTerrain, c: Vector2, r: float) -> float:
	var y := 0.0
	for i in 12:
		for k: float in [0.0, 0.5, 1.0]:
			var p := c + Vector2.from_angle(TAU * i / 12.0) * r * k
			y = maxf(y, terrain.height_at(p.x, p.y))
	return y


static func _sky(terrain: IslandTerrain) -> void:
	# diều hâu lượn vòng trên đỉnh núi đá và mặt vịnh
	for q: Array in [[3180, 120, 85, 2], [3420, 420, 95, 1], [2300, 1500, 110, 2], [1700, 3600, 90, 1], [5700, 6900, 100, 2], [5150, 8050, 80, 1], [1950, 6150, 90, 1], [1350, 700, 95, 2], [650, -700, 90, 1], [100, -900, 100, 1], [-500, 300, 95, 1],
			[-2900, 4700, 90, 1], [-6000, 7300, 110, 2], [-7050, 13800, 100, 2], [-13900, 9800, 110, 2], [-8400, 5200, 100, 1]]:
		var c := _g(q[0], q[1])
		var y := _top(terrain, c, float(q[2]) + 45.0) + 34.0
		var way := 1.0 if int(q[0]) % 4 else -1.0
		Animals.add("dieu_bay", c, q[3], {"sky": {"at": Vector3(c.x, y, c.y), "r": float(q[2]), "v": 9.5, "way": way}}, y)
	# đàn cò bay vòng: [các điểm x, z], cao tối thiểu, số con
	for q: Array in [[[[2950, 60], [3120, 180], [3080, 420], [2860, 560], [2640, 380], [2700, 130]], 16.0, 9], [[[-900, 200], [-620, 80], [-300, -20], [-160, -330], [-420, -560], [-800, -260]], 26.0, 8],
			[[[1080, 420], [1320, 300], [1560, 560], [1420, 900], [1150, 780]], 20.0, 7], [[[-13950, 9500], [-13500, 9400], [-13300, 9900], [-13700, 10250], [-14100, 9950]], 18.0, 11],
			[[[-7100, 14600], [-6700, 14500], [-6500, 14050], [-6850, 13900], [-7250, 14200]], 20.0, 8], [[[5500, 6700], [5800, 6850], [5950, 7150], [5650, 7300], [5350, 7050]], 22.0, 7]]:
		var pts := []
		for p: Array in q[0]:
			pts.append(Vector3(p[0], 0.0, -float(p[1])))
		var r := Animals.route(pts)
		var line: PackedVector3Array = r.route
		var hill := PackedFloat32Array()
		for p in line:
			var y := 0.0
			for d: Vector2 in [Vector2.ZERO, Vector2(14, 0), Vector2(-14, 0), Vector2(0, 14), Vector2(0, -14)]:
				y = maxf(y, terrain.height_at(p.x + d.x, p.z + d.y))
			hill.append(y)
		var n := line.size()
		var want := PackedFloat32Array()
		for i in n: # vượt trên mọi thứ trong 80 m trước sau (cây cao tới 12 m)
			var y: float = q[1]
			for k in range(-4, 5):
				y = maxf(y, hill[(i + k + n) % n] + 16.0)
			want.append(y)
		for i in n:
			var y := 0.0
			for k in range(-3, 4):
				y += want[(i + k + n) % n] / 7.0
			line[i].y = maxf(y, hill[i] + 14.0)
		var sky := {"route": line, "len": r.len, "v": 8.5, "at": line[0], "r": 260.0}
		var mid := Vector3.ZERO
		for p in line:
			mid += p / n
		sky.at = mid
		Animals.add("co_bay", Vector2(mid.x, mid.z), q[2], {"sky": sky}, mid.y)


## Đàn khỉ vàng ở Đảo Khỉ (Cát Dứa): 27 con quanh sân sau bãi, dọc bậc đá, trên đỉnh ngắm cảnh và bãi Cát Dứa 2.
static func monkey_island() -> void:
	const DUC := {"coat": 1, "size": 1.13}
	const CAI := {"coat": 0, "size": 0.98}
	const CON := {"coat": 2, "size": 0.56}
	for q: Array in [
		# sân sau bãi Cát Dứa 1, chân bậc đá
		[3199, 236, DUC, 1, 10.0], [3204, 230, CAI, 2, 9.0], [3203, 233, CON, 2, 6.0], [3176, 243, CAI, 1, 9.0], [3190, 229, CAI, 1, 9.0], [3223, 257, CAI, 2, 8.0], [3222, 254, CON, 1, 6.0],
		# dọc đường đá lên đỉnh
		[3240, 281, CAI, 1, 6.0], [3250, 288, DUC, 1, 6.0], [3259, 295, CAI, 2, 7.0], [3261, 297, CON, 2, 5.0], [3246, 304, CAI, 1, 6.0], [3227, 307, DUC, 1, 6.0], [3216, 303, CAI, 1, 6.0], [3203, 308, CAI, 1, 5.0],
		# bãi Cát Dứa 2
		[3318, 440, CAI, 2, 9.0], [3322, 446, DUC, 1, 9.0], [3319, 444, CON, 1, 6.0]]:
		Animals.add("khi", _g(q[0], q[1]), q[3], {"roam": q[4], "spread": 1.6}.merged(q[2]))
	# ngồi trên bờ kè đá sau bãi
	for q: Array in [[3155, 250.1, CAI, 0.4], [3172.5, 244.2, DUC, 0.1], [3195.5, 227.8, CAI, 0.8]]:
		Animals.add("khi", _g(q[0], q[1]), 1, {"fixed": true, "yaw": q[3]}.merged(q[2]))
