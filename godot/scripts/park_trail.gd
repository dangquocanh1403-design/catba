extends ParkKit
## Đường mòn lên rừng Kim Giao, tháp quan sát và đỉnh Ngự Lâm: bậc đá, lan can sơn đỏ, biển, đá chữ, tháp hai tầng (leo được), chòi đỉnh núi có cột mốc.
## Tuyến theo OSM; hình dáng theo ảnh khách chụp trên Google Maps và vinpearl.com. Số bậc, chỗ có lan can, vị trí từng ghế và biển nhỏ: ESTIMATED.

const STONE := Color("8f8b80")
const POST_RED := Color("b5482c")
const RAIL_GREY := Color("8d8f8c")

var park: NationalPark


func raise(from: NationalPark, leaves: Material, noise_tex: Texture2D) -> void:
	park = from
	ready_kit(from.ground, leaves, noise_tex)
	_steps()
	for k: String in ["len2", "len3", "xuong1", "xuong2", "noi", "doc", "tat", "thap", "dinh", "ven_ho"]:
		_group("PRail_" + k, _rails.bind(k), 170.0, 120.0)
	_group("PTrailSigns", _signs, 260.0, 90.0)
	_group("PKimGiao", _kim_giao_rock, 320.0, 120.0)
	_group("PTower", _tower, 1800.0, 260.0)
	_group("PTerrace", _terrace, 400.0, 120.0)
	_group("PSummit", _summit, 1500.0, 200.0)
	_figs()
	_vines()
	_finish_bushes("PTrailBush")
	_people()
	for k: String in site.trails:
		var way := _run(k, 2)
		if k == "dinh": # tuyến lên đỉnh kết thúc trước bậc chòi, trong chòi đã có lối đi riêng
			way = way.slice(0, way.size() - 3)
		walk_paths.append(["mon_" + k, way])


## Tuyến đường mòn thành điểm Godot, bám mặt đi được.
func _run(k: String, every := 1) -> Array:
	var out := []
	var list: Array = site.trails[k]
	for i in list.size():
		if i % every == 0 or i == list.size() - 1:
			var p := _g(list[i])
			out.append(_v(p, _h(p)))
	return out


func _slope(run: Array, i: int, reach := 2) -> float:
	var a: Vector3 = run[maxi(0, i - reach)]
	var b: Vector3 = run[mini(run.size() - 1, i + reach)]
	return (b.y - a.y) / maxf(Vector2(b.x - a.x, b.z - a.z).length(), 0.1)


## Bậc đá: mỗi bậc một phiến đá thô, cao 17 cm; đoạn thoải lát đá rời từng viên.
func _steps() -> void:
	var slabs := [[], [], []]
	var shade := [PackedColorArray(), PackedColorArray(), PackedColorArray()]
	var runs := []
	for k: String in site.trails:
		if not k.begins_with("ao_ech") and k != "bac":
			runs.append(_run(k))
	for run: Array in runs:
		var climbed := 0.0
		var walked := 0.0
		for i in run.size() - 1:
			var a: Vector3 = run[i]
			var b: Vector3 = run[i + 1]
			var flat := Vector2(b.x - a.x, b.z - a.z)
			var L := flat.length()
			var m := absf(_slope(run, i))
			var d := flat.normalized()
			var yaw := atan2(d.x, d.y)
			if m > 0.22:
				var rise := absf(b.y - a.y)
				var next := 0.17 - climbed
				while next <= rise:
					var t := next / maxf(rise, 0.001)
					var p := a.lerp(b, t)
					var kind := _rng.randi() % 3
					var wide := _rng.randf_range(0.92, 1.18)
					var basis := Basis(Vector3.UP, yaw + _rng.randf_range(-0.10, 0.10)) * Basis(Vector3.BACK, _rng.randf_range(-0.03, 0.03))
					slabs[kind].append(Transform3D(basis.scaled_local(Vector3(wide, 1.0, clampf(0.17 / m + 0.10, 0.36, 0.95) / 0.5)), p + Vector3(d.y, 0, -d.x) * _rng.randf_range(-0.07, 0.07) + Vector3.UP * 0.02))
					shade[kind].append(Color.WHITE.darkened(_rng.randf() * 0.28))
					next += 0.17
				climbed = rise - (next - 0.17)
			else:
				climbed = 0.0
				walked += L
				if walked > 0.9 and _rng.randf() < 0.55: # đá lót rải rác trên đoạn thoải
					walked = 0.0
					var kind := _rng.randi() % 3
					var p := a.lerp(b, _rng.randf()) + Vector3(d.y, 0, -d.x) * _rng.randf_range(-0.45, 0.45)
					p.y = ground.height(p.x, p.z)
					slabs[kind].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(_rng.randf_range(0.28, 0.48), 0.8, _rng.randf_range(0.8, 1.2))), p - Vector3.UP * 0.05))
					shade[kind].append(Color.WHITE.darkened(_rng.randf() * 0.35))
	for v in 3:
		_multi("PStep%d" % v, _slab_mesh(70 + v), slabs[v], 40.0, 0.0, 75.0, false, shade[v], PackedColorArray(), _mats.stonework if v == 2 else _mats.ramp)


