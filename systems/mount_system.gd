class_name MountSystem
extends Node3D
## Horses, stags and wolves without a rider. Each mount in a squad can be killed below its rider; see
## [method Unit.take_on_mount]. When a rider dies, his mount bolts, and stands around for a while. Squads that ride and
## have too few of the kind catch those nearby once it is quiet, whoever they belonged to, and so can a captain.

const INTERVAL := 10
## How likely a mount can still be caught after its rider fell. The others are gone for good.
const STAYS := 0.65
## How far they bolt, and how fast.
const BOLTS_LEAST := 7.0
const BOLTS_MOST := 15.0
const BOLTING := 9.0
const LASTS := DayNight.DAY_LENGTH / 2.0
const MOST := 30
## How close squads and captains have to be, and how many seconds of peace squads need.
const CATCH := 7.0
const REACH := 3.5
const PEACE := 5.0
## Of [member UnitData.soldier_scale], as large as below a rider.
const SCALE := 0.72
## Metres from the camera within which they have bones.
const NEAR := 40.0


class Loose:
	var kind: StringName
	## Whose colours it wears.
	var owner_id := 0
	var position := Vector3.ZERO
	var goal := Vector3.ZERO
	var since := 0.0
	var model: MeshInstance3D
	## On its bones, made once somebody comes close, and drawn instead of [member model] while they are. Or null.
	var body: BeastBody


## A mount was killed below one of them; [param index] is who rode it.
signal killed(unit: Unit, index: int)
## A captain fell off, because of that.
signal thrown(captain: Unit)

var loose: Array[Loose] = []

var _game: Match


func setup(game: Match) -> void:
	_game = game


## Runs away from there. May be gone at once.
func release(kind: StringName, owner_id: int, at: Vector3) -> void:
	if randf() < STAYS:
		add(kind, owner_id, at, at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(BOLTS_LEAST, BOLTS_MOST))


func add(kind: StringName, owner_id: int, at: Vector3, goal: Vector3) -> void:
	var mount := Loose.new()
	mount.kind = kind
	mount.owner_id = owner_id
	mount.position = _game.interiors.outside(at)
	mount.goal = _game.navigation.closest_point(_game.interiors.outside(goal))
	mount.goal.y = _game.terrain.height_at(mount.goal.x, mount.goal.z)
	mount.since = _game.time_played
	mount.model = MeshInstance3D.new()
	mount.model.mesh = mesh_of(kind)
	mount.model.material_override = _game.get_player_material(owner_id)
	mount.model.scale = Vector3.ONE * SCALE
	mount.model.visible = _game.fog.can_see(Match.LOCAL_PLAYER, mount.position)
	add_child(mount.model)
	loose.append(mount)
	_place(mount)
	mount.model.reset_physics_interpolation()
	if loose.size() > MOST:
		_forget(loose[0])


static func mesh_of(kind: StringName) -> Mesh:
	return load("res://art/models/mounts/%s.res" % kind)


## The closest one that is of use to them, or null.
func catchable(unit: Unit, reach: float) -> Loose:
	if unit.mounts >= unit.squad.alive or not (unit.data.can_have_horses() or unit.data.is_cavalry()) or unit.is_changed():
		return null
	var best: Loose = null
	for mount in loose:
		var gap := ((mount.position - unit.global_position) * Vector3(1, 0, 1)).length()
		if mount.kind == unit.mount_kind() and gap <= reach:
			best = mount
			reach = gap
	return best


## Those who lead their horses go on doing that, unless [param rides] is set.
func catch_one(unit: Unit, mount: Loose, rides := true) -> void:
	_forget(mount)
	unit.gain_mounts(1, rides)


func _physics_process(delta: float) -> void:
	for mount in loose:
		if not mount.position.is_equal_approx(mount.goal):
			mount.position = mount.position.move_toward(mount.goal, BOLTING * delta)
			_place(mount)
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for mount: Loose in loose.duplicate():
		mount.model.visible = _game.fog.can_see(Match.LOCAL_PLAYER, mount.position)
		if _game.time_played - mount.since > LASTS:
			_forget(mount)
			continue
		if not mount.position.is_equal_approx(mount.goal):
			continue
		var near := _game.combat.units_near(mount.position, CATCH)
		var wanted := near.filter(func(u: Unit) -> bool: return u.led() != null and catchable(u, CATCH) != null)
		for unit in near:
			# Their own captain comes first.
			if wanted.any(func(u: Unit) -> bool: return u.owner_id == unit.owner_id):
				continue
			# A captain does it by hand, and those who never rode don't begin on their own.
			if (unit.led() == null and (unit.data.is_cavalry() or unit.horses != Unit.Horses.NONE) and not unit.health.is_dead()
					and _game.time_played - unit.last_hurt > PEACE and catchable(unit, CATCH) == mount):
				catch_one(unit, mount, unit.horses != Unit.Horses.LED)
				break


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	for mount in loose:
		var near := camera != null and mount.model.visible and camera.global_position.distance_to(mount.position) < NEAR
		if near and mount.body == null:
			var bones := BeastBones.of_mesh(mount.model.mesh)
			if bones:
				mount.body = BeastBody.new()
				mount.body.setup(bones, mount.model.material_override, loose.find(mount))
				mount.body.size = SCALE
				mount.model.add_child(mount.body)
		if mount.body:
			mount.body.visible = near
			mount.model.layers = 0 if near else 1
			if near:
				mount.body.velocity = Vector3.FORWARD * (0.0 if mount.position.is_equal_approx(mount.goal) else BOLTING)
				mount.body.advance(delta)


func _place(mount: Loose) -> void:
	mount.position.y = _game.terrain.height_at(mount.position.x, mount.position.z)
	mount.model.position = mount.position
	var way := (mount.goal - mount.position) * Vector3(1, 0, 1)
	var runs := way.length() > 0.2
	if runs:
		mount.model.rotation.y = atan2(-way.x, -way.z)
	mount.model.set_instance_shader_parameter(&"walking", 1.0 if runs else 0.0)


func _forget(mount: Loose) -> void:
	loose.erase(mount)
	mount.model.queue_free()


func save_state() -> Array:
	return loose.map(func(m: Loose) -> Dictionary: return {kind = m.kind, owner = m.owner_id, position = m.goal, since = m.since})


func load_state(states: Array) -> void:
	for state: Dictionary in states:
		add(state.kind, state.owner, state.position, state.position)
		loose.back().since = state.since
