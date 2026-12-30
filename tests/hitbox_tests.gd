extends MatchTest
## What blades and arrows touch, going on alone, and what is in a captain's hands.

var _parts: Array[HurtBoxes.Part] = []
var _harmed: Array[Unit] = []


func start_match() -> void:
	await super()
	await _clear()
	_parts.clear()
	_harmed.clear()
	game.combat.contact.connect(func(_u: Unit, _at: Vector3, part: HurtBoxes.Part) -> void: _parts.append(part))
	game.combat.harmed.connect(func(by: Unit, target: Health, _felled: int) -> void:
		if by and by.owner_id == 0:
			_harmed.append(target.entity as Unit))


func _unit(id: StringName, owner_id: int, at: Vector3, alive := 0) -> Unit:
	var unit := game.entities.spawn_unit(game.get_unit_data(id), owner_id, game.navigation.closest_point(at))
	unit.stance = Unit.Stance.HOLD
	if alive:
		unit.squad.restore(alive, 0.0)
		unit.refresh_stats()
	return unit


## A lone captain at the origin, who looks to -z, and nobody else moves.
func _captain(id := &"soldier") -> Unit:
	var unit := _unit(id, 0, Vector3.ZERO, 1)
	await _ticks(4)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)
	return unit


## One enemy soldier, [param at] seen from the captain, who stands still.
func _dummy(unit: Unit, at: Vector3, id := &"archer") -> Unit:
	var enemy := _unit(id, 1, unit.global_position + at, 1)
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	enemy.global_position = unit.global_position + at - enemy.squad.place_of(0)
	return enemy


func _blow(unit: Unit, pitch := 0.0, power := 1.0, left := false) -> void:
	unit.attacker.cooldown_left = 0.0
	game.commands.submit(BlowCommand.new(0, unit.entity_id, 0.0, pitch, power, left))
	await _ticks(14)


func _take(id: StringName, left := false, which := 0) -> void:
	if id in Arms.ALL.map(func(a: ArmData) -> StringName: return a.id):
		game.characters.of(0).pack.append(id)
	game.commands.submit(HoldCommand.new(0, which, left, id))
	await _ticks(2)


func test_a_blade_has_to_touch_them() -> void:
	var unit := await _captain()
	var far := _dummy(unit, Vector3(0, 0, -4.0))
	await _ticks(4)
	await _blow(unit)
	_check(_harmed.is_empty(), "too far away")
	far.global_position.z += 2.6
	await _ticks(4)
	await _blow(unit)
	_check(_harmed == ([far] as Array[Unit]), "within reach")
	far.global_position.x += 1.4
	far.global_position.z += 0.8
	await _ticks(4)
	await _blow(unit)
	_check(_harmed.size() == 1, "beside oneself")
	unit.global_position = game.navigation.closest_point(far.squad.stands_at(0) + Vector3(0, 0, 1.4))
	await _ticks(4)
	await _blow(unit, 1.2)
	_check(_harmed.size() == 1, "nobody up there")


func test_where_it_lands_matters() -> void:
	var unit := await _captain()
	var lost: Dictionary[HurtBoxes.Part, float] = {}
	for aim: float in [0.16, 0.0, -0.5]:
		var enemy := _dummy(unit, Vector3(0, 0, -1.3))
		await _ticks(4)
		_parts.clear()
		await _blow(unit, aim, 0.2)
		_check(_parts.size() == 1, "one hit at %.1f" % aim)
		if _parts:
			lost[_parts[0]] = enemy.health.maximum - enemy.health.current
		game.entities.remove(enemy.entity_id)
		await _ticks(2)
	print("  %s" % [lost])
	_check(lost.size() == 3, "head, body and legs")
	if lost.size() == 3:
		_check(lost[HurtBoxes.Part.HEAD] > lost[HurtBoxes.Part.BODY] * 1.4 and lost[HurtBoxes.Part.LEGS] < lost[HurtBoxes.Part.BODY], "the head is worst")


