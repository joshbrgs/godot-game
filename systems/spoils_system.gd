class_name SpoilsSystem
extends Node3D
## What there is to gain from a victory. Everybody who falls lies there as they fell, with gold, arrows and now and then
## their armour on them. Somebody who leads in person can search them at once; what is left goes to whoever holds the field
## when the fight is over, see [BattleSystem].
##
## Buildings that are brought down leave heaps. Squads that pass by take them, as much as they can carry, and so do wagons
## that wait there. That is only worth something at a keep, like every haul; see [CargoSystem].
##
## Whoever takes a keep gets a share of its owner's stores at once, and there is a chest in the hall for somebody who
## comes in person. Razing it instead of ruling it leaves everything it was made of in a heap.

const INTERVAL := 15
## Share of the price of a squad that they had on them, and how much more for each rank.
const PURSE := 0.1
## What else each of them may have on them: food, supplies, arms.
const KIT: LootTable = preload("res://data/loot/soldier_kit.tres")
const PER_RANK := 0.2
## How likely armour that a smith can make is still good, for each piece.
## Of the wood in a siege engine that lies there once it is broken.
const WRECK := 0.3
const INTACT := 0.35
const ARROWS_EACH := 3
## Share of what a building cost that can be saved from the ruins, and gold for each villager who lived there.
const RUBBLE := 0.2
const VILLAGER := 6.0
## Things closer together than this make one heap, and it is there for so many seconds.
const HEAP := 7.0
const LASTS := DayNight.DAY_LENGTH
## Bodies that lie around at the same time. When there are more, the oldest goes.
const MOST_BODIES := 260
## How close squads pass by, and how close idle ones and wagons wait. They need so many seconds of peace.
const PASSING := 4.0
const WAITING := 10.0
const PEACE := 5.0
## How much of everything one soldier carries. Wagons take all there is.
const BURDEN := 20.0
## Share of the stores of whoever loses their only keep. With more keeps, each has its part.
const TREASURY := 0.6
## What is in the chest of a keep, more for each tier of it; see [method seize].
const KEEP_CHEST: LootTable = preload("res://data/loot/keep_chest.tres")
const SACKED := 12.0
const KINDS: PackedStringArray = ["gold", "wood", "ore", "food"]
## See [VisitCommand].
const CHEST := &"chest"
## A wagon of one's own this close to a captain can be loaded by hand; see [method shift].
const WAGON_REACH := 9.0
## What [method shift] means by "arrows".
const ARROWS := "arrows"

## Where a captain can put things that they go through by hand: on the ground, in the squad's pack, on them, or in a wagon.
enum Place { GROUND, PACK, WORN, WAGON }

@export var model: Mesh

var heaps: Array[Spoils] = []

var _game: Match
## Who fell just now, in the order in which the squad lost them, for those who show it; see [Reactions].
var just_fell: Array[Spoils] = []
var _kept: Dictionary[Spoils, bool] = {}
## What is still in the chests of keeps that were taken, by the id of the keep. Empty once it has been opened.
var _chests: Dictionary[int, Dictionary] = {}


func setup(game: Match) -> void:
	_game = game
	game.entities.unit_lost.connect(_on_unit_lost)
	game.entities.unit_added.connect(func(unit: Unit) -> void: unit.squad.fell.connect(_on_fell.bind(unit)))
	game.entities.building_lost.connect(_on_building_lost)


## Puts that on the ground, onto the closest heap if there is one.
func drop(at: Vector3, haul: Dictionary, arrows := 0) -> void:
	at = _game.interiors.outside(at)
	var heap := _pile_near(at)
	if heap == null:
		heap = Spoils.new()
		heap.position = _game.navigation.closest_point(at)
		heap.position.y = _game.terrain.height_at(heap.position.x, heap.position.z)
	merge(heap.haul, haul)
	heap.arrows += arrows
	heap.since = _game.time_played
	if heap.is_empty():
		return
	if heap not in heaps:
		_add(heap)


