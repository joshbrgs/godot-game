extends FightTest
## Stamina in person: strong blows, bashes, running and warding off, and what they do to whoever they meet.


func _stamina() -> float:
	return game.characters.stamina(0)


func _set_stamina(amount: float) -> void:
	var c := game.characters.of(0)
	c.stamina = amount
	c.winded = false
	c.resting = 0.0


func test_strong_blows_cost_stamina_and_throw_them_off_balance() -> void:
	var unit := await _captain()
	var enemy := _dummy(unit, Vector3(0, 0, -1.2), &"soldier")
	await _ticks(4)
	var cost := unit.led().power_cost()
	_check(cost > 0.0 and cost < CharacterSystem.STAMINA / 2.0, "a strong blow costs something, %.0f" % cost)
	var stood := enemy.global_position
	var before := enemy.health.current
	await _blow(unit, 0.0, 1.0)
	var strong := before - enemy.health.current
	_check(strong > 0.0, "it lands")
	_check(_stamina() < CharacterSystem.STAMINA - cost + 1.0, "and is paid for, %.0f left" % _stamina())
	_check(enemy.attacker.cooldown_left >= LedState.POWER_STAGGER, "they are thrown off balance")
	_check(enemy.global_position.distance_to(stood) > LedState.POWER_SHOVE * 0.8, "and pushed back")
	enemy.health.heal(1000.0)
	enemy.attacker.cooldown_left = 0.0
	enemy.global_position = stood
	_set_stamina(cost - 1.0)
	before = enemy.health.current
	await _blow(unit, 0.0, 1.0)
	var weak := before - enemy.health.current
	_check(weak > 0.0 and weak < strong, "without the stamina it is an ordinary blow, %.1f against %.1f" % [weak, strong])
	_check(is_equal_approx(_stamina(), cost - 1.0) or _stamina() > cost - 1.0, "that costs nothing")
	_check(enemy.attacker.cooldown_left < LedState.POWER_STAGGER, "and doesn't stagger")


func test_a_bash_stops_a_blow_on_its_way() -> void:
	var unit := await _captain()
	var enemy := _dummy(unit, Vector3(0, 0, -1.3), &"soldier")
	await _ticks(4)
	enemy.attacker.strike(unit.health)
	_check(enemy.attacker.is_raising(), "they raise a blow")
	game.commands.submit(BashCommand.new(0, unit.entity_id, 0.0))
	await _ticks(2)
	_check(enemy.attacker.is_raising(), "nothing comes of a bash without warding off")
	unit.led().steer(Vector3.ZERO, 0.0, false, true)
	var before := enemy.health.current
	game.commands.submit(BashCommand.new(0, unit.entity_id, 0.0))
	await _ticks(2)
	_check(not enemy.attacker.is_raising() and enemy.attacker.cooldown_left >= LedState.BASH_STAGGER, "a bash stops it")
	_check(enemy.health.current < before, "and hurts a little")
	_check(_stamina() <= CharacterSystem.STAMINA - LedState.BASH_COST + 0.5, "for some stamina")
	unit.attacker.cooldown_left = 0.0
	_set_stamina(LedState.BASH_COST - 1.0)
	enemy.attacker.cooldown_left = 0.0
	game.commands.submit(BashCommand.new(0, unit.entity_id, 0.0))
	await _ticks(2)
	_check(enemy.attacker.cooldown_left == 0.0, "not when too tired")


