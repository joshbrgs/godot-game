extends SceneTree
## Paints what the trees and plants of first person are made of: branches and leaves with nothing around them, and
## bark. One picture for each, with squares from top to bottom in the order of [constant LEAVES] and [constant BARKS],
## which tools/build_woods.gd has too. Run with
##   godot --headless --path . -s res://tools/build_foliage.gd
## and let Godot import it again.

const LEAVES: Array[String] = ["pine", "spruce", "birch", "oak", "fern", "bush"]
const BARKS: Array[String] = ["pine", "birch", "oak", "stone"]
const SIDE := 512
const BARK_SIDE := 256

var _random := RandomNumberGenerator.new()
var _sheet: Image
## Top of the square that is being painted.
var _top := 0


func _initialize() -> void:
	_sheet = Image.create_empty(SIDE, SIDE * LEAVES.size(), false, Image.FORMAT_RGBA8)
	# What shows through at the edges from afar, so not black.
	_sheet.fill(Color(0.2, 0.26, 0.13, 0.0))
	for i in LEAVES.size():
		_random.seed = 70 + i
		_top = i * SIDE
		call("_%s_branch" % LEAVES[i])
	_sheet.save_png("res://art/textures/leaves.png")
	var bark := Image.create_empty(BARK_SIDE, BARK_SIDE * BARKS.size(), false, Image.FORMAT_RGBA8)
	for i in BARKS.size():
		_random.seed = 90 + i
		var colors: Array[Color] = call("_%s_bark" % BARKS[i])
		for n in colors.size():
			bark.set_pixel(n % BARK_SIDE, i * BARK_SIDE + n / BARK_SIDE, colors[n])
	bark.save_png("res://art/textures/bark.png")
	quit()


# Branches grow from the middle of the bottom upwards. From 0 to 1 across the square ------------------------------

func _pine_branch() -> void:
	_needles(9, 0.36, 0.085, 46.0, Color("26391f"), Color("5d7440"), 150)


func _spruce_branch() -> void:
	_needles(15, 0.4, 0.038, 58.0, Color("1c3020"), Color("4a6640"), 120)


## Twigs on both sides of a stem, with needles all around them.
func _needles(pairs: int, reach: float, needle: float, angle: float, dark: Color, light: Color, per_twig: int) -> void:
	var twigs: Array[PackedVector2Array] = [PackedVector2Array([Vector2(0.5, 1.0), Vector2(0.5, 0.09)])]
	for i in pairs:
		for side: float in [-1.0, 1.0]:
			var along := (i + _random.randf_range(0.1, 0.9)) / pairs
			var from := Vector2(0.5, lerpf(0.94, 0.14, along))
			var long := reach * sqrt(sin(PI * lerpf(0.16, 0.94, along))) * _random.randf_range(0.75, 1.08)
			var way := Vector2.UP.rotated(side * deg_to_rad(angle + _random.randf_range(-9, 9)))
			twigs.append(PackedVector2Array([from, from + way * long]))
			# Smaller ones that fork off.
			for j in 3:
				var fork := from + way * long * (0.35 + 0.2 * j)
				twigs.append(PackedVector2Array([fork, fork + way.rotated((0.6 if j % 2 else -0.6)) * long * (0.4 - 0.08 * j)]))
	for twig in twigs:
		_stroke(twig[0], twig[1], 0.008, 0.003, Color("3f3022"), Color("5a452c"))
	for twig in twigs:
		var long := twig[0].distance_to(twig[1])
		for n in int(per_twig * long / 0.3):
			var t := sqrt(_random.randf())
			var from := twig[0].lerp(twig[1], t)
			var way := (twig[1] - twig[0]).normalized().rotated(_random.randf_range(-1.15, 1.15))
			var color := dark.lerp(light, _random.randf() * 0.7 + 0.3 * t)
			_stroke(from, from + way * needle * _random.randf_range(0.7, 1.1), 0.0042, 0.0018, color.darkened(0.25), color)


func _birch_branch() -> void:
	_leafy(8, 0.025, 0.7, Color("4f5d2a"), Color("8c8f45"), 1.0)


func _oak_branch() -> void:
	_leafy(9, 0.039, 0.55, Color("34481f"), Color("6d7f3b"), 1.0)


func _bush_branch() -> void:
	_leafy(9, 0.03, 0.6, Color("2f4520"), Color("66803f"), 0.9)


