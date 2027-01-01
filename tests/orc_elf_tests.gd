extends MatchTest
## What is different about Orcs (thick skin and the best smiths) and about Elves (the woods are theirs).


func start_match() -> void:
	map = SKIRMISH
	MatchSettings.current = MatchSettings.new()
	await super()
	await _clear()
	game.groves._due.clear()


func end_match() -> void:
	MatchSettings.current = MatchSettings.new()
	await super()


## Player 0 gets those people, with what they know from the beginning.
func _become(id: StringName) -> void:
	game._faction_of[0] = _faction(id)
	game._faction_of[1] = _faction(&"empire")
	game._tint(0)
	game.research._players[0] = ResearchSystem.PlayerResearch.new()
	game.research._add_effects(game.research._players[0], _faction(id).effects)


func test_orcs_have_thick_skin() -> void:
	_become(&"orcs")
	var orc := _unit(&"soldier", 0, Vector3(0, 0, 0))
	var man := _unit(&"soldier", 1, Vector3(40, 0, 0))
	for kind: AttackData.Kind in [AttackData.Kind.BLADE, AttackData.Kind.ARROW]:
		_check(is_equal_approx(orc.averted(kind) - man.averted(kind), 0.12), "less from %s" % kind)
	_check(orc.averted(AttackData.Kind.MAGIC) < man.averted(AttackData.Kind.MAGIC), "but more from magic")
	_check(orc.attacker.damage_multiplier > man.attacker.damage_multiplier, "and they hit harder")


func test_orcs_are_better_smiths() -> void:
	_become(&"orcs")
	var steel := game.research.get_technology(&"sharpened_steel")
	var before := [game.research.bonus(0, TechEffect.Stat.DAMAGE, &"soldier"), game.research.bonus(1, TechEffect.Stat.DAMAGE, &"soldier")]
	for player_id in 2:
		game.research.complete(player_id, steel)
	var gained := game.research.bonus(0, TechEffect.Stat.DAMAGE, &"soldier") - float(before[0])
	var usual := game.research.bonus(1, TechEffect.Stat.DAMAGE, &"soldier") - float(before[1])
	_check(is_equal_approx(gained, usual * 1.5), "sharper steel, %.3f and %.3f" % [gained, usual])
	for player_id in 2:
		_check(game.cargo.wares(player_id).is_empty() or player_id == 0, "nothing without a smithy")
	_check(game.cargo.wares(0).is_empty(), "not even for them")
	game._place_finished(&"smithy", 0, Vector3(0, 0, 0))
	game._place_finished(&"smithy", 1, Vector3(40, 0, 0))
	var mail := CargoSystem.get_gear(&"mail")
	_check(mail in game.cargo.wares(0) and mail not in game.cargo.wares(1), "mail from the first smithy on")
	_check(game.cargo.price(0, mail).total() < mail.cost.total() and game.cargo.price(1, mail).total() == mail.cost.total(), "and cheaper")
	game.economy.account(0).gold = 500.0
	game.economy.account(0).ore = 500.0
	game.economy.account(0).wood = 500.0
	_check(game.cargo.buy(0, mail) and is_equal_approx(game.economy.account(0).gold, 500.0 - game.cargo.price(0, mail).gold), "that is what they pay")


func test_elves_mend_by_themselves() -> void:
	_become(&"elves")
	var elf := _unit(&"soldier", 0, _open())
	var man := _unit(&"soldier", 1, _open() + Vector3(0, 0, 30))
	var ram := _unit(&"ram", 0, _open() + Vector3(0, 0, -20))
	for unit: Unit in [elf, man, ram]:
		unit.process_mode = Node.PROCESS_MODE_DISABLED
		unit.health.take_damage(20.0, 0)
	var were := [elf.health.current, man.health.current, ram.health.current]
	await _ticks(roundi((RecoverySystem.REST_DELAY - 1.0) * 30))
	_check(elf.health.current == were[0], "not right after a blow")
	await _ticks(120)
	_check(elf.health.current > were[0], "far from any keep")
	_check(man.health.current == were[1] and ram.health.current == were[2], "nobody else, and no ram")


