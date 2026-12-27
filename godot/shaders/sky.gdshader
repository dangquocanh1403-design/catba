shader_type sky;
// Bầu trời: dải màu theo giờ (DayNight cập nhật), đĩa mặt trời từ đèn Sun, mây tích trôi chậm (minh họa).
render_mode use_half_res_pass;

uniform vec3 sky_top : source_color = vec3(0.22, 0.45, 0.78);
uniform vec3 sky_horizon : source_color = vec3(0.68, 0.80, 0.90);
uniform vec3 ground_color : source_color = vec3(0.10, 0.17, 0.20);
uniform float energy = 1.0;
uniform float night = 0.0;
uniform float cloud_cover = 0.48;
uniform vec2 cloud_offset = vec2(0.0); // trôi mây, DayNight cập nhật (không dùng TIME để bản đồ phản chiếu không phải tính lại mỗi khung hình)
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * texture(cloud_noise, p).r;
		p = p * 2.03 + vec2(0.17, 0.31);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(sky_horizon, sky_top, pow(smoothstep(0.0, 0.85, up), 0.7));
	col = mix(col, ground_color, smoothstep(0.0, -0.08, up));

	// Đĩa mặt trời + quầng.
	vec3 sun_dir = LIGHT0_DIRECTION;
	float sun_dot = max(dot(d, sun_dir), 0.0);
	vec3 sun_col = LIGHT0_COLOR * LIGHT0_ENERGY;
	if (LIGHT0_ENABLED) {
		col += sun_col * (pow(sun_dot, 900.0) * 18.0 + pow(sun_dot, 12.0) * 0.18 + pow(sun_dot, 3.0) * 0.06);
	}

	// Mây: chiếu hướng nhìn lên mặt phẳng trời.
	if (up > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 uv = d.xz / (up + 0.12) * 0.22 + cloud_offset;
		float n = fbm(uv);
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, n);
		c *= smoothstep(0.0, 0.12, up);
		float shade = fbm(uv + sun_dir.xz * 0.02);
		vec3 lit = mix(vec3(0.62, 0.66, 0.72), vec3(1.0), clamp(1.2 - shade * 1.1, 0.0, 1.0));
		lit = mix(lit, lit * sun_col * 0.7 + lit * 0.4, 0.5);
		lit = mix(lit, vec3(0.06, 0.08, 0.12), night);
		col = mix(col, lit, c * 0.92);
	} else if (up > 0.0) {
		col = mix(col, vec3(0.85), 0.25 * cloud_cover * smoothstep(0.0, 0.3, up));
	}

	// Sao ban đêm.
	if (night > 0.01 && up > 0.0) {
		vec2 sp = d.xz / (up + 0.3) * 180.0;
		float star = step(0.995, fract(sin(dot(floor(sp), vec2(12.9898, 78.233))) * 43758.5453));
		col += vec3(star) * night * 0.8 * smoothstep(0.05, 0.3, up);
	}
	COLOR = col * energy;
}
