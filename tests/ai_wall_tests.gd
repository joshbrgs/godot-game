extends MatchTest
## What computer players plan for their walls, built at once.


func start_match() -> void:
	var settings := MatchSettings.new()
	settings.size = 256
	settings.opponents = 1
	settings.map_seed = 3
	MatchSettings.current = settings
	map = preload("res://maps/realm.tscn")
	await super()


func test_ai_puts_a_rampart_towards_the_enemy() -> void:
	var ai := _ai()
	var walls := ai.economy.walls
	var home := ai.home().global_position
	_explore(home)
	_check(walls.next_ramparts().size() == 1, "a gate comes first")
	_build_all(ai)
	var ramparts := ai.buildings().filter(func(b: Building) -> bool: return b.data.is_rampart())
	_check(ramparts.size() >= 8, "most of a side (%d)" % ramparts.size())
	var thin := ai.buildings().filter(func(b: Building) -> bool: return b.data.is_wall and not b.data.is_rampart())
	_check(thin.size() > 20, "thin wall on the others (%d)" % thin.size())
	var towards := Vector3.ZERO - home
	var middle := Vector3.ZERO
	for rampart: Building in ramparts:
		middle += (rampart.global_position - home) / ramparts.size()
	_check(middle.normalized().dot(towards.normalized()) > 0.6, "facing the middle of the map")
	var kinds := {}
	for rampart: Building in ramparts:
		if rampart.upgrader.fitting():
			kinds[rampart.upgrader.fitting().id] = true
	_check(kinds.has(&"rampart_gate") and kinds.has(&"archer_post") and kinds.has(&"cauldron"), "with %s" % [kinds.keys()])
	_check(walls.next_fitting().is_empty() or not walls.next_fitting()[1].is_gate, "nothing is asked for twice")
	var posts := walls.posts()
	_check(posts.size() >= 4, "one can get up to %d sections" % posts.size())
	await _navmesh_settled()
	var goal := game.navigation.closest_point(Vector3.ZERO)
	var path := game.navigation.find_path(game.navigation.closest_point(home + middle * 0.6), goal, 1)
	_check(_flat_distance(path[-1], goal) < 2.0, "its owner gets out")


func test_ai_mans_its_rampart() -> void:
	var ai := _ai()
	# Nothing else to do for its army, such as driving neighbours off or fetching a tome.
	for thing: Node3D in game.entities.all_units() + game.entities.all_buildings():
		if thing.owner_id == game.neutral:
			game.entities.remove(thing.entity_id)
	game.tomes._tomes.clear()
	_explore(ai.home().global_position)
	_build_all(ai)
	await _navmesh_settled()
	game._spawn_row(game.archer, 1, ai.army._rally_point(), 6)
	await _until(func() -> bool: return _up(ai) >= 4, 40.0) # Two more came with the keep.
	_check(_up(ai) == 4, "half of its archers stand guard (%d)" % _up(ai))
	# Enemies outside bring up the others.
	var post := ai.economy.walls.posts()[0]
	var outwards := (post.global_position - ai.home().global_position) * Vector3(1, 0, 1)
	var facing := Vector3(signf(outwards.x), 0, 0) if absf(outwards.x) > absf(outwards.z) else Vector3(0, 0, signf(outwards.z))
	var enemy := game.entities.spawn_unit(game.soldier, 0, game.navigation.closest_point(post.global_position + facing * 10.0))
	enemy.stance = Unit.Stance.HOLD
	enemy.health.maximum = 90000.0
	enemy.health.current = 90000.0
	await _until(func() -> bool: return _up(ai) >= 6, 30.0)
	_check(_up(ai) >= 6, "nearly all of them (%d)" % _up(ai))
	_check(enemy.health.fraction() < 1.0, "and they shoot")


func _up(ai: AiPlayer) -> int:
	return ai.units().filter(func(u: Unit) -> bool: return u.data.line() == &"archer" and game.combat.is_on_wall(u.global_position)).size()


func _ai() -> AiPlayer:
	for node in game.get_children():
		if node is AiPlayer:
			return node
	return null


## Follows the plan until nothing is left to do, for free.
func _build_all(ai: AiPlayer) -> void:
	var walls := ai.economy.walls
	for i in 200:
		var fitting := walls.next_fitting()
		if fitting:
			fitting[0].upgrader.gain(fitting[1])
			fitting[0].refresh_stats()
			continue
		var stairs := walls.next_stairs()
		if stairs:
			_put(&"stairs", stairs[0], stairs[1])
			continue
		var ramparts := walls.next_ramparts()
		for cell in ramparts:
			_put(&"rampart", cell)
		if ramparts:
			continue
		var stretch := walls.next_stretch()
		if stretch.is_empty():
			return
		for cell in stretch:
			_put(&"wall", cell)
	_check(false, "the plan has an end")


func _put(id: StringName, cell: Vector2i, turns := 0) -> void:
	game.entities.spawn_building(game.get_building_data(id), 1, cell, turns).add_work(999.0)


func _explore(around: Vector3) -> void:
	game.fog.explore(1, around, 60.0)
	game.fog.update_all()
