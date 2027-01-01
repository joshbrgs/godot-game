class_name DayNight
extends Node
## The time of day, which follows from how long the match has run. Darkens the world and shortens
## everybody's view at night. [NightRaids] sends out what comes with it.

signal night_fell
signal day_broke

## Seconds from one morning to the next.
const DAY_LENGTH := 720.0
const FULL_MOON := 4
const FIRST_HOUR := 7.0
const DUSK := 20.0
const DAWN := 5.0
## Hours that getting dark or light takes.
const TWILIGHT := 1.5
## How far everyone sees at night, compared to the day. Must stay further than units notice enemies.
const NIGHT_VISION := 0.78
## How far shadows reach in person, and from above.
const NEAR_SHADOWS := 200.0
const FAR_SHADOWS := 110.0

## The sun rises and sets so far to each side of where it is at noon, in radians. Its light never falls lower than this
## share of its height at noon, since shadows would get too long.
const RISING := 1.15
const LOWEST_LIGHT := 0.34
## How much of its light is left while the sun has just gone and the moon isn't there yet.
const BETWEEN := 0.3
## The light of the sky in the shade, by day and by night: enough that walls out of the sun keep their colour, which
## ambient occlusion then takes away again where light could not reach.
const AMBIENT_DAY := 0.52
const AMBIENT_NIGHT := 0.4
## Of the moon.
const MOONLIGHT := 0.62
const NIGHT_SKY := Color(0.42, 0.43, 0.72)

## Whether the player looks at a room from the inside: no sun there, and every flame shines.
var indoors := false

var _game: Match
var _sun: DirectionalLight3D
var _environment: Environment
var _noon: Basis
var _was_night := false
var _fog_color: Color
var _background: Color


func setup(game: Match, sun: DirectionalLight3D, surroundings: WorldEnvironment) -> void:
	_game = game
	_sun = sun
	_noon = sun.basis
	# Matches would otherwise share the one in the scene file.
	surroundings.environment = surroundings.environment.duplicate()
	_environment = surroundings.environment
	_fog_color = _environment.fog_light_color
	_background = _environment.background_color
	_was_night = is_night()
	_update_light()


## Call after loading a match, so that it doesn't count as nightfall.
func sync() -> void:
	_was_night = is_night()


## From 0 to 24.
func hour() -> float:
	return fposmod(FIRST_HOUR + _game.time_played / DAY_LENGTH * 24.0, 24.0)


## The first is 1.
func day() -> int:
	return int((FIRST_HOUR + _game.time_played / DAY_LENGTH * 24.0) / 24.0) + 1


## Counts nights that have begun. The one after the first day is 1.
func night() -> int:
	return int((FIRST_HOUR + _game.time_played / DAY_LENGTH * 24.0 + 24.0 - DUSK) / 24.0)


func is_night() -> bool:
	return hour() >= DUSK or hour() < DAWN


## Every fourth night.
func is_full_moon() -> bool:
	return night() % FULL_MOON == 0


## From 0 by day to 1 in the night.
func darkness() -> float:
	var now := hour()
	if now > 12.0:
		return smoothstep(DUSK - TWILIGHT, DUSK + TWILIGHT / 2.0, now)
	return 1.0 - smoothstep(DAWN - TWILIGHT / 2.0, DAWN + TWILIGHT, now)


## What to multiply how far units and buildings see by.
func vision() -> float:
	# In steps, since PlayerVision keeps a circle for every radius.
	return snappedf(lerpf(1.0, NIGHT_VISION, darkness()), 0.02)


## Towards the sun, or towards the moon at night. Each is below the land while it is half dark, when they change places.
func sun_direction() -> Vector3:
	return _towards(0.0)


## Of whichever is up, its height at least that share of how high it gets.
func _towards(lowest: float) -> Vector3:
	var dark := darkness()
	var noon := _noon.z
	var turn := clampf((hour() - 12.5) / 7.1, -1.0, 1.0) # Sets when it is half dark.
	var height := 1.0 - pow(absf(turn), 2.2)
	if dark > 0.5:
		turn = (1.0 - dark) * (-2.0 if hour() > 12.0 else 2.0) # The moon rises where the sun did.
		height = smoothstep(0.5, 1.0, dark)
	elif dark > 0.0:
		height = minf(height, 0.3 * (0.5 - dark) * 2.0) - 0.06 * smoothstep(0.3, 0.5, dark)
	height = maxf(height, lowest)
	var flat := (noon * Vector3(1, 0, 1)).rotated(Vector3.UP, -turn * RISING)
	return (flat + Vector3.UP * noon.y * height).normalized()


## Where the light comes from that casts shadows.
func light_direction() -> Vector3:
	return _sun.global_basis.z


## Several maps for the shadows, the sharpest for what is close, or a single one for all that can be seen from above.
func set_shadow_splits(near_and_far: bool) -> void:
	var fine := Settings.effects >= 2
	_sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_ORTHOGONAL if not near_and_far
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if fine else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	_sun.directional_shadow_max_distance = (NEAR_SHADOWS if fine else NEAR_SHADOWS * 0.6) if near_and_far else FAR_SHADOWS
	_sun.directional_shadow_blend_splits = fine
	# In person the nearest map covers only a few metres, so that beams, sills and the folds of thatch cast shadows of
	# their own; with the most effects the sun is a disc rather than a point, and shadows soften the further they fall.
	_sun.directional_shadow_split_1 = 0.025 if near_and_far else 0.1
	_sun.directional_shadow_split_2 = 0.08 if near_and_far else 0.2
	_sun.directional_shadow_split_3 = 0.3 if near_and_far else 0.5
	_sun.shadow_normal_bias = 0.6 if near_and_far else 1.0
	_sun.light_angular_distance = 0.6 if near_and_far and Settings.effects >= 3 else 0.0


func describe() -> String:
	return "Day %d, %02d:%02d" % [day(), int(hour()), int(fmod(hour(), 1.0) * 6.0) * 10]


func _physics_process(_delta: float) -> void:
	if is_night() != _was_night:
		_was_night = is_night()
		if _was_night:
			night_fell.emit()
		else:
			day_broke.emit()


func _process(_delta: float) -> void:
	_update_light()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"night", 0.0) # For whatever is shown next.


func _update_light() -> void:
	var dark := darkness()
	_sun.visible = not indoors
	var colors := SkyColors.at(hour())
	_sun.light_color = colors.light
	# Nearly gone while the sun and the moon change places, so that nobody sees the shadows jump.
	_sun.light_energy = lerpf(1.15, MOONLIGHT, dark) * lerpf(BETWEEN, 1.0, smoothstep(0.0, 0.6, absf(dark * 2.0 - 1.0)))
	_sun.basis = Basis.looking_at(-_towards(LOWEST_LIGHT))
	_environment.ambient_light_color = colors.shade
	_environment.ambient_light_energy = lerpf(AMBIENT_DAY, AMBIENT_NIGHT, dark)
	_environment.fog_light_color = _fog_color.lerp(NIGHT_SKY.darkened(0.2), dark).lerp(colors.horizon, 0.5)
	_environment.background_color = _background.lerp(Color(0.02, 0.03, 0.06), dark)
	RenderingServer.global_shader_parameter_set(&"night", 1.0 if indoors else dark)
