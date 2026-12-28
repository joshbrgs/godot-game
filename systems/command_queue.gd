class_name CommandQueue
extends Node
## The only way to change the match from outside. Commands run on the next
## simulation tick, in the order they were submitted.

var _game: Match
var _pending: Array[Command] = []


func setup(game: Match) -> void:
	_game = game


func submit(command: Command) -> void:
	_pending.append(command)


func _physics_process(_delta: float) -> void:
	flush()


## Runs what is waiting now instead of on the next tick.
func flush() -> void:
	var batch := _pending
	_pending = []
	for command in batch:
		command.execute(_game)
