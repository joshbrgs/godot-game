extends FightTest
## Foes in person: a step back after their blow, round the captain between blows, further off when badly hurt, and
## a weapon held up where they see a blow coming.


func _foe(unit: Unit, at := Vector3(0, 0, -2.0)) -> Unit:
	var enemy := _unit(&"soldier", 1, unit.global_position + at, 1)
	enemy.stance = Unit.Stance.AGGRESSIVE
	return enemy


func test_they_strike_step_back_and_circle() -> void:
	var unit := await _captain()
	var enemy := _foe(unit)
	var blows := 0
	var backed := 0
	var raising := false
	var after := -1.0
	var angles: Array[float] = []
	for i in 450:
		unit.health.heal(1000.0)
		var d := unit.global_position.distance_to(enemy.global_position)
		if enemy.attacker.is_raising() and not raising:
			blows += 1
		if raising and not enemy.attacker.is_raising():
			after = d
		elif after > 0.0 and i % 5 == 0:
			if d > after + 0.2:
				backed += 1
			after = -1.0
		raising = enemy.attacker.is_raising()
		if i % 15 == 0 and not raising:
			var way := enemy.global_position - unit.global_position
			angles.append(atan2(way.x, way.z))
		await _ticks(1)
	_check(blows >= 4, "they keep coming, %d blows" % blows)
	_check(backed >= 2, "and step back after them, %d times" % backed)
	var spread := 0.0
	for angle in angles:
		spread = maxf(spread, absf(angle_difference(angle, angles[0])))
	_check(spread > 0.5, "they go round, %.2f radians" % spread)


func test_badly_hurt_they_keep_further_off() -> void:
	var unit := await _captain()
	var enemy := _foe(unit)
	await _ticks(60)
	var fresh := 0.0
	for i in 240:
		unit.health.heal(1000.0)
		fresh += unit.global_position.distance_to(enemy.global_position) / 240.0
		await _ticks(1)
	enemy.health.take_damage(enemy.health.current * 0.8, 0)
	await _ticks(60)
	var hurt := 0.0
	for i in 240:
		unit.health.heal(1000.0)
		hurt += unit.global_position.distance_to(enemy.global_position) / 240.0
		await _ticks(1)
	_check(hurt > fresh + 0.25, "%.2f against %.2f" % [hurt, fresh])


func test_some_see_a_blow_coming() -> void:
	var unit := await _captain()
	var enemy := _dummy(unit, Vector3(0, 0, -1.2), &"soldier")
	await _ticks(4)
	enemy.attacker.warns = true
	var read := 0
	var shied := 0
	for i in 200:
		enemy.attacker.ward = Swing.ANY
		enemy.attacker.shying = 0.0
		enemy.attacker.see_coming(Swing.Side.LEFT, i % 2 == 0)
		read += int(enemy.attacker.ward == Swing.Side.LEFT)
		shied += int(enemy.attacker.shying > 0.0)
	_check(read > 30 and read < 150, "some hold a weapon up there, %d" % read)
	_check(shied > 15 and shied < 70, "and some step back from strong blows, %d" % shied)
	enemy.attacker.warns = false
	enemy.attacker.ward = Swing.ANY
	for i in 50:
		enemy.attacker.see_coming(Swing.Side.LEFT, false)
	_check(enemy.attacker.ward == Swing.ANY, "only those who fight a captain")


func test_a_fight_in_person_is_short() -> void:
	var unit := await _captain()
	var enemy := _foe(unit)
	var fell := -1.0
	for i in 450:
		if not is_instance_valid(unit) or unit.health.is_dead() or unit.led() == null:
			fell = i / 30.0
			break
		await _ticks(1)
	_check(fell > 3.0 and fell < 12.0, "one foe fells a captain who only stands there in a few blows, at %.1f s" % fell)
