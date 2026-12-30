extends SceneTree
## Paints the ground and what buildings are made of: one picture for each, with squares from top to bottom in the
## order of [constant SHEETS], which terrain.gdshader and model.gdshader have too. Run with
##   godot --headless --path . -s res://tools/build_textures.gd
## and let Godot import it again. With a size, for example
##   godot --headless --path . -s res://tools/build_textures.gd -- 1024
## it paints the same pictures that much finer, as ground_hd.png and surfaces_hd.png, which [Settings] shows up close
## instead. Everything drawn is measured in pixels of a 256 picture and scaled by [member K], so that the two match.
##
## The colours are multiplied with those of the ground or the model, and average out to a middle grey, so that
## it keeps its colour. Alpha is how far something sticks out, which decides what shows first where two kinds meet.

## The size that everything is measured in.
const BASE := 256
const ROWS_OF_THATCH := 4

var SIDE := BASE
## How many pixels here for each pixel of a BASE picture.
var K := 1.0
## Finer noise for finer pictures, drawn from its own dice so that everything else falls where it does in BASE.
var _fine_random := RandomNumberGenerator.new()
const SHEETS: Dictionary[String, Array] = {
	"ground": ["grass", "dirt", "rock", "snow", "sand", "paving", "litter"],
	"surfaces": ["wood", "stone", "thatch", "shingles", "plaster", "canvas", "iron", "leather", "rope", "cloth", "mail", "fur", "steel"],
}

var _random := RandomNumberGenerator.new()
var _colors: PackedVector3Array
var _heights: PackedFloat32Array


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	SIDE = int(args[0]) if args else BASE
	K = float(SIDE) / BASE
	for file in SHEETS:
		var layers: Array = SHEETS[file]
		var sheet := Image.create_empty(SIDE, SIDE * layers.size(), false, Image.FORMAT_RGBA8)
		for i in layers.size():
			_random.seed = 40 + i
			_fine_random.seed = 900 + i
			_colors = PackedVector3Array()
			_colors.resize(SIDE * SIDE)
			_colors.fill(Vector3.ONE)
			_heights = PackedFloat32Array()
			_heights.resize(SIDE * SIDE)
			call("_%s" % layers[i])
			_write(sheet, i)
		sheet.save_png("res://art/textures/%s%s.png" % [file, "" if SIDE == BASE else "_hd"])
	if SIDE == BASE:
		_clouds()
	quit()


## For the sky in first person: how thick they are, without a seam.
func _clouds() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 21
	noise.frequency = 0.008
	noise.fractal_octaves = 6
	noise.get_seamless_image(512, 512, false, false, 0.25).save_png("res://art/textures/clouds.png")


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
			var point := at + lean * step * K + Vector2(lean.x * t * t * 5.0, 0) * K
			_dab(point, hue * shade * lerpf(0.55, 1.22, t), 0.3 + 0.7 * t, 1.0 - 0.45 * t)


func _dirt() -> void:
	var broad := _cloud(5, 4)
	var fine := _cloud(48, 2)
	for i in _colors.size():
		_colors[i] *= 0.7 + 0.35 * broad[i] + 0.22 * fine[i]
		_heights[i] = 0.35 * broad[i]
	for n in 170:
		_pebble(Vector2(_random.randf(), _random.randf()) * SIDE, _random.randf_range(1.8, 6.5) * _random.randf_range(0.6, 1.0) * K,
				_random.randf_range(0.95, 1.3))


## Bare rock, in ledges that lie on each other, broken by cracks.
func _rock() -> void:
	var bend := _cloud(3, 4)
	var rough := _cloud(10, 5)
	var fine := _cloud(48, 2)
	var breaks := _cloud(6, 4)
	for y in SIDE:
		for x in SIDE:
			var i := y * SIDE + x
			# Whole ledges from top to bottom, so without a seam. Each juts out and falls back again.
			var ledge := (float(y) / SIDE * 7.0) + (bend[i] - 0.5) * 5.0
			var part := ledge - floorf(ledge)
			var jut := smoothstep(0.0, 0.16, part) * (1.0 - 0.55 * smoothstep(0.35, 1.0, part))
			var crack := smoothstep(0.0, 0.035, absf(breaks[i] - 0.5))
			var height := (0.35 + 0.65 * jut) * (0.55 + 0.75 * (rough[i] - 0.2)) * lerpf(0.45, 1.0, crack)
			_heights[i] = clampf(height, 0.0, 1.0)
			_colors[i] *= lerpf(0.5, 1.2, height) * (0.75 + 0.5 * fine[i]) * lerpf(0.72, 1.0, crack)
			# Lichen here and there.
			_colors[i] *= Vector3.ONE.lerp(Vector3(1.05, 1.05, 0.86), smoothstep(0.5, 0.7, rough[(i + 9001) % rough.size()]))


