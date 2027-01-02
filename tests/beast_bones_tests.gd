extends MatchTest
## Beasts on their bones: see BeastBones, BeastBody and BeastPack.


func test_every_beast_has_bones() -> void:
	for name: StringName in BeastBones.ALL.keys() + BeastBones.LIKE.keys():
		_check(BeastBones.of_mesh(load(BeastBones.source_of(name)) as Mesh) == name, "%s has" % name)
		var mesh := load(BeastBones.FOLDER % name) as ArrayMesh
		var weights: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS]
		_check(weights.size() == mesh.surface_get_array_len(0) * 4, "and every point of it hangs on them")
	_check(BeastPack.model_of(game.soldier) == &"", "but people have their own")


func test_feet_stay_where_they_are_put() -> void:
	await _frames(1)
	for model: StringName in [&"wolf", &"hollow_hart", &"mossback", &"cockatrice"]:
		var body := _beast(model)
		body.velocity = Vector3(0, 0, -1.6)
		for i in 60:
			_walk(body)
		# The lowest foot is the one it stands on, and that doesn't slide.
		var slid := 0.0
		var gone := 0.0
		var before := _feet(body)
		for i in 60:
			_walk(body)
			gone += 1.6 / 60.0
			var now := _feet(body)
			var least := INF
			for k in now.size():
				least = minf(least, (now[k] - before[k]).length())
			slid += least
			before = now
		_check(slid < gone * 0.06, "%s slides %.2f m in %.1f" % [model, slid, gone])
		body.free()


func test_they_fall_down_dead() -> void:
	await _frames(1)
	for model: StringName in BeastBones.ALL:
		var body := _beast(model)
		for i in 10:
			body.advance(1.0 / 30.0)
		var high := _height(body)
		body.dying = true
		for i in 120:
			body.advance(1.0 / 30.0)
		var over := body.skeleton.get_bone_global_pose(0).basis.y.y < -0.9
		_check(over or _height(body) < high * 0.76, "%s lies there (%.2f of %.2f)" % [model, _height(body), high])
		_check(_lowest(body) > -0.13 * high, "%s is not under the ground (%.2f)" % [model, _lowest(body)])
		body.free()


func test_up_close_wolves_are_on_bones() -> void:
	await _clear()
	var wolves := game.entities.spawn_unit(load("res://data/units/wolf.tres") as UnitData, game.neutral, Vector3.ZERO)
	var squad := wolves.squad
	_check(squad.pack() != null and not squad.pack().is_shown(), "no camera is near")
	squad.pack().forced = true
	await _frames(2)
	_check(squad.pack().is_shown() and squad.layers == 0, "drawn instead of the blocks")
	_check(squad.pack().body(1).position.is_equal_approx(squad.member(1).origin), "each where the squad puts it")
	wolves.issue_order(UnitOrder.move(Vector3(0, 0, -20)))
	await _ticks(40)
	_check(squad.pack().body(0).velocity.z < -2.0, "it knows that it runs (%s)" % squad.pack().body(0).velocity)
	squad.pack().raise(1.0, 0)
	var corpse := squad.figure(2)
	_check(corpse != null and corpse.has_meta(&"falls_itself"), "the dead fall down by themselves")
	corpse.free()


func test_riders_and_their_mounts_fall() -> void:
	await _clear()
	var knights := game.entities.spawn_unit(load("res://data/units/knight.tres") as UnitData, 0, Vector3.ZERO)
	knights.squad.rig().forced = true
	await _frames(3)
	_check(knights.squad.is_rigged() and knights.squad.rig().steed(2) != null, "knights and chargers on bones")
	game.reactions._on_mount_killed(knights, 1)
	var mount := game.reactions.bodies.back() as Node3D
	_check(mount.has_meta(&"falls_itself") and mount.get_child(0) is BeastBody, "a charger that falls down by itself")
	var rider := knights.squad.figure(0)
	_check(rider.has_meta(&"falls_itself"), "and so does a knight")
	rider.free()
	game.mounts.add(&"stag", 0, Vector3(4, 0, 4), Vector3(4, 0, 4))
	await _frames(3)


func _beast(model: StringName) -> BeastBody:
	var body := BeastBody.new()
	body.setup(model, null, 3)
	game.add_child(body)
	return body


func _walk(body: BeastBody) -> void:
	body.position += body.velocity / 60.0
	body.advance(1.0 / 60.0)


func _feet(body: BeastBody) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for i in body.skeleton.get_bone_count():
		if body.skeleton.get_bone_name(i).begins_with("foot"):
			found.append(body.position + body.skeleton.get_bone_global_pose(i).origin)
	return found


func _height(body: BeastBody) -> float:
	return body.skeleton.get_bone_global_pose(body.skeleton.find_bone("chest")).origin.y


func _lowest(body: BeastBody) -> float:
	var least := INF
	for i in body.skeleton.get_bone_count():
		least = minf(least, body.skeleton.get_bone_global_pose(i).origin.y)
	return least


func _frames(count: int) -> void:
	for i in count:
		await game.get_tree().process_frame
