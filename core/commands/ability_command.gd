class_name AbilityCommand
extends Command
## Units that know this ability, and are ready, use it. A spell is cast by one of them at a time: whoever is closest.

var unit_ids: PackedInt32Array
var ability: StringName
## Where, for those that are aimed. Without one, at the nearest enemy.
var point: Vector3


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_ability: StringName, p_point := Vector3.INF) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	ability = p_ability
	point = p_point


func execute(game: Match) -> void:
	var ready := own_units(game, unit_ids).filter(func(u: Unit) -> bool:
		return u.known_ability(ability) != null and u.can_use(u.known_ability(ability)))
	if ready.is_empty():
		return
	if (ready[0] as Unit).known_ability(ability).is_spell():
		if point != Vector3.INF:
			ready.sort_custom(func(a: Unit, b: Unit) -> bool:
				return a.global_position.distance_squared_to(point) < b.global_position.distance_squared_to(point))
		ready = ready.slice(0, 1)
	for unit: Unit in ready:
		unit.use_ability(unit.known_ability(ability), point)
