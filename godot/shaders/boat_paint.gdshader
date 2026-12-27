shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd)
// Vỏ và ván thuyền: màu theo COLOR (sRGB), thớ ảnh chiếu theo tọa độ RIÊNG của thuyền nên thuyền chạy mà vân không trôi.
// Gốc y = 0 là mực nước: sát nước sẫm, ngả rêu, có vệt muối; `plank` vẽ khe ván.
render_mode cull_back, diffuse_burley;
#include "res://shaders/pbr.gdshaderinc"
uniform float layer = 8.0;
uniform float metres = 2.0;
uniform float strength = 0.4;
uniform float rough = 0.5;
uniform float plank = 0.0; // bề rộng ván (m), 0 = không có khe
uniform float stain = 1.0; // vệt ố ở mớn nước
varying vec3 lpos;
varying vec3 lnrm;
void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}
void fragment() {
	vec3 a = abs(lnrm);
	vec3 q = lpos / metres;
	vec3 dpx = dFdx(q);
	vec3 dpy = dFdy(q);
	vec2 uv = q.xz;
	vec2 dx = dpx.xz;
	vec2 dy = dpy.xz;
	float across = lpos.z;
	if (a.x > a.y && a.x > a.z) { uv = vec2(q.z, -q.y); dx = vec2(dpx.z, -dpx.y); dy = vec2(dpy.z, -dpy.y); across = lpos.y; }
	else if (a.z > a.y) { uv = vec2(q.x, -q.y); dx = vec2(dpx.x, -dpx.y); dy = vec2(dpy.x, -dpy.y); across = lpos.y; }
	vec4 c = pbr_col(uv, dx, dy, layer);
	vec3 n = pbr_nrm(uv, dx, dy, layer);
	vec3 col = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), c.rgb, strength);
	float seam = 1.0;
	if (plank > 0.0) {
		float k = across / plank;
		float w = fwidth(k);
		float cell = floor(k);
		float tone = fract(sin(cell * 78.233) * 43758.5453);
		float line = smoothstep(0.03, 0.03 + max(w, 0.05), min(fract(k), 1.0 - fract(k)));
		seam = mix(1.0, mix(0.45, 1.0, line) * (0.90 + 0.16 * tone), clamp(1.4 - w * 2.0, 0.0, 1.0));
		col *= seam;
	}
	float up = lpos.y + (c.a - 0.6) * 0.5;
	float low = (1.0 - smoothstep(0.05, 0.42, up)) * step(a.y, 0.7) * stain;
	col = mix(col, vec3(0.045, 0.052, 0.030), low * 0.72);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough + (c.a - 0.6) * 0.3 * strength, 0.28, low), 0.05, 1.0);
	AO = mix(1.0, n.z, strength);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, n.xy * strength);
}
