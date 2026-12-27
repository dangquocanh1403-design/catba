shader_type spatial;
// Vạch sơn (vạch qua đường, ô chéo vàng, vạch tim): chỉ là hình vẽ nằm trên mặt đường, không có khối va chạm.
// Đỉnh được kéo rất nhẹ về phía camera theo đúng tia nhìn nên vạch dán sát mặt đường mà không nhấp nháy khi nhìn xa.
render_mode cull_disabled, shadows_disabled, diffuse_burley;

void vertex() {
	vec3 to_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	VERTEX += to_cam * 0.004;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.75;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
