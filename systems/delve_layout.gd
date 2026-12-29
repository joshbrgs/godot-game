class_name DelveLayout
extends RefCounted
## Where one can go in a [Delve]: chambers one after another with passages between them, some of them off the way, and the
## hardest at the end. Everything is made of square cells. Positions are in metres from the middle, the way in being
## at the end towards z, as in every [Interior].

const CELL := 3.0
## The ground is divided into so many plots of so many cells, with a chamber in some.
const PLOTS := Vector2i(4, 3)
const PLOT := 5
const SIZE := Vector2i(PLOTS.x * PLOT, PLOTS.y * PLOT)
## Chambers on the way, and beside it at most.
const LENGTH := 6
const ASIDE := 2
## How far things in corners are from the middle of their cell.
const CORNER := 0.85
const WEB_CHANCE := 0.6

var open: Dictionary[Vector2i, bool] = {}
## The way in is the first. Those off the way come after [member last].
var chambers: Array[Rect2i] = []
var last := 0
## Pairs of chambers with a passage between them.
var links: Array[Vector2i] = []
## By chamber.
var fires := PackedVector3Array()
## By chamber. Only in the last one, and in those off the way.
var chests: Dictionary[int, Vector3] = {}
## Four of them hold up the last chamber.
var pillars := PackedVector3Array()
## Where eggs lie, each with its chamber as y.
var eggs := PackedVector3Array()
## Across a passage. y is not 0 where that goes along x.
var webs := PackedVector3Array()
var door := Vector3.ZERO


func _init(secret: int, has_spiders: bool) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = secret
	var plots := _find_way(random)
	last = LENGTH - 1
	for i in LENGTH - 1:
		links.append(Vector2i(i, i + 1))
	_add_aside(plots, random)
	for i in plots.size():
		var room := Vector2i(4, 4) if i == last else Vector2i(random.randi_range(2, 3), random.randi_range(2, 3))
		var spare := Vector2i.ONE * (PLOT - 1 if i == last else PLOT - 2) - room
		var at := plots[i] * PLOT + (Vector2i.ZERO if i == last else Vector2i.ONE) + Vector2i(random.randi_range(0, spare.x), random.randi_range(0, spare.y))
		chambers.append(Rect2i(at, room))
		_dig(chambers[i])
	for link in links:
		_dig_passage(link, random, has_spiders)
	var first := chambers[0]
	var step := Vector2i(first.position.x + first.size.x / 2, first.end.y - 1)
	door = place_of(step) + Vector3(0, 0, CELL / 2.0)
	_furnish(random, has_spiders)


static func extent() -> Vector2:
	return Vector2(SIZE) * CELL


static func place_of(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5 - SIZE.x / 2.0) * CELL, 0, (cell.y + 0.5 - SIZE.y / 2.0) * CELL)


static func cell_at(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL + SIZE.x / 2.0), floori(point.z / CELL + SIZE.y / 2.0))


static func area_of(cells: Rect2i) -> Rect2:
	return Rect2((Vector2(cells.position) - Vector2(SIZE) / 2.0) * CELL, Vector2(cells.size) * CELL)


func middle_of(chamber: int) -> Vector3:
	var center := area_of(chambers[chamber]).get_center()
	return Vector3(center.x, 0, center.y)


## Which one a point is in, or -1 in a passage.
func chamber_at(point: Vector3) -> int:
	var cell := cell_at(point)
	for i in chambers.size():
		if chambers[i].has_point(cell):
			return i
	return -1


## Whether there is no rock between two points.
func is_clear(from: Vector3, to: Vector3) -> bool:
	var steps := maxi(ceili(from.distance_to(to) / 0.4), 1)
	for i in steps + 1:
		if not open.has(cell_at(from.lerp(to, float(i) / steps))):
			return false
	return true


