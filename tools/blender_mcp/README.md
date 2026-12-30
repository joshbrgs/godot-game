# Skarnhold Blender MCP

An MCP server for making Skarnhold's models in Blender with Claude, and checking them in Godot.

    Claude Code ──stdio──▶ blender-mcp (this package) ──TCP 127.0.0.1──▶ skarnhold_bridge.py inside Blender
                                     └──▶ godot --headless (import, inspect, tests)

## Two Blenders

| | Live | Headless |
|---|---|---|
| What | A Blender window you watch and can touch | A Blender without a window, started and owned by the server |
| Starts | Any Blender you open, once the startup link is installed; or the `blender_open_window` tool | By itself on the first call that needs it |
| Port | 9876 | 9877, or any free one |
| Good for | Making a model together, fixing by hand | Batch work, exports, tests, when you're away |

In `auto` mode (the default) the window is used whenever one is open, and headless otherwise. `blender_set_mode` fixes
one. They have **separate scenes**: `save_blend` in one and `open_blend` (or `blender_open_window` with the file) in the other.

## Setup

    cd tools/blender_mcp
    uv sync
    uv run blender-mcp-install     # links the bridge into Blender's startup scripts (--remove undoes it)

`.mcp.json` at the root of the project registers the server with Claude Code, which asks once before starting it.
`godot` and `blender` are found on PATH, then in `~/.local/bin`, then in `/Applications`. `SKARNHOLD_MCP_GODOT_BIN`,
`SKARNHOLD_MCP_BLENDER_BIN` and `SKARNHOLD_MCP_MODE` (`auto`, `live` or `headless`) override that. Start Blender with
`SKARNHOLD_MCP_DISABLE=1` to leave the bridge off.

## Conventions

