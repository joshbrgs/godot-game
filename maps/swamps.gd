class_name Swamps
extends RefCounted
## Bogs on a generated map: shallow green water with islets of mud, old trees that stand in it, and whoever lies on its bed; see
## [Drowners]. Anyone can wade through, slowly. Belongs to a [MapPlan], and is the same in every slice of it.
##
## It has dice of its own; see [member MatchSettings.bogs].

const AREA_PER_SWAMP := 85000.0
const RADII := Vector2(15.0, 34.0)
## How far beyond its edge the ground is still soft.
const SHORE := 9.0
## Below the water and above it, in metres. It must never get too deep to wade; see [constant Terrain.WADING_LEVEL].
const DEEPEST := -0.88
const ISLET := 0.14
## How thick trees stand in it, next to the large woods.
const TREES := 0.3
const ATTEMPTS := 500


class Swamp:
	var at: Vector2
	var radius: float
	var turn: float
	var waves: PackedFloat32Array

	## How far that is from its middle to its edge.
	func edge(angle: float) -> float:
		var around := angle - turn
		return radius * (1.0 + 0.16 * sin(around * 2.0 + waves[0]) + 0.1 * sin(around * 3.0 + waves[1]) + 0.05 * sin(around * 7.0 + waves[0]))


var all: Array[Swamp] = []

var _plan: MapPlan
var _dice := RandomNumberGenerator.new()


func _init(plan: MapPlan, map_seed: int) -> void:
	_plan = plan
	_dice.seed = hash([map_seed, "swamps"])


## Looks for room. Whatever is added to the map afterwards keeps away; see [method leaves_room].
func place(players: int) -> void:
	for n in maxi(roundi(float(_plan.land_size * _plan.land_size) / players / AREA_PER_SWAMP), 1):
		var radius := lerpf(RADII.x, RADII.y, clampf((_plan.land_size - 256.0) / 512.0, 0.0, 1.0)) * _dice.randf_range(0.8, 1.1)
		var waves := PackedFloat32Array([_dice.randf() * TAU, _dice.randf() * TAU])
		_plan.place_in_slices(1, func(at: Vector2) -> bool:
			var reach := radius * 1.25 + SHORE
			return (_plan.is_inside(at, reach) and _plan.shore_at(at) > reach + 2.0 and not _plan.is_near_start(at, reach + 34.0)
					and _plan._has_room(at, reach) and _plan.is_untouched(at, reach)),
		func(at: Vector2, angle: float) -> void:
			var swamp := Swamp.new()
			swamp.at = at
			swamp.radius = radius
			swamp.turn = angle
			swamp.waves = waves
			all.append(swamp)
			_plan.flatten(at, radius * 1.25, radius * 1.25 + SHORE + 6.0), _dice, ATTEMPTS)


func leaves_room(at: Vector2, margin: float) -> bool:
	return not all.any(func(s: Swamp) -> bool: return s.at.distance_to(at) < s.radius * 1.3 + SHORE * 0.5 + margin)


## Lowers the ground, once everything else is where it is.
func shape(map_seed: int) -> void:
	var lumps := FastNoiseLite.new()
	lumps.seed = map_seed + 5
	lumps.frequency = 0.085
	for swamp in all:
		_plan.stamp(swamp.at, swamp.radius * 1.35 + SHORE, func(i: int, point: Vector2) -> void:
			var inside := swamp.edge((point - swamp.at).angle()) - point.distance_to(swamp.at)
			var soft := smoothstep(-SHORE, 1.5, inside)
			if soft <= 0.0:
				return
			_plan.mire[i] = smoothstep(-SHORE, -SHORE * 0.45, inside)
			# Mostly water, more islets towards the edge.
			var height := clampf(Terrain.WATER_LEVEL - 0.16 + lumps.get_noise_2d(point.x, point.y) * 0.95 - 0.1 * smoothstep(0.0, 14.0, inside), DEEPEST, Terrain.WATER_LEVEL + ISLET)
			_plan.heights[i] = lerpf(_plan.heights[i], height, soft)
			_plan.woods[i] = lerpf(_plan.woods[i], TREES, _plan.mire[i]))
