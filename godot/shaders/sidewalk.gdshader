shader_type spatial;
// Vỉa hè trang trí: gạch lát 0,4 m màu be/xám, bó vỉa bê tông sáng (COLOR.r = 1 ở bó vỉa và mép ngoài).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tile_a : source_color = vec3(0.74, 0.70, 0.64);
uniform vec3 tile_b : source_color = vec3(0.62, 0.58, 0.54);
uniform vec3 curb : source_color = vec3(0.82, 0.82, 0.80);
varying vec3 wpos;
varying float is_curb;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	is_curb = COLOR.r;
}
void fragment() {
	vec2 cell = floor(wpos.xz / 0.4);
	vec2 f = fract(wpos.xz / 0.4);
	float joint = step(0.05, f.x) * step(0.05, f.y);
	float n = texture(noise_tex, cell * 0.173).r;
	float grime = texture(noise_tex, wpos.xz * 0.06).r;
	// Gạch hai màu xen kẽ theo ô 2x2 kiểu gạch con sâu đơn giản.
	float alt = mod(floor(cell.x * 0.5) + floor(cell.y * 0.5), 2.0);
	vec3 col = mix(tile_a, tile_b, alt * 0.6 + n * 0.25);
	col *= mix(0.78, 1.0, joint);
	col *= 0.86 + 0.22 * grime;
	col = mix(col, curb * (0.9 + 0.1 * n), step(0.5, is_curb));
	ALBEDO = col;
	ROUGHNESS = 0.85;
}
