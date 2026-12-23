shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, shadows_disabled;
// Two-step cel shading for characters. Everything a part needs travels with its vertices:
//   COLOR.rgb  paint colour (sRGB)       UV.x  finish: 0 cloth, 0.5 hair, 1 metal
//   COLOR.a    outline width             UV.y  glow: 0 none, 1 fully self-lit

uniform vec3 shade_tint : source_color = vec3(0.60, 0.50, 0.76);
uniform vec3 deep_tint : source_color = vec3(0.40, 0.32, 0.60);
uniform vec3 rim_color : source_color = vec3(1.0, 0.95, 0.86);
uniform float rim_strength = 0.42;
uniform float glow_strength = 1.9;

instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 aura_color : source_color = vec4(1.0, 0.9, 0.7, 0.0);

varying vec3 paint;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	paint = to_linear(COLOR.rgb);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	// Crisp rim, strongest on edges that face up towards the moonlight.
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float rim = smoothstep(0.60, 0.68, 1.0 - facing) * smoothstep(-0.25, 0.45, dot(n, up));
	vec3 rim_tone = mix(rim_color, aura_color.rgb, aura_color.a);
	ALBEDO = paint;
	EMISSION = paint * UV.y * glow_strength;
	EMISSION += rim_tone * rim * (rim_strength + aura_color.a * 0.5) * (0.25 + paint * 0.9);
	EMISSION = mix(EMISSION, vec3(1.0, 0.96, 0.9), flash);
	ALBEDO *= 1.0 - flash;
	// Hair and metal highlights need these in light().
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(0.02, 0.10, ndl);
		float core = smoothstep(-0.52, -0.44, ndl);
		vec3 tone = mix(mix(deep_tint, shade_tint, core), vec3(1.0), lit);
		DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;
		vec3 h = normalize(LIGHT + VIEW);
		float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float hair = step(0.3, UV.x) * (1.0 - step(0.7, UV.x));
		float metal = step(0.7, UV.x);
		// A soft band across the crown for hair, a hard glint for metal.
		float band = smoothstep(0.80, 0.84, ndh) * (1.0 - smoothstep(0.93, 0.96, ndh));
		float glint = smoothstep(0.90, 0.92, ndh);
		float sheen = smoothstep(0.55, 0.60, ndh) * 0.35;
		DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI * (hair * band * 0.42 + metal * (glint * 1.5 + sheen));
	} else {
		float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		DIFFUSE_LIGHT += smoothstep(0.1, 0.2, ndl) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
