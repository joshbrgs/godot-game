class_name MoveBuildingCommand
extends Command
## Turns a building on the spot, or takes it down to put it up elsewhere. That costs part of the wood, and workers have
## to do part of the work again. What nobody has begun yet moves for nothing.

## Share of its wood that is lost, and of the work that is still done afterwards.
const WASTE := 0.3
const KEPT := 0.5
## How many workers are called there, from how far away.
const HANDS := 3
const CALL := 60.0

var building_id: int
var cell: Vector2i
var turns: int


func _init(p_player_id: int, p_building_id: int, p_cell: Vector2i, p_turns: int) -> void:
	super(p_player_id)
	building_id = p_building_id
	cell = p_cell
	turns = p_turns


static func price_of(building: Building) -> Cost:
	var price := Cost.new()
	price.wood = ceili(building.data.cost.wood * WASTE) if building.is_started() else 0
	return price


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	if building == null or building.owner_id != player_id or not building.data.can_move() or building.breached:
		return
	if building.cells == Rect2i(cell, building.data.rotated_size(turns)):
		building.turn_to(turns)
		return
	game.placement.ignoring = building_id
	var result := game.placement.check(building.data, cell, turns, player_id)
	game.placement.ignoring = 0
	if result != PlacementSystem.Result.OK:
		EventBus.notice.emit(player_id, PlacementSystem.describe(result))
		return
	if not game.economy.try_spend(player_id, price_of(building)):
		return
	var account := game.economy.account(player_id)
	if building.upgrader.is_working():
		account.refund(building.upgrader.project.cost)
	for unit in building.producer.queue():
		account.refund(unit.cost)
	var hands := _hands(game, building)
	var done := building.progress() * building.data.build_time * (KEPT if building.is_complete() else 1.0)
	var moved := game.entities.relocate(building, cell, turns, done)
	for worker in hands:
		worker.issue_order(UnitOrder.build(moved.entity_id))


## Whoever is building it, or else the closest workers who aren't building anything.
func _hands(game: Match, building: Building) -> Array[Unit]:
	var workers := game.entities.units_of(player_id).filter(func(u: Unit) -> bool:
		return u.data.can_build() and not u.data.is_caravan and u.global_position.distance_to(building.global_position) < CALL)
	var here := workers.filter(func(u: Unit) -> bool: return u.order and u.order.state == &"Build" and u.order.target_id == building_id)
	if here or not building.is_started():
		return here
	workers = workers.filter(func(u: Unit) -> bool: return not (u.order and u.order.state == &"Build"))
	workers.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.global_position.distance_squared_to(building.global_position) < b.global_position.distance_squared_to(building.global_position))
	return workers.slice(0, HANDS)
