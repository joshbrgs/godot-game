# Roadmap

What is done is ticked off in the [README](README.md#roadmap). This is what comes next, in order,
and the ideas behind it.

## The direction

One people on the road, not a hero: you start with a worker, a few soldiers and three caravans, and make a realm of it. There are no
heroes and no demons. Whoever leads is somebody who lived long enough: a soldier who earned a rank, or the lord of a keep.

- **From above you are the lord.** The lord of a keep is somebody in the world, not somebody you walk around as.
- **In first person you are a captain among your soldiers**, whatever rank you go on to earn. When you fall, you choose the next
  soldier to be.
- **You get good at what you do.** Archery comes from arrows that hit, and blades and magic are the same. Spells are found, not bought.
- **The land is wild.** Deep woods to hide in, a few open fields, and nights that are better spent around a fire.

## Next

New things wait until what is there has been played: an hour by whoever makes it, then a few friends without any help. The
[play log](README.md#play-log) shows where it drags or confuses.

0. ~~Goals and a legacy~~, done: [peace, ambitions, the chronicle and your house](README.md#goals-beyond-winning). Next for long matches: **events**
   every few days that change the map (a plague, a pretender, a hard winter, a great tournament), fallen kingdoms that rise again, and a captain
   who grows old and leaves the realm to an heir.
   ~~**Walls around a whole town with one order, and sieges that last**~~ and ~~**the long way from wanderer to ruler**~~, done:
   [walls](README.md#walls-and-sieges), [wanderer](README.md#the-long-way-from-wanderer-to-ruler).
1. **What the play logs show**: the first half hour above all, then pace and prices.
2. **Real people instead of blocks**: the first and largest step of [Graphics](#graphics). Needs human and horse models to begin with.
3. **Each people its own way to play**: all six do now. Next, a balance between them, and keeps inside mountains for the Dwarves; see [below](#the-peoples).
4. **Moats**: see below.
5. **[Skelerealms](#skelerealms-to-add)**: try the addon out for life in first person.

## Asked for, in this order

1. ~~**Remodelling**: siege engines and wagons, horses, riders and animals, effigies, the interiors and the chests in them~~, done.
2. ~~**The dark lands and the nights**~~, done; [what is left of them](#the-dark-lands-to-build).
3. ~~**The fallen lie as they fell**~~, done: searched in person, or handed out with the battle, with arms, food and supplies as well as gold.
   The cemetery is a building of its own.
4. ~~**Food and trade**~~, done: [trading and your party](README.md#trading-and-your-party).
5. ~~**Places to walk into**~~, done: open smithies, and libraries in place of temples. Tomes no longer lie about: they come from digs, temples and mines.
6. ~~**An aviary**, and **buildings that have to be earned**~~, done: [what has to come first](README.md#what-has-to-come-first). Left: computer players building aviaries.
7. **Who is out there** (done): far fewer wights. Bandits, vampires, werewolves and goblins instead, and a ghost only now and then. A gaunt thing with a skull
   for a head that stalks people through the woods at night, rarely; and banshees.
8. **Menus**: ~~the building menu folded away behind a button~~ (done), ~~the inventory in three columns~~ (done).
9. ~~**Soldiers, not squads**~~, done: [sections and formations](README.md#sections-and-formations). Left: the AI ordering its own sections apart, and a wing going round a flank.

## The dark lands, to build

The castles, their villages and the nights are [done](README.md#the-dark-lands), and so are the
[monsters of the deep woods](README.md#monsters-of-the-deep-woods), [workers who run from danger](README.md#workers-in-danger) and the
[kraken](README.md#the-kraken), and the [swamps with their drowners](README.md#swamps-and-drowners). Still to come:

- **More monsters** besides the [cockatrice](README.md#the-cockatrice) and the [dragon](README.md#the-dragon): a griffin, a hill giant.
- **A way to drive the kraken off**, for warships that are brave enough.

## Battles, to build

- ~~**Formations that fight**: lines, shield walls, wedges and loose order that hold while they advance, meet, and break up into
  fights between single soldiers, slow enough to follow and to steer~~, done. Left: sections of the computer's
  that flank, and orders for where a wedge should break in.
- ~~**Artillery with weight**: stones that tear craters into the ground, throw soldiers aside, and knock pieces out of walls
  where they hit~~, done.

## People to talk to, to build

- ~~**Notice boards** at every tavern and village with quests to take on~~, done.
- ~~**Dialogue**: people with a name and something to say, who hand out quests, trade, and remember what one did~~, done. Left: villagers in
  the street, one's own soldiers and lords, and errands with more than one step.

## Skelerealms, to add

[Skelerealms](https://github.com/SlashScreen/skelerealms) is an addon for Godot 4 with the groundwork of an open world role-playing game in the manner of
Bethesda's: listed as MIT, last seen as version 0.6 for Godot 4.3, and in early alpha by its own account.

- **What for**: life in person, such as people with a day of their own, quests, and a world that remembers them.
- **Try it on a branch first**: whether it runs on the Godot we use, and in which of its parts. Its latest work is in
  [a repository of its own](https://github.com/SlashScreen/skelerealms-submodule). Check the licence there, and credit it.
- **Where it has to fit in**: changes to a match go through a `Command`, saves through `MatchSave`, and hundreds of units have to stay fast. It should look
  after a few people with a name, not after the armies.

## Towns and earth, what is left

Workers, longhouses, wide gates and moving earth are in; see the [README](README.md#economy). Still missing:

- Computer opponents who move earth, and who put homes in rows on purpose.
- Numbers that somebody has played with: how fast ranks, levels and upgrades come, and how much taverns earn.
- Rows of other buildings: a market street, or a wall of towers.

## Your squad in person, what is left

The others walk, look around, fight and talk on their own; see the [README](README.md#your-squad).

- Walking up to one of them to talk, trade gear, or send them somewhere: wait here, take that, stay with the wagons.
- Characters: a brave one, a careful one, one who never stops talking, and friends who grieve for each other.
- Lending a hand: chopping and digging along with you, carrying spoils, helping up somebody who is down.
- Voices, and lines that suit each faction.

## The peoples

Each should play, look and be fought differently. The [Goblins](README.md#goblins), the [Orcs](README.md#orcs) and
the [Elves](README.md#elves) do, and so do the [Dwarves](README.md#dwarves), the [Vikingr](README.md#vikingr) and the [Empire](README.md#empire). What is left:

For the Empire, still missing: barracks, stables and markets in a style of their own, tournaments that make knights of soldiers, and tax rates to set that
people may resent.

For the Vikingr, still missing: raids from the water by the computer on maps with fords, see [below](#boats-what-is-left).

**The Orcs and the Goblins rest** until the others are as they should be. What is noted for them here waits as well.

For the Dwarves, still missing:

- **Keeps inside mountains**: like a great mine, with halls and workshops in the rock, and a courtyard large enough to gather and hold an army in. This needs
  building sites on mountains, and rooms that armies can fight in, not just a captain. So far their keeps only look like mountains.
- Tunnels under walls, and engines or stores of powder that blow up when they are hit.

For the Orcs and the Elves, still missing:

- Barracks, markets and the like for the Orcs that look like theirs. So far that is only keeps and homes; the rest has its colours.
- A smithy for the Orcs that looks the part, and weapons that nobody else can make.
- Elves by computer who ambush from the woods, rather than only laying traps there.
- A great hall inside the Elder Tree that looks like the inside of a tree.

For the Goblins and for cruelty, still missing:

- Raids at night, by a computer that knows its Goblins don't sleep.
- Goblins you can see on the wall, hand over hand, rather than walking up it.
- Trees that lose their leaves where the land has died.
- Villagers who flee from whoever is feared.

## Loot, what is left

Battles, buildings and keeps leave something behind, villages can be sacked, and there are prisoners and trophies; see the [README](README.md#spoils).

- Prisoners to see and talk to, in a dungeon under the hall, and some who try to break out.
- Paying with prisoners in a truce, and exchanging them.
- Driving off the cattle and the wagons of a village that is sacked.
- Taking a trophy down, or choosing where it hangs.

## The last one out, what is left

When your last keep falls, you go on alone; see the [README](README.md#the-last-one-out). Still missing:

- Numbers that somebody has played with. How often hunters come, what old friends ask for and how many of them lie are first guesses.
- Old friends who really are your former lords, with their names, and other rulers who take you in for a price.
- Weather that hides tracks, and tracks to hide.
- Fishing, berries, and animals that live on the land for everybody.
- Other players who lose their last keep, and then live in your woods.

## Mines and temples, what is left

- Torches that one lights, or carries in place of a shield; for now the captain always has one.
- More kinds of rooms: shafts with ladders, water, traps, and doors that need something from elsewhere.
- Prisoners to free, and others who are after the same chest.
- AI players never go in.

## Halls and taverns, what is left

- Halls that differ between factions and grow with the keep. Guests who say something while one drinks to them.
- Sellswords to hire at the table, dice, and brawls.

## Equipment, what is left

- More armour: a look for each faction, better sets from the late keeps, and sleeves that match in first person.
- Wagons that carry wood, food and ore between keeps and villages on orders.
- Named weapons that look different in one's hand.

## Sneaking, what is left

Squads and captains can sneak and strike out of hiding; see the [README](README.md#sneaking).

- **The computer** sneaks too, for raids and to scout.
- Sentries and dogs that notice sooner, for camps and keeps.
- Fires, torches and running give one away. Roads and open fields hide less than tall grass.
- An army that sleeps in the woods without a fire is harder to find, but rests badly.

## Caravans, camps and tomes, what is left

- **Trade caravans** between your villages and markets, which pay by distance and need protecting.
- Caravans as loot: whoever beats the escort may drive them home.
- Watches at a camp, so that a sneak attack costs less. Rain and snow that make nights worse.
- Schools for a tome: study it for a stronger spell. Tomes to steal from a keep that falls.

## Dig sites, what is left

See the [README](README.md#dig-sites) for how they work now.

- Going down there in person: chambers and tunnels in first person.
- More who sleep below, and more decisions, some of which come back days later.
- A lair one can see: a coffin, bones, an old cellar.
- Sounds of their own for shovels, seals and what is behind them.
- Diggers who are seen at work.

## Burials and effigies, what is left

- In person: take up the dead yourself, or raise an effigy.
- A cemetery that is neglected, or full on a bad night, can give up a wight.
- A second cemetery in a village.

## Feasts and truces, what is left

- Rivals who are favoured, and content lords who send soldiers of their own.
- Truces for prisoners or a border village rather than gold.
- Lords who can be talked back before they leave, and kingdoms that come back into the fold.
- Tribute, exchanging prisoners, marriages between houses, and two weak kingdoms against a strong one. In the end there is still only
  one left standing.

## Wall defences, what is left

- **Gates** that can be rammed open on their own, and a computer that opens and bars them on purpose.
- **Ladders and debris, what is left**: rubble that has to be climbed over or cleared, soldiers who run from what falls, catching fire together, and siege towers pushed in person.
- **Moats**, now that ground can be dug.
- More traps for the woods: snares, pits under leaves, and a way for the computer to lead enemies into them.
- **Arrow stores**, where players in first person refill. A soldier next to a catapult platform is its crew already,
  so taking over from him comes easily then.

## Graphics

The aim is Mount & Blade first, and Skyrim's landscapes after that. What there is now is made by scripts out of simple shapes. That was
quick, and it runs anywhere, but no script will turn it into that. In order of how much each step changes:

1. **People.** Real human models with bones, animations for walking, striking, blocking and dying, and clothes and armour as separate
   pieces, so that a helmet can be seen, and found. This matters more than everything below together. It needs models made by an
   artist or taken from a library, under a licence that allows it (CC0 is simplest), and one set of bones for all of them.
2. **Materials.** Photographed or sculpted textures with normal and roughness maps for ground, rock, wood, stone, cloth and steel. Light
   then shows the grain and the dents, which flat colours can't.
3. **Buildings and trees** as real models, with beams, tiles and bark, and simpler versions of each for further away.
   The plain House and its rows are the first, made in Blender (`art/blender/house.py`), with props that fill the towns
   as they grow (`art/blender/props.py`), and then the Keep, Tavern, Market, Smithy, Barracks, Stable and Mill
   (`art/blender/town_buildings.py`), the other peoples' homes and keeps (`art/blender/peoples.py`) and the pieces of
   delves (`art/blender/dungeons.py`); the walls, trees and rocks come next.
4. **Ground cover.** Dense grass around the player, stones, roots and fallen leaves; paths that are worn in; trees at the foot of mountains.
5. **Light.** On a computer with a good graphics card, Godot's Forward+ renderer adds light that bounces, soft shading in corners,
   fog with rays of light in it, and reflections. The Mobile renderer used now has none of
   those four, and in a browser there is only the shading in corners.
6. **Weather.** Rain, snow and storms, shadows of clouds that drift over the land, snow that stays on the ground.

### Mood board

From pictures of Mount & Blade II: Bannerlord and of Skyrim with graphics mods. The pictures themselves belong to others, so they
aren't in here; this is what to take from them.

- **Woods**: tall pines with long bare trunks and rough bark, close together, dark further in. Light falls through in patches.
- **Ground**: knee-high grass that covers everything, with ferns, small flowers, fallen needles, stones and bare earth on the paths.
- **Air**: pale mist between the trees and in front of the mountains, so that each row of trees is lighter than the one before.
- **Light**: a low, warm sun, deep shadows, and muted colours: olive, brown, grey. Only banners, shields and fire are bright.
- **Villages**: heavy weathered timber, carved gables, steep thatch and shingle roofs, plank bridges, rail fences, torches on posts,
  signposts where roads meet, fire bowls, smoke.
- **People**: worn leather, mail and studded coats in layers, hoods and helmets, painted shields. Horses with a build, a mane and
  armour of their own.
- **Battles**: open fields with hundreds of soldiers, and hills behind them.

The **walk through the woods** is there: trees, grass, mist and light together. The next piece is a **village by the water**, and then the
people in both.

- **Two levels of detail.** From above there are hundreds of soldiers, who can stay simple. Only what is near a captain needs the full
  model. The Switch and browsers keep the simple look, as a setting.
- **What it costs**: gigabytes rather than megabytes, a real graphics card, and most of all the time to choose and fit models that
  belong together. A few that match look better than many that don't.
- Done: mountains to look up at, distant ranges, clouds, sun, moon and stars, and sharper shadows in first person.

## Textures

Only until the models above are there, and for the simple look.

The ground and buildings are textured. **People** are still in flat colours: cloth, leather and mail come next, and more
detail for first person.

- Painted rather than photographic, to go with the simple shapes. Made by a script or under a licence that allows
  it (CC0), and noted in `art/`.
- One shared picture for all materials keeps it quick on a Switch or in a browser. With a setting to turn it off.

## Land and trade, later

- **Wild deer and boar** that roam and flee, for workers to hunt. Meat comes from hunting lodges for now.
- **Lesser villages** that recruit the kind of troops at home in that land, whatever your faction, and
  sellswords of other factions now and then.
- **Trade** at a market: swap what you have too much of, at a poor rate.

## Factions

Names are our own, so nothing here borrows from The Elder Scrolls. Each has one kind of unit it is
best at, and at least two units nobody else has.

All six are in the game, two of them resting; see the [README](README.md#factions). Still missing:

- **Workers, archers and other shared units** that look like their own people. For now even the orcs have human farmhands.
- Barracks, walls and other buildings of their own shape rather than just their own colours.
- Fighting styles for the computer that suit each: goblins that raid by night, dwarves that sit behind walls.

| Faction | Best at | Own units |
|---|---|---|
| Elves | Archers | Glade Warden, Stag Rider |
| Dwarves | Siege, walls | Hammerguard, Steam Cannon |
| Empire | Gold, heavy infantry and knights | Legionary, Knight, Battlemage |
| Vikingr | Raids, boats | Berserker, Shieldmaiden, Witch, Bombardier |
| Goblins (resting) | Cheap swarms | Runts, Sapper, Wolf Rider |
| Orcs (resting) | Melee | Ravager, War Troll |

## Lords of the keep, what is left

A keep falls with its lord, who fights in front of it; see the [README](README.md#villages-lords-and-garrisons).

- A hall inside the keep for that fight, in first person.
- A fallen lord is remembered in the name of whoever follows.
- The AI razes keeps it can't hold, and pulls out of a last stand it is losing.

## Boats, what is left

Boats, boathouses and maps of isles are in the game; see the [README](README.md#boats).

- **Raids from the water** by the computer on maps with fords too, above all by the Vikingr. For now it only lands on isles.
- **Fights hand to hand** when two boats lie side by side, and taking the other one.
- **Harbour defences**: chains across a river, and towers that stand in the water.
- **Upgrades** for boats, such as stronger hulls, bigger sails and burning shot.
- Small isles without an owner, worth fighting over.
- Sounds of their own: oars, sails and hulls that break.

## The storybook look, what is left

Woods, plants, ground, sky from sunrise to twilight, castles, villages with their cobbled roads, plateaus, waterfalls and clay canyons, soldiers, their faces and their weapons are in the look of a storybook, low in detail and soft; see the
[README](README.md#the-storybook-look). Siege engines, wagons, boats, animals, rooms, camps, ruins and the towns of all the peoples are, too. What is left:

- Hands and the weapons in them, seen in person.
- Farms and fields up close, and more kinds of trees for each part of the map.

## First person, what is left

Any squad can be led in person, on foot or on horseback, with aimed blows, blocks, a second weapon, siege engines, wall weapons and simple calls; see the [README](README.md#in-person).

- **More for both hands**: spells that flow as long as one holds them, looks of their own for the six great weapons with a name (they borrow those of a smith), and blows that push a shield aside.
- **Models from Blender** for the new weapons (dagger, torch, greatsword, great axe, maul, and the open hand for spells) in `art/models/hands`.
- **Hurt boxes that follow the bones** of soldiers with a rig, so that a raised arm or a stride counts.
- **Loose ends**: soldiers of computer players are now and then below the ground for a moment in long matches, and `test_units_man_the_wall` fails once in a while.
- **More about horses**: enemies in the way who jump aside, armour for horses, and one that is your own, with a name.
- **Ships in person**: at the helm, and at the ballista of a warship.
- Computer opponents that buy horses for squads on foot. They only replace what their cavalry lost.
- **Blows from the left, right and above**, which have to be blocked the same way.
- ~~Ranks that one earns in person~~, done: [bouts in the proving grounds](README.md#proving-grounds).
- Named weapons and armour that a captain keeps, from digs, markets and fallen lords.
- **From close by**: faces and cloth, and footsteps.
- **More weight in fights**: archers that one sees draw, single soldiers who strike rather than the whole squad at once, dust and sparks.
- **A name that stays with you**: what each soldier did, who they beat, and a rank of their own rather than a share of the squad's.
- Helmets that can be knocked off, and found.
- Choosing another soldier of the same squad after a fall, rather than only another squad.

## Curses, what is left

Vampires and werewolves are in the game; see the [README](README.md#curses).

- **More ways for it to start**: a cursed ruin, a coffin in a dig, or a plot by an enemy who sends somebody ill.
- **Hunters** who come for a realm that has embraced it, and villages that rise against it.
- **Growing into it**: powers that come with age for old vampires and pack leaders, in the skill tree of the captain.
- Feeding in person, and a bite that ends a fight from behind.
- Riders and workers, and curses for the other peoples.
- A moon in the sky that shows how long it is until it is full.
