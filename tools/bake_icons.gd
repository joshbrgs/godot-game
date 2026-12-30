extends SceneTree
## Photographs every unit and building model for the interface. Run it after build_models.gd, with a
## real display, since it has to draw:
##   godot --path . -s res://tools/bake_icons.gd

const SIZE := 256
const BLUE := Color("4a7fd0")


func _initialize() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i.ONE * SIZE * 2
	stage.msaa_3d = Viewport.MSAA_4X
	stage.own_world_3d = true
	stage.transparent_bg = true
	# Or the camera would still be on its way from the last model.
	stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_energy = 1.1
	stage.add_child(sun)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = Color(0.7, 0.78, 0.95)
	surroundings.environment.ambient_light_energy = 0.5
	stage.add_child(surroundings)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	var model := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/model.gdshader")
	material.set_shader_parameter(&"team_color", BLUE)
	model.material_override = material
	stage.add_child(model)
	var tool := MeshInstance3D.new()
	tool.material_override = material
	tool.mesh = HandTools.in_hand(HandTools.PICK)
	model.add_child(tool)

	await process_frame
	# Only now: what draws people needs the autoloads, which are not there yet when this file is read.
	var people: RefCounted = load("res://tools/people_photographer.gd").new()
	# Names after "--" on the command line bake just those.
	var only := OS.get_cmdline_user_args()
	# Buildings made in Blender have a folder of their own, with a mesh for each tier standing alone (house_1_0) and
	# others for rows; their icons are named for the tier (house_1).
	for folder: String in ["units", "buildings", "buildings/house"]:
		var is_set := folder.count("/") > 0
		for file in ResourceLoader.list_directory("res://art/models/%s" % folder):
			var icon := file.get_basename().trim_suffix("_0") if is_set else file.get_basename()
			# Only meshes: a .glb from Blender beside them is a scene, and is baked into a .res of its own.
			if not file.ends_with(".res") or (is_set and not file.get_basename().ends_with("_0")) or (only and icon not in only):
				continue
			var data: Resource = people.data_of(icon) if folder == "units" else null
			if data:
				await people.photograph(stage, camera, model, data, icon, SIZE)
				continue
			model.show()
			model.mesh = load("res://art/models/%s/%s" % [folder, file])
			tool.visible = file.get_basename() == "worker"
			model.rotation_degrees.y = 215.0 if folder == "units" else -28.0
			camera.basis = Basis(Vector3.RIGHT, -0.42)
			# Fill the picture, going by how the model looks from there.
			var seen := AABB(camera.basis.inverse() * model.basis * model.mesh.get_faces()[0], Vector3.ZERO)
			for point in model.mesh.get_faces():
				seen = seen.expand(camera.basis.inverse() * model.basis * point)
			if tool.visible:
				seen = seen.merge(Transform3D(camera.basis.inverse() * model.basis) * tool.mesh.get_aabb())
			camera.size = maxf(seen.size.x, seen.size.y) * 1.06
			camera.position = camera.basis * (seen.get_center() + Vector3.BACK * 30.0)
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var image := stage.get_texture().get_image()
			image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			image.save_png("res://art/icons/%s/%s.png" % [folder.get_slice("/", 0), icon])
	quit()
