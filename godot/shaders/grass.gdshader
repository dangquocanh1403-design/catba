shader_type spatial;
// Bụi cỏ nhỏ (TRANG TRÍ): ảnh cỏ ô 6 của textures/leaves.webp, nghiêng theo gió, chỉ hiện gần camera.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float cut = 0.4;
uniform vec3 tint = vec3(1.0); // sắc cỏ riêng (bãi cỏ vườn quốc gia)
varying flat float seed;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(floor(o.xz * 8.0), vec2(12.9898, 78.233))) * 43758.5453);
	float k = 1.0 - UV.y;
	VERTEX.x += sin(TIME * 1.8 + o.x * 0.4 + o.z * 0.3) * 0.12 * k * k;
}
void fragment() {
	vec2 uv = (vec2(2.0, 1.0) + clamp(UV, 0.01, 0.99)) / vec2(4.0, 2.0);
	vec4 t = texture(leaf_atlas, uv);
	vec2 px = fwidth(uv) * vec2(2048.0, 1024.0);
	if (t.a * (1.0 + max(0.0, log2(max(px.x, px.y))) * 0.3) < cut) discard;
	ALBEDO = t.rgb * tint * mix(vec3(1.35, 1.35, 1.1), vec3(1.6, 1.42, 1.05), seed) * mix(0.75, 1.15, 1.0 - UV.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.10, 0.15, 0.04);
}
