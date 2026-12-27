shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd)
// Vách, trần, nhũ đá trong động Trung Trang: đá vôi xám, màng nhũ trắng ngà và vàng cam chảy dọc, chỗ ướt bóng.
// Không nhận ánh sáng nền của trời (trong hang tối); chỉ đèn hang chiếu, gần cửa hang sáng dần theo COLOR.a và `day`.
// COLOR.r = độ nhũ (0 đá xám, 1 nhũ sáng), COLOR.g = độ ướt, COLOR.b = độ cam, COLOR.a = gần cửa hang.
render_mode cull_back, diffuse_burley, ambient_light_disabled;
#include "res://shaders/pbr.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float day = 0.8;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
// Màu + pháp tuyến ảnh chụp theo ba mặt chiếu, trộn mềm nên không thấy đường gãy giữa các hướng.
void three(vec3 p, vec3 w, float size, float layer, out vec4 c, out vec2 n) {
	c = vec4(0.0);
	n = vec2(0.0);
	vec2 qx = vec2(p.z, -p.y) / size;
	vec2 qy = p.xz / size;
	vec2 qz = vec2(p.x, -p.y) / size;
	vec2 dxx = dFdx(qx), dxy = dFdy(qx), dyx = dFdx(qy), dyy = dFdy(qy), dzx = dFdx(qz), dzy = dFdy(qz);
	if (w.x > 0.02) { c += pbr_col(qx, dxx, dxy, layer) * w.x; n += pbr_nrm(qx, dxx, dxy, layer).xy * w.x; }
	if (w.y > 0.02) { c += pbr_col(qy, dyx, dyy, layer) * w.y; n += pbr_nrm(qy, dyx, dyy, layer).xy * w.y; }
	if (w.z > 0.02) { c += pbr_col(qz, dzx, dzy, layer) * w.z; n += pbr_nrm(qz, dzx, dzy, layer).xy * w.z; }
}
void fragment() {
	vec3 w = pow(abs(wnrm), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 c;
	vec2 n;
	three(wpos, w, 3.4, L_ROCK, c, n);
	float around = dot(wpos.xz, vec2(0.62, 0.78));
	float side = 1.0 - w.y;
	float run = texture(noise_tex, vec2(around * 0.19, wpos.y * 0.022)).r;
	float flute = texture(noise_tex, vec2(around * 0.71, wpos.y * 0.045)).r;
	float big = texture(noise_tex, wpos.xz * 0.031 + wpos.y * 0.017).r;
	float mid = texture(noise_tex, wpos.xz * 0.11 + wpos.y * 0.09).r;
	flute = mix(mid, flute, side);
	float ground = smoothstep(0.72, 0.9, wnrm.y);
	vec3 grey = mix(vec3(0.20, 0.195, 0.185), vec3(0.44, 0.425, 0.39), mid);
	vec3 flow = mix(vec3(0.50, 0.455, 0.37), vec3(0.76, 0.72, 0.62), flute);
	flow = mix(flow, vec3(0.60, 0.36, 0.16), clamp(smoothstep(0.52, 0.70, run) * (0.25 + COLOR.b * 0.8), 0.0, 0.85));
	float milk = clamp(COLOR.r + (big - 0.5) * 1.2 + (run - 0.5) * 0.8, 0.0, 1.0) * (1.0 - ground * 0.8);
	vec3 col = mix(grey, flow, milk);
	col *= 1.0 - 0.4 * smoothstep(0.60, 0.74, run * 0.55 + big * 0.45) * (1.0 - milk) * side; // vệt đen nước chảy
	col = mix(col, mix(vec3(0.21, 0.165, 0.12), vec3(0.36, 0.30, 0.23), mid), ground * 0.85); // nền đất sét lẫn đá
	col *= mix(vec3(1.0), c.rgb, mix(0.8, 0.45, milk));
	ALBEDO = col;
	float wet = clamp(COLOR.g + smoothstep(0.52, 0.66, big) * 0.45, 0.0, 1.0) * (1.0 - ground * 0.5);
	ROUGHNESS = mix(clamp(0.86 + (c.a - 0.6) * 0.3, 0.3, 1.0), 0.32, wet * 0.8);
	SPECULAR = 0.45;
	EMISSION = col * (0.03 + day * COLOR.a * COLOR.a * 0.55);
	vec2 q = vec2(around, -wpos.y);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dFdx(q), dFdy(q), n * mix(1.25, 0.6, milk) + vec2((flute - 0.5) * 1.3 * side, 0.0));
}
