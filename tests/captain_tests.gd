extends MatchTest
## Leading a squad in person, and sneaking.


func start_match() -> void:
	await super()
	await _clear()


func test_the_captain_walks_where_told() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	await _lead(unit)
	_check(unit.led() != null, "taken over")
	for i in 30:
		_steer(unit, Vector3.LEFT, 0.0, true)
		await _ticks(1)
	_check(unit.global_position.x < -2.5 and absf(unit.global_position.z - 6.0) < 0.5, "walks sideways, %v" % unit.global_position)
	_check(absf(unit.rotation.y) < 0.01, "and still looks ahead")
	var before := unit.global_position
	_steer(unit, Vector3.ZERO, 0.0)
	await _ticks(3)
	_check(unit.global_position.distance_to(before) > 0.05, "slowing down over a moment, not at once")
	await _ticks(6)
	before = unit.global_position
	await _ticks(15)
	_check(unit.global_position.distance_to(before) < 0.05, "stands when told to")
	game.commands.submit(LeadCommand.new(0, unit.entity_id, false))
	await _ticks(2)
	_check(unit.is_idle(), "on its own again")


func test_only_our_own_soldiers() -> void:
	var worker := _unit(&"worker", 0, Vector3.ZERO)
	var ram := _unit(&"ram", 0, Vector3(5, 0, 0))
	var enemy := _unit(&"soldier", 1, Vector3(40, 0, 0))
	for unit: Unit in [worker, ram, enemy]:
		await _lead(unit)
		_check(unit.led() == null, "not %s" % unit.data.display_name)


func test_blows_land_on_who_is_ahead() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.squad.restore(1, 0.0) # Nobody to help.
	await _lead(unit)
	var enemy := _unit(&"ram", 1, Vector3(0, 0, 3.6))
	await _ticks(4)
	_blow(unit, PI)
	await _ticks(10)
	_check(enemy.health.fraction() == 1.0, "not behind one's back")
	await _until(func() -> bool: return unit.attacker.cooldown_left <= 0.0, 3.0)
	_blow(unit, 0.0, 0.0)
	await _ticks(10)
	var light := enemy.health.maximum - enemy.health.current
	await _until(func() -> bool: return unit.attacker.cooldown_left <= 0.0, 3.0)
	_blow(unit, 0.0)
	await _ticks(10)
	var full := enemy.health.maximum - enemy.health.current - light
	_check(light > 0.0 and is_equal_approx(full, light * LedState.STRONGEST / LedState.WEAKEST), "a full swing hits harder, %.1f and %.1f" % [light, full])


func test_arrows_fly_where_aimed_and_run_out() -> void:
	var unit := _unit(&"archer", 0, Vector3(0, 0, 14))
	unit.squad.restore(1, 0.0)
	var enemy := _unit(&"troll", 1, Vector3(0, 0, -6))
	enemy.stance = Unit.Stance.HOLD
	await _lead(unit)
	_blow(unit, 0.6)
	await _ticks(40)
	_check(enemy.health.fraction() == 1.0, "wide of the mark")
	var chest := enemy.global_position + Vector3.UP * 1.0
	var eyes := unit.global_position + Vector3.UP * unit.eye_height()
	var away := Vector2(chest.x - eyes.x, chest.z - eyes.z).length()
	# A little higher, since it falls on the way.
	var time := away / (unit.data.attack.projectile_speed * LedState.SHOT_SPEED)
	var pitch := atan2(chest.y - eyes.y + CombatSystem.GRAVITY * time * time / 2.0, away)
	_blow(unit, 0.0, 1.0, pitch)
	await _ticks(40)
	_check(enemy.health.fraction() < 1.0, "a hit from twice as far as they shoot by themselves")
	_check(unit.arrows == Unit.QUIVER - 2, "two arrows fewer")
	unit.arrows = 0
	var before := enemy.health.current
	_blow(unit, 0.0, 1.0, pitch)
	await _ticks(40)
	_check(enemy.health.current == before, "none left")
	game._place_finished(&"keep", 0, unit.global_position + Vector3(9, 0, 4))
	await _ticks(60)
	_check(unit.arrows > 0, "refilled at a keep")