## The closest that has anything in it: a heap, or somebody who can be searched.
func heap_near(at: Vector3, reach: float) -> Spoils:
	var best: Spoils = null
	for heap in heaps:
		var gap := _gap(heap.position, at)
		if gap <= reach and not (heap.is_body() and heap.is_empty()):
			best = heap
			reach = gap
	return best


func _pile_near(at: Vector3) -> Spoils:
	for heap in heaps:
		if not heap.is_body() and _gap(heap.position, at) <= HEAP:
			return heap
	return null


## Bodies that lie around, searched or not.
func bodies() -> Array[Spoils]:
	return heaps.filter(func(h: Spoils) -> bool: return h.is_body())


## Somebody lies there from now on.
func lay_body(who: Dictionary, at: Vector3, haul := {}, arrows := 0) -> Spoils:
	var body := Spoils.new()
	body.who = who
	body.haul = haul
	body.arrows = arrows
	body.position = at
	body.since = _game.time_played
	if who.owner < _game.player_count:
		body.known[who.owner] = true
	_add(body)
	var all := bodies()
	if all.size() > MOST_BODIES:
		_remove(all[0])
	return body


## The body of somebody of that player's close by, the last that fell, or null.
func body_of(owner_id: int, at: Vector3, reach: float) -> Spoils:
	for i in range(heaps.size() - 1, -1, -1):
		if heaps[i].is_body() and heaps[i].who.owner == owner_id and _gap(heaps[i].position, at) <= reach:
			return heaps[i]
	return null


## Somebody is carried away. What they had on them stays.
func carry_off(body: Spoils) -> void:
	if body not in heaps:
		return
	_remove(body)
	if not body.is_empty():
		drop(body.position, body.haul, body.arrows)


## Those that a player knows of, and that have something in them.
func known_to(player_id: int) -> Array[Spoils]:
	return heaps.filter(func(h: Spoils) -> bool: return h.known.has(player_id) and not h.is_empty())


## Adds one haul to another.
static func merge(to: Dictionary, from: Dictionary) -> void:
	for kind in KINDS:
		if from.get(kind, 0.0) > 0.0:
			to[kind] = to.get(kind, 0.0) + from[kind]
	if from.get("weapons", []):
		to.weapons = to.get("weapons", []) + from.weapons


static func weight(haul: Dictionary) -> float:
	var total := 0.0
	for kind in KINDS:
		total += haul.get(kind, 0.0)
	return total


## Whether it could take along anything at all.
func can_carry(unit: Unit) -> bool:
	return unit.owner_id != _game.neutral and not unit.health.is_dead() and unit.data.lifetime <= 0.0 and not unit.data.is_boat \
			and (unit.data.is_caravan or (unit.data.attack != null and not unit.data.is_machine() and not unit.data.is_lord))


## Whether there is something in it for them.
func has_use(unit: Unit, heap: Spoils) -> bool:
	if not can_carry(unit):
		return false
	return heap.haul.get("weapons", []).size() > 0 or (unit.led() != null and heap.arrows > 0 and unit.arrows < _game.characters.quiver(unit.owner_id)) \
			or (weight(heap.haul) > 0.0 and (unit.data.is_caravan or weight(unit.haul) < most(unit) - 1.0))


## As much as they can carry of what lies there. What somebody can wear or wield, they put on.
func take(unit: Unit, heap: Spoils) -> void:
	var haul := unit.haul.duplicate(true)
	var room := INF if unit.data.is_caravan else most(unit) - weight(haul)
	var taken := {}
	for kind in KINDS:
		var amount := minf(heap.haul.get(kind, 0.0), maxf(room, 0.0))
		if amount > 0.0:
			taken[kind] = amount
			heap.haul[kind] -= amount
			room -= amount
	var gear: Array = heap.haul.get("weapons", [])
	heap.haul.erase("weapons")
	if gear:
		taken.weapons = gear
	if unit.led() and heap.arrows > 0:
		var fits := clampi(_game.characters.quiver(unit.owner_id) - unit.arrows, 0, heap.arrows)
		unit.arrows += fits
		heap.arrows -= fits
	var text := CargoSystem.describe(taken)
	if gear:
		taken.weapons = gear.filter(func(item: Dictionary) -> bool:
			if not _game.digs.can_bear(unit, item):
				return true
			_game.digs.arm(unit, item)
			return false)
	merge(haul, taken)
	if text:
		unit.set_haul(haul)
		if unit.owner_id == Match.LOCAL_PLAYER:
			Audio.play_at(&"coins", unit.global_position)
		if unit.led() or gear:
			EventBus.notice.emit(unit.owner_id, "%s took %s" % [unit.data.display_name, text])
	if weight(heap.haul) < 1.0 and (heap.arrows == 0 or not unit.led()):
		_clear(heap)


