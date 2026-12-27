shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Mặt đất Vườn quốc gia Cát Bà. Lưới phẳng dùng chung cho mọi khối, cao độ đọc từ ảnh height_tex (scripts/park_ground.gd) nên mỗi khối
// chỉ là một lệnh vẽ nhẹ; pháp tuyến đọc từ ảnh 1,5 m nên ở xa vẫn thấy gờ núi. cover = lá rụng, đất, cỏ, đá.
render_mode cull_back, diffuse_burley;
#include "res://shaders/pbr.gdshaderinc"
uniform sampler2D height_tex : filter_nearest, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D cover_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 origin; // góc tây bắc (x, z Godot)
uniform float cell = 1.5; // m: khoảng cách hai nút trong height_tex
uniform vec2 extent = vec2(1440.0, 1200.0);
varying vec3 wpos;
void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	ivec2 id = ivec2(round((p - origin) / cell));
	VERTEX.y = texelFetch(height_tex, id, 0).r + VERTEX.y * 9.0; // VERTEX.y = -1: diềm che khe giữa hai mức chi tiết
	wpos = vec3(p.x, VERTEX.y, p.y);
	vec2 uv = ((p - origin) / 1.5 + 0.5) / (extent / 1.5 + 1.0);
	vec2 n = textureLod(normal_tex, uv, 0.0).rg * 2.0 - 1.0;
	NORMAL = vec3(n.x, sqrt(max(1.0 - dot(n, n), 0.01)), n.y);
}
void fragment() {
	vec2 g = wpos.xz;
	vec2 at = ((g - origin) / 1.5 + 0.5) / (extent / 1.5 + 1.0);
	vec2 nn = texture(normal_tex, at).rg * 2.0 - 1.0;
	vec3 wn = vec3(nn.x, sqrt(max(1.0 - dot(nn, nn), 0.01)), nn.y);
	vec4 cover = texture(cover_tex, at);
	vec3 gn = abs(mat3(INV_VIEW_MATRIX) * normalize(cross(dFdy(VERTEX), dFdx(VERTEX)))); // hướng thật của mặt tam giác
	float far = distance(wpos, CAMERA_POSITION_WORLD);
	float big = texture(noise_tex, g * 0.0061).r;
	float mid = texture(noise_tex, g * 0.047).r;
	float fine = texture(noise_tex, g * 0.31).r;
	vec4 w = max(cover + (vec4(mid, big, 1.0 - mid, fine) - 0.5) * 0.45 * step(0.02, cover), 0.0);
	w = w * w;
	float steep = smoothstep(0.64, 0.48, min(wn.y, gn.y + 0.06)); // vách dốc quá 55 độ lộ đá
	w = mix(w, vec4(0.0, 0.0, 0.0, 1.0), steep);
	w /= max(w.r + w.g + w.b + w.a, 0.001);
	// Nền rừng: lá khô nâu lẫn rêu và cây con; nhìn từ xa là màu tán lá.
	vec3 litter = mix(vec3(0.125, 0.088, 0.048), vec3(0.235, 0.165, 0.088), mid);
	litter = mix(litter, vec3(0.050, 0.075, 0.020), smoothstep(0.50, 0.66, big * 0.6 + fine * 0.4));
	litter = mix(litter, vec3(0.042, 0.066, 0.017) * (0.7 + 0.6 * mid), smoothstep(70.0, 260.0, far));
	vec3 soil = mix(vec3(0.25, 0.19, 0.125), vec3(0.37, 0.30, 0.205), mid);
	vec3 grass = mix(vec3(0.050, 0.082, 0.018), vec3(0.128, 0.142, 0.045), smoothstep(0.32, 0.68, big * 0.6 + mid * 0.4));
	// Đá vôi: xám sáng, vệt nước sẫm chảy dọc, mặt trên phủ rêu.
	float along = dot(g, vec2(0.7071, -0.7071));
	float streak = texture(noise_tex, vec2(along * 0.11, wpos.y * 0.013)).r;
	vec3 rock = mix(vec3(0.105, 0.108, 0.108), vec3(0.42, 0.415, 0.395), smoothstep(0.36, 0.64, streak * 0.65 + fine * 0.4));
	rock = mix(rock, vec3(0.055, 0.075, 0.028), smoothstep(0.62, 0.95, wn.y) * smoothstep(0.42, 0.60, mid));
	vec3 col = litter * w.r + soil * w.g + grass * w.b + rock * w.a;
	float layer = L_FOREST;
	float metres = 2.6;
	vec2 q = g;
	if (w.a > max(w.r, max(w.g, w.b))) {
		layer = L_CLIFF;
		metres = 5.0;
		if (max(gn.x, gn.z) > gn.y * 0.95) q = gn.x > gn.z ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y);
	} else if (w.g > max(w.r, w.b)) { layer = L_SAND; metres = 2.8; }
	else if (w.b > w.r) { layer = L_GRASS; metres = 2.4; }
	vec2 uv = q / metres;
	vec2 dx = dFdx(q) / metres;
	vec2 dy = dFdy(q) / metres;
	vec4 c = pbr_col(uv, dx, dy, layer);
	vec3 n = pbr_nrm(uv, dx, dy, layer);
	if (layer == L_CLIFF) c.rgb = mix(vec3(dot(c.rgb, vec3(0.333))), c.rgb, 0.5) * 0.55 + 0.42; // bớt gắt khe nứt đen
	ALBEDO = col * c.rgb;
	ROUGHNESS = clamp(0.92 + (c.a - 0.6) * 0.3, 0.4, 1.0);
	SPECULAR = 0.35;
	AO = n.z;
	vec3 vn = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	NORMAL = pbr_bend(vn, dFdx(VERTEX), dFdy(VERTEX), dx, dy, n.xy * 1.15);
}
