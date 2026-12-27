shader_type spatial;
// Vệt nước sau thuyền (dải theo đường đi, COLOR.a = độ đậm, UV.x ngang -1..1, UV.y mét dọc) và bọt mũi. Nhấp nhô cùng sóng dài của water.gdshader.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_disabled, shadows_disabled;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform float swell = 0.16;
uniform float night = 0.0;
varying vec2 w;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w = p.xz;
	float k = swell * (1.0 - smoothstep(120.0, 420.0, distance(p, CAMERA_POSITION_WORLD)));
	vec2 dirs[4] = { vec2(0.80, 0.60), vec2(0.28, 0.96), vec2(-0.55, 0.83), vec2(0.98, -0.20) };
	float lens[4] = { 23.0, 13.0, 8.5, 17.0 };
	float amps[4] = { 0.42, 0.24, 0.13, 0.21 };
	float y = 0.0;
	for (int i = 0; i < 4; i++) {
		float f = 6.28318 / lens[i];
		y += amps[i] * sin(dot(dirs[i], p.xz) * f + TIME * sqrt(9.8 * f) * 0.8);
	}
	VERTEX.y += y * k;
}
void fragment() {
	float n = texture(foam_noise, w * 0.09 + TIME * 0.010).r * 0.22 + texture(foam_noise, w * 0.37 - TIME * 0.022).r * 0.30 + texture(foam_noise, w * 1.25 + TIME * 0.05).r * 0.28 + texture(foam_noise, w.yx * 3.1 - TIME * 0.07).r * 0.20;
	n = clamp((n - 0.5) * 3.0 + 0.5, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); // dải lật mặt vẫn sáng như mặt nước
	float side = abs(UV.x);
	float churn = exp(-side * side * 9.0); // nước sủi giữa
	float arms = exp(-pow((side - 0.74 - (n - 0.5) * 0.10) / 0.10, 2.0)); // hai gờ sóng chữ V
	float soft = 1.0 - smoothstep(0.62, 0.98, side + (n - 0.5) * 0.30); // mép tan dần, không lộ cạnh dải
	float dense = COLOR.a * max(churn * 0.95, arms * 0.62);
	float foam = smoothstep(0.98 - dense, 1.36 - dense, n + 0.18); // bọt vỡ thành đốm khi loãng
	float veil = COLOR.a * (churn * 0.34 + arms * 0.10); // nước sáng lên vì lẫn bọt khí
	ALBEDO = mix(vec3(0.46, 0.74, 0.71), vec3(0.95, 0.97, 0.97), foam) * (1.0 - 0.8 * night);
	ROUGHNESS = 0.7;
	ALPHA = clamp(max(foam * 0.92, veil) * soft, 0.0, 0.92);
}
