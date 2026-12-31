shader_type spatial;
render_mode depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Da người: màu da chọn được, chân tóc và chân râu theo màu tóc, son môi, hình xăm bám theo uv, đồ lót có sẵn,
// giấu phần da nằm dưới quần áo.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_disable; // r: hốc tối, g: nhám
uniform sampler2D mask_tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D pore_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tattoo_tex : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D hide_a : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D hide_b : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D hide_c : hint_default_white, filter_linear, repeat_disable;
uniform bool is_head = false;
uniform vec3 skin_ref : source_color = vec3(0.86, 0.70, 0.56);
uniform vec3 skin_tone : source_color = vec3(0.80, 0.62, 0.48);
uniform vec3 hair_color : source_color = vec3(0.03, 0.025, 0.02);
uniform vec3 lip_color : source_color = vec3(0.7, 0.35, 0.33);
uniform float lip_amount : hint_range(0, 1) = 0.0;
uniform vec3 under_color : source_color = vec3(0.12, 0.13, 0.15);
uniform float under_amount = 1.0; // 0: áo hở vai, đầm: phần áo lót lộ ra tô như da
uniform float scalp_shadow : hint_range(0, 1) = 0.0;
uniform float beard_shadow : hint_range(0, 1) = 0.0;
uniform float tattoo_amount : hint_range(0, 1) = 0.0;
uniform float pore_scale = 26.0;
uniform float normal_power = 1.0;
uniform float sss = 0.18;

float dots(vec2 uv, float n) { // chân tóc: chấm nhỏ rải đều, xa thì hòa thành mảng mờ
	vec2 g = uv * n;
	vec2 i = floor(g);
	vec2 f = fract(g) - 0.5;
	vec2 h = fract(sin(vec2(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)))) * 43758.5453) - 0.5;
	float d = length((f - h * 0.6) * vec2(1.0, 1.9));
	float w = fwidth(g.x) + fwidth(g.y);
	return mix(1.0 - smoothstep(0.12, 0.40, d), 0.42, clamp(w * 0.7 - 0.3, 0.0, 1.0));
}

void fragment() {
	if (!is_head) {
		if (min(texture(hide_a, UV).r, min(texture(hide_b, UV).r, texture(hide_c, UV).r)) < 0.5) {
			discard;
		}
	}
	vec3 mask = texture(mask_tex, UV).rgb;
	vec3 tex = texture(albedo_tex, UV).rgb;
	float lace = is_head ? 0.0 : smoothstep(0.35, 0.65, mask.r); // chỗ áo lót, quần lót
	float worn = UV.y > 0.45 ? 1.0 : under_amount; // chỉ phần áo ẩn được, quần lót luôn còn
	tex = mix(tex, skin_ref, lace * (1.0 - worn));
	vec3 rel = tex / skin_ref;
	rel = mix(vec3(dot(rel, vec3(0.4, 0.4, 0.2))), rel, 0.72); // ảnh gốc hơi đỏ ở gối, mũi
	// da càng sẫm, chỗ ửng đỏ càng nhẹ
	float dark = 1.0 - clamp(dot(skin_tone, vec3(0.33)) * 1.6, 0.0, 1.0);
	vec3 col = skin_tone * mix(rel, vec3(dot(rel, vec3(0.33))), dark * 0.25);
	vec3 orm = texture(orm_tex, UV).rgb;
	float rough = mix(orm.g, 0.56, lace * (1.0 - worn));
	float under = 0.0;
	float hairy = 0.0;
	if (is_head) {
		float s = clamp(mask.r, 0.0, 1.0) * scalp_shadow;
		float b = clamp(mask.g, 0.0, 1.0) * beard_shadow;
		float k = max(s, b);
		float d = dots(UV, 420.0);
		col = mix(col, hair_color * 0.55, clamp(1.0 - pow(1.0 - min(s, 0.97), 1.6 + 0.6 * d) + b * (0.25 + 0.5 * d), 0.0, 0.985));
		hairy = k;
		rough = mix(rough, 0.7, k * 0.6);
		float lip = smoothstep(0.15, 0.6, mask.b) * lip_amount;
		col = mix(col, lip_color * (0.55 + 0.6 * dot(rel, vec3(0.33))), lip * 0.8);
		rough = mix(rough, 0.32, lip * 0.6);
	} else {
		under = lace * worn;
	}
	vec4 ink = texture(tattoo_tex, UV); // màu đã nhân sẵn độ đục
	ink.rgb = pow(ink.rgb / max(ink.a, 0.004), vec3(2.2));
	col = mix(col, col * 0.06 + ink.rgb * 0.75, pow(ink.a, 0.75) * tattoo_amount * (1.0 - under));
	vec3 n = texture(normal_tex, UV).rgb;
	vec3 p = texture(pore_tex, UV * pore_scale).rgb;
	vec2 bend = (n.xy * 2.0 - 1.0) * normal_power + (p.xy * 2.0 - 1.0) * 0.35;
	if (under > 0.0) {
		vec2 w = UV * 900.0;
		float knit = 0.5 + 0.5 * sin(w.x) * sin(w.y * 0.5);
		col = mix(col, under_color * (0.85 + 0.25 * knit), under);
		rough = mix(rough, 0.92, under);
	}
	ALBEDO = col;
	NORMAL_MAP = vec3(clamp(bend, -0.95, 0.95) * 0.5 + 0.5, 1.0);
	ROUGHNESS = rough;
	SPECULAR = mix(0.42, 0.2, max(under, hairy * 0.8));
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
	SSS_STRENGTH = sss * (1.0 - under) * (1.0 - hairy);
}
