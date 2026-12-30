extends SceneTree
## Makes every model in art/models. Run it after changing something here:
##   godot --headless --path . -s res://tools/build_models.gd
## Models stand on the ground and face -z. Buildings are as wide and tall as in their data.

const Kit := preload("res://tools/model_kit.gd")

const SKIN := Color("c99a78")
const PALE := Color("a9bcc0")
const IRON := Color("7d858c")
const STEEL := Color("a7b0b8")
const DARK_IRON := Color("4b5157")
const GOLD := Color("d6a53c")
const WOOD := Color("7a5735")
const DARK_WOOD := Color("4e3724")
const LIGHT_WOOD := Color("a07a4c")
const LEATHER := Color("6b4a33")
const CLOTH := Color("b9ad92")
const FUR := Color("6d5b4a")
const WHITE := Color("dcd8cc")
const STONE := Color("85878a")
const DARK_STONE := Color("5d6066")
const MOSSY_STONE := Color("6c7466")
const EARTH := Color("5d4a36")
const PALE_STONE := Color("a5a6a3")
const THATCH := Color("9c8350")
const SLATE := Color("475262")
const SNOW := Color("e4ebf0")
const HOLLOW := Color("1d1a18")
const CRYSTAL := Color("b48cff")
const ORE := Color("8fa3b3")
const WHEAT := Color("cfa84a")
const FROST := Color("8fd6ff")
const HEALING := Color("8fe08a")
const EMBER := Color("ffb347")
const ORC := Color("6f8a4e")
const ELDER_BARK := Color("83705a")
const CRAG := Color("625c56")
const CLAY := Color("8c6040")
const GOBLIN := Color("93a84a")
const DEMON := Color("8a3a3e")
const BASALT := Color("3b3540")
const BEARD := Color("b0632f")
const SURFACES: Dictionary[Color, Kit.Surface] = {
	WOOD: Kit.Surface.WOOD, DARK_WOOD: Kit.Surface.WOOD, LIGHT_WOOD: Kit.Surface.WOOD,
	STONE: Kit.Surface.STONE, DARK_STONE: Kit.Surface.STONE, PALE_STONE: Kit.Surface.STONE,
	MOSSY_STONE: Kit.Surface.STONE, EARTH: Kit.Surface.PLAIN, CRAG: Kit.Surface.PLAIN,
	THATCH: Kit.Surface.THATCH, SLATE: Kit.Surface.SHINGLES, WHITE: Kit.Surface.PLASTER,
}


func _initialize() -> void:
	for id: String in ["worker", "soldier", "spearman", "archer", "rider", "caravan", "ironguard", "sellsword", "stormcaller", "mender", "witch",
			"legionary", "battlemage", "knight", "berserker", "shieldmaiden", "glade_warden", "stag_rider",
			"hammerguard", "steam_cannon", "ravager", "war_troll", "runt", "sapper", "wolf_rider", "spirit_wolf", "stone_guardian", "deer", "boar",
			"fishing_boat", "ferry", "warship", "longship",
			"ram", "catapult", "siege_tower", "ladder", "bandit", "wight", "wolf", "troll", "werewolf", "vampire", "militia", "villager",
			"barrow_king", "ancient_vampire", "cave_spiders", "brood_mother"]:
		_save("units/%s" % id, call("_" + id))
	for tier in [1, 2, 3]:
		# The keep is made in Blender: art/blender/town_buildings.py.
		_save("buildings/vikingr_keep_%d" % tier, _vikingr_keep(tier))
		_save("buildings/elves_keep_%d" % tier, _elves_keep(tier))
		_save("buildings/dwarves_keep_%d" % tier, _dwarves_keep(tier))
		_save("buildings/orcs_keep_%d" % tier, _orcs_keep(tier))
		_save("buildings/goblins_keep_%d" % tier, _goblins_keep(tier))
		_save("buildings/archery_range_%d" % tier, _archery_range(tier))
		_save("buildings/wall_%d" % tier, _wall(tier))
		_save("buildings/gate_%d" % tier, _gate(tier, 0))
		for goes_on in [1, 2, 3]:
			_save("buildings/joined/gate_%d_%d" % [tier, goes_on], _gate(tier, goes_on))
		_save("buildings/doors/gate_%d" % tier, _gate_leaf([2.9, 3.3, 3.8][tier - 1], tier > 1))
	for tier in [1, 2]:
		# The plain house and its rows are made in Blender: art/blender/house.py, baked into art/models/buildings/house/.
		_save("buildings/vikingr_house_%d" % tier, _vikingr_house(tier))
		_save("buildings/elves_house_%d" % tier, _elves_house(tier))
		_save("buildings/dwarves_house_%d" % tier, _dwarves_house(tier))
		_save("buildings/orcs_house_%d" % tier, _orcs_house(tier))
		_save("buildings/goblins_house_%d" % tier, _goblins_house(tier))
		for people in ROWS:
			for goes_on in [1, 2, 3]:
				_save("buildings/joined/%shouse_%d_%d" % [people, tier, goes_on], _row_house(people, tier, goes_on))
		_save("buildings/village_%d" % tier, _village(tier))
		# The tavern, market, smithy, barracks, mill and stable are made in Blender: art/blender/town_buildings.py.
		_save("buildings/mine_%d" % tier, _mine(tier))
		_save("buildings/boathouse_%d" % tier, _boathouse(tier))
		_save("buildings/shrine_%d" % tier, _shrine(tier))
		_save("buildings/watchtower_%d" % tier, _watchtower(tier))
	for id: String in ["road", "lumber_yard", "old_mine", "forgotten_shrine", "lodge", "bridge", "camp", "dig_camp", "cemetery", "effigy", "earthwork"]:
		_save("buildings/%s_1" % id, call("_" + id))
	for joined in 16:
		_save("buildings/joined/rampart_%d" % joined, _rampart(joined))
	_save("buildings/rampart_1", _rampart(3))
	for goes_on in 4:
		_save("buildings/joined/gateway_%d" % goes_on, _gateway(goes_on))
	for goes_on in [1, 2, 3]:
		_save("buildings/joined/rampart_gate_%d" % goes_on, _rampart_gate(goes_on))
		_save("buildings/joined/archer_post_%d" % goes_on, _archer_gallery(goes_on))
	_save("buildings/doors/rampart_gate", _gate_leaf(RAMPART_TOP + 0.6, true))
	_save("buildings/stairs_1", _stairs())
	for id: String in ["arrow_tower", "crossbow_tower", "ballista_tower", "archer_post", "cauldron", "wall_catapult", "rampart_gate"]:
		_save("buildings/%s" % id, call("_" + id))
	for id: String in ["pine", "spruce", "birch", "oak", "dead_tree", "rock", "tuft", "fern", "bush", "reeds", "dry_grass",
			"daisies", "poppies", "bluebells", "wheat", "fish", "tome",
			"barrow", "ruins", "standing_stones", "dig_pit", "fallen", "spoils", "trap", "buried_keg", "powder_charge", "tripwire", "spiked_log", "gravestone", "mine_door", "temple_door"]:
		_save("nature/%s" % id, call("_" + (id if id != "temple_door" else "temple_gate")))
	for id: String in ["great_hall", "feast", "inn"]:
		_save("interiors/%s" % id, call("_room_" + id))
	for id: String in ["lost_mine", "temple"]:
		for piece: String in ["floor_a", "floor_b", "wall_a", "wall_b", "post", "pillar", "door"]:
			_save("interiors/%s_%s" % [id, piece], call("_%s_%s" % [id, piece.get_slice("_", 0)], piece.ends_with("_b")))
	for id: String in ["chest", "chest_open", "brazier", "brazier_lit", "eggs", "eggs_open", "web", "web_torn"]:
		_save("interiors/delve_%s" % id, call("_delve_" + id))
	for id: String in ["rider", "stag_rider", "wolf_rider", "knight"]:
		_save("units/%s_on_foot" % id, call("_%s_on_foot" % id))
	for id: String in ["horse", "stag", "wolf", "charger"]:
		_save("mounts/%s" % id, call("_ridden_" + id, Kit.new()))
	for id: String in ["vampire", "werewolf"]:
		_save("cursed/%s" % id, call("_cursed_" + id))
	for id: String in ["padded", "mail", "plate", "barrow_mail", "round_shield", "kite_shield", "oathwall"]:
		_save("gear/%s" % id, call("_worn_" + id))
	for id: String in ["kite", "oathwall", "sword", "axe", "hammer", "spear", "bow", "staff", "shield", "arrow", "claws", "grip", "dagger", "torch", "greatsword", "great_axe", "maul", "spell", "club"]:
		_save("hands/%s" % id, call("_held_" + id))
	for id: String in ["sword", "axe", "hammer", "spear", "bow", "staff", "shield", "kite", "oathwall", "tower", "helmet",
			"dagger", "torch", "greatsword", "great_axe", "maul", "helmet_kettle", "helmet_great", "helmet_spectacle",
			"helmet_dwarf", "helmet_orc", "helmet_goblin", "helmet_elf", "club"]:
		_save("weapons/%s" % id, call("_weapon_" + id))
	quit()


## Buildings are made at the size of the people, who are smaller than real ones. Seen in first person they should tower
## over one, so they are stretched this much upwards, and as wide as their footprint allows, by at most [constant WIDER].
## The heights in data/buildings go along. Whatever people walk on top of is made at its height instead; see
## [constant RAMPART_TOP].
const TALLER: Dictionary[String, float] = {
	"house": 1.6, "keep": 1.7, "barracks": 1.5, "boathouse": 1.4, "village": 1.5, "market": 1.4, "mine": 1.4, "mill": 1.4,
	"tavern": 1.6, "shrine": 1.5, "watchtower": 1.6, "stable": 1.4, "lodge": 1.5, "lumber_yard": 1.3, "old_mine": 1.4,
	"forgotten_shrine": 1.5, "smithy": 1.5, "wall": 1.8, "gate": 1.6,
}
## Footprints in build-grid cells, as in data/buildings.
const FOOTPRINTS: Dictionary[String, Vector2i] = {
	"house": Vector2i(2, 2), "keep": Vector2i(4, 4), "barracks": Vector2i(3, 2), "boathouse": Vector2i(3, 3),
	"village": Vector2i(3, 3), "market": Vector2i(2, 2), "mine": Vector2i(2, 2), "mill": Vector2i(2, 2), "tavern": Vector2i(3, 3),
	"shrine": Vector2i(2, 2), "watchtower": Vector2i(1, 1), "stable": Vector2i(3, 2), "lodge": Vector2i(2, 2),
	"lumber_yard": Vector2i(2, 1), "old_mine": Vector2i(3, 2), "forgotten_shrine": Vector2i(2, 2), "smithy": Vector2i(2, 2), "wall": Vector2i(1, 1),
	"gate": Vector2i(1, 1),
}
const WIDER := 1.3
## Metres to a cell of the build grid, as in [PlacementSystem].
const GRID := 2.0
## Left free at each side of a footprint.
const GAP := 0.2


## Stretches a building by what it is: "orcs_keep_2" is a keep, "joined/house_1_3" part of a row of houses and
## "doors/gate_2" what closes a gate. What joins up with its neighbours only gets taller, so that it still lines up.
func _grand(path: String, kit: Kit) -> void:
	var parts := path.get_file().split("_")
	var numbers := 0
	while parts.size() > 1 and parts[-1].is_valid_int():
		parts.remove_at(parts.size() - 1)
		numbers += 1
	if numbers == 0:
		return
	var name := "_".join(parts)
	for faction: String in ["vikingr_", "elves_", "dwarves_", "orcs_", "goblins_"]:
		name = name.trim_prefix(faction)
	if not TALLER.has(name):
		return
	var wider := 1.0
	if numbers == 1 and not path.contains("/joined/") and not path.contains("/doors/"):
		var box := kit.bounds()
		var reach := Vector2(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z)) * 2.0
		var room := Vector2(FOOTPRINTS[name]) * GRID - Vector2.ONE * GAP * 2.0
		wider = clampf(minf(room.x / reach.x, room.y / reach.y), 1.0, WIDER)
	kit.stretch(Vector3(wider, TALLER[name], wider))


func _save(path: String, kit: Kit) -> void:
	var file := "res://art/models/%s.res" % path
	if path.begins_with("buildings/"):
		_grand(path, kit)
	if path.begins_with("buildings/") or path.begins_with("interiors/") or path.get_file() in ["caravan", "barrow", "ruins", "standing_stones", "dig_pit", "mine_door", "temple_door"]:
		kit.cover(SURFACES)
	assert(ResourceSaver.save(kit.build(), file, ResourceSaver.FLAG_COMPRESS) == OK)
	print("%s: %d triangles" % [path, kit.triangles()])


# Rooms. The middle of the floor is at the origin, and the door at the end towards z. Where one can't walk is in
# systems/interior.gd, and has to fit. ------------------------------------------------------------------------------

## People are smaller than their models; so are the rooms.
const ROOM_SCALE := 0.72


func _room(size: Vector3, floor_color: Color, wall_color: Color) -> Kit:
	var kit := Kit.new()
	kit.within(Transform3D(Basis.from_scale(Vector3.ONE * ROOM_SCALE), Vector3.ZERO))
	kit.box(Vector3(size.x + 1, 0.4, size.z + 1), Vector3(0, -0.4, 0), floor_color)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.5, size.y, size.z + 1), Vector3(side * (size.x / 2.0 + 0.25), 0, 0), wall_color)
		kit.box(Vector3(0.14, 1.1, size.z), Vector3(side * (size.x / 2.0 - 0.05), 0, 0), DARK_WOOD)
	return kit


## A great door, shut, with iron across it.
func _room_door(kit: Kit, z: float, width: float, height: float) -> void:
	kit.box(Vector3(width + 0.7, height + 0.35, 0.3), Vector3(0, 0, z), DARK_WOOD)
	kit.box(Vector3(width, height, 0.4), Vector3(0, 0, z), LIGHT_WOOD)
	kit.box(Vector3(0.05, height, 0.44), Vector3(0, 0, z), HOLLOW)
	for y: float in [0.5, height - 0.6]:
		kit.box(Vector3(width, 0.16, 0.46), Vector3(0, y, z), DARK_IRON)
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.12, 0.12, 0.06, Vector3(0.22 * side, height * 0.45, z - 0.24), GOLD, Vector3(90, 0, 0), 8)


func _torch(kit: Kit, at: Vector3, inwards: float) -> void:
	kit.box(Vector3(0.3, 0.12, 0.12), at + Vector3(inwards * 0.12, -0.2, 0), DARK_IRON)
	kit.cylinder(0.07, 0.045, 0.6, at + Vector3(inwards * 0.26, -0.45, 0), DARK_WOOD, Vector3(0, 0, -inwards * 14), 6)
	kit.cone(0.12, 0.38, at + Vector3(inwards * 0.34, 0.1, 0), EMBER, Vector3.ZERO, 5)


func _table(kit: Kit, at: Vector3, length: float) -> void:
	kit.box(Vector3(1.3, 0.12, length), at + Vector3.UP * 0.78, LIGHT_WOOD)
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(0.9, 0.78, 0.16), at + Vector3(0, 0, end * (length / 2.0 - 0.5)), DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.4, 0.09, length - 0.3), at + Vector3(side * 1.05, 0.42, 0), WOOD)
		for end: float in [-1.0, 1.0]:
			kit.box(Vector3(0.34, 0.42, 0.12), at + Vector3(side * 1.05, 0, end * (length / 2.0 - 0.6)), DARK_WOOD)


func _candles(kit: Kit, at: Vector3) -> void:
	for i in 3:
		var x := (i - 1) * 0.14
		kit.cylinder(0.035, 0.04, 0.2 + 0.06 * (i % 2), at + Vector3(x, 0, 0), WHITE, Vector3.ZERO, 5)
		kit.cone(0.03, 0.1, at + Vector3(x, 0.21 + 0.06 * (i % 2), 0), EMBER, Vector3.ZERO, 4)


func _room_great_hall() -> Kit:
	var size := Vector3(18, 5.4, 28)
	var kit := _room(size, DARK_STONE, STONE)
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(size.x + 1, 9.4, 0.5), Vector3(0, 0, end * (size.z / 2.0 + 0.25)), STONE)
	# The open roof, on posts and beams.
	var lean := rad_to_deg(atan2(3.8, 9.3))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(10.4, 0.25, size.z + 1), Vector3(side * 4.65, 7.2, 0), WOOD, Vector3(0, 0, -side * lean))
	kit.box(Vector3(0.4, 0.4, size.z), Vector3(0, 8.7, 0), DARK_WOOD)
	for z: float in [-9.0, -3.0, 3.0, 9.0]:
		kit.box(Vector3(size.x, 0.4, 0.4), Vector3(0, 5.2, z), DARK_WOOD)
		kit.box(Vector3(0.3, 3.4, 0.3), Vector3(0, 5.5, z), DARK_WOOD)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.95, 0.5, 0.95), Vector3(5.8 * side, 0, z), PALE_STONE)
			kit.cylinder(0.3, 0.36, 4.7, Vector3(5.8 * side, 0.5, z), DARK_WOOD, Vector3.ZERO, 8)
			kit.box(Vector3(0.9, 0.3, 0.9), Vector3(5.8 * side, 4.95, z), GOLD.darkened(0.25))
			kit.box(Vector3(0.22, 2.1, 0.22), Vector3(4.9 * side, 3.7, z), DARK_WOOD, Vector3(0, 0, -42 * side))
			_torch(kit, Vector3(5.42 * side, 2.7, z), -side)
	# Banners on the walls, and round shields between them.
	for z: float in [-6.0, 0.0, 6.0]:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.12, 0.12, 1.8), Vector3(8.85 * side, 4.8, z), GOLD)
			kit.box(Vector3(0.07, 3.0, 1.5), Vector3(8.88 * side, 1.8, z), Kit.team(1.0))
			kit.box(Vector3(0.09, 3.0, 0.3), Vector3(8.87 * side, 1.8, z), Kit.team(0.6))
			kit.cylinder(0.55, 0.55, 0.12, Vector3(8.85 * side, 2.8, z + 3.0), Kit.team(1.2), Vector3(0, 0, 90), 12)
			kit.cylinder(0.16, 0.16, 0.22, Vector3(8.85 * side, 2.8, z + 3.0), STEEL, Vector3(0, 0, 90), 8)
	# The way to the high seat.
	kit.box(Vector3(2.6, 0.02, 11.0), Vector3(0, 0, 8.0), Kit.team(0.75))
	kit.box(Vector3(2.6, 0.02, 4.5), Vector3(0, 0, -7.6), Kit.team(0.75))
	kit.box(Vector3(12.0, 0.1, 5.0), Vector3(0, 0, -11.5), PALE_STONE)
	kit.box(Vector3(1.9, 0.7, 1.4), Vector3(0, 0.1, -12.6), DARK_WOOD)
	kit.box(Vector3(1.5, 0.14, 1.2), Vector3(0, 0.8, -12.5), Kit.team(0.9))
	kit.box(Vector3(1.9, 3.0, 0.3), Vector3(0, 0.1, -13.3), DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.28, 0.75, 1.3), Vector3(0.95 * side, 0.7, -12.5), WOOD)
		kit.box(Vector3(0.28, 3.7, 0.36), Vector3(0.95 * side, 0.1, -13.25), WOOD)
		kit.cone(0.2, 0.5, Vector3(0.95 * side, 3.8, -13.25), GOLD, Vector3.ZERO, 4)
		kit.box(Vector3(1.9, 4.6, 0.08), Vector3(3.1 * side, 1.6, -13.9), Kit.team(1.0))
		kit.box(Vector3(2.2, 0.14, 0.16), Vector3(3.1 * side, 6.2, -13.85), GOLD)
		kit.cylinder(0.34, 0.2, 1.0, Vector3(4.6 * side, 0.1, -10.2), DARK_IRON, Vector3.ZERO, 8)
		kit.cone(0.26, 0.6, Vector3(4.6 * side, 1.1, -10.2), EMBER, Vector3.ZERO, 6)
	# A long fire in the middle.
	kit.box(Vector3(2.4, 0.4, 5.2), Vector3(0, 0, -1.8), STONE)
	kit.box(Vector3(1.8, 0.44, 4.6), Vector3(0, 0, -1.8), HOLLOW)
	for i in 6:
		kit.cylinder(0.11, 0.13, 1.5, Vector3(-0.35 + 0.35 * (i % 3), 0.45, -3.7 + i * 0.75), DARK_WOOD, Vector3(82, 35 * i, 0), 6)
		kit.cone(0.3, 0.75 + 0.25 * (i % 2), Vector3(0.3 * (1 - i % 3), 0.45, -3.6 + i * 0.72), EMBER, Vector3(0, 20 * i, 0), 5)
		kit.cone(0.18, 0.55, Vector3(-0.35 * (1 - i % 3), 0.45, -3.4 + i * 0.7), Color("ff8a2a"), Vector3(0, 45 * i, 0), 5)
	for side: float in [-1.0, 1.0]:
		_table(kit, Vector3(3.5 * side, 0, 7.0), 7.4)
		_candles(kit, Vector3(3.5 * side, 0.9, 7.0))
		# Barrels and chests along the walls.
		kit.cylinder(0.42, 0.4, 1.05, Vector3(8.2 * side, 0, 12.8), WOOD, Vector3.ZERO, 10)
		kit.cylinder(0.42, 0.4, 1.05, Vector3(8.2 * side, 0, 11.8), LIGHT_WOOD, Vector3.ZERO, 10)
		kit.box(Vector3(0.8, 0.7, 1.4), Vector3(8.4 * side, 0, -11.0), WOOD)
		kit.box(Vector3(0.84, 0.12, 1.44), Vector3(8.4 * side, 0.45, -11.0), GOLD.darkened(0.2))
	_room_door(kit, 14.0, 3.4, 3.9)
	return kit


## What is on the tables of the great hall during a feast.
func _room_feast() -> Kit:
	var kit := Kit.new()
	kit.within(Transform3D(Basis.from_scale(Vector3.ONE * ROOM_SCALE), Vector3.ZERO))
	for side: float in [-1.0, 1.0]:
		var x := 3.5 * side
		kit.box(Vector3(0.6, 0.02, 7.2), Vector3(x, 0.9, 7.0), Kit.team(1.1))
		for i in 7:
			var z := 3.9 + i * 1.02
			for across: float in [-0.42, 0.42]:
				kit.cylinder(0.19, 0.14, 0.05, Vector3(x + across, 0.9, z), LIGHT_WOOD, Vector3.ZERO, 8)
				kit.cylinder(0.07, 0.06, 0.2, Vector3(x + across * 0.75, 0.9, z + 0.3), GOLD if i % 2 else IRON, Vector3.ZERO, 6)
			match i % 4:
				0: # A roast.
					kit.ball(0.27, Vector3(x, 0.95, z), Color("9a5a2c"), 0.7)
					kit.cylinder(0.04, 0.04, 0.35, Vector3(x + 0.2, 1.05, z), WHITE, Vector3(0, 0, -60), 5)
				1: # Bread.
					for j in 3:
						kit.ball(0.12, Vector3(x - 0.15 + 0.15 * j, 0.92, z), Color("c98f4a"), 0.7)
				2: # Fruit.
					kit.cylinder(0.24, 0.12, 0.14, Vector3(x, 0.9, z), DARK_WOOD, Vector3.ZERO, 8)
					for j in 4:
						kit.ball(0.09, Vector3(x, 1.02, z) + Vector3.RIGHT.rotated(Vector3.UP, j * 1.6) * 0.11, Color("b8352e") if j % 2 else Color("7fa83c"))
				3: # Wine.
					kit.cylinder(0.05, 0.13, 0.4, Vector3(x, 0.9, z), DARK_IRON, Vector3.ZERO, 8)
	return kit


func _room_inn() -> Kit:
	var size := Vector3(16, 3.7, 14)
	var kit := _room(size, WOOD, WHITE.darkened(0.12))
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(size.x + 1, size.y, 0.5), Vector3(0, 0, end * (size.z / 2.0 + 0.25)), WHITE.darkened(0.12))
		kit.box(Vector3(size.x, 1.1, 0.14), Vector3(0, 0, end * (size.z / 2.0 - 0.05)), DARK_WOOD)
	kit.box(Vector3(size.x + 1, 0.3, size.z + 1), Vector3(0, size.y, 0), LIGHT_WOOD)
	for z: float in [-5.0, -1.7, 1.7, 5.0]:
		kit.box(Vector3(size.x, 0.3, 0.3), Vector3(0, size.y - 0.3, z), DARK_WOOD)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.3, size.y, 0.3), Vector3(side * 7.9, 0, z), DARK_WOOD)
	for at: Vector3 in [Vector3(-2.6, 0, -1.7), Vector3(2.8, 0, -1.7)]:
		kit.box(Vector3(0.36, size.y, 0.36), at, DARK_WOOD)
		_torch(kit, at + Vector3(0, 2.1, 0.1), 1.0)
	# The counter, and what is behind it.
	kit.box(Vector3(6.4, 1.05, 0.8), Vector3(-3.4, 0, -4.2), DARK_WOOD)
	kit.box(Vector3(6.7, 0.12, 1.0), Vector3(-3.4, 1.05, -4.2), LIGHT_WOOD)
	for shelf in 2:
		kit.box(Vector3(6.2, 0.08, 0.5), Vector3(-3.4, 1.5 + shelf * 0.8, -6.7), LIGHT_WOOD)
		for i in 9:
			var at := Vector3(-6.1 + i * 0.68, 1.58 + shelf * 0.8, -6.7)
			if (i + shelf) % 3 == 0:
				kit.ball(0.16, at + Vector3.UP * 0.14, Color("a8553a"), 1.1)
			else:
				kit.cylinder(0.05, 0.11, 0.38, at, Color("4c6b45") if i % 2 else Color("7a4a38"), Vector3.ZERO, 6)
	for i in 3:
		kit.cylinder(0.5, 0.5, 1.0, Vector3(-5.8 + 1.15 * i, 0.5, -6.6), WOOD, Vector3(90, 0, 0), 10)
	for i in 3:
		kit.cylinder(0.09, 0.08, 0.2, Vector3(-5.4 + 1.5 * i, 1.17, -4.1), IRON, Vector3.ZERO, 7)
	_candles(kit, Vector3(-1.1, 1.17, -4.25))
	# A rug before the hearth; the fireplace itself is art/models/props/fireplace.res, put there by Interior.FURNISHINGS.
	kit.box(Vector3(2.2, 0.03, 3.0), Vector3(5.0, 0, -3.4), Kit.team(0.7))
	_table(kit, Vector3(-4.6, 0, 1.6), 3.4)
	_table(kit, Vector3(4.4, 0, 2.4), 3.4)
	_candles(kit, Vector3(-4.6, 0.9, 1.6))
	_candles(kit, Vector3(4.4, 0.9, 2.4))
	for at: Vector3 in [Vector3(-4.9, 0.9, 0.7), Vector3(-4.2, 0.9, 2.5), Vector3(4.8, 0.9, 1.4), Vector3(4.0, 0.9, 3.4)]:
		kit.cylinder(0.09, 0.08, 0.2, at, IRON, Vector3.ZERO, 7)
	# A small round one in the darkest corner.
	kit.cylinder(0.75, 0.75, 0.1, Vector3(-6.3, 0.75, 5.3), LIGHT_WOOD, Vector3.ZERO, 10)
	kit.cylinder(0.1, 0.16, 0.75, Vector3(-6.3, 0, 5.3), DARK_WOOD, Vector3.ZERO, 6)
	kit.cylinder(0.09, 0.08, 0.2, Vector3(-6.1, 0.85, 5.2), IRON, Vector3.ZERO, 7)
	# A stair up to the beds.
	for i in 6:
		kit.box(Vector3(1.6, 0.3 + i * 0.42, 0.62), Vector3(7.1, 0, 6.6 - i * 0.6), LIGHT_WOOD if i % 2 else WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(1.1, 1.0, 0.12), Vector3(3.2 * side, 1.5, 6.95), Color("20262e"))
		kit.box(Vector3(0.08, 1.0, 0.18), Vector3(3.2 * side, 1.5, 6.92), DARK_WOOD)
		kit.box(Vector3(1.3, 0.1, 0.24), Vector3(3.2 * side, 1.95, 6.9), DARK_WOOD)
	kit.box(Vector3(0.1, 1.5, 1.9), Vector3(-7.9, 1.5, 1.6), Kit.team(1.0))
	_room_door(kit, 7.0, 1.7, 2.6)
	return kit


# What a curse adds to everyone's looks, over what they wear. For somebody like _person. ------------------------------

func _cursed_vampire() -> Kit:
	var kit := Kit.new()
	var cape := Color("24161d")
	var lining := Color("7d1d28")
	kit.box(Vector3(0.6, 1.12, 0.05), Vector3(0, 0.14, 0.32), cape, Vector3(-9, 0, 0))
	kit.box(Vector3(0.5, 1.0, 0.02), Vector3(0, 0.18, 0.285), lining, Vector3(-9, 0, 0))
	for side: float in [-1.0, 1.0]:
		# A collar that stands up, eyes and teeth.
		kit.box(Vector3(0.22, 0.34, 0.04), Vector3(0.2 * side, 1.16, 0.17), lining, Vector3(0, 26 * side, -10 * side))
		kit.box(Vector3(0.055, 0.04, 0.03), Vector3(0.062 * side, 1.405, -0.15), Color("ff3a2a"))
		kit.cone(0.014, 0.05, Vector3(0.035 * side, 1.31, -0.145), WHITE, Vector3(180, 0, 0), 4)
	return kit


func _cursed_werewolf() -> Kit:
	var kit := Kit.new()
	var coat := Color("4a4038")
	kit.cylinder(0.24, 0.4, 0.26, Vector3(0, 1.08, 0.03), coat, Vector3.ZERO, 8)
	for i in 7:
		kit.cone(0.07, 0.2, Vector3(0, 1.1, 0.34).rotated(Vector3.UP, TAU * i / 7.0), coat.lightened(0.08), Vector3(150, rad_to_deg(TAU * i / 7.0), 0), 4)
	kit.box(Vector3(0.3, 0.2, 0.12), Vector3(0, 1.36, 0.12), coat)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.04, 0.03), Vector3(0.062 * side, 1.405, -0.15), EMBER)
		kit.box(Vector3(0.06, 0.16, 0.1), Vector3(0.13 * side, 1.24, -0.06), coat)
		kit.cone(0.045, 0.14, Vector3(0.13 * side, 1.47, 0.03), coat.darkened(0.2), Vector3(0, 0, -14 * side), 4)
	return kit


## A paw, seen from behind.
func _held_claws() -> Kit:
	var kit := Kit.new()
	var coat := Color("4a4038")
	kit.cylinder(0.055, 0.075, 0.42, Vector3(0, -0.06, 0.42), coat, Vector3(-90, 0, 0), 7)
	kit.box(Vector3(0.13, 0.07, 0.13), Vector3(0, -0.095, -0.02), coat.lightened(0.05))
	for i in 5:
		kit.cone(0.045, 0.1, Vector3(0.05 * (i % 3 - 1), -0.02 - 0.03 * (i % 2), 0.12 + 0.07 * i), coat.lightened(0.1), Vector3(60, 0, 20 * (i % 3 - 1)), 4)
	for i in 4:
		var x := -0.05 + 0.034 * i
		kit.box(Vector3(0.026, 0.035, 0.08), Vector3(x, -0.08, -0.11), coat.darkened(0.15))
		kit.cone(0.013, 0.09, Vector3(x, -0.06, -0.145), WHITE.darkened(0.1), Vector3(-105, 0, 0), 4)
	return kit


# Pieces of mines and temples; see systems/delve_room.gd. Each is for a cell of 3 metres, in real size. Walls stand at the
# side towards -z. ---------------------------------------------------------------------------------------------------

const CELL := 3.0
const MINE_HEIGHT := 2.35
const TEMPLE_HEIGHT := 3.5
const WEB := Color("c9ccd0")
const ROCK := Color("55504b")


## Lumps on a flat face: at places that depend on [param salt].
func _lumps(kit: Kit, count: int, salt: int, spot: Callable, color: Color, size := 0.5) -> void:
	for i in count:
		var a := fposmod((i + 1) * 0.618 + salt * 0.37, 1.0)
		var b := fposmod((i + 1) * 0.381 + salt * 0.71, 1.0)
		kit.ball(size * (0.7 + 0.6 * b), spot.call(a, b), color.darkened(0.12 * (i % 3)), 0.8)


func _lost_mine_floor(other: bool) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(CELL, 0.2, CELL), Vector3(0, -0.2, 0), EARTH.darkened(0.25))
	kit.box(Vector3(CELL, 0.3, CELL), Vector3(0, MINE_HEIGHT, 0), DARK_STONE.darkened(0.35))
	_lumps(kit, 4, int(other), func(a: float, b: float) -> Vector3: return Vector3((a - 0.5) * 2.4, MINE_HEIGHT - 0.1, (b - 0.5) * 2.4), DARK_STONE.darkened(0.3), 0.42)
	if other: # Stones, and a plank or two.
		for i in 4:
			kit.ball(0.09 + 0.03 * i, Vector3(-1.0 + 0.6 * i, -0.02, 0.9 - 0.7 * (i % 3)), DARK_STONE, 0.7)
		return kit.box(Vector3(0.2, 0.04, 1.3), Vector3(0.9, 0, -0.2), DARK_WOOD, Vector3(0, 28, 0))
	# Rails along z, with a frame of timber over them.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.07, CELL), Vector3(0.3 * side, 0.04, 0), IRON.darkened(0.2))
		kit.box(Vector3(0.16, MINE_HEIGHT, 0.18), Vector3(1.32 * side, 0, 0), DARK_WOOD, Vector3(0, 0, 2.5 * side))
	for i in 5:
		kit.box(Vector3(0.95, 0.05, 0.16), Vector3(0, 0, -1.2 + 0.6 * i), DARK_WOOD)
	return kit.box(Vector3(2.9, 0.2, 0.22), Vector3(0, MINE_HEIGHT - 0.24, 0), WOOD)


func _lost_mine_wall(other: bool) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(CELL, MINE_HEIGHT, 0.5), Vector3(0, 0, -1.7), DARK_STONE.darkened(0.25))
	_lumps(kit, 7, 3 + int(other), func(a: float, b: float) -> Vector3: return Vector3((a - 0.5) * 2.7, 0.1 + b * 1.6, -1.6), DARK_STONE.darkened(0.15), 0.42)
	if other: # A vein that nobody dug out.
		for i in 5:
			kit.cone(0.09, 0.32, Vector3(-0.8 + 0.4 * i, 0.75 + 0.22 * (i % 3), -1.3), ORE.lightened(0.1), Vector3(70, 30 * i, 0), 4)
	return kit


func _lost_mine_post(_other: bool) -> Kit:
	return Kit.new().ball(0.42, Vector3(0, -0.1, 0), DARK_STONE.darkened(0.2), 1.0).box(Vector3(0.7, MINE_HEIGHT, 0.7), Vector3.ZERO, DARK_STONE.darkened(0.28), Vector3(0, 20, 0))


func _lost_mine_pillar(_other: bool) -> Kit:
	var kit := Kit.new()
	for i in 4:
		var way := Vector3(0.24, 0, 0.24).rotated(Vector3.UP, TAU * i / 4.0)
		kit.box(Vector3(0.18, MINE_HEIGHT, 0.18), way, DARK_WOOD)
	kit.box(Vector3(0.8, 0.14, 0.8), Vector3(0, MINE_HEIGHT - 0.16, 0), WOOD)
	for y: float in [0.6, 1.5]:
		kit.box(Vector3(0.72, 0.1, 0.72), Vector3(0, y, 0), IRON.darkened(0.3))
	return kit


## The way out: daylight behind the planks.
func _lost_mine_door(_other: bool) -> Kit:
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.24, 2.1, 0.3), Vector3(0.85 * side, 0, -0.1), WOOD)
	kit.box(Vector3(2.1, 0.26, 0.34), Vector3(0, 2.0, -0.1), WOOD)
	kit.box(Vector3(1.5, 1.95, 0.1), Vector3(0, 0, -0.06), Color("ffe9b8"))
	for i in 5:
		kit.box(Vector3(0.26, 1.95, 0.08), Vector3(-0.6 + 0.3 * i, 0, -0.14), LIGHT_WOOD.darkened(0.1 * (i % 2)))
	return kit.box(Vector3(1.5, 0.12, 0.1), Vector3(0, 0.9, -0.2), DARK_IRON)


func _temple_floor(other: bool) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(CELL, 0.2, CELL), Vector3(0, -0.22, 0), DARK_STONE.darkened(0.4))
	for y in 2:
		for x in 2:
			var cracked := other and x == 1 and y == 0
			kit.box(Vector3(1.46, 0.2, 1.46), Vector3(-0.75 + 1.5 * x, -0.2 - (0.05 if cracked else 0.0), -0.75 + 1.5 * y), PALE_STONE.darkened(0.3 + 0.08 * ((x + y) % 2)), Vector3(3 if cracked else 0, 0, 2 if cracked else 0))
	kit.box(Vector3(CELL, 0.3, CELL), Vector3(0, TEMPLE_HEIGHT, 0), DARK_STONE.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(CELL, 0.2, 0.3), Vector3(0, TEMPLE_HEIGHT - 0.2, 1.35 * side), DARK_STONE)
	if other: # Bones.
		kit.ball(0.11, Vector3(-0.7, 0.02, 0.5), WHITE.darkened(0.1), 1.0)
		for i in 4:
			kit.cylinder(0.025, 0.025, 0.4, Vector3(-0.4 + 0.16 * i, 0.03, 0.6 - 0.1 * i), WHITE.darkened(0.15), Vector3(88, 50 * i, 0), 4)
	return kit


