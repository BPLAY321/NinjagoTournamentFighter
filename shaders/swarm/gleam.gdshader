shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Things that shine by themselves: shards of experience, cards, bullets and mirror blades.
// COLOR carries the light; facets that turn away from the eye are darker.

uniform float spin = 0.0;
uniform float bob = 0.0;

varying flat vec3 tint;

void vertex() {
	float turn = TIME * spin + float(INSTANCE_ID) * 0.7;
	VERTEX.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xz;
	NORMAL.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * NORMAL.xz;
	VERTEX.y += bob * sin(TIME * 3.0 + float(INSTANCE_ID));
	tint = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(vec3(-0.35, 0.65, 0.67))), 0.0, 1.0);
	ALBEDO = mix(tint * 0.55, mix(tint, vec3(1.0), 0.28), smoothstep(0.25, 0.85, facing)) * 1.5;
}
