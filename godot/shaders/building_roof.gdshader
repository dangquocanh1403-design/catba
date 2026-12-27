shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Mái/sân thượng và mái hiên. Màu từ COLOR (scripts/buildings.gd, họa tiết khi dữ liệu không có roofMaterial).
render_mode cull_back, diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#include "res://shaders/pbr.gdshaderinc"
void fragment() {
	float n = texture(noise_tex, UV * 0.3).r;
	float stain = texture(noise_tex, UV * 0.06).r;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * (0.85 + 0.25 * n);
	c *= 1.0 - 0.18 * smoothstep(0.55, 0.8, stain); // vệt rêu, nước đọng
	// Mái ngói (nhà phố Xanh): ngói âm dương thật; sân thượng: bê tông.
	bool tiled = COLOR.a < 0.75;
	float l = tiled ? L_ROOF : L_CONCRETE;
	float m = tiled ? 5.0 : 4.0;
	vec2 uv = UV / m;
	vec2 dx = dFdx(UV) / m;
	vec2 dy = dFdy(UV) / m;
	vec4 pc = pbr_col(uv, dx, dy, l);
	vec3 pn = pbr_nrm(uv, dx, dy, l);
	NORMAL = pbr_bend(NORMAL, dFdx(VERTEX), dFdy(VERTEX), dx, dy, pn.xy);
	AO = pn.z;
	ALBEDO = c * pc.rgb;
	if (tiled) {
		// Gờ trắng giữa các căn (ảnh từ trên cao), mỗi 7,5 m; ở xa mờ dần cho khỏi gợn.
		float fw = fwidth(UV.x);
		float rib = 1.0 - smoothstep(0.16, 0.16 + max(fw, 0.01), abs(fract(UV.x / 7.5) - 0.5) * 7.5);
		ALBEDO = mix(ALBEDO, vec3(0.70, 0.69, 0.66), rib * (1.0 - smoothstep(0.25, 0.8, fw)));
	}
	ROUGHNESS = clamp(pc.a + 0.1, 0.5, 1.0);
	SPECULAR = 0.35;
}
