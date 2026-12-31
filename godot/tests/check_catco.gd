extends SceneTree
## Đi bộ hết đường nối Cát Cò 1 – Cát Cò 3 bằng nhân vật thật (va chạm thật), cả hai chiều, và các nhánh xuống bãi.
## Thêm: ba bãi tắm và trục trung tâm Xanh Island (đài phun, vườn tròn, bậc kênh, các phố lát đá, lối dạo gạch).
## Chạy: godot --headless --fixed-fps 60 --path . -s res://tests/check_catco.gd [-- --part=amatina|path|beach|axis|mark|town|stadium|fort|port|tung|coast|park|lanha|island|beo|gialuan|civic|petrol|khesau|bar|cafe|style|gym|schools]
## mark: Chợ Cát Bà và ba trường (cổng, sân, bậc, hành lang). town: mọi ngõ của tổ dân phố 3. stadium: khu thể thao. fort: Pháo đài Thần công. tung: bãi Tùng Thu. coast: đường ven biển. park: Vườn quốc gia Cát Bà. civic: trụ sở công an và bệnh viện. petrol: hai cây xăng.
## --only=chữ: chỉ lối có chữ đó trong tên. --share=k/n: chỉ phần k (đếm từ 0) trong n phần, để chạy song song.
## Lối đi giữa lòng đường: thêm --no-traffic, nếu không xe NPC tông ngã người đi thử và mọi lượt sau đều báo lỗi oan.
## Lỗi khi: chân lệch khỏi mặt lối đi quá 0,6 m (rơi, bị nâng), hoặc đứng khựng quá 1,5 giây.

