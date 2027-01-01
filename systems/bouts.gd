class_name Bouts
extends Node
## Fights in the ring of the proving grounds, for whoever is led in person: one against one, two against two, three against three,
## and alone against two or three. Blunted weapons: nobody dies, and everybody is as well afterwards as before. Winning
## is how a captain earns the next rank without an army. The first win of each kind in a day counts in full.

## Somebody steps into the ring, and it is over.
signal began(unit_id: int)
signal ended(player_id: int, kind: Kind, won: bool)

enum Kind { DUEL, PAIRS, THREES, ONE_TWO, ONE_THREE }
enum Phase { READY, FIGHT, OVER }

const NAMES: PackedStringArray = ["1 against 1", "2 against 2", "3 against 3", "1 against 2", "1 against 3"]
## How many stand beside the captain, and how many against them.
const SIDES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(0, 2), Vector2i(0, 3)]
## What winning is worth: a share of the way to the next rank, experience for the character, and gold.
const TEACHES: PackedFloat32Array = [0.34, 0.4, 0.5, 0.67, 1.0]
const EXPERIENCE: PackedFloat32Array = [25.0, 35.0, 45.0, 70.0, 120.0]
const PURSES: PackedInt32Array = [20, 25, 30, 60, 120]
## Of the experience for the character, for winning the same again on the same day.
const AGAIN := 0.25
## Seconds before the first blow, and until everybody is gone afterwards.
const READY := 3.0
const AFTER := 3.0
## Who fights there, by the id of the soldiers they are like, and what one of them can take and deals out.
const FIGHTERS: Array[StringName] = [&"soldier", &"legionary", &"berserker"]
const PREFIX := "bout_"
const HEALTH := 54.0
const DAMAGE := 8.5
const COOLDOWN := 1.5
## They take turns with somebody who stands alone: so much longer between two blows for each one more of them.
const TURNS := 0.45


class Bout:
	var kind := Kind.DUEL
	var captain_id := 0
	var player_id := 0
	var phase := Phase.READY
	var left := READY
	var won := false
	var friends: Array[int] = []
	var foes: Array[int] = []
	## How the captain was before: health as a share of all, vigour, and the state of their shield.
	var before: Array = []


var _game: Match
## By building id.
var _bouts: Dictionary[int, Bout] = {}
## By player: how often each kind was won, and the last day it was.
var _wins: Dictionary[int, PackedInt32Array] = {}
var _days: Dictionary[int, PackedInt32Array] = {}
var _kinds: Dictionary[StringName, UnitData] = {}


func setup(game: Match) -> void:
	_game = game


func bout_at(building_id: int) -> Bout:
	return _bouts.get(building_id)


func wins(player_id: int, kind: Kind) -> int:
	return _wins[player_id][kind] if _wins.has(player_id) else 0


## Whether a win counts in full today.
func is_fresh(player_id: int, kind: Kind) -> bool:
	return not _days.has(player_id) or _days[player_id][kind] != _game.day_night.day()


## Why they can't have that bout, or an empty string.
func trouble(player_id: int, kind: Kind) -> String:
	if kind > 0 and wins(player_id, kind - 1 as Kind) == 0:
		return "Win %s first" % NAMES[kind - 1]
	return ""


## Somebody who fights in the ring. [param crowd] is how many of them there are for each on the other side.
func fighter(like: StringName, crowd: int) -> UnitData:
	var id := StringName("%s%d_%s" % [PREFIX, crowd, like])
	if _kinds.has(id):
		return _kinds[id]
	var from := _game.get_unit_data(like)
	var data: UnitData = from.duplicate()
	data.id = id
	data.display_name = "Sparring %s" % from.display_name
	data.stands_for = from.line()
	data.soldiers = 1
	data.population = 0
	data.fearless = true
	data.max_health = HEALTH
	data.radius = 0.5
	data.attack = from.attack.duplicate()
	data.attack.damage = DAMAGE
	data.attack.cooldown = COOLDOWN * (1.0 + TURNS * (crowd - 1))
	_kinds[id] = data
	return data


func get_unit_data(id: StringName) -> UnitData:
	if not String(id).begins_with(PREFIX):
		return null
	var parts := String(id).trim_prefix(PREFIX).split("_", true, 1)
	return fighter(StringName(parts[1]), int(parts[0]))


