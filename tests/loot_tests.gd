extends MatchTest
## Loot tables, and weapons with a name made of parts.


func test_tables_roll_what_they_say() -> void:
	var table := LootTable.new()
	var gold := LootEntry.new()
	gold.amount = Vector2(10, 10)
	table.always.append(gold)
	var nothing := LootEntry.new()
	nothing.kind = LootEntry.Kind.NOTHING
	table.entries.append(nothing)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	_check(table.roll(random, 2.0) == {gold = 20.0}, "what is always there, scaled, and nothing else")
	var taken := {}
	var names := {}
	for i in Relics.ALL.size() + 4:
		for item: Dictionary in DigSystem.RELICS.roll(random, 1.0, taken).get("weapons", []):
			_check(not names.has(item.name), "%s is only found once" % item.name)
			names[item.name] = true
	var rare := CargoSystem.GEAR.filter(func(g: GearData) -> bool: return g.is_rare()).size()
	_check(names.size() == Relics.ALL.size() + rare, "every one of them turns up in the end: %d" % names.size())
	_check(DigSystem.RELICS.roll(random, 1.0, taken).is_empty(), "and then there is nothing left")
	var bows := LootEntry.new()
	bows.kind = LootEntry.Kind.RELIC
	bows.relic_kind = AttackData.Kind.ARROW
	var blades := LootEntry.new()
	blades.kind = LootEntry.Kind.RELIC
	var either := LootTable.new()
	either.entries.assign([bows, blades])
	var only_blades := {}
	for each in Relics.ALL:
		if each.kind == AttackData.Kind.ARROW:
			only_blades[each.display_name] = true
	_check(either.roll(random, 1.0, only_blades).weapons[0].kind == AttackData.Kind.BLADE, "with every bow found, a blade instead")


func test_soldiers_have_more_than_gold() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var roll := LootRoll.new(random)
	roll.weapon = AttackData.Kind.ARROW
	var found := {}
	for i in 200:
		SpoilsSystem.KIT.roll_into(found, roll)
	_check(found.food > 50.0 and found.wood > 5.0 and found.ore > 5.0, "food and supplies: %s" % CargoSystem.describe(found))
	var weapons: Array = found.weapons.filter(func(w: Dictionary) -> bool: return not w.has("gear"))
	_check(weapons.size() > 3 and weapons.size() < found.weapons.size(), "arms, and armour too")
	_check(weapons.all(func(w: Dictionary) -> bool: return w.kind == AttackData.Kind.ARROW), "archers leave no swords")


func test_something_better_takes_the_place_of_a_common_weapon() -> void:
	await _clear()
	var squad := _unit(&"soldier", 0, Vector3.ZERO)
	game.digs.arm(squad, Relics.get_item(&"tempered_sword").item())
	_check(not game.digs.can_bear(squad, Relics.get_item(&"bearded_axe").item()), "one is as good as another")
	_check(game.digs.can_bear(squad, Relics.get_item(&"frostbrand").item()), "but not as good as one with a name")
	game.digs.arm(squad, Relics.get_item(&"frostbrand").item())
	_check(squad.relic.item == &"frostbrand" and game.spoils.heaps[0].haul.weapons[0].item == &"tempered_sword", "the old one is laid down")


