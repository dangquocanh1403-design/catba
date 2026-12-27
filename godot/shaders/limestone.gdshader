shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Đá vôi Cát Bà (theo ảnh đá tưởng niệm): xám, vệt nước đen chảy dọc, mảng xám sáng, kẽ nứt tối.
render_mode diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"
varying vec3 wpos;
varying vec3 wnrm;
float n(vec2 p) { return texture(noise_tex, p).r; }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	float along = dot(wpos.xz, vec2(0.7071, -0.7071)) + 0.35 * dot(wpos.xz, vec2(0.7071, 0.7071));
	float big = n(vec2(along * 0.07, wpos.y * 0.05));
	float streak = n(vec2(along * 0.55, wpos.y * 0.045));
	float fine = n(vec2(along * 1.9, wpos.y * 0.9));
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(n(vec2(along * 0.16 + wpos.y * 0.09, wpos.y * 0.14)) - 0.5));
	vec3 light = vec3(0.36, 0.37, 0.39);
	vec3 dark = vec3(0.075, 0.08, 0.09);
	float k = smoothstep(0.42, 0.62, streak * 0.7 + big * 0.45);
	vec3 col = mix(dark, light, k) * (0.72 + 0.5 * fine);
	col = mix(col, dark * 0.6, crack * 0.75);
	col = mix(col, dark, smoothstep(0.55, 0.95, wnrm.y) * 0.55); // mặt trên sẫm rêu
	vec2 q = vec2(along, -wpos.y) / 3.0;
	vec2 dx = dFdx(q);
	vec2 dy = dFdy(q);
	vec4 pc = pbr_col(q, dx, dy, L_ROCK);
	vec3 pn = pbr_nrm(q, dx, dy, L_ROCK);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, pn.xy * 1.3);
	AO = pn.z;
	ALBEDO = col * pc.rgb * mix(0.55, 1.0, COLOR.r);
	ROUGHNESS = 0.95;
}
