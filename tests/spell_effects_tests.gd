extends MatchTest
## How spells look, and the finer pictures up close.


func _effects() -> SpellEffects:
	return game.get_node("SpellEffects") as SpellEffects


func _unit(type_id: StringName, player: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), player, at)


func _specks() -> Array[GPUParticles3D]:
	var found: Array[GPUParticles3D] = []
	found.assign(_effects().find_children("*", "GPUParticles3D", true, false))
	return found


func test_fire_flies_and_bursts() -> void:
	await _clear()
	game.fog.enabled = false
	var caster := _unit(&"soldier", 0, Vector3(20, 0, 20))
	var target := game.navigation.closest_point(Vector3(20, 0, 8))
	game.combat.cast(caster, load("res://data/abilities/fireball.tres") as Ability, target)
	await _ticks(3)
	var trails := _specks().filter(func(specks: GPUParticles3D) -> bool: return specks.emitting and not specks.one_shot)
	_check(not trails.is_empty(), "it burns as it flies")
	_check(trails.all(func(specks: GPUParticles3D) -> bool: return not specks.local_coords), "and leaves its trail behind")
	await _ticks(40)
	_check(game.combat.spells_in_flight().is_empty(), "it has landed")
	var bursts := _specks().filter(func(specks: GPUParticles3D) -> bool: return specks.one_shot)
	_check(not bursts.is_empty(), "it bursts")
	_check(bursts.all(func(specks: GPUParticles3D) -> bool: return specks.global_position.distance_to(target) < 3.5),
			"where it lands")


func test_lightning_comes_from_the_sky() -> void:
	await _clear()
	game.fog.enabled = false
	var caster := _unit(&"soldier", 0, Vector3(20, 0, 20))
	var target := game.navigation.closest_point(Vector3(20, 0, 10))
	game.combat.cast(caster, load("res://data/abilities/thunderbolt.tres") as Ability, target)
	await _ticks(1)
	var highest := -INF
	for bolt: MeshInstance3D in _effects().find_children("*", "MeshInstance3D", true, false):
		var box := bolt.global_transform * bolt.get_aabb()
		highest = maxf(highest, box.end.y - target.y)
	_check(highest > 20.0, "the bolt reaches down from high up (%.1f)" % highest)


func test_arrows_are_not_spells() -> void:
	await _clear()
	game.fog.enabled = false
	var archer := _unit(&"archer", 0, Vector3(20, 0, 20))
	var mark := _unit(&"soldier", 1, Vector3(20, 0, 30))
	var shots: Array[AttackData] = []
	game.combat.launched.connect(func(attack: AttackData, _from: Vector3) -> void: shots.append(attack))
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([archer.entity_id]), mark.entity_id))
	await _until(func() -> bool: return not shots.is_empty(), 10.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not shots.is_empty() and shots[0].kind == AttackData.Kind.ARROW, "an arrow is loosed")
	_check(game.combat.multimesh.visible_instance_count > 0, "arrows are still drawn")
	_check(game.combat.spells_in_flight().is_empty(), "and are no spell")


func test_up_close_the_pictures_are_finer() -> void:
	var effects := Settings.effects
	var photographs := Settings.photographs
	Settings.photographs = 1
	Settings.effects = 1
	Settings.show_close(false)
	var far := Settings.ground_texture().get_width()
	Settings.show_close(true)
	var near := Settings.ground_texture().get_width()
	Settings.effects = 0
	Settings.show_close(true)
	var low := Settings.ground_texture().get_width()
	Settings.effects = effects
	Settings.photographs = photographs
	Settings.show_close(false)
	_check(far == 256, "from above, the light ones (%d)" % far)
	_check(near == 1024, "in person, the fine ones (%d)" % near)
	_check(low == 256, "but not when effects are Low (%d)" % low)
