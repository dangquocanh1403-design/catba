shader_type spatial;
// Ban công trên mặt tiền (họa tiết). INSTANCE_CUSTOM.rgb = màu (sRGB).
// UV2.x = 1: lan can, cắt khe theo UV.x (m); INSTANCE_CUSTOM.a = 0 song sắt đen, 0.5 song sắt xanh rêu, 1 con tiện trắng.
render_mode cull_disabled, diffuse_burley;
varying flat vec4 tint;
void vertex() { tint = INSTANCE_CUSTOM; }
void fragment() {
	vec3 col = pow(tint.rgb, vec3(2.2)) * 1.02;
	if (UV2.x > 0.7) {
		float fw = fwidth(UV.x);
		bool turned = tint.a > 0.75; // hàng con tiện: trụ dày, phình ở giữa
		float pitch = turned ? 0.26 : 0.13;
		float bar = turned ? 0.34 + 0.22 * sin(clamp((UV.y - 0.1) / 0.75, 0.0, 1.0) * 3.14159) : 0.22;
		float lim = pitch * 0.45;
		float far_k = smoothstep(lim * 0.5, lim, fw); // xa: song sắt hòa với tường phía sau thay vì mảng đen
		if (fw < lim && fract(UV.x / pitch) > bar && UV.y > (turned ? 0.12 : 0.05) && UV.y < (turned ? 0.86 : 0.92)) discard;
		vec3 iron = tint.a > 0.25 ? vec3(0.018, 0.085, 0.060) : vec3(0.045, 0.05, 0.055);
		col = turned ? col : mix(iron, col * 0.62, far_k);
	}
	ALBEDO = col;
	ROUGHNESS = 0.7;
}
