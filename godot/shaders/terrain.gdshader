shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Bề mặt địa hình. Màu lấy theo lớp phủ OSM thật (landcover_a/b, xuất bởi tools/export-godot.mjs),
// độ dốc và độ cao DEM. Họa tiết nhiễu chỉ đổi màu và pháp tuyến chi tiết, KHÔNG đổi hình học.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D landcover_a : filter_linear, repeat_disable; // R đá, G rừng, B bãi biển, A ngập nước
uniform sampler2D landcover_b : filter_linear, repeat_disable; // R mặt nước, G cỏ/ruộng
uniform vec4 lc_rect; // x = mép tây (game x), y = mép bắc (game z), z = rộng (m), w = cao (m)
uniform vec4 bowl = vec4(0.0); // lòng chảo đài phun nước Xanh Island: khoét mặt đất (game x, z, bán kính, bật)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/road_paint.gdshaderinc"
#include "res://shaders/axis_paint.gdshaderinc"
#include "res://shaders/pbr.gdshaderinc"
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 c_grass : source_color = vec3(0.22, 0.36, 0.13);
uniform vec3 c_meadow : source_color = vec3(0.31, 0.43, 0.18);
uniform vec3 c_forest : source_color = vec3(0.10, 0.24, 0.08);
uniform vec3 c_rock : source_color = vec3(0.56, 0.55, 0.50);
uniform vec3 c_rock_dark : source_color = vec3(0.33, 0.33, 0.30);
uniform vec3 c_sand : source_color = vec3(0.80, 0.76, 0.66);
uniform vec3 c_wet_sand : source_color = vec3(0.62, 0.56, 0.43);
uniform vec3 c_wetland : source_color = vec3(0.27, 0.36, 0.22);
uniform vec3 c_pond : source_color = vec3(0.20, 0.27, 0.25);
// Khung (x0, zTop, x1, zBottom) tọa độ game nơi hồ có mặt nước thật (lakes.gd): ở đó bỏ màu ao mờ 10 m,
// mặt nước thật thay cho màu tô.
uniform vec4 lake_rect = vec4(0.0, 0.0, 0.0, 0.0);

uniform vec4 wet_rect = vec4(0.0); // khung (x0, z0, x1, z1 game) vùng ngập mặn Phù Long
varying vec3 world_pos;
varying vec3 world_normal;
varying float sand_mask;
varying float mapped; // 1 = khu Cát Cò: đá lộ theo mặt nạ (ảnh Esri + video), không tự rắc theo độ dốc
varying float yard_mask; // sân bê tông quanh nhà dọc đường ven biển (1 - COLOR.a)
varying float rock_mask; // vách đá Cát Cò (tools/cat_co.py)

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	sand_mask = COLOR.r;
	rock_mask = COLOR.g;
	mapped = COLOR.b;
	yard_mask = 1.0 - COLOR.a;
}

float n2(vec2 p) { return texture(noise_tex, p).r; }

