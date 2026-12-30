extends MatchTest
## Horses that are killed, bolt, are caught and bought again.


func start_match() -> void:
	await super()
	await _clear()


func test_horses_die_one_by_one() -> void:
	var unit := _unit(&"rider", 0, Vector3(0, 0, 6))
	var speed := unit.mover.speed
	var health := unit.health.current
	var killed := [0]
	game.mounts.killed.connect(func(_u: Unit, _i: int) -> void: killed[0] += 1)
	_check(unit.mounts == 3 and unit.is_riding() and unit.fights_mounted(), "all of them ride")
	unit.hurt_mount(Unit.MOUNT_HEALTH - 1.0, false)
	_check(unit.mounts == 3, "wounded")
	unit.hurt_mount(2.0, false)
	_check(unit.mounts == 2 and killed[0] == 1 and unit.health.current == health, "one is dead, and its rider is not")
	_check(unit.mover.speed < speed and unit.mover.speed > speed * Unit.UNHORSED, "the others wait for him")
	_check(unit.squad.is_mounted(1) and not unit.squad.is_mounted(2), "he walks")
	for i in 2:
		unit.hurt_mount(100.0, false)
	_check(unit.mounts == 0 and not unit.is_riding() and unit.health.armor == AttackData.Armor.INFANTRY, "all on foot")
	_check(is_equal_approx(unit.mover.speed, speed * Unit.UNHORSED), "and as slow as others")
	unit.hurt_mount(0.0, false)


func test_bought_horses_can_be_lost() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	var speed := unit.mover.speed
	unit.set_horses(Unit.Horses.RIDDEN)
	_check(unit.mounts == unit.squad.alive and unit.mover.speed > speed * 1.5, "a horse for each")
	while unit.mounts > 0:
		unit.hurt_mount(100.0, false)
	_check(unit.horses == Unit.Horses.NONE and is_equal_approx(unit.mover.speed, speed) and unit.can_sneak(), "just soldiers again")


func test_blows_hit_horse_or_rider() -> void:
	var unit := _unit(&"rider", 1, Vector3(0, 0, 6))
	var blow := AttackData.new()
	blow.damage = 10.0
	var before := unit.health.current
	game.combat.hit(blow, 0, unit.health, 1.0)
	_check(is_equal_approx(before - unit.health.current, 10.0 * (1.0 - Unit.MOUNT_SHARE) * (1.0 - unit.averted(blow.kind))), "the horse takes its share, %.1f" % (before - unit.health.current))
	before = unit.health.current
	unit.squad.struck = 1
	unit.squad.struck_mount = true
	game.combat.hit(blow, 0, unit.health, 1.0)
	_check(unit.health.current == before and not unit.squad.struck_mount, "aimed at the horse")
	unit.squad.struck = 1
	game.combat.hit(blow, 0, unit.health, 1.0)
	_check(unit.health.current < before - 9.0 * (1.0 - unit.averted(blow.kind)), "aimed at the rider")


func test_a_captain_is_thrown_and_gets_another() -> void:
	var unit := _unit(&"rider", 0, Vector3(0, 0, 6))
	await _lead(unit)
	var thrown := [0]
	game.mounts.thrown.connect(func(_u: Unit) -> void: thrown[0] += 1)
	unit.hurt_mount(100.0, true)
	_check(thrown[0] == 1 and unit.mounts == 2 and not unit.is_riding() and unit.riders() == 2, "only the captain is on foot")
	_check(unit.led().is_down() and unit.health.fraction() < 1.0 and unit.squad.alive == 3, "and on the ground, hurt")
	_check(not unit.squad.is_mounted(0) and unit.squad.is_mounted(1) and unit.squad.is_mounted(2), "the others still ride")
	await _ticks(30)
	_check(not unit.led().is_down(), "up again")
	_check(RideCommand.way_for(game, unit) == RideCommand.Way.TAKE, "somebody offers a horse")
	game.commands.submit(RideCommand.new(0, unit.entity_id, true))
	await _ticks(2)
	_check(unit.is_riding() and unit.mounts == 2, "on it")
	unit.hurt_mount(100.0, true)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, false))
	await _ticks(2)
	_check(not unit.leader_afoot and unit.mounts == 1, "nobody in particular walks once they are on their own")


func test_spears_kill_horses_that_run_onto_them() -> void:
	var unit := _unit(&"rider", 0, Vector3(0, 0, 18))
	await _lead(unit)
	var spears := _unit(&"spearman", 1, Vector3(0, 0, -2))
	spears.stance = Unit.Stance.HOLD
	spears.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 100:
		if unit.mounts < 3:
			break
		game.commands.submit(SteerCommand.new(0, unit.entity_id, Vector3.FORWARD, 0.0, true, false))
		await _ticks(1)
	_check(unit.mounts == 2 and unit.leader_afoot, "at a full gallop, %d left" % unit.mounts)


