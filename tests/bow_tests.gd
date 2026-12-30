extends MatchTest
## Shooting a bow in person: drawing it back, how the arrow flies, and the health of whoever it hits.


func start_match() -> void:
	await super()
	await _clear()


func test_the_arrow_is_the_meter() -> void:
	var archer := _unit(&"archer", 0, Vector3(0, 0, 10))
	var captain := controller.captain
	captain.take_over(archer)
	await _ticks(10)
	captain.drawn = 0.0
	await _ticks(20)
	var rest := captain.nock().z
	captain.drawn = 1.0
	await _ticks(20)
	_check(is_equal_approx(rest, Captain.NOCK_REST) and captain.nock().z > Captain.NOCK_DRAWN - 0.01,
			"drawn all the way back, %.2f to %.2f" % [rest, captain.nock().z])
	captain.drawn = 0.0
	await _ticks(1)
	_check(captain.nock().z < Captain.NOCK_REST + 0.01, "and it snaps forward at once")
	captain.drawn = 1.0
	await _ticks(10)
	_check(captain.trembling() == 0.0, "steady at first")
	await _ticks(roundi((Captain.STEADY + Captain.SHAKING) * Engine.physics_ticks_per_second) + 10)
	_check(captain.trembling() > 0.9, "but not for ever: %.2f" % captain.trembling())
	captain.drawn = 0.5
	await _ticks(2)
	_check(captain.trembling() == 0.0, "easing off steadies it")


func test_arrows_fall() -> void:
	var archer := _unit(&"archer", 0, Vector3(0, 0, 10))
	game.commands.submit(LeadCommand.new(0, archer.entity_id, true))
	await _ticks(3)
	var led := archer.led()
	var full := led.velocity_of(0.0, 0.0, 1.0)
	var half := led.velocity_of(0.0, 0.0, 0.3)
	_check(half.length() < full.length() * 0.7, "a weak draw sends it slower")
	var shot := CombatSystem.Projectile.new()
	shot.attack = archer.data.attack
	shot.velocity = full
	var at := shot.position_at(1.0)
	_check(at.y < -3.0 and at.y > -6.0, "it drops on the way: %.1f m after a second" % at.y)
	shot.velocity = half
	var fly := func(velocity: Vector3) -> float:
		var t := 0.0
		while shot.position_at(t).y > -1.6:
			t += 0.01
		return Vector2(shot.position_at(t).x, shot.position_at(t).z).length()
	var short: float = fly.call(half)
	shot.velocity = full
	var long: float = fly.call(full)
	_check(long > short * 1.8, "a full draw carries much further: %.0f m against %.0f m" % [long, short])
	var before := game.combat.stuck_count()
	game.commands.submit(BlowCommand.new(0, archer.entity_id, 0.0, -0.6, 1.0))
	await _ticks(30)
	_check(game.combat.stuck_count() == before + 1, "and stays where it sticks in the ground")


func test_the_foe_shows_what_is_left() -> void:
	var foe := _unit(&"soldier", 1, Vector3(0, 0, -10))
	var view := CaptainView.new()
	view.show_foe(foe.health)
	foe.health.take_damage(foe.health.maximum * 0.3, 0)
	view._follow_foe(0.1)
	_check(view.foe() == foe.health and is_equal_approx(view._foe_trail, 1.0), "what the blow took still shows for a moment")
	view._follow_foe(CaptainView.FOE_HOLD + 2.0)
	_check(is_equal_approx(view._foe_trail, foe.health.fraction()), "and then drains away")
	_check(CaptainView.foe_name(foe.health).begins_with(foe.data.display_name), "named: %s" % CaptainView.foe_name(foe.health))
	view._follow_foe(CaptainView.FOE_TIME)
	_check(view.foe() == null, "gone after a while")
	view.free()


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
