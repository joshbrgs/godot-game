extends MatchTest
## What nests in the foothills, the dragon, and the rewards for both.


func start_match() -> void:
	await super()
	await _clear()


func test_a_cockatrice_turns_people_to_stone() -> void:
	_set_hour(12.0)
	var beast := game.beasts.place(Beasts.Kind.COCKATRICE, Vector3(10, 0, 10), 0.0)
	var unit := game.entities.get_unit(beast.unit_id)
	var before := _spawn(&"soldier", beast.bed() + Vector3(0, 0, 7))
	before.rotation.y = 0.0
	var aside := _spawn(&"soldier", beast.bed() + Vector3(3, 0, 7))
	aside.rotation.y = PI
	await _ticks(12)
	beast.staring = false
	beast.stares_at = 0.0
	unit.rotation.y = PI
	before.global_position = unit.global_position + Vector3(-1, 0, 7)
	before.rotation.y = 0.0
	aside.global_position = unit.global_position + Vector3(2, 0, 7)
	aside.rotation.y = PI
	var stood := before.squad.alive
	game.beasts._stare(beast, unit, 100.0)
	_check(beast.staring and before.squad.alive == stood, "first it raises its head")
	game.beasts._stare(beast, unit, 102.0)
	_check(before.squad.alive == stood - 1 and game.beasts.statues.size() == 1, "one of those who look at it is a statue (%d of %d)" % [before.squad.alive, stood])
	_check(before._snared > 0.0 and aside._snared <= 0.0 and aside.squad.alive == stood, "and those who look away are not")
	_check(game.reactions.bodies.is_empty(), "no body falls")


func test_a_captain_can_look_away() -> void:
	_set_hour(12.0)
	var beast := game.beasts.place(Beasts.Kind.COCKATRICE, Vector3(10, 0, 10), 0.0)
	var unit := game.entities.get_unit(beast.unit_id)
	var own := _spawn(&"soldier", beast.bed() + Vector3(0, 0, 8))
	await _ticks(12)
	unit.rotation.y = PI
	var squad := own.squad
	squad.restore(1, 0.0)
	var controller := game.get_node("PlayerController") as PlayerController
	controller.captain.take_over(own)
	await _ticks(3)
	own = controller.captain.unit()
	beast.staring = false
	beast.stares_at = 0.0
	unit.rotation.y = PI
	own.global_position = unit.global_position + Vector3(0, 0, 7)
	own.rotation.y = PI
	var health := own.health.current
	game.beasts._stare(beast, unit, 100.0)
	game.beasts._stare(beast, unit, 102.0)
	_check(own.health.current >= health, "looking away")
	own.rotation.y = 0.0
	game.beasts._stare(beast, unit, 120.0)
	game.beasts._stare(beast, unit, 122.0)
	_check(own.health.current < health and not own.health.is_dead(), "but not if one looks back")


func test_the_dragon_sleeps_until_late() -> void:
	var beast := game.beasts.place(Beasts.Kind.DRAGON, Vector3(20, 0, 20), 0.0, false)
	await _ticks(35)
	_check(beast.unit_id == 0 and beast.slain_by < 0 and game.dragon.phase == Dragon.Phase.ASLEEP, "only its lair is there")
	_set_day(Dragon.WAKES_DAY)
	await _ticks(35)
	_check(beast.unit_id != 0 and game.dragon.phase == Dragon.Phase.HOME and game.dragon.next_flight > game.time_played, "then it wakes")


