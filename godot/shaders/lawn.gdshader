shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Bãi cỏ công viên được cắt tỉa: ảnh cỏ thật + vệt cắt cỏ, loang màu nhẹ theo noise (họa tiết).
render_mode cull_disabled, diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"
uniform vec3 grass : source_color = vec3(0.36, 0.47, 0.18);
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise_tex, wpos.xz * 0.06).r;
	float stripe = step(0.5, fract((wpos.x * 0.8 + wpos.z * 0.6) / 3.0));
	vec3 col = grass * (0.82 + 0.3 * n) * (0.95 + 0.07 * stripe);
	col = mix(col, col * vec3(1.15, 1.05, 0.7), smoothstep(0.62, 0.8, n) * 0.4);
	vec2 dx = dFdx(wpos.xz) / 1.8;
	vec2 dy = dFdy(wpos.xz) / 1.8;
	vec4 pc = pbr_col(wpos.xz / 1.8, dx, dy, L_GRASS);
	vec3 pn = pbr_nrm(wpos.xz / 1.8, dx, dy, L_GRASS);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, pn.xy);
	ALBEDO = col * pc.rgb;
	AO = pn.z;
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
}
