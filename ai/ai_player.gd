class_name AiPlayer
extends Node
## A computer opponent. It plays by the same rules as a person: it acts only through
## [Command]s, pays the same prices and earns the same income.
## It is limited by the fog of war too; see [AiIntel].

enum Difficulty { EASY, NORMAL, HARD }

@export var player_id := 1
## Changes only how fast it decides and when it attacks; it never cheats.
@export var difficulty := Difficulty.NORMAL

## Seconds between decisions.
var think_interval: float
## No attack before this many seconds; see [method attack_time].
var first_attack_time: float
## It raids before it lays siege: no keep before so many times [method attack_time].
var patience: float
## Gold value of the first attack force, and how much each later one adds.
var first_attack_strength: float
var attack_growth: float

## Ticks between looking for a chance to use abilities. A charge can't wait for the next plan.
const ABILITY_INTERVAL := 15
## How many times its price it wants to have before it buys armour.
const RICH := 5.0
## And the gold that is for everything else, above all at the start.
const RESERVE := 700.0
## How long they wait before they besiege anybody, by difficulty.
const EAGER: Array[float] = [1.5, 1.0, 0.7]

var game: Match
var intel: AiIntel
var scout: AiScout
var economy: AiEconomy
var army: AiArmy
var spells: AiSpells
var navy: AiNavy
var settler: AiSettler
var digger: AiDigger
var undertaker: AiUndertaker
var diplomat: AiDiplomat
var warden: AiWarden
## Seconds since the match began.
## How far it sends the bitten to a shrine.
const HOSPITAL := 80.0

var time := 0.0

var _patients: Dictionary[int, bool] = {}

var _next_think := 0.0
## It plans for the army and the economy in turns, to spread the work over time.
var _economy_next := false


func _ready() -> void:
	game = get_parent()
	match difficulty:
		Difficulty.EASY: _tune(4.0, 360.0, 400.0, 100.0, 6.0)
		Difficulty.NORMAL: _tune(2.0, 240.0, 500.0, 200.0, 4.0)
		Difficulty.HARD: _tune(0.75, 150.0, 600.0, 250.0, 2.0)
	intel = AiIntel.new(self)
	scout = AiScout.new(self)
	economy = AiEconomy.new(self)
	army = AiArmy.new(self)
	spells = AiSpells.new(self)
	navy = AiNavy.new(self)
	settler = AiSettler.new(self)
	digger = AiDigger.new(self)
	undertaker = AiUndertaker.new(self)
	diplomat = AiDiplomat.new(self)
	warden = AiWarden.new(self)
	EventBus.match_ended.connect(func(_winner: int) -> void: set_physics_process(false))


func _physics_process(delta: float) -> void:
	if NavigationServer3D.map_get_iteration_id(game.navigation.map) == 0:
		return # The first navmesh isn't ready yet.
	time += delta
	if Engine.get_physics_frames() % ABILITY_INTERVAL == player_id:
		army.use_abilities(units())
	if time < _next_think:
		return
	if _next_think == 0.0:
		# So that several AIs don't all think at the same moment.
		_next_think = time + think_interval / 2.0 * player_id / game.player_count
		return
	_next_think = time + think_interval / 2.0
	if home() == null:
		settler.think()
	_look_after_finds()
	_replace_horses()
	undertaker.fetch()
	_tend_cursed()
	_buy_gear()
	if _economy_next:
		economy.think()
		diplomat.think()
		warden.think()
	else:
		intel.update()
		army.think()
	_economy_next = not _economy_next


func _tune(interval: float, attack_time: float, strength_wanted: float, growth: float, p_patience: float) -> void:
	think_interval = interval
	first_attack_time = attack_time
	first_attack_strength = strength_wanted
	attack_growth = growth
	patience = p_patience


## Sends loaded wagons on that lost their way, and hands out what lies in the armoury.
func _look_after_finds() -> void:
	for wagon in game.cargo.laden(player_id):
		var goal: Variant = game.cargo.way_home(wagon) if wagon.is_idle() and not army.is_away(wagon) else null
		if goal != null:
			submit(MoveCommand.new(player_id, PackedInt32Array([wagon.entity_id]), goal))
	var store := game.cargo.armoury(player_id)
	if store.is_empty():
		return
	var there := game.cargo.those_at_armoury(player_id, units())
	var seen := {} # There can be hundreds, but of few kinds.
	for weapon: Dictionary in store:
		if seen.has(weapon.name):
			continue
		seen[weapon.name] = true
		var bearer := game.digs.best_bearer(weapon, there)
		if bearer:
			submit(EquipCommand.new(player_id, bearer.entity_id, weapon.name))
			return


