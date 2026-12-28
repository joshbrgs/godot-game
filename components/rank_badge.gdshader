shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;

const float MOST = 4.0;

instance uniform float rank = 1.0;

void vertex() {
	// Always face the camera, whichever way the unit is turned.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	// Stacked from the bottom.
	float at = (1.0 - UV.y) * (MOST + 1.0) - (1.0 - abs(UV.x - 0.5) * 2.0);
	if (at < 0.0 || at >= rank) {
		discard;
	}
	float edge = fract(at);
	ALBEDO = edge < 0.62 ? vec3(1.0, 0.78, 0.2) : vec3(0.05);
}