func test_heads_without_a_helmet() -> void:
	var unit := _unit(&"archer", 0, Vector3(0, 0, 8))
	unit.squad.restore(1, 0.0)
	unit.refresh_stats()
	await _lead(unit)
	for fight: Array in [[&"archer", 1], [&"soldier", 0]]:
		# To the chest, to the head, and to the head with a bow that is hardly drawn.
		var lost: Array[float] = []
		var fallen: Array[int] = []
		for shot: Array in [[0.55, 1.0], [0.88, 1.0], [0.88, 0.05]]:
			var enemy := _unit(fight[0], 1, Vector3.ZERO)
			enemy.stance = Unit.Stance.HOLD
			enemy.process_mode = Node.PROCESS_MODE_DISABLED
			unit.attacker.cooldown_left = 0.0
			unit.global_position = game.navigation.closest_point(Vector3(0, 0, 8))
			await _ticks(2)
			_shoot(unit, enemy, shot[0], shot[1])
			await _ticks(40)
			fallen.append(enemy.squad.size - enemy.squad.alive)
			lost.append(enemy.health.maximum / enemy.squad.alive * enemy.squad.size - enemy.health.current)
			game.entities.remove(enemy.entity_id)
			await _ticks(2)
		print("  %s: %s lost, %s fell" % [fight[0], lost, fallen])
		_check(lost[1] > lost[0] * 1.5 and lost[0] > 0.0, "%s: the head is much worse than the chest" % fight[0])
		_check(fallen[2] == fight[1], "%s: a weak shot to the head kills only without a helmet" % fight[0])


## Aims that far up on [param enemy], as a share of their size.
func _shoot(unit: Unit, enemy: Unit, share: float, power := 1.0) -> void:
	var mark := enemy.global_position + Vector3.UP * enemy.eye_height() / 0.9 * share
	var eyes := unit.global_position + Vector3.UP * unit.eye_height()
	var away := Vector2(mark.x - eyes.x, mark.z - eyes.z).length()
	var speed := unit.data.attack.projectile_speed * LedState.SHOT_SPEED * lerpf(LedState.BARELY_DRAWN, 1.0, power)
	var rise := mark.y - eyes.y
	var g := CombatSystem.GRAVITY
	# The flatter of the two angles that reach it.
	var under := speed ** 4 - g * (g * away * away + 2.0 * rise * speed * speed)
	_blow(unit, 0.0, power, atan((speed * speed - sqrt(maxf(under, 0.0))) / (g * away)))


func test_everyone_has_a_name_and_a_rank() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.squad.restore(6, Squad.THRESHOLDS[3] + 1.0)
	var roster: Roster = game.find_child("Roster", true, false)
	_check(not roster.visible, "nobody chosen")
	controller.selection.replace([unit.selectable])
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not roster.visible, "from above nobody has a name")
	Settings.alone = 0
	controller.captain.take_over(unit)
	await _ticks(3)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(roster.visible and unit.squad.names.size() == 6, "all six are listed")
	_check(unit.squad.rank_of(0) == unit.squad.rank and unit.squad.rank_of(1) <= unit.squad.rank, "nobody outranks their leader")
	var names := unit.squad.names.duplicate()
	unit.squad.restore(4, unit.squad.experience)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(roster._lines.filter(func(l: Label) -> bool: return l.visible).size() == 4, "the fallen are gone")
	_check(names[0] in roster._lines[0].text, "and the leader is still there")
	var state: Dictionary = bytes_to_var(var_to_bytes(unit.save_state()))
	var other := _unit(&"soldier", 0, Vector3(9, 0, 6))
	other.load_state(state)
	_check(other.squad.names == names, "the same names after loading")
	_check(roster.visible and not game.find_child("Map", true, false).visible, "in person the list stays, and the map goes")
	controller.captain.let_go()
	await _ticks(3)
	await get_tree().process_frame
	await get_tree().process_frame
	var mark: Node3D = game.find_children("*", "CaptainMark", true, false)[0]
	_check(not roster.visible and mark.visible and mark.global_position.distance_to(unit.global_position) < 1.0, "from above they wear a mark")
	controller.selection.replace([])
	controller.lead()
	_check(controller.captain.unit() == unit, "and one goes back to them")
	controller.captain.let_go()
	Settings.alone = 1


