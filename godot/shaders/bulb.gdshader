shader_type spatial;
// Bóng đèn trang trí: ban ngày là quả cầu vàng nhạt, ban đêm phát sáng (tham số "night" do DayNight đặt).
render_mode diffuse_lambert, specular_disabled;
uniform float night = 0.0;
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(c, vec3(0.0), night);
	EMISSION = c * night * 2.6;
	ROUGHNESS = 0.6;
}
