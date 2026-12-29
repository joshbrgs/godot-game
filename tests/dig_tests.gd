extends MatchTest
## Dig camps, what they find, and what they wake.

const AT := Vector3(24, 0, 24)


func test_dig_data_is_sound() -> void:
	for choice: StringName in DigChoice.ALL:
		_check(DigChoice.of(choice).icon != null and DigChoice.of(choice) == DigChoice.of(choice), "%s is always the same" % choice)
	for id: StringName in [&"barrow_king", &"ancient_vampire"]:
		_check(game.get_unit_data(id).icon != null and game.get_unit_data(id).body_mesh != null, "%s has a face" % id)
	var sleepers := {}
	for i in 60:
		var site := DigSite.create(DigSite.Kind.BARROW, Vector3.ZERO, i)
		sleepers[site.sleeper] = true
		_check(DigSite.create(DigSite.Kind.BARROW, Vector3.ZERO, i).sleeper == site.sleeper, "a place keeps its secret")
	_check(sleepers.size() == 4, "one never knows")


func test_two_caravans_dig_far_from_keeps() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-20, 0, -20))
	var site := game.digs.place(DigSite.Kind.BARROW, AT, 1)
	var data := game.get_building_data(&"dig_camp")
	var near_keep := range(24).map(func(i: int) -> int:
		return game.placement.check(data, game.placement.cells_at(data, Vector3(-20, 0, -20) + Vector3(12, 0, 0).rotated(Vector3.UP, TAU * i / 24.0), 0).position, 0, 0))
	_check(PlacementSystem.Result.NEAR_KEEP in near_keep and PlacementSystem.Result.OK not in near_keep, "not where people live")
	_check(game.placement.check(data, game.placement.cells_at(data, AT, 0).position, 0, 0) == PlacementSystem.Result.OCCUPIED, "nor on top of it")
	var ids := PackedInt32Array()
	for i in 2:
		ids.append(_unit(&"caravan", 0, AT + Vector3(-14, 0, i * 4)).entity_id)
	var cell := _free_cell(data)
	game.commands.submit(BuildCommand.new(0, PackedInt32Array([ids[0]]), &"dig_camp", cell))
	await _until(func() -> bool: return _camp() != null and _camp().is_complete(), 60.0)
	_check(_camp() != null and _camp().is_complete(), "the camp stands")
	_check(game.entities.units_of(0).is_empty(), "both caravans are in it")
	await _ticks(20)
	_check(game.digs.site_of(_camp()) == site, "and works on the barrow")
	_check(_free_cell(data) == Vector2i.MAX, "nobody else can")


func test_layers_take_time_and_food() -> void:
	var site := await _dig(DigSite.Kind.BARROW, DigSite.Sleeper.NOBODY)
	var account := game.economy.account(0)
	account.food = 100.0
	var gold := account.gold
	await _until(func() -> bool: return site.depth == 1, 300.0)
	_check(site.depth == 1 and site.gold > 50.0 and site.clue != "", "a layer: %d gold" % site.gold)
	_check(account.food < 75.0, "the diggers ate, %.0f left" % account.food)
	_check(account.gold < gold + 250.0, "nothing is home yet: %.1f %.1f, %.2f" % [account.gold, gold, account.gold_income])
	account.food = 0.0
	var before := site.progress
	await _ticks(60)
	_check(site.progress <= before + 0.01, "nobody digs on an empty stomach")
	account.food = 100.0
	game.commands.submit(DigCommand.new(0, site.camp_id, &"stop"))
	await _ticks(60)
	before = site.progress
	await _ticks(60)
	_check(site.phase == DigSite.Phase.STOPPED and site.progress == before, "or when told to stop")
	game.commands.submit(DigCommand.new(1, site.camp_id, &"dig"))
	game.commands.submit(DigCommand.new(0, site.camp_id, &"fire"))
	await _ticks(3)
	_check(site.phase == DigSite.Phase.STOPPED, "only the owner decides, and only what can be decided")
	var found := site.gold
	game.commands.submit(DigCommand.new(0, site.camp_id, &"break_camp"))
	await _ticks(5)
	_check(found > 0.0 and game.cargo.laden(0).size() == 2 and site.gold == 0.0, "it goes onto the wagons")
	_check(_ids(&"caravan").size() == 2 and _camp() == null, "so do the caravans")
	_check(site.depth == 1, "someone could go on here")


