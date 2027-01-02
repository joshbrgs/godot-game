class_name Landmarks
extends Node
## What the player in this seat could find the way to: their own kingdom, what they know of the rest of the land, and up to
## [constant MOST] waypoints that they put down themselves. The [Compass] and the [MapPage] show them. Waypoints are
## nobody else's business, so they are no commands.

enum Kind { KEEP, VILLAGE, INN, ENEMY, LAIR, DEPTHS, DIG, TOME, QUEST, WAYPOINT }

const MOST := 5
## One has arrived this close to a waypoint, which is gone then.
const ARRIVED := 6.0
## Putting one down this close to another takes that one away.
const SAME := 9.0
const INTERVAL := 10
## How far off each kind is worth a mark on the compass. The others always are.
const WORTH: Dictionary[Kind, float] = {Kind.INN: 220.0, Kind.ENEMY: 260.0, Kind.LAIR: 200.0, Kind.DEPTHS: 200.0, Kind.DIG: 160.0, Kind.TOME: 120.0}
const COLORS: Dictionary[Kind, Color] = {
	Kind.KEEP: Color("ffd97a"), Kind.VILLAGE: Color("ffe9b8"), Kind.INN: Color("f0b070"), Kind.ENEMY: Color("ff6a58"), Kind.LAIR: Color("e0563e"),
	Kind.DEPTHS: Color("ff9a6a"), Kind.DIG: Color("c9b6ff"), Kind.TOME: Color("ffd97a"), Kind.QUEST: Color("ffcf5a"), Kind.WAYPOINT: Color("7fd8ff"),
}


class Mark:
	var kind: Kind
	var at: Vector3
	var name := ""


var waypoints: Array[Vector3] = []

var _game: Match


func setup(game: Match) -> void:
	_game = game


func save_state() -> Array:
	return waypoints.duplicate()


func load_state(state: Array) -> void:
	waypoints.assign(state)


## Puts a waypoint there, or takes away the one that is there already. The oldest makes room when there are too many.
## Returns whether there is one now.
func toggle(at: Vector3) -> bool:
	for i in waypoints.size():
		if _flat(waypoints[i], at) < SAME:
			waypoints.remove_at(i)
			return false
	if waypoints.size() == MOST:
		waypoints.pop_front()
	waypoints.append(at)
	return true


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0 or waypoints.is_empty():
		return
	var own := _leader()
	if own == null or _game.terrain.is_indoors(own.global_position.x):
		return
	for at: Vector3 in waypoints.duplicate():
		if _flat(at, own.global_position) < ARRIVED:
			waypoints.erase(at)
			EventBus.notice.emit(Match.LOCAL_PLAYER, "You have reached your waypoint")


## Everything known, in no order.
func all() -> Array[Mark]:
	var found: Array[Mark] = []
	var me := Match.LOCAL_PLAYER
	for building in _game.entities.all_buildings():
		if building.owner_id == me and building.data.build_radius > 0.0:
			_add(found, Kind.KEEP if building.data.is_base else Kind.VILLAGE, building.global_position, building.title())
		elif building.data.is_inn and (building.owner_id == me or _game.fog.is_known(me, building.health)):
			_add(found, Kind.INN, building.global_position, building.title())
	for sighting in _game.fog.known_buildings(me):
		if sighting.data.is_base and sighting.owner_id != me and sighting.owner_id != _game.neutral:
			_add(found, Kind.ENEMY, sighting.position, sighting.data.display_name)
	for beast in _game.beasts.all:
		if beast.model.visible and beast.unit_id:
			_add(found, Kind.LAIR, beast.lair, "Nest" if beast.kind == Beasts.Kind.COCKATRICE else "Dragon" if beast.kind == Beasts.Kind.DRAGON else "Lair")
	for delve in _game.delves.delves:
		if delve.model.visible and delve.emptied == INF:
			_add(found, Kind.DEPTHS, delve.position, ["Mine", "Temple", "The Pale Lord's castle"][delve.kind])
	for site in _game.digs.sites:
		if site.model and site.model.visible and site.phase != DigSite.Phase.DONE:
			_add(found, Kind.DIG, site.position, "Dig")
	for tome in _game.tomes.all():
		if tome.model.visible:
			_add(found, Kind.TOME, tome.position, "Tome")
	for quest in _game.quests.taken(me):
		if quest.has_place():
			_add(found, Kind.QUEST, quest.position, ["Hunt", "To free", "To clear", "Goods", "Bounty"][quest.kind])
	for i in waypoints.size():
		_add(found, Kind.WAYPOINT, waypoints[i], "Waypoint" if waypoints.size() == 1 else "Waypoint %d" % (i + 1))
	return found


