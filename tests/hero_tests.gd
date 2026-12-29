extends MatchTest
## Heroes: calling them, what they learn and wear, their spells, and what they do for others.


func start_match() -> void:
	map = SKIRMISH
	MatchSettings.current = MatchSettings.new()
	await super()


func end_match() -> void:
	MatchSettings.current = MatchSettings.new()
	await super()


func test_heroes_are_sound() -> void:
	for faction in game.factions:
		var data := faction.hero
		_check(data != null and data.hero != null and game.get_unit_data(data.id) == data, "%s has a hero" % faction.id)
		_check(data.icon != null and data.body_mesh != null and data.soldiers == 1, "%s has a look" % data.id)
		var kind := data.hero
		_check(kind.skills().size() > Hero.MAX_LEVEL, "%s can't learn everything" % kind.id)
		var ids := {}
		for skill in kind.skills():
			ids[skill.id] = true
			_check(skill.ability != null or not skill.effects.is_empty() or not skill.aura.is_empty(), "%s does something" % skill.id)
			_check(skill.description != "", "%s says what" % skill.id)
			if skill.ability:
				_check(skill.ability.icon != null and (skill.ability.is_spell() or skill.ability.duration > 0.0), "%s works" % skill.ability.id)
				_check(ResourceLoader.exists("res://art/sounds/%s_1.wav" % skill.ability.sound), "%s is heard" % skill.ability.id)
				if skill.ability.summons:
					_check(game.get_unit_data(skill.ability.summons.id) == skill.ability.summons, "%s are known" % skill.ability.summons.id)
		_check(ids.size() == kind.skills().size(), "skills differ")
		for slot: HeroItem.Slot in HeroItem.Slot.values():
			_check(game.heroes.items.any(func(i: HeroItem) -> bool: return i.slot == slot and i.suits(kind)), "%s can fill every slot" % kind.id)
	for item in game.heroes.items:
		_check(game.heroes.item(item.id) == item and not item.effects.is_empty() and item.cost.total() > 0, "%s is worth something" % item.id)


func test_heroes_have_to_be_called() -> void:
	await _with(&"empire")
	var keep := _keep()
	var hero := game.heroes.of(0)
	_rich()
	_check(game.heroes.on_offer(keep) == null, "not to any keep")
	keep.upgrader.finish_tier()
	keep.upgrader.finish_tier()
	_check(game.heroes.on_offer(keep) == hero.data and hero.data in keep.trainable(), "to a Citadel")
	var gold := game.economy.account(0).gold
	_add_homes()
	game.commands.submit(TrainCommand.new(0, keep.entity_id, &"knight"))
	await _ticks(2)
	_check(keep.producer.queue().size() == 1 and game.economy.account(0).gold < gold - 290.0, "for a price")
	game.commands.submit(TrainCommand.new(0, keep.entity_id, &"knight"))
	await _ticks(2)
	_check(keep.producer.queue().size() == 1, "only one")
	keep.producer._elapsed = 100.0
	await _until(func() -> bool: return game.heroes.unit_of(0) != null, 3.0)
	var unit := game.heroes.unit_of(0)
	_check(unit != null and hero.called and hero.name != "" and game.heroes.on_offer(keep) == null, "there they are")
	_check(not Garrison.may_enter(unit.data), "too good for a garrison")
	hero.experience = Hero.experience_for(3)
	hero.learn(0.0)
	unit.health.take_damage(100000.0, 0)
	await _ticks(2)
	_check(game.heroes.unit_of(0) == null and hero.level == 3, "a fall costs no levels")
	keep.upgrader.tier = 1
	_check(game.heroes.on_offer(keep) == hero.data and hero.price().gold == 450, "but the next call costs more, to any keep")


func test_taverns_bring_heroes() -> void:
	await _with(&"elves")
	game._place_finished(&"wayside_tavern", game.neutral, Vector3(0, 0, 0))
	var tavern: Building = game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.id == &"wayside_tavern" and b.owner_id == game.neutral)[-1]
	_check(game.heroes.on_offer(tavern) == null, "not for bandits")
	game.entities.change_owner(tavern, 0)
	_check(game.heroes.on_offer(_newest_building()) == game.heroes.of(0).data, "for whoever takes it")