func test_word_gets_around() -> void:
	game.fog.enabled = true
	var site := await _dig(DigSite.Kind.RUINS, DigSite.Sleeper.NOBODY)
	_check(game.fog.recall_building(1, site.camp_id) == null, "a secret at first")
	await _finish_layer(site)
	_check(game.fog.recall_building(1, site.camp_id) != null, "not for long")
	var raider := _unit(&"soldier", 1, _camp().approach_point(AT, 2.0))
	raider.stance = Unit.Stance.HOLD
	var found := site.gold
	await _until(func() -> bool: return _camp() == null, 15.0)
	await _ticks(20)
	var camp := game.entities.get_building(site.camp_id)
	_check(camp != null and camp.owner_id == 1 and site.gold >= found, "whoever takes the camp takes what it found")


func test_the_dead_wake_and_can_be_burnt() -> void:
	var site := await _dig(DigSite.Kind.BARROW, DigSite.Sleeper.KING)
	site.event = DigSite.Event.NOTHING
	while site.phase == DigSite.Phase.DIGGING and site.depth < 4:
		await _finish_layer(site)
	_check(site.phase == DigSite.Phase.SEALED and "soot" in site.clue, "a sealed door, and a hint: %s" % site.clue)
	var ids: Array = game.digs.choices(_camp()).map(func(c: DigChoice) -> StringName: return c.id)
	_check(ids == [&"open", &"fire", &"silver", &"break_camp"], "it waits for a decision")
	game.economy.account(0).wood = 500.0
	var guard := _strong(&"soldier", 0, _camp().global_position + Vector3(-5, 0, 0))
	game.commands.submit(DigCommand.new(0, site.camp_id, &"fire"))
	await _ticks(3)
	var kings := game.entities.units_of(game.neutral).filter(func(u: Unit) -> bool: return u.data.id == &"barrow_king")
	_check(kings.size() == 1 and kings[0].health.fraction() < 0.5, "burnt, but not gone")
	_check(site.awake.size() == 2, "half of his guard is ash")
	await _ticks(20)
	_check(game.digs.is_dangerous(site), "nobody packs up now")
	game.commands.submit(DigCommand.new(0, site.camp_id, &"break_camp"))
	await _ticks(5)
	_check(_camp() != null, "however much they want to")
	for unit in game.entities.units_of(game.neutral):
		unit.health.take_damage(INF, guard.entity_id)
	await _until(func() -> bool: return site.awake.is_empty(), 5.0)
	await _finish_layer(site)
	_check(site.phase == DigSite.Phase.DONE and site.weapons.size() + int(not guard.relic.is_empty()) >= 1, "at the bottom lies a weapon with a name")


func test_the_dead_take_an_empty_camp() -> void:
	var site := await _dig(DigSite.Kind.BARROW, DigSite.Sleeper.WIGHTS)
	site.depth = 4
	site.phase = DigSite.Phase.SEALED
	game.commands.submit(DigCommand.new(0, site.camp_id, &"open"))
	await _until(func() -> bool: return _camp() == null, 40.0)
	await _ticks(20)
	var camp := game.entities.get_building(site.camp_id)
	_check(camp != null and camp.owner_id == game.neutral, "it is theirs")
	var before := site.progress
	await _ticks(40)
	_check(site.progress == before and game.digs.choices(camp).size() > 0, "and nobody digs")


func test_silver_holds_the_vampire() -> void:
	_set_hour(22.0)
	var site := await _coffin()
	game.economy.account(0).gold = 1000.0
	game.commands.submit(DigCommand.new(0, site.camp_id, &"silver"))
	await _ticks(5)
	var fiend := game.digs.fiend
	var unit := game.entities.get_unit(fiend.unit_id)
	_check(unit != null and unit.data.id == &"ancient_vampire" and unit.health.fraction() < 0.5, "wounded")
	unit.health.take_damage(unit.health.current - 50.0, 0)
	await _ticks(40)
	_check(not fiend.is_loose, "and it can't get away")


