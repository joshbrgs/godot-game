extends MatchTest
## Armour and shields: bought, found, handed out and worn.


func test_a_smithy_makes_armour() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-36, 0, -20))
	var smithy := game._place_finished(&"smithy", 0, Vector3(-20, 0, -14))
	var account := _riches(0)
	var squad := _unit(&"soldier", 0, Vector3(-20, 0, -8))
	var far := _unit(&"soldier", 0, Vector3(40, 0, 40))
	var gold := account.gold
	game.commands.submit(BuyGearCommand.new(0, &"mail", squad.entity_id))
	game.commands.submit(BuyGearCommand.new(0, &"barrow_mail", squad.entity_id))
	await _ticks(2)
	_check(squad.gear.is_empty() and account.gold >= gold, "a plain smithy can't make mail, and nobody can make what is old")
	game.commands.submit(BuyGearCommand.new(0, &"padded", squad.entity_id))
	game.commands.submit(BuyGearCommand.new(0, &"padded", far.entity_id))
	await _ticks(2)
	_check(squad.gear.get(GearData.Slot.ARMOR) == &"padded" and account.gold < gold - 90.0, "coats for those who are near")
	_check(far.gear.is_empty() and game.cargo.armoury(0).size() == 1, "and for others they go to the armoury")
	smithy.upgrader.finish_tier()
	game.commands.submit(BuyGearCommand.new(0, &"mail", squad.entity_id))
	await _ticks(2)
	_check(squad.gear.get(GearData.Slot.ARMOR) == &"mail", "a better smithy makes mail")
	_check(game.cargo.armoury(0).size() == 2, "and the old coats are kept")
	account.gold = 0.0
	game.commands.submit(BuyGearCommand.new(0, &"round_shield", squad.entity_id))
	await _ticks(2)
	_check(not squad.gear.has(GearData.Slot.SHIELD), "nothing is free")


func test_what_armour_does() -> void:
	await _clear()
	var archer := _unit(&"archer", 0, Vector3(0, 0, 0))
	var bare := archer.averted(AttackData.Kind.ARROW)
	var speed := archer.mover.speed
	_wear(archer, &"plate")
	_check(not archer.has_helmet(), "archers can't wear plate")
	_wear(archer, &"kite_shield")
	_check(archer.gear.is_empty(), "nor carry shields")
	_wear(archer, &"mail")
	_check(archer.has_helmet() and archer.averted(AttackData.Kind.ARROW) > bare + 0.15, "mail stops arrows and brings a helmet")
	_check(archer.mover.speed < speed, "and is heavy")
	archer.wear(GearData.Slot.ARMOR, null)
	_check(is_equal_approx(archer.mover.speed, speed) and is_equal_approx(archer.averted(AttackData.Kind.ARROW), bare) and not archer.has_helmet(), "all of it goes when it is taken off")
	var berserker := _unit(&"berserker", 0, Vector3(8, 0, 0))
	_wear(berserker, &"round_shield")
	_wear(berserker, &"plate")
	_check(not berserker.has_shield() and berserker.has_helmet(), "two axes leave no hand for a shield")
	var wizard := _unit(&"stormcaller", 0, Vector3(16, 0, 0))
	_wear(wizard, &"mail")
	_wear(wizard, &"padded")
	_check(wizard.gear.get(GearData.Slot.ARMOR) == &"padded", "wizards wear no iron")
	var troll := _unit(&"war_troll", 0, Vector3(24, 0, 0))
	_wear(troll, &"padded")
	_check(troll.gear.is_empty(), "and nothing fits a troll")


func test_blows_meet_armour() -> void:
	await _clear()
	var bare := _unit(&"militia", 0, Vector3(0, 0, 0))
	var clad := _unit(&"militia", 0, Vector3(0, 0, 12))
	_wear(clad, &"plate")
	_wear(clad, &"kite_shield")
	var foe := _unit(&"soldier", 1, Vector3(40, 0, 40))
	for unit: Unit in [bare, clad]:
		game.combat.hit(foe.data.attack, foe.entity_id, unit.health, 1.0)
	var lost := 1.0 - bare.health.fraction()
	_check(lost > 0.0 and is_equal_approx((1.0 - clad.health.fraction()) / lost, 1.0 - 0.32 - 0.09), "41% less from a blade")


