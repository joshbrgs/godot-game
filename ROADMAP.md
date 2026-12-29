# Roadmap

What is done is ticked off in the [README](README.md#roadmap). This is what comes next, in order,
and the ideas behind it.

## Next

1. **The other factions**: dwarves, orcs, goblins and the Riven. The Empire, the Vikingr and the Elves are playable. See below.
2. **Heroes**: experience, a skill tree, equipment.
3. **Lords of the keep**: a keep only falls once its lord is beaten. See below.
4. **Boats**: a boathouse on the shore, transports, warships, fishing boats, landings by the AI.
5. **First person**, as the hero or any soldier on foot.
6. **Textures for people**: see below. Can come in between, since nothing else depends on it.
7. **Curses**: vampires and werewolves.
8. **Moats**: see below.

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

- **Fish** from huts on the shore, and boats. A few places, much contested.
- **Wild deer and boar** that roam and flee, for workers to hunt. Meat comes from hunting lodges for now.
- **Lesser villages** that recruit the kind of troops at home in that land, whatever your faction, and
  sellswords of other factions now and then.
- **Trade** at a market: swap what you have too much of, at a poor rate.
- **Caravans** between your villages and markets, which pay by distance and need protecting.

## Factions

Names are our own, so nothing here borrows from The Elder Scrolls. Each has one kind of unit it is
best at, at least two units nobody else has, and its own hero.

The Empire, the Vikingr and the Elves are in the game, except for their heroes. Still missing for them:
barracks, walls and other buildings of their own shape rather than just their own colours, fighting styles
for the computer that suit each, and boats for the Vikingr once there are any.

| Faction | Best at | Own units | Hero |
|---|---|---|---|
| Elves | Archers | Glade Warden, Stag Rider | Master archer |
| Dwarves | Siege, walls | Hammerguard, Steam Cannon | Runesmith |
| Empire | Heavy infantry | Legionary, Battlemage | Mounted knight |
| Vikingr | Raids, boats | Berserker, Shieldmaiden | Warlock |
| Goblins | Cheap swarms | Sapper, Wolf Rider | Stealth assassin |
| Orcs | Melee | Ravager, War Troll | Warrior |
| The Riven (demons) | Magic | Summoned Fiend, Soul Reaver | Wizard |

## Heroes

- Unlocked at the Citadel, or found in a captured tavern. One at a time; a fallen one can be called
  back for a price.
- Every hero gets a random name when unlocked, put together from its faction's own parts: a first
  name and a byname, such as a dwarf's clan or a deed for a Vikingr. The name is saved with the match,
  and no two heroes in a match share one.
- **Experience.** A hero earns it like squads do, from what they and the troops beside them defeat, and
  gains levels rather than ranks. Each level gives a point to spend in a **skill tree** of the class:
  spells and abilities, with a choice between branches. Levels survive a fall, but calling the hero back costs more.
- **Equipment.** Weapon, armour, mount and a trinket, bought with gold or taken from camps and beaten heroes. The hero has to go there:
  - a **keep** sells sound, plain gear, better with each tier;
  - a **market** has a changing stock;
  - a **tavern** has rumours, companions to hire and now and then something rare.

  At first a visit opens a panel, as when walking up to a trader in Mount & Blade. Rooms to walk around
  in come with first person, if at all.
- Classes, one for each faction: a wizard, a stealth assassin, a knight on horseback, a Vikingr
  warlock, an orc warrior, a master archer and a dwarven runesmith. Each has an ability of its own
  and makes nearby units of its faction's kind better.

## Lords of the keep

- A keep at zero health no longer collapses. It is **breached**: it stops shooting, training and
  earning, and its gate stands open.
- Inside waits its lord, the squad that was promoted to it, tougher with each tier of the keep and different for each faction. Up to a few
  squads, or a hero, are sent in to fight them. If the lord falls, so does the keep, and the
  attacker chooses between razing it and taking it over. If the attackers fall or give up, the defender can
  repair the keep and close the breach.
- The defender may send troops in too, and their hero fights at the lord's side if at home.
- **First version:** the fight takes place in the courtyard, on the map, and needs no interiors. A hall of its own
  can replace that once there is first person.
- Changes when a match is won, and the AI has to learn to bring enough for the second fight.

- **Names.** Whoever is promoted to lord gets a random name from their faction's own, kept with the match. Done.
- **Rank counts.** The higher the rank of the promoted unit, the better the lord: each rank adds to the health of
  the keep, how fast it trains, and its income and land, and every lord has one talent on top. Done. Once lords fight for their keep, rank has to
  count there too: more health and damage, and from Lieutenant up an ability of the unit they came from.
- Later: a lord who has ruled for long, or won sieges, gains rank in office; and a fallen lord is remembered in the
  name of whoever follows.

## First person

- Take over the hero **or any soldier on foot**, at any time, and let go again. Mount & Blade style: aimed
  blows and blocks, bows drawn and led by hand. 
- While in someone's boots there is no building and no managing from afar; squads keep their orders, and those
  nearby follow simple calls such as follow, hold and charge.
- Taking over a soldier leads their whole squad. If they fall, the view passes to the next in the
  squad, and back above the map after the last one.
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
