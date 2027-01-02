class_name WandererSystem
extends Node
## From nobody to a ruler. One begins alone and in person: chops wood, mines, hunts and does what the notices ask for around a hamlet of
## free folk, then leads a few followers, founds a village, and at last a keep. Only from its towers one sees the land from above.
## Until then no kingdom minds somebody like that, and until they have a name none of them makes a deal with them.

enum Stage { NONE, WANDERER, CAPTAIN, FOUNDER, LORD, RULER }

signal changed
## Struck down, and awake again at the inn.
signal came_to

const TITLES: PackedStringArray = ["", "Wanderer", "Captain", "Founder", "Lord", "Ruler"]
const INTERVAL := 15

## What one sets out with.
const PURSE := 12.0
## Followers: how many make a captain, how many there can be, what the first one costs and how much more each after that, and how
## well one has to be known for each.
const COMPANY := 3
const MOST := 5
const HIRE := 40
const DEARER := 20
const NAME_EACH := 5
## Wagons: what one costs, and how well one has to be known for the first.
const WAGON := 120
const WAGON_NAME := 25
const TIMBER := 40.0
const KEEP_WAGONS := 3
## How close they have to stand, and how long it takes to build each with everybody helping.
const WAGONS_NEAR := 16.0
const VILLAGE_TIME := 45.0
const KEEP_TIME := 90.0
const AT_WORK := 18.0
## How well one is known: for a notice answered, each enemy beaten, a village and a keep, and what it takes to be a ruler among rulers.
const FOR_QUEST := 5.0
const FOR_FOE := 0.25
const FOR_VILLAGE := 10.0
const FOR_KEEP := 25.0
const RECOGNISED := 120.0
## Days that the others still leave a new lord alone.
const GRACE := 2.0

## What one stroke brings in for somebody who carries it away on their back.
const LOGS := 1.0
const LUMPS := 0.7
const VEIN := 4.5
## What is left of one's gold after being struck down.
const LEFT := 0.5
## The hamlet: how far from the valley where one begins, and what stands there, each around the hall.
const AWAY := Vector2(52.0, 95.0)
const HAMLET: Array[Array] = [
	[&"tavern", Vector3(-11, 0, 5)], [&"market", Vector3(11, 0, 5)], [&"smithy", Vector3(-10, 0, -9)], [&"house", Vector3(10, 0, -8)],
	[&"house", Vector3(0, 0, -13)], [&"house", Vector3(3, 0, 14)], [&"mill", Vector3(19, 0, -4)],
]
## Nobody else settles this close to where one begins as long as one has no keep.
const RESERVED := 75.0
## Notices are smaller for somebody alone, and pay better for what they are.
const SMALLER := 0.4
## And smaller still, by this much, for somebody without any followers.
const ALONE := 0.55
const PAID := 0.6
const PREY_AWAY := Vector2(45.0, 85.0)
const BURNS := 260.0
const PITCHING := 4.5
## What the village builds by itself, in that order, and how often it thinks of the next.
const GROWS: Array[StringName] = [&"house", &"lumber_yard", &"mill", &"house", &"market", &"house", &"tavern", &"house"]
const STEWARD := 8.0

const CAMP := &"camp"
const DOUSE := &"douse"
const SLEEP := &"sleep"
const HIRING := &"hire"
const BUY_WAGON := &"wagon"
const VILLAGE := &"village"
const KEEP := &"keep"

var stage := Stage.NONE
## Only in person, and nobody's enemy.
var active: bool:
	get: return stage in [Stage.WANDERER, Stage.CAPTAIN, Stage.FOUNDER]
var unit_id := 0
## How well one is known.
var fame := 0.0
## Where one began, and where a keep could stand.
var valley := Vector3.INF
var site_id := 0

var _game: Match
var _last := {}
var _fires: Dictionary[int, float] = {}
## Where the prey of each notice is, by its id.
var _prey: Dictionary[int, Vector3] = {}
var _grown := 0
var _next_growth := 0.0


func setup(game: Match) -> void:
	_game = game
	game.quests.ended.connect(func(player_id: int, _quest: Quest, is_done: bool) -> void:
		if player_id == Match.LOCAL_PLAYER and is_done:
			earn(FOR_QUEST))
	game.combat.harmed.connect(func(attacker: Unit, _target: Health, felled: int) -> void:
		if attacker and attacker.owner_id == Match.LOCAL_PLAYER:
			earn(FOR_FOE * felled))


