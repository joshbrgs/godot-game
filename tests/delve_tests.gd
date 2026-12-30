extends MatchTest
## Mines and temples in the mountains.


func test_every_layout_can_be_walked() -> void:
	for secret in 60:
		var layout := DelveLayout.new(secret, secret % 2 == 0)
		_check(layout.chambers.size() >= DelveLayout.LENGTH and layout.links.size() == layout.chambers.size() - 1, "%d: chambers and passages" % secret)
		for i in layout.chambers.size():
			for j in i:
				_check(not layout.chambers[i].grow(1).intersects(layout.chambers[j]), "%d: rock between %d and %d" % [secret, i, j])
		# Without the passage to it, nobody gets to the last chamber: there are no holes between chambers that aren't linked.
		var reached := _flood(layout, layout.chambers[0].position, -1)
		_check(reached.size() == layout.open.size(), "%d: all of it hangs together" % secret)
		reached = _flood(layout, layout.chambers[0].position, layout.last - 1)
		_check(not reached.has(layout.chambers[layout.last].position), "%d: the last one comes last" % secret)
		_check(not layout.open.has(DelveLayout.cell_at(layout.door + Vector3(0, 0, 0.5))), "%d: the door is in a wall" % secret)
		_check(layout.chests.has(layout.last), "%d: something to find" % secret)


func test_going_down_and_out() -> void:
	await _clear()
	var delve := _dig(Delve.Kind.MINE, 1, 5)
	var captain := await _go_in(delve, ["archer", "archer", "archer", "archer"])
	var room := game.interiors.room_at(captain.global_position) as DelveRoom
	_check(room != null and captain.led() != null, "inside, in person")
	if room == null:
		return
	_check(room.units().filter(func(u: Unit) -> bool: return u.owner_id == 0).size() == 1 + DelveSystem.COMPANY, "with as many as may come")
	var layout := delve.layout()
	_check(delve.guards.size() == layout.chambers.size() - 1, "somebody in every chamber but the first")
	for i in delve.guards:
		for id in delve.guards[i]:
			_check(layout.chamber_at(room.to_local(game.entities.get_unit(id).global_position)) == i, "each in its own")
	for i in range(1, layout.chambers.size()):
		var goal := room.to_global(layout.middle_of(i))
		var path := game.navigation.find_path(captain.global_position, goal)
		_check(path.size() > 0 and _flat_distance(path[-1], goal) < 1.6, "a way to chamber %d" % i)
	await _ticks(60)
	_check(delve.awake.is_empty(), "nobody notices the door")
	_check(game.interiors.outside(captain.global_position).distance_to(delve.position) < 4.0, "for everything else they are at the door")
	game.commands.submit(EnterCommand.new(0, captain.entity_id, 0))
	await _ticks(3)
	_check(captain.global_position.distance_to(delve.position) < 5.0, "out again")
	await _until(func() -> bool: return game.interiors.room_of(game.delves.id_of(delve)) == null, 8.0)
	_check(game.interiors.room_of(game.delves.id_of(delve)) == null and game.entities.units_of(game.neutral).is_empty(), "nobody follows them, and it is shut")
	_check(not delve.is_peopled and delve.cleared.is_empty(), "as it was")


func test_nobody_gets_through_rock() -> void:
	await _clear()
	var delve := _dig(Delve.Kind.TEMPLE, 1, 9)
	var captain := await _go_in(delve)
	for id in _everyone_in(delve):
		game.entities.remove(id)
	var room := game.interiors.room_at(captain.global_position) as DelveRoom
	for way: Vector3 in [Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]:
		for i in 60:
			game.commands.submit(SteerCommand.new(0, captain.entity_id, way, 0.0, true, false))
			await _ticks(1)
			if not delve.layout().open.has(DelveLayout.cell_at(room.to_local(captain.global_position))):
				_check(false, "walked into the rock at %s" % room.to_local(captain.global_position))
				return


