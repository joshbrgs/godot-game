class_name WatchCommand
extends Command
## Puts squads on the night watch of the keep or village nearest to them, or takes them off it. See [Watch].

var unit_ids: PackedInt32Array
var serves: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_serves: bool) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	serves = p_serves


func execute(game: Match) -> void:
	var full: Building = null
	for unit in own_units(game, unit_ids):
		if not serves:
			if game.watch.has(unit):
				game.watch.relieve(unit)
				unit.clear_orders()
		elif not game.watch.has(unit) and Watch.may_serve(unit) and not game.watch.enlist(unit):
			full = game.watch.home_near(player_id, unit.global_position)
			if full == null:
				EventBus.notice.emit(player_id, "There is no keep or village to watch over")
				return
	if full:
		EventBus.notice.emit(player_id, "The watch of the %s is %d squads at most" % [full.title(), Watch.posts(full)])
