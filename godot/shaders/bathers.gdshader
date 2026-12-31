shader_type spatial;
render_mode cull_disabled;
// Người tắm biển (scripts/bathers.gd, tools/make-bathers.py): uốn lưới như crowd.gdshader, khác ở chỗ quần áo có hai màu.
// CUSTOM2.r = quần áo (alpha ảnh 1 = áo, 0 = quần), .g = tóc, mày (alpha = khoét), .b = áo phao (màu lấy thẳng từ ảnh), .a = 0: da đầu dưới tóc.
// COLOR.rgb = màu áo; COLOR.a = màu quần (số thứ tự trong `pants` / 16; từ 8 trở lên là quần kẻ ngang).

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D bones : filter_nearest, repeat_disable;
uniform bool smooth_pose = true;
uniform vec3 pants[8] : source_color;
varying vec4 kind;
varying flat vec3 top;
varying flat vec3 bottom;
varying flat float stripes;
varying flat float tan_;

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
	kind = CUSTOM2;
	top = pow(COLOR.rgb, vec3(2.2));
	int p = int(COLOR.a * 16.0 + 0.5);
	bottom = pants[p % 8];
	stripes = p >= 8 ? 1.0 : 0.0;
	tan_ = mix(0.74, 1.06, fract(INSTANCE_CUSTOM.z * 7.31));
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
	vec3 cloth = t.a > 0.5 ? top : bottom * mix(1.0, 0.45, stripes * step(0.5, fract(UV.y * 62.0)));
	ALBEDO = t.rgb;
	if (kind.r > 0.5) {
		ALBEDO *= cloth;
	} else if (kind.g + kind.b < 0.5) {
		ALBEDO *= vec3(tan_, tan_ * mix(0.95, 1.0, tan_), tan_ * mix(0.9, 1.0, tan_));
		ALBEDO = mix(vec3(0.012, 0.009, 0.008), ALBEDO, smoothstep(0.35, 0.65, kind.a)); // da đầu dưới tóc
	}
	ROUGHNESS = kind.r > 0.5 ? 0.8 : 0.5; // da, tóc ướt
	SPECULAR = 0.4;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