func _temple_wall(other: bool) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(CELL, TEMPLE_HEIGHT, 0.4), Vector3(0, 0, -1.7), STONE.darkened(0.15))
	kit.box(Vector3(CELL, 0.4, 0.16), Vector3(0, 0, -1.45), DARK_STONE)
	kit.box(Vector3(CELL, 0.18, 0.2), Vector3(0, 2.7, -1.43), PALE_STONE.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, TEMPLE_HEIGHT, 0.22), Vector3(1.35 * side, 0, -1.42), PALE_STONE.darkened(0.25))
	if not other: # Letters that nobody reads any more.
		for i in 5:
			kit.box(Vector3(0.07, 0.28, 0.04), Vector3(-0.7 + 0.35 * i, 1.75, -1.48), DARK_STONE.darkened(0.4), Vector3(0, 0, 40 * (i % 3) - 40))
		return kit
	# One of the old ones, in a niche.
	kit.box(Vector3(1.1, 2.3, 0.06), Vector3(0, 0.3, -1.48), HOLLOW)
	kit.cylinder(0.24, 0.36, 1.25, Vector3(0, 0.4, -1.4), PALE_STONE.darkened(0.1), Vector3.ZERO, 7)
	kit.ball(0.19, Vector3(0, 1.7, -1.4), PALE_STONE.darkened(0.05), 1.2)
	kit.box(Vector3(0.09, 1.3, 0.05), Vector3(0, 0.75, -1.12), DARK_IRON)
	return kit.box(Vector3(0.4, 0.07, 0.07), Vector3(0, 1.55, -1.12), DARK_IRON)


func _temple_post(_other: bool) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.6, 0.5, 0.6), Vector3.ZERO, DARK_STONE)
	kit.cylinder(0.22, 0.25, TEMPLE_HEIGHT, Vector3.ZERO, PALE_STONE.darkened(0.2), Vector3.ZERO, 8)
	return kit.box(Vector3(0.6, 0.3, 0.6), Vector3(0, TEMPLE_HEIGHT - 0.45, 0), DARK_STONE)


func _temple_pillar(_other: bool) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.85, 0.35, 0.85), Vector3.ZERO, DARK_STONE)
	kit.cylinder(0.27, 0.32, TEMPLE_HEIGHT, Vector3.ZERO, PALE_STONE.darkened(0.12), Vector3.ZERO, 10)
	for i in 2:
		kit.cylinder(0.36, 0.36, 0.09, Vector3(0, 0.95 + i * 1.2, 0), GOLD.darkened(0.45), Vector3.ZERO, 10)
	return kit.box(Vector3(0.9, 0.3, 0.9), Vector3(0, TEMPLE_HEIGHT - 0.4, 0), DARK_STONE)


func _temple_door(_other: bool) -> Kit:
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.45, 2.7, 0.4), Vector3(1.05 * side, 0, -0.1), PALE_STONE.darkened(0.15))
		kit.box(Vector3(0.78, 2.45, 0.12), Vector3(0.41 * side, 0, -0.12), DARK_IRON)
		kit.cylinder(0.1, 0.1, 0.05, Vector3(0.18 * side, 1.05, -0.22), GOLD, Vector3(90, 0, 0), 8)
	kit.box(Vector3(2.8, 0.4, 0.5), Vector3(0, 2.6, -0.1), PALE_STONE.darkened(0.25))
	return kit.box(Vector3(0.05, 2.45, 0.14), Vector3(0, 0, -0.12), Color("ffe9b8"))


func _delve_chest() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.8, 0.36, 0.5), Vector3.ZERO, WOOD)
	kit.cylinder(0.25, 0.25, 0.8, Vector3(-0.4, 0.36, 0), LIGHT_WOOD, Vector3(0, 0, -90), 10)
	return _chest_iron(kit).box(Vector3(0.14, 0.16, 0.05), Vector3(0, 0.3, -0.27), GOLD)


func _delve_chest_open() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.8, 0.36, 0.5), Vector3.ZERO, WOOD)
	kit.box(Vector3(0.68, 0.02, 0.4), Vector3(0, 0.35, 0), HOLLOW)
	return _chest_iron(kit).box(Vector3(0.8, 0.42, 0.08), Vector3(0, 0.34, 0.3), LIGHT_WOOD, Vector3(-18, 0, 0))


func _chest_iron(kit: Kit) -> Kit:
	for x: float in [-0.3, 0.3]:
		kit.box(Vector3(0.07, 0.38, 0.54), Vector3(x, 0, 0), DARK_IRON)
	return kit


func _delve_brazier() -> Kit:
	var kit := Kit.new()
	for i in 3:
		kit.box(Vector3(0.05, 0.6, 0.05), Vector3(0, 0, 0.17).rotated(Vector3.UP, TAU * i / 3.0), DARK_IRON, Vector3(-10, 120 * i, 0))
	kit.cylinder(0.3, 0.17, 0.2, Vector3(0, 0.52, 0), DARK_IRON, Vector3.ZERO, 9)
	for i in 4:
		kit.cylinder(0.035, 0.04, 0.45, Vector3(0, 0.68, 0), DARK_WOOD, Vector3(75, 45 * i, 0), 5)
	return kit


func _delve_brazier_lit() -> Kit:
	var kit := _delve_brazier()
	kit.cone(0.2, 0.55, Vector3(0, 0.7, 0), EMBER, Vector3.ZERO, 6)
	return kit.cone(0.11, 0.38, Vector3(0.1, 0.7, 0.06), Color("ff8a2a"), Vector3(0, 0, -8), 5)


func _delve_eggs() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.3, 0.75, 0.06, Vector3.ZERO, WEB.darkened(0.25), Vector3.ZERO, 9)
	for i in 6:
		kit.ball(0.17 + 0.03 * (i % 3), Vector3(0, 0.08, 0.34 if i else 0.0).rotated(Vector3.UP, 1.25 * i), WEB.darkened(0.06 * (i % 3)), 1.35)
	return kit


func _delve_eggs_open() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.3, 0.75, 0.05, Vector3.ZERO, WEB.darkened(0.35), Vector3.ZERO, 9)
	for i in 5:
		kit.cylinder(0.17, 0.1, 0.13, Vector3(0, 0.03, 0.34 if i else 0.0).rotated(Vector3.UP, 1.25 * i), WEB.darkened(0.2), Vector3(12, 60 * i, 0), 6)
	return kit


## From wall to wall, and to be walked through along z.
func _delve_web() -> Kit:
	var kit := Kit.new()
	var middle := Vector3(0.1, 1.15, 0)
	var ends: Array[Vector3] = []
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 9.0 + 0.2)
		ends.append(middle + Vector3(way.x * 1.45, way.y * 1.1, 0))
		kit.rod(middle, ends[i], 0.008, WEB, 3)
	for ring in 5:
		var share := 0.18 + 0.17 * ring
		for i in 9:
			kit.rod(middle.lerp(ends[i], share), middle.lerp(ends[(i + 1) % 9], share), 0.006, WEB, 3)
	return kit


func _delve_web_torn() -> Kit:
	var kit := Kit.new()
	for i in 6:
		var side := -1.0 if i % 2 else 1.0
		kit.rod(Vector3(1.45 * side, 2.2 - 0.3 * i, 0), Vector3((1.0 - 0.06 * i) * side, 1.5 - 0.22 * i, 0.1), 0.008, WEB, 3)
	return kit


## At the foot of a mountain, which rises behind it, towards z.
func _mine_door() -> Kit:
	var kit := Kit.new()
	kit.ball(1.7, Vector3(-2.3, -0.6, 1.4), DARK_STONE, 1.0)
	kit.ball(1.5, Vector3(2.2, -0.5, 1.3), STONE.darkened(0.1), 1.05)
	kit.ball(1.9, Vector3(0.2, 0.8, 2.3), DARK_STONE, 0.9)
	kit.box(Vector3(2.6, 2.5, 4.0), Vector3(0, 0, 2.3), DARK_STONE)
	kit.ball(2.2, Vector3(-0.3, 0.2, 4.0), DARK_STONE, 0.9)
	kit.box(Vector3(1.6, 1.95, 0.2), Vector3(0, 0, 0.24), HOLLOW)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.26, 2.15, 0.3), Vector3(0.95 * side, 0, 0.12), WOOD, Vector3(0, 0, 3 * side))
		kit.box(Vector3(0.06, 0.07, 2.2), Vector3(0.3 * side, 0.03, -0.8), IRON)
		kit.box(Vector3(0.2, 1.9, 0.07), Vector3(0.2 * side, 0.1, 0.02), LIGHT_WOOD.darkened(0.2), Vector3(0, 0, 32 * side))
	for i in 4:
		kit.box(Vector3(0.95, 0.05, 0.16), Vector3(0, 0, -0.1 - 0.5 * i), DARK_WOOD)
	kit.box(Vector3(2.5, 0.28, 0.36), Vector3(0, 2.05, 0.1), DARK_WOOD, Vector3(0, 0, 2))
	# A cart that nobody came back for.
	kit.box(Vector3(0.75, 0.45, 0.95), Vector3(1.9, 0.18, -0.9), DARK_WOOD, Vector3(0, 30, 9))
	return kit.ball(0.32, Vector3(1.9, 0.42, -0.9), ORE.darkened(0.1), 0.7)


func _temple_gate() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(4.6, 3.6, 4.6), Vector3(0, 0, 2.6), DARK_STONE)
	kit.ball(1.7, Vector3(-2.7, -0.4, 1.7), DARK_STONE, 1.1)
	kit.ball(1.6, Vector3(2.8, -0.5, 1.8), STONE.darkened(0.12), 1.1)
	kit.box(Vector3(1.7, 2.4, 0.2), Vector3(0, 0.2, 0.24), HOLLOW)
	for i in 3:
		kit.box(Vector3(4.2 - 0.5 * i, 0.12, 1.4 - 0.4 * i), Vector3(0, 0.1 * i - 0.03, -0.4 + 0.2 * i), PALE_STONE.darkened(0.2 + 0.05 * i))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.7, 0.3, 0.7), Vector3(1.45 * side, 0.1, -0.1), DARK_STONE)
		kit.cylinder(0.24, 0.29, 2.7, Vector3(1.45 * side, 0.3, -0.1), PALE_STONE.darkened(0.1), Vector3.ZERO, 8)
		kit.box(Vector3(0.7, 0.26, 0.7), Vector3(1.45 * side, 2.9, -0.1), DARK_STONE)
		kit.cylinder(0.2, 0.12, 0.7, Vector3(2.3 * side, 0, -0.7), DARK_IRON, Vector3.ZERO, 7)
		kit.cone(0.15, 0.4, Vector3(2.3 * side, 0.7, -0.7), CRYSTAL, Vector3.ZERO, 5)
	kit.box(Vector3(4.2, 0.4, 0.9), Vector3(0, 3.15, 0), PALE_STONE.darkened(0.2))
	kit.roof(Vector3(4.4, 0.9, 0.9), Vector3(0, 3.55, 0), PALE_STONE.darkened(0.3))
	return kit.cylinder(0.26, 0.26, 0.1, Vector3(0, 3.8, -0.47), Color("8a2a30"), Vector3(90, 0, 0), 10)


func _cave_spiders() -> Kit:
	return _spider(Color("3a322e"), Color("8a5a3a"))


func _brood_mother() -> Kit:
	var kit := _spider(Color("2a2024"), Color("7d1d28"))
	for i in 5:
		kit.ball(0.07, Vector3(0.12 * (i - 2), 0.62 + 0.04 * (i % 2), 0.5 + 0.05 * i), WEB.darkened(0.1), 1.3)
	return kit


func _spider(coat: Color, sign_color: Color) -> Kit:
	var kit := Kit.new()
	for i in 8:
		var side := -1.0 if i < 4 else 1.0
		var along := (i % 4 - 1.5) * 0.17
		var foot := Vector3(side * (0.72 - absf(along) * 0.3), 0, along * 3.0 - 0.08)
		var knee := Vector3(side * 0.42, 0.58, along * 1.9 - 0.08)
		kit.moving(Kit.Part.LEG_A if (i + int(side > 0.0)) % 2 else Kit.Part.LEG_B, 0.35, 0.0, 0.7)
		kit.rod(Vector3(side * 0.1, 0.32, along * 0.7 - 0.1), knee, 0.035, coat.lightened(0.08), 5)
		kit.rod(knee, foot, 0.022, coat, 4)
	kit.still().ball(0.2, Vector3(0, 0.2, -0.12), coat, 0.8)
	kit.ball(0.31, Vector3(0, 0.2, 0.36), coat.darkened(0.1), 0.95)
	kit.box(Vector3(0.1, 0.05, 0.28), Vector3(0, 0.76, 0.36), sign_color, Vector3(-4, 45, 0))
	for side: float in [-1.0, 1.0]:
		for i in 2:
			kit.ball(0.028, Vector3((0.045 + 0.05 * i) * side, 0.36 + 0.03 * i, -0.28), EMBER, 1.0)
		kit.moving(Kit.Part.ARM, 0.3, 0.2, 0.8).cone(0.035, 0.17, Vector3(0.06 * side, 0.24, -0.3), WHITE.darkened(0.2), Vector3(-150, 0, 0), 4)
	return kit


# In first person. The grip is at the origin and the rest points up; sizes are in front of one's eyes. -------------

## A hand and the forearm that comes from below.
func _hand(kit: Kit, right := true) -> Kit:
	var side := 1.0 if right else -1.0
	kit.box(Vector3(0.075, 0.085, 0.085), Vector3(0, -0.045, 0), SKIN)
	for i in 4:
		kit.box(Vector3(0.08, 0.018, 0.03), Vector3(0, -0.04 + i * 0.021, -0.042), SKIN.lightened(0.05))
	kit.box(Vector3(0.085, 0.36, 0.09), Vector3(0.03 * side, -0.35, 0.21), Kit.team(0.8), Vector3(-38, 0, 6.0 * side))
	return kit.box(Vector3(0.1, 0.09, 0.1), Vector3(0.015 * side, -0.16, 0.055), LEATHER, Vector3(-38, 0, 6.0 * side))


## Empty, for tools that come from Blender.
func _held_grip() -> Kit:
	return _hand(Kit.new())


func _held_sword() -> Kit:
	return _sword(_hand(Kit.new()))


func _sword(kit: Kit) -> Kit:
	kit.cylinder(0.018, 0.018, 0.16, Vector3(0, -0.08, 0), LEATHER, Vector3.ZERO, 6)
	kit.ball(0.028, Vector3(0, -0.12, 0), GOLD)
	kit.box(Vector3(0.05, 0.025, 0.2), Vector3(0, 0.07, 0), GOLD)
	kit.box(Vector3(0.012, 0.6, 0.052), Vector3(0, 0.09, 0), STEEL)
	kit.box(Vector3(0.016, 0.5, 0.012), Vector3(0, 0.1, 0), IRON)
	return kit.cone(0.03, 0.09, Vector3(0, 0.69, 0), STEEL, Vector3(0, 45, 0), 4)


func _held_axe() -> Kit:
	return _axe(_hand(Kit.new()))


func _axe(kit: Kit) -> Kit:
	kit.cylinder(0.017, 0.021, 0.78, Vector3(0, -0.16, 0), DARK_WOOD, Vector3.ZERO, 6)
	kit.box(Vector3(0.05, 0.1, 0.08), Vector3(0, 0.46, -0.01), DARK_IRON)
	for i in 4:
		kit.box(Vector3(0.026 - i * 0.005, 0.11 + i * 0.045, 0.04), Vector3(0, 0.455 - i * 0.026, -0.06 - i * 0.036), STEEL if i > 1 else IRON)
	return kit.cone(0.025, 0.1, Vector3(0, 0.51, 0.03), IRON, Vector3(90, 0, 0), 4)


func _held_hammer() -> Kit:
	return _hammer(_hand(Kit.new()))


func _hammer(kit: Kit) -> Kit:
	kit.cylinder(0.02, 0.023, 0.8, Vector3(0, -0.18, 0), DARK_WOOD, Vector3.ZERO, 6)
	kit.box(Vector3(0.12, 0.13, 0.26), Vector3(0, 0.47, 0), IRON)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 0.15, 0.04), Vector3(0, 0.46, 0.13 * side), STEEL)
	return kit.box(Vector3(0.13, 0.03, 0.12), Vector3(0, 0.52, 0), GOLD)


## Both hands on one grip, the left one so far below the right.
func _both_hands(apart := 0.2) -> Kit:
	var kit := _hand(Kit.new())
	_hand(kit.within(Transform3D(Basis(Vector3.UP, 0.5), Vector3(0, -apart, 0))), false).within(Transform3D.IDENTITY)
	return kit


## An open hand with the palm up, for spells.
func _held_spell() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.095, 0.035, 0.1), Vector3(0, -0.01, 0), SKIN, Vector3(24, 0, 0))
	for i in 4:
		var x := -0.036 + i * 0.024
		kit.box(Vector3(0.02, 0.06, 0.022), Vector3(x, 0.005, -0.062), SKIN.lightened(0.05), Vector3(-26, 0, (i - 1.5) * -7.0))
		kit.box(Vector3(0.018, 0.045, 0.02), Vector3(x * 1.12, 0.052, -0.078), SKIN.lightened(0.05), Vector3(12, 0, (i - 1.5) * -7.0))
	kit.box(Vector3(0.022, 0.07, 0.024), Vector3(-0.06, 0.0, 0.005), SKIN.lightened(0.05), Vector3(0, 0, 32))
	kit.box(Vector3(0.085, 0.36, 0.09), Vector3(0.03, -0.32, 0.2), Kit.team(0.8), Vector3(-38, 0, 6.0))
	return kit.box(Vector3(0.1, 0.09, 0.1), Vector3(0.012, -0.12, 0.07), LEATHER, Vector3(-38, 0, 6.0))


func _held_dagger() -> Kit:
	return _dagger(_hand(Kit.new()))


func _dagger(kit: Kit) -> Kit:
	kit.cylinder(0.016, 0.016, 0.13, Vector3(0, -0.07, 0), LEATHER, Vector3.ZERO, 6)
	kit.ball(0.022, Vector3(0, -0.09, 0), IRON)
	kit.box(Vector3(0.04, 0.02, 0.12), Vector3(0, 0.055, 0), IRON)
	kit.box(Vector3(0.01, 0.2, 0.04), Vector3(0, 0.07, 0), STEEL)
	return kit.cone(0.024, 0.09, Vector3(0, 0.27, 0), STEEL, Vector3(0, 45, 0), 4)


func _held_torch() -> Kit:
	return _hand_torch(_hand(Kit.new()))


func _hand_torch(kit: Kit) -> Kit:
	kit.cylinder(0.022, 0.016, 0.5, Vector3(0, -0.14, 0), WOOD, Vector3.ZERO, 6)
	kit.cylinder(0.04, 0.034, 0.12, Vector3(0, 0.32, 0), DARK_WOOD, Vector3.ZERO, 7)
	kit.ball(0.05, Vector3(0, 0.46, 0), EMBER, 1.3)
	kit.cone(0.045, 0.16, Vector3(0, 0.47, 0), EMBER, Vector3(0, 0, 6), 6)
	return kit.cone(0.025, 0.1, Vector3(0.02, 0.52, 0), GOLD, Vector3(0, 0, -10), 5)


func _held_greatsword() -> Kit:
	return _greatsword(_both_hands(0.17))


func _greatsword(kit: Kit) -> Kit:
	kit.cylinder(0.019, 0.019, 0.36, Vector3(0, -0.27, 0), LEATHER, Vector3.ZERO, 6)
	kit.ball(0.034, Vector3(0, -0.3, 0), GOLD)
	kit.box(Vector3(0.05, 0.03, 0.3), Vector3(0, 0.08, 0), DARK_IRON)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.055, 0.05, 0.035), Vector3(0, 0.075, 0.15 * side), GOLD)
	kit.box(Vector3(0.022, 0.12, 0.05), Vector3(0, 0.11, 0), DARK_IRON)
	kit.box(Vector3(0.014, 0.9, 0.07), Vector3(0, 0.2, 0), STEEL)
	kit.box(Vector3(0.019, 0.72, 0.018), Vector3(0, 0.2, 0), IRON)
	return kit.cone(0.042, 0.14, Vector3(0, 1.1, 0), STEEL, Vector3(0, 45, 0), 4)


func _held_great_axe() -> Kit:
	return _great_axe(_both_hands(0.24))


func _great_axe(kit: Kit) -> Kit:
	kit.cylinder(0.019, 0.022, 1.2, Vector3(0, -0.36, 0), DARK_WOOD, Vector3.ZERO, 6)
	kit.cylinder(0.026, 0.026, 0.05, Vector3(0, -0.38, 0), IRON, Vector3.ZERO, 6)
	kit.box(Vector3(0.056, 0.16, 0.09), Vector3(0, 0.66, 0), DARK_IRON)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var wide := 0.13 + i * 0.05
			kit.box(Vector3(0.028 - i * 0.006, wide, 0.042), Vector3(0, 0.74 - wide / 2.0, (0.065 + i * 0.038) * side), STEEL if i > 1 else IRON)
	return kit.cone(0.026, 0.14, Vector3(0, 0.82, 0), STEEL, Vector3(0, 45, 0), 4)


func _held_maul() -> Kit:
	return _maul(_both_hands(0.24))


func _maul(kit: Kit) -> Kit:
	kit.cylinder(0.021, 0.025, 1.12, Vector3(0, -0.36, 0), DARK_WOOD, Vector3.ZERO, 6)
	kit.box(Vector3(0.17, 0.18, 0.34), Vector3(0, 0.64, 0), IRON)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.2, 0.21, 0.06), Vector3(0, 0.625, 0.17 * side), STEEL)
	kit.box(Vector3(0.185, 0.05, 0.1), Vector3(0, 0.705, 0), GOLD)
	return kit.cone(0.03, 0.1, Vector3(0, 0.82, 0), DARK_IRON, Vector3(0, 45, 0), 4)


func _held_spear() -> Kit:
	# Held level, unlike the others, so the arm comes from another side.
	var kit := Kit.new()
	_hand(kit.within(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(76.0)), Vector3.ZERO))).within(Transform3D.IDENTITY)
	return _spear(kit)


func _spear(kit: Kit) -> Kit:
	kit.cylinder(0.014, 0.017, 1.75, Vector3(0, -0.75, 0), WOOD, Vector3.ZERO, 6)
	kit.cylinder(0.022, 0.022, 0.09, Vector3(0, 0.96, 0), Kit.team(1.1), Vector3.ZERO, 6)
	return kit.cone(0.036, 0.24, Vector3(0, 1.04, 0), STEEL, Vector3(0, 45, 0), 4)


## Held in the left hand. It has no string: the captain draws that, from tip to tip at the back, so that it can be pulled
## back with the arrow; see [constant Captain.BOW_TIP].
func _held_bow() -> Kit:
	return _bow(_hand(Kit.new(), false), false)


func _bow(kit: Kit, strung := true) -> Kit:
	kit.box(Vector3(0.03, 0.18, 0.035), Vector3(0, -0.09, 0), LEATHER)
	for side: float in [-1.0, 1.0]:
		var middles := [Vector3(0, 0.17, 0.012), Vector3(0, 0.33, 0.05), Vector3(0, 0.46, 0.115)]
		for i in 3:
			var at: Vector3 = middles[i] * Vector3(1, side, 1)
			kit.box(Vector3(0.026 - i * 0.004, 0.19, 0.028 - i * 0.004), at - Vector3(0, 0.095, 0).rotated(Vector3.RIGHT, side * (0.08 + i * 0.2)),
					LIGHT_WOOD if i < 2 else WHITE, Vector3(rad_to_deg(side * (0.08 + i * 0.2)), 0, 0))
	if not strung:
		return kit
	return kit.box(Vector3(0.004, 1.06, 0.004), Vector3(0, -0.53, 0.145), WHITE)


func _held_staff() -> Kit:
	return _staff(_hand(Kit.new()))


func _staff(kit: Kit) -> Kit:
	kit.cylinder(0.022, 0.018, 1.2, Vector3(0, -0.6, 0), DARK_WOOD, Vector3.ZERO, 6)
	for i in 3:
		kit.box(Vector3(0.018, 0.16, 0.018), Vector3(0, 0.58, 0) + Vector3(0, 0, 0.05).rotated(Vector3.UP, TAU * i / 3), GOLD, Vector3(0, rad_to_deg(TAU * i / 3), 0))
	return kit.ball(0.05, Vector3(0, 0.64, 0), FROST, 1.3)


## Seen from behind, with the arm that carries it.
func _held_shield() -> Kit:
	return _arm_behind(_round_shield(Kit.new()))


## The hand and forearm that carry a shield, seen from behind.
func _arm_behind(kit: Kit) -> Kit:
	kit.box(Vector3(0.09, 0.1, 0.09), Vector3(0.1, -0.05, 0), SKIN)
	return kit.box(Vector3(0.09, 0.34, 0.09), Vector3(-0.02, -0.3, 0.02), Kit.team(0.8), Vector3(0, 0, -34))


## Its face towards -z, and the grip behind at the origin.
func _round_shield(kit: Kit) -> Kit:
	kit.cylinder(0.3, 0.3, 0.03, Vector3(0, 0, -0.06), WOOD, Vector3(90, 0, 0), 12)
	kit.cylinder(0.31, 0.31, 0.02, Vector3(0, 0, -0.08), Kit.team(1.1), Vector3(90, 0, 0), 12)
	kit.cylinder(0.325, 0.325, 0.022, Vector3(0, 0, -0.072), IRON, Vector3(90, 0, 0), 12)
	for x: float in [-0.13, 0.0, 0.13]:
		kit.box(Vector3(0.012, 0.52, 0.012), Vector3(x, -0.26, -0.036), DARK_WOOD)
	return kit.box(Vector3(0.42, 0.04, 0.03), Vector3(0, -0.02, -0.03), DARK_IRON)


## Points forward, with its feathers at the origin.
func _held_arrow() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.005, 0.005, 0.5, Vector3(0, 0, 0.0), WOOD, Vector3(-90, 0, 0), 5)
	kit.cone(0.011, 0.045, Vector3(0, 0, -0.5), STEEL, Vector3(-90, 0, 0), 4)
	for i in 3:
		kit.box(Vector3(0.002, 0.013, 0.05), Vector3(0, 0.004, -0.06).rotated(Vector3.BACK, TAU * i / 3), Kit.team(1.2), Vector3(0, 0, rad_to_deg(TAU * i / 3)))
	return kit


## A long shield from behind.
func _held_long(face: Color, rim: Color) -> Kit:
	return _arm_behind(_long(Kit.new(), face, rim))


## Its face towards -z, and the grip behind at the origin.
func _long(kit: Kit, face: Color, rim: Color) -> Kit:
	# Planks, the outer ones lower, so that the top is an arch.
	for i in 5:
		var x := (i - 2) * 0.088
		var top := 0.2 - absf(i - 2) * absf(i - 2) * 0.022
		var length := 0.74 - absf(i - 2) * 0.15
		kit.box(Vector3(0.084, length, 0.03), Vector3(x, top - length, -0.06), WOOD.lightened(0.06 * (i % 2)))
		kit.box(Vector3(0.088, length, 0.02), Vector3(x, top - length, -0.085), face)
		kit.box(Vector3(0.092, 0.03, 0.055), Vector3(x, top - 0.01, -0.07), rim)
		kit.box(Vector3(0.092, 0.03, 0.055), Vector3(x, top - length - 0.01, -0.07), rim)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.028, 0.46, 0.055), Vector3(0.23 * side, -0.33, -0.07), rim)
		for y: float in [0.02, -0.24]:
			kit.box(Vector3(0.03, 0.03, 0.02), Vector3(0.15 * side, y, -0.04), rim)
	return kit.box(Vector3(0.42, 0.04, 0.03), Vector3(0, -0.02, -0.03), DARK_IRON)


func _held_kite() -> Kit:
	return _held_long(Kit.team(1.1), IRON)


func _held_oathwall() -> Kit:
	return _held_long(DARK_IRON, GOLD)


# Weapons alone, for people with bones (components/rigged_squad.gd), in metres. What is held has its grip at the
# origin and points along +y; shields face -z with the grip at the origin; the helmet sits on the head's bone, with
# its front towards -z. ------------------------------------------------------------------------------------------

func _weapon_sword() -> Kit:
	return _sword(Kit.new())


func _weapon_axe() -> Kit:
	return _axe(Kit.new())


func _weapon_hammer() -> Kit:
	return _hammer(Kit.new())


func _weapon_spear() -> Kit:
	return _spear(Kit.new())


func _weapon_bow() -> Kit:
	return _bow(Kit.new())


func _weapon_dagger() -> Kit:
	return _dagger(Kit.new())


func _weapon_torch() -> Kit:
	return _hand_torch(Kit.new())


func _weapon_greatsword() -> Kit:
	return _greatsword(Kit.new())


func _weapon_great_axe() -> Kit:
	return _great_axe(Kit.new())


func _weapon_maul() -> Kit:
	return _maul(Kit.new())


func _weapon_club() -> Kit:
	return _club(Kit.new())


func _held_club() -> Kit:
	return _club(_hand(Kit.new()))


## A troll's: a young tree, thicker at the top, with a stone bound into it.
func _club(kit: Kit) -> Kit:
	kit.cylinder(0.045, 0.03, 0.5, Vector3(0, -0.1, 0), DARK_WOOD, Vector3.ZERO, 6)
	kit.cylinder(0.09, 0.045, 0.75, Vector3(0, 0.4, 0), WOOD, Vector3(3, 0, 0), 7)
	kit.cylinder(0.06, 0.09, 0.12, Vector3(0, 1.15, 0.0), WOOD, Vector3(3, 0, 0), 7)
	kit.box(Vector3(0.11, 0.1, 0.13), Vector3(0.05, 0.95, -0.03), STONE, Vector3(0, 20, 15))
	return kit.cylinder(0.095, 0.095, 0.05, Vector3(0, 0.88, 0.02), LEATHER, Vector3(3, 0, 0), 7)


func _weapon_staff() -> Kit:
	return _staff(Kit.new())


func _weapon_shield() -> Kit:
	return _round_shield(Kit.new())


## Round at the top and pointed at the bottom, in rows that narrow downwards.
func _weapon_kite() -> Kit:
	var kit := Kit.new()
	for i in 7:
		var y := 0.26 - i * 0.12
		var width := 0.5 * cos(clampf((i - 1.5) / 5.0, 0.0, 1.0) * PI * 0.5) + 0.06
		if i == 0:
			width = 0.4
		kit.box(Vector3(width + 0.04, 0.13, 0.03), Vector3(0, y, -0.06), IRON)
		kit.box(Vector3(width, 0.13, 0.025), Vector3(0, y, -0.08), Kit.team(1.1))
	kit.box(Vector3(0.05, 0.78, 0.02), Vector3(0, -0.08, -0.095), WHITE)
	kit.box(Vector3(0.36, 0.05, 0.02), Vector3(0, 0.12, -0.095), WHITE)
	return kit.box(Vector3(0.42, 0.04, 0.03), Vector3(0, -0.02, -0.03), DARK_IRON)


## The legionary's: as tall as a child, curved around the one behind it, with a boss in the middle.
func _weapon_tower() -> Kit:
	var kit := Kit.new()
	for i in 5:
		var across := (i - 2) / 2.0
		var x := across * 0.25
		var z := -0.06 - 0.05 * (1.0 - across * across)
		kit.box(Vector3(0.13, 1.0, 0.03), Vector3(x, -0.12, z), Kit.team(1.05), Vector3(0, -across * 22.0, 0))
		for y: float in [0.38, -0.62]:
			kit.box(Vector3(0.135, 0.05, 0.045), Vector3(x, y, z - 0.005), GOLD, Vector3(0, -across * 22.0, 0))
	kit.box(Vector3(0.04, 0.9, 0.02), Vector3(0, -0.12, -0.125), GOLD)
	kit.box(Vector3(0.5, 0.04, 0.02), Vector3(0, -0.12, -0.12), GOLD)
	kit.ball(0.08, Vector3(0, -0.12, -0.13), GOLD, 0.6)
	return kit.box(Vector3(0.42, 0.04, 0.03), Vector3(0, -0.02, -0.03), DARK_IRON)


func _weapon_oathwall() -> Kit:
	return _long(Kit.new(), DARK_IRON, GOLD)


# Helmets sit on the head's bone with the face towards -z. They are a little wider than the head, so that a mail coif
# (art/blender/outfits.py) fits under them; narrower from side to side than from front to back, like a head.

## The middle of the head, from where helmets are measured, and how much narrower a head is across.
const CROWN := Vector3(0, 0, 0.006)
const NARROW := 0.84


## A round cap from [param bottom] up, in rings, as high as [param height] at most: half a ball when it is as high as
## it is wide.
func _dome(kit: Kit, radius: float, bottom: float, height: float, color: Color, segments := 12) -> Kit:
	var rings := 5
	for i in rings:
		var a := float(i) / rings
		var b := float(i + 1) / rings
		var low := radius * sqrt(1.0 - a * a)
		var high := radius * sqrt(1.0 - b * b)
		kit.cylinder(high, low, height / rings, CROWN + Vector3(0, bottom + height * a, 0), color, Vector3.ZERO, segments)
	return kit


func _helmet_frame(kit: Kit) -> Kit:
	return kit.within(Transform3D(Basis.from_scale(Vector3(NARROW, 1, 1)), Vector3.ZERO))


## A pointed steel cap with a band and a nose guard, like the soldier's.
func _weapon_helmet() -> Kit:
	var kit := _helmet_frame(Kit.new())
	kit.cylinder(0.156, 0.158, 0.06, CROWN + Vector3(0, 0.09, 0), IRON, Vector3.ZERO, 12)
	kit.cylinder(0.022, 0.154, 0.23, CROWN + Vector3(0, 0.14, 0), STEEL, Vector3.ZERO, 12)
	return kit.box(Vector3(0.028, 0.11, 0.02), CROWN + Vector3(0, 0.02, -0.162), STEEL)


## Round with a broad brim all round, for those who stand under arrows.
func _weapon_helmet_kettle() -> Kit:
	var kit := _helmet_frame(Kit.new())
	_dome(kit, 0.148, 0.1, 0.215, IRON)
	kit.cylinder(0.146, 0.146, 0.03, CROWN + Vector3(0, 0.095, 0), DARK_IRON, Vector3.ZERO, 12)
	kit.within(Transform3D.IDENTITY)
	return kit.cylinder(0.215, 0.225, 0.014, CROWN + Vector3(0, 0.1, 0), STEEL, Vector3.ZERO, 14)


## Shut all round, with a slit to see out of and a cross on the face; a crest in the team colour.
func _weapon_helmet_great() -> Kit:
	var kit := _helmet_frame(Kit.new())
	kit.cylinder(0.15, 0.152, 0.3, CROWN + Vector3(0, -0.06, 0), DARK_IRON, Vector3.ZERO, 12)
	kit.cylinder(0.11, 0.15, 0.05, CROWN + Vector3(0, 0.24, 0), DARK_IRON, Vector3.ZERO, 12)
	kit.box(Vector3(0.21, 0.022, 0.03), CROWN + Vector3(0, 0.105, -0.15), HOLLOW)
	kit.box(Vector3(0.03, 0.2, 0.02), CROWN + Vector3(0, -0.05, -0.158), GOLD)
	kit.box(Vector3(0.17, 0.028, 0.02), CROWN + Vector3(0, 0.135, -0.155), GOLD)
	kit.within(Transform3D.IDENTITY)
	return kit.box(Vector3(0.025, 0.07, 0.24), CROWN + Vector3(0, 0.285, 0.0), Kit.team(1.1))


## A round helm with guards around the eyes and down the nose, for the vikingr.
func _weapon_helmet_spectacle() -> Kit:
	var kit := _helmet_frame(Kit.new())
	_dome(kit, 0.149, 0.1, 0.215, IRON)
	kit.cylinder(0.147, 0.147, 0.03, CROWN + Vector3(0, 0.095, 0), DARK_IRON, Vector3.ZERO, 12)
	kit.box(Vector3(0.022, 0.03, 0.26), CROWN + Vector3(0, 0.28, 0), DARK_IRON)
	kit.box(Vector3(0.026, 0.1, 0.02), CROWN + Vector3(0, 0.02, -0.152), DARK_IRON)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.022, 0.02), CROWN + Vector3(0.05 * side, 0.03, -0.146), DARK_IRON, Vector3(0, 0, -12.0 * side))
		kit.box(Vector3(0.02, 0.07, 0.02), CROWN + Vector3(0.09 * side, 0.035, -0.13), DARK_IRON, Vector3(0, 30.0 * side, 0))
	return kit


## Broad and heavy, with plates down the cheeks and a gilded ridge.
func _weapon_helmet_dwarf() -> Kit:
	var kit := _helmet_frame(Kit.new())
	_dome(kit, 0.16, 0.1, 0.22, STEEL)
	kit.cylinder(0.157, 0.159, 0.055, CROWN + Vector3(0, 0.08, 0), GOLD, Vector3.ZERO, 12)
	kit.box(Vector3(0.03, 0.045, 0.27), CROWN + Vector3(0, 0.285, 0.0), GOLD)
	kit.box(Vector3(0.03, 0.12, 0.022), CROWN + Vector3(0, -0.01, -0.158), STEEL)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.025, 0.15, 0.1), CROWN + Vector3(0.15 * side, -0.06, -0.04), STEEL, Vector3(0, 0, 4.0 * side))
	return kit


