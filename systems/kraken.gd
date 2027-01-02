class_name Kraken
extends Node3D
## What keeps ships from sailing off the map. Along the edge of the sea the water is too deep for anybody's good: who stays
## there is warned, and then something comes up around the ship and takes it down with everybody aboard. Those who only pass
## through on their way to somewhere else are left alone.

const INTERVAL := 10
## Seconds out there until the warning, and until it comes. Time in safe water counts back twice as fast.
const WARNS := 2.5
const COMES := 13.0
## How long it holds a ship before that breaks, and how long it takes to come up and go down.
const HOLDS := 6.0
const RISES := 1.6
const SINKS := 2.6
const ARMS := 6
const DEPTH := 10.0


class Grip:
	var boat_id := 0
	var at := Vector3.ZERO
	var age := 0.0
	## Seconds since it let go, or less than zero.
	var gone := -1.0
	var body: Node3D
	var arms: Array[MeshInstance3D] = []
	var head: MeshInstance3D


var grips: Array[Grip] = []

var _game: Match
## How long each boat has been out there, by unit id.
var _dared: Dictionary[int, float] = {}
var _warned: Dictionary[int, bool] = {}


func setup(game: Match) -> void:
	_game = game


## Whether that is further out than anybody should go.
func is_open_sea(at: Vector3) -> bool:
	return _game.water.is_open_sea(at)


func save_state() -> Dictionary:
	return {dared = _dared}


func load_state(state: Dictionary) -> void:
	_dared.assign(state.get("dared", {}))


func _physics_process(delta: float) -> void:
	for grip in grips:
		_hold(grip, delta)
	if Engine.get_physics_frames() % INTERVAL != 0 or not _game.terrain.has_coast():
		return
	var seconds := INTERVAL / float(Engine.physics_ticks_per_second)
	for player_id in _game.player_count:
		for boat in _game.entities.units_of(player_id):
			if boat.data.is_boat and not is_held(boat.entity_id):
				_watch(boat, seconds)
	for id: int in _dared.keys():
		if _game.entities.get_unit(id) == null:
			_dared.erase(id)
			_warned.erase(id)


func is_held(boat_id: int) -> bool:
	return grips.any(func(g: Grip) -> bool: return g.boat_id == boat_id)


func _watch(boat: Unit, seconds: float) -> void:
	var id := boat.entity_id
	if not is_open_sea(boat.global_position) or _is_passing(boat):
		if _dared.has(id):
			_dared[id] -= seconds * 2.0
			if _dared[id] <= 0.0:
				_dared.erase(id)
				_warned.erase(id)
		return
	_dared[id] = _dared.get(id, 0.0) + seconds
	if _dared[id] > WARNS and not _warned.has(id):
		_warned[id] = true
		EventBus.notice.emit(boat.owner_id, "The sea goes dark under the %s, and the gulls are gone. Turn back" % boat.data.display_name)
		if boat.owner_id == Match.LOCAL_PLAYER:
			Audio.play_at(&"creak", boat.global_position, 4.0)
	if _dared[id] > COMES:
		seize(boat)


## Whether it was sent somewhere that isn't out there.
func _is_passing(boat: Unit) -> bool:
	return boat.led() == null and boat.order != null and (boat.order.state == &"Attack" or not is_open_sea(boat.order.position))


func seize(boat: Unit) -> void:
	var grip := Grip.new()
	grip.boat_id = boat.entity_id
	grip.at = Vector3(boat.global_position.x, Terrain.WATER_LEVEL, boat.global_position.z)
	grip.body = Node3D.new()
	add_child(grip.body)
	grip.body.global_position = grip.at
	grip.body.rotation.y = boat.rotation.y
	var around := boat.data.radius + 1.6
	for i in ARMS:
		var arm := _part("kraken_arm")
		var turn := TAU * (i + 0.5) / ARMS
		arm.position = Vector3(sin(turn) * around, -DEPTH, cos(turn) * around * 1.35)
		arm.rotation.y = turn
		arm.scale = Vector3.ONE * (0.8 + 0.12 * (i * 2 % 3))
		grip.body.add_child(arm)
		grip.arms.append(arm)
	grip.head = _part("kraken_head")
	grip.head.position = Vector3(0, -DEPTH, around + 3.6)
	grip.body.add_child(grip.head)
	grip.body.visible = _game.fog.can_see(boat.owner_id, grip.at) and boat.owner_id == Match.LOCAL_PLAYER or _game.fog.can_see(Match.LOCAL_PLAYER, grip.at)
	grips.append(grip)
	EventBus.tell(boat.owner_id, "The kraken has the %s" % boat.data.display_name, EventBus.Weight.GRAVE)
	if grip.body.visible:
		Audio.play_at(&"growl", grip.at, 8.0)
		Audio.play_at(&"water", grip.at, 4.0)


func _part(named: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = load("res://art/models/units/%s.res" % named)
	part.material_override = _game.get_player_material(_game.neutral)
	return part


func _hold(grip: Grip, delta: float) -> void:
	grip.age += delta
	var boat := _game.entities.get_unit(grip.boat_id) if grip.gone < 0.0 else null
	if boat and not boat.health.is_dead():
		boat.clear_orders()
		boat.mover.stop()
		boat.global_position = Vector3(grip.at.x, boat.global_position.y, grip.at.z)
		if grip.age > RISES:
			boat.health.take_damage(boat.health.maximum / (HOLDS - RISES) * delta / maxf(1.0 - boat.health.protection, 0.05), 0)
	elif grip.gone < 0.0:
		grip.gone = 0.0
	if grip.gone >= 0.0:
		grip.gone += delta
		if grip.gone > SINKS:
			grip.body.queue_free()
			grips.erase.call_deferred(grip)
			return
	var up := smoothstep(0.0, RISES, grip.age) * (1.0 - smoothstep(0.0, SINKS, maxf(grip.gone, 0.0)))
	var closing := smoothstep(RISES, HOLDS, grip.age)
	for i in grip.arms.size():
		var arm := grip.arms[i]
		arm.position.y = lerpf(-DEPTH, 0.2 - 1.4 * closing, clampf(up * 1.3 - 0.06 * i, 0.0, 1.0))
		# They bend over the ship, each in its own time.
		arm.rotation.x = 0.1 * sin(grip.age * 2.3 + i * 1.7) - 0.34 * closing
		arm.rotation.z = 0.08 * sin(grip.age * 1.7 + i * 2.9)
	grip.head.position.y = lerpf(-DEPTH * 0.6, -0.5, up) + 0.15 * sin(grip.age * 1.3)
