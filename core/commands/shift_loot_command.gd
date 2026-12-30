class_name ShiftLootCommand
extends Command
## A captain moves one thing by hand between the ground, the pack, what they wear and a wagon nearby; see
## [method SpoilsSystem.shift].

var unit_id: int
## A kind of goods, [constant SpoilsSystem.ARROWS], or the name of a weapon or a piece of gear.
var what: String
var from: SpoilsSystem.Place
var to: SpoilsSystem.Place


func _init(p_player_id: int, p_unit_id: int, p_what: String, p_from: SpoilsSystem.Place, p_to: SpoilsSystem.Place) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	what = p_what
	from = p_from
	to = p_to


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if unit.led():
			game.spoils.shift(unit, what, from, to)