void fragment() {
	vec2 game = vec2(world_pos.x, -world_pos.z);
	if (bowl.w > 0.5 && distance(game, bowl.xy) < bowl.z) discard;
	vec2 lc_uv = vec2((game.x - lc_rect.x) / lc_rect.z, (lc_rect.y - game.y) / lc_rect.w);
	vec4 a = texture(landcover_a, lc_uv);
	vec2 b = texture(landcover_b, lc_uv).rg;

	vec2 gdx = dFdx(game);
	vec2 gdy = dFdy(game);
	float h = world_pos.y;
	float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);
	float macro = n2(game * 0.0021);
	float mid = n2(game * 0.013);
	float fine = n2(game * 0.11);

	// Nền theo độ cao: ven biển cỏ thưa, lên cao rừng rậm (rừng quốc gia), vách dốc lộ đá vôi.
	vec3 col = mix(c_meadow, c_grass, smoothstep(0.3, 0.7, macro));
	col = mix(col, c_forest, smoothstep(8.0, 45.0, h + (macro - 0.5) * 30.0));
	// Vách đá vôi (karst): lộ đá trên sườn dốc, loang theo noise, có vệt chảy dọc (họa tiết, không đo).
	float cliff = smoothstep(0.30, 0.50, slope + (mid - 0.5) * 0.30) * smoothstep(6.0, 18.0, h) * (1.0 - mapped);
	vec3 rock = mix(c_rock_dark, c_rock, smoothstep(0.25, 0.75, mid));
	col = mix(col, rock, cliff);
	// Dưới mực nước: đáy cát ẩm.
	col = mix(c_wet_sand, col, smoothstep(-0.6, 0.0, h));

	// Lớp phủ OSM (dữ liệu thật) ghi đè.
	col = mix(col, mix(c_meadow, c_grass, mid), b.g);
	col = mix(col, c_forest * (0.85 + 0.3 * mid), a.g);
	float streak = n2(vec2(game.x * 0.35, h * 0.04 + game.y * 0.35));
	col = mix(col, rock * (0.85 + 0.25 * streak), cliff * 0.9);
	col = mix(col, c_wetland, a.a);
	col = mix(col, rock, a.r);
	float rocky = max(cliff * 0.95, a.r);
	// Bờ đá Cát Cò: xám sáng, vệt nước chảy đen, chân sẫm vì sóng (theo ảnh chụp lối đi ven biển).
	float shore_rock = smoothstep(0.30, 0.62, rock_mask + (fine - 0.5) * 0.35 + (mid - 0.5) * 0.25);
	if (shore_rock > 0.0) {
		float run = n2(vec2((game.x + game.y) * 0.21, h * 0.035));
		vec3 lime = mix(vec3(0.12, 0.12, 0.13), vec3(0.275, 0.27, 0.28), smoothstep(0.30, 0.60, run * 0.6 + mid * 0.4));
		// Đá phiến dựng đứng (video): khe tối hẹp chạy song song theo đường phương 158 độ, cách nhau 0,6-1,6 m.
		vec2 across_dir = vec2(-0.927, -0.375);
		float layer = dot(game, across_dir) * 0.85 + (n2(game * 0.045) - 0.5) * 9.0 + h * 0.10;
		float cell = floor(layer);
		float gap = abs(fract(layer) - 0.5) * 2.0;
		float aa = clamp(1.0 - fwidth(layer) * 0.9, 0.0, 1.0);
		float hash1 = fract(sin(cell * 12.9898) * 43758.5453);
		lime *= mix(1.0, (0.80 + 0.34 * hash1) * mix(0.40, 1.0, smoothstep(0.0, 0.34 + 0.3 * hash1, 1.0 - gap)), aa);
		lime = mix(lime, vec3(0.33, 0.30, 0.24), smoothstep(0.62, 0.80, n2(game * 0.031 + h * 0.05)) * 0.5);
		lime *= mix(0.42, 1.0, smoothstep(0.1, 1.7, h + (fine - 0.5) * 1.2));
		col = mix(col, lime, shore_rock);
		rocky = max(rocky, shore_rock);
	}
	// Cát Tùng Thu ngả hồng be, mép ướt nâu sẫm (ảnh 12/2026); các bãi Cát Cò trắng ngà.
	float pink = 1.0 - smoothstep(-735.0, -700.0, game.x);
	vec3 sand = mix(mix(c_wet_sand, vec3(0.255, 0.175, 0.115), pink), mix(c_sand, vec3(0.50, 0.385, 0.275), pink), smoothstep(0.3, 1.6, h + (mid - 0.5) * 0.5 * pink)) * (0.94 + 0.12 * fine);
	col = mix(col, sand, max(a.b, smoothstep(0.2, 0.8, sand_mask)));
	bool real_lake = game.x > lake_rect.x && game.x < lake_rect.z && game.y < lake_rect.y && game.y > lake_rect.w;
	float pond = real_lake ? 0.0 : b.r;
	col = mix(col, c_pond, pond);

	// Vùng đầm và rừng ngập mặn Phù Long quanh bến Cái Viềng (DEM gần bằng mực biển): xanh sẫm loang bùn thay cho cỏ sáng.
	if (wet_rect.z > wet_rect.x) {
		vec2 wq = max(wet_rect.xy - game, game - wet_rect.zw);
		float wl = (1.0 - smoothstep(-400.0, 0.0, max(wq.x, wq.y))) * (1.0 - smoothstep(3.0, 7.0, h)) * (1.0 - a.r);
		vec3 marsh = mix(vec3(0.030, 0.060, 0.016), vec3(0.060, 0.095, 0.030), fine);
		marsh = mix(marsh, vec3(0.120, 0.100, 0.062), smoothstep(0.56, 0.68, n2(game * 0.0045 + 0.3)));
		col = mix(col, marsh, wl);
	}
	col *= 0.82 + 0.36 * mix(mid, fine, 0.4);
	float roughness = mix(0.92, 0.75, max(a.b, sand_mask)) - 0.25 * pond;

	// Lớp ảnh nền: chọn theo lớp phủ, mép loang theo nhiễu để không thành ranh giới thẳng.
	float edge_n = (fine - 0.5) * 0.5;
	float forest_k = max(a.g, smoothstep(8.0, 45.0, h + (macro - 0.5) * 30.0) * (1.0 - b.g));
	float sandy = max(a.b, smoothstep(0.2, 0.8, sand_mask));
	vec3 surf = vec3(L_GRASS, 2.4, 1.0);
	if (forest_k + edge_n > 0.5) surf = vec3(L_FOREST, 3.5, 1.15);
	if (sandy + edge_n * 0.6 > 0.5 || h < -0.3) surf = vec3(L_SAND, 3.0, 0.8);

	// Nền bê tông trang trí trong thị trấn (giữ cỏ/rừng/cát/đầm theo OSM).
	float keep = clamp(max(max(b.g, a.g), max(max(a.b, a.a), max(sand_mask, pond))), 0.0, 1.0);
	// Đá trơ hoàn toàn: khỏi tính lớp lát nền, đường và lớp ảnh cỏ cát nằm dưới (đỡ tải cho card tích hợp).
	bool bare_rock = shore_rock > 0.985 && max(a.b, sand_mask) < 0.02;
	float paved = 0.0;
	float on_road = 0.0;
	if (!bare_rock) {
		paved = paved_paint(game, col, roughness, slope, keep, clamp(max(max(a.b, sand_mask), pond), 0.0, 1.0), surf);
		// Đường: tô thẳng lên mặt đất (xem road_paint.gdshaderinc).
		on_road = max(road_paint(game, col, roughness, 1.0, 0.0, 1.0, -1.0, surf), paved);
		on_road = max(on_road, axis_paint(game, max(fwidth(game.x), fwidth(game.y)), col, roughness, surf));
	}

	if (yard_mask > 0.02) {
		float yk = smoothstep(0.42, 0.56, yard_mask + (fine - 0.5) * 0.25);
		col = mix(col, vec3(0.32, 0.31, 0.285) * (0.74 + 0.46 * mix(mid, fine, 0.45)), yk);
		roughness = mix(roughness, 0.9, yk);
		if (yk > 0.5) surf = vec3(L_CONCRETE, 3.2, 0.8);
		on_road = max(on_road, yk);
	}
	vec2 uv = game / surf.y;
	vec4 pc = vec4(1.0);
	vec3 pn = vec3(0.0, 0.0, 1.0);
	if (!bare_rock) {
		pc = pbr_col(uv, gdx / surf.y, gdy / surf.y, surf.x);
		pn = pbr_nrm(uv, gdx / surf.y, gdy / surf.y, surf.x);
	}
	vec3 det = mix(vec3(1.0), pc.rgb, surf.z);
	vec3 bend = vec3(pn.x, 0.0, -pn.y) * surf.z;
	float ao = pn.z;
	float pr = pc.a;
	// Vách đá: chiếu ảnh vách theo mặt đứng chính, cỡ 14 m gần giống khối đá vôi thật, cộng thớ nhỏ 3 m.
	float rk = rocky * (1.0 - on_road);
	if (rk > 0.02) {
		vec3 wp = world_pos;
		vec3 wdx = dFdx(world_pos);
		vec3 wdy = dFdy(world_pos);
		bool side_x = abs(world_normal.x) > abs(world_normal.z);
		vec2 cu = side_x ? vec2(wp.z, -wp.y) : vec2(wp.x, -wp.y);
		vec2 cdx = side_x ? vec2(wdx.z, -wdx.y) : vec2(wdx.x, -wdx.y);
		vec2 cdy = side_x ? vec2(wdy.z, -wdy.y) : vec2(wdy.x, -wdy.y);
		if (world_normal.y > 0.78) { cu = wp.xz; cdx = wdx.xz; cdy = wdy.xz; } // mặt thoải: chiếu từ trên, không kéo dãn vân đá
		vec4 rc = pbr_col(cu / 14.0, cdx / 14.0, cdy / 14.0, L_CLIFF);
#ifdef PBR_FAST
		vec3 rf = vec3(1.0);
#else
		vec3 rf = pbr_col(cu / 4.1 + 0.37, cdx / 4.1, cdy / 4.1, L_ROCK).rgb;
#endif
		vec3 rn = pbr_nrm(cu / 14.0, cdx / 14.0, cdy / 14.0, L_CLIFF);
		vec3 rb = side_x ? vec3(0.0, rn.y, rn.x) : vec3(rn.x, rn.y, 0.0);
		det = mix(det, mix(vec3(1.0), rc.rgb, 0.9) * mix(vec3(1.0), rf, 0.6), rk);
		bend = mix(bend, rb * 1.4, rk);
		ao = mix(ao, rn.z, rk);
		pr = mix(pr, 0.85, rk);
	}
	ALBEDO = col * det;
	ROUGHNESS = clamp(roughness + (pr - 0.8) * 0.3, 0.3, 1.0);
	AO = ao;
	SPECULAR = 0.35;

	// Địa hình lồi lõm cỡ lớn (mờ dần theo khoảng cách để xa không nhiễu) + pháp tuyến ảnh.
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	float fade = 1.0 - smoothstep(80.0, 900.0, dist);
	vec3 nm = textureGrad(detail_normal, game * 0.05, gdx * 0.05, gdy * 0.05).rgb * 2.0 - 1.0;
	bend += vec3(nm.x, 0.0, -nm.y) * 0.45 * (0.3 + 0.7 * fade) * (1.0 - on_road);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(world_normal) + bend, 0.0)).xyz);
}
