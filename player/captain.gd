class_name Captain
extends Node3D
## First person: the player walks around as the first soldier of a squad. Everything that matters goes through
## commands like everywhere else; this is only eyes, hands and controls. When the captain falls, the player picks
## who to be next.

## Something has to be shown while one goes through a door: what is behind it, which kind of room that is (empty for
## outside), what makes one go, and what tells whether one is there. See [LoadingScreen].
signal passing_through(title: String, kind: StringName, go: Callable, is_there: Callable)
## One trades with whoever keeps that building; see [TradeSystem].
signal trading(seller: Building)
## One talks to whoever keeps that building; see [TalkView].
signal talking(with: Building)
## The master-at-arms of those proving grounds has bouts to offer.
signal challenging(where: Building)
## One goes through a heap of spoils by hand; see [LootView].
signal searching

enum Mode { AWAY, LEADING, FALLEN }

## The inputs that open a page of the book; see [BookPage].
const BOOK: Array[StringName] = [&"army", &"skills", &"captain", &"court", &"quests", &"map"]
const LOOK_SPEED := 0.0024
const STICK_SPEED := 2.6
const STEEPEST := 1.35
## How far away a gate can be opened and barred.
const HAND_REACH := 4.0
const GUIDE_GAP := 3.2
## The light in a room where no fire reaches, and how far one sees there.
const ROOM_LIGHT := Color("8a7560")
const ROOM_BRIGHTNESS := 0.5
const ROOM_VIEW := 60.0
## How much brighter the night is for vampires and werewolves.
const NIGHT_EYES := 1.2
## In mines and temples there is little but the torch that one carries.
const DEEP_BRIGHTNESS := 0.13
const TORCH := Color("ffc896")
const TORCH_REACH := 11.0
const TORCH_BRIGHTNESS := 2.1
const TORCH_BY_DAY := 0.12
const VIEW := 74.0
## The view narrows a little as a bow comes to a full draw.
const AIMED_VIEW := 60.0
## It widens while one sprints, which takes about so much of a second.
const SPRINT_VIEW := 9.0
const SPRINT_EASE := 5.0
## A press of the button to sprint that is shorter than this, in ticks, keeps one sprinting.
const TAP := 8
## How far off a waypoint can be put down by looking, and how straight one looks at one to take it away, in radians.
const WAYPOINT_FAR := 600.0
const WAYPOINT_AIM := 0.05
## Seconds to draw back a blade and a bow all the way.
const DRAW_BLADE := 0.55
const DRAW_BOW := 0.85
## Where the string is tied to the held bow, at the back of its upper tip (the lower one is mirrored); see
## tools/build_models.gd. How far back the arrow is nocked at rest and at a full draw: at a full draw its head lies on the
## hand that holds the bow, so the arrow itself shows how far it is drawn.
const BOW_TIP := Vector3(0, 0.53, 0.145)
## The same for a crossbow: where the bolt lies on it, how it is turned, and how large it is next to an arrow. How long it
## takes to bring it up to the shoulder, and where the other hand is.
const BOLT_AT := Vector3(0, 0.26, 0.04)
const BOLT_TURN := Vector3(PI / 2, 0, 0)
const BOLT_SIZE := 0.5
const SHOULDER_CROSSBOW := 0.28
const FORE_HAND := Vector3(0, 0.26, -0.02)
const NOCK_REST := 0.145
const NOCK_DRAWN := 0.46
const NOCK_HEIGHT := 0.02
## A full draw can be held this many seconds before the arms begin to shake, and then shakes up to this much, in radians
## of aim, after so many more. Letting go or easing off steadies it again.
const STEADY := 2.2
const SHAKING := 3.0
const SHAKE_MOST := 0.035
## How the view kicks as the string is let go.
const LOOSED := Vector3(0.012, 0, 0.006)
## One can draw, or let go, this many seconds before the weapon is ready again. The blow then comes as soon as it is.
const EARLY := 0.3
## The weapon stops for so many seconds in whatever it hits, at this point of the swing.
const CAUGHT := 0.07
## The world holds still for a moment when a blow lands, at this pace: so many seconds for a blow, and for a strong one
## or a bash that throws somebody off balance.
const HIT_STOP_PACE := 0.05
const HIT_STOP := 0.04
const POWER_STOP := 0.1
## Seconds that pushing with the shield or the hilt takes to see, and how far forward it goes.
const BASH_SHOWN := 0.35
const BASH_PUNCH := Vector3(0.1, 0.03, -0.3)
## How much a blade drawn far enough for a strong blow trembles.
const STRAINING := 0.005
const CONTACT := 0.35
## A stroke with the axe or the pick takes longer, and it stays in hand for so many seconds after the last one.
const GRIP: Mesh = preload("res://art/models/hands/grip.res")
const STROKE_TIME := 0.5
const TOOL_KEPT := 1.1
const TOOL_CAUGHT := 0.09
## How far the view jolts, in radians: when hitting, for each tenth of all health that is lost, and at most. It settles again.
const JOLT_HITTING := 0.014
const JOLT_HURT := 0.03
const JOLT_MOST := 0.09
const SETTLING := 11.0
## How far one feels it when something heavy comes down.
const TREMOR := 16.0
## Height of the eyes of somebody who was thrown.
const LYING := 0.35
## For the health bars and such of one's own unit, which would hang in front of one's eyes.
const UNSEEN_LAYER := 1 << 10
## Land that isn't known yet is never darker than this from here, and lost in mist instead.
const DIMMEST := 0.62
## Mist gets thicker over this distance in metres, and hides this much at most, so that mountains still stand out.
const MIST_REACH := 260.0
const MIST := 0.62
## At night, and where the vampires live, one sees less far, and nothing at all beyond that.
const NIGHT_MIST_REACH := 85.0
const NIGHT_MIST := 0.94
const GLOOM := Color("4a4460")
const BEAMS := 0.16
## Metres to walk before trees further on are drawn in full.
const WOODS_STEP := 4.0
## The share of the sky that is covered, which comes and goes over the hours.
const LEAST_CLOUDS := 0.34
const MOST_CLOUDS := 0.5

## Where each weapon is held, and how it is turned in degrees: at rest, drawn back, at the end of a blow, and
## raised to ward one off. The grip is at the origin and the rest points up.
const POSES: Dictionary[StringName, Array] = {
	&"sword": [[Vector3(0.27, -0.27, -0.5), Vector3(-28, 0, 8)], [Vector3(0.36, -0.06, -0.42), Vector3(22, 0, -32)],
		[Vector3(-0.16, -0.3, -0.56), Vector3(-80, 30, 40)], [Vector3(0.2, -0.16, -0.46), Vector3(-8, 0, 68)]],
	&"axe": [[Vector3(0.28, -0.32, -0.52), Vector3(-24, 0, 6)], [Vector3(0.34, -0.06, -0.4), Vector3(38, 0, -20)],
		[Vector3(-0.04, -0.4, -0.6), Vector3(-92, 14, 22)], [Vector3(0.22, -0.22, -0.46), Vector3(-8, 0, 64)]],
	&"hammer": [[Vector3(0.28, -0.34, -0.52), Vector3(-24, 0, 6)], [Vector3(0.3, -0.04, -0.38), Vector3(46, 0, -12)],
		[Vector3(0.02, -0.42, -0.62), Vector3(-96, 8, 14)], [Vector3(0.24, -0.24, -0.46), Vector3(-8, 0, 62)]],
	&"spear": [[Vector3(0.26, -0.27, -0.42), Vector3(-74, 6, 0)], [Vector3(0.28, -0.2, -0.14), Vector3(-84, 5, 0)],
		[Vector3(0.12, -0.18, -0.86), Vector3(-87, 5, 0)], [Vector3(0.26, -0.3, -0.42), Vector3(-30, 0, 48)]],
	&"bow": [[Vector3(-0.2, -0.26, -0.55), Vector3(-6, 0, -30)], [Vector3(-0.15, -0.05, -0.6), Vector3(2, 21, -12)],
		[Vector3(-0.16, -0.06, -0.62), Vector3(-4, 21, -12)], [Vector3(-0.1, -0.2, -0.5), Vector3(0, 0, -70)]],
	# Aimed from the shoulder; the last is how it is held while loading.
	&"crossbow": [[Vector3(0.17, -0.25, -0.5), Vector3(-80, 8, 0)], [Vector3(0.06, -0.15, -0.42), Vector3(-90, 0, 0)],
		[Vector3(0.07, -0.13, -0.34), Vector3(-84, 0, 0)], [Vector3(0.14, -0.3, -0.52), Vector3(-148, 20, 0)]],
	&"claws": [[Vector3(0.34, -0.34, -0.5), Vector3(24, 14, 10)], [Vector3(0.42, -0.08, -0.34), Vector3(62, 6, -20)],
		[Vector3(-0.12, -0.34, -0.66), Vector3(-14, 34, 40)], [Vector3(0.16, -0.24, -0.44), Vector3(48, 40, 30)]],
	# These two rest where a blow begins, since one goes on for a while.
	&"woodaxe": [[Vector3(0.3, -0.24, -0.6), Vector3(12, -20, -14)], [Vector3(0.3, -0.24, -0.6), Vector3(12, -20, -14)],
		[Vector3(-0.02, -0.32, -0.7), Vector3(-62, 40, 58)], [Vector3(0.3, -0.24, -0.6), Vector3(12, -20, -14)]],
	&"pick": [[Vector3(0.26, -0.22, -0.6), Vector3(16, -14, -4)], [Vector3(0.26, -0.22, -0.6), Vector3(16, -14, -4)],
		[Vector3(0.12, -0.34, -0.74), Vector3(-66, 6, 10)], [Vector3(0.26, -0.22, -0.6), Vector3(16, -14, -4)]],
	&"dagger": [[Vector3(0.24, -0.25, -0.46), Vector3(-34, 0, 10)], [Vector3(0.32, -0.12, -0.34), Vector3(10, 0, -24)],
		[Vector3(-0.08, -0.24, -0.64), Vector3(-84, 22, 24)], [Vector3(0.16, -0.16, -0.42), Vector3(-10, 0, 62)]],
	&"torch": [[Vector3(0.36, -0.3, -0.62), Vector3(-10, 0, -8)], [Vector3(0.42, -0.1, -0.44), Vector3(28, 0, -26)],
		[Vector3(-0.08, -0.34, -0.66), Vector3(-70, 26, 34)], [Vector3(0.24, -0.2, -0.5), Vector3(-8, 0, 50)]],
	&"greatsword": [[Vector3(0.2, -0.25, -0.6), Vector3(-26, 0, 12)], [Vector3(0.44, -0.14, -0.56), Vector3(22, 0, -44)],
		[Vector3(-0.32, -0.26, -0.58), Vector3(-76, 34, 62)], [Vector3(0.24, -0.14, -0.52), Vector3(-6, 0, 78)]],
	&"great_axe": [[Vector3(0.21, -0.27, -0.62), Vector3(-22, 0, 12)], [Vector3(0.44, -0.15, -0.56), Vector3(26, 0, -40)],
		[Vector3(-0.28, -0.32, -0.6), Vector3(-80, 30, 56)], [Vector3(0.24, -0.18, -0.52), Vector3(-6, 0, 74)]],
	&"maul": [[Vector3(0.21, -0.27, -0.62), Vector3(-22, 0, 12)], [Vector3(0.34, -0.08, -0.54), Vector3(44, 0, -16)],
		[Vector3(0.0, -0.46, -0.66), Vector3(-98, 6, 10)], [Vector3(0.24, -0.18, -0.52), Vector3(-6, 0, 74)]],
	&"spell": [[Vector3(0.32, -0.34, -0.6), Vector3(-38, 0, -6)], [Vector3(0.25, -0.2, -0.58), Vector3(-8, 0, -4)],
		[Vector3(0.12, -0.13, -0.78), Vector3(-22, 0, 4)], [Vector3(0.32, -0.34, -0.6), Vector3(-38, 0, -6)]],
	&"staff": [[Vector3(0.27, -0.36, -0.52), Vector3(-14, 0, 4)], [Vector3(0.24, -0.24, -0.42), Vector3(12, 0, -8)],
		[Vector3(0.12, -0.28, -0.72), Vector3(-48, 4, 8)], [Vector3(0.22, -0.3, -0.46), Vector3(-6, 0, 58)]],
}
## The same for blows that don't come from where that weapon's come from by nature: drawn back, and at the end.
const STROKES: Dictionary[Swing.Side, Array] = {
	Swing.Side.RIGHT: [[Vector3(0.38, -0.08, -0.44), Vector3(22, 0, -36)], [Vector3(-0.18, -0.3, -0.58), Vector3(-80, 30, 44)]],
	Swing.Side.LEFT: [[Vector3(-0.2, -0.12, -0.5), Vector3(14, 0, 52)], [Vector3(0.4, -0.28, -0.6), Vector3(-78, -34, -48)]],
	Swing.Side.ABOVE: [[Vector3(0.17, 0.03, -0.46), Vector3(48, 0, -8)], [Vector3(0.03, -0.42, -0.66), Vector3(-96, 6, 12)]],
	Swing.Side.THRUST: [[Vector3(0.28, -0.22, -0.22), Vector3(-80, 5, 0)], [Vector3(0.1, -0.18, -0.86), Vector3(-87, 5, 0)]],
}
## Held up against a blow from there.
const WARDS: Dictionary[Swing.Side, Array] = {
	Swing.Side.RIGHT: [Vector3(0.36, -0.24, -0.56), Vector3(-4, 0, -6)],
	Swing.Side.LEFT: [Vector3(-0.24, -0.24, -0.56), Vector3(-4, 0, 10)],
	Swing.Side.ABOVE: [Vector3(0.32, 0.05, -0.6), Vector3(-6, 0, 84)],
	Swing.Side.THRUST: [Vector3(0.3, -0.3, -0.56), Vector3(-10, 0, 76)],
}
## A flick of the view chooses where a blow or a guard goes: so many radians, forgotten at this rate. Once a blow is drawn
## this far, one can look around without changing it.
const FLICK := 0.03
const FLICK_FADES := 9.0
const SETTLED := 0.6
## The light in a hand that holds a spell.
const ORB := Vector3(0.0, 0.1, -0.03)
## Where one stands at the helm: how far aft, as a share of half the hull, how high one's eyes are above what is
## underfoot there, and what that is when the hull says nothing.
const AFT := 0.7
const EYES := 1.6
const DECK := 0.3
## Where one looks from behind an engine: how far back and up.
const ENGINE_VIEW := Vector3(0, 2.7, 3.2)
## Seconds to get an engine ready.
const DRAW_ENGINE := 1.3
## The mark where a stone would come down.
const MARK_STEP := 0.05
const SHIELD := preload("res://art/models/hands/shield.res")
## Fingers hooked about a string running up through the origin, the arrow along -z and the forearm back towards +z.
const DRAW_HAND := "res://art/models/hands/draw.res"
const SHIELD_REST := Vector3(-0.42, -0.42, -0.62)
const SHIELD_RAISED := Vector3(-0.14, -0.2, -0.5)

