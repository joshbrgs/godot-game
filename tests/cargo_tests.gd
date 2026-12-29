extends MatchTest
## Loaded wagons, and the armoury they fill.

const BLADE := {name = "Kingsbane", kind = AttackData.Kind.BLADE}
const BOW := {name = "Longwinter", kind = AttackData.Kind.ARROW}


func test_finds_count_once_they_are_home() -> void:
	await _clear()
	var wagon := _wagon(Vector3(24, 0, 24))
	_check(wagon.is_idle(), "without a keep it stays")
	var account := game.economy.account(0)
	game._place_finished(&"keep", 0, Vector3(-10, 0, -10))
	await _navmesh_settled()
	var gold := account.gold
	await _ticks(30)
	_check(account.gold < gold + 100.0, "still on the road")
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([wagon.entity_id]), game.cargo.way_home(wagon)))
	await _until(func() -> bool: return wagon.haul.is_empty(), 60.0)
	_check(account.gold >= gold + 500.0, "the keep takes it in")
	_check(game.cargo.armoury(0) == [BLADE], "weapons go to the armoury")
	_check(game.entities.get_unit(wagon.entity_id) != null, "and the wagon can be used again")


func test_beaten_wagons_change_hands() -> void:
	await _clear()
	game._place_finished(&"keep", 1, Vector3(-20, 0, -20))
	await _navmesh_settled()
	var wagon := _wagon(Vector3(24, 0, 24))
	var robber := _unit(&"soldier", 1, Vector3(20, 0, 24))
	wagon.health.take_damage(INF, robber.entity_id)
	await _ticks(3)
	_check(game.cargo.laden(0).is_empty() and game.cargo.laden(1).size() == 1, "it is theirs now")
	var taken := game.cargo.laden(1)[0]
	_check(taken.haul.weapons == [BLADE] and taken.haul.gold == 500.0, "with everything on it")
	_check(not taken.is_idle(), "and heads for their keep")
	var empty := _unit(&"caravan", 0, Vector3(24, 0, 12))
	empty.health.take_damage(INF, robber.entity_id)
	await _ticks(3)
	_check(_ids(&"caravan").is_empty() and game.entities.units_of(1).size() == 2, "an empty one is just gone")


func test_loaded_wagons_found_nothing_but_keeps() -> void:
	await _clear()
	_wagon(Vector3(24, 0, 24))
	_check(game.placement.free_caravans(0).is_empty(), "it can't be spared")
	_check(game.placement.free_caravans(0, game.get_building_data(&"village")).is_empty(), "not for a village")
	_check(game.placement.free_caravans(0, game.get_building_data(&"keep")).size() == 1, "but a new keep takes it in")


func test_the_armoury_arms_who_is_near() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-20, 0, -20))
	game.cargo.armoury(0).append_array([BLADE.duplicate(), BOW.duplicate()])
	var near := _unit(&"soldier", 0, Vector3(-20, 0, -8))
	var far := _unit(&"soldier", 0, Vector3(40, 0, 40))
	var damage := near.attacker.damage_multiplier
	game.commands.submit(EquipCommand.new(0, far.entity_id, "Kingsbane"))
	game.commands.submit(EquipCommand.new(0, near.entity_id, "Longwinter"))
	game.commands.submit(EquipCommand.new(1, near.entity_id, "Kingsbane"))
	await _ticks(3)
	_check(far.relic.is_empty() and near.relic.is_empty() and game.cargo.armoury(0).size() == 2, "not from afar, not a bow, and not by others")
	game.commands.submit(EquipCommand.new(0, near.entity_id, "Kingsbane"))
	await _ticks(3)
	_check(near.relic.get("name") == "Kingsbane" and near.attacker.damage_multiplier > damage * 1.2, "it is theirs, and hits harder")
	game.cargo.armoury(0).append({name = "Old Mercy", kind = AttackData.Kind.BLADE})
	game.commands.submit(EquipCommand.new(0, near.entity_id, "Old Mercy"))
	await _ticks(3)
	_check(near.relic.name == "Old Mercy" and game.cargo.armoury(0).any(func(w: Dictionary) -> bool: return w.name == "Kingsbane"), "they trade one for the other")
	game.commands.submit(EquipCommand.new(0, near.entity_id))
	await _ticks(3)
	_check(near.relic.is_empty() and is_equal_approx(near.attacker.damage_multiplier, damage) and game.cargo.armoury(0).size() == 3, "and put it away")


func test_ai_brings_finds_home_and_uses_them() -> void:
	await _clear_for_ai()
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	game._place_finished(&"keep", 1, Vector3(-20, 0, -20))
	await _navmesh_settled()
	var wagon := game.entities.spawn_unit(game.caravan, 1, Vector3(20, 0, 20))
	wagon.set_haul({gold = 100.0, weapons = [BLADE.duplicate()]})
	var soldier := _unit(&"soldier", 1, Vector3(-20, 0, -8))
	await _until(func() -> bool: return not soldier.relic.is_empty(), 90.0)
	_check(wagon.haul.is_empty() and soldier.relic.get("name") == "Kingsbane", "home and in good hands")


func _wagon(at: Vector3) -> Unit:
	var wagon := _unit(&"caravan", 0, at)
	game.cargo.load_up(wagon, {gold = 500.0, ore = 40.0, weapons = [BLADE.duplicate()]})
	return wagon


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