func test_armour_changes_hands() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-20, 0, -20))
	var squad := _unit(&"soldier", 0, Vector3(-20, 0, -8))
	game.cargo.armoury(0).append_array([_item(&"oathwall"), _item(&"padded"), _item(&"padded")])
	game.commands.submit(EquipCommand.new(0, squad.entity_id, "The Oathwall"))
	game.commands.submit(EquipCommand.new(0, squad.entity_id, "Padded Coats"))
	await _ticks(2)
	_check(squad.gear.size() == 2 and game.cargo.armoury(0).size() == 1, "one of each, and one lot of coats is left")
	game.commands.submit(EquipCommand.new(0, squad.entity_id, "", GearData.Slot.ARMOR))
	await _ticks(2)
	_check(squad.gear.size() == 1 and game.cargo.armoury(0).size() == 2, "coats back, shields stay")
	game.commands.submit(EquipCommand.new(0, squad.entity_id, "Padded Coats"))
	await _ticks(2)
	var foe := _unit(&"soldier", 1, Vector3(-17, 0, -8))
	squad.health.take_damage(INF, foe.entity_id)
	await _ticks(3)
	# The coats are left on the ground if there is anything left of them, for whoever picks them up.
	_check(foe.gear.get(GearData.Slot.SHIELD) == &"oathwall", "they take the Oathwall")


func test_old_armour_lies_in_digs() -> void:
	await _clear()
	var site := game.digs.place(DigSite.Kind.BARROW, Vector3(24, 0, -24), 5)
	var camp := game._place_finished(&"dig_camp", 0, Vector3(16, 0, -24))
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for i in 60:
		game.digs._find_weapon(site, camp, random)
	var names := site.weapons.map(func(w: Dictionary) -> String: return w.name)
	_check("Barrow Mail" in names and "The Oathwall" in names, "both are down there")
	_check(names.all(func(n: String) -> bool: return names.count(n) == 1), "and there is one of each")
	_check("Barrow Mail" in CargoSystem.describe({weapons = site.weapons}), "a wagon says what it carries")


func test_a_captain_behind_a_better_shield() -> void:
	await _clear()
	var squad := _unit(&"soldier", 0, Vector3.ZERO)
	game.commands.submit(LeadCommand.new(0, squad.entity_id, true))
	await _ticks(3)
	var led := squad.led()
	var kind := AttackData.Kind.BLADE
	led._guards = true
	led._guarding = 1.0
	var foe := _unit(&"soldier", 1, Vector3.FORWARD.rotated(Vector3.UP, led._yaw) * 3.0)
	var before := led.let_through(kind, foe)
	_wear(squad, &"kite_shield")
	_check(led.let_through(kind, foe) < before, "less gets through, %.2f of %.2f" % [led.let_through(kind, foe), before])


func test_armour_is_saved_and_kept_by_lords() -> void:
	await _clear()
	var keep := game._place_finished(&"keep", 0, Vector3(-20, 0, -20))
	var squad := _unit(&"soldier", 0, Vector3(-20, 0, -8))
	squad.squad.restore(squad.squad.alive, 5000.0)
	_wear(squad, &"mail")
	var copy := _unit(&"soldier", 0, Vector3(0, 0, 20))
	copy.load_state(squad.save_state())
	_check(copy.has_helmet() and is_equal_approx(copy.averted(AttackData.Kind.ARROW), squad.averted(AttackData.Kind.ARROW)), "it is saved")
	keep.garrison.promote(squad)
	_check(keep.garrison.lord.gear == {GearData.Slot.ARMOR: &"mail"}, "a lord keeps it")
	game.lords.breach(keep, 0)
	await _ticks(2)
	var lords := game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.data.is_lord)
	_check(lords.size() == 1 and lords[0].has_helmet() and lords[0].gear.size() == 1, "and wears it in his last stand")


