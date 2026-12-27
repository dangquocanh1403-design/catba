shader_type spatial;
// Xe đỗ trang trí. COLOR.a = 1: phần sơn thân xe (màu lấy từ INSTANCE_CUSTOM.rgb), 0: giữ COLOR.rgb
// (kính, lốp, đèn). COLOR.rgb cũng là màu sRGB nên đổi sang tuyến tính.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float night = 0.0;
varying vec3 paint;
varying float paint_mask;
varying vec3 base;
void vertex() {
	paint = INSTANCE_CUSTOM.rgb;
	paint_mask = COLOR.a;
	base = COLOR.rgb;
}
void fragment() {
	vec3 b = pow(base, vec3(2.2));
	vec3 p = pow(paint, vec3(2.2));
	ALBEDO = mix(b, p, paint_mask);
	// Kính (rất tối, xanh): bóng; thân xe: sơn bóng vừa.
	float glass = step(base.b, 0.32) * step(0.12, base.b) * (1.0 - paint_mask);
	ROUGHNESS = mix(mix(0.8, 0.28, paint_mask), 0.08, glass);
	METALLIC = 0.15 * paint_mask;
	// Đèn hậu đỏ hơi sáng ban đêm (xe đỗ không bật đèn pha).
	float tail = step(0.7, base.r) * step(base.g, 0.2) * (1.0 - paint_mask);
	EMISSION = vec3(0.9, 0.05, 0.02) * tail * night * 0.6;
}
