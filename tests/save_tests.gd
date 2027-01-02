extends MatchTest
## Saving and loading. The main check: a loaded match saves to exactly what it was loaded from.


func end_match() -> void:
	MatchSave.pending = {}
	if is_instance_valid(game):
		await super()


func test_everything_survives() -> void:
	game.research.complete(0, game.research.get_technology(&"hardened_mail"))
	var stronghold := game.get_building_data(&"keep")
	game.entities.spawn_building(stronghold, 1, Vector2i(-16, -20), 0).add_work(stronghold.build_time)
	for technology: StringName in [&"thick_walls", &"arrow_galleries"]:
		_newest_keep(1).upgrader.gain(game.research.get_technology(technology))
	_newest_keep(1).refresh_stats()
	_newest_keep(1).upgrader.start(game.research.get_technology(&"broad_axes"))
	var ids := _ids(&"soldier")
	var veteran := game.entities.get_unit(ids[0])
	veteran.squad.learn(5.0 * veteran.data.cost.total())
	veteran.health.take_damage(50.0, 0)
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([ids[1]]), Vector3(10, 0, 10)))
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([ids[1]]), Vector3(-10, 0, 10), true, true))
	var workers := _ids(&"worker")
	game.economy.account(0).gold += 1000
	game.economy.account(0).ore += 500
	game.economy.account(0).wood += 1000
	var cell := game.placement.cells_at(game.get_building_data(&"barracks"), Vector3(12, 0, 22), 0).position
	game.commands.submit(BuildCommand.new(0, PackedInt32Array([workers[0]]), &"barracks", cell))
	var keep: Building = game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == 0)[0]
	keep.upgrader.start(keep.upgrader.next())
	keep.producer.enqueue(game.worker)
	keep.producer.set_rally(Vector3(3, 0, 12))
	await _ticks(90)
	var site := _newest_building()
	var site_id := site.entity_id
	_check(site.data.id == &"barracks", "a building site to save")

	var saved := await _reload()
	_compare(saved, game.save_state(), "match")
	var loaded := game.entities.get_unit(ids[0])
	_check(_newest_keep(1).attacker.attack != null and _newest_keep(1).upgrader.is_working(), "buildings keep their upgrades")
	_check(loaded.squad.alive == 4 and loaded.squad.rank == 2, "squads keep losses and rank")
	_check((loaded.get_node("RankBadge") as Node3D).visible, "and wear their badge")
	_check(is_equal_approx(loaded.health.maximum, 100.0 / 6 * 4 * 1.15 * 1.24), "and what research gave them")
	await _navmesh_settled()
	await _until(func() -> bool: return _all_idle(PackedInt32Array([ids[1]])), 30.0)
	_check(_flat_distance(game.entities.get_unit(ids[1]).global_position, Vector3(-10, 0, 10)) < 2.0, "orders are carried out")
	await _until(func() -> bool: return game.entities.get_building(site_id).is_complete(), 40.0)
	_check(game.entities.get_building(site_id).is_complete(), "building goes on")
	_check(game.entities.spawn_unit(game.worker, 0, Vector3.ZERO).entity_id > site_id, "no id is used twice")


func test_nobody_falls_from_loading() -> void:
	var unit := game.entities.get_unit(_ids(&"soldier")[0])
	var each := unit.squad.toughness()
	for i in 4:
		unit.squad.struck = i
		unit.health.take_damage(each * 0.6, 0)
	unit.squad.struck = -1
	var id := unit.entity_id
	var alive := unit.squad.alive
	var wounds := unit.squad.wounds.duplicate()
	_check(alive == unit.squad.size, "all of them hurt, none of them dead (%d)" % alive)
	await _reload()
	unit = game.entities.get_unit(id)
	_check(unit.squad.alive == alive, "and nobody falls from loading it (%d of %d)" % [unit.squad.alive, alive])
	_check(absf(unit.squad.wounds[1] - wounds[1]) < 0.5 and absf(unit.squad.wounds[5] - wounds[5]) < 0.5, "each with their own wounds (%s, %s)" % [unit.squad.wounds, wounds])


func test_gathering_goes_on() -> void:
	var tree: Vector2i = game.forest.nearest(0, Vector3(0, 0, 22), 60.0)
	var at := game.forest.position_of(tree)
	game.commands.submit(GatherCommand.new(0, _ids(&"worker"), Account.Kind.WOOD, at))
	var wood := game.economy.account(0).wood
	await _until(func() -> bool: return game.economy.account(0).wood > wood, 60.0)
	var trees := game.forest.count()
	wood = game.economy.account(0).wood
	await _reload()
	_check(game.forest.count() == trees and is_equal_approx(game.economy.account(0).wood, wood), "same trees, same wood")
	await _navmesh_settled()
	await _until(func() -> bool: return game.economy.account(0).wood > wood + 20.0, 60.0)
	_check(game.economy.account(0).wood > wood + 20.0, "workers carry on")


