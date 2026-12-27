shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D wave : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.10, 0.36, 0.42);
uniform float mirror = 1.0; // 1: hồ bơi trong; nhỏ hơn: nước tù, ít soi trời, ít gợn
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n1 = texture(wave, wpos.xz * 0.08 + TIME * 0.03).rgb;
	vec3 n2 = texture(wave, wpos.xz * 0.13 - TIME * 0.025).rgb;
	NORMAL_MAP = normalize(n1 + n2 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mirror;
	ALBEDO = tint;
	ROUGHNESS = mix(0.16, 0.04, mirror);
	SPECULAR = 0.7 * mirror;
}
