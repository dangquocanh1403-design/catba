shader_type spatial;
// Mái tôn sóng: gân chạy theo chiều dốc (suy từ pháp tuyến), mờ dần khi nhìn xa để không nhấp nháy. Màu theo COLOR (sRGB).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float pitch = 0.26; // m giữa hai gân
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	vec2 d = wnrm.xz;
	float l = length(d);
	vec2 across = l > 0.02 ? vec2(-d.y, d.x) / l : vec2(1.0, 0.0);
	float x = dot(wpos.xz, across) / pitch;
	float w = max(fwidth(x), 1e-4);
	float keep = clamp(1.4 - w * 2.6, 0.0, 1.0);
	float f = fract(x) - 0.5;
	float rib = smoothstep(0.30, 0.18, abs(f)); // gân vuông hẹp
	float side = (smoothstep(0.30, 0.24, abs(f)) - smoothstep(0.24, 0.18, abs(f))) * sign(f);
	float dirt = texture(noise_tex, wpos.xz * 0.045).r * 0.6 + texture(noise_tex, vec2(x * 0.02, wpos.y * 0.35 + dot(wpos.xz, d / max(l, 0.02)) * 0.06)).r * 0.4;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	c *= mix(0.78, 1.12, dirt);
	c *= mix(1.0, mix(0.86, 1.05, rib), keep);
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.0, 0.86, 0.74), smoothstep(0.62, 0.85, dirt) * 0.22); // vệt gỉ nhạt
	ALBEDO = c;
	ROUGHNESS = 0.74;
	METALLIC = 0.0;
	SPECULAR = 0.25;
	vec3 n3 = normalize(wnrm + vec3(across.x, 0.0, across.y) * side * 0.55 * keep);
	NORMAL = normalize((VIEW_MATRIX * vec4(n3, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
}
