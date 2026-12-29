shader_type spatial;
render_mode cull_disabled;
// Trunks, stems and stones in first person. Made by tools/build_woods.gd, with the same numbers as leaves.gdshader;
// without a picture where UV2.x is negative.

#include "wind.gdshaderinc"
#include "fog.gdshaderinc"

uniform sampler2DArray bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool fogged = false;

varying flat float picture;
varying vec3 at;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 foot = MODEL_MATRIX[3].xyz;
	float high = max(world.y - foot.y, 0.0);
	vec2 bend = blown(foot.xz, high, TIME, 0.35) * UV2.y * high * high;
	at = world + vec3(bend.x, 0.0, bend.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	picture = UV2.x;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
}

void fragment() {
	float light = fogged ? fog_light(at.xz) : 1.0;
	vec3 color = COLOR.rgb;
	vec3 normal = NORMAL;
	if (picture >= 0.0) {
		vec4 grain = texture(bark, vec3(UV, picture));
		color *= grain.rgb;
		// Its cracks and plates catch the light.
		vec3 across = dFdx(VERTEX);
		vec3 down = dFdy(VERTEX);
		float height = grain.a * 0.035;
		vec3 r1 = cross(down, NORMAL);
		vec3 r2 = cross(NORMAL, across);
		float size = dot(across, r1);
		vec3 slope = sign(size) * (dFdx(height) * r1 + dFdy(height) * r2);
		normal = normalize(max(abs(size), 1e-7) * NORMAL - slope * smoothstep(25.0, 4.0, -VERTEX.z));
	}
	// Moss and damp near the ground.
	NORMAL = normal;
	ALBEDO = color * light;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15 * light;
}