func test_shields_stop_blows_from_the_front() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 0))
	enemy.stance = Unit.Stance.HOLD
	unit.stance = Unit.Stance.HOLD
	await _lead(unit)
	var harm := func() -> float:
		var before := unit.health.current
		game.combat.hit(enemy.data.attack, enemy.entity_id, unit.health, 1.0)
		var done := before - unit.health.current
		unit.health.heal(100.0)
		return done
	var plain: float = harm.call()
	_steer(unit, Vector3.ZERO, 0.0, false, true)
	await _ticks(2)
	_check(harm.call() == 0.0, "parried, just in time")
	await _ticks(15)
	var warded: float = harm.call()
	_check(warded > 0.0 and warded < plain * 0.3, "most of it stopped, %.1f of %.1f" % [warded, plain])
	_steer(unit, Vector3.ZERO, PI, false, true)
	await _ticks(2)
	_check(is_equal_approx(harm.call(), plain), "but nothing from behind")


func test_the_others_help() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	var enemy := _unit(&"ram", 1, Vector3(0, 0, 3.8))
	await _lead(unit)
	await _ticks(60)
	_check(enemy.health.fraction() < 1.0, "without a word")


func test_calls_reach_those_nearby() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 10))
	var near := _unit(&"archer", 0, Vector3(6, 0, 12))
	var worker := _unit(&"worker", 0, Vector3(-4, 0, 12))
	await _lead(unit)
	_call(unit, CallCommand.Call.FOLLOW)
	await _ticks(2)
	_check(near.order != null and near.order.state == &"Follow" and worker.order == null, "soldiers follow, workers don't")
	for i in 120:
		_steer(unit, Vector3.LEFT, 0.0, true)
		await _ticks(1)
	_steer(unit, Vector3.ZERO, 0.0)
	await _ticks(60)
	_check(near.global_position.distance_to(unit.global_position) < 8.0, "it came along, %.1f" % near.global_position.distance_to(unit.global_position))
	_call(unit, CallCommand.Call.CHARGE)
	await _ticks(2)
	_check(near.order != null and near.order.state == &"AttackMove" and near.order.position.z < 0.0, "ahead")
	_call(unit, CallCommand.Call.HOLD)
	await _ticks(2)
	_check(near.is_idle(), "and stops")


func test_sneaking_past_a_guard() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 13))
	var guard := _unit(&"soldier", 1, Vector3(0, 0, 0))
	guard.stance = Unit.Stance.HOLD
	unit.stance = Unit.Stance.HOLD
	await _ticks(20)
	var sees := func() -> bool: return game.fog.can_see_unit(1, unit)
	_check(sees.call(), "in plain sight")
	var speed := unit.mover.speed
	game.commands.submit(SneakCommand.new(0, PackedInt32Array([unit.entity_id]), true))
	await _ticks(10)
	_check(unit.sneaking and not sees.call() and unit.mover.speed < speed, "gone, and slower")
	_check(game.combat.find_target(1, guard.global_position, 20.0) == null, "nobody to shoot at")
	_check(is_equal_approx(unit.take_surprise(guard.health), Unit.AMBUSH) and not unit.sneaking, "the first blow is a surprise, and the last")
	unit.set_sneaking(true)
	unit.global_position = guard.global_position + Vector3(0, 0, 5)
	guard.rotation.y = 0.0
	await _ticks(10)
	_check(not sees.call(), "behind his back")
	guard.rotation.y = PI
	await _ticks(10)
	_check(sees.call(), "too close")
	_check(is_equal_approx(unit.take_surprise(guard.health), 1.0), "no surprise then")


func test_sneaking_ends_with_a_wound_and_is_saved() -> void:
	var unit := _unit(&"archer", 0, Vector3(0, 0, 10))
	unit.arrows = 7
	unit.set_sneaking(true)
	var state := unit.save_state()
	game.entities.remove(unit.entity_id)
	await _ticks(2)
	unit = game.entities.restore_unit(state)
	_check(unit.sneaking and unit.arrows == 7, "as before")
	unit.health.take_damage(1.0, 0)
	_check(not unit.sneaking, "not any more")


