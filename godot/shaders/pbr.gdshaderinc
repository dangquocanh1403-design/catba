// Vật liệu PBR dùng chung (ảnh CC0 Poly Haven, tools/pack-textures.py, nguồn: textures/NGUON.md).
// pbr_ar: màu đã cân sáng về 0,5 (nhân 2 với bảng màu của bản đồ) + độ nhám ở A; pbr_no: pháp tuyến xy + bóng khe ở B.
// Hai ảnh mảng được gắn làm tham số mặc định của shader ở scripts/pbr.gd nên mọi vật liệu dùng shader đều có.
#ifdef PBR_FAST
// Card yếu: lấy mẫu một lần theo mức mip tự tính (textureGrad + lọc dị hướng rất chậm trên card tích hợp).
uniform sampler2DArray pbr_ar : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray pbr_no : filter_linear_mipmap, repeat_enable;

float pbr_lod(vec2 dx, vec2 dy) {
	float a = dot(dx, dx);
	float b = dot(dy, dy);
	// Giữa trục dài và trục ngắn: mặt đường nhìn xiên không quá mờ.
	return max(0.0, 0.5 * log2(max(mix(min(a, b), max(a, b), 0.35), 1e-12) * 1048576.0) - 0.3);
}
#else
uniform sampler2DArray pbr_ar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray pbr_no : filter_linear_mipmap_anisotropic, repeat_enable;
#endif

const float L_CLIFF = 0.0;
const float L_ROCK = 1.0;
const float L_GRASS = 2.0;
const float L_FOREST = 3.0;
const float L_SAND = 4.0;
const float L_ASPHALT = 5.0;
const float L_PAVER = 6.0; // 6 x 6 viên
const float L_GRANITE = 7.0; // 5 x 5 viên
const float L_PLASTER = 8.0;
const float L_ROOF = 9.0;
const float L_BARK = 10.0;
const float L_WALLSTONE = 11.0;
const float L_CONCRETE = 12.0;
const float L_PALMBARK = 13.0;
const float L_FOLIAGE = 14.0;
const float L_BRICK = 15.0;

// Ảnh màu lưu sRGB: 0,5 sRGB = 0,214 tuyến tính, nên hệ số nhân là 1 / 0,214.
const float PBR_MID = 4.67;

vec4 pbr_col(vec2 uv, vec2 dx, vec2 dy, float layer) {
#ifdef PBR_FAST
	vec4 t = textureLod(pbr_ar, vec3(uv, layer), pbr_lod(dx, dy));
#else
	vec4 t = textureGrad(pbr_ar, vec3(uv, layer), dx, dy);
#endif
	return vec4(t.rgb * PBR_MID, t.a);
}

// xy = pháp tuyến (-1..1), z = bóng khe.
vec3 pbr_nrm(vec2 uv, vec2 dx, vec2 dy, float layer) {
#ifdef PBR_FAST
	vec3 t = textureLod(pbr_no, vec3(uv, layer), pbr_lod(dx, dy)).rgb;
#else
	vec3 t = textureGrad(pbr_no, vec3(uv, layer), dx, dy).rgb;
#endif
	return vec3(t.xy * 2.0 - 1.0, t.z);
}

// Bẻ pháp tuyến theo ảnh mà không cần tangent (khung dựng từ đạo hàm UV). N, P trong không gian nhìn.
vec3 pbr_bend(vec3 n, vec3 pdx, vec3 pdy, vec2 dx, vec2 dy, vec2 b) {
	vec3 r1 = cross(pdy, n);
	vec3 r2 = cross(n, pdx);
	vec3 t = r1 * dx.x + r2 * dy.x;
	vec3 u = r1 * dx.y + r2 * dy.y;
	float m = max(dot(t, t), dot(u, u));
	if (m < 1e-20) return n;
	float s = sign(dot(cross(pdx, pdy), n)) * inversesqrt(m);
	return normalize(n + (t * b.x - u * b.y) * s);
}