## What lies under trees: fallen needles, twigs, dead leaves and a bit of moss.
func _litter() -> void:
	var broad := _cloud(4, 4)
	var fine := _cloud(40, 2)
	for i in _colors.size():
		_colors[i] *= (0.45 + 0.4 * broad[i] + 0.2 * fine[i])
		_colors[i] *= Vector3.ONE.lerp(Vector3(0.75, 1.15, 0.7), smoothstep(0.55, 0.75, broad[i]))
		_heights[i] = 0.3 * broad[i]
	for n in 6500:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var way := Vector2.RIGHT.rotated(_random.randf() * TAU)
		var hue := Vector3(1.15, 0.92, 0.66).lerp(Vector3(0.8, 0.72, 0.62), _random.randf()) * _random.randf_range(0.6, 1.35)
		var twig := n % 130 == 0
		for step in (34 if twig else _random.randi_range(5, 10)):
			_dab(at + way * step * K, hue * (0.7 if twig else 1.0), 0.9 if twig else 0.55, 0.85)
	for n in 130:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var hue := Vector3(1.5, 1.05, 0.5).lerp(Vector3(1.1, 0.8, 0.5), _random.randf()) * _random.randf_range(0.8, 1.2)
		var way := Vector2.RIGHT.rotated(_random.randf() * TAU)
		for step in 7:
			var half := int(2.4 * sin(PI * (step + 0.5) / 7.0))
			for side in range(-half, half + 1):
				_dab(at + way * step * K + way.orthogonal() * side * K, hue * (1.1 if side == 0 else 0.92), 0.8, 0.9)


func _snow() -> void:
	var broad := _cloud(4, 2)
	var ripples := _cloud(12, 3)
	for y in SIDE:
		for x in SIDE:
			var i := y * SIDE + x
			# The side of each drift that faces the light.
			var slope := ripples[i] - ripples[posmod(y + int(3 * K), SIDE) * SIDE + posmod(x + int(3 * K), SIDE)]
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
		_pebble(Vector2(_random.randf(), _random.randf()) * SIDE, _random.randf_range(1.2, 3.0) * K, 1.1)


## Stones of uneven width in even rows.
func _paving() -> void:
	const ROWS := 6
	var fine := _cloud(32, 3)
	var warp := _cloud(10, 2)
	var tall := float(SIDE) / ROWS
	for row in ROWS:
		var edges := PackedFloat32Array()
		var x := 0.0
		while x < SIDE - 30.0 * K:
			edges.append(x)
			x += _random.randf_range(34.0, 62.0) * K
		var shift := _random.randf() * SIDE
		var shades := PackedFloat32Array()
		for each in edges:
			shades.append(_random.randf_range(0.78, 1.16))
		for py in range(int(row * tall), int((row + 1) * tall)):
			for px in SIDE:
				var i := py * SIDE + px
				var along := fposmod(px + shift + (warp[i] - 0.5) * 7.0 * K, SIDE)
				var stone := edges.size() - 1
				while edges[stone] > along:
					stone -= 1
				var end := edges[stone + 1] if stone + 1 < edges.size() else float(SIDE)
				var down := py - row * tall + (warp[(i + 4001) % warp.size()] - 0.5) * 5.0 * K
				var half := Vector2(end - edges[stone], tall) / 2.0
				var from_middle := Vector2(along - edges[stone], down) - half
				# Distance to the edge of a box with round corners.
				var outside := ((from_middle.abs() - half + Vector2.ONE * 11.0 * K).max(Vector2.ZERO).length() - 8.0 * K) / K
				var inside := smoothstep(1.2, -1.6, outside)
				var rim := smoothstep(-7.0, -1.0, outside) * (0.17 if from_middle.x + from_middle.y * 1.6 < 0.0 else -0.2)
				_colors[i] = Vector3(1.0, 1.0, 1.02) * lerpf(0.4 + 0.12 * fine[i], shades[stone] + rim + (fine[i] - 0.5) * 0.32, inside)
				_heights[i] = inside * (0.7 + 0.3 * fine[i])


