class_name Bystander
extends Node3D
## Somebody with bones who belongs to no squad: who keeps a shop, sits in a tavern or stands in a great hall. They look
## around, blink, and talk now and then; see [FaceMood]. Looks towards -z, as figures do.

## Seconds between things they say, and how long each takes.
const QUIET := Vector2(4.0, 14.0)
const TALK := Vector2(1.0, 3.5)
const TALKING: Dictionary[StringName, StringName] = {&"Idle": &"Idle_Talking", &"Sitting_Idle": &"Sitting_Talking"}

var mood: FaceMood
var _face: Array = []
var _quiet := 0.0
## What they do, and what they do instead while they talk.
var _does := &"Idle"


## One of the kind [param data], as [param number] of [param id] looks. Who is given an [param outfit] wears that, in
## [param cloth].
static func of(data: UnitData, material: Material, id: int, number: int, outfit := &"", cloth := Color.WHITE, does := &"Idle") -> Bystander:
	var made := Bystander.new()
	var look := Features.roll(data, id, number)
	if outfit:
		look.shirt = cloth
		look.forearms = cloth
	var maker := RiggedSquad.new()
	maker.setup(null, data, material)
	maker.wear(look, outfit)
	var body := maker.portrait()
	maker.free()
	body.name = "Body"
	body.rotation.y = PI
	body.scale = RiggedSquad.size_of(data) * data.soldier_scale
	made.add_child(body)
	made._does = does
	made.mood = FaceMood.new(hash(Vector2i(id, number)))
	made._face = body.get_meta(&"face", [])
	made._quiet = QUIET.y * fmod(number * 0.37 + id * 0.11, 1.0)
	var player := RiggedSquad.player_of(body)
	player.play(does)
	player.seek(fmod((id + number) * 0.37, maxf(player.current_animation_length, 0.01)), true)
	return made


## From now on they do that.
func do(what: StringName) -> void:
	_does = what


## Whether they move at all, for when nobody is near to see it.
func set_awake(value: bool) -> void:
	set_process(value)
	player().active = value


func player() -> AnimationPlayer:
	return RiggedSquad.player_of(get_node(^"Body"))


func _process(delta: float) -> void:
	_quiet -= delta
	if _quiet <= 0.0:
		_quiet = randf_range(QUIET.x, QUIET.y)
		mood.talks = randf_range(TALK.x, TALK.y)
	mood.update(delta)
	var wanted := _does
	if mood.talks > 0.0 and TALKING.has(_does):
		wanted = TALKING[_does]
	var moves := player()
	if moves.current_animation != wanted:
		moves.play(wanted, RiggedSquad.BLEND * 2.0)
	mood.show_on(_face)
