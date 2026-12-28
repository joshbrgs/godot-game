extends Node
## Autoload. Only for events that unrelated systems care about; anything local
## should be a signal on the node itself.

@warning_ignore_start("unused_signal")
signal selection_changed(selected: Array[Selectable])
## Short player-facing message, e.g. why an order failed.
signal notice(player_id: int, text: String)
## [param winner] is a player id, or [constant VictorySystem.DRAW].
signal match_ended(winner: int)
