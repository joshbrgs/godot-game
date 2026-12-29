shader_type spatial;

#include "fog.gdshaderinc"

varying vec2 world;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 at = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), at.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), at.x), at.y);
}

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float light = fog_light(world);
	// Wide patches, and tufts up close.
	float patches = value_noise(world * 0.09) * 0.6 + value_noise(world * 0.9) * 0.4;
	vec3 color = COLOR.rgb * mix(0.72, 1.28, patches);
	color.r *= mix(1.12, 0.92, value_noise(world * 0.05 + 40.0));
	ALBEDO = color * light;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2 * light;
}
