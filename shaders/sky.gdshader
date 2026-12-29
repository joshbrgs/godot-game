shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// What is above in first person: drifting clouds, the sun, and at night the moon and stars. Drawn on a dome around the
// camera rather than as a sky, since that would be rendered anew for reflections all the time.

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 lit : source_color;
uniform vec3 shaded : source_color;
uniform vec3 sun_color : source_color;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
// From 0 by day to 1 at night.
uniform float dark = 0.0;
// How much of the sky is covered.
uniform float cover = 0.5;

varying vec3 way;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float cloud(vec2 where) {
	float broad = texture(clouds, where * 0.11 + TIME * vec2(0.0009, 0.0003)).r;
	float fine = texture(clouds, where * 0.43 + TIME * vec2(0.0016, 0.0009)).r;
	float wisps = texture(clouds, where * 1.7 + TIME * vec2(0.002, 0.003)).r;
	return broad * 0.6 + fine * 0.28 + wisps * 0.12;
}

void vertex() {
	way = VERTEX;
}

void fragment() {
	vec3 ray = normalize(way);
	float height = max(ray.y, 0.0);
	vec3 color = mix(horizon, zenith, 1.0 - pow(1.0 - height, 3.0));
	float towards = max(dot(ray, to_sun), 0.0);
	// A glow around it, and the disc itself.
	color += sun_color * (pow(towards, 6.0) * 0.12 + pow(towards, 60.0) * 0.25) * (1.0 - dark * 0.7);
	float disc = smoothstep(0.99955, 0.9997, towards);
	float stars = 0.0;
	if (dark > 0.3 && height > 0.02) {
		// On a grid over the sphere, each in its own place.
		vec2 grid = vec2(atan(ray.x, ray.z) * 60.0 * sqrt(1.0 - height * height), asin(height) * 60.0);
		vec2 cell = floor(grid);
		float luck = hash(cell);
		vec2 place = vec2(hash(cell + 7.0), hash(cell + 19.0)) * 0.6 + 0.2;
		float twinkle = 0.75 + 0.25 * sin(TIME * (1.0 + luck * 3.0) + luck * 50.0);
		stars = step(0.86, luck) * smoothstep(0.09, 0.0, distance(fract(grid), place)) * twinkle * (luck - 0.8) * 6.0;
		stars *= smoothstep(0.3, 0.9, dark) * smoothstep(0.02, 0.2, height);
	}
	color += stars;
	color = mix(color, mix(sun_color * 1.6, vec3(0.85, 0.9, 1.0), dark), disc);
	if (ray.y > 0.0) {
		vec2 where = ray.xz / (ray.y + 0.13);
		float thick = cloud(where);
		float edge = 1.0 - cover;
		float there = smoothstep(edge, edge + 0.16, thick);
		// Bright where it is thinner towards the sun.
		float lee = clamp((thick - cloud(where + to_sun.xz * 0.22)) * 4.0 + 0.55, 0.0, 1.0);
		vec3 body = mix(shaded, lit, lee) + sun_color * pow(towards, 8.0) * 0.3 * (1.0 - there * 0.5) * (1.0 - dark);
		color = mix(color, body, there * 0.92 * smoothstep(0.0, 0.16, ray.y));
	}
	ALBEDO = color;
}
