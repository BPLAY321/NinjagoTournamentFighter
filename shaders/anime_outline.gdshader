shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, ambient_light_disabled;
// Inverted hull. TANGENT holds a smoothed outward direction, so hard edges never split open,
// and COLOR.a scales the line, down to nothing on eyes and other painted details.

uniform float width = 0.0085;
uniform float darken = 0.24;
uniform vec3 ink : source_color = vec3(0.07, 0.04, 0.10);

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

varying vec3 line_color;

void vertex() {
	// Grow slightly with distance so the line keeps its weight on a small screen.
	float distance_to_camera = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float grow = clamp(distance_to_camera * 0.16, 0.5, 2.2);
	VERTEX += normalize(TANGENT) * width * grow * COLOR.a;
	line_color = mix(ink, to_linear(COLOR.rgb) * darken, 0.55);
	if (COLOR.a < 0.02) {
		VERTEX = vec3(0.0, -200.0, 0.0);
	}
}

void fragment() {
	ALBEDO = line_color;
}
