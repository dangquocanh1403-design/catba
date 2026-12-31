extends "res://tests/check_fences.gd"
## Tìm khoảnh đất đi bộ được nhưng bị rào kín, không có lối vào (lưới 1 m quanh mọi đường, ngõ, lối dạo).
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_pockets.gd -- --box=x0,x1,bắc0,bắc1 (tọa độ game)

const NEAR := 14.0


func _physics_process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		RenderingServer.render_loop_enabled = false
	if _f < 6:
		return false
	_space = _main.get_world_3d().direct_space_state
	var b := PackedFloat32Array([-900, 1300, -1400, 900])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--box="):
			b = PackedFloat32Array(Array(a.get_slice("=", 1).split(",")).map(func(s: String) -> float: return float(s)))
	var w := int(b[1] - b[0])
	var h := int(b[3] - b[2])
	var use := PackedByteArray()
	use.resize(w * h)
	for l: Array in _main.hud.map.lines:
		var pts: PackedVector2Array = l[0]
		var r := NEAR + float(l[1]) * 0.5
		for i in range(1, pts.size()):
			var n := ceili(pts[i].distance_to(pts[i - 1]) / 6.0)
			for k in n + 1:
				var p := pts[i - 1].lerp(pts[i], float(k) / maxi(n, 1))
				var cx := int(p.x - b[0])
				var cz := int(p.y + b[3])
				for z in range(maxi(cz - int(r), 0), mini(cz + int(r) + 1, h)):
					var a := maxi(cx - int(r), 0)
					var e := mini(cx + int(r) + 1, w)
					for x in range(a, e):
						use[z * w + x] = 1
	var ys := PackedFloat32Array()
	ys.resize(w * h)
	var dad := PackedInt32Array()
	dad.resize(w * h)
	for q in w * h:
		dad[q] = q
		if use[q] == 0:
			continue
		var p := Vector3(b[0] + q % w + 0.5, 0, -b[3] + q / w + 0.5)
		ys[q] = _floor(p, false)
		if ys[q] < -0.2:
			use[q] = 0
	var walls := {} # ô -> tên vật chắn
	for q in w * h:
		if use[q] == 0:
			continue
		for o: int in [1, w]:
			if (o == 1 and q % w == w - 1) or q + o >= w * h or use[q + o] == 0:
				continue
			var a := Vector3(b[0] + q % w + 0.5, ys[q], -b[3] + q / w + 0.5)
			var c := a + (Vector3.RIGHT if o == 1 else Vector3.BACK)
			c.y = ys[q + o]
			var r := {}
			if absf(a.y - c.y) < 1.0:
				r = _side_hit(a, c)
				if r.is_empty():
					var x := _root(dad, q)
					var y := _root(dad, q + o)
					if x != y:
						dad[maxi(x, y)] = mini(x, y)
					continue
			var who := "bậc cao" if r.is_empty() else str(_main.get_path_to(r.collider)).get_slice("/@", 0)
			for s in [q, q + o]:
				if not walls.has(s):
					walls[s] = []
				walls[s].append(who)
	var size := {}
	var mid := {}
	var by := {}
	for q in w * h:
		if use[q] == 0:
			continue
		var g := _root(dad, q)
		size[g] = int(size.get(g, 0)) + 1
		mid[g] = mid.get(g, Vector2.ZERO) + Vector2(q % w, q / w)
		for who: String in walls.get(q, []):
			if not by.has(g):
				by[g] = {}
			by[g][who] = int(by[g].get(who, 0)) + 1
	var roots := size.keys()
	roots.sort_custom(func(x: int, y: int) -> bool: return size[x] > size[y])
	for g: int in roots:
		if size[g] < 12:
			break
		var names: Array = by.get(g, {}).keys()
		names.sort_custom(func(x: String, y: String) -> bool: return by[g][x] > by[g][y])
		var c: Vector2 = mid[g] / size[g]
		var y := ys[g]
		print("  %d m² quanh (%.0f, %.0f) cao %.1f: %s" % [size[g], b[0] + c.x, b[3] - c.y, y, ", ".join(names.slice(0, 4).map(func(n: String) -> String: return "%s ×%d" % [n, by[g][n]]))])
	quit()
	return true


func _root(dad: PackedInt32Array, q: int) -> int:
	while dad[q] != q:
		q = dad[q]
	return q
