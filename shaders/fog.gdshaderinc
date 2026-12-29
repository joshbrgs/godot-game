// Fog of war for anything in the world. Doing it in each material rather than as a full-screen
// effect avoids reading back the depth buffer, which is slow on mobile GPUs. The values are global,
// so whatever includes this follows along; FogSystem sets them.

global uniform bool fog_enabled;
// Red: visible now. Green: explored.
global uniform sampler2D fog_before : filter_linear, repeat_disable, hint_default_black;
global uniform sampler2D fog_now : filter_linear, repeat_disable, hint_default_black;
global uniform float fog_blend;
global uniform float fog_map_size;
// Never darker than this. For first person, where mist hides what is far away.
global uniform float fog_floor;

const float EXPLORED_BRIGHTNESS = 0.38;

// From 0, unexplored, to 1, in view.
float fog_light(vec2 world) {
	// Rooms are far to the east of the map.
	if (!fog_enabled || world.x > fog_map_size * 0.5 + 600.0) {
		return 1.0;
	}
	vec2 at = world / fog_map_size + 0.5;
	vec2 fog = mix(texture(fog_before, at).rg, texture(fog_now, at).rg, fog_blend);
	fog = smoothstep(vec2(0.1), vec2(0.9), fog);
	return max(max(fog.r, fog.g * EXPLORED_BRIGHTNESS), fog_floor);
}

// Vertex colours are written the way they look, not in linear light.
vec3 to_linear(vec3 color) {
	return mix(pow((color + vec3(0.055)) / 1.055, vec3(2.4)), color / 12.92, lessThan(color, vec3(0.04045)));
}