func test_they_wake_one_chamber_at_a_time() -> void:
	await _clear()
	var delve := _dig(Delve.Kind.TEMPLE, 1, 3)
	var captain := await _go_in(delve)
	var room := game.interiors.room_at(captain.global_position) as DelveRoom
	_strengthen(captain)
	captain.set_sneaking(true)
	captain.global_position = room.to_global(delve.layout().fires[1])
	var sleeper := game.entities.get_unit(delve.guards[1][0])
	sleeper.global_position = captain.global_position + (room.to_global(delve.layout().middle_of(1)) - captain.global_position).normalized() * 3.4
	for id in delve.guards[1].slice(1):
		game.entities.remove(id)
	await _ticks(40)
	_check(delve.awake.is_empty(), "not for somebody on tiptoe")
	captain.set_sneaking(false)
	await _ticks(20)
	_check(delve.awake == [1], "but for somebody who walks in (%s)" % [delve.awake])
	await _until(func() -> bool: return captain.health.current < captain.health.maximum, 8.0)
	_check(captain.health.current < captain.health.maximum, "and they attack")
	sleeper.health.take_damage(1e6, captain.entity_id)
	await _ticks(20)
	_check(delve.cleared == [1], "one chamber is clear (%s)" % [delve.cleared])
	captain.health.restore(captain.health.maximum * 0.5)
	captain.global_position = room.to_global(delve.layout().fires[1]) + Vector3(0.6, 0, 0)
	await _ticks(2)
	_check(room.at_hand(captain)[1] == DelveSystem.FIRE, "time for a fire")
	game.commands.submit(VisitCommand.new(0, captain.entity_id, DelveSystem.FIRE))
	await _ticks(2)
	_check(captain.health.fraction() > 0.85 and delve.lit == [1], "which helps")


func test_the_last_chamber_and_its_chest() -> void:
	await _clear()
	var delve := _dig(Delve.Kind.TEMPLE, 2, 4)
	var captain := await _go_in(delve)
	var room := game.interiors.room_at(captain.global_position) as DelveRoom
	var last := delve.layout().last
	_strengthen(captain)
	_check(game.entities.get_unit(delve.guards[last][0]).data.id == &"ancient_vampire", "something old sits there")
	captain.global_position = room.to_global(delve.layout().chests[last]) + Vector3(0.7, 0, 0)
	await _ticks(2)
	_check(room.at_hand(captain).is_empty(), "on the chest")
	for id in delve.guards[last]:
		game.entities.get_unit(id).health.take_damage(1e6, captain.entity_id)
	var learned := game.characters.of(0).experience + 1000.0 * game.characters.of(0).level
	await _ticks(20)
	_check(last in delve.cleared and delve.emptied < INF, "beaten")
	_check(game.characters.of(0).experience + 1000.0 * game.characters.of(0).level > learned, "a lesson for the captain")
	captain.global_position = room.to_global(delve.layout().chests[last]) + Vector3(0.7, 0, 0)
	await _ticks(2)
	_check(not room.at_hand(captain).is_empty() and room.at_hand(captain)[1] == DelveSystem.CHEST, "now it can be opened")
	var gold := game.economy.account(0).gold
	game.commands.submit(VisitCommand.new(0, captain.entity_id, DelveSystem.CHEST))
	await _ticks(2)
	_check(game.economy.account(0).gold > gold + 600.0, "gold")
	_check(not captain.relic.is_empty() or not captain.gear.is_empty() or not game.cargo.armoury(0).is_empty(), "and something with a name")
	game.commands.submit(VisitCommand.new(0, captain.entity_id, DelveSystem.CHEST))
	await _ticks(2)
	_check(delve.opened == [last], "once")
	captain.global_position = room.to_global(delve.layout().middle_of(last))
	await _ticks(2)
	_check(room.at_hand(captain)[1] == InteriorSystem.LEAVE, "a short way out")
	game.interiors.leave(captain)
	await _until(func() -> bool: return game.interiors.room_of(game.delves.id_of(delve)) == null, 8.0)
	game.time_played += DelveSystem.REFILLS_AFTER + 1.0
	await _ticks(20)
	_check(delve.refills == 1 and delve.level == 3 and delve.cleared.is_empty(), "days later, something worse moves in")


func test_eggs_and_webs() -> void:
	await _clear()
	var secret := 0
	while DelveLayout.new(secret, true).eggs.is_empty() or DelveLayout.new(secret, true).webs.is_empty():
		secret += 1
	var delve := _dig(Delve.Kind.MINE, 1, secret)
	var captain := await _go_in(delve)
	var room := game.interiors.room_at(captain.global_position) as DelveRoom
	captain.squad.restore(1, 0.0) # The others would look for a fight.
	_strengthen(captain)
	var pace := captain.mover.speed
	captain.global_position = room.to_global(delve.layout().webs[0] * Vector3(1, 0, 1))
	await _ticks(17)
	_check(captain.mover.speed < pace * 0.6 and delve.torn == [0], "caught in a web")
	await _ticks(int(DelveSystem.CAUGHT * 30) + 5)
	_check(is_equal_approx(captain.mover.speed, pace), "and free again, %.2f of %.2f, snared %.1f" % [captain.mover.speed, pace, captain._snared])
	var before := game.entities.units_of(game.neutral).size()
	captain.global_position = room.to_global(delve.layout().eggs[0] * Vector3(1, 0, 1))
	await _ticks(17)
	_check(0 in delve.hatched and game.entities.units_of(game.neutral).size() > before, "eggs hatch")


