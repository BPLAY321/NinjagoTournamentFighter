shader_type sky;
// Night over the ruins: a deep gradient, drifting cloud banks, stars, and a pale broken ring of
// light where the sun ought to be. No TIME here, so the reflections are only worked out once.

uniform vec3 top : source_color = vec3(0.03, 0.04, 0.10);
uniform vec3 horizon : source_color = vec3(0.25, 0.17, 0.33);
uniform vec3 glow_color : source_color = vec3(1.0, 0.75, 0.50);
uniform vec3 ring_direction = vec3(-0.30, 0.42, -1.0);
uniform float ring_size = 0.17;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float clouds(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 4.0) * 0.28 + noise(p * 4.3 + 9.0) * 0.15 + noise(p * 9.0) * 0.07;
}

void sky() {
	vec3 way = normalize(EYEDIR);
	float up = clamp(way.y, -1.0, 1.0);
	vec3 tone = mix(horizon, top, smoothstep(-0.05, 0.62, up));
	tone = mix(tone, horizon * 1.25 + glow_color * 0.05, exp(-abs(up) * 9.0) * 0.6);
	if (up < 0.0) {
		tone = mix(tone, top * 0.5, smoothstep(0.0, -0.4, up));
	}
	vec3 center = normalize(ring_direction);
	float away = acos(clamp(dot(way, center), -1.0, 1.0));
	if (up > 0.0) {
		vec2 plane = way.xz / (up + 0.22);
		float bank = smoothstep(0.42, 0.78, clouds(plane * 1.4 + vec2(3.0, 1.0)));
		vec2 grid = way.xz / (1.0 + up) * 90.0;
		vec2 cell = floor(grid);
		float chance = hash(cell);
		float star = step(0.955, chance) * smoothstep(0.32, 0.0, length(fract(grid) - 0.5)) * (chance - 0.955) * 22.0;
		tone += vec3(0.85, 0.90, 1.0) * star * smoothstep(0.05, 0.35, up) * (1.0 - bank);
		vec3 lit = mix(horizon * 0.9, glow_color, exp(-away * 2.4) * 0.55);
		tone = mix(tone, lit * 0.55 + top * 0.3, bank * 0.55 * smoothstep(0.02, 0.25, up));
	}
	// The ring: a thin bright circle with a piece missing, and a wide soft glow.
	vec3 side = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
	vec3 rise = cross(side, center);
	float turn = atan(dot(way, side), dot(way, rise));
	float whole = smoothstep(0.25, 0.45, abs(turn - 0.9));
	float edge = exp(-pow((away - ring_size) * 120.0, 2.0)) * (0.35 + 0.65 * whole);
	float inner = exp(-pow((away - ring_size * 0.90) * 260.0, 2.0)) * 0.35 * whole;
	tone += glow_color * (edge * 1.5 + inner + exp(-away * 5.5) * 0.22 + exp(-abs(away - ring_size) * 26.0) * 0.20);
	tone = mix(tone, top * 0.7, (1.0 - smoothstep(ring_size * 0.86, ring_size * 0.90, away)) * 0.55);
	COLOR = tone;
}
