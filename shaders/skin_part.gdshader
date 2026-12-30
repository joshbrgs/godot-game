shader_type spatial;
// Parts of art/models/people that are skin (the faces from Blender, ears, a troll's brow), lit as the bare skin of
// bodies in shaders/person.gdshader is, so that they meet it without a seam: in the colour they are given, shaded by
// their vertex colour (darker sockets, redder lips), with the same dirt as the body.
render_mode cull_back;

#include "fog.gdshaderinc"

global uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform bool surfaces_shown;

const float STONE = 1.0;
const float GRIME_TILE = 0.9;

// Given as shaders/person.gdshader is given it, for each one.
instance uniform vec4 skin : source_color = vec4(0.79, 0.6, 0.47, 1.0);
uniform float grime = 0.0;

varying vec3 local;
varying vec3 facing;
varying vec2 world;

void vertex() {
	local = VERTEX;
	facing = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 color = skin.rgb * COLOR.rgb;
	if (grime > 0.0 && surfaces_shown) {
		vec3 share = pow(abs(facing), vec3(4.0));
		share /= max(share.x + share.y + share.z, 0.0001);
		vec3 at = local / GRIME_TILE;
		float found = texture(surfaces, vec3(at.zy, STONE)).a * share.x + texture(surfaces, vec3(at.xz, STONE)).a * share.y
				+ texture(surfaces, vec3(at.xy, STONE)).a * share.z;
		color = mix(color, color * vec3(0.55, 0.6, 0.5), smoothstep(0.35, 0.75, found) * grime);
	}
	BACKLIGHT = color * 0.18;
	ALBEDO = color * fog_light(world);
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
}
