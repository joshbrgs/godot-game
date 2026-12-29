# Roadmap

What is done is ticked off in the [README](README.md#roadmap). This is what comes next, in order,
and the ideas behind it.

## Next

1. **Food.** See below. Comes early, because it changes what everything else costs.
2. **Walls to stand on.** Two cells thick, with a walkway and stairs. Archers on top reach further and
   are harder to hit; siege towers let troops onto the walkway instead of over the wall. Then boiling
   oil, moats and stronger gates. Needs paths on two levels.
3. **More upgrades.** Separate armour against blades, arrows and magic. Unit abilities: shield wall,
   volley, cavalry charge.
4. **Factions**, two first to get the system right, then the rest. See below.
5. **Heroes**: experience, a skill tree, equipment.
6. **Lords of the keep**: a keep only falls once its lord is beaten. See below.
7. **Boats**: a boathouse on the shore, transports, warships, fishing boats, landings by the AI.
8. **First person**, as the hero or any soldier on foot.
9. **Curses**: vampires and werewolves, with day and night.

Bridges could follow roads, so that fords aren't the only way across a river.

## Food

A fourth resource. Each source suits another kind of land, so where a player settles matters:

| Source | How | Good | Bad |
|---|---|---|---|
| Wheat | A mill with fields around it, worked by workers | Steady, never runs out | Needs open, level ground; fields burn easily |
| Fish | A fishing hut on the shore of a lake or river; boats later | Little work | Shores are few and contested |
| Meat | Workers hunt deer and boar that roam the map | A lot at once, from the start | Herds shrink and must be left some to recover; boars fight back |

- **What it is for.** Training soldiers costs food instead of part of the gold. To begin with there is
  no upkeep: a shortage then only slows training, and nobody loses an army to a wheat field.
  Upkeep could become a setting for very long matches.
- **Trade.** A market swaps food for gold at a poor rate, so that a map without a lake is still fair.
- **Needs:** a fourth number in the HUD, costs and saves; animals that flee, roam and breed; mills,
  fields and huts with models; and an AI that settles for food as it does for gold. `MapPlan` has to
  give every slice of land the same herds and shores.

## Factions

Names are our own, so nothing here borrows from The Elder Scrolls. Each has one kind of unit it is
best at, at least two units nobody else has, and its own hero.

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
- Inside waits its lord, tougher with each tier of the keep and different for each faction. Up to a few
  squads, or a hero, are sent in to fight them. If the lord falls, so does the keep, and the
  attacker chooses between razing it and taking it over. If the attackers fall or give up, the defender can
  repair the keep and close the breach.
- The defender may send troops in too, and their hero fights at the lord's side if at home.
- **First version:** the fight takes place in the courtyard, on the map, and needs no interiors. A hall of its own
  can replace that once there is first person.
- Changes when a match is won, and the AI has to learn to bring enough for the second fight.

## First person

- Take over the hero **or any soldier on foot**, at any time, and let go again. Mount & Blade style: aimed
  blows and blocks, bows drawn and led by hand. Riders and siege crews can follow later.
- While in someone's boots there is no building and no managing from afar; squads keep their orders, and those
  nearby follow simple calls such as follow, hold and charge.
- Taking over a soldier leads their whole squad. If they fall, the view passes to the next in the
  squad, and back above the map after the last one.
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
- **Needs first:** a day and night cycle that changes light, sight and these stats; units that can
  change what they are in the middle of a match; and factions.
