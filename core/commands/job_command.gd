class_name JobCommand
extends Command
## Puts a free worker on a job, or takes one off it; see [Jobs].

var job: Jobs.Job
var adds: bool


func _init(p_player_id: int, p_job: Jobs.Job, p_adds: bool) -> void:
	super(p_player_id)
	job = p_job
	adds = p_adds


func execute(game: Match) -> void:
	if adds:
		var why := Jobs.assign(game, player_id, job)
		if not why.is_empty():
			EventBus.notice.emit(player_id, why)
	elif not Jobs.release(game, player_id, job):
		EventBus.notice.emit(player_id, "Nobody works at that")