## Boards from left to right, with the grain along them.
## Planks: the grain bends round knots and opens into pores, the weather has split some of it along the grain, and
## boards butt end to end with a pair of nails either side of the joint. Measured in pixels of BASE.
func _wood() -> void:
	const BOARDS := 8
	var broad := _cloud(4, 2)
	var rings := _cloud(8, 2)
	var fine := _cloud(64, 1)
	var tall := SIDE / BOARDS
	for board in BOARDS:
		var shade := _random.randf_range(0.82, 1.14)
		var shift := int(_random.randi() % BASE * K)
		var end := int(_random.randi() % BASE * K)
		var knots: Array[Vector2] = []
		for k in _random.randi_range(0, 2):
			knots.append(Vector2(_random.randf() * SIDE, tall * _random.randf_range(0.3, 0.7)))
		var ring_scale := _random.randf_range(0.7, 1.2)
		for down in tall:
			for x in SIDE:
				var i := (board * tall + down) * SIDE + x
				var line := down / K + broad[(i + shift) % broad.size()] * 14.0
				var near_knot := 1000.0
				for knot in knots:
					var from := Vector2(_around(Vector2(x - knot.x, 0)).x * 0.3, down - knot.y).length() / K
					near_knot = minf(near_knot, from)
					# The grain swerves round the knot.
					line += signf(down - knot.y) * 4.5 * exp(-from * 0.22)
				var ring := 0.5 + 0.5 * sin(line * 1.7 * ring_scale + rings[i] * 6.0)
				var late := smoothstep(0.55, 0.95, ring)
				var pore := fine[((board * tall + down) * SIDE + (int(x / (6 * K)) + shift) % SIDE)]
				var color := shade * (0.86 - 0.2 * late + 0.22 * (pore - 0.5))
				# Knots: dark, with a darker rim.
				color *= lerpf(0.45, 1.0, smoothstep(1.5, 4.5, near_knot)) * lerpf(0.85, 1.0, smoothstep(4.5, 6.5, near_knot))
				var edge := minf(minf(down, tall - 1 - down), absf(_around(Vector2(x - end, 0)).x)) / K
				_colors[i] = Vector3(1.0, 0.985, 0.95) * color * lerpf(0.42, 1.0, smoothstep(-0.5, 2.0, edge))
				# Each board stands out from the gaps, rounded off at its edges, with the late wood a little sunk.
				_heights[i] = smoothstep(-0.5, 3.0, edge) * (0.74 + 0.08 * (1.0 - late) + 0.08 * pore) * lerpf(0.82, 1.0, smoothstep(1.5, 4.5, near_knot))
		# Checks: thin splits along the grain.
		for n in _random.randi_range(1, 4):
			var y := board * tall + _random.randf_range(3.0, tall / K - 4.0) * K
			var x0 := _random.randf() * SIDE
			var length := _random.randf_range(15.0, 85.0) * K
			for step in int(length):
				_thin_dab(Vector2(x0 + step, y + sin(step / K * 0.1) * 0.8 * K), Vector3.ONE * 0.35 * shade, 0.2, 0.6 * sin(PI * step / length))
		# Nails either side of the butt joint.
		for side in [-2.5, 2.5]:
			for third in [0.3, 0.7]:
				var head := Vector2(end + side * K, board * tall + tall * third)
				_dab(head, Vector3(0.32, 0.31, 0.3), 0.9, 1.0)
				_dab(head + Vector2(0.6, 0.8) * K, Vector3(0.55, 0.36, 0.22), 0.7, 0.4)

func _stone() -> void:
	_paving()