func test_two_hands_cut_through_several() -> void:
	var unit := await _captain()
	var row: Array[Unit] = []
	for x: float in [-0.7, 0.0, 0.7]:
		row.append(_dummy(unit, Vector3(x, 0, -1.3)))
	await _ticks(4)
	await _blow(unit)
	_check(_harmed.size() == 1, "a sword stops in the first, %d" % _harmed.size())
	_harmed.clear()
	await _take(&"greatsword")
	_check(unit.led().weapon() == &"greatsword" and unit.led().off_hand() == Arms.NOTHING, "both hands full")
	await _blow(unit)
	_check(_harmed.size() == 3, "a greatsword goes through all, %d" % _harmed.size())


func test_a_weapon_in_each_hand() -> void:
	var unit := await _captain()
	_check(unit.led().off_hand() == Arms.SHIELD, "a soldier brings a shield")
	await _take(&"dagger", true)
	_check(unit.led().strikes_left() and unit.led().weapon() == &"sword", "sword and dagger")
	game.commands.submit(SteerCommand.new(0, unit.entity_id, Vector3.ZERO, 0.0, false, true))
	await _ticks(2)
	_check(not unit.led().is_guarding(), "nothing left to block with")
	var enemy := _dummy(unit, Vector3(0, 0, -1.1), &"soldier")
	await _ticks(4)
	await _blow(unit, 0.0, 0.2, true)
	var left := enemy.health.maximum - enemy.health.current
	_check(left > 0.0 and unit.led().ready_in(true) < 0.6, "a quick stab from the left")
	await _blow(unit, 0.0, 0.2)
	_check(enemy.health.maximum - enemy.health.current > left * 2.3, "and the sword hits harder")
	await _take(&"greatsword", true)
	_check(unit.led().off_hand() == &"dagger", "that doesn't fit into one hand")
	await _take(&"torch", true, 1)
	game.commands.submit(SwapCommand.new(0, unit.entity_id))
	await _ticks(2)
	_check(unit.led().weapon() == &"bow" and unit.led().off_hand() == Arms.NOTHING, "a bow takes both")
	await _take(&"axe", false, 1)
	_check(unit.led().weapon() == &"axe" and unit.led().has_light(), "axe and torch in the second set")
	var state: Dictionary = bytes_to_var(var_to_bytes(game.characters.save_state()))
	game.characters.hold(0, 1, true, Arms.NOTHING)
	game.characters.load_state(state)
	_check(game.characters.held(0, 1, true) == &"torch" and &"axe" in game.characters.of(0).pack, "saved")


func test_a_smith_makes_them() -> void:
	for kind: Account.Kind in [Account.Kind.GOLD, Account.Kind.ORE, Account.Kind.WOOD]:
		game.economy.account(0).add(kind, 1000.0)
	game.commands.submit(BuyArmCommand.new(0, &"sword"))
	await _ticks(2)
	_check(&"sword" not in game.characters.of(0).pack, "not without a smithy")
	var smithy := game._place_finished(&"smithy", 0, Vector3(12, 0, 6))
	await _ticks(2)
	var gold := game.economy.account(0).gold
	game.commands.submit(BuyArmCommand.new(0, &"sword"))
	game.commands.submit(BuyArmCommand.new(0, &"greatsword"))
	await _ticks(2)
	_check(&"sword" in game.characters.of(0).pack and game.economy.account(0).gold < gold, "a sword")
	_check((&"greatsword" in game.characters.of(0).pack) == (game.cargo.smithing(0) >= 2), "the large ones take a better one, %d" % smithy.upgrader.tier)


