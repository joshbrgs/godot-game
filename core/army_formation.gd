class_name ArmyFormation
extends RefCounted
## How squads sent somewhere together stand when they get there, as a commander sets it: foot in front, archers behind
## them, horse on the wings and engines at the back, in one of a few shapes, or in one that the player saved. See
## [MoveCommand] and the formation bar ([ArmyBar]).

## [constant BLOCK] is a square. In a circle they look outwards.
enum Shape { BLOCK, LINE, WEDGE, COLUMN, LOOSE, SHIELD_WALL, CIRCLE, CUSTOM }
## What a squad is, for arranging them and for picking all of one kind.
enum Kind { FOOT, SHIELDS, RANGED, HORSE, SIEGE }

const NAMES: Dictionary[Shape, String] = {
	Shape.BLOCK: "Square", Shape.LINE: "Line", Shape.WEDGE: "Wedge", Shape.COLUMN: "Column", Shape.LOOSE: "Loose",
	Shape.SHIELD_WALL: "Shield wall", Shape.CIRCLE: "Circle", Shape.CUSTOM: "Your own",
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
## Room for one soldier, side by side and behind each other, on foot and on horseback; and what shapes make of it.
const EACH := 0.9
const EACH_MOUNTED := 1.7
const SPREAD := 2.1
const SHOULDER := 0.72
## Ranks that stand together before the next ones, and with so many soldiers a line is twice as deep.
const RANKS := 2
const DEEP_FROM := 40
## How many go abreast in a column.
const ABREAST := 3
## Between the parts of an army: behind each other, and out to the wings.
const BETWEEN := 1.8
const WINGS := 2.5


## Where a unit goes, and where each of its soldiers stands around that, seen from there with the front towards -z.
class Place:
	var at := Vector3.ZERO
	var files := PackedVector3Array()
	## How far each is turned from the front; empty if nobody is.
	var turns := PackedFloat32Array()


## Soldiers of some units in one shape: a slot for each, x to the right and y back from the middle of the front.
class Body:
	var slots: Dictionary[int, PackedVector2Array] = {}
	var turns: Dictionary[int, PackedFloat32Array] = {}
	var width := 0.0
	var depth := 0.0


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


## Where everybody of an army stands: [param groups] are its sections, each an array of units and their shape. Foot goes in
## front, side by side; archers behind them; then engines; and horse on the wings. By entity id.
static func field(groups: Array[Array], target: Vector3, forward: Vector3) -> Dictionary[int, Place]:
	var right := forward.cross(Vector3.UP)
	var rows: Array[Array] = [[], [], []]
	var horse: Array[Body] = []
	for group in groups:
		var parts: Dictionary[int, Array] = {}
		for unit: Unit in group[0]:
			var kind := kind_of(unit.data)
			var row := 3 if kind == Kind.HORSE else 1 if kind == Kind.RANGED else 2 if kind == Kind.SIEGE else 0
			if not parts.has(row):
				parts[row] = []
			parts[row].append(unit)
		for row: int in parts:
			var units: Array[Unit] = []
			units.assign(parts[row])
			var body := body_of(group[1], units, right)
			if row == 3:
				horse.append(body)
			else:
				rows[row].append(body)
	var places: Dictionary[int, Place] = {}
	var back := 0.0
	var half := 0.0
	for row in rows:
		var width := 0.0
		for body: Body in row:
			width += body.width + (BETWEEN if width > 0.0 else 0.0)
		var left := -width / 2.0
		var depth := 0.0
		for body: Body in row:
			_settle(body, Vector2(left + body.width / 2.0, back), target, forward, right, places)
			left += body.width + BETWEEN
			depth = maxf(depth, body.depth)
		half = maxf(half, width / 2.0)
		if row:
			back += depth + BETWEEN
	var wings := Vector2(half, half)
	for i in horse.size():
		var alone := half == 0.0 and horse.size() == 1
		var side := -1.0 if i % 2 == 0 else 1.0
		var out := 0.0 if alone else (wings.x if side < 0.0 else wings.y) + WINGS + horse[i].width / 2.0
		_settle(horse[i], Vector2(side * out, 0.0), target, forward, right, places)
		if side < 0.0:
			wings.x = out + horse[i].width / 2.0
		else:
			wings.y = out + horse[i].width / 2.0
	return places


static func _settle(body: Body, at: Vector2, target: Vector3, forward: Vector3, right: Vector3, into: Dictionary[int, Place]) -> void:
	for id in body.slots:
		var slots := body.slots[id]
		var middle := Vector2.ZERO
		for slot in slots:
			middle += slot / slots.size()
		var place := Place.new()
		place.at = target + right * (at.x + middle.x) - forward * (at.y + middle.y)
		for slot in slots:
			place.files.append(Vector3(slot.x - middle.x, 0, slot.y - middle.y))
		place.turns = body.turns.get(id, PackedFloat32Array())
		into[id] = place


## All soldiers of those units in one shape, as if they were one.
static func body_of(shape: Shape, units: Array[Unit], right: Vector3) -> Body:
	var each := EACH
	var total := 0
	for unit in units:
		total += unit.squad.size
		each = maxf(each, unit.data.radius * 2.0 + 0.5 if unit.squad.size == 1 else EACH_MOUNTED if unit.data.is_cavalry() or unit.riders() > 0 else EACH)
	var ahead := Vector3.UP.cross(right)
	var sorted: Array[Unit] = units.duplicate()
	var body := Body.new()
	match shape:
		Shape.WEDGE:
			sorted = _by_kind(units, [Kind.SHIELDS, Kind.FOOT, Kind.HORSE, Kind.RANGED, Kind.SIEGE])
			var row := 0
			var taken := 0
			for unit in sorted:
				var slots := PackedVector2Array()
				for i in unit.squad.size:
					slots.append(Vector2(taken - row, row) * each)
					taken += 1
					if taken > row * 2:
						row += 1
						taken = 0
				body.slots[unit.entity_id] = slots
			body.width = (row * 2 + 1) * each
			body.depth = (row + 1) * each
		Shape.CIRCLE:
			# Those on the left of it now stand on the left.
			sorted.sort_custom(func(a: Unit, b: Unit) -> bool: return a.global_position.dot(right) < b.global_position.dot(right))
			var around := maxf(total * each / TAU, each)
			var next := 0
			for unit in sorted:
				var slots := PackedVector2Array()
				var turns := PackedFloat32Array()
				for i in unit.squad.size:
					var angle := PI + TAU * next / total
					slots.append(Vector2(sin(angle), 1.0 - cos(angle)) * around)
					turns.append(-angle)
					next += 1
				body.slots[unit.entity_id] = slots
				body.turns[unit.entity_id] = turns
			body.width = around * 2.0
			body.depth = around * 2.0
		Shape.COLUMN:
			sorted.sort_custom(func(a: Unit, b: Unit) -> bool: return a.global_position.dot(ahead) > b.global_position.dot(ahead))
			var row := 0
			for unit in sorted:
				var across := mini(ABREAST, unit.squad.size)
				var slots := PackedVector2Array()
				for i in unit.squad.size:
					slots.append(Vector2(i % across - (across - 1) / 2.0, row + i / across) * each)
				row += ceili(float(unit.squad.size) / across)
				body.slots[unit.entity_id] = slots
			body.width = ABREAST * each
			body.depth = row * each
		_:
			var wide := each * (SPREAD if shape == Shape.LOOSE else SHOULDER if shape == Shape.SHIELD_WALL else 1.0)
			var deep := each * (SPREAD if shape == Shape.LOOSE else 0.9 if shape == Shape.SHIELD_WALL else 1.0)
			var lanes := maxi(roundi(sqrt(total) / RANKS), 1) if shape == Shape.BLOCK else 2 if total > DEEP_FROM else 1
			lanes = mini(lanes, units.size())
			sorted.sort_custom(func(a: Unit, b: Unit) -> bool: return a.global_position.dot(ahead) > b.global_position.dot(ahead))
			var in_each := ceili(float(sorted.size()) / lanes)
			for lane in lanes:
				var line := sorted.slice(lane * in_each, (lane + 1) * in_each)
				line.sort_custom(func(a: Unit, b: Unit) -> bool: return a.global_position.dot(right) < b.global_position.dot(right))
				var files := 0
				for unit: Unit in line:
					files += ceili(float(unit.squad.size) / RANKS)
				var left := -(files - 1) / 2.0
				for unit: Unit in line:
					var across := ceili(float(unit.squad.size) / RANKS)
					var slots := PackedVector2Array()
					for i in unit.squad.size:
						var row := i / across
						# In loose order those behind look through the gaps.
						slots.append(Vector2((left + i % across + (0.5 if shape == Shape.LOOSE and row % 2 else 0.0)) * wide, (lane * RANKS + row) * deep))
					left += across
					body.slots[unit.entity_id] = slots
				body.width = maxf(body.width, files * wide)
			body.depth = lanes * RANKS * deep
	return body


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
