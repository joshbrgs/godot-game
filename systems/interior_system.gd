class_name InteriorSystem
extends Node3D
## Rooms that captains go into: the great halls of keeps, taverns, and libraries. While a keep is breached its lord makes his stand
## in the hall if somebody is there in person to see it through. A room only exists while it is needed.

const INTERVAL := 15
## Whoever is this close to the building is called over to the door.
const REACH := 25.0
## And to the door of a mine or a temple.
const DOORSTEP := 7.0
## Those who follow come along if they are this close, and no more squads than that.
const CLOSE := 14.0
const COMPANY := 2
## Seconds until everyone comes out of a room that nobody is in person in, and until it is gone when it is empty.
const LEFT_ALONE := 10.0
const FADES := 4.0
## When attackers follow their enemies into a breached keep: seconds between them, how many at once, and from how far.
const PUSH_IN := 4.0
const CROWD := 3
const PRESSING := 12.0
## Those who defend a hall wait for whoever comes in to be this close, but not for longer than that.
const CONFRONTED := 8.0
const COMPOSURE := 7.0
## Rooms are two chunks apart, in a line.
const APART := 2
## Mines and temples are two by two chunks, in a line of their own.
const DEEP := 5
const DELVES_APART := 3
## How far one stays away from the walls, on top of what everybody does.
const ELBOW_ROOM := 0.3

## What there is to do; see [VisitCommand].
const LEAVE := &"leave"
const TALK := &"talk"
const TOAST := &"toast"
const FEAST := &"feast"
const DRINKS := &"drinks"
const RUMOUR := &"rumour"
const SLEEP := &"sleep"
const READ := &"read"
## Talk to the master-at-arms about a bout; the rest is [TalkView] and [BoutCommand].
const BOUT := &"bout"
## Gold for drinks, and for what somebody in a dark corner knows.
const ROUND := 25
const NEWS := 40
## What an hour with the oldest book in a library costs, and what a captain learns from it.
const READING := 30
const WISDOM := 45.0
## Drinks take away this much weariness, for everyone this close to the tavern.
const REFRESHES := 0.35
const TREATS := 35.0
## Seconds until people want another round, and until there is a stranger again.
const THIRST := DayNight.DAY_LENGTH / 2.0
const NEXT_STRANGER := DayNight.DAY_LENGTH
## How much of the land a rumour shows, in metres.
const TOLD := 16.0

var _game: Match
## By the id of the building.
var _rooms: Dictionary[int, Interior] = {}
var _next_push := 0.0
## By the id of a tavern: when there was the last round, and when the stranger told something.
var _treated: Dictionary[int, float] = {}
var _told: Dictionary[int, float] = {}


func setup(game: Match) -> void:
	_game = game


## Which room a building has, or empty.
func kind_of(building: Building) -> StringName:
	return Interior.HALL if building.data.is_base else Interior.INN if building.data.is_inn else Interior.LIBRARY if building.data.is_library else Interior.RING if building.data.is_proving_grounds else &""


func room_of(building_id: int) -> Interior:
	return _rooms.get(building_id)


## The one that a point is in, or null outdoors.
func room_at(point: Vector3) -> Interior:
	if not _game.terrain.is_indoors(point.x):
		return null
	for id in _rooms:
		if _rooms[id].contains(point):
			return _rooms[id]
	return null


## For somebody in a room, the door of the building. Everywhere else the point itself.
func outside(point: Vector3) -> Vector3:
	var room := room_at(point)
	return room.way_out() if room and room.is_there() else point


func door_of(building: Building) -> Vector3:
	return _game.navigation.closest_point(building.door(1.2))


## Whether there is no rock between two points in a mine or a temple. Everything is clear elsewhere.
func is_clear(from: Vector3, to: Vector3) -> bool:
	var room := room_at(from) as DelveRoom
	return room == null or room.delve.layout().is_clear(room.to_local(from), room.to_local(to))


## Whether the player has anybody in the same room.
func can_see(player_id: int, point: Vector3) -> bool:
	var room := room_at(point)
	return room != null and _game.entities.units_of(player_id).any(func(u: Unit) -> bool: return room.contains(u.global_position))


## Whether somebody of theirs is in a tavern right now.
func is_lodging(player_id: int) -> bool:
	return _rooms.values().any(func(room: Interior) -> bool:
		return room.kind == Interior.INN and room.units().any(func(u: Unit) -> bool: return u.owner_id == player_id))


