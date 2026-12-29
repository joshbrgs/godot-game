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

1. **First person**: see below. A walk around as one soldier comes first, then fighting.
2. **Sneaking**: see below. Goes together with first person, but counts for the army too.
3. **Textures for people**: see below. Can come in between, since nothing else depends on it.
4. **Curses**: vampires and werewolves.
5. **Moats**: see below.

## Sneaking in the woods

- **Crouch**: slower, and seen only from close by. Among trees, from closer still; on a road or in a field, hardly any better.
- Works for squads seen from above and for a captain in first person, with the same rules for the computer.
- A first blow out of hiding hits much harder. Fires, torches and running give one away; the dark helps.
- Sentries and dogs that notice sooner, for camps and keeps.
- An army that sleeps in the woods without a fire is harder to find, but rests badly.

## Caravans, camps and tomes, what is left

- **Trade caravans** between your villages and markets, which pay by distance and need protecting.
- Caravans as loot: whoever beats the escort may drive them home.
- Watches at a camp, so that a sneak attack costs less. Rain and snow that make nights worse.
- Schools for a tome: study it for a stronger spell. Tomes to steal from a keep that falls.

## Wall defences, what is left

- **Moats**, which first need ground that can be dug.
- **Arrow stores**, where players in first person refill. A soldier next to a catapult platform is its crew already,
  so taking over from him comes easily then.

## Textures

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

All six are in the game; see the [README](README.md#factions). Still missing:

- **Workers, archers and other shared units** that look like their own people. For now even the orcs have human farmhands.
- Barracks, walls and other buildings of their own shape rather than just their own colours.
- Fighting styles for the computer that suit each: goblins that raid, dwarves that sit behind walls.

| Faction | Best at | Own units |
|---|---|---|
| Elves | Archers | Glade Warden, Stag Rider |
| Dwarves | Siege, walls | Hammerguard, Steam Cannon |
| Empire | Heavy infantry | Legionary, Battlemage |
| Vikingr | Raids, boats | Berserker, Shieldmaiden |
| Goblins | Cheap swarms | Runts, Sapper, Wolf Rider |
| Orcs | Melee | Ravager, War Troll |

## Lords of the keep, what is left

A keep falls with its lord, who fights in front of it; see the [README](README.md#villages-lords-and-garrisons).

- A hall inside the keep for that fight, once there is first person.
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

## First person

- Step into the boots of a **captain**, any soldier on foot, at any time, and let go again. Mount & Blade style: aimed
  blows and blocks, bows drawn and led by hand. **Crouch** to sneak through the woods.
- Ranks go on from there. A captain can rise further, or start lower and earn it.
- **Skills grow with use**, as they do for squads: archery with every arrow that hits, blades and magic likewise.
- While in someone's boots there is no building and no managing from afar; squads keep their orders, and those
  nearby follow simple calls such as follow, hold and charge.
- Taking over a soldier leads their whole squad. When the captain falls, **you choose who to be next**: another in the squad,
  or any other soldier. After the last one you are back above the map.
- **Two weapons** at a time, such as a bow and a sword. **Arrows run out** and are refilled at walls and in keeps.
- **Mount** horses, and **man siege engines** and what stands on walls: aim a ballista, load a catapult.
- It is a mode of its own: another camera and controls, combat by hits instead of by numbers,
  and models and ground that hold up from close by. The world keeps running at the same speed, so nothing in the simulation has to
  change for everybody else.
- **Try it early:** walking around as one soldier, without fighting, is small and shows whether it is fun.

## Curses: vampirism and lycanthropy

For the factions with human blood (Empire and Vikingr), later than everything above.

- **Outbreaks.** Starts rarely, with a fight against a carrier, a cursed ruin or an enemy's plot. It
  spreads from squad to squad that stay close together. How fast is a setting of the match, with "never" as one choice.
- **What it does.** The cursed change race: other stats and new abilities. **Vampires** are strong at
  night, drain health and weaken in daylight. **Werewolves** transform at night, or at will once
  experienced: fast, savage and unable to hold a line.
- **A choice, not only a punishment.** Players may embrace it, for power and a night-time army, or
  cure it: quarantine the squad, have Menders treat it at a Shrine, or hunt down whoever started it.
  Embracing it costs something too, such as folk who fear you and menders who refuse to help.
- **Needs first:** stats that follow the day and night there already is; units that can
  change what they are in the middle of a match; and factions.
