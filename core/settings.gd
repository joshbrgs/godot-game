extends Node
## Autoload. What the player prefers on this computer, whatever the match.

signal changed

const FILE := "user://settings.cfg"
const SECTION := "settings"
const RENDER_SCALES: PackedFloat32Array = [0.5, 0.67, 0.8, 1.0]
const VOLUMES: PackedFloat32Array = [0.0, 0.25, 0.5, 0.75, 1.0]
const CAMERA_SPEEDS: PackedFloat32Array = [0.6, 1.0, 1.5, 2.0]

## Indices into the choices that the settings page offers.
var fullscreen := 0
var vsync := 1
var render_scale := 3
var smooth_edges := 1
var shadows := 1
var effects := 1
var scenery := 1
## In first person: the simple woods, or full ones with less or more of everything.
var woods := 2
var textures := 1
var volume := 4
var music := 2
var effects_volume := 4
## Whether music goes on all the time, rather than now and then, and whether every order makes a sound.
var constant_music := 0
var chatter := 0
## Whether dragging with the left button moves the map. If not, it draws a box, as it does with Shift.
var drag_map := 1
var camera_speed := 1
var edge_scroll := 1
## Whether the view jolts in a fight, and the gamepad rumbles.
var shake := 1
## Whether one goes on without one's squad in person, and sees what blades and bodies are to the game.
var alone := 1
var hit_boxes := 0
## Whether a weapon is held up on one side, where one flicks, rather than everywhere a little.
var aimed_guard := 1
## See [PlayLog].
var play_log := 1
## Whether a new match explains the basics. Turns itself off after the last lesson.
var lessons := 1
## Not a choice, but worth remembering: the longest that anybody lasted alone, in tenths of a day. See [OutlawSystem].
var longest_alone := 0


func _ready() -> void:
	RenderingServer.global_shader_parameter_set(&"surfaces", load("res://art/textures/surfaces.png"))
	# In a browser, the mouse is often at the edge only because it is outside of the page.
	edge_scroll = 0 if OS.has_feature("web") else 1
	woods = 1 if OS.has_feature("web") else 2
	play_log = 0 if OS.has_feature("web") else 1
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		for key in _keys():
			var value: Variant = file.get_value(SECTION, key, get(key))
			if value is int:
				set(key, value)
	render_scale = clampi(render_scale, 0, RENDER_SCALES.size() - 1)
	woods = clampi(woods, 0, 2)
	camera_speed = clampi(camera_speed, 0, CAMERA_SPEEDS.size() - 1)
	for key: String in ["volume", "music", "effects_volume"]:
		set(key, clampi(get(key), 0, VOLUMES.size() - 1))
	_apply_to_window()


func change(key: StringName, value: int) -> void:
	set(key, value)
	_apply_to_window()
	changed.emit()
	var file := ConfigFile.new()
	for each in _keys():
		file.set_value(SECTION, each, get(each))
	file.save(FILE)


## Call from a scene's root with its light and surroundings; keeps them up to date.
func follow(sun: DirectionalLight3D, surroundings: WorldEnvironment) -> void:
	var apply := func() -> void:
		sun.shadow_enabled = shadows > 0
		surroundings.environment.glow_enabled = effects > 0
	apply.call()
	changed.connect(apply)
	sun.tree_exiting.connect(func() -> void: changed.disconnect(apply))


func _apply_to_window() -> void:
	RenderingServer.global_shader_parameter_set(&"surfaces_shown", textures > 0)
	var window := get_window()
	window.scaling_3d_scale = RENDER_SCALES[render_scale]
	window.msaa_3d = Viewport.MSAA_2X if smooth_edges > 0 else Viewport.MSAA_DISABLED
	if DisplayServer.get_name() == "headless":
		return
	var wanted := Window.MODE_FULLSCREEN if fullscreen > 0 else Window.MODE_WINDOWED
	if (window.mode == Window.MODE_FULLSCREEN) != (fullscreen > 0):
		window.mode = wanted
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync > 0 else DisplayServer.VSYNC_DISABLED)


func _keys() -> PackedStringArray:
	return ["fullscreen", "vsync", "render_scale", "smooth_edges", "shadows", "effects", "scenery", "woods", "textures", "volume", "music", "effects_volume", "constant_music", "chatter", "drag_map", "camera_speed", "edge_scroll", "shake", "alone", "hit_boxes", "aimed_guard", "play_log", "lessons", "longest_alone"]
