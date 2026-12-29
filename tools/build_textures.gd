extends SceneTree
## Paints the ground: one picture with a square for each kind, from top to bottom in the order of
## [constant LAYERS], which terrain.gdshader has too. Run with
##   godot --headless --path . -s res://tools/build_textures.gd
## and let Godot import it again.
##
## The colours are multiplied with those of the ground, and average out to a middle grey, so that the ground
## keeps its colour. Alpha is how far something sticks out, which decides what shows first where two kinds meet.

const SIDE := 256
const LAYERS: PackedStringArray = ["grass", "dirt", "rock", "snow", "sand", "paving"]
const FILE := "res://art/textures/ground.png"

var _random := RandomNumberGenerator.new()
var _colors: PackedVector3Array
var _heights: PackedFloat32Array


func _initialize() -> void:
	var sheet := Image.create_empty(SIDE, SIDE * LAYERS.size(), false, Image.FORMAT_RGBA8)
	for i in LAYERS.size():
		_random.seed = 40 + i
		_colors = PackedVector3Array()
		_colors.resize(SIDE * SIDE)
		_colors.fill(Vector3.ONE)
		_heights = PackedFloat32Array()
		_heights.resize(SIDE * SIDE)
		call("_" + LAYERS[i])
		_write(sheet, i)
	sheet.save_png(FILE)
	quit()


func _grass() -> void:
	var broad := _cloud(4, 3)
	var fine := _cloud(32, 2)
	for i in _colors.size():
		_colors[i] *= 0.62 + 0.25 * broad[i] + 0.12 * fine[i]
		_heights[i] = 0.25 * fine[i]
	# Blades, later ones over earlier ones, dark at the root and light at the tip.
	for n in 5200:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var lean := Vector2(_random.randf_range(-0.75, 0.75), -1.0).normalized()
		var length := _random.randf_range(7.0, 17.0)
		var hue := Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.22, 1.08, 0.7) if n % 5 == 0 else Vector3(0.86, 1.04, 0.82), _random.randf())
		var shade := _random.randf_range(0.82, 1.12)
		for step in int(length):
			var t := step / length
			var point := at + lean * step + Vector2(lean.x * t * t * 5.0, 0)
			_dab(point, hue * shade * lerpf(0.55, 1.22, t), 0.3 + 0.7 * t, 1.0 - 0.45 * t)


func _dirt() -> void:
	var broad := _cloud(5, 4)
	var fine := _cloud(48, 2)
	for i in _colors.size():
		_colors[i] *= 0.7 + 0.35 * broad[i] + 0.22 * fine[i]
		_heights[i] = 0.35 * broad[i]
	for n in 170:
		_pebble(Vector2(_random.randf(), _random.randf()) * SIDE, _random.randf_range(1.8, 6.5) * _random.randf_range(0.6, 1.0),
				_random.randf_range(0.95, 1.3))


func _rock() -> void:
	var points := PackedVector2Array()
	var shades := PackedFloat32Array()
	for y in 6:
		for x in 5:
			points.append((Vector2(x, y) + Vector2(_random.randf(), _random.randf()) * 0.95) / Vector2(5, 6) * SIDE)
			shades.append(_random.randf_range(0.8, 1.14))
	var warp := _cloud(8, 3)
	var fine := _cloud(32, 3)
	for y in SIDE:
		for x in SIDE:
			var i := y * SIDE + x
			var at := Vector2(x, y) + Vector2(warp[i] - 0.5, warp[(i + 7919) % warp.size()] - 0.5) * 34.0
			var first := INF
			var second := INF
			var nearest := 0
			for p in points.size():
				var offset := _around(at - points[p])
				# Slabs lie flat, so they are wider than high.
				var distance := (offset * Vector2(0.72, 1.25)).length()
				if distance < first:
					second = first
					first = distance
					nearest = p
				elif distance < second:
					second = distance
			var edge := second - first
			var crack := smoothstep(0.0, 3.2, edge)
			var lit := smoothstep(9.0, 3.0, edge) * (0.16 if _around(at - points[nearest]).y < 0.0 else -0.13)
			_colors[i] *= (shades[nearest] + lit + (fine[i] - 0.5) * 0.42) * lerpf(0.48, 1.0, crack)
			_heights[i] = crack * (0.55 + 0.45 * fine[i])


func _snow() -> void:
	var broad := _cloud(4, 2)
	var ripples := _cloud(12, 3)
	for y in SIDE:
		for x in SIDE:
			var i := y * SIDE + x
			# The side of each drift that faces the light.
			var slope := ripples[i] - ripples[posmod(y + 3, SIDE) * SIDE + posmod(x + 3, SIDE)]
			_colors[i] = Vector3(0.96, 0.99, 1.05) * (0.95 + 0.08 * broad[i] + slope * 0.55)
			_heights[i] = 0.4 + 0.5 * ripples[i]
	for n in 160:
		_dab(Vector2(_random.randf(), _random.randf()) * SIDE, Vector3.ONE * 1.25, 0.8, 0.8)


func _sand() -> void:
	var warp := _cloud(4, 3)
	var fine := _cloud(64, 2)
	for y in SIDE:
		for x in SIDE:
			var i := y * SIDE + x
			var wave := sin((y * 14.0 / SIDE + warp[i] * 1.6) * TAU)
			_colors[i] *= 0.92 + 0.07 * wave + 0.2 * (fine[i] - 0.5)
			_heights[i] = 0.5 + 0.3 * wave
	for n in 40:
		_pebble(Vector2(_random.randf(), _random.randf()) * SIDE, _random.randf_range(1.2, 3.0), 1.1)