## Rough black iron, low on the brow, with spikes.
func _weapon_helmet_orc() -> Kit:
	var kit := _helmet_frame(Kit.new())
	_dome(kit, 0.16, 0.085, 0.215, DARK_IRON, 9)
	kit.cylinder(0.16, 0.163, 0.045, CROWN + Vector3(0, 0.07, 0), IRON, Vector3.ZERO, 9)
	kit.within(Transform3D.IDENTITY)
	for spike: Array in [[Vector3(0, 0.285, 0.0), Vector3.ZERO], [Vector3(0.085, 0.24, 0.03), Vector3(0, 0, -35)],
			[Vector3(-0.085, 0.24, 0.03), Vector3(0, 0, 35)], [Vector3(0, 0.23, 0.1), Vector3(40, 0, 0)]]:
		kit.cone(0.025, 0.11, CROWN + spike[0], IRON, spike[1], 5)
	return kit


## A small leather cap with an iron band, pulled down to the ears.
func _weapon_helmet_goblin() -> Kit:
	var kit := _helmet_frame(Kit.new())
	kit.cylinder(0.04, 0.152, 0.24, CROWN + Vector3(0, 0.1, 0.01), LEATHER, Vector3(-8, 0, 0), 8)
	return kit.cylinder(0.147, 0.15, 0.035, CROWN + Vector3(0, 0.09, 0), IRON, Vector3.ZERO, 8)


## Smooth and gilded, with a tall swept crest and pointed cheek guards.
func _weapon_helmet_elf() -> Kit:
	var kit := _helmet_frame(Kit.new())
	_dome(kit, 0.148, 0.1, 0.21, PALE)
	kit.cylinder(0.146, 0.146, 0.025, CROWN + Vector3(0, 0.1, 0), GOLD, Vector3.ZERO, 12)
	kit.box(Vector3(0.016, 0.13, 0.2), CROWN + Vector3(0, 0.25, 0.06), GOLD, Vector3(-28, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.cone(0.03, 0.14, CROWN + Vector3(0.135 * side, 0.1, -0.05), GOLD, Vector3(180, 0, -8.0 * side), 4)
	return kit


# Armour and shields, worn over somebody of ordinary size -------------------------------------------

func _helmet(kit: Kit, color: Color, band: Color) -> void:
	kit.cylinder(0.235, 0.24, 0.12, Vector3(0, 1.34, 0), band)
	kit.cylinder(0.03, 0.235, 0.32, Vector3(0, 1.46, 0), color)
	kit.box(Vector3(0.05, 0.2, 0.04), Vector3(0, 1.22, -0.2), band)


func _worn_padded() -> Kit:
	var kit := Kit.new()
	var linen := Color("b9a57c")
	kit.cylinder(0.29, 0.37, 0.78, Vector3(0, 0.46, 0), linen)
	for i in 4:
		kit.cylinder(0.312 + i * 0.018, 0.316 + i * 0.018, 0.03, Vector3(0, 1.04 - i * 0.15, 0), linen.darkened(0.3))
	kit.cylinder(0.17, 0.22, 0.1, Vector3(0, 1.2, 0), linen.darkened(0.12))
	return kit.box(Vector3(0.2, 0.4, 0.03), Vector3(0, 0.5, -0.33), Kit.team(1.0), Vector3(6, 0, 0))


func _worn_mail() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.3, 0.4, 0.9, Vector3(0, 0.36, 0), IRON)
	kit.cylinder(0.385, 0.4, 0.05, Vector3(0, 0.36, 0), GOLD.darkened(0.25))
	kit.cylinder(0.2, 0.33, 0.16, Vector3(0, 1.12, 0), IRON.lightened(0.12))
	kit.cylinder(0.35, 0.36, 0.07, Vector3(0, 0.72, 0), LEATHER)
	kit.box(Vector3(0.26, 0.5, 0.03), Vector3(0, 0.36, -0.36), Kit.team(1.0), Vector3(6, 0, 0))
	_helmet(kit, STEEL, IRON)
	return kit


func _worn_plate() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.33, 0.27, 0.42, Vector3(0, 0.78, 0), STEEL)
	for i in 3:
		kit.cylinder(0.29 + i * 0.03, 0.33 + i * 0.03, 0.14, Vector3(0, 0.66 - i * 0.12, 0), STEEL.darkened(i * 0.07))
	kit.box(Vector3(0.05, 0.36, 0.05), Vector3(0, 0.8, -0.32), GOLD)
	for side: float in [-1.0, 1.0]:
		kit.ball(0.19, Vector3(0.35 * side, 1.08, 0), STEEL.lightened(0.08), 0.8)
	kit.box(Vector3(0.36, 0.38, 0.38), Vector3(0, 1.22, 0), STEEL)
	kit.box(Vector3(0.28, 0.04, 0.03), Vector3(0, 1.41, -0.19), HOLLOW)
	kit.box(Vector3(0.05, 0.38, 0.05), Vector3(0, 1.2, -0.19), GOLD)
	kit.box(Vector3(0.06, 0.24, 0.42), Vector3(0, 1.6, 0.05), Kit.team(1.2))
	return kit


func _worn_barrow_mail() -> Kit:
	var kit := Kit.new()
	var dark := Color("2e3a44")
	kit.cylinder(0.3, 0.41, 0.94, Vector3(0, 0.32, 0), dark)
	for i in 3:
		kit.cylinder(0.33 + i * 0.024, 0.335 + i * 0.024, 0.04, Vector3(0, 0.98 - i * 0.24, 0), GOLD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.28, 0.12, 0.36), Vector3(0.33 * side, 1.08, 0), dark.lightened(0.12), Vector3(0, 0, -16 * side))
	kit.box(Vector3(0.22, 0.46, 0.03), Vector3(0, 0.36, -0.37), Kit.team(0.9), Vector3(6, 0, 0))
	_helmet(kit, dark.lightened(0.12), GOLD)
	return kit


func _worn_round_shield() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.42, 0.42, 0.06, Vector3(-0.4, 0.86, -0.4), IRON, Vector3(90, 0, 0), 12)
	kit.cylinder(0.38, 0.38, 0.07, Vector3(-0.4, 0.86, -0.41), Kit.team(1.15), Vector3(90, 0, 0), 12)
	kit.box(Vector3(0.1, 0.76, 0.03), Vector3(-0.4, 0.48, -0.48), WHITE)
	return kit.cylinder(0.12, 0.12, 0.1, Vector3(-0.4, 0.86, -0.46), STEEL, Vector3(90, 0, 0), 8)


func _long_shield(face: Color, rim: Color, sign_color: Color) -> Kit:
	var kit := Kit.new()
	kit.within(Transform3D(Basis(Vector3.UP, deg_to_rad(10.0)), Vector3(-0.4, 0.3, -0.44)))
	for i in 4:
		var width := 0.16 + i * 0.15
		kit.box(Vector3(width + 0.05, 0.14, 0.05), Vector3(0, i * 0.13, 0), rim)
		kit.box(Vector3(width - 0.02, 0.14, 0.06), Vector3(0, i * 0.13 + 0.01, -0.005), face)
	kit.box(Vector3(0.66, 0.52, 0.05), Vector3(0, 0.52, 0), rim)
	kit.box(Vector3(0.58, 0.46, 0.06), Vector3(0, 0.52, -0.005), face)
	kit.box(Vector3(0.09, 0.84, 0.03), Vector3(0, 0.14, -0.04), sign_color)
	return kit.box(Vector3(0.5, 0.09, 0.03), Vector3(0, 0.66, -0.04), sign_color)


func _worn_kite_shield() -> Kit:
	return _long_shield(Kit.team(1.1), IRON, WHITE)


func _worn_oathwall() -> Kit:
	return _long_shield(DARK_IRON, GOLD, EMBER)


# People ------------------------------------------------------------------------------------------

## Legs, body, head and left arm. The right arm is for whatever it holds.
func _person(tunic: Color, legs: Color, arms: Color, bulk := 1.0, skin := SKIN) -> Kit:
	var kit := Kit.new()
	kit.moving(Kit.Part.LEG_A, 0.62).box(Vector3(0.17, 0.62, 0.2) * Vector3(bulk, 1, bulk), Vector3(-0.13 * bulk, 0, 0), legs)
	kit.moving(Kit.Part.LEG_B, 0.62).box(Vector3(0.17, 0.62, 0.2) * Vector3(bulk, 1, bulk), Vector3(0.13 * bulk, 0, 0), legs)
	kit.still().cylinder(0.25 * bulk, 0.31 * bulk, 0.68, Vector3(0, 0.55, 0), tunic)
	kit.box(Vector3(0.14, 0.52, 0.16) * Vector3(bulk, 1, bulk), Vector3(-0.33 * bulk, 0.68, -0.05), arms, Vector3(18, 0, -8))
	kit.box(Vector3(0.24, 0.26, 0.24), Vector3(0, 1.26, -0.01), skin)
	return kit


## Leaves the kit moving with the right arm.
func _arm(kit: Kit, color: Color, bulk := 1.0, swing := 1.3) -> Kit:
	kit.moving(Kit.Part.ARM, 1.15, 0.0, swing)
	return kit.box(Vector3(0.14, 0.14, 0.5) * Vector3(bulk, bulk, 1), Vector3(0.33 * bulk, 0.92, -0.2), color, Vector3(-12, 0, 0))


func _worker() -> Kit:
	var kit := _person(Kit.team(0.85), LEATHER, CLOTH)
	kit.cylinder(0.12, 0.3, 0.12, Vector3(0, 1.47, 0), THATCH)
	kit.box(Vector3(0.5, 0.12, 0.5), Vector3(0, 0.78, 0), LEATHER)
	return _arm(kit, CLOTH, 1.0, HandTools.REACH) # What they hold comes from there too.


func _militia() -> Kit:
	var kit := _person(CLOTH, LEATHER, CLOTH)
	kit.cylinder(0.1, 0.27, 0.16, Vector3(0, 1.46, 0), FUR)
	kit.box(Vector3(0.5, 0.14, 0.5), Vector3(0, 0.8, 0), Kit.team(1.0))
	kit.box(Vector3(0.15, 0.5, 0.07), Vector3(0.1, 0.85, -0.27), Kit.team(0.9), Vector3(0, 0, 25))
	_arm(kit, CLOTH, 1.0, -0.6)
	kit.cylinder(0.03, 0.03, 1.8, Vector3(0.33, 0.25, -0.45), WOOD, Vector3.ZERO, 4)
	kit.box(Vector3(0.28, 0.05, 0.05), Vector3(0.33, 2.0, -0.45), IRON)
	for x: float in [-0.12, 0.0, 0.12]:
		kit.box(Vector3(0.035, 0.34, 0.035), Vector3(0.33 + x, 2.03, -0.45), IRON)
	return kit


func _villager() -> Kit:
	var kit := _person(Color("8a7a58"), LEATHER, CLOTH, 0.95)
	kit.box(Vector3(0.3, 0.45, 0.05), Vector3(0, 0.4, -0.3), CLOTH)
	kit.cylinder(0.12, 0.17, 0.1, Vector3(0, 1.5, 0.01), FUR)
	kit.moving(Kit.Part.ARM, 1.15).box(Vector3(0.14, 0.52, 0.16), Vector3(0.31, 0.68, -0.05), CLOTH, Vector3(18, 0, 8))
	return kit.cylinder(0.17, 0.13, 0.2, Vector3(0.36, 0.5, -0.2), THATCH)


## Sword up and shield in front.
func _soldier() -> Kit:
	var kit := _person(Kit.team(0.9), LEATHER, IRON)
	kit.cylinder(0.28, 0.33, 0.16, Vector3(0, 0.98, 0), IRON)
	kit.box(Vector3(0.56, 0.09, 0.56), Vector3(0, 0.76, 0), LEATHER)
	kit.cylinder(0.04, 0.19, 0.24, Vector3(0, 1.44, 0), STEEL)
	kit.cylinder(0.2, 0.2, 0.06, Vector3(0, 1.41, 0), IRON)
	kit.box(Vector3(0.05, 0.18, 0.04), Vector3(0, 1.3, -0.14), STEEL)
	kit.cylinder(0.36, 0.36, 0.07, Vector3(-0.38, 0.88, -0.3), Kit.team(1.15), Vector3(90, 0, 0), 10)
	kit.cylinder(0.1, 0.1, 0.12, Vector3(-0.38, 0.88, -0.32), STEEL, Vector3(90, 0, 0), 6)
	_arm(kit, IRON, 1.0, 1.5)
	kit.box(Vector3(0.08, 0.85, 0.035), Vector3(0.33, 0.98, -0.45), STEEL, Vector3(-15, 0, 0))
	return kit.box(Vector3(0.26, 0.06, 0.07), Vector3(0.33, 0.98, -0.45), GOLD)


func _spearman() -> Kit:
	var kit := _person(Kit.team(0.9), LEATHER, CLOTH)
	kit.cylinder(0.05, 0.19, 0.28, Vector3(0, 1.42, 0), IRON)
	kit.box(Vector3(0.05, 0.16, 0.04), Vector3(0, 1.32, -0.14), IRON)
	kit.cylinder(0.36, 0.36, 0.07, Vector3(-0.38, 0.88, -0.3), Kit.team(1.15), Vector3(90, 0, 0), 8)
	kit.cylinder(0.1, 0.1, 0.12, Vector3(-0.38, 0.88, -0.32), STEEL, Vector3(90, 0, 0), 5)
	_arm(kit, CLOTH, 1.0, -0.5)
	kit.cylinder(0.03, 0.03, 2.1, Vector3(0.33, 0.2, -0.45), WOOD, Vector3.ZERO, 4)
	return kit.cone(0.08, 0.34, Vector3(0.33, 2.3, -0.45), STEEL, Vector3.ZERO, 4)


func _archer() -> Kit:
	var kit := _person(LEATHER, DARK_WOOD, Kit.team(0.8), 0.92)
	kit.cone(0.24, 0.42, Vector3(0, 1.3, 0.03), Kit.team(0.95))
	kit.box(Vector3(0.44, 0.5, 0.08), Vector3(0, 0.72, 0.22), Kit.team(0.7), Vector3(-8, 0, 0))
	kit.cylinder(0.09, 0.07, 0.5, Vector3(0.12, 0.85, 0.28), DARK_WOOD, Vector3(0, 0, -18), 5)
	kit.box(Vector3(0.05, 0.62, 0.06), Vector3(-0.38, 1.0, -0.5), LIGHT_WOOD, Vector3(18, 0, 0))
	kit.box(Vector3(0.05, 0.62, 0.06), Vector3(-0.38, 0.46, -0.31), LIGHT_WOOD, Vector3(-18, 0, 0))
	return _arm(kit, LEATHER, 0.92, 0.5)


func _ironguard() -> Kit:
	var kit := _person(IRON, DARK_IRON, DARK_IRON, 1.25)
	for side: float in [-1.0, 1.0]:
		kit.ball(0.2, Vector3(0.36 * side, 1.02, 0), STEEL, 0.8)
		kit.cone(0.06, 0.24, Vector3(0.16 * side, 1.5, 0), WHITE, Vector3(0, 0, -35 * side), 4)
	kit.box(Vector3(0.31, 0.32, 0.31), Vector3(0, 1.24, 0), STEEL)
	kit.box(Vector3(0.2, 0.05, 0.03), Vector3(0, 1.4, -0.16), HOLLOW)
	kit.box(Vector3(0.36, 0.62, 0.05), Vector3(0, 0.42, -0.36), Kit.team(1.0))
	kit.box(Vector3(0.62, 1.05, 0.09), Vector3(-0.42, 0.32, -0.38), Kit.team(1.1))
	kit.box(Vector3(0.12, 1.05, 0.11), Vector3(-0.42, 0.32, -0.38), STEEL)
	_arm(kit, DARK_IRON, 1.25, 1.6)
	kit.cylinder(0.04, 0.04, 1.2, Vector3(0.42, 0.75, -0.45), DARK_WOOD, Vector3.ZERO, 4)
	return kit.box(Vector3(0.07, 0.36, 0.42), Vector3(0.42, 1.55, -0.6), STEEL)


func _sellsword() -> Kit:
	var kit := _person(FUR, DARK_WOOD, LEATHER, 1.08)
	kit.box(Vector3(0.28, 0.12, 0.28), Vector3(0, 1.45, 0.02), DARK_WOOD)
	kit.box(Vector3(0.52, 0.85, 0.07), Vector3(0, 0.38, 0.27), Kit.team(0.75), Vector3(-10, 0, 0))
	kit.box(Vector3(0.62, 0.13, 0.56), Vector3(0, 0.95, 0), Kit.team(1.0), Vector3(0, 0, 32))
	_arm(kit, LEATHER, 1.08, 1.7)
	kit.box(Vector3(0.09, 1.25, 0.04), Vector3(0.36, 1.0, -0.45), STEEL, Vector3(-15, 0, 0))
	return kit.box(Vector3(0.34, 0.06, 0.07), Vector3(0.36, 1.0, -0.45), GOLD)


## Someone in a robe, with a staff in the right hand.
## With a crested helmet and a shield as tall as a child.
func _legionary() -> Kit:
	var kit := _person(STEEL, LEATHER, IRON, 1.18)
	for i in 3:
		kit.cylinder(0.33 + i * 0.015, 0.34 + i * 0.015, 0.07, Vector3(0, 1.0 - i * 0.16, 0), IRON)
	kit.cylinder(0.3, 0.4, 0.28, Vector3(0, 0.38, 0), Kit.team(0.9))
	kit.cylinder(0.1, 0.2, 0.2, Vector3(0, 1.42, 0), STEEL)
	kit.box(Vector3(0.05, 0.22, 0.46), Vector3(0, 1.56, 0.02), Kit.team(1.2))
	kit.box(Vector3(0.6, 1.0, 0.07), Vector3(-0.36, 0.34, -0.4), Kit.team(1.05), Vector3(0, 12, 0))
	kit.box(Vector3(0.64, 0.07, 0.09), Vector3(-0.36, 1.3, -0.4), GOLD, Vector3(0, 12, 0))
	kit.ball(0.11, Vector3(-0.37, 0.74, -0.46), GOLD)
	_arm(kit, IRON, 1.18, 1.1)
	kit.box(Vector3(0.09, 0.05, 0.75), Vector3(0.39, 0.98, -0.78), STEEL)
	return kit.box(Vector3(0.2, 0.08, 0.06), Vector3(0.39, 0.97, -0.44), GOLD)


## A wizard who expects to be hit.
func _battlemage() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.24, 0.42, 1.1, Vector3.ZERO, Kit.team(0.65), Vector3.ZERO, 7)
	kit.cylinder(0.3, 0.29, 0.42, Vector3(0, 0.76, 0), STEEL)
	for side: float in [-1.0, 1.0]:
		kit.ball(0.16, Vector3(0.33 * side, 1.0, 0), GOLD, 0.8)
	kit.box(Vector3(0.22, 0.24, 0.2), Vector3(0, 1.22, -0.03), SKIN)
	kit.cylinder(0.17, 0.2, 0.12, Vector3(0, 1.4, 0), GOLD)
	kit.box(Vector3(0.5, 0.95, 0.06), Vector3(0, 0.2, 0.3), Kit.team(1.0), Vector3(-10, 0, 0))
	kit.box(Vector3(0.16, 0.5, 0.18), Vector3(-0.34, 0.6, -0.12), IRON, Vector3(26, 0, -10))
	kit.ball(0.12, Vector3(-0.4, 0.66, -0.42), EMBER)
	_arm(kit, IRON, 1.1, 0.9)
	kit.box(Vector3(0.08, 0.95, 0.04), Vector3(0.36, 1.0, -0.45), FROST, Vector3(-15, 0, 0))
	return kit.box(Vector3(0.28, 0.06, 0.07), Vector3(0.36, 1.0, -0.45), GOLD)


## Bare arms, a bear's head and two axes.
func _berserker() -> Kit:
	var kit := _person(FUR, LEATHER, SKIN, 1.15)
	kit.box(Vector3(0.62, 0.8, 0.12), Vector3(0, 0.5, 0.28), FUR.darkened(0.25), Vector3(-8, 0, 0))
	kit.ball(0.22, Vector3(0, 1.36, 0.03), FUR.darkened(0.2), 0.85)
	kit.box(Vector3(0.18, 0.1, 0.16), Vector3(0, 1.5, -0.18), FUR.darkened(0.1))
	for side: float in [-1.0, 1.0]:
		kit.ball(0.06, Vector3(0.15 * side, 1.64, 0.04), FUR)
	kit.cylinder(0.06, 0.16, 0.26, Vector3(0, 1.1, -0.14), Color("b8763a"), Vector3(180, 0, 0), 5)
	kit.box(Vector3(0.64, 0.12, 0.6), Vector3(0, 0.78, 0), Kit.team(1.1))
	kit.box(Vector3(0.1, 0.4, 0.06), Vector3(0.05, 0.42, -0.32), Kit.team(1.0))
	for hand: float in [-1.0, 1.0]:
		if hand > 0.0:
			_arm(kit, SKIN, 1.15, 2.0)
		kit.cylinder(0.03, 0.03, 0.8, Vector3(0.38 * hand, 0.62, -0.42), DARK_WOOD, Vector3(-14, 0, 0), 4)
		kit.box(Vector3(0.05, 0.3, 0.3), Vector3(0.38 * hand, 1.18, -0.7), STEEL, Vector3(-14, 0, 0))
	return kit


## A braid, a round shield and an axe.
func _shieldmaiden() -> Kit:
	var hair := Color("c99a4e")
	var kit := _person(IRON, LEATHER, Kit.team(0.75), 0.98)
	kit.cylinder(0.27, 0.42, 0.4, Vector3(0, 0.32, 0), Kit.team(0.9))
	kit.box(Vector3(0.6, 0.12, 0.5), Vector3(0, 1.12, 0.03), FUR)
	kit.box(Vector3(0.28, 0.24, 0.2), Vector3(0, 1.3, 0.07), hair)
	kit.box(Vector3(0.1, 0.55, 0.1), Vector3(0.1, 0.82, 0.25), hair, Vector3(-6, 0, 5))
	kit.cylinder(0.04, 0.18, 0.2, Vector3(0, 1.48, 0), STEEL)
	kit.cylinder(0.43, 0.43, 0.07, Vector3(-0.38, 0.92, -0.32), Kit.team(1.2), Vector3(90, 0, 0), 9)
	kit.box(Vector3(0.84, 0.13, 0.04), Vector3(-0.38, 0.86, -0.4), WHITE, Vector3(0, 0, 35))
	kit.cylinder(0.12, 0.12, 0.1, Vector3(-0.38, 0.92, -0.38), STEEL, Vector3(90, 0, 0), 6)
	_arm(kit, Kit.team(0.75), 0.98, 1.5)
	kit.cylinder(0.03, 0.03, 0.95, Vector3(0.33, 0.72, -0.4), DARK_WOOD, Vector3(-14, 0, 0), 4)
	return kit.box(Vector3(0.05, 0.28, 0.3), Vector3(0.33, 1.38, -0.68), STEEL, Vector3(-14, 0, 0))


## Tall and slight, in leaves, with a bow as long as itself.
func _glade_warden() -> Kit:
	var leaf := Color("5f7d4a")
	var kit := _person(leaf, LEATHER, leaf.lightened(0.15), 0.86, Color("dcb898"))
	kit.cone(0.42, 0.42, Vector3(0, 0.32, 0), leaf.darkened(0.15))
	kit.cone(0.23, 0.5, Vector3(0, 1.32, 0.05), Kit.team(0.9), Vector3(-14, 0, 0))
	kit.box(Vector3(0.42, 0.85, 0.06), Vector3(0, 0.38, 0.24), Kit.team(0.8), Vector3(-10, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.cone(0.05, 0.22, Vector3(0.13 * side, 1.38, 0.02), Color("dcb898"), Vector3(0, 0, -65 * side), 3)
	kit.cylinder(0.08, 0.06, 0.55, Vector3(0.12, 0.9, 0.3), WOOD, Vector3(0, 0, -18), 5)
	kit.box(Vector3(0.05, 0.85, 0.06), Vector3(-0.38, 1.02, -0.5), WHITE, Vector3(20, 0, 0))
	kit.box(Vector3(0.05, 0.85, 0.06), Vector3(-0.38, 0.24, -0.22), WHITE, Vector3(-20, 0, 0))
	return _arm(kit, leaf.lightened(0.15), 0.86, 0.5)


func _stag_rider() -> Kit:
	var leaf := Color("5f7d4a")
	var kit := _ridden_stag(Kit.new())
	kit.cylinder(0.2, 0.26, 0.6, Vector3(0, 1.24, 0.08), leaf)
	kit.box(Vector3(0.22, 0.24, 0.22), Vector3(0, 1.83, 0.06), Color("dcb898"))
	kit.cone(0.2, 0.42, Vector3(0, 1.93, 0.1), Kit.team(1.0), Vector3(-14, 0, 0))
	kit.box(Vector3(0.46, 0.75, 0.06), Vector3(0, 1.08, 0.34), Kit.team(0.95), Vector3(-14, 0, 0))
	kit.moving(Kit.Part.ARM, 1.65, 0.0, -0.35)
	kit.box(Vector3(0.13, 0.13, 0.4), Vector3(0.3, 1.42, -0.1), leaf)
	kit.cylinder(0.03, 0.04, 2.1, Vector3(0.32, 1.46, 0.5), WHITE, Vector3(-82, 0, 0), 4)
	return kit.cone(0.08, 0.45, Vector3(0.32, 1.75, -1.58), STEEL, Vector3(-82, 0, 0), 4)


func _ridden_stag(kit: Kit) -> Kit:
	var coat := Color("8a6a48")
	_legs(kit, 0.85, 0.3, 1.0, 0.12, coat.darkened(0.3))
	kit.box(Vector3(0.42, 0.48, 1.3), Vector3(0, 0.78, 0.05), coat)
	kit.box(Vector3(0.48, 0.46, 0.7), Vector3(0, 0.74, 0.08), Kit.team(0.85))
	kit.box(Vector3(0.22, 0.75, 0.28), Vector3(0, 1.08, -0.68), coat.lightened(0.1), Vector3(-22, 0, 0))
	kit.box(Vector3(0.2, 0.22, 0.44), Vector3(0, 1.66, -0.95), coat, Vector3(-14, 0, 0))
	kit.box(Vector3(0.16, 0.2, 0.16), Vector3(0, 1.02, 0.72), WHITE)
	for side: float in [-1.0, 1.0]:
		# Antlers: a beam that leans out, with two points.
		kit.box(Vector3(0.05, 0.7, 0.05), Vector3(0.08 * side, 1.86, -0.82), WHITE, Vector3(12, 0, -32 * side))
		kit.box(Vector3(0.04, 0.34, 0.04), Vector3(0.24 * side, 2.12, -0.8), WHITE, Vector3(-30, 0, 10 * side))
		kit.box(Vector3(0.04, 0.3, 0.04), Vector3(0.36 * side, 2.3, -0.75), WHITE, Vector3(25, 0, 15 * side))
		kit.box(Vector3(0.12, 0.55, 0.18), Vector3(0.28 * side, 0.85, 0.0), LEATHER)
	return kit


func _robed(robe: Color, hood: Color, trim: Color, orb: Color) -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.2, 0.42, 1.15, Vector3.ZERO, robe, Vector3.ZERO, 7)
	kit.box(Vector3(0.2, 1.0, 0.05), Vector3(0, 0.1, -0.33), trim, Vector3(10, 0, 0))
	kit.box(Vector3(0.22, 0.24, 0.2), Vector3(0, 1.2, -0.05), SKIN)
	kit.cone(0.27, 0.55, Vector3(0, 1.2, 0.06), hood, Vector3(-8, 0, 0))
	kit.box(Vector3(0.16, 0.5, 0.18), Vector3(-0.32, 0.62, -0.1), robe, Vector3(22, 0, -10))
	_arm(kit, robe, 1.1, 0.7)
	kit.cylinder(0.04, 0.03, 1.75, Vector3(0.36, 0.05, -0.45), DARK_WOOD, Vector3.ZERO, 4)
	return kit.ball(0.14, Vector3(0.36, 1.78, -0.45), orb, 1.4)


func _stormcaller() -> Kit:
	return _robed(Kit.team(0.6), Kit.team(0.8), GOLD, FROST)


func _mender() -> Kit:
	return _robed(WHITE, WHITE.darkened(0.12), Kit.team(1.0), HEALING)


## In a cloak of raven feathers, with antlers on her hood, and a staff that a skull looks down from.
func _witch() -> Kit:
	var cloak := Color("2f2d36")
	var kit := Kit.new()
	kit.cylinder(0.2, 0.44, 1.15, Vector3.ZERO, Color("5a5148"), Vector3.ZERO, 7)
	kit.box(Vector3(0.2, 1.0, 0.05), Vector3(0, 0.1, -0.34), Kit.team(1.0), Vector3(10, 0, 0))
	for i in 9: # Feathers in two rows, open in front.
		var turn := lerpf(-125.0, 125.0, i / 8.0)
		var out := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(turn))
		kit.box(Vector3(0.2, 0.72, 0.05), out * 0.38 + Vector3.UP * 0.22, cloak.lightened(0.06 * (i % 2)), Vector3(-9, turn, 0))
		kit.box(Vector3(0.2, 0.46, 0.05), out * 0.31 + Vector3.UP * 0.78, cloak.lightened(0.1 - 0.05 * (i % 2)), Vector3(-16, turn, 0))
	kit.box(Vector3(0.56, 0.14, 0.42), Vector3(0, 1.1, 0.03), FUR)
	kit.box(Vector3(0.22, 0.24, 0.2), Vector3(0, 1.2, -0.05), SKIN.lightened(0.2))
	kit.box(Vector3(0.24, 0.05, 0.02), Vector3(0, 1.32, -0.16), Color("2b3a55")) # Painted across the eyes.
	kit.cone(0.26, 0.42, Vector3(0, 1.22, 0.06), cloak, Vector3(-8, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.42, 0.06), Vector3(0.13 * side, 0.86, -0.22), Color("b9b2a6"), Vector3(6, 0, 3 * side)) # Braids.
		kit.cone(0.035, 0.42, Vector3(0.12 * side, 1.44, 0.03), PALE, Vector3(0, 0, -34 * side), 4)
		kit.cone(0.025, 0.2, Vector3(0.24 * side, 1.6, 0.03), PALE, Vector3(0, 0, 12 * side), 4)
	_arm(kit, Color("5a5148"), 1.1, 0.7)
	kit.cylinder(0.04, 0.03, 2.0, Vector3(0.5, 0.05, -0.42), DARK_WOOD, Vector3.ZERO, 4)
	kit.box(Vector3(0.13, 0.12, 0.14), Vector3(0.5, 2.0, -0.42), PALE)
	kit.box(Vector3(0.08, 0.07, 0.12), Vector3(0.5, 1.98, -0.54), PALE)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.03, 0.03, 0.03), Vector3(0.5 + 0.04 * side, 2.06, -0.49), FROST)
	return kit


func _bandit() -> Kit:
	var kit := _person(LEATHER, DARK_WOOD, FUR, 1.05)
	kit.box(Vector3(0.7, 0.2, 0.5), Vector3(0, 1.05, 0), FUR)
	kit.cone(0.25, 0.3, Vector3(0, 1.36, 0.02), DARK_WOOD)
	kit.box(Vector3(0.26, 0.1, 0.26), Vector3(0, 1.26, -0.02), Color("7a2f2a"))
	_arm(kit, FUR, 1.05, 1.7)
	kit.cylinder(0.035, 0.035, 0.85, Vector3(0.35, 0.8, -0.45), WOOD, Vector3.ZERO, 4)
	return kit.box(Vector3(0.06, 0.24, 0.3), Vector3(0.35, 1.4, -0.55), IRON)


func _wight() -> Kit:
	var kit := _person(DARK_STONE, PALE, PALE, 0.88, PALE)
	kit.box(Vector3(0.5, 0.18, 0.4), Vector3(0, 1.05, 0), DARK_IRON)
	kit.box(Vector3(0.16, 0.05, 0.03), Vector3(0, 1.38, -0.14), FROST)
	kit.cylinder(0.12, 0.2, 0.14, Vector3(0, 1.5, 0), DARK_IRON)
	_arm(kit, PALE, 0.88, 1.6)
	return kit.box(Vector3(0.09, 1.05, 0.04), Vector3(0.3, 0.95, -0.45), IRON, Vector3(-15, 0, 0))


func _barrow_king() -> Kit:
	var kit := _wight()
	for i in 6:
		kit.box(Vector3(0.05, 0.2, 0.03), Vector3(0, 1.6, -0.14).rotated(Vector3.UP, TAU * i / 6.0), GOLD, Vector3(0, 60 * i, 0))
	kit.cylinder(0.16, 0.16, 0.07, Vector3(0, 1.56, 0), GOLD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, 0.14, 0.42), Vector3(0.36 * side, 1.18, 0), DARK_IRON, Vector3(0, 0, -14 * side))
		kit.cone(0.05, 0.22, Vector3(0.42 * side, 1.28, 0), PALE)
	kit.box(Vector3(0.7, 1.15, 0.06), Vector3(0, 0.08, 0.27), Color("37424c"), Vector3(-9, 0, 0))
	kit.box(Vector3(0.12, 0.5, 0.04), Vector3(0, 0.7, -0.24), GOLD.darkened(0.3))
	return kit.box(Vector3(0.13, 0.75, 0.05), Vector3(0.3, 1.5, -0.66), FROST.darkened(0.25), Vector3(-15, 0, 0))


func _ancient_vampire() -> Kit:
	var kit := _vampire()
	var wing := Color("2c1218")
	for side: float in [-1.0, 1.0]:
		# Folded wings, narrower towards the ground.
		kit.box(Vector3(0.34, 0.62, 0.05), Vector3(0.36 * side, 0.92, 0.25), wing, Vector3(0, 20 * side, -7 * side))
		kit.box(Vector3(0.26, 0.6, 0.05), Vector3(0.37 * side, 0.4, 0.28), wing.darkened(0.15), Vector3(0, 20 * side, 5 * side))
		kit.cone(0.045, 0.34, Vector3(0.5 * side, 1.46, 0.22), HOLLOW, Vector3(0, 0, -12 * side))
		kit.cone(0.04, 0.2, Vector3(0.1 * side, 1.56, 0), PALE)
	return kit.box(Vector3(0.1, 0.1, 0.03), Vector3(0, 1.12, -0.31), EMBER, Vector3(0, 0, 45))


func _troll() -> Kit:
	var hide := Color("6f7f6a")
	var dark := Color("4f5c4d")
	var kit := Kit.new()
	kit.moving(Kit.Part.LEG_A, 1.1, 0.0, 0.5).box(Vector3(0.5, 1.1, 0.55), Vector3(-0.42, 0, 0.1), dark)
	kit.moving(Kit.Part.LEG_B, 1.1, 0.0, 0.5).box(Vector3(0.5, 1.1, 0.55), Vector3(0.42, 0, 0.1), dark)
	kit.still().cylinder(0.8, 0.65, 1.3, Vector3(0, 0.95, 0.1), hide, Vector3(-16, 0, 0), 7)
	kit.box(Vector3(1.0, 0.3, 0.5), Vector3(0, 1.95, 0.05), FUR)
	kit.box(Vector3(0.5, 0.5, 0.5), Vector3(0, 2.1, -0.45), hide)
	for side: float in [-1.0, 1.0]:
		kit.cone(0.07, 0.26, Vector3(0.15 * side, 2.15, -0.74), WHITE, Vector3.ZERO, 4)
		kit.box(Vector3(0.08, 0.06, 0.04), Vector3(0.13 * side, 2.42, -0.71), EMBER)
	kit.box(Vector3(0.36, 1.3, 0.4), Vector3(-0.95, 0.75, -0.2), hide, Vector3(10, 0, -6))
	kit.moving(Kit.Part.ARM, 2.0, 0.0, 1.5).box(Vector3(0.36, 1.2, 0.4), Vector3(0.95, 0.85, -0.2), hide, Vector3(12, 0, 6))
	return kit.cylinder(0.3, 0.12, 1.7, Vector3(0.98, 0.9, -0.5), DARK_WOOD, Vector3(-35, 0, 0))


# Dwarves are wide and short, with a beard down to the belt.
func _dwarf(tunic: Color, legs: Color, arms: Color, bulk: float, beard: Color) -> Kit:
	var kit := Kit.new()
	kit.moving(Kit.Part.LEG_A, 0.42).box(Vector3(0.22, 0.42, 0.26), Vector3(-0.17 * bulk, 0, 0), legs)
	kit.moving(Kit.Part.LEG_B, 0.42).box(Vector3(0.22, 0.42, 0.26), Vector3(0.17 * bulk, 0, 0), legs)
	kit.still().cylinder(0.32 * bulk, 0.36 * bulk, 0.62, Vector3(0, 0.36, 0), tunic, Vector3.ZERO, 7)
	kit.box(Vector3(0.18, 0.48, 0.2), Vector3(-0.42 * bulk, 0.46, -0.05), arms, Vector3(18, 0, -8))
	kit.box(Vector3(0.28, 0.27, 0.27), Vector3(0, 0.98, -0.02), SKIN)
	kit.cylinder(0.17, 0.05, 0.55, Vector3(0, 0.5, -0.26), beard, Vector3(-10, 0, 0), 5)
	return kit.box(Vector3(0.1, 0.09, 0.1), Vector3(0, 1.06, -0.18), SKIN.darkened(0.1))


