class_name Squad
extends MultiMeshInstance3D
## The soldiers that make up a unit, and what they have learned.
##
## They share one health pool, order and path, which keeps armies cheap. As it empties,
## soldiers fall one by one. They never come back: the squad's health and damage stay lower.

## So many of them, just now. The rest are already counted.
signal fell(count: int)
signal soldiers_lost
signal promoted
signal improved

const RANKS: PackedStringArray = ["Private", "Corporal", "Sergeant", "Lieutenant", "Captain"]
## Experience for each rank, as a multiple of the squad's own price. Destroying enemies
## worth that much earns it.
const THRESHOLDS: PackedFloat32Array = [0.0, 2.0, 5.0, 10.0, 20.0]
const HEALTH_PER_RANK := 0.12
const DAMAGE_PER_RANK := 0.08
## Buildings teach less than soldiers do.
const BUILDING_EXPERIENCE := 0.3
## What one hit teaches: this share of what is left to learn, and how much harder a master hits.
const LESSON := 0.0025
const MASTERY := 0.3
## By [enum AttackData.Kind].
const CRAFTS: PackedStringArray = ["Blades", "Archery", "Magic", "Engines"]
## Seconds to change formation.
const FORMING := 0.4
const HORSE := preload("res://art/models/mounts/horse.res")
## How high up those on horses sit, how large those are next to their riders, and how far behind they are led.
const SADDLE := 0.52
const HORSE_SIZE := 1.05
const REINS := 1.5
## No soldier of size 1 is taller than this; what sticks out above is a spear.
const TALLEST := 1.7
## Horses need so much more room, from above and behind a captain.
const HORSE_ROOM := 1.7

## Soldiers at full strength, and those still alive.
var size := 1
var alive := 1
var experience := 0.0
var rank := 0
## How good they are with each kind of weapon, from 0 to 100. Every hit teaches a little.
var skills: Dictionary[AttackData.Kind, float] = {}
## Who they are, the leader first. Made up when somebody first asks; those at the end fall first.
var names := PackedStringArray()
## How much of the squad's experience is theirs. The leader has all of it.
var merits := PackedFloat32Array()

## Who of them is being hit, if that is known, and from where. Only while it happens; see [method CombatSystem.hit].
var struck := -1
var struck_from := Vector3.INF
var struck_mount := false

var _data: UnitData
var _health: Health
var _walking := false
var _fighting := false
var _hidden := false
var _raised := 0.0
var _leaning := 0.0
var _crouching := false
## Health of one soldier.
var _toughness := 1.0
var _forming: Tween
var _formation := Ability.Formation.RING
## Whether the first one isn't drawn, for those who look through his eyes.
var _headless := false
## How far the first one is turned from where the unit faces, in radians; only for looks.
var _leader_turn := 0.0
var _horses: MultiMeshInstance3D
## Armour and shields, by slot, drawn over the bodies.
var _gear: Dictionary[GearData.Slot, MultiMeshInstance3D] = {}
## A tool in everyone's hands, see [HandTools], or null.
var _tool: MultiMeshInstance3D
var _riding := Unit.Horses.NONE
## How many have a mount, the first ones, or all but the very first.
var _mounts := 0
var _leader_afoot := false
## Those riders who have lost theirs. The body of the others is one with their mount.
var _unhorsed: MultiMeshInstance3D
## What a [Curse] adds to their looks, or null.
var _marks: MultiMeshInstance3D
## How much larger than usual they are in another shape.
var _growth := 1.0
var _is_beast := false
## While somebody plays their captain, everyone else goes their own way. Null otherwise.
var _company: Companions
## People with bones, drawn instead of the blocks up close, for those whose data has a rig. Null otherwise.
var _rig: RiggedSquad
## What the blocks are drawn on: none while the rig is.
var _block_layers := 1
## Where each body stands and how large it is, as last given to the multimesh, which can't be asked reliably.
var _members: Array[Transform3D] = []
## Where each one would stand in formation, seen from the middle of the unit, before stepping out to fight.
var _homes: Array[Vector3] = []
## The front ones stepping out to a foe of their own in a fight between squads. Null until wanted.
var _clash: Clash
var _clashing := false


