shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light that falls through gaps between the trees, made visible by the mist. Strips that point to the sun and turn
// towards the player. They stand where canopy_gap() lets light through to the ground. See Undergrowth.

#include "growing.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.86, 0.6);
// None at night or around noon, when they are hard to see.
uniform float strength = 0.0;
const float LONG = 15.0;

varying float shown;

void vertex() {
	vec2 foot = MODEL_MATRIX[3].xz;
	foot += (vec2(hash(foot + 5.0), hash(foot + 17.0)) - 0.5) * 3.0;
	Spot spot = spot_at(foot);
	float away = distance(foot, eyes);
	float wide = mix(0.35, 1.1, hash(foot * 1.7));
	shown = strength * canopy_gap(vec3(foot.x, 0.0, foot.y)) * smoothstep(0.15, 0.5, spot.wood)
			* smoothstep(3.0, 9.0, away) * smoothstep(reach, reach * 0.6, away) * mix(0.4, 1.0, hash(foot * 2.3));
	vec3 at = vec3(foot.x, spot.height, foot.y) + sunward * UV.y * LONG;
	vec3 aside = normalize(cross(sunward, CAMERA_POSITION_WORLD - at));
	at += aside * (UV.x - 0.5) * 2.0 * wide * step(0.004, shown);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.45, UV.y);
	ALBEDO = color;
	ALPHA = shown * across * across * along;
}
