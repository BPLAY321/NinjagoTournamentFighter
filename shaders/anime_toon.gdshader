shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, shadows_disabled;
// Two-step cel shading for characters. Everything a part needs travels with its vertices:
//   COLOR.rgb  paint colour (sRGB)       UV.x  finish: 0 cloth, 0.25 skin, 0.5 hair, 1 metal
//   COLOR.a    outline width             UV.y  glow: 0 none, 1 fully self-lit
//   UV2        place on the weave        CUSTOM0.r  weave (32 and up: a badge)   .g  do not repeat it upwards

uniform vec3 shade_tint : source_color = vec3(0.60, 0.50, 0.76);
uniform vec3 deep_tint : source_color = vec3(0.40, 0.32, 0.60);
uniform vec3 skin_shade : source_color = vec3(0.86, 0.62, 0.70);
uniform vec3 skin_edge : source_color = vec3(1.0, 0.58, 0.46);
uniform vec3 rim_color : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 back_color : source_color = vec3(0.55, 0.72, 1.0);
uniform float rim_strength = 0.55;
uniform float glow_strength = 1.9;

instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 aura_color : source_color = vec4(1.0, 0.9, 0.7, 0.0);
// Thread and metal of the woven borders and badges.
instance uniform vec4 trim_color : source_color = vec4(0.80, 0.62, 0.30, 1.0);

// See tools/bake_fabrics.py for what the channels mean.
uniform sampler2DArray weaves : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray emblems : filter_linear_mipmap, repeat_disable;

varying vec3 paint;
varying vec3 model_at;
varying flat vec2 weave;
// Written per pixel: how much of it is metal thread.
varying float gilt;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float is_hair(float finish) {
	return step(0.38, finish) * (1.0 - step(0.7, finish));
}

float is_skin(float finish) {
	return step(0.12, finish) * (1.0 - step(0.38, finish));
}

void vertex() {
	paint = to_linear(COLOR.rgb);
	model_at = VERTEX;
	weave = vec2(floor(CUSTOM0.r * 255.0 + 0.5), CUSTOM0.g);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	float edge = 1.0 - facing;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// Two crisp rims: warm on edges that face the sky, cool on the side turned from the lamp.
	float sky = smoothstep(0.58, 0.66, edge) * smoothstep(-0.25, 0.45, dot(n, up));
	float back = smoothstep(0.66, 0.74, edge) * smoothstep(0.15, 0.55, -n.x);
	vec3 rim_tone = mix(rim_color, aura_color.rgb, aura_color.a);
	vec3 back_tone = mix(back_color, aura_color.rgb, aura_color.a);

	float hair = is_hair(UV.x);
	// A halo of light round the crown. Its edge is broken into strands, and a second, thinner
	// band sits below it.
	float strand = sin(atan(model_at.x, model_at.z) * 31.0) * 0.5 + sin(atan(model_at.x, model_at.z) * 73.0 + 1.7) * 0.3;
	float height = dot(n, up) + strand * 0.055;
	float halo = smoothstep(0.40, 0.45, height) * (1.0 - smoothstep(0.57, 0.62, height));
	float second = smoothstep(0.24, 0.27, height) * (1.0 - smoothstep(0.30, 0.33, height)) * 0.45;
	halo = max(halo, second) * hair * smoothstep(0.15, 0.55, facing);

	vec3 dye = paint;
	gilt = 0.0;
	if (weave.x > 31.5) {
		vec2 badge = texture(emblems, vec3(UV2.x, 1.0 - UV2.y, weave.x - 32.0)).rg;
		dye = mix(dye * (1.0 - 0.55 * badge.g), trim_color.rgb, badge.r);
		gilt = badge.r;
	} else if (weave.x > 0.5) {
		float climb = weave.y > 0.5 ? min(UV2.y, 0.97) : UV2.y;
		vec3 cloth = texture(weaves, vec3(UV2.x, 1.0 - climb, weave.x)).rgb;
		dye = dye * (cloth.r * 2.0) * (1.0 - 0.62 * cloth.b);
		dye = mix(dye, trim_color.rgb, cloth.g);
		gilt = cloth.g;
	}

	ALBEDO = mix(dye, dye * 1.35 + vec3(0.12), halo * 0.8);
	EMISSION = dye * UV.y * glow_strength;
	EMISSION += rim_tone * sky * (rim_strength + aura_color.a * 0.5) * (0.22 + paint * 0.9);
	EMISSION += back_tone * back * (rim_strength * 0.75 + aura_color.a * 0.4) * (0.16 + paint * 0.7);
	EMISSION = mix(EMISSION, vec3(1.0, 0.96, 0.9), flash);
	ALBEDO *= 1.0 - flash;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
}

void light() {
	float skin = is_skin(UV.x);
	if (LIGHT_IS_DIRECTIONAL) {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(0.02, 0.09, ndl);
		float core = smoothstep(-0.52, -0.44, ndl);
		vec3 shade = mix(mix(deep_tint, shade_tint, core), skin_shade * mix(vec3(0.82, 0.78, 0.90), vec3(1.0), core), skin);
		// Skin glows red where light turns to shadow; cloth keeps a soft falloff inside the lit side.
		vec3 bright = mix(vec3(0.90, 0.87, 0.95), vec3(1.0), smoothstep(0.10, 0.62, ndl));
		bright = mix(bright, vec3(1.0), skin);
		vec3 tone = mix(shade, bright, lit);
		float turn = smoothstep(-0.05, 0.03, ndl) * (1.0 - smoothstep(0.08, 0.20, ndl));
		tone = mix(tone, skin_edge, turn * skin * 0.55);
		DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;
		vec3 h = normalize(LIGHT + VIEW);
		float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float metal = max(step(0.7, UV.x), gilt * 0.8);
		// Metal: a hard glint, a broad sheen, and the dark band a polished plate shows.
		float glint = smoothstep(0.93, 0.95, ndh);
		float sheen = smoothstep(0.60, 0.66, ndh) * 0.38;
		float dark = smoothstep(0.30, 0.36, ndh) * (1.0 - smoothstep(0.48, 0.54, ndh)) * 0.30;
		DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI * metal * (glint * 1.6 + sheen - dark);
	} else {
		float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		DIFFUSE_LIGHT += smoothstep(0.1, 0.2, ndl) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
