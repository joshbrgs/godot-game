shader_type spatial;
render_mode cull_disabled;
// Trees, grass, crops and stones made with ModelKit, bending in the wind. UV2.y is how much a part bends for each
// square metre of its height; see ModelKit.bending().

#include "fog.gdshaderinc"

// Trees carry what the player sees of them in their own colour instead; see Forest.
uniform bool fogged = true;
uniform float gust_speed = 0.35;
// Where everything has died; see Blight.
uniform sampler2D blighted : filter_linear, repeat_disable, hint_default_black;
uniform float cells = 64.0;
uniform float cell_size = 2.0;

const vec2 WIND = vec2(0.93, 0.36);

varying vec3 at;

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
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 foot = MODEL_MATRIX[3].xyz;
	float high = max(world.y - foot.y, 0.0);
	// Gusts that cross the land, and a quick tremble of each plant's own.
	float gust = value_noise((foot.xz - WIND * TIME * 9.0 * gust_speed) * 0.09);
	float tremble = sin(TIME * 3.1 + foot.x * 1.7 + foot.z * 2.3 + high) * 0.35;
	vec2 bend = WIND * (gust * 1.5 - 0.3 + tremble * (0.4 + gust)) * UV2.y * high * high;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world + vec3(bend.x, 0.0, bend.y), 1.0)).xyz;
	at = world;
	// No two quite the same.
	COLOR.rgb *= mix(vec3(0.86, 0.9, 0.88), vec3(1.14, 1.08, 0.96), hash(floor(foot.xz * 3.0)));
	float dead = textureLod(blighted, foot.xz / cell_size / cells + 0.5, 0.0).r;
	COLOR.rgb = mix(COLOR.rgb, dot(COLOR.rgb, vec3(0.3, 0.55, 0.15)) * vec3(1.35, 1.0, 0.58), smoothstep(0.15, 0.7, dead));
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
}

void fragment() {
	// Leaves are lit alike on both sides.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float light = fogged ? fog_light(at.xz) : 1.0;
	// Leaves, needles and grain, roughly.
	float dapple = value_noise(vec2(at.x + at.z * 0.6, at.y * 1.3 + at.z * 0.5) * 7.0);
	ALBEDO = COLOR.rgb * mix(0.74, 1.24, dapple) * light;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2 * light;
}
