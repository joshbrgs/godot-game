class_name BattleSystem
extends Node
## Knows where there is a fight, and when it is over. Whoever then holds the field gets what the fallen had on them, like in
## Mount & Blade: gold, arms and armour go straight to their stores, without anybody carrying them, and so does what is in the
## chest of a keep that was taken. Somebody who leads in person
## searches the fallen by hand, and the others only gather the rest once they have gone on.
##
## Without a keep to bring it to, those who stand there take what they can carry.

## When it is over, for those who were in it: see [method report].
signal decided(player_id: int, report: Dictionary)

const INTERVAL := 15
## Those who fall this close to others are in the same fight, and whoever still stands there holds the field.
const FIELD := 46.0
## It is over when nobody has fallen for so many seconds and no enemies are left there. If they only look at each other for
## long enough, it was nobody's.
const CALM := 7.0
const STANDSTILL := 60.0
## With fewer dead it is only a skirmish.
const WORTH_TELLING := 4

var battles: Array[Battle] = []

var _game: Match


func setup(game: Match) -> void:
	_game = game


## Of those who just fell, and lie there now.
func note(unit: Unit, bodies: Array[Spoils]) -> void:
	if unit.data.meat > 0 or bodies.is_empty():
		return # That is hunting.
	var foe := _game.entities.get_health(unit.health.struck_by)
	var battle := _at(unit.global_position)
	if battle == null:
		if foe == null or not _game.diplomacy.are_enemies(foe.owner_id, unit.owner_id):
			return
		battle = Battle.new()
		battle.position = unit.global_position
		battle.began = _game.time_played
		battles.append(battle)
	battle.last = _game.time_played
	battle.victor = -1
	battle.position = battle.position.lerp(unit.global_position, 0.12)
	battle.sides[unit.owner_id] = true
	if foe:
		battle.sides[foe.owner_id] = true
	var kinds: Dictionary = battle.losses.get_or_add(unit.owner_id, {})
	kinds[unit.data.display_name] = kinds.get(unit.data.display_name, 0) + bodies.size()
	for body in bodies:
		body.battle = battle


## Whoever holds that place alone, or -1. Neutral ones hold nothing.
func holder_of(at: Vector3) -> int:
	var holder := -1
	for unit in _game.combat.units_near(at, FIELD):
		if unit.data.attack == null or unit.health.is_dead() or unit.data.is_boat:
			continue
		if holder == -1:
			holder = unit.owner_id
		elif holder != unit.owner_id and _game.diplomacy.are_enemies(holder, unit.owner_id):
			return -1
		elif holder == _game.neutral:
			holder = unit.owner_id
	return holder


func _at(point: Vector3) -> Battle:
	for battle in battles:
		if _gap(battle.position, point) <= FIELD:
			return battle
	return null


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for battle: Battle in battles.duplicate():
		var quiet := _game.time_played - battle.last
		if quiet < CALM:
			continue
		if battle.victor >= 0:
			if not _is_looking_around(battle):
				_settle(battle)
			continue
		var holder := holder_of(battle.position)
		if holder == -1 and quiet < STANDSTILL and _is_contested(battle):
			continue
		battle.victor = holder if holder != _game.neutral else -1
		if battle.victor == -1:
			_settle(battle)


func _is_contested(battle: Battle) -> bool:
	return _game.combat.units_near(battle.position, FIELD).any(func(u: Unit) -> bool: return u.data.attack != null and not u.health.is_dead())


## Whether one of theirs is led in person on the field, and may want to search it themselves.
func _is_looking_around(battle: Battle) -> bool:
	return _game.combat.units_near(battle.position, FIELD).any(func(u: Unit) -> bool: return u.owner_id == battle.victor and u.led() != null)


func _settle(battle: Battle) -> void:
	battles.erase(battle)
	var left := _game.spoils.heaps.filter(func(h: Spoils) -> bool: return h.battle == battle)
	for body: Spoils in left:
		body.battle = null
	var won := award(battle.victor, left, battle.position) if battle.victor >= 0 else {}
	var captives := _game.prison.search(battle.victor, left) if battle.victor >= 0 else ([] as Array[Captives])
	for player_id in battle.sides:
		if player_id != _game.neutral:
			decided.emit(player_id, report(battle, player_id, won if player_id == battle.victor else {}, captives))


## Everything in those heaps is that player's. Returns what it was.
func award(player_id: int, heaps: Array, at: Vector3) -> Dictionary:
	var won := {}
	var arrows := 0
	var has_keep := _game.entities.all_buildings().any(func(b: Building) -> bool: return b.data.is_base and b.owner_id == player_id and b.is_complete())
	if not has_keep:
		for unit in _game.combat.units_near(at, FIELD):
			for heap: Spoils in heaps:
				if unit.owner_id == player_id and heap in _game.spoils.heaps and _game.spoils.has_use(unit, heap):
					_game.spoils.take(unit, heap)
		return won
	for heap: Spoils in heaps:
		SpoilsSystem.merge(won, heap.haul)
		arrows += heap.arrows
		heap.haul = {}
		heap.arrows = 0
	for keep in _game.entities.all_buildings():
		if keep.owner_id == player_id and _game.spoils.has_chest(keep) and keep.distance_to(at) <= FIELD:
			SpoilsSystem.merge(won, _game.spoils.empty_chest(keep))
	var account := _game.economy.account(player_id)
	for kind: Account.Kind in Account.COLORS:
		account.add(kind, won.get(Account.NAMES[kind], 0.0))
	_game.cargo.armoury(player_id).append_array(won.get("weapons", []))
	for unit in _game.combat.units_near(at, FIELD):
		if unit.owner_id == player_id and unit.led() and arrows > 0 and _game.spoils.uses_arrows(unit):
			unit.arrows = mini(unit.arrows + arrows, maxi(unit.arrows, _game.characters.quiver(player_id)))
	return won


## For the screen. Of [param captives], whoever holds the field took some; they can be more than before.
func report(battle: Battle, player_id: int, won: Dictionary, captives: Array[Captives] = []) -> Dictionary:
	var theirs := {}
	for other in battle.losses:
		if other != player_id and _game.diplomacy.are_enemies(other, player_id):
			for kind: String in battle.losses[other]:
				theirs[kind] = theirs.get(kind, 0) + battle.losses[other][kind]
	return {
		won = battle.victor == player_id, undecided = battle.victor == -1, position = battle.position,
		ours = battle.losses.get(player_id, {}), theirs = theirs, loot = won, fallen = battle.all_fallen(),
		captives = captives.filter(func(c: Captives) -> bool: return player_id in [c.captor, c.owner_id]).map(_game.prison.title_of),
	}


static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
