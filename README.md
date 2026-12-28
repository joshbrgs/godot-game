# Godot RTS

A fantasy real-time strategy game in the spirit of Halo Wars, but with bases you can
build anywhere. Godot 4.8, typed GDScript. Everything is gray-box for now.

Open the project in Godot and press F5 to play the sandbox map. In it, F2 sends an enemy wave
and F3 restarts.

## Controls

| | Mouse and keyboard | Gamepad (Xbox names) |
|---|---|---|
| Camera | WASD / arrows / screen edge, Q/E, wheel | Left stick, right stick |
| Select | Click, drag, double-click for same type | A, hold A to paint, double-tap |
| Move, attack, help build | Right-click | X |
| Attack-move (fight on the way) | F | RT |
| Add to selection / queue orders | Shift | LT |
| Build menu (with a worker) | B or the buttons, `[` `]`, R to rotate | Y, D-pad left/right, up to rotate |
| Cancel | Esc | B |
| Stop / demolish | X / Delete | D-pad down / Back |
| Whole army / on screen | Tab / Space | LB / RB |
| Control groups | Ctrl+0-9, 0-9 | |

## Layout

    core/        event bus, commands, state machine
    components/  reusable parts: Mover, Health, Attacker, Selectable
    entities/    units and buildings, with their data classes
    systems/     Match and what it owns: terrain, navigation, placement, entities, combat, commands
    player/      camera, input, selection, placement ghost
    data/        unit and building stats (.tres)
    ui/  maps/  tests/

## Rules of the codebase

- **Change the match only through a `Command`.** Input and AI submit commands; they hold ids
  and plain values so that replays or multiplayer stay possible.
- **New content is data.** Add a `.tres` in `data/`, and list buildings on the map's root node.
- **Simulate in `_physics_process`** (30 ticks per second, interpolated). `_process` is for
  camera and UI only.
- **Everything must work on a gamepad.** Use `PlayerController.pointer()`, not the mouse position.

## How building anywhere works

Cells are reserved when a site is placed, but it only blocks movement once a builder starts,
so distant sites can't be used as instant walls. The navmesh is split into 32 m chunks and only
the affected ones are re-baked, on a background thread. See `systems/navigation_system.gd`.

## Combat

Spearmen beat riders, riders beat archers, archers beat spearmen. The numbers are the damage
`multipliers` in `data/units/*.tres`; `test_counter_triangle` fails if a change breaks this.

Idle units defend themselves within a leash and then return. A plain move ignores enemies; an
attack-move doesn't. If a target is walled off, units break through the nearest building.

## Tests

    godot --headless --path . --import      # once after cloning
    godot --headless --fixed-fps 30 --path . res://tests/test_runner.tscn

Add `-- test_name` to run just some of them.

## Roadmap

- [x] Camera, selection, move orders
- [x] Free placement and navmesh updates
- [x] Combat and counters
- [ ] Economy, production, population
- [ ] Basic AI opponent
- [ ] Fog of war, heroes, god powers, second faction