## Over the shoulder: how far the camera is to the right of one's head, above it and behind it, and with a bow drawn; on
## a horse, and behind a boat, it is further away. In metres, for somebody of the usual height.
const SHOULDER := Vector3(0.6, -0.02, 3.1)
const SHOULDER_AIMED := Vector3(0.62, 0.1, 2.1)
const SHOULDER_RIDING := Vector3(0.5, 0.7, 4.6)
const SHOULDER_AFLOAT := Vector3(0, 3.0, 9.0)
const SHOULDER_VIEW := 64.0
const SHOULDER_VIEW_AIMED := 48.0
## Metres a second at which the camera goes back out once nothing is in its way, and the room that it needs.
const BACKING := 5.0
const ELBOWROOM := 0.22
## The length of each step on the way out, looking for walls.
const FEELING := 0.14
## Nearer than this one would only see the inside of one's own head.
const TOO_CLOSE := 0.75
## How thick trees are above their roots, from the middle.
const TRUNK := 0.45
## One aims at whatever is in the middle of the view within this many metres, and no closer than that unless it is an enemy.
const AIM_FAR := 45.0
const AIM_NEAR := 4.0
## Seconds that one stays ready after a blow, and how close enemies make one so.
const READY := 3.0
const WARY := 8.0
## From where hands are in front of one's eyes to where they are on one's body: what is added, and then how much of it.
## In metres of the body at its own size, which looks towards +z.
const AT_HAND := Vector3(0.0, 1.66, 0.02)
const AT_HAND_SIZE := Vector3(1.15, 1.35, 0.7)
## Where on the haft the other hand of a great weapon is.
const SECOND_HAND := Vector3(0, -0.2, 0)
## How a hand that casts is turned: the fingers up and the palm ahead. By whether it is the left one.
const CASTING: Dictionary[bool, Basis] = {false: Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), true: Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))}

## While set, one walks beside this unit and can only look around.
var guide: Unit
## Where one sits on the guide's wagon, on the bench up front, and how far one is from there to on one's feet.
const SEAT := Vector3(0.62, 1.66, -0.95)
const GETTING_DOWN := 1.6
var _sprints := false
var _sprint_pressed := 0
var _sprint_held := false
var _sprint_eased := 0.0
var _seated := 0.0
var _seat_at := Vector3.ZERO
var mode := Mode.AWAY
var unit_id := 0
## What one tells the army from within it.
var orders: CaptainOrders
## The squad whose captain one was last, also while looking from above. It wears a mark; see [CaptainMark].
var own_id := 0
var yaw := 0.0
var pitch := 0.0
## How far the weapon is drawn back, from 0 to 1.
var drawn := 0.0
## What is left of a bash, from 1 down to 0.
var _bashing := 0.0
## Whom one could be next, the closest first, after having fallen.
var heirs: Array[Unit] = []
var heir := 0

var _game: Match
var _controller: PlayerController
## Until the match has carried out the order to take over.
var _settling := 0
var _place := Vector3.ZERO
var _height := 1.0
var _stride := 0.0
var _swing := 1.0
## Of the bow: the two halves of the string, how far back it is pulled now, how long a full draw has been held, and how
## many arrows there were, to notice a shot.
var _string: Array[MeshInstance3D] = []
var _pull := 0.0
var _held_full := 0.0
var _shake_time := 0.0
var _arrows_before := -1
var _was_drawing := false
## The same for what is in the left hand, while that is a weapon. It is drawn on the other side of a mirror.
var _left_side := Node3D.new()
var _left := MeshInstance3D.new()
## The right hand on the bowstring, at the nock; see [method nock].
var _string_hand := MeshInstance3D.new()
var _off := &""
var _off_drawn := 0.0
var _off_waiting := -1.0
var _off_swing := 1.0
var _off_was_drawing := false
## Shows the boxes that blows are about, if wanted.
var _boxes := HitBoxView.new()
## How far the blow that waits for the weapon was drawn, or below zero for none.
var _waiting := -1.0
var _caught := 0.0
## Where one just turned, in radians: left and up count as more than zero.
var _flick := Vector2.ZERO
## Where the blow in each hand comes from, and where the weapon is held up; each as one of [enum Swing.Side].
var side := Swing.ANY
var off_side := Swing.ANY
var guard_side := Swing.Side.LEFT as int
var _orbs: Array[MeshInstance3D] = []
var _gleam := OmniLight3D.new()
var _jolt := Vector3.ZERO
var _surroundings: Environment
## The room one is in, or null outdoors.
var _room: Interior
var _torch := OmniLight3D.new()
var _passing := false
var _far := 0.0
var _weapon := &"sword"
var _worn_shield := &""
## The siege engine being used in place of one's own squad, or zero.
var _engine_id := 0
## The boat at whose helm one stands, with one's squad aboard as its crew, or zero. One is the boat then.
var _helm_id := 0
## Frames left to wait for the squad to come ashore again, after leaving the helm.
var _landing := 0
var _steed: MeshInstance3D
var _mark_on_ground: MeshInstance3D
var _vista: Vista
var _undergrowth: Undergrowth
## Where the woods were last drawn for.
var _woods_at := Vector3.INF

## The axe or the pick while one works with it, or empty, and how much longer it stays in hand.
var _tool := &""
var _tool_left := 0.0
var _tools: Dictionary[StringName, Node3D] = {}
## What the stroke that is under way will hit, and where. See [signal OutlawSystem.worked].
var _stroke := &""
var _stroke_at := Vector3.ZERO

## How far out the camera is, in metres, and how far it could go; see [method _look_from_behind].
var _boom := 0.0
## Where one's body faces, in the world, and how fast and which way one goes.
var _facing := 0.0
var _going := Vector3.ZERO
var _ready_left := 0.0
var _wary := false
## Where one aims, as yaw and pitch, and how much of the turn towards it the body has made.
var _aim := Vector2.ZERO
var _aim_eased := 0.0
## Whether the hands in front of one's eyes are to be seen; below zero when that has to be looked at again.
var _hands_seen := -1
## How the arrow lies on the held bow.
var _arrow_turn := Vector3.ZERO

@onready var camera: Camera3D = $Camera3D
@onready var _sky: MeshInstance3D = $Sky
@onready var _ears: AudioListener3D = $Camera3D/Ears
@onready var _hand: MeshInstance3D = $Camera3D/Hand
@onready var _shield: MeshInstance3D = $Camera3D/Shield
@onready var _arrow: MeshInstance3D = $Camera3D/Hand/Arrow


func setup(game: Match, controller: PlayerController) -> void:
	_game = game
	_controller = controller
	orders = CaptainOrders.new(game, self)
	camera.cull_mask &= ~UNSEEN_LAYER
	Settings.changed.connect(_on_settings_changed)
	_far = camera.far
	_arrow_turn = _arrow.rotation
	game.bouts.began.connect(func(who: int) -> void:
		if who == unit_id and mode == Mode.LEADING:
			yaw = steered().rotation.y
			pitch = 0.0)
	_torch.position = Vector3(-0.35, 0.15, -0.2)
	_torch.light_color = TORCH
	_torch.omni_range = TORCH_REACH
	_torch.light_energy = TORCH_BRIGHTNESS
	_torch.light_specular = 0.1
	_torch.hide()
	camera.add_child(_torch)
	_left_side.scale.x = -1.0
	camera.add_child(_left_side)
	_left_side.add_child(_left)
	_left.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_string_hand.mesh = load(DRAW_HAND) if ResourceLoader.exists(DRAW_HAND) else null
	_string_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	$Camera3D/Hand.add_child(_string_hand)
	for holder: MeshInstance3D in [$Camera3D/Hand, _left]:
		var orb := MeshInstance3D.new()
		orb.mesh = SphereMesh.new()
		orb.mesh.radius = 0.055
		orb.mesh.height = 0.11
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.rim_enabled = true
		glow.disable_fog = true
		orb.material_override = glow
		orb.position = ORB
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.hide()
		holder.add_child(orb)
		_orbs.append(orb)
	_gleam.omni_range = 0.9
	_gleam.light_energy = 1.3
	_gleam.position = Vector3(0, 0.75, 0.18)
	_gleam.hide()
	$Camera3D/Hand.add_child(_gleam)
	add_child(_boxes)
	_boxes.setup(game, self)
	# The systems aren't there yet when this is part of the match's scene.
	if game.is_node_ready():
		_listen()
	else:
		game.ready.connect(_listen, CONNECT_ONE_SHOT)
	EventBus.match_ended.connect(func(_winner: int) -> void: let_go())


## What laying a trap comes to here.
func _trap_text(body: Unit) -> String:
	if not _game.powder.knows(body.owner_id):
		return "lay a trap (%d wood)" % roundi(_game.traps.cost(body.owner_id))
	var is_charge: bool = _game.powder.spot_for(body.owner_id, _place, LayTrapCommand.REACH) != null
	return "%s (%d wood, %d ore)" % ["set a powder charge" if is_charge else "bury a powder keg", roundi(_game.traps.cost(body.owner_id)),
			roundi(_game.traps.cost_in_ore(body.owner_id, is_charge))]


## Keeps the look in person up to what the player chose.
func _on_settings_changed() -> void:
	if _surroundings:
		Settings.dress(_surroundings, true)
	if visible:
		_game.day_night.set_shadow_splits(true)


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	RenderingServer.global_shader_parameter_set(&"fog_floor", 0.0)
	RenderingServer.global_shader_parameter_set(&"tall", 0.0)


