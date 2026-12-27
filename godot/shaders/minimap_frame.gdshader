shader_type canvas_item;
// Bo góc và viền sáng mảnh cho khung minimap.
uniform vec2 size = vec2(280.0, 156.0);
uniform float radius = 12.0;
uniform float line = 1.4;
uniform float opacity = 0.88;

void fragment() {
	vec2 q = abs(UV * size - size * 0.5) - size * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float inside = clamp(0.5 - d, 0.0, 1.0);
	float edge = clamp(d + line + 0.5, 0.0, 1.0);
	vec3 c = texture(TEXTURE, UV).rgb * mix(1.0, 0.8, smoothstep(-26.0, 0.0, d));
	COLOR = vec4(mix(c, vec3(0.74, 0.74, 0.84), edge * 0.75), inside * mix(opacity, 0.95, edge));
}
