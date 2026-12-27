extends SceneTree
## Dò vật cản: godot --headless -s res://tests/probe.gd -- x,z,y x,z,y …  (tọa độ game; y = chân nhân vật)
var _n := 0
var _main: Node


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _physics_process(_d: float) -> bool:
	_n += 1
	if _n < 6:
		return false
	var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	for a in OS.get_cmdline_user_args():
		if not a.contains(","):
			continue
		var v := a.split(",")
		var p := Vector3(float(v[0]), float(v[2]), -float(v[1]))
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.6, p + Vector3.DOWN * 6.0)
		ray.hit_from_inside = true
		var hit := space.intersect_ray(ray)
		print("ĐIỂM %s: mặt đất tính %.2f, chạm dưới %s" % [a, _main.terrain.surface_at(p.x, p.z), ("%.2f %s" % [hit.position.y, hit.collider.name]) if hit else "không"])
		var best := ""
		var near := 9.0
		for r in 16: # vật cản ngang gần nhất trong 1,2 m, ở ba tầm cao
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * r / 16.0)
			for h: float in [0.36, 0.7, 1.3]:
				var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * h, p + Vector3.UP * h + d * 1.2)
				var t := space.intersect_ray(q)
				if t and t.position.distance_to(q.from) < near:
					near = t.position.distance_to(q.from)
					best = "%s cách %.2f tại (%.2f, %.2f, %.2f)" % [t.collider.name, near, t.position.x, -t.position.z, t.position.y]
		print("   cản gần nhất: ", best)
	quit()
	return true
