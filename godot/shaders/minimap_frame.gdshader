shader_type canvas_item;
// Khung minimap: bốn góc vát, góc trên trái và dưới phải vát sâu; viền đôi chuyển màu từ xanh vịnh sang vàng cát.
uniform vec2 size = vec2(270.0, 170.0);
uniform float cut = 24.0; // góc trên trái, dưới phải
uniform float nick = 6.0; // hai góc còn lại
uniform float unit = 1.0;
uniform float opacity = 0.9;
uniform vec3 bay : source_color = vec3(0.25, 0.80, 0.74);
uniform vec3 sand : source_color = vec3(1.0, 0.80, 0.47);
uniform vec3 ink : source_color = vec3(0.06, 0.09, 0.13);

void fragment() {
	vec2 p = UV * size - size * 0.5;
	vec2 q = abs(p) - size * 0.5;
	float c = p.x * p.y > 0.0 ? cut : nick;
	float d = max(max(q.x, q.y), (q.x + q.y + c) * 0.7071); // khoảng cách tới mép, âm là ở trong
	float inside = clamp(-d, 0.0, 1.0);
	float band = clamp(d + 2.6 * unit + 0.5, 0.0, 1.0); // viền ngoài
	float gap = clamp(d + 4.6 * unit + 0.5, 0.0, 1.0); // khe tối
	float hair = clamp(d + 5.5 * unit + 0.5, 0.0, 1.0); // nét mảnh bên trong
	vec3 rim = mix(bay, sand, smoothstep(0.1, 0.9, (UV.x + UV.y) * 0.5));
	vec3 col = texture(TEXTURE, UV).rgb * mix(1.0, 0.82, smoothstep(-26.0 * unit, -5.0 * unit, d));
	col = mix(col, rim, hair * 0.45);
	col = mix(col, ink, gap);
	col = mix(col, rim, band);
	COLOR = vec4(col, inside * mix(opacity, 1.0, band));
}
