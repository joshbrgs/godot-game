shader_type spatial;
// Units, buildings and scenery made with ModelKit. See there for what the vertex data means.

#include "fog.gdshaderinc"

global uniform float night;
// Made by tools/build_textures.gd, and set by Settings. Grey in the middle, to multiply with the colours.
global uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform bool surfaces_shown;
// For wood, stone, thatch, shingles, plaster, canvas, iron, leather, rope, cloth, mail, fur and steel, as in ModelKit.Surface: the metres
// that each picture covers, how deep its relief is in metres, how rough it is in the hollows and on top, and how much
// of a metal it is. Its height is in the alpha of the picture.
const float TILE[13] = {2.2, 2.8, 1.6, 2.8, 2.6, 0.9, 1.4, 0.5, 0.3, 0.6, 0.36, 0.4, 0.6};
const float RELIEF[13] = {0.035, 0.1, 0.08, 0.05, 0.02, 0.012, 0.012, 0.012, 0.02, 0.005, 0.006, 0.006, 0.003};
const float ROUGH_LOW[13] = {0.92, 0.97, 0.98, 0.9, 0.95, 0.95, 0.75, 0.88, 0.97, 0.96, 0.9, 0.98, 0.7};
const float ROUGH_HIGH[13] = {0.72, 0.68, 0.9, 0.62, 0.85, 0.88, 0.4, 0.58, 0.9, 0.9, 0.5, 0.82, 0.44};
const float METAL[13] = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.85, 0.0, 0.0, 0.0, 0.7, 0.0, 0.9};
// Surfaces past this one all have this number, and which one they are is where wood keeps its grain. See ModelKit.MORE.
const int MORE = 7;
// Texels over which the slope of the relief is measured.
const float RELIEF_STEP = 2.5;
// The steepest the relief may tilt the light, so that it never looks like a crease from afar.
const float STEEPEST = 2.5;
const int WOOD = 1;
// Metres across each diamond of a leaded window.
const float LEADING = 0.11;
const int ROPE = 9;
// The way a piece runs that says it brings where it is on the pictures along, in UV.y and UV2.x (metres), worked out
// where it stands still: outfits on bones, whose points move while the picture has to stay on them. See ModelKit.PINNED.
const int PINNED = 3;

uniform vec3 team_color : source_color = vec3(0.6);
// What a faction builds with, by what it is made of.
uniform vec3 wood_tint = vec3(1.0);
uniform vec3 stone_tint = vec3(1.0);
uniform vec3 thatch_tint = vec3(1.0);
// Of the people that wear this. Like COLOR, not linear.
uniform vec3 skin_tone = vec3(0.788, 0.604, 0.471);
uniform vec3 tint : source_color = vec3(1.0);
// How much it is walking and fighting, from 0 to 1.
instance uniform float walking = 0.0;
instance uniform float fighting = 0.0;
// See-through, for those of our own whom nobody else can see.
instance uniform float hidden = 0.0;
instance uniform float crouching = 0.0;
// How far a weapon is raised for a blow, from 0 to 1, and below zero when following through. See Attacker.
// The second number is who does that, and the third how far they lean to their right.
instance uniform vec3 raised = vec3(0.0);
// Which one was just hit, how badly, and which way that pushes. See Reactions.
instance uniform vec4 struck = vec4(0.0);
// How little blood is left in them: pale skin, and darker colours.
instance uniform float cursed = 0.0;
// A skin colour of one's own (alpha 1), in place of skin_tone: the captain's hands.
instance uniform vec4 own_skin = vec4(0.0);
// How far a fitting's arm is wound back, or its pot tipped, from 0 to 1 (FittingEffects).
instance uniform float thrown = 0.0;
// How far its wings are spread, from 0 to 1. They beat as long as they are.
instance uniform float aloft = 0.0;

