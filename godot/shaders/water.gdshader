shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Mặt nước. Sóng lăn tăn là pháp tuyến; gần camera có thêm sóng dài hình khối (swell, vài cm, minh họa). Màu nước và bọt sóng tính từ độ sâu
// thật giữa mặt nước và mặt địa hình phía dưới (bộ đệm độ sâu), không có dữ liệu độ sâu đáy biển.
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_nearest;
#ifndef PBR_FAST
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear;
#endif
uniform sampler2D wave_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wave_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;

uniform vec3 shallow_color : source_color = vec3(0.22, 0.50, 0.42); // xanh ngọc lục kiểu vịnh Hạ Long/Lan Hạ (theo ảnh vệ tinh Esri)
uniform vec3 deep_color : source_color = vec3(0.05, 0.25, 0.24);
uniform vec3 foam_color : source_color = vec3(0.92, 0.95, 0.95);
uniform float clarity = 4.0; // m: độ sâu mà ánh sáng còn ~37%
uniform float wave_scale = 0.012;
uniform float wave_speed = 0.02;
uniform float foam_depth = 1.6;
uniform float night = 0.0;
uniform vec4 calm_box = vec4(0.0); // khung (x0, z0, x1, z1 Godot) nước lặng: kênh trong khu Xanh nằm sát mực biển
uniform vec4 calm_box2 = vec4(0.0); // đầm nước quanh bến Cái Viềng
uniform vec4 murk_box = vec4(0.0); // cửa sông Cái Viềng: nước xanh rêu đục phù sa, ít bọt (ảnh vệ tinh, ảnh chụp)
uniform vec4 jade_box2 = vec4(0.0); // biển quanh bến Gia Luận, cùng màu nước
uniform vec4 lagoon_box = vec4(0.0); // hồ, kênh khu Cái Giá ở Tùng Thu: nước lặng xanh lục sẫm, không bọt bờ (ảnh vệ tinh Esri, ảnh flycam)
uniform vec4 jade_box = vec4(0.0); // vịnh Lan Hạ (x0, z0, x1, z1 Godot): nước xanh ngọc lục, ít phản trời hơn (ảnh chụp, ảnh vệ tinh)
uniform float mirror = 0.6; // độ soi gương: hồ nước rừng đục hơn thì giảm
uniform float swell = 0.0; // m, biên độ sóng dài (hồ, kênh = 0)

varying vec3 world_pos;

