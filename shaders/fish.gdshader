shader_type spatial;
render_mode cull_disabled;
// Fish that leap out of the water now and then; see WaterSystem.

#include "fog.gdshaderinc"

const float LEAP = 1.1;
const float HEIGHT = 0.75;
const float LENGTH = 1.5;

varying vec2 world;

void vertex() {
	float own = fract(float(INSTANCE_ID) * 0.618);
	float every = 3.0 + own * 3.0;
	// From 0 to 1 while in the air.
	float leap = mod(TIME + own * 17.0, every) / LEAP;
	float up = leap < 1.0 ? sin(leap * PI) : -0.6;
	float tilt = leap < 1.0 ? cos(leap * PI) * 1.0 : 0.0;
	float c = cos(tilt);
	float s = sin(tilt);
	VERTEX *= 1.5;
	VERTEX = vec3(VERTEX.x, VERTEX.y * c - VERTEX.z * s, VERTEX.y * s + VERTEX.z * c);
	VERTEX += vec3(0.0, up * HEIGHT - 0.15, (0.5 - min(leap, 1.0)) * LENGTH);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = COLOR.rgb * fog_light(world);
	ROUGHNESS = 0.35;
}