## Phiến đá thô 1,45 x 0,22 x 0,5 m, mép lồi lõm.
func _slab_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return _proto(func() -> void:
		var top := []
		var low := []
		const N := 12
		for k in N:
			var a := TAU * k / N
			var c := Vector2(cos(a), sin(a))
			var p := Vector2(signf(c.x) * pow(absf(c.x), 0.45) * 0.72, signf(c.y) * pow(absf(c.y), 0.45) * 0.25) * rng.randf_range(0.90, 1.06)
			top.append(Vector3(p.x, 0.07 + rng.randf_range(-0.012, 0.012), p.y))
			low.append(Vector3(p.x * 1.03, -0.16, p.y * 1.06))
		for k in N:
			var k2 := (k + 1) % N
			var n: Vector3 = ((top[k] + top[k2]) * 0.5 * Vector3(1, 0, 1)).normalized()
			_quad("_", low[k], low[k2], top[k2], top[k], (n + Vector3.UP * 0.2).normalized(), STONE.darkened(0.12))
			_tri("_", Vector3(0, 0.08, 0), top[k], top[k2], Vector3.UP, STONE.lightened(0.04 * (k % 2))))


## Lan can: cột tròn đỏ cam, tay vịn xám, đặt bên phía vực ở đoạn dốc.
func _rails(k: String) -> void:
	_xf = Transform3D.IDENTITY
	var run := _run(k)
	var need := []
	for i in run.size():
		var d3: Vector3 = run[mini(i + 1, run.size() - 1)] - run[maxi(0, i - 1)]
		var o := Vector2(-d3.z, d3.x).normalized()
		var p := Vector2(run[i].x, run[i].z)
		var left := _h(p + o * 3.0) - float(run[i].y)
		var right := _h(p - o * 3.0) - float(run[i].y)
		var steep := absf(_slope(run, i, 3))
		var drop := minf(left, right)
		var side := 0.0
		if (steep > 0.44 and drop < -0.7) or drop < -2.4 or (k == "dinh" and drop < -0.8):
			side = 1.0 if left < right else -1.0
		need.append(side)
	var i := 0
	while i < run.size() - 3:
		if need[i] == 0.0:
			i += 1
			continue
		var side: float = need[i]
		var j := i
		while j < run.size() - 1 and (need[j] == side or (j + 3 < run.size() and need[j + 3] == side)):
			j += 1
		if j - i >= 5:
			_rail_run(run, i, j, side)
		i = j + 2


func _rail_run(run: Array, i0: int, i1: int, side: float) -> void:
	var pts := []
	for i in range(i0, i1 + 1, 2):
		var d3: Vector3 = run[mini(i + 1, run.size() - 1)] - run[maxi(0, i - 1)]
		var o := Vector2(-d3.z, d3.x).normalized() * side
		var p := Vector2(run[i].x, run[i].z) + o * 1.12
		pts.append(_v(p, _h(p)))
	for n in pts.size():
		var c: Vector3 = pts[n]
		_tube(c - Vector3.UP * 0.35, c + Vector3.UP * 1.0, 0.075, 0.07, POST_RED.darkened(0.12 * (n % 3)), "paint", 8, false)
		_turned("paint", c + Vector3.UP * 1.0, [[0.085, -0.02], [0.085, 0.03], [0.0, 0.05]], 8, POST_RED.lightened(0.1))
		if n + 1 < pts.size():
			var e: Vector3 = pts[n + 1]
			_tube(c + Vector3.UP * 0.92, e + Vector3.UP * 0.92, 0.052, 0.052, RAIL_GREY, "ramp", 8, false)
			_tube(c + Vector3.UP * 0.50, e + Vector3.UP * 0.50, 0.042, 0.042, POST_RED.darkened(0.08), "paint", 7, false)
			_solid(c, e, e + Vector3.UP * 1.0, c + Vector3.UP * 1.0)


# ---------- biển, đá chữ ----------

## Khung đứng cạnh đường mòn: điểm thứ i, lệch `off` m, quay mặt ra người đi lên (dir 1) hoặc đi xuống (-1).
func _beside_trail(k: String, i: int, off: float, dir := 1.0) -> void:
	var run := _run(k)
	i = clampi(i, 1, run.size() - 2)
	var d3: Vector3 = run[i + 1] - run[i - 1]
	var d := Vector2(d3.x, d3.z).normalized()
	var p := Vector2(run[i].x, run[i].z) + Vector2(-d.y, d.x) * off
	_facing(p, -d * dir + Vector2(d.y, -d.x) * signf(off) * 0.55)


