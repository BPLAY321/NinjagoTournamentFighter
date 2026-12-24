shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The rush of air round a thrust: a hollow spindle of light that shoots off the point.
// The mesh is a unit cylinder; VERTEX.y runs from -0.5 (grip) to 0.5 (point).

uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;

varying float along;

void vertex() {
	along = VERTEX.y + 0.5;
	float girth = sin(3.14159 * pow(along, 0.45)) * mix(0.55, 1.25, progress);
	VERTEX.xz *= girth;
}

void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float head = smoothstep(progress - 0.35, progress + 0.25, along);
	float lines = 0.55 + 0.45 * sin(UV.x * 62.0 + along * 5.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), edge * edge * 0.6);
	ALPHA = pow(edge, 1.5) * head * lines * (1.0 - progress) * smoothstep(0.0, 0.2, along) * tint.a;
}
