shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Tường nhà. COLOR.rgb = màu tường, COLOR.a = chiều cao nhà / 64. UV = (mét dọc tường, mét tính từ nền).
// UV2.x = vai trò * 4 + kiểu cửa sổ, UV2.y = số ngẫu nhiên ổn định theo id (scripts/buildings.gd).
// Nhà phố Xanh (vai trò 6): kiểu cửa sổ = kiểu tầng trệt, UV2.y = số riêng của từng căn 7,5 m.
// Toàn bộ cửa sổ, ban công, cửa hàng, lưới công trình là HỌA TIẾT vẽ lên tường, không phải dữ liệu.
// Tầng cao 3,1 m giống cách bản web quy đổi số tầng → chiều cao; ô cửa cách nhau 3,4 m.
render_mode cull_back, diffuse_burley;

uniform float night = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"

varying float wall_height;
varying flat int role;
varying flat int wstyle;
varying float rnd;

void vertex() {
	wall_height = COLOR.a * 64.0;
	int code = int(floor(UV2.x + 0.5));
	role = code < 0 ? -1 : code / 4;
	wstyle = code < 0 ? 0 : code % 4;
	rnd = UV2.y;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float box(vec2 p, vec2 lo, vec2 hi) {
	return step(lo.x, p.x) * step(p.x, hi.x) * step(lo.y, p.y) * step(p.y, hi.y);
}

// Khung chữ nhật bo góc: âm ở trong, dương ở ngoài (m).
float rbox(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

// Nhà phố Xanh Island theo ảnh thực tế (cafef.vn, sungroupcatba.vn). Một căn rộng 7,5 m: UV.x chạy 0..7,5.
// wstyle = kiểu tầng trệt: 0 đá xám, 1 gạch đỏ có vòm cuốn khung xanh, 2 vàng đất, 3 hồng (dãy ven biển, ô tầng hai nhiều màu).
// rnd = số riêng của từng căn, cùng số mà scripts/buildings.gd dùng để đặt ban công và mái hiên khớp cửa.
void shophouse(vec2 w, vec3 body, float aa, float grime, out vec3 col, out float rough, out vec3 emit, out bool brick) {
	const vec3 WHITE = vec3(0.74, 0.73, 0.70);
	float fi = floor(w.y / 3.1);
	float y = w.y - fi * 3.1;
	float cx = w.x - 3.75;
	int kind = int(rnd * 3.0); // 0: ba cửa hẹp, 1: hai cửa bo góc, 2: một ô rộng có hiên
	float sub = fract(rnd * 3.0);
	vec3 frame = wstyle == 1 || wstyle == 2 ? vec3(0.020, 0.075, 0.055) : vec3(0.050, 0.038, 0.030);
	col = body;
	rough = 0.85;
	emit = vec3(0.0);
	brick = false;
	float d;       // khoảng cách tới mép ô cửa
	float cell;    // số thứ tự ô cửa
	vec2 q;        // vị trí trong ô cửa
	float top;     // mép trên ô cửa
	float pitch;   // nhịp đố kính
	float transom; // thanh ngang
	if (fi < 0.5) {
		vec3 base_col = vec3(0.33, 0.32, 0.315);
		if (wstyle == 1) { base_col = vec3(0.46, 0.215, 0.155); brick = true; }
		else if (wstyle == 2) base_col = vec3(0.46, 0.255, 0.095);
		else if (wstyle == 3) base_col = vec3(0.66, 0.285, 0.225);
		else {
			// Đá xám ghép: mạch ngang 0,52 m, mạch đứng so le 1,04 m.
			float row = floor(w.y / 0.52);
			float jx = abs(fract(w.x / 1.04 + 0.5 * mod(row, 2.0)) - 0.5) * 1.04;
			float jy = abs(fract(w.y / 0.52) - 0.5) * 0.52;
			float joint = max(smoothstep(0.52 - 0.014 - aa, 0.52 - 0.007, jx), smoothstep(0.26 - 0.014 - aa, 0.26 - 0.007, jy));
			base_col *= 0.94 + 0.12 * hash12(vec2(floor(w.x / 1.04 + 0.5 * mod(row, 2.0)), row) + rnd * 13.0);
			base_col *= 1.0 - 0.32 * joint;
		}
		col = base_col * (0.92 + 0.14 * grime);
		if (wstyle == 1) {
			cell = floor(w.x / 2.5);
			q = vec2(w.x - (cell + 0.5) * 2.5, y);
			top = 2.62;
			d = q.y > 1.70 ? length(vec2(q.x, q.y - 1.70)) - 0.92 : abs(q.x) - 0.92;
			pitch = 0.92;
			transom = 1.70;
			col = mix(col * 1.16, col, smoothstep(0.17, 0.17 + aa, d)); // viền vòm gạch sáng hơn
		} else {
			cell = step(0.0, cx);
			q = vec2(abs(cx) - 1.80, y);
			top = 2.55;
			d = rbox(vec2(q.x, y - 1.20), vec2(1.45, 1.35), 0.02);
			pitch = 0.97;
			transom = 2.05;
			if (wstyle == 2) col = mix(col, vec3(0.035, 0.12, 0.085), step(abs(q.x), 1.45) * step(2.60, y) * step(y, 2.82)); // ô xanh trên cửa
		}
		col = mix(col, WHITE, smoothstep(2.86 - aa, 2.86, y) * (wstyle == 0 ? 0.55 : 1.0));
		col = mix(vec3(0.045, 0.047, 0.050), col, smoothstep(0.22, 0.22 + aa, w.y)); // chân tường đá đen
	} else {
		if (fi < 1.5 && wstyle == 3) {
			// Dãy ven biển: ô tường tầng hai mỗi căn một màu.
			vec3 pc = sub < 0.40 ? vec3(0.66, 0.46, 0.155) : (sub < 0.62 ? vec3(0.46, 0.43, 0.38) : (sub < 0.80 ? vec3(0.150, 0.092, 0.060) : vec3(0.56, 0.57, 0.58)));
			col = pc * (0.94 + 0.1 * grime);
		}
		if (kind == 0) {
			cell = clamp(floor((w.x - 0.60) / 2.1), 0.0, 2.0);
			q = vec2(w.x - 0.60 - (cell + 0.5) * 2.1, y);
			top = 2.60;
			d = rbox(vec2(q.x, y - 1.40), vec2(0.66, 1.20), 0.02);
			pitch = 0.66;
			transom = 1.95;
			// Ô ốp nâu giữa các cửa (nhiều căn trong ảnh).
			if (sub > 0.55 && wstyle != 3) col = mix(col, vec3(0.20, 0.095, 0.045), step(abs(cx), 2.95) * step(0.2, y) * step(y, 2.6));
		} else if (kind == 1) {
			cell = step(0.0, cx);
			q = vec2(abs(cx) - 1.72, y);
			top = 2.58;
			d = rbox(vec2(q.x, y - 1.36), vec2(1.12, 1.22), 0.38);
			pitch = 1.12;
			transom = 1.90;
		} else {
			cell = 0.0;
			q = vec2(cx, y);
			top = 2.60;
			d = rbox(vec2(cx, y - 1.33), vec2(2.70, 1.27), 0.02);
			pitch = 0.90;
			transom = 2.08;
		}
		// Viền cửa trắng, dày 16 cm.
		col = mix(WHITE, col, smoothstep(0.16, 0.16 + aa, d));
	}
	float inside = 1.0 - smoothstep(-aa, 0.0, d);
	if (inside > 0.0) {
		float mull = smoothstep(pitch * 0.5 - 0.035 - aa, pitch * 0.5 - 0.035, abs(fract(q.x / pitch) - 0.5) * pitch);
		mull = max(mull, 1.0 - smoothstep(0.03, 0.03 + aa, abs(y - transom)));
		mull = max(mull, smoothstep(-0.09 - aa, -0.09, d));
		float rr = hash12(vec2(cell + floor(q.x / pitch) * 0.0, fi) + rnd * 131.0);
		vec3 glass = mix(vec3(0.030, 0.042, 0.048), vec3(0.085, 0.105, 0.112), rr);
		glass *= mix(0.40, 1.0, smoothstep(0.0, 0.55, top - y)); // cửa lùi vào: mép trên bị che bóng
		float lit = fi < 0.5 ? step(0.25, rr) : step(0.62, rr);
		vec3 fill = mix(glass, frame, mull);
		col = mix(col, fill, inside);
		rough = mix(rough, mix(0.07, 0.55, mull), step(0.5, inside));
		emit = vec3(1.0, 0.74, 0.44) * lit * (1.0 - mull) * inside * night * (fi < 0.5 ? 0.95 : 0.7) * mix(0.55, 1.0, smoothstep(2.6, 0.6, y));
	}
}

void fragment() {
	vec2 w = UV;
	vec3 base = pow(COLOR.rgb, vec3(2.2)); // màu đỉnh là sRGB
	float grime = texture(noise_tex, w * vec2(0.05, 0.08)).r;
	float streak = texture(noise_tex, vec2(w.x * 0.35, w.y * 0.02)).r; // vệt mưa chảy dọc
	base *= 0.86 + 0.16 * grime;
	base *= 1.0 - 0.10 * smoothstep(0.55, 0.8, streak);
	base *= mix(0.78, 1.0, smoothstep(0.0, 0.7, w.y)); // chân tường sẫm hơn
	vec3 albedo = base;
	float rough = 0.85;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float floor_h = 3.1;
	float bay = 3.4;
	float fi = floor(w.y / floor_h);
	float fy = fract(w.y / floor_h);
	float bi = floor(w.x / bay);
	float bx = fract(w.x / bay);
	float r = hash12(vec2(bi, fi) + rnd * 131.0);
	float parapet = step(wall_height - 0.6, w.y);
	bool brick_base = false;
	if (role == 6) base *= 0.90;
	float fw = max(length(vec2(dFdx(w.x), dFdy(w.x))), length(vec2(dFdx(w.y), dFdy(w.y))));
	if (role == 4) {
		// Công trình đang xây: lưới xanh che giàn giáo (như ảnh/video thực tế khu Xanh Island).
		// Khung bê tông và sàn lộ mờ sau lưới, tấm lưới 1,8 x 6 m chùng xuống, vài tấm hở, dây giằng.
		vec2 sheet = floor(w / vec2(1.8, 6.2));
		vec2 sf = fract(w / vec2(1.8, 6.2));
		float sh = hash12(sheet + rnd * 41.0);
		float slab_k = step(fy, 0.10);
		float col_k = step(fract(w.x / 4.5), 0.09);
		vec3 behind = mix(vec3(0.05, 0.055, 0.06), vec3(0.42, 0.41, 0.39), max(slab_k, col_k));
		behind = mix(behind, vec3(0.30, 0.17, 0.11), step(0.55, hash12(vec2(floor(w.x / 4.5), fi) + rnd)) * step(fy, 0.75) * (1.0 - max(slab_k, col_k))); // tường gạch đang xây
		float fold = 0.5 + 0.5 * sin(sf.x * 18.85 + sin(w.y * 1.3 + sh * 6.0) * 0.8);
		vec3 net = mix(vec3(0.07, 0.24, 0.16), vec3(0.13, 0.34, 0.23), sh) * (0.78 + 0.30 * fold) * (0.8 + 0.35 * grime);
		net *= 0.86 + 0.14 * smoothstep(0.0, 0.06, min(sf.x, 1.0 - sf.x));
		float open = step(0.93, hash12(sheet + rnd * 17.0)) * step(0.12, sf.y);
		albedo = mix(mix(net, behind, 0.30), behind, open);
		float pole = max(step(fract(w.x / 1.8), 0.022), step(fract(w.y / 2.07), 0.02));
		albedo = mix(albedo, vec3(0.30, 0.29, 0.27), pole * 0.8);
		rough = 0.95;
	} else if (role == 5) {
		albedo = base * (0.75 + 0.3 * grime);
		rough = 0.97;
	} else if (role == 6 && w.y > 0.0) {
		if (parapet < 0.5) shophouse(w, base, clamp(fw, 0.004, 0.2), grime, albedo, rough, emit, brick_base);
	} else if (role >= 0 && wall_height > 2.3 && w.y > 0.0) {
		// Gờ sàn mỗi tầng và gờ mái.
		float slab = 1.0 - step(0.05, fy);
		albedo *= 1.0 - 0.14 * max(slab, parapet * 0.6);
		bool storefront = fi < 0.5 && (role == 1 || role == 2 || (role == 0 && rnd < 0.4 && wall_height > 5.0));
		if (storefront) {
			// Tầng trệt mở cửa hàng: kính hoặc cửa cuốn, viền tường giữa các gian.
			float open = box(vec2(bx, fy), vec2(0.06, 0.0), vec2(0.94, 0.78));
			if (open > 0.5) {
				if (r < 0.65) {
					vec3 glass = mix(vec3(0.12, 0.15, 0.16), vec3(0.22, 0.26, 0.27), hash12(vec2(bi, 7.0)));
					float mull = step(abs(fract(bx * 3.0) - 0.5), 0.02) + step(abs(fy - 0.62), 0.012);
					albedo = mix(glass, vec3(0.25), clamp(mull, 0.0, 1.0));
					rough = 0.07;
					metal = 0.0;
					emit = vec3(1.0, 0.75, 0.45) * (1.0 - clamp(mull, 0.0, 1.0)) * night * 0.9;
				} else {
					float rib = step(0.5, fract(w.y * 8.0));
					albedo = mix(vec3(0.58, 0.59, 0.60), vec3(0.50, 0.51, 0.52), rib);
					rough = 0.5;
					metal = 0.6;
				}
			}
			// Biển hiệu ngang phía trên cửa (họa tiết, không chữ).
			float sign_band = box(vec2(bx, fy), vec2(0.04, 0.82), vec2(0.96, 0.97));
			if (sign_band > 0.5) {
				vec3 sc = vec3(hash12(vec2(bi, 1.0)), hash12(vec2(bi, 2.0)), hash12(vec2(bi, 3.0)));
				albedo = mix(vec3(0.85, 0.82, 0.76), sc * 0.7 + 0.15, 0.7);
				emit += (sc * 0.8 + 0.2) * night * 1.6; // biển hiệu sáng màu
			}
		} else if (parapet < 0.5) {
			int ws = wstyle;
			if (ws == 0) {
				// Cửa sổ vuông, bậu cửa.
				// Cửa sổ kính lớn khung nhôm sẫm, viền tường nhô (kiểu nhà phố hiện đại).
				float win = box(vec2(bx, fy), vec2(0.12, 0.22), vec2(0.88, 0.86));
				float reveal = box(vec2(bx, fy), vec2(0.09, 0.19), vec2(0.91, 0.89));
				albedo = mix(albedo, albedo * 0.72, reveal);
				if (win > 0.5) {
					float frame = 1.0 - box(vec2(bx, fy), vec2(0.14, 0.24), vec2(0.86, 0.84));
					float cross_bar = step(abs(bx - 0.36), 0.01) + step(abs(fy - 0.36), 0.008);
					vec3 glass = mix(vec3(0.07, 0.10, 0.13), vec3(0.20, 0.27, 0.31), r);
					glass += vec3(0.10, 0.12, 0.13) * smoothstep(0.55, 0.95, fy); // phản chiếu trời
					albedo = mix(glass, vec3(0.16, 0.17, 0.18), clamp(max(frame, cross_bar), 0.0, 1.0));
					rough = mix(0.07, 0.6, frame);
					metal = 0.0;
					emit = vec3(1.0, 0.72, 0.42) * step(0.62, r) * night * (1.0 - frame) * 0.8;
				}
			} else if (ws == 1) {
				// Cửa đi ra ban công, lan can sắt, cửa chớp hai bên (kiểu nhà phố Việt Nam).
				float door = box(vec2(bx, fy), vec2(0.30, 0.06), vec2(0.70, 0.80));
				float shut_l = box(vec2(bx, fy), vec2(0.17, 0.06), vec2(0.29, 0.80));
				float shut_r = box(vec2(bx, fy), vec2(0.71, 0.06), vec2(0.83, 0.80));
				// Ốp gỗ/đá hai bên cửa (họa tiết nhà phố hiện đại).
				vec3 clad = mix(vec3(0.42, 0.28, 0.18), vec3(0.30, 0.31, 0.32), step(0.5, rnd));
				albedo = mix(albedo, clad * (0.9 + 0.15 * step(0.5, fract(w.y * 5.0))), max(shut_l, shut_r));
				if (door > 0.5) {
					vec3 glass = mix(vec3(0.10, 0.13, 0.15), vec3(0.20, 0.25, 0.27), r);
					albedo = glass;
					rough = 0.07;
					metal = 0.0;
					emit = vec3(1.0, 0.72, 0.42) * step(0.62, r) * night * 0.8;
				}
				// Lan can ban công (bóng sàn ban công + song sắt).
				float rail = box(vec2(bx, fy), vec2(0.10, 0.02), vec2(0.90, 0.36));
				if (rail > 0.5 && fi > 0.5) {
					// Lan can kính, tay vịn inox.
					float top = step(0.33, fy);
					albedo = mix(albedo, mix(albedo, vec3(0.55, 0.70, 0.74), 0.35), 1.0 - top);
					albedo = mix(albedo, vec3(0.75, 0.76, 0.77), step(abs(fy - 0.345), 0.012));
					rough = mix(rough, 0.25, 1.0 - top);
				}
				float ledge = box(vec2(bx, fy), vec2(0.08, 0.0), vec2(0.92, 0.025));
				albedo = mix(albedo, albedo * 0.6, ledge * step(0.5, fi));
			} else if (ws == 2) {
				// Dải kính ngang liên tục, đố kính mỗi 1,2 m.
				float band = step(0.30, fy) * step(fy, 0.82);
				if (band > 0.5) {
					float mull = step(fract(w.x / 1.2), 0.04) + step(abs(fy - 0.70), 0.01);
					vec3 glass = mix(vec3(0.06, 0.10, 0.13), vec3(0.12, 0.18, 0.22), hash12(vec2(floor(w.x / 1.2), fi) + rnd));
					albedo = mix(glass, vec3(0.80, 0.82, 0.83), clamp(mull, 0.0, 1.0));
					rough = 0.07;
					metal = 0.0;
					emit = vec3(1.0, 0.86, 0.62) * step(0.55, hash12(vec2(floor(w.x / 4.8), fi) + rnd)) * night * 0.7 * (1.0 - clamp(mull, 0.0, 1.0));
				}
			} else {
				// Khách sạn: cửa kính cao từ sàn, ban công lan can kính, vách ngăn giữa các phòng.
				float pier = 1.0 - box(vec2(bx, fy), vec2(0.08, 0.0), vec2(0.92, 1.0));
				float glassdoor = box(vec2(bx, fy), vec2(0.14, 0.08), vec2(0.86, 0.86));
				if (glassdoor > 0.5 && pier < 0.5) {
					vec3 glass = mix(vec3(0.06, 0.10, 0.13), vec3(0.13, 0.19, 0.23), r);
					float rail = step(fy, 0.40);
					albedo = mix(glass, mix(glass, vec3(0.55, 0.68, 0.72), 0.45), rail);
					rough = 0.07;
					metal = 0.0;
					emit = vec3(1.0, 0.74, 0.46) * step(0.55, r) * night * 0.8;
					float top_rail = step(abs(fy - 0.40), 0.012);
					albedo = mix(albedo, vec3(0.75), top_rail);
				}
				float balcony = box(vec2(bx, fy), vec2(0.08, 0.0), vec2(0.92, 0.05));
				albedo = mix(albedo, base * 1.05, balcony * step(0.5, fi));
			}
			// Mảng ốp đứng sẫm màu ở gian đầu (nhà phố hiện đại, ~40 % số nhà).
			if (role <= 1 && rnd > 0.6 && bi < 0.5 && bx < 0.55) {
				albedo = mix(vec3(0.20, 0.21, 0.22), vec3(0.40, 0.27, 0.17), step(0.8, rnd)) * (0.9 + 0.15 * grime);
				rough = 0.7;
			}
			// Máy lạnh treo tường (một số ô).
			if (role <= 1 && ws != 2 && hash12(vec2(bi, fi) + rnd * 17.0) > 0.78) {
				float ac = box(vec2(bx, fy), vec2(0.80, 0.44), vec2(0.97, 0.60));
				albedo = mix(albedo, vec3(0.90, 0.90, 0.88), ac);
			}
		}
		// Đèn neon viền mái cho hàng quán/khách sạn ban đêm (họa tiết kiểu phố biển).
		if ((role == 1 || role == 2) && rnd > 0.25) {
			float strip = step(wall_height - 0.62, w.y) * (1.0 - step(wall_height - 0.48, w.y));
			vec3 neon = rnd < 0.45 ? vec3(1.0, 0.25, 0.7) : (rnd < 0.65 ? vec3(0.2, 0.9, 1.0) : (rnd < 0.85 ? vec3(0.7, 0.35, 1.0) : vec3(0.3, 1.0, 0.5)));
			albedo = mix(albedo, neon * 0.6, strip);
			emit += neon * strip * night * 4.0;
		}
		// Khách sạn: dải màu trên đỉnh (vương miện).
		if (role == 2) {
			float crown = step(wall_height - 1.2, w.y);
			albedo = mix(albedo, base * 0.72, crown * (1.0 - parapet));
		}
	}
	// Chống răng cưa/gợn sóng ở xa: khi một ô cửa chỉ còn vài điểm ảnh, thay họa tiết bằng màu trung bình.
	float far_k = smoothstep(0.12, 0.45, fw) * step(0.0, float(role)) * step(2.3, wall_height) * ((role <= 3 || role == 6) ? 1.0 : 0.0);
	vec3 avg = mix(base, vec3(0.16, 0.20, 0.23), role == 2 ? 0.45 : 0.25);
	// Xa vừa: vẫn giữ dải cửa sổ theo tầng (tần số thấp, không gợn) để tường không trống trơn.
	float wrow = smoothstep(0.22, 0.32, fy) * (1.0 - smoothstep(0.78, 0.88, fy)) * (1.0 - smoothstep(0.7, 1.4, fw)) * step(fi, floor((wall_height - 0.6) / floor_h) - 0.5);
	avg = mix(mix(base, vec3(0.16, 0.20, 0.23), 0.12), vec3(0.17, 0.21, 0.25), wrow * 0.6);
	if (role == 6 && fi < 0.5) {
		// Nhà phố: ở xa vẫn giữ màu tầng trệt (đá xám, gạch đỏ, vàng đất, hồng).
		vec3 gc = wstyle == 1 ? vec3(0.46, 0.215, 0.155) : (wstyle == 2 ? vec3(0.46, 0.255, 0.095) : (wstyle == 3 ? vec3(0.66, 0.285, 0.225) : vec3(0.33, 0.32, 0.315)));
		avg = mix(gc, vec3(0.08, 0.09, 0.10), 0.5);
	}
	albedo = mix(albedo, mix(avg, base * 0.86, parapet), far_k);
	rough = mix(rough, 0.7, far_k);
	metal = mix(metal, 0.0, far_k);
	// Tường: vữa trát thật (màu, nhám, gợn). Kính: bóng, mỗi ô hơi lệch hướng nên phản chiếu trời khác nhau.
	float glass_k = 1.0 - smoothstep(0.1, 0.3, rough);
	bool stone_base = role != 6 && role >= 0 && w.y < 0.0;
	float wl = stone_base ? L_WALLSTONE : (brick_base ? L_BRICK : L_PLASTER);
	float wm = stone_base ? 2.2 : (brick_base ? 1.6 : 3.2);
	vec2 pu = vec2(w.x, -w.y) / wm + floor(rnd * 7.0) * 0.137;
	vec2 pdx = vec2(dFdx(w.x), -dFdx(w.y)) / wm;
	vec2 pdy = vec2(dFdy(w.x), -dFdy(w.y)) / wm;
	vec4 pc = pbr_col(pu, pdx, pdy, wl);
	vec3 pn = pbr_nrm(pu, pdx, pdy, wl);
	albedo *= mix(pc.rgb, vec3(1.0), glass_k);
	vec2 pane = vec2(hash12(vec2(bi, fi) + 3.1), hash12(vec2(fi, bi) + 9.7)) - 0.5;
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), pdx, pdy, mix(pn.xy * 0.9, pane * 0.05, glass_k));
	AO = mix(pn.z, 1.0, glass_k);
	SPECULAR = mix(0.35, 0.95, glass_k);
	ALBEDO = albedo;
	ROUGHNESS = mix(clamp(rough + (pc.a - 0.75) * 0.35, 0.3, 1.0), 0.06, glass_k);
	METALLIC = metal;
	EMISSION = emit;
}
