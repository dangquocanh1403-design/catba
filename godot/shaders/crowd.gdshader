shader_type spatial;
render_mode cull_disabled;
// Người trong đám đông: uốn lưới theo ma trận xương nướng sẵn (scripts/crowd.gd, tools/make-crowd.py).
// CUSTOM2.r = quần áo (alpha ảnh = phần nhận màu áo), CUSTOM2.g = tóc, mày (alpha ảnh = khoét), CUSTOM2.b = cặp sách; COLOR = màu áo từng người.
// INSTANCE_CUSTOM = hàng đầu của động tác, số hình, pha, vòng/giây.

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D bones : filter_nearest, repeat_disable;
uniform bool smooth_pose = true;
uniform bool uniform_shirt = false; // học sinh: áo luôn trắng, màu riêng chỉ cho cặp
varying vec3 tint;
varying vec3 kind;

mat4 bone(int b, int row) {
	vec4 x = texelFetch(bones, ivec2(b * 3, row), 0);
	vec4 y = texelFetch(bones, ivec2(b * 3 + 1, row), 0);
	vec4 z = texelFetch(bones, ivec2(b * 3 + 2, row), 0);
	return mat4(vec4(x.x, y.x, z.x, 0.0), vec4(x.y, y.y, z.y, 0.0), vec4(x.z, y.z, z.z, 0.0), vec4(x.w, y.w, z.w, 1.0));
}

mat4 pose(ivec4 b, vec4 w, int row) {
	mat4 m = bone(b.x, row) * w.x + bone(b.y, row) * w.y;
	if (w.z > 0.0) {
		m += bone(b.z, row) * w.z + bone(b.w, row) * w.w;
	}
	return m;
}

void vertex() {
	kind = CUSTOM2.rgb;
	tint = pow(COLOR.rgb, vec3(2.2));
	float n = INSTANCE_CUSTOM.y;
	float f = fract(INSTANCE_CUSTOM.z + TIME * INSTANCE_CUSTOM.w) * n;
	int i = int(f);
	int first = int(INSTANCE_CUSTOM.x);
	int count = int(n);
	ivec4 b = ivec4(CUSTOM0 * 255.0 + 0.5);
	mat4 m = pose(b, CUSTOM1, first + i % count);
	if (smooth_pose) {
		float k = fract(f);
		m = m * (1.0 - k) + pose(b, CUSTOM1, first + (i + 1) % count) * k;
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
	ALBEDO = t.rgb * mix(vec3(1.0), uniform_shirt ? vec3(0.9) : tint, kind.r * t.a);
	if (kind.b > 0.5) {
		ALBEDO = tint;
	}
	ROUGHNESS = kind.g > 0.5 ? 0.6 : 0.85;
	SPECULAR = 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
