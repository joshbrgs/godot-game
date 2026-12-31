shader_type spatial;
// Things scanned from photographs, with pictures of their own (tools/build_scans.gd). They follow the fog of war, and
// have snow on top where it is high enough.

#include "fog.gdshaderinc"

uniform sampler2D colours : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// From this height on there is snow on them.
uniform float snow_from = 2.6;

const vec3 STONE = vec3(1.12, 1.2, 1.3);

varying vec3 at;
varying float up;
varying float snow;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	snow = smoothstep(snow_from, snow_from + 1.6, MODEL_MATRIX[3].y);
}

void fragment() {
	float light = fog_light(at.xz);
	vec3 seen = texture(colours, UV).rgb;
	// The stone of this land is grey, whatever that of the photograph is.
	seen = mix(seen, dot(seen, vec3(0.3, 0.59, 0.11)) * STONE, 0.82);
	float cap = snow * smoothstep(0.35, 0.7, up);
	ALBEDO = mix(seen, vec3(0.8, 0.85, 0.9), cap) * light;
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.3, cap);
	ROUGHNESS = 0.92;
	SPECULAR = 0.3 * light;
}
