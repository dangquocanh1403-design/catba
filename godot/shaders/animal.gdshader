shader_type spatial;
render_mode cull_disabled;
// Động vật: uốn lưới theo ma trận xương nướng sẵn (scripts/animals.gd, tools/make-animals.py).
// INSTANCE_CUSTOM = hàng ma trận hiện tại (có phần lẻ), hàng của động tác trước, phần còn lại của động tác trước (0..1), bộ lông.
// Ảnh: các bộ lông xếp cạnh nhau theo chiều ngang; alpha thấp = chỗ bóng ướt (mắt, mũi).

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bones : filter_nearest, repeat_disable;
uniform float coats = 1.0;
uniform bool smooth_pose = true;
uniform float sheen = 0.0; // lông vũ hơi bóng
varying vec3 tint;

mat4 bone(int b, int row) {
	vec4 x = texelFetch(bones, ivec2(b * 3, row), 0);
	vec4 y = texelFetch(bones, ivec2(b * 3 + 1, row), 0);
	vec4 z = texelFetch(bones, ivec2(b * 3 + 2, row), 0);
	return mat4(vec4(x.x, y.x, z.x, 0.0), vec4(x.y, y.y, z.y, 0.0), vec4(x.z, y.z, z.z, 0.0), vec4(x.w, y.w, z.w, 1.0));
}

mat4 pose(ivec4 b, vec4 w, int row) {
	mat4 m = bone(b.x, row) * w.x;
	if (w.y > 0.0) {
		m += bone(b.y, row) * w.y;
	}
	if (w.z > 0.0) {
		m += bone(b.z, row) * w.z + bone(b.w, row) * w.w;
	}
	return m;
}

mat4 at(ivec4 b, vec4 w, float row) {
	int i = int(row);
	mat4 m = pose(b, w, i);
	if (smooth_pose) {
		float k = fract(row);
		m = m * (1.0 - k) + pose(b, w, i + 1) * k;
	}
	return m;
}

void vertex() {
	tint = COLOR.rgb;
	ivec4 b = ivec4(CUSTOM0 * 255.0 + 0.5);
	mat4 m = at(b, CUSTOM1, INSTANCE_CUSTOM.x);
	if (INSTANCE_CUSTOM.z > 0.001) {
		float k = INSTANCE_CUSTOM.z;
		m = m * (1.0 - k) + at(b, CUSTOM1, INSTANCE_CUSTOM.y) * k;
	}
	VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(m) * NORMAL);
	UV.x = (UV.x + floor(INSTANCE_CUSTOM.w + 0.5)) / coats;
}

void fragment() {
	vec4 t = texture(atlas, UV);
	float wet = 1.0 - t.a;
	ALBEDO = t.rgb * mix(tint, vec3(1.0), wet);
	ROUGHNESS = mix(0.88 - 0.25 * sheen, 0.16, wet);
	SPECULAR = mix(0.22 + 0.15 * sheen, 0.6, wet);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
