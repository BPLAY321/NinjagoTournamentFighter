shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Ribbon behind a swinging weapon. UV.x runs from the fresh end (0) to the tail (1),
// UV.y from the grip side (0) to the tip (1). White-hot along the edge, the element's colour
// behind it, torn into streaks as it fades.

uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform vec4 deep : source_color = vec4(0.8, 0.2, 0.1, 1.0);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float grain(float x) {
	float i = floor(x);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, fract(x)));
}

void fragment() {
	float life = 1.0 - UV.x;
	float torn = grain(UV.y * 17.0 + 3.0) * 0.6 + grain(UV.y * 41.0) * 0.4;
	float alive = smoothstep(torn * 0.85, torn * 0.85 + 0.25, life + 0.12);
	float body = smoothstep(0.0, 0.65, UV.y);
	float core = smoothstep(0.78, 0.95, UV.y) * (1.0 - smoothstep(0.985, 1.0, UV.y)) * life;
	vec3 tone = mix(deep.rgb, tint.rgb, clamp(UV.y * 0.9 + life * 0.3, 0.0, 1.0));
	ALBEDO = mix(tone, vec3(1.0), core * 0.9);
	ALPHA = clamp((body * body * 0.75 + core) * alive * life, 0.0, 1.0) * tint.a;
}
