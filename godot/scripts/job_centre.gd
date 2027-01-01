class_name JobCentre
extends Node3D
## Trung tâm nghề nghiệp: nhà ba tầng trên lô đất trống đối diện cổng Sun Cát Bà, cạnh Small Man Bar (chủ dự án chọn chỗ 01/01/2027). Vào được tầng trệt, tới quầy bấm G để đăng ký nghề và thi lấy bằng.
## Hình dáng, nội thất là tự vẽ. Khung: gốc giữa nền nhà, +z ra mặt phố, x sang phải khi đứng ngoài nhìn ra phố.

const NAME := "Trung tâm nghề nghiệp"
const AT := Vector3(237.49, 3.66, 314.36)
const TURN := -54.4 # độ: mặt tiền song song đường Một Tháng Tư
const W := 7.3
const D := 12.0
const H := [3.7, 3.3, 3.3] # m, chiều cao từng tầng
const DESK := Vector3(0, 0, -2.6) # giữa mép trước quầy
const TEAL := Color("0f6f78")
const WHITE := Color("eef0ee")
const WOOD := Color("a87a4c")

var jobs: Jobs
var _clerk: Brawler
var _s: JobSites


static func place() -> Dictionary:
	var out := Basis(Vector3.UP, deg_to_rad(TURN)) * Vector3(0, 0, D * 0.5 + 3.0)
	return {"id": "trung-tam-nghe", "name": NAME + " (đối diện cổng Sun Cát Bà)", "game": [AT.x + out.x, -(AT.z + out.z)], "look": [AT.x, -AT.z]}


func near() -> bool:
	return jobs._on_foot() and to_local(jobs.player.global_position).distance_to(DESK + Vector3(0, 0, 0.9)) < 2.0


func prompt() -> String:
	return "%s: đăng ký nghề, thi lấy bằng" % Keys.text("nhat_do") if near() and not jobs.main.phone.up else ""


func take() -> bool:
	if not near():
		return false
	if not jobs.main.phone.up:
		jobs.main.phone.toggle()
	jobs.main.phone._show("viec_lam")
	return true


func _wall(size: Vector3, at: Vector3, mat: Material, solid := true, far := 500.0) -> void:
	_s._piece(self, JobSites._box(size), at, mat, far)
	if solid:
		_s._solid(self, size, at)


