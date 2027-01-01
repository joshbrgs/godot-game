class_name Garrison
extends MultiMeshInstance3D
## The units inside a building, and the lord who rules a keep. Archers and casters inside shoot
## out, further than from the ground. Everyone inside helps the building hold out and rests.
## A garrison leaves when its building falls. Units inside are plain data, not nodes.

signal changed

const EXTRA_REACH := 3.0
## Share of the damage to the building that each unit inside averts.
const PROTECTION := 0.06
const MOST_PROTECTION := 0.45
## Share of full health regained per second.
const REST := 0.02
## What is left of their health when they have to flee.
const FLIGHT := 0.6
const SEARCH_INTERVAL := 10
## What a lord can be good at. Each rank gives a point in all of them, and one more goes to the lord's own
## talent. See [CourtSystem] for what his mood does.
enum Talent { DEFENCE, TRAINING, STEWARDSHIP }
## What each point adds to the health of the keep, how fast it trains, and what it earns.
const LORD_BONUS := 0.08
## What each point of stewardship adds to how far its land reaches.
const LORD_LAND := 0.03
## Figures shown on top of a wall.
const GUARDS_SHOWN := 2


class Member:
	var state: Dictionary
	var data: UnitData
	var reach: float
	var damage: float
	var cooldown := 0.0


## Name and rank of whoever rules this keep. Empty without one.
var lord := {}

var _game: Match
var _building: Building
var _members: Array[Member] = []


func setup(game: Match, building: Building) -> void:
	_game = game
	_building = building
	set_physics_process(false)
	visible = false


func capacity() -> int:
	var total := _building.data.garrison
	if total > 1:
		total += 2 * (_building.upgrader.tier - 1)
	return total


func size() -> int:
	return _members.size()


func has_room() -> bool:
	return _building.is_complete() and not _building.breached and room() > 0


## How many more fit in. Those who are out fighting keep their places, but for [param returning], who is at the door.
func room(returning: Unit = null) -> int:
	var away := _game.watch.out_of(_building) if _building.data.sallies else ([] as Array[Unit])
	return capacity() - _members.size() - away.size() + int(returning in away)


func population() -> int:
	var total := 0
	for member in _members:
		total += member.data.population
	return total


## E.g. "3 Archers, 1 Spearmen".
func describe() -> String:
	var counts: Dictionary[String, int] = {}
	for member in _members:
		counts[member.data.display_name] = counts.get(member.data.display_name, 0) + 1
	return ", ".join(counts.keys().map(func(kind: String) -> String: return "%d %s" % [counts[kind], kind]))


static func may_enter(unit: UnitData) -> bool:
	return not unit.is_machine() and not unit.can_build() and not unit.is_lord and unit.lifetime <= 0.0


## Makes one of the owner's units the lord. It gives up soldiering for good.
func promote(unit: Unit) -> void:
	unit.squad.introduce(_game.faction_of(unit.owner_id))
	appoint(unit.squad.rank, unit.data, unit.squad.names[0])
	lord.relic = unit.relic
	lord.gear = unit.gear.duplicate()
	if unit.curse:
		lord.curse = unit.curse.save_state()
	_game.entities.remove(unit.entity_id)
	EventBus.notice.emit(_building.owner_id, "%s rules the %s" % [lord.name, _building.title()])


## [param from] is the unit the lord came from. Those who never earned a rank have no talent.
func appoint(rank: int, from: UnitData = null, called := "") -> void:
	lord = {
		name = called if called else Names.random(_game.faction_of(_building.owner_id)),
		rank = rank,
		type = from.id if from else &"",
		talent = randi() % Talent.size() if rank > 0 else -1,
	}
	_building.refresh_stats()
	_building.producer.refresh()
	_game.economy.refresh_income()
	changed.emit()


## How good the lord is at something. Zero without one.
func points(talent: Talent) -> int:
	if lord.is_empty() or _game.court.is_idle(lord):
		return 0
	return lord.get("rank", 0) + int(lord.get("talent", -1) == talent) + _game.court.zeal(lord)


