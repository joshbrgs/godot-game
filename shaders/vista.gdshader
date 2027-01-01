shader_type spatial;

// The ranges beyond the edge of the map, which are only there to look at.

#include "fog.gdshaderinc"

global uniform float tall;
// How much of their height is there from above.
const float LOW = 0.2;

uniform sampler2DArray ground : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_color : source_color;
uniform vec3 rock_color : source_color;
uniform vec3 snow_color : source_color;

varying vec3 at;
varying vec3 up;
// The pictures are made to be multiplied with colours the way they look. Only browsers do that; elsewhere light is linear.
varying flat float linear;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void vertex() {
	float height = VERTEX.y;
	VERTEX.y *= height > 0.0 ? mix(LOW, 1.0, tall) : 1.0;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y = height;
	up = NORMAL;
	linear = OUTPUT_IS_SRGB ? 1.0 : 2.2;
}

void fragment() {
	float patches = value_noise(at.xz * 0.05) * 0.6 + value_noise(at.xz * 0.3) * 0.4;
	vec2 side = abs(up.x) > abs(up.z) ? at.zy : at.xy;
	vec3 stone = texture(ground, vec3(mix(side, at.xz, step(0.8, up.y)) / 40.0, 2.0)).rgb * 2.0;
	stone = vec3(mix(0.85, 1.15, patches));
	vec3 woods = grass_color * mix(0.35, 0.8, patches);
	vec3 color = mix(grass_color * mix(0.8, 1.2, patches), woods, smoothstep(2.0, 9.0, at.y));
	float rock = max(smoothstep(0.86, 0.72, up.y + (patches - 0.5) * 0.2), smoothstep(36.0, 60.0, at.y + patches * 20.0));
	color = mix(color, rock_color * stone, rock);
	float snow = smoothstep(78.0, 120.0, at.y + (patches - 0.5) * 70.0) * smoothstep(0.5, 0.68, up.y + (patches - 0.5) * 0.3);
	color = mix(color, snow_color, snow);
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = normalize(mix(NORMAL, facet * sign(dot(facet, NORMAL)), 0.9));
	float seen = fog_light(clamp(at.xz, vec2(-0.5 * fog_map_size + 1.0), vec2(0.5 * fog_map_size - 1.0)));
	ALBEDO = color * seen;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