func _signs() -> void:
	var white := Color.WHITE
	var yellow := Color("f4e07a")
	# đầu đường mòn: bảng tuyến lớn, cột trắng đỏ biển xanh dương
	_beside_trail("dau", 3, 3.0)
	_board2(2.8, 1.0, 1.9, Color("1d6b3a"), Color("6b4a2f"), [["ĐƯỜNG LÊN ĐỈNH NGỰ LÂM", 0.22, yellow], ["TRAIL TO NGU LAM PEAK", 0.14, white], ["Rừng Kim Giao  0,7 km", 0.13, white], ["Đỉnh Ngự Lâm  1,5 km", 0.13, white], ["Đi khoảng 45–60 phút · Mang theo nước uống", 0.10, white]])
	for q: Array in [["len1", 40, 1.9, ["CHÚ Ý ĐƯỜNG TRƠN", "SLIPPERY PATH"]], ["len2", 60, -1.8, ["GIỮ GÌN VỆ SINH RỪNG", "KEEP THE FOREST CLEAN"]], ["len3", 90, 1.8, ["KHÔNG BẺ CÀNH, HÁI HOA", "DO NOT PICK PLANTS"]], ["doc", 60, 1.8, ["NGỰ LÂM", "NGU LAM  ›"]], ["doc", 170, -1.8, ["CẨN THẬN DỐC ĐỨNG", "STEEP SLOPE"]]]:
		_beside_trail(q[0], q[1], q[2])
		_blue_sign(q[3])
	_beside_trail("dinh", 9, -1.9)
	_board2(1.15, 1.0, 0.5, SIGN_GREEN, Color("6b4a2f"), [["NGỰ LÂM 150M", 0.17, white]])
	_beside_trail("tat", 3, 1.9)
	_board2(1.3, 1.0, 0.5, SIGN_GREEN, Color("6b4a2f"), [["LỐI XUỐNG · WAY DOWN", 0.13, white]])
	# rừng Kim Giao, vườn thực vật
	_facing(_g(site.kg_board), Vector2(-0.4, 0.92))
	_board2(2.4, 0.95, 1.5, Color("dfe6cf"), Color("6b4a2f"), [["RỪNG KIM GIAO", 0.24, Color("1d5b39")], ["KIM GIAO FOREST", 0.15, Color("1d5b39")], ["Nageia fleuryi", 0.11, Color("4a3a2a")], ["Gỗ vàng thơm, xưa dùng làm đũa thử độc", 0.09, Color("4a3a2a")]])
	_facing(_g([site.botanic[0], site.botanic[1] + 1.5]), Vector2(-0.35, 0.94))
	_board2(2.6, 0.95, 1.5, Color("1d6b3a"), Color("6b4a2f"), [["VƯỜN THỰC VẬT", 0.25, yellow], ["BOTANICAL GARDEN", 0.15, white], ["Hơn 1.500 loài thực vật trên đảo", 0.10, white]])
	# đường đi Ao Ếch, Việt Hải
	_beside_trail("ao_ech", 10, 2.6)
	_board2(2.0, 1.0, 1.0, SIGN_GREEN, Color("6b4a2f"), [["AO ẾCH · VIỆT HẢI", 0.20, yellow], ["AO ECH – VIET HAI TRAIL", 0.12, white]])
	# ghế đá, thùng rác dọc đường
	for q: Array in [["len2", 100, 1.9], ["len3", 60, -1.9], ["kim_giao", 30, 2.0], ["bac_da", 12, -2.0], ["doc", 110, 1.9], ["tat", 130, -1.9]]:
		_beside_trail(q[0], q[1], q[2])
		_stone_bench(Vector3.ZERO, 1.3)
	for q: Array in [["dau", 12, -2.2], ["kim_giao", 8, -2.0], ["doc", 20, -1.9], ["thap", 80, 2.0]]:
		_beside_trail(q[0], q[1], q[2])
		_pot_bin(Vector3.ZERO)


## Biển xanh dương nhỏ trên cột sơn trắng đỏ.
func _blue_sign(words: Array) -> void:
	for k in 7:
		_tube(Vector3(0, -0.3 + 0.34 * k, 0), Vector3(0, 0.04 + 0.34 * k, 0), 0.04, 0.04, Color("e9e8e2") if k % 2 else Color("c23a2a"), "trim", 8, k == 6)
	_post_hit(Vector3.ZERO, 0.06, 1.9)
	_box3("trim", Vector3(-0.62, 1.35, 0.04), Vector3(0.62, 1.95, 0.075), Color("1b57a6"))
	_quad("plain", Vector3(-0.58, 1.39, 0.077), Vector3(0.58, 1.39, 0.077), Vector3(0.58, 1.91, 0.077), Vector3(-0.58, 1.91, 0.077), Vector3.BACK, Color("2263b5"))
	_label(words[0], Vector3(0, 1.74, 0.09), Vector3.BACK, 0.13, 1.08, Color.WHITE, 35.0, 2)
	_label(words[1], Vector3(0, 1.52, 0.09), Vector3.BACK, 0.10, 1.05, Color("e6eef8"), 25.0)


func _stone_bench(c: Vector3, w: float) -> void:
	for s: float in [-1.0, 1.0]:
		_box3("ramp", c + Vector3(s * w * 0.36 - 0.12, -0.3, -0.17), c + Vector3(s * w * 0.36 + 0.12, 0.38, 0.17), Color("8b877b"))
	_box3("ramp", c + Vector3(-w * 0.5, 0.38, -0.22), c + Vector3(w * 0.5, 0.48, 0.22), Color("a29e91"), true)


## Thùng rác xi măng hình chum đỏ.
func _pot_bin(c: Vector3) -> void:
	_turned("paint", c, [[0.20, -0.1], [0.27, 0.14], [0.31, 0.40], [0.27, 0.62], [0.20, 0.72], [0.24, 0.80], [0.17, 0.80], [0.15, 0.62]], 12, Color("a5402a"))
	_post_hit(c, 0.26, 0.8)


## Tảng đá tự nhiên lồi lõm: bán kính theo ba trục, `seed_value` chọn dáng.
func _boulder(c: Vector3, r: Vector3, seed_value: int, flat_front := 0.0, col := Color(1, 1, 1)) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var wob := []
	for k in 6:
		wob.append([Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(2.2, 5.4), rng.randf() * TAU, rng.randf_range(0.03, 0.10)])
	const R := 10
	const S := 16
	var grid := []
	for i in R + 1:
		var row := []
		for k in S:
			var phi := PI * i / R
			var a := TAU * k / S
			var u := Vector3(sin(phi) * cos(a), cos(phi), sin(phi) * sin(a))
			var q := 1.0
			for e: Array in wob:
				q += float(e[3]) * sin(u.dot(e[0]) * float(e[1]) + float(e[2]))
			var p := u * q * r
			if flat_front > 0.0 and p.z > r.z * flat_front:
				p.z = r.z * flat_front + (p.z - r.z * flat_front) * 0.12
			row.append(c + p)
		grid.append(row)
	for i in R:
		for k in S:
			var k2 := (k + 1) % S
			var a: Vector3 = grid[i][k]
			var b: Vector3 = grid[i][k2]
			var d: Vector3 = grid[i + 1][k2]
			var e: Vector3 = grid[i + 1][k]
			var n := (d - a).cross(e - b).normalized() if i < R else Vector3.DOWN
			var m := (a + b + d + e) * 0.25 - c
			if n.dot(m) < 0.0:
				n = -n
			_quad("rock", a, b, d, e, n, Color(0.82 + 0.18 * float(R - i) / R, col.g, col.b))
			if i > 0 and i < R - 1:
				_solid(a, b, d, e)


