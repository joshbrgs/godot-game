extends MatchTest
## Long simulated matches: run these with --fixed-fps.

const MINUTE := 60.0

var _winner := -99


func _init() -> void:
	map = SKIRMISH


func start_match() -> void:
	await super()
	_winner = -99
	if not EventBus.match_ended.is_connected(_on_match_ended):
		EventBus.match_ended.connect(_on_match_ended)


func test_ai_builds_an_economy_and_army() -> void:
	var ai := _ai()
	await _until(func() -> bool: return false, 8 * MINUTE)
	_check(ai.account().gold_income >= 2.5, "markets with customers (%s/s)" % ai.account().gold_income)
	_check(ai.account().ore_income > 0.7, "a mine in a good place (%s/s)" % ai.account().ore_income)
	_check(game.economy.worker_count(1) >= 6, "most of its workers (%d)" % game.economy.worker_count(1))
	var chopping := ai.units().filter(func(u: Unit) -> bool:
		return u.order and u.order.state == &"Gather" and u.order.kind == Account.Kind.WOOD)
	_check(chopping.size() > 0, "somebody is chopping wood")
	_check(ai.account().food_income > ai.account().food_upkeep and not ai.account().is_short, "enough to eat")
	_check(ai.account().gold >= 0.0 and ai.account().ore >= 0.0, "never in debt")
	_check(AiPlayer.strength(ai.units()) > 400.0, "army worth %d" % AiPlayer.strength(ai.units()))


func test_ai_beats_a_player_who_does_nothing() -> void:
	await _until(func() -> bool: return _winner != -99, 25 * MINUTE)
	_check(_winner == 1, "the AI finishes the job (%d)" % _winner)
	_check(_ai().time > _ai().first_attack_time, "but not before its first attack time")


func test_ai_defends_its_base() -> void:
	var ai := _ai()
	await _until(func() -> bool: return false, MINUTE)
	var raider := game.entities.spawn_unit(game.get("soldier"), 0, ai.home().approach_point(Vector3.ZERO, 5.0))
	var id := raider.entity_id
	raider.health.current = 5000.0 # Survives until the AI has had time to look.
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([id]), ai.home().entity_id))
	await _until(func() -> bool: return ai.army.under_attack, 10.0)
	_check(ai.army.under_attack, "notices the raid")
	raider.health.current = 50.0
	await _until(func() -> bool: return game.entities.get_unit(id) == null, 30.0)
	_check(game.entities.get_unit(id) == null, "kills the raider")
	await _until(func() -> bool: return not ai.army.under_attack, 5.0)
	_check(not ai.army.under_attack, "and calms down again")


func test_ai_recovers_from_losing_its_workers_and_market() -> void:
	var ai := _ai()
	await _until(func() -> bool: return false, MINUTE)
	for unit in ai.units():
		if unit.data.can_build():
			game.entities.remove(unit.entity_id)
	for building in ai.buildings():
		if building.data.income > 0.0:
			game.entities.remove(building.entity_id)
	# A market back at least, on top of what everyone gets.
	var back := EconomySystem.BASIC_INCOME + 1.5
	await _until(func() -> bool: return ai.account().gold_income >= back, 12 * MINUTE)
	_check(ai.account().gold_income >= back, "rebuilds (%s/s)" % ai.account().gold_income)


func test_two_ais_finish_a_match() -> void:
	var other := AiPlayer.new()
	other.player_id = 0
	game.add_child(other)
	game.diplomacy._ended[Vector2i(0, 1)] = INF # A truce would only make it longer; see the court tests.
	await _until(func() -> bool: return _winner != -99, 25 * MINUTE)
	print("  player %d won after %.1f minutes" % [_winner, other.time / MINUTE])
	_check(_winner >= 0, "someone wins")


func _ai() -> AiPlayer:
	return game.get_node("AiPlayer")


func _on_match_ended(winner: int) -> void:
	_winner = winner