## Why [param player_id] can't go in there, or an empty string.
func trouble(player_id: int, building: Building) -> String:
	if building == null or kind_of(building) == &"" or not building.is_complete():
		return "There is nothing to see in there"
	if building.breached or building.owner_id == player_id or not _game.diplomacy.are_enemies(player_id, building.owner_id):
		return ""
	if building.data.is_inn and _game.outlaw.is_active_for(player_id):
		return "" # Innkeepers don't ask. Not at once.
	return "The doors are barred. Breach the walls first" if building.data.is_base else "They won't let you in"


## Takes a unit inside, and those who follow it. It takes a moment until the room is there.
func enter(unit: Unit, building: Building) -> void:
	var reason := trouble(unit.owner_id, building)
	if reason == "" and building.distance_to(unit.global_position) > REACH:
		reason = "Come closer first"
	if reason:
		EventBus.notice.emit(unit.owner_id, reason)
		return
	if room_at(unit.global_position) or not unit.data.can_be_led():
		return
	_open(building).arriving.append(_company(unit, COMPANY))


## Into a mine or a temple.
func enter_delve(unit: Unit, delve: Delve) -> void:
	if ((unit.global_position - delve.position) * Vector3(1, 0, 1)).length() > DOORSTEP:
		EventBus.notice.emit(unit.owner_id, "Come closer first")
	elif unit.led() == null or room_at(unit.global_position):
		EventBus.notice.emit(unit.owner_id, "Nobody goes in there unless you lead them")
	else:
		_open_delve(delve).arriving.append(_company(unit, DelveSystem.COMPANY))


## The unit and those who follow it.
func _company(unit: Unit, most: int) -> PackedInt32Array:
	var ids := PackedInt32Array([unit.entity_id])
	for other in _game.combat.units_near(unit.global_position, CLOSE):
		if other.owner_id == unit.owner_id and other.order and other.order.state == &"Follow" and other.order.target_id == unit.entity_id \
				and not other.data.is_machine() and ids.size() <= most:
			ids.append(other.entity_id)
	return ids


## Out again, with everyone of theirs who is in there.
func leave(unit: Unit) -> void:
	var room := room_at(unit.global_position)
	if room == null:
		return
	_game.bouts.call_off(room.building_id)
	var out: Array[Unit] = [unit]
	for other in room.units():
		if other != unit and other.owner_id == unit.owner_id and not other.data.is_lord:
			out.append(other)
	_put_out(room, out)


## The lord of a breached keep waits before the high seat, with [param guards].
func hold_hall(keep: Building, lord: Unit, guards: Array[Unit]) -> void:
	var room := _open(keep)
	room.alone = 0.0
	for i in guards.size() + 1:
		var unit := lord if i == 0 else guards[i - 1]
		unit.clear_orders()
		put(unit, room.place_of_honour(i), PI)


## Whoever is in the room of that building comes out.
func clear(building: Building) -> void:
	var room := room_of(building.entity_id)
	if room:
		_game.bouts.call_off(building.entity_id)
		_put_out(room, room.units())


## One of those in a room comes out on their own.
func send_out(unit: Unit) -> void:
	var room := room_at(unit.global_position)
	if room:
		_put_out(room, [unit])


## Call before a building is gone.
func on_building_removed(building: Building) -> void:
	if _rooms.has(building.entity_id):
		clear(building)
		_close(building.entity_id)


## For a building that is about to get another id. Give what this returns to [method attach].
func detach(building_id: int) -> Interior:
	_game.bouts.call_off(building_id)
	var room := room_of(building_id)
	_rooms.erase(building_id)
	return room


## Whoever the new owner is at war with is shown the door.
func attach(room: Interior, building: Building) -> void:
	if room == null:
		return
	room.building_id = building.entity_id
	_rooms[building.entity_id] = room
	_put_out(room, room.units().filter(func(u: Unit) -> bool: return _game.diplomacy.are_enemies(u.owner_id, building.owner_id)))


# What there is to do --------------------------------------------------------------------------------------------