func _kim_giao_rock() -> void:
	# tảng đá khắc chữ trắng, quay ra lối đi
	var p := _g(site.kg_rock)
	var bench := _g(site.kg_bench)
	_facing(p, (bench - p).normalized())
	_boulder(Vector3(0, 0.75, -0.3), Vector3(1.9, 1.75, 1.1), 11, 0.62)
	_boulder(Vector3(-2.3, 0.15, -0.6), Vector3(0.9, 0.7, 0.8), 12)
	_boulder(Vector3(2.4, 0.2, -0.2), Vector3(0.8, 0.9, 0.9), 13)
	_label("ĐỈNH KIM GIAO", Vector3(0, 1.35, 0.62), Vector3(0, 0.04, 1), 0.52, 2.7, Color("f4f3ee"), 90.0, 9)
	_label("KIM GIAO PEAK", Vector3(0, 0.88, 0.62), Vector3(0, 0.04, 1), 0.24, 1.9, Color("f4f3ee"), 45.0, 5)
	for q: Array in [[-1.5, 3.2, 1.2], [1.7, 3.6, 1.2], [3.4, 1.6, 1.0]]:
		if _to_trail(_xf * Vector3(q[0], 0, q[1])) < 1.5:
			continue
		_stone_bench(Vector3(q[0], _fall(Vector3(q[0], 0, q[1])), q[1]), q[2])
	if _to_trail(_xf * Vector3(0.2, 0, 4.4)) < 1.6:
		return
	_turned("ramp", Vector3(0.2, _fall(Vector3(0.2, 0, 4.0)), 4.4), [[0.24, -0.2], [0.16, 0.1], [0.16, 0.6], [0.55, 0.64], [0.55, 0.74], [0.0, 0.75]], 14, Color("a29e91"))
	_post_hit(Vector3(0.2, 0, 4.4), 0.5, 0.75)


## Khoảng cách ngang từ một điểm tới lối mòn gần nhất.
func _to_trail(p: Vector3) -> float:
	var best := INF
	for k: String in site.trails:
		for q: Array in site.trails[k]:
			best = minf(best, Vector2(p.x - float(q[0]), p.z + float(q[1])).length())
	return best


func _fall(p: Vector3) -> float:
	var w := _xf * p
	return ground.height(w.x, w.z) - _xf.origin.y


# ---------- tháp quan sát ----------