func _listen() -> void:
	_game.combat.captain_hit.connect(func(captain: Unit, _target: Health, to_the_head: bool) -> void:
		if captain == unit() and not _is_bow():
			_caught = CAUGHT
			_shake(Vector3(-JOLT_HITTING, 0, JOLT_HITTING * 0.5), 0.25, 0.1)
			_hit_stop(HIT_STOP)
		elif captain == unit() and to_the_head:
			Audio.play(&"club", -10.0))
	_game.combat.captain_felled.connect(func(captain: Unit, _target: Unit) -> void:
		if captain == unit():
			_shake(Vector3(-JOLT_HITTING, 0, 0), 0.5, 0.14))
	_game.combat.parried.connect(func(captain: Unit) -> void:
		if captain == unit():
			Audio.play(&"parry", -4.0)
			_shake(Vector3(JOLT_HITTING, 0, -JOLT_HITTING), 0.6, 0.12))
	_game.combat.warded_off.connect(func(captain: Unit, _by: Unit) -> void:
		if captain == unit():
			Audio.play(&"block", -5.0)
			_caught = CAUGHT * 2.0)
	_game.combat.staggered.connect(func(captain: Unit, _target: Unit, power: bool) -> void:
		if captain == unit():
			_hit_stop(POWER_STOP)
			_shake(Vector3(-JOLT_HITTING * (3.0 if power else 2.0), 0, JOLT_HITTING), 0.6, 0.16))
	_game.combat.guard_broken.connect(func(captain: Unit) -> void:
		if captain == unit():
			Audio.play(&"club", -4.0)
			EventBus.notice.emit(Match.LOCAL_PLAYER, "Your guard breaks: too tired to hold it")
			_shake(Vector3(JOLT_MOST * 0.6, 0, -JOLT_MOST * 0.4), 0.8, 0.3))
	_game.combat.captain_struck.connect(_on_struck)
	_game.combat.captain_fell.connect(func(captain: Unit) -> void:
		if captain == unit():
			_fall())
	_game.mounts.thrown.connect(_on_thrown)
	_game.outlaw.worked.connect(func(who: Unit, what: StringName, at: Vector3) -> void:
		if who == unit():
			_stroke = what
			_stroke_at = at
		else:
			_show_stroke(what, at))
	_game.debris.crashed.connect(_tremble)
	_game.combat.blasted.connect(func(at: Vector3, radius: float, _owner_id: int) -> void: _tremble(at, radius * 1.5))


## Something heavy comes down over there.
func _tremble(at: Vector3, weight: float) -> void:
	var near := 1.0 - at.distance_to(_place) / TREMOR
	if unit() and near > 0.0:
		_shake(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * JOLT_HURT * near * minf(weight / 5.0, 1.5), near, 0.3)


## Holds the world still for a moment, as a blow bites. Never while sleeping speeds time up, nor in a test.
func _hit_stop(seconds: float) -> void:
	if Settings.shake == 0 or Engine.time_scale != 1.0 or DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = HIT_STOP_PACE
	get_tree().create_timer(seconds, true, false, true).timeout.connect(func() -> void:
		if Engine.time_scale == HIT_STOP_PACE:
			Engine.time_scale = 1.0)


func _on_thrown(captain: Unit) -> void:
	if captain == unit():
		Audio.play(&"fall", -2.0)
		_shake(Vector3(-JOLT_MOST, 0, JOLT_MOST * 0.8), 1.0, 0.4)


func _on_struck(captain: Unit, attacker: Unit, share: float, warded: bool) -> void:
	if captain != unit():
		return
	Audio.play(&"block" if warded else &"hurt", -6.0)
	var strength := minf(JOLT_HURT * (0.4 + share * 10.0), JOLT_MOST) * (0.5 if warded else 1.0)
	# Away from where it came from.
	var from := (attacker.global_position - captain.global_position).rotated(Vector3.UP, -yaw).normalized() if attacker else Vector3.FORWARD
	_shake(Vector3(-from.z * strength, 0, from.x * strength), clampf(share * 6.0, 0.3, 1.0), 0.18)


## Jolts the view, never the aim.
func _shake(jolt: Vector3, rumble: float, seconds: float) -> void:
	if Settings.shake == 0:
		return
	_jolt = (_jolt + jolt).limit_length(JOLT_MOST)
	if _controller.using_gamepad:
		Input.start_joy_vibration(0, rumble * 0.6, rumble, seconds)


func is_active() -> bool:
	return mode != Mode.AWAY


## Whom one would be again; null if they fell, are inside somewhere, or there never was anybody.
func own() -> Unit:
	return _game.entities.get_unit(own_id)


## Null unless the player is somebody right now.
func unit() -> Unit:
	return _game.entities.get_unit(_helm_id if _helm_id else unit_id) if mode == Mode.LEADING else null


## The siege engine one is at, or null.
func engine() -> Unit:
	return _game.entities.get_unit(_engine_id) if unit() else null


## Whoever one steers: the engine, or else one's own squad.
func steered() -> Unit:
	return engine() if _engine_id else unit()


## Null for a moment after taking over.
func led() -> LedState:
	return steered().led() if steered() else null


## The weapon in hand, or empty at an engine.
func weapon() -> StringName:
	return &"" if led() and led().is_serving() else _weapon


## Becomes the captain of [param next].
func take_over(next: Unit) -> void:
	if mode == Mode.LEADING:
		_leave_body()
	mode = Mode.LEADING
	orders.close()
	unit_id = next.entity_id
	own_id = unit_id
	yaw = next.rotation.y
	pitch = 0.0
	drawn = 0.0
	_settling = 5
	_place = next.global_position
	_height = next.eye_height()
	_boom = 0.0
	_facing = yaw
	_going = Vector3.ZERO
	_aim = Vector2(yaw, 0)
	_aim_eased = 0.0
	_controller.selection.replace([])
	_controller.captain_changed()
	_game.commands.submit(LeadCommand.new(Match.LOCAL_PLAYER, unit_id, true, Settings.alone > 0))
	_show_self()
	_mark(next, UNSEEN_LAYER)
	_arm(next, next.data.weapon)
	if _steed == null:
		_steed = MeshInstance3D.new()
		_steed.top_level = true
		add_child(_steed)
		_make_mark()
	_steed.material_override = _game.get_player_material(Match.LOCAL_PLAYER)
	_surroundings = _game.surroundings().duplicate()
	_surroundings.fog_mode = Environment.FOG_MODE_DEPTH
	_surroundings.fog_depth_begin = 4.0
	_surroundings.fog_depth_end = MIST_REACH
	_surroundings.fog_depth_curve = 0.75
	_surroundings.fog_density = MIST
	_surroundings.fog_light_energy = 1.0
	Settings.dress(_surroundings, true)
	camera.environment = _surroundings
	RenderingServer.global_shader_parameter_set(&"fog_floor", DIMMEST)
	RenderingServer.global_shader_parameter_set(&"tall", 1.0)
	# Sharper shadows close by, where one now looks from, and finer pictures on everything.
	_game.day_night.set_shadow_splits(true)
	Settings.show_close(true)
	if _vista == null and _game.vista:
		_vista = _game.vista
	elif _vista == null:
		_vista = Vista.new()
		_vista.setup(_game.terrain)
		_game.add_child(_vista)
	_vista.show()
	if _undergrowth == null:
		_undergrowth = Undergrowth.new()
		_game.add_child(_undergrowth)
		_undergrowth.setup(_game)
	_woods_at = Vector3.INF
	camera.make_current()
	_ears.make_current()
	show()
	_follow(0.0)


## Leaves the body without a word, before it is somewhere else, or somebody else's.
func step_out() -> void:
	if mode == Mode.LEADING:
		_leave_body()
	mode = Mode.AWAY


## Back above the map, and the squad is on its own again. Outlaws have nobody to look after from there.
func let_go() -> void:
	if mode == Mode.AWAY:
		return
	if _game.outlaw.is_active_for(Match.LOCAL_PLAYER) and _game.outlaw.unit():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "There is nobody left to command")
		return
	var left := unit()
	if left:
		if _engine_id:
			_game.commands.submit(ManCommand.new(Match.LOCAL_PLAYER, unit_id, 0))
		if _helm_id:
			_game.commands.submit(HelmCommand.new(Match.LOCAL_PLAYER, unit_id, 0, true))
		if _room:
			_place = _game.interiors.outside(_place)
			_game.commands.submit(EnterCommand.new(Match.LOCAL_PLAYER, unit_id, 0))
		_game.commands.submit(LeadCommand.new(Match.LOCAL_PLAYER, unit_id, false))
	_leave_body()
	mode = Mode.AWAY
	_controller.rig.look_at_point(_place)
	if left:
		_controller.rig.rotation.y = yaw
		_controller.selection.replace([left.selectable])
	_controller.captain_changed()


func call_out(what: CallCommand.Call) -> void:
	_game.commands.submit(CallCommand.new(Match.LOCAL_PLAYER, unit_id, what))
	Audio.play(&"horn" if what == CallCommand.Call.CHARGE else &"order")
	var count := CallCommand.hearers(_game, unit()).size() if unit() else 0
	var words: String = ["follow you", "hold their ground", "charge"][what]
	EventBus.notice.emit(Match.LOCAL_PLAYER, "Nobody is close enough to hear you" if count == 0 and (unit() == null or unit().squad.alive < 2)
			else "Your squad: %s" % ["with you", "waiting here", "charge!"][what] if count == 0
			else "%d %s" % [count, words if count != 1 else words.replace("their", "its").replace("follow", "follows").replace("hold", "holds").replace("charge", "charges")])


func _input(event: InputEvent) -> void:
	if mode == Mode.AWAY or _controller.menu_open or _game.rest.sleeping or _passing:
		return
	_controller.note_device(event)
	if mode == Mode.FALLEN:
		_choose_heir(event)
	else:
		_control(event)
	get_viewport().set_input_as_handled()


func _control(event: InputEvent) -> void:
	if orders.handle(event):
		return
	var motion := event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(-motion.relative * LOOK_SPEED * Settings.CAMERA_SPEEDS[Settings.camera_speed] * (0.6 if drawn > 0.5 else 1.0))
		return
	if event is InputEventMouseButton and event.is_pressed():
		_controller.apply_mouse_mode() # A browser lets go of it on its own.
	if event.is_echo():
		return
	if event.is_action_pressed(&"pause") or (event is InputEventKey and event.is_action_pressed(&"cancel")):
		_controller.menu_requested.emit()
	elif guide:
		return
	elif BOOK.any(func(opens: StringName) -> bool: return event.is_action_pressed(opens)):
		_controller.page_requested.emit(BOOK.filter(func(opens: StringName) -> bool: return event.is_action_pressed(opens))[0])
	elif event.is_action_pressed(&"lead"):
		let_go()
	elif event.is_action_pressed(&"captain_orders") and _room == null:
		orders.toggle()
	elif event.is_action_pressed(&"captain_sneak") and unit():
		_game.commands.submit(SneakCommand.new(Match.LOCAL_PLAYER, PackedInt32Array([unit_id]), not unit().sneaking))
	elif event.is_action_pressed(&"call_follow"):
		call_out(CallCommand.Call.FOLLOW)
	elif event.is_action_pressed(&"call_hold"):
		call_out(CallCommand.Call.HOLD)
	elif event.is_action_pressed(&"call_charge"):
		call_out(CallCommand.Call.CHARGE)
	elif event.is_action_pressed(&"captain_ability"):
		_use_ability()
	elif event.is_action_pressed(&"captain_use"):
		var hand := at_hand()
		if hand:
			(hand[1] as Callable).call()
	elif event.is_action_pressed(&"captain_swap"):
		swap()
	elif event.is_action_pressed(&"captain_waypoint"):
		_put_waypoint()
	elif event.is_action_pressed(&"captain_view"):
		Settings.change(&"over_shoulder", 1 - Settings.over_shoulder)
		_boom = 0.0


## On the ground that one looks at, however far off. Looking at one that is there takes it away.
func _put_waypoint() -> void:
	if _room or unit() == null:
		return
	var here := unit().global_position
	for at in _game.landmarks.waypoints:
		if absf(angle_difference(yaw, atan2(here.x - at.x, here.z - at.z))) < WAYPOINT_AIM:
			_game.landmarks.toggle(at)
			Audio.play(&"click")
			return
	var found: Variant = _look_far()
	if found == null:
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Look at the ground where you want the waypoint")
	else:
		_game.landmarks.toggle(found)
		Audio.play(&"click")