- Metres. Models stand on z = 0, with their origin at the bottom centre.
- They **face +Y in Blender**, which is -Z, the game's forward, after export (a test checks this).
- Colours as hex from the palette in `tools/build_models.gd`. Materials marked `team=True` carry the owner's colour
  (the flag is in the glTF extras; the game doesn't read it yet).
- Sources go in `art/blender/` (Godot ignores that folder), and exports in `art/models/` as `.glb`.

## Tools

| | |
|---|---|
| Which Blender | `blender_status`, `blender_set_mode`, `blender_open_window`, `blender_stop_headless` |
| Look | `scene_info`, `object_info`, `render_preview` (pictures from framed views: front, back, left, right, top, three_quarter, rts) |
| Make | `create_primitive`, `transform`, `duplicate`, `delete_objects`, `clear_scene`, `set_material`, `add_modifier`, `apply_modifiers`, `join_objects`, `apply_transforms`, `set_origin`, `run_python` |
| Files | `save_blend`, `open_blend`, `import_file` (glb, gltf, fbx, obj, stl) |
| Finish | `validate_model` (ground, centre, scale, materials, triangle budget, size, bones), `export_model` (writes the .glb, then reports what Godot sees) |
| Godot | `bake_model`, `godot_import`, `godot_inspect_model`, `godot_run_tests`, `godot_run_script` |

`run_python` runs anything inside Blender. The bridge listens on 127.0.0.1 only; keep it that way.

## Tests

    uv run pytest          # drives a real headless Blender and Godot, about 10 s

## Into the game

Units and buildings are drawn by `shaders/model.gdshader`, from flat meshes whose vertices carry colour and movement
(see `tools/model_kit.gd`). `bake_model` (or `tools/bake_blender_model.gd`) turns an exported .glb into one:

- material colours become vertex colours, and materials marked `team=True` a shade of the owner's colour;
- objects with the custom properties `skarnhold_part` (`LEG_A`, `LEG_B` or `ARM`), `skarnhold_pivot_y`, `skarnhold_pivot_z`
  and `skarnhold_swing` move like `ModelKit.moving()`, so legs walk and weapons swing.

Point the data at the .res (`body_mesh` in `data/units/*.tres`), and bake its icon with
`godot --path . -s res://tools/bake_icons.gd -- <name>`, then import (`godot_import`) before anything loads the new icon.
`maps/siege_sandbox.tscn` (F6) puts siege engines beside the sandbox army, to look at them in the game.

Made this way so far, each as `art/blender/<name>.blend` → `art/models/units/<name>.glb` → `<name>.res`:

| Unit | Source | Moving part |
|---|---|---|
| Siege Ram | `siege_ram.blend` | the beam, about the ridge (0, 2.0, 0), swing 0.35 |
| Catapult | `catapult.blend` → `siege_catapult` | the arm, about the skein (0, 0.65, -0.1), swing -1.1 |

`build_models.gd` still makes the old `ram.res` and `catapult.res`, which nothing uses now.

The plain **House** is made by a script, `art/blender/house.py`: a timber-framed cottage under thatch (tier 1) and a
longhouse with a stone ground floor and a jettied timber storey (tier 2), each alone and as part of a row (see
`row_models` in `BuildingData`). In Blender, `export_all(<project>/art/models/buildings/house)` from that file (run it
with `run_python`) builds the eight of them, writes `house_<tier>_<goes_on>.glb`, and lays them out for `house.blend`. Then bake
each into the `.res` beside it, and `bake_icons.gd -- house_1 house_2`. Materials there carry `skarnhold_surface`
(`WOOD`, `STONE`, `THATCH`, `SHINGLES`, `PLASTER`), which the bake turns into the same textures as `ModelKit.cover()`.
They are made at full size: a building from Blender doesn't go through `build_models.gd`, which stretches the others.

The **Tavern**, **Market** and **Smithy** are made the same way, by `art/blender/town_buildings.py`, which builds on
`house.py` and puts props from `props.py` in them. The tavern is a stone taproom under a jettied storey, with a porch and
a sign; the market is stalls under a canopy, then a hall with an arcade and a bell turret; the smithy has an open front
with the forge at the back under its chimney, and gets stone walls as it grows. The **Barracks** is a long framed hall with
shields along the front, then a stone one with a watch tower; the **Stable** a thatched barn with stalls open under a
lean-to and a hay loft; the **Mill** a timber smock mill, then a stone tower mill with a stage around it, with sails in the
owner's colours. The **Keep** is a stone great hall with its gable to the street, the arms of the house over a
great door, and a tall tower behind it under a spire in the owner's colours; it gains round turrets and a taller spire as
it grows. `export_all(<project>/art/models/buildings)` writes `<building>_<tier>.glb` for all of them; bake each
into the `.res` beside it.

The other peoples' **Houses** and **Keeps** come from `art/blender/peoples.py`: the Vikingr's halls of dark staves with
bowed walls under a roof of turf like an upturned boat, its keel rising to carved beasts at the ends; the Elves' hollow
elder trees with galleries round them; the Dwarves' wheel-shaped doors in fronts of cut stone at the foot of a crag; the
Orcs' log huts under domes of hides held down with bones; and the Goblins' clay mounds. Each house has two tiers, alone
and in rows like the plain House, and each keep three. `export_all(<project>/art/models/buildings/peoples)` writes
`<people>_house_<tier>_<goes_on>.glb` and `<people>_keep_<tier>.glb`; `baked_path()` in that file says which `.res` each
is baked into (`<people>_house_<tier>.res` alone, `joined/<people>_house_<tier>_<goes_on>.res` in a row), where the
factions look for them.

The pieces delves are put together from come from `art/blender/dungeons.py`: floors with their ceilings, walls, posts,
pillars and doors of the lost mine (rock held up by timber, rails, a vein of ore) and the temple (flagstones, dressed
blocks, a statue in a niche, iron doors), and the chests, braziers, spiders' eggs and webs that every kind shares
(`DelveRoom._model()` takes `<kind>_<piece>` before `delve_<piece>`, so the temple has its own bronze fire bowls).
`export_all(<project>/art/models/interiors/dungeon)` writes `<piece>.glb`; bake each into
`art/models/interiors/<piece>.res`.

Rigged people (the roadmap's first graphics step) won't fit this: they need a second way to draw units, with `Skeleton3D`
and `AnimationPlayer`.
