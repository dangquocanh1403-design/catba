// Tô mặt đường từ data/roads.png (tools/bake-roads.mjs). Dùng chung cho địa hình và dải mặt đường.
// Tim đường và bề rộng là dữ liệu OSM; vạch kẻ, vết loang, ô gạch là họa tiết.
// Mặt đường OSM nướng sẵn (tools/bake-roads.mjs): R khoảng cách tới mép đường, G khoảng cách có dấu tới tim đường trục,
// B pha vạch đứt, A loại mặt đường. Tim đường và bề rộng là dữ liệu; vạch kẻ và vệt bánh xe là họa tiết.
uniform sampler2D road_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D road_class : filter_nearest, repeat_disable;
uniform vec4 road_rect = vec4(0.0); // mép tây, mép bắc (game), rộng, cao (m); z = 0 là tắt
uniform float road_range = 4.0;
uniform sampler2D road_noise : filter_linear_mipmap, repeat_enable;
// Vỉa hè HỌA TIẾT (data/sidewalks.png, cùng khung với road_tex): R = khoảng cách có dấu tới mép dải vỉa hè, G = cho phép vạch kẻ, B = khoảng cách tới mép đường xe chạy.
uniform sampler2D side_tex : filter_linear_mipmap, repeat_disable;
uniform float side_on = 0.0;

// Nền bê tông/lát gạch TRANG TRÍ thay cỏ trên đất bằng trong thị trấn (data/paved.png, tools/bake-infill.mjs).
uniform sampler2D paved_tex : filter_linear, repeat_disable;
uniform vec4 paved_rect = vec4(0.0); // mép tây, mép bắc, rộng, cao (m); z = 0 là tắt

float rn(vec2 p) { return texture(road_noise, p).r; }

// Nội suy bậc ba (B-spline, 4 lần lấy mẫu) cho ảnh khoảng cách 1 m: mép đường và vỉa hè cong mượt, không răng cưa.
vec4 smooth_tex(sampler2D t, vec2 uv) {
	vec2 sz = vec2(textureSize(t, 0));
	vec2 p = uv * sz - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 a = (p + w1 / g0 - 0.5) / sz;
	vec2 b = (p + w3 / g1 + 1.5) / sz;
	return (textureLod(t, a, 0.0) * g0.x + textureLod(t, vec2(b.x, a.y), 0.0) * g1.x) * g0.y
		+ (textureLod(t, vec2(a.x, b.y), 0.0) * g0.x + textureLod(t, b, 0.0) * g1.x) * g1.y;
}

