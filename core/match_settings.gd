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
}
## Per player, by map size.
const POPULATION_LIMITS: Dictionary[int, int] = {256: 80, 512: 120, 768: 160, 1024: 200, 1536: 240, 2048: 240}
const MAX_OPPONENTS := 5

## Used by the next match that starts.
static var current := MatchSettings.new()

var size := 512
var opponents := 1
var difficulty := AiPlayer.Difficulty.NORMAL
var map_seed := 1
var nights := NightRaids.Danger.NORMAL


func save_state() -> Dictionary:
	return {size = size, opponents = opponents, difficulty = difficulty, map_seed = map_seed, nights = nights}


func load_state(state: Dictionary) -> void:
	size = state.size
	opponents = state.opponents
	difficulty = state.difficulty
	map_seed = state.map_seed
	nights = state.nights
