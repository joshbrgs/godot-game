class_name SkyColors
extends RefCounted
## What the sky and the light look like through the day: grey and rose before sunrise, gold in the morning, clear at noon,
## orange as the sun goes down and violet for a while after that. See [DayNight] and [Captain].

## By the hour: the sky above, the sky over the land (and the mist), how it glows towards the sun, clouds in the light and
## in the shade, the light itself, and the light in the shadows.
const KEYS: Array[Array] = [
	[3.6, "0d1033", "54509a", "54509a", "4a4c8c", "23265a", "a8b8ff", "6b6eb8"],
	[4.8, "262c68", "9a70b2", "e88fa4", "a87ab4", "4a4488", "a890d8", "7d6cb8"],
	[5.8, "5582c6", "f4b6a4", "ffb976", "ffc6a8", "ab86ba", "ffae74", "b394bc"],
	[7.4, "4886d4", "e6d6d2", "ffdfa6", "fff0da", "b2b6dc", "ffdca6", "aeb0cc"],
	[9.5, "3f7cc8", "b2d2e6", "fff0cc", "fffaf0", "a8bde0", "ffeeca", "abb4cc"],
	[16.0, "3f7cc8", "b2d2e6", "fff0cc", "fffaf0", "a8bde0", "ffeeca", "abb4cc"],
	[17.8, "4c7ac0", "f3d0a4", "ffc468", "ffe2b2", "b29cc2", "ffc684", "b6a2bc"],
	[19.0, "54509c", "f08e70", "ff8848", "ffa07a", "8a5a92", "ff925c", "a07cb4"],
	[20.0, "2c2b6e", "a8629e", "e4748a", "a464a2", "463c7a", "9f86d8", "7d6cb8"],
	[21.2, "0d1033", "54509a", "54509a", "4a4c8c", "23265a", "a8b8ff", "6b6eb8"],
]

var zenith := Color.BLACK
var horizon := Color.BLACK
var glow := Color.BLACK
var lit := Color.BLACK
var shaded := Color.BLACK
var light := Color.WHITE
var shade := Color.WHITE


## From 0 to 24.
static func at(hour: float) -> SkyColors:
	var before := KEYS[-1]
	var after := KEYS[0]
	for i in KEYS.size() - 1:
		if hour >= KEYS[i][0] and hour < KEYS[i + 1][0]:
			before = KEYS[i]
			after = KEYS[i + 1]
	var share := 0.0
	if before != KEYS[-1]:
		share = smoothstep(before[0], after[0], hour)
	var found := SkyColors.new()
	var names: Array[StringName] = [&"zenith", &"horizon", &"glow", &"lit", &"shaded", &"light", &"shade"]
	for i in names.size():
		found.set(names[i], Color(before[i + 1] as String).lerp(Color(after[i + 1] as String), share))
	return found