## The heap at the feet of that captain, or null.
func ground_of(unit: Unit) -> Spoils:
	return heap_near(unit.global_position, LootCommand.REACH)


## A wagon of their own that stands close enough to load by hand, or null.
func wagon_of(unit: Unit) -> Unit:
	var best: Unit = null
	for other in _game.entities.units_of(unit.owner_id):
		if other.data.is_caravan and not other.health.is_dead() and _gap(other.global_position, unit.global_position) <= WAGON_REACH \
				and (best == null or _gap(other.global_position, unit.global_position) < _gap(best.global_position, unit.global_position)):
			best = other
	return best


## What that squad can carry. A captain alone carries more than one of a squad would.
static func most(unit: Unit) -> float:
	return BURDEN * unit.squad.alive * unit.hold()


## How much more the squad can carry in its pack, not counting weapons and gear.
func room_in_pack(unit: Unit) -> float:
	return maxf(most(unit) - weight(unit.haul), 0.0)


## Whether they would shoot those.
func uses_arrows(unit: Unit) -> bool:
	return unit.data.attack != null and unit.data.attack.kind == AttackData.Kind.ARROW


## What they have on them that they could take off: weapons with a name and pieces of gear, as items like in a haul.
func worn_by(unit: Unit) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if unit.relic:
		items.append(unit.relic)
	for slot in unit.gear:
		items.append(unit.worn(slot).item())
	return items


## A captain moves something by hand: [param what] is a kind of goods, [constant ARROWS], or the name of a weapon or a piece
## of gear. As much as there is room for; what they wore before goes where the new thing came from. False if nothing moved.
func shift(unit: Unit, what: String, from: Place, to: Place) -> bool:
	if from == to or not can_carry(unit) or unit.data.is_caravan:
		return false
	var wagon := wagon_of(unit)
	if (from == Place.WAGON or to == Place.WAGON) and wagon == null:
		return false
	if from == Place.GROUND and ground_of(unit) == null:
		return false
	var moved := false
	if what in KINDS:
		moved = _shift_goods(unit, wagon, what, from, to)
	elif what == ARROWS:
		moved = _shift_arrows(unit, from, to)
	else:
		moved = _shift_item(unit, wagon, what, from, to)
	if moved and unit.owner_id == Match.LOCAL_PLAYER:
		Audio.play_at(&"coins", unit.global_position)
	return moved


func _shift_goods(unit: Unit, wagon: Unit, kind: String, from: Place, to: Place) -> bool:
	if from == Place.WORN or to == Place.WORN:
		return false
	var there: float = _haul_at(unit, wagon, from).get(kind, 0.0)
	var amount := floorf(minf(there, room_in_pack(unit) if to == Place.PACK else INF))
	if amount < 1.0:
		return false
	_change(unit, wagon, from, func(haul: Dictionary) -> void:
		haul[kind] = there - amount
		if haul[kind] < 1.0:
			haul.erase(kind))
	_put(unit, wagon, to, {kind: amount})
	return true


