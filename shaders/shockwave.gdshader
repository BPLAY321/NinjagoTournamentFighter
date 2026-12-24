shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A radial blast on the floor: a bright rim, spokes of dust behind it and a flash in the middle.

uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 17.13) * 43758.5453);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float turn = atan(at.y, at.x) / TAU + 0.5;
	float front = mix(0.12, 0.93, progress);
	float thick = mix(0.20, 0.045, progress);
	float rim = smoothstep(front - thick, front - thick * 0.25, r) * (1.0 - smoothstep(front, front + 0.045, r));
	float cell = floor(turn * 46.0);
	float across = abs(fract(turn * 46.0) - 0.5) * 2.0;
	float length_of = mix(0.35, 0.95, hash(cell));
	float spokes = (1.0 - smoothstep(0.25, 0.95, across)) * smoothstep(front * length_of * 0.55, front, r) * (1.0 - step(front, r));
	float flash = exp(-r * r * 9.0) * (1.0 - smoothstep(0.0, 0.45, progress));
	float fade = 1.0 - smoothstep(0.35, 1.0, progress);
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(rim * 0.6 + flash, 0.0, 1.0));
	ALPHA = clamp(rim * 1.0 + spokes * 0.45 + flash, 0.0, 1.0) * fade * tint.a * (1.0 - step(0.99, r));
}