func _dwarf_arm(kit: Kit, color: Color, bulk: float, swing: float) -> Kit:
	kit.moving(Kit.Part.ARM, 0.92, 0.0, swing)
	return kit.box(Vector3(0.19, 0.19, 0.48), Vector3(0.42 * bulk, 0.7, -0.18), color, Vector3(-12, 0, 0))


func _hammerguard() -> Kit:
	var kit := _dwarf(IRON, DARK_IRON, STEEL, 1.1, BEARD)
	kit.cylinder(0.41, 0.44, 0.1, Vector3(0, 0.44, 0), LEATHER, Vector3.ZERO, 7)
	kit.box(Vector3(0.16, 0.12, 0.05), Vector3(0, 0.44, -0.43), GOLD)
	kit.cylinder(0.12, 0.22, 0.22, Vector3(0, 1.17, 0.01), STEEL)
	kit.box(Vector3(0.05, 0.2, 0.4), Vector3(0, 1.28, 0.02), Kit.team(1.2))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, 0.16, 0.36), Vector3(0.38 * side, 0.92, 0), Kit.team(1.0), Vector3(0, 0, -14 * side))
	kit.box(Vector3(0.6, 0.7, 0.1), Vector3(-0.42, 0.3, -0.36), Kit.team(0.95))
	kit.box(Vector3(0.66, 0.09, 0.12), Vector3(-0.42, 0.6, -0.36), GOLD)
	_dwarf_arm(kit, STEEL, 1.1, 1.7)
	kit.cylinder(0.04, 0.04, 1.05, Vector3(0.48, 0.55, -0.42), DARK_WOOD, Vector3(-8, 0, 0), 4)
	return kit.box(Vector3(0.24, 0.26, 0.5), Vector3(0.48, 1.45, -0.56), STEEL, Vector3(-8, 0, 0))


## Loose rocks that keep together.
func _stone_guardian() -> Kit:
	var kit := Kit.new()
	kit.moving(Kit.Part.LEG_A, 0.8, 0.0, 0.5).box(Vector3(0.44, 0.8, 0.5), Vector3(-0.36, 0, 0.05), DARK_STONE)
	kit.moving(Kit.Part.LEG_B, 0.8, 0.0, 0.5).box(Vector3(0.44, 0.8, 0.5), Vector3(0.36, 0, 0.05), DARK_STONE)
	kit.still().box(Vector3(1.2, 0.95, 0.8), Vector3(0, 0.82, 0), STONE, Vector3(-8, 0, 3))
	kit.box(Vector3(0.95, 0.35, 0.65), Vector3(0.05, 1.7, 0.02), MOSSY_STONE, Vector3(0, 8, -4))
	kit.box(Vector3(0.42, 0.38, 0.4), Vector3(0, 1.85, -0.28), PALE_STONE, Vector3(0, 10, 0))
	kit.box(Vector3(0.24, 0.07, 0.05), Vector3(0, 2.02, -0.5), EMBER, Vector3(0, 10, 0))
	kit.box(Vector3(0.14, 0.44, 0.05), Vector3(0, 1.08, -0.5), EMBER, Vector3(-8, 0, 25))
	kit.box(Vector3(0.42, 0.6, 0.46), Vector3(-0.85, 1.05, -0.05), DARK_STONE, Vector3(0, 0, -8))
	kit.box(Vector3(0.5, 0.7, 0.55), Vector3(-0.95, 0.35, -0.15), STONE)
	kit.moving(Kit.Part.ARM, 1.6, 0.0, 1.5).box(Vector3(0.42, 0.6, 0.46), Vector3(0.85, 1.05, -0.05), DARK_STONE, Vector3(0, 0, 8))
	return kit.box(Vector3(0.55, 0.75, 0.6), Vector3(0.95, 0.35, -0.2), STONE)


func _tusks(kit: Kit, at: Vector3, apart: float, size: float) -> void:
	for side: float in [-1.0, 1.0]:
		kit.cone(0.04 * size, 0.16 * size, at + Vector3(apart * side, 0, 0), WHITE, Vector3.ZERO, 4)


func _ravager() -> Kit:
	var kit := _person(LEATHER, DARK_WOOD, ORC, 1.3, ORC)
	kit.box(Vector3(0.26, 0.1, 0.12), Vector3(0, 1.27, -0.16), ORC.lightened(0.1))
	_tusks(kit, Vector3(0, 1.34, -0.2), 0.09, 1.0)
	kit.box(Vector3(0.1, 0.26, 0.34), Vector3(0, 1.48, 0.06), HOLLOW)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.04, 0.02), Vector3(0.06 * side, 1.41, -0.135), EMBER)
	kit.box(Vector3(0.44, 0.3, 0.46), Vector3(-0.42, 1.0, 0), IRON, Vector3(0, 0, 14))
	kit.cone(0.07, 0.26, Vector3(-0.52, 1.25, 0), WHITE, Vector3(0, 0, 25), 4)
	kit.box(Vector3(0.72, 0.13, 0.66), Vector3(0, 0.78, 0), Kit.team(1.05), Vector3(0, 0, -28))
	kit.box(Vector3(0.4, 0.5, 0.05), Vector3(0, 0.22, -0.36), Kit.team(0.9))
	kit.box(Vector3(0.18, 0.12, 0.3), Vector3(-0.46, 0.66, -0.3), ORC)
	_arm(kit, ORC, 1.35, 1.9)
	kit.cylinder(0.04, 0.05, 1.5, Vector3(0.45, 0.6, -0.45), DARK_WOOD, Vector3(-12, 0, 0), 4)
	kit.box(Vector3(0.06, 0.5, 0.42), Vector3(0.45, 1.5, -0.86), STEEL, Vector3(-12, 0, 0))
	return kit.cone(0.1, 0.3, Vector3(0.45, 1.8, -0.5), IRON, Vector3(78, 0, 0), 4)


## A troll that somebody put into armour.
func _war_troll() -> Kit:
	var hide := Color("7d8456")
	var kit := Kit.new()
	kit.moving(Kit.Part.LEG_A, 1.1, 0.0, 0.5).box(Vector3(0.52, 1.1, 0.56), Vector3(-0.42, 0, 0.1), hide.darkened(0.3))
	kit.moving(Kit.Part.LEG_B, 1.1, 0.0, 0.5).box(Vector3(0.52, 1.1, 0.56), Vector3(0.42, 0, 0.1), hide.darkened(0.3))
	kit.still().cylinder(0.85, 0.66, 1.3, Vector3(0, 0.95, 0.1), hide, Vector3(-16, 0, 0), 7)
	kit.box(Vector3(1.2, 0.8, 0.14), Vector3(0, 1.15, -0.75), IRON, Vector3(-16, 0, 0))
	kit.box(Vector3(0.7, 0.9, 0.08), Vector3(0, 0.35, -0.62), Kit.team(1.05))
	kit.box(Vector3(0.52, 0.5, 0.52), Vector3(0, 2.1, -0.5), hide)
	kit.box(Vector3(0.6, 0.2, 0.6), Vector3(0, 2.46, -0.48), IRON)
	kit.cone(0.1, 0.4, Vector3(0, 2.62, -0.48), IRON, Vector3.ZERO, 4)
	_tusks(kit, Vector3(0, 2.14, -0.78), 0.17, 2.0)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.08, 0.06, 0.04), Vector3(0.13 * side, 2.38, -0.77), EMBER)
		kit.box(Vector3(0.62, 0.36, 0.7), Vector3(0.85 * side, 1.9, 0.05), Kit.team(0.85), Vector3(0, 0, -16 * side))
		kit.cone(0.12, 0.42, Vector3(0.95 * side, 2.2, 0.05), WHITE, Vector3(0, 0, -25 * side), 4)
	kit.box(Vector3(0.38, 1.3, 0.42), Vector3(-1.0, 0.7, -0.2), hide, Vector3(10, 0, -6))
	kit.moving(Kit.Part.ARM, 2.0, 0.0, 1.5).box(Vector3(0.38, 1.2, 0.42), Vector3(1.0, 0.8, -0.2), hide, Vector3(12, 0, 6))
	kit.cylinder(0.34, 0.14, 1.9, Vector3(1.03, 0.85, -0.5), DARK_WOOD, Vector3(-35, 0, 0))
	return kit.cylinder(0.37, 0.33, 0.24, Vector3(1.03, 2.1, -1.38), IRON, Vector3(-35, 0, 0))


## Big ears on a big head, and not much below.
func _goblin(tunic: Color, bulk := 1.0) -> Kit:
	var kit := Kit.new()
	kit.moving(Kit.Part.LEG_A, 0.4).box(Vector3(0.14, 0.4, 0.17), Vector3(-0.11, 0, 0), GOBLIN.darkened(0.2))
	kit.moving(Kit.Part.LEG_B, 0.4).box(Vector3(0.14, 0.4, 0.17), Vector3(0.11, 0, 0), GOBLIN.darkened(0.2))
	kit.still().cylinder(0.2 * bulk, 0.27 * bulk, 0.52, Vector3(0, 0.34, 0), tunic)
	kit.box(Vector3(0.11, 0.42, 0.13), Vector3(-0.28 * bulk, 0.44, -0.05), GOBLIN, Vector3(22, 0, -10))
	_goblin_head(kit, Vector3(0, 0.88, -0.05))
	return kit


func _goblin_head(kit: Kit, at: Vector3) -> void:
	kit.box(Vector3(0.32, 0.27, 0.28), at, GOBLIN)
	kit.cone(0.05, 0.22, at + Vector3(0, 0.12, -0.13), GOBLIN.lightened(0.1), Vector3(-100, 0, 0), 4)
	for side: float in [-1.0, 1.0]:
		kit.cone(0.09, 0.36, at + Vector3(0.14 * side, 0.15, 0.02), GOBLIN.darkened(0.08), Vector3(0, 0, -72 * side), 4)
		kit.box(Vector3(0.07, 0.05, 0.02), at + Vector3(0.08 * side, 0.15, -0.145), EMBER)


func _goblin_arm(kit: Kit, swing: float) -> Kit:
	kit.moving(Kit.Part.ARM, 0.8, 0.0, swing)
	return kit.box(Vector3(0.12, 0.12, 0.42), Vector3(0.28, 0.62, -0.16), GOBLIN, Vector3(-12, 0, 0))


func _runt() -> Kit:
	var kit := _goblin(LEATHER)
	kit.box(Vector3(0.44, 0.12, 0.42), Vector3(0, 0.5, 0), Kit.team(1.1))
	kit.box(Vector3(0.36, 0.1, 0.32), Vector3(0, 1.13, -0.03), DARK_WOOD, Vector3(0, 0, 6))
	kit.cylinder(0.27, 0.27, 0.07, Vector3(-0.32, 0.56, -0.32), Kit.team(0.9), Vector3(80, 0, 0), 7)
	kit.box(Vector3(0.1, 0.1, 0.06), Vector3(-0.32, 0.5, -0.4), IRON)
	_goblin_arm(kit, -0.35)
	kit.cylinder(0.025, 0.03, 1.5, Vector3(0.3, 0.62, 0.3), WOOD, Vector3(-80, 0, 0), 4)
	return kit.cone(0.08, 0.28, Vector3(0.3, 0.88, -1.16), IRON, Vector3(-80, 0, 0), 4)


## A keg on his back, another in his hands, and both of them lit.
func _sapper() -> Kit:
	var kit := _goblin(FUR, 1.15)
	kit.cylinder(0.2, 0.22, 0.2, Vector3(0, 1.12, -0.03), IRON)
	kit.box(Vector3(0.1, 0.09, 0.04), Vector3(0.0, 1.18, -0.23), GOLD)
	kit.cylinder(0.24, 0.24, 0.55, Vector3(0, 0.42, 0.38), LIGHT_WOOD, Vector3.ZERO, 8)
	for y: float in [0.5, 0.8]:
		kit.cylinder(0.26, 0.26, 0.05, Vector3(0, y, 0.38), Kit.team(1.0), Vector3.ZERO, 8)
	kit.box(Vector3(0.05, 0.14, 0.05), Vector3(0, 0.96, 0.38), EMBER)
	kit.box(Vector3(0.5, 0.12, 0.46), Vector3(0, 0.46, 0), Kit.team(0.9))
	_goblin_arm(kit, -1.4)
	kit.cylinder(0.19, 0.19, 0.4, Vector3(0.06, 0.62, -0.44), LIGHT_WOOD, Vector3.ZERO, 8)
	kit.cylinder(0.2, 0.2, 0.05, Vector3(0.06, 0.8, -0.44), IRON, Vector3.ZERO, 8)
	return kit.box(Vector3(0.05, 0.16, 0.05), Vector3(0.06, 1.0, -0.44), EMBER)


func _wolf_rider() -> Kit:
	var kit := _ridden_wolf(Kit.new())
	kit.cylinder(0.19, 0.23, 0.46, Vector3(0, 1.0, 0.08), LEATHER)
	_goblin_head(kit, Vector3(0, 1.48, 0.03))
	kit.cone(0.2, 0.26, Vector3(0, 1.72, 0.05), Kit.team(1.1), Vector3(-10, 0, 0))
	kit.moving(Kit.Part.ARM, 1.4, 0.0, 1.4)
	kit.box(Vector3(0.11, 0.11, 0.36), Vector3(0.27, 1.22, -0.1), GOBLIN)
	return kit.box(Vector3(0.05, 0.62, 0.14), Vector3(0.28, 1.24, -0.34), STEEL, Vector3(-30, 0, 0))


func _ridden_wolf(kit: Kit) -> Kit:
	var coat := Color("57524d")
	_legs(kit, 0.6, 0.34, 1.0, 0.14, coat.darkened(0.25))
	kit.box(Vector3(0.44, 0.44, 1.3), Vector3(0, 0.54, 0.02), coat)
	kit.box(Vector3(0.54, 0.5, 0.52), Vector3(0, 0.56, -0.4), coat.lightened(0.1))
	kit.box(Vector3(0.36, 0.33, 0.38), Vector3(0, 0.88, -0.8), coat)
	kit.box(Vector3(0.18, 0.17, 0.3), Vector3(0, 0.88, -1.08), coat.lightened(0.18))
	kit.box(Vector3(0.14, 0.14, 0.6), Vector3(0, 0.7, 0.88), coat.darkened(0.15), Vector3(25, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.cone(0.09, 0.24, Vector3(0.12 * side, 1.18, -0.72), coat.darkened(0.3), Vector3.ZERO, 4)
		kit.box(Vector3(0.06, 0.05, 0.02), Vector3(0.1 * side, 1.08, -1.0), EMBER)
		kit.box(Vector3(0.12, 0.4, 0.16), Vector3(0.26 * side, 0.68, 0.06), GOBLIN.darkened(0.2))
	return kit.box(Vector3(0.52, 0.1, 0.56), Vector3(0, 0.96, 0.08), Kit.team(0.95))


func _horns(kit: Kit, at: Vector3, apart: float, size: float) -> void:
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.09, 0.26, 0.09) * size, at + Vector3(apart * side, 0, 0), HOLLOW, Vector3(0, 0, -48 * side))
		kit.cone(0.05 * size, 0.3 * size, at + Vector3((apart + 0.2 * size) * side, 0.14 * size, 0), WHITE, Vector3(-12, 0, -8 * side), 4)


# Animals -----------------------------------------------------------------------------------------

## A wolf of light and frost.
func _spirit_wolf() -> Kit:
	return _wolf_in(Color("9fd8d8"), FROST)


func _legs(kit: Kit, height: float, width: float, length: float, thickness: float, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var part := Kit.Part.LEG_A if side * end > 0.0 else Kit.Part.LEG_B
			kit.moving(part, height, end * length / 2.0, 0.6)
			kit.box(Vector3(thickness, height, thickness), Vector3(side * width / 2.0, 0, -end * length / 2.0), color)
	kit.still()


func _wolf() -> Kit:
	return _wolf_in(Color("6c7076"))


func _wolf_in(coat: Color, eyes := HOLLOW) -> Kit:
	var kit := Kit.new()
	_legs(kit, 0.45, 0.26, 0.8, 0.11, coat.darkened(0.25))
	kit.box(Vector3(0.36, 0.36, 1.05), Vector3(0, 0.4, 0.02), coat)
	kit.box(Vector3(0.44, 0.42, 0.42), Vector3(0, 0.42, -0.32), coat.lightened(0.12))
	kit.box(Vector3(0.28, 0.27, 0.3), Vector3(0, 0.68, -0.64), coat)
	kit.box(Vector3(0.14, 0.13, 0.24), Vector3(0, 0.68, -0.86), coat.lightened(0.2))
	for side: float in [-1.0, 1.0]:
		kit.cone(0.07, 0.18, Vector3(0.09 * side, 0.92, -0.58), coat.darkened(0.3), Vector3.ZERO, 4)
		kit.box(Vector3(0.05, 0.04, 0.02), Vector3(0.08 * side, 0.73, -0.8), eyes)
	return kit.box(Vector3(0.12, 0.12, 0.5), Vector3(0, 0.55, 0.72), coat.darkened(0.15), Vector3(25, 0, 0))


func _deer() -> Kit:
	var kit := Kit.new()
	var coat := Color("94704a")
	_legs(kit, 0.72, 0.22, 0.85, 0.08, coat.darkened(0.25))
	kit.box(Vector3(0.34, 0.4, 1.05), Vector3(0, 0.86, 0.02), coat)
	kit.box(Vector3(0.36, 0.14, 0.9), Vector3(0, 0.68, 0.04), coat.lightened(0.35))
	kit.box(Vector3(0.17, 0.6, 0.21), Vector3(0, 1.2, -0.56), coat, Vector3(-24, 0, 0))
	kit.box(Vector3(0.17, 0.19, 0.38), Vector3(0, 1.5, -0.78), coat, Vector3(-12, 0, 0))
	kit.box(Vector3(0.1, 0.09, 0.06), Vector3(0, 1.45, -0.97), Color("2b2320"))
	kit.box(Vector3(0.12, 0.18, 0.1), Vector3(0, 1.0, 0.58), Color("e8e0d0"))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.16, 0.08, 0.04), Vector3(0.15 * side, 1.6, -0.64), coat.darkened(0.15), Vector3(0, 0, 20 * side))
		kit.box(Vector3(0.035, 0.46, 0.035), Vector3(0.13 * side, 1.8, -0.68), WHITE, Vector3(12, 0, -28 * side))
		kit.box(Vector3(0.03, 0.24, 0.03), Vector3(0.24 * side, 1.98, -0.72), WHITE, Vector3(-30, 0, 8 * side))
	return kit


func _boar() -> Kit:
	var kit := Kit.new()
	var hide := Color("4d3f35")
	_legs(kit, 0.36, 0.24, 0.7, 0.11, hide.darkened(0.3))
	kit.box(Vector3(0.46, 0.5, 0.95), Vector3(0, 0.55, 0.06), hide)
	kit.box(Vector3(0.12, 0.14, 0.85), Vector3(0, 0.84, 0.0), hide.darkened(0.35))
	kit.box(Vector3(0.38, 0.42, 0.42), Vector3(0, 0.55, -0.55), hide.lightened(0.06))
	kit.box(Vector3(0.2, 0.2, 0.26), Vector3(0, 0.46, -0.84), hide.lightened(0.18))
	for side: float in [-1.0, 1.0]:
		kit.cone(0.035, 0.17, Vector3(0.12 * side, 0.5, -0.88), WHITE, Vector3(-20, 0, 0), 4)
		kit.box(Vector3(0.09, 0.13, 0.04), Vector3(0.15 * side, 0.82, -0.5), hide.darkened(0.2), Vector3(0, 0, -18 * side))
		kit.box(Vector3(0.03, 0.04, 0.03), Vector3(0.19 * side, 0.62, -0.74), HOLLOW)
	return kit


## On its hind legs.
func _werewolf() -> Kit:
	var coat := Color("4a4038")
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		kit.moving(Kit.Part.LEG_A if side < 0.0 else Kit.Part.LEG_B, 0.85, 0.0, 0.8)
		kit.box(Vector3(0.24, 0.55, 0.3), Vector3(0.22 * side, 0.4, 0.05), coat, Vector3(18, 0, 0))
		kit.box(Vector3(0.16, 0.45, 0.18), Vector3(0.22 * side, 0.0, 0.12), coat.darkened(0.2), Vector3(-14, 0, 0))
	kit.still().cylinder(0.46, 0.27, 0.95, Vector3(0, 0.8, 0.05), coat, Vector3(-20, 0, 0), 7)
	kit.box(Vector3(0.8, 0.3, 0.42), Vector3(0, 1.45, -0.22), coat.lightened(0.1), Vector3(-15, 0, 0))
	kit.box(Vector3(0.32, 0.3, 0.32), Vector3(0, 1.68, -0.48), coat)
	kit.box(Vector3(0.17, 0.15, 0.28), Vector3(0, 1.68, -0.74), coat.lightened(0.15))
	for side: float in [-1.0, 1.0]:
		kit.cone(0.08, 0.26, Vector3(0.12 * side, 1.94, -0.42), coat.darkened(0.2), Vector3.ZERO, 4)
		kit.box(Vector3(0.07, 0.05, 0.03), Vector3(0.09 * side, 1.86, -0.65), EMBER)
	kit.box(Vector3(0.18, 0.85, 0.2), Vector3(-0.5, 0.65, -0.35), coat, Vector3(14, 0, -8))
	kit.box(Vector3(0.12, 0.12, 0.55), Vector3(0, 0.75, 0.5), coat.darkened(0.1), Vector3(35, 0, 0))
	kit.moving(Kit.Part.ARM, 1.5, 0.0, 1.8).box(Vector3(0.18, 0.85, 0.2), Vector3(0.5, 0.65, -0.35), coat, Vector3(14, 0, 8))
	return kit.box(Vector3(0.2, 0.14, 0.1), Vector3(0.52, 0.55, -0.42), WHITE)


func _vampire() -> Kit:
	var cape := Color("24161d")
	var lining := Color("7d1d28")
	var kit := _person(cape, HOLLOW, cape, 0.95, PALE.lightened(0.25))
	kit.box(Vector3(0.62, 1.2, 0.06), Vector3(0, 0.12, 0.3), cape, Vector3(-8, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.26, 0.42, 0.05), Vector3(0.24 * side, 1.15, 0.16), lining, Vector3(0, 24 * side, -10 * side))
		kit.box(Vector3(0.05, 0.04, 0.02), Vector3(0.06 * side, 1.4, -0.135), EMBER)
	kit.box(Vector3(0.26, 0.09, 0.26), Vector3(0, 1.49, 0.02), HOLLOW)
	kit.box(Vector3(0.16, 0.34, 0.04), Vector3(0, 0.8, -0.28), lining)
	_arm(kit, cape, 0.95, 1.6)
	return kit.box(Vector3(0.05, 0.95, 0.03), Vector3(0.32, 0.95, -0.48), STEEL, Vector3(-20, 0, 0))


func _rider() -> Kit:
	var kit := _ridden_horse(Kit.new())
	kit.cylinder(0.24, 0.28, 0.6, Vector3(0, 1.18, 0.05), IRON)
	kit.box(Vector3(0.24, 0.26, 0.24), Vector3(0, 1.78, 0.03), SKIN)
	kit.cylinder(0.04, 0.19, 0.27, Vector3(0, 1.93, 0.03), STEEL)
	kit.box(Vector3(0.5, 0.7, 0.07), Vector3(0, 1.05, 0.33), Kit.team(1.0), Vector3(-12, 0, 0))
	kit.moving(Kit.Part.ARM, 1.6, 0.0, -0.35)
	kit.box(Vector3(0.15, 0.15, 0.4), Vector3(0.34, 1.35, -0.12), IRON)
	kit.cylinder(0.035, 0.05, 2.3, Vector3(0.36, 1.4, 0.55), WOOD, Vector3(-82, 0, 0), 4)
	return kit.cone(0.09, 0.34, Vector3(0.36, 1.72, -1.72), STEEL, Vector3(-82, 0, 0), 4)


## Without the horse, and with the lance upright.
func _rider_on_foot() -> Kit:
	var kit := _person(IRON, LEATHER, IRON)
	kit.cylinder(0.04, 0.19, 0.27, Vector3(0, 1.42, 0), STEEL)
	kit.box(Vector3(0.5, 0.75, 0.07), Vector3(0, 0.55, 0.3), Kit.team(1.0), Vector3(-12, 0, 0))
	_arm(kit, IRON, 1.0, -0.5)
	kit.cylinder(0.035, 0.05, 2.1, Vector3(0.33, 0.2, -0.45), WOOD, Vector3.ZERO, 4)
	return kit.cone(0.09, 0.34, Vector3(0.33, 2.3, -0.45), STEEL, Vector3.ZERO, 4)


## In plate, with a plume, a shield and a long lance.
func _knight() -> Kit:
	var kit := _ridden_charger(Kit.new())
	kit.cylinder(0.27, 0.3, 0.6, Vector3(0, 1.18, 0.05), STEEL)
	kit.box(Vector3(0.3, 0.42, 0.06), Vector3(0, 1.25, -0.25), Kit.team(1.05))
	kit.box(Vector3(0.09, 0.3, 0.02), Vector3(0, 1.32, -0.29), GOLD)
	_great_helm(kit, 1.76)
	for side: float in [-1.0, 1.0]:
		kit.ball(0.15, Vector3(0.3 * side, 1.62, 0.04), STEEL.lightened(0.1), 0.8)
		kit.box(Vector3(0.17, 0.62, 0.24), Vector3(0.36 * side, 0.72, -0.08), STEEL, Vector3(-14, 0, 0))
	kit.box(Vector3(0.52, 0.82, 0.06), Vector3(0, 0.98, 0.36), Kit.team(0.95), Vector3(-14, 0, 0))
	kit.box(Vector3(0.07, 0.56, 0.42), Vector3(-0.46, 1.12, -0.06), Kit.team(1.15))
	kit.box(Vector3(0.03, 0.4, 0.09), Vector3(-0.5, 1.2, -0.06), GOLD)
	kit.moving(Kit.Part.ARM, 1.6, 0.0, -0.35)
	kit.box(Vector3(0.17, 0.17, 0.42), Vector3(0.36, 1.35, -0.12), STEEL)
	kit.cylinder(0.04, 0.065, 2.7, Vector3(0.38, 1.38, 0.7), Kit.team(1.1), Vector3(-82, 0, 0), 5)
	kit.cylinder(0.16, 0.05, 0.14, Vector3(0.38, 1.46, 0.1), STEEL, Vector3(-82, 0, 0), 7)
	return kit.cone(0.09, 0.38, Vector3(0.38, 1.76, -1.98), STEEL.lightened(0.15), Vector3(-82, 0, 0), 4)


func _great_helm(kit: Kit, up: float) -> void:
	kit.cylinder(0.17, 0.18, 0.3, Vector3(0, up, 0.02), STEEL, Vector3.ZERO, 7)
	kit.cylinder(0.06, 0.17, 0.1, Vector3(0, up + 0.3, 0.02), STEEL.lightened(0.1), Vector3.ZERO, 7)
	kit.box(Vector3(0.24, 0.035, 0.03), Vector3(0, up + 0.17, -0.16), HOLLOW)
	kit.box(Vector3(0.04, 0.26, 0.03), Vector3(0, up + 0.02, -0.165), GOLD)
	kit.box(Vector3(0.07, 0.24, 0.2), Vector3(0, up + 0.36, 0.08), Kit.team(1.2), Vector3(18, 0, 0))
	kit.box(Vector3(0.06, 0.34, 0.1), Vector3(0, up + 0.1, 0.27), Kit.team(1.05), Vector3(-22, 0, 0))


func _knight_on_foot() -> Kit:
	var kit := _person(STEEL, IRON, STEEL, 1.06)
	kit.box(Vector3(0.36, 0.72, 0.06), Vector3(0, 0.45, -0.24), Kit.team(1.05))
	kit.box(Vector3(0.09, 0.3, 0.02), Vector3(0, 0.82, -0.28), GOLD)
	_great_helm(kit, 1.22)
	for side: float in [-1.0, 1.0]:
		kit.ball(0.15, Vector3(0.32 * side, 1.1, 0), STEEL.lightened(0.1), 0.8)
	kit.box(Vector3(0.52, 0.85, 0.06), Vector3(0, 0.4, 0.3), Kit.team(0.95), Vector3(-12, 0, 0))
	kit.box(Vector3(0.4, 0.55, 0.07), Vector3(-0.38, 0.6, -0.32), Kit.team(1.15))
	kit.box(Vector3(0.09, 0.4, 0.02), Vector3(-0.38, 0.67, -0.37), GOLD)
	_arm(kit, STEEL, 1.06, -0.5)
	kit.cylinder(0.04, 0.055, 2.3, Vector3(0.35, 0.1, -0.45), Kit.team(1.1), Vector3.ZERO, 5)
	return kit.cone(0.09, 0.36, Vector3(0.35, 2.4, -0.45), STEEL.lightened(0.15), Vector3.ZERO, 4)


## A horse in a cloth down to its knees, with steel on its head, neck and chest.
func _ridden_charger(kit: Kit) -> Kit:
	_ridden_horse(kit)
	kit.box(Vector3(0.62, 0.62, 0.62), Vector3(0, 0.42, 0.5), Kit.team(1.0))
	kit.box(Vector3(0.62, 0.62, 0.5), Vector3(0, 0.42, -0.5), Kit.team(1.0))
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(0.635, 0.045, 0.635 if end > 0.0 else 0.515), Vector3(0, 0.43, 0.5 * end), GOLD)
	kit.box(Vector3(0.5, 0.42, 0.08), Vector3(0, 0.74, -0.78), STEEL, Vector3(8, 0, 0))
	for i in 3:
		kit.box(Vector3(0.32 - 0.02 * i, 0.2, 0.4 - 0.03 * i), Vector3(0, 1.1 + 0.18 * i, -0.74 - 0.09 * i), STEEL.lightened(0.04 * i), Vector3(-28, 0, 0))
	kit.box(Vector3(0.27, 0.08, 0.44), Vector3(0, 1.72, -1.1), STEEL, Vector3(-18, 0, 0))
	kit.cone(0.05, 0.24, Vector3(0, 1.76, -1.12), GOLD, Vector3(-30, 0, 0), 5)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.03, 0.16, 0.3), Vector3(0.14 * side, 1.56, -1.04), STEEL, Vector3(-18, 0, 0))
	return kit


func _stag_rider_on_foot() -> Kit:
	var leaf := Color("5f7d4a")
	var kit := _person(leaf, LEATHER, leaf, 0.9, Color("dcb898"))
	kit.cone(0.2, 0.42, Vector3(0, 1.4, 0.03), Kit.team(1.0), Vector3(-14, 0, 0))
	kit.box(Vector3(0.44, 0.75, 0.06), Vector3(0, 0.55, 0.28), Kit.team(0.95), Vector3(-14, 0, 0))
	_arm(kit, leaf, 0.9, -0.5)
	kit.cylinder(0.03, 0.04, 2.0, Vector3(0.3, 0.2, -0.45), WHITE, Vector3.ZERO, 4)
	return kit.cone(0.08, 0.45, Vector3(0.3, 2.2, -0.45), STEEL, Vector3.ZERO, 4)


func _wolf_rider_on_foot() -> Kit:
	var kit := _goblin(LEATHER)
	kit.box(Vector3(0.44, 0.12, 0.42), Vector3(0, 0.5, 0), Kit.team(1.1))
	_goblin_arm(kit, 1.4)
	return kit.box(Vector3(0.05, 0.62, 0.14), Vector3(0.3, 0.62, -0.42), STEEL, Vector3(-30, 0, 0))


func _ridden_horse(kit: Kit) -> Kit:
	var coat := Color("5e4231")
	_legs(kit, 0.75, 0.34, 1.05, 0.16, coat.darkened(0.3))
	kit.box(Vector3(0.5, 0.52, 1.4), Vector3(0, 0.68, 0.05), coat)
	kit.box(Vector3(0.56, 0.5, 0.75), Vector3(0, 0.62, 0.08), Kit.team(0.8))
	kit.box(Vector3(0.26, 0.7, 0.34), Vector3(0, 1.0, -0.72), coat, Vector3(-28, 0, 0))
	kit.box(Vector3(0.24, 0.26, 0.5), Vector3(0, 1.5, -1.05), coat, Vector3(-18, 0, 0))
	kit.box(Vector3(0.07, 0.65, 0.2), Vector3(0, 1.15, -0.55), HOLLOW, Vector3(-28, 0, 0))
	kit.box(Vector3(0.12, 0.6, 0.14), Vector3(0, 0.55, 0.82), HOLLOW, Vector3(-14, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.14, 0.55, 0.2), Vector3(0.32 * side, 0.75, 0.0), LEATHER)
		# Ears, and a bridle with reins that lead back to the saddle.
		kit.cone(0.045, 0.14, Vector3(0.08 * side, 1.74, -0.9), coat.darkened(0.2), Vector3.ZERO, 4)
		kit.box(Vector3(0.02, 0.05, 0.36), Vector3(0.125 * side, 1.6, -1.08), LEATHER, Vector3(-18, 0, 0))
		kit.box(Vector3(0.02, 0.025, 0.85), Vector3(0.13 * side, 1.36, -0.58), LEATHER, Vector3(24, 0, 0))
	return kit.box(Vector3(0.36, 0.09, 0.5), Vector3(0, 1.19, 0.08), LEATHER)


## An ox, and the wagon with everything a new settlement needs.
func _caravan() -> Kit:
	var hide := Color("7a5238")
	var kit := Kit.new()
	for pair: Array in [[Kit.Part.LEG_A, -0.24, -1.75], [Kit.Part.LEG_B, 0.24, -1.75], [Kit.Part.LEG_B, -0.24, -0.85], [Kit.Part.LEG_A, 0.24, -0.85]]:
		kit.moving(pair[0], 0.7).box(Vector3(0.18, 0.72, 0.2), Vector3(pair[1], 0, pair[2]), hide.darkened(0.3))
	kit.still().box(Vector3(0.72, 0.7, 1.4), Vector3(0, 0.62, -1.3), hide)
	kit.box(Vector3(0.5, 0.2, 0.6), Vector3(0, 1.28, -1.65), hide.darkened(0.1))
	kit.box(Vector3(0.38, 0.4, 0.55), Vector3(0, 0.88, -2.2), hide.lightened(0.08))
	kit.box(Vector3(0.28, 0.22, 0.14), Vector3(0, 0.88, -2.5), CLOTH)
	for side: float in [-1.0, 1.0]:
		kit.cone(0.07, 0.42, Vector3(0.18 * side, 1.2, -2.15), WHITE, Vector3(-15, 0, -65 * side), 4)
		kit.box(Vector3(0.07, 0.07, 1.9), Vector3(0.46 * side, 0.85, -1.05), WOOD)
	kit.box(Vector3(1.05, 0.12, 0.14), Vector3(0, 1.3, -1.75), DARK_WOOD)
	_wheels(kit, 1.2, 1.25, 0.42)
	# The wheels are around the middle, so the wagon is as well.
	kit.box(Vector3(1.15, 0.14, 2.1), Vector3(0, 0.62, 0.15), WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.08, 0.4, 2.1), Vector3(0.56 * side, 0.74, 0.15), LIGHT_WOOD)
	# Canvas over four hoops. It hangs a little between them.
	var cover := func(u: float, v: float) -> Vector3:
		var r := 0.63 - 0.05 * absf(sin(u * PI * 3.0))
		var angle := PI * (v * 1.16 - 0.08)
		return Vector3(cos(angle) * r * 0.95, 1.1 + sin(angle) * r * 1.12, lerpf(-0.78, 1.14, u))
	kit.cloth(cover, 12, 8, CANVAS.lightened(0.12), Vector3.UP)
	for i in 4:
		var z := lerpf(-0.78, 1.14, i / 3.0)
		for step in 6:
			var from := PI * (step / 6.0 * 1.16 - 0.08)
			var to := PI * ((step + 1) / 6.0 * 1.16 - 0.08)
			kit.rod(Vector3(cos(from) * 0.61, 1.1 + sin(from) * 0.72, z), Vector3(cos(to) * 0.61, 1.1 + sin(to) * 0.72, z), 0.03, DARK_WOOD, 3)
	for z: float in [-0.14, 0.5]:
		var band := func(u: float, v: float) -> Vector3:
			var at: Vector3 = cover.call((z + (u - 0.5) * 0.34 + 0.78) / 1.92, v)
			return at + (at - Vector3(0, 1.1, at.z)).normalized() * 0.015
		kit.cloth(band, 3, 8, Kit.team(1.05), Vector3.UP)
	kit.box(Vector3(0.5, 0.36, 0.3), Vector3(0, 0.76, -0.75), DARK_WOOD)
	kit.cylinder(0.14, 0.18, 0.42, Vector3(0, 1.1, -0.75), CLOTH)
	kit.box(Vector3(0.2, 0.2, 0.2), Vector3(0, 1.52, -0.77), SKIN)
	return kit.cylinder(0.1, 0.24, 0.1, Vector3(0, 1.7, -0.77), THATCH)


# Siege engines -----------------------------------------------------------------------------------

func _wheels(kit: Kit, width: float, length: float, radius: float) -> void:
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var at := Vector3(side * width / 2.0 + 0.08 * side, radius, end * length / 2.0)
			kit.cylinder(radius, radius, 0.14, at, DARK_WOOD, Vector3(0, 0, 90), 8)


