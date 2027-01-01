shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;

instance uniform float fill = 1.0;
instance uniform float foe = 0.0;

void vertex() {
	// Always face the camera, whichever way the unit is turned.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// Smaller right in front of somebody who is there in person.
	VERTEX *= clamp(length(MODELVIEW_MATRIX[3].xyz) / 12.0, 0.25, 1.0);
}

void fragment() {
	vec3 full = mix(vec3(0.75, 0.06, 0.04), vec3(0.12, 0.65, 0.12), smoothstep(0.2, 0.7, fill));
	full = mix(full, vec3(0.85, 0.12, 0.06), foe);
	ALBEDO = UV.x < fill ? full : vec3(0.02);
}