func test_captains_are_let_go_when_saved() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	await _lead(unit)
	var state := unit.save_state()
	game.entities.remove(unit.entity_id)
	await _ticks(2)
	unit = game.entities.restore_unit(state)
	unit.resume_orders(state)
	_check(unit.is_idle(), "nobody is in there")


func test_who_falls_chooses_the_next() -> void:
	var first := _unit(&"soldier", 0, Vector3(0, 0, 6))
	var second := _unit(&"archer", 0, Vector3(8, 0, 6))
	_unit(&"worker", 0, Vector3(2, 0, 6))
	first.squad.restore(1, 0.0)
	controller.captain.take_over(first)
	await _ticks(5)
	_check(first.led() != null and controller.captain.unit() == first, "in the first one's boots")
	first.health.take_damage(9999.0, 0)
	await _ticks(5)
	_check(controller.captain.mode == Captain.Mode.FALLEN and controller.captain.heirs == ([second] as Array[Unit]), "the other soldier is next")
	controller.captain.take_over(second)
	await _ticks(5)
	_check(second.led() != null, "on we go")
	controller.captain.let_go()
	await _ticks(3)
	_check(second.is_idle() and not controller.captain.is_active(), "back above the map")
	_check(controller.selection.items() == ([second.selectable] as Array[Selectable]), "with them selected")


func test_the_other_weapon() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 8))
	unit.squad.restore(1, 0.0)
	var enemy := _unit(&"troll", 1, Vector3(0, 0, -1))
	enemy.stance = Unit.Stance.HOLD
	await _lead(unit)
	_blow(unit, 0.0)
	await _ticks(20)
	_check(enemy.health.fraction() == 1.0, "too far away for a sword")
	game.commands.submit(SwapCommand.new(0, unit.entity_id))
	await _ticks(40)
	_check(unit.led().weapon() == &"bow", "a bow in hand")
	_blow(unit, 0.0, 1.0, 0.03)
	await _ticks(25)
	_check(enemy.health.fraction() < 1.0 and unit.arrows == Unit.QUIVER - 1, "an arrow hits")
	unit.relic = {name = "Kingsbane", kind = AttackData.Kind.BLADE}
	unit.refresh_stats()
	var with_bow := unit.led()._skill_with(unit.led().attack_in_hand())
	game.commands.submit(SwapCommand.new(0, unit.entity_id))
	await _ticks(2)
	_check(unit.led().weapon() == &"sword", "and the sword again")
	_check(unit.led()._skill_with(unit.led().attack_in_hand()) > with_bow * 1.1, "only the sword has a name")
	var archer := _unit(&"archer", 0, Vector3(9, 0, 8))
	_check(archer.data.second_weapon() == &"sword" and archer.data.second_attack().projectile_speed == 0.0, "archers draw a blade")


func test_horses_gather_speed_and_run_people_over() -> void:
	var rider := _unit(&"rider", 0, Vector3(0, 0, 14))
	var enemy := _unit(&"archer", 1, Vector3(0, 0, 2))
	enemy.stance = Unit.Stance.HOLD
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	await _lead(rider)
	_check(rider.led() != null, "riders can be led")
	_steer(rider, Vector3.FORWARD, 0.0, true)
	await _ticks(6)
	var slow := rider.led().gallop()
	await _ticks(30)
	_check(slow < 0.3 and rider.led().gallop() > 0.7, "they need a run-up, %.2f then %.2f" % [slow, rider.led().gallop()])
	await _until(func() -> bool: return rider.global_position.z < 0.0, 3.0)
	_check(not is_instance_valid(enemy) or enemy.health.fraction() < 1.0, "right through them")
	var spears := _unit(&"spearman", 1, rider.global_position + Vector3(0, 0, -9))
	spears.stance = Unit.Stance.HOLD
	spears.process_mode = Node.PROCESS_MODE_DISABLED
	await _until(func() -> bool: return rider.led().gallop() < 0.1, 3.0)
	_check(rider.led().gallop() < 0.2, "but not through spears, %.2f" % rider.led().gallop())