func _ram() -> Kit:
	var kit := Kit.new()
	_wheels(kit, 1.3, 1.7, 0.36)
	kit.box(Vector3(1.3, 0.16, 2.5), Vector3(0, 0.4, 0), WOOD)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			kit.box(Vector3(0.13, 1.0, 0.13), Vector3(0.55 * side, 0.5, 1.05 * end), DARK_WOOD)
	kit.roof(Vector3(1.6, 0.7, 2.6), Vector3(0, 1.45, 0), Kit.team(0.75))
	kit.box(Vector3(0.12, 0.12, 2.7), Vector3(0, 2.1, 0), DARK_WOOD)
	kit.moving(Kit.Part.ARM, 2.0, 0.0, 0.35)
	kit.cylinder(0.2, 0.2, 2.6, Vector3(0, 0.95, 1.15), LIGHT_WOOD, Vector3(-90, 0, 0))
	return kit.cone(0.28, 0.5, Vector3(0, 0.95, -1.4), IRON, Vector3(-90, 0, 0))


func _catapult() -> Kit:
	var kit := Kit.new()
	_wheels(kit, 1.3, 1.5, 0.36)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.18, 0.22, 2.3), Vector3(0.55 * side, 0.4, 0), WOOD)
		kit.box(Vector3(0.14, 1.3, 0.16), Vector3(0.55 * side, 0.5, -0.35), DARK_WOOD, Vector3(12, 0, 0))
		kit.box(Vector3(0.14, 1.25, 0.14), Vector3(0.55 * side, 0.55, 0.35), DARK_WOOD, Vector3(-38, 0, 0))
		kit.box(Vector3(0.05, 0.5, 0.7), Vector3(0.68 * side, 0.55, 0.1), Kit.team(1.0))
	kit.box(Vector3(1.3, 0.2, 0.2), Vector3(0, 1.62, -0.1), DARK_WOOD)
	kit.box(Vector3(1.2, 0.16, 0.2), Vector3(0, 0.45, 0.95), DARK_WOOD)
	kit.moving(Kit.Part.ARM, 0.65, 0.1, -1.1)
	kit.box(Vector3(0.16, 1.9, 0.16), Vector3(0, 0.6, -0.1), LIGHT_WOOD, Vector3(50, 0, 0))
	return kit.ball(0.26, Vector3(0, 1.75, 1.35), STONE)


## A barrel of bronze on a boiler.
func _steam_cannon() -> Kit:
	var bronze := Color("a9793f")
	var kit := Kit.new()
	_wheels(kit, 1.2, 1.4, 0.42)
	kit.box(Vector3(1.2, 0.24, 2.2), Vector3(0, 0.42, 0.1), DARK_WOOD)
	kit.cylinder(0.5, 0.5, 0.95, Vector3(0, 0.62, 0.75), IRON, Vector3.ZERO, 8)
	for y: float in [0.7, 1.3]:
		kit.cylinder(0.53, 0.53, 0.08, Vector3(0, y, 0.75), bronze, Vector3.ZERO, 8)
	kit.box(Vector3(0.34, 0.24, 0.08), Vector3(0, 0.82, 1.24), EMBER)
	kit.cylinder(0.12, 0.12, 0.95, Vector3(0.26, 1.5, 0.85), DARK_IRON)
	kit.cylinder(0.2, 0.13, 0.18, Vector3(0.26, 2.4, 0.85), DARK_IRON)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, 0.75, 0.6), Vector3(0.42 * side, 0.6, -0.25), Kit.team(1.0))
	# It kicks back.
	kit.moving(Kit.Part.ARM, 1.1, 0.2, 0.16)
	kit.cylinder(0.24, 0.34, 1.9, Vector3(0, 1.1, 0.4), bronze, Vector3(-78, 0, 0), 8)
	kit.cylinder(0.31, 0.31, 0.2, Vector3(0, 1.45, -1.3), bronze.lightened(0.12), Vector3(-78, 0, 0), 8)
	return kit.cylinder(0.17, 0.17, 0.04, Vector3(0, 1.49, -1.5), HOLLOW, Vector3(-78, 0, 0), 8)


## Where those who cross from a siege tower stand: a little above the top of a wall. See data/buildings/wall.tres.
const SIEGE_DECK := 5.0


func _siege_tower() -> Kit:
	var kit := Kit.new()
	_wheels(kit, 1.6, 1.4, 0.36)
	kit.box(Vector3(1.7, 0.2, 1.9), Vector3(0, 0.4, 0), DARK_WOOD)
	var deck := SIEGE_DECK
	kit.box(Vector3(1.45, deck - 0.5, 1.6), Vector3(0, 0.55, 0), WOOD)
	for i in 5:
		kit.box(Vector3(1.55, 0.12, 1.7), Vector3(0, 1.1 + i * (deck - 1.6) / 4.0, 0), DARK_WOOD)
	kit.box(Vector3(1.0, 2.2, 0.06), Vector3(0, 1.6, -0.84), Kit.team(1.0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, 0.5, 1.8), Vector3(0.78 * side, deck, 0), LIGHT_WOOD)
	kit.box(Vector3(1.5, 0.5, 0.1), Vector3(0, deck, 0.85), LIGHT_WOOD)
	return kit.box(Vector3(1.3, 0.1, 1.1), Vector3(0, deck - 0.05, -0.9), LIGHT_WOOD, Vector3(-62, 0, 0))


## Leans forward, onto a wall that begins three quarters of a metre ahead.
func _ladder() -> Kit:
	var kit := Kit.new()
	var lean := -10.0
	var length := 5.0
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.1, length, 0.1), Vector3(0.34 * side, 0, 0.12), LIGHT_WOOD, Vector3(lean, 0, 0))
	for i in 15:
		var up := 0.3 + i * 0.32
		kit.box(Vector3(0.7, 0.07, 0.07), Vector3(0, up * cos(deg_to_rad(lean)), 0.12 + up * sin(deg_to_rad(lean))), WOOD)
	var banner := length - 0.6
	return kit.box(Vector3(0.5, 0.2, 0.04), Vector3(0, banner * cos(deg_to_rad(lean)), 0.12 + banner * sin(deg_to_rad(lean))), Kit.team(1.0), Vector3(lean, 0, 0))


# Boats -------------------------------------------------------------------------------------------

## Planks around a floor, with a pointed bow. The origin is where the water comes to.
func _hull(kit: Kit, length: float, width: float, height: float, color: Color, stern := 0.55) -> void:
	var half := width / 2.0
	var front := -length * 0.18
	var back := length * 0.3
	kit.box(Vector3(width * 0.94, 0.55, back - front), Vector3(0, -0.35, (front + back) / 2.0), color.darkened(0.25))
	for step in 4:
		var share := (step + 0.5) / 4.0
		kit.box(Vector3(width * 0.94 * (1.0 - share), 0.55, length * 0.32 / 4.0), Vector3(0, -0.35, front - length * 0.32 * share), color.darkened(0.25))
	kit.box(Vector3(width * lerpf(0.94, stern, 0.5), 0.55, length * 0.2), Vector3(0, -0.35, back + length * 0.1), color.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		_plank(kit, Vector2(half * side, back), Vector2(half * side, front), height, color)
		_plank(kit, Vector2(half * side, front), Vector2(half * 0.55 * side, -length * 0.38), height * 1.05, color)
		_plank(kit, Vector2(half * 0.55 * side, -length * 0.38), Vector2(0, -length * 0.5), height * 1.2, color)
		_plank(kit, Vector2(half * side, back), Vector2(half * stern * side, length * 0.5), height * 1.1, color)
	kit.box(Vector3(width * stern, height * 1.1 + 0.35, 0.12), Vector3(0, -0.35, length * 0.5), color)


## A piece of a boat's side, with a rail in the owner's colour.
func _plank(kit: Kit, from: Vector2, to: Vector2, height: float, color: Color) -> void:
	var middle := (from + to) / 2.0
	var turn := Vector3(0, rad_to_deg(atan2(to.x - from.x, to.y - from.y)), 0)
	var length := from.distance_to(to) + 0.08
	kit.box(Vector3(0.12, height + 0.35, length), Vector3(middle.x, -0.35, middle.y), color, turn)
	kit.box(Vector3(0.18, 0.1, length), Vector3(middle.x, height, middle.y), Kit.team(0.9), turn)


func _sail(kit: Kit, at: Vector3, mast: float, size: Vector2, cloth: Color, stripes: Color) -> void:
	kit.cylinder(0.08, 0.11, mast, at, DARK_WOOD, Vector3.ZERO, 6)
	kit.box(Vector3(size.x + 0.3, 0.1, 0.1), at + Vector3(0, mast - 0.35, -0.12), DARK_WOOD)
	for i in 5:
		# Filled by the wind: the middle is furthest forward.
		var share := (i + 0.5) / 5.0
		var full := sin(share * PI) * 0.35
		kit.box(Vector3(size.x, size.y / 5.0 + 0.12, 0.06), at + Vector3(0, mast - 0.4 - size.y * (share + 0.1), -0.15 - full),
				cloth if i % 2 == 0 else stripes, Vector3(cos(share * PI) * 32.0, 0, 0))
	kit.cone(0.05, 0.5, at + Vector3(0, mast, 0), GOLD, Vector3.ZERO, 4)


## Two rows of them, which swing as it moves.
func _oars(kit: Kit, count: int, width: float, from: float, apart: float, height: float) -> void:
	for i in count:
		for side: float in [-1.0, 1.0]:
			kit.moving(Kit.Part.LEG_A if side < 0.0 else Kit.Part.LEG_B, height, -(from + i * apart), 0.45 * side * -1.0)
			kit.box(Vector3(1.5, 0.06, 0.06), Vector3((width / 2.0 + 0.5) * side, height - 0.35, from + i * apart), LIGHT_WOOD, Vector3(0, 0, 32 * side * -1.0))
	kit.still()


func _fishing_boat() -> Kit:
	var kit := Kit.new()
	_hull(kit, 3.4, 1.35, 0.42, WOOD)
	_sail(kit, Vector3(0, 0, -0.35), 2.7, Vector2(1.3, 1.4), CLOTH, CLOTH.darkened(0.08))
	kit.box(Vector3(1.1, 0.08, 0.3), Vector3(0, 0.3, 0.55), LIGHT_WOOD)
	kit.cylinder(0.24, 0.31, 0.6, Vector3(0, 0.35, 0.6), Kit.team(0.95))
	kit.box(Vector3(0.22, 0.24, 0.22), Vector3(0, 0.98, 0.58), SKIN)
	kit.cylinder(0.1, 0.27, 0.12, Vector3(0, 1.18, 0.58), THATCH)
	kit.box(Vector3(0.05, 0.05, 1.9), Vector3(0.45, 0.95, 1.3), DARK_WOOD, Vector3(28, 14, 0))
	kit.ball(0.28, Vector3(-0.3, 0.2, 1.15), Color("8d8a72"), 0.7)
	return kit.cylinder(0.2, 0.17, 0.35, Vector3(0.32, 0.2, 0.05), DARK_WOOD, Vector3.ZERO, 6)


## Broad and flat, with a ramp at the bow for those who get off.
func _ferry() -> Kit:
	var kit := Kit.new()
	_hull(kit, 6.0, 2.5, 0.6, WOOD, 0.8)
	_sail(kit, Vector3(0, 0, 0.3), 4.3, Vector2(2.6, 2.2), WHITE, Kit.team(1.0))
	for i in 3:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.75, 0.1, 0.32), Vector3(0.68 * side, 0.42, -0.9 + i * 1.0), LIGHT_WOOD)
	for at: Vector3 in [Vector3(-0.6, 0.2, 2.2), Vector3(0.1, 0.2, 2.35), Vector3(0.7, 0.2, 2.1)]:
		kit.box(Vector3(0.5, 0.5, 0.5), at, LEATHER if at.x < 0.5 else LIGHT_WOOD, Vector3(0, at.x * 40, 0))
	kit.box(Vector3(1.0, 0.09, 1.5), Vector3(0, 0.75, -2.7), LIGHT_WOOD, Vector3(22, 0, 0))
	_oars(kit, 3, 2.5, -0.7, 0.9, 0.55)
	return kit


## High sides, a castle at both ends, and a ballista at the bow.
func _warship() -> Kit:
	var kit := Kit.new()
	_hull(kit, 7.4, 2.4, 0.95, DARK_WOOD, 0.75)
	for i in 5:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.1, 0.62, 0.5), Vector3(1.28 * side, 0.45, -1.0 + i * 0.75), Kit.team(1.1) if i % 2 == 0 else STEEL)
	kit.box(Vector3(2.1, 1.1, 1.7), Vector3(0, 0.3, 2.75), WOOD)
	_battlements(kit, Vector2(1.0, 0.8), 1.4, Vector3(0, 0, 2.75), LIGHT_WOOD, 0.26, 0.66)
	kit.box(Vector3(1.5, 0.95, 1.3), Vector3(0, 0.2, -1.95), WOOD)
	kit.box(Vector3(0.24, 0.5, 0.24), Vector3(0, 1.1, -2.0), DARK_WOOD)
	kit.box(Vector3(0.16, 0.14, 1.5), Vector3(0, 1.6, -2.1), LIGHT_WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.95, 0.12, 0.12), Vector3(0.45 * side, 1.62, -2.6), DARK_WOOD, Vector3(0, -24 * side, 0))
	kit.cone(0.09, 0.4, Vector3(0, 1.67, -2.85), STEEL, Vector3(-90, 0, 0), 4)
	kit.cone(0.2, 1.1, Vector3(0, -0.05, -3.55), IRON, Vector3(-90, 0, 0), 5)
	_sail(kit, Vector3(0, 0, 0.5), 5.6, Vector2(3.0, 2.9), Kit.team(1.05), WHITE)
	_oars(kit, 4, 2.4, -0.8, 0.8, 0.7)
	return kit


## Low and quick, with a dragon's head at the bow and shields along the sides.
func _longship() -> Kit:
	var kit := Kit.new()
	_hull(kit, 7.6, 1.9, 0.6, WOOD, 0.35)
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(0.18, 1.3, 0.3), Vector3(0, 0.4, 3.75 * end), DARK_WOOD, Vector3(16 * end, 0, 0))
		kit.box(Vector3(0.17, 0.75, 0.26), Vector3(0, 1.5, 3.98 * end), DARK_WOOD, Vector3(-14 * end, 0, 0))
	kit.box(Vector3(0.28, 0.3, 0.62), Vector3(0, 2.1, -4.05), DARK_WOOD, Vector3(-8, 0, 0))
	kit.box(Vector3(0.2, 0.1, 0.42), Vector3(0, 2.0, -4.25), Color("a8433a"), Vector3(-18, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.cone(0.05, 0.26, Vector3(0.1 * side, 2.36, -3.9), WHITE, Vector3(28, 0, 0), 4)
		kit.box(Vector3(0.04, 0.07, 0.07), Vector3(0.15 * side, 2.24, -4.15), EMBER)
		for i in 6:
			kit.cylinder(0.3, 0.3, 0.08, Vector3((0.98 + 0.04) * side, 0.55, -1.3 + i * 0.62), Kit.team(1.15) if i % 2 == 0 else WHITE, Vector3(0, 0, 90), 8)
	for i in 4:
		kit.box(Vector3(1.6, 0.09, 0.25), Vector3(0, 0.35, -1.1 + i * 0.95), LIGHT_WOOD)
	_sail(kit, Vector3(0, 0, 0.1), 4.8, Vector2(2.9, 2.5), WHITE, Kit.team(1.0))
	_oars(kit, 5, 1.9, -1.2, 0.72, 0.5)
	return kit


# Buildings ---------------------------------------------------------------------------------------

func _banner(kit: Kit, at: Vector3, height: float, size := 1.0) -> void:
	kit.cylinder(0.05, 0.06, height, at, DARK_WOOD, Vector3.ZERO, 4)
	kit.cone(0.09, 0.25, at + Vector3.UP * height, GOLD, Vector3.ZERO, 4)
	kit.box(Vector3(0.75, 1.0, 0.05) * size, at + Vector3(0.42 * size, height - 1.1 * size, 0), Kit.team(1.15))


func _door(kit: Kit, at: Vector3, width: float, height: float) -> void:
	kit.box(Vector3(width + 0.3, height + 0.2, 0.14), at, DARK_WOOD)
	kit.box(Vector3(width, height, 0.2), at, HOLLOW)


## Teeth along the top of a square of walls.
func _battlements(kit: Kit, half: Vector2, y: float, middle: Vector3, color: Color, size := 0.42, gap := 0.95) -> void:
	for along in 2:
		var length := (half.x if along == 0 else half.y)
		var count := maxi(roundi(length * 2.0 / gap), 1)
		for i in count + 1:
			var t := lerpf(-length, length, float(i) / count)
			for side: float in [-1.0, 1.0]:
				if along == 1 and (i == 0 or i == count):
					continue
				var at := Vector3(t, y, half.y * side) if along == 0 else Vector3(half.x * side, y, t)
				kit.box(Vector3(size, size, size), middle + at, color)


func _round_tower(kit: Kit, at: Vector3, radius: float, height: float, stone: Color, roofed := true) -> void:
	kit.cylinder(radius, radius * 1.12, height, at, stone, Vector3.ZERO, 8)
	kit.cylinder(radius * 1.2, radius * 1.05, 0.4, at + Vector3.UP * height, stone.lightened(0.12), Vector3.ZERO, 8)
	if roofed:
		kit.cone(radius * 1.35, radius * 2.1, at + Vector3.UP * (height + 0.4), Kit.team(0.8), Vector3.ZERO, 8)


## A hall with a steep roof and crossed beams on the gables. Its ridge runs along z.
func _hall(kit: Kit, size: Vector3, at: Vector3, walls: Color, roof: Color, roof_height: float) -> void:
	kit.box(size, at, walls)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			kit.box(Vector3(0.22, size.y, 0.22), at + Vector3(side * size.x / 2.0, 0, end * size.z / 2.0), DARK_WOOD)
	var eaves := at + Vector3.UP * size.y
	kit.roof(Vector3(size.x + 0.7, roof_height, size.z + 0.5), eaves, roof)
	for end: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			var lean := rad_to_deg(atan2((size.x + 0.7) / 2.0, roof_height))
			kit.box(Vector3(0.14, Vector2((size.x + 0.7) / 2.0, roof_height).length() + 0.7, 0.14),
					eaves + Vector3(side * (size.x + 0.7) / 2.0, 0, end * (size.z / 2.0 + 0.3)), DARK_WOOD, Vector3(0, 0, side * lean))


## Dragons on the gables of a long hall, inside a ring of stakes.
func _vikingr_keep(tier: int) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(7.6, 0.5, 7.6), Vector3.ZERO, DARK_STONE)
	kit.box(Vector3(7.0, 0.5 + 0.35 * tier, 7.0), Vector3.ZERO, STONE)
	var floor_at := 0.5 + 0.35 * tier
	var size := Vector3(3.6 + 0.3 * tier, 1.7 + 0.35 * tier, 6.4)
	_hall(kit, size, Vector3.UP * floor_at, DARK_WOOD.lightened(0.08), THATCH, 2.6 + 0.3 * tier)
	var ridge := floor_at + size.y + 2.6 + 0.3 * tier
	for end: float in [-1.0, 1.0]:
		# A neck that rises from the gable, and a head that looks out.
		kit.box(Vector3(0.28, 1.5, 0.34), Vector3(0, ridge - 0.45, end * 3.35), DARK_WOOD, Vector3(end * 24, 0, 0))
		kit.box(Vector3(0.34, 0.36, 0.85), Vector3(0, ridge + 0.75, end * 4.0 - end * 0.05), DARK_WOOD, Vector3(end * 12, 0, 0))
		kit.box(Vector3(0.38, 0.1, 0.3), Vector3(0, ridge + 1.05, end * 3.75), Kit.team(1.1))
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.09, 0.09, 0.09), Vector3(0.18 * side, ridge + 0.95, end * 4.1), EMBER)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var z := -2.6 + i * 1.3
			kit.cylinder(0.4, 0.4, 0.1, Vector3((size.x / 2.0 + 0.12) * side, floor_at + 0.95, z), Kit.team(1.15 if i % 2 else 0.8), Vector3(0, 0, 90), 9)
			kit.cylinder(0.12, 0.12, 0.16, Vector3((size.x / 2.0 + 0.14) * side, floor_at + 0.95, z), STEEL, Vector3(0, 0, 90), 6)
	if tier >= 2:
		# Lower aisles on both sides.
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(1.2, 1.3, 5.0), Vector3((size.x / 2.0 + 0.55) * side, floor_at, 0), DARK_WOOD)
			kit.box(Vector3(1.6, 0.2, 5.4), Vector3((size.x / 2.0 + 0.65) * side, floor_at + 1.35, 0), THATCH, Vector3(0, 0, -22 * side))
	if tier == 3:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				kit.box(Vector3(0.9, floor_at + 3.4, 0.9), Vector3(3.1 * x, 0, 3.1 * z), DARK_WOOD)
				kit.box(Vector3(1.3, 0.2, 1.3), Vector3(3.1 * x, floor_at + 3.4, 3.1 * z), WOOD)
				kit.cylinder(0.0, 1.05, 1.3, Vector3(3.1 * x, floor_at + 3.6, 3.1 * z), Kit.team(0.85), Vector3(0, 45, 0), 4)
	_door(kit, Vector3(0, floor_at - 0.1, 3.25), 1.4, 1.8)
	kit.box(Vector3(2.0, floor_at * 0.5, 0.9), Vector3(0, 0, 3.6), DARK_STONE)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.6, 1.4, 0.08), Vector3(1.35 * side, floor_at + 0.3, 3.3), Kit.team(1.15))
		_banner(kit, Vector3(3.3 * side - 0.3, 0, 3.3 if tier < 3 else 3.7), 3.2 + 0.4 * tier, 0.9)
	return kit


## The Elder Tree. A keep has grown inside of it, and grows with it.
func _elves_keep(tier: int) -> Kit:
	var kit := Kit.new()
	var bark := ELDER_BARK
	var leaves := Color("6f9a56")
	var trunk := 5.2 + 1.35 * tier
	var girth := 1.8 + 0.16 * tier
	kit.cylinder(3.75, 3.9, 0.35, Vector3.ZERO, MOSSY_STONE, Vector3.ZERO, 14)
	# The trunk narrows, and then spreads again where the boughs begin.
	kit.cylinder(girth * 1.12, girth * 1.6, 1.3, Vector3.UP * 0.2, bark.darkened(0.12), Vector3.ZERO, 11)
	kit.cylinder(girth * 0.86, girth * 1.12, trunk * 0.4, Vector3.UP * 1.5, bark, Vector3(0, 9, 0), 11)
	kit.cylinder(girth * 0.95, girth * 0.86, trunk * 0.6 - 1.5, Vector3.UP * (1.5 + trunk * 0.4), bark.lightened(0.05), Vector3(0, 18, 0), 11)
	# Its bark has turned with the centuries.
	for i in 9:
		var last := Vector3.INF
		for j in 6:
			var part := j / 5.0
			var angle := TAU * i / 9.0 + part * 0.9
			var out := girth * lerpf(1.22, 0.9, minf(part * 1.8, 1.0)) + 0.02
			var next := Vector3(sin(angle) * out, 1.3 + part * (trunk - 1.6), cos(angle) * out)
			if last != Vector3.INF and not (j == 1 and absf(angle_difference(angle, 0.0)) < 0.6):
				kit.rod(last, next, 0.17, bark.darkened(0.16 if i % 2 else 0.05), 5)
			last = next
	# Roots like walls. None of them in front of the gate.
	var roots := 9
	for i in roots:
		var angle := TAU * (i + 0.5) / roots
		if absf(angle_difference(angle, 0.0)) < 0.5:
			continue
		var out := Vector3(sin(angle), 0, cos(angle))
		var aside := Vector3(out.z, 0, -out.x) * (0.45 if i % 2 else -0.4)
		kit.rod(out * girth * 0.9 + Vector3.UP * (2.6 + 0.4 * (i % 3)), out * girth * 1.6 + Vector3.UP * 1.05, 0.42, bark.darkened(0.06), 6)
		kit.rod(out * girth * 1.5 + Vector3.UP * 1.15, out * 3.35 + aside + Vector3.UP * 0.2, 0.34, bark.darkened(0.1), 6)
	# Boughs, and a crown that is a wood by itself.
	var boughs := 7 + tier
	for i in boughs:
		var angle := TAU * i / boughs + 0.3
		var out := Vector3(sin(angle), 0, cos(angle))
		var tip := out * (3.9 + 0.3 * tier + 0.6 * (i % 2)) + Vector3.UP * (trunk + 0.3 + 0.75 * (i % 3))
		var elbow := out * 2.3 + Vector3.UP * (trunk - 0.5 + 0.3 * (i % 2))
		kit.rod(Vector3.UP * (trunk - 1.7) + out * girth * 0.5, elbow, 0.5, bark, 6)
		kit.rod(elbow, tip, 0.32, bark, 5)
		kit.ball(1.75 + 0.12 * tier, tip - Vector3.UP * 0.8, leaves.darkened(0.07 * (i % 3)), 0.72)
		kit.ball(1.5 + 0.12 * tier, tip * Vector3(0.6, 1, 0.6) + Vector3.UP * (0.7 + 0.4 * (i % 2)), leaves.lightened(0.05 * (i % 3)), 0.8)
	kit.ball(2.7 + 0.25 * tier, Vector3.UP * (trunk + 0.9), leaves.lightened(0.1), 0.9)
	kit.ball(1.7 + 0.2 * tier, Vector3(0.6, trunk + 3.6 + 0.3 * tier, -0.5), leaves.lightened(0.18), 0.95)
	# Lanterns hang from the boughs.
	for i in boughs:
		var angle := TAU * i / boughs + 0.3
		var at := Vector3(sin(angle), 0, cos(angle)) * (2.9 + 0.5 * (i % 2)) + Vector3.UP * (trunk - 1.6 - 0.35 * (i % 3))
		kit.rod(at + Vector3.UP * 0.3, at + Vector3.UP * 1.5, 0.02, DARK_WOOD, 3)
		kit.ball(0.17, at, EMBER, 1.2)
	# Galleries go around it, one more with each tier, with lights in the bark.
	for floor_number in tier:
		var up := 3.5 + 1.75 * floor_number
		var wide := girth + 0.75 - 0.1 * floor_number
		kit.cylinder(wide, wide - 0.45, 0.24, Vector3.UP * up, PALE_STONE.lightened(0.1), Vector3.ZERO, 14)
		kit.cylinder(wide + 0.02, wide + 0.02, 0.12, Vector3.UP * (up + 0.5), Kit.team(0.95), Vector3.ZERO, 14)
		for i in 14:
			var angle := TAU * i / 14.0
			kit.box(Vector3(0.07, 0.42, 0.07), Vector3(sin(angle) * (wide - 0.04), up + 0.2, cos(angle) * (wide - 0.04)), PALE_STONE.lightened(0.15))
		for i in 5:
			var angle := TAU * (i + 0.5 * (floor_number % 2)) / 5.0
			kit.box(Vector3(0.34, 0.68, 0.24), Vector3(sin(angle), 0, cos(angle)) * girth * 0.88 + Vector3.UP * (up + 0.45), EMBER, Vector3(0, rad_to_deg(angle), 0))
	# White spires stand among the roots.
	for i in 1 + tier:
		var angle := PI + (i - tier / 2.0) * 1.0
		var at := Vector3(sin(angle), 0, cos(angle)) * 3.1
		var height := 3.0 + 0.5 * tier + 0.6 * (i % 2)
		kit.cylinder(0.32, 0.45, height, at, PALE_STONE.lightened(0.12), Vector3.ZERO, 8)
		kit.cone(0.48, 1.7, at + Vector3.UP * height, Kit.team(0.85), Vector3.ZERO, 8)
	var front := girth * 1.6
	_door(kit, Vector3(0, 0.3, front - 0.12), 1.2, 1.5)
	for side: float in [-1.0, 1.0]:
		kit.rod(Vector3(0.95 * side, 0.2, front + 0.25), Vector3(0.62 * side, 1.7, front + 0.1), 0.2, bark.lightened(0.08), 6)
		kit.rod(Vector3(0.62 * side, 1.7, front + 0.1), Vector3(0, 2.45, front - 0.15), 0.17, bark.lightened(0.08), 6)
		_banner(kit, Vector3(1.9 * side - 0.25, 0, 3.4), 3.0, 0.8)
	kit.box(Vector3(1.8, 0.3, 0.9), Vector3(0, 0, 3.5), MOSSY_STONE)
	return kit


## A mountain with a gate in it. It gets higher with each tier, and more of its halls show.
func _dwarves_keep(tier: int) -> Kit:
	var kit := Kit.new()
	var stone := STONE.lightened(0.04 * tier)
	var peak := 6.2 + 1.5 * tier
	kit.cylinder(3.85, 4.0, 0.4, Vector3.ZERO, DARK_STONE, Vector3(0, 10, 0), 11)
	_crag(kit, Vector3(0.1, 0.1, -0.55), 3.15, peak, 3, true)
	_crag(kit, Vector3(-2.05, 0.1, -0.7), 1.8, peak * 0.66, 1, tier > 1)
	_crag(kit, Vector3(2.1, 0.1, -1.2), 1.8, peak * 0.78, 4, true)
	_crag(kit, Vector3(2.65, 0.1, 1.2), 1.2, peak * 0.36, 7)
	_crag(kit, Vector3(-2.65, 0.1, 1.3), 1.2, peak * 0.3, 8)
	# The gate, taller than any dwarf needs.
	var gate := 2.8 + 0.15 * tier
	kit.box(Vector3(3.9, gate, 2.2), Vector3(0, 0, 1.7), stone)
	kit.box(Vector3(4.25, 0.35, 2.5), Vector3(0, gate, 1.7), stone.lightened(0.14))
	kit.box(Vector3(4.0, 0.22, 2.3), Vector3(0, gate - 0.4, 1.7), Kit.team(0.95))
	_door(kit, Vector3(0, 0.3, 2.84), 1.6, 2.0)
	for side: float in [-1.0, 1.0]:
		# Guardians out of stone, who lean on their hammers.
		var at := Vector3(1.65 * side, 0, 3.3)
		kit.box(Vector3(0.95, 0.4, 0.9), at, DARK_STONE)
		kit.cylinder(0.34, 0.44, 1.05, at + Vector3.UP * 0.4, PALE_STONE, Vector3.ZERO, 7)
		kit.box(Vector3(0.86, 0.3, 0.46), at + Vector3.UP * 1.3, PALE_STONE)
		kit.ball(0.24, at + Vector3.UP * 1.55, PALE_STONE, 1.1)
		kit.cone(0.22, 0.5, at + Vector3(0, 1.75, 0.2), PALE_STONE.lightened(0.08), Vector3(180, 0, 0), 5)
		kit.cylinder(0.12, 0.27, 0.22, at + Vector3.UP * 1.95, GOLD if tier > 1 else IRON, Vector3.ZERO, 7)
		kit.box(Vector3(0.08, 1.0, 0.08), at + Vector3(0, 0.4, 0.42), DARK_IRON)
		kit.box(Vector3(0.44, 0.24, 0.24), at + Vector3(0, 0.4, 0.42), IRON)
		_banner(kit, Vector3(3.0 * side - 0.3, 0, 2.6), 3.2, 0.9)
		kit.box(Vector3(0.18, 0.5, 0.1), Vector3(1.05 * side, 1.5, 2.82), EMBER)
	kit.box(Vector3(2.5, 0.4, 0.5), Vector3(0, 2.4, 2.75), GOLD if tier > 1 else PALE_STONE)
	# Halls look out of the mountain, one row above the other.
	for row in tier:
		var up := gate + 0.55 + 1.3 * row
		var out := 1.9 - 0.5 * row
		var wide := 2.7 - 0.6 * row
		kit.box(Vector3(wide, 1.0, 1.7), Vector3(0, up, out - 1.0), stone)
		kit.box(Vector3(wide + 0.25, 0.18, 1.9), Vector3(0, up + 1.0, out - 1.0), GOLD if tier == 3 and row == 2 else stone.lightened(0.14))
		for i in 3 - row % 2:
			var x := (i - (2 - row % 2) / 2.0) * wide / 3.2
			kit.box(Vector3(0.34, 0.6, 0.1), Vector3(x, up + 0.2, out - 0.17), EMBER)
	for i in tier + 1:
		_chimney(kit, Vector3([-1.75, 1.75, -3.2, 3.3][i], 0, [0.4, 0.4, -2.2, -2.6][i]), peak * [0.62, 0.55, 0.5, 0.45][i], 0.36)
	return kit


## Tree trunks, hides and the ribs of something that was larger than a house.
func _orcs_keep(tier: int) -> Kit:
	var kit := Kit.new()
	kit.cylinder(3.7, 3.9, 0.6 + 0.25 * tier, Vector3.ZERO, DARK_STONE, Vector3.ZERO, 9)
	var floor_at := 0.6 + 0.25 * tier
	kit.cylinder(2.3, 2.9, 2.2 + 0.4 * tier, Vector3.UP * floor_at, WOOD, Vector3.ZERO, 9)
	var eaves := floor_at + 2.2 + 0.4 * tier
	kit.cone(3.3, 2.4 + 0.5 * tier, Vector3.UP * (eaves - 0.15), THATCH, Vector3.ZERO, 9)
	kit.cylinder(2.42, 2.5, 0.3, Vector3.UP * (eaves - 0.75), Kit.team(1.0), Vector3.ZERO, 9)
	var top := eaves + 2.0 + 0.5 * tier
	kit.box(Vector3(0.95, 0.8, 1.1), Vector3(0, top - 0.1, 0), WHITE)
	_horns(kit, Vector3(0, top + 0.5, 0), 0.4, 3.0)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.2, 0.18, 0.05), Vector3(0.22 * side, top + 0.3, 0.56), EMBER)
	# Stakes that lean outwards, thicker with each tier.
	var stakes := 14
	for i in stakes:
		var angle := TAU * (i + 0.5) / stakes
		var out := Vector3(sin(angle), 0, cos(angle))
		if out.z > 0.9:
			continue
		kit.cone(0.22 + 0.03 * tier, 2.4 + 0.5 * tier, out * 3.15, DARK_WOOD, Vector3(cos(angle) * 14, 0, -sin(angle) * 14), 5)
	if tier >= 2:
		for x: float in [-1.0, 1.0]:
			kit.box(Vector3(1.3, floor_at + 3.4, 1.3), Vector3(2.75 * x, 0, -2.4), DARK_WOOD)
			kit.box(Vector3(1.7, 0.7, 1.7), Vector3(2.75 * x, floor_at + 3.4, -2.4), WOOD)
			kit.cone(1.25, 1.3, Vector3(2.75 * x, floor_at + 4.1, -2.4), THATCH, Vector3(0, 45, 0), 4)
	if tier == 3:
		for i in 3:
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0.24, 2.0, 0.24), Vector3(2.5 * side, eaves - 1.0, -1.0 + i * 1.3), WHITE, Vector3(0, 0, 10 * side))
				kit.cone(0.16, 1.7, Vector3(2.25 * side, eaves + 0.9, -1.0 + i * 1.3), WHITE, Vector3(0, 0, 48 * side), 5)
	_door(kit, Vector3(0, floor_at, 2.72), 1.4, 1.8)
	kit.box(Vector3(2.0, floor_at * 0.6, 1.3), Vector3(0, 0, 3.2), DARK_STONE)
	for side: float in [-1.0, 1.0]:
		kit.cone(0.3, 3.4, Vector3(1.35 * side, 0, 3.4), WHITE, Vector3(0, 0, 14 * side), 6)
		_banner(kit, Vector3(2.4 * side - 0.3, 0, 3.0), 3.6 + 0.3 * tier, 1.0)
	return kit


## A mound that they have chewed out of clay, as termites do: uneven, full of holes, and with a glow inside. Nothing of it is
## straight. [param luck] makes each one different.
func _mound(kit: Kit, at: Vector3, radius: float, high: float, luck: int, team_top := false) -> void:
	var y := 0.0
	var wide := radius
	var drift := Vector3.ZERO
	var steps := 5
	for i in steps:
		var up := float(i + 1) / steps
		var next := radius * (1.0 - pow(up, 0.75) * 0.8) * (1.0 + 0.09 * sin(luck * 2.1 + i * 2.6))
		kit.cylinder(next, wide * 1.04, high / steps + 0.03, at + drift + Vector3.UP * y, CLAY.darkened(0.06 * ((i + luck) % 3)), Vector3(0, 31.0 * i + 17.0 * luck, 0), 8)
		y += high / steps
		wide = next
		drift += Vector3(sin(luck * 1.7 + i), 0, cos(luck * 2.9 + i)) * radius * 0.05
	kit.cone(wide * 1.03, high * 0.3, at + drift + Vector3.UP * y, Kit.team(0.85) if team_top else CLAY.lightened(0.08), Vector3(4, 20 * luck, 5), 6)
	# Ribs that run up it, as if it had dripped.
	for i in 5:
		var turn := TAU * i / 5.0 + luck
		var foot := Vector3(cos(turn), 0, sin(turn))
		kit.rod(at + foot * radius * 1.0, at + drift * 0.7 + foot * radius * 0.42 + Vector3.UP * high * (0.55 + 0.2 * sin(i * 2.3 + luck)), radius * 0.13, CLAY.darkened(0.16), 5)
	for i in 4:
		var turn := TAU * i / 4.0 + luck * 0.8 + 0.5
		var up := 0.3 + 0.13 * ((i * 3 + luck) % 4)
		var out := radius * (1.0 - pow(up, 0.75) * 0.8) * 0.86
		var hole := at + drift * up + Vector3(cos(turn) * out, high * up, sin(turn) * out)
		kit.ball(radius * 0.12, hole, HOLLOW, 1.3)
		if i % 2 == luck % 2:
			kit.ball(radius * 0.075, hole + Vector3(cos(turn), 0, sin(turn)) * radius * 0.06, EMBER, 1.3)


