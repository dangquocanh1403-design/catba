shader_type spatial;
// Biển quảng cáo TRANG TRÍ: hình vẽ chung chung (khối màu, hình tròn "sản phẩm", vạch chữ giả), không có
// nhãn hiệu thật. INSTANCE_CUSTOM.x chọn bảng màu và bố cục. Ban đêm tự sáng như biển có đèn rọi.
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform float night = 0.0;
varying float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
}

float box(vec2 uv, vec2 lo, vec2 hi) {
	vec2 a = step(lo, uv) * step(uv, hi);
	return a.x * a.y;
}

vec3 pal(float k) {
	// Bảng màu tươi kiểu biển quảng cáo ven biển.
	int i = int(mod(k, 8.0));
	if (i == 0) return vec3(0.95, 0.30, 0.45);
	if (i == 1) return vec3(0.10, 0.62, 0.85);
	if (i == 2) return vec3(1.00, 0.78, 0.15);
	if (i == 3) return vec3(0.15, 0.72, 0.52);
	if (i == 4) return vec3(0.98, 0.52, 0.18);
	if (i == 5) return vec3(0.55, 0.30, 0.85);
	if (i == 6) return vec3(0.95, 0.95, 0.92);
	return vec3(0.12, 0.16, 0.30);
}

void fragment() {
	vec2 uv = UV; // u: trái -> phải, v: trên -> dưới
	float s = floor(seed * 64.0);
	vec3 bg_a = pal(s);
	vec3 bg_b = pal(s + 3.0);
	vec3 accent = pal(s + 5.0);
	vec3 col = mix(bg_a, bg_b * 0.8, uv.y);
	bool flip = mod(s, 2.0) > 0.5;
	vec2 q = flip ? vec2(1.0 - uv.x, uv.y) : uv;
	// "Sản phẩm": đĩa tròn có viền và điểm sáng.
	vec2 c = vec2(0.74, 0.45);
	float r = length((q - c) * vec2(2.0, 1.0));
	col = mix(col, vec3(1.0), smoothstep(0.36, 0.34, r));
	col = mix(col, accent, smoothstep(0.31, 0.29, r));
	col = mix(col, vec3(1.0), smoothstep(0.08, 0.0, length((q - c - vec2(-0.05, -0.1)) * vec2(2.0, 1.0))) * 0.7);
	// Vạch chữ giả: tiêu đề đậm + hai dòng mảnh.
	col = mix(col, vec3(1.0), box(q, vec2(0.06, 0.18), vec2(0.5, 0.34)));
	col = mix(col, vec3(0.98, 0.98, 0.95) * 0.9, box(q, vec2(0.06, 0.44), vec2(0.42, 0.5)));
	col = mix(col, vec3(0.98, 0.98, 0.95) * 0.9, box(q, vec2(0.06, 0.55), vec2(0.34, 0.61)));
	// Dải chân biển + nút "gọi ngay" giả.
	float band = step(0.82, uv.y);
	col = mix(col, pal(s + 7.0), band);
	col = mix(col, accent, box(q, vec2(0.06, 0.86), vec2(0.3, 0.95)));
	// Viền khung trắng mảnh.
	float edge = 1.0 - box(uv, vec2(0.015, 0.03), vec2(0.985, 0.97));
	col = mix(col, vec3(0.92), edge);
	vec3 lin = pow(col, vec3(2.2));
	ALBEDO = lin;
	ROUGHNESS = 0.45;
	EMISSION = lin * night * 0.9;
}
