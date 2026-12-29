class_name ManCommand
extends Command
## The captain of a squad takes over a siege engine or a weapon on a wall, or leaves it again.
##
## An engine is led in place of the squad, which comes along as its crew. A weapon on a wall stays where it is, and so
## does the squad; see [method LedState.post].

## How close to it one has to be.
const REACH := 4.0

var unit_id: int
## Zero to leave whatever it is.
var target_id: int


## [param p_unit_id] is always the squad, also for leaving an engine.
func _init(p_player_id: int, p_unit_id: int, p_target_id: int) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	target_id = p_target_id


func execute(game: Match) -> void:
	for crew in own_units(game, PackedInt32Array([unit_id])):
		if target_id == 0:
			_leave(game, crew)
			continue
		var engine := game.entities.get_unit(target_id)
		var building := game.entities.get_building(target_id)
		if engine and can_push(crew, engine):
			_get_off(crew)
			crew.issue_order(UnitOrder.follow(engine.entity_id))
			engine.follow_captain()
			engine.led().crew_id = crew.entity_id
		elif building and can_serve(game, crew, building):
			_get_off(crew)
			crew.led().post_id = target_id
			building.gunner_id = unit_id


func _get_off(crew: Unit) -> void:
	if crew.horses == Unit.Horses.RIDDEN:
		crew.set_horses(Unit.Horses.LED)


func _leave(game: Match, crew: Unit) -> void:
	if crew.led():
		crew.led().post_id = 0
		return
	for engine in game.entities.units_of(player_id):
		if engine.led() and engine.led().crew_id == crew.entity_id:
			engine.clear_orders()
			crew.follow_captain()
			return


static func can_push(crew: Unit, engine: Unit) -> bool:
	return (crew.led() != null and crew.data.can_be_led() and engine.owner_id == crew.owner_id and engine.data.is_crewed
			and engine.led() == null and _flat(crew.global_position, engine.global_position) <= REACH + engine.data.radius)


## What stands on a rampart is only for those who are up there.
static func can_serve(game: Match, crew: Unit, building: Building) -> bool:
	if (crew.led() == null or not crew.data.can_be_led() or building.owner_id != crew.owner_id or not building.is_complete()
			or building.breached or building.attacker.attack == null or building.distance_to(crew.global_position) > REACH):
		return false
	return building.data.walkway <= 0.0 or game.combat.is_on_wall(crew.global_position)


static func _flat(a: Vector3, b: Vector3) -> float:
	return ((a - b) * Vector3(1, 0, 1)).length()