## See [method Interior.at_hand].
func visit(unit: Unit, what: StringName) -> void:
	var room := room_at(unit.global_position)
	if room == null or not room.is_there() or room.at_hand(unit).is_empty() or room.at_hand(unit)[1] != what:
		return
	if room is DelveRoom and what != LEAVE:
		_game.delves.visit(unit, room as DelveRoom, what)
		return
	var building := room.building()
	match what:
		LEAVE: leave(unit)
		TALK: EventBus.notice.emit(unit.owner_id, _game.court.talk(building))
		TOAST: EventBus.notice.emit(unit.owner_id, _game.court.talk(_game.court.next_toast(building)))
		FEAST: _game.court.hold_feast(building)
		DRINKS: _treat(unit, building)
		RUMOUR: _tell(unit.owner_id, building)
		SLEEP: _game.rest.sleep()
		READ: _read(unit, building)
		SpoilsSystem.CHEST: _game.spoils.open_chest(unit, building)


func round_trouble(inn: Building, _player_id: int) -> String:
	return "They have had enough for now" if _game.time_played < _treated.get(inn.entity_id, -INF) + THIRST else ""


func has_stranger(inn: Building) -> bool:
	return kind_of(inn) == Interior.INN and has_news(inn)


## Whether somebody in there knows something: the stranger in a tavern, or the keeper of the books in a library.
func has_news(building: Building) -> bool:
	return kind_of(building) in [Interior.INN, Interior.LIBRARY] and _game.time_played >= _told.get(building.entity_id, -INF) + NEXT_STRANGER


func can_read(library: Building) -> bool:
	return _game.time_played >= _treated.get(library.entity_id, -INF) + NEXT_STRANGER


func _read(unit: Unit, library: Building) -> void:
	if not can_read(library) or not _pay(unit.owner_id, READING):
		return
	_treated[library.entity_id] = _game.time_played
	EventBus.notice.emit(unit.owner_id, "An hour with the oldest book here. You see some things more clearly")
	_game.characters.earn(unit.owner_id, WISDOM)


func _treat(unit: Unit, inn: Building) -> void:
	if not _pay(unit.owner_id, ROUND):
		return
	_treated[inn.entity_id] = _game.time_played
	var glad := _game.combat.units_near(inn.global_position, TREATS)
	glad.append_array(room_of(inn.entity_id).units())
	var count := 0
	for other in glad:
		if other.owner_id == unit.owner_id and _game.rest.tires(other):
			other.set_weariness(maxf(other.weariness - REFRESHES, 0.0))
			_game.burials.hearten(other)
			_game.company.cheer(other, CompanySystem.TREATED)
			count += 1
	EventBus.notice.emit(unit.owner_id, "To your health! %d squad%s heartened and less tired" % [count, "" if count == 1 else "s"])


func _tell(player_id: int, inn: Building) -> void:
	if _game.outlaw.is_active_for(player_id) and _game.outlaw.friends.any(func(f: OldFriend) -> bool: return f.state == OldFriend.State.UNHEARD):
		if _pay(player_id, NEWS):
			_told[inn.entity_id] = _game.time_played
			_game.outlaw.hear_of_another()
		return
	var secrets := _secrets(player_id)
	if kind_of(inn) == Interior.LIBRARY: # Books say more of what is old.
		secrets = secrets.filter(func(secret: Array) -> bool: return secret[2])
	if secrets.is_empty():
		EventBus.notice.emit(player_id, "Keep your gold. You know more than I do")
		return
	if not _pay(player_id, NEWS):
		return
	_told[inn.entity_id] = _game.time_played
	var from := inn.global_position
	secrets.sort_custom(func(a: Array, b: Array) -> bool: return from.distance_squared_to(a[0]) < from.distance_squared_to(b[0]))
	var way: Vector3 = secrets[0][0] - from
	var winds: PackedStringArray = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	_game.fog.explore(player_id, secrets[0][0], TOLD)
	EventBus.notice.emit(player_id, "%s, %d paces to the %s. Your map shows it now" % [
			secrets[0][1], roundi(way.length() / 10.0) * 10, winds[posmod(roundi(atan2(way.z, way.x) / (TAU / 8.0)), 8)]])


## Places that a player hasn't seen, each with what is there.
func _secrets(player_id: int) -> Array[Array]:
	var found: Array[Array] = []
	for tome in _game.tomes.all():
		if not _game.tomes.knows(player_id, tome.spell):
			found.append([tome.position, "The dead guard an old book", true])
	for site in _game.digs.sites:
		if site.phase != DigSite.Phase.DONE:
			found.append([site.position, "Something lies buried", true])
	for delve in _game.delves.delves:
		found.append([delve.position, ("They call it %s, and nobody goes there twice" if delve.kind == Delve.Kind.CASTLE else "They call it %s, a door in the mountain") % delve.title(), true])
	for building in _game.entities.all_buildings():
		if building.data.is_base and building.owner_id != player_id:
			found.append([building.global_position, "A keep of %s" % _game.diplomacy.name_of(building.owner_id), false])
	return found.filter(func(secret: Array) -> bool: return not _game.fog.is_explored(player_id, secret[0]))


