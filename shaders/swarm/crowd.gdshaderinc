// How a body in the crowd moves. Everything is worked out here, so a hundred of them cost the
// processor nothing but their positions.
//   UV2.x  which way a limb swings (0: it does not)   UV2.y  height of the joint it hangs from
//   INSTANCE_CUSTOM  x flash, y phase of the walk, z how far it has risen, w lean (0 to 1), +2 for elites

uniform float pace = 9.0;
uniform float hover = 0.0;

vec3 crowd_pose(vec3 at, vec2 joint, vec4 state, float time) {
	float beat = time * pace + state.y;
	float angle = joint.x * sin(beat) * 0.75;
	float lean = fract(min(state.w, 1.999) * 0.4999) * 2.0;
	if (abs(joint.x) > 0.01) {
		vec2 arm = vec2(at.y - joint.y, at.z);
		at.y = joint.y + arm.x * cos(angle) - arm.y * sin(angle);
		at.z = arm.x * sin(angle) + arm.y * cos(angle);
	}
	at.y += abs(sin(beat)) * 0.05 * (1.0 - hover);
	at.y += hover * (0.35 + 0.12 * sin(time * 2.6 + state.y));
	at.x += sin(beat) * 0.035 * at.y;
	// Crouch before a leap.
	at.y *= 1.0 - 0.28 * lean;
	at.z *= 1.0 + 0.24 * lean;
	at.y -= (1.0 - state.z) * 2.2;
	return at;
}