float ph(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// surf (cả hai hàm): x = lớp ảnh PBR, y = cỡ ô ảnh (m), z = độ mạnh; nơi gọi lấy mẫu một lần cho mặt trên cùng.
// keep: 0..1 giữ nguyên nền tự nhiên (cỏ công viên, rừng, cát theo OSM). keep_hard: cát/nước (cả sân quanh nhà cũng nhường).
// slope: 0 phẳng .. 1 đứng. R = lát theo ảnh vệ tinh (bê tông tấm 4 m), G = sân/phố quanh nhà (lát đá 0,6 m, mọi độ dốc).
float paved_paint(vec2 game, inout vec3 col, inout float rough, float slope, float keep, float keep_hard, inout vec3 surf) {
	vec2 puv = vec2((game.x - paved_rect.x) / paved_rect.z, (paved_rect.y - game.y) / paved_rect.w);
	vec3 pv = paved_rect.z > 0.0 && max(abs(puv.x - 0.5), abs(puv.y - 0.5)) < 0.4995 ? textureLod(paved_tex, puv, 0.0).rgb : vec3(0.0); // B = xóm trong ngõ (tổ dân phố 3): xi măng láng, không lát đá
	if (max(pv.r, pv.g) < 0.1) return 0.0; // rừng, núi: khỏi tính phần dưới
	float n1 = rn(game * 0.03);
	float n2 = rn(game * 0.21);
	float ms = smoothstep(0.35, 0.6, pv.r + (n1 - 0.5) * 0.35) * (1.0 - smoothstep(0.12, 0.25, slope)) * (1.0 - keep);
	float mf = smoothstep(0.3, 0.55, pv.g + (n1 - 0.5) * 0.2) * (1.0 - smoothstep(0.22 + 0.5 * pv.b, 0.34 + 0.5 * pv.b, slope)) * (1.0 - keep_hard);
	float m = max(ms, mf);
	if (m <= 0.001) return 0.0;
	float fw = fwidth(game.x) + fwidth(game.y);
	// Bê tông đổ tấm 4 m (đất san lấp, bãi trống).
	vec2 cell = floor(game / 4.0);
	vec2 f = fract(game / 4.0);
	vec3 concrete = mix(vec3(0.135, 0.13, 0.12), vec3(0.19, 0.183, 0.17), ph(cell));
	concrete *= 0.88 + 0.22 * n2;
	concrete *= 1.0 - 0.18 * smoothstep(0.62, 0.85, rn(game * 0.06 + 3.1)); // vết ố
	float ed = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * 4.0;
	concrete *= 1.0 - 0.45 * (1.0 - smoothstep(0.03, 0.03 + fw, ed)) * (1.0 - smoothstep(0.2, 0.8, fw));
	// Đá lát 0,6 m ghi nhạt (sân trước nhà, hè phố), so le, mạch vữa sẫm.
	vec2 g = game / 0.6;
	g.x += step(1.0, mod(floor(g.y), 2.0)) * 0.5;
	vec2 tf = fract(g);
	float tt = ph(floor(g) + 11.0);
	vec3 stone = mix(vec3(0.15, 0.143, 0.13), vec3(0.215, 0.205, 0.19), tt) * (0.92 + 0.14 * n2);
	stone *= 1.0 - 0.12 * smoothstep(0.6, 0.85, rn(game * 0.08 + 5.3));
	float te = min(min(tf.x, 1.0 - tf.x), min(tf.y, 1.0 - tf.y)) * 0.6;
	float tj = (1.0 - smoothstep(0.012, 0.012 + fw, te)) * (1.0 - smoothstep(0.05, 0.25, fw));
	stone *= 1.0 - 0.35 * tj;
	vec3 pave = mix(concrete, stone, smoothstep(0.0, 1.0, mf / max(m, 0.001)) * (1.0 - step(0.5, pv.b)));
	if (pv.b > 0.5) { // xi măng trong xóm: sáng hơn, vệt láng tay, mép tường ẩm rêu
		pave = mix(vec3(0.215, 0.208, 0.192), vec3(0.285, 0.276, 0.255), n2 * 0.6 + ph(floor(game / 5.0)) * 0.4);
		pave = mix(pave, vec3(0.135, 0.135, 0.115), smoothstep(0.60, 0.80, rn(game * 0.09 + 7.7)) * 0.5);
		pave = mix(pave, vec3(0.17, 0.17, 0.16), smoothstep(0.25, 0.6, slope) * 0.7); // taluy trát xi măng sẫm
	}
	col = mix(col, pave, m);
	rough = mix(rough, 0.82, m);
	if (m > 0.5) surf = vec3(12.0, 3.0, 1.0);
	return m;
}

// Trả về độ phủ mặt đường 0..1; trộn màu/độ nhám đường vào col/roughness. shoulder_k: 1 = tô lề sẫm ngoài mép.

// force: 1 = tô kín (dải lối đi bộ: mép lấy theo hình dải, sắc nét hơn ảnh 1 m).
// skip_paths: 1 = bỏ lối đi/gạch lát/bậc thang (mặt đất: các loại này đã có dải riêng vẽ mép sắc).
// force_kind >= 0: dải lối đi bộ tự mang loại mặt của nó (không lấy loại từ ảnh, tránh mảnh nhựa/vạch trắng lạc);
// trả về -1 nếu chỗ đó là lòng đường xe chạy (dải đường xe phủ rồi, dải lối đi bỏ).
float road_paint(vec2 game, inout vec3 col, inout float roughness, float shoulder_k, float force, float skip_paths, float force_kind, inout vec3 surf) {
	float on_road = 0.0;
	// Lấy mẫu và đạo hàm NGOÀI mọi nhánh if: trong nhánh không đồng nhất, GPU chọn sai mức mipmap
	// (mép đường thành bậc thang 4–8 m — lỗi "zíc zắc" ở bản trước).
	vec2 ruv = vec2((game.x - road_rect.x) / road_rect.z, (road_rect.y - game.y) / road_rect.w);
	vec4 rt = textureLod(road_tex, ruv, 0.0);
	vec3 sv = textureLod(side_tex, ruv, 0.0).rgb;
	// Ảnh khoảng cách: xa đường thì thôi; chỉ sát mép mới cần nội suy bậc ba (8 lần lấy mẫu) cho mép cong mượt.
	vec3 m0 = (vec3(rt.r, sv.b, sv.r) - 0.5) * 2.0 * road_range;
	if (force < 0.5 && min(m0.x, m0.y) > 2.9 && m0.z > 1.5) return 0.0;
	vec3 e0 = abs(m0);
	if (min(e0.x, min(e0.y, e0.z)) < 1.4) {
		rt = smooth_tex(road_tex, ruv);
		sv = smooth_tex(side_tex, ruv).rgb;
	}
	rt.b = textureLod(road_tex, ruv, 0.0).b; // pha vạch đứt nhảy vòng 1 -> 0, không làm mượt
	float d = (rt.r - 0.5) * 2.0 * road_range; // m, âm = trong lòng đường
	vec2 rnoise = vec2(rn(game * 0.07), rn(game * 0.5));
	int code = int(textureLod(road_class, ruv, 0.0).a * 255.0 + 0.5);
	int kind = code / 32;
	bool sett = kind == 6; // phố trong khu Xanh: đá cục xám, không vạch kẻ (ảnh vệ tinh, ảnh flycam)
	bool lane = kind == 7; // ngõ trong tổ dân phố: bê tông đổ tại chỗ, không vạch kẻ (ảnh vệ tinh: xám sáng)
	if (sett || lane) kind = 1;
	bool two_way = code % 32 > 18; // hai chiều: vạch tim vàng; một chiều: vạch chia làn trắng
	// Mặt đất và dải đường xe: dùng khoảng cách tới riêng đường xe chạy (B), lối đi bộ đã có dải của nó.
	if (side_on > 0.5 && skip_paths > 0.5) {
		d = (sv.b - 0.5) * 2.0 * road_range;
		if (kind == 2 || kind == 5) kind = 1;
	}
	float aa = max(fwidth(d) * 0.75, 0.03);
	float sd = (sv.r - 0.5) * 2.0 * road_range;
	float mk = side_on > 0.5 ? smoothstep(0.2, 0.8, sv.g) : 1.0; // 0 trong nút giao: không vẽ vạch
	float saa = max(fwidth(sd) * 0.5, 0.01);
	float speck = rn(game * 1.9);
	float patch = rn(game * 0.045);
	vec2 tile = fract(game / 0.4);
	vec2 tcell = floor(game / 0.4);
	if (road_rect.z > 0.0) {
		if (ruv.x > 0.0 && ruv.x < 1.0 && ruv.y > 0.0 && ruv.y < 1.0) {
			bool path_like = kind == 2 || kind == 4 || kind == 5;
			if (force > 0.5 && force_kind >= 0.0) {
				if (!path_like && d < -0.2) return -1.0;
				kind = int(force_kind + 0.5);
				path_like = true;
			}
			if (skip_paths > 0.5 && path_like && side_on < 0.5) d = 2.0;
			if (force > 0.5) d = min(d, -0.5);
			if (d < 1.5) {
				on_road = 1.0 - smoothstep(-aa, aa, d);
				vec3 rc = vec3(0.055, 0.058, 0.064); // nhựa đường trục
				float rr = 0.78;
				// Đường trục và đường phố cùng một màu nhựa: chỗ hai loại gặp nhau ở ngã rẽ không lộ ranh răng cưa.
				if (kind == 2) { rc = vec3(0.34, 0.32, 0.29); rr = 0.85; } // đường bê tông/lối đi
				else if (kind == 3) { rc = vec3(0.26, 0.19, 0.12); rr = 0.95; } // đất, sỏi
				else if (kind == 4) { rc = vec3(0.30, 0.24, 0.20); rr = 0.85; } // lát gạch/đá
				else if (kind == 5) { rc = vec3(0.40, 0.38, 0.35); rr = 0.85; } // bậc thang
				// Vết loang, mảng vá (họa tiết).
				float wear = rnoise.x * 0.6 + rnoise.y * 0.4;
				rc *= 0.88 + 0.22 * wear;
				if (kind == 4) { // ô gạch 0,4 m
					vec2 g = fract(game / 0.4);
					rc *= 0.85 + 0.15 * step(0.08, min(min(g.x, g.y), min(1.0 - g.x, 1.0 - g.y)));
				}
				if (kind <= 1) {
					rc *= mix(0.84, 1.0, smoothstep(0.1, 0.9, -d)); // mép đường sẫm
					rc *= 0.94 + 0.12 * speck; // hạt đá trong nhựa
					rc *= mix(1.0, 0.9, step(0.66, patch)); // mảng vá
					// Vệt bánh xe sẫm (họa tiết) cách mép ~1 m và ~2,3 m.
					float e = -d;
					float track = exp(-pow((e - 1.0) / 0.35, 2.0)) + exp(-pow((e - 2.3) / 0.35, 2.0));
					rc *= 1.0 - 0.07 * track;
					if (sett) {
						rc = mix(vec3(0.165, 0.166, 0.164), vec3(0.245, 0.243, 0.236), ph(floor(game / 0.25)) * 0.45 + wear * 0.55);
						rc *= mix(0.72, 1.0, smoothstep(0.02, 0.30, -d)); // rãnh thoát nước sát bó vỉa
						rc *= 1.0 - 0.05 * track;
						mk = 0.0;
					}
					if (lane) {
						rc = mix(vec3(0.27, 0.265, 0.25), vec3(0.375, 0.365, 0.34), wear * 0.7 + ph(floor(game / 3.0)) * 0.3);
						rc *= mix(0.62, 1.0, smoothstep(0.0, 0.32, -d)); // rãnh thoát nước, rêu bám sát chân tường
						rc *= 1.0 - 0.06 * track;
						rc = mix(rc, vec3(0.20, 0.195, 0.185), smoothstep(0.70, 0.78, rn(game * 0.16 + 3.7)) * 0.55); // mảng vá xi măng sẫm
						rr = 0.86;
						mk = 0.0;
					}
				}
				if (kind <= 1) {
					float centre = abs((rt.g - 0.5) * 4.0);
					float dash = smoothstep(0.45, 0.55, rt.b);
					float paint_aa = max(fwidth(centre), 0.01);
					float mid_line = (1.0 - smoothstep(0.08 - paint_aa, 0.08 + paint_aa, centre)) * dash;
					// Vạch mép liền trắng 0,12 m cách mép 0,25 m (họa tiết, đường trục).
					float edge_line = smoothstep(0.25 - aa, 0.25 + aa, -d) * (1.0 - smoothstep(0.37 - aa, 0.37 + aa, -d));
					vec3 paint = vec3(0.78, 0.78, 0.74) * (0.85 + 0.15 * speck);
					rc = mix(rc, paint, edge_line * (kind == 0 ? 0.9 : 0.0) * mk);
					vec3 mid_paint = two_way ? vec3(0.80, 0.49, 0.03) * (0.85 + 0.15 * speck) : paint;
					rc = mix(rc, mid_paint, mid_line * 0.9 * mk);
				}
				// Lề đất/vỉa sẫm ngay ngoài mép đường (không áp khi có vỉa hè).
				float shoulder = smoothstep(0.0, 0.3, d) * (1.0 - smoothstep(0.6, 1.4, d));
				col *= 1.0 - 0.25 * shoulder * shoulder_k * (side_on > 0.5 ? step(0.0, sd) : 1.0);
				col = mix(col, rc, on_road);
				roughness = mix(roughness, rr, on_road);
				if (on_road > 0.5) {
					if (sett) surf = vec3(6.0, 1.5, 1.0);
					else if (lane) surf = vec3(12.0, 3.0, 1.0);
					else if (kind <= 1) surf = vec3(5.0, 3.0, 1.3);
					else if (kind == 3) surf = vec3(4.0, 3.0, 1.0);
					else if (kind == 4) surf = vec3(6.0, 2.4, 1.0);
					else surf = vec3(12.0, 2.5, 1.0);
				}
			}
			// Vỉa hè phẳng: gạch lát 0,4 m hai màu + bó vỉa sáng 0,25 m sát mép đường. Phẳng cùng mặt đường
			// (không còn khối nổi), mép ngoài là mép dải vỉa hè.
			if (side_on > 0.5 && sd < 0.5) {
				float on_side = (1.0 - smoothstep(-saa, saa, sd)) * (1.0 - on_road);
				float joint = step(0.06, min(min(tile.x, tile.y), min(1.0 - tile.x, 1.0 - tile.y)));
				float alt = mod(floor(tcell.x * 0.5) + floor(tcell.y * 0.5), 2.0);
				vec3 sc = mix(vec3(0.255, 0.24, 0.22), vec3(0.195, 0.184, 0.172), alt * 0.6 + rnoise.y * 0.25);
				sc *= mix(0.8, 1.0, joint) * (0.88 + 0.2 * rnoise.x);
				// Bó vỉa: khe tối sát mặt đường (giả bóng bậc), đá bó sáng, mép ngoài viền đá sẫm.
				float curb = 1.0 - smoothstep(0.26, 0.3, d);
				sc = mix(sc, vec3(0.50, 0.50, 0.48) * (0.92 + 0.1 * speck), curb);
				sc *= mix(0.45, 1.0, smoothstep(0.0, 0.07, d));
				sc = mix(sc, vec3(0.36, 0.35, 0.33), smoothstep(-0.14, -0.1, sd) * 0.25);
				col = mix(col, sc, on_side);
				roughness = mix(roughness, 0.85, on_side);
				if (on_side > 0.5) surf = d < 0.3 ? vec3(12.0, 2.0, 0.8) : vec3(6.0, 2.4, 1.0);
				on_road = max(on_road, on_side);
			}
		}
	}
	return on_road;
}
