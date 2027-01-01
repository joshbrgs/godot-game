shader_type spatial;
render_mode depth_draw_never;
// Clear water: one sees the ground through the shallows, with light dancing on it, and it gets deep and blue further out.

#include "fog.gdshaderinc"

uniform vec3 shallow : source_color = vec3(0.46, 0.90, 0.86);
uniform vec3 middle : source_color = vec3(0.12, 0.66, 0.76);
uniform vec3 deep : source_color = vec3(0.05, 0.36, 0.60);
uniform vec3 foam : source_color = vec3(0.97, 1.0, 1.0);
uniform vec3 mirrored : source_color = vec3(0.70, 0.90, 1.0);
// Height of the ground, one pixel for each corner of a cell. Set by Terrain.
uniform sampler2D heights : filter_linear, repeat_disable, hint_default_black;
// How much of it is a bog, which is green, thick and still.
uniform sampler2D mire : filter_linear, repeat_disable, hint_default_black;
uniform float cells = 64.0;
uniform float cell_size = 2.0;
uniform float water_level = -0.45;

varying vec2 world;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Noise, and how steep it is each way.
vec3 value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = fract(p);
	vec2 ease = part * part * (3.0 - 2.0 * part);
	vec2 slope = 6.0 * part * (1.0 - part);
	float a = hash(cell);
	float b = hash(cell + vec2(1.0, 0.0));
	float c = hash(cell + vec2(0.0, 1.0));
	float d = hash(cell + vec2(1.0, 1.0));
	return vec3(mix(mix(a, b, ease.x), mix(c, d, ease.x), ease.y),
			slope.x * mix(b - a, d - c, ease.y), slope.y * mix(c - a, d - b, ease.x));
}

// A net of light: bright where two layers of waves agree.
float net(vec2 at) {
	float one = value_noise(at + vec2(TIME * 0.31, TIME * 0.17)).x;
	float two = value_noise(at.yx * 1.13 + vec2(31.0 - TIME * 0.27, TIME * 0.23)).x;
	float line = 1.0 - smoothstep(0.0, 0.13, abs(one - two));
	return line * line;
}

