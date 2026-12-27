shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Dải mặt đường phẳng (scripts/roads.gd). Hình mép đường lấy từ data/roads.png nên các dải chồng nhau ở ngã ba
// cho cùng một màu, liền mạch; ngoài mép đường thì bỏ (discard).
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/road_paint.gdshaderinc"
#include "res://shaders/axis_paint.gdshaderinc"
#include "res://shaders/pbr.gdshaderinc"

varying vec3 wpos;
varying float slope; // 0 = mặt dải phẳng, > 0 = taluy hai bên
varying float verge_on; // 1 = đường xe chạy (có lề cỏ + taluy), 0 = lối đi bộ
varying float path_kind; // loại mặt của dải lối đi (COLOR.b * 8)
// Màu cỏ khớp terrain.gdshader (c_meadow / c_grass, cùng ảnh nhiễu).
uniform vec3 c_grass : source_color = vec3(0.22, 0.36, 0.13);
uniform vec3 keep_out = vec3(0.0); // vòng sân tượng đài (game x, z, bán kính): lề đường không phủ lên lối đi quanh đá
uniform vec3 c_meadow : source_color = vec3(0.31, 0.43, 0.18);

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = COLOR.r;
	verge_on = COLOR.g;
	path_kind = floor(COLOR.b * 8.0 + 0.5);
}

void fragment() {
	vec2 game = vec2(wpos.x, -wpos.z);
	vec3 col = vec3(0.0);
	float rough = 0.85;
	vec3 surf = vec3(L_GRASS, 2.2, 1.0);
	vec2 gdx = dFdx(game);
	vec2 gdy = dFdy(game);
	// Dải lối đi bộ (verge_on = 0): tô kín theo hình dải, mép sắc.
	float cover = road_paint(game, col, rough, 0.0, verge_on < 0.5 ? 1.0 : 0.0, verge_on < 0.5 ? 0.0 : 1.0, verge_on < 0.5 ? path_kind : -1.0, surf);
	if (cover < -0.5) discard;
	if (keep_out.z > 0.0 && verge_on < 0.5 && distance(game, keep_out.xy) < keep_out.z) discard;
	// Phần dải ngoài mép đường/vỉa hè: tô lề cỏ (thay vì bỏ) để không hở xuống mặt đất thấp hơn.
	// Taluy đè lên lòng đường/vỉa hè của đường khác thì bỏ, nhường mặt đường kia.
	if (slope > 0.001 && cover >= 0.5) discard;
	if (cover < 0.5) {
		if (verge_on < 0.9) discard;
		if (keep_out.z > 0.0 && distance(game, keep_out.xy) < keep_out.z) discard;
		float macro = texture(road_noise, game * 0.0021).r;
		float mid = texture(road_noise, game * 0.013).r;
		float fine = texture(road_noise, game * 0.11).r;
		col = mix(c_meadow, c_grass, smoothstep(0.3, 0.7, macro));
		col *= (0.82 + 0.36 * mix(mid, fine, 0.4)) * (1.0 - 0.15 * smoothstep(0.0, 1.0, slope));
		rough = 0.92;
		paved_paint(game, col, rough, slope * 0.5, 0.0, 0.0, surf);
	}
	axis_paint(game, max(abs(gdx.x) + abs(gdy.x), abs(gdx.y) + abs(gdy.y)), col, rough, surf);
	vec4 pc = pbr_col(game / surf.y, gdx / surf.y, gdy / surf.y, surf.x);
	vec3 pn = pbr_nrm(game / surf.y, gdx / surf.y, gdy / surf.y, surf.x);
	ALBEDO = col * mix(vec3(1.0), pc.rgb, surf.z);
	ROUGHNESS = clamp(rough + (pc.a - 0.7) * 0.4, 0.3, 1.0);
	AO = pn.z;
	// Pháp tuyến thẳng đứng cho mọi dải: chỗ chồng nhau sáng tối y hệt, không lộ đường nối.
	NORMAL = normalize((VIEW_MATRIX * vec4(pn.x * surf.z, 1.0, -pn.y * surf.z, 0.0)).xyz);
}