## The ground in the middle of the view, or null for the sky and what is off the map.
func _look_far() -> Variant:
	var from := camera.global_position
	var way := -camera.global_basis.z
	var half := _game.terrain.size / 2.0 - 2.0
	var away := 4.0
	while away < WAYPOINT_FAR:
		var at := from + way * away
		if absf(at.x) > half or absf(at.z) > half:
			return null
		var ground := _game.terrain.height_at(at.x, at.z)
		if at.y <= ground:
			return Vector3(at.x, ground, at.z)
		away += maxf(0.5, away * 0.01)
	return null


## Whether one sprints now. Holding the button does, and so does a tap, until one stops, turns back, is out of breath or taps
## again.
func sprints() -> bool:
	return _sprints


func _keep_sprinting(wish: Vector2) -> void:
	# Input says "just pressed" on two ticks in a row when they come quicker than frames.
	var held := Input.is_action_pressed(&"captain_run") and not orders.open
	var was := _sprint_held
	_sprint_held = held
	if held and not was:
		_sprints = not _sprints
		_sprint_pressed = Engine.get_physics_frames()
	elif was and not held and Engine.get_physics_frames() - _sprint_pressed > TAP:
		_sprints = false
	elif held and Engine.get_physics_frames() - _sprint_pressed > TAP:
		_sprints = true # Held while stopping for a moment.
	if wish.y > 0.3 or (wish.length() < 0.2 and not held) or _game.characters.is_winded(Match.LOCAL_PLAYER):
		_sprints = false


## One's own gate within reach, the nearest one, or null.
func gate_at_hand() -> Building:
	var nearest: Building = null
	var closest := HAND_REACH
	for building in _game.placement.buildings_around(_place, HAND_REACH) if unit() else ([] as Array[Building]):
		if building.owner_id == Match.LOCAL_PLAYER and building.is_complete() and building.is_gate() and building.distance_to(_place) < closest:
			nearest = building
			closest = building.distance_to(_place)
	return nearest


## What one could do right here: what it is called, and how. Empty if there is nothing.
func at_hand() -> Array:
	var own_unit := unit()
	if own_unit == null or led() == null or guide:
		return []
	if _room:
		var spot := _room.at_hand(own_unit)
		if spot and spot[1] == InteriorSystem.BOUT:
			return [spot[0], challenging.emit.bind(_room.building())]
		return [] if spot.is_empty() else [spot[0], _leave_room if spot[1] == InteriorSystem.LEAVE else _visit.bind(spot[1])]
	if _helm_id:
		return ["go ashore", _helm.bind(0)]
	if led().is_serving():
		return ["leave it", func() -> void: _man(0)]
	match RideCommand.way_for(_game, own_unit):
		RideCommand.Way.TAKE: return ["take a comrade's %s" % own_unit.mount_kind(), _ride.bind(true)]
		RideCommand.Way.CATCH: return ["catch the %s" % own_unit.mount_kind(), _ride.bind(true)]
	var heap := _game.spoils.heap_near(_place, LootCommand.REACH)
	if heap and _game.spoils.has_use(own_unit, heap) and not own_unit.data.is_caravan:
		return [_search_text(heap), searching.emit]
	if pitch < OutlawSystem.DOWNWARDS and TrapSystem.may_lay(own_unit) and _game.traps.spot_for(own_unit, _place, LayTrapCommand.REACH) != null:
		return [_trap_text(own_unit), func() -> void:
			_game.commands.submit(LayTrapCommand.new(Match.LOCAL_PLAYER, PackedInt32Array([unit_id])))]
	var spot := _game.outlaw.at_hand(own_unit, pitch)
	if spot:
		return [spot[0], _be_an_outlaw.bind(spot[1])]
	var nearest: Unit = null
	for other in _game.combat.units_near(_place, ManCommand.REACH + 1.5):
		if ManCommand.can_push(own_unit, other) and (nearest == null
				or other.global_position.distance_to(_place) < nearest.global_position.distance_to(_place)):
			nearest = other
	if nearest:
		return ["use the %s" % nearest.data.display_name, _man.bind(nearest.entity_id)]
	for boat in _game.combat.units_near(_place, HelmCommand.REACH + 3.0):
		if HelmCommand.can_take(own_unit, boat):
			return ["take the helm of the %s" % boat.data.display_name, _helm.bind(boat.entity_id)]
	for building in _game.placement.buildings_around(_place, ManCommand.REACH):
		if ManCommand.can_serve(_game, own_unit, building):
			var fitting := building.upgrader.fitting()
			return ["use the %s" % (fitting.display_name if fitting else building.data.display_name), _man.bind(building.entity_id)]
	var wall := RaiseLadderCommand.wall_near(_game, Match.LOCAL_PLAYER, _place, RaiseLadderCommand.REACH, RaiseLadderCommand.REACH) if own_unit.can_raise_ladder() else null
	if wall:
		return ["raise a ladder (%s)" % _game.ladder.cost.describe(), func() -> void:
			_game.commands.submit(RaiseLadderCommand.new(Match.LOCAL_PLAYER, PackedInt32Array([unit_id]), wall.entity_id))]
	var gate := gate_at_hand()
	if gate:
		return ["%s the gate" % ("bar" if gate.gate == Building.Gate.OPEN else "open"), _use_gate]
	var keeper := _game.folk.near(own_unit)
	if keeper and keeper.data.id not in [&"smithy", &"stable"] and _flat(_game.tradesfolk.place_of(keeper)) < _flat(_game.interiors.door_of(keeper)):
		return [_talk_text(keeper), talking.emit.bind(keeper)]
	for building in _game.placement.buildings_around(_place, HAND_REACH):
		if _game.interiors.trouble(Match.LOCAL_PLAYER, building) == "" and _game.interiors.door_of(building).distance_to(_place) < HAND_REACH:
			return ["go inside the %s" % building.title(), go_inside.bind(building)]
	var delve := _game.delves.door_near(_place, HAND_REACH)
	if delve:
		return ["enter %s (%s)" % [delve.title(), Delve.HARDNESS[delve.level - 1] if delve.emptied == INF else "empty"], go_below.bind(delve)]
	var chore := _game.outlaw.at_leisure(own_unit)
	if chore:
		return [chore[0], _be_an_outlaw.bind(chore[1])]
	if keeper and keeper.data.id != &"stable":
		return [_talk_text(keeper), talking.emit.bind(keeper)]
	match RideCommand.way_for(_game, own_unit):
		RideCommand.Way.DISMOUNT: return ["dismount", _ride.bind(false)]
		RideCommand.Way.MOUNT: return ["mount up", _ride.bind(true)]
		RideCommand.Way.BUY: return ["buy horses from the stable master (%s)" % own_unit.horse_price().describe(), _ride.bind(true)]
	if keeper:
		return [_talk_text(keeper), talking.emit.bind(keeper)]
	if heap and _game.spoils.can_carry(own_unit) and not own_unit.data.is_caravan:
		return [_search_text(heap), searching.emit] # Nothing they could take, but room can be made.
	return []


## Looks that way, for a conversation. Not at somebody one stands in.
func turn_to(point: Vector3) -> void:
	var eyes := camera.global_position if camera.is_inside_tree() else _place + Vector3.UP * 1.5
	var away := point - Vector3(_place.x, eyes.y, _place.z)
	var flat := Vector2(away.x, away.z).length()
	if flat > 0.6:
		create_tween().tween_method(func(t: float) -> void: yaw = lerp_angle(yaw, atan2(-away.x, -away.z), t), 0.0, 1.0, 0.35)
		create_tween().tween_property(self, ^"pitch", clampf(atan2(away.y, flat), -0.6, 0.3), 0.35)


func _talk_text(keeper: Building) -> String:
	return "talk to %s" % (_game.folk.title_of(keeper) if _game.folk.has_met(keeper) else "the %s" % Tradesfolk.keeper_name(keeper))


func _flat(at: Vector3) -> float:
	return ((at - _place) * Vector3(1, 0, 1)).length()


static func _search_text(heap: Spoils) -> String:
	return "search %s (%s)" % [heap.title(), heap.describe()] if heap.is_body() else "search %s" % heap.describe()


## Whether that is what the button does here.
func is_chopping() -> bool:
	var hand := at_hand()
	return not hand.is_empty() and hand[0] in ["chop wood", "dig for ore"]


func _be_an_outlaw(what: StringName) -> void:
	if what in [OutlawSystem.CHOP, OutlawSystem.DIG]:
		if not _game.outlaw.can_swing():
			return
		_take_tool(HandTools.AXE if what == OutlawSystem.CHOP else HandTools.PICK)
		_swing = 0.0
	_game.commands.submit(OutlawCommand.new(Match.LOCAL_PLAYER, unit_id, what))


## Through the door, with whoever follows.
func go_inside(building: Building) -> void:
	_pass(building.title(), _game.interiors.kind_of(building),
			func() -> void: _game.commands.submit(EnterCommand.new(Match.LOCAL_PLAYER, unit_id, building.entity_id)),
			func() -> bool: return _room != null or mode != Mode.LEADING)


## Into a mine or a temple.
func go_below(delve: Delve) -> void:
	_pass(delve.title(), delve.room_kind(),
			func() -> void: _game.commands.submit(EnterCommand.new(Match.LOCAL_PLAYER, unit_id, _game.delves.id_of(delve))),
			func() -> bool: return _room != null or mode != Mode.LEADING)


func _leave_room() -> void:
	_pass("Outside", &"", func() -> void: _game.commands.submit(EnterCommand.new(Match.LOCAL_PLAYER, unit_id, 0)),
			func() -> bool: return _room == null or mode != Mode.LEADING)


func _visit(what: StringName) -> void:
	_game.commands.submit(VisitCommand.new(Match.LOCAL_PLAYER, unit_id, what))


func _pass(title: String, kind: StringName, go: Callable, is_there: Callable) -> void:
	if passing_through.get_connections().is_empty():
		go.call()
		return
	_passing = true
	passing_through.emit(title, kind, go, is_there)


## Call once what is behind the door is there to see.
func passed_through() -> void:
	_passing = false


## Notices when one is somewhere else, and changes light and weather to suit it.
func _look_around() -> void:
	var here := _game.interiors.room_at(_place)
	if here == _room:
		return
	_room = here
	yaw = steered().rotation.y
	pitch = 0.0
	drawn = 0.0
	_show_outdoors(_room == null)
	if _room:
		_surroundings.background_mode = Environment.BG_COLOR
		_surroundings.background_color = Color.BLACK
		_surroundings.ambient_light_color = ROOM_LIGHT
		_surroundings.ambient_light_energy = DEEP_BRIGHTNESS if _room is DelveRoom else ROOM_BRIGHTNESS
	_woods_at = Vector3.INF


func _show_outdoors(shown: bool) -> void:
	_game.day_night.indoors = not shown
	_surroundings.fog_enabled = shown and _game.surroundings().fog_enabled
	_sky.visible = shown
	_vista.visible = shown
	_undergrowth.visible = shown
	camera.far = _far if shown else ROOM_VIEW


func swap() -> void:
	if led() and not led().is_serving():
		_game.commands.submit(SwapCommand.new(Match.LOCAL_PLAYER, unit_id))
		Audio.play(&"order", -8.0)


func _ride(rides: bool) -> void:
	_game.commands.submit(RideCommand.new(Match.LOCAL_PLAYER, unit_id, rides))


## Takes over an engine or a weapon on a wall, or leaves it for zero.
func _man(id: int) -> void:
	_game.commands.submit(ManCommand.new(Match.LOCAL_PLAYER, unit_id, id))
	_engine_id = id if _game.entities.get_unit(id) else 0
	if _engine_id:
		yaw = engine().rotation.y
		pitch = 0.0
	_settling = 5
	drawn = 0.0
	_show_self()


## Takes the helm of a boat, or leaves it for zero.
func _helm(id: int) -> void:
	_game.commands.submit(HelmCommand.new(Match.LOCAL_PLAYER, unit_id, id))
	_settling = 5
	drawn = 0.0
	if id:
		_helm_id = id
		yaw = _game.entities.get_unit(id).rotation.y
		pitch = 0.0
	else:
		_landing = 10 # One stays the boat until the squad is ashore.


## Opens it to everybody, or bars it to all.
func _use_gate() -> void:
	var found := gate_at_hand()
	if found:
		_game.commands.submit(GateCommand.new(Match.LOCAL_PLAYER, PackedInt32Array([found.entity_id]),
				Building.Gate.BARRED if found.gate == Building.Gate.OPEN else Building.Gate.OPEN))


