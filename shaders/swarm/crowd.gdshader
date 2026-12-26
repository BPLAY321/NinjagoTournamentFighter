shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, shadows_disabled;
// The crowd of the Abyssal Swarm: two-step cel light, a cold rim, veins that glow.
//   COLOR.rgb  paint (sRGB)   UV.y  glow

#include "res://shaders/swarm/crowd.gdshaderinc"

uniform vec3 rim_color : source_color = vec3(0.62, 0.46, 1.0);
uniform vec3 elite_color : source_color = vec3(1.0, 0.74, 0.28);

varying vec3 paint;
varying float flash;
varying float elite;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	paint = to_linear(COLOR.rgb);
	flash = INSTANCE_CUSTOM.x;
	elite = step(1.5, INSTANCE_CUSTOM.w);
	VERTEX = crowd_pose(VERTEX, UV2, vec4(INSTANCE_CUSTOM.xyz, INSTANCE_CUSTOM.w - 2.0 * elite), TIME);
}

void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 rim = mix(rim_color, elite_color, elite);
	// Only a glint, or a crowd under a storm of blows would turn into one white heap.
	float glint = flash * 0.42;
	ALBEDO = paint * (1.0 - glint);
	EMISSION = paint * UV.y * 2.4 + rim * smoothstep(0.55, 0.72, edge) * (0.35 + elite * 0.9);
	EMISSION = mix(EMISSION, vec3(1.0, 0.86, 0.74), glint);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.0, 0.10, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += mix(vec3(0.44, 0.36, 0.66), vec3(1.0), lit) * LIGHT_COLOR / PI;
	}
}
