shader_type spatial;
// Kính cửa chòi, quầy: ban ngày tối và bóng, ban đêm hắt sáng ấm từ trong ra (tham số "night" do DayNight đặt).
render_mode diffuse_burley, specular_schlick_ggx;
uniform float night = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = vec3(0.022, 0.030, 0.036);
	EMISSION = c * night * (0.75 + 0.35 * sin(wpos.x * 1.7) * sin(wpos.z * 1.3));
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
