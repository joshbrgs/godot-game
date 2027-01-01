class_name Drill
extends RefCounted
## What each formation is good and bad for, as long as a unit keeps it: how hard it is hit, how hard it charges and how fast
## it marches. What a shield wall does besides is up to [member Unit.walled]. See [ArmyFormation].

## What is left of shots at them, and of blows up close.
var shots := 1.0
var blows := 1.0
## What is left of blows from horseback; they hit back at riders harder by as much.
var horse := 1.0
## What is left of their own blows.
var strikes := 1.0
## How much of it counts that somebody comes from the flank or from behind; 1 as for everybody.
var flanks := 1.0
## The first blow of each after a run-up, and the nerve it costs those who are hit.
var charge := 1.0
var terror := 0.0
var pace := 1.0
## Whether charges break on them.
var braces := false
## For the player, in a few words.
var says := ""

static var _all: Dictionary[int, Drill] = {}


static func of(shape: int) -> Drill:
	if _all.is_empty():
		_fill()
	return _all.get(shape, _all[ArmyFormation.Shape.LINE])


static func _fill() -> void:
	var line := _add(ArmyFormation.Shape.LINE, "everybody gets to fight")
	line.strikes = 1.05
	var wall := _add(ArmyFormation.Shape.SHIELD_WALL, "shields catch most of what comes from the front; slow")
	wall.horse = 0.8
	var square := _add(ArmyFormation.Shape.BLOCK, "horse breaks on it and it has no open flank; a good mark for archers")
	square.braces = true
	square.horse = 0.45
	square.flanks = 0.0
	square.shots = 1.25
	square.pace = 0.85
	var circle := _add(ArmyFormation.Shape.CIRCLE, "safe from every side; hardly moves or hits back")
	circle.braces = true
	circle.horse = 0.45
	circle.flanks = 0.0
	circle.blows = 0.85
	circle.strikes = 0.8
	circle.pace = 0.6
	var wedge := _add(ArmyFormation.Shape.WEDGE, "breaks into a line after a run-up; its flanks are open")
	wedge.charge = 3.0
	wedge.terror = 0.22
	wedge.flanks = 1.5
	var column := _add(ArmyFormation.Shape.COLUMN, "marches fast; bad to be caught in")
	column.pace = 1.2
	column.strikes = 0.85
	column.flanks = 2.0
	var loose := _add(ArmyFormation.Shape.LOOSE, "few arrows and stones find anybody; weak up close and against horse")
	loose.shots = 0.6
	loose.blows = 1.2
	loose.horse = 1.25
	loose.pace = 1.05


static func _add(shape: int, says: String) -> Drill:
	var drill := Drill.new()
	drill.says = says
	_all[shape] = drill
	return drill