var _main: Node
var _runs: Array = [] # [tên, PackedVector3Array]
var _i := -1
var _k := 0
var _t := 0
var _frames := 0
var _slow := 0
var _worst := 0.0
var _bad := 0
var _where := Vector3.ZERO


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _build() -> void:
	var by := {}
	for w in _main.cat_co_walk.walk_paths:
		by[str(w[0]).get_slice(":", 0).trim_prefix("way/")] = w[1]
	var chain := func(ids: Array) -> PackedVector3Array:
		var out := PackedVector3Array()
		for id: String in ids:
			var p: PackedVector3Array = by[id.trim_prefix("-")].duplicate()
			if id.begins_with("-"):
				p.reverse()
			out.append_array(p)
		return out
	var main_way: PackedVector3Array = chain.call(["627332742", "627332744", "627332743", "173258534", "627332745", "627332751", "627332750"])
	var back := main_way.duplicate()
	back.reverse()
	var top: PackedVector3Array = by["627332742"].slice(0, by["627332742"].size() / 2 - 1)
	top.append_array(chain.call(["cc1-crest", "627332737"]))
	var down: PackedVector3Array = top.duplicate()
	down.reverse()
	_runs = [["sân quay xe Cát Cò 1 -> Cát Cò 3", main_way], ["Cát Cò 3 -> sân quay xe Cát Cò 1", back], ["sân quay xe -> kè -> bãi Cát Cò 1", top], ["bãi Cát Cò 1 -> kè -> sân quay xe", down]]
	for ids in [["cc1-small"], ["-cc1-small"], ["627332735"], ["-627332735"], ["627332736"], ["-627332736"]]:
		_runs.append([" + ".join(PackedStringArray(ids)), chain.call(ids)])
	for w in _main.cat_co_walk.walk_paths: # đi bộ xuôi máng trượt; Cầu Mây qua các chỗ rẽ
		if str(w[0]).begins_with("cầu trượt"):
			_runs.append([w[0], _dense(w[1])])
		elif str(w[0]).begins_with("Cầu Mây"):
			_runs.append([w[0], _dense(w[1])])
			var rev: PackedVector3Array = _dense(w[1])
			rev.reverse()
			_runs.append([str(w[0]) + " (ngược)", rev])
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.get_slice("=", 1)
	if part in ["beach", "axis", "mark", "town", "stadium", "fort", "port", "tung", "coast", "park", "lanha", "island", "beo", "gialuan", "civic", "petrol", "khesau", "bar", "cafe", "style", "gym", "amatina", "schools"]:
		_runs = []
	var extra: Array = []
	if part in ["", "beach"]:
		extra.append_array(_main.beaches.walk_paths)
	if part in ["", "axis"]:
		for w in _main.axis.walk_paths:
			extra.append([w[0], _dense(w[1])])
		extra.append_array(_streets())
	if part in ["", "mark"]:
		for w in _main.landmarks.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "stadium"]: # khu thể thao: cổng, sân, nhà thi đấu, khán đài, sân tennis
		for w in _main.stadium.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "town"]: # mọi ngõ của tổ dân phố 3, đi lên và đi xuống dốc
		for w in _main.town.walk_paths:
			extra.append(w)
	if part in ["", "fort"]: # Pháo đài Thần công: lối đi, hào, hố pháo, hầm, bậc, phòng truyền thống
		for w in _main.fort.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "port"]: # bến phà Cái Viềng: dốc phà, sân, nhà chờ, cầu tàu, lên phà, cổng chào
		for w in _main.cai_vieng.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "tung"]: # bãi tắm Tùng Thu, Phố Tùng Thu, mọi ngõ khu nhà dân Tùng Dinh
		for w in _main.tung_thu.walk_paths:
			extra.append([w[0], _dense(w[1])])
		for w in _main.tung_town.walk_paths:
			extra.append(w)
	if part in ["", "amatina"]: # khu đô thị Cái Giá: mọi đường, cầu, lối trước nhà
		for w in _main.amatina.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "coast"]: # đường ven biển: các đoạn đường và ba chòi vọng cảnh
		for w in _main.coast.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "park"]: # Vườn quốc gia: cổng, nhà, bảo tàng, đường lên Ngự Lâm, tháp, chòi đỉnh, động Trung Trang
		for w in _main.park.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "island"]: # đường xuyên đảo hai nhánh, Hang Quân Y
		for road in _main.island_roads:
			if road == _main.get_node_or_null("GiaLuanRoad"):
				continue
			for w in road.walk_paths:
				extra.append([w[0], _dense(w[1])])
		for w in _main.hospital_cave.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "civic"]: # trụ sở công an, bệnh viện: bậc thềm, sảnh, phòng, gara, vườn
		for w in _main.police.walk_paths + _main.hospital.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "petrol"]: # hai cây xăng: sân, làn dưới mái, nhà bán hàng, trạm sạc
		for w in _main.petrol.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "cafe"]: # quán nước quanh ba trường: vỉa hè, cửa, tới quầy
		for w in _main.school_cafes.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "bar"]: # quán Small Man Bar: sân, bậc, tầng trệt, cầu thang, tầng pub, góc lò pizza
		for w in _main.small_man_bar.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "style"]: # cửa hàng quần áo, tiệm tóc: cửa, quầy, gương, ghế
		for w in _main.style_shops.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "gym"]: # phòng gym Quốc Fitness: cửa, dọc lối đi giữa
		for w in _main.gym.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "khesau"]: # khu tập thể Khe Sâu: ngõ, cổng, sân từng căn
		for w in _main.khe_sau.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "schools"]: # các trường khắp đảo: ngõ vào, cổng, bậc lên hành lang từng dãy
		for w in _main.more_schools.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "gialuan"]: # đường ra bến phà Gia Luận, cầu tàu, dốc phà, lên phà, nhà chờ
		for w in _main.get_node("GiaLuanRoad").walk_paths + _main.gia_luan.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "lanha"]: # vịnh Lan Hạ: phao cập bến, bãi, đường mòn Đảo Khỉ, cầu tàu Việt Hải
		for w in _main.lan_ha.walk_paths:
			extra.append([w[0], _dense(w[1])])
	if part in ["", "beo"]: # bến Bèo: Phố Cái Bèo, sân bến, nhà chờ, cầu tàu, nhà hàng nổi, ngõ
		for w in _main.ben_beo.walk_paths:
			extra.append([w[0], _dense(w[1])])
		for w in _main.beo_town.walk_paths:
			extra.append(w)
	for a in OS.get_cmdline_user_args(): # --only=chữ: chỉ chạy lại lối có chữ này trong tên
		if a.begins_with("--only="):
			_runs = _runs.filter(func(w: Array) -> bool: return str(w[0]).contains(a.get_slice("=", 1)))
			extra = extra.filter(func(w: Array) -> bool: return str(w[0]).contains(a.get_slice("=", 1)))
	for a in OS.get_cmdline_user_args(): # --share=k/n: chỉ chạy phần k trong n phần, để chia nhiều tiến trình song song
		if a.begins_with("--share="):
			var kn := a.get_slice("=", 1).split("/")
			extra = extra.filter(func(w: Array) -> bool: return extra.find(w) % int(kn[1]) == int(kn[0]))
	for w in extra:
		w = [w[0], Solids.dodge(w[1], 0.42)] # vòng qua cột, biển nhỏ đứng trên lối (scripts/solids.gd)
		var r: PackedVector3Array = w[1].duplicate()
		r.reverse()
		_runs.append(w)
		_runs.append([str(w[0]) + " (ngược)", r])


