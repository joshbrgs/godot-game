shader_type spatial;
render_mode specular_schlick_ggx;
// A still lake in facets: it has the colours of the sky in it, and a broken road of light under the moon.

uniform vec3 deep : source_color = vec3(0.05, 0.1, 0.22);
uniform vec3 sky_low : source_color = vec3(0.72, 0.5, 0.66);
uniform vec3 sky_high : source_color = vec3(0.16, 0.17, 0.42);
uniform vec3 disc_color : source_color = vec3(1.0, 0.95, 0.84);
uniform vec3 disc_way = vec3(0.32, 0.3, -0.9);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float far = 1.0 + length(at.xz) * 0.006;
	VERTEX.y += (sin(at.x * 0.9 + TIME * 0.7) + sin(at.z * 1.1 - TIME * 0.55 + at.x * 0.4)) * 0.045 * far;
	at.y += VERTEX.y;
}

void fragment() {
	vec3 facet = normalize(cross(dFdy(at), dFdx(at)));
	facet *= sign(facet.y);
	vec3 eye = normalize(at - CAMERA_POSITION_WORLD);
	vec3 back = reflect(eye, facet);
	float low = 1.0 - smoothstep(0.0, 0.4, back.y);
	float skims = pow(1.0 - clamp(dot(-eye, facet), 0.0, 1.0), 3.0);
	vec3 color = mix(deep, mix(sky_high, sky_low, low), 0.18 + 0.72 * skims);
	float road = pow(clamp(dot(normalize(back * vec3(1.0, 0.45, 1.0)), normalize(disc_way * vec3(1.0, 0.45, 1.0))), 0.0, 1.0), 260.0);
	ALBEDO = color * 0.25;
	EMISSION = color * 0.75 + disc_color * road * 1.1;
	ROUGHNESS = 0.25;
	SPECULAR = 0.3;
}
