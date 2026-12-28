shader_type canvas_item;
// A picture of the map, darkened by fog of war. See fog.gdshaderinc for the channels.

uniform bool fog_enabled = false;
uniform sampler2D fog : filter_linear, repeat_disable, hint_default_black;

void fragment() {
	COLOR = texture(TEXTURE, UV);
	if (fog_enabled) {
		vec2 seen = texture(fog, UV).rg;
		COLOR.rgb *= max(seen.r, seen.g * 0.5);
	}
}
