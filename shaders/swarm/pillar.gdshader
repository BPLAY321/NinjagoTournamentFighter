shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A column of light or fire that shoots up and thins out. INSTANCE_CUSTOM: birth, duration, seed.

uniform float now = 0.0;

varying flat vec4 tint;
varying flat vec2 life;

void vertex() {
	float t = (now - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.001);
	life = vec2(t, INSTANCE_CUSTOM.z);
	tint = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	if (t < 0.0 || t > 1.0) {
		VERTEX = vec3(0.0, -500.0, 0.0);
	} else {
		float wide = smoothstep(0.0, 0.12, t) * (1.0 - t * t);
		VERTEX.xz *= wide * (1.0 + 0.10 * sin(VERTEX.y * 5.0 - now * 22.0 + life.y));
	}
}

void fragment() {
	float flame = 0.65 + 0.35 * sin(UV.x * 25.1 + life.y + UV.y * 9.0 + now * 16.0);
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), pow(facing, 4.0) * 0.45);
	ALPHA = clamp(facing * flame * smoothstep(0.0, 0.75, UV.y) * (1.0 - life.x) * tint.a * 1.5, 0.0, 1.0);
}