## Bundles of straw in overlapping rows.
func _thatch() -> void:
	const ROWS := ROWS_OF_THATCH
	const STRAWS := 1500
	var warp := _cloud(8, 2)
	var age := _cloud(6, 2)
	for i in _colors.size():
		_colors[i] *= 0.5
	var tall := float(SIDE) / ROWS
	# From the bottom up, as thatchers do it, and then the ends of the last row once more, over the first. A finer
	# picture has finer straws, and more of them from its own dice, between those that both have.
	for turn in ROWS + 1:
		var row := ROWS - 1 - turn % ROWS
		for n in STRAWS:
			_straw(_random, turn, row, tall, warp, age)
		for n in int(STRAWS * (K - 1.0) * 1.5):
			_straw(_fine_random, turn, row, tall, warp, age)


## One straw: lit along one side, with a node in it, now and then old and grey, and its cut end at the foot.
func _straw(dice: RandomNumberGenerator, turn: int, row: int, tall: float, warp: PackedFloat32Array, age: PackedFloat32Array) -> void:
	var x := dice.randf() * SIDE
	var length := tall * dice.randf_range(0.9, 1.35)
	var foot := (row + 1) * tall + ((warp[int(x) + SIDE * int(row * 9 * K)] - 0.5) * 22.0 + dice.randf_range(-5.0, 3.0)) * K
	var lean := dice.randf_range(-0.1, 0.1)
	var coin := dice.randf()
	var old := age[posmod(int(foot), SIDE) * SIDE + int(x)] > 0.62 and coin < 0.5
	var shade := dice.randf_range(0.8, 1.2) * (0.72 if old else 1.0)
	var hue := Vector3(0.9, 0.9, 0.86) if old else Vector3(1.0, 0.97, 0.86).lerp(Vector3(1.05, 1.0, 0.95), dice.randf())
	var node := dice.randf_range(0.3, 0.7) * length
	var cut := dice.randf() < 0.35
	var steps := int(length if turn < ROWS_OF_THATCH else length * 0.4)
	for step in steps:
		var t := step / length
		var at := Vector2(x + lean * step, foot - step)
		# Darker up where the row above lies on it, and lower: the ends stick out over the row below.
		var tone := hue * shade * lerpf(1.2, 0.55, t) * (0.8 if absf(step - node) < K else 1.0)
		_thin_dab(at, tone * 1.12, lerpf(1.0, 0.35, t), 0.85)
		_thin_dab(at + Vector2(0.9, 0.0), tone * 0.8, lerpf(0.9, 0.3, t), 0.7)
	if turn < ROWS_OF_THATCH and cut:
		_dab(Vector2(x, foot + 0.5 * K), hue * shade * 1.3, 1.0, 0.8)

## Wooden or slate shingles, each row lapping over the one below.
func _shingles() -> void:
	const ROWS := 8
	const ACROSS := 8
	var fine := _cloud(32, 3)
	var tall := SIDE / ROWS
	var wide := SIDE / ACROSS
	for row in ROWS:
		for n in ACROSS:
			var shade := _random.randf_range(0.78, 1.18)
			var hue := Vector3(1, 1, 1).lerp(Vector3(1.08, 1.0, 0.9), _random.randf())
			var hang := int(_random.randi_range(-2, 2) * K)
			for down in tall:
				for along in wide:
					var x := posmod(n * wide + along + (wide / 2 if row % 2 else 0), SIDE)
					var i := (row * tall + down) * SIDE + x
					var gap := minf(along, wide - 1 - along) / K
					var light := lerpf(0.72, 1.12, down / float(tall)) * lerpf(0.5, 1.0, smoothstep(-0.5, 1.5, gap))
					# Thicker towards the end that hangs over the row below, lower in the gaps between them.
					var height := lerpf(0.3, 0.92, down / float(tall)) * smoothstep(-0.5, 2.0, gap) * (0.9 + 0.1 * fine[i])
					if down > tall - 4 * K + hang:
						light = 0.42
						height = 0.08
					_colors[i] = hue * shade * light * (0.86 + 0.28 * fine[i])
					_heights[i] = height


