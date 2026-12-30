class_name TomeSystem
extends Node3D
## Ancient tomes that lie about in the land, watched over by the dead. Whoever reaches one first learns the spell
## in it, and from then on all their casters know it.

signal read(player_id: int, spell: Ability)

const INTERVAL := 10
## How close one has to come, and how close no enemy may be, in metres.
const REACH := 3.0
const DANGER := 9.0


class Tome:
	var position: Vector3
	var spell: Ability
	var model: MeshInstance3D


@export var spells: Array[Ability] = []
@export var mesh: Mesh
## Who guards them.
@export var guard: UnitData

var _game: Match
var _tomes: Array[Tome] = []
## By player.
var _known: Array[Array] = []


func setup(game: Match, player_count: int) -> void:
	_game = game
	for i in player_count:
		_known.append([])


func inherit(from: int, to: int) -> void:
	_known[to].assign(_known[from])


func spell(id: StringName) -> Ability:
	for each in spells:
		if each.id == id:
			return each
	return null


## Puts one there, with a few guards around it, more of them on a higher [param level].
func place(at: Vector3, kind: Ability, level: int) -> void:
	_add(Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z), kind)
	for i in level + 1:
		var beside := Vector3.BACK.rotated(Vector3.UP, TAU * i / (level + 1)) * 4.0
		_game.entities.spawn_unit(guard, _game.neutral, _game.navigation.closest_point(at + beside))


## Those that a player has come across, and that would teach them something.
func wanted_by(player_id: int) -> PackedVector3Array:
	var found := PackedVector3Array()
	for tome in _tomes:
		if not knows(player_id, tome.spell) and _game.fog.is_explored(player_id, tome.position):
			found.append(tome.position)
	return found


## Whether one is still there.
func is_at(point: Vector3) -> bool:
	return _tomes.any(func(t: Tome) -> bool: return t.position.distance_to(point) < 1.0)


func all() -> Array[Tome]:
	return _tomes


func knows(player_id: int, kind: Ability) -> bool:
	return kind in _known[player_id]


## What a kind of unit can cast.
func spells_of(player_id: int, unit: UnitData) -> Array[Ability]:
	var found: Array[Ability] = []
	for each: Ability in _known[player_id]:
		if unit.line() in each.units:
			found.append(each)
	return found


func learn(player_id: int, kind: Ability) -> void:
	_known[player_id].append(kind)
	for unit in _game.entities.units_of(player_id):
		unit.refresh_stats()
	EventBus.notice.emit(player_id, "An ancient tome: you and your casters learn %s" % kind.display_name)
	read.emit(player_id, kind)


func save_state() -> Dictionary:
	return {
		tomes = _tomes.map(func(t: Tome) -> Array: return [t.position, t.spell.id]),
		known = _known.map(func(list: Array) -> Array: return list.map(func(a: Ability) -> StringName: return a.id)),
	}


## Call before there are any units.
func load_state(state: Dictionary) -> void:
	for each: Array in state.tomes:
		_add(each[0], spell(each[1]))
	for player_id in state.known.size():
		_known[player_id].assign(state.known[player_id].map(spell))


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for tome in _tomes.duplicate():
		tome.model.visible = _game.fog.is_explored(Match.LOCAL_PLAYER, tome.position)
		var reader := _reader(tome)
		if reader:
			tome.model.queue_free()
			_tomes.erase(tome)
			learn(reader.owner_id, tome.spell)


## Someone on foot who is there undisturbed, and can learn from it. Null if there is nobody.
func _reader(tome: Tome) -> Unit:
	var found: Unit = null
	var near := _game.combat.units_near(tome.position, DANGER)
	for unit in near:
		if (unit.owner_id != _game.neutral and not unit.data.is_machine() and not knows(unit.owner_id, tome.spell)
				and unit.global_position.distance_to(tome.position) <= REACH + unit.data.radius):
			found = unit
	if found and near.any(func(u: Unit) -> bool: return u.owner_id != found.owner_id and u.data.attack != null):
		return null
	return found


func _add(at: Vector3, kind: Ability) -> void:
	var tome := Tome.new()
	tome.position = at
	tome.spell = kind
	tome.model = MeshInstance3D.new()
	tome.model.mesh = mesh
	tome.model.material_override = _game.get_player_material(_game.neutral)
	tome.model.visible = false
	add_child(tome.model)
	tome.model.global_position = at
	_tomes.append(tome)