func _shift_arrows(unit: Unit, from: Place, to: Place) -> bool:
	if not uses_arrows(unit) or not (from in [Place.GROUND, Place.PACK] and to in [Place.GROUND, Place.PACK]):
		return false
	var count := ground_of(unit).arrows if from == Place.GROUND else unit.arrows
	if to == Place.PACK:
		count = mini(count, _game.characters.quiver(unit.owner_id) - unit.arrows)
	if count <= 0:
		return false
	if from == Place.GROUND:
		var heap := ground_of(unit)
		heap.arrows -= count
		unit.arrows += count
		if heap.is_empty():
			_clear(heap)
	else:
		unit.arrows -= count
		_put(unit, null, Place.GROUND, {}, count)
	return true


func _shift_item(unit: Unit, wagon: Unit, called: String, from: Place, to: Place) -> bool:
	var item := _item_at(unit, wagon, from, called)
	if item.is_empty():
		return false
	var slot := CargoSystem.slot_of(item)
	var old := {}
	if to == Place.WORN:
		if not _game.digs.suits(unit, item):
			return false
		var on_them := unit.relic if slot == GearData.Slot.WEAPON else (unit.worn(slot).item() if unit.worn(slot) else {})
		old = on_them.duplicate()
	if from == Place.WORN:
		_take_off(unit, slot)
	else:
		_change(unit, wagon, from, func(haul: Dictionary) -> void:
			var weapons: Array = haul.get("weapons", []).duplicate()
			weapons.erase(item)
			if weapons:
				haul.weapons = weapons
			else:
				haul.erase("weapons"))
	if to == Place.WORN:
		if old:
			_take_off(unit, slot)
			_put(unit, wagon, from, {weapons = [old]})
		_game.digs.arm(unit, item)
	else:
		_put(unit, wagon, to, {weapons = [item]})
	return true


func _take_off(unit: Unit, slot: GearData.Slot) -> void:
	if slot == GearData.Slot.WEAPON:
		unit.relic = {}
		unit.refresh_stats()
	else:
		unit.wear(slot, null)


func _item_at(unit: Unit, wagon: Unit, place: Place, called: String) -> Dictionary:
	var items: Array = worn_by(unit) if place == Place.WORN else _haul_at(unit, wagon, place).get("weapons", [])
	for item: Dictionary in items:
		if item.name == called:
			return item
	return {}


func _haul_at(unit: Unit, wagon: Unit, place: Place) -> Dictionary:
	match place:
		Place.GROUND:
			var heap := ground_of(unit)
			return heap.haul if heap else {}
		Place.PACK: return unit.haul
		Place.WAGON: return wagon.haul
	return {}


## Changes the haul in that place, on a copy for those who carry it so that they notice.
func _change(unit: Unit, wagon: Unit, place: Place, how: Callable) -> void:
	if place == Place.GROUND:
		var heap := ground_of(unit)
		how.call(heap.haul)
		if heap.is_empty():
			_clear(heap)
		return
	var bearer := unit if place == Place.PACK else wagon
	var haul := bearer.haul.duplicate(true)
	how.call(haul)
	bearer.set_haul(haul)


func _put(unit: Unit, wagon: Unit, place: Place, haul: Dictionary, arrows := 0) -> void:
	if place == Place.GROUND:
		var heap := ground_of(unit)
		if heap == null or (heap.is_body() and heap.is_empty()):
			drop(unit.global_position, haul, arrows)
			return
		merge(heap.haul, haul)
		heap.arrows += arrows
		heap.since = _game.time_played
		return
	_change(unit, wagon, place, func(into: Dictionary) -> void: merge(into, haul))


