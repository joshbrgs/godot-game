class_name Ravens
extends Node3D
## The birds of an aviary. One sends them somewhere like one sets a rally point: they fly there, high above everybody's reach, circle for
## a while, and their player sees what they see. Then they come home to rest. Better aviaries have more of them, which stay longer.
## And as long as one stands, a captain's orders reach every section, however far off; see [CaptainOrders].

enum Doing { RESTING, GOING, WATCHING, RETURNING }

const PACE := 17.0
const HEIGHT := 13.0
const CLIMBS := 7.0
const CIRCLE := 8.0
## How far they see, and for how long they stay, by the tier of the aviary.
const SEES := 24.0
const STAYS: Array[float] = [75.0, 120.0]
const RESTS := 40.0
const PERCH := 7.0
const FLAP := 11.0


class Bird:
	var home := 0
	var doing := Doing.RESTING
	var at: Vector3
	var to: Vector3
	## Seconds of watching or resting that are left.
	var left := 0.0
	var turned := 0.0
	var node: Node3D


var birds: Array[Bird] = []

var _game: Match
var _feathers := StandardMaterial3D.new()


func setup(game: Match) -> void:
	_game = game
	_feathers.albedo_color = Color("2b2d3a")
	_feathers.cull_mode = BaseMaterial3D.CULL_DISABLED
	_feathers.roughness = 0.7


## Sends one that is at home there. Returns why not, or an empty string.
func send(aviary: Building, to: Vector3) -> String:
	if not aviary.is_complete():
		return "It isn't finished yet"
	var own := birds_of(aviary)
	var bird: Bird = null
	for other in own:
		if other.doing == Doing.RESTING and other.left <= 0.0:
			bird = other
			break
		# One that is out flies on, if nobody else can go.
		if other.doing != Doing.RESTING and (bird == null or other.left < bird.left):
			bird = other
	if bird == null and own.size() < aviary.upgrader.tier:
		bird = Bird.new()
		bird.home = aviary.entity_id
		bird.at = _perch(aviary)
		birds.append(bird)
	if bird == null:
		return "The ravens have to rest first"
	if bird.doing in [Doing.RESTING, Doing.RETURNING]:
		bird.left = STAYS[mini(aviary.upgrader.tier, STAYS.size()) - 1]
	bird.doing = Doing.GOING
	bird.to = to
	return ""


func birds_of(aviary: Building) -> Array[Bird]:
	return birds.filter(func(b: Bird) -> bool: return b.home == aviary.entity_id)


## Whether that player's birds carry messages.
func carry_messages(player_id: int) -> bool:
	return _game.entities.all_buildings().any(func(b: Building) -> bool: return b.data.is_aviary and b.owner_id == player_id and b.is_complete())


## Where that player's birds look down from.
func lookouts(player_id: int) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for bird in birds:
		var aviary := _game.entities.get_building(bird.home)
		if aviary and aviary.owner_id == player_id and bird.doing != Doing.RESTING:
			found.append(bird.at)
	return found


func describe(aviary: Building) -> String:
	var own := birds_of(aviary)
	var out := own.filter(func(b: Bird) -> bool: return b.doing != Doing.RESTING).size()
	var tired := own.filter(func(b: Bird) -> bool: return b.doing == Doing.RESTING and b.left > 0.0).size()
	return "Ravens: %d at home%s%s" % [aviary.upgrader.tier - out - tired, ", %d out" % out if out else "", ", %d resting" % tired if tired else ""]


func save_state() -> Array:
	return birds.map(func(b: Bird) -> Array: return [b.home, b.doing, b.at, b.to, b.left, b.turned])


func load_state(state: Array) -> void:
	for bird in birds:
		if bird.node:
			bird.node.queue_free()
	birds.clear()
	for each: Array in state:
		var bird := Bird.new()
		bird.home = each[0]
		bird.doing = each[1]
		bird.at = each[2]
		bird.to = each[3]
		bird.left = each[4]
		bird.turned = each[5]
		birds.append(bird)


func _physics_process(delta: float) -> void:
	for bird: Bird in birds.duplicate():
		var aviary := _game.entities.get_building(bird.home)
		if aviary == null or not aviary.data.is_aviary:
			if bird.node:
				bird.node.queue_free()
			birds.erase(bird)
			continue
		_fly(bird, aviary, delta)
		_show(bird, aviary)


func _fly(bird: Bird, aviary: Building, delta: float) -> void:
	match bird.doing:
		Doing.RESTING:
			bird.left = maxf(bird.left - delta, 0.0)
			bird.at = _perch(aviary)
		Doing.GOING:
			if _move(bird, _above(bird.to), delta, CIRCLE):
				bird.doing = Doing.WATCHING
				bird.turned = atan2(bird.at.z - bird.to.z, bird.at.x - bird.to.x)
				_tell(bird, aviary.owner_id)
		Doing.WATCHING:
			bird.left -= delta
			bird.turned += PACE * 0.6 / CIRCLE * delta
			_move(bird, _above(bird.to) + Vector3(cos(bird.turned), 0, sin(bird.turned)) * CIRCLE, delta, 0.0)
			if bird.left <= 0.0:
				bird.doing = Doing.RETURNING
		Doing.RETURNING:
			if _move(bird, _perch(aviary), delta, 0.5):
				bird.doing = Doing.RESTING
				bird.left = RESTS


