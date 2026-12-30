extends UnitState
## Roll up to an enemy wall, then stay there so that the owner's units can climb over it. Bowmen in a siege tower shoot at
## whoever is near. A ladder stands where it was put up, until those on the wall push it over.

const REACH := 1.5
## The bowmen aboard a tower, as a share of a squad of archers, and seconds between their shots.
const BOWMEN := 0.7
const RELOAD := 1.6
## Where they shoot from: the top of the tower.
const BOWMEN_HEIGHT := 5.2
## How close to the top of a ladder defenders have to be to push it, and seconds that takes. One of our own up there keeps
## them from it.
const PUSH_REACH := 3.4
const PUSH_TIME := 4.0
const PUSH_INTERVAL := 5

var _wall_id: int
var _docked := false
var _reload := RELOAD
var _pushed := 0.0


func enter(context: Variant) -> void:
	var order: UnitOrder = context
	_wall_id = order.target_id
	_docked = false
	_pushed = 0.0
	var wall := unit.game.entities.get_building(_wall_id)
	if wall and not unit.data.is_ladder():
		unit.mover.move_to(wall.approach_point(unit.global_position, unit.data.radius + 0.5))


func exit() -> void:
	if _docked:
		unit.game.navigation.close_passage(unit.entity_id)
		unit.mover.avoidance_enabled = true


func physics_update(delta: float) -> void:
	var wall := unit.game.entities.get_building(_wall_id)
	if not unit.data.is_ladder():
		_shoot(delta)
	elif _docked and wall and (Engine.get_physics_frames() + unit.entity_id) % PUSH_INTERVAL == 0:
		_be_pushed(wall, delta * PUSH_INTERVAL)
	if wall == null or not unit.game.diplomacy.are_enemies(unit.owner_id, wall.owner_id):
		unit.finish_order()
	elif _docked and not unit.data.is_ladder():
		unit.mover.face(wall.global_position, delta)
	elif not _docked and wall.distance_to(unit.global_position) <= unit.data.radius + REACH:
		_dock(wall)
	elif not _docked and not unit.mover.is_moving():
		_give_up("Siege tower can't reach that wall")


func _shoot(delta: float) -> void:
	_reload -= delta
	if _reload > 0.0:
		return
	_reload = RELOAD
	var bows := unit.game.archer.attack
	var target := unit.game.combat.find_target(unit.owner_id, unit.global_position, bows.reach)
	if target and target.entity is Unit and unit.game.fog.is_known(unit.owner_id, target):
		unit.game.combat.launch(bows, unit.entity_id, unit.owner_id, unit.global_position + Vector3.UP * BOWMEN_HEIGHT, target, BOWMEN)


## By enemies on the wall, for as long as nobody of ours is up there with them.
func _be_pushed(wall: Building, seconds: float) -> void:
	var game := unit.game
	var pushing := false
	for other in game.combat.units_near(wall.global_position, PUSH_REACH):
		if other.data.is_machine() or not game.combat.is_on_wall(other.global_position):
			continue
		if other.owner_id == unit.owner_id:
			_pushed = 0.0
			return
		pushing = pushing or game.diplomacy.are_enemies(other.owner_id, unit.owner_id)
	_pushed = _pushed + seconds if pushing else 0.0
	if _pushed >= PUSH_TIME:
		EventBus.notice.emit(unit.owner_id, "They pushed a ladder over")
		unit.health.take_damage(INF, 0)


func _dock(wall: Building) -> void:
	unit.mover.stop()
	if not unit.game.navigation.open_passage(
			unit.entity_id, wall.footprint, unit.owner_id, wall.data.height, _way_up(wall)):
		unit.game.navigation.close_passage(unit.entity_id)
		_give_up("No room for a ladder there" if unit.data.is_ladder() else "No way over the wall there: try a straight part")
		return
	_docked = true
	# Others have to get past it to climb.
	unit.mover.avoidance_enabled = false


## Onto a finished rampart, from the side it stands at. Over any other wall, zero.
func _way_up(wall: Building) -> Vector2:
	if not (wall.data.is_rampart() and wall.is_complete()):
		return Vector2.ZERO
	var at := Vector2(unit.global_position.x, unit.global_position.z)
	var gap := at.clamp(wall.footprint.position, wall.footprint.end) - at
	return Vector2(signf(gap.x), 0) if absf(gap.x) > absf(gap.y) else Vector2(0, signf(gap.y))


func _give_up(reason: String) -> void:
	EventBus.notice.emit(unit.owner_id, reason)
	unit.finish_order()