## Where one can't walk, as [x, z, width, depth] around the middle of each.
func blocked() -> Array[Array]:
	var found: Array[Array] = []
	for y in SIZE.y:
		var from := 0
		for x in SIZE.x + 1:
			if x < SIZE.x and not open.has(Vector2i(x, y)):
				continue
			if x > from:
				var area := area_of(Rect2i(from, y, x - from, 1))
				found.append([area.get_center().x, area.get_center().y, area.size.x, area.size.y])
			from = x + 1
	for i in chests:
		found.append([chests[i].x, chests[i].z, 0.6, 0.6])
	for fire in fires:
		found.append([fire.x, fire.z, 0.5, 0.5])
	for pillar in pillars:
		found.append([pillar.x, pillar.z, 0.7, 0.7])
	return found


## Plots next to each other, none of them twice, from the row at the door on.
func _find_way(random: RandomNumberGenerator) -> Array[Vector2i]:
	while true:
		var way: Array[Vector2i] = [Vector2i(random.randi_range(0, PLOTS.x - 1), PLOTS.y - 1)]
		while way.size() < LENGTH:
			var next := _free_beside(way[-1], way)
			if next.is_empty():
				break
			way.append(next[random.randi() % next.size()])
		if way.size() == LENGTH:
			return way
	return []


func _free_beside(plot: Vector2i, taken: Array[Vector2i]) -> Array[Vector2i]:
	var free: Array[Vector2i] = []
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if Rect2i(Vector2i.ZERO, PLOTS).has_point(plot + step) and not plot + step in taken:
			free.append(plot + step)
	return free


func _add_aside(plots: Array[Vector2i], random: RandomNumberGenerator) -> void:
	for i: int in [2, 3, 1, 4]:
		var free := _free_beside(plots[i], plots)
		if free and plots.size() < LENGTH + ASIDE:
			links.append(Vector2i(i, plots.size()))
			plots.append(free[random.randi() % free.size()])


func _dig(area: Rect2i) -> void:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			open[Vector2i(x, y)] = true


## One cell wide, with a bend where the two plots meet.
func _dig_passage(link: Vector2i, random: RandomNumberGenerator, has_spiders: bool) -> void:
	var from := chambers[link.x].get_center()
	var to := chambers[link.y].get_center()
	var apart := to / PLOT - from / PLOT
	var bend: Vector2i
	if apart.x != 0:
		bend = Vector2i(from.x / PLOT * PLOT + (PLOT - 1 if apart.x > 0 else 0), from.y)
	else:
		bend = Vector2i(from.x, from.y / PLOT * PLOT + (PLOT - 1 if apart.y > 0 else 0))
	var corner := Vector2i(bend.x, to.y) if apart.x != 0 else Vector2i(to.x, bend.y)
	for leg: Array in [[from, bend], [bend, corner], [corner, to]]:
		var a: Vector2i = leg[0]
		var b: Vector2i = leg[1]
		_dig(Rect2i(a.min(b), (a - b).abs() + Vector2i.ONE))
	if has_spiders and random.randf() < WEB_CHANCE and not chambers[link.x].has_point(bend) and bend == corner:
		var at := place_of(bend)
		webs.append(Vector3(at.x, 1.0 if apart.x != 0 else 0.0, at.z))


func _furnish(random: RandomNumberGenerator, has_spiders: bool) -> void:
	for i in chambers.size():
		var area := chambers[i]
		var corners: Array[Vector3] = []
		for side: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var cell := area.position + side * (area.size - Vector2i.ONE)
			var way := Vector3(side.x * 2 - 1, 0, side.y * 2 - 1)
			corners.append(place_of(cell) + way * CORNER)
		var first := random.randi() % 4
		fires.append(corners[first])
		if i >= last:
			chests[i] = corners[(first + 3) % 4] if i != last else corners[3 - first]
		if i == last:
			for corner in corners:
				pillars.append(middle_of(i) + (corner - middle_of(i)).sign() * CELL * 0.95)
		elif has_spiders and i > 0 and random.randf() < 0.55:
			for n in 2:
				var egg := area_of(area).grow(-1.0)
				eggs.append(Vector3(random.randf_range(egg.position.x, egg.end.x), i, random.randf_range(egg.position.y, egg.end.y)))
