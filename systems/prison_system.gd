class_name PrisonSystem
extends Node
## Prisoners. When a battle is won, some of the fallen turn out to be alive, and a lord who loses his keep may be, too. They are
## held in the dungeons of keeps, and eat what the others eat.
##
## They can be ransomed, won over once they have had time to think, sent home, or killed. Everybody hears of it; see
## [RenownSystem], and their own ruler remembers, see [method DiplomacySystem.wrong].

signal changed(player_id: int)

const INTERVAL := 30
## Of those who lie on the field, this share is only wounded. They are found by whoever holds it, with a keep to bring them to.
const ALIVE := 0.25
const LORD_LIVES := 0.6
## How many soldiers a keep has room for, and how many more for each further tier. Lords don't count.
const CELLS := 8
const CELLS_PER_TIER := 6
## For a ransom: share of what it costs to train them, and how much more for each rank. Nobody pays as much for those who serve nobody.
const RANSOM := 0.6
const PER_RANK := 0.25
const NOBODYS := 0.5
const LORDS_RANSOM := 250
const LORD_PER_RANK := 90
## What they want to change sides, as a share of their price, and for how long they have to have been there.
const SWAYED := 0.4
const SWAYED_LORD := 200
const THINKS := DayNight.DAY_LENGTH * 0.5
const LORD_THINKS := DayNight.DAY_LENGTH
## Seconds to answer, and before the same can be asked again.
const PATIENCE := 90.0
const SULKING := DayNight.DAY_LENGTH / 4.0
## What one of them eats in a second.
const FOOD := 0.02
## How much their ruler minds, or likes, what becomes of a whole squad. Lords weigh more.
const MINDS := 0.5
const LORDLY := 2.0
const PEOPLES: Array[StringName] = [&"human", &"elf", &"dwarf", &"orc", &"goblin"]
## Nothing is left of them to win over.
const LOST_SOULS: Array[StringName] = [&"thrall"]

var held: Array[Captives] = []
## As [constant ALIVE] and [constant LORD_LIVES]; tests leave nothing to chance.
var alive := ALIVE
var lord_lives := LORD_LIVES

var _game: Match
var _next_id := 1
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.randomize()
	changed.connect(func(_player_id: int) -> void: game.economy.refresh_income())


## Whether that is somebody one can talk to: people, no beasts and none of the dead.
static func can_be_taken(data: UnitData) -> bool:
	return data != null and data.attack != null and data.rig != null and data.rig_folk in PEOPLES and data.id not in LOST_SOULS \
			and not (data.fearless or data.has_nothing or data.lifetime > 0.0 or data.carries_curse != Curse.Kind.NONE or data.is_machine() or data.is_lord)


func of(captor: int) -> Array[Captives]:
	return held.filter(func(c: Captives) -> bool: return c.captor == captor)


## Those of that player whom others hold.
func lost_by(player_id: int) -> Array[Captives]:
	return held.filter(func(c: Captives) -> bool: return c.owner_id == player_id)


func find(id: int) -> Captives:
	for captives in held:
		if captives.id == id:
			return captives
	return null


func capacity(player_id: int) -> int:
	return _dungeons(player_id).reduce(func(total: int, keep: Building) -> int: return total + CELLS + CELLS_PER_TIER * (keep.upgrader.tier - 1), 0)


func count_of(player_id: int) -> int:
	return of(player_id).reduce(func(total: int, c: Captives) -> int: return total + (0 if c.is_lord() else c.count), 0)


## What all of them eat.
func food_upkeep(captor: int) -> float:
	return of(captor).reduce(func(total: float, c: Captives) -> float: return total + c.count * FOOD, 0.0)


func title_of(captives: Captives) -> String:
	if captives.is_lord():
		return captives.lord.name
	return "%d × %s" % [captives.count, _game.get_unit_data(captives.kind).display_name]


## Looks through those who lie on a field that somebody holds. The living are taken away. Returns them.
func search(victor: int, field: Array) -> Array[Captives]:
	var taken: Array[Captives] = []
	var room := capacity(victor) - count_of(victor)
	for body: Spoils in field:
		if room <= 0:
			break
		if not body.is_body() or body not in _game.spoils.heaps or not _game.diplomacy.are_enemies(body.who.owner, victor):
			continue
		if not can_be_taken(_game.get_unit_data(body.who.id)) or _game.spoils.is_kept(body) or _random.randf() >= alive:
			continue
		var group := _add(victor, body.who.owner, body.who.id, 1, 0)
		_game.spoils.carry_off(body)
		if group not in taken:
			taken.append(group)
		room -= 1
	if taken:
		changed.emit(victor)
	return taken


## Whether the lord who lost that keep is alive. Then [param victor] has him.
func seize_lord(lord: Dictionary, owner_id: int, victor: int, at: Vector3) -> Captives:
	if _random.randf() >= lord_lives:
		return null
	_game.burials.is_alive(lord.name, owner_id, at)
	return hold_lord(lord, owner_id, victor)