## Call as a keep changes hands, before it does. Returns what somebody finds in the chest; see [method put_chest].
func seize(keep: Building, victor: int) -> Dictionary:
	var loser := keep.owner_id
	var others := _game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.is_base and b.owner_id == loser and b != keep).size()
	var share := minf(TREASURY / (others + 1) * looting(victor), 1.0)
	var from := _game.economy.account(loser)
	var to := _game.economy.account(victor)
	var taken := {}
	for kind: Account.Kind in Account.COLORS:
		var amount := floorf(from.stock(kind) * share)
		from.add(kind, -amount)
		to.add(kind, amount)
		taken[Account.NAMES[kind]] = amount
	var store := _game.cargo.armoury(loser)
	var gear := []
	for i in ceili(float(store.size()) / (others + 1)):
		gear.append(store.pop_at(randi() % store.size()))
	_game.cargo.armoury(victor).append_array(gear)
	_game.trophies.hand_over(loser, victor, 1.0 / (others + 1))
	taken.weapons = gear
	var text := CargoSystem.describe(taken)
	if text:
		EventBus.notice.emit(victor, "In its stores: %s" % text)
		EventBus.notice.emit(loser, "They have your stores there: %s" % text)
	var random := RandomNumberGenerator.new()
	random.randomize()
	var chest := KEEP_CHEST.roll(random, looting(victor) * keep.upgrader.tier, _game.digs.taken())
	chest.gold = chest.get("gold", 0.0)
	chest.weapons = chest.get("weapons", [])
	return chest


## A keep that was taken has another id now.
func put_chest(keep: Building, chest: Dictionary) -> void:
	_chests[keep.entity_id] = chest


## Whether nobody has opened the chest in that hall since the keep was taken.
func has_chest(keep: Building) -> bool:
	return not _chests.get(keep.entity_id, {}).is_empty()


func was_opened(keep: Building) -> bool:
	return _chests.has(keep.entity_id) and not has_chest(keep)


## By somebody who stands in front of it.
func open_chest(unit: Unit, keep: Building) -> void:
	if not has_chest(keep) or keep.owner_id != unit.owner_id:
		return
	var chest := _chests[keep.entity_id]
	_chests[keep.entity_id] = {}
	_game.economy.account(unit.owner_id).gold += chest.gold
	for item: Dictionary in chest.weapons:
		if _game.digs.can_bear(unit, item):
			_game.digs.arm(unit, item)
		else:
			_game.cargo.armoury(unit.owner_id).append(item)
	EventBus.notice.emit(unit.owner_id, "The lord's own chest: %s" % CargoSystem.describe(chest))
	Audio.play(&"coins")


## The same without anybody there in person: for those who won it from afar, once the fight is over. Returns what was in it.
func empty_chest(keep: Building) -> Dictionary:
	var chest: Dictionary = _chests.get(keep.entity_id, {})
	if chest:
		_chests[keep.entity_id] = {}
	return chest


## Whether that is a keep which was taken and nobody rules yet, so that it can be sacked.
func can_sack(keep: Building) -> bool:
	return _chests.has(keep.entity_id) and keep.needs_lord() and not keep.breached


## Tears it down for all that it is worth. That has to be brought to another keep.
func sack(keep: Building) -> void:
	var haul := _worth(keep, 1.0)
	merge(haul, _chests.get(keep.entity_id, {}))
	var at := keep.approach_point(keep.global_position + Vector3.BACK * 20.0, 2.0)
	var owner := keep.owner_id
	_game.entities.remove(keep.entity_id)
	drop(at, haul)
	_game.court.judge(owner, -SACKED, "You sacked a keep", SACKED, true)
	_game.renown.add(owner, RenownSystem.Deed.SACKED)
	EventBus.notice.emit(owner, "Sacked. %s lie in front of the ruins: bring it to a keep" % CargoSystem.describe(haul))


## Names of what lies around and in chests, none of which is found twice.
func names() -> PackedStringArray:
	var found := PackedStringArray()
	for haul: Dictionary in heaps.map(func(h: Spoils) -> Dictionary: return h.haul) + _chests.values():
		for item: Dictionary in haul.get("weapons", []):
			found.append(item.name)
	return found


func save_state() -> Dictionary:
	return {heaps = heaps.map(func(h: Spoils) -> Dictionary: return h.save_state()), chests = _chests}


