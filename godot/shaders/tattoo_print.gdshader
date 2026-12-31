shader_type canvas_item;
// In một hình xăm lên bản đồ uv của da. UV: tọa độ trong hình; vòng quanh tay chân thì lặp theo chiều ngang.
uniform sampler2D art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool ring = false;

void fragment() {
	vec4 c = texture(art, UV);
	if (UV.y < 0.0 || UV.y > 1.0 || (!ring && (UV.x < 0.0 || UV.x > 1.0))) {
		c.a = 0.0;
	}
	COLOR = c;
}
