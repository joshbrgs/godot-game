shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// The storybook look (art/blender/storybook.py): colours painted on every face, facets that are still soft, light that
// wraps round things, and a thin bright rim. Vertex alpha 0 shines by itself: windows, fire, the gills of mushrooms.

#include "fog.gdshaderinc"

// How much one sees of the facets, from 0 to 1.
uniform float facets : hint_range(0.0, 1.0) = 0.6;
// Bends in the wind, for each square metre of its height.
uniform float bends = 0.0;
// Dances like a flame, by this much.
uniform float burns = 0.0;
uniform float shine = 1.15;
uniform vec3 rim_color : source_color = vec3(0.62, 0.72, 1.0);
uniform float rim = 0.3;
// No two plants or stones quite the same colour.
uniform float variety = 0.0;
// Trees carry what the player sees of them in their own colour instead; see Forest.
uniform bool fogged = true;
// Where everything has died; see Blight.
uniform sampler2D blighted : filter_linear, repeat_disable, hint_default_black;
uniform float cells = 64.0;
uniform float cell_size = 2.0;
instance uniform vec4 tint : source_color = vec4(1.0);

varying vec2 world;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 foot = MODEL_MATRIX[3].xyz;
	float high = max(at.y - foot.y, 0.0);
	if (bends > 0.0) {
		float gust = sin(TIME * 0.9 - foot.x * 0.21 - foot.z * 0.13) * 0.5 + 0.5;
		float tremble = sin(TIME * 2.7 + at.x * 1.3 + at.z * 1.9) * 0.25;
		at.xz += vec2(0.9, 0.35) * (gust * 0.9 + tremble) * bends * high * high;
	}
	if (burns > 0.0) {
		float beat = TIME * 7.0 + foot.x;
		at.x += sin(beat + high * 5.0 + VERTEX.z * 9.0) * burns * high;
		at.z += cos(beat * 0.83 + high * 6.0 + VERTEX.x * 9.0) * burns * high;
		at.y += sin(beat * 1.7 + VERTEX.x * 21.0 + VERTEX.z * 17.0) * burns * high * 0.9;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	world = at.xz;
	COLOR.rgb *= mix(vec3(1.0), mix(vec3(0.82, 0.9, 1.05), vec3(1.2, 1.06, 0.86), hash(floor(foot.xz * 3.0))), variety);
	if (variety > 0.0) {
		float dead = textureLod(blighted, foot.xz / cell_size / cells + 0.5, 0.0).r;
		COLOR.rgb = mix(COLOR.rgb, dot(COLOR.rgb, vec3(0.3, 0.55, 0.15)) * vec3(1.35, 1.0, 0.58), smoothstep(0.15, 0.7, dead));
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
}

void fragment() {
	vec3 soft = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 flat_one = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_one *= sign(dot(flat_one, VIEW));
	// Facing away from the eye only happens to soft ones, at the edge.
	NORMAL = normalize(mix(soft, flat_one, facets));
	float light = fogged ? fog_light(world) : 1.0;
	vec3 color = COLOR.rgb * tint.rgb;
	float glows = 1.0 - COLOR.a;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = color * light * (1.0 - glows * 0.7);
	EMISSION = (color * glows * shine + rim_color * color * edge * rim * (1.0 - glows)) * light;
	ROUGHNESS = 0.82;
	SPECULAR = 0.25 * light;
}
