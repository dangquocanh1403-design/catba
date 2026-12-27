// Mặt lát trục trung tâm Xanh Island và lối dạo ven biển (data/xanh_axis.png, tools/xanh_axis.py; vẽ theo ảnh vệ tinh Esri).
// R = gạch nâu đỏ, G = gạch hồng, R+G = nền vàng cát, B = cỏ (B+R = bồn cây rậm), A = có lát (~0,5 = dải đá sẫm), còn lại đá xám.
uniform sampler2D axis_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 axis_rect = vec4(0.0); // mép tây, mép bắc (game), rộng, cao (m); z = 0 là tắt

float axis_paint(vec2 game, float fw, inout vec3 col, inout float rough, inout vec3 surf) {
	if (axis_rect.z <= 0.0) return 0.0;
	vec2 uv = vec2((game.x - axis_rect.x) / axis_rect.z, (axis_rect.y - game.y) / axis_rect.w);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return 0.0;
	vec4 m = textureLod(axis_tex, uv, max(0.0, log2(fw / 0.3)));
	if (m.a < 0.06) return 0.0;
	float e = clamp(fw * 1.6, 0.05, 0.5);
	vec3 w = smoothstep(vec3(0.5 - e), vec3(0.5 + e), m.rgb);
	float on = smoothstep(0.25 - min(e, 0.2), 0.25 + min(e, 0.2), m.a);
	float n1 = rn(game * 0.035);
	float n2 = rn(game * 0.23);
	float cell = ph(floor(game / 0.4));
	vec3 grey = mix(vec3(0.190, 0.190, 0.186), vec3(0.268, 0.266, 0.256), cell * 0.5 + n1 * 0.5);
	grey = mix(grey, vec3(0.095, 0.100, 0.102), smoothstep(0.86, 0.70, m.a)); // dải đá sẫm
	vec3 brick = mix(vec3(0.175, 0.085, 0.052), vec3(0.235, 0.120, 0.075), cell * 0.55 + n2 * 0.45);
	vec3 pink = mix(vec3(0.255, 0.150, 0.118), vec3(0.310, 0.190, 0.150), cell * 0.5 + n2 * 0.5);
	vec3 tan = mix(vec3(0.300, 0.225, 0.140), vec3(0.350, 0.265, 0.175), n2);
	vec3 lawn = mix(vec3(0.062, 0.115, 0.022), vec3(0.105, 0.170, 0.038), n1 * 0.5 + n2 * 0.5);
	vec3 soil = mix(vec3(0.030, 0.062, 0.018), vec3(0.075, 0.105, 0.030), n2);
	vec3 paved = mix(mix(grey, brick, w.r), mix(pink, tan, w.r), w.g);
	vec3 c = mix(paved, mix(lawn, soil, w.r), w.b);
	c *= 0.90 + 0.20 * n1;
	col = mix(col, c, on);
	rough = mix(rough, mix(0.74, 0.95, w.b), on);
	if (on > 0.5) {
		if (w.b > 0.5) surf = vec3(2.0, 2.0, 1.0); // L_GRASS
		else if (w.g > 0.5 && w.r > 0.5) surf = vec3(12.0, 2.6, 0.7); // L_CONCRETE
		else if (w.r > 0.5) surf = vec3(15.0, 1.5, 1.0); // L_BRICK
		else if (w.g > 0.5) surf = vec3(6.0, 1.6, 0.9); // L_PAVER
		else surf = vec3(7.0, 2.4, 1.0); // L_GRANITE
	}
	return on;
}
