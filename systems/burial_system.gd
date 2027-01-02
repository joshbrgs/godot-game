class_name BurialSystem
extends Node3D
## The dead of rank. They stay where they fell until a wagon brings them home, or until the enemy makes an effigy of
## them that takes the heart out of their comrades.
##
## Workers build a cemetery, and until there is one the dead wait in the chapel of the keep. Soldiers trained near one begin
## with some experience.

const INTERVAL := 15
## From sergeants up. Lords, and whoever is led in person, matter at any rank.
const WORTHY := 2
## Seconds until a body is lost.
const LIES := DayNight.DAY_LENGTH * 1.5
## A wagon that waits this close takes them up, and then looks for others nearby. Not with enemies about.
const PICKUP := 7.0
const OTHERS := 30.0
const DANGER := 16.0
## How far from the middle of their squad somebody falls.
const CLOSE_BY := 7.0
const LORDLY := 0.8
## Soldiers this close to a body can make an effigy of it, and it has to stand next to where that lies.
const RAISING := 18.0
const NEXT_TO_IT := 7.0
## How far an effigy is seen by those it is meant for.
const DREAD := 22.0
## How close to the cemetery one has to be to be there for a burial, and how many seconds it gives heart.
const MOURNERS := 36.0
const HEART := DayNight.DAY_LENGTH / 4.0
## Training this close to a cemetery teaches something: this share of the way to the first rank for each grave, and
## for each rank of who lies there.
const HONOUR := 45.0
const PER_GRAVE := 0.03
const PER_RANK := 0.02
const MOST_HONOUR := 0.8
## Stones that are drawn in one cemetery. There is always room for another name.
const STONES := 12

@export var stone: Mesh

var lying: Array[Fallen] = []

var _game: Match
## Of whom each effigy is, by its id.
var _effigies: Dictionary[int, Fallen] = {}
## Who waits for a cemetery, by player, in the same way.
var _waiting: Dictionary[int, Array] = {}
## Who lies in each cemetery, as [method Fallen.save_state].
var _graves: Dictionary[int, Array] = {}
var _stones: Dictionary[int, MultiMeshInstance3D] = {}
## Until when units take heart from a burial, by their id.
var _hearts: Dictionary[int, float] = {}


## Call before that of [LordSystem], which forgets lords as they die.
func setup(game: Match) -> void:
	_game = game
	game.entities.unit_lost.connect(_on_lost)
	game.entities.building_added.connect(_on_building_added)


## Leaves a body there.
func lay_down(state: Dictionary, at: Vector3) -> Fallen:
	var fallen := Fallen.from_state(state)
	at = _game.interiors.outside(at)
	fallen.position = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	fallen.since = _game.time_played
	fallen.yaw = state.get("yaw", fallen.position.x * 3.7)
	_show(fallen)
	return fallen


## The closest body of somebody else's that [param player_id] knows of, or null.
func enemy_near(point: Vector3, player_id: int, reach: float) -> Fallen:
	var best: Fallen = null
	for fallen in lying:
		var gap := _gap(fallen.position, point)
		if _game.diplomacy.are_enemies(fallen.owner_id, player_id) and gap <= reach and _game.fog.is_explored(player_id, fallen.position):
			best = fallen
			reach = gap
	return best


func graves(cemetery: Building) -> Array:
	return _graves.get(cemetery.entity_id, [])


## Of whom that effigy is, or null.
func likeness(effigy: Building) -> Fallen:
	return _effigies.get(effigy.entity_id)


## What a new unit from that building knows already, as a share of the way to its first rank.
func honour_at(building: Building) -> float:
	var total := 0.0
	for id in _graves:
		var cemetery := _game.entities.get_building(id)
		if cemetery and cemetery.owner_id == building.owner_id and cemetery.distance_to(building.global_position) <= HONOUR:
			for grave: Dictionary in _graves[id]:
				total += PER_GRAVE + PER_RANK * grave.rank
	return minf(total, MOST_HONOUR)


## Brings up a new unit from that building on the tales of those who lie nearby.
func inspire(unit: Unit, building: Building) -> void:
	if unit.data.attack and not unit.data.is_machine():
		unit.squad.learn(honour_at(building) * Squad.THRESHOLDS[1] * unit.data.cost.total())