// Small four-pointed stars that flash up, each at its own time and place.
float sparkle(vec2 at, float share) {
	vec2 cell = floor(at);
	float own = hash(cell + 17.0);
	vec2 off = fract(at) - vec2(0.3 + 0.4 * hash(cell + 3.0), 0.3 + 0.4 * hash(cell + 71.0));
	float flash = pow(max(sin(TIME * mix(0.9, 2.1, own) + own * 90.0), 0.0), 14.0);
	float star = max(0.0, 1.0 - length(off) * 9.0) + max(0.0, 1.0 - (abs(off.x) * 42.0 + abs(off.y) * 4.5)) + max(0.0, 1.0 - (abs(off.y) * 42.0 + abs(off.x) * 4.5));
	return min(star, 1.0) * flash * step(1.0 - share, hash(cell + 139.0));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float light = fog_light(world);
	float ground = texture(heights, (world / cell_size + cells * 0.5 + 0.5) / (cells + 1.0)).r;
	// The sea goes on around the map, and gets deep there wherever it begins.
	vec2 beyond = max(abs(world) - cells * cell_size * 0.5, vec2(0.0));
	float depth = max(water_level - ground, 0.0) + (beyond.x + beyond.y) * 0.3;

	// Two sets of ripples across each other, and slow swells.
	vec3 one = value_noise(world * 0.9 + vec2(TIME * 0.5, TIME * 0.28));
	vec3 two = value_noise(world * vec2(1.9, 1.6) - vec2(TIME * 0.42, -TIME * 0.6));
	vec3 swell = value_noise(world * 0.16 + TIME * 0.09);
	vec2 tilt = one.yz * 0.07 + two.yz * 0.06;
	// Too small to see from far away, where they would only flicker.
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(35.0, 130.0, away);
	vec3 up = normalize(vec3(-tilt.x * near, 1.0, -tilt.y * near));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);

	float far_down = depth + (swell.x - 0.5) * 0.35;
	vec3 color = mix(mix(shallow, middle, smoothstep(0.0, 0.9, far_down)), deep, smoothstep(0.7, 3.2, far_down));
	color *= 0.94 + 0.12 * mix(0.5, one.x * two.x * 2.0, near);

	// Light on the ground below, for as long as one sees that, and fainter in the deep.
	float dancing = net(world * 0.55 + tilt * 0.6) * mix(1.0, 0.16, smoothstep(0.3, 2.4, depth)) * smoothstep(0.02, 0.25, depth) * (1.0 - smoothstep(70.0, 190.0, away));
	color = mix(color, foam, dancing * 0.42);

	// What one looks across at mirrors the sky.
	float across = pow(1.0 - clamp(dot(normalize(VIEW), normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz)), 0.0, 1.0), 3.0);
	color = mix(color, mirrored, across * 0.5);

	// Waves that run up the shore, and one that stays.
	float ragged = one.x * 0.6 + two.x * 0.4;
	float wave = fract(depth * 3.2 + TIME * 0.17 + swell.x * 1.5);
	float line = smoothstep(0.80, 0.92, wave) * (1.0 - smoothstep(0.92, 1.0, wave)) * smoothstep(0.42, 0.08, depth);
	line = max(line * smoothstep(0.3, 0.6, ragged) * 1.1, smoothstep(0.08, 0.02, depth + (ragged - 0.5) * 0.1) * 0.8);
	color = mix(color, foam, clamp(line, 0.0, 1.0));

	// Coarser further off, where small ones couldn't be told apart.
	float stars = sparkle(world * 1.1, 0.5) * (1.0 - smoothstep(28.0, 55.0, away)) + sparkle(world * 0.36 + 5.0, 0.55) * smoothstep(22.0, 50.0, away) * (1.0 - smoothstep(150.0, 260.0, away));
	stars *= smoothstep(0.1, 0.5, depth);

	float bog = smoothstep(0.15, 0.6, texture(mire, (world / cell_size + cells * 0.5 + 0.5) / (cells + 1.0)).r);
	float scum = 0.0;
	if (bog > 0.0) {
		// Duckweed in rafts that drift, with dark water between them, and a bubble now and then.
		vec2 drift = world + vec2(TIME * 0.05, sin(TIME * 0.07) * 0.6);
		float raft = value_noise(drift * 0.33).x * 0.6 + value_noise(drift * 1.15 + 7.0).x * 0.4;
		scum = smoothstep(0.5, 0.58, raft);
		float leaves = hash(floor(drift * 9.0));
		vec3 murk = mix(vec3(0.19, 0.29, 0.09), vec3(0.06, 0.125, 0.05), smoothstep(0.0, 0.4, depth));
		murk = mix(murk, vec3(0.30, 0.42, 0.26), across * 0.55);
		vec3 weed = mix(vec3(0.27, 0.40, 0.09), vec3(0.50, 0.62, 0.17), leaves) * (0.85 + 0.3 * one.x);
		vec2 cell = floor(world * 0.8);
		float beat = fract(TIME * 0.22 + hash(cell + 9.0));
		float ring = abs(length(fract(world * 0.8) - 0.5) - beat * 0.35);
		float bubble = step(0.86, hash(cell + 51.0)) * smoothstep(0.03, 0.0, ring) * (1.0 - beat) * near;
		color = mix(color, mix(mix(murk, weed, scum), vec3(0.62, 0.72, 0.42), bubble * 0.8), bog);
		stars *= 1.0 - bog;
	}

	ALBEDO = mix(color, vec3(1.0), stars) * light;
	EMISSION = vec3(0.0);
	float seen = mix(0.26, 0.93, smoothstep(0.0, 2.6, depth));
	ALPHA = mix(1.0, max(max(max(seen, across * 0.85), line * 0.9), max(dancing * 0.5, stars)), light);
	ALPHA = mix(ALPHA, mix(1.0, mix(0.72, 0.965, smoothstep(0.0, 0.22, depth)), light), bog);
	ROUGHNESS = mix(mix(0.4, 0.14, near), mix(0.22, 0.85, scum), bog);
	SPECULAR = mix(0.55, 0.3, bog) * light;
}

void light() {
	// Lit from above more than by where the sun stands, so it stays bright, and sparkles where the sun is mirrored.
	float toward = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += mix(toward, 1.0, 0.25) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += pow(clamp(dot(NORMAL, half_way), 0.0, 1.0), 260.0) * 1.6 * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
