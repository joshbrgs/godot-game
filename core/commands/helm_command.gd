class_name HelmCommand
extends Command
## The captain of a squad takes the helm of one of their boats from the shore, and the squad goes aboard as its crew;
## or they bring it in again and go ashore. The boat is then led like an engine (see [method LedState.sail]).

## How far from the hull one can still step aboard, and how far off the shore a boat can still put its crew ashore.
const REACH := 5.0
const ASHORE := 9.0

var unit_id: int
## Zero to leave the helm.
var boat_id: int
## When leaving: let the boat go and stay aboard, wherever it is.
var stays_aboard: bool


## [param p_unit_id] is always the squad, also for leaving.
func _init(p_player_id: int, p_unit_id: int, p_boat_id: int, p_stays_aboard := false) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	boat_id = p_boat_id
	stays_aboard = p_stays_aboard


func execute(game: Match) -> void:
	if boat_id == 0:
		_leave(game)
		return
	var boat := game.entities.get_unit(boat_id)
	for crew in own_units(game, PackedInt32Array([unit_id])):
		if boat and can_take(crew, boat):
			if crew.horses == Unit.Horses.RIDDEN:
				crew.set_horses(Unit.Horses.LED)
			boat.follow_captain()
			boat.led().crew_id = crew.entity_id
			boat.take_aboard(crew)


func _leave(game: Match) -> void:
	var boat := helmed_by(game, player_id, unit_id)
	if boat == null:
		return
	if stays_aboard:
		boat.clear_orders()
	elif boat.put_ashore(boat.global_position, ASHORE):
		boat.clear_orders()
		var crew := game.entities.get_unit(unit_id)
		if crew:
			crew.follow_captain()
	else:
		EventBus.notice.emit(player_id, "Too far from the shore to land")


static func can_take(crew: Unit, boat: Unit) -> bool:
	return (crew.led() != null and crew.data.can_be_led() and boat.owner_id == crew.owner_id and boat.data.is_boat
			and boat.led() == null and ((crew.global_position - boat.global_position) * Vector3(1, 0, 1)).length() <= REACH + boat.data.radius)


## The boat that this squad steers, or null.
static func helmed_by(game: Match, player: int, squad_id: int) -> Unit:
	for boat in game.entities.units_of(player):
		if boat.data.is_boat and boat.led() and boat.led().crew_id == squad_id:
			return boat
	return null