func unit() -> Unit:
	return _game.entities.get_unit(unit_id) if active else null


func is_one(who: Unit) -> bool:
	return active and who != null and who.entity_id == unit_id


func is_active_for(player_id: int) -> bool:
	return active and player_id == Match.LOCAL_PLAYER


## Whether they carry what they gather rather than having stores for it.
func packs(who: Unit) -> bool:
	return is_one(who) and stage < Stage.FOUNDER


## Whether the others have nothing to say to that player, or the other way around.
func is_upstart(player_id: int) -> bool:
	return player_id == Match.LOCAL_PLAYER and stage != Stage.NONE and stage < Stage.RULER


func is_reserved(point: Vector3) -> bool:
	return active and ((point - valley) * Vector3(1, 0, 1)).length() < RESERVED


func earn(more: float) -> void:
	if stage == Stage.NONE:
		return
	fame += more
	_rise()


# Setting out ---------------------------------------------------------------------------------------------------------

## The player's own, alone in the valley where others would begin with their wagons.
func begin(at: Vector3) -> void:
	valley = at
	stage = Stage.WANDERER
	_game.fog.explore(Match.LOCAL_PLAYER, at, Match.HOME_RADIUS)
	_raise_hamlet(at)
	var account := _account()
	account.gold = PURSE
	account.wood = 0.0
	account.ore = 0.0
	account.food = 0.0
	var who := _game.entities.spawn_unit(_game.own_unit(_game.soldier, Match.LOCAL_PLAYER), Match.LOCAL_PLAYER, _game.navigation.closest_point(at))
	who.squad.introduce(_game.faction_of(who.owner_id))
	var state := who.save_state()
	state.alive = 1
	state.health = who.health.maximum / who.squad.alive
	state.orders = []
	state.alone = [true, 0]
	_game.entities.remove(who.entity_id)
	who = _game.entities.restore_unit(state)
	who.on_their_own = true
	unit_id = who.entity_id
	_game.diplomacy.overlook(Match.LOCAL_PLAYER)
	_game.economy.refresh_income()
	_remember(who)


## There is no view from above to come back to. Call once everything is loaded.
func resume() -> void:
	if unit():
		_captain().take_over(unit())


func hamlet() -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == _game.free_folk)


## The one of theirs of that kind, or null.
func place(kind: StringName) -> Building:
	for building in hamlet():
		if building.data.id == kind:
			return building
	return null


func _raise_hamlet(from: Vector3) -> void:
	var folk := _game.free_folk
	if folk < 0:
		return
	var hall := _game.get_building_data(&"village")
	# They know their way around.
	_game.fog.explore(folk, from, AWAY.y + 34.0)
	_game.fog.update_all()
	var best := Vector3.INF
	var most := 0
	for attempt in 64:
		var far := lerpf(AWAY.x, AWAY.y, attempt / 64.0)
		var at := from + Vector3.BACK.rotated(Vector3.UP, attempt * 2.4) * far
		if not _game.terrain.bounds().grow(-26.0).has_point(Vector2(at.x, at.z)):
			continue
		if _game.placement.check(hall, _game.placement.cells_at(hall, at, 0).position, 0, folk) != PlacementSystem.Result.OK:
			continue
		var fit := HAMLET.filter(func(each: Array) -> bool: return _fits(each[0], at + each[1])).size()
		if fit > most and _is_linked(at, from):
			most = fit
			best = at
		if most == HAMLET.size():
			break
	if best == Vector3.INF:
		return
	_game._place_finished(&"village", folk, best)
	for each in HAMLET:
		var at: Variant = null
		for step in 40: # As close to there as it goes.
			var near: Vector3 = best + each[1] + Vector3.BACK.rotated(Vector3.UP, step * 2.4) * sqrt(step) * 1.3
			if _fits(each[0], near, best):
				at = near
				break
		if at != null:
			var inwards: Vector3 = best - (at as Vector3)
			_game._place_finished(each[0], folk, at, posmod(roundi(atan2(inwards.x, inwards.z) / (PI / 2.0)), 4))
	var account := _game.economy.account(folk)
	account.food = 9000.0
	account.wood = 9000.0
	_game.fog.explore(Match.LOCAL_PLAYER, best, 26.0)


