shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled;
// Flames and smoke, see components/fire.gd. Everything moves by itself here, so a fire costs nothing between
// the moments when it grows. INSTANCE_CUSTOM: whether it is smoke, a phase, and its size in metres.

global uniform float night;

const float RISE = 7.5;
const vec3 WIND = vec3(1.3, 0.0, 0.5);

varying flat float smoke;
varying flat float phase;
// From 0, where it leaves the fire, to 1, where it is gone.
varying flat float age;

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
	smoke = INSTANCE_CUSTOM.x;
	phase = INSTANCE_CUSTOM.y;
	float size = INSTANCE_CUSTOM.z;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 above = INV_VIEW_MATRIX[1].xyz;
	vec2 corner = vec2(UV.x - 0.5, 1.0 - UV.y);
	if (smoke > 0.5) {
		age = fract(TIME * 0.16 + phase);
		base += vec3(0.0, age * RISE, 0.0) + WIND * age * age * 2.0;
		size *= mix(1.0, 3.6, age);
		VERTEX = base + (right * corner.x + above * (corner.y - 0.5)) * size;
	} else {
		age = 0.0;
		// Upright, but leaning towards the viewer enough to be seen from above.
		vec3 up = normalize(vec3(0.0, 1.0, 0.0) + above * 0.8);
		size *= 0.9 + 0.15 * sin(TIME * 7.0 + phase * 40.0);
		VERTEX = base + right * corner.x * size * 0.85 + up * (corner.y - 0.08) * size * 1.5;
	}
}

void fragment() {
	vec2 at = vec2(UV.x - 0.5, 1.0 - UV.y);
	if (smoke > 0.5) {
		float ragged = value_noise(UV * 4.0 + phase * 50.0 + age * 2.0) * 0.6 + value_noise(UV * 9.0 - age * 3.0 + phase * 20.0) * 0.4;
		float body = 1.0 - smoothstep(0.12, 0.5, length(UV - 0.5) + (ragged - 0.5) * 0.3);
		ALBEDO = mix(vec3(0.05, 0.045, 0.04), vec3(0.24), age * 0.7 + ragged * 0.3) * mix(1.0, 0.25, night);
		ALPHA = body * 0.85 * smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.45, 1.0, age));
	} else {
		float lick = value_noise(vec2(at.x * 5.0 + phase * 60.0, at.y * 3.0 - TIME * 3.2)) * 0.65
				+ value_noise(vec2(at.x * 11.0 - phase * 30.0, at.y * 6.0 - TIME * 5.0)) * 0.35;
		// Wide at the foot, pointed at the top.
		float width = 0.42 * sqrt(max(at.y, 0.0) * 6.0 + 0.1) * (1.0 - at.y);
		float heat = 1.0 - abs(at.x + (lick - 0.5) * 0.35 * at.y) / max(width, 0.001);
		heat -= at.y * 0.35 + (lick - 0.35) * 0.9 * smoothstep(0.1, 0.8, at.y);
		// In steps, to go with the simple shapes.
		vec3 color = mix(vec3(0.85, 0.13, 0.02), vec3(1.0, 0.42, 0.04), smoothstep(0.12, 0.2, heat));
		color = mix(color, vec3(1.0, 0.82, 0.25), smoothstep(0.42, 0.52, heat));
		ALBEDO = color * 1.7;
		ALPHA = smoothstep(0.0, 0.09, heat) * smoothstep(0.0, 0.05, at.y) * 0.95;
	}
}