func _plaster() -> void:
	var broad := _cloud(3, 4)
	var fine := _cloud(48, 2)
	for i in _colors.size():
		_colors[i] = Vector3(1.0, 0.99, 0.96).lerp(Vector3.ONE, broad[i]) * (0.8 + 0.3 * broad[i] + 0.12 * fine[i])
		# Smoothed on by hand: gentle swells, and the grain of the sand in it.
		_heights[i] = 0.62 + 0.3 * (broad[i] - 0.5) + 0.2 * (fine[i] - 0.5)
	# Cracks, which go in.
	for n in 7:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var angle := _random.randf() * TAU
		for step in _random.randi_range(18, 50):
			angle += _random.randf_range(-0.5, 0.5)
			at += Vector2.from_angle(angle) * K
			_dab(at, Vector3.ONE * 0.7, 0.2, 0.6)


## Coarse linen: threads both ways, a seam where two lengths are sewn together, folds and old rain.
func _canvas() -> void:
	var seam := SIDE / 2
	var broad := _cloud(3, 3)
	var fine := _cloud(64, 2)
	var folds := _cloud(5, 2)
	for i in _colors.size():
		var x := i % SIDE
		var y := i / SIDE
		var bx := int(x / K)
		var by := int(y / K)
		var weave := 1.0 + 0.07 * (sin(bx * PI) + cos(bx * PI / 2.0) * cos(by * PI / 2.0)) + 0.16 * (fine[i] - 0.5)
		var fold := folds[int((by / 5) * K) * SIDE + x]
		var light := weave * (0.76 + 0.3 * broad[i] + 0.3 * fold)
		var off := int(absi(posmod(x + seam / 2, seam) - seam / 2) / K)
		if off < 6:
			light *= 1.1 if off > 1 else 0.68
			if off in [3, 4] and by % 8 < 4:
				light *= 0.7 # Stitches.
		var stain := smoothstep(0.58, 0.75, broad[posmod(i * 7 + 91, SIDE * SIDE)] * 0.2 + broad[i] * 0.8)
		_colors[i] = Vector3.ONE.lerp(Vector3(0.93, 0.86, 0.74), stain) * light
		# The weave, the folds, and the seam where two lengths lie on top of each other.
		var height := 0.5 + 2.0 * (weave - 1.0) + 0.35 * (fold - 0.5)
		if off < 6:
			height += 0.25 if off > 1 else -0.2
		_heights[i] = height


## Wrought iron, hammered into shape: shallow dents, scratches across it, and rust where it was left out in the rain.
func _iron() -> void:
	var broad := _cloud(3, 3)
	var fine := _cloud(48, 2)
	for i in _colors.size():
		_heights[i] = 0.8
		_colors[i] = Vector3.ONE * (0.9 + 0.14 * broad[i] + 0.08 * (fine[i] - 0.5))
	# Hammer blows, one over the other.
	for n in 220:
		var middle := Vector2(_random.randf(), _random.randf()) * SIDE
		var radius := _random.randf_range(5.0, 15.0) * K
		var depth := _random.randf_range(0.08, 0.2)
		for y in range(-int(radius), int(radius) + 1):
			for x in range(-int(radius), int(radius) + 1):
				var out := Vector2(x, y).length() / radius
				if out < 1.0:
					var i := posmod(int(middle.y) + y, SIDE) * SIDE + posmod(int(middle.x) + x, SIDE)
					var dent := depth * (1.0 - out * out)
					_heights[i] = minf(_heights[i], 0.8 - dent)
					_colors[i] *= 1.0 - dent * 0.35
	for n in 25:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var angle := _random.randf() * TAU
		for step in _random.randi_range(5, 14):
			at += Vector2.from_angle(angle) * K
			_dab(at, _colors[posmod(int(at.y), SIDE) * SIDE + posmod(int(at.x), SIDE)] * 1.1, 0.8, 0.3)
	var rust := _cloud(8, 3)
	for i in _colors.size():
		var rusty := smoothstep(0.68, 0.84, rust[i] * 0.7 + fine[i] * 0.3)
		_colors[i] = _colors[i].lerp(Vector3(1.22, 0.96, 0.8) * (0.75 + 0.4 * fine[i]), rusty * 0.7)
		_heights[i] = lerpf(_heights[i], 0.55 + 0.4 * fine[i], rusty * 0.6)


