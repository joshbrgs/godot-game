# Skarnhold

A fantasy real-time strategy game in the spirit of Halo Wars, but with bases you can
build anywhere. Godot 4.8, typed GDScript.

**[How to run it](RUNNING.md)** on Windows, macOS, Linux and Xbox, and what a Switch would take.

Open the project in Godot and press F5, then choose a map size, opponents and difficulty. Destroy
all of the others' finished keeps to win.

`maps/sandbox.tscn` (open it and press F6) has ready-made armies and a passive enemy camp for
trying things out; F2 sends an enemy wave. `maps/siege_sandbox.tscn` is the same with siege engines added.

## Controls

| | Mouse and keyboard | Gamepad (Xbox names) |
|---|---|---|
| Camera | Drag the map (can be switched off), WASD / arrows / screen edge, Q/E, wheel | Left stick, right stick |
| Select | Click, Shift and drag for an area, double-click for same type | A, hold A to paint, double-tap |
| Move, attack, gather, help build | Right-click | X |
| Attack-move (fight on the way) | F, or its button and then a click | RT |
| Add to selection / queue orders | Shift | LT |
| Build menu: behind its button at the lower right; with no worker chosen, free workers go and build it, the first planned first; with a building chosen, its Build tab | B or the button opens it, Esc closes it; B again, a click, or drag a building onto the land; `[` `]`, R to rotate | Y, D-pad left/right, up to rotate |
| Jobs: put a free worker on wood, ore, fields or hunting, or take one off | − and + in the Jobs panel above the build menu | |
| Train or upgrade (with a building) | B or the buttons, `[` `]` to choose, X to cancel | Y, D-pad left/right, down to cancel |
| Turn / move a building that stands | R / Shift+R, or its buttons | D-pad up / LT + D-pad up |
| Rally point (with a building) | Right-click | X |
| Cancel | Esc | B |
| Look at a keep, or your caravans | H, or click the minimap | Press left stick |
| Menu (pauses) | Esc with nothing selected, F10 | Start |
| Upgrades | T or the button | Press right stick |
| Notices: what the boards of the towns ask for | O or the button | |
| Army, armoury and wagons, also in person | I or the button | LT + press right stick; in person, press right stick |
| Explain what is selected | N, or click its panel | LT + press left stick |
| Repair (with a worker) | Right-click a damaged building | X |
| Post a unit in a keep, village or tower | Right-click the building | X |
| Board a boat, land, fish | Right-click the boat, a place on land, a shoal | X |
| Next idle worker | `.` or the button | |
| Stance / patrol to the pointer | V / P, or the buttons | D-pad up / LT + D-pad up |
| Abilities; again for the next spell | G, or their buttons | LT + D-pad down |
| Sleep until morning | Z, or the button at night | LT + Back |
| Sneak | C, or the button | LT + B |
| Raise a ladder at the nearest enemy wall | J, or the button | LT + LB |
| Lead a squad in person (your own, if none is selected), and let go again | Enter, or the button | LT + Y, Back |
| Stop / demolish | X / Delete | D-pad down / Back |
| Whole army / on screen | Tab / Space | LB / RB |
| Sections I to VIII of the army: pick, add, put the selected in | 1-8 or the cards, Shift+1-8, Ctrl+1-8 | |
| Remember any selection | Ctrl+9 or 0, then 9 or 0 | |
| Train five at once | Shift-click | LT + A |
| All of one kind: army, foot, shields, archers, horse, siege (Shift adds) | Alt+1-6, or the troop buttons | |
| Formation: square, line, wedge, column, loose, shield wall, circle | Alt+Q W E R T Y U, or the buttons | |
| Your own formations: use / save how the selected stand | Alt+7-0 / Ctrl+Alt+7-0, or click / Ctrl-click 1-4 | |
| Army orders: charge, hold, advance, fall back | The Orders buttons; the bar folds away with its heading | |

In person:

| | Mouse and keyboard | Gamepad (Xbox names) |
|---|---|---|
| Walk, look, run | WASD, mouse, Shift | Left stick, right stick, press left stick |
| Strike, draw a bow, or gather a spell | Hold left and let go; the longer, the harder | RT |
| Raise shield or weapon, ease the bow, or use what is in the left hand | Right-click | LT |
| Choose the side of a blow or block | Flick the mouse that way while you press | Flick the right stick |
| Sneak / ability | C / G | B / Y |
| The other weapon | Q | D-pad right |
| Over the shoulder, or through your captain's eyes | V | RB |
| Gate, horse, ladder, siege engine or wall weapon; hold it to chop a tree or dig at your mine | E | X |
| Follow me / hold / charge, for your squad and whoever is near | 1 / 2 / 3 | D-pad left / down / up |
| Orders to the army: which section, then what | Tab, 1-8 (0 for all), point and click | LB, D-pad, right stick and A |

Somebody sent where nobody can get goes as close as possible. Hold and drag to draw a wall, road or bridge; double-click a section to select everything connected to it.
The same list is in the game, under Controls in the main menu and the pause menu.

### Sections and formations

An army has **eight sections**, as on a battlefield: I is the foot, II the archers, III the horse and IV the engines, until you put somebody in another
(V to VIII are free). Each has a card at the edge of the view with what it is made of, how many soldiers are left and how they stand, and a pennant over it in the field.
A section stands in **one formation of its own**: line, shield wall, loose order, wedge, column, square or circle. It keeps that wherever it is sent,
and several sections line up together: foot in front, archers behind them, engines at the back and horse on the wings.

As captain you command the same sections from among them. Tab (LB) opens a wheel: choose a section, then go there, follow me, charge, advance, hold,
fall back or a formation. Everybody within 140 m hears it, and those who follow march behind you in their formation.

Every soldier is **somebody of their own**: they walk to their own place, pick a foe, strike in their own time and bleed from their own wounds, so a line breaks up
into single fights once it meets another. `Ranks` runs that, `ArmyFormation.field` says where everyone stands, and `SectionCommand` carries the orders.
A `Unit` of a few soldiers is still what finds the way and is hired; Shift-click hires five at once.

**Each formation has its use** (`core/drill.gd`), as long as they keep it; attacking somebody in particular breaks it.

| | Good for | Bad for |
|---|---|---|
| Line | everybody gets to fight | nothing in particular |
| Shield wall | blows and arrows from the front, and it stops a wedge | slow, and open from behind |
| Wedge | breaks into a line after a run-up, and scares it | open flanks; useless against a wall or square |
| Square | horse breaks on it, no open flank | a good mark for archers; rather slow |
| Circle | as safe from every side | hardly moves, hits back weakly |
| Loose | few arrows and stones find anybody | weak up close and against horse |
| Column | marches a fifth faster | bad to be caught in |

With equal numbers, each of these wins the fight that it is for. Those who are sent off together **march in step** (`systems/marches.gd`):
everybody at the pace of the slowest, those ahead holding back, so that the line arrives as a line. Computer players form up against what they see.

Squads strike at whoever runs away while they are in reach, and then get on with what they were told. Only aggressive ones hunt them down.

### Trading and your party

Whoever keeps a finished building stands at its door, and as captain you can **trade** with them (E): merchants have a little of everything, innkeepers meals,
farmers grain and fishers fish, both cheaper, and smiths arms, armour and ore. You pay with the realm's gold and carry what you buy. They pay
half of what they ask, have only so much, and get new stock every morning. It is the inventory page: your pack on the left, yourself in the middle, their wares on the
right. Anybody you aren't at war with trades with you.

Your **party** is you and every squad that follows you. Away from a keep or a village with a tavern it lives on the food in your pack, in theirs, or in a wagon beside you: one and a half
for each soldier a day. The line below the view says for how many days that lasts.

Every squad has **spirits**. Full stomachs, victories, and a round in the tavern raise them. Hunger, marching on without sleep, defeats, comrades who fall, and a realm where people go hungry lower them.
Those who have had enough grumble, then say that they will leave, and then do. `TradeSystem` and `CompanySystem` have the numbers.

### What has to come first

Some buildings are locked until you have earned them; their card in the building menu says what is missing.

| Building | Needs |
|---|---|
| Tavern | a house |
| Archery range, smithy | a barracks |
| Stable | a barracks and a market |
| Library | a market |
| Siege works | a Stronghold and a smithy |
| Cemetery | somebody of rank who has fallen |
| Aviary | a library and two battles won |

It counts for computer players as well. `needs`, `victories` and `needs_fallen` of `BuildingData` say so, and `Feats` checks them.

An **aviary** keeps a raven, and a second one when improved. With the aviary selected, order it somewhere as you would set a rally point: the raven flies there, tells you how many enemies it sees,
and circles for a while, and you see what it sees. Then it comes home to rest. As long as an aviary stands, a captain's orders reach every section, not only those within 140 m.

A **smithy** is open on three sides: walk in to trade with the smith at the anvil.

### Things that break

`Debris` is a small simulation of falling and bouncing, with gravity, spin and friction. Felled trees tip over away from whoever cut them and shake the
ground, bombs flatten the trees they hit, stones and bombs knock pieces out of walls, palisades topple away from the last blow, and
ramparts and buildings cave in. All of that is for the eye: rubble blocks nobody, there is a limit to how much there is, and nothing is drawn
where you can't see. Bombs do take trees away for good.

What it does to people is up to `CollapseSystem`, seen or not: a tree kills up to two soldiers of each squad below it, a palisade up to three of those
it falls on, and rubble up to two of those right beside. It doesn't care whose they are. In person, a mark around the aim shows where it comes from
while there is still time to step aside. Workers who fell trees know how, and aren't hit.

- **Siege engines** lose pieces with each blow. Below half of their health they creep and load slowly. In the end rams and catapults fall
  apart, and towers topple over, onto whoever stands there. A third of their wood can be picked up.
- **Shields** wear out with what they take, twice as fast from clubs and stones. A squad whose shields broke is hurt more by blades and
  arrows. In person you have your own shield, which wears each time it stops a blow; parrying in time costs it nothing. Rest near a keep or
  at a camp to mend them. Shields that you had made for a squad are gone for good. The Oathwall never breaks.

**Artillery has weight** (`systems/scars.gd`). Stones and blasts dig craters, which fill up after some minutes. They throw enemy
soldiers off their feet, the harder the closer they stood; those lie there for a moment, then get up and walk back to their
place. Riders, large beasts and whoever you lead in person stay on their feet. Every hit by a ram or an engine can knock a hole
into stone walls where it lands, with a heap of stones below, until the wall is repaired. Holes are only to look at: nobody gets through
before the wall is down.

## Layout

    core/        event bus, commands, state machine
    components/  reusable parts: Mover, Health, Attacker, Producer, Selectable
    ai/          computer opponent: spending, placement, army
    fog/         fog of war: vision grids, remembered buildings, ground shader
    economy/     accounts, costs, income, ore deposits, gathering
    entities/    units and buildings, with their data classes
    progression/ building tiers, upgrade trees, research, factions, tomes
    systems/     Match and what it owns: terrain, navigation, placement, entities, combat, commands
    player/      camera, input, selection, placement ghost
    data/        unit, building and upgrade stats (.tres)
    art/         models, icons, fonts (each with its licence)
    tools/       scripts that make the models and icons; blender_mcp/ makes them in Blender with Claude ([README](tools/blender_mcp/README.md))
    ui/          HUD, menus, settings, and theme.tres, which styles all of it
    maps/  tests/

## Rules of the codebase

- **Change the match only through a `Command`.** Input and AI submit commands; they hold ids
  and plain values so that replays or multiplayer stay possible.
- **New content is data.** Add a `.tres` in `data/`, and list buildings on the map's root node.
- **Simulate in `_physics_process`** (30 ticks per second, interpolated). `_process` is for
  camera and UI only.
- **Everything must work on a gamepad.** Use `PlayerController.pointer()`, not the mouse position.

## The long way: from wanderer to ruler

*You begin as* under New match says how a match opens. **Quick start** is the one above. **Wanderer** is the other, suggested at first: you are alone,
in person, with a sword and twelve gold, and nobody has heard of you (`WandererSystem`). What to do next stands at the top left.

| | How you get there | What it brings |
| --- | --- | --- |
| **Wanderer** | You begin as one | Chop wood at any tree, dig where there is ore in the ground, hunt, and do what the notices in the hamlet ask for. What you gather is in your pack, and the merchant buys it |
| **Captain** | Three followers, from the innkeeper: 40 gold for the first and 20 more for each after that, and a name of 5, 10 and 15 | The merchant sells you wagons for 120 gold, once your name is worth 25 |
| **Founder** | One wagon and 40 wood: look down on open ground, and lend a hand until the village stands | Workers who gather and build by themselves. Your pack is emptied into the stores when you come home |
| **Lord** | Three wagons and 40 wood for a keep | The land seen from above, and everything that a quick start has. The others notice you, and wait two days |
| **Ruler** | A name of 120 | The others listen when you offer a truce, and the hamlet swears to you |

- **Your name** grows by 5 with each notice, by a quarter with each enemy beaten, by 10 with a village and 25 with a keep.
- **The hamlet** belongs to the free folk, who are at war with nobody. It lies 50 to 95 m from the valley where you begin, and no other people
  settles in that valley before you have a keep. Notices there are smaller, and never need an army. What you are asked to hunt is marked on the compass.
- **Until you have a keep nobody is at war with you**, only wolves, bandits and what comes at night. You heal in the hamlet and at a camp, which you can
  pitch at any hour by looking down.
- **Struck down**, you wake up at the inn with half your gold and an empty pack.

## Maps

`MapPlan` generates a map from a size, a number of players and a seed. Every player gets the same
slice of land around the centre: home resources, expansions, woods, a few open fields and small lakes. Only the
hills differ. Sizes go from 256 m, for an evening, to 3 km, meant for months of play across saves. The largest needs about 3 GB of memory and a minute to load. Rivers run between the slices from a lake in the middle, and armies cross them at
fords. With **Land** set to **Isles** under New match, the rivers are wide and have no fords, so nobody
gets to the others without boats or bridges. `realm_tests` checks that everything can be reached for several sizes and seeds.

**Mountains** stand in every slice, and nobody can cross or build on them. In first person they rise 50 to 130 m, with more ranges beyond the
edge of the map (`Vista`) and a sky with clouds, sun, moon and stars (`sky.gdshader`). From above only a fifth of that height is shown, or they would hide the
battlefield: `MapPlan.rises` holds the rest, and the shader parameter `tall` adds it.

