shader_type spatial;
render_mode cull_disabled;
// Một người tách ra khỏi đám đông để đánh nhau, bỏ chạy (scripts/brawler.gd): như crowd.gdshader nhưng uốn theo Skeleton3D.

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 shirt = vec3(1.0);
uniform bool uniform_shirt = false;
varying vec3 kind;

void vertex() {
	kind = CUSTOM2.rgb;
}

void fragment() {
	vec4 t = texture(atlas, UV);
	vec3 tint = pow(shirt, vec3(2.2));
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
