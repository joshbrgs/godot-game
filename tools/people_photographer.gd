extends RefCounted
## Takes the pictures of those units that have bodies with bones, for tools/bake_icons.gd.


## The kind of unit it is a picture of, if those have bodies with bones: then they are photographed instead of the blocks.
func data_of(icon: String) -> UnitData:
	var path := "res://data/units/%s.tres" % icon
	var data: UnitData = load(path) if ResourceLoader.exists(path) else null
	return data if data and data.rig and not data.rig_spirit and not data.is_cavalry() else null


func photograph(stage: SubViewport, camera: Camera3D, model: MeshInstance3D, data: UnitData, icon: String, size: int) -> void:
	model.hide()
	var alone: UnitData = data.duplicate()
	alone.soldiers = 1
	alone.soldier_scale = 1.0
	var place := Node3D.new()
	place.rotation_degrees.y = 205.0
	stage.add_child(place)
	var health := Health.new()
	place.add_child(health)
	var squad := Squad.new()
	place.add_child(squad)
	squad.setup(alone, health, model.material_override)
	squad.rig().forced = true
	if icon == "worker":
		squad.hold(HandTools.in_hand(HandTools.PICK))
	for i in 6:
		await stage.get_tree().process_frame
	# From the knees up, so that one can see who it is on a small picture.
	var tall := Squad.TALLEST * data.rig_build.y
	camera.basis = Basis(Vector3.RIGHT, -0.12)
	camera.size = tall * 0.82
	camera.position = Vector3(0, tall * 0.68, 0) + camera.basis * Vector3.BACK * 30.0
	for i in 3:
		await stage.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := stage.get_texture().get_image()
	image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	image.save_png("res://art/icons/units/%s.png" % icon)
	place.queue_free()