## Those worth a mark for somebody who stands there.
func around(point: Vector3) -> Array[Mark]:
	return all().filter(func(mark: Mark) -> bool: return _flat(mark.at, point) < WORTH.get(mark.kind, INF))


func _add(found: Array[Mark], kind: Kind, at: Vector3, text: String) -> void:
	var mark := Mark.new()
	mark.kind = kind
	mark.at = at
	mark.name = text
	found.append(mark)


func _leader() -> Unit:
	for unit in _game.entities.units_of(Match.LOCAL_PLAYER):
		if unit.led():
			return unit
	return null


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A small picture of that kind, for the compass and the map.
static func draw(on: CanvasItem, kind: Kind, at: Vector2, size: float, color: Color) -> void:
	var shape: PackedVector2Array
	match kind:
		Kind.KEEP, Kind.ENEMY: # A tower with battlements.
			shape = [Vector2(-0.8, 1), Vector2(-0.8, -0.9), Vector2(-0.4, -0.9), Vector2(-0.4, -0.5), Vector2(-0.18, -0.5), Vector2(-0.18, -0.9), Vector2(0.18, -0.9),
				Vector2(0.18, -0.5), Vector2(0.4, -0.5), Vector2(0.4, -0.9), Vector2(0.8, -0.9), Vector2(0.8, 1)]
		Kind.VILLAGE, Kind.INN: # A house.
			shape = [Vector2(-0.75, 0.9), Vector2(-0.75, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0.75, 0), Vector2(0.75, 0.9)]
		Kind.LAIR: # A fang.
			shape = [Vector2(-0.9, -0.8), Vector2(0.9, -0.8), Vector2(0.55, 0), Vector2(0, 1.1), Vector2(-0.55, 0)]
		Kind.DEPTHS: # A way in.
			shape = [Vector2(-0.9, 0.9), Vector2(-0.9, -0.2), Vector2(-0.5, -0.8), Vector2(0.5, -0.8), Vector2(0.9, -0.2), Vector2(0.9, 0.9), Vector2(0.4, 0.9),
				Vector2(0.4, 0.1), Vector2(-0.4, 0.1), Vector2(-0.4, 0.9)]
		Kind.QUEST: # A star.
			for i in 8:
				shape.append(Vector2.UP.rotated(TAU * i / 8.0) * (1.15 if i % 2 == 0 else 0.42))
		Kind.WAYPOINT: # A pin.
			shape = [Vector2(0, 1.2), Vector2(-0.75, -0.1), Vector2(-0.75, -0.6), Vector2(-0.35, -1), Vector2(0.35, -1), Vector2(0.75, -0.6), Vector2(0.75, -0.1)]
		_:
			shape = [Vector2(0, -1), Vector2(0.8, 0), Vector2(0, 1), Vector2(-0.8, 0)]
	var points := PackedVector2Array()
	for point in shape:
		points.append(at + point * size)
	var edge := points.duplicate()
	edge.append(points[0])
	on.draw_polyline(edge, Color(0, 0, 0, color.a * 0.9), 3.5, true)
	on.draw_colored_polygon(points, color)
