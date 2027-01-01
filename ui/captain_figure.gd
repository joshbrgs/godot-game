class_name CaptainFigure
extends SubViewportContainer
## The captain in the flesh on a page, dressed as they are now; see [method RiggedSquad.portrait].

## Where the camera stands, from their feet, facing them.
const EYE := Vector3(0.0, 1.05, 4.2)
const LOOK := Vector3(0.0, 0.9, 0.0)
## Dressing them again takes the body a moment after something is put on, so the figure is copied again after this.
const REDRESS := 0.35
const BACKGROUND := Color("101317")

## Holds the stage, its camera and its lights; stands where the captain stands, so that the shaders that darken
## what lies in the fog of war or the night see them as in sight.
var _set := Node3D.new()
var _model: Node3D
var _who: Unit
var _redress_in := 0.0
var _mood := FaceMood.new()


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var figure := SubViewport.new()
	figure.msaa_3d = Viewport.MSAA_4X
	figure.own_world_3d = true
	figure.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	add_child(figure)
	figure.add_child(_set)
	var eye := Camera3D.new()
	eye.fov = 30.0
	eye.current = true
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = BACKGROUND
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color("b8c0cc")
	eye.environment.ambient_light_energy = 0.35
	Settings.dress(eye.environment, true)
	eye.environment.fog_enabled = false
	eye.environment.volumetric_fog_enabled = false
	_set.add_child(eye)
	eye.transform = Transform3D(Basis.looking_at(LOOK - EYE), EYE)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 30, 0)
	key.light_energy = 1.3
	key.shadow_enabled = true
	_set.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.6
	rim.light_color = Color("ffd9a8")
	_set.add_child(rim)


## Shows [param who], or nobody if null.
func pose(who: Unit) -> void:
	_who = who
	_copy()
	_redress_in = REDRESS


func _process(delta: float) -> void:
	if is_instance_valid(_model) and is_visible_in_tree():
		_mood.update(delta)
		_mood.show_on(_model.get_meta(&"face", []))
	if _redress_in > 0.0 and is_visible_in_tree():
		_redress_in -= delta
		if _redress_in <= 0.0:
			_copy()


## As they are dressed now, turned a little towards the light.
func _copy() -> void:
	if _model:
		_model.queue_free()
		_model = null
	if not is_instance_valid(_who):
		return
	var rigs := _who.find_children("*", "RiggedSquad", true, false)
	if rigs.is_empty():
		return
	_set.position = _who.global_position
	_model = (rigs[0] as RiggedSquad).portrait()
	_model.rotation.y = 0.35
	_set.add_child(_model)
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	if players:
		var player := players[0] as AnimationPlayer
		player.play(&"Sword_Idle" if player.has_animation(&"Sword_Idle") else &"Idle")
		player.advance(0.0) # Not with their arms stretched out until the next frame.
