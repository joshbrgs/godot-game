shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Branches and leaves in first person, cut out of a picture. Made by tools/build_woods.gd: UV2.x is which picture,
// UV2.y how much it bends for each square metre of its height, and the colour how much light gets there.

#include "wind.gdshaderinc"
#include "fog.gdshaderinc"

uniform sampler2DArray leaves : source_color, filter_linear_mipmap, repeat_disable;
// Trees carry what the player sees of them in their own colour instead; see Forest.
uniform bool fogged = false;
// From this height on there is snow on them.
uniform float snow_from = 2.6;

varying flat float picture;
varying float snow;
varying vec3 at;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 foot = MODEL_MATRIX[3].xyz;
	float high = max(world.y - foot.y, 0.0);
	vec2 bend = blown(foot.xz, high, TIME, 0.35) * UV2.y * high * high;
	// And the branches a little on their own.
	float loose = sin(TIME * 2.3 + world.x * 1.9 + world.z * 1.4 + world.y) * 0.03 * (1.0 - UV.y) * min(high, 1.0);
	at = world + vec3(bend.x, loose, bend.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	picture = UV2.x;
	snow = smoothstep(snow_from, snow_from + 1.6, foot.y);
	COLOR.rgb *= mix(vec3(0.84, 0.92, 0.9), vec3(1.16, 1.06, 0.88), hash(floor(foot.xz * 3.0)));
}

void fragment() {
	vec4 color = texture(leaves, vec3(UV, picture));
	// Far away the picture blurs, and would thin out.
	vec2 texels = max(abs(dFdx(UV)), abs(dFdy(UV))) * 512.0;
	float blur = max(log2(max(max(texels.x, texels.y), 0.001)), 0.0);
	float light = fogged ? fog_light(at.xz) : 1.0;
	vec3 seen = color.rgb * COLOR.rgb;
	float cap = snow * smoothstep(0.25, 0.75, value_noise(at.xz * 3.0 + at.y * 2.0) * 0.7 + (1.0 - UV.y) * 0.4);
	seen = mix(seen, vec3(0.72, 0.78, 0.84) * COLOR.g, cap);
	ALBEDO = seen * light;
	// Light shines through leaves.
	BACKLIGHT = seen * vec3(0.75, 0.85, 0.35) * light * (1.0 - cap);
	ROUGHNESS = 0.8;
	ALPHA = color.a * (1.0 + blur * 0.22);
	if (IN_SHADOW_PASS) {
		ALPHA *= 1.0 - canopy_gap(at);
	}
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}
