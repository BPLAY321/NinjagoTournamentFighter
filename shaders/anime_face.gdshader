shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, shadows_disabled, depth_draw_never;
// Colours in the face masks baked by tools/bake_faces.py. Lies just above the skin and takes
// the same two-step light, so the eyes sit in the shadow of the fringe with the rest of the face.

uniform sampler2D masks : filter_linear_mipmap, repeat_disable;
uniform vec3 eye_color : source_color = vec3(0.3, 0.5, 0.8);
uniform vec3 brow_color : source_color = vec3(0.2, 0.1, 0.1);
uniform vec3 skin_color : source_color = vec3(0.95, 0.82, 0.74);
uniform vec3 shade_tint : source_color = vec3(0.74, 0.56, 0.68);
uniform float eye_glow = 0.35;

instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 aura_color : source_color = vec4(1.0, 0.9, 0.7, 0.0);
instance uniform float shut : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 at = clamp(UV, vec2(0.004), vec2(0.996)) * 0.5;
	vec3 eye = texture(masks, at).rgb;
	vec3 line = texture(masks, at + vec2(0.5, 0.0)).rgb;
	vec3 soft = texture(masks, at + vec2(0.0, 0.5)).rgb;
	vec2 closed = texture(masks, at + vec2(0.5, 0.5)).rg;
	float open = 1.0 - step(0.5, shut);

	vec3 ink_tone = mix(brow_color * 0.16, vec3(0.016, 0.008, 0.014), 0.55);
	float ink = mix(closed.r, line.r, open);
	float white = eye.r * open;
	float iris = eye.g * open;
	float shine = line.g * open;

	// Skin marks are painted as a darker, redder skin.
	float mark = max(soft.r, closed.g * (1.0 - open));
	vec3 tone = skin_color * vec3(0.80, 0.50, 0.50);
	float cover = mark * 0.75;
	tone = mix(tone, skin_color * vec3(1.0, 0.42, 0.42), soft.b * (1.0 - cover));
	cover = max(cover, soft.b * 0.34);
	tone = mix(tone, skin_color * vec3(0.30, 0.09, 0.11), soft.g);
	cover = max(cover, soft.g * 0.9);

	// The fringe throws a soft-edged shadow over the brow.
	float fringe = 1.0 - smoothstep(0.10, 0.27, UV.y + sin(UV.x * 34.0) * 0.022 + sin(UV.x * 61.0) * 0.010);
	tone = mix(tone, skin_color * vec3(0.72, 0.50, 0.58), fringe * (1.0 - cover));
	cover = max(cover, fringe * 0.42);

	vec3 ball = mix(vec3(0.50, 0.47, 0.66), vec3(0.98, 0.97, 1.0), eye.b);
	vec3 dark = eye_color * eye_color * 0.10 + ink_tone * 0.4;
	vec3 lit = mix(eye_color, eye_color * 1.5 + vec3(0.10), smoothstep(0.55, 1.0, eye.b));
	// The iris runs through three tones: ink at the lid, its own colour, and a paler cousin
	// turned a little round the colour wheel where the light pools at the bottom.
	vec3 pool = mix(eye_color.rgb, eye_color.brg, 0.30) * 0.9 + vec3(0.30, 0.26, 0.28);
	lit = mix(lit, pool, smoothstep(0.72, 0.96, eye.b) * 0.75);
	vec3 ring = mix(dark, lit, smoothstep(0.04, 0.80, eye.b));
	vec3 seen = mix(ball, ring, iris);
	seen = mix(seen, vec3(1.0), shine);
	tone = mix(tone, seen, white);
	cover = max(cover, white);
	tone = mix(tone, brow_color * 0.55, line.b);
	cover = max(cover, line.b * 0.95);
	tone = mix(tone, ink_tone, ink);
	cover = max(cover, ink);

	ALBEDO = tone * (1.0 - flash);
	EMISSION = (seen * iris * eye.b * eye_glow + vec3(1.0) * shine * 0.55) * (1.0 - ink) + vec3(1.0, 0.96, 0.9) * flash;
	ALPHA = clamp(cover, 0.0, 1.0);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.02, 0.10, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += mix(shade_tint, vec3(1.0), lit) * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += smoothstep(0.1, 0.2, clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