func _tower() -> void:
	var p := _g(site.tower)
	var foot := _g(site.tower_foot)
	_facing(p, (foot - p).normalized(), float(site.tower[2]) + 0.05)
	const S := 2.05 # nửa cạnh
	const F1 := 0.42
	const F2 := 3.42
	const TOP := 6.25
	var paint := func(a: float, y: float) -> Color: # sơn đỏ cam bong lộ nền trắng
		var q := sin(a * 31.0 + y * 7.3) + sin(a * 13.0 - y * 4.1) + sin(y * 11.0)
		return Color("d9d3c6") if q > 1.45 else POST_RED.darkened(0.10 * absf(sin(y * 3.0)))
	_box3("ramp", Vector3(-S - 0.35, -0.7, -S - 0.35), Vector3(S + 0.35, F1, S + 0.35), Color("a39f93"), true)
	_quad("tile", Vector3(-S - 0.3, F1 + 0.012, -S - 0.3), Vector3(S + 0.3, F1 + 0.012, -S - 0.3), Vector3(S + 0.3, F1 + 0.012, S + 0.3), Vector3(-S - 0.3, F1 + 0.012, S + 0.3), Vector3.UP, Color("b9c4cc"))
	for x: float in [-S, S]:
		for z: float in [-S, S]:
			var prof := []
			for k in 26:
				prof.append([0.17, F1 + (TOP - F1) * k / 25.0])
			_turned("paint", Vector3(x, 0, z), prof, 14, POST_RED, paint)
			_post_hit(Vector3(x, F1, z), 0.17, TOP - F1)
	# sàn hai: dầm cam, gạch xanh trắng, cầu thang phía trái
	_box3("paint", Vector3(-S - 0.45, F2 - 0.24, -S - 0.45), Vector3(S + 0.45, F2, S + 0.45), Color("d0763f"), true)
	for i in 10:
		for k in 10:
			var a := -S - 0.45 + (S * 2.0 + 0.9) * i / 10.0
			var b := -S - 0.45 + (S * 2.0 + 0.9) * k / 10.0
			var w := (S * 2.0 + 0.9) / 10.0
			_quad("tile", Vector3(a, F2 + 0.012, b), Vector3(a + w, F2 + 0.012, b), Vector3(a + w, F2 + 0.012, b + w), Vector3(a, F2 + 0.012, b + w), Vector3.UP, Color("6f93ad") if (i + k) % 2 else Color("dfe3e2"))
	# lan can: song cam, tay vịn tròn sẫm
	for f: float in [F1, F2]:
		var reach := S + (0.38 if f == F2 else 0.0)
		var sides := [[Vector3(-reach, f, -reach), Vector3(reach, f, -reach)], [Vector3(reach, f, -reach), Vector3(reach, f, reach)]]
		if f == F1:
			sides.append([Vector3(-reach, f, reach), Vector3(-0.75, f, reach)])
			sides.append([Vector3(0.75, f, reach), Vector3(reach, f, reach)])
			sides.append([Vector3(-reach, f, -reach), Vector3(-reach, f, reach)])
		else:
			sides.append([Vector3(-reach, f, reach), Vector3(reach, f, reach)])
			sides.append([Vector3(-reach, f, -reach + 1.70), Vector3(-reach, f, reach)])
		for e: Array in sides:
			_pickets(e[0], e[1])
	# cầu thang ngoài bên trái (đường lên đỉnh đi sát bên phải tháp), dốc lên từ mặt trước
	var z0 := S + 1.15
	var z1 := -S + 1.35
	var n := 18
	var rise := (F2 - 0.0) / n
	var run := (z0 - z1) / n
	var sx0 := -S - 1.42
	var sx1 := -S - 0.42
	for k in n:
		_box3("ramp", Vector3(sx0, rise * k - 0.02 if k else -0.7, z0 - run * (k + 1) - 0.03), Vector3(sx1, rise * (k + 1), z0 - run * k), Color("b1ada1"))
	_quad("paint", Vector3(sx0, -0.15, z0 - run), Vector3(sx1, -0.15, z0 - run), Vector3(sx1, F2 - 0.28, z1 - 0.05), Vector3(sx0, F2 - 0.28, z1 - 0.05), Vector3(0, -0.8, -0.6), Color("c9713d"))
	_solid(Vector3(sx0, 0.0, z0 + 0.05), Vector3(sx1, 0.0, z0 + 0.05), Vector3(sx1, F2, z1), Vector3(sx0, F2, z1))
	_box3("ramp", Vector3(sx0, F2 - 0.2, -S - 0.45), Vector3(sx1 + 0.05, F2, z1), Color("b1ada1"), true)
	_pickets(Vector3(sx0, 0.05, z0), Vector3(sx0, F2, z1))
	_pickets(Vector3(sx0, F2, z1), Vector3(sx0, F2, -S - 0.4))
	_pickets(Vector3(sx0, F2, -S - 0.4), Vector3(sx1 + 0.04, F2, -S - 0.4))
	# trần cam, mái chóp ngói xanh vảy cá
	_box3("paint", Vector3(-S - 0.2, TOP - 0.02, -S - 0.2), Vector3(S + 0.2, TOP + 0.2, S + 0.2), Color("d0763f"))
	_hip_roof("roof", -S - 1.05, S + 1.05, -S - 1.05, S + 1.05, TOP + 0.12, 1.75, Color("4f7f63"), Color("d9854c"))
	_turned("trim", Vector3(0, TOP + 1.82, 0), [[0.16, 0.0], [0.09, 0.14], [0.14, 0.26], [0.0, 0.5]], 9, Color("4a6f58"))
	# bậc xi măng lên sàn một
	_box3("ramp", Vector3(-0.9, -0.7, S + 0.35), Vector3(0.9, F1 * 0.5, S + 0.72), Color("a9a598"), true)
	_label("CẤM TRÈO QUA LAN CAN", Vector3(0, F2 + 0.62, S + 0.46), Vector3.BACK, 0.14, 1.9, Color("fff0c8"), 30.0, 3)
	var mid_x := (sx0 + sx1) * 0.5
	var low := Vector3(mid_x, 0, z0 + 1.6)
	low.y = _fall(low)
	walk_paths.append(["thap_leo", [_xf * low, _xf * Vector3(mid_x, 0.05, z0 + 0.35), _xf * Vector3(mid_x, 0.2, z0 - 0.1), _xf * Vector3(mid_x, F2 * 0.5, (z0 + z1) * 0.5), _xf * Vector3(mid_x, F2, z1 - 0.2), _xf * Vector3(mid_x, F2, -S + 0.78), _xf * Vector3(-S + 0.5, F2, -S + 0.78), _xf * Vector3(1.2, F2, -0.6)]])
	Crowd.add("nu_tre", PackedVector3Array([_xf * Vector3(-1.5, F2 + 0.02, 1.7)]), _xf.basis.get_euler().y + PI + 0.3, false, Color("d59ab0"))
	Crowd.add("nam_tre", PackedVector3Array([_xf * Vector3(-0.8, F2 + 0.02, 1.8)]), _xf.basis.get_euler().y + PI, false, Color("35689f"))
	_box3("steel", Vector3(-0.02, TOP - 0.3, -0.02), Vector3(0.02, TOP, 0.02), Color("6c7274"))


## Lan can song đứng giữa hai điểm (có thể dốc).
func _pickets(a: Vector3, b: Vector3, h := 1.0) -> void:
	var up := Vector3.UP
	var n := maxi(1, int(Vector2(b.x - a.x, b.z - a.z).length() / 0.17))
	for k in range(1, n):
		var p := a.lerp(b, float(k) / n)
		_tube(p, p + up * (h - 0.05), 0.014, 0.014, Color("cf6a38"), "trim", 5, false)
	_tube(a + up * h, b + up * h, 0.045, 0.045, Color("4c3a30"), "trim", 8, false)
	_tube(a + up * 0.12, b + up * 0.12, 0.022, 0.022, Color("cf6a38"), "trim", 6, false)
	_solid(a, b, b + up * h, a + up * h)