## Empty for matches from before there was any.
func load_state(state: Dictionary) -> void:
	for each: Dictionary in state.get("heaps", []):
		_add(Spoils.from_state(each))
	_chests.assign(state.get("chests", {}))


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for id: int in _chests.keys():
		if _game.entities.get_building(id) == null:
			_chests.erase(id)
	for heap: Spoils in heaps.duplicate():
		if _game.time_played - heap.since > LASTS and heap not in _kept:
			_remove(heap)
			continue
		for player_id in _game.player_count:
			if not heap.known.has(player_id) and _game.fog.can_see(player_id, heap.position):
				heap.known[player_id] = true
		heap.model.visible = heap.known.has(Match.LOCAL_PLAYER) and heap.falling == null
		if heap.battle == null and not heap.is_empty():
			_offer(heap)


## To whoever is there. Captains pick things up themselves; see [LootCommand].
func _offer(heap: Spoils) -> void:
	for unit in _game.combat.units_near(heap.position, WAITING):
		if unit.led() or _game.time_played - unit.last_hurt < PEACE or _game.parties.is_with_captain(unit, WAITING * 2.0):
			continue
		if not unit.is_idle() and (unit.data.is_caravan or _gap(unit.global_position, heap.position) > PASSING):
			continue
		if not has_use(unit, heap):
			continue
		if _game.burials.is_dangerous(unit.owner_id, heap.position):
			continue
		take(unit, heap)
		if unit.data.is_caravan and unit.haul:
			_game.cargo.load_up(unit, unit.haul)
		if heap not in heaps:
			return


## Those of rank wait for a wagon for longer than others; see [BurialSystem].
func keep_body(body: Spoils, kept: bool) -> void:
	if kept:
		_kept[body] = true
	else:
		_kept.erase(body)


## Whether that is one of rank who waits for a wagon.
func is_kept(body: Spoils) -> bool:
	return _kept.has(body)


## How somebody is called who lies there; the mesh is one of art/models/fallen, or what they look like alive.
static func portrait(unit: Unit, yaw: float) -> Dictionary:
	return {id = unit.data.id, name = unit.data.display_name, owner = unit.owner_id, yaw = yaw, size = unit.data.soldier_scale}


## Each of them lies where they stood, with their part of what the squad had.
func _on_fell(count: int, unit: Unit) -> void:
	just_fell.clear()
	if _game.beasts.petrifies or not _leaves_body(unit):
		return
	var squad := unit.squad
	var before := squad.alive + count
	var purse := _purse(unit)
	for i in count:
		var index := squad.struck if i == 0 and squad.struck >= 0 and squad.struck < before else before - 1 - i
		var at := squad.stands_at(index)
		if not _game.combat.is_on_wall(at):
			at.y = _game.terrain.height_at(at.x, at.z)
		var haul := {gold = roundf(purse / unit.data.soldiers)} if purse > 0.0 else {}
		if purse > 0.0:
			merge(haul, _kit(unit, index))
		var arrows := ARROWS_EACH if purse > 0.0 and unit.data.attack.kind == AttackData.Kind.ARROW else 0
		just_fell.append(lay_body(portrait(unit, squad.facing(index).get_euler().y), at, haul, arrows))
	_game.battles.note(unit, just_fell)


func _leaves_body(unit: Unit) -> bool:
	return not (unit.data.is_machine() or unit.data.is_boat or unit.data.lifetime > 0.0 or unit.data.is_caravan or unit.data.rig_spirit
			or _game.interiors.outside(unit.global_position) != unit.global_position)


## What a whole squad has on it, by what it cost. Lords and creatures have none.
func _purse(unit: Unit) -> float:
	if unit.data.attack == null or unit.data.has_nothing or unit.data.is_lord or unit.data.meat > 0:
		return 0.0
	return unit.data.cost.total() * PURSE * (1.0 + PER_RANK * unit.squad.rank) * _looting_of(unit.health.struck_by)