func test_heroes_learn() -> void:
	await _with(&"empire")
	await _clear()
	var hero := game.heroes.of(0)
	var unit := _unit(&"knight", 0, Vector3.ZERO)
	_learn(&"destrier")
	await _ticks(2)
	_check(hero.skills.is_empty(), "one after the other")
	_learn(&"plate_harness")
	_learn(&"second_wind")
	await _ticks(2)
	_check(hero.skills.size() == 1 and is_equal_approx(unit.averted(AttackData.Kind.BLADE), 0.3), "one point, one skill")
	var victim := _unit(&"rider", 1, Vector3(3, 0, 0))
	var health := unit.health.maximum
	game.combat.hit(unit.data.attack, unit.entity_id, victim.health, 1000.0)
	_check(hero.experience > 100.0 and unit.squad.rank == 0, "from what they defeat")
	var soldier := _unit(&"soldier", 0, Vector3(5, 0, 0))
	var before := hero.experience
	game.combat.hit(soldier.data.attack, soldier.entity_id, _unit(&"rider", 1, Vector3(6, 0, 0)).health, 1000.0)
	_check(is_equal_approx(hero.experience, before + victim.data.cost.total() * 0.5) and soldier.squad.experience > 100.0, "and half of what others nearby do")
	game.heroes.reward(unit, 100000.0)
	_check(hero.level == Hero.MAX_LEVEL and hero.points() == Hero.MAX_LEVEL - 1, "up to a point")
	_check(unit.health.maximum > health * 1.35 and unit.attacker.damage_multiplier > 1.35, "stronger each time")


func test_heroes_inspire() -> void:
	await _with(&"vikingr")
	await _clear()
	var near := _unit(&"shieldmaiden", 0, Vector3(4, 0, 0))
	var other := _unit(&"rider", 0, Vector3(-4, 0, 0))
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 9))
	enemy.stance = Unit.Stance.HOLD
	var damage := near.attacker.damage_multiplier
	var leader := _unit(&"warlock", 0, Vector3.ZERO)
	for unit: Unit in [near, other, leader]:
		unit.stance = Unit.Stance.HOLD
	await _ticks(17)
	_check(is_equal_approx(near.attacker.damage_multiplier, damage + 0.1) and other.aura.size() == 1, "those of their kind")
	_check(is_equal_approx(other.attacker.damage_multiplier, 1.0) and enemy.aura.is_empty(), "and nobody else")
	leader.global_position = Vector3(40, 0, 0)
	await _ticks(17)
	_check(is_equal_approx(near.attacker.damage_multiplier, damage), "only while they are there")


func test_spells_hurt_enemies_where_aimed() -> void:
	await _with(&"vikingr")
	await _clear()
	var warlock := _hero(&"warlock", [&"thunderbolt", &"stormblood", &"northern_wrath"])
	var near := _target(1, Vector3(0, 0, -11))
	var beside := _target(1, Vector3(2, 0, -11))
	var far := _target(1, Vector3(10, 0, -11))
	var friend := _target(0, Vector3(0, 0, -12))
	await _ticks(4)
	_cast(warlock, &"thunderbolt", near.global_position)
	await _ticks(2)
	_check(near.health.fraction() < 1.0 and beside.health.fraction() < 1.0, "a group at once")
	_check(far.health.fraction() == 1.0 and friend.health.fraction() == 1.0, "nobody else")
	_check(not warlock.can_use(warlock.known_ability(&"thunderbolt")) and warlock.wait_for(warlock.known_ability(&"thunderbolt")) < 17.5, "then it has to rest, but not as long")
	var spot := warlock.aim(warlock.known_ability(&"thunderbolt"), Vector3(0, 0, -100))
	_check(is_equal_approx(_flat_distance(spot, warlock.global_position), 13.0), "as far as it reaches")
	var before := near.health.current
	_cast(warlock, &"northern_wrath", near.global_position)
	await _until(func() -> bool: return near.health.current < before - 20.0, 4.0)
	_check(near.health.current < before - 20.0, "ice falls from the sky")
	_check(friend.health.fraction() == 1.0, "and spares friends")