func test_elves_are_hard_to_see() -> void:
	_become(&"elves")
	var elf := _unit(&"soldier", 0, _open())
	var man := _unit(&"soldier", 1, _open() + Vector3(0, 0, 30))
	for unit: Unit in [elf, man]:
		unit.set_sneaking(true)
	_check(elf.seen_from() < man.seen_from() * 0.7, "seen from %.1f, others from %.1f" % [elf.seen_from(), man.seen_from()])
	_check(elf.mover.speed > man.mover.speed * 1.2, "and quicker at it")


func test_elves_are_masters_of_traps() -> void:
	_become(&"elves")
	_check(game.traps.cost(0) < game.traps.cost(1) and game.traps.most(0) > game.traps.most(1), "cheap, and many of them")
	game.traps._add(_open(), 1)
	var elf := _unit(&"soldier", 0, _open() + Vector3(0, 0, 6))
	elf.issue_order(UnitOrder.move(_open() + Vector3(0, 0, -6)))
	await _ticks(180)
	_check(game.traps.count(1) == 1 and game.traps.traps[0].known.has(0) and elf.health.fraction() == 1.0, "they see it and step over it")
	game.traps.traps.clear()
	var harm: Array[int] = []
	for player_id in 2:
		var at := _open() + Vector3(0, 0, 15 + 20 * player_id)
		var victim := _unit(&"soldier", 1 - player_id, at)
		victim.process_mode = Node.PROCESS_MODE_DISABLED
		game.traps._add(at, player_id)
		game.traps._spring(game.traps.traps[-1], victim)
		harm.append(victim.squad.size - victim.squad.alive)
	_check(harm[0] > harm[1], "theirs are worse, %d and %d fall" % harm)


func test_woods_close_in_around_an_elder_tree() -> void:
	_become(&"elves")
	game.fog.enabled = false
	var keep := game._place_finished(&"keep", 0, Vector3(0, 0, 0))
	_check(keep.title() == "Elder Tree" and game._place_finished(&"keep", 1, Vector3(-40, 0, 40)).title() == "Keep", keep.title())
	var middle := keep.footprint.get_center()
	var other := game._place_finished(&"keep", 1, Vector3(40, 0, 40))
	var before := game.forest.count_near(middle, keep.build_radius() * ElderGroves.THICK_FROM)
	var inside := game.forest.count_near(middle, keep.build_radius() * ElderGroves.FROM)
	var all := game.forest.count()
	await _ticks(300)
	var grown := game.forest.count() - all
	_check(grown >= 10, "%d new trees" % grown)
	_check(game.forest.count_near(middle, keep.build_radius() * ElderGroves.FROM) <= inside, "not on the doorstep")
	var in_town := game.forest.count_near(middle, keep.build_radius() * ElderGroves.THICK_FROM) - before
	_check(in_town > 0 and in_town < grown * 0.8, "a few of them between the houses, %d of %d" % [in_town, grown])
	_check(game.groves._grown.has(keep.entity_id) and not game.groves._grown.has(other.entity_id), "only for Elves")
	for block: Forest.Block in game.forest._blocks.values():
		var seen: Dictionary[Array, bool] = {}
		for cell in block.indices:
			var slot := [game.forest.kind_of(cell), block.indices[cell]]
			_check(not seen.has(slot) and slot[1] < block.trees[slot[0]].instance_count, "each tree has a place of its own")
			seen[slot] = true
	# They are trees like any other.
	var young: Vector2i = game.forest._sprouted.keys()[0]
	_check(game.forest.chop(young, 1000.0) == ElderGroves.WOOD and not game.forest.has_tree(young), "to be felled")
	var saved: Dictionary = bytes_to_var(var_to_bytes(game.forest.save_state()))
	_check(saved.sprouted.size() == game.forest._sprouted.size() - 1, "and remembered")
	var kept: Vector2i = saved.sprouted.keys()[0]
	game.forest._wood.erase(kept)
	game.forest._sprouted.erase(kept)
	game.forest.load_state(saved)
	_check(game.forest.has_tree(kept), "after loading as well")


func _faction(id: StringName) -> Faction:
	for faction in game.factions:
		if faction.id == id:
			return faction
	return null


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)


## Somewhere without trees.
func _open() -> Vector3:
	for x in range(-20, 21, 4):
		var free := range(-6, 10).all(func(i: int) -> bool: return game.forest.count_near(Vector2(x, i * 5.0), 6.0) == 0)
		if free:
			return Vector3(x, 0, 0)
	return Vector3.ZERO