## Whatever the squad knows and is ready, one thing at a time, where one looks.
func _use_ability() -> void:
	if unit() == null:
		return
	for ability in unit().abilities:
		if unit().can_use(ability) and not (ability.changes and unit().is_changed()):
			var ground: Variant = _game.terrain.intersect_ray(camera.global_position, -camera.global_basis.z)
			var at: Vector3 = ground if ground != null else unit().global_position - camera.global_basis.z * ability.reach
			_game.commands.submit(AbilityCommand.new(Match.LOCAL_PLAYER, PackedInt32Array([unit_id]), ability.id, at))
			return
	EventBus.notice.emit(Match.LOCAL_PLAYER, "Nothing is ready" if unit().abilities else "They haven't learned anything special")


func _look(turn: Vector2) -> void:
	_flick += turn
	yaw = wrapf(yaw + turn.x, -PI, PI)
	pitch = clampf(pitch + turn.y, -STEEPEST, STEEPEST)


func _physics_process(_delta: float) -> void:
	if mode != Mode.LEADING:
		return
	_settling -= 1
	if _landing > 0:
		_landing -= 1
		var squad := _game.entities.get_unit(unit_id)
		if squad:
			_helm_id = 0
			_landing = 0
			_show_self()
			_settling = 5
			return
	if unit() == null:
		_fall()
		return
	if led() == null and _settling <= 0:
		if _helm_id: # Let go of somehow; the squad is ashore, or still aboard.
			_helm_id = 0
			if unit():
				_show_self()
				_game.commands.submit(LeadCommand.new(Match.LOCAL_PLAYER, unit_id, true))
				_settling = 5
			else:
				let_go()
			return
		if _engine_id: # It broke, or the crew was called away.
			_engine_id = 0
			_show_self()
			_game.commands.submit(LeadCommand.new(Match.LOCAL_PLAYER, unit_id, true))
			_settling = 5
			return
		if _game.outlaw.is_outlaw(unit()):
			_game.commands.submit(LeadCommand.new(Match.LOCAL_PLAYER, unit_id, true))
			_settling = 5
			return
		let_go() # Something else became of it.
		return
	if _is_pressed(&"captain_use") and _game.outlaw.can_swing() and is_chopping():
		at_hand()[1].call() # Swings as long as one holds it.
	_take_aim()
	var wish := Vector2.ZERO if _controller.menu_open or _passing else Input.get_vector(&"cam_left", &"cam_right", &"cam_up", &"cam_down")
	_keep_sprinting(wish)
	if guide:
		_walk_along()
		return
	_game.commands.submit(SteerCommand.new(Match.LOCAL_PLAYER, _steered_id(), Vector3(wish.x, 0, wish.y).rotated(Vector3.UP, yaw), yaw + _aim_eased,
			_sprints, _is_pressed(&"captain_guard") and not _aims(),
			guard_side if Settings.aimed_guard > 0 else Swing.ANY))


## Keeps up with the guide, on its right.
func _walk_along() -> void:
	var beside := guide.global_position + guide.global_basis * Vector3(GUIDE_GAP, 0, 0.5)
	var way := (beside - unit().global_position) * Vector3(1, 0, 1)
	_game.commands.submit(SteerCommand.new(Match.LOCAL_PLAYER, unit_id, (way / 2.0).limit_length(1.0) if way.length() > 0.25 else Vector3.ZERO, yaw, way.length() > 3.0, false))


func _steered_id() -> int:
	return _engine_id if _engine_id else _helm_id if _helm_id else unit_id


func _process(delta: float) -> void:
	if mode != Mode.LEADING:
		return
	var body := steered()
	if body == null:
		return
	if led() and not led().is_serving() and (led().weapon() != _weapon or led().off_hand() != _off or _worn_shield != unit().gear.get(GearData.Slot.SHIELD, &"")):
		_arm(unit(), led().weapon())
		_swing = 0.0
		drawn = 0.0
		_waiting = -1.0
		_off_drawn = 0.0
		_off_waiting = -1.0
		side = Swing.ANY
		off_side = Swing.ANY
	_flick *= exp(-FLICK_FADES * delta)
	if orders.open:
		orders.point(Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)))
	elif not _controller.menu_open:
		_look(Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)).limit_length(1.0)
				* -STICK_SPEED * Settings.CAMERA_SPEEDS[Settings.camera_speed] * delta * (0.5 if drawn > 0.5 else 1.0) if _controller.using_gamepad and _stick_pushed() else Vector2.ZERO)
	_draw_weapon(body, delta)
	_hold_bow(body, delta)
	_draw_left(body, delta)
	_follow(delta)
	_pose(body, delta)
	_pose_self(delta)
	_hand.set_instance_shader_parameter(&"cursed", unit().curse.pallor() if unit() and unit().curse else 0.0)
	_show_mark()
	_torch.visible = led() != null and (_room is DelveRoom or led().has_light())
	_torch.light_energy = TORCH_BRIGHTNESS * (1.0 if _room else lerpf(TORCH_BY_DAY, 1.0, _game.day_night.darkness()))
	if _room == null:
		_match_weather()
		_show_woods()


func _stick_pushed() -> bool:
	return Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)).length() > 0.18


func _is_pressed(action: StringName) -> bool:
	return Input.is_action_pressed(action) and not _controller.menu_open and not _passing and guide == null and not orders.open


func _is_bow() -> bool:
	return weapon() == &"bow"


func _is_crossbow() -> bool:
	return weapon() == &"crossbow"


## Whether one looks along it before letting go.
func _aims() -> bool:
	return _is_bow() or _is_crossbow()


## Which way one just turned, as a side to strike or ward off from.
func _flicked() -> int:
	if _flick.length() < FLICK:
		return Swing.ANY
	if absf(_flick.x) > absf(_flick.y):
		return Swing.Side.LEFT if _flick.x > 0.0 else Swing.Side.RIGHT
	return Swing.Side.ABOVE if _flick.y > 0.0 else Swing.Side.THRUST


## Where the next blow comes from: where one flicks, or else back from where the last one ended.
func _choose_side(arm: ArmData, left: bool, last: int, starts: bool, how_far: float) -> int:
	if arm.way in [ArmData.Way.SHOT, ArmData.Way.SPELL]:
		return Swing.ANY
	var wanted := _flicked()
	if wanted != Swing.ANY and (starts or how_far < SETTLED):
		return arm.pick(wanted, left)
	if not starts:
		return last if last != Swing.ANY else arm.natural(left)
	if arm.way == ArmData.Way.CUT and last in [Swing.Side.LEFT, Swing.Side.RIGHT] and led().off_hand() in [Arms.NOTHING, Arms.SHIELD]:
		return Swing.Side.LEFT if last == Swing.Side.RIGHT else Swing.Side.RIGHT
	return arm.natural(left)


## How long it takes to get ready with that, in seconds.
func _time_to_draw(arm: ArmData, shoots: bool) -> float:
	if arm.spell:
		return arm.spell.gather / _game.characters.draw_speed(Match.LOCAL_PLAYER, true)
	if arm.attack and arm.attack.is_crossbow:
		return SHOULDER_CROSSBOW
	return (DRAW_BOW if shoots else DRAW_BLADE) / _game.characters.draw_speed(Match.LOCAL_PLAYER, shoots)


## Whether drawing a blade all the way would be a strong blow: there is the stamina for it.
func _may_power(body: Unit) -> bool:
	return (not _game.characters.is_winded(Match.LOCAL_PLAYER)
			and _game.characters.stamina(Match.LOCAL_PLAYER) >= body.led().power_cost())


## Whether there is enough magicka for it, if that is what it takes. Says so if not.
func _can_afford(arm: ArmData, starts: bool) -> bool:
	if arm.spell == null or _game.characters.magicka(Match.LOCAL_PLAYER) >= arm.spell.effort:
		return true
	if starts:
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Not enough magicka for %s" % arm.display_name)
	return false


## Holding draws it back, and letting go strikes.
func _draw_weapon(body: Unit, delta: float) -> void:
	var drawing := _is_pressed(&"captain_strike")
	if body.led() == null:
		return
	var empty := _aims() and body.led().shots_left() <= 0
	var serves := body.led().is_serving()
	var arm := body.led().arm()
	var attack := body.led().attack_in_hand()
	var time := DRAW_ENGINE if serves else _time_to_draw(arm, attack != null and attack.projectile_speed > 0.0)
	if not serves and drawing and not _can_afford(arm, not _was_drawing):
		empty = true
	if not serves and drawing:
		side = _choose_side(arm, false, side, not _was_drawing, drawn)
	var ready_in := body.led().ready_in()
	if drawing and ready_in <= EARLY and not empty:
		drawn = minf(drawn + delta / time, 1.0)
		if not serves and arm.spell == null and attack and attack.projectile_speed <= 0.0 and not _may_power(body):
			drawn = minf(drawn, LedState.UNPOWERED)
	elif not drawing and _was_drawing and (drawn > 0.0 or empty or ready_in <= EARLY):
		_waiting = drawn
		drawn = 0.0
	if not serves and arm.spell and _waiting >= 0.0 and _waiting < LedState.GATHERED:
		_waiting = -1.0 # Let go too early, and nothing comes of it.
	if _is_pressed(&"captain_guard") and not body.led().strikes_left():
		if _flicked() != Swing.ANY:
			guard_side = _flicked()
		if drawing and not _was_drawing and not serves and not _aims() and not body.is_riding() and ready_in <= 0.0:
			_game.commands.submit(BashCommand.new(Match.LOCAL_PLAYER, _steered_id(), _aim.x))
			Audio.play(&"swing", -9.0)
			_bashing = 1.0
		drawn = 0.0 # Changed one's mind.
		_waiting = -1.0
	if _waiting >= 0.0 and ready_in <= 0.0:
		_game.commands.submit(BlowCommand.new(Match.LOCAL_PLAYER, _steered_id(), _aim.x, _aim.y, _waiting, false, side, _joins(_off_drawn, _off_waiting)))
		if not serves and attack and attack.projectile_speed <= 0.0:
			Audio.play(&"swing", lerpf(-14.0, -7.0, _waiting))
		if _joins(_off_drawn, _off_waiting):
			_off_drawn = 0.0
			_off_waiting = -1.0
			_off_swing = 0.0
		_waiting = -1.0
		_swing = 0.0
	_was_drawing = drawing


## Whether the other hand has the same spell ready, so that they cast it as one. Given is how far that one is.
func _joins(gathered: float, waits: float) -> bool:
	return maxf(gathered, waits) >= LedState.GATHERED and led().casts_both()


## The other button strikes with the left hand, if there is a weapon in it. Otherwise it wards off.
func _draw_left(body: Unit, delta: float) -> void:
	if body.led() == null or not body.led().strikes_left():
		return
	var drawing := _is_pressed(&"captain_guard")
	var ready_in := body.led().ready_in(true)
	var arm := Arms.find(body.led().off_hand())
	if drawing:
		off_side = _choose_side(arm, true, off_side, not _off_was_drawing, _off_drawn)
	if drawing and not _can_afford(arm, not _off_was_drawing):
		_off_drawn = 0.0
	elif drawing and ready_in <= EARLY:
		_off_drawn = minf(_off_drawn + delta / _time_to_draw(arm, false), 1.0)
	elif not drawing and _off_was_drawing and (_off_drawn > 0.0 or ready_in <= EARLY):
		_off_waiting = _off_drawn
		_off_drawn = 0.0
	if arm.spell and _off_waiting >= 0.0 and _off_waiting < LedState.GATHERED:
		_off_waiting = -1.0
	if _off_waiting >= 0.0 and ready_in <= 0.0:
		var both := _joins(drawn, _waiting)
		_game.commands.submit(BlowCommand.new(Match.LOCAL_PLAYER, _steered_id(), _aim.x, _aim.y, _off_waiting, true, off_side, both))
		if both:
			drawn = 0.0
			_waiting = -1.0
			_swing = 0.0
		if arm.spell == null:
			Audio.play(&"swing", lerpf(-15.0, -8.0, _off_waiting))
		_off_waiting = -1.0
		_off_swing = 0.0
	_off_was_drawing = drawing


