// Where plants of the undergrowth stand, from pictures of the land. See Undergrowth and Terrain.describe_to().

#include "wind.gdshaderinc"
#include "fog.gdshaderinc"

// Height of each corner of a cell, and how much of a mountain is on top.
uniform sampler2D land : filter_nearest, repeat_disable;
// How thick trees grow, for each corner.
uniform sampler2D wooded : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D dirt : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D paved : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D bare : filter_linear, repeat_disable, hint_default_black;
// Where it has died.
uniform sampler2D blighted : filter_linear, repeat_disable, hint_default_black;
// Red: clay, where little grows. Green: the bed of a brook.
uniform sampler2D clay : filter_linear, repeat_disable, hint_default_black;
uniform float cells = 64.0;
uniform float cell_size = 2.0;
uniform float water_level = -0.45;
uniform float snow_from = 7.4;
uniform vec2 eyes;
// Seen between these distances.
uniform float from = 0.0;
uniform float reach = 40.0;

struct Spot {
	float height;
	vec3 up;
	// From 0 to 1: how much grass there is, and how much wood.
	float grass;
	float wood;
	float dead;
};

Spot spot_at(vec2 world) {
	Spot spot;
	vec2 grid = clamp(world / cell_size + cells * 0.5, vec2(0.0), vec2(cells - 0.001));
	ivec2 cell = ivec2(grid);
	vec2 part = fract(grid);
	vec2 a = texelFetch(land, cell, 0).rg;
	vec2 b = texelFetch(land, cell + ivec2(1, 0), 0).rg;
	vec2 c = texelFetch(land, cell + ivec2(1, 1), 0).rg;
	vec2 d = texelFetch(land, cell + ivec2(0, 1), 0).rg;
	// The same two triangles as the ground.
	vec2 slope = part.x >= part.y ? vec2(b.r - a.r, c.r - b.r) : vec2(c.r - d.r, d.r - a.r);
	spot.height = a.r + dot(slope, part);
	spot.up = normalize(vec3(-slope.x, cell_size, -slope.y));
	vec2 corner = (grid + 0.5) / (cells + 1.0);
	spot.wood = texture(wooded, corner).r;
	spot.dead = texture(blighted, grid / cells).r;
	float built = max(texture(paved, grid / cells).r, texture(bare, grid / cells).r);
	spot.grass = smoothstep(0.86, 0.93, spot.up.y)
			* smoothstep(water_level + 0.1, water_level + 0.45, spot.height)
			* (1.0 - smoothstep(snow_from, snow_from + 1.2, spot.height))
			* (1.0 - smoothstep(0.2, 0.5, texture(dirt, corner).r))
			* (1.0 - smoothstep(0.1, 0.5, built))
			* (1.0 - step(0.3, max(max(a.g, b.g), max(c.g, d.g))))
			* (1.0 - 0.72 * smoothstep(0.3, 1.0, spot.dead));
	vec3 bed = texture(clay, corner).rgb;
	spot.grass *= (1.0 - smoothstep(0.15, 0.45, bed.b)) * (1.0 - 0.94 * smoothstep(0.2, 0.7, bed.r)) * (1.0 - smoothstep(0.1, 0.5, bed.g));
	return spot;
}

// 0 beyond where this layer is seen. Clumps go one by one rather than all at once.
float nearby(vec2 world, float luck) {
	float away = distance(world, eyes);
	return smoothstep(reach, reach * 0.72, away + luck * reach * 0.25) * step(from, away + (luck - 0.5) * 3.0);
}
