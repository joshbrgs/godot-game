class_name House
extends RefCounted
## What is left of every realm the player ever ruled: who they were, how long they lasted and what they did. All of it together is the
## renown of their house, which goes on from match to match, and earns heirlooms for whoever sets out next. See [LegacySystem].

## Renown from which on the house is called that, and what it can then send along with a new realm: [id, name, what it does].
const STEPS: Array[Array] = [
	[0, "An unknown house", &"", "Nothing", "Whoever sets out takes what is on the wagons, and nothing else"],
	[40, "A house with a name", &"map", "An old map", "The ways into the three nearest mines and temples are on it"],
	[110, "A respected house", &"veterans", "Old soldiers", "Your first soldiers have fought before, and have a rank"],
	[220, "A noble house", &"chest", "A full chest", "200 gold, 100 wood and 100 food more to begin with"],
	[380, "A famous house", &"blade", "The sword above the hearth", "A weapon with a name, for your first soldiers"],
	[600, "A house of legend", &"wagon", "A fourth wagon", "One caravan more: enough for a village right beside the first keep"],
]
const MOST_KEPT := 60

static var path := "user://house.json"


## Newest first. Each has an id, a people, a leader, days, points, deeds and how it ended.
static func realms() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if FileAccess.file_exists(path):
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if read is Dictionary and read.get("realms") is Array:
			for each: Variant in read.realms:
				if each is Dictionary and each.has("id") and each.get("points") is float:
					found.append(each)
	return found


static func renown() -> int:
	return realms().reduce(func(sum: int, each: Dictionary) -> int: return sum + int(each.points), 0)


## Enters a realm, or what has become of it since. What it was once known for it is always known for, even if an older save of it
## is played on.
static func enter(realm: Dictionary) -> void:
	var all := realms()
	if all.is_empty() and FileAccess.file_exists(path) and FileAccess.get_file_as_string(path).length() > 20:
		DirAccess.rename_absolute(path, path + ".unreadable") # Somebody may still save what is in there.
	for each in all:
		if each.id == realm.id:
			realm.points = maxi(realm.points, int(each.points))
			all.erase(each)
			break
	all.push_front(realm)
	# The least of the oldest make room, and leave what they earned to the next.
	while all.size() > MOST_KEPT:
		var last: Dictionary = all.pop_back()
		all[-1].points = int(all[-1].points) + int(last.points)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({version = 1, realms = all}, "\t"))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)


## Which of [constant STEPS] that much renown is.
static func step(points: int) -> int:
	var reached := 0
	for i in STEPS.size():
		if points >= STEPS[i][0]:
			reached = i
	return reached


static func title(points: int) -> String:
	return STEPS[step(points)][1]


static func has_heirloom(id: StringName, points: int) -> bool:
	return STEPS.slice(0, step(points) + 1).any(func(each: Array) -> bool: return each[2] == id)