func _is_linked(a: Vector3, b: Vector3) -> bool:
	var goal := _game.navigation.closest_point(b)
	var path := _game.navigation.find_path(_game.navigation.closest_point(a), goal)
	return path.size() > 0 and ((path[-1] - goal) * Vector3(1, 0, 1)).length() < 6.0


func _fits(kind: StringName, at: Vector3, hall := Vector3.INF) -> bool:
	var data := _game.get_building_data(kind)
	var cells := _game.placement.cells_at(data, at, 0)
	var longest := maxi(cells.size.x, cells.size.y)
	var around := Rect2i(cells.position, Vector2i(longest, longest)).grow(1)
	for y in range(around.position.y, around.end.y):
		for x in range(around.position.x, around.end.x):
			if _game.placement.check_cell(Vector2i(x, y), _game.free_folk) != PlacementSystem.Result.OK:
				return false
	var heights := _game.terrain.height_range(_game.placement.cells_to_world(cells))
	return heights.y - heights.x <= data.max_unevenness and (hall == Vector3.INF or at.distance_to(hall) > 6.0)


# What there is to do -------------------------------------------------------------------------------------------------

## What it is called and what [WandererCommand] calls it, or empty. [param pitch] is where one looks.
func at_hand(who: Unit, pitch: float) -> Array:
	if not is_one(who):
		return []
	var fire := fire_near(who.global_position)
	if fire and fire.is_complete() and fire.distance_to(who.global_position) < 4.0:
		if _game.day_night.is_night() and _game.rest.trouble() == "":
			return ["sleep until morning", SLEEP]
		return ["put out the fire", DOUSE]
	if pitch >= OutlawSystem.DOWNWARDS or who.is_riding():
		return []
	var close := wagons_near(who)
	if site() == null and stage == Stage.CAPTAIN and close.size() > 0:
		return ["found a village here (%d wood)" % roundi(TIMBER), VILLAGE]
	if site() == null and stage == Stage.FOUNDER and close.size() >= KEEP_WAGONS:
		return ["found a keep here (%d wood)" % roundi(TIMBER), KEEP]
	if fire == null:
		return ["pitch a camp (%d wood)" % roundi(_game.get_building_data(&"camp").cost.wood), CAMP]
	return []


## Whether the ground there has ore in it that somebody could get out with a pick.
func has_vein(who: Unit) -> bool:
	var at := who.global_position - who.global_basis.z * 1.2
	return is_one(who) and _game.economy.is_near_deposit(Vector2(at.x, at.z), VEIN)


func wagons() -> Array[Unit]:
	return _game.entities.units_of(Match.LOCAL_PLAYER).filter(func(u: Unit) -> bool: return u.data.is_caravan)


func wagons_near(who: Unit) -> Array[Unit]:
	return wagons().filter(func(u: Unit) -> bool: return ((u.global_position - who.global_position) * Vector3(1, 0, 1)).length() < WAGONS_NEAR)


func followers() -> int:
	var others := _game.parties.comrades_of(unit()) if unit() else null
	return others.squad.alive if others else 0


func hire_price() -> int:
	return HIRE + DEARER * followers()


## Why nobody comes along now, or empty.
func hire_trouble() -> String:
	if followers() >= MOST:
		return "%d is as many as one can feed out of a pack" % MOST
	if fame < NAME_EACH * (followers() + 1):
		return "nobody here knows you well enough"
	return "%d gold" % hire_price() if _account().gold < hire_price() else ""


func wagons_wanted() -> int:
	return (KEEP_WAGONS if stage == Stage.FOUNDER else 1) - wagons().size()


func wagon_trouble() -> String:
	if stage == Stage.WANDERER:
		return "who would guard it? Find %d followers first" % COMPANY
	if fame < WAGON_NAME:
		return "nobody here knows you well enough"
	if wagons_wanted() <= 0:
		return "you have all that you need"
	return "%d gold" % WAGON if _account().gold < WAGON else ""


