extends CombatState
## Hold position: fight whatever comes close, then go back.

## How far a unit will be drawn from where it was standing.
const LEASH := 14.0

var _home: Vector3
var _returning := false


func enter(context: Variant) -> void:
	super(context)
	_home = unit.global_position
	_returning = false
	unit.mover.stop()
	unit.health.damaged.connect(_on_damaged)


func exit() -> void:
	unit.health.damaged.disconnect(_on_damaged)


func physics_update(delta: float) -> void:
	if _returning:
		_returning = unit.mover.is_moving()
		return
	search()
	var target := current_target()
	if target:
		var strayed := unit.global_position.distance_to(_home) > LEASH
		if strayed and not unit.attacker.in_range(target):
			_go_home()
		elif not fight(target, delta):
			ignore_target()
	elif _target_id != 0:
		_go_home()


func _go_home() -> void:
	set_target(null)
	_returning = true
	unit.mover.move_to(_home)


## Hit from beyond sight: go after the attacker instead of standing there.
func _on_damaged(attacker_id: int) -> void:
	if unit.data.attack and not unit.data.attack.siege and not _returning and current_target() == null:
		set_target(unit.game.entities.get_health(attacker_id))