varying vec2 swell_n;
varying float crest;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	swell_n = vec2(0.0);
	crest = 0.0;
	if (swell > 0.0) {
		float k = swell * (1.0 - smoothstep(120.0, 420.0, distance(world_pos, CAMERA_POSITION_WORLD)));
		vec2 q = max(calm_box.xy - world_pos.xz, world_pos.xz - calm_box.zw);
		k *= smoothstep(0.0, 40.0, max(q.x, q.y));
		q = max(calm_box2.xy - world_pos.xz, world_pos.xz - calm_box2.zw);
		k *= smoothstep(0.0, 40.0, max(q.x, q.y));
		q = max(lagoon_box.xy - world_pos.xz, world_pos.xz - lagoon_box.zw);
		k *= smoothstep(0.0, 40.0, max(q.x, q.y));
		vec2 dirs[4] = { vec2(0.80, 0.60), vec2(0.28, 0.96), vec2(-0.55, 0.83), vec2(0.98, -0.20) };
		float lens[4] = { 23.0, 13.0, 8.5, 17.0 };
		float amps[4] = { 0.42, 0.24, 0.13, 0.21 };
		float y = 0.0;
		for (int i = 0; i < 4; i++) {
			float w = 6.28318 / lens[i];
			float ph = dot(dirs[i], world_pos.xz) * w + TIME * sqrt(9.8 * w) * 0.8;
			y += amps[i] * sin(ph);
			swell_n -= dirs[i] * amps[i] * w * cos(ph) * k;
		}
		VERTEX.y += y * k;
		crest = y * step(0.001, k);
		world_pos.y += y * k;
	}
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = TIME * wave_speed;
	vec3 na = texture(wave_a, p * wave_scale + vec2(t, t * 0.6)).rgb;
	vec3 nb = texture(wave_b, p * wave_scale * 2.7 - vec2(t * 0.8, -t * 1.3)).rgb;
	vec3 nc = texture(wave_a, p * wave_scale * 0.18 + vec2(-t * 0.3, t * 0.2)).rgb;
	vec3 nrm = normalize(na + nb + nc - 1.5);
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	float calm = smoothstep(300.0, 4000.0, dist); // xa: sóng dịu lại để khỏi nhấp nháy
	vec2 slope = nrm.xy / max(nrm.z, 0.2) * mix(0.55, 0.16, calm) + swell_n * 1.6;
	vec3 wn = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// Độ sâu nước theo hướng nhìn: khoảng cách từ mặt nước tới vật phía dưới.
	float depth_raw = texture(DEPTH_TEXTURE, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	float behind = max(0.0, -view.z - (-VERTEX.z));
	// Đổi khoảng cách theo tia nhìn thành độ sâu thẳng đứng xấp xỉ.
	float cos_view = clamp(abs(dot(normalize(VERTEX), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz)), 0.05, 1.0);
	float water_depth = min(behind * cos_view, 60.0); // sau mặt nước không có gì (biển sâu): chặn vô cực để màu không bị lệch

	vec2 mq = max(murk_box.xy - p, p - murk_box.zw);
	float murk = (1.0 - smoothstep(-500.0, 0.0, max(mq.x, mq.y))) * step(1.0, murk_box.z - murk_box.x);
	float absorb = 1.0 - exp(-water_depth / mix(clarity, 0.42, murk));
	vec2 jq = max(jade_box.xy - p, p - jade_box.zw);
	float jade = (1.0 - smoothstep(-900.0, 0.0, max(jq.x, jq.y))) * step(1.0, jade_box.z - jade_box.x);
	vec2 jq2 = max(jade_box2.xy - p, p - jade_box2.zw);
	jade = max(jade, (1.0 - smoothstep(-900.0, 0.0, max(jq2.x, jq2.y))) * step(1.0, jade_box2.z - jade_box2.x));
	vec2 lq = max(lagoon_box.xy - p, p - lagoon_box.zw);
	float still = (1.0 - smoothstep(-6.0, 30.0, max(lq.x, lq.y))) * step(1.0, lagoon_box.z - lagoon_box.x);
	jade = max(jade, still * 0.92);
	float veil = smoothstep(0.0, 0.3, jade); // nước vịnh đục hơn bãi tắm
	absorb = mix(absorb, 1.0, smoothstep(mix(5.0, 2.2, veil), mix(11.0, 6.8, veil), water_depth)); // sâu hơn nữa không thấy đáy: mép các mảnh đáy biển không lộ ra
	water_depth = mix(water_depth, min(water_depth, 8.0), jade);
	absorb = max(absorb, smoothstep(3.0, 8.0, water_depth) * jade); // đáy chỉ vẽ tới 12 m: hết đáy không được lộ mép
	vec3 silt = mix(vec3(0.115, 0.130, 0.072), vec3(0.055, 0.105, 0.070), texture(foam_noise, p * 0.0011 + 0.4).r);
	vec3 col = mix(mix(shallow_color, vec3(0.150, 0.135, 0.080), murk), mix(deep_color, silt, murk), absorb);
	col = mix(col, mix(vec3(0.075, 0.215, 0.135), vec3(0.009, 0.064, 0.046), absorb), jade * 0.9);
	// Ánh sáng xuyên lưng sóng: đỉnh sóng sáng hơn, loang màu lớn theo mảng nước.
	float patches = texture(foam_noise, p * 0.0017 + t * 0.05).r;
	col *= 0.86 + 0.28 * patches;
	col += shallow_color * 0.22 * (1.0 - murk) * smoothstep(0.15, 0.8, crest) * absorb;

#ifndef PBR_FAST
	// Khúc xạ đáy cát ở chỗ nông.
	vec2 refr_uv = SCREEN_UV + nrm.xy * 0.02 * (1.0 - calm);
	float refr_depth = texture(DEPTH_TEXTURE, refr_uv).r;
	vec4 refr_view = INV_PROJECTION_MATRIX * vec4(refr_uv * 2.0 - 1.0, refr_depth, 1.0);
	if (refr_view.z / refr_view.w > VERTEX.z) refr_uv = SCREEN_UV; // không lấy vật phía trên mặt nước
	vec3 under = textureLod(SCREEN_TEXTURE, refr_uv, 0.0).rgb;
	col = mix(under * shallow_color * 1.6, col, clamp(absorb * 1.25, 0.0, 1.0));
#else
	col = mix(mix(vec3(0.42, 0.44, 0.32) * shallow_color * 2.2, vec3(0.135, 0.115, 0.070), murk), col, clamp(absorb * 1.25 + 0.15, 0.0, 1.0)); // đáy cát chỗ nông, không cần chép ảnh màn hình
#endif

	// Bọt dọc bờ: khi nước rất nông, có nhịp sóng vỗ.
	float fn = texture(foam_noise, p * 0.08 + vec2(t * 3.0, 0.0)).r;
	float ff = texture(foam_noise, p * 0.42 - vec2(0.0, t * 5.0)).r; // lỗ bọt nhỏ
	float shore = 1.0 - smoothstep(0.0, mix(foam_depth, 0.16, murk), water_depth);
	float pulse = 0.5 + 0.5 * sin(TIME * 0.9 + water_depth * 5.0 + fn * 5.0);
	float lace = smoothstep(0.40, 0.62, ff * 0.65 + fn * 0.35);
	float foam = shore * smoothstep(0.35, 0.95, pulse * 0.7 + shore * 0.45) * mix(lace, 1.0, smoothstep(0.75, 1.0, shore));
	foam = max(foam, smoothstep(0.62, 0.95, crest) * smoothstep(0.55, 0.7, fn) * lace * 0.35 * step(1.0, water_depth)); // bọt đỉnh sóng thưa
	foam *= (1.0 - calm) * (1.0 - 0.9 * still);
	col = mix(col, mix(foam_color, vec3(0.55, 0.54, 0.46), murk), foam * mix(0.85, 0.5, murk));

	ALBEDO = col * (1.0 - 0.75 * night);
	ROUGHNESS = mix(mix(0.05, 0.12, calm), 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = mix(mirror, mirror * 0.57, jade);
	ALPHA = 1.0;
}
