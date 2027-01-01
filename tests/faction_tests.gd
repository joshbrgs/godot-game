extends MatchTest
## What each faction has that others don't.


func start_match() -> void:
	map = SKIRMISH
	MatchSettings.current = MatchSettings.new()
	await super()


func end_match() -> void:
	MatchSettings.current = MatchSettings.new()
	await super()


func test_factions_are_sound() -> void:
	for faction in game.factions:
		_check(faction.description != "" and faction.units.size() >= 2, "%s has units of its own" % faction.id)
		_check(faction.first_names.size() >= 10 and faction.bynames.size() >= 10, "%s has names" % faction.id)
		_check(game.research.technologies.any(func(t: Technology) -> bool: return t.faction == faction.id), "%s has an upgrade of its own" % faction.id)
		for id in faction.units:
			var unit := faction.units[id]
			_check(game.get_unit_data(id) != null and game.get_unit_data(unit.id) == unit, "%s is known" % unit.id)
			_check(unit.icon != null and unit.body_mesh != null and unit.description != "", "%s has a look" % unit.id)
			_check(game.get_unit_data(unit.line()).stands_for.is_empty(), "%s counts as something standard" % unit.id)
			_check((unit.is_machine() or unit.attack == null or unit.sight >= unit.attack.reach) and unit.vision > unit.sight, "%s sees what it shoots at" % unit.id)
		for standard in faction.models:
			var own := faction.models[standard].get_aabb().size
			var size := standard.get_aabb().size
			# Nobody bumps into the crown of a tree.
			var room := 6.0 if faction.grows_woods else 0.9
			_check(own.x <= size.x + room and own.z <= size.z + room, "%s: %s fits" % [faction.id, faction.models[standard].resource_path])


func test_opponents_differ() -> void:
	for id in MatchSettings.RESTING:
		_check(id not in MatchSettings.FACTIONS and MatchSettings.load_faction(id) != null, "%s rest, but are still there" % id)
	var settings := MatchSettings.new()
	for id in MatchSettings.FACTIONS:
		settings.faction = id
		for i in 4:
			settings.map_seed = i
			var drawn := settings.draw_factions(6)
			_check(drawn[0] == id and drawn.size() == 6, "the player gets what was chosen")
			_check(drawn[1] != id and drawn[2] != id and drawn[1] != drawn[2], "and different opponents")


func test_each_trains_its_own() -> void:
	await _with(&"vikingr")
	var barracks := _barracks()
	var trained := barracks.trainable().map(func(u: UnitData) -> StringName: return u.id)
	_check(&"shieldmaiden" in trained and &"berserker" in trained and &"archer" not in trained, "its own")
	_check(&"soldier" not in trained and &"ironguard" not in trained, "but not what they replace")
	_check(_ids(&"shieldmaiden").size() == 3, "from the very beginning")
	game.economy.account(0).refund(barracks.data.cost, 10.0)
	game.economy.account(0).food = 1000.0
	game.economy.account(0).ore = 1000.0
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"soldier"))
	await _ticks(3)
	_check(barracks.producer.queue().is_empty(), "nobody gets others'")
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"shieldmaiden"))
	await _ticks(3)
	_check(barracks.producer.queue().size() == 1, "can be ordered")


func test_upgrades_count_for_own_units() -> void:
	await _with(&"empire")
	var legionary := _unit(&"legionary", 0, Vector3.ZERO)
	_check(is_equal_approx(legionary.health.maximum, legionary.data.max_health * 1.1), "the Empire's strength")
	game.research.complete(0, game.research.get_technology(&"hardened_mail"))
	_check(is_equal_approx(legionary.health.maximum, legionary.data.max_health * 1.25), "mail for Ironguards helps Legionaries")
	game.research.complete(0, game.research.get_technology(&"shield_drill"))
	_check(legionary.known_ability(&"shield_wall") != null, "and so does their drill")
	await _with(&"vikingr")
	game.research.complete(0, game.research.get_technology(&"shield_drill"))
	var berserker := _unit(&"berserker", 0, Vector3.ZERO)
	_check(berserker.abilities.is_empty(), "Berserkers don't hide")
	game.research.complete(0, game.research.get_technology(&"bear_shirts"))
	_check(berserker.known_ability(&"rage") != null, "they rage")
	var speed := berserker.mover.speed
	berserker.use_ability(berserker.abilities[0])
	_check(berserker.mover.speed > speed and berserker.attacker.rate > 1.0 and berserker.averted(AttackData.Kind.BLADE) < 0.0, "at a price")