## Tanned hide: a fine pebbly grain, creases where it bends, and wear that makes it lighter and smoother.
func _leather() -> void:
	var broad := _cloud(4, 3)
	var grain := _cloud(40, 2)
	var fine := _cloud(80, 2)
	for i in _colors.size():
		var worn := smoothstep(0.55, 0.8, broad[i])
		var bumps := lerpf(grain[i] * 0.6 + fine[i] * 0.4, 0.5, worn * 0.5)
		_heights[i] = 0.4 + 0.5 * bumps
		_colors[i] = Vector3(1.0, 0.97, 0.94) * (0.84 + 0.24 * bumps + 0.08 * worn) * (0.94 + 0.12 * broad[i])
	# Creases: soft and wide, a little darker and lower.
	for n in 9:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var angle := _random.randf() * TAU
		for step in _random.randi_range(30, 80):
			angle += _random.randf_range(-0.12, 0.12)
			at += Vector2.from_angle(angle) * K
			for side in [-1.5, 0.0, 1.5]:
				var shift: Vector2 = Vector2.from_angle(angle + PI / 2.0) * side * K
				var i := posmod(int(at.y + shift.y), SIDE) * SIDE + posmod(int(at.x + shift.x), SIDE)
				_dab(at + shift, _colors[i] * (0.88 if side == 0.0 else 0.95), _heights[i] - (0.12 if side == 0.0 else 0.05), 0.5)


## Rope laid from strands that twist around each other, each of fibres along it. It runs from left to right.
func _rope() -> void:
	const STRANDS := 6
	var fine := _cloud(64, 2)
	var broad := _cloud(4, 2)
	for i in _colors.size():
		var x := i % SIDE
		var y := i / SIDE
		# Across the strands, from 0 to 1 over each.
		var across := fposmod(float(x + y) * STRANDS / SIDE, 1.0)
		var round_off := pow(sin(across * PI), 0.6)
		var fibre := 0.5 + 0.5 * sin(float(x - y) / K * 0.9 + fine[i] * 9.0)
		_heights[i] = round_off * (0.8 + 0.2 * fibre)
		_colors[i] = Vector3(1.0, 0.98, 0.93) * lerpf(0.62, 1.0, round_off) * (0.88 + 0.14 * fibre + 0.2 * (broad[i] - 0.5))


## Woven wool or linen, finer than canvas: threads over and under each other, soft folds, and a little dirt.
func _cloth() -> void:
	var thread := int(4 * K)
	var broad := _cloud(3, 3)
	var fine := _cloud(64, 2)
	var folds := _cloud(4, 2)
	for i in _colors.size():
		var x := i % SIDE
		var y := i / SIDE
		var warp := sin(x * TAU / thread)
		var weft := sin(y * TAU / thread)
		# Which thread is on top changes from one crossing to the next.
		var weave := absf(warp) if (x / thread + y / thread) % 2 == 0 else absf(weft)
		var fold := folds[i]
		_heights[i] = 0.45 + 0.25 * weave + 0.3 * (fold - 0.5) + 0.06 * (fine[i] - 0.5)
		var dirt := smoothstep(0.6, 0.8, broad[i])
		_colors[i] = Vector3.ONE.lerp(Vector3(0.9, 0.86, 0.8), dirt) * (0.86 + 0.14 * weave + 0.12 * (fine[i] - 0.5)) * (0.82 + 0.36 * fold)


## Riveted rings, each through four others, in rows that lie over the row above; dark where the padding shows through.
func _mail() -> void:
	var RING := int(8 * K)
	var broad := _cloud(3, 3)
	var fine := _cloud(32, 2)
	for i in _colors.size():
		_heights[i] = 0.05
		_colors[i] = Vector3.ONE * 0.22
	for row in SIDE / RING * 2:
		for column in SIDE / RING:
			var middle := Vector2((column + 0.5 * (row % 2)) * RING, row * RING * 0.5)
			var shade := 0.9 + 0.2 * _random.randf()
			for y in range(-RING, RING + 1):
				for x in range(-RING, RING + 1):
					# A little wider than tall, as they hang.
					var out := Vector2(x / 1.1, y).length() / (RING * 0.62)
					if out > 1.0 or out < 0.45:
						continue
					var i := posmod(int(middle.y) + y, SIDE) * SIDE + posmod(int(middle.x) + x, SIDE)
					var round := sin((out - 0.45) / 0.55 * PI)
					# Lit from above, so the top of each ring is bright and its lower edge is in its own shadow.
					var lit := 0.75 + 0.35 * (-y / float(RING))
					_heights[i] = 0.4 + 0.55 * round
					_colors[i] = Vector3.ONE * shade * lit * (0.75 + 0.3 * round) * (0.92 + 0.16 * broad[i] + 0.1 * (fine[i] - 0.5))


