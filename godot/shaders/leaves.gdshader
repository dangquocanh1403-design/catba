shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Tán lá: thẻ cụm lá (ảnh lá thật, textures/leaves.webp) quanh lõi tán. Mỗi cây chọn một loài lá theo vị trí.
// COLOR.r = độ cao trong tán (0 đáy, 1 đỉnh); UV2.x = 1: thẻ lá, 0: lõi tán; UV2.y >= 0: ô ảnh cố định (0..7), < 0: theo cây.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap, repeat_disable;
#include "res://shaders/pbr.gdshaderinc"
uniform float cut = 0.42;
uniform vec3 tint = vec3(1.0); // sắc lá riêng (cây cổ thụ sân trường)
varying vec3 tree_pos;
varying vec3 local_pos;
varying vec3 local_n;
varying flat float seed;
varying flat float tile;

void vertex() {
	tree_pos = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(floor(tree_pos.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
	// Tỉ lệ loài: lá rộng 40 %, lá bóng 30 %, lá chân vịt 15 %, lá kim phượng 15 %.
	tile = UV2.y >= 0.0 ? UV2.y : (seed < 0.4 ? 0.0 : (seed < 0.7 ? 1.0 : (seed < 0.85 ? 2.0 : 3.0)));
	local_pos = VERTEX;
	local_n = NORMAL;
	float sway = sin(TIME * 1.3 + tree_pos.x * 0.07 + tree_pos.z * 0.05) * 0.10 * smoothstep(2.0, 8.0, VERTEX.y);
	float flutter = sin(TIME * 3.1 + VERTEX.x * 2.3 + VERTEX.z * 1.7 + seed * 6.0) * 0.035 * UV2.x;
	VERTEX.x += sway + flutter;
	VERTEX.z += sway * 0.6 - flutter;
}

void fragment() {
	float shade = mix(0.38, 1.08, COLOR.r);
	vec3 hue = mix(vec3(0.72, 0.86, 0.80), vec3(1.12, 1.02, 0.80), fract(seed * 7.7));
	if (UV2.x > 0.5) {
		// Bỏ thẻ lá nhìn gần như nghiêng cạnh (thành vệt kẻ), mờ dần bằng ngưỡng alpha.
		float facing = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
		vec2 org = vec2(mod(tile, 4.0), floor(tile / 4.0));
		vec2 uv = (org + clamp(UV, 0.004, 0.996)) / vec2(4.0, 2.0);
		vec4 t = texture(leaf_atlas, uv);
		// Mip làm alpha mỏng dần: bù để tán ở xa không bị trơ cành.
		vec2 px = fwidth(uv) * vec2(2048.0, 1024.0);
		float mip = max(0.0, log2(max(px.x, px.y)));
		if (t.a * (1.0 + mip * 0.28) < cut + 0.9 * (1.0 - smoothstep(0.12, 0.34, facing))) discard;
		ALBEDO = t.rgb * hue * tint * shade * 2.5;
	} else {
		vec3 a = abs(local_n);
		vec2 q = (a.x > a.z ? local_pos.zy : local_pos.xy);
		if (a.y > max(a.x, a.z)) q = local_pos.xz;
		q = q * 0.42 + seed;
		vec4 c = pbr_col(q, dFdx(local_pos.xz + local_pos.y) * 0.42, dFdy(local_pos.xz + local_pos.y) * 0.42, L_FOLIAGE);
		vec3 base = tile < 0.5 ? vec3(0.075, 0.13, 0.020) : (tile < 1.5 ? vec3(0.030, 0.085, 0.012) : vec3(0.055, 0.12, 0.018));
		ALBEDO = base * c.rgb * hue * tint * shade * 1.5;
	}
	// Pháp tuyến hướng ra khỏi tán cho cả hai mặt thẻ: sáng tối mềm như khối lá, không lộ từng tấm phẳng.
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * local_n);
	ROUGHNESS = 0.72;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.16, 0.24, 0.06) * COLOR.r;
}
