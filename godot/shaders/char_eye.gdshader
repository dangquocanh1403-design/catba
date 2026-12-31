shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Mắt: tròng trắng từ ảnh, tròng đen nhuộm theo màu chọn, mí trên đổ bóng nhẹ.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 iris_color : source_color = vec3(0.23, 0.12, 0.06);

void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb;
	vec2 c = UV.y < 0.52 && UV.x > 0.4 ? vec2(0.7065, 0.297) : vec2(0.2915, 0.7105);
	float r = length(UV - c);
	float iris = smoothstep(0.121, 0.112, r);
	float l = dot(t, vec3(0.5, 0.35, 0.15));
	vec3 col = iris_color * (0.25 + l * 7.5) * mix(1.0, 0.5, smoothstep(0.05, 0.25, dot(iris_color, vec3(0.333)))) * mix(1.35, 0.75, smoothstep(0.05, 0.115, r));
	col *= smoothstep(0.122, 0.104, r) * 0.75 + 0.25;
	col = mix(col, vec3(0.004), smoothstep(0.041, 0.034, r));
	ALBEDO = mix(t * vec3(0.80, 0.79, 0.78), col, iris);
	ROUGHNESS = 0.08;
	SPECULAR = 0.55;
}
