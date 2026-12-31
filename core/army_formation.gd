class_name ArmyFormation
extends RefCounted
## How squads sent somewhere together stand when they get there, as a commander sets it: foot in front, archers behind
## them, horse on the wings and engines at the back, in one of a few shapes, or in one that the player saved. See
## [MoveCommand] and the formation bar ([ArmyBar]).

## [constant BLOCK] is how they have always stood: a square, filled by whoever is closest to the front.
enum Shape { BLOCK, LINE, WEDGE, COLUMN, LOOSE, SHIELD_WALL, CUSTOM }
## What a squad is, for arranging them and for picking all of one kind.
enum Kind { FOOT, SHIELDS, RANGED, HORSE, SIEGE }

const NAMES: Dictionary[Shape, String] = {
	Shape.BLOCK: "Block", Shape.LINE: "Line", Shape.WEDGE: "Wedge", Shape.COLUMN: "Column", Shape.LOOSE: "Loose",
	Shape.SHIELD_WALL: "Shield wall", Shape.CUSTOM: "Your own",
}
const KIND_NAMES: Dictionary[Kind, String] = {
	Kind.FOOT: "Foot", Kind.SHIELDS: "Shields", Kind.RANGED: "Archers", Kind.HORSE: "Horse", Kind.SIEGE: "Siege",
}
## Who goes in front, in this order.
const FRONT_FIRST: Array[Kind] = [Kind.SHIELDS, Kind.FOOT, Kind.RANGED, Kind.SIEGE]
## Squads stand this much further apart side by side than they need to, and ranks this much further apart, so that
## others can pass between them; loose order is wider still, and a shield wall closes up.
const ROOM := 1.7
const DEPTH := 1.5
const LOOSE := 2.6
const TIGHT := 0.8
## Saved shapes: slots, and where they are kept between matches.
const SLOTS := 4
const SAVED := "user://formations.cfg"


static func kind_of(data: UnitData) -> Kind:
	if data.is_machine():
		return Kind.SIEGE
	if data.is_cavalry():
		return Kind.HORSE
	if data.attack and data.attack.projectile_speed > 0.0:
		return Kind.RANGED
	return Kind.SHIELDS if data.has_shield else Kind.FOOT


## Whether picking all of [param kind] picks this squad: foot are all those who fight on foot up close, shields or not.
static func is_of(data: UnitData, kind: Kind) -> bool:
	var own := kind_of(data)
	return own == kind or (kind == Kind.FOOT and own == Kind.SHIELDS)


## Where each squad goes, by entity id: [param target] is the middle of the front, [param forward] where they face.
## [param custom] is a saved shape, offsets (x to the right, y back, in [param spacing]s) with the kind of each.
static func place(shape: Shape, units: Array[Unit], target: Vector3, forward: Vector3, spacing: float,
		custom: PackedVector2Array = PackedVector2Array(), custom_kinds: PackedInt32Array = PackedInt32Array()) -> Dictionary[int, Vector3]:
	var right := forward.cross(Vector3.UP)
	var spots: Dictionary[int, Vector2] = {}
	match shape:
		Shape.CUSTOM:
			spots = _custom(units, custom, custom_kinds, right)
		Shape.WEDGE:
			spots = _wedge(units, right)
		Shape.COLUMN:
			spots = _ranks(_by_kind(units, [Kind.FOOT, Kind.SHIELDS, Kind.RANGED, Kind.SIEGE, Kind.HORSE]), 2, right)
		Shape.LINE, Shape.SHIELD_WALL:
			spots = _line(units, right)
		_:
			spots = _block(units, right)
	var wide := spacing * (LOOSE if shape == Shape.LOOSE else TIGHT if shape == Shape.SHIELD_WALL else ROOM)
	var deep := spacing * (LOOSE if shape == Shape.LOOSE else 1.0 if shape == Shape.SHIELD_WALL else DEPTH)
	if shape == Shape.CUSTOM:
		wide = spacing
		deep = spacing
	var placed: Dictionary[int, Vector3] = {}
	for id in spots:
		placed[id] = target + right * spots[id].x * wide - forward * spots[id].y * deep
	return placed


## Everyone's place now, as a shape to save: around their middle, with their front facing [param forward].
static func capture(units: Array[Unit], forward: Vector3, spacing: float) -> Array:
	var right := forward.cross(Vector3.UP)
	var middle := Vector3.ZERO
	for unit in units:
		middle += unit.global_position / units.size()
	var front := INF
	for unit in units:
		front = minf(front, -(unit.global_position - middle).dot(forward))
	var offsets := PackedVector2Array()
	var kinds := PackedInt32Array()
	for unit in units:
		var at := unit.global_position - middle
		offsets.append(Vector2(at.dot(right), -at.dot(forward) - front) / spacing)
		kinds.append(kind_of(unit.data))
	return [offsets, kinds]


static func save_slot(slot: int, offsets: PackedVector2Array, kinds: PackedInt32Array) -> void:
	var file := ConfigFile.new()
	file.load(SAVED)
	file.set_value("slot_%d" % slot, "offsets", offsets)
	file.set_value("slot_%d" % slot, "kinds", kinds)
	file.save(SAVED)