func test_a_vampire_slips_away_and_hunts() -> void:
	_set_hour(22.0)
	var site := await _coffin()
	var house := game._place_finished(&"house", 0, Vector3(-24, 0, 20))
	house.residents = 5.0
	game.commands.submit(DigCommand.new(0, site.camp_id, &"open"))
	await _ticks(5)
	var fiend := game.digs.fiend
	game.entities.get_unit(fiend.unit_id).health.restore(100.0)
	await _ticks(40)
	_check(fiend.is_loose and fiend.lair != Vector3.INF, "it is gone")
	await _ticks(20)
	_check(site.awake.is_empty(), "from the dig")
	await _until(func() -> bool: return house.villagers() < 5, 90.0)
	_check(house.villagers() < 5, "and thirsty")
	_check(fiend.tracked_within() == 0.0, "nobody knows where from")
	_set_hour(5.5)
	await _ticks(40)
	var unit := game.entities.get_unit(fiend.unit_id)
	_check(unit != null and _flat_distance(unit.global_position, fiend.lair) < 3.0, "by day it sleeps in its lair")
	_check(fiend.tracked_within() > 0.0 and _flat_distance(fiend.tracked_to(), fiend.lair) <= fiend.tracked_within(), "tracks lead there")
	var state := game.digs.save_state()
	_check(state.fiend.lair == fiend.lair and DigSite.from_state(state.sites[0]).save_state() == state.sites[0], "all of that can be saved")
	var gold := game.economy.account(0).gold
	unit.health.take_damage(INF, _strong(&"soldier", 0, fiend.lair + Vector3(3, 0, 0)).entity_id)
	await _ticks(40)
	_check(not fiend.is_loose and game.economy.account(0).gold >= gold + Fiend.REWARD, "until somebody finds it")


func test_someone_in_chains() -> void:
	var site := await _dig(DigSite.Kind.BARROW, DigSite.Sleeper.WIGHTS)
	site.phase = DigSite.Phase.PRISONER
	game.commands.submit(DigCommand.new(0, site.camp_id, &"free"))
	await _ticks(5)
	_check(game.entities.units_of(0).size() == 1, "a grateful one")
	site.phase = DigSite.Phase.PRISONER
	site.sleeper = DigSite.Sleeper.VAMPIRE
	_check("shadow" in game.digs.describe(_camp()), "one could have noticed")
	game.commands.submit(DigCommand.new(0, site.camp_id, &"free"))
	await _ticks(5)
	_check(game.digs.fiend.is_loose, "and one that isn't")
	site.phase = DigSite.Phase.OFFERING
	game.economy.account(0).food = 300.0
	var known := game.tomes.spells.filter(func(s: Ability) -> bool: return game.tomes.knows(0, s)).size()
	game.commands.submit(DigCommand.new(0, site.camp_id, &"give"))
	await _ticks(5)
	_check(game.tomes.spells.filter(func(s: Ability) -> bool: return game.tomes.knows(0, s)).size() == known + 1, "a ghost keeps her word")


func test_weapons_with_a_name() -> void:
	var site := await _dig(DigSite.Kind.BARROW, DigSite.Sleeper.NOBODY)
	site.weapons.append({name = "Frostbrand", kind = AttackData.Kind.BLADE})
	var green := _unit(&"soldier", 0, _camp().global_position + Vector3(-6, 0, 0))
	var before := green.attacker.damage_multiplier
	await _ticks(30)
	_check(green.relic.get("name") == "Frostbrand" and site.weapons.is_empty(), "a guard takes it up")
	_check(is_equal_approx(green.attacker.damage_multiplier, before * (1.0 + DigSystem.WEAPON_BONUS)), "it hits harder")
	_check(DigSystem.bane(green, _unit(&"wight", 1, Vector3(60, 0, 60)), AttackData.Kind.BLADE) > 1.0, "the dead above all")
	_check(green.save_state().relic.name == "Frostbrand", "it is saved")
	var foe := _strong(&"soldier", 1, green.global_position + Vector3(2, 0, 0))
	green.health.take_damage(INF, foe.entity_id)
	await _ticks(3)
	_check(foe.relic.get("name") == "Frostbrand", "and goes to whoever beats them")


