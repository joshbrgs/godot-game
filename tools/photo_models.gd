extends SceneTree
## Photographs models close up in perspective, the way one sees them in first person, to judge how their surfaces look.
## Needs a real display, since it has to draw:
##   godot --path . -s res://tools/photo_models.gd -- <folder to write to> res://art/models/buildings/keep_1.res ...

const SIZE := Vector2i(1280, 800)
const BLUE := Color("4a7fd0")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("give a folder to write to and the meshes, after --")
		quit(1)
		return
	RenderingServer.global_shader_parameter_set(&"surfaces", load("res://art/textures/surfaces.png"))
	RenderingServer.global_shader_parameter_set(&"surfaces_shown", true)
	var stage := SubViewport.new()
	stage.size = SIZE
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	# Low and from the side, which shows relief the most, as in the morning and evening.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, -62, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.background_mode = Environment.BG_COLOR
	surroundings.environment.background_color = Color("8ea6bd")
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = Color(0.7, 0.78, 0.95)
	surroundings.environment.ambient_light_energy = 0.45
	surroundings.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(surroundings)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 200.0
	ground.mesh = plane
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color("5d6b3c")
	ground.material_override = earth
	stage.add_child(ground)
	var camera := Camera3D.new()
	camera.fov = 60.0
	stage.add_child(camera)
	var model := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/model.gdshader")
	material.set_shader_parameter(&"team_color", BLUE)
	model.material_override = material
	stage.add_child(model)

	await process_frame
	for path in args.slice(1):
		model.mesh = load(path)
		var box := model.mesh.get_aabb()
		var reach := maxf(box.size.x, maxf(box.size.y, box.size.z))
		var middle := box.get_center()
		# From head height off to one side, close enough that one face fills much of the picture.
		var eye := middle + Vector3(0.75, 0.0, 1.0).normalized() * reach * 1.05
		eye.y = maxf(1.7, middle.y * 0.6)
		camera.position = eye
		camera.look_at(middle + Vector3.UP * box.size.y * 0.1)
		await _save(stage, "%s/%s.png" % [args[0], path.get_file().get_basename()])
		# And as one walks past it: a few steps from its front, at eye height.
		camera.position = Vector3(middle.x + box.size.x * 0.25, 1.7, box.end.z + 3.5)
		camera.look_at(Vector3(middle.x - box.size.x * 0.1, 2.6, box.end.z))
		await _save(stage, "%s/%s_near.png" % [args[0], path.get_file().get_basename()])
	quit()


func _save(stage: SubViewport, file: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	stage.get_texture().get_image().save_png(file)
