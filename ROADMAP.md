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

1. **A walk through the woods**: the first piece of the [mood board](#mood-board). Needs no models from elsewhere.
2. **Dig sites**: see below. Caravans, tomes and the undead they need are all there already.
3. **First person, the rest**: see below. Horses, siege engines and a second weapon.
4. **Real people instead of blocks**: the first and largest step of [Graphics](#graphics).
5. **Burials and effigies**: see below.
6. **Feasts and truces**: see below. Lords need a mind of their own first.
7. **Curses**: vampires and werewolves. Something dug up is a good way for one to begin.
8. **Moats**: see below.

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

## Dig sites

Old things lie under the hills, and not all of them are dead.

- **Two caravans** set up a dig camp, anywhere outside the reach of a keep. Barrows, sunken ruins and standing stones on the map
  mark the good places; elsewhere there is less to find.
- **It takes long**, days rather than minutes, and goes down layer by layer. Each layer says a little about the next: scratched
  warnings, bones that lie the wrong way round, a door that was barred from the outside. You can stop at any of them.
- **What comes up**: treasure and ore, named weapons for a captain or a lord, tomes. The deeper, the better.
- **What wakes up**: wights, a barrow full of them, or an **ancient vampire** that was walled in for a reason. It may attack the camp,
  or slip away and hunt your villages by night until somebody tracks it down.
- **Preparing pays off.** Clues tell what sleeps there and what it can't stand, such as fire, silver or daylight. Opening the last
  door at noon with the right squad is another fight than opening it at midnight.
- Now and then there is a **choice** instead of a fight: something that offers knowledge or service for a price.
- A dig needs guards and food, and shows on everybody's map once word gets around. Others can raid it or take it over.

## Burials and effigies

The dead matter, above all those who earned a rank.

- **The fallen stay on the field.** When a captain, a lord or a squad of high rank dies, a body with a name is left there for a while.
- **Win, and bring them home.** A caravan carries them back for burial. The first grave starts a small **cemetery** at a keep or
  village, which grows with every name in it.
- A cemetery is worth having: soldiers trained nearby start with a little experience, and lords think well of those who bury
  their dead. Neglected, or full on a bad night, it can give up a wight.
- **Lose, and the enemy may make an effigy of them.** Your soldiers close to it lose heart: slower, and weaker in a fight, until it
  is **torn down**. The enemy has to keep it standing, so it is worth a raid.
- It works both ways: you can raise effigies of theirs as well. Lords who are honourable will hold that against you.
- Your own dead, taken back from an effigy, can still be buried, and those who bring them home take heart.

## Feasts and truces

- **Lords have a mood.** They remember ground gained and lost, hunger, neglected dead and rivals who were favoured. A lord who
  is content serves better; one who is bitter sends less, holds back his garrison, and in the end goes over to somebody else.
- **Host a feast** at a keep to win them round. It takes much food and some gold, and the lords have to travel there, so their
  own keeps are weaker for a night or two. A feast in the middle of a hungry winter does the opposite.
- **Truces** for a few days: offer gold, prisoners or a border village, or ask for them. The computer weighs how the war goes and
  how often you kept your word.
- Breaking a truce is allowed, and remembered by everybody, your own lords included.
- Later: tribute, exchanging prisoners, marriages between houses, and two weak kingdoms against a strong one.

## Wall defences, what is left

- **Gates** that can be rammed open on their own, and a computer that opens and bars them on purpose.
- **Moats**, which first need ground that can be dug.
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

The first piece to get right is a **walk through the woods** in first person: trees, grass, mist and light together. The next is a
**village by the water**, and then the people in both.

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

## First person, what is left

Any squad on foot can be led in person, with aimed blows, blocks, bows and simple calls; see the [README](README.md#in-person).

- **Two weapons** at a time, such as a bow and a sword.
- **Mount** horses, and **man siege engines** and what stands on walls: aim a ballista, load a catapult.
- **Blows from the left, right and above**, which have to be blocked the same way.
- Ranks that show in person: a captain can rise further, or start lower and earn it.
- Named weapons and armour that a captain keeps, from digs, markets and fallen lords.
- **From close by**: faces and cloth, enemies that show whom they are about to hit, footsteps, and a hall inside the keep.
- **A name that stays with you**: what each soldier did, who they beat, and a rank of their own rather than a share of the squad's.
- Helmets that can be knocked off, and found.
- Choosing another soldier of the same squad after a fall, rather than only another squad.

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
