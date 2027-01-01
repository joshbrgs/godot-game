class_name LandForms
extends RefCounted
## What stands out of a generated map: plateaus that ramps lead up to, some of them with a brook that falls into a pool, and
## canyons between mesas of clay. Belongs to a [MapPlan], and is the same in every slice of it.
##
## It has dice of its own, and a map made without it is the one it was before; see [member MatchSettings.land].

const AREA_PER_CANYON := 110000.0
const AREA_PER_FALLS := 60000.0
const AREA_PER_PLATEAU := 45000.0
## Metres. Soldiers are a little over one.
const PLATEAU_HEIGHT := 5.6
const RAMP_LENGTH := 15.0
const RAMP_HALF_WIDTH := 4.6
## How far into a plateau a ramp begins.
const RAMP_CUT := 3.0
## Of cliffs, which is less than a cell.
const EDGE := 1.3
const BROOK_HALF_WIDTH := 2.4
const BROOK_DEPTH := 0.9
## How far below the top its water is.
const BROOK_LEVEL := 0.35
const POOL_RADIUS := 8.0
## Mesas of clay are this high as they are, and that much higher in first person; see [member MapPlan.rises]. Nobody gets up.
const MESA_HEIGHT := 4.4
const MESA_RISE := 9.0
## How many places to try for each.
const ATTEMPTS := 600
const CANYON_RADII := Vector2(28.0, 44.0)


class Plateau:
	var at: Vector2
	var radius: float
	var waves: PackedFloat32Array
	## How it is turned, like everything in its slice.
	var turn: float
	## Which ways its ramps lead, and where its water falls.
	var ramps: PackedFloat32Array
	var falls := false
	var falls_way := 0.0

	func foot(angle: float) -> float:
		var around := angle - turn
		return radius * (1.0 + 0.1 * sin(around * 2.0 + waves[0]) + 0.07 * sin(around * 5.0 + waves[1]))

	func reach() -> float:
		return radius * 1.17 + RAMP_LENGTH


class Canyon:
	var at: Vector2
	var radius: float
	## Of its mesas: x and y from the middle of the map, z the radius.
	var mesas := PackedVector3Array()
	var waves: PackedFloat32Array


var plateaus: Array[Plateau] = []
var canyons: Array[Canyon] = []

var _plan: MapPlan
var _dice := RandomNumberGenerator.new()


func _init(plan: MapPlan, map_seed: int) -> void:
	_plan = plan
	_dice.seed = hash([map_seed, "land"])


## Looks for room. Whatever is added to the map afterwards keeps away; see [method leaves_room].
func place(players: int) -> void:
	var area := float(_plan.land_size * _plan.land_size) / players
	for n in maxi(roundi(area / AREA_PER_CANYON), 1):
		_add_canyon()
	for n in maxi(roundi(area / AREA_PER_FALLS), 1):
		_add_plateau(true)
	for n in maxi(roundi(area / AREA_PER_PLATEAU), 1):
		_add_plateau(false)


## Whether that much around a point is either clear of all of it, or up on a plateau without a brook.
func leaves_room(at: Vector2, margin: float) -> bool:
	for plateau in plateaus:
		var away := plateau.at.distance_to(at)
		if away < plateau.reach() + margin and (plateau.falls or away > plateau.radius * 0.8 - margin - 2.0):
			return false
	for canyon in canyons:
		if canyon.at.distance_to(at) < canyon.radius + 5.0 + margin:
			return false
	return true


func _suits(at: Vector2, reach: float, near: float) -> bool:
	return (_plan.is_inside(at, reach) and _plan.shore_at(at) > reach + 3.0 and not _plan.is_near_start(at, reach + near)
			and leaves_room(at, reach) and _plan.is_untouched(at, reach))


