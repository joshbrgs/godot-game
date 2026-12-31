extends UnitState
## Walk to a building site and work on it until it is complete, or repair a finished building.

const REACH := 2.5
## The next piece of a bridge is worked on from the last one.
const BRIDGE_REACH := 6.0
## How far away they look for something else to do.
const NEARBY := 40.0

var _target_id: int
var _repairing := false


func enter(context: Variant) -> void:
	var order: UnitOrder = context
	_target_id = order.target_id
	var building := unit.game.entities.get_building(_target_id)
	if building:
		_repairing = building.is_complete()
		unit.mover.move_to(building.approach_point(unit.global_position, unit.data.radius + 0.5))


## Then they look for something else to do by themselves: another site nearby, or work in what they have just built, or
## else where somebody is missing.
func _go_on(built: Building) -> void:
	if unit.owner_id == Match.LOCAL_PLAYER:
		unit.finish_order() # Back to their job, if they have one, or free for the next plan; see [Jobs].
		return
	if _repairing or built == null or not unit.data.can_gather() or not unit.data.can_build() or unit.has_plans():
		unit.finish_order()
		return
	var next := _site_nearby()
	if next:
		unit.finish_order()
		unit.issue_order(UnitOrder.build(next.entity_id))
		return
	if built.data.takes_helpers or built.data.speeds_chopping:
		unit.issue_order(UnitOrder.gather(built.data.income_kind if built.data.takes_helpers else Account.Kind.WOOD, built.global_position))
		return
	unit.finish_order()
	if not unit.is_idle():
		return
	var here := unit.global_position
	var place := unit.game.economy.short_of_hands(unit.owner_id, here, NEARBY)
	if place:
		unit.issue_order(UnitOrder.gather(place.data.income_kind, place.global_position))
	elif unit.game.forest.nearest(unit.owner_id, here, NEARBY) != null and unit.game.economy.nearest_drop_off(unit.owner_id, here):
		unit.issue_order(UnitOrder.gather(Account.Kind.WOOD, here))


## One of our own that nobody is at.
func _site_nearby() -> Building:
	var best: Building = null
	var here := unit.global_position
	for site in unit.game.entities.all_buildings():
		if (site.owner_id != unit.owner_id or site.is_complete() or site.awaits > 0 or site.founders > 0 or site.data.is_for_soldiers() or site.distance_to(here) > NEARBY
				or (best and site.distance_to(here) >= best.distance_to(here))):
			continue
		if not unit.game.entities.units_of(unit.owner_id).any(func(u: Unit) -> bool: return u != unit and u.is_going_to_build(site.entity_id)):
			best = site
	return best


func physics_update(delta: float) -> void:
	var building := unit.game.entities.get_building(_target_id)
	if building == null or (not building.needs_repair() if _repairing else building.is_complete()):
		_go_on(building)
		return
	# Distance is zero inside the footprint: step out first instead of building on ourselves.
	var distance := building.distance_to(unit.global_position)
	if distance > 0.0 and distance <= (BRIDGE_REACH if building.data.is_bridge else REACH):
		unit.mover.stop()
		unit.mover.face(building.global_position, delta)
		if unit.data.is_caravan:
			if building.awaits > 0:
				if unit.haul:
					unit.game.cargo.unload(unit)
				building.take_caravan()
				unit.game.entities.remove(unit.entity_id)
			else:
				unit.finish_order()
		elif not _repairing:
			building.add_work((1.0 if building.data.is_for_soldiers() else unit.build_speed()) * delta)
		elif not building.repair(unit.build_speed() * delta):
			EventBus.notice.emit(unit.owner_id, "Not enough resources to repair")
			unit.finish_order()
	elif not unit.mover.is_moving():
		EventBus.notice.emit(unit.owner_id, "%s can't reach the building" % ("Caravan" if unit.data.is_caravan else "Builder"))
		unit.finish_order()