func test_fog_and_memories_survive() -> void:
	await super.end_match()
	map = SKIRMISH
	await start_match()
	map = SANDBOX
	game.get_node("AiPlayer").process_mode = PROCESS_MODE_DISABLED
	# See an unfinished tower, leave, and let it be finished; see another and let it be destroyed.
	var tower := game.get_building_data(&"watchtower")
	var kept := game.entities.spawn_building(tower, 1, Vector2i(-14, -2), 0)
	var lost := game.entities.spawn_building(tower, 1, Vector2i(-18, -2), 0)
	kept.add_work(tower.build_time * 0.5)
	lost.add_work(tower.build_time * 0.5)
	var scout := game.entities.spawn_unit(game.rider, 0, kept.global_position + Vector3(0, 0, 6))
	await _ticks(10)
	game.entities.remove(scout.entity_id)
	await _ticks(10)
	kept.add_work(tower.build_time)
	var lost_id := lost.entity_id
	var kept_id := kept.entity_id
	game.entities.remove(lost_id)
	await _ticks(10)
	_check(game.fog._ghosts.has(lost_id), "a stand-in to save")
	var known := game.fog.known_buildings(0).size()
	var seen_as := kept._shown

	var saved := await _reload()
	_compare(saved, game.save_state(), "match")
	kept = game.entities.get_building(kept_id)
	_check(game.fog.known_buildings(0).size() == known and game.fog._ghosts.has(lost_id), "both remembered")
	_check(kept.is_complete() and kept.visible and is_equal_approx(kept._shown, seen_as), "secrets stay secret")
	_check(game.placement.building_id_at(Vector3(-35, 0, -3)) == 0, "nothing stands where the lost one was")
	game.entities.spawn_unit(game.rider, 0, kept.global_position + Vector3(0, 0, 6))
	await _ticks(10)
	_check(game.fog._ghosts.is_empty() and kept._shown == 1.0, "until seen again")


func test_ramparts_and_their_guards_survive() -> void:
	for unit in game.entities.all_units():
		game.entities.remove(unit.entity_id)
	var rampart := game.get_building_data(&"rampart")
	var stairs := game.get_building_data(&"stairs")
	for x in [-4, -2, 0]:
		game.entities.spawn_building(rampart, 0, Vector2i(x, 0), 0).add_work(rampart.build_time)
	game.entities.spawn_building(stairs, 0, Vector2i(-2, 2), 3).add_work(stairs.build_time)
	var gate := game.entities.get_building(game.placement.building_id_at(Vector3(-6, 0, 2)))
	gate.upgrader.gain(game.research.get_technology(&"rampart_gate"))
	gate.refresh_stats()
	var below := game.entities.spawn_unit(game.soldier, 0, Vector3(-6, 0, 2))
	below.global_position.y = game.terrain.ground_height_at(-6, 2)
	var below_id := below.entity_id
	var guard := game.entities.spawn_unit(game.archer, 0, Vector3(2, 3.6, 2))
	var id := guard.entity_id
	await _navmesh_settled()
	_compare(await _reload(), game.save_state(), "match")
	await _navmesh_settled()
	guard = game.entities.get_unit(id)
	_check(game.combat.is_on_wall(guard.global_position) and guard.global_position.y > 2.0, "still up there")
	_check(game.entities.get_unit(below_id).global_position.y < 1.0, "and the one in the gate is still below")
	guard.issue_order(UnitOrder.move(Vector3(-2, 0, 16)))
	await _until(guard.is_idle, 20.0)
	_check(guard.global_position.y < 1.0 and _flat_distance(guard.global_position, Vector3(-2, 0, 16)) < 1.5, "and the stairs lead down")