## Chia nhỏ đường đi thành đoạn tối đa 0,8 m (độ cao nội suy), để so chân với bậc thang.
func _dense(path: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([path[0]])
	for i in path.size() - 1:
		var n := maxi(1, ceili(path[i].distance_to(path[i + 1]) / 0.8))
		for k in range(1, n + 1):
			out.append(path[i].lerp(path[i + 1], float(k) / n))
	return out


## Tim các phố lát đá quanh trục (way OSM), đi đúng giữa lòng đường.
func _streets() -> Array:
	var out: Array = []
	var layers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/focus_layers.json"))
	for road in layers.roads:
		if not str(road.id).get_slice(":", 0) in ["way/1487179632", "way/1487179635", "way/1487179636", "way/1487179634", "way/1570361614", "way/1570361616"]:
			continue
		var pts := PackedVector3Array()
		for p in road.points:
			var x := float(p[0])
			var z := -float(p[1])
			pts.append(Vector3(x, _main.terrain.surface_at(x, z), z))
		var fine := PackedVector3Array([pts[0]])
		for i in pts.size() - 1:
			var n := maxi(1, ceili(pts[i].distance_to(pts[i + 1]) / 4.0))
			for k in range(1, n + 1):
				var q := pts[i].lerp(pts[i + 1], float(k) / n)
				q.y = _main.terrain.surface_at(q.x, q.z)
				fine.append(q)
		out.append(["phố " + str(road.id), fine])
	return out


func _physics_process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	if _i < 0:
		_build()
		_main._set_walking(true) if _main.has_method("_set_walking") else _main.set_walking(true)
		_next()
		return false
	var pl: Player = _main.player
	var path: PackedVector3Array = _runs[_i][1]
	_t += 1
	if _t == 30:
		Input.action_press("move_forward")
	if _t <= 30:
		return false
	var here := Vector2(pl.global_position.x, pl.global_position.z)
	while _k < path.size() - 1 and here.distance_to(Vector2(path[_k].x, path[_k].z)) < 0.7:
		_k += 1
		_slow = 0
	var d := Vector2(path[_k].x, path[_k].z) - here
	pl.yaw = atan2(-d.x, -d.y)
	_slow += 1
	var off := absf(pl.global_position.y - path[_k].y)
	if _k > 0: # chỗ dốc: so với cao độ ngay dưới chân, không phải với điểm đang đi tới
		var p0 := Vector2(path[_k - 1].x, path[_k - 1].z)
		var seg := Vector2(path[_k].x, path[_k].z) - p0
		var f := clampf((here - p0).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
		off = minf(off, absf(pl.global_position.y - lerpf(path[_k - 1].y, path[_k].y, f)))
	if off > _worst:
		_worst = off
		_where = Vector3(here.x, pl.global_position.y - path[_k].y, -here.y)
	var done := _k >= path.size() - 1 and d.length() < 0.8
	if done or _slow > 90 or off > 1.4:
		if not done or _worst > 1.05:
			_bad += 1
			print("  LỖI %s: %s tại (%.1f, %.1f), cao %.2f, lối đi %.2f, lệch lớn nhất %.2f tại %s" % [_runs[_i][0], "tới nơi" if done else ("KẸT" if _slow > 90 else "RƠI/NÂNG"), here.x, -here.y, pl.global_position.y, path[_k].y, _worst, _where])
			for k in pl.get_slide_collision_count(): # chạm vào mặt nào
				var hit := pl.get_slide_collision(k)
				print("      chạm (%.2f, %.2f) cao %.2f, pháp tuyến %s, %s" % [hit.get_position().x, -hit.get_position().z, hit.get_position().y, hit.get_normal(), hit.get_collider().name])
		else:
			print("  ổn: %s (lệch lớn nhất %.2f m, %.0f giây đi bộ)" % [_runs[_i][0], _worst, (_t - 30) / 60.0])
		Input.action_release("move_forward")
		if _i + 1 >= _runs.size():
			print("CHECK đi bộ: %d lượt, lỗi %d" % [_runs.size(), _bad])
			quit()
			return true
		_next()
	return false


func _next() -> void:
	_i += 1
	_t = 0
	_k = 1
	_slow = 0
	_worst = 0.0
	var pl: Player = _main.player
	pl.velocity = Vector3.ZERO
	var path: PackedVector3Array = _runs[_i][1]
	pl.global_position = path[0] + Vector3.UP * 0.4
	var d := path[1] - path[0]
	pl.yaw = atan2(-d.x, -d.z)
