class_name DelveSystem
extends Node3D
## Abandoned mines and forgotten temples in the mountains. One only goes in there in person, with whoever follows. Those who
## live there sleep until somebody comes in, and are harder than anything outside; so is what they sit on. Days
## after the last of them is dead, something new moves in.

const INTERVAL := 15
## Who comes along, besides the captain.
const COMPANY := 3
## Everyone notices the door from this close, by what they can see.
const DOOR_SIZE := 5.0
const REFILLS_AFTER := DayNight.DAY_LENGTH * 4.0
## What there is to do; see [VisitCommand].
const FIRE := &"fire"
const CHEST := &"chest"
## Share of their health that the wounded get back at a fire, once.
const TENDED := 0.4
## What lives in a chamber is worth so much gold, more with each level and each chamber on the way.
const BASE_THREAT := 40.0
const PER_LEVEL := 60.0
const PER_CHAMBER := 14.0
const MOST_AT_ONCE := 4
const GHOSTLY := 0.12
## What the doors are called, by [enum Delve.Kind].
const FOUND: PackedStringArray = ["A door in the mountain: %s", "A door in the mountain: %s", "A castle: %s"]
## Those who sneak are only noticed from this close.
const LIGHT_SLEEP := 2.6
## How close one can come to eggs, and how long a web holds.
const HATCHES := 1.9
const TOUCHES := 1.1
const CAUGHT := 2.5
## What is in a chest off the way, and in the last one, gold times the level; see [LootTable].
const CHEST_LOOT: LootTable = preload("res://data/loot/delve_chest.tres")
const LAST_CHEST_LOOT: LootTable = preload("res://data/loot/delve_last_chest.tres")
## How likely there is a tome in the last chest.
const TOME_CHANCE := 0.6
## For the last tome, if one knows all of them.
const PAPER_GOLD := 300.0
## What a captain learns from clearing one, times the level.
const LESSON := 120.0

@export var spiders: UnitData
@export var mother: UnitData
@export var werewolf: UnitData
@export var elder: UnitData
@export var wight: UnitData
## Who moved in where there is a roof.
@export var goblins: UnitData
@export var bandits: UnitData
@export var vampire: UnitData
@export var ancient: UnitData
## Who sits at the end of a temple, and in the hall of the castle.
@export var king: UnitData
@export var lord: UnitData
## By [enum Delve.Kind].
@export var doors: Array[Mesh] = []

var delves: Array[Delve] = []

var _game: Match


func setup(game: Match) -> void:
	_game = game


func place(kind: Delve.Kind, at: Vector3, facing: float, level: int, secret: int) -> Delve:
	var delve := Delve.new()
	delve.kind = kind
	delve.position = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	delve.facing = facing
	delve.level = clampi(level, 1, Delve.MOST)
	delve.secret = secret
	_add(delve)
	return delve


## What [InteriorSystem] and [EnterCommand] call it: less than zero, as no building is.
func id_of(delve: Delve) -> int:
	return -1 - delves.find(delve)


func get_delve(id: int) -> Delve:
	return delves[-1 - id] if id < 0 and -1 - id < delves.size() else null


## The door within reach, or null.
func door_near(point: Vector3, reach: float) -> Delve:
	for delve in delves:
		if ((delve.position - point) * Vector3(1, 0, 1)).length() < reach:
			return delve
	return null


## Whether a door is in the way of that.
func covers(area: Rect2) -> bool:
	return delves.any(func(d: Delve) -> bool: return Rect2(d.position.x, d.position.z, 0, 0).grow(DOOR_SIZE / 2.0).intersects(area))


func get_unit_data(id: StringName) -> UnitData:
	for data: UnitData in [spiders, mother, werewolf, elder, wight, goblins, bandits, vampire, ancient, king, lord]:
		if data and data.id == id:
			return data
	return null


## Everyone who lives there takes their place.
func people(delve: Delve, room: DelveRoom) -> void:
	if delve.is_peopled:
		return
	delve.is_peopled = true
	var layout := delve.layout()
	for i in range(1, layout.chambers.size()):
		if i in delve.cleared:
			continue
		var who := dwellers(delve, i)
		var ids := PackedInt32Array()
		for n in who.size():
			var beside := Vector3.ZERO if n == 0 else Vector3.BACK.rotated(Vector3.UP, 2.4 * n) * 2.0
			var unit := _spawn(delve, who[n], room.to_global(layout.middle_of(i) + beside))
			unit.stance = Unit.Stance.HOLD # Asleep.
			ids.append(unit.entity_id)
		delve.guards[i] = ids