## Sân đất cạnh chân tháp: hai ghế xi măng đỏ nghiêng, rào tròn đỏ, biển xanh, thùng rác.
func _terrace() -> void:
	var foot := _g(site.tower_foot)
	var p := _g(site.tower)
	var face := (foot - p).normalized()
	_facing(foot + face * 0.4, -face)
	for s: float in [-1.0, 1.0]:
		var x := s * 2.5
		var y := _fall(Vector3(x, 0, 0))
		_box3("paint", Vector3(x - 0.8, y - 0.4, -0.25), Vector3(x + 0.8, y + 0.42, 0.25), Color("9c3f2a"), true)
		_quad("paint", Vector3(x - 0.8, y + 0.42, -0.2), Vector3(x + 0.8, y + 0.42, -0.2), Vector3(x + 0.8, y + 0.98, -0.52), Vector3(x - 0.8, y + 0.98, -0.52), Vector3(0, 0.5, 0.86), Color("ab4a31"))
		_quad("paint", Vector3(x - 0.8, y + 0.3, -0.28), Vector3(x + 0.8, y + 0.3, -0.28), Vector3(x + 0.8, y + 0.98, -0.58), Vector3(x - 0.8, y + 0.98, -0.58), Vector3(0, -0.4, -0.9), Color("8b3826"))
	_pot_bin(Vector3(3.9, _fall(Vector3(3.9, 0, 0.6)), 0.6))
	_xf = _xf * Transform3D(Basis(Vector3.UP, -0.4), Vector3(-4.1, _fall(Vector3(-4.1, 0, 0.8)), 0.8))
	_board2(1.5, 1.05, 0.62, Color("1b57a6"), Color("c23a2a"), [["ĐỈNH NGỰ LÂM", 0.19, Color.WHITE], ["NGU LAM PEAK", 0.12, Color("e6eef8")]])


# ---------- đỉnh Ngự Lâm ----------