func test_loose_horses_are_caught() -> void:
	var unit := _unit(&"rider", 0, Vector3(0, 0, 6))
	unit.hurt_mount(100.0, false)
	game.mounts.add(&"stag", 1, Vector3(3, 0, 6), Vector3(3, 0, 6))
	await _ticks(30)
	_check(unit.mounts == 2 and game.mounts.loose.size() == 1, "not a stag")
	game.mounts.add(&"horse", 1, Vector3(-3, 0, 6), Vector3(-3, 0, 6))
	await _ticks(30)
	_check(unit.mounts == 3 and game.mounts.loose.size() == 1, "but anybody's horse")
	var walker := _unit(&"soldier", 0, Vector3(20, 0, 6))
	game.mounts.add(&"horse", 1, Vector3(21, 0, 6), Vector3(21, 0, 6))
	await _ticks(30)
	_check(walker.mounts == 0, "those on foot don't on their own")
	game.commands.submit(RideCommand.new(0, walker.entity_id, true))
	await _ticks(2)
	_check(walker.mounts == 1 and walker.horses == Unit.Horses.RIDDEN and not walker.fights_mounted(), "but when told to")


func test_riderless_horses_bolt() -> void:
	seed(5)
	for i in 6:
		_unit(&"rider", 1, Vector3(i * 3 - 9, 0, 6)).health.take_damage(1e6, 0)
	await _ticks(2)
	var count := game.mounts.loose.size()
	_check(count > 4 and count < 18, "most of them, %d of 18" % count)
	var state := bytes_to_var(var_to_bytes(game.mounts.save_state())) as Array
	await _ticks(90)
	_check(game.mounts.loose.all(func(m: MountSystem.Loose) -> bool: return m.position.distance_to(m.goal) < 0.5), "and then stand around")
	game.mounts.load_state(state)
	_check(game.mounts.loose.size() == mini(count * 2, MountSystem.MOST), "saved")


func test_a_stable_replaces_them() -> void:
	game._place_finished(&"stable", 0, Vector3(-9, 0, 4))
	var unit := _unit(&"rider", 0, Vector3(0, 0, 6))
	for i in 2:
		unit.hurt_mount(100.0, false)
	var state := bytes_to_var(var_to_bytes(unit.save_state())) as Dictionary
	game.entities.remove(unit.entity_id)
	await _ticks(2)
	unit = game.entities.restore_unit(state)
	_check(unit.mounts == 1, "still missing after loading")
	var account := game.economy.account(0)
	account.gold = 100.0
	account.food = 100.0
	game.commands.submit(RideCommand.new(0, unit.entity_id, true))
	await _ticks(2)
	_check(unit.mounts == 3 and account.gold < 100.0 - Unit.HORSE_GOLD * 2 + 2.0 and account.gold > 60.0, "only those that are missing, %.0f" % account.gold)


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, game.navigation.closest_point(at))


func _lead(unit: Unit) -> void:
	await _ticks(5)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)


func test_led_horses_stay_led() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.set_horses(Unit.Horses.LED)
	unit.mounts -= 1
	unit.set_sneaking(true)
	game.mounts.add(&"horse", 1, Vector3(3, 0, 6), Vector3(3, 0, 6))
	await _ticks(30)
	_check(unit.mounts == unit.squad.alive and unit.horses == Unit.Horses.LED and unit.sneaking, "they take it along, and stay on foot")


func test_beasts_dont_buy_horses() -> void:
	game._place_finished(&"stable", 0, Vector3(-9, 0, 4))
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.set_curse(Curse.of(Curse.Kind.LYCANTHROPY))
	unit.curse.fever = 1.0
	unit.set_changed(true)
	var gold := game.economy.account(0).gold
	game.commands.submit(RideCommand.new(0, unit.entity_id, true))
	await _ticks(2)
	_check(unit.mounts == 0 and unit.horses == Unit.Horses.NONE and game.economy.account(0).gold >= gold, "no horse would have them")


func test_led_in_person_horses_come_from_the_stable_master() -> void:
	var stable := game._place_finished(&"stable", 0, Vector3(-9, 0, 4))
	await _ticks(Tradesfolk.INTERVAL + 1)
	_check(game.tradesfolk.get_child_count() == 1, "the stable master is at the door")
	var account := game.economy.account(0)
	account.gold = 300.0
	account.food = 300.0
	var behind := _unit(&"soldier", 0, stable.global_position - stable.front() * 7.0)
	await _lead(behind)
	_check(RideCommand.way_for(game, behind) != RideCommand.Way.BUY, "not round the back of the stable")
	game.commands.submit(RideCommand.new(0, behind.entity_id, true))
	await _ticks(2)
	_check(behind.mounts == 0 and account.gold >= 300.0, "nothing bought (%d mounts, %.0f gold)" % [behind.mounts, account.gold])
	game.commands.submit(LeadCommand.new(0, behind.entity_id, false))
	var facing := _unit(&"soldier", 0, Tradesfolk.spot(stable) + stable.front() * 1.0)
	await _lead(facing)
	_check(RideCommand.way_for(game, facing) == RideCommand.Way.BUY, "face to face, they can")
	game.commands.submit(RideCommand.new(0, facing.entity_id, true))
	await _ticks(2)
	_check(facing.mounts > 0 and account.gold < 300.0, "and do")
	_check(RideCommand.is_at_stable(game, behind), "from above the map, orders reach the stable from nearby as before")

