shader_type spatial;
// Vết trên mặt sân: loang dầu, vệt bánh xe, vết nứt, mảng nhựa vá, rong rêu. Phủ mờ lên mặt có sẵn, không va chạm (scripts/port_details.gd).
// COLOR.r = độ sáng, COLOR.g = kiểu / 4, COLOR.b = lệch ngẫu nhiên, COLOR.a = độ đậm. UV chạy -1..1, UV2 = nửa dài, nửa rộng (m).
render_mode blend_mix, depth_draw_never, shadows_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 q = UV * 2.0 - 1.0; // UV lưu 0..1 cho gọn
	vec2 m = q * UV2;
	float kind = floor(COLOR.g * 4.0 + 0.5);
	vec2 off = vec2(COLOR.b * 7.3, COLOR.b * 3.1);
	float n = texture(noise_tex, m * 0.11 + off).r;
	float fine = texture(noise_tex, m * 0.55 + off.yx).r;
	float a = 0.0;
	vec3 tone = vec3(COLOR.r * COLOR.r);
	if (kind < 0.5 || kind > 3.5) { // loang
		a = smoothstep(1.0, 0.25, length(q) + (n - 0.5) * 1.5 + (fine - 0.5) * 0.4);
		if (kind > 3.5) { tone *= vec3(0.72, 0.95, 0.42); a *= 0.55 + 0.6 * fine; }
	} else if (kind < 1.5) { // vệt bánh xe
		float s = texture(noise_tex, vec2(m.x * 0.03, m.y * 1.7) + off).r;
		a = smoothstep(1.0, 0.45, abs(q.y)) * smoothstep(1.0, 0.6, abs(q.x)) * clamp(0.15 + 1.3 * s * (0.5 + n), 0.0, 1.0);
	} else if (kind < 2.5) { // nứt: đường gãy mảnh, một nhánh
		float w1 = (texture(noise_tex, vec2(m.x * 0.13, COLOR.b)).r - 0.5) * 2.2 + (texture(noise_tex, vec2(m.x * 0.9, COLOR.b + 0.4)).r - 0.5) * 0.25;
		float w2 = (texture(noise_tex, vec2(m.x * 0.17, COLOR.b + 0.7)).r - 0.5) * 2.6 + 0.35;
		float px = max(fwidth(m.y), 0.004);
		float l1 = smoothstep(0.012 + px, 0.0, abs(m.y - w1 * UV2.y * 0.6));
		float l2 = smoothstep(0.008 + px, 0.0, abs(m.y - w2 * UV2.y * 0.6)) * step(0.1, q.x);
		a = max(l1, l2 * 0.8) * smoothstep(1.0, 0.8, abs(q.x)) * clamp(0.02 / px, 0.25, 1.0);
	} else { // mảng vá, mép vuông có viền nhựa
		vec2 e = UV2 - abs(m) + (fine - 0.5) * 0.10;
		float d = min(e.x, e.y);
		a = smoothstep(0.0, 0.06, d) * (0.55 + 0.45 * smoothstep(0.22, 0.10, d) + 0.25 * (n - 0.5));
	}
	ALBEDO = tone;
	ROUGHNESS = 0.95;
	ALPHA = clamp(a, 0.0, 1.0) * COLOR.a * smoothstep(170.0, 90.0, length(VERTEX));
}