func _leafy(pairs: int, size: float, narrow: float, dark: Color, light: Color, reach: float) -> void:
	var tips: Array[PackedVector2Array] = []
	_stroke(Vector2(0.5, 1.0), Vector2(0.5, 0.2), 0.012, 0.004, Color("3f3022"), Color("5a452c"))
	for i in pairs:
		for side: float in [-1.0, 1.0]:
			var along := (i + _random.randf()) / pairs
			var from := Vector2(0.5, lerpf(0.9, 0.2, along))
			var way := Vector2.UP.rotated(side * _random.randf_range(0.35, 1.15))
			var to := from + way * 0.38 * reach * sin(PI * lerpf(0.2, 0.85, along)) * _random.randf_range(0.8, 1.1)
			_stroke(from, to, 0.006, 0.002, Color("3f3022"), Color("5a452c"))
			tips.append(PackedVector2Array([from, to]))
	for layer in 3:
		for twig in tips:
			for n in 11:
				var at := twig[0].lerp(twig[1], _random.randf_range(0.25, 1.08))
				var way := (twig[1] - twig[0]).normalized().rotated(_random.randf_range(-1.5, 1.5))
				var color := dark.lerp(light, (layer + _random.randf()) / 3.0)
				_leaf(at, way, size * _random.randf_range(0.8, 1.25), narrow, color)


func _fern_branch() -> void:
	_stroke(Vector2(0.5, 1.0), Vector2(0.5, 0.03), 0.009, 0.003, Color("5b5a2c"), Color("6f7a38"))
	var pairs := 21
	for i in pairs:
		var t := (i + 0.5) / pairs
		var long := 0.4 * pow(1.0 - t, 0.7) * smoothstep(0.0, 0.16, t + 0.05)
		for side: float in [-1.0, 1.0]:
			var from := Vector2(0.5, lerpf(0.88, 0.04, t))
			var way := Vector2.UP.rotated(side * deg_to_rad(72.0 - 22.0 * t))
			_stroke(from, from + way * long, 0.004, 0.002, Color("54662c"), Color("6f8a40"))
			var count := int(4 + long * 40)
			for n in count:
				var u := (n + 0.6) / count
				for edge: float in [-1.0, 1.0]:
					var color := Color("3f5a26").lerp(Color("78934a"), _random.randf() * 0.6 + 0.4 * u)
					_leaf(from + way * long * u, way.rotated(edge * 1.0), 0.02 * (1.15 - u * 0.75), 0.5, color)


# Strokes ---------------------------------------------------------------------------------------------------------

## A pointed oval from its foot, lighter along the middle.
func _leaf(foot: Vector2, way: Vector2, size: float, narrow: float, color: Color) -> void:
	var tip := foot + way * size * 2.0
	var across := way.orthogonal()
	var area := Rect2(foot, Vector2.ZERO).expand(tip).grow(size * 1.1)
	for y in range(maxi(int(area.position.y * SIDE), 0), mini(ceili(area.end.y * SIDE), SIDE)):
		for x in range(maxi(int(area.position.x * SIDE), 0), mini(ceili(area.end.x * SIDE), SIDE)):
			var off := (Vector2(x, y) + Vector2.ONE * 0.5) / SIDE - foot
			var along := off.dot(way) / (size * 2.0)
			if along <= 0.0 or along >= 1.0:
				continue
			var half := size * narrow * pow(sin(PI * pow(along, 0.8)), 0.8)
			var beside := absf(off.dot(across))
			var cover := clampf((half - beside) * SIDE + 0.5, 0.0, 1.0)
			if cover > 0.0:
				var shade := lerpf(1.22, 0.82, beside / maxf(half, 0.0001)) * (0.9 if off.dot(across) > 0.0 else 1.08)
				_blend(x, y, Color(color.r * shade, color.g * shade, color.b * shade), cover)


func _stroke(from: Vector2, to: Vector2, wide_from: float, wide_to: float, color_from: Color, color_to: Color) -> void:
	var area := Rect2(from, Vector2.ZERO).expand(to).grow(maxf(wide_from, wide_to) + 0.002)
	var way := to - from
	var long := maxf(way.length_squared(), 0.000001)
	for y in range(maxi(int(area.position.y * SIDE), 0), mini(ceili(area.end.y * SIDE), SIDE)):
		for x in range(maxi(int(area.position.x * SIDE), 0), mini(ceili(area.end.x * SIDE), SIDE)):
			var at := (Vector2(x, y) + Vector2.ONE * 0.5) / SIDE
			var t := clampf((at - from).dot(way) / long, 0.0, 1.0)
			var cover := clampf((lerpf(wide_from, wide_to, t) - at.distance_to(from + way * t)) * SIDE + 0.5, 0.0, 1.0)
			if cover > 0.0:
				_blend(x, y, color_from.lerp(color_to, t), cover)


