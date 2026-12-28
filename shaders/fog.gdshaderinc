// Fog of war for anything lying on the ground. Doing it in each material rather than as a
// full-screen effect avoids reading back the depth buffer, which is slow on mobile GPUs.

uniform bool fog_enabled = false;
// Red: visible now. Green: explored.
uniform sampler2D fog_before : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D fog_now : filter_linear, repeat_disable, hint_default_black;
uniform float blend = 1.0;
uniform float map_size = 128.0;
uniform float explored_brightness = 0.38;

// From 0, unexplored, to 1, in view.
float fog_light(vec2 world) {
	if (!fog_enabled) {
		return 1.0;
	}
	vec2 at = world / map_size + 0.5;
	vec2 fog = mix(texture(fog_before, at).rg, texture(fog_now, at).rg, blend);
	fog = smoothstep(vec2(0.1), vec2(0.9), fog);
	return max(fog.r, fog.g * explored_brightness);
}
