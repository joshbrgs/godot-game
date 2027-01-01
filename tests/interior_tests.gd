extends MatchTest
## Rooms inside keeps and taverns, and last stands in a hall.


func test_going_in_and_out() -> void:
	await _clear()
	var keep := _build(&"keep", 0, Vector3.ZERO)
	keep.garrison.appoint(1)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(keep))
	var friend := _unit(&"archer", 0, captain.global_position + Vector3(3, 0, 2))
	var other := _unit(&"archer", 0, captain.global_position + Vector3(-3, 0, 2))
	friend.issue_order(UnitOrder.follow(captain.entity_id))
	await _ticks(3)
	game.commands.submit(EnterCommand.new(0, captain.entity_id, keep.entity_id))
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) != null, 2.0)
	var room := game.interiors.room_at(captain.global_position)
	_check(room != null and room.kind == Interior.HALL and captain.led() != null, "in the great hall, still in person")
	if room == null:
		return
	_check(game.interiors.room_at(friend.global_position) == room and game.interiors.room_at(other.global_position) == null, "with those who follow")
	_check(game.interiors.outside(captain.global_position).distance_to(game.interiors.door_of(keep)) < 0.1, "for everything else they are at the door")
	_check(game.fog.can_see(0, captain.global_position) and not game.fog.can_see(1, captain.global_position), "only those inside see it")
	# Up to the high seat, around the fire.
	await _walk(captain, room.to_global(Vector3(-2.2, 0, 2.0)))
	await _walk(captain, room.to_global(Vector3(-2.2, 0, -5.0)))
	_check(room.contains(captain.global_position) and captain.global_position.z < room.global_position.z + 5.0, "one can walk around")
	captain.global_position = room.to_global(Vector3(0, 0, -5.6))
	await _ticks(2)
	_check(room.at_hand(captain)[1] == InteriorSystem.TALK, "the lord is there to talk to")
	var before := game.court.mood_of(keep)
	game.commands.submit(VisitCommand.new(0, captain.entity_id, InteriorSystem.TALK))
	await _ticks(2)
	_check(game.court.mood_of(keep) > before, "and likes that")
	game.commands.submit(EnterCommand.new(0, captain.entity_id, 0))
	await _ticks(2)
	_check(captain.global_position.distance_to(game.interiors.door_of(keep)) < 3.0 and captain.led() != null, "out at the door")
	_check(game.interiors.room_at(friend.global_position) == null, "all of them")
	await _until(func() -> bool: return game.interiors.room_of(keep.entity_id) == null, 8.0)
	_check(game.interiors.room_of(keep.entity_id) == null, "then the room is gone")


func test_nobody_walks_through_the_walls() -> void:
	await _clear()
	var inn := _build(&"tavern", 0, Vector3.ZERO)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(inn))
	game.commands.submit(EnterCommand.new(0, captain.entity_id, inn.entity_id))
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) != null, 2.0)
	var room := game.interiors.room_at(captain.global_position)
	for way: Vector3 in [Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK]:
		for i in 90:
			game.commands.submit(SteerCommand.new(0, captain.entity_id, way, 0.0, true, false))
			await _ticks(1)
		var at := room.to_local(captain.global_position)
		_check(absf(at.x) < 5.3 and absf(at.z) < 4.6, "inside after going %s (%s)" % [way, at])


func test_rooms_are_furnished() -> void:
	await _clear()
	var inn := _build(&"tavern", 0, Vector3.ZERO)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(inn))
	game.commands.submit(EnterCommand.new(0, captain.entity_id, inn.entity_id))
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) != null, 2.0)
	var room := game.interiors.room_at(captain.global_position)
	var shown := room.get_children().filter(func(n: Node) -> bool:
		return n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).mesh.resource_path.contains("/props/"))
	_check(shown.size() == Interior.FURNISHINGS[Interior.INN].size() + room.decor().size(), "everything is there (%d)" % shown.size())
	_check(shown.all(func(n: MeshInstance3D) -> bool: return n.material_override != null), "in the owner's colours")
	var hearth: Array = room.blocked().filter(func(b: Array) -> bool: return is_equal_approx(b[0], 5.11) and is_equal_approx(b[1], -2.45))
	_check(hearth.size() == 1, "and nobody walks into the fire")


func test_doors_are_barred_to_enemies() -> void:
	await _clear()
	var keep := _build(&"keep", 1, Vector3.ZERO)
	keep.garrison.appoint(1)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(keep))
	game.commands.submit(EnterCommand.new(0, captain.entity_id, keep.entity_id))
	await _ticks(20)
	_check(game.interiors.room_at(captain.global_position) == null, "not without a breach")


