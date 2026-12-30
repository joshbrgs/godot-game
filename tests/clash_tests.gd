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
		var one := ours.squad.clash_of(i)
		if one == null:
			continue
		if one.drift.length() > 0.3:
			out += 1
		if one.foe >= 0:
			foes[one.foe] = true
			var body := ours.squad.member(i)
			var way := (both[1].squad.stands_at(one.foe) - ours.squad.stands_at(i)) * Vector3(1, 0, 1)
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
			var one := ours.squad.clash_of(j)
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
	_check(together <= 2, "but not all at once, at most %d together" % together)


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
	_check(ours.squad.clash_of(0) == null, "and nobody fights alone any more")


func test_they_form_two_ranks_facing_the_enemy() -> void:
	var both := _two_squads()
	var ours := both[0]
	for i in 120:
		ours.health.heal(1000.0)
		both[1].health.heal(1000.0)
		await _ticks(1)
	var toward := (both[1].global_position - ours.global_position) * Vector3(1, 0, 1)
	toward = toward.normalized()
	var front := 0.0
	var rear := 0.0
	for i in ours.squad.alive:
		var ahead := (ours.squad.stands_at(i) + (ours.global_basis * ours.squad.clash_of(i).drift) - ours.global_position).dot(toward)
		if i < ours.squad.front_rank():
			front += ahead / ours.squad.front_rank()
		else:
			rear += ahead / (ours.squad.alive - ours.squad.front_rank())
	_check(front > rear + 0.4, "the front rank stands ahead of the rear, %.2f against %.2f" % [front, rear])


func test_a_shield_wall_holds_its_rank() -> void:
	var both := _two_squads()
	var ours := both[0]
	ours.set_walled(true)
	ours.stance = Unit.Stance.AGGRESSIVE
	for i in 120:
		ours.health.heal(1000.0)
		both[1].health.heal(1000.0)
		await _ticks(1)
	var spread := 0.0
	for i in ours.squad.front_rank():
		var one := ours.squad.clash_of(i)
		_check(one != null, "%d is in the fight" % i)
		if one:
			spread = maxf(spread, absf(one.drift.length() - one.wanted.length()))
	var far := 0.0
	for i in ours.squad.front_rank():
		far = maxf(far, ours.squad.clash_of(i).wanted.length() if ours.squad.clash_of(i) else 0.0)
	_check(far < 1.0, "nobody steps out of a shield wall, %.2f at most" % far)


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
	ours.squad.show_flinch(0, 1.0, -toward)
	await _ticks(2)
	var after := ours.squad.member(0).origin
	_check((after - before).dot(-toward) > 0.2, "the one struck steps back, %.2f" % (after - before).dot(-toward))
	both[1].health.take_damage(100000.0, 0) # No more blows to give ground to.
	for i in 90:
		ours.squad.show_flinch(0, 0.0, -toward)
		await _ticks(1)
	_check(ours.squad.member(0).origin.distance_to(ours.squad.place_of(0)) < 0.1, "and wins it back")