## Lays those from a wagon to rest at the player's keep that is closest to it.
func bury(player_id: int, dead: Array, at: Vector3) -> void:
	var cemetery := _cemetery_near(player_id, at)
	if cemetery == null:
		(_waiting.get_or_add(player_id, []) as Array).append_array(dead)
		EventBus.notice.emit(player_id, "%s %s in the chapel. Build a cemetery to lay them to rest" % [
				", ".join(dead.map(Fallen.title_of)), "waits" if dead.size() == 1 else "wait"])
		return
	var rows: Array = _graves.get_or_add(cemetery.entity_id, [])
	rows.append_array(dead)
	_set_stones(cemetery)
	for unit in _game.entities.units_of(player_id):
		if cemetery.distance_to(unit.global_position) <= MOURNERS:
			hearten(unit)
	_game.court.judge(player_id, minf(4.0 * dead.size(), 8.0), "The dead were buried")
	_game.renown.add(player_id, RenownSystem.Deed.BURIED, mini(dead.size(), 2))
	EventBus.notice.emit(player_id, "%s %s at rest. Those who were there take heart" % [
			", ".join(dead.map(Fallen.title_of)), "is" if dead.size() == 1 else "are"])


## Those who were brought home, and have no grave yet.
func waiting(player_id: int) -> Array:
	return _waiting.get(player_id, [])


## For the panel.
func describe(building: Building) -> String:
	if building.data.is_effigy:
		var fallen := likeness(building)
		return "" if fallen == null else "Made of %s. Their comrades lose heart near it" % fallen.title()
	var names := graves(building).map(Fallen.title_of)
	names.reverse()
	var text := ", ".join(names.slice(0, 4))
	if names.size() > 4:
		text += " and %d more" % (names.size() - 4)
	return "%s\nThose trained near here start %d%% of the way to their first rank" % [text, roundi(honour_at(building) * 100)]


func save_state() -> Dictionary:
	var effigies := {}
	for id in _effigies:
		effigies[id] = _effigies[id].save_state()
	return {lying = lying.map(func(f: Fallen) -> Dictionary: return f.save_state()), effigies = effigies, graves = _graves, hearts = _hearts, waiting = _waiting}


## Call before there are any buildings. Empty for matches from before there were burials.
func load_state(state: Dictionary) -> void:
	for each: Dictionary in state.get("lying", []):
		_show(Fallen.from_state(each))
	for id: int in state.get("effigies", {}):
		_effigies[id] = Fallen.from_state(state.effigies[id])
	_graves.assign(state.get("graves", {}))
	_hearts.assign(state.get("hearts", {}))
	_waiting.assign(state.get("waiting", {}))


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for fallen: Fallen in lying.duplicate():
		if _game.time_played - fallen.since > LIES:
			_take_away(fallen)
			_game.court.judge(fallen.owner_id, -4.0, "%s was left to the crows" % fallen.name)
		else:
			if fallen.model:
				fallen.model.visible = fallen.owner_id == Match.LOCAL_PLAYER or _game.fog.can_see(Match.LOCAL_PLAYER, fallen.position)
	for id: int in _graves.keys():
		if _game.entities.get_building(id) == null:
			_graves.erase(id)
			_stones.erase(id)
	for id: int in _effigies.keys():
		if _game.entities.get_building(id) == null:
			_tear_down(id)
	if lying:
		for player_id in _game.player_count:
			_collect(player_id)
	_set_moods()
	for player_id: int in _waiting.keys():
		if _waiting[player_id] and _cemetery_near(player_id, Vector3.ZERO):
			var dead := _waiting[player_id]
			_waiting.erase(player_id)
			bury(player_id, dead, _cemetery_near(player_id, Vector3.ZERO).global_position)