## Takes a unit in.
func admit(unit: Unit) -> void:
	_add(unit.save_state(), unit.attacker.reach, unit.attacker.damage_multiplier)
	_game.entities.remove(unit.entity_id)


func member_ids() -> PackedInt32Array:
	return PackedInt32Array(_members.map(func(m: Member) -> int: return m.state.id))


## The one with that id, or null.
func member(id: int) -> Member:
	for each in _members:
		if each.state.id == id:
			return each
	return null


## Sends one of them out, to the front of the building.
func release_one(id: int) -> void:
	var one := member(id)
	if one == null:
		return
	_members.erase(one)
	_refresh()
	one.state.position = _game.navigation.closest_point(_building.door(one.data.radius + 1.0))
	one.state.orders = []
	_game.entities.restore_unit(one.state)


## Sends everyone out. When they [param flee], they are hurt.
func release(flee := false) -> void:
	var members := _members.duplicate()
	_members.clear()
	_refresh()
	for i in members.size():
		var member: Member = members[i]
		var turn := Vector3.BACK.rotated(Vector3.UP, TAU * i / members.size())
		var door := _building.approach_point(_building.global_position + turn * 20.0, member.data.radius + 0.6)
		member.state.position = _game.navigation.closest_point(door)
		member.state.orders = []
		if flee:
			member.state.health *= FLIGHT
		_game.entities.restore_unit(member.state)


func save_state() -> Dictionary:
	return {
		lord = lord,
		members = _members.map(func(m: Member) -> Array: return [m.state, m.reach, m.damage, m.cooldown]),
	}


func load_state(state: Dictionary) -> void:
	lord = state.lord
	for each: Array in state.members:
		_add(each[0], each[1], each[2])
		_members[-1].cooldown = each[3]


func _physics_process(delta: float) -> void:
	var search := (Engine.get_physics_frames() + _building.entity_id) % SEARCH_INTERVAL == 0
	var target: Health = null
	for member in _members:
		member.cooldown -= delta
		member.state.health = minf(member.state.health + member.state.maximum * REST * delta, member.state.maximum)
		if not search or member.cooldown > 0.0 or not _shoots(member.data):
			continue
		if target == null or _building.distance_to(target.entity.global_position) > member.reach:
			target = _game.combat.find_target(_building.owner_id, _building.global_position,
					member.reach + _building.footprint.size.x / 2.0)
		if target:
			member.cooldown = member.data.attack.cooldown
			_game.combat.launch(member.data.attack, _building.entity_id, _building.owner_id,
					_building.global_position + Vector3.UP * _building.data.height, target, member.damage)


func _add(state: Dictionary, reach: float, damage: float) -> void:
	var member := Member.new()
	member.state = state
	member.data = _game.get_unit_data(state.type)
	member.reach = reach + (EXTRA_REACH if _shoots(member.data) else 0.0)
	member.damage = damage
	_members.append(member)
	_refresh()


static func _shoots(data: UnitData) -> bool:
	return data.attack != null and data.attack.projectile_speed > 0.0


func _refresh() -> void:
	_building.health.protection = minf(PROTECTION * _members.size(), MOST_PROTECTION)
	set_physics_process(not _members.is_empty())
	_show_guards()
	changed.emit()


## Along the top of a wall, where there is no roof to hide them.
func _show_guards() -> void:
	visible = _building.data.is_wall and not _members.is_empty()
	if not visible:
		return
	var data := _members[0].data
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = data.body_mesh
	multimesh.instance_count = GUARDS_SHOWN
	material_override = _game.get_player_material(_building.owner_id)
	for i in GUARDS_SHOWN:
		var turned := Basis(Vector3.UP, PI * 0.9 + i * 0.4).scaled(Vector3.ONE * data.soldier_scale)
		multimesh.set_instance_transform(i, Transform3D(turned, Vector3((i - 0.5) * 0.9, _building.data.height - 0.35, 0)))