func _follow(delta: float) -> void:
	var body := steered()
	var at := body.get_global_transform_interpolated().origin
	var moved := ((at - _place) * Vector3(1, 0, 1)).length()
	_stride += moved
	_going = _going.lerp((at - _place) * Vector3(1, 0, 1) / maxf(delta, 0.001), 1.0 - exp(-10.0 * delta))
	_place = at
	_look_around()
	_height = lerpf(_height, LYING if led() and led().is_down() else body.eye_height(), 1.0 - exp(-12.0 * delta))
	var gallop := led().gallop() if led() else 0.0
	var bob := 0.0 if is_outside() else sin(_stride * (4.2 if gallop <= 0.0 else 1.6)) * (0.022 + gallop * 0.05)
	global_position = at + Vector3.UP * (_height + bob)
	# Riding on the wagon at the start; one's feet walk along beside it, unseen, for when one gets down.
	if guide and is_instance_valid(guide):
		if _seated < 1.0:
			yaw = guide.global_rotation.y # Facing down the road, to begin with.
			pitch = -0.08
		_seated = 1.0
		_seat_at = guide.get_global_transform_interpolated() * SEAT
	else:
		_seated = move_toward(_seated, 0.0, GETTING_DOWN * delta)
	if _seated > 0.0:
		global_position = global_position.lerp(_seat_at, smoothstep(0.0, 1.0, _seated))
	if _engine_id:
		global_position = at + ENGINE_VIEW.rotated(Vector3.UP, yaw)
	elif _helm_id:
		_stand_at_helm(body, at)
		return
	elif led() and led().post():
		global_position = led().muzzle() + Vector3.UP * 0.7
	_follow_steed(at)
	_jolt = _jolt.lerp(Vector3.ZERO, 1.0 - exp(-SETTLING * delta))
	camera.rotation = Vector3(pitch, yaw, 0) + _jolt
	_sprint_eased = move_toward(_sprint_eased, 1.0 if led() and led().is_sprinting() else 0.0, delta * SPRINT_EASE)
	camera.fov = (lerpf(VIEW, AIMED_VIEW, smoothstep(0.4, 1.0, drawn)) if _aims() else VIEW) + SPRINT_VIEW * smoothstep(0.0, 1.0, _sprint_eased)
	_look_from_behind(delta)
	# So that one hears, and comes back, where one is.
	_controller.rig.position = at


## Whether one sees oneself from outside, over the shoulder. Not on the wagon at the start, nor at an engine or a weapon on
## a wall, which one looks over anyway.
func is_outside() -> bool:
	return Settings.over_shoulder > 0 and guide == null and _seated <= 0.0 and _engine_id == 0 and not (led() and led().post())


## Shows or hides one's own body, as it should be.
func _show_self() -> void:
	var own_squad := _game.entities.get_unit(unit_id)
	if own_squad == null:
		return
	var hidden := _engine_id == 0 and not (is_outside() and _boom >= TOO_CLOSE)
	if own_squad.squad.is_first_hidden() != hidden:
		own_squad.squad.hide_first(hidden)


## Moves the camera out behind the shoulder, as far as there is room. Call once it is turned.
func _look_from_behind(delta: float) -> void:
	camera.position = Vector3.ZERO
	if not is_outside():
		_boom = 0.0
		_torch.position = Vector3(-0.35, 0.15, -0.2)
		_show_self()
		return
	var own_unit := unit()
	var aiming := smoothstep(0.2, 1.0, drawn) if _aims() else 0.0
	var wanted := SHOULDER_AFLOAT if _helm_id else SHOULDER_RIDING if own_unit.is_riding() else SHOULDER.lerp(SHOULDER_AIMED, aiming)
	if not _helm_id:
		wanted *= clampf(own_unit.figure_height() / 1.7, 0.75, 1.6)
	camera.fov = lerpf(SHOULDER_VIEW, SHOULDER_VIEW_AIMED, aiming) + SPRINT_VIEW * smoothstep(0.0, 1.0, _sprint_eased)
	# First over to the side and then back, so that one's own head isn't in the middle when there is little room behind.
	var turned := Basis.from_euler(Vector3(pitch, yaw, 0))
	var aside := turned * Vector3(wanted.x, wanted.y, 0)
	if _is_in_the_way(global_position + aside):
		aside = Vector3.ZERO
	var way := turned.z
	var length := wanted.z
	var free := 0.0
	while free < length and not _is_in_the_way(global_position + aside + way * minf(free + FEELING, length)):
		free += FEELING
	free = minf(free, length)
	_boom = free if free < _boom else move_toward(_boom, free, BACKING * delta) if delta > 0.0 else free
	camera.position = (aside if _boom >= TOO_CLOSE else Vector3.ZERO) + way * _boom
	_torch.global_position = global_position + Vector3(-0.35, 0.1, -0.35).rotated(Vector3.UP, yaw)
	_show_self()


## Whether the camera can't be there: in the ground, a wall, a house or a trunk.
func _is_in_the_way(at: Vector3) -> bool:
	if _room:
		return not _room.has_room(at, ELBOWROOM)
	if at.y < _game.terrain.height_at(at.x, at.z) + ELBOWROOM:
		return true
	for building in _game.placement.buildings_around(at, ELBOWROOM):
		var top := building.global_position.y + (building.data.walkway if building.data.walkway > 0.0 else building.data.height)
		if at.y < top and building.distance_to(at) < ELBOWROOM and building.distance_to(_place) > 0.3:
			return true
	return _is_at_a_trunk(at, ELBOWROOM + TRUNK)


func _is_at_a_trunk(at: Vector3, room: float) -> bool:
	var flat := Vector2(at.x, at.z)
	var first := Vector2i(((flat - Vector2.ONE * room) / PlacementSystem.CELL).floor())
	var last := Vector2i(((flat + Vector2.ONE * room) / PlacementSystem.CELL).floor())
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			if _game.forest.has_tree(Vector2i(x, z)):
				var trunk := _game.forest.position_of(Vector2i(x, z))
				if flat.distance_to(Vector2(trunk.x, trunk.z)) < room:
					return true
	return false


## What is in the middle of the view is to one side of where one's own eyes look, so one turns to it.
func _take_aim() -> void:
	_aim = Vector2(yaw, pitch)
	var own_unit := unit()
	if own_unit == null or led() == null or not is_outside() or led().is_serving():
		_aim_eased = 0.0
		_wary = false
		return
	var from := camera.global_position
	var way := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD
	# Nothing behind one's own back.
	var start := maxf((global_position - from).dot(way), 0.0) + 0.3
	var far := AIM_FAR
	var ground: Variant = null if _room else _game.terrain.intersect_ray(from, way)
	if ground != null:
		far = clampf(from.distance_to(ground), start + AIM_NEAR, AIM_FAR)
	elif _room and way.y < -0.01:
		far = clampf((from.y - own_unit.global_position.y) / -way.y, start + AIM_NEAR, AIM_FAR)
	var met := _game.combat.body_at(Match.LOCAL_PLAYER, from + way * start, from + way * far, 0.1)
	if met:
		far = clampf((met[3] as Vector3 - from).dot(way), start + 0.5, far)
	else:
		var step := start + AIM_NEAR
		while step < far:
			if _game.combat.building_at(Match.LOCAL_PLAYER, from + way * step):
				far = step
			step += 1.0
	var towards := (from + way * far - led().muzzle()).normalized()
	_aim = Vector2(atan2(-towards.x, -towards.z), clampf(asin(towards.y), -STEEPEST, STEEPEST))
	_aim_eased = lerpf(_aim_eased, angle_difference(yaw, _aim.x), 0.5)
	_wary = _game.combat.units_near(_place, WARY).any(func(other: Unit) -> bool:
		return other.visible and _game.diplomacy.are_enemies(Match.LOCAL_PLAYER, other.owner_id))


## Seen from outside, one does with one's body what one's hands do in front of one's eyes, and turns where one goes
## while there is nobody to fight; so that one can walk around oneself and see one's own face.
func _pose_self(delta: float) -> void:
	var outside := is_outside()
	_show_hands(not outside)
	var own_unit := unit()
	if own_unit == null or _helm_id:
		return
	var squad := own_unit.squad
	if not outside:
		squad.turn_leader(0.0)
		if squad.rig():
			squad.rig().lead(false, false)
			if squad.rig().led_pose():
				squad.rig().led_pose().amount = 0.0
				squad.rig().led_pose().gaze = Vector2.ZERO
		return
	var guarding := led() != null and led().is_guarding()
	var busy := drawn > 0.0 or _off_drawn > 0.0 or guarding or _swing < 1.0 or _off_swing < 1.0 or _bashing > 0.0 or _tool != &""
	_ready_left = READY if busy or _wary else maxf(_ready_left - delta, 0.0)
	var ready := _ready_left > 0.0 and led() != null and not led().is_down()
	var faces := own_unit.get_global_transform_interpolated().basis.get_euler().y
	if ready or own_unit.is_riding():
		_facing = lerp_angle(_facing, faces, 1.0 - exp(-16.0 * delta))
	elif _going.length() > 0.4:
		_facing = lerp_angle(_facing, atan2(-_going.x, -_going.z), 1.0 - exp(-9.0 * delta))
	squad.turn_leader(wrapf(_facing - faces, -PI, PI) if not own_unit.is_riding() else 0.0)
	var rig := squad.rig()
	if rig == null or rig.led_pose() == null:
		return
	if not own_unit.data.can_gather():
		rig.hold(_tool)
	rig.lead(ready, guarding)
	var pose := rig.led_pose()
	pose.amount = move_toward(pose.amount, float(ready), delta * 6.0)
	# One looks where the player looks, unless that is over one's own back.
	var aside := angle_difference(_facing, yaw)
	var turns := clampf(aside, -1.1, 1.1) * (1.0 - smoothstep(1.5, 2.2, absf(aside)))
	pose.gaze = pose.gaze.lerp(Vector2(turns, clampf(pitch, -0.6, 0.6) * (1.0 - smoothstep(1.5, 2.2, absf(aside)))), 1.0 - exp(-8.0 * delta))
	pose.lean = pitch * 0.35
	_pose_arms(pose, rig.first(), guarding)
	if own_unit.is_riding():
		pose.twist += clampf(aside, -0.9, 0.9) * 0.6 # The mount goes on ahead.


func _pose_arms(pose: LedPose, body: Node3D, guarding: bool) -> void:
	var right := _from_eyes(_hand.transform)
	var left := _from_eyes(Transform3D(Basis.FLIP_X * _left.basis * Basis.FLIP_X, _left.position * Vector3(-1, 1, 1)))
	var arm := Arms.find(_weapon)
	var casts := Arms.is_spell(_weapon) and _tool == &""
	pose.holds[false] = weapon() != &""
	pose.holds[true] = _left.visible
	if _is_bow() and _tool == &"":
		# Side-on, the bow held out and the other hand at the string.
		pose.twist = -lerpf(0.35, 0.75, drawn)
		var nocked := right * Transform3D(Basis.IDENTITY, nock() / body.scale.y)
		pose.hands[true] = _gripped(right, RiggedSquad.BOW_GRIP)
		pose.hands[false] = _gripped(nocked, RiggedSquad.RIGHT_GRIP)
		pose.holds[true] = true
		_arrow.global_transform = Transform3D((body.global_basis * right.basis).orthonormalized() * Basis.from_euler(_arrow_turn), body.global_transform * nocked.origin)
	else:
		pose.twist = clampf((right.origin.x + 0.28) * 1.3, -0.5, 0.6)
		if _left.visible:
			pose.twist += clampf((left.origin.x - 0.28) * 1.3, -0.6, 0.5)
		pose.hands[false] = _gripped(right, Transform3D(CASTING[false], Vector3.ZERO) if casts else RiggedSquad.STOCK_GRIP if _is_crossbow() and _tool == &"" else RiggedSquad.RIGHT_GRIP)
		pose.hands[true] = _gripped(left, Transform3D(CASTING[true], Vector3.ZERO) if Arms.is_spell(_off) else RiggedSquad.LEFT_GRIP)
		if _tool != &"" or arm and arm.hands == ArmData.Hands.BOTH and not casts:
			pose.hands[true] = _gripped(right * Transform3D(Basis.IDENTITY, FORE_HAND if _is_crossbow() else SECOND_HAND), RiggedSquad.LEFT_GRIP)
			if _is_crossbow() and _tool == &"":
				_arrow.global_transform = Transform3D((body.global_basis * right.basis).orthonormalized() * Basis.from_euler(BOLT_TURN).scaled(Vector3.ONE * BOLT_SIZE * body.scale.y), body.global_transform * (right * BOLT_AT))
			pose.holds[true] = true
	if is_outside() and pose.amount < 0.9:
		_arrow.hide() # The hands are elsewhere.
	if guarding and _off == Arms.SHIELD:
		pose.holds[true] = false # See ShieldUp.
	for i in 2:
		_orbs[i].global_position = body.global_transform * (pose.hands[i == 1].origin + pose.hands[i == 1].basis.y * 0.16)