func test_ai_digs() -> void:
	await _clear_for_ai()
	game.economy.account(0).food = 5000.0
	var ai := AiPlayer.new()
	ai.player_id = 0
	game.add_child(ai)
	ai.set_physics_process(false)
	game._place_finished(&"keep", 0, Vector3(-20, 0, -20))
	var site := game.digs.place(DigSite.Kind.BARROW, AT, 1)
	var cell: Variant = ai.digger.find_place(game.get_building_data(&"dig_camp"), func(_at: Vector3) -> bool: return false)
	_check(cell != null, "it knows a place")
	if cell == null:
		return
	_camp_at(cell)
	await _ticks(20)
	site.depth = 4
	site.phase = DigSite.Phase.SEALED
	site.sleeper = DigSite.Sleeper.VAMPIRE
	site.clue = DigSite.CLUES[DigSite.Sleeper.VAMPIRE][1]
	game.economy.account(0).gold = 1000.0
	var army: Array[Unit] = []
	for i in 5:
		army.append(_unit(&"soldier", 0, _camp().global_position + Vector3(-5, 0, i * 2 - 4)))
	_set_hour(23.0)
	_check(ai.digger.think(army).is_empty(), "they all stay there")
	await _ticks(3)
	_check(site.phase == DigSite.Phase.SEALED, "it waits for the day")
	_set_hour(9.0)
	ai.digger.think(army)
	await _ticks(3)
	_check(site.is_opened and game.digs.fiend.is_held, "and brings silver: %.0f" % AiPlayer.strength(army.slice(0, 3)))


## A finished camp next to a site, on empty land.
func _dig(kind: DigSite.Kind, sleeper: DigSite.Sleeper) -> DigSite:
	await _clear()
	game.economy.account(0).food = 5000.0
	var site := game.digs.place(kind, AT, 5)
	site.sleeper = sleeper
	site.event = DigSite.Event.NOTHING
	_camp_at(game.placement.cells_at(game.get_building_data(&"dig_camp"), AT + Vector3(-8, 0, 0), 0).position)
	await _navmesh_settled()
	await _ticks(20)
	return site


## Next to the site at [constant AT].
func _free_cell(data: BuildingData) -> Vector2i:
	for i in 24:
		var cell := game.placement.cells_at(data, AT + Vector3(9, 0, 0).rotated(Vector3.UP, TAU * i / 24.0), 0).position
		if game.placement.check(data, cell, 0, 0) == PlacementSystem.Result.OK:
			return cell
	return Vector2i.MAX


func _coffin() -> DigSite:
	var site := await _dig(DigSite.Kind.RUINS, DigSite.Sleeper.VAMPIRE)
	site.depth = 4
	site.phase = DigSite.Phase.SEALED
	_strong(&"soldier", 0, _camp().global_position + Vector3(-5, 0, 0))
	return site


func _camp_at(cell: Vector2i) -> void:
	var data := game.get_building_data(&"dig_camp")
	game.entities.spawn_building(data, 0, cell, 0).add_work(data.build_time)


func _finish_layer(site: DigSite) -> void:
	var depth := site.depth
	site.progress = 0.999
	await _until(func() -> bool:
		if site.depth == depth: # Whoever climbs out isn't what this is about.
			for id in site.awake:
				game.entities.remove(id)
		return site.depth > depth, 20.0)


func _camp() -> Building:
	for building in game.entities.all_buildings():
		if building.data.is_dig and building.owner_id == 0:
			return building
	return null


func _unit(id: StringName, player: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), player, at)


func _strong(id: StringName, player: int, at: Vector3) -> Unit:
	var unit := _unit(id, player, at)
	unit.health.set_maximum(50000.0)
	unit.health.restore(50000.0)
	return unit


func _set_hour(hour: float) -> void:
	game.time_played = fposmod(hour - DayNight.FIRST_HOUR, 24.0) / 24.0 * DayNight.DAY_LENGTH