func test_cavalry_comes_from_the_stable() -> void:
	for data in game.buildings:
		var trained := data.trains.duplicate()
		for tier in data.upgrades:
			trained.append_array(tier.trains)
		_check(trained.any(func(u: UnitData) -> bool: return u.is_cavalry()) == data.sells_horses, "%s: only a stable" % data.id)
	var stable := game._place_finished(&"stable", 0, Vector3(12, 0, 6))
	_check(game.rider in stable.trainable(), "riders")
	for account: Account.Kind in [Account.Kind.GOLD, Account.Kind.ORE]:
		game.economy.account(0).add(account, 1000.0)
	var tree := game.research.tree(&"stable", 0)
	_check(tree.size() == 3, "three upgrades")
	for technology in tree:
		_check(game.research.status(stable, technology) == ResearchSystem.Status.AVAILABLE, "%s at once" % technology.display_name)


func test_buying_horses() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 8))
	var id := unit.entity_id
	var account := game.economy.account(0)
	for kind: Account.Kind in [Account.Kind.GOLD, Account.Kind.FOOD]:
		account.add(kind, 1000.0 - account.stock(kind))
	var speed := unit.mover.speed
	var ride := func(rides: bool) -> void: game.commands.submit(RideCommand.new(0, id, rides))
	ride.call(true)
	await _ticks(2)
	_check(unit.horses == Unit.Horses.NONE and account.gold >= 1000.0, "nobody sells any out here, %d and %.1f" % [unit.horses, account.gold])
	game._place_finished(&"keep", 0, unit.global_position + Vector3(9, 0, 4))
	await _ticks(2)
	ride.call(true)
	await _ticks(2)
	_check(unit.horses == Unit.Horses.NONE, "nor at a keep")
	game._place_finished(&"stable", 0, unit.global_position + Vector3(-9, 0, 4))
	await _ticks(2)
	account.gold = 1000.0
	ride.call(true)
	await _ticks(2)
	_check(unit.horses == Unit.Horses.RIDDEN and account.gold < 1000.0 - Unit.HORSE_GOLD * 5, "at a stable they do")
	_check(unit.mover.speed > speed * 1.5 and unit.health.armor == AttackData.Armor.CAVALRY and not unit.can_sneak(), "faster, and easy prey for spears")
	var state := unit.save_state()
	game.entities.remove(unit.entity_id)
	await _ticks(2)
	unit = game.entities.restore_unit(bytes_to_var(var_to_bytes(state)))
	_check(unit.horses == Unit.Horses.RIDDEN and is_equal_approx(unit.save_state().health, state.health), "still there after loading")
	ride.call(false)
	await _ticks(2)
	_check(is_equal_approx(unit.mover.speed, speed) and unit.can_sneak(), "on foot again")
	var gold := account.gold
	ride.call(true)
	await _ticks(2)
	_check(unit.horses == Unit.Horses.RIDDEN and account.gold >= gold, "and back up for nothing")


func test_aiming_a_catapult() -> void:
	var crew := _unit(&"soldier", 0, Vector3(0, 0, 14))
	var engine := _unit(&"catapult", 0, Vector3(2, 0, 11))
	var enemy := _unit(&"troll", 1, Vector3(2, 0, -16))
	enemy.stance = Unit.Stance.HOLD
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	controller.captain.take_over(crew)
	await _ticks(5)
	_check("Catapult" in controller.captain.at_hand()[0], "it is at hand")
	controller.captain.at_hand()[1].call()
	await _ticks(5)
	_check(engine.led() != null and controller.captain.engine() == engine and crew.order.state == &"Follow", "they are its crew")
	# Tries where a stone would land, like the ring does.
	var best := 0.0
	var miss := INF
	var from := engine.led().muzzle()
	for i in 60:
		var pitch := -0.4 + i * 0.015
		var velocity := engine.led().velocity_of(0.0, pitch, 1.0)
		var time := (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * CombatSystem.GRAVITY * (from.y - enemy.global_position.y - 0.5))) / CombatSystem.GRAVITY
		var off := absf(from.z + velocity.z * time - enemy.global_position.z)
		if off < miss:
			miss = off
			best = pitch
	controller.captain.yaw = 0.0
	_blow(engine, 0.0, 1.0, best)
	await _until(func() -> bool: return enemy.health.fraction() < 1.0, 4.0)
	_check(enemy.health.fraction() < 1.0, "a stone on their heads, from further than it shoots by itself")
	_check(engine.attacker.cooldown_left > 0.0, "it has to be loaded again")
	var z := engine.global_position.z
	Input.action_press(&"cam_down")
	await _ticks(30)
	Input.action_release(&"cam_down")
	_check(engine.global_position.z > z + 1.0, "pushed back")
	controller.captain.at_hand()[1].call()
	await _ticks(6)
	_check(crew.led() != null and engine.led() == null and controller.captain.steered() == crew, "on their own feet again")
	controller.captain._man(engine.entity_id)
	await _ticks(3)
	_check(engine.led() != null, "back at it")
	engine.health.take_damage(9999.0, 0)
	await _ticks(15)
	_check(controller.captain.mode == Captain.Mode.LEADING and crew.led() != null, "it breaks, and its crew goes on")
	controller.captain.let_go()


