shader_type spatial;
// Phao tròn (scripts/bathers.gd): múi màu xen múi trắng, màu lấy theo từng chiếc (COLOR); phao đen (ruột xe) thì trơn.
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float w = fract((atan(at.z, at.x) / TAU + 0.5) * 6.0);
	float edge = fwidth(at.x) + fwidth(at.z);
	float white = smoothstep(0.62, 0.62 + edge * 2.0, w) * (1.0 - smoothstep(1.0 - edge * 2.0, 1.0, w));
	ALBEDO = mix(c, vec3(0.86), white * step(0.05, dot(c, vec3(0.33))));
	ROUGHNESS = 0.32;
	SPECULAR = 0.5;
}
