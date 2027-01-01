shader_type sky;
// The sky of the storybook look: bands of colour, a moon (or a low sun) that is too big, stars, and northern lights.

uniform vec3 top : source_color = vec3(0.05, 0.06, 0.2);
uniform vec3 middle : source_color = vec3(0.2, 0.2, 0.46);
uniform vec3 low : source_color = vec3(0.72, 0.5, 0.66);
uniform vec3 disc_color : source_color = vec3(1.0, 0.95, 0.84);
uniform vec3 disc_way = vec3(0.32, 0.3, -0.9);
uniform float disc_size = 0.085;
uniform float stars = 1.0;
uniform float lights = 0.7;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(vec3(i, 1.0)), hash(vec3(i + vec2(1.0, 0.0), 1.0)), f.x),
			mix(hash(vec3(i + vec2(0.0, 1.0), 1.0)), hash(vec3(i + vec2(1.0, 1.0), 1.0)), f.x), f.y);
}

void sky() {
	float high = EYEDIR.y;
	vec3 color = mix(low, middle, smoothstep(-0.02, 0.2, high));
	color = mix(color, top, smoothstep(0.15, 0.7, high));
	vec3 way = normalize(disc_way);
	float off = acos(clamp(dot(EYEDIR, way), -1.0, 1.0));
	// Stars, some of them bright.
	vec3 cell = floor(EYEDIR * 95.0);
	vec3 inside = fract(EYEDIR * 95.0) - 0.5;
	float pick = hash(cell);
	float star = step(0.974, pick) * smoothstep(0.32, 0.0, length(inside)) * mix(0.35, 1.3, hash(cell + 7.0));
	star *= 0.75 + 0.25 * sin(TIME * 2.0 + pick * 900.0);
	color += vec3(0.85, 0.9, 1.0) * star * stars * smoothstep(0.03, 0.25, high);
	// Curtains of light.
	if (lights > 0.0 && high > 0.02) {
		vec2 at = EYEDIR.xz / (high + 0.22);
		float wave = at.y * 0.9 + 0.55 * sin(at.x * 1.3 + TIME * 0.05) + 0.5 * noise(at * 1.1 + TIME * 0.02);
		float band = pow(abs(sin(wave * 1.9)), 9.0) * smoothstep(0.1, 0.34, high) * smoothstep(0.95, 0.45, high);
		band *= 0.5 + 0.7 * noise(vec2(at.x * 7.0, at.y * 1.5 + TIME * 0.06));
		color += mix(vec3(0.12, 0.85, 0.66), vec3(0.6, 0.3, 0.95), smoothstep(0.15, 0.6, high)) * band * lights * 0.55;
	}
	color += disc_color * (0.3 * exp(-off * 7.0) + 0.16 * exp(-off * 2.2));
	float disc = smoothstep(disc_size, disc_size * 0.965, off);
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	vec2 face = vec2(dot(EYEDIR, side), dot(EYEDIR, cross(side, way))) / disc_size;
	// Its seas, round ones, the way one would draw them.
	float seas = smoothstep(0.36, 0.3, length(face - vec2(-0.32, 0.28))) + smoothstep(0.24, 0.19, length(face - vec2(0.33, -0.1)))
			+ smoothstep(0.17, 0.13, length(face - vec2(-0.12, -0.5))) + smoothstep(0.13, 0.1, length(face - vec2(0.3, 0.52)));
	seas = min(seas, 1.0) * 0.13 * step(0.5, stars);
	color = mix(color, disc_color * (1.12 - seas), disc);
	COLOR = color;
}