func setup(data: UnitData, health: Health, material: Material) -> void:
	_data = data
	_health = health
	size = data.soldiers
	alive = size
	_mounts = size if data.is_cavalry() else 0
	material_override = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = data.body_mesh
	multimesh.instance_count = size
	_members.resize(size)
	_homes.resize(size)
	for i in size:
		_homes[i] = _place(i)
		_members[i] = Transform3D(Basis.from_scale(Vector3.ONE * data.soldier_scale), _place(i))
		multimesh.set_instance_transform(i, _members[i])
	health.changed.connect(_count_soldiers)
	if data.rig:
		_rig = RiggedSquad.new()
		add_child(_rig)
		_rig.setup(self, data, material)


## Whether the rig may stand in for the blocks: not on horseback, nor in another shape.
func can_be_rigged() -> bool:
	return not _is_beast and not _data.is_cavalry() and _riding == Unit.Horses.NONE and _mounts == 0


## Draws the blocks, or leaves them out while the rig is drawn instead.
func show_blocks(value: bool) -> void:
	_block_layers = 1 if value else 0
	for layer in _layers():
		layer.layers = _block_layers


## Where that one's body stands in the squad, and how large it is drawn.
func member(index: int) -> Transform3D:
	return _members[index]


func is_rigged() -> bool:
	return _rig != null and _rig.is_shown()


func rig() -> RiggedSquad:
	return _rig


## That one's mouth moves while they say it, for those with a face.
func rig_speaks(index: int, words: String) -> void:
	if _rig:
		_rig.speak(index, words)


func is_walking() -> bool:
	return _walking


func is_fighting() -> bool:
	return _fighting


## Whether they stand in a shield wall, or brace in some other way; see [method Unit.braces].
func braces() -> bool:
	var unit := get_parent() as Unit
	return unit != null and unit.braces()


func is_crouching() -> bool:
	return _crouching


## Everyone walks to a new place. Only for looks.
func formation() -> Ability.Formation:
	return _formation


## Everyone walks from there, in the world, to their place.
func gather_from(points: Array[Vector3]) -> void:
	var from: Array[Vector3] = []
	for i in size:
		from.append(to_local_of_unit(points[mini(i, points.size() - 1)]) + lift(i))
	_gather(from)


func form(formation: Ability.Formation) -> void:
	_formation = formation
	if _company:
		return
	var from: Array[Vector3] = []
	for i in size:
		from.append(_members[i].origin)
	_gather(from)


## Everyone walks from there to their place.
func _gather(from: Array[Vector3]) -> void:
	if _forming:
		_forming.kill()
	_forming = create_tween()
	_forming.tween_method(func(t: float) -> void:
		for i in size:
			_put(i, from[i].lerp(_spot(i, _formation) + lift(i), t)), 0.0, 1.0, FORMING)


## From now on everyone goes their own way, or with null, back into formation. See [Companions].
func part_ways(company: Companions) -> void:
	var from: Array[Vector3] = []
	if company == null and _company:
		for i in size:
			from.append(to_local_of_unit(stands_at(i)) + lift(i))
	_company = company
	if company:
		if _forming:
			_forming.kill()
		for layer in _layers():
			_count_apart(layer)
	top_level = company != null
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if company else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	transform = Transform3D.IDENTITY
	reset_physics_interpolation()
	if company:
		_draw_company()
	elif from:
		for i in size:
			for layer in _layers():
				layer.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
			_put(i, from[i])
		_gather(from)


func company() -> Companions:
	return _company


func to_local_of_unit(point: Vector3) -> Vector3:
	return (get_parent() as Node3D).global_transform.affine_inverse() * point


func to_global_of_unit(point: Vector3) -> Vector3:
	return (get_parent() as Node3D).global_transform * point


## Where that one is in the world.
func stands_at(index: int) -> Vector3:
	var unit := get_parent() as Node3D
	if _company == null:
		return unit.global_transform * place_of(index)
	var one := _company.mate(index)
	return one.at if one else unit.global_position