## Only [WandererCommand] calls this.
func act(who: Unit, what: StringName) -> void:
	if not is_one(who) or _game.terrain.is_indoors(who.global_position.x):
		return
	match what:
		CAMP: _pitch(who)
		DOUSE:
			var fire := fire_near(who.global_position)
			if fire:
				_game.entities.remove(fire.entity_id)
		SLEEP: _game.rest.sleep()
		HIRING:
			if _is_talking_to(who, &"tavern") and hire_trouble() == "":
				_account().gold -= hire_price()
				_hire(who)
		BUY_WAGON:
			if _is_talking_to(who, &"market") and wagon_trouble() == "":
				_account().gold -= WAGON
				var wagon := _game.entities.spawn_unit(_game.caravan, who.owner_id, _game.navigation.closest_point(who.global_position + Vector3(3, 0, 3)))
				wagon.issue_order(UnitOrder.follow(unit_id))
				changed.emit()
		VILLAGE, KEEP: _found(who, what)


func _is_talking_to(who: Unit, kind: StringName) -> bool:
	var keeper := _game.folk.near(who)
	return keeper != null and keeper.data.id == kind and keeper.owner_id == _game.free_folk


func _hire(who: Unit) -> void:
	var others := _game.parties.comrades_of(who)
	if others:
		_game.parties._resize(others, others.squad.alive + 1, 1.0)
	else:
		others = _game.entities.spawn_unit(who.data, who.owner_id, _game.navigation.closest_point(who.global_position + who.global_basis.z * 2.0))
		others.squad.introduce(_game.faction_of(who.owner_id))
		_game.parties._resize(others, 1, 1.0)
		who.on_their_own = true
		who.comrades_id = others.entity_id
	others.issue_order(UnitOrder.follow(unit_id))
	EventBus.tell(who.owner_id, "%s goes with you" % others.squad.names[others.squad.alive - 1])
	_rise()
	changed.emit()


func _pitch(who: Unit) -> void:
	var data := _game.get_building_data(&"camp")
	var cell: Variant = _game.outlaw._free_cell(data, who, 6.0)
	if cell == null:
		_tell("There is no room for a camp here")
	elif pay(data.cost):
		_fires[_game.entities.spawn_building(data, who.owner_id, cell, 0).entity_id] = _game.time_played + BURNS
	else:
		_tell("A camp takes %s. Chop some first" % data.cost.describe())


func fire_near(at: Vector3) -> Building:
	for id: int in _fires:
		var fire := _game.entities.get_building(id)
		if fire and fire.distance_to(at) < RestSystem.CAMP_RADIUS:
			return fire
	return null


func keeps_burning(id: int) -> bool:
	return active and _fires.has(id)


## Whether the free folk look after somebody there.
func is_welcome(who: Unit) -> bool:
	return active and who.owner_id == Match.LOCAL_PLAYER and hamlet().any(func(b: Building) -> bool:
		return b.data.build_radius > 0.0 and b.distance_to(who.global_position) < b.build_radius())


func site() -> Building:
	return _game.entities.get_building(site_id) if site_id else null


func _found(who: Unit, what: StringName) -> void:
	var close := wagons_near(who)
	var needed := KEEP_WAGONS if what == KEEP else 1
	if site() or stage != (Stage.FOUNDER if what == KEEP else Stage.CAPTAIN) or close.size() < needed:
		return
	var data := _game.get_building_data(what)
	var cell: Variant = _game.outlaw._free_cell(data, who, 9.0)
	var cost := Cost.new()
	cost.wood = roundi(TIMBER)
	if cell == null:
		_tell("There is not enough flat and open ground here")
	elif not pay(cost):
		_tell("It takes %d wood to begin" % roundi(TIMBER))
	else:
		for wagon in close.slice(0, needed):
			_game.entities.remove(wagon.entity_id)
		site_id = _game.entities.spawn_building(data, who.owner_id, cell, 0).entity_id
		_tell("Stay and lend a hand until it stands")


# Goods ---------------------------------------------------------------------------------------------------------------

## From a tree or a vein into the pack.
func gather(who: Unit, kind: String, amount: float) -> void:
	var more := minf(amount, _game.spoils.room_in_pack(who))
	if more < amount:
		EventBus.notice.emit(who.owner_id, "Your pack is full. The merchant buys all of it")
	if more > 0.0:
		var haul := who.haul.duplicate(true)
		haul[kind] = haul.get(kind, 0.0) + more
		who.set_haul(haul)


## Of what is in the pack and in the stores.
func stock(kind: Account.Kind) -> float:
	var who := unit()
	return _account().stock(kind) + (who.haul.get(_word(kind), 0.0) if who else 0.0)


