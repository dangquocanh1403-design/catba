shader_type canvas_item;
// Viền đen hai vòng tròn của ống nhòm.
void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (UV - 0.5) * vec2(size.x / size.y, 1.0);
	float d = min(length(p - vec2(-0.27, 0.0)), length(p - vec2(0.27, 0.0)));
	float dark = smoothstep(0.44, 0.475, d);
	float haze = smoothstep(0.25, 0.46, d) * 0.35;
	COLOR = vec4(0.0, 0.0, 0.0, max(dark, haze));
}
