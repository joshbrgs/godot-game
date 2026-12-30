class_name HitBoxView
extends MeshInstance3D
## Draws what counts in a fight in person: the parts of everybody's body that can be hit, the way of the captain's blade,
## and where it touched. Only with "Show hit boxes" in the settings. For setting up weapons and models.

const RANGE := 14.0
const COLORS: Dictionary[HurtBoxes.Part, Color] = {
	HurtBoxes.Part.LEGS: Color("5fb0ff"), HurtBoxes.Part.BODY: Color("6fe08a"), HurtBoxes.Part.HEAD: Color("ffd24a"), HurtBoxes.Part.MOUNT: Color("c79a5b"),
}
const BLADE := Color("ff5a48")
## How long blades and hits stay visible.
const KEPT := 0.7
const STEPS := 14
const CORNERS := 12

var _game: Match
var _captain: Captain
var _lines := ImmediateMesh.new()
## [seconds left, from, to, colour]
var _traces: Array[Array] = []
var _known: Dictionary[Swing, bool] = {}


func setup(game: Match, captain: Captain) -> void:
	_game = game
	_captain = captain
	mesh = _lines
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.no_depth_test = true
	paint.disable_fog = true
	material_override = paint
	if game.is_node_ready():
		_listen()
	else:
		game.ready.connect(_listen, CONNECT_ONE_SHOT)


func _listen() -> void:
	_game.combat.contact.connect(func(_unit: Unit, at: Vector3, part: HurtBoxes.Part) -> void:
		for way: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			_traces.append([KEPT * 2.0, at - way * 0.12, at + way * 0.12, COLORS[part]]))


func _process(delta: float) -> void:
	visible = Settings.hit_boxes > 0 and _captain.unit() != null
	_lines.clear_surfaces()
	for trace in _traces.duplicate():
		trace[0] -= delta
		if trace[0] <= 0.0:
			_traces.erase(trace)
	var led := _captain.led()
	if not visible or led == null:
		_known.clear()
		return
	for swing in led.swings():
		if _known.has(swing):
			continue
		_known[swing] = true
		for i in STEPS + 1:
			var line := led.blade(swing, i / float(STEPS))
			_traces.append([KEPT, line[0], line[1], BLADE])
	_lines.surface_begin(Mesh.PRIMITIVE_LINES)
	_line(Vector3.ZERO, Vector3.ZERO, BLADE) # An empty surface is an error.
	for trace in _traces:
		_line(trace[1], trace[2], trace[3])
	for unit in _game.combat.units_near(_captain.global_position, RANGE):
		if unit == _captain.steered() or unit.owner_id == Match.LOCAL_PLAYER or not unit.visible:
			continue
		for i in unit.squad.alive:
			for box in HurtBoxes.of(unit, i):
				_capsule(box, COLORS[box.part])
	_lines.surface_end()


func _line(from: Vector3, to: Vector3, color: Color) -> void:
	_lines.surface_set_color(color)
	_lines.surface_add_vertex(from)
	_lines.surface_set_color(color)
	_lines.surface_add_vertex(to)


func _capsule(box: HurtBoxes.Box, color: Color) -> void:
	var along := box.to - box.from
	along = along.normalized() if along.length() > 0.001 else Vector3.UP
	var aside := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
	var other := along.cross(aside)
	for i in CORNERS:
		var a := TAU * i / CORNERS
		var b := TAU * (i + 1) / CORNERS
		for end: Vector3 in [box.from, box.to]:
			_line(end + (aside * cos(a) + other * sin(a)) * box.radius, end + (aside * cos(b) + other * sin(b)) * box.radius, color)
		for side: Vector3 in [aside, other]:
			# Half a circle at both ends.
			var end := box.to if i < CORNERS / 2 else box.from
			_line(end + (side * cos(a) + along * sin(a)) * box.radius, end + (side * cos(b) + along * sin(b)) * box.radius, color)
	for side: Vector3 in [aside, -aside, other, -other]:
		_line(box.from + side * box.radius, box.to + side * box.radius, color)
