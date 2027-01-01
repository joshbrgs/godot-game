shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// People with bones in the storybook look, all their parts alike: bodies, heads, faces, hair, helmets; see
// components/rigged_squad.gd and art/blender/storybook_folk.py. What is dyed has only light and dark in its vertex
// colours, and its number in UV.x, in sixteenths; the colours themselves are each person's own (Features). The rest is
// lit as in shaders/storybook.gdshader. Vertex alpha 0 shines by itself.

#include "fog.gdshaderinc"

const float FACETS = 0.5;
const vec3 EDGE_LIGHT = vec3(0.34, 0.47, 1.0);

instance uniform vec4 skin : source_color = vec4(0.79, 0.6, 0.47, 1.0);
instance uniform vec4 shirt : source_color = vec4(0.42, 0.37, 0.3, 1.0);
instance uniform vec4 sleeves : source_color = vec4(0.42, 0.37, 0.3, 1.0);
instance uniform vec4 trousers : source_color = vec4(0.3, 0.25, 0.2, 1.0);
instance uniform vec4 boots : source_color = vec4(0.23, 0.16, 0.12, 1.0);
instance uniform vec4 team : source_color = vec4(0.2, 0.4, 0.9, 1.0);
instance uniform vec4 hair : source_color = vec4(0.25, 0.17, 0.12, 1.0);
instance uniform vec4 eyes : source_color = vec4(0.16, 0.11, 0.1, 1.0);
instance uniform vec4 cloak : source_color = vec4(0.3, 0.2, 0.25, 1.0);
// How much their eyes shine in the dark.
instance uniform float shining = 0.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
}

void fragment() {
	int dye = int(UV.x * 16.0);
	vec3 color = COLOR.rgb * (dye == 1 ? skin.rgb : dye == 2 ? shirt.rgb : dye == 3 ? sleeves.rgb : dye == 4 ? trousers.rgb
			: dye == 5 ? boots.rgb : dye == 6 ? team.rgb : dye == 7 ? hair.rgb : dye == 8 ? eyes.rgb : dye == 9 ? cloak.rgb : vec3(1.0));
	vec3 soft = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 flat_one = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_one *= sign(dot(flat_one, VIEW));
	// Faces are softer than what people wear.
	NORMAL = normalize(mix(soft, flat_one, dye == 1 ? FACETS * 0.5 : FACETS));
	float light = fog_light(world);
	float glows = dye == 8 ? shining : 1.0 - COLOR.a;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = color * light * (1.0 - glows * 0.7);
	EMISSION = (color * glows * (dye == 8 ? 1.1 : 1.15) + EDGE_LIGHT * color * edge * 0.3 * (1.0 - glows)) * light;
	BACKLIGHT = dye == 1 ? color * 0.15 * light : vec3(0.0);
	ROUGHNESS = dye == 8 ? 0.25 : 0.8;
	SPECULAR = 0.25 * light;
}