**The world ends in sea and mountains.** Around the land lies a strip where nobody builds (`Coast`, 32 or 64 m wide): beaches that go down into the
sea, or ranges too steep for anyone. Each player's slice ends the same way, and rivers run out into the sea. What lies beyond the map, open water with
far isles or more mountains, is only for the eye (`Vista`). Matches saved before this keep the map they had.

**Water** (`water.gdshader`) is clear and turquoise where it is shallow, with a net of light on its bed, and deep blue further out.

**Buildings, walls and roads clear the ground they stand on**: trees and stones in their way are gone for good.

The small valley (`maps/skirmish.tscn`, `maps/sandbox.tscn`) is laid out by hand.

What keeps large maps fast: the ground, trees and navmesh are split into blocks; units on long
trips share the middle of their route (`NavigationSystem.find_path()`); and a new building only
re-routes units whose way it affects. Camps nobody is near are asleep (`Slumber`).

## Land and camps

Keeps, villages, camps and lumber yards can be built anywhere, and boathouses on any shore. Everything else has to be within reach of a finished
keep or village (`build_radius`), and each upgrade of those widens that. Posts mark the border while placing.

Neutral camps (`data/camps/`) guard an Old Mine (ore), a Forgotten Shrine (Menders) or a Wayside
Tavern (homes and Sellswords for hire). Beat the guards, then keep fighting units next to the
building for 8 seconds to take it (`CaptureSystem`). These buildings can't be destroyed, and enemies
can take them back. Camps further from the players' starts are stronger. Neutrals are simply one
more player without a keep (`Match.neutral`).

## In person

