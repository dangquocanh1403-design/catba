shader_type spatial;
// Tàu dừa: UV.x = ngang tàu (-1..1), UV.y = dọc tàu (0 gốc, 1 ngọn); ảnh tàu lá ở ô 4 của textures/leaves.webp.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 tree_pos;
varying vec3 out_n;

void vertex() {
	tree_pos = MODEL_MATRIX[3].xyz;
	float sway = sin(TIME * 1.5 + tree_pos.x * 0.09 + UV.y * 1.5 + VERTEX.x) * 0.16 * UV.y;
	VERTEX.y += sway;
	out_n = mat3(MODEL_MATRIX) * normalize(vec3(VERTEX.x, 2.2 + (VERTEX.y - 8.0), VERTEX.z));
}

void fragment() {
	vec2 uv = vec2(0.5 + UV.x * 0.496, 0.996 - UV.y * 0.99);
	uv = (vec2(0.0, 1.0) + uv) / vec2(4.0, 2.0);
	vec4 t = texture(leaf_atlas, uv);
	vec2 px = fwidth(uv) * vec2(2048.0, 1024.0);
	float mip = max(0.0, log2(max(px.x, px.y)));
	if (t.a * (1.0 + mip * 0.3) < 0.4) discard;
	float h = fract(sin(dot(floor(tree_pos.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 hue = mix(vec3(0.9, 1.0, 0.85), vec3(1.25, 1.08, 0.75), h);
	ALBEDO = t.rgb * hue * mix(0.75, 1.2, UV.y) * 1.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(out_n, 0.0)).xyz);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = vec3(0.12, 0.18, 0.04);
}
