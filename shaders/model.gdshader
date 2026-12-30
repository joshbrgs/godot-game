shader_type spatial;
// Units, buildings and scenery made with ModelKit. See there for what the vertex data means.

#include "fog.gdshaderinc"

global uniform float night;
// Made by tools/build_textures.gd, and set by Settings. Grey in the middle, to multiply with the colours.
global uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform bool surfaces_shown;
// Metres that each picture covers.
const float TILE[6] = {2.2, 3.4, 2.6, 2.8, 4.0, 1.8};
const int WOOD = 1;

uniform vec3 team_color : source_color = vec3(0.6);
// What a faction builds with, by what it is made of.
uniform vec3 wood_tint = vec3(1.0);
uniform vec3 stone_tint = vec3(1.0);
uniform vec3 thatch_tint = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);
// How much it is walking and fighting, from 0 to 1.
instance uniform float walking = 0.0;
instance uniform float fighting = 0.0;
// See-through, for those of our own whom nobody else can see.
instance uniform float hidden = 0.0;
instance uniform float crouching = 0.0;
// How far a weapon is raised for a blow, from 0 to 1, and below zero when following through. See Attacker.
// The second number is who does that.
instance uniform vec2 raised = vec2(0.0);
// Which one was just hit, how badly, and which way that pushes. See Reactions.
instance uniform vec4 struck = vec4(0.0);
// How little blood is left in them: pale skin, and darker colours.
instance uniform float cursed = 0.0;

varying vec2 world;
// Windows, fires and eyes: whatever has the colour of embers shines in the dark.
varying flat float glow;
// Which picture, or below zero for none, and where on it.
varying flat float layer;
// The pictures are made to be multiplied with colours the way they look. Only browsers do that; elsewhere light is linear.
varying flat float linear;
varying vec2 spot;
varying flat float flash;

vec3 swing(vec3 point, vec2 pivot, float angle) {
	vec2 arm = point.yz - pivot;
	float c = cos(angle);
	float s = sin(angle);
	return vec3(point.x, pivot + vec2(arm.x * c - arm.y * s, arm.x * s + arm.y * c));
}

void vertex() {
	// Those who go their own way say for themselves what they do. See Squad.part_ways.
	bool alone = INSTANCE_CUSTOM.w > 0.5;
	float walks = alone ? INSTANCE_CUSTOM.x : walking;
	float fights = alone ? 0.0 : fighting;
	// Everyone in a squad keeps a slightly different time.
	float beat = TIME * 9.0 + float(INSTANCE_ID) * 1.9 + NODE_POSITION_WORLD.x;
	float stride = sin(beat) * walks;
	int code = int(UV.x + 0.5);
	int part = code & 3;
	int surface = (code >> 2) & 7;
	layer = float(surface) - 1.0;
	if (surface > 0) {
		// Flat on each face, with up the slope being up, and the grain of wood along the piece.
		vec3 along = abs(NORMAL.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
		if (surface == WOOD) {
			int axis = code >> 5;
			vec3 grain = vec3(float(axis == 0), float(axis == 1), float(axis == 2));
			grain -= NORMAL * dot(grain, NORMAL);
			along = length(grain) > 0.3 ? normalize(grain) : along;
		}
		spot = vec2(dot(VERTEX, along), dot(VERTEX, cross(along, NORMAL))) / TILE[surface - 1];
	}
	float blow = alone ? INSTANCE_CUSTOM.z : abs(float(INSTANCE_ID) - raised.y) < 0.5 ? raised.x : 0.0;
	vec2 pivot = vec2(UV.y, UV2.x);
	if (part == 1) {
		VERTEX = swing(VERTEX, pivot, stride * UV2.y);
	} else if (part == 2) {
		VERTEX = swing(VERTEX, pivot, -stride * UV2.y);
	} else if (part == 3) {
		// Raise slowly, strike fast.
		float stroke = fract(beat / 9.0);
		VERTEX = swing(VERTEX, pivot, (smoothstep(0.0, 0.7, stroke) - smoothstep(0.75, 0.9, stroke)) * fights * UV2.y + blow * 1.3 * UV2.y);
	}
	// A step ahead, leaning back, and then into it.
	VERTEX.z += blow * VERTEX.y * 0.14 - abs(blow) * 0.4;
	flash = abs(float(INSTANCE_ID) - struck.x) < 0.5 ? struck.y : 0.0;
	VERTEX.xz += struck.zw * flash * VERTEX.y * 0.32;
	VERTEX.y += abs(cos(beat)) * 0.06 * walks;
	VERTEX = mix(VERTEX, vec3(VERTEX.x, VERTEX.y * 0.68, VERTEX.z - VERTEX.y * 0.16), crouching);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	glow = COLOR.a * step(0.95, COLOR.r) * step(COLOR.b, 0.4) * night;
	if (cursed > 0.0) {
		float skin = 1.0 - smoothstep(0.08, 0.16, distance(COLOR.rgb, vec3(0.788, 0.604, 0.471)));
		COLOR.rgb = mix(COLOR.rgb, vec3(0.74, 0.79, 0.83), skin * cursed * COLOR.a);
		COLOR.rgb *= mix(1.0 - 0.4 * cursed, 1.0, COLOR.a);
	}
	linear = OUTPUT_IS_SRGB ? 1.0 : 2.2;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
}

void fragment() {
	if (hidden > 0.5 && mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) < 1.0) {
		discard;
	}
	float light = fog_light(world);
	vec3 color = COLOR.rgb;
	if (COLOR.a > 0.5 && layer > -0.5 && layer < 2.5) {
		color *= layer < 0.5 ? wood_tint : layer < 1.5 ? stone_tint : thatch_tint;
	}
	vec2 across = dFdx(spot);
	vec2 down = dFdy(spot);
	if (surfaces_shown && layer > -0.5) {
		color *= pow(mix(vec3(1.0), textureGrad(surfaces, vec3(spot, layer), across, down).rgb * 2.0, 0.85), vec3(linear));
	}
	ALBEDO = color * tint * mix(team_color, vec3(1.0), COLOR.a) * light;
	EMISSION = (COLOR.rgb * glow * 1.6 + vec3(0.55, 0.42, 0.34) * flash) * light;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3 * light;
}
