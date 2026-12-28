shader_type spatial;
// The ground, darkened by fog of war. Doing it here rather than as a full-screen
// effect avoids reading back the depth buffer, which is slow on mobile-class GPUs.

uniform bool fog_enabled = false;
// Red: visible now. Green: explored.
uniform sampler2D fog_before : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D fog_now : filter_linear, repeat_disable, hint_default_black;
uniform float blend = 1.0;
uniform float map_size = 128.0;
uniform float explored_brightness = 0.38;

varying vec2 map_position;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	map_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / map_size + 0.5;
}

void fragment() {
	float light = 1.0;
	if (fog_enabled) {
		vec2 fog = mix(texture(fog_before, map_position).rg, texture(fog_now, map_position).rg, blend);
		fog = smoothstep(vec2(0.1), vec2(0.9), fog);
		light = max(fog.r, fog.g * explored_brightness);
	}
	ALBEDO = COLOR.rgb * light;
	ROUGHNESS = 1.0;
	SPECULAR = 0.5 * light;
}
