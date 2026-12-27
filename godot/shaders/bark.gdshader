shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Vỏ cây: ảnh vỏ thật quấn quanh thân; UV.x quanh thân, chiều dọc theo cao độ.
render_mode diffuse_burley;
#include "res://shaders/pbr.gdshaderinc"
uniform vec3 tint : source_color = vec3(0.35, 0.28, 0.21);
uniform float layer = 10.0;
varying float hgt;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	hgt = VERTEX.y + fract(sin(dot(floor(o.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453) * 9.0; // mỗi cây một đoạn vỏ khác
}
void fragment() {
	vec2 uv = vec2(UV.x, -hgt * 0.45);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	// Mép nối quanh thân (UV nhảy 1 -> 0): giữ đạo hàm hợp lý.
	dx = clamp(dx, vec2(-0.2), vec2(0.2));
	dy = clamp(dy, vec2(-0.2), vec2(0.2));
	vec4 c = pbr_col(uv, dx, dy, layer);
	vec3 n = pbr_nrm(uv, dx, dy, layer);
	ALBEDO = tint * c.rgb;
	AO = n.z;
	ROUGHNESS = 0.92;
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, n.xy * 0.9);
}
