extends UnitState
## Running for their lives, away from the enemy, until they rally; see [Nerve].

## Seconds between choosing where to run, and how far ahead.
const LOOK := 0.5
const AHEAD := 14.0

var _left := 0.0


func enter(_context: Variant) -> void:
	_left = 0.0


func exit() -> void:
	unit.mover.stop()


func physics_update(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = LOOK
	var away := unit.nerve.away()
	if away == Vector3.ZERO:
		unit.mover.stop() # Got away: they catch their breath.
		return
	unit.mover.move_to(unit.game.navigation.clamp_to_navmesh(unit.global_position + away * AHEAD, unit.owner_id))