func test_upgrades_of_others_are_closed() -> void:
	await _with(&"elves")
	var barracks := _barracks()
	var own := game.research.tree(&"barracks", 0).map(func(t: Technology) -> StringName: return t.id)
	var bows := game.research.tree(&"archery_range", 0).map(func(t: Technology) -> StringName: return t.id)
	_check(&"silverwood_bows" in bows and &"bear_shirts" not in own, "each its own")
	var other := game.research.get_technology(&"bear_shirts")
	game.economy.account(0).refund(other.cost, 5.0)
	game.commands.submit(ResearchCommand.new(0, barracks.entity_id, &"bear_shirts"))
	await _ticks(3)
	_check(not barracks.upgrader.is_working(), "and orders don't get around that")


func test_upgrades_of_the_newer_factions() -> void:
	await _with(&"orcs")
	game.research.complete(0, game.research.get_technology(&"blood_oath"))
	_check(_unit(&"ravager", 0, Vector3.ZERO).known_ability(&"blood_oath") != null, "Ravagers swear")
	_check(_unit(&"ravager", 0, Vector3(5, 0, 0)).averted(AttackData.Kind.MAGIC) < 0.0, "and fear magic")
	await _with(&"goblins")
	_check(_barracks().train_speed() > 1.15, "Goblins are quick to join")
	await _with(&"vikingr")
	var sapper := _unit(&"bombardier", 0, Vector3.ZERO)
	game.research.complete(0, game.research.get_technology(&"storm_kegs"))
	_check(is_equal_approx(sapper.attacker.damage_multiplier, 1.25), "bigger kegs, bigger holes")
	await _with(&"dwarves")
	var cannon := _unit(&"steam_cannon", 0, Vector3.ZERO)
	_check(is_equal_approx(cannon.attacker.damage_multiplier, 1.2), "Dwarves know their engines")
	game.research.complete(0, game.research.get_technology(&"black_powder"))
	_check(is_equal_approx(cannon.attacker.damage_multiplier, 1.4) and cannon.attacker.reach > cannon.data.attack.reach, "and powder helps")


func test_trolls_and_sappers_bring_down_buildings() -> void:
	for attacker: Array in [[&"orcs", &"war_troll"], [&"goblins", &"sapper"], [&"vikingr", &"bombardier"], [&"dwarves", &"steam_cannon"]]:
		await _with(attacker[0])
		await _clear()
		var data := game.get_building_data(&"house")
		var house := game.entities.spawn_building(data, 1, Vector2i.ZERO, 0)
		house.add_work(data.build_time)
		var id := house.entity_id
		var unit := _unit(attacker[1], 0, Vector3(0, 0, 14))
		game.commands.submit(AttackCommand.new(0, PackedInt32Array([unit.entity_id]), id))
		await _until(func() -> bool: return game.entities.get_building(id) == null, 60.0)
		_check(game.entities.get_building(id) == null, "%s: down it goes" % attacker[1])


func test_ai_brings_something_against_buildings() -> void:
	await _with(&"orcs")
	var ai := game.ai_players()[0]
	ai.set_physics_process(false)
	ai.account().gold += 2000
	ai.account().ore += 1000
	ai.account().food += 1000
	for i in 10:
		_unit(&"ravager", 1, ai.home().approach_point(Vector3.ZERO, 3.0))
	var troll := game.get_unit_data(&"war_troll")
	var choices: Array[UnitData] = [troll, game.soldier]
	_check(ai.economy._best_unit(choices) == troll, "a troll for the gate")
	for i in 3:
		_unit(&"war_troll", 1, ai.home().approach_point(Vector3.ZERO, 3.0))
	_check(ai.economy._best_unit(choices) != troll, "but not an army of them")


func test_words_are_replaced_once() -> void:
	var elves := MatchSettings.load_faction(&"elves")
	_check(elves.wording("Riders and one Rider") == "Stag Riders and one Stag Rider", elves.wording("Riders and one Rider"))


func test_vikingr_plunder() -> void:
	await _with(&"vikingr")
	var data := game.get_building_data(&"house")
	var berserker := _unit(&"berserker", 0, Vector3(0, 0, 5))
	var house := game.entities.spawn_building(data, 1, Vector2i.ZERO, 0)
	house.add_work(data.build_time)
	var wood := game.economy.account(0).wood
	game.combat.hit(berserker.data.attack, berserker.entity_id, house.health, 10000.0)
	_check(is_equal_approx(game.economy.account(0).wood, wood + data.cost.wood * 0.4), "part of the price")
	game.combat.hit(berserker.data.attack, berserker.entity_id, house.health, 10000.0)
	_check(is_equal_approx(game.economy.account(0).wood, wood + data.cost.wood * 0.4), "only once")


