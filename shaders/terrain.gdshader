shader_type spatial;

#include "fog.gdshaderinc"

// Roads that come with the map, one pixel for each corner of a cell.
uniform sampler2D dirt : filter_linear, repeat_disable, hint_default_black;
// Roads that were built, one pixel for each cell.
uniform sampler2D paved : filter_linear, repeat_disable, hint_default_black;
// How thick trees grow, one pixel for each corner of a cell.
uniform sampler2D wooded : filter_linear, repeat_disable, hint_default_black;
// Where the grass has died, one pixel for each cell.
uniform sampler2D blighted : filter_linear, repeat_disable, hint_default_black;
// Red: how much of the ground is clay. Green: the bed of a brook.
uniform sampler2D clay : filter_linear, repeat_disable, hint_default_black;
// How much of it is a bog.
uniform sampler2D mire : filter_linear, repeat_disable, hint_default_black;
uniform float cells = 64.0;
uniform float cell_size = 2.0;
uniform vec3 dirt_color : source_color = vec3(0.47, 0.41, 0.31);
uniform vec3 dead_color : source_color = vec3(0.235, 0.205, 0.2);
uniform vec3 litter_color : source_color = vec3(0.44, 0.36, 0.25);
uniform vec3 stone_color : source_color = vec3(0.68, 0.61, 0.53);
// Between the stones of a road.
uniform vec3 moss_color : source_color = vec3(0.3, 0.36, 0.19);
// Set from Terrain.COLORS, which the minimap uses too.
uniform vec3 grass_color : source_color;
uniform vec3 rock_color : source_color;
uniform vec3 snow_color : source_color;
uniform vec3 sand_color : source_color;
uniform vec3 deep_color : source_color;
uniform float snow_from = 7.4;
uniform float snow_line = 9.4;
// Mountains: UV.x is how much higher they are in first person, and UV2 the normal then.
uniform bool mountains = false;
uniform float snowcap = 19.0;
global uniform float tall;
uniform float water_level = -0.45;
uniform float wading_level = -1.0;

// Made by tools/build_textures.gd. Grey in the middle, to multiply with the colours above; alpha is height.
uniform sampler2DArray ground : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool textured = false;
const float GRASS = 0.0;
const float DIRT = 1.0;
const float ROCK = 2.0;
const float SNOW = 3.0;
const float SAND = 4.0;
const float PAVING = 5.0;
const float LITTER = 6.0;
// Metres that each picture covers.
const float TILE[7] = {3.2, 4.0, 9.0, 5.0, 8.0, 2.8, 2.6};
// How deep the seam between two kinds of ground is.
const float SEAM = 0.25;
// How big the stones of a road are, in metres.
const float COBBLE = 0.36;
// From the bottom of a canyon to its top, and round again: rust, orange, cream, rose and plum.
const vec3 CLAYS[5] = {vec3(0.30, 0.105, 0.075), vec3(0.50, 0.215, 0.115), vec3(0.66, 0.47, 0.30), vec3(0.52, 0.245, 0.215), vec3(0.26, 0.125, 0.19)};
// How much of the facets shows. The rest is smooth.
const float FACETS = 0.45;

varying vec3 at;
varying vec3 up;
varying float rise;
// The pictures are made to be multiplied with colours the way they look. Only browsers do that; elsewhere light is linear.
varying flat float linear;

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

// With given derivatives, since it is called in branches.
vec4 picture(float layer, vec2 where, vec2 across, vec2 down) {
	if (!textured) {
		return vec4(1.0, 1.0, 1.0, 0.5);
	}
	float tile = TILE[int(layer)];
	vec4 found = textureGrad(ground, vec3(where / tile, layer), across / tile, down / tile);
	return vec4(pow(found.rgb * 2.0, vec3(linear)), found.a);
}

// From the side as well, so that it doesn't smear on cliffs.
vec4 cliff(vec3 across, vec3 down) {
	vec3 share = pow(abs(up), vec3(4.0));
	share /= share.x + share.y + share.z;
	vec4 found = vec4(0.0);
	if (share.x > 0.02) {
		found += share.x * picture(ROCK, -at.zy, -across.zy, -down.zy);
	}
	if (share.y > 0.02) {
		found += share.y * picture(ROCK, at.xz, across.xz, down.xz);
	}
	if (share.z > 0.02) {
		found += share.z * picture(ROCK, -at.xy, -across.xy, -down.xy);
	}
	return found;
}