func can_pay(cost: Cost) -> bool:
	return Account.NAMES.keys().all(func(kind: Account.Kind) -> bool: return stock(kind) >= cost.amount(kind)) if active else _account().can_afford(cost)


## Out of the pack first. Returns whether there was enough.
func pay(cost: Cost) -> bool:
	if not can_pay(cost):
		return false
	var who := unit()
	if who == null:
		return _account().spend(cost)
	var haul := who.haul.duplicate(true)
	for kind: Account.Kind in Account.NAMES:
		var left := float(cost.amount(kind))
		var key := _word(kind)
		var packed := minf(haul.get(key, 0.0), left)
		if packed > 0.0:
			haul[key] -= packed
			if haul[key] < 0.5:
				haul.erase(key)
		_account().add(kind, packed - left)
	who.set_haul(haul)
	return true


static func _word(kind: Account.Kind) -> String:
	return str(Account.Kind.find_key(kind)).to_lower()


# Time passes ---------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not active or Engine.get_physics_frames() % INTERVAL != 0:
		return
	var who := unit()
	if who == null:
		_come_to()
		return
	var seconds := delta * INTERVAL
	_remember(who)
	_tend_fires(who, seconds)
	_bring_prey()
	_work(who, seconds)
	if stage == Stage.FOUNDER:
		_unload(who)
		_grow()


func _remember(who: Unit) -> void:
	if Engine.get_physics_frames() % (INTERVAL * 4) == 0 or _last.is_empty():
		_last = who.save_state()


## At the inn, with a sore head and half the gold.
func _come_to() -> void:
	var inn := place(&"tavern")
	var at := inn.door(1.5) if inn else valley
	var state := _last.duplicate(true)
	state.id = _game.entities.take_id()
	state.position = _game.navigation.closest_point(at)
	state.alive = 1
	state.haul = {}
	state.orders = []
	state.sneaking = false
	var before := unit_id
	var captain := _captain()
	captain.step_out()
	var who := _game.entities.restore_unit(state)
	who.on_their_own = true
	who.health.restore(who.health.maximum * 0.5)
	unit_id = who.entity_id
	_account().gold = floorf(_account().gold * LEFT)
	for other in _game.entities.units_of(Match.LOCAL_PLAYER):
		if other != who and (other.data.is_caravan or other.entity_id == who.comrades_id or (other.order and other.order.target_id == before)):
			other.issue_order(UnitOrder.follow(unit_id))
	captain.take_over(who)
	came_to.emit()


func _tend_fires(who: Unit, seconds: float) -> void:
	for id: int in _fires.keys():
		var fire := _game.entities.get_building(id)
		if fire == null:
			_fires.erase(id)
		elif _game.time_played >= _fires[id] and not _game.rest.sleeping and not _game.day_night.is_night():
			_game.entities.remove(id)
			_fires.erase(id)
		elif not fire.is_complete() and fire.distance_to(who.global_position) < 7.5:
			fire.add_work(seconds * fire.data.build_time / PITCHING)


## What a notice asks somebody to hunt is somewhere near, and they are told where.
func _bring_prey() -> void:
	var hunts := _game.quests.taken(Match.LOCAL_PLAYER).filter(func(q: Quest) -> bool: return q.kind == Quest.Kind.HUNT)
	for id: int in _prey.keys():
		if not hunts.any(func(q: Quest) -> bool: return q.id == id):
			_prey.erase(id)
	for quest: Quest in hunts:
		if _prey.has(quest.id) and _game.combat.units_near(_prey[quest.id], 60.0).any(func(u: Unit) -> bool: return u.data.id == quest.what):
			continue
		var board := _game.entities.get_building(quest.board)
		var at: Variant = _game.outlaw.find_spot(board.global_position if board else valley, PREY_AWAY.x, PREY_AWAY.y, 1, 24.0)
		if at == null:
			continue
		_prey[quest.id] = at
		var data := _game.get_unit_data(quest.what)
		var left := quest.needed - quest.done
		while left > 0:
			var pack := _game.entities.spawn_unit(data, _game.neutral, _game.navigation.closest_point(at + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))))
			if left < pack.squad.alive:
				_game.parties._resize(pack, left, 1.0)
			left -= pack.squad.alive