func test_rams_break_what_is_ahead() -> void:
	var crew := _unit(&"soldier", 0, Vector3(0, 0, 14))
	var engine := _unit(&"ram", 0, Vector3(2, 0, 12))
	var tower := game._place_finished(&"watchtower", 1, Vector3(2, 0, 4))
	await _ticks(3)
	await _lead(crew)
	engine.global_position = game.navigation.closest_point(Vector3(tower.global_position.x, 0, tower.footprint.end.y + 1.5))
	crew.global_position = engine.global_position + Vector3(0, 0, 3)
	game.commands.submit(ManCommand.new(0, crew.entity_id, engine.entity_id))
	await _ticks(3)
	_check(engine.led() != null, "manned")
	_steer(engine, Vector3.ZERO, 0.0)
	await _ticks(2)
	engine.rotation.y = 0.0
	engine.led()._heading = 0.0
	_blow(engine, 0.0)
	await _ticks(2)
	_check(tower.health.fraction() < 1.0, "a dent")


func test_aiming_from_a_tower() -> void:
	var crew := _unit(&"soldier", 0, Vector3(0, 0, 14))
	var tower := game._place_finished(&"watchtower", 0, Vector3(4, 0, 14))
	crew.squad.restore(1, 0.0) # The others would go and fight.
	await _ticks(3)
	await _lead(crew)
	crew.global_position = game.navigation.closest_point(tower.global_position + Vector3(-tower.footprint.size.x / 2 - 1.0, 0, 0))
	game.commands.submit(ManCommand.new(0, crew.entity_id, tower.entity_id))
	await _ticks(3)
	_check(crew.led().post() == tower, "up there")
	var enemy := _unit(&"troll", 1, tower.global_position + Vector3(0, 0, -9))
	enemy.stance = Unit.Stance.HOLD
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(40)
	_check(enemy.health.fraction() == 1.0, "it waits for its captain")
	var from := crew.led().muzzle()
	var mark := enemy.global_position + Vector3.UP * 1.3
	var way := mark - from
	_blow(crew, atan2(-way.x, -way.z), 1.0, atan2(way.y + 0.4, Vector2(way.x, way.z).length()))
	await _ticks(25)
	_check(enemy.health.fraction() < 1.0, "a hit")
	game.commands.submit(ManCommand.new(0, crew.entity_id, 0))
	var before := enemy.health.current
	await _ticks(60)
	_check(enemy.health.current < before, "and shoots by itself without him")


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, game.navigation.closest_point(at))


func _lead(unit: Unit) -> void:
	await _ticks(5)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)


func _steer(unit: Unit, direction: Vector3, yaw: float, runs := false, guards := false) -> void:
	game.commands.submit(SteerCommand.new(0, unit.entity_id, direction, yaw, runs, guards))


func _blow(unit: Unit, yaw: float, power := 1.0, pitch := 0.0) -> void:
	game.commands.submit(BlowCommand.new(0, unit.entity_id, yaw, pitch, power))


func _call(unit: Unit, what: CallCommand.Call) -> void:
	game.commands.submit(CallCommand.new(0, unit.entity_id, what))