varying vec2 world;
// Windows, fires and eyes: whatever has the colour of embers shines in the dark.
varying flat float glow;
// Window glass, a colour of its own among those that glow (see the vertex function): leaded panes that reflect by day
// and shine at night.
varying flat float pane;
varying vec3 place;
// Which picture, or below zero for none, and where on it.
varying flat float layer;
// The pictures are made to be multiplied with colours the way they look. Only browsers do that; elsewhere light is linear.
varying flat float linear;
varying vec2 spot;
// Of outfits, from Blender: dirt worked into what the light hardly reaches, and edges rubbed bright. See
// tools/bake_outfit.gd.
varying float grime;
varying float wear;
varying flat float weathered;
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
	// Only wood and the surfaces past MORE say anything with what is above; elsewhere it is whatever the grain was.
	// For those past MORE, the lowest two bits say which one, the next two which way it runs, and the rest how many
	// fours further on it is.
	int above = code >> 5;
	int kind = surface == MORE ? MORE + (above & 3) + 4 * (above >> 4) : surface;
	int axis = surface == MORE ? (above >> 2) & 3 : above;
	layer = float(kind) - 1.0;
	if (surface > 0) {
		// Flat on each face, with up the slope being up, and the grain of wood along the piece.
		vec3 along = abs(NORMAL.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
		if (surface == WOOD || kind == ROPE) {
			vec3 grain = vec3(float(axis == 0), float(axis == 1), float(axis == 2));
			grain -= NORMAL * dot(grain, NORMAL);
			along = length(grain) > 0.3 ? normalize(grain) : along;
		}
		spot = axis == PINNED ? vec2(UV.y, UV2.x) : vec2(dot(VERTEX, along), dot(VERTEX, cross(along, NORMAL)));
		spot /= TILE[kind - 1];
		// So that the relief knows which way is which on the picture.
		TANGENT = along;
		BINORMAL = cross(along, NORMAL);
	}
	weathered = float(surface == MORE && axis == PINNED && part == 0);
	grime = weathered > 0.5 ? floor(UV2.y) / 255.0 : 0.0;
	wear = weathered > 0.5 ? fract(UV2.y) : 0.0;
	float blow = alone ? INSTANCE_CUSTOM.z : abs(float(INSTANCE_ID) - raised.y) < 0.5 ? raised.x : 0.0;
	vec2 pivot = vec2(UV.y, UV2.x);
	if (part == 1 && UV2.y > 150.0) {
		// Wings are made spread out. They lie along the back when folded, and the tips follow late when they beat.
		float side = sign(VERTEX.x);
		float out_there = max(abs(VERTEX.x) - (UV2.y - 200.0), 0.0);
		float open = max(aloft, fights * 0.45);
		float low = VERTEX.y - pivot.x;
		vec3 folded = vec3(side * (UV2.y - 200.0 + out_there * 0.16 + abs(low) * 0.12), pivot.x + low * 0.55 + out_there * 0.12, VERTEX.z + out_there * 0.5);
		float lifts = sin(TIME * mix(9.0, 4.2, aloft) - out_there * 0.35) * 0.55 + 0.12;
		vec3 spread = vec3(side * (UV2.y - 200.0 + out_there * cos(lifts)) - side * low * sin(lifts), pivot.x + low * cos(lifts) + out_there * sin(lifts), VERTEX.z);
		VERTEX = mix(folded, spread, open);
	} else if (part == 1 && UV2.y > 50.0) {
		// A wheel, which turns on for as long as it rolls.
		VERTEX = swing(VERTEX, pivot, -TIME * (UV2.y - 100.0) * step(0.25, walks));
	} else if (part == 1) {
		VERTEX = swing(VERTEX, pivot, stride * UV2.y);
	} else if (part == 2) {
		VERTEX = swing(VERTEX, pivot, -stride * UV2.y);
	} else if (part == 3) {
		// Raise slowly, strike fast.
		float stroke = fract(beat / 9.0);
		VERTEX = swing(VERTEX, pivot, (smoothstep(0.0, 0.7, stroke) - smoothstep(0.75, 0.9, stroke)) * fights * UV2.y + blow * 1.3 * UV2.y + thrown * UV2.y);
	}
	// A step ahead, leaning back, and then into it.
	if (!alone && abs(float(INSTANCE_ID) - raised.y) < 0.5) {
		VERTEX.x += raised.z * VERTEX.y * 0.3;
	}
	VERTEX.z += blow * VERTEX.y * 0.14 - abs(blow) * 0.4;
	flash = abs(float(INSTANCE_ID) - struck.x) < 0.5 ? struck.y : 0.0;
	VERTEX.xz += struck.zw * flash * VERTEX.y * 0.32;
	VERTEX.y += abs(cos(beat)) * 0.06 * walks;
	VERTEX = mix(VERTEX, vec3(VERTEX.x, VERTEX.y * 0.68, VERTEX.z - VERTEX.y * 0.16), crouching);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world = place.xz;
	glow = COLOR.a * step(0.95, COLOR.r) * step(COLOR.b, 0.4) * night;
	// Only that one colour (ffc85a in the Blender palette): not white, which outfits dye, nor plaster, nor embers.
	pane = COLOR.a * step(distance(COLOR.rgb, vec3(1.0, 0.784, 0.353)), 0.04);
	float skin = 1.0 - smoothstep(0.08, 0.16, distance(COLOR.rgb, vec3(0.788, 0.604, 0.471)));
	// One's own hands in first person are in one's own skin, and shades of skin stay shades of it.
	vec3 tone = (own_skin.a > 0.5 ? own_skin.rgb : skin_tone) * clamp(COLOR.rgb / vec3(0.788, 0.604, 0.471), vec3(0.7), vec3(1.3));
	COLOR.rgb = mix(COLOR.rgb, tone, skin * COLOR.a);
	if (cursed > 0.0) {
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
	float rough = 0.9;
	float shine = 0.3;
	float metal = layer > -0.5 ? METAL[int(layer + 0.5)] : 0.0;
	if (surfaces_shown && layer > -0.5) {
		vec4 found = textureGrad(surfaces, vec3(spot, layer), across, down);
		color *= pow(mix(vec3(1.0), found.rgb * 2.0, 0.85), vec3(linear));
		// How the height changes one step to the side and one step up: a few texels, so that it follows the shapes
		// rather than the grain in them, or what one pixel covers further away, where the relief fades with the picture.
		int i = int(layer + 0.5);
		float step_size = max(RELIEF_STEP / float(textureSize(surfaces, 0).x), 0.5 * max(length(across), length(down)));
		float aside = textureGrad(surfaces, vec3(spot + vec2(step_size, 0.0), layer), across, down).a;
		float above = textureGrad(surfaces, vec3(spot + vec2(0.0, step_size), layer), across, down).a;
		vec2 slope = vec2(aside - found.a, above - found.a) * RELIEF[i] / (step_size * TILE[i]);
		slope *= min(1.0, STEEPEST / max(length(slope), 0.0001));
		NORMAL_MAP = normalize(vec3(-slope, 1.0)) * 0.5 + 0.5;
		rough = mix(ROUGH_LOW[i], ROUGH_HIGH[i], found.a);
		// Less light reaches into the hollows.
		shine *= mix(0.35, 1.0, found.a);
		color *= mix(0.82, 1.0, smoothstep(0.0, 0.45, found.a));
		if (weathered > 0.5) {
			// In patches, larger than the grain: the same picture, much bigger. Nothing worn in the field is clean.
			float patch = textureGrad(surfaces, vec3(spot * 0.27 + 0.31, layer), across * 0.27, down * 0.27).a;
			float dirty = clamp(max(grime, 0.25) * (0.5 + 0.9 * patch), 0.0, 1.0);
			color = mix(color, color * vec3(0.5, 0.43, 0.36), dirty * 0.85);
			rough = mix(rough, 0.97, dirty * 0.7);
			shine *= 1.0 - 0.7 * dirty;
			// Dirt does not shine like the metal under it.
			metal *= 1.0 - 0.6 * dirty;
			float rubbed = smoothstep(0.25, 0.7, wear * (0.55 + 0.9 * patch) * (0.6 + 0.4 * found.a));
			color = mix(color, metal > 0.3 ? color * 1.55 + 0.05 : color * 1.3 + 0.02, rubbed * (metal > 0.3 ? 1.0 : 0.6));
			rough = mix(rough, metal > 0.3 ? rough * 0.45 : rough * 0.85, rubbed);
		}
	}
	float lit = glow;
	if (pane > 0.5) {
		// Small diamonds of crown glass held in lead: along the wall whichever way it faces, and up.
		vec2 on = vec2(place.x + place.z, place.y) / LEADING;
		vec2 diamond = vec2(on.x + on.y, on.x - on.y);
		vec2 inside = fract(diamond);
		vec2 edge = min(inside, 1.0 - inside);
		float came = 1.0 - smoothstep(0.035, 0.07, min(edge.x, edge.y));
		vec2 which = floor(diamond);
		float tone = fract(sin(dot(which, vec2(12.9898, 78.233))) * 43758.5453);
		// Each piece bulges a little and is a little tinted, so that what it reflects wavers from one to the next.
		vec2 bulge = (inside - 0.5) * 0.35 + (tone - 0.5) * 0.12;
		NORMAL_MAP = normalize(vec3(bulge * (1.0 - came), 1.0)) * 0.5 + 0.5;
		vec3 glass = mix(vec3(0.05, 0.075, 0.07), vec3(0.08, 0.09, 0.065), tone);
		color = mix(glass, vec3(0.09, 0.09, 0.1), came);
		rough = mix(0.04 + 0.05 * tone, 0.55, came);
		metal = came * 0.4;
		shine = mix(0.9, 0.35, came);
		// At night the light inside comes through the glass and not the lead, brighter in some panes than others.
		lit *= (1.0 - came) * (0.8 + 0.4 * tone);
		color = mix(color, color * 0.4, night);
	}
	ALBEDO = color * tint * mix(team_color, vec3(1.0), COLOR.a) * light;
	EMISSION = (COLOR.rgb * lit * 1.6 + vec3(0.55, 0.42, 0.34) * flash) * light;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = shine * light;
}
