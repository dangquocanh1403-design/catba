class_name CharPortrait
extends SubViewport
## Ảnh đại diện: chụp mặt nhân vật từ ngoại hình đã lưu, trong một phòng riêng có đèn. Dựng một lần rồi đứng yên, không tốn sức vẽ.
## var p := CharPortrait.make(look, 512); add_child(p); ảnh: p.get_texture()

const ROOM := Color("274a5c")

var _look := {}


static func make(look: Dictionary, pixels: int) -> CharPortrait:
	var p := CharPortrait.new()
	p.size = Vector2i(pixels, pixels)
	p._look = look
	return p


func _ready() -> void:
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = ROOM
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.80, 0.92)
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 1.6
	env.environment = e
	add_child(env)
	for l: Array in [[Vector3(-1.9, 2.9, 2.7), 3.1, Color(1.0, 0.95, 0.88)], [Vector3(2.6, 1.9, 2.2), 1.0, Color(0.80, 0.88, 1.0)], [Vector3(1.9, 2.7, -2.3), 4.2, Color(0.72, 0.86, 1.0)]]:
		var s := SpotLight3D.new()
		s.light_energy = l[1]
		s.light_color = l[2]
		s.spot_range = 9.0
		s.spot_angle = 40.0
		s.spot_attenuation = 0.8
		add_child(s)
		s.look_at_from_position(l[0], Vector3(0, 1.4, 0))
	var figure := CharFigure.new()
	add_child(figure)
	figure.apply(_look)
	var anim := AnimationPlayer.new()
	figure.model.add_child(anim)
	anim.add_animation_library("", CharCreator.library())
	anim.play("dung")
	anim.advance(0.4)
	anim.speed_scale = 0.0
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.near = 0.05
	add_child(cam)
	cam.look_at_from_position(Vector3(0.26, figure.tall * 0.925 + 0.02, 1.22), Vector3(0, figure.tall * 0.912, 0))
	cam.make_current()
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 8: # hình xăm, da in bằng khung vẽ riêng nên cần vài khung hình
		await get_tree().process_frame
	render_target_update_mode = SubViewport.UPDATE_DISABLED
