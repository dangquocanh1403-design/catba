shader_type spatial;
// Bụi hoa giấy (TRANG TRÍ): thẻ cụm lá quanh lõi bụi; UV2.y = 1: thẻ hoa, màu lấy từ INSTANCE_CUSTOM.rgb. COLOR.r = độ cao trong bụi.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec3 paint;
varying flat float seed;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	paint = pow(INSTANCE_CUSTOM.rgb, vec3(2.2));
	seed = fract(sin(dot(floor(o.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
	VERTEX.x += sin(TIME * 1.7 + o.x * 0.5 + VERTEX.y * 2.0) * 0.03 * VERTEX.y;
}
void fragment() {
	float shade = mix(0.42, 1.1, COLOR.r);
	vec3 c = vec3(0.045, 0.095, 0.02);
	if (UV2.x > 0.5) {
		vec2 uv = (vec2(1.0, 0.0) + clamp(UV, 0.004, 0.996)) / vec2(4.0, 2.0);
		vec4 t = texture(leaf_atlas, uv);
		vec2 px = fwidth(uv) * vec2(2048.0, 1024.0);
		if (t.a * (1.0 + max(0.0, log2(max(px.x, px.y))) * 0.3) < 0.42) discard;
		float l = dot(t.rgb, vec3(0.3, 0.6, 0.1));
		c = UV2.y > 0.5 ? paint * clamp(0.55 + l * 6.0, 0.5, 1.35) : t.rgb * vec3(1.9, 2.1, 1.7);
	} else if (UV2.y > 0.5) {
		c = paint * 0.55;
	}
	ALBEDO = c * shade;
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
	BACKLIGHT = (UV2.y > 0.5 ? paint * 0.35 : vec3(0.12, 0.2, 0.05)) * COLOR.r;
}