func _add_canyon() -> void:
	var radius := lerpf(CANYON_RADII.x, CANYON_RADII.y, clampf((_plan.land_size - 256.0) / 512.0, 0.0, 1.0)) * _dice.randf_range(0.92, 1.05)
	var count := clampi(roundi(radius / 6.5), 5, 7)
	var waves := PackedFloat32Array([_dice.randf() * TAU, _dice.randf() * TAU])
	var sizes := PackedFloat32Array()
	for i in count:
		sizes.append(_dice.randf_range(0.215, 0.25) * 6.0 / count)
	_plan.place_in_slices(1, func(at: Vector2) -> bool: return _suits(at, radius + 2.0, 42.0), func(at: Vector2, angle: float) -> void:
		var canyon := Canyon.new()
		canyon.at = at
		canyon.radius = radius
		canyon.waves = waves
		for i in count:
			var way := Vector2.from_angle(angle + waves[0] + TAU * i / count)
			var middle := at + way * radius * (0.66 + 0.05 * (i % 2))
			canyon.mesas.append(Vector3(middle.x, middle.y, sizes[i] * radius))
			# Needles of clay stand in front of every other one.
			if i % 2 == 0:
				var needle := at + way.rotated(TAU * 0.5 / count) * radius * 0.94
				canyon.mesas.append(Vector3(needle.x, needle.y, 2.9))
		canyons.append(canyon)
		_plan.stamp(at, radius + 12.0, func(i: int, point: Vector2) -> void:
			var away := point.distance_to(at)
			var ragged := 3.0 * sin(point.angle_to_point(at) * 7.0 + waves[1]) + 1.5 * sin(point.angle_to_point(at) * 13.0 + waves[0])
			_plan.clay[i] = maxf(_plan.clay[i], smoothstep(radius + 7.0, radius - 2.0, away + ragged))
			_plan.woods[i] = minf(_plan.woods[i], smoothstep(radius, radius + 8.0, away)))
		_plan.add_deposit(1.0, at)
		_plan.flatten(at, radius + 2.0, radius + 12.0), _dice, ATTEMPTS)


func _add_plateau(falls: bool) -> void:
	var radius := _dice.randf_range(15.0, 19.0) if falls else _dice.randf_range(17.0, 24.0)
	if _plan.land_size < 400:
		radius *= 0.8
	var waves := PackedFloat32Array([_dice.randf() * TAU, _dice.randf() * TAU])
	var first := _dice.randf() * TAU
	var apart := _dice.randf_range(0.36, 0.5) * TAU
	_plan.place_in_slices(1, func(at: Vector2) -> bool: return _suits(at, radius * 1.17 + RAMP_LENGTH, 27.0), func(at: Vector2, angle: float) -> void:
		var plateau := Plateau.new()
		plateau.at = at
		plateau.radius = radius
		plateau.waves = waves
		plateau.turn = angle
		plateau.falls = falls
		plateau.ramps = [angle + first, angle + first + apart]
		# In the wider gap between them.
		plateau.falls_way = angle + first + apart / 2.0 + PI
		plateaus.append(plateau)
		var reach := plateau.reach()
		_plan.flatten(at, reach, reach + 10.0)
		_plan.stamp(at, reach, func(i: int, point: Vector2) -> void: _thin(plateau, i, point))
		if falls:
			var pool := at + Vector2.from_angle(plateau.falls_way) * (plateau.foot(plateau.falls_way) + POOL_RADIUS - 1.5)
			_plan.stamp(pool, POOL_RADIUS + MapPlan.BANK, func(i: int, point: Vector2) -> void:
				_plan.add_water(i, point.distance_to(pool) - POOL_RADIUS * (1.0 + 0.12 * sin((point - pool).angle() * 3.0 + waves[1]))))
			_plan.falls.append(_lip_of(plateau)), _dice, ATTEMPTS)