## Their way in, rather a burrow than a door.
func _burrow(kit: Kit, at: Vector3, wide: float, high: float) -> void:
	kit.ball(wide * 0.75, at + Vector3(0, high * 0.1, -wide * 0.35), CLAY.darkened(0.2), high / wide * 0.85)
	kit.ball(wide * 0.52, at + Vector3(0, high * 0.05, wide * 0.02), HOLLOW, high / wide * 0.95)


## One large mound with others leaning against it.
func _goblins_keep(tier: int) -> Kit:
	var kit := Kit.new()
	kit.cylinder(3.6, 3.75, 0.35, Vector3.ZERO, CLAY.darkened(0.25), Vector3.ZERO, 12)
	_mound(kit, Vector3(0, 0.1, -0.4), 2.5, 4.9 + 1.1 * tier, 1, true)
	var places: Array[Vector3] = [Vector3(-2.2, 0.1, 1.1), Vector3(2.3, 0.1, 0.6), Vector3(-2.1, 0.1, -2.0), Vector3(2.0, 0.1, -2.1), Vector3(1.9, 0.1, 2.3)]
	for i in tier + 2:
		_mound(kit, places[i], 1.3 - 0.08 * i, 3.0 + 0.45 * tier - 0.35 * (i % 3), i + 2)
	_burrow(kit, Vector3(-0.1, 0.3, 2.15), 1.35, 1.6)
	# Bones by the way in, of whatever they had.
	for side: float in [-1.0, 1.0]:
		for i in 2:
			kit.cone(0.13, 1.7 - 0.4 * i, Vector3((1.05 + i * 0.5) * side - 0.1, 0.2, 2.9 + 0.2 * i), WHITE, Vector3(10, 0, 14 * side), 4)
		_banner(kit, Vector3(3.1 * side - 0.3, 0, 3.0), 2.8 + 0.3 * tier, 0.8)
	_banner(kit, Vector3(0.1, 5.6 + 1.25 * tier, -0.4), 1.8, 0.9)
	return kit


## A lodge at one end, and butts to shoot at along the yard.
func _archery_range(tier: int) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(5.7, 0.1, 3.7), Vector3.ZERO, EARTH.lightened(0.12))
	kit.box(Vector3(2.0, 0.25, 3.5), Vector3(-1.8, 0, 0), DARK_STONE)
	_hall(kit, Vector3(1.6, 1.4 + 0.3 * tier, 3.0), Vector3(-1.9, 0.2, 0), LIGHT_WOOD if tier == 1 else WHITE.darkened(0.15) if tier == 2 else STONE, Kit.team(0.7), 1.4)
	kit.box(Vector3(0.14, 1.2, 0.75), Vector3(-1.08, 0.2, -0.6), DARK_WOOD)
	kit.box(Vector3(0.2, 1.05, 0.55), Vector3(-1.08, 0.2, -0.6), HOLLOW)
	# Where they stand and shoot from.
	kit.box(Vector3(0.12, 0.12, 3.2), Vector3(-0.55, 0.95, 0), WOOD)
	for z: float in [-1.5, 0.0, 1.5]:
		kit.box(Vector3(0.12, 0.95, 0.12), Vector3(-0.55, 0.05, z), DARK_WOOD)
	for i in 3:
		var z := -1.15 + 1.15 * i
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.1, 1.25, 0.1), Vector3(2.45, 0.05, z + 0.3 * side), DARK_WOOD, Vector3(0, 0, 10))
		kit.cylinder(0.5, 0.5, 0.2, Vector3(2.4, 0.95, z), THATCH, Vector3(0, 0, 90), 10)
		kit.cylinder(0.36, 0.36, 0.05, Vector3(2.28, 0.95, z), WHITE, Vector3(0, 0, 90), 10)
		kit.cylinder(0.22, 0.22, 0.05, Vector3(2.25, 0.95, z), Kit.team(1.2), Vector3(0, 0, 90), 8)
		kit.cylinder(0.08, 0.08, 0.06, Vector3(2.22, 0.95, z), GOLD, Vector3(0, 0, 90), 6)
		for j in i + 1:
			kit.rod(Vector3(1.75, 1.05 + 0.1 * j, z + 0.12 * j - 0.1), Vector3(2.25, 0.98 + 0.08 * j, z + 0.1 * j - 0.08), 0.018, LIGHT_WOOD)
	for z: float in [-1.8, 1.8]:
		for i in 5:
			kit.box(Vector3(0.1, 0.8, 0.1), Vector3(-0.4 + 0.78 * i, 0, z), DARK_WOOD)
		kit.box(Vector3(3.2, 0.09, 0.06), Vector3(1.15, 0.5, z), WOOD)
	# Bows on a rack.
	for i in 3:
		kit.cylinder(0.03, 0.03, 1.15, Vector3(-0.98, 0.35, 0.35 + 0.3 * i), LIGHT_WOOD, Vector3(0, 0, -6), 4)
	kit.cylinder(0.16, 0.13, 0.5, Vector3(0.0, 0.05, 1.4), DARK_WOOD, Vector3.ZERO, 6)
	_banner(kit, Vector3(2.7, 0, -1.7), 3.2, 0.7)
	if tier >= 2:
		_round_tower(kit, Vector3(-2.35, 0, -1.35), 0.5, 2.8 + 0.5 * tier, STONE if tier == 2 else PALE_STONE)
	if tier == 3:
		kit.box(Vector3(1.2, 0.14, 3.3), Vector3(-0.5, 2.1, 0), SLATE, Vector3(0, 0, -9))
		for z: float in [-1.5, 1.5]:
			kit.box(Vector3(0.14, 2.0, 0.14), Vector3(0.0, 0.05, z), DARK_WOOD)
	return kit


## Standing stones around a crystal.
func _stones(kit: Kit, count: int, fallen: bool, color: Color) -> void:
	for i in count:
		var angle := 360.0 * i / count
		var at := Vector3(0, 0, 1.45).rotated(Vector3.UP, deg_to_rad(angle))
		var broken := fallen and i % 3 == 1
		kit.box(Vector3(0.55, 1.0 if broken else 2.5, 0.34), at, color.darkened(0.06 * (i % 3)), Vector3(4 if not fallen else 4 * (i % 3), angle, 0))
		if not broken:
			kit.box(Vector3(0.2, 0.7, 0.36), at + Vector3.UP * 0.9, CRYSTAL if not fallen else color.darkened(0.35), Vector3(4, angle, 0))


func _shrine(tier: int) -> Kit:
	var kit := Kit.new()
	kit.cylinder(1.75, 1.85, 0.25, Vector3.ZERO, DARK_STONE, Vector3.ZERO, 8)
	kit.cylinder(1.1, 1.25, 0.25, Vector3.UP * 0.25, STONE, Vector3.ZERO, 8)
	_stones(kit, 6, false, STONE if tier == 1 else PALE_STONE)
	var lift := 0.5 if tier == 1 else 1.3
	if tier == 2:
		kit.cylinder(0.5, 0.75, 0.9, Vector3.UP * 0.5, PALE_STONE, Vector3.ZERO, 6)
		for i in 6:
			var at := Vector3(0, 2.55, 1.45).rotated(Vector3.UP, TAU * (i + 0.5) / 6.0)
			kit.box(Vector3(1.5, 0.28, 0.4), at, PALE_STONE.lightened(0.1), Vector3(0, 60.0 * (i + 0.5), 0))
	kit.cylinder(0.42, 0.05, 1.5, Vector3.UP * lift, CRYSTAL, Vector3.ZERO, 5)
	kit.cone(0.42, 1.6, Vector3.UP * (lift + 1.5), CRYSTAL.lightened(0.25), Vector3.ZERO, 5)
	for side: float in [-1.0, 1.0]:
		_banner(kit, Vector3(1.6 * side, 0, 1.6), 2.4, 0.7)
	return kit


func _forgotten_shrine() -> Kit:
	var kit := Kit.new()
	kit.cylinder(1.75, 1.85, 0.25, Vector3.ZERO, MOSSY_STONE.darkened(0.2), Vector3.ZERO, 8)
	_stones(kit, 7, true, MOSSY_STONE)
	kit.cylinder(0.5, 0.7, 0.8, Vector3.UP * 0.25, MOSSY_STONE, Vector3.ZERO, 6)
	kit.cone(0.4, 1.9, Vector3.UP * 1.0, Color("7a62ad"), Vector3(7, 0, 9), 5)
	kit.box(Vector3(1.0, 0.06, 0.7), Vector3(0, 0.27, 1.0), Kit.team(1.0))
	return kit


## Only seen while it is being built, and on its button.
func _road() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(2.0, 0.08, 2.0), Vector3.ZERO, DARK_STONE)
	for x in 4:
		for z in 4:
			var shade := STONE.lightened(0.05 * ((x * 3 + z * 5) % 4))
			kit.box(Vector3(0.42, 0.14, 0.42), Vector3(-0.75 + 0.5 * x, 0, -0.75 + 0.5 * z), shade, Vector3(0, 7 * ((x + z * 2) % 3) - 7, 0))
	return kit


## A heap of earth, with what it takes to move it.
func _earthwork() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.7, 1.5, 0.7, Vector3(-0.3, 0, -0.2), EARTH, Vector3.ZERO, 9)
	kit.cylinder(0.3, 0.9, 0.45, Vector3(0.95, 0, 0.75), EARTH.lightened(0.08), Vector3.ZERO, 7)
	for at: Vector2 in [Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(-1.8, 1.8), Vector2(1.8, 1.8)]:
		kit.box(Vector3(0.12, 0.8, 0.12), Vector3(at.x, 0, at.y), LIGHT_WOOD)
	kit.rod(Vector3(-0.2, 0.55, 0.1), Vector3(0.5, 1.75, 0.3), 0.05, LIGHT_WOOD)
	kit.box(Vector3(0.3, 0.4, 0.06), Vector3(-0.25, 0.4, 0.08), IRON, Vector3(0, 0, -25))
	return kit


func _lumber_yard() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(3.6, 0.15, 1.7), Vector3.ZERO, DARK_WOOD)
	for x: float in [-1.7, -0.1]:
		for z: float in [-0.75, 0.75]:
			kit.box(Vector3(0.15, 1.3, 0.15), Vector3(x, 0, z), DARK_WOOD)
	kit.box(Vector3(1.7, 1.1, 0.12), Vector3(-0.9, 0.1, -0.75), WOOD)
	kit.within(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-0.9, 0, 0)))
	kit.roof(Vector3(1.9, 0.75, 2.0), Vector3.UP * 1.3, Kit.team(0.8))
	kit.within(Transform3D.IDENTITY)
	for row in 3:
		for i in 3 - row:
			kit.cylinder(0.2, 0.2, 1.4, Vector3(0.55 + 0.42 * i + 0.21 * row, 0.35 + 0.36 * row, 0.7), LIGHT_WOOD, Vector3(-90, 0, 0))
	kit.box(Vector3(0.6, 0.55, 0.6), Vector3(-1.3, 0.15, 0.1), LIGHT_WOOD)
	kit.cylinder(0.26, 0.24, 0.6, Vector3(-0.55, 0.15, 0.2), WOOD)
	return kit


## A window with light behind it.
func _window(kit: Kit, at: Vector3, turn := 0.0) -> void:
	kit.box(Vector3(0.42, 0.46, 0.08), at - Vector3.UP * 0.05, DARK_WOOD, Vector3(0, turn, 0))
	kit.box(Vector3(0.3, 0.34, 0.12), at, EMBER, Vector3(0, turn, 0))


## How the homes of each people look when several stand in a row: walls, their frame, the roof, how high it is, and
## how wide the doors are.
const ROWS: Dictionary[String, Array] = {
	"vikingr_": [Color("5b4433"), WOOD, THATCH, 1.9, 0.6],
	"elves_": [],
	"dwarves_": [],
	"orcs_": [],
	"goblins_": [],
}


## Part of a duplex or a longhouse along x, one to each home, with its doors towards z. See [method _gateway] for
## [param goes_on].
func _row_house(people: String, tier: int, goes_on: int) -> Kit:
	match people:
		"goblins_": return _row_mounds(tier, goes_on)
		"dwarves_": return _row_rocks(tier, goes_on)
		"orcs_": return _row_huts(tier, goes_on)
		"elves_": return _row_trees(tier, goes_on)
	var kit := Kit.new()
	var style := ROWS[people]
	var high := 1.45 if tier == 1 else 2.35
	var deep := 2.7
	var left := -2.0 if goes_on & 1 else -1.7
	var right := 2.0 if goes_on & 2 else 1.7
	var wide := right - left
	var middle := (left + right) / 2.0
	kit.box(Vector3(wide, 0.3, deep + 0.25), Vector3(middle, 0, 0), DARK_STONE)
	kit.box(Vector3(wide, high, deep), Vector3(middle, 0.1, 0), style[0])
	kit.within(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(middle, 0, 0)))
	kit.roof(Vector3(deep + 0.8, style[3], wide + (0.3 if goes_on != 3 else 0.0)), Vector3.UP * (high + 0.1), style[2])
	kit.within(Transform3D.IDENTITY)
	kit.box(Vector3(wide, 0.12, 0.16), Vector3(middle, high + 0.02 + style[3], 0), style[1])
	for z: float in [-1.0, 1.0]:
		for x: float in [left, left + wide / 2.0, right]:
			kit.box(Vector3(0.18, high, 0.18), Vector3(x, 0.1, z * deep / 2.0), style[1])
		kit.box(Vector3(wide, 0.14, 0.12), Vector3(middle, high * 0.62 if tier == 1 else high * 0.5, z * (deep / 2.0 + 0.02)), style[1])
	for side in 2:
		if not goes_on & 1 << side:
			_window(kit, Vector3(right if side else left, 0.7, 0), 90.0)
			kit.box(Vector3(0.06, 0.5, 0.7), Vector3((right if side else left) + 0.02 * (side * 2 - 1), high - 0.15, 0), Kit.team(1.0))
	var front := deep / 2.0
	_door(kit, Vector3(-0.75, 0.1, front + 0.02), style[4], 1.0)
	kit.box(Vector3(0.95, 0.1, 0.55), Vector3(-0.75, 1.26, front + 0.22), Kit.team(1.0), Vector3(18, 0, 0))
	_window(kit, Vector3(0.75, 0.6, front))
	_window(kit, Vector3(-0.75, 0.6, -front))
	if tier == 2:
		for x: float in [-0.75, 0.75]:
			_window(kit, Vector3(x, 1.65, front))
			_window(kit, Vector3(x, 1.65, -front))
	kit.box(Vector3(0.45, high + 1.1 + style[3] * 0.6, 0.45), Vector3(0.95, 0.1, -0.6), DARK_STONE)
	return kit


## A low hall under a roof of turf.
func _vikingr_house(tier: int) -> Kit:
	var kit := Kit.new()
	var size := Vector3(2.0, 0.9 + 0.3 * tier, 2.6 + 0.3 * tier)
	kit.box(Vector3(size.z + 0.3, 0.25, size.x + 0.3), Vector3.ZERO, STONE)
	kit.within(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	_hall(kit, size, Vector3.UP * 0.1, DARK_WOOD.lightened(0.1), THATCH, 1.3 + 0.2 * tier)
	kit.within(Transform3D.IDENTITY)
	_door(kit, Vector3(-0.45, 0.1, size.x / 2.0 + 0.02), 0.55, 0.85)
	kit.cylinder(0.26, 0.26, 0.08, Vector3(0.35, 0.75, size.x / 2.0 + 0.06), Kit.team(1.15), Vector3(90, 0, 0), 8)
	kit.cylinder(0.08, 0.08, 0.12, Vector3(0.35, 0.75, size.x / 2.0 + 0.08), STEEL, Vector3(90, 0, 0), 6)
	_window(kit, Vector3(0.95, 0.5, size.x / 2.0))
	kit.box(Vector3(0.4, 0.35, 0.4), Vector3(0.4, size.y + 1.1 + 0.2 * tier, 0), DARK_STONE)
	return kit


## A tree that was asked to grow hollow, with a door between its roots.
func _elves_house(tier: int) -> Kit:
	var kit := Kit.new()
	kit.cylinder(1.45, 1.6, 0.15, Vector3.ZERO, MOSSY_STONE, Vector3.ZERO, 10)
	_hollow_tree(kit, Vector3(0, 0.05, -0.1), 0.88, 1.9 + 1.0 * (tier - 1), tier)
	if tier == 2:
		kit.cylinder(1.22, 0.95, 0.14, Vector3(0, 1.75, -0.1), PALE_STONE.lightened(0.1), Vector3.ZERO, 11)
		kit.cylinder(1.24, 1.24, 0.09, Vector3(0, 2.1, -0.1), Kit.team(0.95), Vector3.ZERO, 11)
		for i in 9:
			kit.box(Vector3(0.05, 0.3, 0.05), Vector3(sin(TAU * i / 9.0) * 1.18, 1.85, cos(TAU * i / 9.0) * 1.18 - 0.1), WHITE)
	return kit


func _hollow_tree(kit: Kit, at: Vector3, girth: float, trunk: float, luck: int) -> void:
	var bark := ELDER_BARK.darkened(0.04 * (luck % 3))
	var leaves := Color("6f9a56")
	kit.within(Transform3D(Basis.IDENTITY, at))
	kit.cylinder(girth * 0.95, girth * 1.3, 0.6, Vector3.ZERO, bark.darkened(0.1), Vector3.ZERO, 9)
	kit.cylinder(girth * 0.72, girth * 0.95, trunk - 0.5, Vector3.UP * 0.6, bark, Vector3(0, 20, 0), 9)
	for i in 7:
		var angle := TAU * (i + 0.5) / 7.0
		if absf(angle_difference(angle, 0.0)) < 0.5:
			continue
		var out := Vector3(sin(angle), 0, cos(angle))
		kit.rod(out * girth * 0.85 + Vector3.UP * 0.95, out * girth * 1.65 + Vector3.UP * 0.08, 0.17, bark.darkened(0.08), 5)
	for i in 5:
		var angle := TAU * i / 5.0 + luck
		var out := Vector3(sin(angle), 0, cos(angle)) * girth
		kit.rod(out * 0.5 + Vector3.UP * (trunk - 0.4), out * 1.0 + Vector3.UP * (trunk + 0.35), 0.13, bark, 5)
		kit.ball(0.85 + 0.06 * (i % 2), out * 1.02 + Vector3.UP * (trunk + 0.05 + 0.18 * (i % 3)), leaves.darkened(0.07 * ((i + luck) % 3)), 0.8)
	kit.ball(1.15, Vector3.UP * (trunk + 0.45), leaves.lightened(0.1), 0.95)
	_door(kit, Vector3(0, 0.08, girth * 1.2), 0.5, 0.95)
	for side: float in [-1.0, 1.0]:
		kit.rod(Vector3(0.45 * side, 0, girth * 1.32), Vector3(0.32 * side, 1.0, girth * 1.15), 0.09, bark.lightened(0.1), 5)
		kit.rod(Vector3(0.32 * side, 1.0, girth * 1.15), Vector3(0, 1.35, girth * 0.98), 0.08, bark.lightened(0.1), 5)
		kit.box(Vector3(0.26, 0.38, 0.14), Vector3(0.62 * girth * side, 0.95 + 0.25 * (side + 1.0), 0.66 * girth), EMBER, Vector3(0, 43 * side, 0))
		if trunk > 2.5:
			kit.box(Vector3(0.24, 0.4, 0.14), Vector3(0.5 * girth * side, 2.25, 0.62 * girth), EMBER, Vector3(0, 40 * side, 0))
	kit.box(Vector3(0.3, 0.55, 0.04), Vector3(0, 1.42, girth * 0.98), Kit.team(1.0), Vector3(-6, 0, 0))
	kit.within(Transform3D.IDENTITY)


## Trees that have grown together. What is between them is woven out of branches.
func _row_trees(tier: int, goes_on: int) -> Kit:
	var kit := Kit.new()
	var left := -2.0 if goes_on & 1 else -1.6
	var right := 2.0 if goes_on & 2 else 1.6
	var wide := right - left
	var middle := (left + right) / 2.0
	var high := 1.35 if tier == 1 else 2.2
	kit.box(Vector3(wide, 0.15, 2.8), Vector3(middle, 0, 0), MOSSY_STONE)
	kit.box(Vector3(wide, high, 1.5), Vector3(middle, 0.1, -0.15), WHITE.darkened(0.06))
	for i in 6:
		var x := left + wide * i / 5.0
		for z: float in [-0.92, 0.62]:
			kit.rod(Vector3(x, 0.1, z), Vector3(clampf(x + (0.3 if i % 2 else -0.3), left, right), high + 0.15, z), 0.08, ELDER_BARK, 5)
	kit.within(Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(left, high, -0.15)))
	kit.cylinder(0.98, 0.98, wide, Vector3.ZERO, Color("6f9a56").darkened(0.08), Vector3(0, 22.5, 0), 8)
	kit.within(Transform3D.IDENTITY)
	for x: float in [1.05, -1.4]:
		kit.box(Vector3(0.3, 0.45, 0.1), Vector3(x, 0.65, 0.6), EMBER)
		if tier == 2:
			kit.box(Vector3(0.3, 0.45, 0.1), Vector3(x, 1.55, 0.6), EMBER)
	_hollow_tree(kit, Vector3(-0.2, 0.05, -0.1), 0.8, high + 0.55, goes_on + tier)
	return kit


## A rock with a round door in it. The chimney gives away that somebody is at home.
func _dwarves_house(tier: int) -> Kit:
	var kit := Kit.new()
	_crag(kit, Vector3(-0.1, 0, -0.35), 1.45, 1.7 + 0.8 * (tier - 1), 2)
	_crag(kit, Vector3(0.95, 0, -0.55), 0.8, 1.2 + 0.5 * (tier - 1), 5)
	_burrow_front(kit, Vector3(-0.1, 0, 0.95), tier)
	_chimney(kit, Vector3(0.75, 0, -0.5), 2.3 + 0.9 * (tier - 1), 0.24)
	if tier == 2:
		kit.box(Vector3(0.8, 0.6, 0.6), Vector3(1.15, 0, 0.95), WOOD)
		kit.ball(0.2, Vector3(1.0, 0.55, 0.95), ORE, 0.8)
		kit.ball(0.2, Vector3(1.32, 0.55, 0.9), GOLD, 0.8)
	return kit


## Rock in steps, each turned against the one below. [param luck] makes each one different.
func _crag(kit: Kit, at: Vector3, wide: float, high: float, luck: int, snow := false) -> void:
	var rock := CRAG.lightened(0.025 * (luck % 3))
	var steps := 4
	var below := wide
	for i in steps:
		var next: float = wide * [0.84, 0.6, 0.32, 0.03][i]
		var turned := mini(i, 2) # The peak goes on where the rock below it ends.
		var aside := Vector3(sin(luck * 2.1 + turned * 1.7), 0, cos(luck * 1.3 + turned * 2.3)) * wide * 0.07 * turned
		var color := rock.lightened(0.03 * ((i + luck) % 3)) if not snow or i < 3 else SNOW
		kit.cylinder(next, below, high * [0.26, 0.26, 0.26, 0.22][i] + 0.04, at + aside + Vector3.UP * high * [0.0, 0.26, 0.52, 0.78][i], color, Vector3(0, luck * 37 + turned * 29, 0), 7)
		below = next * 0.98
	for i in 5:
		var angle := TAU * i / 5.0 + luck
		kit.box(Vector3(0.34, 0.3, 0.3) * wide * 0.7, at + Vector3(sin(angle), 0, cos(angle)) * wide * 0.92, rock.darkened(0.1 * (i % 2)), Vector3(8 * (i % 3), luck * 20 + i * 47, 10))


## Cut stone in front of the rock, with a door like a wheel.
func _burrow_front(kit: Kit, at: Vector3, tier: int) -> void:
	kit.box(Vector3(1.75, 1.45, 0.5), at, STONE)
	kit.box(Vector3(1.95, 0.2, 0.62), at + Vector3.UP * 1.45, PALE_STONE)
	kit.box(Vector3(1.8, 0.1, 0.54), at + Vector3.UP * 1.3, Kit.team(1.0))
	kit.cylinder(0.56, 0.56, 0.1, at + Vector3(-0.2, 0.65, 0.22), PALE_STONE, Vector3(90, 0, 0), 12)
	kit.cylinder(0.46, 0.46, 0.12, at + Vector3(-0.2, 0.65, 0.24), DARK_WOOD, Vector3(90, 0, 0), 12)
	kit.box(Vector3(0.9, 0.06, 0.04), at + Vector3(-0.2, 0.62, 0.36), DARK_IRON)
	kit.ball(0.05, at + Vector3(0.08, 0.6, 0.38), GOLD, 1.0)
	_window(kit, at + Vector3(0.6, 0.55, 0.25))
	if tier == 2:
		kit.box(Vector3(1.4, 0.95, 0.4), at + Vector3(0, 1.62, -0.2), STONE)
		kit.box(Vector3(1.55, 0.16, 0.5), at + Vector3(0, 2.55, -0.2), PALE_STONE)
		for x: float in [-0.35, 0.35]:
			_window(kit, at + Vector3(x, 1.9, 0.0))


func _chimney(kit: Kit, at: Vector3, high: float, wide: float) -> void:
	kit.cylinder(wide * 0.8, wide, high, at, DARK_STONE.darkened(0.15), Vector3.ZERO, 7)
	kit.cylinder(wide * 0.98, wide * 0.98, 0.14, at + Vector3.UP * high, IRON, Vector3.ZERO, 7)
	kit.cylinder(wide * 0.6, wide * 0.6, 0.05, at + Vector3.UP * (high + 0.13), EMBER, Vector3.ZERO, 7)


## A ridge with several doors.
func _row_rocks(tier: int, goes_on: int) -> Kit:
	var kit := Kit.new()
	var left := -2.0 if goes_on & 1 else -1.5
	var right := 2.0 if goes_on & 2 else 1.5
	var high := 1.45 if tier == 1 else 2.35
	kit.box(Vector3(right - left, 0.2, 2.8), Vector3((left + right) / 2.0, 0, 0), DARK_STONE)
	kit.within(Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(left, 0.1, -0.35)))
	kit.cylinder(high if tier == 1 else 1.45, high if tier == 1 else 1.45, right - left, Vector3(0.0 if tier == 1 else -0.7, 0, 0), CRAG, Vector3(0, 22.5, 0), 8)
	kit.within(Transform3D.IDENTITY)
	_crag(kit, Vector3(-0.7, 0.05, -0.45), 1.15, high + 0.75, goes_on + 1)
	_crag(kit, Vector3(0.85, 0.05, -0.5), 1.0, high + 0.35, goes_on + 4)
	_burrow_front(kit, Vector3(-0.35, 0.05, 0.98), tier)
	_chimney(kit, Vector3(0.95, 0, -0.45), high + 1.0, 0.24)
	return kit


## A squat round hut: rough logs, a domed roof of hides that is held down with bones, and tusks around the door.
func _orcs_house(tier: int) -> Kit:
	var kit := Kit.new()
	kit.cylinder(1.6, 1.7, 0.2, Vector3.ZERO, DARK_STONE, Vector3.ZERO, 9)
	_hut(kit, Vector3(0, 0.1, -0.1), 1.38, 0.95 + 0.4 * (tier - 1), 1.15 + 0.15 * tier, tier)
	if tier == 2:
		kit.box(Vector3(0.1, 1.9, 0.1), Vector3(-1.45, 0, 1.0), DARK_WOOD)
		kit.box(Vector3(0.05, 0.8, 0.6), Vector3(-1.45, 0.9, 0.68), Kit.team(0.95))
		_horns(kit, Vector3(0, 2.75, -0.1), 0.16, 1.5)
	return kit


## [param luck] makes each one a little different.
func _hut(kit: Kit, at: Vector3, radius: float, walls: float, dome: float, luck: int) -> void:
	kit.cylinder(radius * 0.93, radius * 0.95, walls, at, CLAY.darkened(0.3), Vector3.ZERO, 12)
	var logs := 14
	for i in logs:
		var angle := TAU * (i + 0.5) / logs
		if absf(angle_difference(angle, 0.0)) < 0.36:
			continue
		kit.cylinder(0.1, 0.13, walls + 0.12 * ((i * 5 + luck) % 3), at + Vector3(sin(angle), 0, cos(angle)) * radius,
				WOOD.darkened(0.08 * ((i + luck) % 3)), Vector3(cos(angle) * -4, 0, sin(angle) * 4), 5)
	# Hides, one lapped over the next.
	var hides := 9
	for i in hides:
		var hide := func(u: float, v: float) -> Vector3:
			var turn := (u - 0.5) * TAU / hides * 1.12
			var up := (1.0 - v) * PI / 2.0
			var out := (radius + 0.32) * pow(cos(up), 0.8) + 0.05 * u - 0.07 * sin(PI * u) * v
			return Vector3(sin(turn) * out, sin(up) * dome - 0.16 * v * sin(PI * u), cos(turn) * out)
		kit.within(Transform3D(Basis(Vector3.UP, TAU * i / hides), at + Vector3.UP * walls))
		kit.cloth(hide, 3, 5, LEATHER.lightened(0.08 + 0.1 * ((i * 4 + luck) % 4)), Vector3(0, 0.7, 1))
	# Ribs over the roof keep the wind from taking it.
	for i in 5:
		var angle := TAU * (i + 0.5) / 5.0
		kit.within(Transform3D(Basis(Vector3.UP, angle), at + Vector3.UP * walls))
		var last := Vector3(0, dome + 0.12, 0.1)
		for j in 3:
			var up := PI / 2.0 * (1.0 - (j + 1) / 3.0)
			var next := Vector3(0, sin(up) * dome + 0.05, cos(up) * (radius + 0.36))
			kit.rod(last, next, 0.055, WHITE.darkened(0.12), 4)
			last = next
	kit.within(Transform3D(Basis.IDENTITY, at))
	kit.cylinder(0.24, 0.3, 0.16, Vector3.UP * (walls + dome - 0.02), DARK_WOOD, Vector3.ZERO, 7)
	kit.box(Vector3(0.9, 0.95, 0.5), Vector3(0, 0, radius - 0.12), DARK_WOOD)
	kit.box(Vector3(0.6, 0.8, 0.06), Vector3(0, 0, radius + 0.13), HOLLOW)
	kit.box(Vector3(1.05, 0.14, 0.62), Vector3(0, 0.93, radius - 0.08), WOOD)
	kit.box(Vector3(0.3, 0.26, 0.26), Vector3(0, 1.05, radius + 0.1), WHITE)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.07, 0.03), Vector3(0.07 * side, 1.18, radius + 0.24), HOLLOW)
		kit.cone(0.1, 1.15, Vector3(0.6 * side, 0, radius + 0.16), WHITE, Vector3(0, 0, 15 * side), 5)
		kit.box(Vector3(0.24, 0.45, 0.05), Vector3(radius * 0.72 * side, walls * 0.42, radius * 0.72), Kit.team(1.0), Vector3(0, 45 * side, 0))
	kit.within(Transform3D.IDENTITY)


## Huts that have grown into one, with a long roof of hides between them.
func _row_huts(tier: int, goes_on: int) -> Kit:
	var kit := Kit.new()
	var left := -2.0 if goes_on & 1 else -1.6
	var right := 2.0 if goes_on & 2 else 1.6
	var wide := right - left
	var middle := (left + right) / 2.0
	var walls := 0.95 + 0.4 * (tier - 1)
	kit.box(Vector3(wide, 0.2, 2.9), Vector3(middle, 0, 0), DARK_STONE)
	kit.box(Vector3(wide, walls + 0.1, 1.9), Vector3(middle, 0.1, -0.1), CLAY.darkened(0.3))
	var steps := 8
	for i in steps:
		var x := left + wide * (i + 0.5) / steps
		for z: float in [-1.06, 0.86]:
			kit.cylinder(0.11, 0.13, walls + 0.1, Vector3(x, 0.1, z), WOOD.darkened(0.08 * (i % 3)), Vector3.ZERO, 5)
	for i in 4:
		var hide := func(u: float, v: float) -> Vector3:
			var around := (v - 0.5) * PI
			return Vector3(left + wide * (i + u) / 4.0, walls + cos(around) * 0.95 - 0.06 * sin(PI * u), -0.1 + sin(around) * 1.25)
		kit.cloth(hide, 3, 8, LEATHER.lightened(0.08 + 0.1 * (i * 3 % 4)), Vector3(0, 1, 0.2))
	_hut(kit, Vector3(-0.35, 0.1, -0.05), 1.3, walls, 1.15 + 0.15 * tier, goes_on + tier)
	return kit


func _goblins_house(tier: int) -> Kit:
	var kit := Kit.new()
	kit.cylinder(1.25, 1.3, 0.2, Vector3.ZERO, CLAY.darkened(0.25), Vector3.ZERO, 10)
	_mound(kit, Vector3(-0.1, 0.05, -0.15), 1.02, 2.2 if tier == 1 else 3.1, 3 + tier)
	_mound(kit, Vector3(0.75, 0.05, 0.35), 0.5, 1.2 if tier == 1 else 1.9, 6)
	if tier == 2:
		_mound(kit, Vector3(-0.75, 0.05, -0.75), 0.48, 1.9, 9)
	_burrow(kit, Vector3(-0.25, 0.1, 0.8), 0.52, 0.8)
	kit.rod(Vector3(-1.05, 0, 0.95), Vector3(-1.15, 1.5, 0.95), 0.04, DARK_WOOD)
	return kit.box(Vector3(0.05, 0.6, 0.45), Vector3(-1.13, 0.85, 0.72), Kit.team(1.0), Vector3(0, 0, 4))


## Mounds that have grown into one another, one to each home. See [method _row_house].
func _row_mounds(tier: int, goes_on: int) -> Kit:
	var kit := Kit.new()
	var left := -2.0 if goes_on & 1 else -1.6
	var right := 2.0 if goes_on & 2 else 1.6
	kit.box(Vector3(right - left, 0.25, 2.8), Vector3((left + right) / 2.0, 0, 0), CLAY.darkened(0.25))
	# The ridge between them has to meet the one next door.
	kit.within(Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(left, 0.1, 0)))
	kit.cylinder(1.0, 1.0, right - left, Vector3.ZERO, CLAY.darkened(0.06), Vector3(0, 22.5, 0), 8)
	kit.within(Transform3D.IDENTITY)
	_mound(kit, Vector3(-0.65, 0.05, -0.1), 1.2, 2.5 if tier == 1 else 3.5, goes_on + 2)
	_mound(kit, Vector3(0.85, 0.05, 0.05), 0.95, 1.9 if tier == 1 else 2.9, goes_on + 6)
	_burrow(kit, Vector3(-0.65, 0.1, 1.1), 0.52, 0.8)
	return kit.box(Vector3(0.45, 0.6, 0.05), Vector3(0.75, 0.75, 1.08), Kit.team(1.0), Vector3(-14, 0, 0))


func _village(tier: int) -> Kit:
	var kit := Kit.new()
	var walls := LIGHT_WOOD if tier == 1 else PALE_STONE
	var roof := THATCH if tier == 1 else SLATE
	kit.box(Vector3(5.4, 0.3, 4.4), Vector3(0, 0, -0.4), DARK_STONE)
	_hall(kit, Vector3(4.6, 1.9, 3.2), Vector3(0, 0.25, -0.6), walls, roof, 1.7)
	# A bell tower.
	kit.box(Vector3(1.2, 3.5 if tier == 1 else 4.3, 1.2), Vector3(-1.7, 0.25, 0.9), walls.darkened(0.1))
	var top := 3.75 if tier == 1 else 4.55
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			kit.box(Vector3(0.14, 0.8, 0.14), Vector3(-1.7 + x, top, 0.9 + z), DARK_WOOD)
	kit.cylinder(0.12, 0.26, 0.42, Vector3(-1.7, top + 0.25, 0.9), GOLD)
	kit.cylinder(0.0, 1.05, 1.0, Vector3(-1.7, top + 0.8, 0.9), Kit.team(0.9), Vector3(0, 45, 0), 4)
	_door(kit, Vector3(0.2, 0.3, 1.02), 0.8, 1.3)
	_window(kit, Vector3(1.4, 1.1, 1.0))
	_window(kit, Vector3(2.3, 1.1, -0.6), 90.0)
	_window(kit, Vector3(-2.3, 1.1, -0.9), 90.0)
	_banner(kit, Vector3(2.4, 0, 1.9), 3.2)
	# A well on the green.
	kit.cylinder(0.42, 0.42, 0.5, Vector3(1.0, 0, 2.2), STONE)
	kit.cylinder(0.3, 0.3, 0.04, Vector3(1.0, 0.5, 2.2), HOLLOW)
	return kit


func _old_mine() -> Kit:
	var kit := Kit.new()
	kit.ball(1.9, Vector3(-0.6, -0.9, -0.5), DARK_STONE, 0.85)
	kit.ball(1.2, Vector3(1.3, -0.5, -0.6), STONE, 0.8)
	kit.ball(0.7, Vector3(-2.1, -0.2, 0.7), STONE, 0.8)
	kit.box(Vector3(1.6, 1.4, 0.8), Vector3(-0.4, 0, 0.9), DARK_STONE)
	_door(kit, Vector3(-0.4, 0, 1.3), 1.0, 1.15)
	kit.box(Vector3(1.7, 0.2, 0.3), Vector3(-0.4, 1.3, 1.35), WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.07, 1.2), Vector3(-0.4 + 0.25 * side, 0, 1.4), IRON)
	kit.box(Vector3(0.75, 0.45, 0.6), Vector3(1.4, 0.2, 1.2), DARK_WOOD, Vector3(0, 25, 0))
	kit.ball(0.3, Vector3(1.4, 0.45, 1.2), ORE, 0.7)
	for i in 4:
		kit.cone(0.16, 0.5, Vector3(-1.6 + 0.9 * i, 0.9 + 0.3 * (i % 2), 0.3 - 0.2 * i), ORE, Vector3(25, 40 * i, 20), 4)
	_banner(kit, Vector3(2.5, 0, 1.4), 2.4, 0.7)
	return kit