## Into the ring. Whoever else the captain brought waits outside.
func begin(unit: Unit, building: Building, kind: Kind) -> void:
	var room := _game.interiors.room_at(unit.global_position)
	if (unit.led() == null or room == null or room.kind != Interior.RING or room.building_id != building.entity_id or _bouts.has(building.entity_id)
			or trouble(unit.owner_id, kind)):
		return
	if unit.squad.alive > 1:
		_game.parties.step_out(unit)
	for other in room.units():
		if other != unit:
			_game.interiors.send_out(other)
	var bout := Bout.new()
	bout.kind = kind
	bout.captain_id = unit.entity_id
	bout.player_id = unit.owner_id
	bout.before = [unit.health.fraction(), unit.vigour, unit.shield_wear, unit.own_shield_wear, unit.shields_broken, unit.own_shield_broken]
	_set_shield(unit, [0.0, 0.0, false, false])
	unit.vigour = 1.0
	unit.health.restore(unit.health.maximum)
	_game.interiors.put(unit, room.to_global(Vector3(0, 0, 1.6)), 0.0)
	var sides := SIDES[kind]
	var rank := unit.squad.rank
	for i in sides.x:
		bout.friends.append(_add(unit.owner_id, rank, 1, room.to_global(Vector3(2.3 if i == 0 else -2.3, 0, 1.9)), 0.0))
	for i in sides.y:
		bout.foes.append(_add(_game.neutral, rank, ceili(sides.y / (sides.x + 1.0)), room.to_global(Vector3((i - (sides.y - 1) / 2.0) * 2.6, 0, -5.4)), PI))
	_bouts[building.entity_id] = bout
	_hold(bout)
	began.emit(unit.entity_id)
	EventBus.notice.emit(unit.owner_id, "%s. Ready..." % NAMES[kind])


## One more for the ring, as good as the captain is.
func _add(owner_id: int, rank: int, crowd: int, at: Vector3, yaw: float) -> int:
	var data := fighter(FIGHTERS[randi() % FIGHTERS.size()], crowd)
	var unit := _game.entities.spawn_unit(data, owner_id, at)
	unit.squad.restore(1, Squad.needed_for(data, rank))
	unit.refresh_stats()
	unit.health.restore(unit.health.maximum)
	_game.interiors.put(unit, at, yaw)
	return unit.entity_id


## Nobody dies in there, and nobody can be hit before it begins or after it is over.
func _hold(bout: Bout) -> void:
	for id: int in [bout.captain_id] + bout.friends + bout.foes:
		var unit := _game.entities.get_unit(id)
		if unit:
			unit.health.stands = true
			unit.health.sealed = bout.phase != Phase.FIGHT
			if id in bout.foes:
				(unit.get_node(^"HealthBar") as HealthBar).mark_foe()


func _physics_process(delta: float) -> void:
	for id: int in _bouts.keys():
		_go_on(id, _bouts[id], delta)


func _go_on(building_id: int, bout: Bout, delta: float) -> void:
	var captain := _game.entities.get_unit(bout.captain_id)
	var room := _game.interiors.room_of(building_id)
	if captain == null or captain.led() == null or room == null or not room.contains(captain.global_position):
		call_off(building_id)
		return
	bout.left -= delta
	match bout.phase:
		Phase.READY:
			if bout.left <= 0.0:
				bout.phase = Phase.FIGHT
				_hold(bout)
				EventBus.notice.emit(bout.player_id, "Fight!")
				_send_in(bout)
		Phase.FIGHT:
			for side: Array[int] in [bout.friends, bout.foes]:
				for id: int in side.duplicate():
					var unit := _game.entities.get_unit(id)
					if unit == null or unit.health.current <= 1.0:
						side.erase(id)
						if unit:
							_yield_to(unit, room)
			if captain.health.current <= 1.0:
				_finish(bout, captain, false)
			elif bout.foes.is_empty():
				_finish(bout, captain, true)
		Phase.OVER:
			if bout.left <= 0.0:
				_clear_up(building_id, bout, captain)


## Everybody goes for whoever is nearest. [InteriorSystem] keeps them at it.
func _send_in(bout: Bout) -> void:
	for id in bout.foes:
		var unit := _game.entities.get_unit(id)
		if unit:
			unit.issue_order(UnitOrder.attack(bout.captain_id if bout.friends.is_empty() or id == bout.foes[0] else bout.friends[bout.foes.find(id) - 1]))
	for i in bout.friends.size():
		var unit := _game.entities.get_unit(bout.friends[i])
		if unit:
			unit.issue_order(UnitOrder.attack(bout.foes[mini(i + 1, bout.foes.size() - 1)]))


