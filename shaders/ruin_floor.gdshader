shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Worn flagstones laid in rings, faintly wet: they mirror the sky and the lamps round the rim.
// Circles of light and turning glyphs are drawn between the stones.

uniform vec3 stone : source_color = vec3(0.30, 0.26, 0.34);
uniform vec3 light_color : source_color = vec3(1.0, 0.62, 0.28);
uniform float radius = 16.6;
uniform float lamp_ring = 16.2;
uniform float lamp_height = 3.3;
uniform float energy = 1.0;
uniform float shine = 1.0;

varying vec3 at;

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

float band(float value, float middle, float half_width, float soft) {
	return 1.0 - smoothstep(half_width, half_width + soft, abs(value - middle));
}

// A ring of simple glyphs made of short strokes; `turn` runs 0 to 1 round the ring.
float glyphs(float turn, float r, float from, float to, float count) {
	float cell = turn * count;
	vec2 local = vec2(fract(cell), (r - from) / (to - from));
	if (local.y < 0.0 || local.y > 1.0) {
		return 0.0;
	}
	float id = floor(cell);
	vec2 grid = local * vec2(4.0, 5.0);
	vec2 box = floor(grid);
	if (box.x < 0.5 || box.x > 2.5) {
		return 0.0;
	}
	float on = step(0.46, hash(vec2(id * 3.7 + box.x * 1.3, box.y * 2.1 + id)));
	vec2 inner = abs(fract(grid) - 0.5);
	return on * (1.0 - smoothstep(0.30, 0.46, max(inner.x, inner.y)));
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float r = length(at.xz);
	float turn = atan(at.x, at.z) / TAU + 0.5;
	// Stones: courses of 1.5 m, each split into slabs, joints wandering a little.
	float wobble = (noise(at.xz * 1.7) - 0.5) * 0.10;
	float course = floor((r + wobble) / 1.5);
	float slabs = max(5.0, floor((course + 0.6) * 5.2));
	float along = turn * slabs + hash(vec2(course, 3.0));
	float slab = hash(vec2(course * 7.1, floor(mod(along, slabs))));
	float joint_r = abs(fract((r + wobble) / 1.5) - 0.5) * 1.5;
	float joint_a = abs(fract(along) - 0.5) * (r * TAU / slabs);
	float edge_r = 0.75 - joint_r;
	float edge_a = 0.5 * r * TAU / slabs - joint_a;
	float joint = 1.0 - smoothstep(0.015, 0.060, min(edge_r, edge_a));
	float bevel = 1.0 - smoothstep(0.05, 0.16, min(edge_r, edge_a));
	float wear = noise(at.xz * 3.1) * 0.6 + noise(at.xz * 11.0) * 0.4;
	// Cracks: thin contour lines of a noise field, only here and there.
	float field = noise(at.xz * 0.9 + 7.0) + noise(at.xz * 2.3) * 0.45;
	float crack = (1.0 - smoothstep(0.0, 0.022, abs(field - 0.72))) * smoothstep(0.45, 0.70, noise(at.xz * 0.33 + 3.0));

	vec3 tone = stone * mix(0.62, 1.12, slab) * mix(0.80, 1.10, wear);
	tone = mix(tone, stone * 1.35, bevel * 0.25);
	tone = mix(tone, stone * 0.16, max(joint * 0.85, crack * 0.75));

	// Energy: three circles, two bands of glyphs that turn against each other, eight spokes.
	float pulse = 0.78 + 0.22 * sin(TIME * 1.6 - r * 0.9);
	float lines = band(r, 9.0, 0.045, 0.03) + band(r, 9.34, 0.018, 0.02) + band(r, 3.2, 0.040, 0.03) + band(r, 4.25, 0.022, 0.02) + band(r, 14.6, 0.05, 0.03);
	float marks = glyphs(fract(turn + TIME * 0.006), r, 3.36, 4.10, 28.0) + glyphs(fract(turn - TIME * 0.0035), r, 8.10, 8.86, 64.0) * 0.8;
	float spoke = abs(fract(turn * 8.0) - 0.5) * r * TAU / 8.0;
	float rays = (1.0 - smoothstep(0.018, 0.05, spoke)) * step(4.25, r) * step(r, 9.0) * step(0.5, fract(r * 1.1)) * 0.8;
	// The mark in the middle: a lantern flame inside a hexagon.
	vec2 p = at.xz;
	float hexagon = max(abs(p.x) * 0.866 + abs(p.y) * 0.5, abs(p.y));
	float emblem = band(hexagon, 1.55, 0.05, 0.03) + band(hexagon, 1.32, 0.018, 0.02);
	vec2 q = vec2(p.x, -p.y) * 1.1;
	float drop = length(vec2(q.x * (1.0 + 0.9 * smoothstep(-0.3, 0.9, q.y)), q.y + 0.15)) - 0.52;
	emblem += (1.0 - smoothstep(0.02, 0.05, abs(drop)) ) + (1.0 - smoothstep(-0.30, -0.10, drop)) * 0.5;
	float lit = clamp(lines + marks + rays + emblem, 0.0, 1.0);
	float halo = exp(-abs(r - 9.0) * 3.2) + exp(-abs(r - 3.6) * 2.4) * 0.8 + exp(-r * 1.3) * 0.7;
	float fissures = crack * smoothstep(0.55, 0.8, noise(at.xz * 0.5 + 11.0)) * 0.7;

	// Lamps on the rim, stretched towards the eye like lights on wet stone.
	vec3 world_at = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_at);
	vec3 bounce = reflect(-to_eye, normalize(vec3((noise(at.xz * 6.0) - 0.5) * 0.07, 1.0, (noise(at.xz * 6.0 + 9.0) - 0.5) * 0.07)));
	float mirrored = 0.0;
	for (int i = 0; i < 6; i++) {
		float a = TAU * (float(i) + 1.5) / 8.0;
		vec3 lamp = vec3(sin(a) * lamp_ring, lamp_height, cos(a) * lamp_ring) - world_at;
		vec3 way = normalize(lamp);
		// Narrow sideways, long up and down.
		float across = length(normalize(bounce.xz + 1e-4) - normalize(way.xz + 1e-4));
		float upright = abs(bounce.y - way.y);
		mirrored += exp(-across * across * 260.0) * exp(-upright * upright * 14.0);
	}
	float wet = (1.0 - joint) * mix(0.35, 1.0, smoothstep(0.35, 0.75, noise(at.xz * 0.8 + 21.0)));

	ALBEDO = tone;
	ROUGHNESS = mix(0.80, 0.26, wet * shine);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	EMISSION = light_color * energy * pulse * (lit * 1.7 + halo * 0.055 + fissures);
	EMISSION += light_color * mirrored * wet * shine * 0.42;
	// The ring falls into darkness at its broken edge.
	float brim = smoothstep(radius - 1.2, radius, r + (noise(at.xz * 2.0) - 0.5) * 0.8);
	ALBEDO *= 1.0 - brim * 0.6;
}