func test_digs_go_on() -> void:
	var data := game.get_building_data(&"dig_camp")
	var site := game.digs.place(DigSite.Kind.BARROW, Vector3(24, 0, -24), 5)
	# By day the sun would burn the dead between saving and comparing.
	game.time_played += DayNight.DAY_LENGTH * fposmod(23.0 - game.day_night.hour(), 24.0) / 24.0
	game.entities.spawn_building(data, 0, game.placement.cells_at(data, Vector3(16, 0, -24), 0).position, 0).add_work(data.build_time)
	await _ticks(20)
	site.depth = 4
	site.phase = DigSite.Phase.SEALED
	site.sleeper = DigSite.Sleeper.KING
	site.gold = 900.0
	site.weapons.append({name = "Kingsbane", kind = AttackData.Kind.BLADE})
	game.entities.get_unit(_ids(&"soldier")[0]).relic = {name = "Frostbrand", kind = AttackData.Kind.BLADE}
	game.cargo.load_up(game.entities.spawn_unit(game.caravan, 0, Vector3(-20, 0, 20)), {gold = 300.0, ore = 20.0, weapons = [{name = "Old Mercy", kind = AttackData.Kind.BLADE}]})
	game.cargo.armoury(0).append({name = "Longwinter", kind = AttackData.Kind.ARROW})
	game.cargo.armoury(0).append(CargoSystem.get_gear(&"oathwall").item())
	game.entities.get_unit(_ids(&"soldier")[0]).wear(GearData.Slot.ARMOR, CargoSystem.get_gear(&"mail"))
	game.digs.fiend.escape(Vector3.ZERO, 0, 1.0)
	game.commands.submit(DigCommand.new(0, site.camp_id, &"open"))
	await _ticks(5)
	var saved := await _reload()
	_compare(saved, game.save_state(), "match")
	var again := game.digs.sites[0]
	_check(again.awake.size() == 4 and game.entities.get_unit(again.awake[0]).data.id == &"barrow_king", "the dead are still up")
	_check(game.entities.get_building(again.camp_id) != null and game.digs.site_of(game.entities.get_building(again.camp_id)) == again, "the camp knows its barrow")
	_check(game.cargo.laden(0).size() == 1 and game.cargo.armoury(0).size() == 2, "nothing falls off the wagon")
	_check(game.digs.fiend.is_loose and game.digs.fiend.lair != Vector3.INF, "and the vampire its lair")


func test_ai_match_continues() -> void:
	await super.end_match()
	var settings := MatchSettings.new()
	settings.size = 256
	settings.opponents = 2
	settings.difficulty = AiPlayer.Difficulty.HARD
	settings.map_seed = 4
	MatchSettings.current = settings
	map = preload("res://maps/realm.tscn")
	await start_match()
	map = SANDBOX
	await _ticks(30 * 100)
	var saved := await _reload()
	_check(MatchSettings.current != settings and MatchSettings.current.map_seed == 4, "settings come from the file")
	_compare(saved, game.save_state(), "match")
	await _navmesh_settled()
	var size := func() -> int: return game.entities.all_buildings().size() + game.entities.all_units().size()
	var before: int = size.call()
	# That map is a poor one, where they take their time to get going.
	await _until(func() -> bool: return size.call() >= before + 8, 180.0)
	_check(size.call() >= before + 8, "AIs keep growing")


func test_bad_files_are_refused() -> void:
	game.save_name = "test-bad"
	_check(MatchSave.write(game, false) == OK, "written")
	var path := MatchSave.path_for(game, false)
	_check(MatchSave.list().any(func(h: Dictionary) -> bool: return h.path == path), "listed")
	var bytes := FileAccess.get_file_as_bytes(path)
	for damaged: PackedByteArray in [PackedByteArray(), "not a save".to_utf8_buffer(), bytes.slice(0, 20)]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(damaged)
		file.close()
		_check(MatchSave.prepare(path) == "" and MatchSave.pending.is_empty(), "%d bytes refused" % damaged.size())
	DirAccess.remove_absolute(path)
	_check(not game.autosave.is_possible(), "tests don't leave autosaves behind")


## Saves to disk, throws the match away and loads it. Returns what was saved.
func _reload() -> Dictionary:
	game.save_name = "test-%d-%d" % [OS.get_process_id(), get_instance_id()]
	game.fog.update_all() # Loading does so too, and units have moved since the last time.
	var path := MatchSave.path_for(game, false)
	_check(MatchSave.write(game, false) == OK, "saved")
	await super.end_match()
	var scene := MatchSave.prepare(path)
	DirAccess.remove_absolute(path)
	_check(scene != "", "readable")
	var saved := MatchSave.pending.duplicate(true)
	game = (load(scene) as PackedScene).instantiate()
	add_child(game)
	controller = game.get_node("PlayerController")
	return saved


func _compare(a: Variant, b: Variant, where: String) -> void:
	if where.ends_with("camera") or where.contains(".orders."):
		return # Moves by itself; a worker's order follows the tree it is at.
	if a is Dictionary and b is Dictionary:
		_check(a.size() == b.size(), "%s: %d entries became %d" % [where, a.size(), b.size()])
		for key in a:
			_check(b.has(key), "%s lost %s" % [where, key])
			if b.has(key):
				_compare(a[key], b[key], "%s.%s" % [where, key])
	elif a is Array and b is Array:
		_check(a.size() == b.size(), "%s: %d items became %d" % [where, a.size(), b.size()])
		for i in mini(a.size(), b.size()):
			_compare(a[i], b[i], "%s.%d" % [where, i])
	elif a is float and b is float:
		_check(absf(a - b) < 0.001 or a == b, "%s: %s became %s" % [where, a, b])
	elif a is Vector3 and b is Vector3:
		_check(a == b or a.distance_to(b) < 0.01, "%s: %s became %s" % [where, a, b])
	else:
		_check(str(a) == str(b), "%s: %s became %s" % [where, str(a).left(80), str(b).left(80)])


func _newest_keep(player_id: int) -> Building:
	return game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == player_id and b.data.is_base)[-1]