## Wagons that wait next to one of their own dead take them up.
func _collect(player_id: int) -> void:
	for wagon in _game.entities.units_of(player_id):
		if not wagon.data.is_caravan or not wagon.is_idle():
			continue
		var close := _own_near(player_id, wagon.global_position, PICKUP)
		if close.is_empty() or is_dangerous(player_id, wagon.global_position):
			continue
		var haul := wagon.haul.duplicate()
		var aboard: Array = haul.get("fallen", []).duplicate()
		for fallen in close:
			aboard.append(fallen.save_state())
			_take_away(fallen)
		haul.fallen = aboard
		EventBus.notice.emit(player_id, "A wagon brings home %s" % ", ".join(aboard.map(Fallen.title_of)))
		var others := _own_near(player_id, wagon.global_position, OTHERS)
		_game.cargo.load_up(wagon, haul)
		if others:
			wagon.issue_order(UnitOrder.move(_game.navigation.closest_point(others[0].position)))


func is_dangerous(player_id: int, at: Vector3) -> bool:
	return _game.combat.units_near(at, DANGER).any(func(u: Unit) -> bool:
		return _game.diplomacy.are_enemies(u.owner_id, player_id) and u.data.attack != null and _game.fog.can_see_unit(player_id, u))


func _own_near(player_id: int, at: Vector3, reach: float) -> Array[Fallen]:
	return lying.filter(func(f: Fallen) -> bool: return f.owner_id == player_id and _gap(f.position, at) <= reach)


## In front of a squad that lives on.
func captain_fell(unit: Unit) -> void:
	_lay_to_rest(unit)


func _on_lost(unit: Unit) -> void:
	if unit.owner_id == _game.neutral or unit.data.attack == null or unit.data.is_machine() or unit.data.is_boat or unit.data.lifetime > 0.0:
		return
	if not unit.data.is_lord and unit.led() == null and unit.squad.rank < WORTHY:
		return
	_lay_to_rest(unit)


func _lay_to_rest(unit: Unit) -> void:
	_game.feats.mourn(unit.owner_id)
	unit.squad.introduce(_game.faction_of(unit.owner_id))
	var state := {name = unit.squad.names[0], rank = unit.squad.rank, type = unit.data.id, owner = unit.owner_id, position = Vector3.ZERO, since = 0.0}
	if unit.data.is_lord:
		var keep := _game.lords.keep_of(unit)
		state.name = keep.garrison.lord.name if keep else state.name
		state.type = &""
	# They are the last who fell there, and lie as they did.
	var remains := _game.spoils.body_of(unit.owner_id, unit.global_position, CLOSE_BY)
	if remains:
		state.yaw = remains.who.yaw
	var fallen := lay_down(state, remains.position if remains else unit.global_position)
	EventBus.notice.emit(unit.owner_id, "%s has fallen. A wagon can bring them home" % fallen.title())


## An effigy takes the body that lies next to it.
func _on_building_added(building: Building) -> void:
	if building.data.is_effigy and not _effigies.has(building.entity_id):
		var fallen := enemy_near(building.global_position, building.owner_id, NEXT_TO_IT)
		if fallen:
			_take_away(fallen)
			_effigies[building.entity_id] = fallen
			_game.court.judge(building.owner_id, -8.0, "You raised an effigy", 5.0, true)
			_game.renown.add(building.owner_id, RenownSystem.Deed.EFFIGY)
	if building.data.is_cemetery:
		_set_stones.call_deferred(building)


## What is left of them lies there again, and whoever of theirs is near takes heart.
func _tear_down(id: int) -> void:
	var fallen := _effigies[id]
	_effigies.erase(id)
	lay_down(fallen.save_state(), fallen.position)
	for unit in _game.combat.units_near(fallen.position, DREAD):
		if unit.owner_id == fallen.owner_id:
			hearten(unit)
	EventBus.notice.emit(fallen.owner_id, "The effigy of %s is down. A wagon can bring them home" % fallen.title())


## Nothing is left of them to bury.
func devour(fallen: Fallen, by_player: int) -> void:
	_take_away(fallen)
	_game.renown.add(by_player, RenownSystem.Deed.ATE_THE_DEAD)
	EventBus.notice.emit(fallen.owner_id, DiplomacySystem.at_start("%s have eaten %s" % [_game.diplomacy.name_of(by_player), fallen.title()]))