Select a squad of soldiers and press Enter to go on as its captain, [alone](#alone-or-with-your-squad). The match runs on at the same speed; you just can't
build or manage anything from there.

- **You look over your captain's shoulder**, or through their eyes: V (RB on a gamepad) changes between the two, and so does "View in person" in
  the settings. With nobody to fight they turn where they walk, and you can look around them and see their face. The camera comes closer when a
  wall, a tree or the ground is in its way. You aim at whatever is in the middle of the screen either way (`Captain._take_aim`).
- **Your squad** stays on the field, and comes when you call.
- **Blades** hit [what they touch](#hit-boxes-and-hurt-boxes), nearly three times as hard when drawn all the way back. **Arrows and spells** fly where you
  aim them, arrows drop on the way.
- **A bow** is drawn like a real one: the string comes back in a V and the arrow slides back along the bow until its head rests on your hand,
  so the arrow is how you see the draw; there is no meter. The view narrows a little at a full draw. A hardly drawn arrow flops out and
  falls short; a full one flies fast and far, and still drops. Hold a full draw more than two seconds and your arms begin to shake and the
  aim wanders; ease off or let go. Letting go kicks the view back a little. Arrows stay stuck where they land for a while.
- **Whoever you hit** shows at the top of the view, with their name and what is left of them: red for their health, pale for what the
  blow just took, which drains away. It fades out a few seconds after the last hit. A hit to the **head** does two and a half times the harm, and kills a soldier without a helmet at
  once, however weak the shot. Part of every blow on your squad is meant for you: the bar with your name shows how you are. Trolls and lords are too tough for that. You carry 24 arrows; keeps, walls and camps refill them.
- **Raise your weapon** to stop part of what comes from the front, and much more with a shield. Raise it just as the blow falls and it does
  nothing, and throws the other one off for a moment.
- With your squad along, your soldiers are listed by **name and rank** in the bottom left. The first is you, and those at the end of the list fall first. From above
  they are just a squad, but yours keeps a **gold crown and ring**, and a gold diamond on the minimap. A soldier who becomes a lord keeps their name. There is no minimap in person, but a compass.
- **The compass** across the top shows your keeps and villages, and inns, enemy keeps, lairs, mines, digs and tomes that you know of and that are near. What you look at says its
  name and how far it is. **X** (or A) puts a **waypoint** where you look, and takes it away when you look at it again. **M** opens the **map**, a page of the book, where a click
  does the same. You can have five at once, and one is gone when you get there. `Landmarks` keeps them, `Compass` and `MapPage` show them.
- **Sprint** with Shift (or a press of the left stick): hold it, or tap it to keep going until you stop. It is faster than any soldier marches, and lasts about ten seconds
  before you are out of breath.
- **The other weapon** (Q, or D-pad right): those who shoot also carry a sword, and everyone else a bow. You can [choose what is in each hand](#two-hands). Only you use it; the rest of the squad
  keeps to what it knows. A weapon with a name only helps with its own kind.
- **Horses**: lead riders, or buy horses for a squad on foot next to one of your **stables** (E, or the horse button from above; 15 gold and 10 food for each soldier). Horses need a
  run-up and turn wide at a gallop. Blows from a gallop hit up to twice as hard, and people in the way are run over, but spears and
  anything big stop a horse dead. A squad on horseback counts as cavalry, so spears hurt it more, and it can't sneak. E gets off
  and on again; on foot they lead their horses along.
- **Losing a horse**: every horse, stag and wolf has wounds of its own (the brown bar above your health is yours). Blows aimed low hit it instead of
  the rider, about a third of other blows do too, and a gallop into spears nearly always kills it. If it dies you are thrown: on the ground
  for a moment, hurt, and on foot. Press E to take a comrade's horse, to catch a loose one, or to buy what is missing at a stable. Dead horses are gone.
- **Siege engines** (E next to one): your squad pushes a ram, catapult or steam cannon while you aim it. A ring shows where the stone comes
  down, which can be twice as far as the engine shoots by itself. It works the same with a **watchtower** and with **what stands on a wall**, once
  you are up there: ballistas, catapults, cauldrons. They stop shooting by themselves while you aim them. If the engine
  breaks, you go on with your squad.
- **Boats** (E on the shore next to one of yours): take the helm, and your squad goes aboard as its crew. Forward and back pull
  on the oars and run goes faster; left and right put the rudder over, the more the faster it goes, and it carries way for a while.
  You stand aft on deck and rise and roll with the swell. A War Galley's ballista shoots where you aim it. E again near a shore
  brings everybody ashore; going back above the map leaves the squad aboard. If the boat sinks, they go down with it.
  `HelmCommand` and `LedState` do it.
- **Call out** to the squads around you to follow, hold or charge.
- When your squad falls, you choose which soldier to be next, or go back above the map.

`Captain` is only eyes, hands and controls. It sends a `SteerCommand` every tick and a `BlowCommand` for each blow, and `LedState` carries them out. `SwapCommand`, `RideCommand` and `ManCommand` are for the other weapon, horses and engines. An engine is
led in place of the squad, which follows as its crew; a weapon on a wall is a `post_id` of the squad that uses it.
Everybody's second weapon is in `data/sidearms`, unless `UnitData.sidearm` says otherwise.

**The woods** look different from there: trees one walks under, grass and ferns up to the knees, mist, and light that falls through
gaps in the leaves. "Woods in person" in the settings chooses between Rich, Light for weaker computers and browsers, and Simple,
which keeps the trees as they are from above. `Forest` swaps its models, and `Undergrowth` moves squares of grass along with the
player; `tools/build_grass.gd` makes the blades.

### Alone, or with your squad
You go in person **alone**. The captain steps out of the squad, and the other five carry on as a squad of their own: they finish what they
were told to do, stay where they are, and come when you call them (1 or D-pad left), like every other squad nearby. A lone captain stands four times as much
as one soldier of a squad. When you go back above the map, the captain walks back and falls in; if you die, one of the others is the first
who can go on. Together they still count as one squad for your population. "In person: With the squad" in the settings brings the others along instead, as described
under [Your squad](#your-squad). `PartySystem` takes squads apart and puts them together again.

### Hit boxes and hurt boxes
- Every soldier has **hurt boxes** for legs, body and head, and one more for a mount (`HurtBoxes`). They grow with the model, so new models need no setup.
- A blow is a **blade that moves through the air** (`Swing`): cuts go from one side to the other, mauls and maces come down from above, spears go straight. It only hits
  what it touches on its way. Where it touches you decide with your aim: heads take 60% more (20% in a helmet), legs 20% less.
- One-handed weapons stop in the first body. Two-handed ones go on through two or three, with half the force each time.
- Arrows you aim use the same boxes. And blows at you have to meet your body too: half way through raising a weapon they commit to a direction, so you can **step aside**.
- "Show hit boxes" in the settings draws all of it, for trying out new weapons and models. Squads that fight each other don't use any of this.

### Sides
- **Blows** come from the right, the left, above, or straight ahead. Flick the view that way as you draw back; a gold mark around the aim shows
  the side. Without a flick, a single weapon goes back and forth. Cuts sweep, a blow from above is 15% harder but narrow, a thrust
  is a bit weaker and reaches further. Axes can't thrust, and spears hardly do anything else.
- **Blocks** without a shield have a side as well: flick towards the orange mark of the blow that is coming. On the right side you stop most of it, and all of it just in time;
  on the wrong one hardly anything. A shield covers every side. "Blocks without a shield: Every side a little" in the settings does without all this.
- **They do the same.** Between two blows, whoever faces you holds a weapon up on one side, shown as a pale blue bar. Blows from there lose two thirds
  of their force, unless they come from a maul or great axe drawn all the way. They tend to guard where you struck last, so change sides. While they raise a weapon they are open.
- **They see blows coming.** As you swing, a third of them read the side in time and hold their weapon up there, more than half
  behind a shield. A third step back from a strong blow instead.
- **Footwork.** Against a captain alone, after each blow they step back, bide their time for a moment and circle you at the edge of their reach,
  turning now and then, and step in again when they are ready. Badly hurt, they keep further off and wait twice as long.
  Those told to hold their ground stand still. Fights alone are short, as in Mount & Blade: each foe that reaches you takes about a
  fifth of your health a blow, and no more than two of a squad come at you at once.

`Swing.Side` is always as the captain sees it. `Attacker` chooses for soldiers, and `BlowCommand` and `SteerCommand` carry the captain's.

### Two hands
Each hand holds something of its own, in **two sets** that Q (D-pad right) changes between. Choose them on the Equipment page (T in person): pick a hand, then what goes there.

| | |
|---|---|
| One-handed + shield | Left button strikes, right button blocks |
| One-handed + a second weapon | Each button strikes with its own hand. You can't block |
| One-handed + torch | Lights your way at night, and shows you from almost twice as far away |
| Two-handed: greatsword, great axe, maul | Slow, long and hard. Blocks better than a sword alone. The maul staggers a whole squad, the great axe a little |
| Bow, staff | Both hands |
| A spell in either hand, or one in each | Hold that hand's button until it is gathered, then let go |

You start with whatever your soldier carries, a dagger and a torch. A smith makes the rest for you alone, the two-handed ones from the second tier on (Army page). They stay
yours when a captain falls. Each one is a file in `data/arms` ([ArmData](economy/arm_data.gd)) with its model in `art/models/hands`: right hand on the grip at the origin, blade along +y.

### Your squad

With "In person: With the squad" in the settings, the others come along and have minds of their own:

- They walk with you, ahead, beside and behind, but not in step, and they don't turn when you do. Whoever falls far behind catches up.
- When you stand still for a while they look around, stroll, talk to each other, or gather at a fire.
- Each picks an enemy within about 11 m, goes there and fights. They come back when you walk off.
- **1** has them follow, **2** has them wait where they are, and **3** sends them at enemies up to 24 m away for a while. The squads
  within earshot do the same.
- They speak up when they see somebody coming, when somebody falls, when you are badly hurt, and when they are bored.

In mines, halls and on walls they walk in your footsteps, one behind the other. `Companions` has all of it, `LedState` keeps it going, and
`Squad` or `RiggedSquad` draws them.

### Axe and pick

Hold E (X on a gamepad) at a tree or in front of your own mine. You put the weapon and the shield away and take the axe or the pick, until
you strike, guard or stop working. Workers carry an axe when they are after wood, and a pick otherwise. Both tools are
[made in Blender](#models-from-blender).

### Great weapons with a name
Six two-handed weapons exist once each. They turn up wherever [named weapons](#dig-sites) do: in dig sites, in the chests of mines and temples, and in keeps. And **lords**
may take one from above the hearth when their keep is breached, the likelier the bigger the keep; beat them, and it is yours. Lords who are archers have a bow with a name.

| | | |
|---|---|---|
| Winterbite | Greatsword | Full blows slow whoever they hit |
| The Long Vigil | Greatsword | Blocks far better |
| Swiftsorrow | Greatsword | Strikes more often |
| Hearthcleaver | Great axe | Heals you by a fifth of the harm it does |
| Barrowlight | Great axe | Lights your way, full blows go on burning, and it is worse for whatever the sun burns |
| Hillbreaker | Maul | Staggers for longer, and is hard on buildings |

Give one to your captain's squad on the Army page, or put it on in the inventory, and it is what you hold in both hands, as long as that hand is set to "your own". It hits 30% harder than one from a smith.
Any squad that fights with blades can bear one, but only a captain has its power. Each is an `ItemData` in `data/relics` like every weapon with a name, whose `arm` names the file in `data/arms` that a captain holds.

### Spells by hand
Spells are chosen for a hand like weapons. **Firebolt** and **Healing Hands** everyone knows; the others come from [tomes](#tomes-and-practice), or from being a caster who knows them.

- They cost **magicka**, the blue bar: 100, and 4 more with each level. 5 come back each second. There is no other rest between them.
- Hold the button until the light in your hand has grown, or nothing happens. Bolts fly where you aim, and the rest lands where you look.
- Those that hurt have about a third of the force a caster squad gives them. Might makes them stronger.
- **The same spell in both hands**: gather both and let go of either. It hurts or heals twice as much, for 1.7 times the magicka.
- With a spell in the left hand you can't block. For the last one out, only rest by a fire heals, not spells.

`effort` and `gather` of an `Ability` are its cost and how long it takes. `Arms.SPELLS` lists those that can be held.

### How a fight feels

- **Squads fight man to man.** When two squads meet they stand in two ranks facing each other. The front rank steps out to a foe
  each, faces him and strikes in its own time, shields up between blows, while the rear rank waits behind. A shield wall stays
  shoulder to shoulder with shields raised instead of stepping out. Whoever is struck gives ground, a shield wall less, and wins it
  back slowly, so the line bends where the blows fall.
- **Running blows land harder.** On foot, every metre a second that you close on whoever you hit adds 8% to the blow, up to 40%;
  backing away takes up to 15% off. On horseback the gallop counts instead. It is only for the eye: the squad still deals one blow and
  shares one pool of health.
- **You see blows coming.** Whoever strikes at a captain by hand raises the weapon for up to 0.6 seconds first, and an arc around the aim
  shows from where. Raise your own just then to parry, or step out of reach. Going backwards is slow, so you can't back away for ever.
- **Hits show.** Whoever is struck flinches and flashes, your weapon stops in him for a moment, the world holds still for a
  heartbeat, and the view jolts. Blood flies from flesh, sparks from a weapon or shield held up against you, and grit from walls.
  A red mark means that he is dead. A red arc shows who hurt you.
- **Stamina**, the gold bar above your health, shows while some is gone: 100, and 10 more for each point of Vigour. It comes back
  quickly once you have spent none for a second. Running costs a little, warding off a blow costs some (less behind a shield),
  and a strong blow or a bash costs more. Run out and the bar flickers: you only walk and can't strike hard until it is back to 30,
  and the next blow you ward off breaks your guard, lets half of it through and staggers you.
- **Strong blows**: draw a blade all the way. With the stamina for it (more for heavy weapons) it hits harder and throws whoever it
  meets off balance, stopping a blow they were raising and pushing a lone foe back. Without it the weapon stops short of a full draw.
- **Bash**: strike while you ward off, to push whoever is in front with your shield or hilt. It hurts a little, stops the blow they
  are raising and staggers them for a second.
- **The dead fall over** and lie there for a while, seen from above as well.
- You can draw, or let go, up to 0.3 seconds before the weapon is ready. The blow then comes as soon as it is.
- "Shake and rumble" in the settings turns off the jolts and the gamepad's rumble.

### Bones

Up close everything that lives moves on a skeleton; from afar it is drawn all at once, as before.

- **Beasts**: wolves, boars, deer, spiders, the guardian, the mossback, the hart, the fenwyrm, the cockatrice and the dragon. Their feet stay where
  they are put, they walk or gallop, breathe and look about, and each has its own blows, from a wolf's leap to the dragon's breath. `BeastBones`
  says where the bones are and `tools/bake_beasts.gd` puts them into the models; `BeastBody` moves one, and `BeastPack` a squad of them.
- **Horses, stags and riding wolves** have the same. Their riders sit in the saddle as it moves (`Seated`), carry lances upright, level them
  in a charge, and fall off when they die.
- **Soldiers** cut from both sides and from above, and thrust; hold great weapons and spears without a shield in both hands; draw their bows;
  raise a weapon to where they expect your blow; and hold it up after a victory. `Fighting` decides what, `LedPose` moves the arms.
- **Your own blows**, through your eyes and from outside, are the same ones (`Strokes`): they swing in an arc, go a little past their end, and
  are knocked back by what they meet. Your arms bend at the elbow and come from your shoulders wherever the hand goes (`ViewArm`), and swing along
  while you sprint. The hands are made by `tools/build_models.gd -- hands sword bow`, and so on.

Units that fight each other from above strike as they always did. `Attacker` winds up, `Reactions` draws flinches and bodies, and `Captain`
does the rest.

## Battles between squads

Fights between squads last: two squads of a kind take most of a minute, and most fights end with one side running
rather than dead to the last man.

- Shots count for more than blows, since they land while the enemy is still coming.
- **A shield wall catches blows from the front**: 55% of each blade or arrow. Clubs, engines and spells go
  through it.
- **Flanks and backs are open.** Blows from the side hurt 15% more, and from behind 40% more. Nothing is caught there.
- **Nerve.** Every squad has some. Losing men wears it down, so do blows from the flank or from behind, and so does
  seeing a squad of theirs nearby wiped out or running. A captain or lord of theirs within 20 m halves what they lose.
  Low on nerve they **waver**, and when it is gone, with half of them fallen, they **flee**: they run from the enemy and ignore orders. Once
  nobody is after them they catch their breath and **rally**, and stay on the defensive until given an order. The dead, conjured things, engines, boats and lords
  never run.

## Traps

Any squad can lay a trap for 15 wood: select it near a road or in the woods and press J (LT + LB on a gamepad), or the button. In person,
look down and use it. You can have twelve. On a road it is a **pit with stakes**. In the woods it is a **line from one tree to another**, with
a log full of spikes hanging above.

- Your enemies don't see it. Two soldiers of the first squad fall in, riders lose a horse, a wagon or siege engine loses almost half of its
  health, and all of them are stuck for a few seconds. Then the trap is gone.
- The log hits three soldiers instead of two, but holds the others up only for a moment.
- Whoever **sneaks** sees traps nearby, and takes them apart by sneaking up to them.
- Other rulers put them on the roads around their keeps. Monsters fall for them, too.

## Sneaking

Squads on foot can sneak (C). They are slower, but others only see them from 10 m away, or 4.5 m among trees, and from closer still
at night. The first blow out of hiding hits twice as hard. Striking or being hit ends it. Those who follow a captain sneak along.
The rules are the same for everybody, but the computer doesn't sneak yet.

Nobody sees what goes on **behind their back**, unless they fought within the last 8 seconds. So go round them.

**Assassinations**: in person, with the dagger in either hand, sneak up right behind somebody who hasn't noticed you. Once it says
*Strike now*, one thrust kills them, and you stay hidden. Their comrades next to them turn round, though. Lords and great beasts
(more than 150 health) survive it, but lose a third of their health. Riders are out of reach. Everybody has a dagger in their pack:
put it in a hand on the Equipment page (T). See `LedState.mark()` and `CombatSystem.assassinate()`.

## Crossbows

- **Crossbowmen** are trained at an archery range with a Bowyers' Yard (its second tier). They shoot less than half as often as archers, but twice as
  hard, and through armour: send them at knights and ironguards.
- **In person**, a smith makes you a crossbow (90 gold, 40 wood, 30 ore). Hold to aim, let go to shoot. It needs no drawing and always
  has its full force, its bolts fly flat, and it takes about two and a half seconds to load. You carry 14 **bolts**, apart from your arrows; both are refilled at keeps, walls and camps.

## Commanding an army

From above, the bar over the selection picks troops by kind and sets how they stand. A formation is used for every
move the selected make afterwards, and pressing it makes them form up where they are, facing the way they face.

- **Block** is how squads have always gone together. Mixed kinds still arrange themselves: foot in front, archers
  behind them, horse on the wings, engines at the back. **Line** puts everyone who fights up close in one long rank.
  **Wedge** leads with a point, **column** marches two abreast, **loose** spreads out against arrows.
- **Shield wall**: squads with shields close up in front and lock them. Until their next order they take as little
  from arrows and blades as the Shield Wall ability gives, charges break on them, and they move at half speed.
- Squads keep their place in a formation: pushed out of it, or back from chasing someone, they return to it.
- **Orders**, as in a field battle: **charge** sends the chosen at the nearest enemy, fighting whoever they meet;
  **hold** keeps them where they stand without chasing anyone; **advance** and **fall back** move them 15 m along
  their front, keeping the formation. The whole bar folds down to its heading.
- **Your own**: arrange some squads as you like, select them and Ctrl-click a slot (1 to 4). Clicking the slot later
  puts any selection into that shape, each squad where one of its kind stood. Saved shapes stay between matches.

## Workers and their jobs

Nobody takes up a job unasked. The Jobs panel above the build menu shows how many chop **wood**, dig **ore**, work
the **fields** of a mill and **hunt** from a lodge. + puts the nearest free worker on that job, at a mine, mill or
lodge with room, or for wood near a lumber yard or the keep; − takes one off again.

Workers without a job are free, and the free put up what is planned, like a queue: the first building planned gets
its hands first, two at a time, then the next. Drag a building off the build menu onto the land to plan it, or
place several one after the other. A worker with a job who was sent to build goes back to the job afterwards; a
free one waits for the next plan. Hunting lodges take hunters now, like mines and mills take workers.

## Looking after an army

- Workers **repair** finished buildings for about a third of the price, in proportion to the damage.
- Units that haven't been hit for a while **rest** near a keep and slowly recover (`RecoverySystem`).
- **Menders**, trained at the Library, heal whoever is worst off nearby, and walk over when idle.
- Only wounds close; fallen soldiers don't come back.
- **Stances** say what idle units do: aggressive ones chase far, defensive ones return after a short
  chase, and those holding position don't take a step.

## Roads

Everyone moves 25% faster on the dirt roads that come with a generated map, and 50% faster on roads
that players build. Pick the Road with a worker, then hold and drag like for a wall. Roads cost 2 wood
and 1 gold a cell, can go anywhere you have explored, and serve enemies just as well. Units make a
detour over a road if that is quicker. Buildings can go on top of roads, which removes them there.
Where a road climbs, it is drawn as a flight of steps. `RoadSystem` keeps them and finds the way; the AI links its keeps and far-off buildings with them (`AiRoads`).

## Bridges

Pick the Bridge with a worker and drag from one bank to the other, in a straight line. It is built in
pieces from the bank outwards, and every 2 m costs 12 gold, 30 wood and 4 ore and takes a while. Anyone can
use it, and anyone can knock it down: a gap closes the way, and whoever stands on that piece over deep
water is lost.

## Boats

A **Boathouse** stands at the edge of a lake or river, however far from a keep. It builds boats, takes in fish, and
mends boats that rest nearby. As a Shipyard it builds War Galleys too.

| Boat | What it does |
|---|---|
| Fishing Boat | Goes back and forth between a shoal of fish, where some leap out of the water, and the nearest boathouse. A shoal feeds two boats well |
| Ferry | Carries eight units of any kind. It comes to the shore to meet those sent to it. Send it to a place on land and it lets them off at the nearest shore, from where they fight their way there |
| War Galley | A ballista that sinks boats and shells whatever stands near the shore |
| Longship | The Vikingr have these instead of Ferries: quicker, and the crew shoots. Whoever [lands from one](#vikingr) is stronger for a while |

- Blades can't reach a boat; arrows, spells and towers can. Everyone aboard goes down with it.
- Boats sail over fords, but bridges are in their way. A river blocked by a bridge is safe from them.
- The computer fishes too, once it has its economy going. On maps of isles it ships its army across, waits for everyone, and goes on together.

Boats don't use the navmesh. `WaterSystem` keeps a grid of 4 m cells over all water that is deep enough and
finds the way with `AStarGrid2D`; it also knows which water and which land hangs together. Units aboard are plain
data, as in a garrison (`Unit.passengers`). `AiNavy` runs the computer's boats.

Boats ride the swell (`BoatMotion`): they rise and fall, roll and pitch, small ones more than large, heel into their
turns and lift the bow when they get going. Under way they leave foam behind them and at the bow. Only the hull's
looks move; the unit itself stays level.

## Day and night

A day lasts 12 minutes. At night, packs of wolves, goblins, bandits, werewolves, vampires and trolls come out of the dark and
head for the nearest homes. They get stronger with each night and leave at dawn (`NightRaids`). A ghost is among them only now and then: blades and arrows hardly touch it, magic does.

Two things keep to themselves (`Stalkers`), on some nights only. **The gaunt** is twice as tall as a man and wears somebody's skull. It follows one
of your people through the woods, you before all others, and stands quite still while it is looked at. Look away for too long, or come too
near, and it strikes from behind; hurt badly, it is gone. **Banshees** weep at the water's edge near your homes. Whoever comes within 13 m
hears them scream, which takes the heart out of soldiers and the breath out of you.

Nights are dark and blue. In person you see much less far, as the mist closes in, and now and then something howls, creaks or whispers out
there, near enough to turn around for (`Soundscape.IN_THE_DARK`). Mostly nothing is there.

## The dark lands

From a map of 512 cells on there is one place where **vampires live**, and from 1024 on there are two: a castle of crooked slate towers, a
village under it, a crypt, graves, dead trees, and mist that doesn't lift by day. They are far from where anybody starts.

- **By day** the villagers stand about, and they are no friends of yours. **At night** the vampires themselves are out.
- **They march.** Now and then a host leaves the village after nightfall for the nearest homes, a stronger one each time.
- **The Pale Lord** sits in the last chamber of the castle. Go in by the front door, in person, like into a [mine or a temple](#mines-and-temples).
  As long as the lord lives, nobody can take anything there.
- **Once the lord is dead** no more hosts come, and the castle and its houses can be taken like any other neutral place.

`DarkLands` keeps them, `MapPlan` finds the room for them, and a new match can go without (`MatchSettings.gloom`). Everything there is made by
`art/blender/storybook_gloom.py`, and the inside of the castle by `storybook_rooms.py`.

## Monsters of the deep woods

Where the woods are thickest, far from where anybody starts, something old has its **lair** under rocks and roots. A map has one for every 256 metres
that the land is wide, each of another kind. A lair shows as a red dot on the map once you have found it.

| | Out | Habit | Hardly feels | Can't stand |
|---|---|---|---|---|
| **Mossback** | By day | Among trees its hide averts nearly half of everything more, and mends | Arrows | Spells, and open ground |
| **Hollow Hart** | At night | Calls two wolves, frightens soldiers, and is back in its lair when it is losing, once a night | Arrows | Heavy blows, and daylight, when it can't do any of that |
| **Fenwyrm** | From late afternoon to morning | Spits from nine metres away, which slows people down; its wounds close unless there are new ones | Spells and heavy blows | Arrows |

- Outside its hours a beast sleeps, until somebody comes within eight metres or hurts it. It doesn't go far from its lair.
- From the second night on it comes for workers who are too close.
- Six squads of the right kind can kill one; six of the wrong kind can't. Fighting it tells you which are which, and so do the [notice boards](#notice-boards),
  which pay 450 gold for it and mark the lair.
- Whoever kills it finds its hoard, which often has a weapon with a name in it, and keeps a **trophy** for the rest of the match: 8% more health
  for the army, 6% more speed, or 12% more damage for archers.

- **Rewards** hang at the notice board closest to the lair, at an inn or beside a keep, from the second day on, and stay until somebody earns them.

`Beasts` keeps them. Trophies are `Technology` resources that no building teaches.

### The cockatrice

Some foothills have a **nest** of branches and egg shells, with statues around it that were people once. From morning to evening the **cockatrice** is at home.

- It hurts like any beast, but every eight seconds it lifts its head and **stares**. A moment later one soldier of each squad that still looks at it
  turns to stone and stays there as a statue, and the rest are stiff for a while. Squads that come from behind or turn away feel nothing.
- In person, **look away** when the warning comes, or it costs you a third of your health.
- Six squads of soldiers can do it, and lose about half. Blades hurt it most; arrows and spells hardly do.
- It pays 600 gold, and its trophy makes spells do 15% less harm to your army.

### The dragon

One sleeps under scorched rock at the foot of a mountain on most maps, on a heap of gold. Nobody can wake it early.

- **On the fifth day** smoke rises. **On the seventh** it wakes, and from then on it flies out every day or two to **burn** a town, the
  larger the likelier, circles over it for a while, and flies home.
- **In the air** only arrows, bolts, towers and spells reach it. Crossbows and ballista towers hurt it most; spells hardly do.
- **When hurt enough** it lands and fights on the ground, where blades can reach it.
- Bring a real army: fourteen squads of crossbows at its lair won, and most of them didn't come home.
- It pays 2500 gold on top of its hoard, and its trophy makes the whole army hit 12% harder.

With nights set to none it stays in its lair. `Dragon` flies it, `Beasts` keeps its lair.

### Swamps and drowners

Every new map has **swamps**: green, murky water under willows and trees on stilts, with mist over it and lights at night that lead nowhere.

- Anybody on foot can wade straight through, but only at **half their pace**. A road through a swamp is as quick as any other.
- Nothing can be built in there except roads.
- **Drowners** lie under the water in groups. You can't see them, and nothing tells you where they are, until somebody comes within about five metres
  (eight at night, half of that for those who sneak). Then they come up all around and attack. They don't go far from their water, and lie down in it again once
  everybody is gone. Each night another one joins every group.

`Swamps` places them on the map, `Drowners` keeps who lies in them, and `SwampAir` is the mist and the lights. Matches saved before there were swamps stay without.

### Workers in danger

Workers can't fight. When an enemy who can comes within eleven metres, they drop their work and run to the nearest tavern, home, village or keep, and
stay inside until it is quiet both there and where they work. Then they go on with what they were doing. Whoever is caught on the way is caught. Workers who were told to walk
somewhere do so whatever is there. `Refuge` sends them, for computer players as well.

### The kraken

The outermost part of the sea is too deep for anybody's good. A ship there gets a warning after a few seconds; if it stays for about ten more, the
**kraken** comes up around it and takes it down with everybody aboard. Ships that only pass through on their way to somewhere else are left alone.

## Factions

Choose yours under New match; opponents get different ones as long as there are any left.
The Orcs and the Goblins rest for now (`MatchSettings.RESTING`): nobody can choose or meet them as a people, but matches saved with them go on.

| Faction | Own units | Good at | Pays for it with | Own upgrade |
|---|---|---|---|---|
| The Empire | Legionary for Ironguard, Knight for Rider, Battlemage for Stormcaller | Taxes, markets +20%, taverns +10%, stables train 25% faster, heavy infantry +10% health; see below | Barracks and archery ranges train 15% slower, wood 10% slower | Arcane Wards: Battlemages learn the Ward. Knightly Orders: Knights learn to Ride Them Down |
| The Vikingr | Shieldmaiden for Swordsman, Berserker for Ironguard, Witch for Mender, Longship for Ferry, Bombardier for Siege Ram | Start by the water, army 8% faster, more loot, better boats, axes; see below | Archers -15% damage, walls and watchtowers -12% health | Bear Shirts: Berserkers learn to Rage. Ravens' Doom: Witches learn a second curse. Storm Kegs: Bombardiers hit harder and run faster |
| The Elves | Glade Warden for Archer, Stag Rider for Rider | Archers +12% damage and +8% reach, 15% less from magic; see below | Buildings -15% health, Swordsmen and Ironguards -8% | Silverwood Bows: Glade Wardens reach further and hit harder |
| The Dwarves | Hammerguard for Ironguard, Steam Cannon for Catapult | Walls +35% health, siege engines +20% health and damage, ore 30% faster, mines +25%; see below | Army 8% slower, wood 15% slower, Riders -12% health | Black Powder: Steam Cannons and rams hit harder |
| The Orcs (resting) | Ravager for Ironguard, War Troll for Siege Ram | 12% less from blades and arrows, whoever fights up close +8% damage, the best smiths; see below | 10% more from magic, markets -15%, armies train 10% slower | Blood Oath: Ravagers learn the Blood Oath |
| The Goblins (resting) | Runts for Swordsman, Wolf Rider for Rider, Sapper for Siege Ram | Barracks, archery ranges and stables train 35% faster, and most of it is cheap; see below | Buildings -12% health, homes -45% | Bigger Kegs: Sappers hit harder and run faster |

A faction is a `Faction` resource in `data/factions`, listed in `MatchSettings.FACTIONS`. It holds what it trains
instead of standard units, its effects, models, colours and names. A unit's `stands_for` names the
standard unit it counts as, so upgrades and abilities for that one work for it too. Use
`Match.own_unit()` rather than a standard unit when giving a player something. The sandbox has no factions.

### Empire

- **Taxes** (`tax`). Every villager pays 0.05 gold a second, wherever they live, on top of what they spend at markets and taverns. A home says how much
  comes from it. The Empire also starts with 150 gold more than others (`treasury`).
- **Knights** wear plate, and so do their horses: 150 health to a Rider's 108, 15% less from blades and 25% less from arrows, harder blows, and even on foot
  no pushovers. They are slower, and cost 180 in all rather than 135.
- **Ride Them Down** (`Ability.tramples`), learned at the Stable with **Knightly Orders**, takes the place of the Charge: half of the first blow also hits every
  enemy within 3 m. Spears take the edge off it, and a shield wall stops it altogether.
- **Horses** cost 40% less at their stables (`horse_trade`), for squads on foot and for Knights who lost theirs.
- By computer, they build a stable early and like to ride.

### Vikingr

- **A village by the water** (`by_the_water`). They begin beside a bay that a broad inlet joins to the sea (`MapPlan.bays`), with a boathouse on it and a fishing boat already
  out. No mountains stand in the way there. By computer, they build more boathouses, and sooner.
- **Bombardiers** carry kegs of powder to walls and buildings, and go up with them. They take the place of the Siege Ram, and **Storm Kegs** make them worse.
- **Witches** (`UnitData.knows`, `Hex`) heal like Menders, a little less, and lay curses with G or the button, on everyone hostile within 4 m of a spot up to 12 m away.
  **Winter's Grip** they know from the start: for 9 seconds, half speed, and strikes a third slower. **Ravens' Doom** is learned at the Library: for 12 seconds every blow
  hurts 25% more, wounds don't heal, and they waste away, though never to the last. Shards circle whoever is cursed. Armour against magic makes a curse
  pass sooner, a new one takes the place of the old, and engines and boats don't mind the ravens.
- **From the sea** (`landfall`, `fishing`). Boats are 20% faster and 25% tougher, are built quicker, and catch 30% more. Whoever comes ashore from one is 20% quicker and hits 20%
  harder for 25 seconds.
- **Loot** (`looting`, `plunder`). They find half as much again on those they defeat, and in the stores and chests of keeps they take, and carry off 40% of the
  price of every building they bring down.
- **Axes** (`splits_shields`). Berserkers and Shieldmaidens carry them, hit harder, and split shields twice as fast.

### Dwarves

- **Gold in the rock** (`veins`). Their mines bring in gold with the ore: 35% as much.
- **Powder charges** (`has_powder`, `PowderSystem`). Any squad next to an enemy building can set one with J (LT + LB), the button, or in person by looking
  down at the foot of the wall: 10 wood and 40 ore. The fuse burns for 6 seconds, and then the charge does 450 damage to the building and hurts every enemy
  within 4 m. A ram needs about 16 seconds for that. Enemies who reach the charge put it out, unless one of the Dwarves' squads stands guard over it. Camps in the wild
  are left alone.
- **Buried kegs** instead of pits and lines: on a road, or in any open ground, for 10 wood and 20 ore. Whoever steps on one blows up, and whoever stands next to
  him. They are found and taken apart like any [trap](#traps). Powder never hurts its own side.
- **Homes and keeps out of rock.** A home is a boulder with a round door, and a keep a mountain with a gate, which gets higher with each tier.
- To put a ladder rather than a charge against a wall, use its button.

### Orcs

They rest for now.

- **Thick skin.** Blades and arrows hurt them 12% less, on top of any armour. Only magic gets through it.
- **Born smiths** (`smithcraft`). Whatever a smithy can learn does half as much again for them: +22% instead of +15% from Sharpened Steel, +30% instead of
  +20% from Runeforged Arms. Armour and shields come one tier of the smithy earlier, and a quarter cheaper. Computer players build and improve a smithy
  sooner.
- **Huts** of rough logs under hides, held down with bones. In a row they grow into one long hut.
- Cruelty impresses them; see [below](#a-name-for-cruelty).

### Elves

- **An Elder Tree** (`grows_woods`, `keep_name`) grows where they found a keep, and the keep is inside of it. Over the next three minutes the woods close in
  around the town, and come up between its houses as well. They leave roads, buildings and fields alone, and make way for whatever is built. Trees that are cut come back, slowly
  (`ElderGroves`). Their homes are of ivory stone and living
  trunks, under roofs of turquoise and fern with crowns of leaves above them, and their first watchtower is a platform in a living tree.
- **Wounds close by themselves** (`mends_alone`), away from keeps, campfires and menders: 8 seconds after the last blow, at half the pace of resting near a
  keep, and just as fast among trees. The fallen stay dead.
- **At home in the woods** (`woodcraft`). When they sneak, others have to come 40% closer to see them, and they lose less speed. Their traps take 8 wood instead
  of 15, they may have 20 instead of 12, and each costs one more soldier. They notice other people's traps without sneaking, and step over them.

### Goblins

They rest for now. They live by rules of their own, each a switch in `Faction` that any other people could have too:

- **Meat only** (`eats_meat`). They build no mills, and have no use for one they take. Hunting lodges bring in twice as much, and whoever of others
  falls within 16 m of them is a meal: 12 food for each head of population. Bodies of rank are eaten after 35 quiet seconds, and then there is nobody left to
  bury (`AppetiteSystem`).
- **No sleep** (`never_sleeps`). Nights in the open don't tire them.
- **Crowded mounds** (`brood`). They live in mounds of clay like termites do. Each holds 60% more, their army may be 30% larger than anybody else's, and a
  mound falls apart at little more than half the usual damage.
- **Walls don't stop them** (`climbs_walls`). Squads on foot climb over palisades, and up onto ramparts and down the other side, slowly and without
  ladders. In person, just walk against the wall. Riders and Sappers can't. Catch them on the way up, or from above (`ClimbSystem`).
- **The land dies** around their keeps (`blights_land`). The grass browns and dries up, further out with each day, and no wheat grows there. It recovers slowly
  once they are gone (`Blight`).
- **Cruelty impresses them**, and the Orcs as well (`is_cruel`); see [below](#a-name-for-cruelty).

## Pace

An economy takes time to build. Everyone starts with 120 gold, 100 wood, 100 food and 25 ore, and gets 0.3 gold a
second on top of what they earn. A house takes about 20 seconds for one worker, a barracks 35 and a keep 70; walls,
stairs, earthworks and bridges go up faster, piece by piece. Soldiers take about twice as long to train as before,
and the second and third tiers of a building cost half as much again.

- **Peace at first.** Nobody makes war on anybody while the land is settled: a day on a small map, two on a medium one, up to a week on the
  largest. "Peace at first" in the menu doubles that, or does without. You are warned three hours before it ends. Outlaws and the night keep no peace.
- **Raids come before sieges.** Computer kingdoms first go for what stands far from a keep, and for keeps only later: on a medium map after about
  half an hour on normal.
- **Land makes room.** Each keep after the first, up to four of them, lets you have 15% more units and three more workers. During the peace
  computer kingdoms settle new land rather than build walls.
- **Wholesale.** A finished market sells wood, ore and food by the load of 50, for gold. Each load makes the next of the same kind a fifth dearer,
  until 25 seconds have passed for each of them (`TradeSystem.buy_wholesale`). Computer players use it too.

## Goals beyond winning

Only the last kingdom standing wins. But there are eleven **ambitions** of three steps each on the Legacy page of the book (L or I, then turn to it): villagers,
keeps, conquests, battles, places found, mines and temples, kinds of monster, notices answered, your own level, gold and days. They don't end the
match. Each step is worth 5, 15 and 40 renown.

- **The chronicle** beside them has all news of the match with day and hour, so nothing is lost if you were busy.
- **Your house** keeps the renown of every realm, won or lost, and the start menu lists them all. At 40, 110, 220, 380 and 600 it can send something
  along with the next one: an old map, old soldiers, a full chest, a sword with a name, or a fourth wagon. One each time.
- **Rule on** after a victory keeps the match going for whatever is left to do.

The numbers are in `LegacySystem` and `House`. The house is in `user://house.json`, apart from saved matches. An older save played again never lowers
what a realm was worth.

## News

There are answers and news. **Answers** to what you just did ("Not enough gold") show at once, above everything else. **News** wait in a queue
(`Notices`), and stay for as long as it takes to read them:

| Weight | For example | What happens |
| --- | --- | --- |
| Small | A promotion, a mill finished | No sound. Left out when much is going on, or when there was something like it in the last minute |
| News | A truce offered, a quest done | One at a time, three at most on the screen |
| Grave | The peace is over, a truce broken, a dragon on its way | Before everything else, two seconds longer, even in a fight |

While you fight in person only grave news show. Under a page, in a conversation or on a loading screen nothing does; it comes afterwards. In code,
`EventBus.tell(player_id, text, weight, topic)` is for news, and `EventBus.notice.emit(player_id, text)` for answers.

## Starting out: caravans

A new match on a large map opens in first person: a few words in the dark, and then you walk beside your wagons until they reach a place for
a keep (`Opening`; Space or A skips it). Ten short **lessons** follow, each ticked off once you did it (`Lessons`). They turn themselves off
after the last one; Backspace ends them early, and *Settings* brings them back.

A match begins on the road, with a worker, a unit of soldiers and three **caravans**: an ox, a wagon, and all that settlers need.

- **Three caravans found a keep**, anywhere, and it costs nothing else. Select one and pick the Keep: the three nearest drive there and become
  part of it, and their people build it. Give the order up before they are all there, and those that arrived can go elsewhere.
- **One caravan founds a village** out of reach of your keeps. Within reach, a worker builds it for gold and wood.
- Keeps and villages train more. Caravans are slow and can't fight, so send someone along.
- The first keep comes with its lord. For later ones, send a unit that earned a rank.
- When your last keep falls you are [on your own](#the-last-one-out), unless you have three caravans left. Before your first keep, any caravan or village keeps you in.

`BuildingData.caravans` says how many it takes, `BuildCommand` sends them and `AiSettler` does it for the computer. Tests start
with a keep instead: see `MatchSettings.settled`.

## Nights in the open

Soldiers tire at night, unless they are near a keep, in a village that has a tavern, or at a camp (`RestSystem`). Tired ones move and hit 8%
worse, exhausted ones 20%. They sleep it off in half a night, or slowly by day.

- **Camps**: from 17:00 on, soldiers can light a fire anywhere for 20 wood. Those around it sleep and heal, and eat from your stores: without food,
  nobody sleeps. It burns down in the morning.
- **Sleep** (Z, or the button that shows up at night) passes the time eight times as fast until morning, once you have a keep, a tavern or a camp. An enemy who comes
  close, or the first blow, wakes everyone up. Any key does, too.
- The packs that hunt at night go for camps as well. The computer's armies camp when they are tired.

## Tomes and practice

- **Spells** come from ancient tomes, which are only found in [digs](#dig-sites) and in the chests of [mines and temples](#mines-and-temples). In matches saved earlier some still lie about, guarded by the dead. Bring a unit
  there and beat the guards: from then on, you and all your casters know that spell. Everyone else can still find it elsewhere.
  Fireball, Thunderbolt, Healing Spring, Blink, Vanish, Spirit Wolves, Stone Guardian and Wrath of the North are out there.
- **Aimed spells** show where they will land: click there, or press A. Press G again for the next spell instead.
- **Practice**: every hit makes a unit better with what it hits with: blades, archery or magic, from 0 to 100, for up to 30% more damage.
  The panel shows it.

Spells are `Ability` resources with a strike, healing or summons, listed in the `TomeSystem` of `maps/match.tscn`.

## Dig sites

Barrows, sunken ruins and standing stones hide things that somebody buried for a reason. **Two caravans** found a dig camp next to one, or in open
ground, where there is less to find; never on land that a keep covers. The map shows known sites as pale violet dots.

- The diggers go down **layer by layer**, about a third of a day each and longer further down. They eat, and stop when there is no food.
- Gold, ore and **weapons with a name** pile up at the camp. **Break camp** to load them onto both wagons; see [Wagons](#wagons-and-the-armoury).
  You can stop, go on or leave at any time, and whoever comes later goes on where you stopped. Tomes are read on the spot.
- After the first layer **word gets around**, and the camp is on everybody's map. Whoever takes it takes what lies there, so post guards.
- Each layer tells a little about **who sleeps at the bottom**. In front of the last one the diggers wait for you: break the seal, burn it out
  (150 wood; good against the dead), or bring silver and chains (250 gold; good against a vampire). Some things can't stand the sun either, so the
  hour matters. If nobody stands up to what comes out, the dead take the camp.
- An **ancient vampire** that is losing at night turns into mist. It then sleeps in a lair and hunts in villages at night. Every night leaves tracks: the
  red circle on the map gets smaller until you find the lair. There, or in daylight, it can't slip away.
- Now and then somebody down there wants to talk. Listen closely to how the diggers describe them.
- A named weapon goes to the most seasoned guard who can use it, or else onto the wagons. Each is its own: Grave Oath and Dusk Caller are
  twice as hard on whatever the sun burns, Kingsbane on lords and captains, Sorrowfell on trolls, Hartstring on riders; the Widow's Tooth
  simply hits hardest, Wolfsong and Ravensight strike more often, and Old Mercy turns blades aside. The tooltip says what each does. It
  goes with a unit that becomes a lord, and to whoever strikes its bearer down.

What a place hides is decided when the map is made. `DigSite` holds the state and the odds, `DigSystem` digs, `Fiend` is the vampire at large, and
`DigChoice` lists the decisions, which show up as tiles like units and upgrades and go through `DigCommand`. The AI digs as well (`AiDigger`): it posts guards,
reads the clues and waits for the morning.

## Wagons and the armoury

What a wagon carries is worth nothing until it reaches one of your keeps. There, gold and ore go to the treasury and weapons to the **armoury**.
Loaded wagons set off for the nearest keep by themselves, or go where you send them; give them an escort.

- A loaded wagon that is beaten **changes hands**, with everything on it. Win it back before it is behind their walls, or rob theirs.
- It can't found anything but a new keep, which takes in what is on it.
- The **army screen** (I from above, a tab of the menu in person) lists your squads, what they carry, the armoury and the wagons on the road. Pick a squad, then a weapon to hand it over, or
  click the one they carry to put it back. They have to be close to a keep for that.

### Armour and shields

A set is for a whole squad, and everyone in it is seen wearing it. The **smithy** in the army screen makes them once you have built one, as good as that building's tier. They are handed out near a keep or a smithy; what isn't handed out waits in the armoury.

| | From | Averts | Also |
|---|---|---|---|
| Padded Coats | any smithy | 10% blades, 10% arrows | |
| Mail and Helmets | smithy, tier 2 | 20% blades, 18% arrows, 5% crushing | helmets, 4% slower |
| Plate Armour | smithy, tier 3 | 32% blades, 32% arrows, 12% crushing | helmets, 12% slower |
| Round Shields | any smithy | 5% blades, 12% arrows | |
| Kite Shields | smithy, tier 2 | 9% blades, 20% arrows | 3% slower |
| Barrow Mail | digs only | 28% blades, 24% arrows, 24% magic, 8% crushing | helmets |
| The Oathwall | digs only | 12% blades, 26% arrows, 18% magic | |

- It adds to what they avert already. A **helmet** saves them from being killed by one arrow to the head. Whoever leads a squad in person blocks more with a better shield.
- Archers and casters carry no shields and wear no plate, casters no mail either. Berserkers, sellswords and ravagers need both hands. Nothing fits a troll or a machine.
- When a squad falls, whoever beat it takes what came from a dig. The rest is lost.

Every set is a `GearData` in `data/gear`, listed in `CargoSystem.GEAR`. `BuyGearCommand` has one made, and `Unit.wear` puts it on.

`CargoSystem` moves the goods, `EquipCommand` hands them out, and `ArmyPanel` shows it all.

## Spoils

- **Everybody lies where they fell**, for a day, with what they had on them: a few coins, arrows, food, wood or ore,
  and now and then a good weapon or armour that is still whole (`data/loot/soldier_kit.tres`).
- **In person** you search them right away with E (X on a gamepad), one by one. That is also a way to refill your quiver.
- **From above**, a battle is settled once it is over, like in Mount & Blade: when nobody has fallen for a few seconds and no enemies are
  left there, whoever holds the field gets everything the fallen had, straight into the stores and the armoury. A card says who won, who
  fell and what it was worth. That goes for the chest of a keep
  that fell in that battle, too. While you lead somebody there in person, the others wait until you have searched what you like.
- Heaps of **other things**, like wrecked engines and rubble, still have to be fetched: squads that pass by take what they can carry (20
  for each soldier), and a wagon sent there takes everything. It is yours once it reaches a keep, and lost if they are beaten on the way.
- **Buildings** that are brought down leave a fifth of what they cost, and some gold for everyone who lived there.
- **Keeps** give much more. Beat the lord, and up to 60% of his master's stores and what lies in the armoury are yours at once: all of
  that if it was the only keep, otherwise its share. The lord's own chest stands in the great hall, behind the high seat, for somebody who
  comes in person: gold, food, ore, arms, and sometimes something rare. You can lose all this in the same way.
- Then **rule or raze**: a keep with a new lord keeps what is there. Razed before that, all that it was worth lies in a heap in front of
  the ruins, with the chest, and has to be brought to another keep. Honourable lords don't like that.
- **Wild things** keep a hoard: trolls sit on gold and ore and now and then something with a name, bandits carry a purse, food, arrows
  or arms, ghosts some grave goods, and a barrow king old armour.
- The computer's squads take what they find as well, and its wagons fetch what is worth the trip.

### Prisoners

Some of those who lie on the field are only wounded: about a quarter of the enemy's people (never beasts, the dead or vampires). Whoever wins the
battle and has a keep takes them prisoner, and the report after the battle says so. A lord whose keep falls is taken alive more often than not.

A keep has room for 8 soldiers, and 6 more with each tier; lords don't count. They eat what your people eat. Without room they get away. They are on the
**Spoils** page of the book, next to Court, with four things to do:

| | |
| --- | --- |
| **Ask for a ransom** | Their ruler pays within a while, or refuses. Then they go home as a squad. Bandits have friends who pay half as much at once |
| **Win them over** | After half a day to think (a lord needs a whole one) they join your army for gold. A lord brings his rank and his own squad, and can rule a keep again. Honourable lords won't while their ruler lives |
| **Let them go** | Mercy: honourable lords like it, and their ruler thinks better of you |
| **Have them killed** | Cruelty: you are feared for it, honourable lords hate it, and their ruler holds it against you |

Others hold your people too, and ask you for gold; the same page shows it. Computer players pay when they can afford it, and decide about theirs by what
they need and how cruel they are.

### Trophies

What is left of great monsters hangs in your great hall, and so does the banner of every kingdom that lost a keep to you. Each kind lifts the mood
where your lords settle by 2, up to 14. Whoever takes one of your keeps takes its share of them down.

### Sacking a village

Soldiers who stand at an enemy's village hall, with no defenders within 20 m and nobody in the hall, can sack it: the button with the burning house, J, or the
prompt in person. It takes 12 seconds, and stops if somebody comes to help. There is gold, food and wood for everybody who lived there, a part of
what its ruler has in store, and now and then arms. The villagers flee and the houses burn, but they stand, and people come back in time. There is nothing
more to take for a day and a half.

You will be feared for it, honourable lords frown, and the ruler you robbed remembers it when you ask for a truce. Computer players sack when they are cruel,
poor, or have something to pay back.

`PrisonSystem`, `TrophySystem` and `PlunderSystem` do the three, through `CaptivesCommand` and `SackCommand`. What one ruler holds against another is in
`DiplomacySystem.wrong` and `grudge`, and fades. The trophies are made by `art/blender/storybook_trophies.py`.

### How spoils work

`SpoilsSystem` decides what there is and who takes it, `Spoils` is one heap, and `LootCommand` picks it up in person.

What turns up where is in **loot tables** in `data/loot`, made in the inspector rather than in code: a `LootTable` has what is always
there, and rolls among weighted `LootEntry` lines (goods, arrows, a weapon with a name, a piece of gear, arms that there are many of, nothing, or another table). What
may only be found once makes way for the others when it has been. `relics.tres` is shared by digs, delves and the chests of keeps;
`UnitData.loot` gives a kind of unit its own.

**Weapons with a name** are made of parts (`ItemData` in `data/relics`, listed in `Relics`): `KeenPart` hits harder, `BanePart` is worse
for one kind of foe, `SwiftPart` strikes more often, `WardPart` turns some attacks aside. Rare armour and shields can carry parts as well
(`GearData.parts`). Good weapons without a
name, like a tempered sword, are in `Relics.COMMON`: soldiers leave them behind, and lay them down for anything better. A new weapon is a new resource with a few parts, and a new kind of part is a small script that answers what it is
about.

## You, the captain

In first person, whatever your squad brings down gives **you** experience: the violet bar below your health. So do keeps that you help take,
tomes, and words with your lords. Open your page with L, the crown at the top, or LB from the army on a gamepad.

- Each **level** brings two points for **stats** and one for the **tree of skills**.
- **Might** is for your own blows and shots, **Agility** for speed, **Vigour** makes your squad tougher, and with **Presence** it fights
  harder, while lords and rivals listen more.
- The three branches are Blade, Bow and Banner, with four skills each. Each needs the one before it.
- When you fall, the next soldier you become keeps your levels, but loses what you had gathered towards the next one.
- All of it only counts for the squad that you lead in person. `CharacterSystem` has every number.

## The last one out

When your last keep falls, the match isn't over. One of your soldiers gets away: you, in first person only. The army is gone, whoever took
the keep has the rest of your buildings, and everybody hunts you. It ends when you die. How long you lasted is remembered.

- **Living off the land.** Hold use (E, X on a gamepad) beside a tree to chop wood. Deer run from you unless you sneak; boars don't. You can
  carry 60 wood and 60 food.
- **Camps** are the only place where wounds heal, and healing costs food. Look down at the ground to pitch one, at any hour, for 20 wood.
  Its smoke gives you away, less so among trees and at night. At night you can sleep there.
- **Hunters.** Whoever sees or hears you tells everybody. Bounty hunters come, more of them the longer you live and the more of them you
  kill, and the other rulers send some of their own. They search where you were last seen, wider and wider, and lose the trail after a
  while. The top left corner shows how much they know.
- **Old friends** wait in the wilds; the compass shows those you have heard of. They bring you a wagon, know where to steal one, or join you
  later. They want something first, and some of them sell you, or stab you while you sleep nearby. How your lords felt about you, your charm
  and the truces you broke decide how many. What you notice about them is right about three times out of four.
- **Inns** let you in, whoever owns them. A stranger there may know another friend, and the innkeeper may want the bounty.
- **The way back.** Wagons of others can be taken, too, if nobody watches. Yours follows you, slowly, and is easy to see. Lead it far away
  from their keeps, look down beside it, and found a keep for 40 wood. Only you build it, it takes a while, and they see the smoke. Once it
  stands you have a few people, a little of everything, and the view from above again.

## Halls, taverns and libraries

Walk up to the door of a keep, a tavern or a library in first person and press E (X on a gamepad), or select it from above and press **Go inside**.
Those who follow you come along, up to two squads.

- **The great hall** of your keep: talk to the lord before the high seat, call a feast at the tables, and drink to each guest while it lasts.
- **Last stands happen there.** The doors of an enemy keep are barred until it is breached. If you are there in person, its lord then
  waits in the hall with two guards at most, and the keep is yours once he is beaten. Stay outside for a minute and he comes out to you.
- **Defend your own hall** the same way: your lord fights beside you, and attackers come in through the door, three squads at a time.
- **Taverns**: a round for everyone (25 gold) heartens every squad nearby and takes away weariness. A stranger in the corner sells news of
  a tome, a dig site or a keep you haven't found (40 gold, once a day). At night there are beds.
- **Libraries**: an hour with the oldest book on its lectern (30 gold, once a day) is worth 45 experience to you. The keeper of the books
  knows where ruins, digs and doors in the mountains are (40 gold, once a day). Spells aren't in there: tomes only turn up in digs, mines and temples.

Rooms are real places beyond the edge of the map, each with a navmesh of its own, so everything that works outside works inside.
`InteriorSystem` opens and closes them, `Interior` says what is in one, and `art/blender/storybook_halls.py` makes them,
with furniture from `storybook_things.py`. Whatever asks where a unit
is on the map should use `game.interiors.outside(point)`.

## Proving grounds

Once you have a barracks, workers can put up **proving grounds** (220 gold, 240 wood). They do two things.

**Squads** are trained to higher ranks. Right-click the building with squads to send them in; three find room, five once it is a Hall of Blades. One squad at a time
is taught, the others wait their turn.

| To | Takes | Costs |
|---|---|---|
| Corporal | 100 seconds | 20 gold |
| Sergeant | 200 seconds | 40 gold |
| Lieutenant, only in the Hall of Blades | 340 seconds | 70 gold |

Captains are made in battle and nowhere else. Who has learned all they can comes out by themselves. Computer players train squads there too.

**You** have to fight for it. Go inside in person and talk to the **master-at-arms**. Each kind of bout opens with a win in the one before:

| Bout | Gold | Of the way to your next rank |
|---|---|---|
| 1 against 1 | 20 | a third |
| 2 against 2 | 25 | two fifths |
| 3 against 3 | 30 | half |
| 1 against 2 | 60 | two thirds |
| 1 against 3 | 120 | all of it |

- The blades are blunt. Everybody starts fresh, it is over when you or all of them have yielded, and afterwards you are exactly as well as before. Nobody dies.
- Those you fight are as good as your own rank. Red bars are theirs, green ones your comrades'.
- The first win of each kind in a day counts in full. More on the same day are practice, for a quarter of the experience.
- Whoever followed you waits outside. Walking out of the door gives up.

`Training` teaches the squads, `Bouts` runs the ring (the table is at its top), `BoutCommand` starts one, and the room is `Interior.RING`.

## Mines and temples

There are doors in the rock at the foot of some mountains. Once you have found one it shows on the minimap, and strangers in taverns sell
news of them. You can only go in **in person**: lead a squad up to the door and press E (X on a gamepad). Up to three squads that follow
you come along.

- **Abandoned mines** belong to cave spiders and werewolves. Webs across a passage and spider bites slow you down, and eggs hatch if you
  walk past them. A brood mother has the last chamber.
- **Forgotten temples** belong to goblins, bandits and werewolves, and a king under his barrow sits at the end. The vampires have [a castle of their own](#the-dark-lands).
- They sleep, one chamber at a time, until you walk in. Sneak (C) and you can pass quite close.
- When a chamber is clear, light the fire there: it binds wounds, once. You can also leave, rest and come back with more people. What you
  cleared stays clear.
- **Chests** stand in the side chambers and the last one: gold, tomes, weapons with a name, and armour that nobody makes any more.
- Each is hard, deadly, or hopeless for most, and the door says which. The further from where anyone starts, the worse. Four days
  after the last one inside is dead, something worse moves in.

`MapPlan` places the doors. `Delve` is the state of one, `DelveLayout` its chambers and passages, `DelveRoom` what is drawn, and
`DelveSystem` who lives there and what they guard.

## Curses

Vampires and werewolves can pass on what they are: those that come at night, those in mines and temples, and soldiers who have turned.
Only people of human blood catch it, the Empire and the Vikingr, and only squads of soldiers on foot. How often is up to **Curses** in the
setup of a match: none, rare or common. The quick match in the valley has none.

- **The fever.** Bitten squads are a little weaker for a day. Two hours next to a mender or at a library, and it is over. Otherwise they
  turn, always at night.
- **Vampires**: pale, with a red-lined cape and eyes that glow. At night they hit 30% harder and run 20% faster, and they heal from whom
  they hit. In the sun they hit like anybody else and are a little slower, but nothing heals them: no rest, no spell and no blood. They can turn into **mist** for a while, fast and unseen. They don't need
  sleep but blood: kills quench their thirst, and so does cattle (food) under a roof or at a camp. When they go without for too long, a
  villager disappears, or they bite the squad next to them.
- **Werewolves**: fur, claws and yellow eyes. At night they become beasts, 60% tougher and 40% faster, with claws in place of any weapon
  and without armour, shields or drills. They **howl** to spur the pack on. From Sergeant on they **change** when they like, by day as
  well until it wears them out. At full moon, every fourth night, nobody has a choice.
- **In person** you see the night with their eyes. G howls, changes or becomes mist; Q (D-pad right) turns a beast back.
- **What to do about it** is up to you; select the squad or open the army screen:
  - **Embrace it.** They take more care not to pass it on. But honourable lords think less of you each night, and so do other rulers.
  - **Seek a cure.** Six hours at one of your libraries and 30 gold for each soldier. Or kill an elder, an ancient vampire or the elder
    werewolf at the end of the worst mines: everyone of yours with its curse is free, unless they embraced it.
- Either way menders don't tend those who have turned, nobody moves into homes near them, and named weapons, which hurt whatever the sun
  burns, hurt vampires of yours as well.
- Squads close to them can catch it, so keep them apart. Garrisons don't let in anybody with a fever, nor beasts.
- The computer sends the bitten to its library, and embraces what it is too late for.

`Curse` is what one squad has and what it does to them, `CurseSystem` how it spreads and ends.

## The court: lords, feasts and truces

Open the **Court** with K, the cup at the top, or RB from the army on a gamepad.

- Every lord has a **mood**. They mind land that is lost, hunger, dead who are left to the crows, and broken words; land that is won,
  burials and feasts please them. Each has a **nature**: the honourable, the proud and the jovial care more about different things.
- **Content** lords do more for their keep than their talents say. **Bitter** ones do nothing beyond their duty.
- Whoever is fed up for half a day is lost, unless it is your last keep. A lord of **honour** (honourable, a sergeant or above, or once
  content with you) **starts a kingdom of his own** with his keep, its garrison and the land around it, and is at war with you. The
  others go over to the nearest rival.
- **A feast** costs food and gold and takes a quarter of a day. All lords who aren't under attack come, and their own keeps are weaker
  until they are back. Enemies at the gate end it early. A second one within two days impresses nobody, and nobody feasts while people starve.
- **Truces** last a day or two. Offer gold, or ask for some. The computer weighs who looks stronger, whether it is under attack, how
  many rivals there are, and how often you broke your word. Breaking one is allowed, and everybody remembers it, your lords included.
- Truces only buy time. There is war for at least a day after each (but not after the peace at the start), the last two kingdoms hardly ever agree to one, and **only the last
  kingdom standing wins**, those that split off included.

`DiplomacySystem` knows who is at war; ask its `are_enemies()` rather than comparing owners. `CourtSystem` keeps the moods and the
feasts, and `AiDiplomat` handles both for the AI. `Match.found_kingdom()` seats a new kingdom; each generated map has room for two.

## Burials and effigies

When a squad of Sergeants or better falls, or a lord, or a squad that you lead in person, a **body with a name** stays on the field for a day and a half
(a cross on the minimap, and listed in the army screen).

- **Bring them home.** Send a wagon there. Once no enemies are about, it takes them up, looks for others nearby, and drives to the closest keep.
  Without a **cemetery** they wait in its chapel; workers build one for 40 wood and 40 ore. If the wagon is beaten on the way, they lie there again.
- Those who are near at a burial **take heart**: 10% more damage for a quarter of a day.
- Soldiers trained within 45 m of a cemetery **start with experience**, up to 80% of the way to their first rank. It is lost with the cemetery.
- **Effigies.** Soldiers can raise one next to a fallen enemy (60 wood). The enemy's soldiers within 22 m of it are **shaken**: 20% less damage and 15% slower.
  Tear it down, and your soldiers there take heart, and the body can still be brought home.

The AI does all of this too. `BurialSystem` keeps the dead, the graves and the effigies, and `AiUndertaker` looks after them for the AI.

## A name for cruelty

Every ruler has a name, from *Merciful* to *Feared* (`RenownSystem`). It is at the bottom of the Court screen, and next to each kingdom you know.

- **Cruel**: raising effigies, breaking a truce, sacking a keep or a village, killing prisoners, burning homes, and eating the dead.
- **Merciful**: burying your own, agreeing to a truce, and letting prisoners go. Either fades with time.
- **Orcs and Goblins respect the cruel.** They agree to a truce with them more easily, and with the merciful less so. Everybody else sees it the other way round.
- **Effigies don't shake** Orcs, Goblins or vampires. Near one that their own side raised, they take heart instead.
- Their **lords** are pleased by effigies and sacked keeps, and don't care about burials or broken words. Lords of honour elsewhere still mind.
- The vampires of the night leave those alone who are **Feared**.

## Villages, lords and garrisons

- **Houses** fill with villagers (`SettlementSystem`), as long as there is enough to eat. Villagers bring in gold and make room for
  more troops, and leave when food runs out or their home is attacked.
- A **Village** is a small centre away from the keep, with its own reach for buildings around it. It trains
  Militia, and Sellswords once it has a Town Hall.
- Every keep after the first needs a **lord**: a squad that has earned a rank and is sent to live there. Without
  one the keep doesn't train, earn or widen your land. Lords get a random name that suits their faction. Each rank they
  earned adds 8% to the health, training speed and income of the keep and widens its land a little, and each has one talent that counts for a rank more.
- **Keeps fall with their lord** (`LordSystem`). A keep at zero health is breached: nothing in it works, and the garrison and
  the lord come out to fight. Lords fight the way their old squad did, and are tougher with each rank and each tier of the keep; from Lieutenant
  up they know their unit's ability. They take no orders. Kill the lord and the keep is yours in ruins: send in a lord of your own, or raze it
  with Delete. If the attackers die or leave for 12 seconds, the lord goes back in and the keep can be repaired. Night creatures leave
  nothing standing.
- Whoever is **on guard doesn't count** towards the size of your army; each place has a limit of its own instead: 6 squads in a keep, 4 in
  a barracks or village hall, 2 in a tower (2 more with each tier), 1 in a section of wall, and 1 standing on each section of rampart. The
  bar at the top shows them as "on guard". They can always march out, but while the army is above its limit you train nobody new.
- **The night watch** (U, or the button with the lantern) puts squads on guard around the nearest keep or village: 3 at a keep and 2 at a village, and
  one more for each tier. From dusk to dawn they walk around it with a torch, by day they rest at its gate, and when something nearby is attacked
  they come running. They don't tire of it, and don't count towards your army. Any other order relieves them.
- **Barracks and archery ranges turn out**: squads living there come out to fight when anything of yours within 55 m is attacked, and go back
  in when it is over. Meanwhile their beds are kept, and they still count as on guard. Computer players use both. See `Watch`.
- Keeps, villages and towers take in a **garrison**, which shoots or fights from inside and comes out when
  told to, or when the building falls (`Garrison`).

### People to talk to

In person, go up to whoever stands at the door of a tavern, market, smithy, stable, mill, boathouse or village and talk to them. Each
has a **name of their own** in the way of their people, says who they are, sells what they have, and tells **news** of what they have heard: a beast's
lair, an old door in the rock, a castle nobody comes back from. What they tell of is then on your map.

Innkeepers and village elders hand out the work from their board and take what you bring. They **remember**: whoever did something for them is a friend, and pays
up to 20% less there; whoever gave it back hears about it. They also notice a curse, a bad name, a burnt roof and the hour of the night.
1 to 9, a click, or the D-pad and A choose an answer; Esc or B leaves. `Folk` holds what they say and remember, `TalkView` shows it.

### Notice boards

Every tavern and village has a board with up to two notices (`QuestSystem`): clear out a camp, free a place from the brutes who hold it, bring something out
of a mine or temple, or deliver supplies. The Notices page (O) lists them. From above you can take any of them; in person you have to stand at the board.
Three can be under way at once, and gold rings on the minimap show where they lead. They pay in gold, and your captain learns from them and becomes better
thought of. To add a kind of quest: `economy/quest.gd` and `QuestSystem._think_of()`.

## Walls and sieges

Pick the Palisade with a worker, then hold and drag to draw a wall. Walls can stand anywhere. Every
section is a building of its own, with its own health and upgrades; double-click one to select
everything connected to it, and upgrade it all at once. One section can hold one of these:

- **Gate**: only its owner's units can pass, unless told otherwise (see below). Two or three next to each other become one wide gate, which opens as one. It has to be in a straight part of the wall.
- **Arrow, Crossbow or Ballista Tower**, for infantry, armour and riders, and siege units. The last
  two need a Stone and a Fortified Wall. Building another one replaces it.

Siege engines come from the **Siege Works** (3x3), which can only be put up once the keep is a Stronghold
(`BuildingData.base_tier`). It trains **Rams** and **Mantlets** at once, Catapults and Siege Towers as an Engine Yard, and
**Trebuchets** as a Trebuchet Yard, which needs a Citadel. Siegecraft, Bigger Kegs and Black Powder are researched there.

Units ignore walls unless one is in their way. Against stone, everything but siege weapons does
about a third of its damage. **Rams** hit hard from close by, **Catapults** outrange every tower and
hurt whatever is near the target, and a **Siege Tower** sent to an enemy wall lets its owner's units
climb over that section for as long as it stays there. Bowmen inside it shoot at defenders, and whoever stays within
4.5 m of it takes less than half the damage from arrows. A **Mantlet**, a great shield on wheels, does the same
(`UnitData.shelters`) but cannot fight. A **Trebuchet** throws further than anything (34 m) and harder than a catapult, slowly.

**Siege ladders** need no building: any squad on foot raises one for 30 wood (J, the button that appears near an enemy wall, or E in
person). It takes three seconds, then everyone on your side can climb it. Defenders on top of the wall push it over after four
seconds, unless one of your squads is up there with them. It is gone once it is taken down or the wall falls.

The computer uses both: if a town is closed, its army picks a section with a way down inside, and climbs. If there is none, it hacks
its way through. On generated maps the AI walls in its first
keep (`AiWalls`).

### A wall all the way around
Select a keep or village hall and choose **Wall it in**. That plans a palisade all around it, a gate on each side, and free workers put it up as wood comes in, a few
sections at a time and the gates first: 6 wood for a section, 40 for a gate. The card says how far they are, and "Put the wall on hold" stops it.

- It goes **around whatever stands there**, and leaves out water and cliffs, which nobody crosses anyway. Gates go where a road crosses, or near the middle of each side.
- **Gaps are closed again** by themselves, as long as the plan isn't on hold.
- Once it stands, **Walls of stone** and then **Fortify the walls** turn all of it, a few sections at a time, for 12 and 25 gold each.
- **Outer wall** adds a second ring further out, with room in between. Whoever gets over it still has the first one before them.
- The walls **come with the keep** when it changes hands.

Nobody gets in on foot then without ladders, rams or engines. Computer players use the same plans, for their keeps, villages and second rings. `TownWalls` traces the ring and looks after it, `WallPlanCommand`
orders it, and `WallPlan` is the button.

### Long sieges
Keeps don't fall in an afternoon. Each has **stores**, and as long as they last those inside mend what is broken: a keep never has less of its health left than of its stores.
At least four enemy squads within 58 m, and no fewer than the defenders out there, make a **siege** once they have stayed for 25 seconds. That empties the stores: after 10 hours on a small map, a day on a medium one, up to
two on the largest. Every building with an income that burns near a besieged keep costs it 4% more. What comes out of the woods at night besieges nobody, nor does a computer's army that only passes by.

- Once the enemies are gone, the stores **fill up again**, half as fast. Break a siege from outside, or from within.
- Both sides are told when a siege begins, when it is lifted and when the stores are empty. The card of the keep says how long they last.
- Whoever takes a keep finds stores for a third of that time, so it can be won back sooner.
- **Computer players besiege nobody** before day 2 on a small map, 6 on a medium one and up to 14 on the largest, and rest for days after they have taken a keep. Until then they only raid what stands well away from any keep.
  They leave a kingdom's **only keep** alone for two and a half times as long: until day 5, 15 and 35. They camp outside
  and storm it once the stores are empty. Hard ones come sooner and easy ones later.
- Villages and what stands outside hold no stores, and fall as before. The valley of the quick match has none of this.

The numbers are at the top of `Sieges`.

**Ramparts** are thick walls (4 m) to stand on, made of stone from the start. Drag them like a palisade, put
**Stairs** along the inner side (they hug the wall by themselves; rotate to climb the other way), and right-click the
top to send troops up; they spread out along it. Up there archers and casters reach 3 m further and take 45% less damage from missiles, and
blades from below can't touch anyone. Guards don't leave the wall to chase. Stairs serve whoever gets to
them, and a Siege Tower lets its owner's units straight onto the walkway. When a section is destroyed, those on it fall
and get hurt.

A section of rampart has room for one of these:

- **Gate**: the owner's units pass below the walkway while others stand on it.
- **Archer Post**: a roof under which archers and casters reach 2 m further still, and take 70% less damage from missiles. Posts in a row join into a gallery, which does a little more of both.
- **Cauldron**: hangs over the outer edge, and pours boiling oil on enemies at the foot of the wall, for 5 wood each time. Its fire
  burns and smokes and the oil steams; the pot tips over as it pours.
- **Catapult Platform**, on a Fortified Rampart: throws rocks far, but only with a unit on the walkway next to it as a crew. Its
  mangonel's arm swings over when it throws and is wound back down for the next (`FittingEffects`).

**Gates** open by themselves for their owner's units and close behind them. Select one, or several, and use the Gate button (V, or D-pad
up) to leave it open to everybody, enemies included, or to bar it, which shuts your own people out as well. In person, walk up to it
and press E, or X on a gamepad. The computer leaves its gates to open by themselves.

On all but the smallest map, the AI builds a rampart with all of these on the side of its first keep that faces the
enemy, and thin wall around the rest. Some of its archers and casters stand guard up there, and the others join them when
enemies come close from outside.

The top of a rampart simply counts as the ground there, as with bridges (`Terrain.set_deck()`): the navmesh,
movement and pointing at things all follow from that. Its gate is a passage that leads below it, and whether someone is in
the gate or above it depends on their height.

Gates and docked siege towers are passages in `NavigationSystem`: links on a navigation layer that
only one player's searches use, or everybody's for an open gate, so pass the player to `find_path()`. `Building.Gate` says what a gate does.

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

| | From | For |
|---|---|---|
| Gold | Taverns most of all, and markets; more with every villager | Everything, above all troops |
| Wood | Workers chopping trees, two and a half times as fast near a lumber yard | Buildings, archers, siege engines |
| Ore | Mines with workers, by what lies under them | Armour, towers, better buildings |
| Food | Mills with workers (wheat, on open ground), hunting lodges (meat, among trees), and fishing boats | Troops, and everyone who lives here |

- Nothing on the map shows where the ore is. While you place a mine, mill or lodge, a number above it says what it
  would add there, and the panel says how good a spot that is.
- **Packing them together doesn't pay.** Two mines or two mills side by side bring in no more than one. The
  further apart they are, the less they share, until at 26 m each has land of its own.
- **Mines and mills need workers**, up to three at each: right-click one to send them. Each brings in a third of what it can yield, for as long as they
  are there. Right-click a lumber yard to have them chop around it. Whoever builds one of these stays to work there.
- Workers **finish the building at hand** before the next one, then look for other sites nearby, then for work.
- Wood has to be carried to the nearest keep, village, market or lumber yard, so build those close by.
- Villagers, villages and taverns use up food and firewood all the time. When either runs out, taverns close
  and people move away. The top bar shows the balance.
- Each player can have 14 workers (`EconomySystem.WORKER_LIMIT`).

Trees are data in `Forest`, not nodes. They take up build cells but don't block movement. `MapPlan.woods` says how
thick they grow, with clearings around everything that needs room; the small valley lists its groves on the Forest node.

Costs are paid when ordering. Cancelled training and sites nobody has started on are refunded
in full; demolishing returns up to half. Keeps and barracks raise the population cap, up to 60 in
the valley and 80 to 120 on generated maps, by size.

**Homes** in a row share one roof: two are a duplex and three a longhouse, with room for one or two more in each. They must be of the same tier.

**Towns come alive** as they grow (`TownDressing`). Barrels, crates and washing lines gather by homes, stalls by the
market, tables by the tavern, training dummies by the barracks and paddocks by the stable, more of them the bigger the
town around a keep or village is. Past five buildings a town digs a well, past six it puts up signposts where roads
meet, past nine torches along its roads, and past twelve banners around the keep. They are only for looks, and give
way to whatever is built where they stand. Smithies get a forge, an anvil and a grindstone, and barracks and keeps armour
stands, sword racks and barrels of arrows. Villages raise rune stones and dig troughs, stables get a trough, shrines
stand among rune stones and boathouses hang fish to dry. Homes get chopping blocks and beehives, mills, mines and
lumber yards wheelbarrows, and lodges hides stretched on frames. Homes and halls have a lantern post by the door.

**Up close**, windows are leaded: small diamonds of crown glass in lead, set back in a frame under a lintel, that
reflect the sky by day, each pane a little differently, and let the light through at night but not the lead
(`model.gdshader`, which knows window glass by its colour). In person the nearest shadow map covers only a few metres,
so that sills, beams and the edges of thatch cast shadows of their own, and with the most effects the sun is a disc and
shadows soften as they fall. Wood has rings that swerve round knots, splits along the grain and nailed joints, and
thatch is single straws, lit along one side, some grey with age, with their cut ends showing at the foot of each row.

**At night** the towns are lit (`NightLights`): torches, fire bowls, forges, the lanterns by the doors and those over
the doors in the walls give real light that flickers, on the ground and the walls and whoever walks past, while windows
glow. Only the 24 nearest the camera shine, and the 4 nearest of those cast shadows. In the lost mine some of the
lanterns on the walls still burn, and daylight comes in at the door of every delve.

Inside, the great hall has fireplaces either side of the door, chandeliers
over the tables and armour between the pillars, a war table with a map and figures for armies, and braziers either
side of the high seat. The taproom has a stone fireplace with a stew pot and a stack of firewood, a keg rack, a shelf of
goods, hams hung over the counter, tankards, bread, a cut cheese and a small keg along it, and a round table with stools
in the middle (`Interior.FURNISHINGS`). The props are made in Blender, from `art/blender/storybook_things.py`.

The old friends who may help an outlaw wait at camps of their own: a tent, a fire with a pot, logs to sit on and packs,
and beside it what they offer: a covered wagon and harness, a scout's lean-to with a map pinned to a board, or more
tents, a rack of spears and shields and a banner, with two of those who would come back already at the fire. Where one
is told that one's old colours still hang inside the tent, they do (`OutlawSystem.CAMP_OF`).

Gateways have floors: flagstones through the gap in a rampart, logs laid across a timber gate and setts between kerbs
under a stone one, and the foundation under a gateway is sunk below the ground so that it doesn't cover them.

Any building but keeps, walls and the like can be **turned and moved** (`MoveBuildingCommand`). Turning on the spot is free. Moving costs 30% of its wood, and
workers have to do half of the work again; its upgrades stay.

**Move Earth** levels ground, or raises or lowers it (R picks how much, before you drag). Slopes around it follow, so that one can still walk there, and walls
level what they stand on. `Earthworks` decides, `Terrain` remembers what was moved.

## Upgrades

Buildings are upgraded with gold and ore, one tier at a time; training there pauses meanwhile.

| Building | Tier 2 | Tier 3 |
|---|---|---|
| Keep | Stronghold: +2 workers, +10 population | Citadel: the same again |
| Barracks | War Hall: Ironguard, Bear Shirts, Blood Oath | |
| Siege Works | Engine Yard: Catapult, Siege Tower (needs a Stronghold) | Trebuchet Yard: Trebuchet (needs a Citadel) |
| Archery Range | Bowyers' Yard: Longbows, Volley Drill | Marksmen's Hall (needs a Stronghold) |
| Smithy | Armoury: mail, kite shields | Master Forge: plate (needs a Stronghold) |
| Market | Trading Hall: +50% income | |
| Mine | Deep Mine: +50% ore | |
| Mill | Great Mill: +50% wheat | |
| Tavern | Inn: +50% gold | |
| Library | Great Library: Stormcaller (needs a Stronghold) | |
| Watchtower | Bastion: +75% health (needs a Stronghold) | |
| Palisade | Stone Wall: 3x health, resists all but siege | Fortified Wall: 6x health (needs a Stronghold) |

**Mounts** are counted one by one for each squad (`Unit.mounts`), and `MountSystem` looks after those without a rider. When a rider dies, his horse
often bolts and stands around for half a day; squads that ride and are short of one catch those nearby after a few quiet seconds, whoever they belonged
to. The fewer still ride, the slower the squad, and below half it no longer counts as cavalry. Riders on foot fight on as infantry and get new
mounts at a stable. Computer opponents replace theirs there too.

The **Stable** (120 gold, 140 wood) needs no tier: it is the only place that trains cavalry and sells horses. Its upgrades are Couched Lances
(the Charge), Swift Breeds and Barding.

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

Swordsmen are the basic infantry. Riders beat them and archers, and archers beat anybody slow on foot. **Spears** at the barracks (60
gold, 60 wood) let you train Spearmen as well, who beat riders and lose to swords. The numbers are the damage
`multipliers` in `data/units/*.tres`; `test_counter_triangle` fails if a change breaks this.

Ironguards are sturdy all-rounders that Stormcallers melt. Siege Rams only attack buildings.

Every attack does damage by blade, arrow, magic or by crushing (siege weapons, boiling oil), and
armour averts a share of one kind: Ironguards and siege engines shrug off some arrows, ghosts fear
only magic. Padded Coats, Riveted Rings and Tempered Plate at the smithy and Warding Sigils at the
shrine add to it for the whole army, never beyond 80%. Nothing averts crushing. It is `kind` in
`AttackData` and `averts` in `UnitData`.

Upgrades of the barracks, archery range and stable also teach abilities, which need a rest afterwards:

| Ability | Units | What it does |
|---|---|---|
| Shield Wall | Swordsmen, Spearmen, Ironguards | Much less damage from arrows and less from blades, at half speed. Charges break on it |
| Volley | Archers | Faster shots that also hurt enemies next to the target |
| Charge | Riders | A dash, and a first blow up to four times as hard. Needs a run-up; spears halve it |

Each is an `Ability` resource in `data/abilities`, taught by a `Technology`, so another one that
changes armour, speed or attacks for a while needs no code. The computer uses them too.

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

Every page has its tabs in the same place; a click turns them, or LB and RB. **From above** the book is the realm's: Captain (L), Army (I), Upgrades (T)
and Court (K). **In person** it is your own: Inventory (I), which is also what searching spoils opens, Equipment (T), Skills (L), Army and Court (K).
A new page extends `BookPage`, says which of the two books it is in, and goes into the list in `HUD`. Settings and controls have tabs too (`PageTabs`).

The interface names things and shows what matters right now. It explains them only when asked to: point at an option for a moment, or press N.
Tents, awnings and wagon covers are sheets of cloth (`ModelKit.cloth`) that sag between their poles, with ropes and pegs.

Every model is put together from boxes, cones and cylinders by `tools/build_models.gd`, so there are
no files from elsewhere apart from the two fonts and the animation library below. After changing it, make the models and then the
icons, which are photographs of them:

    godot --headless --path . -s res://tools/build_models.gd
    godot --path . -s res://tools/bake_icons.gd                 # all of them
    godot --path . -s res://tools/bake_icons.gd -- rampart_1    # or just some

One shader, `shaders/model.gdshader`, draws all of it: it puts in the team's colour, moves legs and
weapons on the graphics card, and darkens what is in the fog of war. To use a model from Blender
instead, set it as the `body_mesh` of a unit or in the `models` of a building; vertex colours with an
alpha of 1 are drawn as they are, and with 0 are tinted with the team's colour.

Up close, soldiers are people with bones instead: `components/rigged_squad.gd` draws them within about 32 m of the camera,
and small figures stand in for them further out. A unit gets its bones from the `rig` in its data: the skeleton and the
animations of Quaternius's Universal Animation Library (CC0, in `art/people/animations/ual`). Everything that one sees is
made in Blender in the [storybook look](#the-storybook-look):

- `art/blender/storybook_folk.py` makes bodies (`body_cloth`, `body_robe`, `body_mail`, `body_plate`, `body_fur` and so on, bent
  by the bones), and what hangs from one bone: heads and faces of seven builds, hair, beards, helmets, hats and belongings.
- `art/blender/storybook_arms.py` makes weapons and shields.
- Every point carries the number of a dye (skin, shirt, sleeves, trousers, boots, team, hair, eyes, cloak), and
  `shaders/person.gdshader` puts in the colours of each person.
- `tools/bake_figures.gd` puts the same parts together into the small figures, `art/models/units/<kind>.res`. Run it again
  after changing any of them: `godot --headless --path . -s res://tools/bake_figures.gd`.

Everyone has a look of their own, rolled once from their unit and their place in it (`components/features.gd`), so they
look the same every time they are drawn and when they fall. `rig_folk` gives each folk its own skins, hair, heads and
beards; `rig_outfit`, `rig_helmet`, `rig_headwear`, `rig_hair`, `rig_bare` and others set them for a whole kind, and `rig_height` is
how tall they are in metres. Armour that they are given shows on them (`components/outfits.gd`).

**Faces move** (`components/face_mood.gd`). People are calm, content, glad, intent, angry, afraid, hurt, sad, asleep or dead, as the
shapes of their eyelids, brows and mouths show; they blink, look about, shout as they strike, and move their lips while they talk. What
they feel follows from what happens: anger in a fight, fear when they waver or run, joy after a victory, and grief when it cost them
somebody. Only faces within 16 m of the camera are moved. The folk in town and indoors have them too (`components/bystander.gd`).

Each weapon is fought with its own animations (`STANCES` in `rigged_squad.gd`): spearmen thrust with a punch, and archers
draw as if holding a pistol in both hands, as the library has no bow. Your own captain's arms follow what the hands in first person do
instead (`components/led_pose.gd`), so every stroke, guard and spell can be seen from outside. Workers hold their axe or pick from
`art/models/tools`. `maps/people_test.tscn` lines up every animation beside the sandbox armies.

In first person one's hands are fists with fingers, knuckles and nails round the grip, an open hand for spells, a
leather bracer with straps and a buckle, and a sleeve in one's colour, all in the skin of the one led (Captain.own_skin);
beasts have shaggy paws with hooked claws.

People are smaller than real ones, so buildings are made to their size and then stretched upwards, and out to their
footprint, so that they tower over one in first person: see `TALLER` in `build_models.gd`, which the heights in
`data/buildings` follow. Walls rise about five metres and gatehouses up to seven. What people climb is made at its height
instead: a rampart's walkway is 3.6 m up (`RAMPART_TOP`), as high as its stairs can climb within the slope that the
navmesh allows; ladders reach the walls, and a siege tower stands a little above them.

**The castle** is in the [storybook look](#the-storybook-look): walls, ramparts, stairs, gates, the archers' roof, the arrow and crossbow towers and the
keep come from `art/blender/storybook_castle.py`, block by block and tile by tile, and `tools/bake_storybook.gd` turns them into `art/models/buildings`. Every
part keeps the measures of the one it replaced, so walls are manned, climbed and joined as before.

**The villages** belong together in the same way: crooked timbered houses and their rows, hall, tavern, market, mill, smithy, barracks, archery range, stable,
lodge, lumber yard, mine, shrine, watchtower and boathouse, and the well, lamps, fences, gardens, signposts, barrels and crates between them all come from
`art/blender/storybook_village.py`, out of the same few pieces (`storey`, `gable`, `door`, `pane`, `chimney`), and are baked the same way. Roads that are built are cobbles:
`terrain.gdshader` lays them stone by stone, lets the road wind a little, and leaves whole stones out at its edges. The elves, the Vikingr and the dwarves have buildings of their own in this look (`storybook_elves.py`, `storybook_vikingr.py`, `storybook_dwarves.py`): the
dwarves' stand with their backs in the mountain, under slate and bronze, and stone guardians watch the gate of the keep.

**What stands outside of towns** comes from `art/blender/storybook_wilds.py`: camps, digs, old mines, shrines, standing stones, barrows and ruins, the doors in the feet of
walls, every trap and keg, bridges, the Siege Works, and the wheat. **The boats** come from `art/blender/storybook_boats.py`; their oars row like the legs of a ModelKit model.

Some other models are made in Blender as well, at full size: the siege engines, the caravan, the cauldron of boiling oil, and the wall's ballista and mangonel, from
`art/blender/siege.py`; an outlaw's camp, from `outbuildings.py`; and the pieces of delves, from `dungeons.py`. `peoples.py` and `peoples_outbuildings.py` made the
other peoples' buildings before they had any in the storybook look; only the orcs' and goblins' still come from there. `house.py`, `town_buildings.py` and `props.py` also hold the doors, windows and roofs that these borrow. See
`tools/blender_mcp/README.md`.

Buildings have pictures of planks, stone, thatch, shingles and plaster over their colours. Which one goes by the colour:
see `SURFACES` in `build_models.gd`. Wood has its grain along the piece, and roofs in the team's colour get shingles.

Trees, grass, flowers, reeds and wheat use `foliage.gdshader`, which bends them in the wind. `Forest.kind_of()` decides
where spruce, birch, oak and pine grow, `Scenery` strews the small things about, and `Fields` lays out wheat around
mills. `water.gdshader` knows how deep it is, for its colour and the foam along the shore. All of these are only for
looks; "Plants and stones" and "Textures" in the settings turn them off.

Buildings below half their health burn (`components/fire.gd`), more the closer they are to falling, until repaired.
Stone walls, roads and bridges don't.

The ground is painted by `terrain.gdshader`: grass, dirt, rock, snow, sand and paving, chosen by height and slope and
laid over each other so that stones stick out of the grass first. Their pictures, and those for buildings, come from a script too. Change it,
run it, and import again:

    godot --headless --path . -s res://tools/build_textures.gd

**Plateaus, waterfalls and canyons** come from `maps/land_forms.gd`, the same for every player. Two ramps lead up to each plateau, where there is room to build
or to fight from above; on some a brook rises, runs to the edge and falls into a pool (`systems/waterfall.gd`). In the canyons, passages between mesas and needles of
layered clay lead to a rich vein of ore. The mesas are low from above and tower over one in person, as mountains do. The smallest maps have no room for
most of this, and matches saved before there was any keep the land they had (`MatchSettings.land`).

Then photographs go over most of them: grass, earth, cliffs, snow, sand, cobbles and dead leaves, and wood, stone,
thatch, shingles, plaster, canvas, leather, cloth and bark. They are from [Poly Haven](https://polyhaven.com), whose
assets are all CC0, so there is nobody to ask or name; which ones is listed at the top of the script, and
`art/textures/LICENSE.txt` says so too. Run it after the other one, or its paintings are what you see:

    python3 tools/build_photo_textures.py

They are only seen with "Ground and walls" set to Photographed: painted ones suit the storybook look better.

### The storybook look

How the whole game is meant to look: low poly, but round and soft, sweet and a little dark. Woods, plants, ground, sky,
water and mountains have it in matches, and so have people, castles, villages and the towns of the elves and the Vikingr; animals and the buildings of the other peoples follow. A scene to judge it by:

**The sky has its own colours for every hour** (`systems/sky_colors.gd`): rose and violet before sunrise, gold in the morning, blue by day, orange as the
sun goes down where it can be seen to, and violet twilight until the stars and northern lights come out. The sun crosses the sky from one side to the
other, and its light goes with it (`DayNight`).

    godot --path . res://maps/storybook.tscn

Left and right (LB and RB) go from view to view, up and down (Y) from night to dusk to day.

- `art/blender/storybook.py` makes the trees, stones, plants, cottage, camp, mountains and castle, and
  `storybook_people.py` the people and what they carry, on the mannequin's skeleton, so that every animation of the game
  fits them. `storybook_castle.py` and `storybook_village.py` make the buildings, and `storybook_elves.py` those of the elves: ivory
  stone, roofs of turquoise scales that sweep up at the eaves, and golden ridges that end in curls, grown together with living trees. `storybook_vikingr.py` makes those of the Vikingr: dark staves,
  roofs of thatch, turf and shingles, dragon heads, shields, drying fish and jetties. `storybook_engines.py` makes wagons, siege engines and what stands on walls, with wheels that turn,
  and `storybook_beasts.py` animals, mounts and spiders; `tools/bake_riders.gd` then seats people of the storybook on the mounts. All use `storybook_kit.py`, which rounds things, cuts them into facets and paints colours and shade on.
- They need Blender (`blender -b --python art/blender/storybook.py -- . oak cottage`) or its Python module
  (`pip install bpy`, then `python3 art/blender/storybook.py -- . oak cottage`). Without names they make everything.
- `shaders/storybook.gdshader` is the paint for all of it, with one more each for the sky and the water.

### Models from Blender

The axe and the pick are Blender files that you can change by hand, or with Claude through [the Blender tools](tools/blender_mcp/README.md).
By hand:

1. Open `art/blender/axe.blend` or `pick.blend` in Blender 5 or newer, and change it. The grip has to stay at the origin, with the haft going up (Z)
   and the edge pointing forward (Y).
2. Export it: `blender -b -P tools/blender/export.py`. Without Blender on the command line, use File > Export > glTF 2.0 in Blender,
   with "+Y Up" on, over the file in `art/models/tools/`.
3. Open Godot, which imports it by itself.

In first person you see it with its materials and textures as they are in Blender. Workers get the same model in the plain colours of its materials,
so that it can swing with the arm; `HandTools` does that. `tools/blender/make_tools.py` made the first version of both, and running it
again **replaces** them. `art/blender` has a `.gdignore`, so nobody needs Blender to open the project. For another tool, save it there, export it
and add it to `HandTools.FILES`.

## Sound

All sounds and music are calculated by `tools/build_sounds.py` (needs Python with numpy, and ffmpeg), so there are no
licences to mind. It puts them in `art/sounds`:

    python3 tools/build_sounds.py          # all of them, takes a minute
    python3 tools/build_sounds.py blade    # or just some

To use a recording instead, replace a file and keep its name; `blade_1.wav`, `blade_2.wav` and so on are picked at random.

- `Audio` (autoload) plays things by name, with a limit on how many at once. Volumes are in the settings.
- `Soundscape` decides what a match sounds like. It follows signals of the other systems, which know nothing about it.
  One hears only what one can see, and people at work only near where one looks. Music changes with day, night and battle.
- `Alarm` blows a horn, says what is under attack and marks it on the minimap, unless one is looking at it already.
- What a weapon sounds like is part of its `AttackData`.

## Play log

Each match writes down what happened and when: first buildings and units, fights and what they cost, keeps won and lost, when and to
whom the captain fell, what the game told you again and again, and when nothing was pressed for a while. A table next to it has gold,
soldiers, frames per second and more for each minute. **F9**, or "Mark this moment" in the pause menu, leaves a mark: use it whenever
something is annoying, confusing or great.

The files stay on your computer, and nothing is sent anywhere. "Open the folder with the play logs" in the settings leads to them,
and "Play log" turns them off. It is off in a browser. `PlayLog` does all of this.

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
- [x] Generated maps with rivers and lakes, minimap, menus
- [x] Squads with experience and ranks
- [x] Saving and loading
- [x] Four factions: the Empire, the Vikingr, the Elves and the Dwarves, with the Orcs and the Goblins resting
- [x] Spells from ancient tomes, and skills that grow with practice
- [x] A start on the road, and caravans that found keeps and villages
- [x] Tired soldiers, camps, and sleeping until morning
- [x] First person as the captain of any squad, on foot or on horseback, and at siege engines
- [x] Sneaking and ambushes
- [x] Large woods with a few open fields
- [x] Armour against blades, arrows and magic; shield wall, volley and charge
- [x] Buildings near keeps only, neutral camps to capture
- [x] Walls with towers and gates, siege units
- [x] Repairs, healing, stances and patrols
- [x] Roads that make travel quicker
- [x] Day and night, raids after dark
- [x] Villages, garrisons, lords of keeps and their last stands, maps up to 2 km
- [x] Gold, wood, ore and food; upkeep; bridges
- [x] Ramparts to stand on, with stairs
- [x] Boats: fishing, ferries, war galleys, maps of isles, landings by the computer
- [x] Gates, archer posts, cauldrons and catapults on ramparts
- [x] Computer players that build and man ramparts
- [x] Textured ground; sounds and music; alarms
- [x] Textured buildings, fires, mixed woods, wheat fields, flowers and reeds, wind, better water
- [x] Swordsmen first and spears to learn, helmets and headshots, soldiers with names, gates that open and shut
- [x] High mountains, skies with clouds and stars
- [x] Deep woods in first person
- [x] Loaded wagons, the armoury and the army screen
- [x] Armour and shields, from the smithy and from digs
- [x] The fallen, cemeteries and effigies
- [x] An Empire with taxes, a full treasury, and knights whose charge tramples
- [x] Vikingr that begin in a village by the water, with bombardiers
- [x] Vikingr with witches who curse, landings from the sea, more loot and axes that split shields
- [x] Dwarves who find gold in the rock, blow up walls and bury kegs of powder, with keeps like mountains
- [x] Orcs with thick skin, great smiths and huts; Elves whose keeps are Elder Trees in woods that close in, who heal alone and are masters of traps
- [x] Goblins that eat meat, never sleep, climb walls and kill the land around them; names for cruelty and mercy
- [x] An opening on the road in first person, and lessons for the basics
- [x] Great halls and taverns to walk into, and last stands inside them
- [x] Levels, stats and a tree of skills for the captain
- [x] Moods of lords, feasts, truces, and kingdoms that split off
- [x] Dig sites, weapons with a name, and an ancient vampire
- [x] Mines and temples in the mountains
- [x] Vampirism and lycanthropy
- [x] Loot from battles, buildings and keeps
- [x] Loot tables, and weapons with a name made of parts
- [x] Prisoners, trophies in the hall, and villages that can be sacked
- [x] Fights in person that you can read and feel, and a play log
- [x] Workers assigned to mines and mills, a smithy, an archery range, longhouses, wide gates
- [x] Moving earth, and moving buildings
- [x] An axe and a pick from Blender, a squad with minds of its own, and traps in the woods
- [x] Models, icons, a title screen, a new HUD, settings

What comes next, and ideas for later, are in [ROADMAP.md](ROADMAP.md).