func _work(who: Unit, seconds: float) -> void:
	var building := site()
	if building == null:
		site_id = 0
		return
	if building.distance_to(who.global_position) > AT_WORK:
		return
	var time := KEEP_TIME if building.data.is_base else VILLAGE_TIME
	if building.data.is_base and not building.is_complete() and building.progress() + seconds / time >= 1.0:
		building.founders = 1 # Has a lord from the beginning.
	building.add_work(seconds * building.data.build_time / time)
	if building.is_complete():
		site_id = 0
		if building.data.is_base:
			_become_lord(building)
		else:
			_become_founder(building)


func _become_founder(village: Building) -> void:
	stage = Stage.FOUNDER
	fame += FOR_VILLAGE
	_next_growth = _game.time_played + STEWARD
	_unload(unit())
	_account().wood += 160.0
	_account().food += 120.0
	_game._spawn_row(_game.worker, Match.LOCAL_PLAYER, _game.navigation.closest_point(village.door(4.0)), 3)
	_game.economy.refresh_income()
	_announce("You have a village. Its people build by themselves, with what you bring. Three wagons make a keep")


func _become_lord(keep: Building) -> void:
	if not keep.is_ruled():
		keep.garrison.appoint(0)
	_unload(unit())
	_fires.clear()
	stage = Stage.LORD
	fame += FOR_KEEP
	var account := _account()
	account.wood += 150.0
	account.ore += 60.0
	account.food += 120.0
	_game._spawn_row(_game.worker, Match.LOCAL_PLAYER, _game.navigation.closest_point(keep.door(4.0)), 2)
	_game.diplomacy.notice_someone(Match.LOCAL_PLAYER, GRACE)
	_game.legacy.bring(MatchSettings.current.heirloom)
	_game.economy.refresh_income()
	_announce("You are a lord now, and see the land from your towers. The others have noticed, and wait %d days to see what becomes of you" % roundi(GRACE))


## To the next stage, if there is nothing but a name or some company missing.
func _rise() -> void:
	if stage == Stage.WANDERER and followers() >= COMPANY:
		stage = Stage.CAPTAIN
		_announce("They call you captain. With a wagon you could found a village of your own")
	elif stage == Stage.LORD and fame >= RECOGNISED:
		stage = Stage.RULER
		_announce("The others call you a ruler. From now on they listen when you offer a truce, and the free folk swear to you")
		for building in hamlet():
			_game.entities.change_owner(building, Match.LOCAL_PLAYER)


func _announce(words: String) -> void:
	EventBus.tell(Match.LOCAL_PLAYER, words, EventBus.Weight.GRAVE)
	Audio.play(&"victory", -8.0)
	changed.emit()


# The village ---------------------------------------------------------------------------------------------------------

func village() -> Building:
	for centre in _game.placement.centers_of(Match.LOCAL_PLAYER, true):
		if centre.is_complete() and not centre.data.is_base:
			return centre
	return null


## What one carries goes to the stores there.
func _unload(who: Unit) -> void:
	var home := village()
	if home == null or home.distance_to(who.global_position) > home.build_radius():
		return
	var haul := who.haul.duplicate(true)
	for kind: Account.Kind in Account.NAMES:
		var key := _word(kind)
		if haul.has(key):
			_account().add(kind, haul[key])
			haul.erase(key)
	if haul != who.haul:
		who.set_haul(haul)


## Its people know what a village needs.
func _grow() -> void:
	if _game.time_played < _next_growth:
		return
	_next_growth = _game.time_played + STEWARD
	var home := village()
	if home == null:
		return
	var yards := _game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == Match.LOCAL_PLAYER and b != home)
	if _grown < GROWS.size() and not yards.any(func(b: Building) -> bool: return not b.is_complete() and not b.data.is_line() and not b.data.is_camp):
		var data := _game.get_building_data(GROWS[_grown])
		if data.id == &"mill" and _game.appetite.eats_meat(Match.LOCAL_PLAYER):
			data = _game.get_building_data(&"lodge")
		if _game.feats.missing(data, Match.LOCAL_PLAYER) != "":
			_grown += 1
		elif _account().can_afford(data.cost):
			var cell: Variant = _room_for(data, home)
			_grown += 1
			if cell != null:
				_game.commands.submit(BuildCommand.new(Match.LOCAL_PLAYER, PackedInt32Array(), data.id, cell))
				return
	for hand in _game.entities.units_of(Match.LOCAL_PLAYER):
		if hand.data.can_gather() and hand.is_idle() and FreeHands.plans(_game, Match.LOCAL_PLAYER).is_empty():
			_game.commands.submit(GatherCommand.new(Match.LOCAL_PLAYER, PackedInt32Array([hand.entity_id]), Account.Kind.WOOD, home.global_position))