func test_weapons_are_made_of_parts() -> void:
	await _clear()
	var wight := _unit(&"wight", game.neutral, Vector3(30, 0, 30))
	var plain := _unit(&"soldier", 1, Vector3(30, 0, 34))
	var bearer := _unit(&"soldier", 0, Vector3.ZERO)
	var before := bearer.attacker.damage_multiplier
	bearer.relic = Relics.get_item(&"widows_tooth").item()
	bearer.refresh_stats()
	_check(is_equal_approx(bearer.attacker.damage_multiplier, before * 1.45), "the Widow's Tooth only hits harder")
	_check(DigSystem.bane(bearer, wight, AttackData.Kind.BLADE) == 1.0, "and is no worse for the dead")
	bearer.relic = Relics.get_item(&"grave_oath").item()
	bearer.refresh_stats()
	_check(DigSystem.bane(bearer, wight, AttackData.Kind.BLADE) == 2.0 and DigSystem.bane(bearer, plain, AttackData.Kind.BLADE) == 1.0,
			"Grave Oath is made for the dead, and only them")
	_check(DigSystem.bane(bearer, wight, AttackData.Kind.ARROW) == 1.0, "only for its own kind of weapon")
	var rate := bearer.attacker.rate
	bearer.relic = Relics.get_item(&"wolfsong").item()
	bearer.refresh_stats()
	_check(is_equal_approx(bearer.attacker.rate, rate * 1.2), "Wolfsong is quick in the hand")
	var guard := bearer.averted(AttackData.Kind.BLADE)
	bearer.relic = Relics.get_item(&"old_mercy").item()
	bearer.refresh_stats()
	_check(is_equal_approx(bearer.averted(AttackData.Kind.BLADE), guard + 0.1), "Old Mercy turns blades aside")
	_check(Relics.of({name = "Frostbrand", kind = AttackData.Kind.BLADE}).id == &"frostbrand", "found by its name from an old save")
	var lost := Relics.of({name = "Mournblade", kind = AttackData.Kind.ARROW})
	_check(lost.kind == AttackData.Kind.ARROW and is_equal_approx(lost.damage(), DigSystem.WEAPON_BONUS), "one nobody knows does what they all did")
	_check(CargoSystem.describe_item(Relics.get_item(&"kingsbane").item()).contains("lords and captains"), "the screen tells what it does")


func test_gear_has_parts_too() -> void:
	await _clear()
	var unit := _unit(&"soldier", 0, Vector3.ZERO)
	var barrow := CargoSystem.get_gear(&"barrow_mail")
	unit.wear(GearData.Slot.ARMOR, barrow)
	unit.refresh_stats()
	var magic := unit.averted(AttackData.Kind.MAGIC)
	var ward := WardPart.new()
	ward.shares = {AttackData.Kind.MAGIC: 0.1}
	barrow.parts.append(ward)
	unit.refresh_stats()
	var warded := unit.averted(AttackData.Kind.MAGIC)
	var told := barrow.describe()
	barrow.parts.clear()
	_check(is_equal_approx(warded, minf(magic + 0.1, warded)) and warded > magic, "a part on armour wards as well")
	_check(told.contains("Wards off 10% of magic"), "and says so: %s" % told)


func test_neutrals_leave_their_hoard() -> void:
	await _clear()
	for heap in game.spoils.heaps.duplicate():
		game.spoils._remove(heap)
	var troll := _unit(&"troll", game.neutral, Vector3(20, 0, 20))
	var foe := _unit(&"soldier", 0, Vector3(-30, 0, -30)) # Too far to take any of it.
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	var purse := roundf(troll.data.cost.total() * SpoilsSystem.PURSE * (1.0 + SpoilsSystem.PER_RANK * troll.squad.rank))
	troll.health.take_damage(INF, foe.entity_id)
	await _ticks(2)
	_check(game.spoils.heaps.size() == 1 and game.spoils.heaps[0].haul.get("gold", 0.0) >= purse + 40.0,
			"more than its purse: %s" % (game.spoils.heaps[0].describe() if game.spoils.heaps else "nothing"))
	await _clear()
	for heap in game.spoils.heaps.duplicate():
		game.spoils._remove(heap)
	var mine := _unit(&"troll", 0, Vector3(-20, 0, -20))
	var most := roundf(mine.data.cost.total() * SpoilsSystem.PURSE * 2.0)
	mine.health.take_damage(INF, 0)
	await _ticks(2)
	var gold: float = game.spoils.heaps[0].haul.get("gold", 0.0) if game.spoils.heaps else 0.0
	_check(gold <= most, "only wild ones have a hoard")


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
