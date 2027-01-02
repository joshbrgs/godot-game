extends Node
## Autoload. Only for events that unrelated systems care about; anything local
## should be a signal on the node itself.

## How much a notice matters. [enum Weight.REPLY] answers what the player just did and shows at once. The others are news, which wait
## until there is time to read them; see [Notices]. Small things are left out when there is much to tell, grave ones go first.
enum Weight { REPLY, SMALL, NEWS, GRAVE }

@warning_ignore_start("unused_signal")
signal selection_changed(selected: Array[Selectable])
## Short player-facing message, e.g. why an order failed.
signal notice(player_id: int, text: String)
## One of a squad that is led in person says something. [param who] is their number in it.
signal spoke(unit: Unit, who: int, words: String)
## [param winner] is a player id, or [constant VictorySystem.DRAW].
signal match_ended(winner: int)

## What the notice that is being told weighs, and what it is about. For those who listen to [signal notice].
var weight := Weight.REPLY
var topic := &""


## News for a player. Small things about the same [param about] are not told again for a while.
func tell(player_id: int, text: String, p_weight := Weight.NEWS, about := &"") -> void:
	weight = p_weight
	topic = about
	notice.emit(player_id, text)
	weight = Weight.REPLY
	topic = &""
