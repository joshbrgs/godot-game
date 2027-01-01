shader_type spatial;
render_mode depth_draw_never, unshaded, shadows_disabled;
// Puffs of spray that rise and fade where water lands; see Waterfall.

#include "fog.gdshaderinc"

varying vec2 world;
varying float age;
varying flat float luck;

void vertex() {
	luck = fract(float(INSTANCE_ID) * 0.618);
	age = fract(TIME * mix(0.22, 0.34, luck) + luck);
	vec3 middle = (MODEL_MATRIX * vec4(0.0, age * 1.5, age * 0.7, 1.0)).xyz;
	world = middle.xz;
	// Towards the camera.
	float size = mix(0.45, 1.25, age);
	vec3 corner = (INV_VIEW_MATRIX * vec4(VERTEX.xy * size, 0.0, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(middle + corner, 1.0);
}

void fragment() {
	float away = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.9, 0.96, 1.0) * fog_light(world);
	ALPHA = smoothstep(1.0, 0.1, away) * sin(age * PI) * 0.34;
}
