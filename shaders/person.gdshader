shader_type spatial;
// The body of someone with bones; see components/rigged_squad.gd and components/features.gd. Skin, forearms, shirt,
// trousers and boots each have their own colour, set for each person, and the sash at the waist is in the team colour.
// Which a point belongs to is in the red of its vertex colour, in fifths, from the bone it moves with most; the green
// says how near a hem it is. Clothes have the weave of cloth and boots the grain of leather, from the pictures every
// model uses (tools/build_textures.gd), laid on where each point is when standing still (CUSTOM0, its facing in
// CUSTOM1), so that they stay put on the body while it moves.
render_mode cull_back;

#include "fog.gdshaderinc"

global uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform bool surfaces_shown;

// Which pictures, and the metres each covers; see shaders/model.gdshader.
const float STONE = 1.0;
const float LEATHER = 7.0;
const float CLOTH = 9.0;
const float FUR = 11.0;
const float FUR_TILE = 0.35;
const float GRIME_TILE = 0.9;
const float LEATHER_TILE = 0.5;
const float CLOTH_TILE = 0.7;

instance uniform vec4 skin : source_color = vec4(0.79, 0.6, 0.47, 1.0);
instance uniform vec4 forearms : source_color = vec4(0.79, 0.6, 0.47, 1.0);
instance uniform vec4 shirt : source_color = vec4(0.42, 0.37, 0.3, 1.0);
instance uniform vec4 trousers : source_color = vec4(0.3, 0.25, 0.2, 1.0);
instance uniform vec4 boots : source_color = vec4(0.23, 0.16, 0.12, 1.0);
instance uniform vec4 team : source_color = vec4(0.2, 0.4, 0.9, 1.0);
// Whose skin is a coat of fur (werewolves), and how dirty and mouldering they are (the dead, trolls), from 0 to 1.
instance uniform float furred = 0.0;
instance uniform float grime = 0.0;

varying flat float region;
varying float hem;
varying vec3 rest;
varying vec3 rest_facing;
varying vec2 world;
varying flat float linear;

void vertex() {
	region = COLOR.r;
	hem = COLOR.g;
	rest = CUSTOM0.xyz;
	rest_facing = CUSTOM1.xyz;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	linear = OUTPUT_IS_SRGB ? 1.0 : 2.2;
}

// The picture seen from the three sides, each as much as the surface faces that way.
vec4 laid_on(float layer, float tile) {
	vec3 share = pow(abs(rest_facing), vec3(4.0));
	share /= max(share.x + share.y + share.z, 0.0001);
	vec3 at = rest / tile;
	return texture(surfaces, vec3(at.zy, layer)) * share.x + texture(surfaces, vec3(at.xz, layer)) * share.y
			+ texture(surfaces, vec3(at.xy, layer)) * share.z;
}

void fragment() {
	int part = int(round(region * 5.0));
	vec3 color = part == 0 ? skin.rgb : part == 1 ? forearms.rgb : part == 2 ? shirt.rgb : part == 3 ? trousers.rgb
			: part == 4 ? boots.rgb : team.rgb;
	bool bare = part == 0 || (part == 1 && distance(forearms.rgb, skin.rgb) < 0.001)
			|| (part == 2 && distance(shirt.rgb, skin.rgb) < 0.001);
	float rough = bare ? 0.6 : 0.92;
	if (furred > 0.5 && part != 5) {
		if (surfaces_shown) {
			vec4 found = laid_on(FUR, FUR_TILE);
			color *= pow(mix(vec3(1.0), found.rgb * 2.0, 0.9), vec3(linear));
			color *= mix(0.65, 1.0, found.a);
		}
		rough = 0.95;
		bare = false;
	} else if (!bare) {
		if (surfaces_shown) {
			bool leather = part == 4;
			vec4 found = laid_on(leather ? LEATHER : CLOTH, leather ? LEATHER_TILE : CLOTH_TILE);
			color *= pow(mix(vec3(1.0), found.rgb * 2.0, 0.8), vec3(linear));
			color *= mix(0.8, 1.0, smoothstep(0.0, 0.45, found.a));
			rough = leather ? mix(0.88, 0.55, found.a) : mix(0.96, 0.86, found.a);
		}
		// Stitched hems and folds where one thing meets another.
		color *= 1.0 - 0.32 * smoothstep(0.35, 1.0, hem);
	} else {
		// A little life in the skin: warmer and darker where it turns away.
		BACKLIGHT = color * 0.18;
	}
	if (grime > 0.0 && surfaces_shown) {
		// Blotches of dirt and mould.
		float blot = smoothstep(0.35, 0.75, laid_on(STONE, GRIME_TILE).a);
		color = mix(color, color * vec3(0.55, 0.6, 0.5), blot * grime);
	}
	ALBEDO = color * fog_light(world);
	ROUGHNESS = rough;
	SPECULAR = bare ? 0.35 : 0.2;
}
