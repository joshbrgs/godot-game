extends FightTest
## What artillery does to the ground, to walls and to those who stand there.


func _stone(at: Vector3, radius := 4.0) -> void:
	var attack: AttackData = game.get_unit_data(&"catapult").attack.duplicate()
	attack.damage = 1.0
	game.combat.explode(attack, at, radius, 0)


func test_stones_throw_soldiers_off_their_feet() -> void:
	var near := _unit(&"soldier", 1, Vector3(0, 0, -10))
	var ours := _unit(&"soldier", 0, Vector3(4, 0, -10))
	await _ticks(12)
	near.squad.settle()
	ours.squad.settle()
	var stood := near.squad.stands_at(0)
	_stone(near.squad.stands_at(1), 6.0)
	await _ticks(8)
	var one := near.squad.one_of(0)
	_check(one.flies and one.at.y > stood.y + 0.2, "up they go, %.2f m" % (one.at.y - stood.y))
	_check(not ours.squad.one_of(0).flies and ours.squad.one_of(0).tipped == 0.0, "not their own")
	await _ticks(36)
	_check(one.tipped > 0.9 or one.lies > 0.0, "and lie there")
	await _ticks(100)
	_check(not one.flies and one.lies == 0.0 and one.tipped == 0.0, "then they get up")
	_check(near.squad.stands_at(0).distance_to(near.global_position) < 4.0, "and go back to their place")


func test_stones_leave_craters_that_fill_up() -> void:
	var at := Vector3(0, game.terrain.height_at(0, -12), -12)
	_stone(at)
	_check(game.scars.craters.size() == 1, "one crater")
	_stone(at + Vector3(0.3, 0, 0))
	_check(game.scars.craters.size() == 1 and game.scars.craters[0].width > 4.0 * Scars.WIDTH, "a second stone there makes it larger")
	_stone(at + Vector3.UP * 5.0)
	_check(game.scars.craters.size() == 1, "none from high up")
	for i in Scars.MOST_CRATERS + 5:
		game.scars.dig(at + Vector3(i % 9 * 4.0 - 16.0, 0, -floorf(i / 9.0) * 4.0), 1.0)
	_check(game.scars.craters.size() == Scars.MOST_CRATERS, "only so many, %d" % game.scars.craters.size())
	game.time_played += Scars.STAYS + Scars.FILLS + 1.0
	await _ticks(Scars.INTERVAL + 2)
	_check(game.scars.craters.is_empty(), "gone after a while")


func test_hits_leave_holes_in_walls_until_repaired() -> void:
	var data := game.get_building_data(&"wall")
	var wall := game.entities.spawn_building(data, 1, game.placement.cells_at(data, Vector3(0, 0, -14), 0).position, 0)
	wall.add_work(data.build_time)
	wall.upgrader.finish_tier()
	var engine := _unit(&"catapult", 0, Vector3(0, 0, 6))
	var archers := _unit(&"archer", 0, Vector3(4, 0, 0))
	await _ticks(4)
	var attack := engine.attacker.attack
	game.combat.hit(archers.attacker.attack, archers.entity_id, wall.health, 1.0)
	_check(game.scars.holes_in(wall) == 0, "not from arrows")
	while wall.health.fraction() > 0.5:
		game.combat.hit(attack, engine.entity_id, wall.health, 0.3)
	var holes := game.scars.holes_in(wall)
	_check(holes >= 2, "pieces are missing, %d" % holes)
	wall.health.heal(wall.health.maximum)
	await _ticks(Scars.INTERVAL + 2)
	_check(game.scars.holes_in(wall) == 0, "repaired")
