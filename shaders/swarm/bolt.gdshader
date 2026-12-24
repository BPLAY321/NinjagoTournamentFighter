shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lightning between two points: a strip one metre long, stretched over the distance.

uniform float now = 0.0;

varying flat vec4 tint;
varying flat float fade;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453) * 2.0 - 1.0;
}

void vertex() {
	float t = (now - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.001);
	fade = 1.0 - t;
	tint = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	if (t < 0.0 || t > 1.0) {
		VERTEX = vec3(0.0, -500.0, 0.0);
	} else {
		float joint = floor(UV.y * 8.0 + 0.5);
		float ends = sin(UV.y * PI);
		float beat = floor(now * 30.0);
		VERTEX.x += hash(joint + INSTANCE_CUSTOM.z + beat) * 0.34 * ends;
		VERTEX.y += hash(joint * 3.7 + INSTANCE_CUSTOM.z + beat) * 0.26 * ends;
	}
}

void fragment() {
	float core = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), smoothstep(0.55, 0.8, core));
	ALPHA = clamp(smoothstep(0.0, 0.7, core) * fade * tint.a, 0.0, 1.0);
}