func hold_lord(lord: Dictionary, owner_id: int, victor: int) -> Captives:
	var type: StringName = lord.get("type", &"")
	var captives := _add(victor, owner_id, type if type else _game.soldier.id, 1, lord.get("rank", 0), lord)
	EventBus.notice.emit(victor, "%s lives, and is your prisoner. See Spoils in the book" % lord.name)
	EventBus.notice.emit(owner_id, "%s is a prisoner of %s" % [lord.name, _game.diplomacy.name_of(victor)])
	changed.emit(victor)
	return captives


# What becomes of them --------------------------------------------------------------------------------------------------

func ransom_for(captives: Captives) -> int:
	if captives.is_lord():
		return LORDS_RANSOM + LORD_PER_RANK * captives.rank
	return maxi(roundi(_worth(captives) * RANSOM * (NOBODYS if captives.owner_id == _game.neutral else 1.0) / 5.0) * 5, 5)


func price_to_sway(captives: Captives) -> int:
	return SWAYED_LORD if captives.is_lord() else maxi(roundi(_worth(captives) * SWAYED / 5.0) * 5, 5)


## Seconds until they have made up their minds.
func thinks_for(captives: Captives) -> float:
	return maxf(captives.since + (LORD_THINKS if captives.is_lord() else THINKS) - _game.time_played, 0.0)


func is_asked(captives: Captives) -> bool:
	return captives.asked_until > _game.time_played


## Why their ruler can't be asked for a ransom now, or an empty string.
func ransom_trouble(captives: Captives) -> String:
	if captives.owner_id == _game.neutral:
		return "Nobody would pay for a lord without land" if captives.is_lord() else ""
	if not _game.diplomacy.is_alive(captives.owner_id):
		return "Nobody is left to pay for them"
	if is_asked(captives):
		return "They are thinking about it"
	if captives.ask_again > _game.time_played:
		return "They won't pay. Ask again later"
	return ""


## Why they don't come over now, or an empty string.
func sway_trouble(captives: Captives) -> String:
	if captives.is_lord() and captives.lord.get("nature", 0) == CourtSystem.Nature.HONOURABLE and _game.diplomacy.is_alive(captives.owner_id):
		return "An honourable lord serves nobody else while his ruler lives"
	if thinks_for(captives) > 0.0:
		return "Needs %s to think about it" % DiplomacySystem.describe_days(thinks_for(captives) / DayNight.DAY_LENGTH)
	if _game.economy.account(captives.captor).gold < price_to_sway(captives):
		return "Wants %d gold" % price_to_sway(captives)
	if _game.economy.population(captives.captor) + _game.get_unit_data(captives.kind).population > _game.economy.population_cap(captives.captor):
		return "No room in your army"
	return ""


## Asks their ruler for gold. For those who serve nobody, friends bring some at once.
func ransom(captives: Captives) -> void:
	var trouble := ransom_trouble(captives)
	if trouble:
		EventBus.notice.emit(captives.captor, trouble)
		return
	if captives.owner_id == _game.neutral:
		_game.economy.account(captives.captor).gold += ransom_for(captives)
		EventBus.notice.emit(captives.captor, "Their friends bring %d gold for %s" % [ransom_for(captives), title_of(captives)])
		_remove(captives)
		return
	captives.asked_until = _game.time_played + PATIENCE
	EventBus.notice.emit(captives.owner_id, DiplomacySystem.at_start("%s hold %s of yours, and want %d gold. See Spoils in the book" % [
			_game.diplomacy.name_of(captives.captor), title_of(captives), ransom_for(captives)]))
	changed.emit(captives.captor)


## Their own ruler answers.
func answer(captives: Captives, pays: bool) -> void:
	if not is_asked(captives):
		return
	var price := ransom_for(captives)
	var account := _game.economy.account(captives.owner_id)
	if pays and account.gold < price:
		EventBus.notice.emit(captives.owner_id, "You don't have that much gold")
		return
	if not pays:
		_decline(captives)
		return
	captives.asked_until = -INF
	account.gold -= price
	_game.economy.account(captives.captor).gold += price
	EventBus.notice.emit(captives.captor, DiplomacySystem.at_start("%s paid %d gold for %s" % [_game.diplomacy.name_of(captives.owner_id), price, title_of(captives)]))
	if captives.captor == Match.LOCAL_PLAYER:
		Audio.play(&"coins")
	_send_home(captives)


func _decline(captives: Captives) -> void:
	captives.asked_until = -INF
	captives.ask_again = _game.time_played + SULKING
	EventBus.notice.emit(captives.captor, DiplomacySystem.at_start("%s won't pay for %s" % [_game.diplomacy.name_of(captives.owner_id), title_of(captives)]))
	changed.emit(captives.captor)


## They change sides, and wait before the keep. A lord comes with a squad of his own, and can rule again.
func sway(captives: Captives) -> void:
	var trouble := sway_trouble(captives)
	if trouble:
		EventBus.notice.emit(captives.captor, trouble)
		return
	_game.economy.account(captives.captor).gold -= price_to_sway(captives)
	EventBus.notice.emit(captives.captor, "%s %s your side now" % [title_of(captives), "is on" if captives.is_lord() else "are on"])
	_come_out(captives, captives.captor)
	_remove(captives)


