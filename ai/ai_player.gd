class_name AiPlayer
extends Node
## A computer opponent. It plays by the same rules as a person: it acts only through
## [Command]s, pays the same prices and earns the same income.
## It does see the whole map, until there is fog of war.

enum Difficulty { EASY, NORMAL, HARD }

@export var player_id := 1
## Changes only how fast it decides and when it attacks; it never cheats.
@export var difficulty := Difficulty.NORMAL

## Seconds between decisions.
var think_interval: float
## No attack before this many seconds.
var first_attack_time: float
## Gold value of the first attack force, and how much each later one adds.
var first_attack_strength: float
var attack_growth: float

var game: Match
var economy: AiEconomy
var army: AiArmy
## Seconds since the match began.
var time := 0.0

var _next_think := 0.0


func _ready() -> void:
	game = get_parent()
	match difficulty:
		Difficulty.EASY: _tune(4.0, 360.0, 400.0, 100.0)
		Difficulty.NORMAL: _tune(2.0, 240.0, 500.0, 200.0)
		Difficulty.HARD: _tune(0.75, 150.0, 600.0, 250.0)
	economy = AiEconomy.new(self)
	army = AiArmy.new(self)
	EventBus.match_ended.connect(func(_winner: int) -> void: set_physics_process(false))


func _physics_process(delta: float) -> void:
	time += delta
	if time < _next_think:
		return
	_next_think = time + think_interval
	army.think() # First, because spending depends on whether we are under attack.
	economy.think()


func _tune(interval: float, attack_time: float, strength_wanted: float, growth: float) -> void:
	think_interval = interval
	first_attack_time = attack_time
	first_attack_strength = strength_wanted
	attack_growth = growth


func submit(command: Command) -> void:
	game.commands.submit(command)


func account() -> Account:
	return game.economy.account(player_id)


func units() -> Array[Unit]:
	return game.entities.all_units().filter(func(u: Unit) -> bool: return u.owner_id == player_id)


func enemy_units() -> Array[Unit]:
	return game.entities.all_units().filter(func(u: Unit) -> bool: return u.owner_id != player_id)


func buildings() -> Array[Building]:
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == player_id)


func enemy_buildings() -> Array[Building]:
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id != player_id)


## Our oldest keep, or null.
func home() -> Building:
	return _first_base(buildings())


func enemy_home() -> Building:
	return _first_base(enemy_buildings())


## Fighting value of some units, in gold, scaled by their health.
static func strength(of_units: Array[Unit]) -> float:
	var total := 0.0
	for unit in of_units:
		if unit.data.attack:
			total += (unit.data.cost.gold + unit.data.cost.essence) * unit.health.fraction()
	return total


static func near(of_units: Array[Unit], point: Vector3, radius: float) -> Array[Unit]:
	return of_units.filter(func(u: Unit) -> bool: return flat_distance(u.global_position, point) <= radius)


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _first_base(of_buildings: Array[Building]) -> Building:
	for building in of_buildings:
		if building.data.is_base:
			return building
	return null
