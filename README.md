# Skarnhold

A fantasy real-time strategy game in the spirit of Halo Wars, but with bases you can
build anywhere. Godot 4.8, typed GDScript. Everything is gray-box for now.

**[How to run it](RUNNING.md)** on Windows, macOS, Linux and Xbox, and what a Switch would take.

Open the project in Godot and press F5, then choose a map size, opponents and difficulty. Destroy
all of the others' finished keeps to win.

`maps/sandbox.tscn` (open it and press F6) has ready-made armies and a passive enemy camp for
trying things out; F2 sends an enemy wave.

## Controls

| | Mouse and keyboard | Gamepad (Xbox names) |
|---|---|---|
| Camera | WASD / arrows / screen edge, Q/E, wheel | Left stick, right stick |
| Select | Click, drag, double-click for same type | A, hold A to paint, double-tap |
| Move, attack, gather, help build | Right-click | X |
| Attack-move (fight on the way) | F, or its button and then a click | RT |
| Add to selection / queue orders | Shift | LT |
| Build menu (with a worker) | B or the buttons, `[` `]`, R to rotate | Y, D-pad left/right, up to rotate |
| Train or upgrade (with a building) | B or the buttons, `[` `]` to choose, X to cancel | Y, D-pad left/right, down to cancel |
| Rally point (with a building) | Right-click | X |
| Cancel | Esc | B |
| Look at a keep | H, or click the minimap | Press left stick |
| Menu (pauses) | Esc with nothing selected, F10 | Start |
| Upgrades | T or the button | Press right stick |
| Repair (with a worker) | Right-click a damaged building | X |
| Next idle worker | `.` or the button | |
| Stance / patrol to the pointer | V / P, or the buttons | D-pad up / LT + D-pad up |
| Stop / demolish | X / Delete | D-pad down / Back |
| Whole army / on screen | Tab / Space | LB / RB |
| Control groups | Ctrl+0-9, 0-9 | |

Hold and drag to draw a wall; double-click a section to select everything connected to it.
The same list is in the game, under Controls in the main menu and the pause menu.

## Layout

    core/        event bus, commands, state machine
    components/  reusable parts: Mover, Health, Attacker, Producer, Selectable
    ai/          computer opponent: spending, placement, army
    fog/         fog of war: vision grids, remembered buildings, ground shader
    economy/     accounts, costs, income, resource sites
    entities/    units and buildings, with their data classes
    progression/ building tiers, upgrade trees, research
    systems/     Match and what it owns: terrain, navigation, placement, entities, combat, commands
    player/      camera, input, selection, placement ghost
    data/        unit, building and upgrade stats (.tres)
    art/         models, icons, fonts (each with its licence)
    tools/       scripts that make the models and icons
    ui/          HUD, menus, settings, and theme.tres, which styles all of it
    maps/  tests/

## Rules of the codebase

- **Change the match only through a `Command`.** Input and AI submit commands; they hold ids
  and plain values so that replays or multiplayer stay possible.
- **New content is data.** Add a `.tres` in `data/`, and list buildings on the map's root node.
- **Simulate in `_physics_process`** (30 ticks per second, interpolated). `_process` is for
  camera and UI only.
- **Everything must work on a gamepad.** Use `PlayerController.pointer()`, not the mouse position.

## Maps

`MapPlan` generates a map from a size, a number of players and a seed. Every player gets the same
slice of land around the centre: home resources, expansions, forests and small lakes. Only the
hills differ. Rivers run between the slices from a lake in the middle, and armies cross them at
fords. `realm_tests` checks that everything can be reached for several sizes and seeds.

The small valley (`maps/skirmish.tscn`, `maps/sandbox.tscn`) is laid out by hand.

What keeps large maps fast: the ground, trees and navmesh are split into blocks; units on long
trips share the middle of their route (`NavigationSystem.find_path()`); and a new building only
re-routes units whose way it affects.

## Land and camps

Keeps and storehouses can be built anywhere. Everything else has to be within reach of a finished
keep (`build_radius`), and each keep upgrade widens that. Posts mark the border while placing.