func _pay(player_id: int, gold: int) -> bool:
	var price := Cost.new()
	price.gold = gold
	if _game.economy.account(player_id).spend(price):
		return true
	EventBus.notice.emit(player_id, "That costs %s" % price.describe())
	return false


# Rooms ----------------------------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	var rooms := {}
	for id in _rooms:
		rooms[id] = _rooms[id].slot
	return {rooms = rooms, treated = _treated, told = _told}


## Needs the buildings to be there.
func load_state(state: Dictionary) -> void:
	for id: int in state.get("rooms", {}):
		if _game.delves.get_delve(id):
			_open_delve(_game.delves.get_delve(id), state.rooms[id])
		elif _game.entities.get_building(id):
			_open(_game.entities.get_building(id), state.rooms[id])
	_treated.assign(state.get("treated", {}))
	_told.assign(state.get("told", {}))


func _physics_process(delta: float) -> void:
	for id: int in _rooms.keys():
		var room := _rooms[id]
		if room.arriving and _is_ready(room):
			if room is DelveRoom:
				_game.delves.people((room as DelveRoom).delve, room as DelveRoom)
			for ids in room.arriving:
				_let_in(room, ids)
			room.arriving.clear()
		if (Engine.get_physics_frames() + room.slot) % INTERVAL == 0:
			_tend(room, delta * INTERVAL)


func _is_ready(room: Interior) -> bool:
	if room is DelveRoom:
		return _game.navigation.is_room_at(room.entrance(0))
	return _game.navigation.is_room_ready(_chunk(room.slot))


func _tend(room: Interior, seconds: float) -> void:
	var inside := room.units()
	if room is DelveRoom:
		_game.delves.tend(room as DelveRoom, inside)
		inside = inside.filter(func(u: Unit) -> bool: return u.owner_id != _game.neutral)
	if inside.any(func(u: Unit) -> bool: return u.led() != null):
		room.alone = 0.0
		room.visited += seconds
		if room is DelveRoom:
			return
		_keep_fighting(room, inside)
		if room.building().breached:
			_push_in(room, inside)
		return
	room.alone += seconds
	room.visited = 0.0
	if inside and room.alone >= LEFT_ALONE:
		_put_out(room, inside.filter(func(u: Unit) -> bool: return not _game.lords.is_holding_out(u)))
	elif inside.is_empty() and room.arriving.is_empty() and room.alone >= FADES:
		_close(room.building_id)


## Everyone in there goes for their enemies, whatever they were told outside.
func _keep_fighting(room: Interior, inside: Array[Unit]) -> void:
	for unit in inside:
		if unit.led() or unit.data.attack == null or unit.health.sealed:
			continue
		if unit.order and (unit.order.state == &"Follow" or (unit.order.state == &"Attack" and inside.any(func(u: Unit) -> bool: return u.entity_id == unit.order.target_id))):
			continue
		var enemies := inside.filter(func(u: Unit) -> bool: return not u.health.sealed and _game.diplomacy.are_enemies(u.owner_id, unit.owner_id))
		enemies.sort_custom(func(a: Unit, b: Unit) -> bool:
			return a.global_position.distance_squared_to(unit.global_position) < b.global_position.distance_squared_to(unit.global_position))
		if enemies and (unit.owner_id != room.building().owner_id or room.visited > COMPOSURE
				or enemies[0].global_position.distance_to(unit.global_position) < CONFRONTED):
			unit.issue_order(UnitOrder.attack(enemies[0].entity_id))


## Enemies at the walls of a breached keep come in through the door, to get at those who defend it in person.
func _push_in(room: Interior, inside: Array[Unit]) -> void:
	var keep := room.building()
	var is_foe := func(u: Unit) -> bool: return _game.diplomacy.are_enemies(u.owner_id, keep.owner_id)
	if _game.time_played < _next_push or not inside.any(func(u: Unit) -> bool: return u.led() != null and not is_foe.call(u)) or inside.filter(is_foe).size() >= CROWD:
		return
	var door := door_of(keep)
	var pressing: Array[Unit] = _game.lords.enemies_at(keep).filter(func(u: Unit) -> bool:
		return not _game.terrain.is_indoors(u.global_position.x) and not u.data.is_machine() and u.led() == null and u.global_position.distance_to(door) < PRESSING)
	if pressing.is_empty():
		return
	pressing.sort_custom(func(a: Unit, b: Unit) -> bool: return a.global_position.distance_squared_to(door) < b.global_position.distance_squared_to(door))
	_next_push = _game.time_played + PUSH_IN
	pressing[0].clear_orders()
	put(pressing[0], room.entrance(0), 0.0)


