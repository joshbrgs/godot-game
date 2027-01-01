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

const SUN := Color(1.0, 0.93, 0.79)
const LOW_SUN := Color(1.0, 0.6, 0.42)
const MOON := Color(0.66, 0.72, 1.0)
const DAY_SKY := Color(0.66, 0.68, 0.86)
const LOW_SKY := Color(0.58, 0.42, 0.72)
## The light of the sky in the shade, by day and by night: enough that walls out of the sun keep their colour, which
## ambient occlusion then takes away again where light could not reach.
const AMBIENT_DAY := 0.52
const AMBIENT_NIGHT := 0.6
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


## Towards the sun, or towards the moon at night. It looks lower in the morning and evening than its light falls,
## since shadows would get too long.
func sun_direction() -> Vector3:
	var from_noon := clampf(absf(hour() - 12.5) / 7.5, 0.0, 1.0) * (1.0 - darkness())
	var towards := _sun.global_basis.z
	return Vector3(towards.x, towards.y * (1.0 - 0.8 * from_noon * from_noon), towards.z).normalized()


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
	# Warm and low when it is half dark, the moon after that.
	var low := 1.0 - absf(dark * 2.0 - 1.0)
	_sun.light_color = SUN.lerp(MOON, dark).lerp(LOW_SUN, low * 0.75)
	_sun.light_energy = lerpf(1.1, 0.85, dark) + low * 0.15
	# Shadows wander during the day. The moon stands where the sun does at noon.
	var turn := clampf((hour() - 12.5) / 7.5, -1.0, 1.0) * (1.0 - dark)
	_sun.basis = Basis(Vector3.UP, -turn * 0.7) * _noon
	_environment.ambient_light_color = DAY_SKY.lerp(NIGHT_SKY, dark).lerp(LOW_SKY, low * 0.7)
	_environment.ambient_light_energy = lerpf(AMBIENT_DAY, AMBIENT_NIGHT, dark)
	_environment.fog_light_color = _fog_color.lerp(NIGHT_SKY.darkened(0.2), dark).lerp(LOW_SKY, low * 0.6)
	_environment.background_color = _background.lerp(Color(0.02, 0.03, 0.06), dark)
	RenderingServer.global_shader_parameter_set(&"night", 1.0 if indoors else dark)
