shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Vách đá vôi mới bạt để mở đường (ảnh 2022-2026): xám sáng, mảng vàng cam gỉ sắt, khe nứt tối, mép trên bám rêu cỏ. COLOR.r = độ cao trong vách 0..1.
render_mode diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	bool side_x = abs(wnrm.x) > abs(wnrm.z);
	vec2 p = side_x ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y);
	bool lying = wnrm.y > 0.72; // mép trên: chiếu từ trên xuống, phủ cỏ
	if (lying) p = wpos.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float big = texture(noise_tex, p * vec2(0.013, 0.021)).r;
	float mid = texture(noise_tex, p * vec2(0.052, 0.040) + 0.31).r;
	float streak = texture(noise_tex, p * vec2(0.29, 0.024)).r;
	vec3 col = mix(vec3(0.21, 0.21, 0.205), vec3(0.45, 0.435, 0.405), smoothstep(0.30, 0.66, mid * 0.6 + big * 0.4));
	col = mix(col, vec3(0.47, 0.30, 0.155), smoothstep(0.52, 0.72, big * 0.65 + mid * 0.40) * 0.75);
	col = mix(col, vec3(0.095, 0.095, 0.09), smoothstep(0.60, 0.74, streak) * 0.55);
	vec4 a = pbr_col(p / 9.0, dx / 9.0, dy / 9.0, L_CLIFF);
	vec3 n = pbr_nrm(p / 9.0, dx / 9.0, dy / 9.0, L_CLIFF);
	vec4 b = pbr_col(p / 2.7 + 0.4, dx / 2.7, dy / 2.7, lying ? L_GRASS : L_ROCK);
	if (lying) a.rgb = vec3(1.0);
	col *= mix(vec3(1.0), a.rgb, 0.95) * mix(vec3(1.0), b.rgb, 0.6);
	float moss = smoothstep(0.62, 1.0, COLOR.r + (mid - 0.5) * 0.7) + smoothstep(0.62, 0.9, wnrm.y);
	col = mix(col, vec3(0.095, 0.155, 0.045) * b.rgb, clamp(moss, 0.0, 1.0) * (lying ? 1.0 : 0.8));
	ALBEDO = col;
	ROUGHNESS = 0.93;
	AO = n.z;
	SPECULAR = 0.3;
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, n.xy * 1.5);
}