## They have had enough, and go to stand at the rail.
func _yield_to(unit: Unit, room: Interior) -> void:
	room.stand_aside(unit)
	EventBus.notice.emit(unit.owner_id, "Your comrade yields")
	_game.entities.remove(unit.entity_id)


func _finish(bout: Bout, captain: Unit, won: bool) -> void:
	bout.phase = Phase.OVER
	bout.left = AFTER
	bout.won = won
	_hold(bout)
	for id: int in bout.friends + bout.foes:
		var unit := _game.entities.get_unit(id)
		if unit:
			unit.clear_orders()
	if not won:
		EventBus.notice.emit(bout.player_id, "You yield. Nothing is hurt but your pride")
	else:
		_reward(bout, captain)
	ended.emit(bout.player_id, bout.kind, won)


func _reward(bout: Bout, captain: Unit) -> void:
	var fresh := is_fresh(bout.player_id, bout.kind)
	var counts: PackedInt32Array = _wins.get(bout.player_id, PackedInt32Array([0, 0, 0, 0, 0]))
	counts[bout.kind] += 1
	_wins[bout.player_id] = counts
	var days: PackedInt32Array = _days.get(bout.player_id, PackedInt32Array([0, 0, 0, 0, 0]))
	days[bout.kind] = _game.day_night.day()
	_days[bout.player_id] = days
	_game.characters.earn(bout.player_id, EXPERIENCE[bout.kind] * (1.0 if fresh else AGAIN))
	if not fresh:
		EventBus.notice.emit(bout.player_id, "You win %s, again. Tomorrow it counts for more" % NAMES[bout.kind])
		return
	EventBus.notice.emit(bout.player_id, "You win %s! They put %d gold in your hand" % [NAMES[bout.kind], PURSES[bout.kind]])
	_game.economy.account(bout.player_id).add(Account.Kind.GOLD, PURSES[bout.kind])
	var squad := captain.squad
	if squad.rank + 1 < Squad.RANKS.size():
		squad.learn(TEACHES[bout.kind] * (Squad.needed_for(captain.data, squad.rank + 1) - Squad.needed_for(captain.data, squad.rank)))


## It ends here and now, for whatever reason. Whoever left gave up.
func call_off(building_id: int) -> void:
	var bout := bout_at(building_id)
	if bout == null:
		return
	if bout.phase != Phase.OVER:
		EventBus.notice.emit(bout.player_id, "The bout is called off")
	_clear_up(building_id, bout, _game.entities.get_unit(bout.captain_id))


func _clear_up(building_id: int, bout: Bout, captain: Unit) -> void:
	_bouts.erase(building_id)
	for id: int in bout.friends + bout.foes:
		if _game.entities.get_unit(id):
			_game.entities.remove(id)
	var room := _game.interiors.room_of(building_id)
	if room:
		room.clear_ring()
	if captain:
		captain.health.stands = false
		captain.health.sealed = false
		captain.vigour = bout.before[1]
		_set_shield(captain, bout.before.slice(2))
		captain.health.restore(captain.health.maximum * bout.before[0])


func _set_shield(unit: Unit, state: Array) -> void:
	unit.shield_wear = state[0]
	unit.own_shield_wear = state[1]
	unit.shields_broken = state[2]
	unit.own_shield_broken = state[3]
	unit.refresh_stats()


func save_state() -> Dictionary:
	var packed := {}
	for id in _bouts:
		var b := _bouts[id]
		packed[id] = [b.kind, b.captain_id, b.player_id, b.phase, b.left, b.won, b.friends, b.foes, b.before]
	return {bouts = packed, wins = _wins, days = _days}


## Needs the units to be there.
func load_state(state: Dictionary) -> void:
	_wins.assign(state.get("wins", {}))
	_days.assign(state.get("days", {}))
	for id: int in state.get("bouts", {}):
		var saved: Array = state.bouts[id]
		var b := Bout.new()
		b.kind = saved[0]
		b.captain_id = saved[1]
		b.player_id = saved[2]
		b.phase = saved[3]
		b.left = saved[4]
		b.won = saved[5]
		b.friends.assign(saved[6])
		b.foes.assign(saved[7])
		b.before = saved[8]
		_bouts[id] = b
		_hold(b)