Neutral camps (`data/camps/`) guard an Old Mine (gold), a Forgotten Shrine (essence) or a Wayside
Tavern (homes and Sellswords for hire). Beat the guards, then keep fighting units next to the
building for 8 seconds to take it (`CaptureSystem`). These buildings can't be destroyed, and enemies
can take them back. Camps further from the players' starts are stronger. Neutrals are simply one
more player without a keep (`Match.neutral`).

## Looking after an army

- Workers **repair** finished buildings for about a third of the price, in proportion to the damage.
- Units that haven't been hit for a while **rest** near a keep and slowly recover (`RecoverySystem`).
- **Menders**, trained at the Shrine, heal whoever is worst off nearby, and walk over when idle.
- Only wounds close; fallen soldiers don't come back.
- **Stances** say what idle units do: aggressive ones chase far, defensive ones return after a short
  chase, and those holding position don't take a step.

## Roads

Everyone moves 25% faster on the dirt roads that come with a generated map, and 50% faster on roads
that players build. Pick the Road with a worker, then hold and drag like for a wall. Roads cost 2 wood
and 1 gold a cell, can go anywhere you have explored, and serve enemies just as well. Units make a
detour over a road if that is quicker. Buildings can go on top of roads, which removes them there.
`RoadSystem` keeps them and finds the way; the AI links its keeps and far-off markets with them (`AiRoads`).

## Walls and sieges

Pick the Palisade with a worker, then hold and drag to draw a wall. Walls can stand anywhere. Every
section is a building of its own, with its own health and upgrades; double-click one to select
everything connected to it, and upgrade it all at once. One section can hold one of these:

- **Gate**: only its owner's units can pass. It has to be in a straight part of the wall.
- **Arrow, Crossbow or Ballista Tower**, for infantry, armour and riders, and siege units. The last
  two need a Stone and a Fortified Wall. Building another one replaces it.

Units ignore walls unless one is in their way. Against stone, everything but siege weapons does
about a third of its damage. **Rams** hit hard from close by, **Catapults** outrange every tower and
hurt whatever is near the target, and a **Siege Tower** sent to an enemy wall lets its owner's units
climb over that section for as long as it stays there. On generated maps the AI walls in its first
keep (`AiWalls`).

Gates and docked siege towers are passages in `NavigationSystem`: links on a navigation layer that
only one player's searches use, so pass the player to `find_path()`.

## Saving

Each match has a save made from the pause menu and an automatic one, made every three minutes and
whenever you leave. They are in `user://saves`. Every system packs its own state into plain values
(`save_state()` / `load_state()`), and `Match` calls them in the right order. When you add
something that changes during a match, add it there too: `save_tests` loads a match and checks
that saving it again gives the same result. Raise `MatchSave.VERSION` if old saves stop working.

## How building anywhere works

Cells are reserved when a site is placed, but it only blocks movement once a builder starts,
so distant sites can't be used as instant walls. The navmesh is split into 32 m chunks and only
the affected ones are re-baked, on a background thread. See `systems/navigation_system.gd`.

## Economy

- **Wood** comes from trees, which workers chop. **Gold** comes from veins, mined by hand, by a
  market, or both: a market earns by itself, and its owner's workers can keep mining around it.
  **Essence** comes from shrines.
- Workers carry loads to the nearest keep, market or storehouse, so build those close by.
- Markets and shrines work on any ground, but earn 3x on a gold vein or ley line. Off a site,
  buildings of the same kind within 16 m share one income, so packing them together doesn't pay.
- Each player can have 8 workers (`EconomySystem.WORKER_LIMIT`).

Trees are data in `Forest`, not nodes. They take up build cells but don't block movement; groves
are listed on the map's Forest node.

Costs are paid when ordering. Cancelled training and sites nobody has started on are refunded
in full; demolishing returns up to half. Keeps and barracks raise the population cap, up to 60 in
the valley and 80 to 120 on generated maps, by size.

## Upgrades

Buildings are upgraded with gold, one tier at a time; training there pauses meanwhile.

| Building | Tier 2 | Tier 3 |
|---|---|---|
| Keep | Stronghold: +2 workers, +10 population | Citadel: the same again |
| Barracks | War Hall: Rider, Ironguard | Siege Works: Siege Ram, Catapult, Siege Tower (needs a Stronghold) |
| Market | Trading Hall: +50% income | |
| Shrine | Sanctum: Stormcaller, +50% income (needs a Stronghold) | |
| Watchtower | Bastion: +75% health (needs a Stronghold) | |
| Palisade | Stone Wall: 3x health, resists all but siege | Fortified Wall: 6x health (needs a Stronghold) |

