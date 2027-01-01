shader_type spatial;
render_mode depth_draw_never;
// Rings of foam where water lands; see Waterfall.

#include "fog.gdshaderinc"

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
	vec2 from = (UV - vec2(0.5, 0.3)) * 2.0;
	float away = length(from * vec2(1.0, 0.85));
	float lumps = value_noise(world * 1.9 + TIME * vec2(0.3, 0.2)) * 0.6 + value_noise(world * 4.3 - TIME * 0.4) * 0.4;
	float rings = smoothstep(0.55, 0.8, sin(away * 15.0 - TIME * 4.0 + lumps * 4.0) * 0.5 + 0.5);
	float thick = smoothstep(0.62, 0.2, away + (lumps - 0.5) * 0.5);
	ALBEDO = vec3(0.95, 0.99, 1.0) * fog_light(world);
	ALPHA = max(thick * 0.92, rings * 0.6 * smoothstep(0.95, 0.5, away));
	ROUGHNESS = 0.8;
}