func test_warding_off_tires_until_the_guard_breaks() -> void:
	var unit := await _captain()
	var enemy := _dummy(unit, Vector3(0, 0, -1.2), &"soldier")
	await _ticks(4)
	unit.led().steer(Vector3.ZERO, 0.0, false, true)
	unit.led()._guarding = 1.0
	var broken := [0]
	game.combat.guard_broken.connect(func(_c: Unit) -> void: broken[0] += 1)
	var before := unit.health.current
	game.combat.hit(enemy.data.attack, enemy.entity_id, unit.health, 1.0)
	var held := before - unit.health.current
	_check(_stamina() < CharacterSystem.STAMINA and broken[0] == 0 and unit.led().warded, "warding off costs stamina")
	unit.health.heal(1000.0)
	_set_stamina(0.5)
	before = unit.health.current
	game.combat.hit(enemy.data.attack, enemy.entity_id, unit.health, 1.0)
	var through := before - unit.health.current
	_check(broken[0] == 1 and through > held, "with none left the guard breaks, %.1f against %.1f" % [through, held])
	_check(unit.led().is_down() and not unit.led().is_guarding(), "and one staggers")


func test_running_tires_and_rest_brings_it_back() -> void:
	var unit := await _captain()
	var start := unit.global_position
	for i in 30:
		unit.led().steer(Vector3.FORWARD, 0.0, true, false)
		await _ticks(1)
	var fresh := unit.global_position.distance_to(start)
	_check(_stamina() < CharacterSystem.STAMINA - LedState.RUN_COST * 0.5, "running costs stamina, %.0f left" % _stamina())
	_set_stamina(0.0)
	game.characters.of(0).winded = true
	start = unit.global_position
	for i in 30:
		unit.led().steer(Vector3.FORWARD, 0.0, true, false)
		await _ticks(1)
	var tired := unit.global_position.distance_to(start)
	_check(tired < fresh * 0.85, "out of breath one only walks, %.2f against %.2f" % [tired, fresh])
	unit.led().steer(Vector3.ZERO, 0.0, false, false)
	await _ticks(75)
	_check(_stamina() > CharacterSystem.WINDED and not game.characters.is_winded(0), "it comes back, %.0f" % _stamina())
	var saved := game.characters.save_state()
	_set_stamina(3.0)
	game.characters.load_state(saved)
	_check(_stamina() > CharacterSystem.WINDED, "and is saved")
	game.characters.of(0).stats[CharacterSystem.Stat.VIGOUR] += 2
	_check(game.characters.most_stamina(0) > CharacterSystem.STAMINA, "vigour gives more")


func test_blood_from_flesh_and_sparks_from_steel() -> void:
	var unit := await _captain()
	var enemy := _dummy(unit, Vector3(0, 0, -1.2), &"soldier")
	await _ticks(4)
	await _blow(unit, 0.0, 0.5)
	var blood: Array = game.impacts._pools.get(Impacts.Kind.BLOOD, [])
	_check(blood.size() == 1 and (blood[0] as GPUParticles3D).global_position.distance_to(enemy.global_position) < 2.0, "blood where it lands")
	enemy.attacker.ward = Swing.Side.RIGHT
	enemy.attacker.warder = 0
	await _blow(unit, 0.0, 0.5)
	_check(game.impacts._pools.get(Impacts.Kind.SPARKS, []).size() == 1, "sparks off a weapon held up against it")


func test_running_blows_land_harder() -> void:
	var unit := await _captain()
	var enemy := _unit(&"soldier", 1, unit.global_position + Vector3(0, 0, -14.0), 1)
	await _ticks(10)
	_check(is_equal_approx(unit.led().pace_harm(enemy), 1.0), "standing still, as usual: %.2f" % unit.led().pace_harm(enemy))
	var at := func(way: Vector3) -> float:
		for i in 40:
			var towards := (enemy.global_position - unit.global_position).normalized()
			game.commands.submit(SteerCommand.new(0, unit.entity_id, towards if way == Vector3.FORWARD else -towards, 0.0, true, false))
			await _ticks(1)
		return unit.led().pace_harm(enemy)
	var running: float = await at.call(Vector3.FORWARD)
	_check(running > 1.2 and running <= LedState.MOST_PACE_HARM, "running at him lands harder: %.2f" % running)
	var backing: float = await at.call(Vector3.BACK)
	_check(backing < 1.0, "backing away, softer: %.2f" % backing)
