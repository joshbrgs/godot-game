class_name Realm
extends Match
## A match on a generated map, as set up in [MatchSettings].


func _ready() -> void:
	var settings := MatchSettings.current
	plan = MapPlan.new(settings.size, settings.opponents + 1, settings.map_seed)
	player_count = plan.starts.size()
	for at in plan.gold:
		_add_site(ResourceSite.Kind.GOLD, at)
	for at in plan.ley:
		_add_site(ResourceSite.Kind.ESSENCE, at)
	($Forest as Forest).groves = plan.groves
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
		_start_base(player_id, keep, Vector3.BACK if keep.z < 0.0 else Vector3.FORWARD)
	for i in plan.camps.size():
		_place_camp(camps[plan.camp_kinds[i]], plan.camps[i] * Vector3(1, 0, 1), int(plan.camps[i].y))
	($CameraRig as CameraRig).look_at_point(plan.starts[LOCAL_PLAYER])
	fog.update_all()


func describe() -> String:
	var settings := MatchSettings.current
	return "%s, %d opponent%s" % [str(MatchSettings.SIZES.find_key(settings.size)).get_slice(" (", 0),
			settings.opponents, "" if settings.opponents == 1 else "s"]


func _add_site(kind: ResourceSite.Kind, at: Vector3) -> void:
	var site := ResourceSite.new()
	site.kind = kind
	site.position = at
	$EconomySystem.add_child(site)
