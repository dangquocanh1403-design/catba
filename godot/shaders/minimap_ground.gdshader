shader_type canvas_item;
// Nền minimap từ data/minimap_*.png (tools/minimap.py): R = khoảng cách tới mép nước, G = sáng tối sườn núi, B = độ cao.
uniform vec3 sea : source_color = vec3(0.105, 0.155, 0.27);
uniform vec3 shore : source_color = vec3(0.17, 0.26, 0.38);
uniform vec3 land : source_color = vec3(0.235, 0.25, 0.36);
uniform vec3 hill : source_color = vec3(0.20, 0.29, 0.32);
uniform float reach = 40.0; // m ứng với R = 0 hoặc 1
uniform float metres_per_pixel = 0.7;

void fragment() {
	vec3 t = texture(TEXTURE, UV).rgb;
	float d = (t.r - 0.5) * 2.0 * reach;
	float on = clamp(d / max(metres_per_pixel, 0.3) + 0.5, 0.0, 1.0);
	float high = smoothstep(0.03, 0.22, t.b);
	vec3 ground = mix(land, hill, high) * (1.0 + (t.g - 0.53) * 0.75);
	vec3 water = mix(sea, shore, clamp(1.0 + d / 28.0, 0.0, 1.0));
	COLOR = vec4(mix(water, ground, on), 1.0);
}