// Lays one kind of ground over what is there. What sticks out furthest shows first.
void lay(inout vec4 below, vec4 layer, float amount) {
	float top = layer.a + amount * 2.0 - 1.0;
	float bottom = below.a - amount * 2.0 + 1.0;
	float cover = smoothstep(-SEAM, SEAM, top - bottom);
	cover = mix(cover, step(0.5, amount), step(0.99, abs(amount * 2.0 - 1.0)));
	below = mix(below, layer, cover);
}

// How much of a built road is there. It winds a little, and its corners are round, whatever the cells are like.
float paving(vec2 world) {
	vec2 bend = vec2(value_noise(world * 0.23), value_noise(world * 0.23 + 17.0)) - 0.5;
	vec2 middle = (world + bend * 1.5) / cell_size + cells * 0.5;
	return 0.25 * (texture(paved, (middle + vec2(0.3, 0.12)) / cells).r + texture(paved, (middle + vec2(-0.12, 0.3)) / cells).r
			+ texture(paved, (middle - vec2(0.3, 0.12)) / cells).r + texture(paved, (middle - vec2(-0.12, 0.3)) / cells).r);
}

// A cobble of a road: where its middle is, and how far it is from there to the gap beside it, from 0 in the gap.
vec3 cobble(vec2 world) {
	vec2 where = world / COBBLE;
	vec2 cell = floor(where);
	float nearest = 9.0;
	float next = 9.0;
	vec2 middle = where;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 other = cell + vec2(float(x), float(y));
			vec2 point = other + 0.5 + 0.62 * (vec2(hash(other), hash(other + 31.7)) - 0.5);
			float away = distance(where, point);
			if (away < nearest) {
				next = nearest;
				nearest = away;
				middle = point;
			} else {
				next = min(next, away);
			}
		}
	}
	return vec3(middle * COBBLE, (next - nearest) * COBBLE);
}

// Clay in layers, as the water laid them down.
vec3 layers(float height, vec2 world) {
	float bent = height + (value_noise(world * 0.06) - 0.5) * 2.2 + (value_noise(world * 0.7) - 0.5) * 0.25;
	float band = bent * 0.95;
	float which = hash(vec2(floor(band), 3.7));
	float next = hash(vec2(floor(band) + 1.0, 3.7));
	which = mix(which, next, smoothstep(0.7, 1.0, fract(band)));
	vec3 tone = mix(CLAYS[0], CLAYS[1], smoothstep(0.0, 0.25, which));
	tone = mix(tone, CLAYS[2], smoothstep(0.25, 0.5, which));
	tone = mix(tone, CLAYS[3], smoothstep(0.5, 0.75, which));
	tone = mix(tone, CLAYS[4], smoothstep(0.75, 1.0, which));
	// Thin lines within them.
	return tone * mix(1.0, mix(0.9, 1.05, smoothstep(0.1, 0.3, abs(fract(bent * 2.3) - 0.5))), 0.2 + 0.8 * tall) * mix(0.85, 1.12, value_noise(world * 0.5 + height * 0.3));
}

