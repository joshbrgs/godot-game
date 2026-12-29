shader_type spatial;
render_mode depth_draw_never;

#include "fog.gdshaderinc"

uniform vec3 shallow : source_color = vec3(0.27, 0.52, 0.53);
uniform vec3 deep : source_color = vec3(0.10, 0.27, 0.38);
uniform vec3 foam : source_color = vec3(0.86, 0.92, 0.93);
// Height of the ground, one pixel for each corner of a cell. Set by Terrain.
uniform sampler2D heights : filter_linear, repeat_disable, hint_default_black;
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

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float light = fog_light(world);
	float ground = texture(heights, (world / cell_size + cells * 0.5 + 0.5) / (cells + 1.0)).r;
	float depth = max(water_level - ground, 0.0);

	// Two sets of ripples across each other, and slow swells.
	vec3 one = value_noise(world * 0.9 + vec2(TIME * 0.5, TIME * 0.28));
	vec3 two = value_noise(world * vec2(1.9, 1.6) - vec2(TIME * 0.42, -TIME * 0.6));
	vec3 swell = value_noise(world * 0.16 + TIME * 0.09);
	vec2 tilt = one.yz * 0.10 + two.yz * 0.09;
	// Too small to see from far away, where they would only flicker.
	float near = 1.0 - smoothstep(35.0, 130.0, length(VERTEX));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-tilt.x * near, 1.0, -tilt.y * near)), 0.0)).xyz);

	vec3 color = mix(shallow, deep, smoothstep(0.0, 1.1, depth + (swell.x - 0.5) * 0.3));
	color *= 0.9 + 0.22 * mix(0.5, one.x * two.x * 2.0, near);

	// Waves that run up the shore, and one that stays.
	float ragged = one.x * 0.6 + two.x * 0.4;
	float wave = fract(depth * 3.2 + TIME * 0.17 + swell.x * 1.5);
	float line = smoothstep(0.80, 0.92, wave) * (1.0 - smoothstep(0.92, 1.0, wave)) * smoothstep(0.42, 0.08, depth);
	line = max(line * smoothstep(0.3, 0.6, ragged) * 1.3, smoothstep(0.10, 0.02, depth + (ragged - 0.5) * 0.12) * 0.85);
	color = mix(color, foam, clamp(line, 0.0, 1.0));

	ALBEDO = color * light;
	ALPHA = mix(1.0, max(mix(0.45, 0.92, smoothstep(0.0, 0.9, depth)), line * 0.9), light);
	ROUGHNESS = mix(0.35, 0.12, near);
	SPECULAR = 0.6 * light;
}
