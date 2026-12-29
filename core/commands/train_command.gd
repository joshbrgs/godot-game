class_name TrainCommand
extends Command

var building_id: int
var unit_type: StringName


func _init(p_player_id: int, p_building_id: int, p_unit_type: StringName) -> void:
	super(p_player_id)
	building_id = p_building_id
	unit_type = p_unit_type


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	if building == null or building.owner_id != player_id:
		return
	for unit in building.trainable():
		if unit.id == unit_type and building.producer.can_train(unit):
			_train(game, building.producer, unit)
			return


func _train(game: Match, producer: Producer, unit: UnitData) -> void:
	if producer.queue().size() >= Producer.MAX_QUEUE:
		EventBus.notice.emit(player_id, "Training queue is full")
	elif unit.can_build() and game.economy.worker_count(player_id) >= game.economy.worker_limit(player_id):
		EventBus.notice.emit(player_id, "Worker limit reached (%d). Upgrading a keep raises it" % game.economy.worker_limit(player_id))
	elif game.economy.population(player_id) + unit.population > game.economy.population_cap(player_id):
		EventBus.notice.emit(player_id, "Not enough population: build houses, or wait for villagers to move in")
	elif game.economy.try_spend(player_id, game.heroes.price_of(unit, player_id)):
		producer.enqueue(unit)
