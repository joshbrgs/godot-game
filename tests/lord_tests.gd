extends MatchTest
## Last stands: a keep only falls with its lord.


func test_beaten_keep_is_breached() -> void:
	var keep := await _enemy_keep(2)
	var guard := _unit(&"archer", 1, Vector3(6, 0, 0))
	keep.garrison.admit(guard)
	var attacker := _unit(&"soldier", 0, Vector3(0, 0, 12))
	keep.health.take_damage(100000.0, attacker.entity_id)
	_check(game.entities.get_building(keep.entity_id) != null and keep.breached, "it still stands")
	var lord := game.lords.lord_of(keep)
	_check(lord != null and lord.global_position.distance_to(attacker.global_position) < 12.0, "its lord comes out to the attackers")
	_check(keep.garrison.size() == 0 and _count(&"archer", 1) == 1, "with the garrison")
	_check(lord.squad.rank == 2 and lord.health.maximum > LordSystem.HEALTH * 1.1, "rank makes for a tougher lord")
	_check(keep.trainable().is_empty() and game.placement.keeps_of(1).is_empty(), "nothing there works")
	await _ticks(4)
	_check(game.combat.find_building(0, keep.global_position, 10.0) == null, "nobody attacks the walls any more")
	keep.health.take_damage(100000.0, attacker.entity_id)
	_check(keep.health.current >= 1.0, "nor can they")
	game.commands.submit(MoveCommand.new(1, PackedInt32Array([lord.entity_id]), Vector3(40, 0, 40)))
	game.commands.submit(DemolishCommand.new(1, keep.entity_id))
	await _ticks(3)
	_check(lord.order == null and game.entities.get_building(keep.entity_id) != null, "no way out of it")


func test_killing_the_lord_takes_the_keep() -> void:
	var keep := await _enemy_keep(0)
	var at := keep.global_position
	var attackers := PackedInt32Array()
	for i in 10:
		attackers.append(_unit(&"ironguard", 0, Vector3(i * 2 - 10, 0, 12)).entity_id)
	await _ticks(5)
	keep.health.restore(200.0)
	game.commands.submit(AttackCommand.new(0, attackers, keep.entity_id))
	await _until(func() -> bool: return keep.breached, 20.0)
	_check(keep.breached, "brought down by blades")
	var id := keep.entity_id
	await _until(func() -> bool: return game.entities.get_building(id) == null, 60.0)
	var taken: Building = null
	for building in game.entities.all_buildings():
		if building.data.is_base and building.global_position.distance_to(at) < 1.0:
			taken = building
	_check(taken != null and taken.owner_id == 0, "they go on to beat the lord by themselves")
	if taken == null:
		return
	_check(taken.needs_lord() and not taken.breached and taken.health.fraction() < 0.3, "a ruin without a lord")
	_check(_ids(&"ironguard").size() >= 4, "and most live to tell (%d)" % _ids(&"ironguard").size())
	id = taken.entity_id
	game.commands.submit(DemolishCommand.new(0, id))
	await _ticks(2)
	_check(game.entities.get_building(id) == null, "it can be razed")


func test_lord_holds_the_keep() -> void:
	var keep := await _enemy_keep(1)
	var attacker := _unit(&"soldier", 0, Vector3(0, 0, 14))
	await _ticks(4)
	keep.health.take_damage(100000.0, attacker.entity_id)
	var attacker_id := attacker.entity_id
	var lord := game.lords.lord_of(keep)
	lord.squad.learn(LordSystem.WORTH * 3.0)
	await _ticks(4)
	await _until(func() -> bool: return not keep.breached, 40.0)
	_check(not keep.breached and game.entities.get_unit(attacker_id) == null, "the lord sees them off")
	_check(game.lords.lord_of(keep) == null and _lords() == 0, "and goes back inside")
	_check(keep.needs_repair() and keep.is_ruled() and keep.health.fraction() < 0.2, "a damaged keep, but a keep")
	_check(keep.garrison.lord.rank == 2, "having earned a rank")
	keep.garrison.lord.fitness = 0.5
	keep.garrison.lord.hurt_at = game.time_played
	keep.health.take_damage(100000.0, 0)
	_check(absf(game.lords.lord_of(keep).health.fraction() - 0.5) < 0.02, "wounds take time to heal")


func test_monsters_leave_only_ruins() -> void:
	var keep := await _enemy_keep(0)
	var id := keep.entity_id
	var beast := _unit(&"ironguard", game.neutral, Vector3(0, 0, 12))
	keep.health.take_damage(100000.0, beast.entity_id)
	game.lords.lord_of(keep).health.take_damage(100000.0, beast.entity_id)
	await _ticks(3)
	_check(game.entities.get_building(id) == null, "nobody rules it afterwards")


func test_last_stands_are_saved() -> void:
	var keep := await _enemy_keep(3)
	keep.garrison.lord.type = &"archer"
	var attacker := _unit(&"soldier", 0, Vector3(0, 0, 14))
	keep.health.take_damage(100000.0, attacker.entity_id)
	var lord := game.lords.lord_of(keep)
	_check(lord.data.attack.projectile_speed > 0.0, "a lord fights the way their squad did")
	_check(lord.abilities.size() == 1 and lord.abilities[0].id == &"volley", "a lieutenant knows a trick or two")
	lord.health.take_damage(100.0, attacker.entity_id)
	var id := keep.entity_id
	var hurt := lord.health.current
	var buildings := game.entities.save_state()
	var stands: Dictionary = str_to_var(var_to_str(game.lords.save_state()))
	await _clear()
	_check(_lords() == 0, "no lord without a keep")
	game.entities.load_state(str_to_var(var_to_str(buildings)))
	game.lords.load_state(stands)
	keep = game.entities.get_building(id)
	lord = game.lords.lord_of(keep)
	_check(keep.breached and keep.health.sealed, "still breached")
	_check(lord != null and absf(lord.health.current - hurt) < 1.0 and lord.squad.rank == 3, "the same lord")


func _enemy_keep(rank: int) -> Building:
	await _clear()
	game._place_finished(&"keep", 1, Vector3.ZERO)
	var keep: Building = null
	for building in game.entities.all_buildings():
		keep = building
	keep.garrison.appoint(rank)
	keep.garrison.lord.talent = 0
	await _navmesh_settled()
	return keep


func _unit(type: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type), owner_id, at)


func _count(type: StringName, owner_id: int) -> int:
	return game.entities.units_of(owner_id).filter(func(u: Unit) -> bool: return u.data.id == type).size()


func _lords() -> int:
	return game.entities.all_units().filter(func(u: Unit) -> bool: return u.data.is_lord).size()


func test_a_lord_takes_the_weapon_from_above_the_hearth() -> void:
	var keep := await _enemy_keep(2)
	game.lords.heirloom = 10.0
	var attacker := _unit(&"soldier", 0, Vector3(0, 0, 12))
	keep.health.take_damage(100000.0, attacker.entity_id)
	var lord := game.lords.lord_of(keep)
	_check(not lord.relic.is_empty() and keep.garrison.lord.relic == lord.relic, "with a name: %s" % lord.relic.get("name", "none"))
	var called: String = lord.relic.name
	lord.health.take_damage(100000.0, attacker.entity_id)
	await _ticks(6)
	var bearers := game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.relic.get("name", "") == called)
	var lies := called in game.spoils.names()
	_check(bearers.size() == 1 or lies, "whoever beats them can have it")