func test_factions_survive_saving() -> void:
	await _with(&"elves")
	var before := range(3).map(func(i: int) -> StringName: return game.faction_of(i).id if game.faction_of(i) else &"")
	var warden := _unit(&"glade_warden", 0, Vector3.ZERO).entity_id
	await _ticks(2)
	var state: Dictionary = bytes_to_var(var_to_bytes(game.save_state()))
	await super.end_match()
	MatchSettings.current.faction = &"empire" # Whatever the menu says now.
	MatchSave.pending = state
	await super.start_match()
	_check(range(3).map(func(i: int) -> StringName: return game.faction_of(i).id if game.faction_of(i) else &"") == before, "the same as before")
	_check(game.entities.get_unit(warden).data.id == &"glade_warden", "and so are its units")
	state = game.save_state()
	state.erase("factions")
	await super.end_match()
	MatchSave.pending = state
	await super.start_match()
	_check(game.faction_of(0) == null and _barracks().trainable().has(game.soldier), "older saves have none")


func test_lords_grow_with_rank() -> void:
	await _with(&"empire")
	var keep := game.placement.keeps_of(0)[0]
	var names := {}
	var last := 0
	for rank in Squad.RANKS.size():
		for i in 10:
			keep.garrison.appoint(rank)
			names[keep.garrison.lord.name] = true
			var total := 0
			for talent: Garrison.Talent in Garrison.Talent.values():
				total += keep.garrison.points(talent)
				_check(keep.garrison.points(talent) >= rank, "good at everything")
			_check(total == rank * 3 + int(rank > 0), "and at one thing more")
		_check(rank == 0 or keep.garrison.points(Garrison.Talent.TRAINING) >= last, "never worse than a lower rank")
		last = rank
	_check(names.size() > 25, "with names of their own (%d)" % names.size())
	_check(game.faction_of(0).first_names.has((keep.garrison.lord.name as String).get_slice(" ", 0)), "that suit the faction")
	_check(keep.train_speed() >= 1.32 and keep.income_multiplier() >= 1.32, "a captain is worth it")
	_check("training +" in Describe.lord(keep.garrison), "and the panel says why")


func _with(faction: StringName) -> void:
	await super.end_match()
	MatchSettings.current.faction = faction
	await super.start_match()


func _barracks() -> Building:
	var data := game.get_building_data(&"barracks")
	var building := game.entities.spawn_building(data, 0, Vector2i(6, 0), 0)
	building.add_work(data.build_time)
	building.upgrader.finish_tier()
	return building


func _unit(type_id: StringName, player: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), player, at)


func test_own_units_keep_their_roles() -> void:
	# Player, unit, who it has to beat, and how many more there are of the cheap ones.
	for fight: Array in [[&"vikingr", &"shieldmaiden", &"spearman"], [&"elves", &"glade_warden", &"soldier"], [&"elves", &"stag_rider", &"archer"],
			[&"goblins", &"wolf_rider", &"archer"], [&"goblins", &"runt", &"rider", 2], [&"orcs", &"ravager", &"soldier"]]:
		await _with(fight[0])
		await _clear()
		var ids: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
		for i in 16:
			for extra in (fight[3] - 1 if fight.size() > 3 and i % 2 == 0 else 0):
				ids[0].append(_unit(fight[1], 0, Vector3((i / 2 - 3.5) * 2.0, 0, 10 + extra * 2)).entity_id)
			var at := Vector3((i / 2 - 3.5) * 2.0, 0, 8 if i % 2 == 0 else -8)
			ids[i % 2].append(_unit(fight[1 + i % 2], i % 2, at).entity_id)
		game.commands.submit(MoveCommand.new(0, ids[0], Vector3(0, 0, -8), false, true))
		game.commands.submit(MoveCommand.new(1, ids[1], Vector3(0, 0, 8), false, true))
		var left := func(side: int) -> int: return Array(ids[side]).filter(func(id: int) -> bool: return _fighting(id)).size()
		await _until(func() -> bool: return left.call(0) == 0 or left.call(1) == 0, 240.0)
		print("  %s vs %s: %d vs %d left of 8" % [fight[1], fight[2], left.call(0), left.call(1)])
		_check(left.call(1) == 0 and left.call(0) >= 2, "%s beats %s" % [fight[1], fight[2]])


func test_a_peoples_buildings_fit_their_cells() -> void:
	for id: StringName in [&"watchtower", &"mine", &"shrine", &"lumber_yard", &"lodge", &"camp", &"village", &"boathouse"]:
		var building := game.get_building_data(id)
		if building == null:
			continue
		for tier in building.models.size():
			# A camp or a boathouse spreads past its cells as it is: no people's should spread further.
			var plain := building.models[tier].get_aabb().size
			var room := Vector2(maxf(building.size.x * 2 + 0.7, plain.x), maxf(building.size.y * 2 + 0.7, plain.z))
			for faction in game.factions:
				var bounds := faction.model(building.models[tier]).get_aabb()
				_check(bounds.size.x <= room.x + 0.05 and bounds.size.z <= room.y + 0.05,
						"the %s %s %d fits its footprint" % [faction.id, id, tier + 1])