func _let_in(room: Interior, ids: PackedInt32Array) -> void:
	for i in ids.size():
		var unit := _game.entities.get_unit(ids[i])
		if unit:
			unit.set_sneaking(false)
			if unit.horses == Unit.Horses.RIDDEN:
				unit.set_horses(Unit.Horses.LED)
			put(unit, room.entrance(i), 0.0)
	room.alone = 0.0


func _put_out(room: Interior, who: Array[Unit]) -> void:
	if not room.is_there():
		return
	var door := room.way_out()
	for i in who.size():
		var beside := Vector3((i + 1) / 2 * 2.0 * (1 if i % 2 else -1), 0, 0.5 * (i % 3))
		put(who[i], _game.navigation.closest_point(door + beside), PI)
		if who[i].led() == null and (who[i].order == null or who[i].order.state != &"Follow"):
			who[i].clear_orders()


## At once, without forgetting what it was doing.
func put(unit: Unit, at: Vector3, yaw: float) -> void:
	unit.mover.stop()
	unit.global_position = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	unit.rotation.y = yaw
	unit.reset_physics_interpolation()


func _open(building: Building, slot := -1) -> Interior:
	if _rooms.has(building.entity_id):
		return _rooms[building.entity_id]
	var room := Interior.new()
	if slot < 0:
		slot = _free_slot(false)
	_rooms[building.entity_id] = room
	add_child(room)
	var middle := (Vector2(_chunk(slot)) + Vector2.ONE * 0.5) * NavigationSystem.CHUNK_SIZE
	room.position = Vector3(middle.x, _game.terrain.height_at(middle.x, middle.y), middle.y)
	room.setup(_game, building, slot)
	_lay_floor(room, middle, [_chunk(slot)])
	return room


func _open_delve(delve: Delve, slot := -1) -> DelveRoom:
	var id := _game.delves.id_of(delve)
	if _rooms.has(id):
		return _rooms[id] as DelveRoom
	var room := DelveRoom.new()
	if slot < 0:
		slot = _free_slot(true)
	_rooms[id] = room
	add_child(room)
	var chunks := _delve_chunks(slot)
	var middle := Vector2(chunks[3]) * NavigationSystem.CHUNK_SIZE
	room.position = Vector3(middle.x, _game.terrain.height_at(middle.x, middle.y), middle.y)
	room.dig(_game, delve, id, slot)
	_lay_floor(room, middle, chunks)
	return room


func _lay_floor(room: Interior, middle: Vector2, chunks: Array[Vector2i]) -> void:
	var holes: Array[Rect2] = []
	for each: Array in room.blocked():
		var wide := Vector2(each[2], each[3])
		holes.append(Rect2(middle + Vector2(each[0], each[1]) - wide / 2.0, wide))
	for chunk in chunks:
		_game.navigation.add_room(chunk, Rect2(middle - room.size() / 2.0, room.size()).grow(-ELBOW_ROOM), holes)


func _free_slot(is_delve: bool) -> int:
	var slot := 0
	while _rooms.values().any(func(other: Interior) -> bool: return other is DelveRoom == is_delve and other.slot == slot):
		slot += 1
	return slot


## The last one begins in the middle.
func _delve_chunks(slot: int) -> Array[Vector2i]:
	var first := _chunk(0) + Vector2i(DEEP, slot * DELVES_APART)
	return [first, first + Vector2i.RIGHT, first + Vector2i.DOWN, first + Vector2i.ONE]


func _close(building_id: int) -> void:
	var room := _rooms[building_id]
	_rooms.erase(building_id)
	if room is DelveRoom:
		_game.delves.shut((room as DelveRoom).delve)
	for chunk: Vector2i in _delve_chunks(room.slot) if room is DelveRoom else [_chunk(room.slot)]:
		_game.navigation.remove_room(chunk)
	room.queue_free()


func _chunk(slot: int) -> Vector2i:
	return Vector2i(ceili(_game.terrain.rooms_from() / NavigationSystem.CHUNK_SIZE) + 1, slot * APART - 8)
