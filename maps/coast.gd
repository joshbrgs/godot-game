class_name Coast
extends RefCounted
## What is around the land of a [MapPlan]: beaches and open sea, and here and there mountains that nobody can cross. So the
## world ends somewhere rather than at a line. The same stretches for every player, and rivers always run into the sea.

## How much wider than the land the map gets on each side, and from which size on it is the wider one.
const MARGIN := 32
const WIDE_MARGIN := 64
const WIDE_FROM := 768
## How far out from the land's edge the water begins, and how far that goes back and forth.
const WATERLINE := 7.0
const WAVERING := 9.0
const CORNERS := 26.0
## Metres from the water where the beach ends.
const BEACH := 11.0
const SEA_DEPTH := 6.5
## How far in from the foot of a range it stops getting higher.
const HIGHEST := 26.0
## How far a range of mountains pushes the sea out, and the sea the foot of the mountains. Together they leave no gap at the edge of the map.
const HEADLAND := 60.0
const SETBACK := 30.0
## Stretches of mountains around the whole map, at least one for each player.
const STRETCHES := 6
## One in so many maps has nothing but sea around it, and one nearly nothing but mountains.
const KINDS := 6

var _plan: MapPlan
var _dice := RandomNumberGenerator.new()
## From the middle of each stretch: how much of it is mountains, to either side.
var _reach := 0.0
var _parts := 1
var _first := 0.0
var _ragged := FastNoiseLite.new()


static func margin_of(size: int) -> int:
	return WIDE_MARGIN if size >= WIDE_FROM else MARGIN


func _init(plan: MapPlan, map_seed: int, players: int) -> void:
	_plan = plan
	_dice.seed = hash([map_seed, "coast"])
	var kind := _dice.randi() % KINDS
	_reach = 0.0 if plan.isles or kind == 0 else 0.4 if kind == 1 else _dice.randf_range(0.16, 0.32)
	_parts = maxi(roundi(float(STRETCHES) / players), 1) * players
	_first = Vector2(plan.starts[0].x, plan.starts[0].z).angle()
	_ragged.seed = map_seed + 7
	_ragged.frequency = 0.014


## How far beyond the edge of the land that is; negative inside.
func beyond(at: Vector2) -> float:
	var corner := at.abs() - Vector2.ONE * (_plan.land_size / 2.0 - CORNERS)
	return corner.max(Vector2.ZERO).length() + minf(maxf(corner.x, corner.y), 0.0) - CORNERS


## From 0, where the sea is, to 1 in the middle of a range.
func mountains_at(at: Vector2) -> float:
	# A stretch is centred on the land of each player, so that the rivers between them reach the sea.
	var players := _plan.starts.size()
	if _plan.bays.has(posmod(roundi((at.angle() - _first) / TAU * players), players)):
		return 0.0 # Their way out to sea.
	var turn := (at.angle() - _first) / TAU * _parts + (0.5 if _parts / players % 2 == 0 else 0.0)
	return smoothstep(_reach, _reach * 0.55, absf(turn - roundf(turn))) if _reach > 0.0 else 0.0


## Call once everything on the land has its place, before the ground is shaped.
func place() -> void:
	var row := _plan.size / Terrain.SPACING + 1
	# Nothing to do further in.
	var wide := ceili(((_plan.size - _plan.land_size) / 2.0 + BEACH + WAVERING + CORNERS * 0.3) / Terrain.SPACING)
	var near := Array(_plan.mountains).filter(func(m: Vector3) -> bool:
		return beyond(Vector2(m.x, m.z)) > -m.y * 1.26 - MapPlan.BANK * 2.0 - BEACH - WAVERING)
	var edge := (_plan.size - _plan.land_size) / 2.0 - 6.0
	for iz in row:
		var is_side := iz >= wide and iz < row - wide
		for n in (wide * 2 if is_side else row):
			var ix := n if not is_side or n < wide else row - wide * 2 + n
			var at := Vector2(ix, iz) * Terrain.SPACING - Vector2.ONE * _plan.size / 2.0
			var out := beyond(at)
			if out < -BEACH - WAVERING:
				continue
			var wavering := _ragged.get_noise_2d(at.x, at.y) * WAVERING
			var high := mountains_at(at)
			var dry := WATERLINE + wavering + high * HEADLAND - out
			# Mountains of the land are headlands. The sea takes nothing from them, and from no door in them.
			for mountain in near:
				dry = maxf(dry, minf(mountain.y * 1.26 + MapPlan.BANK + 2.0 - Vector2(mountain.x, mountain.z).distance_to(at), edge - out))
			_plan.add_coast(iz * row + ix, dry, minf(HIGHEST, out - 5.0 + wavering - (1.0 - high) * SETBACK))
