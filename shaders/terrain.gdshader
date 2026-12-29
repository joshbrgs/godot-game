shader_type spatial;

#include "fog.gdshaderinc"

// Roads that come with the map, one pixel for each corner of a cell.
uniform sampler2D dirt : filter_linear, repeat_disable, hint_default_black;
// Roads that were built, one pixel for each cell.
uniform sampler2D paved : filter_linear, repeat_disable, hint_default_black;
uniform float cells = 64.0;
uniform float cell_size = 2.0;
uniform vec3 dirt_color : source_color = vec3(0.47, 0.41, 0.31);
uniform vec3 stone_color : source_color = vec3(0.52, 0.51, 0.48);

varying vec2 world;
varying float height;
varying float steep;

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
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world = at.xz;
	height = at.y;
	steep = 1.0 - NORMAL.y;
}

void fragment() {
	float light = fog_light(world);
	// Wide patches, and tufts up close.
	float patches = value_noise(world * 0.09) * 0.6 + value_noise(world * 0.9) * 0.4;
	vec3 color = COLOR.rgb * mix(0.72, 1.28, patches);
	color.r *= mix(1.12, 0.92, value_noise(world * 0.05 + 40.0));
	vec2 grid = world / cell_size + cells * 0.5;
	// Uneven edges.
	float ragged = (value_noise(world * 1.7) - 0.5) * 0.45;
	float track = smoothstep(0.35, 0.6, texture(dirt, (grid + 0.5) / (cells + 1.0)).r + ragged);
	color = mix(color, dirt_color * mix(0.8, 1.15, patches), track);
	float road = texture(paved, grid / cells).r;
	if (road > 0.01) {
		// Rows of stones, every other one shifted.
		vec2 stone = world * 1.5;
		stone.x += floor(mod(stone.y, 2.0)) * 0.5;
		vec2 inside = abs(fract(stone) - 0.5);
		float joint = smoothstep(0.36, 0.48, max(inside.x, inside.y));
		vec3 cobbles = stone_color * mix(0.78, 1.15, hash(floor(stone))) * mix(1.0, 0.55, joint);
		// Steps where it climbs: a bright edge above a dark riser.
		float step_at = fract(height * 4.0);
		float flight = smoothstep(0.012, 0.03, steep);
		vec3 treads = stone_color * mix(0.6, 1.05, smoothstep(0.16, 0.26, step_at)) * mix(1.0, 1.15, smoothstep(0.82, 0.92, step_at));
		cobbles = mix(cobbles, treads * mix(0.9, 1.08, hash(floor(world * 0.8))), flight);
		color = mix(color, cobbles, smoothstep(0.3, 0.5, road + ragged * 0.5));
	}
	ALBEDO = color * light;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2 * light;
}
