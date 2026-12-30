shader_type spatial;
render_mode cull_disabled;
// Người ngồi trên xe chạy ngoài phố (scripts/rider.gd): lưới người của đám đông, uốn theo tư thế nướng sẵn (tools/bake-riders.gd).
// row: tư thế đang chạy; row_stop: tư thế dừng chống chân; stop: đang ở giữa hai tư thế (0..1).

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D bones : filter_nearest, repeat_disable;
uniform vec3 shirt = vec3(1.0);
uniform int row = 0;
uniform int row_stop = 0;
uniform float stop = 0.0;
varying vec3 kind;

mat4 bone(int b, int r) {
	vec4 x = texelFetch(bones, ivec2(b * 3, r), 0);
	vec4 y = texelFetch(bones, ivec2(b * 3 + 1, r), 0);
	vec4 z = texelFetch(bones, ivec2(b * 3 + 2, r), 0);
	return mat4(vec4(x.x, y.x, z.x, 0.0), vec4(x.y, y.y, z.y, 0.0), vec4(x.z, y.z, z.z, 0.0), vec4(x.w, y.w, z.w, 1.0));
}

mat4 pose(ivec4 b, vec4 w, int r) {
	mat4 m = bone(b.x, r) * w.x + bone(b.y, r) * w.y;
	if (w.z > 0.0) {
		m += bone(b.z, r) * w.z + bone(b.w, r) * w.w;
	}
	return m;
}

void vertex() {
	kind = CUSTOM2.rgb;
	ivec4 b = ivec4(CUSTOM0 * 255.0 + 0.5);
	mat4 m = pose(b, CUSTOM1, row);
	if (stop > 0.0) {
		m = m * (1.0 - stop) + pose(b, CUSTOM1, row_stop) * stop;
	}
	VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(m) * NORMAL);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	if (kind.g > 0.5) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = 0.4;
	}
	ALBEDO = t.rgb * mix(vec3(1.0), pow(shirt, vec3(2.2)), kind.r * t.a);
	ROUGHNESS = kind.g > 0.5 ? 0.6 : 0.85;
	SPECULAR = 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