Every kind of building has its own upgrade tree on top of its tiers (T, the right stick, or the
Upgrades button). A building works on one thing at a time; training only pauses for a new tier.

- **Shared** upgrades, such as Sharpened Steel, are done once and count for everything the player
  owns, even if that building is lost later.
- **Work on the building itself**, such as Arrow Galleries, which let a keep shoot, counts only for
  the one it was done to, and is lost with it.

Tiers are `BuildingTier` resources inside `data/buildings/*.tres`. The rest are `Technology`
resources in `data/technologies`; a new one also has to be added to the ResearchSystem node in
`maps/match.tscn`, and then shows up in the panel by itself. `Upgrader` does the work and keeps what
belongs to its building; `ResearchSystem` keeps what is shared. Read stats that upgrades can change
from the unit or building, not from its data.

## Combat

Spearmen beat riders, riders beat archers, archers beat spearmen. The numbers are the damage
`multipliers` in `data/units/*.tres`; `test_counter_triangle` fails if a change breaks this.

Ironguards are sturdy all-rounders that Stormcallers melt. Siege Rams only attack buildings.

Units are squads of up to six soldiers that share one health pool and one path (`Squad`). As it
empties, soldiers fall for good: the squad keeps its lower health and damage. Destroying enemies
earns experience, and with it ranks from Private to Captain. Each rank adds 12% health and 8%
damage, and shows as a chevron.

Idle units defend themselves within a leash and then return. A plain move ignores enemies; an
attack-move doesn't. If a target is walled off, units break through the nearest building.

## AI

`AiPlayer` only issues commands and gets no bonuses; difficulty changes how often it thinks and
when it attacks. `AiEconomy` scores every possible purchase and buys or saves for the best,
`AiPlacer` picks the spot, `AiScout` explores, and `AiArmy` gathers, defends, and attacks in
groups. It is bound by the fog of war too: `AiIntel` holds what it has seen and remembers.

## Fog of war

Each player has a 2 m vision grid. Ground is unexplored (black), explored (dimmed) or in view.
Units in the fog are hidden; buildings stay as last seen, even if destroyed since. You can only
build on explored ground. In a skirmish both sides know the land around their first keep.
Anything that shows or targets the enemy must ask `FogSystem`. The sandbox has fog turned off.

## Look

Every model is put together from boxes, cones and cylinders by `tools/build_models.gd`, so there are
no files from elsewhere apart from the two fonts. After changing it, make the models and then the
icons, which are photographs of them:

    godot --headless --path . -s res://tools/build_models.gd
    godot --path . -s res://tools/bake_icons.gd

One shader, `shaders/model.gdshader`, draws all of it: it puts in the team's colour, moves legs and
weapons on the graphics card, and darkens what is in the fog of war. To use a model from Blender
instead, set it as the `body_mesh` of a unit or in the `models` of a building; vertex colours with an
alpha of 1 are drawn as they are, and with 0 are tinted with the team's colour.

## Tests

    godot --headless --path . --import      # once after cloning
    godot --headless --fixed-fps 30 --path . res://tests/test_runner.tscn

Add `-- test_name` to run just some of them.

## Roadmap

- [x] Camera, selection, move orders
- [x] Free placement and navmesh updates
- [x] Combat and counters
- [x] Economy, production, population
- [x] Basic AI opponent, victory and defeat
- [x] Fog of war
- [x] Wood, manual gathering, worker limit
- [x] Building tiers, an upgrade tree for every kind of building
- [x] Generated maps up to 1 km across with rivers and lakes, minimap, menus
- [x] Squads with experience and ranks
- [x] Saving and loading
- [x] Buildings near keeps only, neutral camps to capture
- [x] Walls with towers and gates, siege units
- [x] Repairs, healing, stances and patrols
- [x] Roads that make travel quicker
- [x] Models, icons, a title screen, a new HUD, settings

What comes next, and ideas for later, are in [ROADMAP.md](ROADMAP.md).
