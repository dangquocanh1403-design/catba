shader_type spatial;
// Gạch men vuông lát trong nhà (sảnh công an, hành lang bệnh viện): COLOR (sRGB) là sắc gạch, `size` cạnh viên (m), `turn` hướng nhà so với trục đông tây.
// Không dùng ảnh: khe mảnh, mỗi viên lệch sắc nhẹ, vệt lau mờ; khe tan dần ở xa.
render_mode cull_back, diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float size = 0.6;
uniform float turn = 0.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5453); }
void fragment() {
	vec2 g = wpos.xz;
	vec2 q = vec2(g.x * cos(turn) - g.y * sin(turn), g.x * sin(turn) + g.y * cos(turn)) / size;
	vec2 fw = fwidth(q);
	float px = max(fw.x, fw.y);
	vec2 e = abs(fract(q) - 0.5) * 2.0;
	float w = max(0.012, px * 1.3);
	float gap = max(smoothstep(1.0 - w * 2.0, 1.0 - w, e.x), smoothstep(1.0 - w * 2.0, 1.0 - w, e.y)) * clamp(1.0 - px * 6.0, 0.0, 1.0);
	float cloud = texture(noise_tex, q * 0.31 + hash(floor(q)) * 7.0).r - 0.5;
	float wipe = texture(noise_tex, g * 0.11).r;
	vec3 base = pow(COLOR.rgb, vec3(2.2)) * (0.95 + 0.07 * hash(floor(q)) + cloud * 0.14);
	ALBEDO = mix(base, base * 0.42, gap * 0.8);
	ROUGHNESS = mix(0.24 + 0.22 * wipe, 0.85, gap);
	SPECULAR = 0.5;
}