## Nothing grows on its cliffs, its ramps and in its brook. Ramps are tracks.
func _thin(plateau: Plateau, i: int, point: Vector2) -> void:
	var offset := point - plateau.at
	var inside := plateau.foot(offset.angle()) - offset.length()
	if absf(inside) < 3.0:
		_plan.woods[i] = 0.0
	for ramp in plateau.ramps:
		var along := offset.rotated(-ramp)
		if along.x > 0.0 and absf(along.y) < RAMP_HALF_WIDTH + 2.5:
			_plan.woods[i] = 0.0
			_plan.roads[i] = maxf(_plan.roads[i], smoothstep(RAMP_HALF_WIDTH, 1.5, absf(along.y)) * smoothstep(plateau.reach(), plateau.reach() - 5.0, along.x)
					* smoothstep(0.0, 6.0, along.x))
	if plateau.falls and _brook(plateau, offset) > 0.0:
		_plan.woods[i] = 0.0
		_plan.wet[i] = 1.0


## How deep in its brook that is, from 0 to 1. It rises in a small pond and runs to the edge.
func _brook(plateau: Plateau, offset: Vector2) -> float:
	var along := offset.rotated(-plateau.falls_way)
	var pond := Vector2(-plateau.radius * 0.25, 0.0)
	var bend := sin(along.x * 0.35) * 1.2 * smoothstep(plateau.radius * 0.95, plateau.radius * 0.5, along.x)
	var run := BROOK_HALF_WIDTH - absf(along.y - bend) if along.x > pond.x else -1.0
	return clampf(maxf(run, 4.6 - along.distance_to(pond)) / 1.2, 0.0, 1.0)


## Where its water goes over the edge (y being the height of the water), and which way.
func _lip_of(plateau: Plateau) -> Transform3D:
	var at := plateau.at + Vector2.from_angle(plateau.falls_way) * (plateau.foot(plateau.falls_way) - 0.4)
	return Transform3D(Basis(Vector3.UP, atan2(cos(plateau.falls_way), sin(plateau.falls_way))), Vector3(at.x, PLATEAU_HEIGHT - BROOK_LEVEL, at.y))


## Raises the ground. [param bumps] are small ones everywhere.
func shape(bumps: Callable) -> void:
	for plateau in plateaus:
		_plan.stamp(plateau.at, plateau.reach() + 2.0, func(i: int, point: Vector2) -> void:
			var offset := point - plateau.at
			var foot := plateau.foot(offset.angle())
			var inside := foot - offset.length()
			var top: float = PLATEAU_HEIGHT + bumps.call(point) * 0.8
			var ground := _plan.heights[i]
			var height := lerpf(ground, top, clampf(inside / EDGE, 0.0, 1.0))
			for ramp in plateau.ramps:
				var along := offset.rotated(-ramp)
				var start := plateau.foot(ramp) - RAMP_CUT
				if along.x > start:
					var down := clampf((along.x - start) / RAMP_LENGTH, 0.0, 1.0)
					height = lerpf(height, lerpf(top, ground, down), clampf((RAMP_HALF_WIDTH - absf(along.y)) / EDGE, 0.0, 1.0))
			if plateau.falls and inside > 0.0:
				height -= _brook(plateau, offset) * BROOK_DEPTH
			_plan.heights[i] = height)
	for canyon in canyons:
		for mesa in canyon.mesas:
			var middle := Vector2(mesa.x, mesa.y)
			_plan.stamp(middle, mesa.z * 1.3, func(i: int, point: Vector2) -> void:
				var offset := point - middle
				var turn := offset.angle() + mesa.x
				var inside := mesa.z * (1.0 + 0.1 * sin(turn * 3.0 + canyon.waves[0]) + 0.05 * sin(turn * 7.0 + canyon.waves[1])) - offset.length()
				if inside <= 0.0:
					return
				# A wall, a ledge, and another wall. Needles go straight up.
				var up := clampf(inside / 1.1, 0.0, 1.0)
				if mesa.z > 4.0:
					up = 0.66 * up + 0.04 * smoothstep(1.5, 3.6, inside) + 0.3 * smoothstep(3.4, 4.6, inside)
				var tall := 1.0 + 0.16 * sin(mesa.x * 1.7)
				_plan.heights[i] += MESA_HEIGHT * up * tall
				_plan.rises[i] = maxf(_plan.rises[i], (MESA_RISE * tall + bumps.call(point)) * up))
