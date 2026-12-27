shader_type canvas_item;
// Nhà, đường trên minimap. UV = hướng ngang của mép đường: nới thêm `grow` mét để đường không mất khi thu nhỏ.
uniform float grow = 0.0;

void vertex() {
	VERTEX += UV * grow;
}

void fragment() {
	COLOR = vec4(COLOR.rgb, 1.0);
}
