shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Splinters that fly apart where something broke. The script only says where, when and in which
// direction (the instance's own -Z axis); the flight is worked out here.

uniform float now = 0.0;

varying flat vec3 tint;

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float t = age / max(INSTANCE_CUSTOM.y, 0.001);
	if (t < 0.0 || t > 1.0) {
		VERTEX = vec3(0.0, -500.0, 0.0);
	} else {
		float spin = age * (6.0 + INSTANCE_CUSTOM.z * 9.0);
		vec3 at = VERTEX * (1.0 - t * t);
		at.xy = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * at.xy;
		at.z -= INSTANCE_CUSTOM.w * (1.0 - pow(1.0 - t, 2.0));
		vec3 world = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
		world.y = max(0.05, world.y - 5.0 * age * age);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	}
	tint = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	ALBEDO = tint;
}