func release(captives: Captives) -> void:
	var weight := _weight(captives)
	_game.renown.add(captives.captor, RenownSystem.Deed.FREED_LORD if captives.is_lord() else RenownSystem.Deed.FREED)
	_game.court.judge(captives.captor, 2.0 * weight, "You let prisoners go")
	_game.diplomacy.wrong(captives.captor, captives.owner_id, -MINDS * weight)
	EventBus.notice.emit(captives.captor, "%s may go home" % title_of(captives))
	_send_home(captives)


func execute(captives: Captives) -> void:
	var weight := _weight(captives)
	_game.renown.add(captives.captor, RenownSystem.Deed.EXECUTED_LORD if captives.is_lord() else RenownSystem.Deed.EXECUTED)
	_game.court.judge(captives.captor, -6.0 * weight, "You had prisoners killed", 3.0 * weight)
	_game.diplomacy.wrong(captives.captor, captives.owner_id, MINDS * weight)
	EventBus.notice.emit(captives.captor, "%s will not fight anybody again" % title_of(captives))
	EventBus.notice.emit(captives.owner_id, DiplomacySystem.at_start("%s had %s killed" % [_game.diplomacy.name_of(captives.captor), title_of(captives)]))
	_remove(captives)


func save_state() -> Dictionary:
	return {held = held.map(func(c: Captives) -> Array: return c.save_state()), next = _next_id}


## Empty for matches from before there were any.
func load_state(state: Dictionary) -> void:
	_next_id = state.get("next", 1)
	for each: Array in state.get("held", []):
		held.append(Captives.from_state(each))


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0 or held.is_empty():
		return
	for captives: Captives in held.duplicate():
		if captives.asked_until > 0.0 and captives.asked_until <= _game.time_played:
			_decline(captives)
	for player_id in _game.player_count:
		_look_after(player_id)


## Those for whom there is no room any more get away, lords last.
func _look_after(player_id: int) -> void:
	var own := of(player_id)
	if own.is_empty():
		return
	var room := capacity(player_id)
	own.reverse()
	for captives in own:
		if room > 0 and (captives.is_lord() or count_of(player_id) <= room):
			continue
		EventBus.notice.emit(player_id, "%s got away" % title_of(captives))
		_send_home(captives)


## Keeps that aren't being stormed right now.
func _dungeons(player_id: int) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == player_id and b.data.is_base and b.is_complete() and not b.breached)


## Joins others of the same kind, as long as they don't make more than a squad.
func _add(captor: int, owner_id: int, kind: StringName, count: int, rank: int, lord := {}) -> Captives:
	for other in held:
		if lord.is_empty() and not other.is_lord() and other.captor == captor and other.owner_id == owner_id and other.kind == kind and other.rank == rank \
				and other.count + count <= _game.get_unit_data(kind).soldiers and not is_asked(other):
			other.count += count
			return other
	var captives := Captives.new()
	captives.id = _next_id
	_next_id += 1
	captives.captor = captor
	captives.owner_id = owner_id
	captives.kind = kind
	captives.count = count
	captives.rank = rank
	captives.since = _game.time_played
	captives.lord = lord.duplicate(true)
	held.append(captives)
	return captives


func _remove(captives: Captives) -> void:
	held.erase(captives)
	changed.emit(captives.captor)


func _send_home(captives: Captives) -> void:
	if captives.owner_id != _game.neutral and _come_out(captives, captives.owner_id):
		EventBus.notice.emit(captives.owner_id, "%s %s home" % [title_of(captives), "is" if captives.is_lord() else "are"])
	_remove(captives)


## As a squad before the gate of that player's first keep. Null if they have none.
func _come_out(captives: Captives, player_id: int) -> Unit:
	var keeps := _dungeons(player_id)
	if keeps.is_empty():
		return null
	var data := _game.get_unit_data(captives.kind)
	var unit := _game.entities.spawn_unit(data, player_id, _game.navigation.closest_point(keeps[0].door(data.radius + 1.5)))
	if captives.is_lord():
		unit.squad.introduce(_game.faction_of(captives.owner_id))
		unit.squad.names[0] = captives.lord.name
		unit.squad.learn(Squad.needed_for(data, captives.rank))
		unit.relic = captives.lord.get("relic", {})
		unit.put_on(captives.lord.get("gear", {}))
		unit.refresh_stats()
	elif captives.count < data.soldiers:
		var state := unit.save_state()
		var share := float(captives.count) / data.soldiers
		state.alive = captives.count
		state.health *= share
		state.maximum *= share
		state.wounds = state.wounds.slice(0, captives.count)
		unit.load_state(state)
	return unit


func _worth(captives: Captives) -> float:
	var data := _game.get_unit_data(captives.kind)
	return float(data.cost.total()) / data.soldiers * captives.count * (1.0 + PER_RANK * captives.rank)


## Of a whole squad.
func _weight(captives: Captives) -> float:
	return LORDLY if captives.is_lord() else clampf(float(captives.count) / _game.get_unit_data(captives.kind).soldiers, 0.2, 1.0)
