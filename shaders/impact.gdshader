shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// Four-pointed star with a thin ring: the flash where a blow connects. Always faces the camera.

uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float tilt = 0.0;

void vertex() {
	mat4 to_camera = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * to_camera * mat4(vec4(size, 0, 0, 0), vec4(0, size, 0, 0), vec4(0, 0, size, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float c = cos(tilt);
	float s = sin(tilt);
	at = mat2(vec2(c, s), vec2(-s, c)) * at;
	float r = length(at);
	float fade = 1.0 - progress;
	float narrow = 26.0 + progress * 60.0;
	float star = exp(-abs(at.x) * narrow) * exp(-abs(at.y) * 3.2) + exp(-abs(at.y) * narrow) * exp(-abs(at.x) * 4.6) * 0.7;
	float core = exp(-r * r * mix(34.0, 90.0, progress));
	float front = mix(0.18, 0.72, sqrt(progress));
	float ring = smoothstep(front - 0.10, front, r) * (1.0 - smoothstep(front, front + 0.03, r));
	float amount = (star * 1.2 + core) * fade + ring * 0.55 * fade * fade;
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(core + star * 0.6, 0.0, 1.0));
	ALPHA = clamp(amount, 0.0, 1.0) * tint.a * (1.0 - smoothstep(0.9, 1.0, r));
}
