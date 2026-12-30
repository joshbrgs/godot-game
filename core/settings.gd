extends Node
## Autoload. What the player prefers on this computer, whatever the match.

signal changed

const FILE := "user://settings.cfg"
const SECTION := "settings"
const RENDER_SCALES: PackedFloat32Array = [0.5, 0.67, 0.8, 1.0]
const VOLUMES: PackedFloat32Array = [0.0, 0.25, 0.5, 0.75, 1.0]
const CAMERA_SPEEDS: PackedFloat32Array = [0.6, 1.0, 1.5, 2.0]
## What [member effects] may be: from glow alone up to light that bounces off everything around, in person.
const EFFECTS: PackedStringArray = ["Low", "Medium", "High", "Ultra"]
## What [member smooth_edges] may be. Temporal is the smoothest, but smears what moves fast.
const SMOOTHING: PackedStringArray = ["Off", "2x", "4x", "Temporal"]
## By [member effects]: how big the map of the sun's shadows is, in texels.
const SHADOW_SIZES: PackedInt32Array = [2048, 4096, 4096, 8192]

## How much light the picture takes in, under AgX, which keeps the middle tones far darker than Filmic did. In person,
## a little more, as eyes open in the shade of streets and rooms.
const EXPOSURE := 1.9
const EXPOSURE_IN_PERSON := 2.0
## What models and the ground are painted with: as drawn from above, and four times finer for up close, where one
## is near enough to see it. See tools/build_textures.gd.
const SURFACES := ["res://art/textures/surfaces.png", "res://art/textures/surfaces_hd.png"]
const GROUND := ["res://art/textures/ground.png", "res://art/textures/ground_hd.png"]

## When the pictures change between the two, for what holds its own: the ground and the vista.
signal detail_changed

## Indices into the choices that the settings page offers.
var fullscreen := 0
var vsync := 1
var render_scale := 3
## Index into [constant SMOOTHING].
var smooth_edges := 1
var shadows := 1
## Index into [constant EFFECTS].
var effects := 2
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


var _close := false
var _shown_sharp: Variant = null
var _loaded: Dictionary[String, TextureLayered] = {}

func _ready() -> void:
	_apply_textures()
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
	effects = clampi(effects, 0, EFFECTS.size() - 1)
	smooth_edges = clampi(smooth_edges, 0, SMOOTHING.size() - 1)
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
		dress(surroundings.environment, false)
	apply.call()
	changed.connect(apply)
	sun.tree_exiting.connect(func() -> void: changed.disconnect(apply))


## Turns on what [member effects] asks for in [param surroundings]. In person, one is close enough to things for
## light that bounces, reflections and light falling through the mist to be worth what they cost.
func dress(surroundings: Environment, in_person: bool) -> void:
	# AgX: bright sun and fire roll off to white the way film does instead of clipping, and colours stay true in the
	# shade, which the old Filmic curve muddied. Costs nothing, so at every level.
	surroundings.tonemap_mode = Environment.TONE_MAPPER_AGX
	surroundings.tonemap_exposure = EXPOSURE_IN_PERSON if in_person else EXPOSURE
	surroundings.tonemap_agx_white = 10.0
	surroundings.tonemap_agx_contrast = 1.5
	# AgX leans grey; this gives back the colour of thatch and painted shutters.
	surroundings.adjustment_enabled = true
	surroundings.adjustment_saturation = 1.3
	surroundings.glow_enabled = effects > 0
	surroundings.glow_intensity = 0.35 if effects < 2 else 0.45
	surroundings.glow_bloom = 0.04
	# Where things meet, and in the corners of rooms.
	surroundings.ssao_enabled = effects >= 1
	surroundings.ssao_radius = 1.2 if in_person else 3.5
	surroundings.ssao_intensity = 2.2 if in_person else 3.0
	surroundings.ssao_power = 1.5
	surroundings.ssao_detail = 0.8
	# Some of it in sunlight too, so that buildings sit on the ground and eaves shade the walls under them.
	surroundings.ssao_light_affect = 0.35
	surroundings.ssil_enabled = in_person and effects >= 2
	surroundings.ssil_radius = 4.0
	surroundings.ssil_intensity = 0.8
	surroundings.ssr_enabled = in_person and effects >= 2
	surroundings.ssr_max_steps = 48 if effects < 3 else 96
	surroundings.ssr_fade_in = 0.15
	surroundings.ssr_fade_out = 2.0
	surroundings.ssr_depth_tolerance = 0.4
	# Shafts of light through the mist, and haze around every flame.
	surroundings.volumetric_fog_enabled = in_person and effects >= 2
	surroundings.volumetric_fog_density = 0.006
	surroundings.volumetric_fog_albedo = Color(0.9, 0.92, 0.96)
	surroundings.volumetric_fog_anisotropy = 0.55
	surroundings.volumetric_fog_length = 96.0
	surroundings.volumetric_fog_detail_spread = 2.0
	surroundings.volumetric_fog_ambient_inject = 0.3
	surroundings.volumetric_fog_sky_affect = 0.0
	surroundings.volumetric_fog_temporal_reprojection_enabled = true
	# Light that bounces off the ground and walls onto everything else.
	surroundings.sdfgi_enabled = in_person and effects >= 3
	surroundings.sdfgi_use_occlusion = true
	surroundings.sdfgi_cascades = 4
	surroundings.sdfgi_min_cell_size = 0.25
	surroundings.sdfgi_energy = 0.8
	surroundings.sdfgi_bounce_feedback = 0.4