func setup(s: JobSites) -> void:
	_s = s
	position = AT
	rotation.y = deg_to_rad(TURN)
	var white := s._mat(WHITE)
	var teal := s._mat(TEAL, 0.6)
	var dark := s._mat(Color("2b3238"), 0.5)
	var wood := s._mat(WOOD, 0.6)
	var glass := s._mat(Color("3d5f6b"), 0.08)
	var tile := s._mat(Color("cfcbc2"), 0.35)
	var lamp := s._mat(Color("fff6e0"), 0.5, 1.4)
	var hw := W * 0.5
	var hd := D * 0.5
	var top: float = H[0] + H[1] + H[2]
	_wall(Vector3(W, 1.4, D), Vector3(0, -0.7, 0), tile) # nền và móng
	_wall(Vector3(3.6, 0.9, 1.0), Vector3(0, -0.6, hd + 0.5), tile) # bậc thềm
	for x: float in [-1.0, 1.0]:
		_wall(Vector3(0.2, top, D), Vector3(x * (hw - 0.1), top * 0.5, 0), white)
	_wall(Vector3(W, top, 0.2), Vector3(0, top * 0.5, -hd + 0.1), white)
	# tầng trệt: kính hai bên, cửa mở rộng 2 m
	for x: float in [-1.0, 1.0]:
		_wall(Vector3(hw - 1.2, 2.9, 0.06), Vector3(x * (hw + 1.0) * 0.5, 1.45, hd - 0.35), _clear())
		_wall(Vector3(0.14, 2.9, 0.16), Vector3(x * 1.07, 1.45, hd - 0.35), dark)
		_wall(Vector3(0.45, H[0], 0.45), Vector3(x * (hw - 0.22), H[0] * 0.5, hd - 0.22), teal)
	_wall(Vector3(W, H[0] - 2.9, 0.5), Vector3(0, (H[0] + 2.9) * 0.5, hd - 0.3), white)
	# các tầng trên: sàn, mặt tiền, dải cửa sổ, lam đứng
	var y := 0.0
	for f in 3:
		y += H[f]
		_wall(Vector3(W + 0.06, 0.24, D + 0.5), Vector3(0, y, 0.1), teal if f == 2 else white)
		if f == 2:
			break
		_wall(Vector3(W, H[f + 1], 0.2), Vector3(0, y + H[f + 1] * 0.5, hd - 0.12), white)
		for k in 3:
			var x := (k - 1) * 2.35
			_wall(Vector3(1.8, 1.7, 0.06), Vector3(x, y + 1.75, hd - 0.01), glass, false)
			for e: float in [-0.93, 0.0, 0.93]:
				_wall(Vector3(0.06, 1.82, 0.1), Vector3(x + e, y + 1.75, hd + 0.02), dark, false, 160.0)
			for e: float in [-0.9, 0.9]:
				_wall(Vector3(1.9, 0.06, 0.12), Vector3(x, y + 1.75 + e, hd + 0.02), dark, false, 160.0)
		for side: float in [-1.0, 1.0]:
			_wall(Vector3(0.06, 1.3, 1.5), Vector3(side * hw, y + 1.8, 2.0), glass, false)
			_wall(Vector3(0.06, 1.3, 1.5), Vector3(side * hw, y + 1.8, -2.0), glass, false)
	for x: float in [-1.0, 1.0]: # tường chắn mái
		_wall(Vector3(0.15, 0.8, D + 0.4), Vector3(x * (hw - 0.05), top + 0.5, 0.1), white)
	for z: float in [-hd, hd + 0.25]:
		_wall(Vector3(W, 0.8, 0.15), Vector3(0, top + 0.5, z), white)
	# bảng tên
	_wall(Vector3(W - 0.5, 0.95, 0.14), Vector3(0, H[0] + 0.1, hd + 0.42), teal, false)
	s._sign(self, "TRUNG TÂM NGHỀ NGHIỆP", Vector3(0, H[0] + 0.22, hd + 0.50), 0.36, Color.WHITE)
	s._sign(self, "ĐĂNG KÝ VIỆC LÀM  ·  THI LẤY BẰNG NGHỀ", Vector3(0, H[0] - 0.2, hd + 0.50), 0.16, Color("ffe7a3"))
	_wall(Vector3(W - 0.3, 0.9, 0.12), Vector3(0, top + 0.75, hd + 0.4), teal, false) # bảng trên mái, thấy được qua ngọn cây
	s._sign(self, "TRUNG TÂM NGHỀ NGHIỆP", Vector3(0, top + 0.75, hd + 0.47), 0.36, Color.WHITE)
	for l: Node in get_children():
		if l is Label3D:
			l.visibility_range_end = 220.0
	# trong nhà: trần đèn, quầy, ghế chờ, bảng việc làm, bàn thi
	for z: float in [-3.5, 0.0, 3.5]:
		_wall(Vector3(1.6, 0.05, 0.3), Vector3(0, H[0] - 0.16, z), lamp, false, 60.0)
	var light := OmniLight3D.new()
	light.position = Vector3(0, H[0] - 0.7, 0)
	light.omni_range = 7.5
	light.light_energy = 1.2
	light.light_color = Color("fff1d8")
	light.distance_fade_enabled = true
	light.distance_fade_begin = 35.0
	light.distance_fade_length = 10.0
	add_child(light)
	_wall(Vector3(3.8, 1.02, 0.6), DESK + Vector3(0, 0.51, -0.3), wood)
	_wall(Vector3(4.0, 0.05, 0.72), DESK + Vector3(0, 1.05, -0.3), white, false, 60.0)
	_wall(Vector3(0.5, 0.33, 0.04), DESK + Vector3(-1.1, 1.28, -0.35), dark, false, 40.0)
	s._sign(self, "QUẦY ĐĂNG KÝ", DESK + Vector3(0, 0.62, 0.01), 0.16, Color.WHITE)
	_wall(Vector3(3.9, 1.0, 0.05), Vector3(0, 2.35, -hd + 0.24), teal, false, 60.0)
	s._sign(self, "TRUNG TÂM NGHỀ NGHIỆP\nCÁT BÀ", Vector3(0, 2.35, -hd + 0.28), 0.19, Color.WHITE)
	for k in 4: # ghế chờ dọc tường trái
		_wall(Vector3(0.5, 0.06, 0.5), Vector3(-hw + 0.55, 0.45, 3.6 - k * 0.62), s._mat(Color("2f6fb0"), 0.5), false, 50.0)
		_wall(Vector3(0.06, 0.45, 0.5), Vector3(-hw + 0.3, 0.75, 3.6 - k * 0.62), s._mat(Color("2f6fb0"), 0.5), false, 50.0)
	s._solid(self, Vector3(0.55, 0.9, 2.5), Vector3(-hw + 0.5, 0.45, 2.67))
	_wall(Vector3(0.05, 1.5, 3.4), Vector3(hw - 0.24, 1.75, 2.2), s._mat(Color("c9a06a")), false, 60.0) # bảng việc làm
	s._sign(self, "VIỆC LÀM HÔM NAY", Vector3(hw - 0.28, 2.33, 2.2), 0.14, Color("5a2b14"), -PI * 0.5)
	var i := 0
	for j: String in Jobs.JOBS:
		var at := Vector3(hw - 0.275, 2.0 - 0.5 * (i / 4), 3.45 - 0.83 * (i % 4))
		_wall(Vector3(0.01, 0.42, 0.74), at, white, false, 40.0)
		s._sign(self, str(Jobs.JOBS[j].name).replace(" ở ", "\nở ").replace(" du lịch", "\ndu lịch"), at - Vector3(0.01, 0, 0), 0.055, Color("1d1f22"), -PI * 0.5)
		i += 1


static func _clear() -> StandardMaterial3D:
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.75, 0.9, 0.92, 0.2)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	return g


## Nhân viên đứng sau quầy, chỉ có khi người chơi ở gần.
func _process(_delta: float) -> void:
	var close := jobs.player.global_position.distance_to(global_position) < 45.0
	if close and _clerk == null and jobs.main.traffic != null and jobs.main.traffic.crowd != null:
		_clerk = Brawler.new()
		_clerk.setup(jobs.main.traffic.crowd, {"kind": "nu_vay", "scale": 1.0, "color": Color("a9c0d2"), "yaw": 0.0}, jobs.player)
		add_child(_clerk)
		_clerk.set_physics_process(false)
		_clerk.position = DESK + Vector3(0.3, 0, -1.15)
		_clerk._body.rotation.y = PI
	elif not close and _clerk != null:
		_clerk.queue_free()
		_clerk = null
