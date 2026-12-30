shader_type spatial;
// The body of someone with bones; see components/rigged_squad.gd and components/features.gd. Skin, forearms, shirt,
// trousers and boots each have their own colour, set for each person. Which a point belongs to is in the red of its
// vertex colour, in fifths, from the bone it moves with most.
render_mode cull_back;

instance uniform vec4 skin : source_color = vec4(0.79, 0.6, 0.47, 1.0);
instance uniform vec4 forearms : source_color = vec4(0.79, 0.6, 0.47, 1.0);
instance uniform vec4 shirt : source_color = vec4(0.42, 0.37, 0.3, 1.0);
instance uniform vec4 trousers : source_color = vec4(0.3, 0.25, 0.2, 1.0);
instance uniform vec4 boots : source_color = vec4(0.23, 0.16, 0.12, 1.0);

varying flat float region;

void vertex() {
	region = COLOR.r;
}

void fragment() {
	int part = int(round(region * 4.0));
	vec3 color = part == 0 ? skin.rgb : part == 1 ? forearms.rgb : part == 2 ? shirt.rgb : part == 3 ? trousers.rgb : boots.rgb;
	ALBEDO = color;
	ROUGHNESS = part <= 1 ? 0.62 : 0.92;
}