## A shaft into a heap of rock, with a wheel over it.
func _mine(tier: int) -> Kit:
	var kit := Kit.new()
	kit.ball(1.5, Vector3(-0.2, -0.6, -0.7), DARK_STONE, 0.95)
	kit.ball(0.9, Vector3(1.1, -0.3, -0.9), STONE, 0.8)
	kit.box(Vector3(1.3, 1.25, 0.7), Vector3(-0.3, 0, 0.35), DARK_STONE)
	_door(kit, Vector3(-0.3, 0, 0.7), 0.85, 1.05)
	kit.box(Vector3(1.4, 0.18, 0.25), Vector3(-0.3, 1.2, 0.72), WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.06, 0.06, 1.1), Vector3(-0.3 + 0.2 * side, 0, 1.3), IRON)
		kit.box(Vector3(0.12, 2.6 if tier == 1 else 3.6, 0.12), Vector3(-0.3 + 0.55 * side, 0.2, -0.3), DARK_WOOD, Vector3(0, 0, 7 * side))
	kit.box(Vector3(1.0, 0.14, 0.14), Vector3(-0.3, 2.7 if tier == 1 else 3.7, -0.3), DARK_WOOD)
	kit.cylinder(0.42, 0.42, 0.1, Vector3(-0.3, 2.4 if tier == 1 else 3.4, -0.24), LIGHT_WOOD, Vector3(90, 0, 0), 8)
	kit.box(Vector3(0.6, 0.4, 0.5), Vector3(1.05, 0.15, 1.1), DARK_WOOD, Vector3(0, 25, 0))
	kit.ball(0.27, Vector3(1.05, 0.5, 1.1), ORE, 0.7)
	for i in 3:
		kit.cone(0.14, 0.45, Vector3(-1.3 + 0.75 * i, 0.55 + 0.25 * (i % 2), -0.1 - 0.2 * i), ORE.lightened(0.15), Vector3(25, 40 * i, 20), 4)
	if tier == 2:
		kit.box(Vector3(1.1, 1.0, 1.0), Vector3(-1.2, 0, 1.1), WOOD)
		kit.box(Vector3(1.3, 0.14, 1.2), Vector3(-1.2, 1.0, 1.1), SLATE)
	_banner(kit, Vector3(1.65, 0, -0.2), 2.3, 0.6)
	return kit


## A shed at the water with a boat under its roof and a jetty along +z, which stands on posts.
func _boathouse(tier: int) -> Kit:
	var kit := Kit.new()
	var roof := THATCH if tier == 1 else SLATE
	for x: float in [-1.0, 1.0]:
		for z: float in [-2.4, -0.7, 1.0]:
			kit.box(Vector3(0.22, 4.9, 0.22), Vector3(-0.9 + 1.55 * x, -2.4, z), DARK_WOOD)
		kit.box(Vector3(0.12, 1.5, 3.4), Vector3(-0.9 + 1.55 * x, 0.6, -0.7), WOOD)
	kit.box(Vector3(3.1, 3.0, 0.14), Vector3(-0.9, -0.5, -2.45), WOOD)
	kit.box(Vector3(3.3, 0.7, 3.7), Vector3(-0.9, -0.45, -0.7), LIGHT_WOOD.darkened(0.15))
	kit.roof(Vector3(4.0, 1.7, 4.4), Vector3(-0.9, 2.45, -0.7), roof)
	kit.box(Vector3(0.9, 0.6, 0.06), Vector3(-0.9, 2.6, 1.45), Kit.team(1.1))
	for i in 2:
		kit.box(Vector3(0.8 - 0.35 * i, 0.3, 2.6 - 0.5 * i), Vector3(-0.9, 0.3 + 0.28 * i, -0.4), WOOD if i == 0 else Kit.team(0.8))
	# The jetty.
	for i in 11:
		kit.box(Vector3(1.5, 0.12, 0.6), Vector3(1.6, 0.2, -1.3 + i * 0.66), LIGHT_WOOD if i % 2 == 0 else WOOD)
	for i in 4:
		for side: float in [-1.0, 1.0]:
			kit.cylinder(0.1, 0.11, 3.6, Vector3(1.6 + 0.72 * side, -2.9, -1.2 + i * 2.1), DARK_WOOD, Vector3.ZERO, 5)
	kit.box(Vector3(0.5, 0.5, 0.5), Vector3(1.9, 0.32, -0.6), LEATHER)
	kit.cylinder(0.24, 0.24, 0.5, Vector3(1.3, 0.32, 0.5), LIGHT_WOOD, Vector3.ZERO, 7)
	kit.cylinder(0.06, 0.06, 1.0, Vector3(2.32, 0.3, 5.1), DARK_WOOD, Vector3.ZERO, 4)
	kit.box(Vector3(0.24, 0.3, 0.24), Vector3(2.32, 1.25, 5.1), EMBER)
	# Nets hung up to dry.
	for z: float in [-2.6, -1.6]:
		kit.box(Vector3(0.09, 1.7, 0.09), Vector3(2.5, 0.2, z), DARK_WOOD)
	kit.box(Vector3(0.05, 1.0, 1.0), Vector3(2.5, 0.8, -2.1), CLOTH.darkened(0.25))
	if tier == 2:
		# A crane, and the ribs of something large.
		kit.box(Vector3(0.28, 5.4, 0.28), Vector3(0.95, -0.4, 1.7), DARK_WOOD)
		kit.box(Vector3(0.2, 0.2, 3.2), Vector3(0.95, 4.7, 2.6), WOOD, Vector3(14, 0, 0))
		kit.box(Vector3(0.05, 2.0, 0.05), Vector3(0.95, 3.0, 4.0), CLOTH)
		kit.box(Vector3(0.6, 0.4, 0.9), Vector3(0.95, 2.6, 4.0), LIGHT_WOOD)
		kit.box(Vector3(3.3, 0.9, 0.2), Vector3(-0.9, 0.2, -2.6), PALE_STONE)
		_banner(kit, Vector3(-2.7, 0, 1.5), 4.2, 0.9)
	return kit


## A log cabin with hides and antlers.
const CANVAS := Color("c9bd9f")
const ROPE := Color("a8956c")


## A ridge tent, open towards +z. It hangs between two poles, and ropes and pegs hold it down.
func _tent(kit: Kit, at: Vector3, turn: float, size: Vector3, color: Color) -> void:
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	kit.within(frame)
	var half := size / 2.0
	var ridge := func(u: float) -> Vector3: return Vector3(0, size.y - 0.09 * size.y * 4.0 * u * (1.0 - u), lerpf(-half.z, half.z, u))
	for side: float in [-1.0, 1.0]:
		# Hangs inwards between ridge and ground, and is pulled down to the pegs.
		var slope := func(u: float, v: float) -> Vector3:
			var top: Vector3 = ridge.call(u)
			var belly := sin(PI * v) * (0.05 + 0.07 * sin(PI * u)) * size.x
			var hem := absf(sin(u * PI * 3.0)) * pow(v, 5.0) * 0.1
			return Vector3(side * (half.x * v - belly * 0.7), top.y * (1.0 - v) - belly * 0.35 + hem, top.z)
		kit.cloth(slope, 9, 5, color, Vector3(side, 0.8, 0))
		# The back, and a flap of the front that is tied open.
		var back := func(u: float, v: float) -> Vector3:
			return Vector3(side * half.x * v * u, size.y * (1.0 - v), -half.z - 0.1 * sin(PI * v) * sin(PI * u * 0.5))
		kit.cloth(back, 3, 4, color, Vector3.FORWARD)
		var flap := func(u: float, v: float) -> Vector3:
			var open := lerpf(1.0, 0.62 - 0.22 * sin(PI * v), u)
			return Vector3(side * half.x * v * open, size.y * (1.0 - v) + 0.02, half.z + 0.22 * u * sin(PI * v * 0.8))
		kit.cloth(flap, 3, 5, color, Vector3.BACK)
		for i in 4:
			var z := lerpf(-half.z, half.z, i / 3.0)
			var peg := Vector3(side * (half.x + 0.34), 0, z * 1.08)
			kit.rod(Vector3(side * half.x * 0.86, size.y * 0.13, z), peg, 0.012, ROPE, 3)
			kit.box(Vector3(0.05, 0.16, 0.05), peg, DARK_WOOD, Vector3(0, 0, -20 * side))
	for end: float in [-1.0, 1.0]:
		var pole := Vector3(0, 0, end * half.z)
		kit.rod(pole, pole + Vector3.UP * (size.y + 0.2), 0.045, WOOD, 5)
		var peg := Vector3(0, 0, end * (half.z + size.y * 0.75))
		kit.rod(pole + Vector3.UP * (size.y + 0.02), peg, 0.014, ROPE, 3)
		kit.box(Vector3(0.05, 0.16, 0.05), peg, DARK_WOOD, Vector3(20 * end, 0, 0))
	# What one sees inside: trodden ground and somebody's bed.
	kit.box(Vector3(size.x * 0.84, 0.03, size.z * 0.94), Vector3.ZERO, EARTH.darkened(0.45))
	kit.box(Vector3(size.x * 0.26, 0.12, size.z * 0.66), Vector3(-size.x * 0.2, 0.02, -0.05), FUR)
	kit.cylinder(0.1, 0.1, size.x * 0.24, Vector3(-size.x * 0.32, 0.17, -half.z * 0.55), CLOTH, Vector3(0, 0, -90), 6)
	kit.within(Transform3D.IDENTITY)


## A round tent for whoever is in charge, open towards +z: low walls, a steep roof around one pole, and a scalloped edge in
## the owner's colour.
func _pavilion(kit: Kit, at: Vector3, turn: float, radius: float, height: float) -> void:
	const PANELS := 10
	var wall := height * 0.42
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	for i in PANELS:
		kit.within(frame * Transform3D(Basis(Vector3.UP, TAU * i / PANELS), Vector3.ZERO))
		var place := func(u: float, r: float, y: float) -> Vector3:
			var angle := (u - 0.5) * TAU / PANELS
			return Vector3(sin(angle) * r, y, cos(angle) * r)
		var roof := func(u: float, v: float) -> Vector3:
			var sag := sin(PI * u) * v * (1.0 - 0.5 * v) * 0.1
			return place.call(u, lerpf(0.05, radius * 1.1, v), wall + (height - wall) * (pow(1.0 - v, 1.35)) - sag)
		kit.cloth(roof, 4, 6, CANVAS if i % 2 else Kit.team(1.05), Vector3(0, 1, 0.7))
		var edge := func(u: float, v: float) -> Vector3:
			return place.call(u, radius * 1.1 + 0.02 * v, wall + 0.01 - v * (0.1 + 0.12 * sin(PI * u)) - sin(PI * u) * 0.05)
		kit.cloth(edge, 5, 1, Kit.team(0.8), Vector3.BACK)
		if i > 0:
			var side := func(u: float, v: float) -> Vector3:
				return place.call(u, radius * (1.0 + 0.06 * v) - 0.05 * sin(PI * u), wall * (1.0 - v))
			kit.cloth(side, 3, 2, CANVAS.darkened(0.06), Vector3.BACK)
		else: # The door, drawn aside to the left.
			var curtain := func(u: float, v: float) -> Vector3:
				return place.call(u * lerpf(0.55, 0.22, sin(PI * v * 0.6)), radius + 0.05 * sin(u * TAU * 2.0), wall * (1.0 - v))
			kit.cloth(curtain, 5, 3, Kit.team(0.8), Vector3.BACK)
		var post: Vector3 = place.call(1.0, radius, 0.0)
		kit.rod(post, post + Vector3.UP * wall, 0.03, WOOD, 4)
		var peg: Vector3 = place.call(1.0, radius * 1.1 + 0.45, 0.0)
		kit.rod(place.call(1.0, radius * 1.09, wall), peg, 0.012, ROPE, 3)
		kit.box(Vector3(0.05, 0.14, 0.05), peg, DARK_WOOD)
	kit.within(frame)
	kit.cylinder(radius * 0.96, radius * 0.96, 0.03, Vector3.ZERO, EARTH.darkened(0.45), Vector3.ZERO, PANELS)
	kit.cylinder(0.05, 0.06, height + 0.3, Vector3.ZERO, WOOD, Vector3.ZERO, 5)
	kit.ball(0.08, Vector3.UP * (height + 0.28), GOLD)
	var pennon := func(u: float, v: float) -> Vector3:
		return Vector3(0.03 + 0.6 * u, height + 0.28 - 0.26 * v * (1.0 - u) - 0.13 * u, 0.05 * sin(u * TAU))
	kit.cloth(pennon, 5, 1, Kit.team(1.15), Vector3.BACK)
	kit.within(Transform3D.IDENTITY)


## A cloth over a stall, from its high edge at the front down to the back, with a scalloped hem.
func _awning(kit: Kit, at: Vector3, size: Vector3, colors: Array[Color]) -> void:
	kit.within(Transform3D(Basis.IDENTITY, at))
	for i in colors.size():
		var top := func(u: float, v: float) -> Vector3:
			var x := (i + u) / colors.size()
			return Vector3((x - 0.5) * size.x, -size.y * v - 0.14 * sin(PI * v) * (0.55 + 0.45 * sin(PI * x)), (0.5 - v) * size.z)
		kit.cloth(top, 3, 5, colors[i], Vector3.UP)
		var hem := func(u: float, v: float) -> Vector3:
			return Vector3(((i + u) / colors.size() - 0.5) * size.x, -v * (0.08 + 0.12 * sin(PI * u)), size.z / 2.0 + 0.02 * v)
		kit.cloth(hem, 4, 1, colors[i], Vector3.BACK)
	kit.within(Transform3D.IDENTITY)


func _campfire(kit: Kit) -> void:
	for i in 9:
		var at := Vector3(0, 0, 0.56).rotated(Vector3.UP, TAU * i / 9.0)
		kit.box(Vector3(0.24 + 0.05 * (i % 3), 0.15 + 0.04 * (i % 2), 0.2), at, STONE.darkened(0.08 * (i % 3)), Vector3(6 * (i % 2), i * 40 + 9 * (i % 4), 5))
	kit.cylinder(0.46, 0.5, 0.05, Vector3.ZERO, HOLLOW, Vector3.ZERO, 8)
	for i in 5:
		kit.cylinder(0.045, 0.07, 0.8, Vector3(0, 0.04, 0.34).rotated(Vector3.UP, TAU * i / 5.0), DARK_WOOD.darkened(0.12 * (i % 2)), Vector3(-34 - 5 * (i % 2), i * 72, 0), 5)
	kit.cone(0.24, 0.6, Vector3(0, 0.08, 0), EMBER, Vector3.ZERO, 5)
	# A pot over it.
	for side: float in [-1.0, 1.0]:
		kit.rod(Vector3(0.78 * side, 0, 0.12), Vector3(0.7 * side, 1.12, 0), 0.03, WOOD)
	kit.rod(Vector3(-0.82, 1.08, 0), Vector3(0.82, 1.08, 0), 0.028, WOOD)
	kit.rod(Vector3(0, 0.95, 0), Vector3(0, 1.08, 0), 0.012, DARK_IRON, 3)
	kit.cylinder(0.17, 0.12, 0.2, Vector3(0, 0.76, 0), DARK_IRON, Vector3.ZERO, 8)


## A fire with a pot over it, two tents and logs to sit on.
func _camp() -> Kit:
	var kit := Kit.new()
	_campfire(kit)
	_tent(kit, Vector3(-1.25, 0, -0.85), 14, Vector3(1.45, 1.2, 1.7), Kit.team(0.95))
	_tent(kit, Vector3(1.25, 0, -0.85), -16, Vector3(1.45, 1.15, 1.7), CANVAS)
	kit.cylinder(0.14, 0.16, 1.1, Vector3(-0.55, 0.14, 1.25), WOOD, Vector3(0, 0, -90), 7)
	kit.cylinder(0.12, 0.14, 0.9, Vector3(1.15, 0.12, 0.75), DARK_WOOD, Vector3(0, 60, -90), 7)
	return kit


## Tents, a crane over a shaft, and whatever came up so far.
func _dig_camp() -> Kit:
	var kit := Kit.new()
	_campfire(kit)
	_pavilion(kit, Vector3(-1.75, 0, -1.6), 35, 1.05, 2.15)
	_tent(kit, Vector3(1.45, 0, -1.75), -12, Vector3(1.8, 1.45, 2.1), CANVAS.darkened(0.08))
	# The shaft, framed with timber, under a tripod with a bucket.
	kit.box(Vector3(1.7, 0.06, 1.7), Vector3(1.55, 0, 1.55), HOLLOW)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(1.9, 0.22, 0.18), Vector3(1.55, 0, 1.55 + 0.86 * side), WOOD)
		kit.box(Vector3(0.18, 0.22, 1.9), Vector3(1.55 + 0.86 * side, 0, 1.55), WOOD)
	for i in 3:
		kit.cylinder(0.06, 0.08, 2.7, Vector3(1.55, 0, 1.55) + Vector3(0, 0, 0.95).rotated(Vector3.UP, TAU * i / 3.0), DARK_WOOD, Vector3(-20, i * 120, 0), 5)
	kit.box(Vector3(0.03, 1.2, 0.03), Vector3(1.55, 1.1, 1.55), THATCH)
	kit.cylinder(0.2, 0.15, 0.32, Vector3(1.55, 0.85, 1.55), LIGHT_WOOD, Vector3.ZERO, 7)
	# Spoil, crates and tools.
	kit.cone(0.95, 0.75, Vector3(-1.7, 0, 1.9), EARTH, Vector3.ZERO, 7)
	kit.cone(0.6, 0.45, Vector3(-0.85, 0, 2.3), EARTH.darkened(0.12), Vector3(0, 30, 0), 6)
	kit.box(Vector3(0.6, 0.45, 0.45), Vector3(-2.2, 0, 0.5), LIGHT_WOOD, Vector3(0, 14, 0))
	kit.box(Vector3(0.4, 0.35, 0.4), Vector3(-2.15, 0.45, 0.5), WOOD, Vector3(0, 40, 0))
	kit.box(Vector3(0.05, 1.0, 0.05), Vector3(-1.5, 0.3, 1.5), WOOD, Vector3(24, 0, 12))
	_banner(kit, Vector3(2.6, 0, -0.1), 3.0, 0.7)
	return kit


## A low wall around grass, with a gate, a lantern and a bare tree. The stones come with the graves.
func _cemetery() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(5.5, 0.12, 5.5), Vector3.ZERO, Color("56663c"))
	kit.box(Vector3(0.7, 0.14, 4.4), Vector3(0, 0, 0.5), EARTH.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.28, 0.6, 5.7), Vector3(2.72 * side, 0, 0), STONE)
		kit.box(Vector3(0.36, 0.1, 5.8), Vector3(2.72 * side, 0.6, 0), DARK_STONE)
		kit.box(Vector3(2.2, 0.6, 0.28), Vector3(1.75 * side, 0, 2.72), STONE)
		kit.box(Vector3(2.2, 0.1, 0.36), Vector3(1.75 * side, 0.6, 2.72), DARK_STONE)
		kit.box(Vector3(0.4, 1.15, 0.4), Vector3(0.75 * side, 0, 2.72), STONE)
		kit.box(Vector3(0.5, 0.12, 0.5), Vector3(0.75 * side, 1.15, 2.72), DARK_STONE)
		kit.ball(0.13, Vector3(0.75 * side, 1.27, 2.72), EMBER)
	kit.box(Vector3(5.7, 0.6, 0.28), Vector3(0, 0, -2.72), STONE)
	kit.box(Vector3(5.8, 0.1, 0.36), Vector3(0, 0.6, -2.72), DARK_STONE)
	# The tree in the corner.
	kit.cylinder(0.1, 0.2, 1.7, Vector3(-2.15, 0, -2.15), DARK_WOOD, Vector3(4, 0, -5), 6)
	for i in 5:
		kit.cylinder(0.02, 0.07, 1.0, Vector3(-2.1, 1.5 - i * 0.12, -2.15), DARK_WOOD, Vector3(48 - i * 4, i * 77, 0), 4)
	_banner(kit, Vector3(2.2, 0, -2.2), 2.6, 0.6)
	return kit


## What is left of them, tied to a cross of poles, over bones and stakes.
func _effigy() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.07, 0.09, 2.7, Vector3.ZERO, DARK_WOOD, Vector3(0, 0, 3), 5)
	kit.cylinder(0.05, 0.05, 1.7, Vector3(-0.92, 1.72, 0), WOOD, Vector3(0, 0, -84), 5)
	kit.cylinder(0.2, 0.27, 0.75, Vector3(-0.08, 1.02, 0), THATCH.darkened(0.2), Vector3.ZERO, 7)
	kit.cylinder(0.27, 0.1, 0.3, Vector3(-0.06, 0.74, 0), THATCH.darkened(0.35), Vector3.ZERO, 6)
	kit.box(Vector3(0.5, 0.95, 0.05), Vector3(-0.08, 0.85, 0.2), Color("6b2a2a"), Vector3(-7, 0, 4))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.2, 0.62, 0.04), Vector3(-0.1 + 0.55 * side, 1.12, 0.02), Color("6b2a2a").darkened(0.2), Vector3(0, 0, 9 * side))
		kit.cone(0.05, 0.9, Vector3(0.6 * side, 0, 0.45), DARK_WOOD, Vector3(-10, 0, -16 * side), 4)
	kit.ball(0.17, Vector3(-0.12, 1.98, -0.02), PALE, 1.15)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.06, 0.03), Vector3(-0.12 + 0.065 * side, 2.0, -0.18), HOLLOW)
	kit.cylinder(0.08, 0.2, 0.16, Vector3(-0.13, 2.12, 0), IRON, Vector3(0, 0, 8), 7)
	kit.ball(0.12, Vector3(0.4, 0.08, -0.4), PALE)
	kit.ball(0.1, Vector3(-0.45, 0.07, -0.35), PALE.darkened(0.1))
	kit.cylinder(0.03, 0.03, 0.5, Vector3(-0.1, 0.05, -0.5), PALE, Vector3(0, 40, 90), 4)
	# A crow on the arm.
	kit.ball(0.09, Vector3(0.6, 1.9, 0), HOLLOW, 1.2)
	return kit.cone(0.04, 0.22, Vector3(0.6, 1.94, 0.05), HOLLOW, Vector3(65, 0, 0), 4)


## Under a cloak in their colours, with the sword at the head and the shield at the side.
func _fallen() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.5, 0.2, 1.25), Vector3(0, 0, 0.1), Kit.team(0.8))
	kit.box(Vector3(0.62, 0.1, 1.05), Vector3(0, 0, 0.05), Kit.team(0.65), Vector3(0, 3, 0))
	kit.box(Vector3(0.24, 0.22, 0.24), Vector3(0, 0, -0.68), SKIN)
	kit.cylinder(0.05, 0.17, 0.2, Vector3(0, 0.12, -0.84), STEEL, Vector3(-90, 0, 0), 7)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.15, 0.14, 0.26), Vector3(0.12 * side, 0, 0.82), LEATHER)
	kit.box(Vector3(0.08, 1.05, 0.03), Vector3(0, 0.02, -1.15), STEEL, Vector3(0, 0, 4))
	kit.box(Vector3(0.36, 0.07, 0.07), Vector3(-0.07, 1.05, -1.15), GOLD, Vector3(0, 0, 4))
	kit.box(Vector3(0.06, 0.24, 0.06), Vector3(-0.075, 1.1, -1.15), LEATHER, Vector3(0, 0, 4))
	kit.cylinder(0.36, 0.36, 0.06, Vector3(0.66, 0.04, 0.05), Kit.team(1.1), Vector3(8, 0, 6), 10)
	return kit.cylinder(0.1, 0.1, 0.1, Vector3(0.66, 0.05, 0.05), STEEL, Vector3(8, 0, 6), 6)


func _keg(kit: Kit, at: Vector3, size: float) -> void:
	for part: Array in [[0.0, 0.8, 1.0], [0.5, 1.0, 0.8]]:
		kit.cylinder(0.3 * size * part[2], 0.3 * size * part[1], 0.5 * size, at + Vector3.UP * part[0] * size, WOOD, Vector3.ZERO, 9)
	for up: float in [0.12, 0.46, 0.8]:
		var wide := 0.3 * size * (1.02 if up == 0.46 else 0.93)
		kit.cylinder(wide, wide, 0.06 * size, at + Vector3.UP * up * size, DARK_IRON, Vector3.ZERO, 9)
	kit.cylinder(0.05 * size, 0.05 * size, 0.04, at + Vector3.UP * size, HOLLOW, Vector3.ZERO, 6)


## Only the lid shows, under some earth.
func _buried_keg() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.62, 0.7, 0.05, Vector3.ZERO, Color("4a3b2b"), Vector3(0, 11, 0), 9)
	kit.cylinder(0.32, 0.32, 0.1, Vector3.ZERO, WOOD, Vector3.ZERO, 10)
	kit.cylinder(0.34, 0.34, 0.05, Vector3.UP * 0.03, DARK_IRON, Vector3.ZERO, 10)
	kit.box(Vector3(0.16, 0.06, 0.1), Vector3(0, 0.1, 0), IRON)
	kit.rod(Vector3(0.06, 0.14, 0), Vector3(0.6, 0.03, 0.2), 0.015, CLOTH, 4)
	for i in 6:
		kit.box(Vector3(0.24, 0.1, 0.18), Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0) * 0.58, Color("5a4a36").lightened(0.06 * (i % 3)), Vector3(0, -i * 60.0, 0))
	return kit.box(Vector3(0.05, 0.02, 0.26), Vector3(0.62, 0.06, 0.24), Kit.team(1.0))


func _powder_charge() -> Kit:
	var kit := Kit.new()
	_keg(kit, Vector3(-0.3, 0, 0), 0.8)
	_keg(kit, Vector3(0.32, 0, 0.08), 0.8)
	_keg(kit, Vector3(0, 0.8, 0.02), 0.72)
	kit.rod(Vector3(0, 1.52, 0.02), Vector3(0.16, 1.72, 0.1), 0.022, CLOTH, 4)
	kit.ball(0.07, Vector3(0.16, 1.68, 0.1), EMBER, 1.0)
	return kit.box(Vector3(0.42, 0.16, 0.44), Vector3(0, 1.05, 0.02), Kit.team(1.0))


## Stakes in a pit, half hidden under twigs, with a rag that tells its owner whose it is.
func _trap() -> Kit:
	var kit := Kit.new()
	kit.cylinder(1.0, 1.05, 0.04, Vector3.ZERO, Color("2e241a"), Vector3(0, 11, 0), 10)
	for i in 10:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 10.0)
		kit.box(Vector3(0.34, 0.14, 0.24), way * 1.02, Color("5a4a36").lightened(0.06 * (i % 3)), Vector3(0, -i * 36.0, 0))
	for i in 9:
		var at := Vector3(0.24 * sqrt(i), 0, 0).rotated(Vector3.UP, i * 2.4)
		kit.cylinder(0.0, 0.05, 0.42, at, LIGHT_WOOD, Vector3(9 * (i % 3 - 1), 0, 9 * ((i + 1) % 3 - 1)), 5)
	for i in 5:
		kit.box(Vector3(1.7, 0.03, 0.05), Vector3(0, 0.2, -0.6 + i * 0.3), WOOD, Vector3(0, 14 * (i % 3 - 1), 0))
	return kit.box(Vector3(0.05, 0.02, 0.3), Vector3(0.95, 0.15, 0.2), Kit.team(1.0))


## From -1 to 1, to be stretched between two trees.
func _tripwire() -> Kit:
	var kit := Kit.new()
	kit.rod(Vector3(-1, 0.3, 0), Vector3(0, 0.24, 0), 0.014, Color("b59a6a"), 4)
	kit.rod(Vector3(0, 0.24, 0), Vector3(1, 0.3, 0), 0.014, Color("b59a6a"), 4)
	return kit.box(Vector3(0.05, 0.16, 0.01), Vector3(0.45, 0.13, 0), Kit.team(1.0))


## Lies across, with the rope it hangs from going up from its middle.
func _spiked_log() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.17, 0.19, 1.7, Vector3(-0.85, 0, 0), DARK_WOOD, Vector3(0, 0, -90), 8)
	for i in 12:
		var way := Vector3(0, 0, 1).rotated(Vector3.RIGHT, i * 2.1)
		var at := Vector3(-0.72 + i * 0.13, 0, 0) + way * 0.15
		kit.rod(at, at + way * 0.2, 0.022, LIGHT_WOOD, 4)
	for side: float in [-0.55, 0.55]:
		kit.cylinder(0.2, 0.2, 0.08, Vector3(side - 0.04, 0, 0), Color("b59a6a"), Vector3(0, 0, -90), 8)
		kit.rod(Vector3(side, 0.15, 0), Vector3(side * 0.3, 3.4, 0), 0.016, Color("b59a6a"), 4)
	return kit


## A sack of coins, a shield and a sword that nobody needs any more.
func _spoils() -> Kit:
	var kit := Kit.new()
	var sack := Color("8a6a44")
	kit.cylinder(0.2, 0.34, 0.36, Vector3(0, 0, 0), sack, Vector3(0, 15, 5), 8)
	kit.cylinder(0.07, 0.2, 0.12, Vector3(-0.03, 0.35, 0), sack.lightened(0.08), Vector3(0, 0, 5), 8)
	kit.cylinder(0.13, 0.07, 0.08, Vector3(-0.04, 0.46, 0), sack.lightened(0.14), Vector3(0, 0, 9), 8)
	kit.cylinder(0.24, 0.3, 0.26, Vector3(0.48, 0, 0.22), sack.darkened(0.12), Vector3(0, 40, -8), 8)
	for i in 14:
		var at := Vector3(0.36 + 0.021 * i, 0, 0).rotated(Vector3.UP, i * 2.4)
		kit.cylinder(0.055, 0.055, 0.025, at + Vector3(0.05, 0.02 + 0.012 * (i % 3), 0.05), GOLD, Vector3(12 * (i % 3 - 1), 0, 9 * (i % 2)), 7)
	kit.cylinder(0.36, 0.36, 0.05, Vector3(-0.45, 0.2, -0.05), Color("7b3b2e"), Vector3(12, 0, 52), 10)
	kit.cylinder(0.1, 0.1, 0.09, Vector3(-0.47, 0.21, -0.05), STEEL, Vector3(12, 0, 52), 6)
	kit.box(Vector3(0.07, 0.95, 0.025), Vector3(0.16, 0.03, -0.3), STEEL, Vector3(0, 0, -14))
	kit.box(Vector3(0.3, 0.06, 0.06), Vector3(0.39, 0.93, -0.3), GOLD, Vector3(0, 0, -14))
	return kit.box(Vector3(0.05, 0.2, 0.05), Vector3(0.4, 0.98, -0.3), LEATHER, Vector3(0, 0, -14))


func _gravestone() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.5, 0.1, 0.95), Vector3(0, 0, 0.42), EARTH)
	kit.box(Vector3(0.5, 0.62, 0.13), Vector3(0, 0, -0.1), PALE_STONE)
	kit.cylinder(0.25, 0.25, 0.13, Vector3(0, 0.62, -0.165), PALE_STONE, Vector3(90, 0, 0), 10)
	kit.box(Vector3(0.05, 0.34, 0.03), Vector3(0, 0.34, -0.02), DARK_STONE)
	return kit.box(Vector3(0.2, 0.05, 0.03), Vector3(0, 0.52, -0.02), DARK_STONE)


## A long mound with a stone doorway.
func _barrow() -> Kit:
	var kit := Kit.new()
	var turf := Color("56663a")
	kit.cylinder(2.5, 3.6, 1.1, Vector3(0, -0.15, -0.3), turf, Vector3(0, 12, 0), 11)
	kit.cylinder(1.3, 2.5, 0.85, Vector3(0, 0.95, -0.3), turf.lightened(0.06), Vector3(0, 40, 0), 10)
	kit.cylinder(0.3, 1.3, 0.3, Vector3(0, 1.8, -0.3), turf.lightened(0.1), Vector3.ZERO, 8)
	for i in 13:
		if i != 0:
			kit.box(Vector3(0.6, 0.5 + 0.25 * ((i * 5) % 3), 0.4), Vector3(0, 0, 3.45).rotated(Vector3.UP, TAU * i / 13.0) + Vector3(0, -0.1, -0.3), MOSSY_STONE, Vector3(-8, 360.0 * i / 13.0, 4 - (i % 3) * 4))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.5, 1.7, 1.3), Vector3(0.85 * side, 0, 2.75), MOSSY_STONE, Vector3(0, 0, -3 * side))
	kit.box(Vector3(2.5, 0.4, 1.5), Vector3(0, 1.62, 2.7), MOSSY_STONE.darkened(0.1), Vector3(3, 0, 1))
	kit.box(Vector3(1.2, 1.55, 0.2), Vector3(0, 0, 2.35), HOLLOW)
	kit.box(Vector3(0.95, 1.25, 0.18), Vector3(0.1, 0, 2.62), DARK_STONE, Vector3(-6, 0, 5))
	return kit.box(Vector3(0.5, 2.3, 0.4), Vector3(-2.5, 0, 2.9), MOSSY_STONE, Vector3(5, 20, -7))


## What is left of a hall that sank into the ground.
func _ruins() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(6.4, 0.16, 6.4), Vector3(0, -0.06, 0), MOSSY_STONE.darkened(0.2))
	for i in 5:
		kit.box(Vector3(2.0, 0.17, 0.42), Vector3(0.3, 0.02 + 0.0 * i, 0.1 + 0.42 * i), DARK_STONE.darkened(0.12 * (4 - i)))
	kit.box(Vector3(2.0, 0.08, 1.4), Vector3(0.3, 0.09, -0.6), HOLLOW)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.35, 0.7, 3.4), Vector3(0.3 + 1.2 * side, 0, 0.5), MOSSY_STONE)
	kit.box(Vector3(2.75, 0.9, 0.4), Vector3(0.3, 0, -1.4), MOSSY_STONE)
	# Corners that still stand, and columns that don't all.
	for corner: Array in [[-2.8, -2.8, 2.9, 2.0], [2.8, -2.8, 1.7, 1.2], [-2.8, 2.8, 1.1, 1.6]]:
		kit.box(Vector3(corner[3], corner[2], 0.5), Vector3(corner[0] - signf(corner[0]) * corner[3] * 0.4, 0, corner[1]), MOSSY_STONE)
		kit.box(Vector3(0.5, corner[2] * 0.75, corner[3]), Vector3(corner[0], 0, corner[1] - signf(corner[1]) * corner[3] * 0.4), MOSSY_STONE.darkened(0.08))
	for column: Array in [[2.4, 1.0, 2.5], [2.4, 2.7, 0.9], [-1.9, 0.6, 1.5]]:
		kit.cylinder(0.27, 0.32, column[2], Vector3(column[0], 0, column[1]), PALE_STONE.darkened(0.2), Vector3.ZERO, 8)
		kit.box(Vector3(0.8, 0.18, 0.8), Vector3(column[0], 0, column[1]), MOSSY_STONE)
	kit.box(Vector3(0.8, 0.18, 0.8), Vector3(2.4, 2.5, 1.0), PALE_STONE.darkened(0.2))
	return kit.cylinder(0.26, 0.3, 2.1, Vector3(-2.6, 0.26, 1.6), PALE_STONE.darkened(0.25), Vector3(0, 25, -90), 8)


func _standing_stones() -> Kit:
	var kit := Kit.new()
	for i in 9:
		var tall: float = [2.8, 2.3, 3.1, 1.2, 2.6, 2.9, 2.2, 3.0, 0.7][i]
		var turn := 40.0 * i
		kit.box(Vector3(0.85, tall, 0.5), Vector3(0, -0.1, 3.3).rotated(Vector3.UP, deg_to_rad(turn)), MOSSY_STONE.lightened(0.05 * (i % 3)), Vector3((i % 3) * 4 - 4, turn, (i % 4) * 3 - 5))
	# One pair still carries its lintel.
	kit.box(Vector3(2.9, 0.42, 0.6), Vector3(0, 2.62, 3.25).rotated(Vector3.UP, deg_to_rad(220.0)), MOSSY_STONE, Vector3(0, 220, 2))
	kit.box(Vector3(2.2, 0.5, 1.2), Vector3(0, 0, 0), DARK_STONE, Vector3(0, 25, 0))
	kit.box(Vector3(1.9, 0.06, 0.9), Vector3(0, 0.5, 0), MOSSY_STONE.darkened(0.2), Vector3(0, 25, 0))
	return kit