func test_lord_holds_out_in_the_hall() -> void:
	await _clear()
	var keep := _build(&"keep", 1, Vector3.ZERO)
	var id := keep.entity_id
	keep.garrison.appoint(1)
	await _navmesh_settled()
	keep.garrison.admit(_unit(&"archer", 1, Vector3(20, 0, 0)))
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(keep))
	keep.health.take_damage(100000.0, captain.entity_id)
	await _ticks(20)
	var lord := game.lords.lord_of(keep)
	var room := game.interiors.room_of(id)
	_check(room != null and room.contains(lord.global_position), "he waits before the high seat")
	_check(room.units().size() == 2, "with a guard")
	game.commands.submit(EnterCommand.new(0, captain.entity_id, id))
	await _until(func() -> bool: return room.contains(captain.global_position), 2.0)
	captain.health.maximum = 100000.0
	captain.health.restore(100000.0)
	var place := lord.global_position
	await _until(func() -> bool: return captain.health.current < 100000.0, 15.0)
	_check(captain.health.current < 100000.0 and room.contains(lord.global_position), "they fight there")
	lord.health.take_damage(100000.0, captain.entity_id)
	await _ticks(20)
	var taken: Building = null
	for building in game.entities.all_buildings():
		if building.data.is_base:
			taken = building
	_check(taken != null and taken.owner_id == 0 and taken.entity_id != id, "whoever wins has the keep")
	_check(game.interiors.room_of(taken.entity_id) == room and room.contains(captain.global_position), "and stands in the hall of it")
	_check(game.characters.of(0).level > 1 or game.characters.of(0).experience >= 100.0, "which one remembers")
	_check(not room.units().any(func(u: Unit) -> bool: return u.owner_id == 1), "the guard is shown the door")


func test_lord_comes_out_if_nobody_goes_in() -> void:
	await _clear()
	var keep := _build(&"keep", 1, Vector3.ZERO)
	keep.garrison.appoint(1)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(keep) + Vector3(0, 0, 8))
	captain.health.maximum = 100000.0
	captain.health.restore(100000.0)
	keep.health.take_damage(100000.0, captain.entity_id)
	await _ticks(10)
	var lord := game.lords.lord_of(keep)
	_check(game.interiors.room_at(lord.global_position) != null, "in his hall")
	await _until(func() -> bool: return game.interiors.room_at(lord.global_position) == null, LordSystem.HOLDS_OUT + 5.0)
	_check(is_instance_valid(lord) and keep.distance_to(lord.global_position) < 6.0, "out in the open again")
	_check(keep.breached, "and still fighting for it")


func test_enemies_come_into_the_hall() -> void:
	await _clear()
	var keep := _build(&"keep", 0, Vector3.ZERO)
	keep.garrison.appoint(1)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(keep))
	var door := captain.global_position
	game.commands.submit(EnterCommand.new(0, captain.entity_id, keep.entity_id))
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) != null, 2.0)
	var room := game.interiors.room_at(captain.global_position)
	captain.health.maximum = 100000.0
	captain.health.restore(100000.0)
	var foes: Array[Unit] = []
	for i in 5:
		foes.append(_unit(&"soldier", 1, door + Vector3(i * 2 - 4, 0, 2)))
	keep.health.take_damage(100000.0, foes[0].entity_id)
	await _ticks(20)
	_check(room.contains(game.lords.lord_of(keep).global_position), "the lord is at one's side")
	var most := 0
	var fought := [false]
	game.combat.landed.connect(func(_attack: AttackData, target: Health, _at: Vector3) -> void:
		if target.owner_id == 0 and target.entity is Unit and game.terrain.is_indoors(target.entity.global_position.x):
			fought[0] = true)
	for i in 60:
		await _ticks(10)
		if not is_instance_valid(room):
			break # They took the keep, and it is empty.
		most = maxi(most, room.units().filter(func(u: Unit) -> bool: return u.owner_id == 1).size())
	_check(most in [1, 2, 3], "attackers come in through the door, a few at a time (%d)" % most)
	_check(fought[0], "and fight")