## Which way that one looks.
func facing(index: int) -> Basis:
	var one := _company.mate(index) if _company else null
	return Basis(Vector3.UP, one.turn) if one else (get_parent() as Node3D).global_basis


## Room to say what each of them does, for shaders/model.gdshader.
func _count_apart(layer: MultiMeshInstance3D) -> void:
	if layer.multimesh.use_custom_data:
		return
	layer.multimesh.instance_count = 0
	layer.multimesh.use_custom_data = true
	# Without colours of their own, everyone with such data turns black in the Compatibility renderer.
	layer.multimesh.use_colors = true
	layer.multimesh.instance_count = size
	layer.multimesh.visible_instance_count = alive
	for i in size:
		layer.multimesh.set_instance_color(i, Color.WHITE)
		layer.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))


func _process(delta: float) -> void:
	if _company:
		_draw_company()
	elif _fighting or _clashing:
		_draw_clash(delta)


## Who of them steps out to a foe of their own, and how far into a blow, in a fight between squads; or null.
func clash_of(index: int) -> Clash.One:
	return _clash.of(index) if _clashing else null


func _draw_clash(delta: float) -> void:
	var unit := get_parent() as Unit
	if unit == null or unit.attacker == null:
		return
	if _clash == null:
		_clash = Clash.new()
		_clash.setup(self, unit)
	var on := _clash.update(delta)
	if on and not _clashing:
		for layer in _layers():
			_count_apart(layer)
	_clashing = on
	for i in alive:
		var one := _clash.of(i)
		_set_place(i, _homes[i] + one.drift + one.given, one.turn)
		for layer in _layers():
			if layer.multimesh.use_custom_data:
				layer.multimesh.set_instance_custom_data(i, Color(1.0 if _walking else clampf(one.pace * 1.3, 0.0, 1.0), 0.0, _clash.raised(i), 1.0) if on else Color(0, 0, 0, 0))


func _draw_company() -> void:
	var unit := get_parent() as Node3D
	var share := Engine.get_physics_interpolation_fraction()
	var own := unit.get_global_transform_interpolated()
	_set_place(0, own.origin + lift(0), own.basis.get_euler().y + _leader_turn)
	for i in range(1, size):
		var one := _company.mate(i)
		if one == null:
			_set_place(i, own.origin, 0.0)
			continue
		_set_place(i, one.was.lerp(one.at, share) + lift(i), lerp_angle(one.was_turned, one.turn, share))
		var blow := 0.0
		if one.blow >= 0.0:
			# Up slowly, down fast.
			blow = smoothstep(0.0, Companions.WIND_UP * 0.75, one.blow) * (1.0 - 1.4 * smoothstep(Companions.WIND_UP * 0.75, Companions.WIND_UP * 1.15, one.blow))
			blow *= 1.0 - smoothstep(Companions.BLOW * 0.75, Companions.BLOW, one.blow)
		for layer in _layers():
			layer.multimesh.set_instance_custom_data(i, Color(clampf(one.pace * 1.3, 0.0, 1.0), 0.0, blow, 1.0))


## Everyone gets horses, gets on them, or leads them by the reins.
func set_horses(value: Unit.Horses) -> void:
	_riding = value
	if value != Unit.Horses.NONE and _horses == null:
		_horses = _add_layer(HORSE)
	if _horses:
		_horses.visible = value != Unit.Horses.NONE
	_line_up()


## So many of them have one from now on.
func set_mounts(count: int, leader_afoot: bool) -> void:
	if count == _mounts and leader_afoot == _leader_afoot:
		return
	_mounts = count
	_leader_afoot = leader_afoot
	if _data.is_cavalry() and _unhorsed == null and _data.foot_mesh:
		_unhorsed = _add_layer(_data.foot_mesh)
		_unhorsed.set_instance_shader_parameter(&"fighting", float(_fighting))
	_line_up()


## Whether that one sits on something.
func is_mounted(index: int) -> bool:
	return (_data.is_cavalry() or _riding == Unit.Horses.RIDDEN) and _has_mount(index)


func _has_mount(index: int) -> bool:
	return index > 0 and index <= _mounts if _leader_afoot else index < _mounts