## Who that is in a chamber.
func dwellers(delve: Delve, chamber: int) -> Array[UnitData]:
	var is_mine := delve.kind == Delve.Kind.MINE
	var who: Array[UnitData] = []
	if chamber == delve.layout().last:
		if is_mine:
			who = [mother]
			who.resize(delve.level)
			for i in range(1, delve.level):
				who[i] = werewolf if i == 1 else elder
			return who
		if delve.kind == Delve.Kind.CASTLE:
			who = [lord, vampire]
			for i in range(1, delve.level):
				who.append(vampire if i == 1 else ancient)
			return who
		who = [king]
		if delve.level > 1:
			who = [king, wight, goblins]
		if delve.level > 2:
			who = [king, elder, wight, goblins]
		return who
	var random := delve.random(chamber)
	var left := BASE_THREAT + PER_LEVEL * delve.level + PER_CHAMBER * mini(chamber, delve.layout().last)
	while who.size() < MOST_AT_ONCE:
		var strong := vampire if delve.kind == Delve.Kind.CASTLE else werewolf
		var weak := _squatter(is_mine, random)
		var next := strong if left >= strong.cost.total() and random.randf() < 0.7 else weak
		if next.cost.total() > left and who:
			break
		who.append(next)
		left -= next.cost.total()
	return who


## Spiders in mines, mostly, and goblins and bandits anywhere. Seldom somebody who was buried there.
func _squatter(is_mine: bool, random: RandomNumberGenerator) -> UnitData:
	var roll := random.randf()
	if is_mine:
		return spiders if roll < 0.6 else goblins
	return wight if roll < GHOSTLY else goblins if roll < 0.6 else bandits


## Call while anybody is inside.
func tend(room: DelveRoom, inside: Array[Unit]) -> void:
	var delve := room.delve
	var people_in := inside.filter(func(u: Unit) -> bool: return u.owner_id != _game.neutral)
	var changed := _touch(delve, room, people_in)
	for i: int in delve.guards.keys():
		var living: Array[Unit] = []
		for id in delve.guards[i]:
			var unit := _game.entities.get_unit(id)
			if unit and not unit.health.is_dead():
				living.append(unit)
		if living.is_empty():
			delve.guards.erase(i)
			delve.awake.erase(i)
			delve.cleared.append(i)
			if i == delve.layout().last:
				_finish(delve, people_in)
			continue
		if not i in delve.awake and _is_disturbed(room, i, living, people_in):
			delve.awake.append(i)
			for unit in living:
				unit.stance = Unit.Stance.AGGRESSIVE
			Audio.play(&"growl", -2.0)
		if i in delve.awake:
			_hunt(living, people_in)
	if changed:
		room.show_things()


## For [VisitCommand], once it is clear that this can be done there.
func visit(unit: Unit, room: DelveRoom, what: StringName) -> void:
	var delve := room.delve
	var chamber := delve.layout().chamber_at(room.to_local(unit.global_position))
	match what:
		FIRE:
			delve.lit.append(chamber)
			for other in room.units():
				if other.owner_id == unit.owner_id:
					other.health.heal(other.health.maximum * TENDED)
			EventBus.notice.emit(unit.owner_id, "A fire, and a moment to breathe. Wounds are bound")
		CHEST:
			delve.opened.append(chamber)
			_open_chest(unit, room, chamber)
	room.show_things()


## Before the room is gone.
func shut(delve: Delve) -> void:
	for i in delve.guards:
		for id in delve.guards[i]:
			if _game.entities.get_unit(id):
				_game.entities.remove(id)
	delve.forget_guards()


func save_state() -> Array:
	return delves.map(func(d: Delve) -> Dictionary: return d.save_state())


## Call before rooms are loaded.
func load_state(state: Array) -> void:
	for each: Dictionary in state:
		_add(Delve.from_state(each))


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for delve in delves:
		for player_id in _game.player_count:
			if not player_id in delve.known and _game.fog.is_explored(player_id, delve.position):
				delve.known.append(player_id)
				if _game.time_played > 2.0:
					EventBus.tell(player_id, FOUND[delve.kind] % delve.title() + ". It looks %s. One would have to go in there in person" % [
							 Delve.HARDNESS[delve.level - 1]])
		delve.model.visible = _game.fog.is_explored(Match.LOCAL_PLAYER, delve.position)
		if delve.kind != Delve.Kind.CASTLE and _game.time_played > delve.emptied + REFILLS_AFTER and _game.interiors.room_of(id_of(delve)) == null:
			delve.refill()
			for player_id in delve.known:
				EventBus.tell(player_id, "There is light behind the door of %s again. Something moved in" % delve.title())


func _spawn(delve: Delve, data: UnitData, at: Vector3) -> Unit:
	var unit := _game.entities.spawn_unit(data, _game.neutral, _game.navigation.closest_point(at))
	unit.rotation.y = randf() * TAU
	unit.squad.restore(data.soldiers, data.cost.total() * Squad.THRESHOLDS[mini(delve.level - 1 + delve.refills, 3)])
	unit.refresh_stats()
	unit.health.restore(unit.health.maximum)
	return unit


