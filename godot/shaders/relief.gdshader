shader_type spatial;
// Phần nổi đặc trên mặt tiền (họa tiết): gờ hắt, trụ, gờ phào, mái hắt. Không khoét lỗ nên nhẹ hơn balcony.gdshader.
// INSTANCE_CUSTOM.rgb = màu (sRGB). UV2.x = 0.4: mặt trên mái hắt, vẽ hàng ngói theo UV (m).
render_mode cull_disabled, diffuse_burley;
varying flat vec3 tint;
void vertex() { tint = INSTANCE_CUSTOM.rgb; }
void fragment() {
	vec3 col = pow(tint, vec3(2.2)) * 1.02;
	if (UV2.x > 0.2) {
		float roll = 0.5 + 0.5 * cos(UV.x / 0.22 * 6.28318);
		float k = 1.0 - smoothstep(0.05, 0.12, fwidth(UV.x));
		col *= mix(0.86, 0.66 + 0.40 * roll, k) * mix(1.0, 0.82 + 0.18 * step(0.16, fract(UV.y / 0.32)), k);
	}
	ALBEDO = col;
	ROUGHNESS = 0.7;
}