## From the ground to the top of the head.
func height_of(index: int) -> float:
	if _is_unhorsed(index):
		return minf(_data.foot_mesh.get_aabb().end.y, TALLEST) * _data.soldier_scale
	if size == 1 or _is_beast or _data.is_cavalry():
		return height()
	return _data.stature() * _data.soldier_scale + lift(index).y


## How high up that one sits.
func seat_of(index: int) -> float:
	return _data.gear_lift * _data.soldier_scale if _data.is_cavalry() and is_mounted(index) else lift(index).y


func _is_unhorsed(index: int) -> bool:
	return _unhorsed != null and not is_mounted(index)


## Everyone wears that, or nothing for null.
func show_gear(slot: GearData.Slot, piece: GearData) -> void:
	if _gear.has(slot):
		_gear[slot].queue_free()
		_gear.erase(slot)
	# What those with bones wear under it would show through: theirs is only seen up close.
	if piece and not (_data.rig and slot == GearData.Slot.ARMOR):
		_gear[slot] = _add_layer(piece.mesh)
		_gear[slot].visible = not _is_beast
		_line_up()
	if _rig:
		_rig.show_gear(slot, piece)


## Pale skin, and [param marks] that everyone wears over the rest. Null for none.
func show_curse(marks: Mesh, pallor: float) -> void:
	if _marks:
		_marks.queue_free()
		_marks = null
	if marks:
		_marks = _add_layer(marks)
		_marks.visible = not _is_beast
		_line_up()
	for layer in _layers():
		if layer != _horses:
			layer.set_instance_shader_parameter(&"cursed", pallor)


## Everyone takes that into their hand, or nothing for null.
func hold(tool: Mesh) -> void:
	if (_tool.multimesh.mesh if _tool else null) == tool:
		return
	if _rig:
		_rig.hold(HandTools.named(tool))
	if tool == null:
		_tool.queue_free()
		_tool = null
		return
	if _tool:
		_tool.multimesh.mesh = tool
		return
	_tool = _add_layer(tool)
	_tool.set_instance_shader_parameter(&"fighting", float(_fighting))
	_line_up()


## Another body for everybody, so much larger, without anything they wear. Null for their own.
func take_shape(body: Mesh, growth := 1.0) -> void:
	_is_beast = body != null
	_growth = growth if body else 1.0
	multimesh.mesh = body if body else _data.body_mesh
	for slot in _gear:
		_gear[slot].visible = not _is_beast
	if _marks:
		_marks.visible = not _is_beast
	_line_up()


func height() -> float:
	return multimesh.mesh.get_aabb().end.y * _data.soldier_scale * _growth


## Everyone to his place at once. Not where the multimesh says they are, which isn't known yet right after they were made.
func _line_up() -> void:
	if _forming:
		_forming.kill()
	for i in size:
		_put(i, _spot(i, _formation) + lift(i))


## Something that everyone has, and that moves like them.
func _add_layer(mesh: Mesh) -> MultiMeshInstance3D:
	var layer := MultiMeshInstance3D.new()
	layer.multimesh = MultiMesh.new()
	layer.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	layer.multimesh.mesh = mesh
	layer.multimesh.instance_count = size
	layer.material_override = material_override
	layer.layers = _block_layers
	add_child(layer)
	if _company:
		_count_apart(layer)
	layer.multimesh.visible_instance_count = alive
	layer.set_instance_shader_parameter(&"walking", float(_walking))
	layer.set_instance_shader_parameter(&"hidden", float(_hidden))
	layer.set_instance_shader_parameter(&"crouching", float(_crouching))
	return layer


func _layers() -> Array[MultiMeshInstance3D]:
	var all: Array[MultiMeshInstance3D] = [self]
	all.append_array(_gear.values())
	if _marks:
		all.append(_marks)
	if _tool:
		all.append(_tool)
	if _horses:
		all.append(_horses)
	if _unhorsed:
		all.append(_unhorsed)
	return all


func _set_look(parameter: StringName, value: bool) -> void:
	for layer in _layers():
		layer.set_instance_shader_parameter(parameter, float(value))