## What one of them had on them besides gold.
func _kit(unit: Unit, index: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = hash([unit.entity_id, unit.data.id, index, Engine.get_physics_frames()])
	var roll := LootRoll.new(random, 1.0 + PER_RANK * unit.squad.rank)
	roll.weapon = unit.data.attack.kind
	var found := {}
	KIT.roll_into(found, roll)
	return found


## On the last of them, or on the ground if nobody lies there.
func _leave(unit: Unit, haul: Dictionary, arrows := 0) -> void:
	var body: Spoils = just_fell.back() if just_fell and just_fell.back().who.owner == unit.owner_id and just_fell.back().who.id == unit.data.id else null
	if body == null or body not in heaps or _gap(body.position, unit.global_position) > HEAP:
		drop(unit.global_position, haul, arrows)
		return
	merge(body.haul, haul)
	body.arrows += arrows


func _on_unit_lost(unit: Unit) -> void:
	if unit.data.loot and unit.owner_id == _game.neutral and unit.data.lifetime <= 0.0 and not (_game.interiors.room_at(unit.global_position) is DelveRoom):
		var random := RandomNumberGenerator.new()
		random.seed = hash([unit.entity_id, unit.data.id])
		var found := unit.data.loot.roll(random, _looting_of(unit.health.struck_by), _game.digs.taken())
		var arrows: int = found.get("arrows", 0)
		found.erase("arrows")
		_leave(unit, found, arrows)
	if unit.data.meat > 0:
		_leave(unit, {food = float(unit.data.meat)})
		return
	if unit.data.is_engine():
		drop(unit.global_position, {wood = roundf(unit.data.cost.wood * WRECK)})
		return
	if unit.haul and not unit.data.is_caravan:
		_leave(unit, unit.haul)
		unit.haul = {}
	if _leaves_body(unit) or unit.data.lifetime > 0.0 or unit.data.is_machine():
		return
	if _game.interiors.room_at(unit.global_position) is DelveRoom:
		return # What there is to find down there is in the chests.
	var purse := roundf(_purse(unit))
	if purse > 0.0:
		drop(unit.global_position, {gold = purse}, ARROWS_EACH * unit.data.soldiers if unit.data.attack.kind == AttackData.Kind.ARROW else 0)


func _on_building_lost(building: Building) -> void:
	var data := building.data
	if not building.is_complete() or data.is_road or data.is_earthwork or data.is_bridge or data.walkway > 0.0 or data.is_effigy or data.is_cemetery or data.is_camp:
		return
	drop(building.global_position, _worth(building, RUBBLE))


## How much more there is to find for that player than for others. One, if nothing.
func looting(player_id: int) -> float:
	var faction := _game.faction_of(player_id)
	return 1.0 + faction.looting if faction else 1.0


## The same for whoever struck the last blow.
func _looting_of(attacker_id: int) -> float:
	var attacker := _game.entities.get_unit(attacker_id)
	return looting(attacker.owner_id) if attacker else 1.0


func _worth(building: Building, share: float) -> Dictionary:
	var haul := {}
	for kind: Account.Kind in Account.COLORS:
		var amount := roundf(building.data.cost.amount(kind) * share) if building.data.cost else 0.0
		if amount > 0.0:
			haul[Account.NAMES[kind]] = amount
	haul.gold = haul.get("gold", 0.0) + VILLAGER * building.villagers()
	return haul


func _add(heap: Spoils) -> void:
	var shown := MeshInstance3D.new()
	if heap.is_body():
		Remains.show_in(shown, heap.who, heap.position)
		shown.material_override = _game.get_player_material(heap.who.owner)
	else:
		shown.mesh = model
		shown.material_override = _game.get_player_material(_game.neutral)
		shown.position = heap.position
		shown.rotation.y = heap.position.x * 2.3
	shown.visible = heap.known.has(Match.LOCAL_PLAYER)
	add_child(shown)
	heap.model = shown
	heaps.append(heap)


## Nothing is left in it. Somebody who was searched still lies there.
func _clear(heap: Spoils) -> void:
	if not heap.is_body():
		_remove(heap)
	elif weight(heap.haul) < 1.0:
		heap.haul = {}


func _remove(heap: Spoils) -> void:
	heaps.erase(heap)
	_kept.erase(heap)
	if is_instance_valid(heap.falling):
		_game.reactions.make_way(heap.falling)
	heap.model.queue_free()
	heap.model = null


static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