## Next to a site that somebody has dug at.
func _dig_pit() -> Kit:
	var kit := Kit.new()
	var at := Vector3(1.6, 0, 4.0)
	kit.cone(0.9, 0.7, at + Vector3(0.9, -0.05, 0.1), EARTH, Vector3.ZERO, 7)
	kit.cone(0.6, 0.45, at + Vector3(0.0, -0.05, 0.4), EARTH.darkened(0.1), Vector3(0, 30, 0), 6)
	kit.cone(0.7, 0.5, Vector3(-1.9, -0.05, 4.1), EARTH.lightened(0.05), Vector3(0, 12, 0), 7)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, 1.9, 0.12), Vector3(0.75 * side, 0, 3.35), WOOD)
		kit.box(Vector3(0.06, 0.06, 1.8), Vector3(0.2 * side, 0.05, 3.9), LIGHT_WOOD)
	return kit.box(Vector3(1.8, 0.14, 0.14), Vector3(0, 1.9, 3.35), WOOD)


func _lodge() -> Kit:
	var kit := Kit.new()
	_hall(kit, Vector3(2.5, 1.4, 2.3), Vector3(-0.3, 0, -0.2), WOOD, THATCH.darkened(0.25), 1.5)
	for i in 4:
		kit.box(Vector3(2.62, 0.1, 2.42), Vector3(-0.3, 0.15 + 0.35 * i, -0.2), DARK_WOOD)
	_door(kit, Vector3(-0.3, 0, 1.02), 0.7, 1.1)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.6, 0.07), Vector3(-0.3 + 0.12 * side, 1.7, 1.05), WHITE, Vector3(0, 0, -35 * side))
		kit.box(Vector3(0.08, 1.5, 0.08), Vector3(1.4, 0, 0.4 + 0.65 * side), DARK_WOOD)
	kit.box(Vector3(0.08, 0.08, 1.5), Vector3(1.4, 1.4, 0.4), DARK_WOOD)
	kit.box(Vector3(0.05, 0.9, 0.9), Vector3(1.4, 0.45, 0.4), FUR)
	kit.cylinder(0.3, 0.3, 0.35, Vector3(1.2, 0, 1.45), LIGHT_WOOD)
	_banner(kit, Vector3(-1.65, 0, 1.5), 2.4, 0.6)
	return kit


## Smaller than those that are ridden, with its head down. Doesn't move.
func _grazing_horse(kit: Kit, coat: Color) -> void:
	for side: float in [-1.0, 1.0]:
		for end: float in [-0.4, 0.45]:
			kit.box(Vector3(0.12, 0.62, 0.13), Vector3(0.14 * side, 0, end), coat.darkened(0.3))
	kit.box(Vector3(0.4, 0.42, 1.15), Vector3(0, 0.56, 0.02), coat)
	kit.box(Vector3(0.2, 0.6, 0.27), Vector3(0, 0.42, -0.78), coat, Vector3(42, 0, 0))
	kit.box(Vector3(0.06, 0.55, 0.12), Vector3(0, 0.55, -0.72), HOLLOW, Vector3(42, 0, 0))
	kit.box(Vector3(0.18, 0.2, 0.4), Vector3(0, 0.22, -0.98), coat.lightened(0.05), Vector3(-50, 0, 0))
	kit.box(Vector3(0.09, 0.5, 0.1), Vector3(0, 0.42, 0.64), HOLLOW, Vector3(-12, 0, 0))


## One piece. The planks are at the origin's height and the posts go down into the water.
func _bridge() -> Kit:
	var kit := Kit.new()
	for i in 4:
		kit.box(Vector3(0.46, 0.14, 2.0), Vector3(-0.75 + 0.5 * i, -0.14, 0), LIGHT_WOOD.darkened(0.07 * (i % 3)))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(2.0, 0.22, 0.2), Vector3(0, -0.36, 0.7 * side), DARK_WOOD)
		kit.box(Vector3(0.24, 3.0, 0.24), Vector3(0, -3.2, 0.7 * side), DARK_WOOD)
	return kit


func _watchtower(tier: int) -> Kit:
	var kit := Kit.new()
	if tier == 1:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				kit.box(Vector3(0.16, 4.3, 0.16), Vector3(0.75 * x, 0, 0.75 * z), DARK_WOOD, Vector3(-4 * z, 0, 4 * x))
		for i in 3:
			kit.box(Vector3(1.5 - 0.12 * i, 0.12, 1.5 - 0.12 * i), Vector3.UP * (0.9 + 1.1 * i), WOOD)
		kit.box(Vector3(1.75, 0.18, 1.75), Vector3.UP * 4.1, WOOD)
	else:
		kit.cylinder(0.72, 0.9, 4.1, Vector3.ZERO, STONE, Vector3.ZERO, 8)
		kit.cylinder(1.0, 0.8, 0.35, Vector3.UP * 4.0, PALE_STONE, Vector3.ZERO, 8)
		_door(kit, Vector3(0, 0, 0.82), 0.5, 1.0)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(1.75, 0.45, 0.1), Vector3(0, 4.3, 0.82 * side), LIGHT_WOOD if tier == 1 else PALE_STONE)
		kit.box(Vector3(0.1, 0.45, 1.75), Vector3(0.82 * side, 4.3, 0), LIGHT_WOOD if tier == 1 else PALE_STONE)
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.1, 1.2, 0.1), Vector3(0.75 * side, 4.3, 0.75 * z), DARK_WOOD)
	kit.cylinder(0.0, 1.45, 1.2, Vector3.UP * 5.4, Kit.team(0.85), Vector3(0, 45, 0), 4)
	return kit


# Walls. Sections touch on all four sides, so each looks the same from everywhere -----------------

func _wall(tier: int) -> Kit:
	var kit := Kit.new()
	if tier == 1:
		kit.box(Vector3(1.7, 1.5, 1.7), Vector3.ZERO, DARK_WOOD)
		for i in 4:
			for side: float in [-1.0, 1.0]:
				var t := -0.75 + 0.5 * i
				for at: Vector3 in [Vector3(t, 0, 0.82 * side), Vector3(0.82 * side, 0, t)]:
					var tall := 2.0 + 0.12 * ((i * 3) % 4)
					kit.cylinder(0.0, 0.27, tall + 0.9, at, WOOD.lightened(0.09 * ((i + int(side)) % 3)), Vector3(0, 45, 0), 4)
		return kit
	var stone := STONE if tier == 2 else PALE_STONE
	var height := 2.7 if tier == 2 else 3.2
	kit.box(Vector3(2.0, 0.5, 2.0), Vector3.ZERO, DARK_STONE)
	kit.box(Vector3(1.94, height, 1.94), Vector3.ZERO, stone)
	kit.box(Vector3(2.0, 0.25, 2.0), Vector3.UP * height, stone.lightened(0.1))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.55, 0.45, 0.55), Vector3(0.72 * x, height + 0.25, 0.72 * z), stone)
	if tier == 3:
		kit.box(Vector3(2.0, 0.14, 2.0), Vector3.UP * (height - 0.7), Kit.team(0.8))
	return kit


## How high the walkway on a rampart is, as in data/buildings/rampart.tres and stairs.tres: high enough to look up at
## in first person. Parapets and steps stay the size of the people who use them. The stairs rise this much over 6 m,
## which has to stay well below the steepest slope of the navmesh (35 degrees), even on sloping ground.
const RAMPART_TOP := 3.6


## A section of thick wall with a walkway. It has a parapet on each side where it doesn't go on; see
## [member BuildingData.joined_models].
func _rampart(joined: int) -> Kit:
	var kit := Kit.new()
	var top := RAMPART_TOP
	kit.box(Vector3(4.0, top - 0.12, 4.0), Vector3.ZERO, STONE)
	kit.box(Vector3(4.0, 0.12, 4.0), Vector3.UP * (top - 0.12), PALE_STONE.darkened(0.12))
	for i in 4:
		if joined & 1 << i:
			continue
		var out: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][i]
		var along := Vector3(absf(out.z), 0, absf(out.x))
		var thick := out.abs()
		kit.box(along * 4.0 + thick * 0.3 + Vector3.UP * 0.45, out * 1.85 + Vector3.UP * top, STONE)
		kit.box(along * 4.0 + thick * 0.14 + Vector3.UP * 0.5, out * 2.0, DARK_STONE)
		for j in 3:
			kit.box(along * 0.7 + thick * 0.34 + Vector3.UP * 0.45, out * 1.85 + along * (1.34 * (j - 1)) + Vector3.UP * (top + 0.45), PALE_STONE)
			if j != 1:
				kit.box(along * 0.5 + thick * 0.06 + Vector3.UP * 0.22, out * 2.0 + along * (0.67 * (j - 1)) + Vector3.UP * (top - 1.3 + 0.3 * j), STONE.darkened(0.12))
		kit.box(along * 0.7 + thick * 0.08 + Vector3.UP * 1.2, out * 2.0 + Vector3.UP * (top - 1.55), Kit.team(0.95))
		# A course of stones halfway up, so that a face this tall isn't bare.
		kit.box(along * 4.0 + thick * 0.1 + Vector3.UP * 0.2, out * 2.0 + Vector3.UP * (top * 0.55), PALE_STONE.darkened(0.2))
	return kit


## Up along a rampart, which is at +x, towards -z. The last quarter is level, and open to the wall.
func _stairs() -> Kit:
	var kit := Kit.new()
	var top := RAMPART_TOP
	var steps := 16
	for i in steps:
		var high := top * (i + 1) / steps
		kit.box(Vector3(1.8, high, 6.0 / steps), Vector3(0.1, 0, 4.0 - 6.0 * (i + 0.5) / steps), STONE if i % 2 == 0 else STONE.lightened(0.07))
	kit.box(Vector3(1.8, top - 0.12, 2.0), Vector3(0.1, 0, -3.0), STONE)
	kit.box(Vector3(1.8, 0.12, 2.0), Vector3(0.1, top - 0.12, -3.0), PALE_STONE.darkened(0.12))
	# A parapet on the open side and around the landing.
	for i in 5:
		kit.box(Vector3(0.25, top * 0.2 * (i + 1) + 0.4, 1.2), Vector3(-0.87, 0, 3.4 - 1.2 * i), DARK_STONE.lightened(0.05 * (i % 2)))
	kit.box(Vector3(0.25, top + 0.55, 2.0), Vector3(-0.87, 0, -3.0), DARK_STONE)
	kit.box(Vector3(1.9, top + 0.55, 0.25), Vector3(0.05, 0, -3.87), DARK_STONE)
	for at: Vector3 in [Vector3(-0.87, top + 0.55, -2.3), Vector3(-0.87, top + 0.55, -3.8), Vector3(0.6, top + 0.55, -3.87)]:
		kit.box(Vector3(0.32, 0.35, 0.32) + Vector3(0, 0, 0.3 if at.z > -3.0 else 0.0), at, PALE_STONE)
	return kit


## Takes the place of a section of rampart that goes on along x, and leads through it along z. With [param goes_on],
## the way through is part of a wider one: bit by bit towards -x and +x.
func _gateway(goes_on: int) -> Kit:
	var kit := Kit.new()
	var top := RAMPART_TOP
	kit.box(Vector3(4.0, 0.16, 4.0), Vector3.UP * (top - 0.16), PALE_STONE.darkened(0.12))
	for i in 5:
		kit.box(Vector3(4.0, 0.16, 0.22), Vector3(0, top - 0.3, -1.6 + 0.8 * i), DARK_WOOD)
	for side in 2:
		if not goes_on & 1 << side:
			kit.box(Vector3(0.6, top - 0.16, 4.0), Vector3(1.7 * (side * 2 - 1), 0, 0), STONE)
	for z: float in [-1.0, 1.0]:
		kit.box(Vector3(4.0, 0.45, 0.3), Vector3(0, top, 1.85 * z), STONE)
		for j in 3:
			kit.box(Vector3(0.7, 0.45, 0.34), Vector3(1.34 * (j - 1), top + 0.45, 1.85 * z), PALE_STONE)
	return kit


## Takes the place of a section of wall that goes on along x. See [method _gateway] for [param goes_on].
func _gate(tier: int, goes_on: int) -> Kit:
	var kit := Kit.new()
	var posts: Color = [DARK_WOOD, STONE, PALE_STONE][tier - 1]
	var opening: float = [2.9, 3.3, 3.8][tier - 1]
	var tall := opening + 1.5
	for side in 2:
		if goes_on & 1 << side:
			continue
		var x := 0.95 * (side * 2 - 1)
		if tier == 1:
			for z: float in [-0.75, 0.0, 0.75]:
				kit.cylinder(0.24, 0.27, tall, Vector3(x, 0, z), WOOD.lightened(0.05 * absf(z)), Vector3.ZERO, 6)
				kit.cone(0.24, 0.45, Vector3(x, tall, z), WOOD, Vector3.ZERO, 6)
			for y: float in [0.7, 2.2, tall - 0.5]:
				kit.box(Vector3(0.62, 0.14, 2.1), Vector3(x, y, 0), DARK_WOOD)
		else:
			kit.box(Vector3(0.75, tall, 2.3), Vector3(x, 0, 0), posts)
			kit.box(Vector3(0.95, 0.7, 2.5), Vector3(x, 0, 0), DARK_STONE)
			kit.box(Vector3(0.95, 0.25, 2.5), Vector3(x, tall, 0), posts.lightened(0.1))
			for z: float in [-1.0, 0.0, 1.0]:
				kit.box(Vector3(0.95, 0.4, 0.45), Vector3(x, tall + 0.25, z), posts)
			for z: float in [-1.0, 1.0]:
				kit.box(Vector3(0.12, 0.7, 0.06), Vector3(x, tall - 1.3, 1.16 * z), HOLLOW)
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.4, 1.1, 0.06), Vector3(x, opening - 0.9, (1.05 if tier == 1 else 1.2) * z), Kit.team(1.1))
	# What is above the doors, with something like an arch where it meets the towers.
	if tier == 1:
		kit.box(Vector3(2.0, 0.34, 0.34), Vector3(0, opening, -0.6), DARK_WOOD)
		kit.box(Vector3(2.0, 0.34, 0.34), Vector3(0, opening, 0.6), DARK_WOOD)
		kit.box(Vector3(2.0, 0.1, 1.7), Vector3(0, opening + 0.34, 0), LIGHT_WOOD)
		for i in 4:
			for z: float in [-1.0, 1.0]:
				kit.box(Vector3(0.4, 0.6 + 0.08 * (i % 2), 0.1), Vector3(-0.75 + 0.5 * i, opening + 0.4, 0.82 * z), WOOD.lightened(0.07 * (i % 2)))
	else:
		kit.box(Vector3(2.0, 0.75, 1.7), Vector3.UP * opening, posts.lightened(0.05))
		kit.box(Vector3(2.0, 0.14, 1.9), Vector3.UP * (opening + 0.75), posts.lightened(0.12))
		for i in 2:
			for z: float in [-1.0, 1.0]:
				kit.box(Vector3(0.5, 0.4, 0.3), Vector3(-0.5 + i, opening + 0.89, 0.8 * z), posts)
				kit.box(Vector3(0.45, 0.55, 0.05), Vector3(-0.5 + i, opening + 0.1, 0.88 * z), Kit.team(0.9 + 0.25 * i))
	for side in 2:
		if not goes_on & 1 << side:
			var way := side * 2 - 1
			kit.box(Vector3(0.8, 0.22, 0.5), Vector3(0.42 * way, opening - 0.3, 0.45), posts, Vector3(0, 0, -40 * way))
			kit.box(Vector3(0.8, 0.22, 0.5), Vector3(0.42 * way, opening - 0.3, -0.45), posts, Vector3(0, 0, -40 * way))
	return kit


## Something to stand on, with a parapet, for on top of a wall.
func _platform(color: Color) -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(2.1, 0.2, 2.1), Vector3.ZERO, color.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(2.1, 0.5, 0.14), Vector3(0, 0.2, 0.98 * side), color)
		kit.box(Vector3(0.14, 0.5, 2.1), Vector3(0.98 * side, 0.2, 0), color)
	return kit


func _roofed(kit: Kit) -> Kit:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.12, 1.3, 0.12), Vector3(0.9 * x, 0.2, 0.9 * z), DARK_WOOD)
	return kit.cylinder(0.0, 1.65, 1.0, Vector3.UP * 1.5, Kit.team(0.85), Vector3(0, 45, 0), 4)


func _arrow_tower() -> Kit:
	return _roofed(_platform(LIGHT_WOOD))


func _crossbow_tower() -> Kit:
	var kit := _platform(STONE)
	kit.box(Vector3(1.6, 1.1, 1.6), Vector3.UP * 0.2, STONE)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(1.0, 0.22, 1.64), Vector3(0, 0.75, 0), HOLLOW)
		kit.box(Vector3(1.64, 0.22, 1.0), Vector3(0, 0.75, 0), HOLLOW)
	return _roofed(kit)


func _ballista_tower() -> Kit:
	var kit := _platform(PALE_STONE)
	kit.cylinder(0.2, 0.35, 0.7, Vector3.UP * 0.2, DARK_WOOD)
	kit.box(Vector3(0.24, 0.2, 1.9), Vector3.UP * 0.95, WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(1.0, 0.14, 0.14), Vector3(0.5 * side, 1.02, -0.65), DARK_WOOD, Vector3(0, -22 * side, 0))
		kit.box(Vector3(0.05, 0.5, 0.6), Vector3(1.06 * side, 0.1, 0), Kit.team(1.1))
	kit.cylinder(0.05, 0.05, 1.7, Vector3(0, 1.2, 0.7), LIGHT_WOOD, Vector3(-90, 0, 0), 4)
	return kit.cone(0.13, 0.4, Vector3(0, 1.2, -1.0), STEEL, Vector3(-90, 0, 0), 4)


## These go on a rampart. Zero is the height of its walkway, and people walk through between the posts.
func _posts(kit: Kit, height: float) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.18, height, 0.18), Vector3(1.72 * x, 0, 1.72 * z), DARK_WOOD)


func _archer_post() -> Kit:
	var kit := Kit.new()
	_posts(kit, 2.3)
	# A low roof of planks, open in the middle so that one can see who is there.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(4.3, 0.12, 1.25), Vector3(0, 2.25, 1.55 * side), LIGHT_WOOD, Vector3(16 * side, 0, 0))
		kit.box(Vector3(4.3, 0.1, 0.16), Vector3(0, 2.36, 0.98 * side), WOOD)
		for i in 4:
			kit.box(Vector3(0.72, 0.75, 0.08), Vector3(-1.44 + 0.96 * i, 0.72, 2.08 * side), WOOD.lightened(0.06 * (i % 2)))
		kit.box(Vector3(0.1, 0.14, 3.4), Vector3(1.72 * side, 2.12, 0), DARK_WOOD)
		kit.box(Vector3(0.7, 0.9, 0.05), Vector3(0, 1.3, 2.13 * side), Kit.team(1.0))
	return kit


## Hangs out over the parapet at -z, on a beam that tips it. The fire that keeps it hot is behind.
func _cauldron() -> Kit:
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.16, 1.75, 0.16), Vector3(0.95 * side, 0, -1.35), DARK_WOOD)
		kit.box(Vector3(0.12, 1.5, 0.12), Vector3(0.95 * side, 0, -0.75), DARK_WOOD, Vector3(-24, 0, 0))
		# Arms that carry it past the edge.
		kit.box(Vector3(0.12, 0.12, 1.5), Vector3(0.95 * side, 1.62, -1.75), DARK_IRON)
		kit.box(Vector3(0.05, 0.62, 0.05), Vector3(0.6 * side, 1.1, -2.2), DARK_IRON)
	kit.box(Vector3(2.1, 0.12, 0.12), Vector3(0, 1.66, -2.2), DARK_IRON)
	var tipped := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-16.0)), Vector3(0, 0.55, -2.2))
	kit.within(tipped)
	kit.cylinder(0.62, 0.42, 0.7, Vector3.ZERO, DARK_IRON, Vector3.ZERO, 8)
	kit.cylinder(0.7, 0.66, 0.12, Vector3.UP * 0.66, DARK_IRON.lightened(0.15), Vector3.ZERO, 8)
	kit.cylinder(0.56, 0.56, 0.04, Vector3.UP * 0.76, EMBER.darkened(0.25), Vector3.ZERO, 8)
	kit.within(Transform3D.IDENTITY)
	kit.box(Vector3(1.0, 0.12, 1.0), Vector3(0, 0, -0.1), DARK_STONE)
	for i in 3:
		kit.box(Vector3(0.8, 0.12, 0.12), Vector3(0, 0.12, -0.1), DARK_WOOD, Vector3(0, 60 * i, 0))
	kit.cone(0.26, 0.4, Vector3(0, 0.15, -0.1), EMBER, Vector3.ZERO, 5)
	return kit.cylinder(0.24, 0.24, 0.5, Vector3(1.2, 0, 0.5), WOOD, Vector3.ZERO, 7)


func _wall_catapult() -> Kit:
	var kit := Kit.new()
	var floor_at := 2.1
	_posts(kit, floor_at)
	kit.box(Vector3(4.1, 0.16, 4.1), Vector3.UP * floor_at, WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(3.6, 0.12, 0.12), Vector3(0, 1.0, 1.72 * side), DARK_WOOD, Vector3(0, 0, 28 * side))
		kit.box(Vector3(4.1, 0.4, 0.12), Vector3(0, floor_at + 0.16, 2.0 * side), LIGHT_WOOD)
		kit.box(Vector3(0.7, 0.8, 0.05), Vector3(0, floor_at - 0.45, 2.09 * side), Kit.team(1.0))
		kit.box(Vector3(0.2, 0.25, 2.6), Vector3(0.6 * side, floor_at + 0.2, 0), DARK_WOOD)
		kit.box(Vector3(0.18, 1.3, 0.18), Vector3(0.6 * side, floor_at + 0.3, -0.2), DARK_WOOD, Vector3(-8, 0, 0))
	kit.box(Vector3(1.4, 0.16, 0.16), Vector3(0, floor_at + 1.45, -0.35), IRON)
	kit.cylinder(0.14, 0.14, 1.3, Vector3(-0.65, floor_at + 0.5, 0.5), LIGHT_WOOD, Vector3(0, 0, -90), 6)
	kit.box(Vector3(0.14, 0.14, 2.3), Vector3(0, floor_at + 0.75, 0.45), LIGHT_WOOD, Vector3(-18, 0, 0))
	kit.cylinder(0.34, 0.2, 0.2, Vector3(0, floor_at + 0.48, 1.5), DARK_WOOD, Vector3.ZERO, 6)
	return kit.ball(0.24, Vector3(0, floor_at + 0.75, 1.5), STONE, 0.9)


## The gatehouse around a [method _gateway]: towers on both sides that rise above the walkway, and an arch as high
## as the doors. Zero is the height of the walkway.
func _rampart_gate(goes_on := 0) -> Kit:
	var kit := Kit.new()
	var up := 2.7
	for z: float in [-1.0, 1.0]:
		for side in 2:
			if goes_on & 1 << side:
				continue
			var way := side * 2 - 1
			var at := Vector3(1.72 * way, -RAMPART_TOP, 1.98 * z)
			kit.box(Vector3(0.95, RAMPART_TOP + up, 0.75), at, STONE)
			kit.box(Vector3(1.15, 0.8, 0.95), at, DARK_STONE)
			kit.box(Vector3(1.1, 0.22, 0.9), Vector3(at.x, up, at.z), PALE_STONE)
			for i in 2:
				kit.box(Vector3(0.36, 0.42, 0.9), Vector3(at.x - 0.35 + 0.7 * i, up + 0.22, at.z), STONE)
			kit.box(Vector3(0.13, 0.75, 0.06), Vector3(at.x, 1.4, at.z + 0.38 * z), HOLLOW)
			kit.box(Vector3(0.5, 1.4, 0.06), Vector3(at.x, -0.6, at.z + 0.4 * z), Kit.team(1.0))
			# The arch leans on them.
			kit.box(Vector3(0.95, 0.3, 0.5), Vector3(1.05 * way, 0.38, 2.0 * z), PALE_STONE, Vector3(0, 0, -38 * way))
		kit.box(Vector3(4.0, 0.55, 0.6), Vector3(0, 0.7, 2.0 * z), PALE_STONE)
		kit.box(Vector3(4.0, 0.16, 0.8), Vector3(0, 1.25, 2.0 * z), STONE.lightened(0.1))
		for i in 3:
			kit.box(Vector3(0.6, 0.4, 0.5), Vector3(-1.1 + 1.1 * i, 1.41, 2.0 * z), STONE)
		kit.box(Vector3(0.9, 0.42, 0.06), Vector3(0, 0.76, 2.32 * z), Kit.team(1.15))
	return kit


## Several archer posts in a row, under one roof of shingles, closed at the ends. See [method _gateway] for
## [param goes_on].
func _archer_gallery(goes_on: int) -> Kit:
	var kit := Kit.new()
	var tall := 2.5
	for z: float in [-1.0, 1.0]:
		for x: float in [-1.9, 0.0, 1.9]:
			kit.box(Vector3(0.18, tall, 0.18), Vector3(x, 0, 1.8 * z), DARK_WOOD)
			kit.box(Vector3(0.12, 0.8, 0.12), Vector3(x, tall - 0.75, 1.55 * z), DARK_WOOD, Vector3(36 * z, 0, 0))
		kit.box(Vector3(4.0, 0.2, 0.2), Vector3(0, tall, 1.8 * z), DARK_WOOD)
		# To stand behind, with gaps to shoot through.
		kit.box(Vector3(4.0, 0.95, 0.12), Vector3(0, 0.45, 2.06 * z), LIGHT_WOOD)
		for i in 4:
			kit.box(Vector3(0.45, 0.55, 0.12), Vector3(-1.5 + i, 1.4, 2.06 * z), WOOD.lightened(0.06 * (i % 2)))
		for i in 2:
			kit.cylinder(0.36, 0.36, 0.07, Vector3(-1.0 + 2.0 * i, 0.95, 2.13 * z), Kit.team(1.0 - 0.2 * i), Vector3(90 * z, 0, 0), 8)
	kit.roof(Vector3(4.7, 1.35, 4.0), Vector3(0, tall + 0.18, 0), Kit.team(0.62), Vector3(0, 90, 0))
	kit.box(Vector3(4.0, 0.14, 0.24), Vector3(0, tall + 1.48, 0), DARK_WOOD)
	for side in 2:
		if goes_on & 1 << side:
			continue
		var x := 1.98 * (side * 2 - 1)
		for z: float in [-1.0, 1.0]:
			kit.box(Vector3(0.12, tall, 0.95), Vector3(x, 0, 1.4 * z), WOOD)
		kit.box(Vector3(0.16, 0.24, 3.9), Vector3(x, tall, 0), DARK_WOOD)
		kit.rod(Vector3(x, tall + 1.4, 0), Vector3(x, tall + 2.9, 0), 0.05, DARK_WOOD)
		kit.box(Vector3(0.05, 0.6, 0.95), Vector3(x, tall + 2.2, 0.5), Kit.team(1.15))
	return kit


## One leaf of a gate, a metre wide: it hangs at the origin and reaches along x. See [method Building._hang_doors].
func _gate_leaf(height: float, iron_bound: bool) -> Kit:
	var kit := Kit.new()
	for i in 4:
		kit.box(Vector3(0.24, height - 0.06, 0.12), Vector3(0.125 + 0.25 * i, 0.04, 0), WOOD.lightened(0.09 * (i % 2)))
	for z: float in [-1.0, 1.0]:
		for x: float in [0.05, 0.95]:
			kit.box(Vector3(0.09, height - 0.06, 0.06), Vector3(x, 0.04, 0.08 * z), DARK_WOOD)
		kit.box(Vector3(1.0, 0.16, 0.06), Vector3(0.5, height - 0.18, 0.08 * z), DARK_WOOD)
		for i in 3:
			var y := height * (0.14 + 0.32 * i)
			kit.box(Vector3(0.97, 0.15, 0.05), Vector3(0.5, y, 0.1 * z), DARK_IRON)
			if iron_bound:
				for j in 4:
					kit.box(Vector3(0.06, 0.09, 0.05), Vector3(0.125 + 0.25 * j, y + 0.03, 0.13 * z), IRON)
		kit.box(Vector3(0.07, 0.3, 0.06), Vector3(0.88, height * 0.36, 0.12 * z), IRON)
	return kit


# Nature ------------------------------------------------------------------------------------------

func _pine() -> Kit:
	var kit := _conifer(Color("2f5a40"), 1.1, 3, 0.85)
	return kit.cone(0.2, 0.55, Vector3.UP * 3.32, SNOW, Vector3.ZERO, 5)


func _spruce() -> Kit:
	return _conifer(Color("3b6136"), 0.98, 5, 0.72)


func _conifer(needles: Color, wide: float, layers: int, apart: float) -> Kit:
	var kit := Kit.new().bending(0.012)
	kit.cylinder(0.12, 0.22, 1.0, Vector3.ZERO, DARK_WOOD, Vector3.ZERO, 5)
	for i in layers:
		var radius := wide * (1.0 - 0.75 * i / layers)
		kit.cone(radius, 1.5 - 0.1 * i, Vector3.UP * (0.75 + apart * i), needles.lightened(0.045 * i), Vector3(0, 25 * i, 0), 7)
	return kit


func _birch() -> Kit:
	var kit := Kit.new().bending(0.016)
	kit.cylinder(0.08, 0.15, 2.6, Vector3.ZERO, WHITE, Vector3(3, 0, 2), 5)
	for i in 4:
		kit.box(Vector3(0.2, 0.06, 0.14), Vector3(0.03 * (i % 2), 0.45 + 0.5 * i, 0.06), DARK_IRON, Vector3(0, 70 * i, 0))
	var leaves := Color("8b9a45")
	for ball: Array in [[0.62, Vector3(0, 1.7, 0)], [0.55, Vector3(0.45, 2.1, 0.15)], [0.5, Vector3(-0.42, 2.25, -0.1)],
			[0.55, Vector3(0.05, 2.75, -0.05)], [0.34, Vector3(0.1, 3.5, 0)]]:
		kit.ball(ball[0], ball[1], leaves.lightened(0.05 * ball[1].y - 0.05), 1.0)
	return kit


func _oak() -> Kit:
	var kit := Kit.new().bending(0.007)
	kit.cylinder(0.2, 0.36, 1.4, Vector3.ZERO, WOOD.darkened(0.15), Vector3.ZERO, 6)
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.0)
		kit.cylinder(0.07, 0.13, 1.1, Vector3.UP * 1.1, WOOD.darkened(0.2), Vector3(rad_to_deg(0.75) * out.z, 0, -rad_to_deg(0.75) * out.x), 4)
	var leaves := Color("55733a")
	for ball: Array in [[1.0, Vector3(0, 1.75, 0)], [0.75, Vector3(0.85, 1.5, 0.25)], [0.72, Vector3(-0.75, 1.55, 0.4)],
			[0.7, Vector3(0.05, 1.45, -0.85)], [0.62, Vector3(0.35, 2.55, -0.25)], [0.55, Vector3(-0.4, 2.5, 0.2)]]:
		kit.ball(ball[0], ball[1], leaves.lightened(0.07 * ball[1].y - 0.12), 0.8)
	return kit


func _dead_tree() -> Kit:
	var kit := Kit.new().bending(0.006)
	var bark := Color("6b5f55")
	kit.cylinder(0.09, 0.24, 2.4, Vector3.ZERO, bark, Vector3(4, 0, -5), 5)
	for i in 5:
		kit.cylinder(0.01, 0.07, 1.0 - 0.1 * i, Vector3(0.03 * i, 1.0 + 0.28 * i, 0.03 * i), bark.lightened(0.05), Vector3(48, 137 * i, 0), 4)
	return kit


func _rock() -> Kit:
	var kit := Kit.new()
	kit.ball(0.5, Vector3(0, -0.22, 0), STONE, 0.75)
	return kit.ball(0.28, Vector3(0.5, -0.1, 0.2), DARK_STONE, 0.8)


func _tuft() -> Kit:
	return _blades(14, 0.55, 0.32, Color("6f7d45"))


func _dry_grass() -> Kit:
	return _blades(9, 0.5, 0.2, Color("a08f5f"))


func _blades(count: int, height: float, spread: float, color: Color) -> Kit:
	var kit := Kit.new().bending(0.5)
	for i in count:
		var angle := TAU * i * 0.382
		var out := Vector3.BACK.rotated(Vector3.UP, angle) * spread * sqrt(float(i) / count)
		kit.leaf(0.12, height * (1.0 - 0.35 * (i * 7 % count) / count), out, color.lightened(0.06 * (i % 3)), Vector3(8 + 22.0 * i / count, rad_to_deg(angle), 0))
	return kit


func _fern() -> Kit:
	var kit := Kit.new().bending(0.4)
	for i in 7:
		var turn := 360.0 * i / 7.0
		var out := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(turn))
		kit.leaf(0.3, 0.62, out * 0.03, Color("4f7040").lightened(0.06 * (i % 2)), Vector3(48, turn, 0))
		kit.leaf(0.2, 0.5, out * 0.03, Color("5b7d47"), Vector3(24, turn + 25.0, 0))
	return kit


func _bush() -> Kit:
	var kit := Kit.new().bending(0.06)
	var leaves := Color("4c6636")
	for ball: Array in [[0.42, Vector3(0, -0.06, 0)], [0.32, Vector3(0.36, -0.05, 0.12)], [0.3, Vector3(-0.3, -0.04, 0.2)], [0.26, Vector3(0.05, 0.32, -0.12)]]:
		kit.ball(ball[0], ball[1], leaves.lightened(0.1 * ball[1].y), 0.85)
	for i in 7:
		var way := Vector3(0.4, 0, 0).rotated(Vector3.UP, 2.4 * i)
		kit.ball(0.045, way + Vector3(0, 0.32 + 0.05 * (i % 3), 0), Color("a8433a"))
	return kit


func _reeds() -> Kit:
	var kit := Kit.new().bending(0.16)
	for i in 9:
		var angle := 2.4 * i
		var foot := Vector3.BACK.rotated(Vector3.UP, angle) * 0.13 * sqrt(i)
		var high := 1.1 + 0.18 * (i * 5 % 4)
		kit.leaf(0.11, high, foot, Color("7c8448").lightened(0.05 * (i % 3)), Vector3(6, rad_to_deg(angle), 0))
		if i % 3 == 0:
			kit.cylinder(0.05, 0.05, 0.26, foot + Vector3.UP * high * 0.86, WOOD, Vector3.ZERO, 5)
	return kit


func _daisies() -> Kit:
	return _flowers(Color("e9e6da"), WHEAT)


func _poppies() -> Kit:
	return _flowers(Color("c8503c"), DARK_IRON)


func _bluebells() -> Kit:
	return _flowers(Color("7a83d0"), Color("a9b0ea"))


func _flowers(petals: Color, heart: Color) -> Kit:
	var kit := Kit.new().bending(0.5)
	for i in 6:
		var angle := 2.4 * i
		var foot := Vector3.BACK.rotated(Vector3.UP, angle) * 0.17 * sqrt(i)
		var high := 0.26 + 0.07 * (i * 5 % 3)
		kit.leaf(0.08, high + 0.05, foot, Color("64783f"), Vector3(0, rad_to_deg(angle), 0))
		kit.cylinder(0.1, 0.05, 0.06, foot + Vector3.UP * high, petals, Vector3(14, rad_to_deg(angle), 0), 4)
		kit.cone(0.045, 0.04, foot + Vector3.UP * (high + 0.055), heart, Vector3(14, rad_to_deg(angle), 0), 3)
	return kit


## A cell of a field: furrows with ears of wheat on them.
func _wheat() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(2.0, 0.3, 2.0), Vector3.DOWN * 0.28, Color("5a4632"))
	for row in 4:
		var x := -0.75 + 0.5 * row
		kit.still().roof(Vector3(0.42, 0.12, 2.0), Vector3(x, 0.0, 0), Color("6a5239"))
		kit.bending(0.2)
		for i in 6:
			var foot := Vector3(x + 0.05 * (i % 2), 0.05, -0.83 + 0.33 * i)
			var gold := WHEAT.darkened(0.1 * ((i + row) % 3))
			for j in 5:
				kit.leaf(0.17, 0.72 - 0.07 * (j % 3), foot + Vector3.BACK.rotated(Vector3.UP, 1.3 * j) * 0.07, gold.lightened(0.05 * (j % 2)), Vector3(10, rad_to_deg(1.3 * j), 0))
	return kit


## Leaps in shaders/fish.gdshader. Its nose points along -z.
## An open book on a lectern among old stones. Its pages glow.
func _tome() -> Kit:
	var kit := Kit.new()
	kit.cylinder(1.5, 1.6, 0.18, Vector3.ZERO, MOSSY_STONE.darkened(0.15), Vector3.ZERO, 8)
	for i in 5:
		var at := Vector3(0, 0.1, 1.35).rotated(Vector3.UP, TAU * i / 5.0 + 0.6)
		kit.box(Vector3(0.34, [1.5, 0.8, 1.9, 1.1, 0.6][i], 0.26), at, MOSSY_STONE, Vector3(4, 72.0 * i + 34.0, 5))
	kit.cylinder(0.22, 0.34, 0.85, Vector3.UP * 0.18, STONE, Vector3.ZERO, 6)
	kit.box(Vector3(0.95, 0.08, 0.68), Vector3(0, 1.02, 0), DARK_WOOD, Vector3(18, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.4, 0.07, 0.54), Vector3(0.2 * side, 1.11, 0), EMBER, Vector3(18, 0, 8.0 * side))
	return kit


func _fish() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.12, 0.2, 0.34), Vector3(0, -0.1, 0), Color("9fb0b5"))
	kit.cone(0.1, 0.22, Vector3(0, 0, -0.17), Color("8496a0"), Vector3(-90, 45, 0), 4)
	return kit.cone(0.13, 0.22, Vector3(0, 0, 0.38), Color("71838d"), Vector3(-90, 45, 0), 4)
