shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Cột sáng hồng ở điểm đến: đậm sát đất, mờ dần lên cao và ở hai mép.
uniform vec3 tint : source_color = vec3(1.0, 0.28, 0.6);

void fragment() {
	float up = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0); // mặt bên của CylinderMesh chiếm nửa trên UV, 0 ở đỉnh
	float low = 1.0 - up;
	float side = pow(abs(dot(NORMAL, VIEW)), 1.3);
	ALBEDO = tint;
	ALPHA = side * (0.10 + 0.55 * low * low * low);
}
