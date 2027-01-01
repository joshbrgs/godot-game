shader_type spatial;
// Wights and other spirits with bones (components/rigged_squad.gd): pale light more than a body, brightest at the edges,
// wavering, and fading away below the knees into wisps that drift upwards. On their bodies [member body] is set, and
// how high each point is when standing still comes in UV2.y (RiggedSquad puts it there); what they carry and wear
// flickers the same way but is there all the way.
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled, shadows_disabled;

#include "fog.gdshaderinc"

uniform bool body = true;
uniform vec4 glow : source_color = vec4(0.62, 0.82, 0.92, 1.0);
// From what height they are there at all, to where they are wholly there, in metres of their own.
uniform float fade_from = 0.3;
uniform float fade_to = 1.1;

varying vec3 rest;
varying vec2 world;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = body ? vec3(UV2.x, UV2.y, VERTEX.z) : VERTEX * 4.0 + NODE_POSITION_WORLD;
	float beat = TIME * 2.3 + rest.y * 7.0 + NODE_POSITION_WORLD.x;
	// Swells and shrinks, more the lower down, and trails to the side.
	float low = body ? 1.0 - clamp(rest.y, 0.0, 1.0) : 0.0;
	VERTEX += NORMAL * (0.006 + 0.01 * sin(beat)) + vec3(sin(TIME * 1.7 + rest.y * 5.0), 0.0, cos(TIME * 1.3 + rest.y * 4.0)) * 0.035 * low;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float wisp = noise(rest * vec3(9.0, 4.0, 9.0) + vec3(0.0, -TIME * 1.1, TIME * 0.2));
	wisp = wisp * wisp * 1.6;
	float there = body ? smoothstep(fade_from, fade_to, rest.y + (wisp - 0.5) * 0.5) : 1.0;
	float light = fog_light(world);
	ALBEDO = glow.rgb * 0.25;
	EMISSION = glow.rgb * (0.15 + edge * 1.4) * mix(0.5, 1.4, wisp) * light;
	ALPHA = clamp((0.1 + 0.8 * edge) * mix(0.3, 1.4, wisp) * there, 0.0, 0.85) * mix(0.3, 1.0, light);
}
