class_name WallPlanCommand
extends Command
## Orders a ring of walls around a keep or village, or what should become of it. See [WallPlan].

var building_id: int
var plan: StringName


func _init(p_player_id: int, p_building_id: int, p_plan: StringName) -> void:
	super(p_player_id)
	building_id = p_building_id
	plan = p_plan


func execute(game: Match) -> void:
	var centre := game.entities.get_building(building_id)
	if centre and centre.owner_id == player_id and WallPlan.ALL.has(plan) and WallPlan.of(plan) in game.town_walls.plans(centre):
		game.town_walls.decide(centre, plan)
