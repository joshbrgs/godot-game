shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Water that falls; see Waterfall.

#include "fog.gdshaderinc"

uniform float height = 6.0;
uniform vec3 body : source_color = vec3(0.42, 0.77, 0.84);
uniform vec3 foam : source_color = vec3(0.95, 0.99, 1.0);

varying vec2 world;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float light = fog_light(world);
	float fallen = max(UV.y - 2.6, 0.0);
	float falls = smoothstep(0.0, 0.8, fallen);
	// It gets faster: the same water passes further down later.
	float passed = mix(UV.y * 0.6 - TIME * 1.1, sqrt(fallen + 0.1) * 3.2 - TIME * 3.4, falls);
	float streaks = value_noise(vec2(UV.x * 23.0, passed * 0.42)) * 0.55 + value_noise(vec2(UV.x * 52.0 + 7.0, passed * 0.8)) * 0.45;
	float low = smoothstep(height * 0.55, height, fallen);
	float white = smoothstep(0.48 - 0.24 * low, 0.66 - 0.16 * low, streaks) * falls;
	// A bright rim where it bends over.
	white = max(white, smoothstep(0.0, 0.25, fallen) * smoothstep(0.9, 0.3, fallen) * 0.55);
	float edge = smoothstep(0.0, 0.09, UV.x) * smoothstep(1.0, 0.91, UV.x);
	float ragged = smoothstep(0.18, 0.42, edge + (streaks - 0.5) * 0.7 * falls);
	ALBEDO = mix(body * mix(0.82, 1.08, streaks), foam, white) * light;
	// Shines a little by itself, as if light came through.
	EMISSION = ALBEDO * 0.12 * falls;
	ALPHA = ragged * mix(smoothstep(0.0, 1.8, UV.y) * 0.75, mix(0.86, 0.98, white), falls) * mix(1.0, smoothstep(height + 0.3, height - 0.7, fallen), 0.6);
	ROUGHNESS = 0.3;
	SPECULAR = 0.5 * light;
}