## Pelt: locks of hair hanging down, each darker at its root and lighter at its tip, over a dark undercoat.
func _fur() -> void:
	var broad := _cloud(4, 3)
	for i in _colors.size():
		_heights[i] = 0.15
		_colors[i] = Vector3.ONE * (0.5 + 0.2 * broad[i])
	for n in 2600:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var length := _random.randf_range(10.0, 26.0)
		var lean := _random.randf_range(-0.35, 0.35)
		var shade := _random.randf_range(0.8, 1.35) * (0.85 + 0.3 * broad[posmod(int(at.y), SIDE) * SIDE + posmod(int(at.x), SIDE)])
		for step in int(length):
			var t := step / length
			# Down the picture is down what wears it: locks hang from their roots.
			var point := at + Vector2(lean * step + sin(t * 3.0) * 0.8, step) * K
			_dab(point, Vector3.ONE * shade * (0.7 + 0.5 * t), 0.4 + 0.6 * (1.0 - t), 0.6)


## Armour plate: worked smooth and polished round the body, so that faint streaks run across it, with the scratches
## and nicks of use over them, pits, a few shallow dents, and a little rust where the pits are.
func _steel() -> void:
	var broad := _cloud(3, 3)
	var warm := _cloud(5, 2)
	var fine := _cloud(64, 2)
	# Streaks of polish, side to side: each row a little lighter or darker than the next, smoothed.
	var rows := PackedFloat32Array()
	for y in BASE:
		rows.append(_random.randf())
	for round_ in 2:
		var smoothed := PackedFloat32Array()
		for y in BASE:
			smoothed.append((rows[posmod(y - 1, BASE)] + rows[y] * 2.0 + rows[(y + 1) % BASE]) / 4.0)
		rows = smoothed
	for i in _colors.size():
		var y := int(i / SIDE / K)
		var tint := Vector3(0.97, 0.99, 1.03).lerp(Vector3(1.03, 1.0, 0.95), warm[i])
		_colors[i] = tint * (0.86 + 0.2 * broad[i] + 0.07 * (rows[y] - 0.5) + 0.04 * (fine[i] - 0.5))
		_heights[i] = 0.8
	# Longer marks of the polishing, side to side.
	for n in 160:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var shade := _random.randf_range(0.93, 1.08)
		for step in int(_random.randi_range(20, 110) * K):
			at.x += 1.0
			for thick in int(K):
				var i := posmod(int(at.y) + thick, SIDE) * SIDE + posmod(int(at.x), SIDE)
				_colors[i] *= shade
	# A few shallow dents.
	for n in 26:
		var middle := Vector2(_random.randf(), _random.randf()) * SIDE
		var radius := _random.randf_range(4.0, 10.0) * K
		for y in range(-int(radius), int(radius) + 1):
			for x in range(-int(radius), int(radius) + 1):
				var out := Vector2(x, y).length() / radius
				if out < 1.0:
					var i := posmod(int(middle.y) + y, SIDE) * SIDE + posmod(int(middle.x) + x, SIDE)
					var dent := 0.07 * (1.0 - out * out)
					_heights[i] = minf(_heights[i], 0.8 - dent)
					# Lit from above: dark on the upper side of the hollow, bright below.
					_colors[i] *= 1.0 + dent * 1.5 * (y / radius)
	# Scratches: thin grooves, bright where they caught the light, some long and some short.
	for n in 110:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var angle := _random.randf() * TAU
		var bright := _random.randf() < 0.6
		var length := _random.randi_range(4, 30) if n % 6 else _random.randi_range(40, 80)
		for step in length:
			angle += _random.randf_range(-0.03, 0.03)
			at += Vector2.from_angle(angle) * K
			var i := posmod(int(at.y), SIDE) * SIDE + posmod(int(at.x), SIDE)
			_dab(at, _colors[i] * (1.08 if bright else 0.9), 0.72, 0.28)
	# Pits, with rust in some.
	var rust := _cloud(10, 2)
	for n in 220:
		var at := Vector2(_random.randf(), _random.randf()) * SIDE
		var i := posmod(int(at.y), SIDE) * SIDE + posmod(int(at.x), SIDE)
		var rusty := rust[i] > 0.62
		_dab(at, Vector3(0.72, 0.5, 0.36) if rusty else _colors[i] * 0.7, 0.5, 0.6)
		if rusty:
			for k in 6:
				_dab(at + Vector2(_random.randf_range(-2.5, 2.5), _random.randf_range(-1.0, 3.5)) * K, Vector3(0.95, 0.72, 0.55), 0.6, 0.35)


