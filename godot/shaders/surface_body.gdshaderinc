// Thân chung của surface.gdshader (thấy cả hai mặt: vải dù, mái hắt mỏng) và surface_one.gdshader (khối kín, bỏ mặt sau cho nhẹ).
uniform float layer = 8.0;
uniform float metres = 2.0;
uniform float strength = 1.0;
uniform float rough = 0.8;
uniform vec3 tint : source_color = vec3(1.0);
uniform float srgb = 1.0; // 1 = COLOR là màu sRGB
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	vec3 a = abs(wnrm);
	vec3 dpx = dFdx(wpos) / metres;
	vec3 dpy = dFdy(wpos) / metres;
	vec3 q = wpos / metres;
	vec2 uv = q.xz;
	vec2 dx = dpx.xz;
	vec2 dy = dpy.xz;
	if (a.x > a.y && a.x > a.z) { uv = vec2(q.z, -q.y); dx = vec2(dpx.z, -dpx.y); dy = vec2(dpy.z, -dpy.y); }
	else if (a.z > a.y) { uv = vec2(q.x, -q.y); dx = vec2(dpx.x, -dpx.y); dy = vec2(dpy.x, -dpy.y); }
	vec4 c = pbr_col(uv, dx, dy, layer);
	vec3 n = pbr_nrm(uv, dx, dy, layer);
	ALBEDO = tint * mix(COLOR.rgb, pow(COLOR.rgb, vec3(2.2)), srgb) * mix(vec3(1.0), c.rgb, strength);
	ROUGHNESS = clamp(rough + (c.a - 0.6) * 0.3 * strength, 0.05, 1.0);
	AO = mix(1.0, n.z, strength);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, n.xy * strength);
}
