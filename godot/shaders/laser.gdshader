shader_type spatial;
// Tia đèn sàn nhảy: ban ngày không thấy, ban đêm sáng dần (tham số "night" do DayNight đặt). Màu theo COLOR.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float night = 0.0;
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ALPHA = 0.55 * night;
}
