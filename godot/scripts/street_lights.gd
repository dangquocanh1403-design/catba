class_name StreetLights
extends Node3D
## Đèn đường chỉ trên các đường OSM gắn lit=yes (focus_layers.json -> litWays, dữ liệu thật).
## OSM không có điểm cột đèn (highway=street_lamp) ở Cát Bà, nên cột rải đều 32 m, so le hai bên: vị trí ESTIMATED.
## Ban đêm bật bóng phát sáng và đèn điểm (tắt dần theo khoảng cách để nhẹ máy).

const SPACING := 32.0
const POLE_H := 7.0

var terrain: IslandTerrain
var head_material: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var count := 0


## blocked(p: Vector2 Godot xz) -> float: khoảng cách tới mép lòng đường (âm = trong lòng đường), INF nếu trong nhà.
var road_dist: Callable


func build(roads: Array, lit_ways: Array, pole_mat: Material) -> void:
	var skipped := 0
	var lit := {}
	for w in lit_ways:
		lit[str(w)] = true
	var poles := []
	for r in roads:
		var source := str(r.id).split(":")[0]
		if not lit.has(source):
			continue
		var pts: Array = r.points
		var offset := float(r.width) * 0.5 + 0.6
		var carry := SPACING * 0.5
		var side := 1.0
		for i in range(1, pts.size()):
			var a := Vector2(pts[i - 1][0], -float(pts[i - 1][1]))
			var b := Vector2(pts[i][0], -float(pts[i][1]))
			var length := a.distance_to(b)
			if length < 0.01:
				continue
			var d := (b - a) / length
			var n := Vector2(-d.y, d.x)
			var t := carry
			while t < length:
				var p := a + d * t + n * offset * side
				# Đặt cột sát mép đường hiển thị (không đứng giữa lòng đường khác ở nút giao, không xuyên nhà).
				var ok := true
				if road_dist.is_valid():
					var push := 0.0
					var dd: float = road_dist.call(p)
					while dd < 0.35 and push < 3.0:
						push += 0.25
						p += n * side * 0.25
						dd = road_dist.call(p)
					ok = dd >= 0.35 and dd < 3.5 and not XanhFeatures.in_road_gap(p.x, p.y) and not XanhFeatures.in_bus_lane(p.x, p.y)
				if not ok:
					skipped += 1
					side = -side
					t += SPACING
					continue
				var y := maxf(terrain.height_at(p.x, p.y), 0.0)
				# Cần đèn quay ra phía đường.
				var basis := Basis(Vector3.UP, atan2(-n.x * side, -n.y * side))
				poles.append(Transform3D(basis, Vector3(p.x, y, p.y)))
				side = -side
				t += SPACING
			carry = t - length
	count = poles.size()
	if skipped > 0:
		print("Cột đèn bỏ qua (vướng nhà/lòng đường): %d" % skipped)
	if poles.is_empty():
		return
	var st := SurfaceTool.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.1
	pole.height = POLE_H
	pole.radial_segments = 6
	st.append_from(pole, 0, Transform3D(Basis(), Vector3(0, POLE_H * 0.5, 0)))
	var arm := BoxMesh.new()
	arm.size = Vector3(0.08, 0.08, 1.4)
	st.append_from(arm, 0, Transform3D(Basis(), Vector3(0, POLE_H - 0.1, 0.65)))
	st.index()
	var pole_mesh := st.commit()
	var head := BoxMesh.new()
	head.size = Vector3(0.32, 0.12, 0.6)
	head_material = StandardMaterial3D.new()
	head_material.albedo_color = Color("dddddd")
	head_material.emission_enabled = true
	head_material.emission = Color("ffc47a")
	head_material.emission_energy_multiplier = 0.0
	var head_st := SurfaceTool.new()
	head_st.append_from(head, 0, Transform3D(Basis(), Vector3(0, POLE_H - 0.2, 1.3)))
	head_st.index()
	var head_mesh := head_st.commit()
	var cells := {} # ô 150 m
	var body := StaticBody3D.new() # cột đứng chắn đường thật, bị tông mạnh thì gãy (scripts/smash.gd)
	body.name = "LampColliders"
	add_child(body)
	var stick := CylinderShape3D.new()
	stick.radius = 0.11
	stick.height = POLE_H
	var fallen := BoxShape3D.new()
	fallen.size = Vector3(0.18, POLE_H, 0.18)
	var infos := {}
	for t in poles:
		var shape := CollisionShape3D.new()
		shape.shape = stick
		shape.position = t.origin + Vector3(0, POLE_H * 0.5, 0)
		body.add_child(shape)
		infos[t.origin] = {"tough": 6.0, "mass": 90.0, "carry": 0.35, "box": fallen, "center": Vector3(0, POLE_H * 0.5, 0), "at": t, "pics": []}
		Smash.breakable(shape, infos[t.origin])
	for t in poles:
		var key := Vector2i(floori(t.origin.x / 150.0), floori(t.origin.z / 150.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(t)
	for key in cells:
		for k in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = pole_mesh if k == 0 else head_mesh
			mm.instance_count = cells[key].size()
			for i in mm.instance_count:
				mm.set_instance_transform(i, cells[key][i])
				infos[cells[key][i].origin].pics.append([mm, i, pole_mat if k == 0 else head_material])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%d_%d" % ["LampPoles" if k == 0 else "LampHeads", key.x, key.y]
			mmi.multimesh = mm
			mmi.material_override = pole_mat if k == 0 else head_material
			mmi.visibility_range_end = 700.0 if k == 0 else 1500.0
			if k == 1:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
	for tr in poles:
		var light := OmniLight3D.new()
		light.position = tr * Vector3(0, POLE_H - 0.5, 1.3)
		light.light_color = Color("ffc47a")
		light.omni_range = 16.0
		light.omni_attenuation = 1.2
		light.light_energy = 0.0
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 85.0
		light.distance_fade_length = 25.0
		light.visible = false
		add_child(light)
		_lights.append(light)
		infos[tr.origin]["light"] = light


## night: 0 ngày .. 1 đêm hẳn (DayNight).
func set_night(night: float) -> void:
	if head_material:
		head_material.emission_energy_multiplier = 4.0 * night
	var on := night > 0.05
	for l in _lights:
		l.visible = on and not l.has_meta("broken")
		l.light_energy = 2.2 * night
