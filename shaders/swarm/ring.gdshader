shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Circles on the ground, all drawn in one call. INSTANCE_CUSTOM: birth, duration, seed,
// and what it is: 0 a wave running outwards, 1 a warning that fills up, 2 frost, 3 embers that stay.

uniform float now = 0.0;

varying flat vec4 tint;
varying flat vec3 life;

float hash(float n) {
	return fract(sin(n * 91.345) * 43758.5453);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(cell.x + cell.y * 57.0);
	float b = hash(cell.x + 1.0 + cell.y * 57.0);
	float c = hash(cell.x + (cell.y + 1.0) * 57.0);
	float d = hash(cell.x + 1.0 + (cell.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	float progress = (now - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.001);
	life = vec3(progress, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w);
	tint = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	if (progress < 0.0 || progress > 1.0) {
		VERTEX = vec3(0.0, -500.0, 0.0);
	}
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float turn = atan(at.y, at.x) / TAU + 0.5;
	float progress = life.x;
	float alpha = 0.0;
	vec3 color = tint.rgb;
	if (life.z < 0.5) {
		float front = mix(0.15, 0.95, 1.0 - pow(1.0 - progress, 2.2));
		float rim = smoothstep(front - 0.16, front - 0.02, r) * (1.0 - smoothstep(front, front + 0.04, r));
		float cell = floor(turn * 32.0);
		float spokes = smoothstep(front * hash(cell + life.y) * 0.7, front, r) * step(r, front) * step(0.45, hash(cell * 3.1 + life.y));
		alpha = (rim + spokes * 0.35) * (1.0 - smoothstep(0.45, 1.0, progress));
		color = mix(color, vec3(1.0), rim * 0.4);
	} else if (life.z < 1.5) {
		float rim = smoothstep(0.90, 0.94, r) * (1.0 - smoothstep(0.97, 0.995, r));
		alpha = rim * 0.9 + (1.0 - smoothstep(progress - 0.03, progress, r)) * 0.30;
	} else if (life.z < 2.5) {
		float front = min(progress * 3.2, 0.96);
		float branch = abs(fract(turn * 9.0 + sin(r * 13.0 + life.y) * 0.05) - 0.5) * 2.0;
		float ice = smoothstep(0.80, 0.97, 1.0 - branch * 0.8 + 0.15 * sin(r * 40.0));
		float rim = smoothstep(front - 0.08, front - 0.01, r) * (1.0 - smoothstep(front, front + 0.03, r));
		alpha = (rim + ice * step(r, front) * 0.8 + 0.14 * step(r, front)) * (1.0 - smoothstep(0.35, 1.0, progress));
	} else {
		// Cracked ground: thin glowing seams that breathe, go out from the edge, and leave coals.
		vec2 on = at * 5.0 + life.y * 7.0;
		float rough = grain(on) * 0.65 + grain(on * 2.3) * 0.35;
		float seam = 1.0 - smoothstep(0.012, 0.075, abs(rough - 0.5));
		float coal = smoothstep(0.70, 0.86, grain(on * 3.1 + 4.0));
		float breath = 0.7 + 0.3 * sin(now * 5.0 + rough * 18.0);
		float edge = 1.0 - smoothstep(0.55, 0.96, r + (rough - 0.5) * 0.35 + progress * 0.25);
		alpha = ((seam + coal * 0.55) * breath + 0.07) * edge * smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.65, 1.0, progress));
		color = mix(color, vec3(1.0, 0.72, 0.32), seam * edge * 0.55);
	}
	ALBEDO = color;
	ALPHA = clamp(alpha * tint.a * (1.0 - step(0.995, r)), 0.0, 1.0);
}
