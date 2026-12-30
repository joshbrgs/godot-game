extends Node
## Photographs a match at midday with the whole map shown, to judge light and colour by:
##   godot --path . --resolution 1600x900 res://tools/photo_match.tscn -- <folder> <name> [zoom 0 to 1] [person]
## With "person", a soldier there is led in person, looking at the town.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var game: Match = (load("res://maps/match.tscn") as PackedScene).instantiate()
	add_child(game)
	for i in 30:
		await get_tree().process_frame
	game.time_played = DayNight.DAY_LENGTH * (12.5 - DayNight.FIRST_HOUR) / 24.0
	game.fog.call(&"_reveal")
	var rig := game.get_node("CameraRig") as CameraRig
	# A town to look at: the first base there is, with a few more buildings and soldiers around it.
	var middle := Vector3.ZERO
	for building in game.entities.all_buildings():
		if building.data.is_base:
			middle = building.global_position
			break
	var cell := Vector2i((Vector2(middle.x, middle.z) / PlacementSystem.CELL).floor())
	var spots := {&"house": Vector2i(5, 0), &"smithy": Vector2i(-6, 1), &"tavern": Vector2i(0, 6), &"barracks": Vector2i(1, -7),
			&"watchtower": Vector2i(6, 6), &"house_2": Vector2i(-5, -5)}
	for id: StringName in spots:
		var data := game.get_building_data(StringName(String(id).trim_suffix("_2")))
		if data and game.placement.building_id_in(cell + spots[id]) == 0:
			game.entities.spawn_building(data, Match.LOCAL_PLAYER, cell + spots[id], 0).add_work(999.0)
	for i in 6:
		game.entities.spawn_unit(game.get_unit_data(&"soldier"), Match.LOCAL_PLAYER, middle + Vector3(3.0 + i * 0.9, 0, -3.0))
	var in_person := args.size() > 3 and args[3] == "person"
	if args.size() > 2:
		rig.set(&"_zoom", float(args[2]))
		rig.set(&"_smooth_zoom", float(args[2]))
	rig.look_at_point(middle)
	if in_person:
		var led := game.entities.units_of(Match.LOCAL_PLAYER).back() as Unit
		led.global_position = middle + Vector3(6.0, 0, 9.0)
		game.commands.submit(LeadCommand.new(Match.LOCAL_PLAYER, led.entity_id, true))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var captain := game.find_children("*", "Captain", true, false)
		if captain and (captain[0] as Captain).unit_id == 0:
			(captain[0] as Captain).take_over(led)
	for i in 150:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/match_%s.png" % [args[0], args[1]])
	get_tree().quit()
