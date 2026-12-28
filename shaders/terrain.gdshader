shader_type spatial;

#include "fog.gdshaderinc"

varying vec2 world;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float light = fog_light(world);
	ALBEDO = COLOR.rgb * light;
	ROUGHNESS = 1.0;
	SPECULAR = 0.5 * light;
}
