shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Kè đá / vách đá vôi sau bãi (màu theo COLOR). Họa tiết khối đá xếp, không phải dữ liệu.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = vec2(wpos.x + wpos.z, wpos.y);
	float n = texture(noise_tex, wpos.xz * 0.05 + wpos.y * 0.1).r;
	q = vec2(q.x, -q.y) / 2.4;
	vec2 dx = dFdx(q);
	vec2 dy = dFdy(q);
	vec4 pc = pbr_col(q, dx, dy, L_WALLSTONE);
	vec3 pn = pbr_nrm(q, dx, dy, L_WALLSTONE);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, pn.xy);
	ALBEDO = COLOR.rgb * (0.8 + 0.35 * n) * pc.rgb;
	AO = pn.z;
	ROUGHNESS = 0.92;
}
