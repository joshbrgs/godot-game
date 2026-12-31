extends FightTest
## How long squads hold out against each other, and how a fight ends: mostly with one side running.


func _pair(a: StringName, b: StringName, at := Vector3(0, 0, -3.0)) -> Array[Unit]:
	var ours := _unit(a, 0, Vector3.ZERO)
	var theirs := _unit(b, 1, at)
	ours.stance = Unit.Stance.AGGRESSIVE
	theirs.stance = Unit.Stance.AGGRESSIVE
	return [ours, theirs]


## Seconds until one side is dead or running.
func _until_decided(both: Array[Unit], most := 240.0) -> float:
	var seconds := 0.0
	while seconds < most and both.all(_holds):
		await _ticks(30)
		seconds += 1.0
	return seconds


func _holds(unit: Variant) -> bool:
	return is_instance_valid(unit) and not (unit as Unit).health.is_dead() and not (unit as Unit).nerve.fled


func test_two_squads_of_a_kind_fight_most_of_a_minute() -> void:
	var both := _pair(&"soldier", &"soldier")
	var seconds := await _until_decided(both)
	_check(seconds >= 35.0 and seconds <= 90.0, "it takes most of a minute, %.0f s" % seconds)


func test_the_loser_mostly_runs_rather_than_dies() -> void:
	var both := _pair(&"soldier", &"soldier")
	await _until_decided(both)
	var ran := both.filter(func(u: Variant) -> bool: return is_instance_valid(u) and (u as Unit).nerve.routing)
	_check(ran.size() == 1, "one side runs, %d" % ran.size())
	if ran.size() == 1:
		var runner: Unit = ran[0]
		_check(runner.squad.alive >= 1, "with somebody left, %d" % runner.squad.alive)
		var from := runner.global_position
		var foe: Unit = both[0] if runner == both[1] else both[1]
		var was := from.distance_to(foe.global_position)
		foe.stance = Unit.Stance.HOLD
		foe.clear_orders()
		await _ticks(90)
		if is_instance_valid(runner):
			_check(runner.global_position.distance_to(foe.global_position) > was + 4.0, "and gets away, %.1f m from %.1f" % [runner.global_position.distance_to(foe.global_position), was])


func test_those_running_ignore_orders_and_rally_later() -> void:
	var ours := _unit(&"soldier", 0, Vector3.ZERO)
	var theirs := _unit(&"soldier", 1, Vector3(0, 0, -10.0))
	ours.squad.restore(2, 0.0)
	ours.nerve.shake(0.9)
	_check(ours.nerve.routing, "they run")
	await _ticks(5)
	var order := UnitOrder.new()
	order.state = &"Move"
	order.position = Vector3(0, 0, -8.0)
	ours.issue_order(order)
	_check(ours.order == null, "and don't listen")
	theirs.health.take_damage(1e6, 0)
	await _ticks(30 * 22)
	_check(not ours.nerve.routing, "they rally once nobody is after them, nerve %.2f" % ours.nerve.value)
	ours.issue_order(order)
	_check(ours.order != null, "and listen again")


func test_blows_from_behind_and_the_flank_hurt_more() -> void:
	var struck := _unit(&"soldier", 1, Vector3.ZERO)
	struck.global_basis = Basis.IDENTITY # Looks to -z.
	var striker := _unit(&"soldier", 0, Vector3(0, 0, -2.0))
	var attack := striker.data.attack
	var front := game.combat.battle_share(striker, struck, attack)
	striker.global_position = Vector3(2.0, 0, 0)
	var flank := game.combat.battle_share(striker, struck, attack)
	striker.global_position = Vector3(0, 0, 2.0)
	var back := game.combat.battle_share(striker, struck, attack)
	_check(flank > front * 1.1, "the flank is open: %.2f against %.2f in front" % [flank, front])
	_check(back > flank, "and the back more so, %.2f" % back)


func test_a_shield_wall_catches_blows_from_the_front() -> void:
	var striker := _unit(&"soldier", 0, Vector3(0, 0, -2.0))
	var shielded := _unit(&"soldier", 1, Vector3.ZERO)
	shielded.global_basis = Basis.IDENTITY
	var attack := striker.data.attack
	var loose := game.combat.battle_share(striker, shielded, attack)
	shielded.set_walled(true)
	shielded.global_basis = Basis.IDENTITY
	_check(game.combat.battle_share(striker, shielded, attack) < loose * 0.6, "a shield wall catches much of it")
	striker.global_position = Vector3(0, 0, 2.0)
	_check(game.combat.battle_share(striker, shielded, attack) > loose, "but not from behind")


func test_the_dead_never_run() -> void:
	var dead := game.entities.spawn_unit(load("res://data/units/draugr.tres"), 1, Vector3.ZERO)
	dead.nerve.shake(0.95)
	_check(not dead.nerve.routing, "draugr stand")


func test_friends_falling_shake_those_near() -> void:
	var one := _unit(&"soldier", 0, Vector3.ZERO)
	var other := _unit(&"soldier", 0, Vector3(5, 0, 0))
	var foe := _unit(&"soldier", 1, Vector3(0, 0, -30.0))
	await _ticks(10)
	game.combat.hit(foe.data.attack, foe.entity_id, one.health, 1e6)
	await _ticks(1)
	_check(other.nerve.value < 0.95, "seeing them wiped out shakes the others, %.2f" % other.nerve.value)