void vertex() {
	linear = OUTPUT_IS_SRGB ? 1.0 : 2.2;
	rise = 0.0;
	if (mountains) {
		rise = UV.x;
		VERTEX.y += rise * tall;
		// From above they are shaded as if they were half as steep, so that they still look the part.
		vec3 steep = vec3(UV2.x, sqrt(max(1.0 - dot(UV2, UV2), 0.0)), UV2.y);
		NORMAL = normalize(mix(NORMAL, steep, rise > 0.0 ? max(tall, 0.5) : tall));
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = mountains ? vec3(UV2.x, sqrt(max(1.0 - dot(UV2, UV2), 0.0)), UV2.y) : NORMAL;
}

void fragment() {
	vec2 world = at.xz;
	float light = fog_light(world);
	vec3 across = dFdx(at);
	vec3 down = dFdy(at);
	// Wide patches, and tufts up close.
	float patches = value_noise(world * 0.09) * 0.6 + value_noise(world * 0.9) * 0.4;
	// Painted, every facet has a shade of its own, as the models have.
	vec2 corner = world / cell_size + cells * 0.5;
	float facet_shade = hash(floor(corner) + step(fract(corner.x), fract(corner.y)) * 0.37);
	float shade = textured ? mix(0.72, 1.28, patches) : mix(0.8, 1.16, patches) * mix(0.965, 1.035, facet_shade);
	// Uneven edges.
	float ragged = (value_noise(world * 1.7) - 0.5) * 0.45;

	vec4 color = vec4(0.0);
	float sand = 1.0 - smoothstep(water_level + 0.05, water_level + 0.25, at.y + ragged * 0.3);
	vec3 bed = texture(clay, (world / cell_size + cells * 0.5 + 0.5) / (cells + 1.0)).rgb;
	// Beaches go further up than the sand along rivers, and get brighter away from the water.
	sand = max(sand, smoothstep(0.25, 0.6, bed.b + (patches - 0.5) * 0.35 + ragged * 0.4) * smoothstep(0.8, 0.93, up.y));
	float snow = smoothstep(snow_from, snow_line, at.y + ragged * 2.0);
	float rock = smoothstep(0.08, 0.15, 1.0 - up.y + ragged * 0.05) * (1.0 - sand);
	if (rise > 0.0) {
		float cap = smoothstep(snowcap * 0.75, snowcap * 1.3, rise + (patches - 0.5) * 16.0) * smoothstep(0.2, 0.34, up.y + ragged * 0.25);
		snow = max(snow * (1.0 - smoothstep(0.0, 4.0, rise)), cap);
		rock *= 1.0 - cap;
	}
	if (sand < 1.0 && snow < 1.0 && rock < 1.0) {
		color = picture(GRASS, world, across.xz, down.xz);
		color.rgb *= grass_color * shade;
		// From meadows in the sun to cool, mossy green.
		float cool = value_noise(world * 0.05 + 40.0);
		color.rgb *= textured ? vec3(mix(1.12, 0.92, cool), 1.0, 1.0) : mix(vec3(1.32, 1.1, 0.82), vec3(0.62, 0.86, 1.1), cool);
	}
	vec2 grid = world / cell_size + cells * 0.5;
	float under_trees = texture(wooded, (grid + 0.5) / (cells + 1.0)).r * (1.0 - sand) * (1.0 - snow);
	float litter = smoothstep(0.3, 0.75, under_trees * 0.75 + (patches - 0.5) * 0.8 + ragged * 0.5);
	if (litter > 0.0 && rock < 1.0) {
		vec4 layer = picture(LITTER, world, across.xz, down.xz);
		layer.rgb *= litter_color * shade;
		// Less of it from above, where the woods should stay green.
		lay(color, layer, litter * mix(0.55, 1.0, tall));
	}
	float dead = texture(blighted, grid / cells).r * (1.0 - sand) * (1.0 - snow);
	if (dead > 0.01 && rock < 1.0) {
		// First the grass turns to straw, then bare earth shows through.
		float withered = smoothstep(0.05, 0.6, dead + ragged * 0.5);
		color.rgb = mix(color.rgb, dot(color.rgb, vec3(0.3, 0.55, 0.15)) * vec3(1.12, 0.8, 0.46), withered);
		vec4 layer = picture(DIRT, world, across.xz, down.xz);
		layer.rgb *= dead_color * shade;
		lay(color, layer, 0.85 * smoothstep(0.35, 0.95, dead * 0.8 + (patches - 0.5) * 0.7 + ragged * 0.4));
	}
	if (sand > 0.0) {
		vec4 layer = picture(SAND, world, across.xz, down.xz);
		layer.rgb *= mix(deep_color, sand_color, smoothstep(wading_level, water_level, at.y)) * shade * mix(1.0, 1.22, bed.b * smoothstep(water_level, water_level + 0.5, at.y));
		lay(color, layer, sand);
	}
	float bog = smoothstep(0.2, 0.75, texture(mire, (grid + 0.5) / (cells + 1.0)).r + ragged * 0.5);
	if (bog > 0.0) {
		// Black mud below the water, moss above it.
		vec3 mud = mix(vec3(0.105, 0.095, 0.05), vec3(0.20, 0.17, 0.085), patches);
		vec3 moss = mix(vec3(0.15, 0.23, 0.07), vec3(0.34, 0.42, 0.13), value_noise(world * 0.45));
		vec3 tone = mix(mud, moss, smoothstep(water_level - 0.02, water_level + 0.12, at.y + ragged * 0.12) * mix(0.75, 1.0, patches));
		color = mix(color, vec4(tone * mix(0.9, 1.1, facet_shade), 0.5), bog);
	}
	if (snow > 0.0) {
		vec4 layer = picture(SNOW, world, across.xz, down.xz);
		layer.rgb *= snow_color * mix(0.9, 1.1, patches);
		lay(color, layer, snow);
	}
	if (rock > 0.0) {
		vec4 layer = cliff(across, down);
		layer.rgb *= rock_color * shade;
		lay(color, layer, rock);
	}

	float earthen = smoothstep(0.3, 0.6, bed.r + (patches - 0.5) * 0.5 + ragged * 0.3) * (1.0 - sand);
	if (earthen > 0.0) {
		float whole = at.y + rise * (1.0 - tall);
		float wall = smoothstep(0.1, 0.22, 1.0 - up.y + ragged * 0.05);
		// The ground between is what came down, with a little grass where it is flat.
		vec3 dust = mix(vec3(0.44, 0.215, 0.125), vec3(0.60, 0.37, 0.225), smoothstep(0.25, 0.75, patches));
		float tufts = smoothstep(0.68, 0.8, value_noise(world * 0.35 + 9.0) * 0.7 + patches * 0.4);
		dust = mix(dust, grass_color * vec3(1.15, 1.0, 0.8), tufts * 0.7);
		vec4 layer = vec4(mix(dust, layers(whole, world), wall) * mix(0.9, 1.08, patches), mix(0.5, 0.6, wall));
		if (textured) {
			layer.rgb *= mix(vec3(1.0), cliff(across, down).rgb, 0.6);
		}
		color = mix(color, layer, earthen);
	}
	if (bed.g > 0.05) {
		vec4 layer = picture(SAND, world, across.xz, down.xz);
		layer.rgb *= sand_color * mix(0.7, 0.95, patches);
		lay(color, layer, smoothstep(0.1, 0.7, bed.g + ragged * 0.4) * smoothstep(0.6, 0.85, up.y));
	}

	float track = smoothstep(0.35, 0.6, texture(dirt, (grid + 0.5) / (cells + 1.0)).r + ragged);
	if (track > 0.0) {
		vec4 layer = picture(DIRT, world, across.xz, down.xz);
		layer.rgb *= dirt_color * mix(0.8, 1.15, patches);
		lay(color, layer, track);
	}
	float road = paving(world);
	if (road > 0.01) {
		vec3 stone = cobble(world);
		float own = hash(floor(stone.xy * 31.0));
		// Further off the gaps run into the stones.
		float blur = length(across.xz) + length(down.xz);
		float solid = smoothstep(0.012, 0.05 + blur * 0.7, stone.z);
		// At the edges whole stones are missing, with grass between the last ones.
		float laid = step(0.36, paving(stone.xy) + (own - 0.5) * 0.22);
		vec3 tone = stone_color * mix(vec3(0.78, 0.76, 0.84), vec3(1.14, 1.1, 1.0), own) * mix(0.9, 1.08, patches);
		tone *= mix(0.72, 1.0, smoothstep(0.02, 0.13, stone.z));
		vec4 layer = vec4(mix(moss_color * mix(0.8, 1.2, patches), tone, solid), mix(0.3, 0.75, smoothstep(0.01, 0.14, stone.z)));
		float covered = max(smoothstep(0.4, 0.52, road + ragged * 0.3), solid * laid);
		// Steps where it climbs: a bright edge above a dark riser.
		float step_at = fract(at.y * 4.0);
		float flight = smoothstep(0.012, 0.03, 1.0 - up.y);
		vec3 treads = stone_color * mix(0.6, 1.05, smoothstep(0.16, 0.26, step_at)) * mix(1.0, 1.15, smoothstep(0.82, 0.92, step_at));
		layer.rgb = mix(layer.rgb, treads * mix(0.9, 1.08, hash(floor(world * 0.8))), flight);
		color = mix(color, layer, covered);
	}

	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = normalize(mix(NORMAL, facet * sign(dot(facet, NORMAL)), textured ? FACETS * (1.0 - tall) : mix(0.55, 0.7, rock)));
	if (tall > 0.0 && textured) {
		// What sticks out catches the light, close by.
		vec3 beside = dFdx(VERTEX);
		vec3 below = dFdy(VERTEX);
		vec3 r1 = cross(below, NORMAL);
		vec3 r2 = cross(NORMAL, beside);
		float size = dot(beside, r1);
		float height = color.a * mix(0.05, 0.3, rock);
		vec3 slope = sign(size) * (dFdx(height) * r1 + dFdy(height) * r2);
		NORMAL = normalize(max(abs(size), 1e-7) * NORMAL - slope * smoothstep(mix(16.0, 90.0, rock), 3.0, -VERTEX.z));
	}
	ALBEDO = color.rgb * light;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2 * light;
}
