shader_type spatial;
// Parts of art/models/people that are fur (a werewolf's mane, tail and head), in the colour they are given and with
// the same coat as furred bodies in shaders/person.gdshader, laid on where each point is on the part itself.
render_mode cull_back;

#include "fog.gdshaderinc"

global uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform bool surfaces_shown;

const float FUR = 11.0;
const float FUR_TILE = 0.35;

uniform vec3 coat : source_color = vec3(0.3, 0.25, 0.22);

varying vec3 local;
varying vec3 facing;
varying vec2 world;
varying flat float linear;

void vertex() {
	local = VERTEX;
	facing = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	linear = OUTPUT_IS_SRGB ? 1.0 : 2.2;
}

void fragment() {
	vec3 color = coat * COLOR.rgb;
	if (surfaces_shown) {
		vec3 share = pow(abs(facing), vec3(4.0));
		share /= max(share.x + share.y + share.z, 0.0001);
		vec3 at = local / FUR_TILE;
		vec4 found = texture(surfaces, vec3(at.zy, FUR)) * share.x + texture(surfaces, vec3(at.xz, FUR)) * share.y
				+ texture(surfaces, vec3(at.xy, FUR)) * share.z;
		color *= pow(mix(vec3(1.0), found.rgb * 2.0, 0.9), vec3(linear));
		color *= mix(0.65, 1.0, found.a);
	}
	ALBEDO = color * fog_light(world);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