func _blend(x: int, y: int, color: Color, cover: float) -> void:
	var below := _sheet.get_pixel(x, _top + y)
	var mixed := below.lerp(color, cover if below.a > 0.0 else 1.0)
	mixed.a = maxf(below.a, cover)
	_sheet.set_pixel(x, _top + y, mixed)


# Bark. Alpha is how far it sticks out ----------------------------------------------------------------------------

## Long plates with deep cracks between them.
func _pine_bark() -> Array[Color]:
	return _plates(7, 5, 0.3, Color("4a3628"), Color("a07a5c"), 0.22)


func _oak_bark() -> Array[Color]:
	return _plates(11, 4, 0.16, Color("352d25"), Color("857665"), 0.4)


func _plates(across: int, down: int, stretch: float, dark: Color, light: Color, moss: float) -> Array[Color]:
	var points := PackedVector2Array()
	var shades := PackedFloat32Array()
	for y in down:
		for x in across:
			points.append((Vector2(x, y) + Vector2(_random.randf(), _random.randf()) * 0.9) / Vector2(across, down) * BARK_SIDE)
			shades.append(_random.randf_range(0.7, 1.0))
	var warp := _noise(0.03, 4)
	var fine := _noise(0.09, 4)
	var result: Array[Color] = []
	for y in BARK_SIDE:
		for x in BARK_SIDE:
			var i := y * BARK_SIDE + x
			var at := Vector2(x + (warp[i] - 0.5) * 46.0, y + (fine[i] - 0.5) * 30.0)
			var first := INF
			var second := INF
			var nearest := 0
			for p in points.size():
				var off := (at - points[p] + Vector2.ONE * BARK_SIDE * 1.5).posmod(BARK_SIDE) - Vector2.ONE * BARK_SIDE * 0.5
				off.y *= stretch
				var distance := off.length()
				if distance < first:
					second = first
					first = distance
					nearest = p
				elif distance < second:
					second = distance
			var height := smoothstep(0.0, 9.0, second - first) * (0.62 + 0.38 * fine[i])
			var color := dark.darkened(0.45).lerp(light, height * shades[nearest] * (0.55 + 0.7 * fine[i]))
			color = color.lerp(Color("59643a"), smoothstep(0.52, 0.75, warp[i]) * moss)
			result.append(Color(color.r, color.g, color.b, height))
	return result


## White, with dark bands across and scars.
func _birch_bark() -> Array[Color]:
	var broad := _noise(0.02, 3)
	var fine := _noise(0.08, 4)
	var result: Array[Color] = []
	for i in BARK_SIDE * BARK_SIDE:
		var color := Color("c9c4b6").lerp(Color("9a9284"), smoothstep(0.3, 0.8, broad[i])) * (0.86 + 0.28 * fine[i])
		result.append(Color(color.r, color.g, color.b, 0.7))
	for n in 90:
		var from := Vector2i(_random.randi() % BARK_SIDE, _random.randi() % BARK_SIDE)
		var long := _random.randi_range(8, 46)
		var thick := _random.randi_range(1, 3) + (4 if n % 11 == 0 else 0)
		for x in long:
			var half := thick * sin(PI * x / long)
			for y in range(-int(half), int(half) + 1):
				var i := posmod(from.y + y, BARK_SIDE) * BARK_SIDE + posmod(from.x + x, BARK_SIDE)
				result[i] = result[i].lerp(Color(0.14, 0.12, 0.11, 0.2), 0.8)
	return result


func _stone_bark() -> Array[Color]:
	var broad := _noise(0.016, 5)
	var fine := _noise(0.12, 4)
	var result: Array[Color] = []
	for i in BARK_SIDE * BARK_SIDE:
		# Cracks run where the broad noise crosses its middle.
		var crack := smoothstep(0.0, 0.03, absf(broad[i] - 0.5))
		var color := Color("5b5d5a").lerp(Color("9a9a92"), broad[i]) * (0.7 + 0.55 * fine[i]) * lerpf(0.55, 1.0, crack)
		result.append(Color(color.r, color.g, color.b, crack * (0.5 + 0.5 * fine[i])))
	return result


func _noise(frequency: float, octaves: int) -> PackedFloat32Array:
	var noise := FastNoiseLite.new()
	noise.seed = _random.randi() % 1000
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var image := noise.get_seamless_image(BARK_SIDE, BARK_SIDE, false, false, 0.25)
	var result := PackedFloat32Array()
	for y in BARK_SIDE:
		for x in BARK_SIDE:
			result.append(image.get_pixel(x, y).r)
	return result
