shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, ambient_light_disabled;
// The ink line round every body of the crowd.

#include "res://shaders/swarm/crowd.gdshaderinc"

void vertex() {
	float elite = step(1.5, INSTANCE_CUSTOM.w);
	VERTEX = crowd_pose(VERTEX + NORMAL * 0.024, UV2, vec4(INSTANCE_CUSTOM.xyz, INSTANCE_CUSTOM.w - 2.0 * elite), TIME);
	COLOR.rgb = mix(vec3(0.012, 0.006, 0.024), vec3(0.55, 0.30, 0.04), elite);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