## Whoever that was isn't dead after all.
func is_alive(called: String, owner_id: int, at: Vector3) -> void:
	for fallen: Fallen in lying.duplicate():
		if fallen.name == called and fallen.owner_id == owner_id and _gap(fallen.position, at) < LordSystem.RADIUS * 2.0:
			_take_away(fallen)


func hearten(unit: Unit) -> void:
	_hearts[unit.entity_id] = _game.time_played + HEART


func _set_moods() -> void:
	for id: int in _hearts.keys():
		if _hearts[id] < _game.time_played or _game.entities.get_unit(id) == null:
			_hearts.erase(id)
	var shaken: Dictionary[int, bool] = {}
	var proud: Dictionary[int, bool] = {}
	for id in _effigies:
		var effigy := _game.entities.get_building(id)
		if effigy and effigy.is_complete():
			for unit in _game.combat.units_near(effigy.global_position, DREAD):
				if unit.data.attack == null or unit.data.is_machine():
					continue
				if _game.renown.respects_effigies(unit):
					if unit.owner_id == effigy.owner_id:
						proud[unit.entity_id] = true
				elif unit.owner_id == _effigies[id].owner_id:
					shaken[unit.entity_id] = true
	for unit in _game.entities.awake_units():
		unit.set_mood(Unit.Mood.SHAKEN if shaken.has(unit.entity_id) else Unit.Mood.HEARTENED if _hearts.has(unit.entity_id) or proud.has(unit.entity_id) else Unit.Mood.STEADY)


## The closest one that is finished, or null.
func _cemetery_near(player_id: int, at: Vector3) -> Building:
	var best: Building = null
	for building in _game.entities.all_buildings():
		if building.data.is_cemetery and building.owner_id == player_id and building.is_complete() and (best == null or building.distance_to(at) < best.distance_to(at)):
			best = building
	return best


func _set_stones(cemetery: Building) -> void:
	if not is_instance_valid(cemetery) or not _graves.has(cemetery.entity_id):
		return
	var row: MultiMeshInstance3D = _stones.get(cemetery.entity_id)
	if row == null:
		row = MultiMeshInstance3D.new()
		row.multimesh = MultiMesh.new()
		row.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		row.multimesh.mesh = stone
		row.multimesh.instance_count = STONES
		row.material_override = _game.get_player_material(cemetery.owner_id)
		for i in STONES:
			# Four in a row, none of them quite straight.
			var at := Vector3((i % 4 - 1.5) * 1.15, 0.1, (i / 4 - 0.85) * 1.55)
			row.multimesh.set_instance_transform(i, Transform3D(
					Basis.from_euler(Vector3(sin(i * 5.0) * 0.06, sin(i * 3.0) * 0.12, sin(i * 7.0) * 0.07)), at))
		cemetery.add_child(row)
		_stones[cemetery.entity_id] = row
	row.multimesh.visible_instance_count = mini(_graves[cemetery.entity_id].size(), STONES)


func _show(fallen: Fallen) -> void:
	lying.append(fallen)
	fallen.remains = _game.spoils.body_of(fallen.owner_id, fallen.position, 0.3)
	if fallen.remains:
		_game.spoils.keep_body(fallen.remains, true)
		fallen.remains.who.name = fallen.title()
		return
	var model := MeshInstance3D.new()
	var kind: StringName = fallen.type if fallen.type else &"knight"
	Remains.show_in(model, {id = kind, yaw = fallen.yaw, size = LORDLY if fallen.type == &"" else _size_of(kind)}, fallen.position)
	model.material_override = _game.get_player_material(fallen.owner_id)
	model.visible = fallen.owner_id == Match.LOCAL_PLAYER
	add_child(model)
	fallen.model = model


func _size_of(kind: StringName) -> float:
	var data := _game.get_unit_data(kind)
	return data.soldier_scale if data else 1.0


func _take_away(fallen: Fallen) -> void:
	lying.erase(fallen)
	if fallen.remains:
		_game.spoils.keep_body(fallen.remains, false)
		_game.spoils.carry_off(fallen.remains)
		fallen.remains = null
	if fallen.model:
		fallen.model.queue_free()
		fallen.model = null


static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
