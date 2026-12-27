shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd)
// Bê tông cũ của hố pháo, hào, hầm: vữa sáng bong từng mảng trên nền đen ố, vệt nước chảy từ mép trên, chân tường rêu.
// COLOR (sRGB) là sắc nền; họa tiết theo tọa độ thế giới nên liền mạch giữa các khối.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pbr.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float grime = 1.0;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 a = abs(wnrm);
	bool top = a.y > a.x && a.y > a.z;
	vec2 q = top ? wpos.xz : (a.x > a.z ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y));
	vec2 uv = q / 2.4;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec4 c = pbr_col(uv, dx, dy, L_CONCRETE);
	vec3 n = pbr_nrm(uv, dx, dy, L_CONCRETE);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float big = texture(noise_tex, q * 0.045).r;
	float mid = texture(noise_tex, q * 0.17 + 0.31).r;
	float small = texture(noise_tex, q * 0.62 + 0.7).r;
	float dark;
	if (top) {
		dark = smoothstep(0.50, 0.68, mid * 0.6 + small * 0.4) * 0.55 + smoothstep(0.55, 0.75, big) * 0.25;
	} else {
		float run = texture(noise_tex, vec2(q.x * 0.33, q.y * 0.022)).r; // vệt nước dọc
		float flake = mid * 0.5 + small * 0.35 + run * 0.35;
		dark = smoothstep(0.50, 0.585, flake + (big - 0.5) * 0.25);
		dark = max(dark * 0.92, smoothstep(0.54, 0.70, run) * 0.75);
	}
	dark *= grime;
	vec3 soot = base * vec3(0.235, 0.23, 0.215);
	vec3 col = mix(base * (0.86 + 0.28 * small), soot, dark);
	float moss = smoothstep(0.52, 0.72, texture(noise_tex, q * 0.09 + 0.5).r) * (top ? 0.15 : 0.20) * grime;
	col = mix(col, vec3(0.085, 0.105, 0.045), moss);
	ALBEDO = col * mix(vec3(1.0), c.rgb, 0.75);
	ROUGHNESS = clamp(0.92 + (c.a - 0.6) * 0.2 - dark * 0.08, 0.3, 1.0);
	AO = n.z;
	SPECULAR = 0.3;
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, n.xy + vec2(0.0, dark * 0.05));
}
