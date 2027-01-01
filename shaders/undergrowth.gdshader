shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Grass around a captain. UV.y is how far up a blade it is, UV.x which blade. See Undergrowth.

#include "growing.gdshaderinc"

uniform vec3 foot_color : source_color = vec3(0.13, 0.28, 0.26);
uniform vec3 tip_color : source_color = vec3(0.53, 0.72, 0.42);
uniform vec3 dry_color : source_color = vec3(0.8, 0.72, 0.46);

varying vec3 color;
varying vec2 world_at;

void vertex() {
	vec2 foot = MODEL_MATRIX[3].xz;
	float luck = hash(foot * 7.31);
	// So that no two squares are alike.
	foot += (vec2(hash(foot + 3.0), hash(foot + 11.0)) - 0.5) * 0.5;
	Spot spot = spot_at(foot);
	float patches = value_noise(foot * 0.16);
	float fine = value_noise(foot * 0.7 + 30.0);
	// Short and sparse under trees, up to the knees in the open.
	float thick = spot.grass * mix(1.0, 0.5, smoothstep(0.25, 0.8, spot.wood)) * mix(0.55, 1.15, fine);
	float size = step(luck, thick) * nearby(foot, hash(foot * 3.7));
	float high = mix(0.2, 0.52, smoothstep(0.25, 0.8, patches)) * mix(0.75, 1.25, fine) * mix(1.0, 0.7, smoothstep(0.3, 0.9, spot.wood));
	vec3 out_of = mat3(MODEL_MATRIX) * VERTEX;
	out_of *= vec3(1.0, high, 1.0) * size;
	vec2 bend = blown(foot, UV.y, TIME, 0.35) * 0.32 * high * UV.y * UV.y * size;
	vec3 at = vec3(foot.x, spot.height - 0.02, foot.y) + out_of + vec3(bend.x, 0.0, bend.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * (spot.up + vec3(bend.x, 0.0, bend.y)));
	world_at = foot;
	float dry = smoothstep(0.55, 0.85, value_noise(foot * 0.11 + 70.0) * 0.7 + hash(foot + UV.x) * 0.4 + spot.dead);
	vec3 tip = mix(tip_color, dry_color, dry) * mix(0.8, 1.15, hash(foot * 1.3 + UV.x * 5.0));
	color = mix(foot_color, tip, UV.y * UV.y * 0.6 + UV.y * 0.4);
	color = mix(color, dot(color, vec3(0.3, 0.55, 0.15)) * vec3(1.45, 1.02, 0.55), smoothstep(0.2, 0.9, spot.dead));
}

void fragment() {
	// Lit like the ground it grows on, from both sides.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(NORMAL);
	if (dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) < 0.0) {
		NORMAL = -NORMAL;
	}
	float light = fog_light(world_at);
	ALBEDO = color * light;
	BACKLIGHT = color * 0.5 * light;
	ROUGHNESS = 0.9;
}
