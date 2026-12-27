shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Đá lát sân (họa tiết). bowl = vùng lòng chảo đài phun nước bị khoét (tâm game x, z, bán kính, bật).
render_mode cull_disabled, diffuse_burley;
uniform vec4 bowl = vec4(0.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"
uniform vec3 stone : source_color = vec3(0.50, 0.49, 0.47);
uniform vec2 tile_size = vec2(1.2, 1.2); // m
uniform vec3 alt : source_color = vec3(0.62, 0.47, 0.45);
uniform float alt_mix = 0.0; // 1 = gạch hai màu xen kẽ (hồng/xám như vỉa hè trong video, họa tiết)
uniform float waves = 0.0; // 1 = sóng lát đá xám/trắng như ảnh vệ tinh quảng trường (họa tiết, không đo)
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	vec2 g = vec2(wpos.x, -wpos.z);
	if (bowl.w > 0.5 && distance(g, bowl.xy) < bowl.z) discard;
	vec2 tile = fract(wpos.xz / tile_size);
	float joint = step(0.04, tile.x) * step(0.04, tile.y);
	float n = texture(noise_tex, floor(wpos.xz / tile_size) * 0.37).r;
	float n2 = texture(noise_tex, wpos.xz * 0.5).r;
	vec2 ti = floor(wpos.xz / tile_size);
	float pick = step(0.5, fract((ti.x + ti.y * 2.0) / 3.0 + 0.01)) * alt_mix;
	// Mỗi viên một độ đậm khác nhau + vết ố lớn (theo video: sân đá xám loang lổ).
	float slab = fract(sin(dot(ti, vec2(127.1, 311.7))) * 43758.5453);
	float stain = texture(noise_tex, wpos.xz * 0.035).r;
	vec3 col = mix(stone, alt, pick) * (0.80 + 0.22 * slab + 0.12 * n + 0.10 * n2) * (0.82 + 0.36 * stain);
	col = mix(col, col * vec3(0.92, 0.97, 1.06), slab);
	if (waves > 0.5) {
		float wv = sin(g.x * 0.11 + g.y * 0.05 + 2.4 * sin(g.y * 0.045 + g.x * 0.02));
		float band = smoothstep(0.55, 0.62, wv) - smoothstep(0.86, 0.93, wv);
		col = mix(col, col * vec3(0.55, 0.56, 0.58), band);
		col = mix(col, col * 1.12, smoothstep(-0.9, -0.82, -abs(wv + 0.2)) * 0.5);
	}
	bool wall = abs(wnrm.y) < 0.5; // mặt đứng (kè kênh): khối đá xây
	if (wall) col = stone * (0.85 + 0.3 * stain);
	else col *= mix(0.62, 1.0, joint);
	float l = wall ? L_WALLSTONE : L_CONCRETE;
	float m = wall ? 2.6 : 2.4;
	vec2 q = wall ? vec2(wpos.x + wpos.z, -wpos.y) : wpos.xz;
	vec2 dx = dFdx(q) / m;
	vec2 dy = dFdy(q) / m;
	// Mỗi viên lấy một góc ảnh khác nhau nên thớ đá không nối liền qua mạch.
	vec2 uv = q / m + (wall ? vec2(0.0) : vec2(slab * 7.3, slab * 3.7));
	vec4 pc = pbr_col(uv, dx, dy, l);
	vec3 pn = pbr_nrm(uv, dx, dy, l);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, pn.xy);
	AO = pn.z * mix(0.7, 1.0, joint);
	ALBEDO = col * pc.rgb * 0.78;
	ROUGHNESS = wall ? 0.9 : clamp(0.48 + 0.25 * slab + (pc.a - 0.6) * 0.4, 0.3, 0.95);
}
