shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd)
// Mặt lát Vườn quốc gia Cát Bà: kind 0 = bê tông tấm có khe và vết ố; kind 1 = gạch con sâu xếp hình quạt (ảnh khách chụp bãi xe và sân nhà chính).
// COLOR (sRGB) là sắc chính, `alt` là sắc xen kẽ của các vòng quạt. Xa quá thì hoa văn tan dần về màu trung bình.
render_mode cull_back, diffuse_burley;
#include "res://shaders/pbr.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float kind = 0.0;
uniform float size = 1.0; // m: bán kính quạt, hoặc cạnh tấm bê tông
uniform float turn = 0.36; // rad: hướng khe so với trục đông tây
uniform float grid = 0.0; // 1: thêm khe thẳng giữa các viên gạch vuông (cạnh = size)
uniform float rings = 6.0; // số vòng trong một quạt
uniform vec3 alt : source_color = vec3(0.4);
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5453); }
void fragment() {
	vec2 g = wpos.xz;
	float s = sin(turn);
	float c0 = cos(turn);
	vec2 q = vec2(g.x * c0 - g.y * s, g.x * s + g.y * c0) / size;
	vec2 fw = fwidth(q);
	float px = max(fw.x, fw.y);
	float layer = kind > 0.5 ? L_PLASTER : L_CONCRETE;
	vec2 uv = g / 2.7;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec4 c = pbr_col(uv, dx, dy, layer);
	vec3 n = pbr_nrm(uv, dx, dy, layer);
	float big = texture(noise_tex, g * 0.021).r;
	float mid = texture(noise_tex, g * 0.13 + 0.37).r;
	float small = texture(noise_tex, g * 0.71).r;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float gap;
	if (kind > 0.5) {
		vec2 at = vec2(0.0);
		for (int k = 1; k >= -1; k--) {
			float row = floor(q.y) + float(k);
			float odd = mod(row, 2.0);
			vec2 cen = vec2(round((q.x - odd) * 0.5) * 2.0 + odd, row);
			at = q - cen;
			if (dot(at, at) < 1.0) { at = vec2(length(at), atan(at.y, at.x)); base *= 0.94 + 0.12 * hash(cen); break; }
		}
		float r = at.x * rings;
		float ring = floor(r);
		float count = max(4.0, ring * 6.0 + 4.0);
		float a = (at.y / 6.2832 + 0.5) * count + 0.5 * mod(ring, 2.0);
		float fade = clamp(1.6 - px * 11.0, 0.0, 1.0);
		vec3 two = mix(base, alt, step(0.5, fract(ring * 0.5 + 0.25)));
		two *= 0.86 + 0.28 * hash(vec2(ring, floor(a)) + 0.5);
		base = mix((base + alt) * 0.5, two, fade);
		vec2 e = vec2(abs(fract(r) - 0.5), abs(fract(a) - 0.5)) * 2.0;
		gap = max(smoothstep(0.80, 0.97, e.x), smoothstep(0.84, 0.98, e.y)) * clamp(1.4 - px * 17.0, 0.0, 1.0);
		vec2 j = abs(fract(q + 0.5) - 0.5) * 2.0;
		float jw = max(0.055, px * 1.1);
		gap = max(gap * (1.0 - 0.15 * grid), grid * (1.0 - smoothstep(jw * 0.6, jw, min(j.x, j.y))) * clamp(1.5 - px * 6.0, 0.0, 1.0));
	} else {
		vec2 e = abs(fract(q) - 0.5) * 2.0;
		float w = max(0.010, px * 1.2);
		gap = max(smoothstep(1.0 - w * 2.0, 1.0 - w, e.x), smoothstep(1.0 - w * 2.0, 1.0 - w, e.y)) * clamp(1.0 - px * 14.0, 0.0, 1.0);
		base *= 0.90 + 0.20 * hash(floor(q));
		float crack = abs(texture(noise_tex, g * 0.19 + small * 0.012).r - 0.5);
		gap = max(gap, (1.0 - smoothstep(0.0, 0.006, crack)) * smoothstep(0.56, 0.66, big) * 0.7);
	}
	float stain = smoothstep(0.46, 0.70, mid * 0.6 + big * 0.4);
	base *= 1.0 - 0.34 * stain;
	base = mix(base, vec3(0.060, 0.075, 0.034), smoothstep(0.60, 0.78, big * 0.55 + small * 0.45) * 0.45); // rêu, đất vương
	base = mix(base, base * vec3(0.30, 0.29, 0.26), gap);
	ALBEDO = base * mix(vec3(1.0), c.rgb, 0.8);
	ROUGHNESS = clamp(0.90 + (c.a - 0.6) * 0.3, 0.4, 1.0);
	SPECULAR = 0.35;
	AO = n.z * (1.0 - gap * 0.4);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, n.xy * 0.9);
}
