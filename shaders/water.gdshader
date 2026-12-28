shader_type spatial;
render_mode depth_draw_never;

#include "fog.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.13, 0.33, 0.46);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float light = fog_light(world);
	// Two slow crossing waves; cheap, but enough to tell it from the ground.
	float wave = sin(world.x * 0.7 + TIME * 0.8) * sin(world.y * 0.6 - TIME * 0.6);
	ALBEDO = (tint + wave * 0.018) * light;
	ALPHA = mix(1.0, 0.78, light);
	ROUGHNESS = 0.25;
	SPECULAR = 0.5 * light;
}