func test_ai_buys_armour_once_it_is_rich() -> void:
	await _clear_for_ai()
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	game._place_finished(&"smithy", 1, Vector3(-20, 0, -14))
	var squad := _unit(&"soldier", 1, Vector3(-20, 0, -8))
	game.economy.account(1).gold = 100.0
	ai._buy_gear()
	await _ticks(2)
	_check(squad.gear.is_empty(), "not from its last gold")
	_riches(1)
	ai._buy_gear()
	await _ticks(2)
	_check(squad.gear.size() == 1, "but from plenty")


func _riches(player_id: int) -> Account:
	var account := game.economy.account(player_id)
	for kind in 4:
		account.add(kind, 4000.0)
	return account


func _item(id: StringName) -> Dictionary:
	return CargoSystem.get_gear(id).item()


## If they can.
func _wear(unit: Unit, id: StringName) -> void:
	if game.digs.suits(unit, _item(id)):
		game.digs.arm(unit, _item(id))


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)


func test_led_in_person_gear_comes_from_the_smith() -> void:
	await _clear()
	var smithy := game._place_finished(&"smithy", 0, Vector3(-20, 0, -14))
	var account := _riches(0)
	var away := _unit(&"soldier", 0, smithy.global_position - smithy.front() * 9.0)
	game.commands.submit(LeadCommand.new(0, away.entity_id, true))
	await _ticks(3)
	var gold := account.gold
	game.commands.submit(BuyGearCommand.new(0, &"padded", away.entity_id))
	await _ticks(2)
	_check(account.gold >= gold and game.cargo.armoury(0).is_empty(), "not from round the back of the smithy")
	game.commands.submit(LeadCommand.new(0, away.entity_id, false))
	var facing := _unit(&"soldier", 0, Tradesfolk.spot(smithy) + smithy.front())
	game.commands.submit(LeadCommand.new(0, facing.entity_id, true))
	await _ticks(3)
	game.commands.submit(BuyGearCommand.new(0, &"padded", facing.entity_id))
	await _ticks(2)
	_check(account.gold < gold, "but from the smith, face to face")
	game.commands.submit(LeadCommand.new(0, facing.entity_id, false))
	await _ticks(2)
	gold = account.gold
	game.commands.submit(BuyGearCommand.new(0, &"padded", away.entity_id))
	await _ticks(2)
	_check(account.gold < gold, "from above the map, from anywhere")



func test_the_smith_has_bones_up_close() -> void:
	await _clear()
	var smithy := game._place_finished(&"smithy", 0, Vector3(-20, 0, -14))
	await _ticks(Tradesfolk.INTERVAL + 1)
	game.tradesfolk.forced = true
	await _ticks(Tradesfolk.NEAR_CHECK + 2)
	var stand := game.tradesfolk.get_child(0) as Node3D
	var person := stand.get_node_or_null(^"Near") as Node3D
	_check(person != null and person.visible and not person.find_children("*", "Skeleton3D", true, false).is_empty(), "a person with bones")
	_check(not (stand.get_node(^"Far") as Node3D).visible, "instead of the plain figure")
	_check(RiggedSquad.player_of(person).current_animation == &"Idle", "idling at the door")
	_check(not person.find_children("body_apron", "MeshInstance3D", true, false).is_empty(), "in the smith's apron")
	_check(stand.global_position.distance_to(Tradesfolk.spot(smithy)) < 1.0, "of their smithy")
	var market := game._place_finished(&"market", 0, Vector3(10, 0, -14))
	await _ticks(Tradesfolk.INTERVAL + Tradesfolk.NEAR_CHECK + 2)
	var merchant: Node3D = game.tradesfolk.get_children().filter(func(n: Node) -> bool: return n.get_meta(&"building") == market.entity_id)[0]
	_check(not merchant.find_children("body_padded", "MeshInstance3D", true, false).is_empty(), "the merchant in a coat")
	game.tradesfolk.forced = false
