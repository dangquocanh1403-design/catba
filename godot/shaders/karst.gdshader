shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Núi đá vôi vịnh Lan Hạ. Theo ảnh thật: vách xám có rãnh nước chảy dọc, mảng trắng và vàng nâu, chân đá sẫm ướt sát mặt nước,
// cây bám sườn thoải. COLOR: r cát, g đá lộ (ảnh Esri + độ dốc), b mặt bê tông, a độ sáng khe (hàm ếch).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"
const float SEA = -0.25;
varying vec3 wpos;
varying vec3 wnrm;

float n2(vec2 p) { return texture(noise_tex, p).r; }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnrm);
	float h = wpos.y - SEA;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float macro = n2(wpos.xz * 0.0031);
	float mid = n2(wpos.xz * 0.017 + 0.3);
	float fine = n2(wpos.xz * 0.12);

	// Đất rừng: xanh sẫm dưới tán, sáng hơn ở trảng cây bụi.
	vec3 green = mix(vec3(0.010, 0.026, 0.007), vec3(0.026, 0.049, 0.012), smoothstep(0.35, 0.68, macro * 0.55 + mid * 0.45));
	green *= 0.75 + 0.5 * fine;

	// Đá: chiếu theo hai mặt đứng, trộn theo pháp tuyến để không có đường nối.
	vec2 w2 = pow(abs(n.xz) + 0.001, vec2(4.0));
	w2 /= w2.x + w2.y;
	float along = mix(wpos.x, wpos.z, step(0.5, w2.x));
	float flute = n2(vec2(wpos.z * 0.115, h * 0.012)) * w2.x + n2(vec2(wpos.x * 0.115 + 0.5, h * 0.012)) * w2.y;
	float narrow = n2(vec2(wpos.z * 0.42, h * 0.03)) * w2.x + n2(vec2(wpos.x * 0.42 + 0.5, h * 0.03)) * w2.y;
	float patchy = n2(vec2(along * 0.028 + 0.2, h * 0.034));
	float blot = n2(wpos.xz * 0.045 + h * vec2(0.021, 0.013)) * 0.6 + n2(wpos.xz * 0.19 + h * vec2(0.07, 0.05)) * 0.4;
	float upright = 1.0 - smoothstep(0.28, 0.52, n.y); // rãnh chảy dọc chỉ rõ trên mặt gần dựng đứng
	vec3 lime = mix(vec3(0.080, 0.084, 0.088), vec3(0.235, 0.240, 0.240), smoothstep(0.32, 0.66, mix(blot, flute * 0.55 + patchy * 0.45, upright * 0.75)));
	lime = mix(lime, vec3(0.40, 0.395, 0.37), smoothstep(0.56, 0.68, patchy) * 0.75 * (0.4 + 0.6 * upright)); // mảng đá mới lở, trắng ngà
	lime = mix(lime, vec3(0.27, 0.205, 0.125), smoothstep(0.62, 0.76, n2(vec2(along * 0.036 + 0.7, h * 0.022))) * 0.45 * upright); // vệt vàng nâu
	float detail = 1.0 - smoothstep(250.0, 1400.0, dist);
	float bandy = smoothstep(0.38, 0.60, n2(vec2(along * 0.011 + 0.35, h * 0.018))) * upright; // chỗ rãnh dọc rõ, chỗ đá tảng
	lime *= mix(1.0, mix(0.50, 1.10, smoothstep(0.28, 0.56, narrow)), (0.6 + 0.4 * detail) * (0.12 + 0.75 * bandy)); // rãnh hẹp chảy dọc
	lime *= mix(1.0, mix(0.55, 1.08, smoothstep(0.30, 0.52, blot)), 0.8 - 0.4 * bandy);
	// Cây bụi bám gờ và khe đá.
	float moss = smoothstep(0.44, 0.60, n2(vec2(along * 0.05, h * 0.075)) * 0.65 + fine * 0.35) * smoothstep(0.06, 0.36, n.y) * smoothstep(3.0, 8.0, h);
	lime = mix(lime, vec3(0.045, 0.078, 0.020), moss * 0.85);

	float rk = smoothstep(0.34, 0.62, COLOR.g + (fine - 0.5) * 0.30 + (flute - 0.5) * 0.35);
	vec3 col = mix(green, lime, rk);
	// Chân vách: dải hàu bạc rồi sẫm dần xuống mực nước.
	float tide = h + (n2(wpos.xz * 0.09) - 0.5) * 0.9;
	float foot = rk * step(-6.0, h);
	col = mix(col, vec3(0.30, 0.285, 0.25), foot * smoothstep(0.75, 1.05, tide) * (1.0 - smoothstep(1.35, 1.9, tide)) * 0.55);
	col *= mix(1.0, mix(0.20, 1.0, smoothstep(0.15, 1.1, tide)), foot);

	// Cát san hô vàng nhạt, mép nước sẫm.
	float sd = smoothstep(0.25, 0.75, COLOR.r + (fine - 0.5) * 0.25);
	vec3 sand = mix(vec3(0.36, 0.285, 0.185), vec3(0.72, 0.62, 0.46), smoothstep(0.05, 0.85, h + (mid - 0.5) * 0.35)) * (0.92 + 0.16 * fine);
	sand = mix(sand, vec3(0.30, 0.27, 0.19), smoothstep(-0.2, -3.0, h));
	col = mix(col, sand, sd);
	float pave = smoothstep(0.40, 0.60, COLOR.b);
	col = mix(col, vec3(0.31, 0.30, 0.27) * (0.72 + 0.5 * fine), pave);

	vec3 det = vec3(1.0);
	float ao = 1.0;
	float rough = 0.9;
	vec3 bend = vec3(0.0);
	float stone = rk * (1.0 - sd) * (1.0 - pave);
	vec2 uv = wpos.xz;
	float layer = sd > 0.5 ? L_SAND : pave > 0.5 ? L_CONCRETE : L_FOLIAGE;
	float size = sd > 0.5 || pave > 0.5 ? 3.2 : 4.5;
	if (stone > 0.5) {
		uv = w2.x > 0.5 ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y);
		if (n.y > 0.82) uv = wpos.xz;
		layer = L_ROCK;
		size = 5.5;
	}
	vec2 dx = dFdx(uv) / size;
	vec2 dy = dFdy(uv) / size;
	vec4 pc = pbr_col(uv / size, dx, dy, layer);
	vec3 pn = pbr_nrm(uv / size, dx, dy, layer);
	det = mix(vec3(1.0), pc.rgb, stone > 0.5 ? 0.9 : 0.8);
	ao = pn.z;
	if (stone > 0.5) {
		bend = (w2.x > 0.5 ? vec3(0.0, pn.y, pn.x) : vec3(pn.x, pn.y, 0.0)) * 1.9;
		if (n.y > 0.82) bend = vec3(pn.x, 0.0, -pn.y);
		// Rãnh dọc bẻ pháp tuyến ngang.
		float e = 0.6;
		float g = w2.x > 0.5 ? n2(vec2((wpos.z + e) * 0.115, h * 0.012)) - n2(vec2((wpos.z - e) * 0.115, h * 0.012)) : n2(vec2((wpos.x + e) * 0.115 + 0.5, h * 0.012)) - n2(vec2((wpos.x - e) * 0.115 + 0.5, h * 0.012));
		bend += (w2.x > 0.5 ? vec3(0.0, 0.0, -g) : vec3(-g, 0.0, 0.0)) * 2.2 * detail * (0.3 + 0.7 * bandy);
	} else {
		bend = vec3(pn.x, 0.0, -pn.y) * 0.8;
	}
	ALBEDO = col * det * COLOR.a;
	AO = ao * COLOR.a;
	rough = mix(rough, 0.45, foot * (1.0 - smoothstep(0.2, 0.9, tide)));
	ROUGHNESS = clamp(rough + (pc.a - 0.8) * 0.3, 0.3, 1.0);
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bend * (0.35 + 0.65 * detail)), 0.0)).xyz);
}
