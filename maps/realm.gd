class_name Realm
extends Match
## A match on a generated map, as set up in [MatchSettings].


func _ready() -> void:
	var settings := MatchSettings.current
	plan = MapPlan.new(settings.size, settings.opponents + 1, settings.map_seed, settings.isles)
	player_count = plan.starts.size()
	($EconomySystem as EconomySystem).deposits = plan.ore
	($Forest as Forest).groves = plan.groves
	($Forest as Forest).woods = plan.woods
	super()
	night_raids.danger = settings.nights
	economy.population_limit = MatchSettings.POPULATION_LIMITS[settings.size]
	for player_id in player_count:
		if player_id != LOCAL_PLAYER:
			var ai := AiPlayer.new()
			ai.name = "AiPlayer%d" % player_id
			ai.player_id = player_id
			ai.difficulty = settings.difficulty
			add_child(ai)
	if _load_pending():
		return
	for player_id in player_count:
		var keep := plan.starts[player_id]
		_start_journey(player_id, keep, Vector3.BACK if keep.z < 0.0 else Vector3.FORWARD)
	for i in plan.camps.size():
		_place_camp(camps[plan.camp_kinds[i]], plan.camps[i] * Vector3(1, 0, 1), int(plan.camps[i].y))
	for i in plan.tomes.size():
		tomes.place(plan.tomes[i] * Vector3(1, 0, 1), tomes.spells[(plan.tome_kinds[i] + settings.map_seed) % tomes.spells.size()], int(plan.tomes[i].y))
	for i in plan.digs.size():
		digs.place(plan.dig_kinds[i] as DigSite.Kind, plan.digs[i], hash([settings.map_seed, i]))
	($CameraRig as CameraRig).look_at_point(plan.starts[LOCAL_PLAYER])
	fog.update_all()


func _choose_factions() -> Array[StringName]:
	return MatchSettings.current.draw_factions(player_count)


func describe() -> String:
	var settings := MatchSettings.current
	return "%s, %d opponent%s%s" % [str(MatchSettings.SIZES.find_key(settings.size)).get_slice(" (", 0),
			settings.opponents, "" if settings.opponents == 1 else "s",
			", " + faction_of(LOCAL_PLAYER).display_name if faction_of(LOCAL_PLAYER) else ""]
