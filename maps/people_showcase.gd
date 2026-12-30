extends Node3D
## A row of Quaternius mannequins (Universal Animation Library, CC0) beside the sandbox armies, to judge how
## real people with bones look next to the procedural units, from above and in first person. A look test
## only: the mannequins are not units and nothing in the match knows about them.

const LIBRARY := preload("res://art/people/animations/ual/UAL1_Standard.glb")
## One mannequin per animation, left to right.
const SHOWN: Array[StringName] = [&"Idle", &"Walk", &"Jog_Fwd", &"Sword_Idle", &"Sword_Attack", &"Hit_Chest",
	&"Death01", &"Idle_Torch", &"Spell_Simple_Shoot"]
## Played once and held, then started again after this many seconds.
const ONCE: Array[StringName] = [&"Death01"]
const REPLAY_AFTER := 4.0
const SPACING := 1.6
## In front of the workers in sandbox.gd, facing the camera.
const ROW_CENTRE := Vector3(0, 0, 2)
const WALK_CENTRE := Vector3(-11, 0, 6)
const WALK_RADIUS := 3.0
const WALK_SPEED := 1.4

var _terrain: Terrain
var _walker: Node3D
var _walk_angle := 0.0


func _ready() -> void:
	var match_node := get_parent() as Match
	await match_node.ready
	_terrain = match_node.terrain
	for i in SHOWN.size():
		var x := (i - (SHOWN.size() - 1) / 2.0) * SPACING
		_add(SHOWN[i], ROW_CENTRE + Vector3(x, 0, 0), 0.0)
	_walker = _add(&"Walk", WALK_CENTRE + Vector3(WALK_RADIUS, 0, 0), 0.0)


func _process(delta: float) -> void:
	if _walker == null:
		return
	_walk_angle += WALK_SPEED / WALK_RADIUS * delta
	var spot := WALK_CENTRE + Vector3(cos(_walk_angle), 0, sin(_walk_angle)) * WALK_RADIUS
	_walker.position = _on_ground(spot)
	# Facing along the circle, counter to the angle's growth so it walks forwards.
	_walker.rotation.y = -_walk_angle


func _add(animation: StringName, spot: Vector3, facing: float) -> Node3D:
	var person := LIBRARY.instantiate() as Node3D
	add_child(person)
	person.position = _on_ground(spot)
	person.rotation.y = facing
	var player := person.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var clip := player.get_animation(animation)
	if animation in ONCE:
		clip.loop_mode = Animation.LOOP_NONE
		player.animation_finished.connect(func(_name: StringName) -> void:
			get_tree().create_timer(REPLAY_AFTER).timeout.connect(func() -> void: player.play(animation)))
	else:
		clip.loop_mode = Animation.LOOP_LINEAR
	player.play(animation)
	var label := Label3D.new()
	label.text = animation
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.004
	label.position.y = 2.15
	person.add_child(label)
	return person


func _on_ground(spot: Vector3) -> Vector3:
	return Vector3(spot.x, _terrain.height_at(spot.x, spot.z), spot.z)