func test_walls_hide_and_stop_arrows() -> void:
	await _clear()
	var delve := _dig(Delve.Kind.TEMPLE, 1, 7)
	var captain := await _go_in(delve)
	var room := game.interiors.room_at(captain.global_position) as DelveRoom
	var layout := delve.layout()
	_check(not layout.is_clear(layout.middle_of(0), layout.middle_of(layout.last)), "rock in between")
	_check(layout.is_clear(layout.middle_of(0), layout.door + Vector3(0, 0, -0.5)), "nothing within a chamber")
	await _ticks(4) # Until everyone is known where they are.
	var target := game.entities.get_unit(delve.guards[layout.last][0])
	_check(game.combat.find_target(0, captain.global_position, 100.0) == null, "nobody notices those behind walls")
	_check(game.combat.find_target(0, target.global_position + Vector3(1, 0, 0), 5.0) != null, "only those in the same chamber")
	var health := target.health.current
	var way := target.global_position - captain.global_position
	game.combat.shoot(UnitData.BOW, captain, captain.global_position + Vector3.UP, way.normalized() * 60.0 + Vector3.UP * 2.0, 50.0)
	await _ticks(60)
	_check(target.health.current == health, "arrows stay in the rock (%s)" % room.name)


func test_a_mine_is_saved() -> void:
	await _clear()
	var delve := _dig(Delve.Kind.MINE, 2, 5)
	var captain := await _go_in(delve)
	_strengthen(captain)
	for id in delve.guards[1]:
		game.entities.get_unit(id).health.take_damage(1e6, captain.entity_id)
	await _ticks(20)
	var alive := game.entities.units_of(game.neutral).size()
	var captain_id := captain.entity_id
	var state: Dictionary = str_to_var(var_to_str({delves = game.delves.save_state(), entities = game.entities.save_state(), rooms = game.interiors.save_state()}))
	await end_match()
	await start_match()
	await _clear()
	game.delves.load_state(state.delves)
	game.entities.load_state(state.entities)
	game.interiors.load_state(state.rooms)
	await _ticks(3)
	delve = game.delves.delves[0]
	captain = game.entities.get_unit(captain_id)
	_check(game.interiors.room_at(captain.global_position) is DelveRoom, "still in there")
	_check(delve.cleared == [1] and game.entities.units_of(game.neutral).size() == alive, "with the same company (%s)" % [delve.cleared])
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) == null, 15.0)
	_check(captain.global_position.distance_to(delve.position) < 6.0, "and out of it, since nobody leads them")


func test_only_in_person() -> void:
	await _clear()
	var delve := _dig(Delve.Kind.MINE, 1, 5)
	var unit := game.entities.spawn_unit(game.soldier, 0, delve.position + Vector3(0, 0, -2))
	await _ticks(2)
	game.commands.submit(EnterCommand.new(0, unit.entity_id, game.delves.id_of(delve)))
	await _ticks(30)
	_check(game.interiors.room_at(unit.global_position) == null, "nobody goes in alone")
	var house := game.get_building_data(&"house")
	var cell := Vector2i((Vector2(delve.position.x, delve.position.z) / PlacementSystem.CELL).floor())
	_check(game.placement.check_cell(cell, 0) == PlacementSystem.Result.OCCUPIED and house != null, "and nobody builds on the doorstep")


func _dig(kind: Delve.Kind, level: int, secret: int) -> Delve:
	return game.delves.place(kind, Vector3(0, 0, 10), 0.0, level, secret)


func _go_in(delve: Delve, company := []) -> Unit:
	var captain := game.entities.spawn_unit(game.soldier, 0, delve.position + Vector3(0, 0, -2))
	await _ticks(2)
	game.commands.submit(LeadCommand.new(0, captain.entity_id, true))
	for i in company.size():
		var friend := game.entities.spawn_unit(game.get_unit_data(company[i]), 0, delve.position + Vector3(i * 2 - 3, 0, -4))
		friend.issue_order(UnitOrder.follow(captain.entity_id))
	await _ticks(4)
	game.commands.submit(EnterCommand.new(0, captain.entity_id, game.delves.id_of(delve)))
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) != null, 3.0)
	return captain


func _strengthen(unit: Unit) -> void:
	unit.health.maximum = 100000.0
	unit.health.restore(100000.0)


func _everyone_in(delve: Delve) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in delve.guards:
		ids.append_array(delve.guards[i])
	return ids


## All cells that can be reached from there without going through a chamber.
func _flood(layout: DelveLayout, from: Vector2i, without: int) -> Dictionary:
	var found := {from: true}
	var next: Array[Vector2i] = [from]
	while next:
		var cell: Vector2i = next.pop_back()
		for side: Vector2i in DelveRoom.SIDES:
			var other := cell + side
			if layout.open.has(other) and not found.has(other) and (without < 0 or not layout.chambers[without].has_point(other)):
				found[other] = true
				next.append(other)
	return found
