extends FightTest
## Two squads at each other: the front ones step out to a foe of their own, face him and strike in their own time.


func _two_squads() -> Array[Unit]:
	var ours := _unit(&"soldier", 0, Vector3(0, 0, 0))
	var theirs := _unit(&"soldier", 1, Vector3(0, 0, -3.0))
	ours.stance = Unit.Stance.AGGRESSIVE
	theirs.stance = Unit.Stance.AGGRESSIVE
	return [ours, theirs]


func test_the_front_ones_step_out_and_face_a_foe() -> void:
	var both := _two_squads()
	var ours := both[0]
	var out := 0
	var facing := 0
	var foes := {}
	for i in 120:
		ours.health.heal(1000.0)
		both[1].health.heal(1000.0)
		await _ticks(1)
	for i in ours.squad.alive:
		var one := ours.squad.one_of(i)
		if one == null:
			continue
		if one.at.distance_to(ours.global_transform * ours.squad.place_of(i)) > 0.3:
			out += 1
		if one.foe:
			foes[one.foe_index] = true
			var body := ours.squad.member(i)
			var way := (both[1].squad.stands_at(one.foe_index) - ours.squad.stands_at(i)) * Vector3(1, 0, 1)
			var looks := -(ours.global_basis * body.basis.orthonormalized()).z
			if looks.dot(way.normalized()) > 0.7:
				facing += 1
	_check(out >= 2, "some of them step out of their places, %d" % out)
	_check(facing >= 2, "and face their own foe, %d" % facing)
	_check(foes.size() >= 2, "against different foes, %d" % foes.size())


func test_they_strike_in_their_own_time() -> void:
	var both := _two_squads()
	var ours := both[0]
	var began := {}
	var was := {}
	for i in 240:
		ours.health.heal(1000.0)
		both[1].health.heal(1000.0)
		for j in ours.squad.alive:
			var one := ours.squad.one_of(j)
			var blowing := one != null and one.blow >= 0.0
			if blowing and not was.get(j, false):
				began[i] = began.get(i, 0) + 1
			was[j] = blowing
		await _ticks(1)
	var blows := 0
	var together := 0
	for tick: int in began:
		blows += began[tick]
		together = maxi(together, began[tick])
	_check(blows >= 4, "they strike, %d blows" % blows)
	_check(together <= 3, "but not all at once, at most %d together" % together)


func test_back_in_their_places_when_it_is_over() -> void:
	var both := _two_squads()
	var ours := both[0]
	for i in 90:
		ours.health.heal(1000.0)
		await _ticks(1)
	both[1].health.take_damage(100000.0, 0)
	await _ticks(120)
	for i in ours.squad.alive:
		_check(ours.squad.member(i).origin.distance_to(ours.squad.place_of(i)) < 0.1, "%d is back in place" % i)
	_check(ours.squad.one_of(0).foe == 0, "and nobody fights any more")


func test_most_of_them_find_somebody_to_fight() -> void:
	var both := _two_squads()
	var ours := both[0]
	for i in 120:
		ours.health.heal(1000.0)
		both[1].health.heal(1000.0)
		await _ticks(1)
	var busy := 0
	for i in ours.squad.alive:
		var one := ours.squad.one_of(i)
		if one.foe == both[1].entity_id and ours.squad.stands_at(i).distance_to(both[1].squad.stands_at(one.foe_index)) < 3.0:
			busy += 1
			var toward := (both[1].squad.stands_at(one.foe_index) - ours.squad.stands_at(i)) * Vector3(1, 0, 1)
			_check((-ours.squad.facing(i).z).dot(toward.normalized()) > 0.6, "number %d looks at their foe" % i)
	_check(busy * 2 >= ours.squad.alive, "%d of %d are at it" % [busy, ours.squad.alive])


func test_a_shield_wall_holds_its_rank() -> void:
	var both := _two_squads()
	var ours := both[0]
	ours.set_walled(true)
	ours.stance = Unit.Stance.AGGRESSIVE
	for i in 120:
		ours.health.heal(1000.0)
		both[1].health.heal(1000.0)
		await _ticks(1)
	var far := 0.0
	for i in ours.squad.front_rank():
		far = maxf(far, ours.squad.stands_at(i).distance_to(ours.global_position))
	_check(far < 1.5, "nobody steps out of a shield wall, %.2f at most" % far)