## Those who lost their horses get new ones, once they are home and there is money.
func _replace_horses() -> void:
	var stables := game.entities.houses_of(player_id).filter(func(b: Building) -> bool: return b.data.sells_horses and b.is_complete())
	if stables.is_empty():
		return
	for unit in units():
		if unit.mounts >= unit.squad.alive or not (unit.data.is_cavalry() or unit.horses != Unit.Horses.NONE) or not unit.is_idle() or army.is_away(unit):
			continue
		if game.economy.account(player_id).gold < unit.horse_price().gold * RICH / 2.0 or game.economy.account(player_id).food < unit.horse_price().food * RICH / 2.0:
			continue
		if RideCommand.is_at_stable(game, unit):
			submit(RideCommand.new(player_id, unit.entity_id, true))
		else:
			submit(MoveCommand.new(player_id, PackedInt32Array([unit.entity_id]), stables[0].approach_point(unit.global_position, 2.0)))


## Sends those with a fever to a shrine at home. It makes the best of those who turned all the same.
func _tend_cursed() -> void:
	for unit in units():
		if unit.curse == null or unit.curse.is_embraced():
			continue
		if unit.curse.is_turned():
			submit(CurseCommand.new(player_id, PackedInt32Array([unit.entity_id]), Curse.Choice.EMBRACE))
			continue
		var shrine := game.curses.shrine_near(unit, HOSPITAL)
		var is_new := shrine != null and not _patients.has(unit.entity_id)
		if is_new:
			_patients[unit.entity_id] = true
		if shrine and (is_new or unit.is_idle()) and shrine.distance_to(unit.global_position) > CurseSystem.SHRINE_REACH * 0.6:
			submit(MoveCommand.new(player_id, PackedInt32Array([unit.entity_id]), shrine.approach_point(unit.global_position, 2.0)))


## Bitten, and on the way to a shrine or at one. Nobody else gives them orders meanwhile.
func is_patient(unit: Unit) -> bool:
	return unit.curse != null and not unit.curse.is_turned() and _patients.has(unit.entity_id)


## Armour for its best squads, once there is so much money that nothing else goes without.
func _buy_gear() -> void:
	var account := game.economy.account(player_id)
	if account.gold < RESERVE:
		return
	var veterans := game.cargo.those_at_armoury(player_id, units()).filter(func(u: Unit) -> bool: return u.squad.alive * 2 > u.squad.size)
	veterans.sort_custom(func(a: Unit, b: Unit) -> bool: return a.squad.experience > b.squad.experience)
	var choice := game.cargo.wares(player_id)
	choice.reverse()
	choice = choice.filter(func(gear: GearData) -> bool:
		var price := game.cargo.price(player_id, gear)
		return (account.gold >= price.gold * RICH and account.ore >= price.ore * RICH
				and account.wood >= price.wood * RICH and account.food >= price.food * RICH))
	for unit: Unit in veterans.slice(0, 4):
		for gear in choice:
			if game.digs.can_bear(unit, gear.item()):
				submit(BuyGearCommand.new(player_id, gear.id, unit.entity_id))
				return


## When the first attack may start. Everything is further apart on large maps.
func attack_time() -> float:
	return first_attack_time * maxf(sqrt(game.terrain.size / 128.0), 1.0)


## Whether it is time to go after keeps.
func may_besiege() -> bool:
	return time >= attack_time() * patience and game.sieges.is_time(player_id, EAGER[difficulty])


## The same for the keeps of one kingdom: its only one has to wait much longer.
func may_besiege_keeps_of(owner_id: int) -> bool:
	return may_besiege() and not game.sieges.is_spared(owner_id, EAGER[difficulty])


## What it remembers and plans. The rest it can see for itself.
func save_state() -> Dictionary:
	return {
		time = time,
		next_think = _next_think,
		economy_next = _economy_next,
		intel = intel.save_state(),
		scout = scout.save_state(),
		economy = economy.save_state(),
		army = army.save_state(),
		navy = navy.save_state(),
		digger = digger.save_state(),
		diplomat = diplomat.save_state(),
	}


func load_state(state: Dictionary) -> void:
	time = state.time
	_next_think = state.next_think
	_economy_next = state.economy_next
	intel.load_state(state.intel)
	scout.load_state(state.scout)
	digger.load_state(state.digger)
	economy.load_state(state.economy)
	army.load_state(state.army)
	navy.load_state(state.get("navy", {}))
	diplomat.load_state(state.get("diplomat", {}))


func submit(command: Command) -> void:
	game.commands.submit(command)


func account() -> Account:
	return game.economy.account(player_id)


## All but lords, who take no orders, and boats, which are up to [AiNavy].
func units() -> Array[Unit]:
	return game.entities.units_of(player_id).filter(func(u: Unit) -> bool: return not u.data.is_lord and not u.data.is_boat)


func buildings() -> Array[Building]:
	return game.entities.buildings_of(player_id)


## Our oldest keep, or null.
func home() -> Building:
	for building in buildings():
		if building.data.is_base:
			return building
	return null


## Fighting value of some units, in gold, scaled by what is left of them and their rank.
static func strength(of_units: Array[Unit]) -> float:
	var total := 0.0
	for unit in of_units:
		if unit.data.attack:
			total += unit.data.cost.total() * unit.squad.strength()
	return total


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
