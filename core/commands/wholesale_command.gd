class_name WholesaleCommand
extends Command
## Buys a load of wood, ore or food at one's market, for gold. See [Wholesale].

var kind: Account.Kind


func _init(p_player_id: int, p_kind: Account.Kind) -> void:
	super(p_player_id)
	kind = p_kind


func execute(game: Match) -> void:
	game.trade.buy_wholesale(player_id, kind)
