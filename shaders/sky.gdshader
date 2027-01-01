shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// What is above in first person: drifting clouds, the sun, and at night the moon and stars. Drawn on a dome around the
// camera rather than as a sky, since that would be rendered anew for reflections all the time. Painted, like the rest of
// the storybook look: the moon is far too large, the clouds have edges, and there are northern lights.

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
// Of the sky over the land where the sun comes up or goes down.
uniform vec3 glow : source_color;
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
	return broad * 0.7 + fine * 0.26 + wisps * 0.04;
}

void vertex() {
	way = VERTEX;
}

void fragment() {
	vec3 ray = normalize(way);
	float height = max(ray.y, 0.0);
	vec3 color = mix(horizon, zenith, 1.0 - pow(1.0 - height, 3.0));
	float towards = max(dot(ray, to_sun), 0.0);
	float beside = dot(normalize(ray.xz + 0.0001), normalize(to_sun.xz + 0.0001)) * 0.5 + 0.5;
	color = mix(color, glow, pow(beside, 4.0) * pow(1.0 - height, 5.0) * (1.0 - smoothstep(0.35, 0.8, to_sun.y)) * 0.85);
	// A glow around it, and the disc itself.
	color += sun_color * (pow(towards, 6.0) * 0.12 + pow(towards, 60.0) * 0.25) * (1.0 - dark * 0.7);
	float off = acos(clamp(dot(ray, to_sun), -1.0, 1.0));
	float size = mix(0.045, 0.085, dark);
	float disc = smoothstep(size, size * 0.965, off);
	color += mix(sun_color, vec3(1.0, 0.93, 0.8), dark) * exp(-off * 7.0) * 0.28;
	// The seas of the moon, round ones, the way one would draw them.
	vec3 side = normalize(cross(to_sun, vec3(0.0, 1.0, 0.001)));
	vec2 face = vec2(dot(ray, side), dot(ray, cross(side, to_sun))) / size;
	float seas = smoothstep(0.36, 0.3, length(face - vec2(-0.32, 0.28))) + smoothstep(0.24, 0.19, length(face - vec2(0.33, -0.1)))
			+ smoothstep(0.17, 0.13, length(face - vec2(-0.12, -0.5))) + smoothstep(0.13, 0.1, length(face - vec2(0.3, 0.52)));
	if (dark > 0.4 && height > 0.05) {
		// Curtains of light.
		vec2 above = ray.xz / (ray.y + 0.22);
		float wave = above.y * 0.9 + 0.55 * sin(above.x * 1.3 + TIME * 0.05) + texture(clouds, above * 0.07 + TIME * 0.0015).r;
		float band = pow(abs(sin(wave * 1.9)), 9.0) * smoothstep(0.1, 0.34, ray.y) * smoothstep(0.95, 0.45, ray.y);
		band *= 0.3 + texture(clouds, vec2(above.x * 0.5, above.y * 0.1 + TIME * 0.004)).r;
		color += mix(vec3(0.05, 0.7, 0.45), vec3(0.4, 0.12, 0.85), smoothstep(0.15, 0.6, ray.y)) * band * smoothstep(0.4, 0.95, dark) * 0.35;
	}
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
	color = mix(color, mix(sun_color * 1.6, vec3(1.0, 0.94, 0.82) * (1.1 - min(seas, 1.0) * 0.18), dark), disc);
	if (ray.y > 0.0) {
		vec2 where = ray.xz / (ray.y + 0.13);
		float thick = cloud(where);
		float edge = 1.0 - cover;
		float there = smoothstep(edge, edge + 0.08, thick);
		// Bright where it is thinner towards the sun.
		float lee = clamp((thick - cloud(where + to_sun.xz * 0.22)) * 4.0 + 0.55, 0.0, 1.0);
		// In a few steps, as with a brush.
		lee = mix(lee, floor(lee * 4.0 + 0.5) / 4.0, 0.7);
		vec3 body = mix(shaded, lit, lee) + sun_color * pow(towards, 8.0) * 0.3 * (1.0 - there * 0.5) * (1.0 - dark);
		color = mix(color, body, there * 0.92 * smoothstep(0.0, 0.16, ray.y));
	}
	ALBEDO = color;
}