func test_it_burns_a_town_and_flies_home() -> void:
	game._place_finished(&"keep", 0, Vector3(-30, 0, -20))
	game._place_finished(&"house", 0, Vector3(-14, 0, -20))
	game._place_finished(&"house", 0, Vector3(-14, 0, -12))
	var beast := game.beasts.place(Beasts.Kind.DRAGON, Vector3(30, 0, 28), 0.0, false)
	game.dragon.wake()
	await _ticks(5)
	var dragon := game.dragon.unit()
	_check(game.dragon.fly_out(0) and dragon.aloft, "it takes off")
	var soldier := _spawn(&"soldier", Vector3(-20, 0, -8))
	var archer := _spawn(&"archer", Vector3(-22, 0, -8))
	await _until(func() -> bool: return game.dragon.phase == Dragon.Phase.CIRCLES, 20.0)
	await _ticks(60)
	_check(dragon.global_position.y > game.terrain.height_at(dragon.global_position.x, dragon.global_position.z) + 5.0, "it is up there")
	_check(not soldier.attacker.can_touch(dragon.health) and archer.attacker.can_touch(dragon.health), "where arrows reach it and swords don't")
	var hurt := func() -> bool: return game.entities.all_buildings().any(func(b: Building) -> bool: return b.owner_id == 0 and b.health.fraction() < 1.0)
	await _until(hurt, 12.0)
	_check(hurt.call(), "something burns")
	var saved := game.dragon.save_state()
	_check(saved.phase == game.dragon.phase and saved.prey == 0, "and it is saved")
	dragon.health.take_damage(dragon.health.maximum * 0.1, archer.entity_id)
	await _until(func() -> bool: return not dragon.aloft, 15.0)
	_check(game.dragon.phase == Dragon.Phase.FIGHTS and dragon.mover.is_physics_processing(), "hurt, it comes down to fight")
	dragon.health.restore(dragon.health.maximum * 0.2)
	await _ticks(3)
	_check(game.dragon.phase == Dragon.Phase.BACK, "and losing, it flees")
	await _until(func() -> bool: return game.dragon.phase == Dragon.Phase.HOME, 30.0)
	_check(not dragon.aloft and dragon.global_position.distance_to(beast.bed()) < 5.0, "home again")


func test_rewards_hang_at_the_closest_board() -> void:
	var keep := game._place_finished(&"keep", 0, Vector3(-30, 0, 0))
	var inn := game._place_finished(&"tavern", 0, Vector3(-4, 0, 0))
	game.beasts.place(Beasts.Kind.COCKATRICE, Vector3(20, 0, 10), 0.0)
	game.quests.refresh(0)
	_check(_rewards().is_empty(), "not on the first day")
	_set_day(QuestSystem.BOUNTY_DAY)
	game.quests.refresh(0)
	_check(_rewards().size() == 1 and _rewards()[0].board == inn.entity_id and _rewards()[0].gold == Beasts.BOUNTIES[Beasts.Kind.COCKATRICE], "at the inn close by")
	game.entities.remove(inn.entity_id)
	await _ticks(3)
	game.quests.refresh(0)
	_check(_rewards().size() == 1 and _rewards()[0].board == keep.entity_id, "or else at the keep")
	_check(game.quests.board_near(0, keep.global_position) == keep, "which has a board too")
	var quest: Quest = _rewards()[0]
	game.commands.submit(QuestCommand.new(0, QuestCommand.Act.TAKE, quest.id))
	await _ticks(2)
	var hunter := _spawn(&"soldier", Vector3(0, 0, 20))
	var gold := game.economy.account(0).gold
	var prey := game.entities.get_unit(game.beasts.all[0].unit_id)
	prey.health.take_damage(1e6, hunter.entity_id)
	await _ticks(QuestSystem.INTERVAL + 2)
	_check(game.economy.account(0).gold >= gold + quest.gold and _rewards().is_empty(), "and it is paid")


func _rewards() -> Array:
	return game.quests.pinned(0).filter(func(q: Quest) -> bool: return q.kind == Quest.Kind.SLAY)


func _spawn(id: StringName, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), 0, at)


func _set_hour(hour: float) -> void:
	game.time_played = (hour - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH


func _set_day(day: int) -> void:
	game.time_played = (day - 1 + (12.0 - DayNight.FIRST_HOUR) / 24.0) * DayNight.DAY_LENGTH


func test_the_wild_fights_back_in_the_fog() -> void:
	await _clear()
	game.fog.enabled = true
	var wild := game.entities.spawn_unit(game.get_unit_data(&"soldier"), game.neutral, Vector3(20, 0, 20))
	var own := _spawn(&"soldier", Vector3(23, 0, 20))
	await _ticks(12)
	_check(game.fog.is_known(game.neutral, own.health), "they see who stands in front of them")
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([own.entity_id]), wild.entity_id, false))
	var hurt := own.health.current
	await _until(func() -> bool: return own.health.current < hurt or own.squad.alive < own.squad.size, 12.0)
	_check(own.health.current < hurt, "and strike back")
	game.fog.enabled = false