func test_shields_go_up_in_a_wall() -> void:
	var ours := _unit(&"soldier", 0, Vector3(0, 0, 0))
	ours.squad.rig().forced = true
	await _ticks(20)
	var lift := ours.squad.rig().shield_lift(1)
	_check(lift < 0.05, "shields hang at rest, %.2f" % lift)
	ours.set_walled(true)
	await _ticks(20)
	lift = ours.squad.rig().shield_lift(1)
	_check(lift > 0.95, "and go up in a shield wall, %.2f" % lift)


func test_the_struck_give_ground() -> void:
	var both := _two_squads()
	var ours := both[0]
	for i in 90:
		ours.health.heal(1000.0)
		both[1].health.heal(1000.0)
		await _ticks(1)
	var before := ours.squad.member(0).origin
	var toward := ours.to_local(both[1].global_position).normalized()
	ours.squad.one_of(0).flinch = 0.0
	ours.squad.show_flinch(0, 1.0, -toward)
	await _ticks(3)
	var after := ours.squad.member(0).origin
	_check((after - before).dot(-toward) > 0.12, "the one struck steps back, %.2f" % (after - before).dot(-toward))
	both[1].health.take_damage(100000.0, 0) # No more blows to give ground to.
	for i in 90:
		ours.squad.show_flinch(0, 0.0, -toward)
		await _ticks(1)
	_check(ours.squad.member(0).origin.distance_to(ours.squad.place_of(0)) < 0.1, "and wins it back")


func test_each_bleeds_for_himself() -> void:
	var ours := _unit(&"soldier", 0, Vector3.ZERO)
	var squad := ours.squad
	squad.introduce(game.faction_of(0))
	var each := squad.toughness()
	squad.struck = 2
	ours.health.take_damage(each * 0.6, 0)
	squad.struck = 4
	ours.health.take_damage(each * 0.6, 0)
	_check(squad.alive == squad.size, "two wounded, nobody dead")
	_check(is_equal_approx(squad.wounds[2], each * 0.4) and is_equal_approx(squad.wounds[4], each * 0.4), "each has their own wound")
	var who := squad.names[2]
	var last := squad.names[squad.size - 1]
	squad.struck = 2
	ours.health.take_damage(each * 0.5, 0)
	squad.struck = -1
	_check(squad.alive == squad.size - 1 and squad.names.find(who) == squad.alive and squad.names[2] == last, "the one who was struck twice falls")
	ours.health.heal(10000.0)
	_check(is_equal_approx(ours.health.current, each * squad.alive) and is_equal_approx(squad.wounds[4], each), "and the others get well again")


func test_they_fall_to_the_blows_of_single_soldiers() -> void:
	var both := _two_squads()
	var blows: Array[int] = [0]
	game.combat.landed.connect(func(_a: AttackData, target: Health, _at: Vector3) -> void: blows[0] += int(target.owner_id == 1))
	var before := both[1].health.current
	await _ticks(150)
	_check(blows[0] > 8, "many small blows in five seconds: %d" % blows[0])
	_check(both[1].health.current < before, "that hurt")


func test_they_walk_to_their_places() -> void:
	var ours := _unit(&"soldier", 0, Vector3.ZERO)
	await _ticks(2)
	ours.issue_order(UnitOrder.move(Vector3(12, 0, 0)))
	await _ticks(45)
	var ahead := PackedFloat32Array()
	for i in ours.squad.alive:
		ahead.append((ours.squad.stands_at(i) - ours.global_transform * ours.squad.place_of(i)).length())
	_check(Array(ahead).max() > 0.15, "nobody is glued to the others on the march: %s" % ahead)
	await _until(func() -> bool: return ours.is_idle(), 8.0)
	await _ticks(60)
	for i in ours.squad.alive:
		_check(ours.squad.stands_at(i).distance_to(ours.global_transform * ours.squad.place_of(i)) < 0.15, "%d is in his place" % i)