## [offsets, kinds], or empty arrays for a slot never saved.
static func load_slot(slot: int) -> Array:
	var file := ConfigFile.new()
	if file.load(SAVED) != OK:
		return [PackedVector2Array(), PackedInt32Array()]
	return [file.get_value("slot_%d" % slot, "offsets", PackedVector2Array()), file.get_value("slot_%d" % slot, "kinds", PackedInt32Array())]


# Shapes. Each gives offsets: x to the right, y back from the front, in spacings. ------------------------------------

## Kinds in that order; within each, whoever is further left first, so that nobody crosses.
static func _by_kind(units: Array[Unit], order: Array[Kind]) -> Array[Unit]:
	var sorted: Array[Unit] = units.duplicate()
	sorted.sort_custom(func(a: Unit, b: Unit) -> bool:
		var ka := order.find(kind_of(a.data))
		var kb := order.find(kind_of(b.data))
		return ka < kb if ka != kb else a.entity_id < b.entity_id)
	return sorted


## Rows of [param across], front to back, each centred, sorted left to right by where they stand.
static func _ranks(units: Array[Unit], across: int, right: Vector3, first_row := 0) -> Dictionary[int, Vector2]:
	var spots: Dictionary[int, Vector2] = {}
	var rows := ceili(float(units.size()) / maxi(across, 1))
	for row in rows:
		var line := units.slice(row * across, (row + 1) * across)
		line.sort_custom(func(a: Unit, b: Unit) -> bool: return a.global_position.dot(right) < b.global_position.dot(right))
		for i in line.size():
			spots[line[i].entity_id] = Vector2(i - (line.size() - 1) / 2.0, first_row + row)
	return spots


static func _split(units: Array[Unit]) -> Array:
	var horse: Array[Unit] = units.filter(func(u: Unit) -> bool: return kind_of(u.data) == Kind.HORSE)
	var rest: Array[Unit] = units.filter(func(u: Unit) -> bool: return kind_of(u.data) != Kind.HORSE)
	return [_by_kind(rest, FRONT_FIRST), horse]


## Horse split on both sides of whatever is [param half_width] wide, in columns from the front.
static func _wings(horse: Array[Unit], half_width: float, deep: int, into: Dictionary[int, Vector2]) -> void:
	for i in horse.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var n := i / 2
		into[horse[i].entity_id] = Vector2(side * (half_width + 1.0 + n / maxi(deep, 1)), n % maxi(deep, 1))


static func _block(units: Array[Unit], right: Vector3) -> Dictionary[int, Vector2]:
	var parts := _split(units)
	var rest: Array[Unit] = parts[0]
	var across := maxi(ceili(sqrt(rest.size())), 1)
	var spots := _ranks(rest, across, right)
	_wings(parts[1], (mini(across, rest.size()) - 1) / 2.0, ceili(float(rest.size()) / across), spots)
	return spots


## Everyone who fights up close in one rank, the rest behind them, horse at both ends.
static func _line(units: Array[Unit], right: Vector3) -> Dictionary[int, Vector2]:
	var parts := _split(units)
	var rest: Array[Unit] = parts[0]
	var front: Array[Unit] = rest.filter(func(u: Unit) -> bool: return kind_of(u.data) in [Kind.SHIELDS, Kind.FOOT])
	var behind: Array[Unit] = rest.filter(func(u: Unit) -> bool: return u not in front)
	if front.is_empty():
		front = behind
		behind = []
	var spots := _ranks(front, front.size(), right)
	var across := maxi(front.size(), 1)
	spots.merge(_ranks(behind, across, right, 1))
	_wings(parts[1], (across - 1) / 2.0, 1, spots)
	return spots


## A point at the front, each row one wider, foot leading.
static func _wedge(units: Array[Unit], right: Vector3) -> Dictionary[int, Vector2]:
	var sorted := _by_kind(units, [Kind.SHIELDS, Kind.FOOT, Kind.HORSE, Kind.RANGED, Kind.SIEGE])
	var spots: Dictionary[int, Vector2] = {}
	var row := 0
	var taken := 0
	while taken < sorted.size():
		var line := sorted.slice(taken, taken + row + 1)
		spots.merge(_ranks(line, line.size(), right, row))
		taken += line.size()
		row += 1
	return spots


## From left to right, each squad to the leftmost free spot saved for its kind, then to any free spot; the rest in a
## block behind.
static func _custom(units: Array[Unit], offsets: PackedVector2Array, kinds: PackedInt32Array, right: Vector3) -> Dictionary[int, Vector2]:
	var spots: Dictionary[int, Vector2] = {}
	units = units.duplicate()
	units.sort_custom(func(a: Unit, b: Unit) -> bool: return a.global_position.dot(right) < b.global_position.dot(right))
	var free: Array[int] = []
	free.assign(range(offsets.size()))
	var left: Array[Unit] = []
	for same_kind: bool in [true, false]:
		var waiting: Array[Unit] = units if same_kind else left
		left = []
		for unit in waiting:
			var best := -1
			for i in free:
				if same_kind and kinds[i] != kind_of(unit.data):
					continue
				if best < 0 or offsets[i].x < offsets[best].x:
					best = i
			if best < 0:
				left.append(unit)
				continue
			free.erase(best)
			spots[unit.entity_id] = offsets[best]
	var deepest := 0.0
	for spot in spots.values():
		deepest = maxf(deepest, (spot as Vector2).y)
	spots.merge(_ranks(left, maxi(ceili(sqrt(left.size())), 1), right, ceili(deepest) + 1))
	return spots
