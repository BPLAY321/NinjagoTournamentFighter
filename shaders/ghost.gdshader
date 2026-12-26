shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Translucent copy of a fighter left behind by a dash: bright at the edges, clear in the middle.

uniform vec4 tint : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), edge * edge * 0.45);
	ALPHA = (0.10 + pow(edge, 1.6) * 0.9) * strength * tint.a;
}