func _summit() -> void:
	var p := Vector2(site.peak[0], -float(site.peak[1]))
	var run := _run("dinh")
	var a: Vector3 = run[run.size() - 9]
	_facing(p, (Vector2(a.x, a.z) - p).normalized(), float(site.peak[2]) + 0.05)
	const S := 1.85
	const F := 0.34
	const TOP := 2.75
	var post := Color("7a3b2a")
	var tile := Color("7c7f80")
	_box3("stonework", Vector3(-S - 0.45, -1.3, -S - 0.45), Vector3(S + 0.45, F, S + 0.45), Color("8f8c83"), true)
	_quad("tile", Vector3(-S - 0.4, F + 0.012, -S - 0.4), Vector3(S + 0.4, F + 0.012, -S - 0.4), Vector3(S + 0.4, F + 0.012, S + 0.4), Vector3(-S - 0.4, F + 0.012, S + 0.4), Vector3.UP, Color("b06a52"))
	_box3("stonework", Vector3(-0.8, -1.0, S + 0.45), Vector3(0.8, F * 0.5, S + 0.85), Color("8f8c83"), true)
	for x: float in [-S, S]:
		for z: float in [-S, S]:
			_box3("wood", Vector3(x - 0.13, F, z - 0.13), Vector3(x + 0.13, TOP, z + 0.13), post, true)
			_box3("ramp", Vector3(x - 0.18, F, z - 0.18), Vector3(x + 0.18, F + 0.2, z + 0.18), Color("8f8c83"))
	for e: Array in [[Vector3(-S, TOP - 0.1, -S), Vector3(S, TOP - 0.1, -S)], [Vector3(-S, TOP - 0.1, S), Vector3(S, TOP - 0.1, S)], [Vector3(-S, TOP - 0.1, -S), Vector3(-S, TOP - 0.1, S)], [Vector3(S, TOP - 0.1, -S), Vector3(S, TOP - 0.1, S)]]:
		_rod3("wood", e[0], e[1], 0.2, post)
	# lan can sẫm và ghế nan ba phía
	for e: Array in [[Vector3(-S, F, -S), Vector3(S, F, -S), Vector3.BACK], [Vector3(-S, F, -S), Vector3(-S, F, S), Vector3.RIGHT], [Vector3(S, F, -S), Vector3(S, F, S), Vector3.LEFT]]:
		var u: Vector3 = e[0]
		var v: Vector3 = e[1]
		var inn: Vector3 = e[2]
		_rod3("wood", u + Vector3.UP * 0.92, v + Vector3.UP * 0.92, 0.09, Color("3e2a20"))
		_rod3("wood", u + Vector3.UP * 0.56, v + Vector3.UP * 0.56, 0.06, Color("3e2a20"))
		for k in range(1, 11):
			var q := u.lerp(v, k / 11.0)
			_rod3("wood", q + Vector3.UP * 0.4, q + Vector3.UP * 0.9, 0.04, Color("3e2a20"))
		for k in 3:
			_rod3("wood", u.lerp(v, 0.05) + inn * (0.12 + 0.12 * k) + Vector3.UP * 0.44, u.lerp(v, 0.95) + inn * (0.12 + 0.12 * k) + Vector3.UP * 0.44, 0.07, Color("6b4a35"))
		for k in 3:
			var q := u.lerp(v, 0.2 + 0.3 * k)
			_box3("ramp", q + inn * 0.24 + Vector3(-0.07, 0, -0.07), q + inn * 0.24 + Vector3(0.07, 0.4, 0.07), Color("8f8c83"))
		_solid(u, v, v + Vector3.UP * 0.95, u + Vector3.UP * 0.95)
		_solid(u + inn * 0.42, v + inn * 0.42, v + inn * 0.42 + Vector3.UP * 0.46, u + inn * 0.42 + Vector3.UP * 0.46)
	_hip_roof("roof", -S - 0.75, S + 0.75, -S - 0.75, S + 0.75, TOP, 1.25, tile, Color("8a6a52"))
	_turned("trim", Vector3(0, TOP + 1.2, 0), [[0.15, 0.0], [0.08, 0.1], [0.17, 0.24], [0.08, 0.38], [0.0, 0.62]], 10, Color("8b4030"))
	# cột mốc hình chóp bốn mặt giữa chòi
	var half := 0.36
	var tip := Vector3(0, F + 1.62, 0)
	_box3("granite", Vector3(-0.5, F, -0.5), Vector3(0.5, F + 0.16, 0.5), Color("8f8c88"), true)
	for k in 4:
		var ang := PI * 0.5 * k
		var n := Vector3(sin(ang), 0, cos(ang))
		var s := Vector3(cos(ang), 0, -sin(ang))
		var b := Vector3(0, F + 0.16, 0)
		_tri("granite", b + n * half - s * half, b + n * half + s * half, tip, (n * 1.46 + Vector3.UP * half).normalized(), Color("b9b7b1"))
		var tilt := (n * 1.46 + Vector3.UP * half).normalized()
		for t: Array in [["NGỰ LÂM", 0.40, 0.13, 0.42], ["NGU LAM PEAK", 0.62, 0.07, 0.30], ["250M", 0.80, 0.11, 0.24]]:
			var h: float = t[1]
			_label(t[0], b + Vector3.UP * h + n * (half * (1.0 - h / 1.46) + 0.012), tilt, t[2], t[3], Color("8c1f18"), 22.0, 3)
	_solid(Vector3(-half, F, 0), Vector3(half, F, 0), Vector3(0.1, F + 1.5, 0), Vector3(-0.1, F + 1.5, 0))
	_solid(Vector3(0, F, -half), Vector3(0, F, half), Vector3(0, F + 1.5, 0.1), Vector3(0, F + 1.5, -0.1))
	walk_paths.append(["choi_dinh", [_xf * Vector3(0, _fall(Vector3(0, 0, S + 2.6)), S + 2.6), _xf * Vector3(0, _fall(Vector3(0, 0, S + 1.2)), S + 1.2), _xf * Vector3(0, F, S + 0.2), _xf * Vector3(-0.95, F, 1.0)]])
	# bảng xanh trắng, rào cột vuông giả gỗ
	var keep := _xf
	_xf = keep * Transform3D(Basis(Vector3.UP, -0.5), Vector3(3.3, _fall(Vector3(3.3, 0, 3.0)), 3.0))
	_board2(1.5, 0.95, 1.05, Color("e9f0e4"), Color("2c6b45"), [["ĐỈNH NGỰ LÂM", 0.18, Color("1d5b39")], ["NGU LAM PEAK · 225 m", 0.11, Color("1d5b39")], ["Cẩn thận đá sắc và vách dốc", 0.10, Color("9c2320")], ["Beware of sharp rocks and cliffs", 0.08, Color("9c2320")]])
	_xf = keep
	for arc: Array in [[-2.7, -0.7], [1.0, 2.5]]:
		var prev := Vector3.INF
		for k in 7:
			var ang := lerpf(arc[0], arc[1], k / 6.0)
			var q := Vector3(sin(ang) * 3.7, 0, -cos(ang) * 3.7)
			q.y = _fall(q)
			_box3("ramp", q + Vector3(-0.07, -0.5, -0.07), q + Vector3(0.07, 1.0, 0.07), Color("6b4a33"))
			if prev != Vector3.INF:
				for h: float in [0.45, 0.88]:
					_rod3("ramp", prev + Vector3.UP * h, q + Vector3.UP * h, 0.09, Color("7b563b"))
				_solid(prev, q, q + Vector3.UP * 1.0, prev + Vector3.UP * 1.0)
			prev = q
	# mỏm đá tai mèo xa nhất và cột sắt cũ dán đầy nhãn
	for e: Array in [[-1.6, -5.2, 1.3, 1.6, 21], [0.4, -5.8, 1.1, 2.1, 22], [1.9, -5.0, 0.9, 1.3, 23], [-0.6, -4.6, 0.8, 0.9, 24], [-4.8, -1.8, 1.0, 1.4, 25], [-5.0, 0.4, 0.8, 1.0, 26], [4.9, -1.4, 0.9, 1.2, 27]]:
		var c := Vector3(e[0], _fall(Vector3(e[0], 0, e[1])), e[1])
		_boulder(c, Vector3(e[2], e[3], float(e[2]) * 0.85), e[4])
	var foot := Vector3(0.4, _fall(Vector3(0.4, 0, -5.8)) + 1.9, -5.8)
	_tube(foot, foot + Vector3(0.06, 1.7, 0.02), 0.045, 0.045, Color("8b8f8e"), "steel", 9)
	for k in 26:
		var y := 0.25 + 0.055 * k
		var ang := k * 2.1
		var n := Vector3(cos(ang), 0, sin(ang))
		var s := n.cross(Vector3.UP) * 0.035
		var c := foot + Vector3(0.06 * y / 1.7, y, 0) + n * 0.047
		_quad("plain", c - s - Vector3.UP * 0.035, c + s - Vector3.UP * 0.035, c + s + Vector3.UP * 0.035, c - s + Vector3.UP * 0.035, n, [Color("c8392e"), Color("e6d35a"), Color("2f6fb8"), Color("ecebe4"), Color("3c8f4a")][k % 5])
	Crowd.add_group(_xf * Vector3(-2.2, _fall(Vector3(-2.2, 0, 3.0)), 3.0), 2, _rng, ["nam_tre", "nu_tre"])
	Crowd.add("nam_tre", PackedVector3Array([_xf * Vector3(1.0, F + 0.02, 0.9)]), _xf.basis.get_euler().y + PI, false, Color("b23a3a"))


# ---------- cây si rễ bạnh, dây leo ----------

