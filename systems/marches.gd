class_name Marches
extends Node
## Keeps those who were sent off together in step, so that they get there as the line, wedge or wall that they are: everybody
## at the pace of the slowest, those ahead holding back until the others have caught up. Ends for whoever meets somebody
## to fight, is told something else, or arrives. See [SectionCommand].

const INTERVAL := 6
## For each metre that somebody is ahead of the others they slow down by this much, or hurry if behind, within limits.
const PER_METRE := 0.12
const LEAST := 0.55
const MOST := 1.15
## The last few metres everybody finds their place on their own.
const CLOSE := 2.5


class March:
	var ids: PackedInt32Array
	var orders: Array[UnitOrder] = []


var all: Array[March] = []

var _game: Match


func setup(game: Match) -> void:
	_game = game


## Everyone of [param units] was just sent to their place in one formation.
func begin(units: Array) -> void:
	if units.size() < 2:
		return
	var march := March.new()
	for unit: Unit in units:
		if unit.order == null:
			continue
		march.ids.append(unit.entity_id)
		march.orders.append(unit.order)
	all.append(march)


func _physics_process(_delta: float) -> void:
	if all.is_empty() or Engine.get_physics_frames() % INTERVAL != 0:
		return
	all = all.filter(_keep_step)


func _keep_step(march: March) -> bool:
	var still: Array[Unit] = []
	var left := PackedFloat32Array()
	var slowest := INF
	var mean := 0.0
	var ids := PackedInt32Array()
	var orders: Array[UnitOrder] = []
	for i in march.ids.size():
		var unit := _game.entities.get_unit(march.ids[i])
		if unit == null:
			continue
		var order := march.orders[i]
		var way := (order.position - unit.global_position) * Vector3(1, 0, 1)
		if unit.order != order or way.length() < CLOSE:
			unit.mover.in_step = 1.0
			continue # Done, or somewhere else to be.
		ids.append(unit.entity_id)
		orders.append(order)
		if unit.quarry != 0 or not unit.mover.is_moving():
			unit.mover.in_step = 1.0
			continue # Held up. They may come along later.
		still.append(unit)
		left.append(way.length())
		mean += way.length()
		slowest = minf(slowest, unit.mover.speed)
	march.ids = ids
	march.orders = orders
	if still:
		mean /= still.size()
	for i in still.size():
		var pace := slowest * clampf(1.0 + (left[i] - mean) * PER_METRE, LEAST, MOST)
		still[i].mover.in_step = clampf(pace / maxf(still[i].mover.speed, 0.01), 0.1, MOST)
	if ids.size() < 2:
		for unit in still:
			unit.mover.in_step = 1.0
		return false
	return true
