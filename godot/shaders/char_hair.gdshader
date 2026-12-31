shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
// Tóc, râu: dải lưới mang lọn sợi. Màu đỉnh: r hốc tối, g sắc riêng từng lọn, b gốc -> ngọn.
uniform sampler2D strand_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 hair_color : source_color = vec3(0.03, 0.025, 0.02);
uniform vec3 tip_color : source_color = vec3(0.03, 0.025, 0.02);
uniform float tip_amount : hint_range(0, 1) = 0.0;
uniform float cut = 0.42;
uniform float gloss = 0.45;
varying vec4 tone;

void vertex() {
	tone = COLOR;
}

void fragment() {
	vec4 t = texture(strand_tex, UV);
	float mip = max(length(dFdx(UV) * vec2(1024.0, 1024.0)), length(dFdy(UV) * vec2(1024.0, 1024.0)));
	float a = t.a * (1.0 + max(log2(max(mip, 1.0)), 0.0) * 0.07); // ở xa sợi vẫn đủ dày
	vec3 base = mix(hair_color, tip_color, tip_amount * smoothstep(0.35, 0.9, tone.b));
	float v = (0.30 + 1.35 * t.r) * (0.78 + 0.44 * tone.g);
	vec3 col = base * v + vec3(0.012) * t.r;
	ALBEDO = col * mix(0.45, 1.0, tone.r) * mix(0.70, 1.0, smoothstep(0.0, 0.25, tone.b));
	AO = tone.r;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = mix(0.62, 0.42, gloss);
	SPECULAR = 0.26 * tone.r * (0.4 + t.r);
	ANISOTROPY = 0.75;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
	if (!FRONT_FACING) {
		NORMAL = normalize(NORMAL + VIEW * 0.0);
	}
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(1024.0, 1024.0);
	BACKLIGHT = base * 0.25;
}