## Paints a soft dot, a little over one pixel of BASE wide. Goes round the edges, so that the picture repeats.
func _dab(at: Vector2, color: Vector3, height: float, strength := 1.0) -> void:
	if K != 1.0:
		_big_dab(at, color, height, strength)
		return
	var corner := Vector2i(at.floor())
	for y in 2:
		for x in 2:
			var share := (1.0 - absf(at.x - corner.x - x)) * (1.0 - absf(at.y - corner.y - y))
			var i := posmod(corner.y + y, SIDE) * SIDE + posmod(corner.x + x, SIDE)
			var cover := minf(share * 1.7 * strength, 1.0)
			_colors[i] = _colors[i].lerp(color, cover)
			_heights[i] = lerpf(_heights[i], height, cover)


## A dot a little over one pixel wide, of this picture and not of BASE: for what is fine, like a straw or a split,
## which only a finer picture can draw finer.
func _thin_dab(at: Vector2, color: Vector3, height: float, strength := 1.0) -> void:
	var corner := Vector2i(at.floor())
	for y in 2:
		for x in 2:
			var share := (1.0 - absf(at.x - corner.x - x)) * (1.0 - absf(at.y - corner.y - y))
			var i := posmod(corner.y + y, SIDE) * SIDE + posmod(corner.x + x, SIDE)
			var cover := minf(share * 1.7 * strength, 1.0)
			_colors[i] = _colors[i].lerp(color, cover)
			_heights[i] = lerpf(_heights[i], height, cover)


## The same in a finer picture: as wide, in the pixels of BASE, with a soft edge.
func _big_dab(at: Vector2, color: Vector3, height: float, strength: float) -> void:
	var reach := int(ceilf(K))
	var middle := Vector2i(at.floor())
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var share := clampf(1.0 - Vector2(middle.x + x + 0.5 - at.x, middle.y + y + 0.5 - at.y).length() / K, 0.0, 1.0)
			if share <= 0.0:
				continue
			var i := posmod(middle.y + y, SIDE) * SIDE + posmod(middle.x + x, SIDE)
			var cover := minf(share * 1.7 * strength, 1.0)
			_colors[i] = _colors[i].lerp(color, cover)
			_heights[i] = lerpf(_heights[i], height, cover)


func _pebble(middle: Vector2, radius: float, shade: float) -> void:
	var flat := _random.randf_range(0.65, 0.95)
	var margin := int(2 * K)
	for y in range(-int(radius) - margin, int(radius) + int(4 * K)):
		for x in range(-int(radius) - margin, int(radius) + int(3 * K)):
			var i := posmod(int(middle.y) + y, SIDE) * SIDE + posmod(int(middle.x) + x, SIDE)
			var out := Vector2(x, y / flat).length() / radius
			var shadow := Vector2(x - 1.0 * K, (y - 1.6 * K) / flat).length() / radius
			if out < 1.0:
				_colors[i] = Vector3(1.0, 1.0, 1.04) * shade * (1.0 - 0.26 * (x + y) / radius)
				_heights[i] = 0.6 + 0.4 * (1.0 - out)
			elif shadow < 1.05:
				_colors[i] *= 0.68


## Offset by the shortest way round.
func _around(offset: Vector2) -> Vector2:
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
	# In a finer picture, finer noise on top, around nothing, so that it keeps the look of BASE.
	weight /= total
	for octave in int(roundf(log(K) / log(2.0))):
		var grid := PackedFloat32Array()
		for i in cells * cells:
			grid.append(_fine_random.randf() - 0.5)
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
		weight *= 0.5
		cells *= 2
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
