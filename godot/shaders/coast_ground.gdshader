shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Mặt đất mảnh rời ven biển (bến Cái Viềng). COLOR = tỉ lệ bùn, đất khô, cỏ, đá hộc; chỗ sát mực nước sẫm và bóng vì ướt.
render_mode cull_back, diffuse_burley;
#include "res://shaders/pbr.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec4 cover;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cover = COLOR;
}
void fragment() {
	vec2 g = wpos.xz;
	float big = texture(noise_tex, g * 0.0061).r;
	float mid = texture(noise_tex, g * 0.047).r;
	vec4 w = max(cover + (vec4(mid, big, 1.0 - mid, mid) - 0.5) * 0.35 * step(0.02, cover), 0.0);
	w = w * w;
	w /= max(w.r + w.g + w.b + w.a, 0.001);
	vec3 mud = mix(vec3(0.115, 0.088, 0.056), vec3(0.205, 0.160, 0.105), big);
	vec3 soil = mix(vec3(0.34, 0.27, 0.18), vec3(0.47, 0.40, 0.29), mid);
	vec3 grass = mix(vec3(0.10, 0.135, 0.030), vec3(0.20, 0.19, 0.075), big * 0.7 + mid * 0.3);
	vec3 stone = mix(vec3(0.20, 0.185, 0.16), vec3(0.33, 0.31, 0.275), mid);
	vec3 col = mud * w.r + soil * w.g + grass * w.b + stone * w.a;
	float layer = L_SAND;
	float metres = 3.0;
	if (w.b > max(w.g, max(w.r, w.a))) { layer = L_GRASS; metres = 2.4; }
	else if (w.a > max(w.g, w.r)) { layer = L_WALLSTONE; metres = 2.6; }
	vec2 uv = g / metres;
	vec2 dx = dFdx(g) / metres;
	vec2 dy = dFdy(g) / metres;
	vec4 c = pbr_col(uv, dx, dy, layer);
	vec3 n = pbr_nrm(uv, dx, dy, layer);
	float wet = 1.0 - smoothstep(-0.10, 0.55, wpos.y + (mid - 0.5) * 0.25);
	// Lạch nước đọng trên bãi bùn.
	float pool = w.r * smoothstep(0.56, 0.64, texture(noise_tex, g * vec2(0.021, 0.009)).r) * wet;
	ALBEDO = col * c.rgb * mix(1.0, 0.62, wet) * (1.0 - 0.35 * pool);
	ROUGHNESS = mix(clamp(0.9 + (c.a - 0.6) * 0.3, 0.3, 1.0), 0.42, wet * w.r);
	ROUGHNESS = mix(ROUGHNESS, 0.10, pool);
	AO = n.z;
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, n.xy * (1.0 - 0.7 * pool));
}