func _room_for(data: BuildingData, home: Building) -> Variant:
	for step in range(12, 260):
		var at := home.global_position + Vector3.BACK.rotated(Vector3.UP, step * 2.4) * sqrt(step) * 1.35
		var cell := _game.placement.cells_at(data, at, 0).position
		var around := Rect2i(cell, data.size).grow(1)
		if _game.placement.check(data, cell, 0, Match.LOCAL_PLAYER) != PlacementSystem.Result.OK:
			continue
		var is_free := true
		for y in range(around.position.y, around.end.y):
			for x in range(around.position.x, around.end.x):
				is_free = is_free and _game.placement.building_id_in(Vector2i(x, y)) == 0
		if is_free:
			return cell
	return null


# For the screen ------------------------------------------------------------------------------------------------------

## What to do next, in a few words.
func goal() -> String:
	var who := unit()
	if who == null:
		return ""
	if site():
		return "Go back and lend a hand with the building" if site().distance_to(who.global_position) > AT_WORK else "Lend a hand: %d%%" % roundi(site().progress() * 100.0)
	match stage:
		Stage.WANDERER:
			if fame < NAME_EACH:
				return "Make a name in the hamlet: take a notice from the board at the tavern" if _game.quests.taken(Match.LOCAL_PLAYER).is_empty() else "Do what the notice asks for"
			if fame < NAME_EACH * (followers() + 1):
				return "Answer another notice. %d of %d people follow you" % [followers(), COMPANY]
			if _account().gold < hire_price():
				return "Earn %d gold for a follower: sell wood, ore and meat to the merchant" % hire_price()
			return "Ask the innkeeper who would go with you"
		Stage.CAPTAIN:
			if wagons():
				return "Lead the wagon to open ground. Look down there, and found a village"
			if fame < WAGON_NAME:
				return "Make more of a name, and the merchant finds you a wagon"
			return "Buy a wagon from the merchant, for %d gold" % WAGON
		Stage.FOUNDER:
			if wagons().size() < KEEP_WAGONS:
				return "Get %d wagons for a keep, you have %d. Your village lives on what you bring" % [KEEP_WAGONS, wagons().size()]
			return "Lead the wagons to where your keep should stand. Look down there, and found it"
	return ""


## Places for the compass: [where, colour, name].
func marks() -> Array[Array]:
	var found: Array[Array] = []
	var hall := place(&"village")
	if hall and hall.global_position.distance_to(unit().global_position) > 45.0: # From there on one sees the houses themselves.
		found.append([hall.global_position, Color("ffe9b8"), "Hamlet"])
	for id in _prey:
		found.append([_prey[id], Color("ffcf5a"), "Hunt"])
	if stage < Stage.FOUNDER and _game.economy.deposits:
		var here := unit().global_position
		var nearest := Vector3.INF
		for deposit in _game.economy.deposits:
			var at := Vector3(deposit.x, here.y, deposit.z)
			if at.distance_to(here) < nearest.distance_to(here):
				nearest = at
		found.append([nearest, Color("c9d2dc"), "Ore"])
	for wagon in wagons():
		if wagon.global_position.distance_to(unit().global_position) > WAGONS_NEAR:
			found.append([wagon.global_position, Color("ffcf5a"), "Your wagon"])
	if site():
		found.append([site().global_position, Color("ffcf5a"), "To be built"])
	return found


func _account() -> Account:
	return _game.economy.account(Match.LOCAL_PLAYER)


func _captain() -> Captain:
	return (_game.get_node("PlayerController") as PlayerController).captain


func _tell(words: String) -> void:
	EventBus.tell(Match.LOCAL_PLAYER, words)


func save_state() -> Dictionary:
	return {stage = stage, unit_id = unit_id, fame = fame, valley = valley, site_id = site_id, fires = _fires, prey = _prey, grown = _grown, last = _last}


## Before any units are there. Empty for matches that began with wagons.
func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	stage = state.stage
	unit_id = state.unit_id
	fame = state.fame
	valley = state.valley
	site_id = state.site_id
	_fires.assign(state.fires)
	_prey.assign(state.prey)
	_grown = state.grown
	_last = state.last