func _apply_to_window() -> void:
	RenderingServer.global_shader_parameter_set(&"surfaces_shown", textures > 0)
	var window := get_window()
	window.scaling_3d_scale = RENDER_SCALES[render_scale]
	window.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_DISABLED][smooth_edges]
	window.use_taa = smooth_edges == 3
	window.use_debanding = effects >= 1
	window.mesh_lod_threshold = 2.0 if effects == 0 else 1.0
	_apply_quality()
	_apply_textures()
	if DisplayServer.get_name() == "headless":
		return
	var wanted := Window.MODE_FULLSCREEN if fullscreen > 0 else Window.MODE_WINDOWED
	if (window.mode == Window.MODE_FULLSCREEN) != (fullscreen > 0):
		window.mode = wanted
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync > 0 else DisplayServer.VSYNC_DISABLED)


## Up close, as one is in person, the finer pictures, unless effects are Low; from above, the plain ones, so that
## looking over a whole town costs no more than it did. They are loaded the first time they are wanted.
func show_close(close: bool) -> void:
	if close != _close:
		_close = close
		_apply_textures()


func ground_texture() -> TextureLayered:
	return _texture(GROUND)


func _apply_textures() -> void:
	var sharp := _sharp()
	if sharp == _shown_sharp:
		return
	_shown_sharp = sharp
	RenderingServer.global_shader_parameter_set(&"surfaces", _texture(SURFACES))
	detail_changed.emit()


func _sharp() -> bool:
	return _close and effects >= 1 and textures > 0 and ResourceLoader.exists(SURFACES[1]) and ResourceLoader.exists(GROUND[1])


func _texture(paths: Array) -> TextureLayered:
	var path: String = paths[int(_sharp())]
	if not _loaded.has(path):
		_loaded[path] = load(path)
	return _loaded[path]


## How finely shadows, shade and mist are worked out.
func _apply_quality() -> void:
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZES[effects], true)
	var soft: Array[RenderingServer.ShadowQuality] = [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
			RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH]
	RenderingServer.directional_soft_shadow_filter_set_quality(soft[effects])
	RenderingServer.positional_soft_shadow_filter_set_quality(soft[effects])
	var shade: Array[RenderingServer.EnvironmentSSAOQuality] = [RenderingServer.ENV_SSAO_QUALITY_VERY_LOW,
			RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH]
	RenderingServer.environment_set_ssao_quality(shade[effects], effects < 3, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW if effects < 3
			else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_volumetric_fog_volume_size(64 if effects < 3 else 128, 64 if effects < 3 else 128)
	RenderingServer.environment_set_ssr_roughness_quality(RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_LOW if effects < 3
			else RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_MEDIUM)


func _keys() -> PackedStringArray:
	return ["fullscreen", "vsync", "render_scale", "smooth_edges", "shadows", "effects", "scenery", "woods", "textures", "volume", "music", "effects_volume", "constant_music", "chatter", "drag_map", "camera_speed", "edge_scroll", "shake", "alone", "hit_boxes", "aimed_guard", "play_log", "lessons", "longest_alone"]