func test_summoned_help_for_a_while() -> void:
	await _with(&"vikingr")
	await _clear()
	var warlock := _hero(&"warlock", [&"spirit_wolves"])
	var population := game.economy.population(0)
	_cast(warlock, &"spirit_wolves")
	await _ticks(2)
	var wolves := game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.data.id == &"spirit_wolf")
	_check(wolves.size() == 2 and game.economy.population(0) == population, "two packs, who need no home")
	_check(not Garrison.may_enter(wolves[0].data), "nor a post")
	await _until(func() -> bool: return _ids(&"spirit_wolf").is_empty(), 42.0)
	_check(_ids(&"spirit_wolf").is_empty(), "gone again")


func test_healing_and_frenzy() -> void:
	await _with(&"elves")
	await _clear()
	var archer := _hero(&"master_archer", [&"fleet_foot", &"healing_spring"])
	var friend := _unit(&"rider", 0, Vector3(4, 0, 0))
	friend.health.restore(friend.health.maximum * 0.4)
	archer.health.restore(archer.health.maximum * 0.4)
	await _ticks(4)
	_cast(archer, &"healing_spring")
	await _ticks(2)
	_check(archer.health.fraction() > 0.69 and archer.health.fraction() < 0.95, "the hero, once (%.2f)" % archer.health.fraction())
	_check(friend.health.fraction() >= 0.69 or game.get_unit_data(&"rider") != friend.data, "and friends")
	await _with(&"vikingr")
	await _clear()
	var warlock := _hero(&"warlock", [&"blood_rune", &"blood_frenzy"])
	var speed := warlock.mover.speed
	_cast(warlock, &"blood_frenzy")
	await _ticks(2)
	_check(warlock.mover.speed > speed * 1.15 and warlock.attacker.rate > 1.5, "faster for a while")


func test_assassins_go_unseen() -> void:
	await _with(&"goblins")
	await _clear()
	var knife := _hero(&"assassin", [&"vanish", &"soft_boots", &"shadowstep"])
	var guard := _unit(&"soldier", 1, Vector3(0, 0, -5))
	game.fog.update_all()
	await _ticks(4)
	_check(game.combat.find_target(1, guard.global_position, 10.0) == knife.health, "seen at first")
	_cast(knife, &"vanish")
	await _ticks(2)
	_check(knife.is_hidden() and game.combat.find_target(1, guard.global_position, 10.0) == null, "then not")
	_check(not game.fog.is_known(1, knife.health) and game.fog.is_known(0, knife.health), "except by friends")
	game.commands.submit(AttackCommand.new(1, PackedInt32Array([guard.entity_id]), knife.entity_id))
	await _ticks(20)
	_check(knife.health.fraction() == 1.0 and knife.is_hidden(), "nobody can touch them")
	guard.health.set_maximum(5000.0)
	var before := guard.health.current
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([knife.entity_id]), guard.entity_id))
	await _until(func() -> bool: return not knife.is_hidden(), 5.0)
	_check(not knife.is_hidden() and before - guard.health.current > knife.data.attack.damage * 4.0, "until the first blow, which counts")
	knife._waits.clear()
	_cast(knife, &"vanish")
	await _ticks(2)
	knife.health.take_damage(1.0, guard.entity_id)
	_check(not knife.is_hidden(), "a scratch gives them away")


func test_leaping() -> void:
	await _with(&"orcs")
	await _clear()
	var chief := _hero(&"warchief", [&"skull_leap"])
	var victim := _target(1, Vector3(0, 0, -9))
	await _ticks(4)
	_cast(chief, &"skull_leap", victim.global_position)
	await _ticks(2)
	_check(_flat_distance(chief.global_position, Vector3(0, 0, -9)) < 2.0, "there at once")
	_check(victim.health.fraction() < 1.0, "with a bang")
	await _with(&"riven")
	await _clear()
	var wizard := _hero(&"wizard", [&"open_rift", &"blink", &"fireball"])
	_cast(wizard, &"blink", Vector3(60, 0, 0))
	await _ticks(2)
	_check(absf(_flat_distance(wizard.global_position, Vector3.ZERO) - 16.0) < 1.5, "as far as it reaches")
	victim = _target(1, wizard.global_position + Vector3(0, 0, -10))
	await _ticks(4)
	_cast(wizard, &"fireball", victim.global_position)
	await _until(func() -> bool: return victim.health.fraction() < 1.0, 3.0)
	_check(victim.health.fraction() < 1.0, "fire flies")