func test_taverns() -> void:
	await _clear()
	var inn := _build(&"tavern", 0, Vector3.ZERO)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(inn))
	var outside := _unit(&"archer", 0, Vector3(15, 0, 0))
	game.commands.submit(EnterCommand.new(0, captain.entity_id, inn.entity_id))
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) != null, 2.0)
	var room := game.interiors.room_at(captain.global_position)
	_check(room.kind == Interior.INN and game.interiors.is_lodging(0), "in the taproom")
	outside.set_weariness(0.8)
	captain.global_position = room.to_global(Vector3(-0.9, 0, -2.0))
	var account := game.economy.account(0)
	account.gold = 100.0
	await _ticks(2)
	_check(room.at_hand(captain)[1] == InteriorSystem.DRINKS, "at the counter")
	game.commands.submit(VisitCommand.new(0, captain.entity_id, InteriorSystem.DRINKS))
	await _ticks(2)
	_check(absf(account.gold - 100.0 + InteriorSystem.ROUND) < 1.0 and outside.weariness < 0.5, "a round for everyone around (%.1f gold, %.2f)" % [account.gold, outside.weariness])
	_check(room.at_hand(captain).is_empty() or room.at_hand(captain)[1] != InteriorSystem.DRINKS, "once is enough")
	captain.global_position = room.to_global(Vector3(-3.4, 0, 3.4))
	game.tomes.place(Vector3(50, 0, 50), game.tomes.spells[0], 0)
	game.fog.enabled = true
	await _ticks(2)
	_check(not game.fog.is_explored(0, Vector3(50, 0, 50)), "nobody knows of the book")
	game.commands.submit(VisitCommand.new(0, captain.entity_id, InteriorSystem.RUMOUR))
	await _ticks(FogSystem.INTERVAL + 2)
	_check(game.fog.is_explored(0, Vector3(50, 0, 50)), "but the stranger does (%s, %s)" % [room.at_hand(captain), game.interiors._secrets(0)])
	_check(not game.interiors.has_stranger(inn), "and leaves")


func test_libraries() -> void:
	await _clear()
	var library := _build(&"shrine", 0, Vector3.ZERO)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(library))
	game.commands.submit(EnterCommand.new(0, captain.entity_id, library.entity_id))
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) != null, 2.0)
	var room := game.interiors.room_at(captain.global_position)
	_check(room.kind == Interior.LIBRARY, "among the books")
	game.economy.account(0).gold = 100.0
	captain.global_position = room.to_global(Vector3(0, 0, -4.3))
	await _ticks(2)
	_check(room.at_hand(captain)[1] == InteriorSystem.READ, "the oldest one lies open")
	var learned := game.characters.of(0).experience
	game.commands.submit(VisitCommand.new(0, captain.entity_id, InteriorSystem.READ))
	await _ticks(2)
	_check(game.characters.of(0).experience >= learned + InteriorSystem.WISDOM and game.economy.account(0).gold < 72.0, "one learns from it, for gold")
	_check(room.at_hand(captain).is_empty() or room.at_hand(captain)[1] != InteriorSystem.READ, "once a day")
	game.economy.account(0).gold = 100.0
	game.digs.place(DigSite.Kind.BARROW, Vector3(50, 0, 50), 3)
	game.fog.enabled = true
	captain.global_position = room.to_global(Vector3(1.9, 0, -5.4))
	await _ticks(2)
	game.commands.submit(VisitCommand.new(0, captain.entity_id, InteriorSystem.RUMOUR))
	await _ticks(FogSystem.INTERVAL + 2)
	_check(game.fog.is_explored(0, Vector3(50, 0, 50)), "the keeper knows of the barrow (%s)" % [room.at_hand(captain)])


func test_rooms_are_saved() -> void:
	await _clear()
	var keep := _build(&"keep", 0, Vector3.ZERO)
	var id := keep.entity_id
	keep.garrison.appoint(1)
	await _navmesh_settled()
	var captain := await _lead(&"soldier", 0, game.interiors.door_of(keep))
	game.commands.submit(EnterCommand.new(0, captain.entity_id, id))
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) != null, 2.0)
	var captain_id := captain.entity_id
	var entities := game.entities.save_state()
	var rooms := game.interiors.save_state()
	await _clear()
	_check(game.interiors.room_of(id) == null, "gone with the keep")
	game.entities.load_state(str_to_var(var_to_str(entities)))
	game.interiors.load_state(str_to_var(var_to_str(rooms)))
	captain = game.entities.get_unit(captain_id)
	_check(game.interiors.room_at(captain.global_position) != null, "back in the hall")
	await _until(func() -> bool: return game.interiors.room_at(captain.global_position) == null, 15.0)
	_check(captain.global_position.distance_to(game.interiors.door_of(game.entities.get_building(id))) < 3.0, "and out of it, since nobody leads them")


func _walk(captain: Unit, to: Vector3) -> void:
	for i in 150:
		var way := (to - captain.global_position) * Vector3(1, 0, 1)
		if way.length() < 0.6:
			return
		game.commands.submit(SteerCommand.new(0, captain.entity_id, way.normalized(), 0.0, true, false))
		await _ticks(1)


func _build(id: StringName, owner_id: int, at: Vector3) -> Building:
	return game._place_finished(id, owner_id, at)


func _lead(type_id: StringName, owner_id: int, at: Vector3) -> Unit:
	var unit := _unit(type_id, owner_id, at)
	await _ticks(2)
	game.commands.submit(LeadCommand.new(owner_id, unit.entity_id, true))
	await _ticks(3)
	return unit


func _unit(type_id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), owner_id, at)
