shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Ferns around a captain, thickest under trees. See Undergrowth.

#include "growing.gdshaderinc"

uniform sampler2DArray leaves : source_color, filter_linear_mipmap, repeat_disable;

varying flat float picture;
varying vec2 world_at;

void vertex() {
	vec2 foot = MODEL_MATRIX[3].xz;
	float luck = hash(foot * 5.17);
	foot += (vec2(hash(foot + 5.0), hash(foot + 17.0)) - 0.5) * 1.2;
	Spot spot = spot_at(foot);
	float patches = value_noise(foot * 0.12 + 200.0);
	float thick = spot.grass * smoothstep(0.08, 0.5, spot.wood) * smoothstep(0.32, 0.6, patches);
	float size = step(luck, thick) * nearby(foot, hash(foot * 2.9)) * mix(0.6, 1.15, hash(foot * 9.1));
	vec3 out_of = mat3(MODEL_MATRIX) * VERTEX * size;
	vec2 bend = blown(foot, out_of.y, TIME, 0.35) * 0.25 * out_of.y * out_of.y;
	vec3 at = vec3(foot.x, spot.height - 0.03, foot.y) + out_of + vec3(bend.x, 0.0, bend.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	picture = UV2.x;
	world_at = foot;
	COLOR.rgb *= mix(vec3(0.8, 0.9, 0.8), vec3(1.2, 1.05, 0.8), hash(foot));
}

void fragment() {
	vec4 seen = texture(leaves, vec3(UV, picture));
	vec2 texels = max(abs(dFdx(UV)), abs(dFdy(UV))) * 512.0;
	float blur = max(log2(max(max(texels.x, texels.y), 0.001)), 0.0);
	float light = fog_light(world_at);
	ALBEDO = seen.rgb * COLOR.rgb * light;
	BACKLIGHT = ALBEDO * vec3(0.8, 0.9, 0.4);
	ROUGHNESS = 0.85;
	ALPHA = seen.a * (1.0 + blur * 0.1);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