func test_a_captain_goes_on_alone() -> void:
	var unit := _unit(&"soldier", 0, Vector3.ZERO)
	var id := unit.entity_id
	var people := game.economy.population(0)
	await _ticks(4)
	unit.squad.introduce(null)
	var names := unit.squad.names.duplicate()
	unit.health.take_damage(unit.health.maximum * 0.1, 0)
	var health := unit.health.current
	var toughness := unit.squad.toughness()
	game.commands.submit(LeadCommand.new(0, id, true, true))
	await _ticks(3)
	var others := game.parties.comrades_of(unit)
	_check(others != null and unit.squad.alive == 1 and others.squad.alive == 5, "one and five")
	if others == null:
		return
	_check(unit.squad.names[0] == names[0] and others.squad.names.slice(0, 5) == names.slice(1), "each with their own name")
	_check(is_equal_approx(unit.health.maximum, toughness * Unit.LONE_HOLDS), "tougher than one of six")
	_check(game.economy.population(0) == people, "no more mouths than before")
	_check(unit.squad.company() == null and others.led() == null, "nobody trails along")
	for i in 90:
		game.commands.submit(SteerCommand.new(0, id, Vector3.FORWARD, 0.0, true))
		await _ticks(1)
	_check(others.global_position.distance_to(unit.global_position) > 9.0, "they stay")
	game.commands.submit(CallCommand.new(0, id, CallCommand.Call.FOLLOW))
	await _ticks(2)
	_check(others.order != null and others.order.target_id == id, "until they are called")
	others.clear_orders()
	var state: Dictionary = bytes_to_var(var_to_bytes(unit.save_state()))
	_check(state.maximum < toughness * 1.01 and state.alone == [true, others.entity_id], "saved as one of them")
	game.commands.submit(LeadCommand.new(0, id, false))
	await _until(func() -> bool: return not unit.on_their_own, 12.0)
	_check(game.entities.get_unit(id) == unit and unit.squad.alive == 6 and not is_instance_valid(others), "one squad again")
	_check(absf(unit.health.current - health) < toughness * 0.4, "as hurt as before, %.0f and %.0f" % [health, unit.health.current])
	_check(unit.squad.names[0] == names[0] and unit.squad.names.size() == 6, "all of them")
	_check(game.economy.population(0) == people, "still as many")


func test_alone_on_horseback() -> void:
	var rider := _unit(&"rider", 0, Vector3.ZERO)
	await _ticks(4)
	game.commands.submit(LeadCommand.new(0, rider.entity_id, true, true))
	await _ticks(3)
	var others := game.parties.comrades_of(rider)
	_check(rider.is_riding() and rider.mounts == 1 and others.mounts == 2, "each keeps their horse")
	game.commands.submit(LeadCommand.new(0, rider.entity_id, false))
	await _until(func() -> bool: return not rider.on_their_own, 8.0)
	_check(rider.mounts == 3 and rider.squad.alive == 3, "three riders again")


func test_when_the_lone_captain_falls() -> void:
	var unit := _unit(&"soldier", 0, Vector3.ZERO)
	await _ticks(4)
	Settings.alone = 1
	controller.captain.take_over(unit)
	await _ticks(4)
	var others := game.parties.comrades_of(unit)
	unit.health.take_damage(1e6, 0)
	await _ticks(4)
	_check(controller.captain.mode == Captain.Mode.FALLEN and others in controller.captain.heirs, "one of the others can go on")
	controller.captain.take_over(others)
	await _ticks(4)
	_check(others.led() != null and others.squad.alive == 1, "alone as well")
	controller.captain.let_go()


func test_sidestepping_a_blow() -> void:
	var results: Array[float] = []
	for steps: bool in [false, true]:
		var unit := await _captain()
		var enemy := _unit(&"soldier", 1, unit.global_position + Vector3(0, 0, -2.4), 1)
		var full := unit.health.current + unit.vigour * 1000.0
		await _until(func() -> bool: return enemy.attacker.is_raising(), 5.0)
		while enemy.attacker.is_raising():
			game.commands.submit(SteerCommand.new(0, unit.entity_id, Vector3(0.8, 0, 0.6) if steps else Vector3.ZERO, 0.0, true))
			await _ticks(1)
		await _ticks(1)
		results.append(full - unit.health.current - unit.vigour * 1000.0)
		game.entities.remove(unit.entity_id)
		game.entities.remove(enemy.entity_id)
		await _ticks(3)
	_check(results[0] > 0.0 and results[1] == 0.0, "the blade meets who stands still, and misses who steps aside, %s" % [results])
