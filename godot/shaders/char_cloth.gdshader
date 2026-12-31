shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Quần áo, giày, phụ kiện mềm và cứng. Màu = màu chọn x ảnh nền x màu đỉnh x sợi vải; nếp gấp, đường may lấy từ ảnh pháp tuyến riêng của món.
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fold_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; // nếp gấp nướng sẵn
uniform sampler2D shade_tex : hint_default_white, filter_linear_mipmap, repeat_enable; // r: hốc tối
uniform sampler2D weave_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 weave_scale = vec2(0.0); // số ô vải trên một đơn vị uv
uniform float weave_power = 0.6;
uniform float fold_power = 0.0;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float spec = 0.35;
uniform float sheen = 0.0;
uniform float cut = 0.0; // > 0: ảnh nền có lỗ thủng (ren, lưới)
uniform float base_gain = 1.0; // ảnh nền của phần nhuộm màu ghi ở nửa sáng
uniform bool on_uv2 = false; // sợi vải và hoa văn theo uv2 (mét) của quần áo
uniform sampler2D pattern_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // r: chỗ mang màu phụ
uniform float pattern_size = 0.0; // m một ô hoa văn, 0 = trơn
uniform vec3 tint2 : source_color = vec3(1.0);
uniform vec2 tuck = vec2(9.0); // độ cao thấp nhất, cao nhất của gấu áo trùm ngoài (m lúc dựng): phần quần nằm dưới áo thu vào rồi bỏ hẳn
uniform float belt = -1.0; // m lúc dựng: áo bỏ trong cạp váy, phần dưới mốc này không vẽ
varying vec4 tone;

void vertex() {
	tone = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	//<cat>
	if (belt > 0.0) {
		VERTEX -= NORMAL * 0.010 * (1.0 - smoothstep(belt - 0.01, belt + 0.05, COLOR.a * 1.4));
	}
	if (tuck.x < 5.0) {
		VERTEX -= NORMAL * 0.014 * smoothstep(tuck.x - 0.05, tuck.x - 0.01, COLOR.a * 1.4);
	}
	//</cat>
}

void fragment() {
	//<cat>
	if (tone.a * 1.4 > tuck.y || tone.a * 1.4 < belt - 0.02) {
		discard;
	}
	//</cat>
	vec4 base = texture(base_tex, UV);
	vec2 cloth = on_uv2 ? UV2 : UV;
	vec3 dye = tint;
	if (pattern_size > 0.0) {
		dye = mix(tint, tint2, texture(pattern_tex, vec2(cloth.x, -cloth.y) / pattern_size).r);
	}
	vec3 col = dye * min(base.rgb * base_gain, vec3(2.0)) * tone.rgb;
	vec2 bend = vec2(0.0);
	if (weave_scale.x > 0.0) {
		vec2 at = cloth * weave_scale;
		vec2 e = fwidth(at);
		float near = 1.0 - smoothstep(0.004, 0.014, max(e.x, e.y)); // ở xa sợi nhỏ hơn điểm ảnh: bỏ, khỏi rối mắt
		vec3 w = texture(weave_tex, at).rgb;
		bend += (w.xy * 2.0 - 1.0) * weave_power * near;
		col *= mix(1.0, w.b * 2.0, 0.8 * near);
	}
	if (fold_power > 0.0) {
		bend += (texture(fold_tex, UV).xy * 2.0 - 1.0) * fold_power;
	}
	float ao = texture(shade_tex, UV).r;
	ALBEDO = col * mix(0.55, 1.0, ao);
	NORMAL_MAP = vec3(clamp(bend, -0.95, 0.95) * 0.5 + 0.5, 1.0);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	RIM = sheen;
	RIM_TINT = 0.6;
	if (cut > 0.0) {
		ALPHA = base.a;
		ALPHA_SCISSOR_THRESHOLD = cut;
	}
	if (!FRONT_FACING) {
		ALBEDO *= 0.55;
	}
}
