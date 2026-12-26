shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Black volcanic glass: glossy facets, veins of light in the cracks and a cold rim.
// Floating pieces bob and turn slowly (`drift`), each to its own time.

uniform vec3 stone : source_color = vec3(0.040, 0.036, 0.062);
uniform vec3 vein_color : source_color = vec3(1.0, 0.55, 0.25);
uniform vec3 rim_color : source_color = vec3(0.55, 0.65, 1.0);
uniform float vein_energy = 1.6;
uniform float drift = 0.0;
uniform float runes = 0.0;

varying vec3 at;
varying vec3 facet;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
	facet = NORMAL;
	float own = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 0.9;
	float turn = sin(TIME * 0.21 + own) * 0.5 * drift;
	mat2 spin = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn)));
	VERTEX.xz = spin * VERTEX.xz;
	NORMAL.xz = spin * NORMAL.xz;
	VERTEX.y += sin(TIME * 0.7 + own) * 0.28 * drift;
}

void fragment() {
	float field = noise(at * 1.15) + noise(at * 2.9) * 0.45;
	float line = 1.0 - smoothstep(0.0, 0.030, abs(field - 0.70));
	float glow = (1.0 - smoothstep(0.0, 0.10, abs(field - 0.70))) * 0.09;
	float alive = smoothstep(0.35, 0.70, noise(at * 0.45 + 5.0)) * (0.75 + 0.25 * sin(TIME * 1.3 + at.y));
	float carved = 0.0;
	if (runes > 0.5) {
		// Two columns of strokes down the broad faces.
		vec2 face = abs(facet.x) > abs(facet.z) ? at.zy : at.xy;
		vec2 grid = face * vec2(5.5, 5.5);
		vec2 box = floor(grid);
		vec2 inner = abs(fract(grid) - 0.5);
		float on = step(0.52, hash(vec3(box, 2.0))) * step(abs(face.x), 0.36);
		carved = on * (1.0 - smoothstep(0.28, 0.42, max(inner.x * 1.4, inner.y))) * (0.65 + 0.35 * sin(TIME * 0.9 + box.y * 0.8));
	}
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0);
	ALBEDO = stone * mix(0.7, 1.35, noise(at * 5.0)) * (1.0 - line * 0.6);
	ROUGHNESS = mix(0.34, 0.55, noise(at * 3.0 + 2.0));
	SPECULAR = 0.45;
	EMISSION = vein_color * vein_energy * ((line + glow) * alive + carved * 1.1) + rim_color * rim * 0.35;
}
