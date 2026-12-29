// Gusts that cross the land, for whatever grows on it.

const vec2 WIND = vec2(0.93, 0.36);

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

// Towards the sun or the moon.
global uniform vec3 sunward;

// Where light gets through the leaves, from 0 to 1: the same all along each ray.
float canopy_gap(vec3 at) {
	vec2 ground = at.xz - sunward.xz / max(sunward.y, 0.2) * at.y;
	return smoothstep(0.5, 0.62, value_noise(ground * 0.33) * 0.75 + value_noise(ground * 1.1 + 9.0) * 0.25);
}

// How far something with its foot there is blown to the side.
vec2 blown(vec2 foot, float high, float time, float gust_speed) {
	float gust = value_noise((foot - WIND * time * 9.0 * gust_speed) * 0.09);
	float tremble = sin(time * 3.1 + foot.x * 1.7 + foot.y * 2.3 + high) * 0.35;
	return WIND * (gust * 1.5 - 0.3 + tremble * (0.4 + gust));
}