## Stones of uneven width in even rows.
func _paving() -> void:
	const ROWS := 6
	var fine := _cloud(32, 3)
	var warp := _cloud(10, 2)
	var tall := float(SIDE) / ROWS
	for row in ROWS:
		var edges := PackedFloat32Array()
		var x := 0.0
		while x < SIDE - 30.0:
			edges.append(x)
			x += _random.randf_range(34.0, 62.0)
		var shift := _random.randf() * SIDE
		var shades := PackedFloat32Array()
		for each in edges:
			shades.append(_random.randf_range(0.78, 1.16))
		for py in range(int(row * tall), int((row + 1) * tall)):
			for px in SIDE:
				var i := py * SIDE + px
				var along := fposmod(px + shift + (warp[i] - 0.5) * 7.0, SIDE)
				var stone := edges.size() - 1
				while edges[stone] > along:
					stone -= 1
				var end := edges[stone + 1] if stone + 1 < edges.size() else float(SIDE)
				var down := py - row * tall + (warp[(i + 4001) % warp.size()] - 0.5) * 5.0
				var half := Vector2(end - edges[stone], tall) / 2.0
				var from_middle := Vector2(along - edges[stone], down) - half
				# Distance to the edge of a box with round corners.
				var outside := (from_middle.abs() - half + Vector2.ONE * 11.0).max(Vector2.ZERO).length() - 8.0
				var inside := smoothstep(1.2, -1.6, outside)
				var rim := smoothstep(-7.0, -1.0, outside) * (0.17 if from_middle.x + from_middle.y * 1.6 < 0.0 else -0.2)
				_colors[i] = Vector3(1.0, 1.0, 1.02) * lerpf(0.4 + 0.12 * fine[i], shades[stone] + rim + (fine[i] - 0.5) * 0.32, inside)
				_heights[i] = inside * (0.7 + 0.3 * fine[i])


## Paints a soft dot, a little over one pixel wide. Goes round the edges, so that the picture repeats.
func _dab(at: Vector2, color: Vector3, height: float, strength := 1.0) -> void:
	var corner := Vector2i(at.floor())
	for y in 2:
		for x in 2:
			var share := (1.0 - absf(at.x - corner.x - x)) * (1.0 - absf(at.y - corner.y - y))
			var i := posmod(corner.y + y, SIDE) * SIDE + posmod(corner.x + x, SIDE)
			var cover := minf(share * 1.7 * strength, 1.0)
			_colors[i] = _colors[i].lerp(color, cover)
			_heights[i] = lerpf(_heights[i], height, cover)


func _pebble(middle: Vector2, radius: float, shade: float) -> void:
	var flat := _random.randf_range(0.65, 0.95)
	for y in range(-int(radius) - 2, int(radius) + 4):
		for x in range(-int(radius) - 2, int(radius) + 3):
			var i := posmod(int(middle.y) + y, SIDE) * SIDE + posmod(int(middle.x) + x, SIDE)
			var out := Vector2(x, y / flat).length() / radius
			var shadow := Vector2(x - 1.0, (y - 1.6) / flat).length() / radius
			if out < 1.0:
				_colors[i] = Vector3(1.0, 1.0, 1.04) * shade * (1.0 - 0.26 * (x + y) / radius)
				_heights[i] = 0.6 + 0.4 * (1.0 - out)
			elif shadow < 1.05:
				_colors[i] *= 0.68


## Offset by the shortest way round.
static func _around(offset: Vector2) -> Vector2:
	return offset - (offset / SIDE).round() * SIDE


## Noise from 0 to 1 that repeats, with details from [param cells] across on down.
func _cloud(cells: int, octaves: int) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(SIDE * SIDE)
	var weight := 1.0
	var total := 0.0
	for octave in octaves:
		var grid := PackedFloat32Array()
		for i in cells * cells:
			grid.append(_random.randf())
		for y in SIDE:
			var gy := float(y) * cells / SIDE
			var ty := smoothstep(0.0, 1.0, gy - int(gy))
			var above := int(gy) * cells
			var below := (int(gy) + 1) % cells * cells
			for x in SIDE:
				var gx := float(x) * cells / SIDE
				var tx := smoothstep(0.0, 1.0, gx - int(gx))
				var left := int(gx)
				var right := (left + 1) % cells
				result[y * SIDE + x] += weight * lerpf(lerpf(grid[above + left], grid[above + right], tx),
						lerpf(grid[below + left], grid[below + right], tx), ty)
		total += weight
		weight *= 0.5
		cells *= 2
	for i in result.size():
		result[i] /= total
	return result


func _write(sheet: Image, layer: int) -> void:
	var mean := Vector3.ZERO
	for color in _colors:
		mean += color
	mean /= _colors.size()
	for i in _colors.size():
		var color := _colors[i] / mean * 0.5
		sheet.set_pixel(i % SIDE, layer * SIDE + i / SIDE, Color(
				clampf(color.x, 0, 1), clampf(color.y, 0, 1), clampf(color.z, 0, 1), clampf(_heights[i], 0, 1)))