func test_heroes_go_shopping() -> void:
	await _with(&"empire")
	var keep := _keep()
	var hero := game.heroes.of(0)
	var knight := _unit(&"knight", 0, keep.global_position + Vector3(30, 0, 0))
	_rich()
	var stock := game.heroes.stock(keep)
	_check(stock.size() == 2 and stock.all(func(i: HeroItem) -> bool: return i.tier == 1 and i.suits(hero.kind())), "plain things at first")
	_buy(keep, &"garrison_sword")
	await _ticks(2)
	_check(hero.items.is_empty() and game.heroes.shop_near(0) == null, "one has to go there")
	knight.global_position = keep.approach_point(knight.global_position, 2.0)
	_check(game.heroes.shop_near(0) == keep, "there it is")
	var damage := knight.attacker.damage_multiplier
	_buy(keep, &"garrison_sword")
	await _ticks(2)
	_check(hero.items[HeroItem.Slot.WEAPON].id == &"garrison_sword" and is_equal_approx(knight.attacker.damage_multiplier, damage + 0.12), "sharper")
	_buy(keep, &"dawnbringer")
	_buy(keep, &"yew_longbow")
	await _ticks(2)
	_check(hero.items[HeroItem.Slot.WEAPON].id == &"garrison_sword", "only what is on offer")
	keep.upgrader.finish_tier()
	var gold := game.economy.account(0).gold
	_buy(keep, &"officer_s_longsword")
	await _ticks(2)
	_check(hero.items[HeroItem.Slot.WEAPON].tier == 2 and absf(game.economy.account(0).gold - (gold - 350.0 + 60.0)) < 5.0, "and trades in the old one")
	game._place_finished(&"market", 0, Vector3(20, 0, 20))
	var market := _newest_building()
	var today := game.heroes.stock(market)
	_check(today.size() == HeroSystem.MARKET_GOODS and today == game.heroes.stock(market), "a few things")
	game.time_played += DayNight.DAY_LENGTH
	_check(today != game.heroes.stock(market), "others tomorrow")


func test_camps_hide_treasure() -> void:
	await _with(&"empire")
	await _clear()
	var hero := game.heroes.of(0)
	game.heroes.find_treasure(0, Vector3.ZERO)
	_check(hero.items.is_empty(), "nobody there to look")
	_unit(&"knight", 0, Vector3.ZERO)
	game.heroes.find_treasure(0, Vector3.ZERO)
	_check(hero.items.size() == 1, "something to wear")
	for i in 40:
		game.heroes.find_treasure(0, Vector3.ZERO)
	var gold := game.economy.account(0).gold
	game.heroes.find_treasure(0, Vector3.ZERO)
	_check(is_equal_approx(game.economy.account(0).gold, gold + HeroSystem.FOUND_GOLD), "or else gold")


func test_heroes_survive_saving() -> void:
	await _with(&"vikingr")
	await _clear()
	var warlock := _hero(&"warlock", [&"blood_rune", &"blood_frenzy", &"spirit_wolves"])
	game.heroes.equip(game.heroes.of(0), game.heroes.item(&"amber_ring"))
	_cast(warlock, &"spirit_wolves")
	_cast(warlock, &"blood_frenzy")
	await _ticks(30)
	var name_before := game.heroes.of(0).name
	var maximum := warlock.health.maximum
	var state: Dictionary = bytes_to_var(var_to_bytes(game.save_state()))
	game.queue_free()
	await get_tree().process_frame
	MatchSave.pending = state
	await super.start_match()
	var hero := game.heroes.of(0)
	var unit := game.heroes.unit_of(0)
	_check(hero.name == name_before and hero.level == 6 and hero.skills.size() == 3 and hero.items.size() == 1, "all they are")
	_check(unit != null and is_equal_approx(unit.health.maximum, maximum), "as strong as before")
	_check(unit.active and unit.active.id == &"blood_frenzy" and unit.ability_left > 9.0 and unit.ability_left < 11.5, "still raging")
	_check(unit.wait_for(unit.known_ability(&"spirit_wolves")) > 50.0, "still waiting for the wolves")
	var wolf := game.entities.get_unit(_ids(&"spirit_wolf")[0])
	_check(wolf._age > 0.9, "whose time runs on")


