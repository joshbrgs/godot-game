extends CombatState
## Keep close to one of our own units, and fight whoever comes near it. Sneaks when it does.

## Falls in behind when further away than this, and drops any fight when further than the other.
const CLOSE := 4.5
const LOST := 13.0
## Looks for enemies this far away.
const WATCH := 9.0
const INTERVAL := 0.4
## Those with a place in the march let it drift so far before they catch up.
const OUT_OF_PLACE := 2.0

var _leader_id: int
var _wait := 0.0


func enter(context: Variant) -> void:
	super(context)
	_leader_id = (context as UnitOrder).target_id
	_wait = 0.0


func physics_update(delta: float) -> void:
	var leader := unit.game.entities.get_unit(_leader_id)
	if leader == null or leader.owner_id != unit.owner_id:
		unit.finish_order()
		return
	if leader.sneaking != unit.sneaking and unit.can_sneak():
		unit.set_sneaking(leader.sneaking)
	var distance := ((leader.global_position - unit.global_position) * Vector3(1, 0, 1)).length()
	if distance > LOST + unit.march_at.length() or unit.sneaking:
		set_target(null)
	elif unit.data.attack:
		search(maxf(WATCH, unit.attacker.reach))
		var target := current_target()
		if target:
			if not fight(target, delta):
				ignore_target()
			return
	_wait -= delta
	if unit.march_at:
		var post := leader.global_position + unit.march_at.rotated(Vector3.UP, leader.global_rotation.y)
		var off := ((post - unit.global_position) * Vector3(1, 0, 1)).length()
		if off > OUT_OF_PLACE and _wait <= 0.0:
			_wait = INTERVAL
			unit.mover.move_to(unit.game.navigation.closest_point(post))
		elif off < 0.6:
			unit.mover.stop()
		return
	if distance > CLOSE and _wait <= 0.0:
		_wait = INTERVAL
		# Everyone has a place of their own behind the leader, whichever way that one looks.
		var aside := deg_to_rad(110.0 + posmod(unit.entity_id * 47, 140))
		var place := leader.global_position + (-leader.global_basis.z).rotated(Vector3.UP, aside) * CLOSE * 0.8
		unit.mover.move_to(unit.game.navigation.closest_point(place))
	elif distance < CLOSE * 0.6:
		unit.mover.stop()