## How much higher that one is than on foot.
func lift(index: int) -> Vector3:
	return Vector3.UP * SADDLE * _data.soldier_scale if _riding == Unit.Horses.RIDDEN and _has_mount(index) else Vector3.ZERO


## Moves one of them there, with his horse.
func _put(index: int, at: Vector3) -> void:
	if _company == null: # They are where they are.
		_homes[index] = at
		var one := _clash.of(index) if _clashing else null
		_set_place(index, at + (one.drift + one.given if one else Vector3.ZERO), (one.turn if one else 0.0) + (_leader_turn if index == 0 else 0.0))


func _set_place(index: int, at: Vector3, turn: float) -> void:
	var way := Basis(Vector3.UP, turn)
	var unhorsed := _is_unhorsed(index)
	_members[index] = Transform3D(way.scaled(Vector3.ONE * (0.001 if unhorsed else _size_of(index))), at)
	multimesh.set_instance_transform(index, _members[index])
	if _unhorsed:
		_unhorsed.multimesh.set_instance_transform(index, Transform3D(way.scaled(Vector3.ONE * (_size_of(index) if unhorsed else 0.001)), at))
	var bulk := 1.0 if unhorsed else _data.gear_bulk
	var worn: Array = _gear.values()
	if _marks:
		worn.append(_marks)
	if _tool:
		worn.append(_tool)
	for layer: MultiMeshInstance3D in worn:
		layer.multimesh.set_instance_transform(index, Transform3D(
				way * Basis.from_scale(Vector3(bulk, 1.0, bulk) * _size_of(index)), at + Vector3.UP * (0.0 if unhorsed else _data.gear_lift) * _size_of(index)))
	if _horses:
		var seen := 0.001 if not _has_mount(index) else _size_of(index) if _riding == Unit.Horses.RIDDEN else _data.soldier_scale
		var ground := at - lift(index) + way * (Vector3.BACK * REINS * _data.soldier_scale if _riding == Unit.Horses.LED else Vector3.ZERO)
		_horses.multimesh.set_instance_transform(index, Transform3D(way.scaled(Vector3.ONE * seen * HORSE_SIZE), ground))


## Where one of them stands, seen from the middle of the unit.
func place_of(index: int) -> Vector3:
	return _spot(index, _formation)


func _spot(index: int, formation: Ability.Formation) -> Vector3:
	var on_horses := _riding == Unit.Horses.RIDDEN or (_data.is_cavalry() and formation in [Ability.Formation.TRAIL, Ability.Formation.BESIDE])
	return _place(index, formation) * (HORSE_ROOM if on_horses else 1.0)


## How many stand in the front rank of a line: half of them, and at least three.
func front_rank() -> int:
	return maxi(3, ceili(size / 2.0))


## Where that one stands in a line, seen from the middle of the unit, the front towards -z.
func rank_spot(index: int) -> Vector3:
	return _spot(index, Ability.Formation.LINE)


## Leaves out the first soldier, whose eyes one looks through.
func hide_first(value: bool) -> void:
	_headless = value
	_put(0, _homes[0] if _homes and _company == null else _members[0].origin)


func is_first_hidden() -> bool:
	return _headless


## Turns the first one away from where the unit faces, by so many radians: whoever plays them may look around them.
func turn_leader(by: float) -> void:
	if by == _leader_turn:
		return
	_leader_turn = by
	if _company == null and _homes:
		_put(0, _homes[0])


func _size_of(index: int) -> float:
	return 0.001 if _headless and index == 0 else _data.soldier_scale * _growth


func crouch(value: bool) -> void:
	_crouching = value
	_set_look(&"crouching", value)


## Moves legs and weapons.
func animate(walking: bool, fighting: bool) -> void:
	if walking != _walking:
		_walking = walking
		_set_look(&"walking", walking)
	if fighting != _fighting:
		_fighting = fighting
		set_instance_shader_parameter(&"fighting", float(fighting))
		for arm: MultiMeshInstance3D in [_unhorsed, _tool]:
			if arm:
				arm.set_instance_shader_parameter(&"fighting", float(fighting))