func test_ai_uses_its_hero() -> void:
	await _with(&"empire")
	var ai := game.ai_players()[0]
	ai.set_physics_process(false)
	var hero := game.heroes.of(1)
	var home := ai.home()
	var unit := _unit(hero.data.id, 1, home.approach_point(Vector3.ZERO, 2.0))
	game.economy.account(1).refund(home.data.cost, 3.0)
	game.economy.account(1).ore = 500.0
	game.heroes.reward(unit, 100000.0)
	for i in 8:
		ai.hero.think()
		await _ticks(2)
	_check(hero.skills.size() == Hero.MAX_LEVEL, "learns all it can")
	_check(hero.items.size() >= 2, "and dresses for war (%d)" % hero.items.size())
	for i in 4:
		var enemy := _unit(&"soldier", 0, unit.global_position + Vector3(i - 1.5, 0, 5))
		enemy.stance = Unit.Stance.HOLD
		enemy.health.set_maximum(5000.0)
	unit.health.restore(unit.health.maximum * 0.5)
	game.fog.update_all()
	await _ticks(4)
	for i in 12:
		ai.army.use_abilities([unit])
		await _ticks(2)
	_check(unit._waits.size() >= 1, "and uses what it knows (%s)" % [unit._waits.keys()])


func test_player_aims_with_the_same_key() -> void:
	await _with(&"vikingr")
	await _clear()
	var warlock := _hero(&"warlock", [&"thunderbolt", &"stormblood", &"northern_wrath", &"spirit_wolves"])
	controller.select_hero()
	_check(controller.is_hero_selected(), "one key to find them")
	controller.use_abilities()
	_check(controller.aiming == PlayerController.Aim.ABILITY and controller.aimed_ability.id == &"thunderbolt", "aims first")
	controller.use_abilities()
	_check(controller.aimed_ability.id == &"northern_wrath", "then the next")
	controller.use_abilities()
	await _ticks(2)
	_check(controller.aiming == PlayerController.Aim.NONE and not _ids(&"spirit_wolf").is_empty(), "and what needs no aim happens at once")
	_check(warlock.can_use(warlock.known_ability(&"thunderbolt")), "nothing is wasted")


func _keep() -> Building:
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == 0 and b.data.is_base)[0]


func _rich() -> void:
	var account := game.economy.account(0)
	account.gold = 5000.0
	account.ore = 5000.0
	account.wood = 5000.0
	account.food = 5000.0


func _learn(skill: StringName) -> void:
	game.commands.submit(LearnSkillCommand.new(0, skill))


func _buy(building: Building, item: StringName) -> void:
	game.commands.submit(BuyItemCommand.new(0, building.entity_id, item))


## At the highest level, with those skills.
func _hero(type_id: StringName, skills: Array[StringName]) -> Unit:
	var unit := _unit(type_id, 0, Vector3.ZERO)
	unit.stance = Unit.Stance.HOLD
	var hero := game.heroes.of(0)
	hero.learn(100000.0)
	for skill in skills:
		game.heroes.learn(hero, hero.kind().skill(skill))
	unit.health.restore(unit.health.maximum)
	return unit


## Someone who can take a lot, and does nothing.
func _target(player: int, at: Vector3) -> Unit:
	var unit := _unit(&"worker", player, at)
	unit.health.set_maximum(5000.0)
	return unit


func _cast(unit: Unit, ability: StringName, at := Vector3.INF) -> void:
	game.commands.submit(AbilityCommand.new(0, PackedInt32Array([unit.entity_id]), ability, at))


func _unit(type_id: StringName, player: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), player, at)


func _with(faction: StringName) -> void:
	game.queue_free()
	await get_tree().process_frame
	MatchSettings.current.faction = faction
	await super.start_match()
