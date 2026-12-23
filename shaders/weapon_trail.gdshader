shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Ribbon behind a swinging weapon. UV.x runs from the fresh end (0) to the tail (1),
// UV.y from the grip side (0) to the tip (1).

uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.2, 1.0);

void fragment() {
	float life = 1.0 - UV.x;
	float edge = smoothstep(0.0, 0.55, UV.y);
	float core = smoothstep(0.80, 0.97, UV.y) * life;
	float streak = 0.72 + 0.28 * sin(UV.y * 38.0 + UV.x * 9.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), core * 0.85);
	ALPHA = life * life * edge * mix(streak, 1.0, core) * tint.a;
}
