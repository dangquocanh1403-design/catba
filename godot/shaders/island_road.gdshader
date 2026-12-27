shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Mặt đường xuyên đảo (scripts/island_road.gd). UV = (mét lệch tim, + là bên trái; mét dọc tuyến), UV2 = (loại mặt, nửa bề rộng nhựa).
// Loại: 0 tuyến chính có vạch, 1 nhựa trơn, 2 bê tông, 3 sơn trắng, 4 lề sỏi đất. COLOR: r đoạn cong (vạch liền + đứt), g, b mép trái/phải có vạch, a có vạch tim.
// Đoạn đèo rộng 10 m là nhựa mới sẫm; đoạn làng, rừng và nhánh Hiền Hào là nhựa cũ xám hơn (ảnh chụp 2022-2025, ảnh vệ tinh).
render_mode diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"
varying vec3 wpos;
varying flat float kind;
varying float rim_w;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV2.x;
	rim_w = UV2.y;
	// Nhìn từ xa đất dưới đường vẽ bằng lưới thưa hơn: nhấc nhẹ mặt đường để đất không lấn lên.
	VERTEX.y += clamp((distance(CAMERA_POSITION_WORLD, wpos) - 250.0) * 0.0016, 0.0, 2.2);
}

float n2(vec2 p) { return texture(noise_tex, p).r; }

float band(float d, float half_w, float aa) {
	return 1.0 - smoothstep(half_w - aa, half_w + aa, d);
}

void fragment() {
	vec2 g = vec2(wpos.x, -wpos.z);
	vec2 gdx = dFdx(g);
	vec2 gdy = dFdy(g);
	float big = n2(g * 0.006);
	float mid = n2(g * 0.045);
	float fine = n2(g * 0.31);
	float layer = L_ASPHALT;
	float metres = 2.6;
	// Bê tông nhựa còn mới, xám sẫm (ảnh 2022-2026), hơi loang.
	float aged = 1.0 - smoothstep(3.6, 4.5, rim_w);
	vec3 col = mix(vec3(0.062, 0.064, 0.068), vec3(0.125, 0.123, 0.117), aged) * (0.80 + 0.42 * mix(big, mid, 0.45));
	float rough = 0.88;
	if (kind > 1.5 && kind < 2.5) {
		col = vec3(0.30, 0.29, 0.265) * (0.72 + 0.5 * mix(mid, fine, 0.4));
		layer = L_CONCRETE;
		metres = 3.2;
	} else if (kind > 3.5) {
		col = mix(vec3(0.225, 0.205, 0.17), vec3(0.15, 0.125, 0.09), smoothstep(0.35, 0.65, mid * 0.6 + fine * 0.4)) * (0.75 + 0.45 * fine);
		layer = L_SAND;
		metres = 2.4;
	}
	float u = UV.x;
	float s = UV.y;
	float aa = clamp(fwidth(u), 0.004, 0.5);
	float as = clamp(fwidth(s), 0.01, 3.0);
	float wear = smoothstep(0.20, 0.42, fine * 0.6 + mid * 0.4);
	if (kind < 0.5) {
		// Vệt bánh xe sẫm bóng hơn, mép đường bụi sáng.
		float a = abs(u);
		float track = exp(-pow((abs(a - rim_w * 0.42) - 0.75) / 0.28, 2.0));
		col *= 1.0 - 0.13 * track;
		rough -= 0.06 * track;
		col = mix(col, vec3(0.20, 0.185, 0.16), smoothstep(rim_w - 0.7, rim_w + 0.1, a + (mid - 0.5) * 0.7) * 0.5);
		float edge = band(abs(a - rim_w + 0.28), 0.06, aa) * (u > 0.0 ? COLOR.g : COLOR.b);
		vec3 white = vec3(0.72, 0.72, 0.70);
		col = mix(col, white, edge * mix(0.62, 0.95, wear));
		// Tim đường vàng: đứt 3 m / 5 m; khúc cua thêm một vạch liền.
		float cyc = fract(s / 8.0) * 8.0;
		float dash = smoothstep(0.0, as, cyc) * (1.0 - smoothstep(3.0, 3.0 + as, cyc));
		dash = mix(dash, 0.375, smoothstep(2.0, 6.0, as));
		float bend = step(0.5, COLOR.r);
		float mark = mix(band(a, 0.075, aa) * dash, max(band(abs(u + 0.14), 0.065, aa), band(abs(u - 0.14), 0.065, aa) * dash), bend) * step(0.5, COLOR.a);
		vec3 centre = vec3(0.74, 0.46, 0.075);
		col = mix(col, centre, mark * mix(0.65, 0.96, wear));
		rough = mix(rough, 0.62, max(edge, mark));
	} else if (kind > 2.5 && kind < 3.5) {
		col = vec3(0.70, 0.70, 0.68) * mix(0.7, 1.0, wear);
		rough = 0.62;
	}
	vec4 pc = pbr_col(g / metres, gdx / metres, gdy / metres, layer);
	vec3 pn = pbr_nrm(g / metres, gdx / metres, gdy / metres, layer);
	ALBEDO = col * mix(vec3(1.0), pc.rgb, 0.85);
	ROUGHNESS = clamp(rough + (pc.a - 0.7) * 0.35, 0.3, 1.0);
	AO = pn.z;
	SPECULAR = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(pn.x * 0.8, 1.0, -pn.y * 0.8, 0.0)).xyz);
}