## From in front of one's eyes to one's body, which looks the other way.
static func _from_eyes(held: Transform3D) -> Transform3D:
	var turned := Basis(Vector3.UP, PI)
	return Transform3D(turned * held.basis.orthonormalized(), turned * (held.origin * AT_HAND_SIZE) + AT_HAND)


## Where the hand is that holds something there in that way.
static func _gripped(held: Transform3D, grip: Transform3D) -> Transform3D:
	return held * grip.affine_inverse()


## The hands in front of one's eyes are still moved while one looks from outside, as one's body follows them.
func _show_hands(seen: bool) -> void:
	if int(seen) == _hands_seen:
		return
	_hands_seen = int(seen)
	for part: VisualInstance3D in camera.find_children("*", "GeometryInstance3D", true, false):
		if part != _arrow and part not in _orbs:
			part.layers = 1 if seen else UNSEEN_LAYER
	_gleam.light_energy = 1.3 if seen else 0.0
	_arrow.position = Vector3.ZERO
	_arrow.rotation = _arrow_turn
	for orb in _orbs:
		orb.position = ORB


## On deck, aft, rising and rolling with the hull (see [BoatMotion]).
func _stand_at_helm(boat: Unit, at: Vector3) -> void:
	var hull := boat.get_global_transform_interpolated()
	hull.origin = at
	var sway := boat.squad.transform
	var helm := _helm_of(boat.data.body_mesh) * boat.data.soldier_scale
	global_position = hull * sway * (helm + Vector3.UP * EYES)
	_jolt = _jolt.lerp(Vector3.ZERO, 1.0 - exp(-SETTLING * get_process_delta_time()))
	var tilt := hull.basis * sway.basis * hull.basis.inverse()
	camera.global_basis = tilt * Basis.from_euler(Vector3(pitch, yaw, 0) + _jolt)
	camera.fov = VIEW
	_look_from_behind(get_process_delta_time())
	_controller.rig.position = at


## Where on a hull one stands to steer: aft, on the highest floor there, such as a castle at the stern.
static func _helm_of(mesh: Mesh) -> Vector3:
	if mesh == null:
		return Vector3(0, DECK, 1.0)
	if _helms.has(mesh):
		return _helms[mesh]
	var aft := mesh.get_aabb().end.z * AFT
	var floor_y := -INF
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var up := (b - a).cross(c - a).normalized()
		if absf(up.y) < 0.8:
			continue
		var weights := Geometry3D.get_triangle_barycentric_coords(Vector3(0, 0, aft), Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z), Vector3(c.x, 0, c.z))
		if weights.x >= 0.0 and weights.y >= 0.0 and weights.z >= 0.0 and weights != Vector3.ZERO:
			var y := a.y * weights.x + b.y * weights.y + c.y * weights.z
			if y < mesh.get_aabb().end.y * 0.5:
				floor_y = maxf(floor_y, y)
	_helms[mesh] = Vector3(0, floor_y if floor_y > -INF else DECK, aft)
	return _helms[mesh]


static var _helms: Dictionary[Mesh, Vector3] = {}


## The one below oneself, which isn't drawn with the others.
func _follow_steed(at: Vector3) -> void:
	_steed.visible = unit() != null and _engine_id == 0 and unit().is_riding()
	if not _steed.visible:
		return
	if is_outside():
		_steed.hide() # It is drawn with its rider.
	var own_unit := unit()
	if own_unit.squad.is_rigged():
		_steed.hide() # So is one with bones, even if he isn't.
	_steed.mesh = own_unit.data.steed if own_unit.data.steed else Squad.HORSE
	var turn := own_unit.get_global_transform_interpolated().basis.get_euler().y
	var place := own_unit.squad.place_of(0).rotated(Vector3.UP, turn)
	_steed.global_transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * own_unit.data.soldier_scale), at + place)
	# One sits on it, wherever in the squad it goes.
	global_position += place
	_steed.set_instance_shader_parameter(&"walking", 1.0 if own_unit.mover.is_moving() else 0.0)


## A ring where the shot of an engine would land.
func _make_mark() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.86
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 4
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = CaptainMark.COLOR
	gold.no_depth_test = true
	gold.disable_fog = true
	ring.material = gold
	_mark_on_ground = MeshInstance3D.new()
	_mark_on_ground.mesh = ring
	_mark_on_ground.top_level = true
	_mark_on_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mark_on_ground)


func _show_mark() -> void:
	var shot := led().attack_in_hand() if led() else null
	_mark_on_ground.visible = shot != null and led().is_serving() and shot.projectile_speed > 0.0
	if not _mark_on_ground.visible:
		return
	var from := led().muzzle()
	var velocity := led().velocity_of(yaw, pitch, drawn if drawn > 0.0 else 1.0)
	var at := from
	var time := 0.0
	while time < CombatSystem.FLIGHT and at.y > _game.terrain.height_at(at.x, at.z):
		time += MARK_STEP
		at = from + velocity * time + Vector3.DOWN * CombatSystem.GRAVITY * time * time / 2.0
	_mark_on_ground.global_position = Vector3(at.x, maxf(_game.terrain.height_at(at.x, at.z), at.y) + 0.15, at.z)
	_mark_on_ground.scale = Vector3.ONE * maxf(shot.splash, 0.6)


func _pose(body: Unit, delta: float) -> void:
	_tool_left -= delta
	if _tool and (_tool_left <= 0.0 or drawn > 0.0 or _is_pressed(&"captain_strike") or _is_pressed(&"captain_guard") or weapon() == &""):
		_put_tool_away()
	if _caught > 0.0 and _swing >= CONTACT:
		_caught -= delta
	else:
		_swing = minf(_swing + delta / (STROKE_TIME if _tool else _swing_time(_weapon)), 1.0)
		if _swing >= 1.0:
			_caught = 0.0
	if _stroke and (_swing >= CONTACT or _tool == &""):
		_show_stroke(_stroke, _stroke_at)
		_shake(Vector3(-JOLT_HITTING, 0, JOLT_HITTING * 0.3), 0.3, 0.08)
		_caught = TOOL_CAUGHT if _tool else 0.0
		_stroke = &""
	_hand.visible = weapon() != &"" and guide == null
	_shield.visible = _hand.visible and _off == Arms.SHIELD and _tool == &""
	var poses: Array = POSES[(&"woodaxe" if _tool == HandTools.AXE else _tool) if _tool else _pose_name(_weapon)]
	var stroke := [poses[1], poses[2]] if _tool else _stroke_of(_weapon, side, false)
	var guarding := body.led() != null and body.led().is_guarding()
	var held_at := body.led().guard_side() if guarding else Swing.ANY
	var from: Array = (WARDS[held_at] if held_at != Swing.ANY else poses[3]) if guarding else poses[0]
	var place: Vector3 = (from[0] as Vector3).lerp(stroke[0][0], smoothstep(0.0, 1.0, drawn))
	var turn: Vector3 = (from[1] as Vector3).lerp(stroke[0][1], smoothstep(0.0, 1.0, drawn))
	if _is_crossbow() and _tool == &"" and _swing >= 1.0 and body.attacker.cooldown_left > 0.15:
		place = poses[3][0]
		turn = poses[3][1]
	if _swing < 1.0:
		# Out quickly, back slowly.
		var out := smoothstep(0.0, 0.35, _swing) * (1.0 - smoothstep(0.5, 1.0, _swing))
		place = place.lerp(stroke[1][0], out)
		turn = turn.lerp(stroke[1][1], out)
	var sway := Vector3(sin(_stride * 2.1) * 0.012, absf(cos(_stride * 2.1)) * 0.014, 0)
	if drawn >= LedState.POWERED and _weapon != &"" and not _aims() and not Arms.is_spell(_weapon):
		sway += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * STRAINING
	# Out hard, back easily.
	_bashing = maxf(_bashing - delta / BASH_SHOWN, 0.0)
	var punch := BASH_PUNCH * sin(pow(1.0 - _bashing, 0.6) * PI) if _bashing > 0.0 else Vector3.ZERO
	var ease := 1.0 - exp(-22.0 * delta)
	# Towards the middle, from either side.
	var hilt := punch * Vector3(-1, 1, 1) if _off != Arms.SHIELD else Vector3.ZERO
	_hand.position = _hand.position.lerp(place + sway + hilt, 1.0 if _bashing > 0.0 and hilt != Vector3.ZERO else ease)
	_hand.quaternion = _hand.quaternion.slerp(Quaternion.from_euler(turn * PI / 180.0), ease)
	_shield.position = _shield.position.lerp((SHIELD_RAISED if guarding else SHIELD_REST) + sway + punch,
			1.0 if _bashing > 0.0 else ease)
	_pose_left(delta, sway, ease)
	_glow(_orbs[0], _weapon if _tool == &"" else &"", drawn)
	_glow(_orbs[1], _off, _off_drawn)
	_arrow.visible = _aims() and _tool == &"" and body.led() != null and body.led().shots_left() > 0 and body.attacker.cooldown_left <= 0.0
	# The string follows the hand back slowly, and snaps forward at once.
	var pull := smoothstep(0.0, 1.0, drawn)
	_pull = pull if pull < _pull else lerpf(_pull, pull, 1.0 - exp(-30.0 * delta))
	_arrow.transform = Transform3D(Basis.from_euler(BOLT_TURN).scaled(Vector3.ONE * BOLT_SIZE), BOLT_AT) if _is_crossbow() else Transform3D(Basis.from_euler(_arrow_turn), nock())
	_string_hand.visible = _is_bow() and _tool == &""
	_string_hand.position = nock()
	_show_string()


## Where the arrow is nocked on the held bow, as far back as the string is pulled.
func nock() -> Vector3:
	return Vector3(0, NOCK_HEIGHT, lerpf(NOCK_REST, NOCK_DRAWN, _pull))


## The string from each tip to the nock, so that it is drawn back in a V.
func _show_string() -> void:
	if _string.is_empty():
		var thread := BoxMesh.new()
		thread.size = Vector3(0.0035, 1.0, 0.0035)
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(0.86, 0.82, 0.7)
		look.roughness = 0.9
		thread.material = look
		for i in 2:
			var half := MeshInstance3D.new()
			half.mesh = thread
			half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hand.add_child(half)
			_string.append(half)
		_hands_seen = -1
	var shown := _is_bow() and _hand.visible and _tool == &""
	var at := nock()
	for i in 2:
		var half := _string[i]
		half.visible = shown
		if not shown:
			continue
		var tip := BOW_TIP * Vector3(1, 1.0 - 2.0 * i, 1)
		var along := at - tip
		half.transform = Transform3D(Basis(Quaternion(Vector3.UP, along.normalized())) * Basis.from_scale(Vector3(1, along.length(), 1)), (tip + at) / 2.0)


## Holding a full draw too long makes the aim wander, as the arms tire, and letting go kicks the view back a little.
func _hold_bow(body: Unit, delta: float) -> void:
	if _arrows_before >= 0 and body.arrows < _arrows_before and _is_bow():
		_shake(LOOSED, 0.15, 0.06)
	_arrows_before = body.arrows
	if not _is_bow() or drawn < 1.0:
		_held_full = 0.0
		return
	_held_full += delta
	var trembling := clampf((_held_full - STEADY) / SHAKING, 0.0, 1.0) * SHAKE_MOST
	if trembling <= 0.0:
		return
	_shake_time += delta
	# Two slow waves that never quite repeat, so the aim drifts rather than shivers.
	var drift := Vector2(cos(_shake_time * 3.1) * 1.3 + cos(_shake_time * 7.7) * 0.4, sin(_shake_time * 4.3) + sin(_shake_time * 9.1) * 0.35)
	yaw += drift.x * trembling * delta * 2.0
	pitch = clampf(pitch + drift.y * trembling * delta * 2.0, -STEEPEST, STEEPEST)


## How much a full draw shakes now, from 0 to 1.
func trembling() -> float:
	return clampf((_held_full - STEADY) / SHAKING, 0.0, 1.0) if _is_bow() and drawn >= 1.0 else 0.0