func _figs() -> void:
	var at := []
	for q: Array in [["len2", 52, 2.7], ["len2", 138, -2.8], ["len3", 40, 2.8], ["len3", 132, -2.7], ["xuong1", 60, 2.8], ["doc", 36, -2.8], ["doc", 142, 2.7], ["tat", 70, 2.8], ["tat", 190, -2.8]]:
		var run := _run(q[0])
		var i := clampi(q[1], 1, run.size() - 2)
		var d3: Vector3 = run[i + 1] - run[i - 1]
		var p := Vector2(run[i].x, run[i].z) + Vector2(-d3.z, d3.x).normalized() * float(q[2])
		at.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.25)), _v(p, _h(p) - 0.15)))
	var root := _proto(func() -> void:
		for k in 9:
			var a := TAU * k / 9.0 + 0.25 * sin(k * 2.7)
			var d := Vector3(cos(a), 0, sin(a))
			var L := 1.5 + 0.7 * sin(k * 1.9)
			var bend := d.cross(Vector3.UP) * 0.35 * sin(k * 3.3)
			var pts := [Vector3(0, 2.6, 0) + d * 0.22, Vector3(0, 1.1, 0) + d * 0.42, d * 0.8 + Vector3.UP * 0.36, d * L + bend + Vector3.UP * 0.10, d * (L + 0.9) + bend * 2.0 - Vector3.UP * 0.18]
			for m in 4:
				_rod3("_", pts[m], pts[m + 1], [0.34, 0.30, 0.20, 0.13][m], Color("9a8a74").darkened(0.08 * (k % 2)))
		_limb(Vector3(0, -0.2, 0), Vector3(0.1, 5.4, 0.05), 0.52, 0.30, Color("8f806b"))
		for k in 7: # rễ phụ buông
			var a := TAU * k / 7.0
			_rod3("_", Vector3(cos(a) * 0.9, 5.0, sin(a) * 0.9), Vector3(cos(a) * 1.0, 0.0, sin(a) * 1.0), 0.05, Color("9a8a74")))
	_multi("PFigRoot", root, at, 60.0, 0.0, 120.0, true, PackedColorArray(), PackedColorArray(), _mats.wood)
	var bark := Pbr.bark(false, Color("8d7f6a"))
	var crown := at.map(func(t: Transform3D) -> Transform3D: return Transform3D(t.basis.scaled(Vector3.ONE * 1.5), t.origin))
	_multi("PFig", Vegetation._tree_mesh(0, bark, leaf_mat, 0), crown, 60.0, 0.0, 78.0)
	_multi("PFigFar", Vegetation._tree_mesh(1, bark, leaf_mat, 0), crown, 60.0, 78.0, 300.0)
	var body := StaticBody3D.new()
	body.name = "PFigBody"
	for t: Transform3D in at:
		var c := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.6
		cyl.height = 4.0
		c.shape = cyl
		c.position = t.origin + Vector3.UP * 2.0
		body.add_child(c)
	add_child(body)


func _vines() -> void:
	var at := []
	for k: String in ["len2", "len3", "xuong1", "xuong2", "doc", "tat"]:
		var run := _run(k)
		for i in range(6, run.size() - 4, 9):
			var d3: Vector3 = run[i + 1] - run[i - 1]
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var p := Vector2(run[i].x, run[i].z) + Vector2(-d3.z, d3.x).normalized() * side * _rng.randf_range(1.9, 3.2)
			at.append(Transform3D(Basis(Vector3.UP, atan2(d3.x, d3.z) + _rng.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * _rng.randf_range(0.85, 1.25)), _v(p, _h(p))))
	var vine := _proto(func() -> void:
		for v in 3:
			var prev := Vector3.INF
			for k in 13:
				var t := k / 12.0
				var q := Vector3(0.25 * sin(t * 9.0 + v) + 0.4 * (v - 1), 4.6 - 3.6 * sin(PI * t) * (0.55 + 0.2 * v), lerpf(-2.4, 2.4, t))
				if prev != Vector3.INF:
					_rod3("_", prev, q, 0.045 - 0.008 * v, Color("6b5a43"))
				prev = q)
	_multi("PVine", vine, at, 60.0, 0.0, 60.0, false, PackedColorArray(), PackedColorArray(), _mats.wood)


func _people() -> void:
	var stroll := func(k: String, i0: int, i1: int, kind: String, off: float) -> void:
		var run := _run(k)
		var path := PackedVector3Array()
		for i in range(mini(i0, run.size() - 2), mini(i1, run.size() - 1), 2):
			var d3: Vector3 = run[i + 1] - run[maxi(0, i - 1)]
			var p := Vector2(run[i].x, run[i].z) + Vector2(-d3.z, d3.x).normalized() * off
			path.append(_v(p, _h(p) + 0.01))
		Crowd.add(kind, path, 0.0, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	stroll.call("len1", 4, 60, "nam_tre", 0.35)
	stroll.call("len1", 2, 58, "nu_tre", -0.35)
	stroll.call("len2", 60, 110, "nam_tre", 0.3)
	stroll.call("kim_giao", 4, 60, "nu_tre", -0.3)
	stroll.call("doc", 30, 90, "nam_tre", 0.3)
	stroll.call("dinh", 20, 80, "nu_tre", 0.3)
	stroll.call("tat", 40, 110, "nam_tre", -0.3)
	var p := _g(site.kg_bench)
	var gap := (_g(site.kg_rock) - p).normalized()
	p += Vector2(-gap.y, gap.x) * 3.4 - gap * 0.6 # đứng nép một bên để không che tảng đá
	Crowd.add_group(_v(p, _h(p) + 0.01), 3, _rng, ["nam_tre", "nu_tre", "nam_so_mi"])
	p = _g(site.tower_foot)
	Crowd.add_group(_v(p, _h(p) + 0.01), 2, _rng, ["nam_tre", "nu_tre"])
