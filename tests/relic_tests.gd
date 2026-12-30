extends FightTest
## Great weapons with a name, and one spell from both hands.


func _great(id: StringName) -> Dictionary:
	return Relics.get_item(id).item()


func _bearer(id: StringName) -> Unit:
	var unit := await _captain()
	game.digs.arm(unit, _great(id))
	await _ticks(4)
	return unit


func test_a_great_weapon_goes_into_both_hands() -> void:
	var unit := await _captain()
	var enemy := _dummy(unit, Vector3(0, 0, -1.2), &"troll")
	await _ticks(4)
	await _take(&"greatsword")
	var before := enemy.health.current
	await _blow(unit)
	var plain := before - enemy.health.current
	await _take(Arms.OWN)
	game.digs.arm(unit, _great(&"winterbite"))
	_check(unit.led().weapon() == &"winterbite" and unit.led().off_hand() == Arms.NOTHING, "in both hands")
	_check(unit.led().attack_in_hand() == Arms.find(&"winterbite").attack, "and that is what strikes")
	before = enemy.health.current
	await _blow(unit)
	var named := before - enemy.health.current
	print("  %.1f %.1f" % [plain, named])
	_check(plain > 0.0 and is_equal_approx(named / plain, 1.0 + Relics.get_item(&"winterbite").damage()), "it hits as much harder as any with a name")
	_check(enemy.hex != null and enemy.hex.id == &"frostbite", "and bites")
	await _take(&"greatsword")
	before = enemy.health.current
	await _blow(unit)
	_check(absf(before - enemy.health.current - plain) < 0.5, "on one's back it is no help")
	game.commands.submit(SwapCommand.new(0, unit.entity_id))
	await _ticks(2)
	_check(unit.led().weapon() == &"bow", "the other set is what it was")


func test_each_has_a_power() -> void:
	var unit := await _bearer(&"hearthcleaver")
	var enemy := _dummy(unit, Vector3(0, 0, -1.2), &"troll")
	await _ticks(4)
	unit.health.take_damage(unit.health.maximum * 0.5, 0)
	var health := unit.health.current
	await _blow(unit)
	_check(unit.health.current > health, "one heals")
	unit.relic = _great(&"hillbreaker")
	unit.refresh_stats()
	enemy.attacker.cooldown_left = 0.0
	await _blow(unit)
	_check(enemy.attacker.cooldown_left > 0.8, "one knocks them senseless, %.1f" % enemy.attacker.cooldown_left)
	unit.relic = _great(&"barrowlight")
	unit.refresh_stats()
	_check(unit.led().has_light(), "one shines")
	await _blow(unit)
	_check(enemy.hex and enemy.hex.id == &"cinders", "and burns")
	var seen := {}
	for arm in Arms.named():
		_check(not seen.has(arm.display_name) and arm.hands == ArmData.Hands.BOTH and arm.cost == null, "%s is one of a kind" % arm.id)
		_check(ResourceLoader.exists("res://art/models/hands/%s.res" % Arms.model_of(arm.id)), "and can be seen")
		seen[arm.display_name] = true
		_check(Relics.get_item(arm.id) != null and Relics.get_item(arm.id).arm == arm.id and Relics.get_item(arm.id).display_name == arm.display_name, "and to be found")
	for id in Hex.ALL:
		_check(Hex.find(id) != null and Hex.find(id).id == id, "%s survives saving" % id)


func test_they_are_found_once() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var names := {}
	for i in Arms.named().size():
		var found := game.digs.find_heirloom(AttackData.Kind.BLADE, random)
		_check(not names.has(found.name), "never twice")
		names[found.name] = true
		game.cargo.armoury(i % 2).append(found)
	_check(game.digs.find_heirloom(AttackData.Kind.BLADE, random).is_empty(), "until there are no more")
	_check(game.digs.find_heirloom(AttackData.Kind.ARROW, random).kind == AttackData.Kind.ARROW, "archers have bows")
	_check(game.digs.find_heirloom(AttackData.Kind.MAGIC, random).is_empty(), "and mages nothing")
	var state: Dictionary = bytes_to_var(var_to_bytes(game.cargo.save_state()))
	_check(state.armouries[0][0].has("arm"), "saved as it is")


func test_one_spell_in_both_hands() -> void:
	var unit := await _captain()
	var enemy := _dummy(unit, Vector3(0, 0, -7), &"troll")
	await _ticks(4)
	await _take(&"firebolt")
	await _take(&"firebolt", true)
	var lost: Array[float] = []
	for both: bool in [false, true]:
		game.characters.of(0).magicka = 100.0
		enemy.health.heal(1000.0)
		var before := enemy.health.current
		unit.attacker.cooldown_left = 0.0
		unit.led()._left_cooldown = 0.0
		game.commands.submit(BlowCommand.new(0, unit.entity_id, 0.0, 0.0, 1.0, false, Swing.ANY, both))
		await _ticks(2)
		var paid := 100.0 - game.characters.magicka(0)
		_check(absf(paid - (34.0 if both else 20.0)) < 2.6, "it costs %.0f" % paid)
		_check(not both or (unit.led().ready_in() > 0.0 and is_equal_approx(unit.led().ready_in(), unit.led().ready_in(true))), "both hands are busy")
		await _ticks(20)
		lost.append(before - enemy.health.current)
	_check(lost[0] > 0.0 and is_equal_approx(lost[1], lost[0] * 2.0), "twice as strong: %s" % [lost])
	game.characters.of(0).magicka = 25.0
	unit.attacker.cooldown_left = 0.0
	game.commands.submit(BlowCommand.new(0, unit.entity_id, 0.0, 0.0, 1.0, false, Swing.ANY, true))
	await _ticks(2)
	_check(game.characters.magicka(0) < 10.0, "with too little for both, one still casts")
	await _take(&"healing_hands", true)
	_check(not unit.led().casts_both(), "two different ones don't mix")
	await _take(Arms.OWN)
	_check(not unit.led().casts_both(), "nor does a sword")


func test_both_buttons_cast_as_one() -> void:
	var unit := _unit(&"soldier", 0, Vector3.ZERO)
	await _ticks(4)
	controller.captain.take_over(unit)
	await _ticks(6)
	await _take(&"firebolt")
	await _take(&"firebolt", true)
	await _ticks(20)
	var casts: Array[bool] = []
	game.combat.launched.connect(func(_a: AttackData, _from: Vector3) -> void: casts.append(true))
	Input.action_press(&"captain_strike")
	Input.action_press(&"captain_guard")
	await _ticks(40)
	Input.action_release(&"captain_strike")
	await _ticks(3)
	Input.action_release(&"captain_guard")
	await _ticks(20)
	_check(casts.size() == 1, "one bolt, not two: %d" % casts.size())
	_check(game.characters.magicka(0) < 80.0, "for the price of a strong one")
	controller.captain.let_go()