func _pose_left(delta: float, sway: Vector3, ease: float) -> void:
	_left.visible = _hand.visible and Arms.find(_off) != null and _tool == &""
	if not _left.visible:
		return
	_off_swing = minf(_off_swing + delta / _swing_time(_off), 1.0)
	var poses: Array = POSES[_pose_name(_off)]
	var stroke := _stroke_of(_off, off_side, true)
	var place: Vector3 = (poses[0][0] as Vector3).lerp(stroke[0][0], smoothstep(0.0, 1.0, _off_drawn))
	var turn: Vector3 = (poses[0][1] as Vector3).lerp(stroke[0][1], smoothstep(0.0, 1.0, _off_drawn))
	if _off_swing < 1.0:
		var out := smoothstep(0.0, 0.35, _off_swing) * (1.0 - smoothstep(0.5, 1.0, _off_swing))
		place = place.lerp(stroke[1][0], out)
		turn = turn.lerp(stroke[1][1], out)
	_left.position = _left.position.lerp(place + sway, ease)
	_left.quaternion = _left.quaternion.slerp(Quaternion.from_euler(turn * PI / 180.0), ease)


## How the hand moves for a blow from there: drawn back, and at the end. The left hand is drawn in a mirror.
static func _stroke_of(kind: StringName, from: int, left: bool) -> Array:
	var poses: Array = POSES[_pose_name(kind)]
	var arm := Arms.find(kind)
	if arm == null or from == Swing.ANY or from == arm.natural(left):
		return [poses[1], poses[2]]
	if left and from in [Swing.Side.LEFT, Swing.Side.RIGHT]:
		from = Swing.Side.RIGHT if from == Swing.Side.LEFT else Swing.Side.LEFT
	return STROKES[from]


static func _pose_name(kind: StringName) -> StringName:
	return &"spell" if Arms.is_spell(kind) else Arms.model_of(kind)


## A spell shines in the hand, the more the further it is gathered, and hardly at all without the magicka for it.
func _glow(orb: MeshInstance3D, kind: StringName, gathered: float) -> void:
	var spell := Arms.find(kind).spell if Arms.find(kind) else null
	orb.visible = spell != null
	if spell == null:
		return
	var enough := _game.characters.magicka(Match.LOCAL_PLAYER) >= spell.effort
	var glow := orb.material_override as StandardMaterial3D
	glow.albedo_color = Color(spell.color, 0.95 if enough else 0.2)
	orb.scale = Vector3.ONE * (lerpf(0.55, 1.5, gathered) + sin(Time.get_ticks_msec() * 0.012) * 0.06) * (1.0 if enough else 0.6)


static func _swing_time(kind: StringName) -> float:
	var arm := Arms.find(kind)
	return arm.swing if arm else 0.34


## Sounds and splinters, where an axe or a pick comes down.
func _show_stroke(what: StringName, at: Vector3) -> void:
	var wood := what == OutlawSystem.CHOP
	Audio.play_at(&"chop" if wood else &"pick", at)
	var back := (camera.global_position - at).normalized() if mode == Mode.LEADING else Vector3.UP
	_game.debris.burst(at, 5, Debris.WOOD if wood else Debris.STONE, Vector3.ONE * 0.08, back * 1.5, 0.05)


## The axe or the pick, instead of the weapon and the shield.
func _take_tool(tool: StringName) -> void:
	_tool_left = TOOL_KEPT
	if _tool == tool:
		return
	_put_tool_away()
	_tool = tool
	if not _tools.has(tool):
		_tools[tool] = HandTools.FILES[tool].instantiate()
		for part: GeometryInstance3D in _tools[tool].find_children("*", "GeometryInstance3D", true, false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hand.add_child(_tools[tool])
		_hands_seen = -1
	_tools[tool].show()
	_hand.mesh = GRIP
	_gleam.hide()
	_hand.position = POSES[&"pick"][0][0]
	_hand.quaternion = Quaternion.from_euler(POSES[&"pick"][0][1] * PI / 180.0)


func _put_tool_away() -> void:
	if _tool == &"":
		return
	_tools[_tool].hide()
	_tool = &""
	_hand.mesh = _mesh_of(_weapon)
	_gleam.visible = Arms.find(_weapon) != null and Arms.find(_weapon).is_named
	_hand.position = POSES[_pose_name(_weapon)][0][0] + Vector3.DOWN * 0.3 # Comes back up from the belt.


## How far what is in the left hand is drawn or gathered, from 0 to 1.
func off_drawn() -> float:
	return _off_drawn


## What is in hand while one works: the axe, the pick, or empty.
func tool() -> StringName:
	return _tool


static func _mesh_of(kind: StringName) -> Mesh:
	return load("res://art/models/hands/%s.res" % _pose_name(kind))


## Puts the right things into one's hands.
func _arm(body: Unit, kind: StringName) -> void:
	_put_tool_away()
	_stroke = &""
	_weapon = kind
	_hand.mesh = _mesh_of(_weapon)
	var arm := Arms.find(kind)
	_gleam.visible = arm != null and arm.is_named
	_gleam.light_color = arm.gleam if arm else Color.WHITE
	_off = led().off_hand() if led() else Arms.NOTHING
	if Arms.find(_off):
		_left.mesh = _mesh_of(_off)
		_left.position = POSES[_pose_name(_off)][0][0] + Vector3.DOWN * 0.3
	_off_was_drawing = false
	var worn := body.worn(GearData.Slot.SHIELD)
	_worn_shield = worn.id if worn else &""
	_shield.mesh = worn.held_mesh if worn else SHIELD
	for part: MeshInstance3D in [_hand, _shield, _arrow, _left, _string_hand]:
		part.material_override = _game.get_player_material(Match.LOCAL_PLAYER)
	var skin := own_skin(body)
	for part: MeshInstance3D in [_hand, _shield, _left, _string_hand]:
		part.set_instance_shader_parameter(&"own_skin", skin)
	_hand.position = POSES[_pose_name(_weapon)][0][0]
	_shield.position = SHIELD_REST


## The skin of the one whose eyes these are, as their body up close has it (see [Features]); nothing for those
## without bones, who keep the usual skin.
static func own_skin(body: Unit) -> Color:
	if body == null or body.data.rig == null:
		return Color(0, 0, 0, 0)
	return Color(Features.roll(body.data, body.entity_id, 0).skin, 1.0)


## Draws what grows around here in full.
func _show_woods() -> void:
	if _woods_at.distance_to(_place) > WOODS_STEP:
		_woods_at = _place
		_game.forest.show_in_person(_place)
		_game.scenery.show_in_person(true)
	_undergrowth.visible = Settings.woods > 0 and Settings.scenery > 0
	_undergrowth.follow(_place)


## The same light as from above, but with a sky, and mist in the distance.
func _match_weather() -> void:
	var outside := _game.surroundings()
	_surroundings.ambient_light_color = outside.ambient_light_color
	_surroundings.ambient_light_energy = outside.ambient_light_energy * 1.35
	if unit() and unit().curse and unit().curse.is_turned():
		_surroundings.ambient_light_energy *= 1.0 + NIGHT_EYES * _game.day_night.darkness()
	var dark := _game.day_night.darkness()
	var colors := SkyColors.at(_game.day_night.hour())
	var gloom := _game.dark_lands.gloom_at(_place)
	var mist := colors.horizon.darkened(0.45 * dark).lerp(GLOOM.darkened(0.55 * dark), gloom * 0.8)
	var thick := maxf(dark, gloom * 0.75)
	_surroundings.fog_depth_end = lerpf(MIST_REACH, NIGHT_MIST_REACH, thick)
	_surroundings.fog_density = lerpf(MIST, NIGHT_MIST, thick)
	_surroundings.fog_light_color = mist
	_surroundings.background_color = mist
	var sun := _game.day_night.sun_direction()
	RenderingServer.global_shader_parameter_set(&"sunward", _game.day_night.light_direction())
	if _undergrowth:
		_undergrowth.set_beams(BEAMS * (1.0 - dark * 0.8), colors.light)
	var hours := _game.time_played / DayNight.DAY_LENGTH * 24.0
	var cover := lerpf(LEAST_CLOUDS, MOST_CLOUDS, sin(hours * 0.37) * 0.5 + 0.5)
	cover = lerpf(cover, 1.0, gloom)
	for parameter: Array in [[&"zenith", colors.zenith.lerp(mist.darkened(0.3), gloom * 0.7)], [&"horizon", mist], [&"glow", colors.glow], [&"to_sun", sun], [&"dark", dark], [&"cover", cover],
			[&"lit", colors.lit], [&"shaded", colors.shaded], [&"sun_color", colors.light]]:
		(_sky.material_override as ShaderMaterial).set_shader_parameter(parameter[0], parameter[1])


func _mark(body: Unit, layer: int) -> void:
	for part: VisualInstance3D in [body.get_node("HealthBar"), body.get_node("RankBadge"), body.get_node("Selectable")]:
		part.layers = layer


func _leave_body() -> void:
	_engine_id = 0
	_helm_id = 0
	_landing = 0
	_room = null
	_torch.hide()
	_passing = false
	_show_outdoors(true)
	var body := _game.entities.get_unit(unit_id)
	if body:
		body.squad.hide_first(false)
		body.squad.turn_leader(0.0)
		if body.squad.rig():
			body.squad.rig().lead(false, false)
			if not body.data.can_gather():
				body.squad.rig().hold(&"")
			if body.squad.rig().led_pose():
				body.squad.rig().led_pose().amount = 0.0
				body.squad.rig().led_pose().gaze = Vector2.ZERO
		_mark(body, 1)
	unit_id = 0
	hide()
	RenderingServer.global_shader_parameter_set(&"fog_floor", 0.0)
	RenderingServer.global_shader_parameter_set(&"tall", 0.0)
	_game.day_night.set_shadow_splits(false)
	Settings.show_close(false)
	if _vista:
		_vista.visible = _vista == _game.vista
	if _undergrowth:
		_undergrowth.hide()
	_game.forest.show_from_above()
	_game.scenery.show_in_person(false)
	_controller.rig.take_view()


# Falling ----------------------------------------------------------------------------------------

func _fall() -> void:
	_leave_body()
	if _game.outlaw.active: # That was the last one.
		mode = Mode.AWAY
		_controller.captain_changed()
		return
	_game.commands.submit(FallCommand.new(Match.LOCAL_PLAYER))
	mode = Mode.FALLEN
	heir = 0
	_controller.captain_changed()
	Audio.play(&"defeat", -6.0)
	if not _find_heirs():
		let_go()
		EventBus.notice.emit(Match.LOCAL_PLAYER, "You fell, and there is no soldier left to be")
		return
	_controller.rig.look_at_point(_game.interiors.outside(heirs[0].global_position))


func _find_heirs() -> bool:
	heirs = _game.entities.units_of(Match.LOCAL_PLAYER).filter(func(u: Unit) -> bool: return u.data.can_be_led())
	heirs.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.global_position.distance_squared_to(_place) < b.global_position.distance_squared_to(_place))
	return not heirs.is_empty()


func _choose_heir(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	var is_key := event is InputEventKey
	var step := (int(event.is_action(&"build_next") or (is_key and event.is_action(&"cam_right")))
			- int(event.is_action(&"build_prev") or (is_key and event.is_action(&"cam_left"))))
	if event.is_action(&"cancel") or event.is_action(&"pause") or event.is_action(&"demolish"):
		let_go()
	elif step != 0 or event.is_action(&"select") or event.is_action(&"lead"):
		var before := _current_heir()
		if not _find_heirs():
			let_go()
			return
		# They move and die while one hesitates.
		heir = posmod(maxi(heirs.find(before), 0) + step, heirs.size())
		if step == 0:
			take_over(heirs[heir])
		else:
			_controller.rig.look_at_point(_game.interiors.outside(heirs[heir].global_position))


func _current_heir() -> Unit:
	return heirs[heir] if heir < heirs.size() and is_instance_valid(heirs[heir]) else null


## For the HUD, e.g. "4 Spearmen of 6, Sergeant".
func describe_heir() -> String:
	var next := _current_heir()
	if next == null:
		return ""
	next.squad.introduce(_game.faction_of(next.owner_id))
	return "%s %s, %s, %d of %d left" % [next.squad.rank_name(), next.squad.names[0], next.data.display_name, next.squad.alive, next.squad.size]