## Returns whether it is there, give or take [param within].
func _move(bird: Bird, to: Vector3, delta: float, within: float) -> bool:
	var flat := (to - bird.at) * Vector3(1, 0, 1)
	var gap := flat.length()
	bird.at += flat.limit_length(PACE * delta)
	# Over whatever hill is in the way, and down only once it is close.
	var height := to.y if gap < 25.0 else maxf(to.y, _above(bird.at).y)
	bird.at.y = move_toward(bird.at.y, height, CLIMBS * delta)
	return gap <= within + PACE * delta and (within > 1.0 or absf(bird.at.y - to.y) < 1.0)


func _above(point: Vector3) -> Vector3:
	return Vector3(point.x, maxf(_game.terrain.height_at(point.x, point.z), 0.0) + HEIGHT, point.z)


func _perch(aviary: Building) -> Vector3:
	return aviary.global_position + Vector3.UP * PERCH


## What it finds there.
func _tell(bird: Bird, player_id: int) -> void:
	var squads := 0
	var heads := 0
	for unit in _game.combat.units_near(bird.to, SEES):
		if _game.diplomacy.are_enemies(unit.owner_id, player_id) and not unit.sneaking and not unit.is_hidden() and unit.data.attack:
			squads += 1
			heads += unit.squad.alive
	EventBus.notice.emit(player_id, "Your raven sees nobody to be afraid of" if squads == 0
			else "Your raven sees %d enemies in %d squad%s" % [heads, squads, "" if squads == 1 else "s"])


func _show(bird: Bird, aviary: Building) -> void:
	var out := bird.doing != Doing.RESTING
	if out and bird.node == null:
		bird.node = _build()
		add_child(bird.node)
		bird.node.global_position = bird.at
		bird.node.reset_physics_interpolation()
	if bird.node == null:
		return
	bird.node.visible = out and (aviary.owner_id == Match.LOCAL_PLAYER or _game.fog.can_see(Match.LOCAL_PLAYER, bird.at))
	if not out:
		return
	var way := (bird.at - bird.node.global_position) * Vector3(1, 0, 1)
	bird.node.global_position = bird.at
	if way.length() > 0.05:
		bird.node.rotation.y = lerp_angle(bird.node.rotation.y, atan2(-way.x, -way.z), 0.2)
	# Gliding while it circles, except for a few beats now and then.
	var time := _game.time_played
	var beat := sin(time * FLAP) * 0.6 if bird.doing != Doing.WATCHING or fmod(time, 3.0) < 1.0 else 0.15
	(bird.node.get_child(1) as Node3D).rotation.z = beat
	(bird.node.get_child(2) as Node3D).rotation.z = -beat


## A body and two wings, big enough to be seen from above.
func _build() -> Node3D:
	var bird := Node3D.new()
	bird.add_child(_piece([
		Vector3(0, 0, -0.75), Vector3(0.17, 0, -0.2), Vector3(0, 0.15, -0.2), Vector3(0, 0, -0.75), Vector3(0, 0.15, -0.2), Vector3(-0.17, 0, -0.2),
		Vector3(0.17, 0, -0.2), Vector3(0, 0, 0.45), Vector3(0, 0.15, -0.2), Vector3(-0.17, 0, -0.2), Vector3(0, 0.15, -0.2), Vector3(0, 0, 0.45),
		Vector3(0, 0.02, 0.3), Vector3(0.2, 0.02, 0.8), Vector3(-0.2, 0.02, 0.8),
		Vector3(0, 0, -0.75), Vector3(-0.17, 0, -0.2), Vector3(0.17, 0, -0.2), Vector3(0.17, 0, -0.2), Vector3(-0.17, 0, -0.2), Vector3(0, 0, 0.45)]))
	for side: float in [1.0, -1.0]:
		bird.add_child(_piece([
			Vector3(0.1 * side, 0.05, -0.3), Vector3(0.85 * side, 0.1, -0.4), Vector3(0.1 * side, 0.05, 0.2),
			Vector3(0.85 * side, 0.1, -0.4), Vector3(0.8 * side, 0.08, 0.12), Vector3(0.1 * side, 0.05, 0.2),
			Vector3(0.85 * side, 0.1, -0.4), Vector3(1.6 * side, 0.05, -0.05), Vector3(0.8 * side, 0.08, 0.12)]))
	return bird


func _piece(points: Array) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for point: Vector3 in points:
		tool.add_vertex(point)
	tool.generate_normals()
	var piece := MeshInstance3D.new()
	piece.mesh = tool.commit()
	piece.material_override = _feathers
	return piece