func _is_disturbed(room: DelveRoom, chamber: int, living: Array[Unit], people_in: Array) -> bool:
	if living.any(func(u: Unit) -> bool: return u.health.fraction() < 1.0):
		return true
	return people_in.any(func(u: Unit) -> bool:
		if not u.sneaking:
			return room.delve.layout().chamber_at(room.to_local(u.global_position)) == chamber
		return living.any(func(who: Unit) -> bool: return who.global_position.distance_to(u.global_position) < LIGHT_SLEEP and who.looks_at(u.global_position)))


func _hunt(living: Array[Unit], people_in: Array) -> void:
	if people_in.is_empty():
		return
	for unit in living:
		if unit.order and unit.order.state == &"Attack" and _game.entities.get_unit(unit.order.target_id):
			continue
		var prey: Unit = people_in[0]
		for other: Unit in people_in:
			if other.global_position.distance_squared_to(unit.global_position) < prey.global_position.distance_squared_to(unit.global_position):
				prey = other
		unit.issue_order(UnitOrder.attack(prey.entity_id))


## Eggs and webs. Returns whether that changed anything.
func _touch(delve: Delve, room: DelveRoom, people_in: Array) -> bool:
	var layout := delve.layout()
	var before := delve.hatched.size() + delve.torn.size()
	for unit: Unit in people_in:
		var at := room.to_local(unit.global_position) * Vector3(1, 0, 1)
		for i in layout.webs.size():
			if not i in delve.torn and at.distance_to(layout.webs[i] * Vector3(1, 0, 1)) < TOUCHES + unit.data.radius:
				delve.torn.append(i)
				unit.ensnare(CAUGHT)
		for i in layout.eggs.size():
			var chamber := int(layout.eggs[i].y)
			var place := layout.eggs[i] * Vector3(1, 0, 1)
			if i in delve.hatched or chamber in delve.cleared or unit.sneaking or at.distance_to(place) > HATCHES:
				continue
			delve.hatched.append(i)
			var young := _spawn(delve, spiders, room.to_global(place))
			young.stance = Unit.Stance.AGGRESSIVE
			if not delve.guards.has(chamber):
				delve.guards[chamber] = PackedInt32Array()
			delve.guards[chamber].append(young.entity_id)
	return delve.hatched.size() + delve.torn.size() > before


func _finish(delve: Delve, people_in: Array) -> void:
	delve.emptied = _game.time_played
	for player_id in _game.player_count:
		if people_in.any(func(u: Unit) -> bool: return u.owner_id == player_id):
			_game.characters.earn(player_id, LESSON * delve.level)
			_game.legacy.count(player_id, &"depths")
			EventBus.tell(player_id, "%s is yours. Behind the chest, a hidden stair leads out" % delve.title())


func _open_chest(unit: Unit, room: DelveRoom, chamber: int) -> void:
	var delve := room.delve
	var player_id := unit.owner_id
	var random := delve.random(100 + chamber)
	var is_last := chamber == delve.layout().last
	var found := (LAST_CHEST_LOOT if is_last else CHEST_LOOT).roll(random, delve.level, _game.digs.taken())
	var gold: float = found.get("gold", 0.0)
	if is_last and random.randf() < TOME_CHANCE:
		var unknown := _game.tomes.spells.filter(func(s: Ability) -> bool: return not _game.tomes.knows(player_id, s))
		if unknown:
			_game.tomes.learn(player_id, unknown[random.randi() % unknown.size()])
		else:
			gold += PAPER_GOLD
	_game.economy.account(player_id).add(Account.Kind.GOLD, gold)
	var relic: Dictionary = found.get("weapons", [{}])[0]
	EventBus.notice.emit(player_id, "%d gold%s" % [gold, ", and %s" % relic.name if relic else ""])
	Audio.play(&"coins")
	if relic.is_empty():
		return
	var bearer: Unit = unit if _game.digs.can_bear(unit, relic) else _game.digs.best_bearer(relic, room.units().filter(
			func(u: Unit) -> bool: return u.owner_id == player_id))
	if bearer:
		_game.digs.arm(bearer, relic)
	else:
		_game.cargo.armoury(player_id).append(relic)
		EventBus.notice.emit(player_id, "Nobody here has use for it. It goes to the armoury")


func _add(delve: Delve) -> void:
	delves.append(delve)
	var area := Rect2(delve.position.x, delve.position.z, 0, 0).grow(DOOR_SIZE / 2.0)
	_game.scenery.clear(Rect2i(Vector2i((area.position / PlacementSystem.CELL).floor()), Vector2i.ONE * ceili(DOOR_SIZE / PlacementSystem.CELL)))
	var made := MeshInstance3D.new()
	if delve.kind < doors.size(): # The castle is a building.
		made.mesh = doors[delve.kind]
	made.material_override = _game.get_player_material(_game.neutral)
	made.position = delve.position
	made.rotation.y = delve.facing
	add_child(made)
	delve.model = made