## One of them steps out and lifts his weapon for a blow that is about to come, from 0 to 1. Below zero it follows through.
func raise_weapons(value: float, index: int, leaning := 0.0) -> void:
	if value != _raised or leaning != _leaning:
		_raised = value
		_leaning = leaning
		for layer in _layers():
			layer.set_instance_shader_parameter(&"raised", Vector3(value, index, leaning))
		if _rig:
			_rig.raise(value, index, leaning)


## One of them bends that way and flashes, as strongly as [param strength], from 0 to 1.
func show_flinch(index: int, strength: float, way: Vector3) -> void:
	for layer in _layers():
		if layer != _horses:
			layer.set_instance_shader_parameter(&"struck", Vector4(index, strength, way.x, way.z))
	if _rig:
		_rig.flinch(index, strength)
	if _clashing:
		_clash.shove(index, strength, way)


## Whoever of them stands closest to that point in the world.
func closest_to(point: Vector3) -> int:
	var best := 0
	for i in alive:
		if stands_at(i).distance_squared_to(point) < stands_at(best).distance_squared_to(point):
			best = i
	return best


## A likeness of one of them, with what he wears, for lying around. Up close, where the rig is drawn, a body
## that falls down by itself instead (with the meta falls_itself).
func figure(index := 0) -> Node3D:
	if is_rigged():
		return _rig.corpse(index)
	var body := Node3D.new()
	for layer in _layers():
		if layer == _horses or layer == _unhorsed or not layer.visible and layer != self:
			continue
		var part := MeshInstance3D.new()
		var walks := _data.is_cavalry() and _data.foot_mesh != null # Without the mount, in any case.
		part.mesh = _data.foot_mesh if walks and layer == self else layer.multimesh.mesh
		part.material_override = layer.material_override
		part.scale = Vector3.ONE * _data.soldier_scale * _growth
		if layer != self and not walks:
			part.scale *= Vector3(_data.gear_bulk, 1.0, _data.gear_bulk)
			part.position.y = _data.gear_lift * _data.soldier_scale * _growth
		part.set_instance_shader_parameter(&"cursed", layer.get_instance_shader_parameter(&"cursed") if layer.get_instance_shader_parameter(&"cursed") != null else 0.0)
		body.add_child(part)
	return body


## One of them walks over from the place of another.
func step_into(index: int, from: int, seconds: float) -> void:
	if _company:
		_company.replace(index, from)
		return
	if _forming and _forming.is_running():
		return
	var start := place_of(from) + lift(index)
	_put(index, start)
	var step := create_tween()
	step.tween_method(func(t: float) -> void:
		if not (_forming and _forming.is_running()):
			_put(index, start.lerp(place_of(index) + lift(index), t)), 0.0, 1.0, seconds)


## See-through while in hiding, for their owner.
func show_hidden(hidden: bool) -> void:
	if hidden != _hidden:
		_hidden = hidden
		_set_look(&"hidden", hidden)
		if _rig:
			_rig.show_hidden(hidden)


## Sets what one soldier can take, without healing or hurting anyone.
func set_toughness(value: float) -> void:
	_toughness = value
	_health.set_maximum(value * alive)


func toughness() -> float:
	return _toughness


## The leader has fallen, and the next one moves up.
func lose_first() -> void:
	if alive > 1:
		_health.take_damage(_health.current - _toughness * (alive - 1), 0)
	if names.size() > 1:
		names.append(names[0])
		names.remove_at(0)
		merits.remove_at(1)
		merits.append(0.35)


func health_multiplier() -> float:
	return 1.0 + HEALTH_PER_RANK * rank


## Fewer soldiers hit less hard.
func damage_multiplier() -> float:
	return skilled_damage() * alive / size


func skilled_damage() -> float:
	return skilled_with(_data.attack.kind) if _data.attack else 1.0 + DAMAGE_PER_RANK * rank


func skilled_with(kind: AttackData.Kind) -> float:
	return 1.0 + DAMAGE_PER_RANK * rank + MASTERY * skill(kind) / 100.0


func skill(kind: AttackData.Kind) -> int:
	return int(skills.get(kind, 0.0))


