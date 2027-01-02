class_name MatchSettings
extends RefCounted
## What the start menu chose for a generated match.

const SIZES: Dictionary[String, int] = {
	"Small (about 90 minutes)": 256,
	"Medium (an evening)": 512,
	"Large (several evenings)": 768,
	"Huge (days)": 1024,
	"Vast (a week)": 1536,
	"Endless (weeks)": 2048,
	"Boundless (months)": 3072,
}
## Per player, by map size.
const POPULATION_LIMITS: Dictionary[int, int] = {256: 80, 512: 120, 768: 160, 1024: 200, 1536: 240, 2048: 240, 3072: 280}
const MAX_OPPONENTS := 5
## How long nobody makes war on anybody while the land is settled, in days by map size; see [method DiplomacySystem.begin_peace].
enum Start { QUICK, WANDERER }
enum Sieging { SHORT, LONG }
enum Peace { NONE, SHORT, LONG }
const PEACE_DAYS: Dictionary[int, int] = {256: 1, 512: 2, 768: 3, 1024: 4, 1536: 5, 2048: 6, 3072: 7}
## Files in data/factions, in the order of the menu.
const FACTIONS: Array[StringName] = [
	&"empire", &"vikingr", &"elves", &"dwarves",
]
## Not to be met for now, but all that they are is still in data/factions, and matches saved with them go on.
const RESTING: Array[StringName] = [&"orcs", &"goblins"]

## Used by the next match that starts.
static var current := MatchSettings.new()
## Everyone begins with a keep and a small army rather than on the road. For tests.
static var settled := false
## Whether a new match begins with the road there; see [Opening]. Only the menu asks for that.
static var opening := false

var size := 512
var opponents := 1
var difficulty := AiPlayer.Difficulty.NORMAL
var map_seed := 1
## Everyone on an isle of their own, rather than fords to walk through.
var isles := false
## With plateaus, waterfalls and canyons. Matches saved before there were any go on without.
var land := true
## With beaches, sea and mountains around the land, rather than just an edge. The same goes for these.
var coast := true
## With the vampires' country on it; see [DarkLands]. The same goes for that.
var gloom := true
## With swamps; see [Swamps]. The same goes for those.
var bogs := true
## Players whose land has an inlet of the sea up to where they begin; see [member Faction.by_the_water].
var bays: PackedInt32Array = []
var nights := NightRaids.Danger.NORMAL
var curses := CurseSystem.Spread.RARE
var peace := Peace.SHORT
## Whether keeps hold out for days; see [Sieges].
var sieges := Sieging.LONG
## How the player begins; see [WandererSystem] for the long way.
var start := Start.QUICK
## Whether the menu has suggested one yet.
static var suggested := false
## What the player's house sends along; see [House].
var heirloom := &""
## The player's own.
var faction := FACTIONS[0]


func save_state() -> Dictionary:
	return {size = size, opponents = opponents, difficulty = difficulty, map_seed = map_seed, nights = nights, faction = faction, isles = isles, land = land, coast = coast, gloom = gloom, bogs = bogs, bays = bays, curses = curses, peace = peace, heirloom = heirloom, sieges = sieges, start = start}


func load_state(state: Dictionary) -> void:
	size = state.size
	opponents = state.opponents
	difficulty = state.difficulty
	map_seed = state.map_seed
	nights = state.nights
	isles = state.get("isles", false)
	land = state.get("land", false)
	coast = state.get("coast", false)
	gloom = state.get("gloom", false)
	bogs = state.get("bogs", false)
	bays = state.get("bays", PackedInt32Array())
	curses = state.get("curses", CurseSystem.Spread.RARE)
	peace = state.get("peace", Peace.NONE)
	heirloom = state.get("heirloom", &"")
	start = state.get("start", Start.QUICK)
	sieges = state.get("sieges", Sieging.SHORT)
	faction = state.get("faction", FACTIONS[0])


func peace_days() -> int:
	return PEACE_DAYS.get(size, 2) * peace


## Draws who everyone is, for a new match, and gives a bay to those who live by the water.
func find_bays() -> void:
	bays.clear()
	var drawn := draw_factions(opponents + 1)
	for i in drawn.size():
		if coast and load_faction(drawn[i]).by_the_water:
			bays.append(i)


## Who everyone is. Opponents are of other factions as long as there are any left; which ones depends on the map.
func draw_factions(count: int) -> Array[StringName]:
	var others := FACTIONS.filter(func(id: StringName) -> bool: return id != faction)
	var first := map_seed % others.size()
	others = others.slice(first) + others.slice(0, first) + [faction]
	var drawn: Array[StringName] = [faction]
	for i in count - 1:
		drawn.append(others[i % others.size()])
	return drawn


static func load_faction(id: StringName) -> Faction:
	return load("res://data/factions/%s.tres" % id)