func practise(kind: AttackData.Kind) -> void:
	var before := skill(kind)
	skills[kind] = skills.get(kind, 0.0) + (100.0 - skills.get(kind, 0.0)) * LESSON
	if skill(kind) > before:
		improved.emit()


## Gives everyone a name, if they have none yet.
func introduce(faction: Faction) -> void:
	while names.size() < size:
		var made_up := Names.random(faction)
		for attempt in 5:
			if made_up not in names:
				break
			made_up = Names.random(faction)
		merits.append(1.0 if names.is_empty() else randf_range(0.35, 0.95))
		names.append(made_up)


## The rank of one of them. Call [method introduce] first.
func rank_of(index: int) -> int:
	return _rank_for(experience * merits[index])


func rank_name() -> String:
	return RANKS[rank]


## Share of its original fighting power that is left. More than 1 for experienced squads.
func strength() -> float:
	return _health.current / (_toughness * size) * health_multiplier() * skilled_damage()


## What killing [param count] of these soldiers is worth.
func value_of(count: int) -> float:
	return float(_data.cost.total()) / size * count


func learn(amount: float) -> void:
	if _data.attack == null:
		return
	experience += amount
	var before := rank
	rank = _earned_rank()
	if rank > before:
		promoted.emit()


## For loading a saved match, before [method set_toughness]. Nobody is told of promotions.
func restore(p_alive: int, p_experience: float, p_skills := {}) -> void:
	skills.assign(p_skills)
	alive = p_alive
	for layer in _layers():
		layer.multimesh.visible_instance_count = alive
	experience = p_experience
	rank = _earned_rank()


func _earned_rank() -> int:
	return _rank_for(experience)


func _rank_for(points: float) -> int:
	var earned := 0
	while earned + 1 < RANKS.size() and points >= THRESHOLDS[earned + 1] * _data.cost.total():
		earned += 1
	return earned


func _count_soldiers() -> void:
	var standing := clampi(ceili(_health.current / _toughness - 0.001), 0 if _health.is_dead() else 1, alive)
	if standing < alive:
		var count := alive - standing
		alive = standing
		fell.emit(count)
		for layer in _layers():
			layer.multimesh.visible_instance_count = alive
		if alive > 0:
			_health.maximum = _toughness * alive
			soldiers_lost.emit()


## A loose ring around one in the middle for larger squads. The front is -z.
func _place(index: int, formation := Ability.Formation.RING) -> Vector3:
	if size == 1:
		return Vector3.ZERO
	if formation == Ability.Formation.LINE:
		# Two ranks, each from the middle outwards, so that it stays closed as soldiers fall.
		var across := index % front_rank()
		var side := -1.0 if across % 2 == 1 else 1.0
		return Vector3(ceilf(across / 2.0) * side * 0.66, 0, 0.7 * (index / front_rank()) - 0.35) * _data.radius
	if formation == Ability.Formation.WEDGE:
		var row := 0 if index == 0 else 1 if index < 3 else 2
		return Vector3((index - row * (row + 1) / 2 - row / 2.0) * 0.95, 0, row * 0.8 - 0.7) * _data.radius
	if formation == Ability.Formation.TRAIL:
		# The first one leads; the others follow, two abreast.
		return Vector3.ZERO if index == 0 else Vector3(0.75 if index % 2 == 0 else -0.75, 0, 0.35 + 0.8 * ((index - 1) / 2))
	if formation == Ability.Formation.BESIDE:
		# Four of them on both sides and a little ahead, where the first one sees them. The rest follow.
		var side := 1.0 if index % 2 == 0 else -1.0
		var row := (index - 1) / 2
		return Vector3.ZERO if index == 0 else Vector3((1.35 + 0.75 * row) * side, 0, -1.25 - 0.85 * row) if row < 2 else Vector3(0.75 * side, 0, 0.9 + 0.8 * (row - 2))
	var in_ring := size if size < 6 else size - 1
	if index == in_ring:
		return Vector3.ZERO
	var angle := TAU * index / in_ring
	return Vector3(sin(angle), 0, -cos(angle)) * _data.radius * 0.72
