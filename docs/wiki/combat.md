<!-- from: scripts/client/player.gd scripts/client/player/blade.gd scripts/client/player/deeds.gd scripts/client/ents.gd scripts/sim/sim.gd scripts/sim/core/fight.gd scripts/sim/core/harm.gd scripts/sim/parts/jawbone.gd scripts/sim/parts/duel.gd scripts/client/features/duel.gd scripts/sim/parts/bearer.gd scripts/client/features/bearer.gd Data.DUEL Data.BEARER native/src/strokes.rs native/src/tempo.rs native/src/foes.rs Data.LIGHT_DMG Data.HEAVY_DMG Data.JAWBONE Data.ENEMIES Data.FIGHT Data.WEAPONS Data.BILE_EACH Data.BOUNTY Data.BOUNTY_RANK Data.REEL_HIT Data.REEL_PARRIED Data.ROW_GAP Data.SCALES Data.SCALES_RANK -->
# Combat

You fight raiders and serpents with a sword, by timing your blows and your guard. If you only swing, you win the first raid and lose most later ones. Watch what each enemy does and answer it.

![One pilgrim with a sword before a group of raiders](img/fight.jpg)

## Blows

Press 1 to draw the sword, or Q to go through sword, tool, empty hands and the [jawbone](#the-jawbone-of-an-ass) once you have it.

| | Quick blow | Slow blow |
|---|---|---|
| How | Click the left mouse button | Hold it for a quarter of a second, then let go |
| Damage | 18 | 42 |
| Reach | 3.2 m | 3.6 m |
| Lands after | 0.1 s | 0.35 s |
| Next blow after | 0.27 s | 0.62 s |
| Against a halo | Bounces off | Goes through |
| Against a raised guard | Does nothing | Breaks it |
| Also | Carries you a small step forward | Staggers a raider for 0.9 s and breaks off a blow he is drawing back for, see below. You hardly move until a step forward just before it lands |

Every blow hits everybody in front of you, up to about 70° to each side.

## Guard, parry and dash

- **Guard:** hold the right mouse button, or [press it once](controls.md) if you choose so, and face the blow. Only a quarter of the damage gets through. You walk at about half speed.
- **Parry:** raise the guard no more than 0.28 s before the blow lands. You take nothing, and the attacker staggers and cannot strike for 2.5 s. It works on darts and on the bite of a serpent too.
- **Dash:** press Ctrl. You dash 8 m the way you are walking, or backwards if you stand still. Nothing hits you for the first 0.42 s. It costs one of three charges of [stamina](movement.md#stamina).
- **Step aside:** a raider's aim is fixed once he draws back. Out of his reach, the blow misses. Walls stop darts.

## How raiders defend themselves

This begins once you have won your first raid.

| What you see | What it means | What to do |
|---|---|---|
| Blade held before the body | A raider raises his guard at the second quick blow in a row and holds it for 1.1 s. Quick blows do nothing. Strike it, and he strikes back as soon as it is down | Wait, or break it with a slow blow |
| He reels | He is staggered, or open for 0.9 s after a guard. He neither guards nor strikes | Quick blows, as many as you can |
| He crouches | He steps out of reach as soon as you draw back for a slow blow | Draw back, let him jump, then strike. He cannot do it again for 5 s and stands upright until then |
| He draws back | His blow is on its way, and he cannot step aside | Parry, or a slow blow if you are faster |

- **Staggers do not chain:** after any stagger a raider stands firm for 4 s. Slow blows still hurt him, but only a parry staggers him again.
- **Champions stand firm always.** Only a parry staggers them. They neither guard nor crouch.
- Dart gunners and saboteurs neither guard nor crouch. Duelists crouch, and their halo is their guard.
- **They surround you:** two at most fight you hand to hand at the same time, and two shoot. The others walk round to your back and wait there for their turn. Keep turning, or stand with a wall behind you. In your first raid they come one at a time.

## Health

A [watchman](callings.md) strikes harder and takes less. You have 100 health. It comes back by 6 a second once you have not been hurt for 6 seconds. See [Staying alive](staying-alive.md).

## Halo

Research it at rank 5 and make it at a carpenter's shop. G switches it on and off.

- It takes 60 damage before it is spent. Switched on, it starts empty and is full after 5 seconds. It refills by 12 a second once you have not been hurt for 6 seconds.
- It stops every dart and every blow under 25 damage.
- Blows from champions always go through. From saboteurs they do from rank 6, and from shrouded duelists from rank 13. In later gardens they do so earlier. With your guard up it takes those too, because only a quarter of the blow is left.
- On open ground it calls [serpents](serpents.md), even while you stand still. Switch it off away from rock.

## Weapons

The numbers on this page are the sword's at tier 1. There are five weapons with five tiers, and each meets a guard and a halo in its own way: [Weapons](weapons.md).

## Prayer and the sword of light

Kneel between the horn and the raiders to take less harm and strike harder. F7 calls a sword down on the enemy you look at, for refined manna: [Prayer and the sword of light](prayer-and-sword.md).

## What each enemy asks for

The numbers of each enemy are in [Raids](raids.md#how-big-a-raid-is).

| Enemy | How he fights | What works |
|---|---|---|
| Raider | Draws back for 0.55 s, strikes every 1.5 s | Two quick blows, wait out his guard, then strike while he is open. Or parry |
| Shrouded duelist | Halo. Draws back for 0.6 s | Slow blows only, once he has jumped. A parry gives you 2.5 s for them |
| Dart gunner | Aims for 0.8 s from up to 22 m, shoots every 2.2 s | Move sideways or put a wall between you. The halo stops his darts |
| Saboteur | Runs for buildings, ignores you beyond 6 m. Draws back for 1.6 s | Reach him before he reaches the building |
| Champion of wrath | Halo. Draws back for 0.9 s and hits hard | Parry or dash, then slow blows. They do not stop his own. Your halo helps only while you guard |

## The jawbone of an ass

![A raider thrown through the air by the jawbone](img/jawbone.jpg)

You can make it at a carpenter's shop for 20 gearsets and 10 steel once [Tempered blade](research.md) is researched. Press 4 to take it in hand. It does little damage but throws people far.

- Click or hold to swing twice a second. It reaches 3 m, up to about 78° to each side.
- Raiders take 6 damage and fly 9 m, halo or not. Champions, leaders and shields on wheels fly 2 m.
- A raider who flies into a wall or machine takes 45 more damage and staggers, unless he stands firm. The building takes none.
- A friend it hits flies too, unhurt, if they take part in pranks. After that no jawbone can hit them for 5 seconds. If they raise their sword guard just in time, it is you who flies. See [Pranks and rescue](pranks-and-rescue.md).
- From the seat of a vehicle it only hits raiders.
- It also helps against frogs, locusts ([plagues](plagues.md)) and thorns ([land](land.md)).

## Duels

Friends may cross blades when both wish it: in a duel, over the banner of a house, or in the [contest of houses](seventh-day.md#contest-of-houses), for which joining is enough. For the first two each turns on **Blades** in the [settings](settings.md). The host can forbid it for the world.

1. Face a friend from close by with a weapon drawn and hold **E**.
2. They have 10 seconds to raise their blade towards you (right mouse button).
3. A ring of 12 m is laid round you both. Two bars at the top show what each has left.

| | |
|---|---|
| Numbers | The same for everybody: tier and imbuements do not count. With the sword 10 quick blows or 4 heavy ones end it |
| Guard | Block, parry and dash work as against raiders |
| The end | A player with no health left yields, kneels for 4 seconds and stands again. Nothing is lost and no death is counted |
| The ring | If you leave it, you lose |
| Best of three | When the same two meet again within a minute |
| Broken off | Without a loser when a raider or a serpent comes within 30 m, or one of you falls, drives off, is carried or leaves |

![Through your own eyes in a duel: the two bars at the top with a round won, the friend across from you, and the ring of pale stones](img/duel.jpg)

## The banner

When you [cut down the banner of a house](held-ground.md#taking-it) and at least two of you have **Blades** on, its banner lies there for 60 seconds. Squatters leave none. Stand within 3 m on foot and hold **E** for a second to take it up.

| | |
|---|---|
| Who fights | The bearer and everybody with Blades on. The others are no foes of each other |
| Passing on | Strike the bearer down and you bear it. They lose nothing else, as in a duel |
| Falling | It lies for 60 seconds when the bearer dies, boards a vehicle or serpent, is carried, turns Blades off or leaves |
| Time | 5 minutes of bearing, over all who had it. The time stops while it lies |
| The sash | The player who has it when the time is over wears a sash in the house's colour until the next seventh day |

The line at the top says who bears it and how long is left. The bearer cannot duel. There is only one banner in the world at a time.

## Fighting together

- Friends who [ride along](giants-and-flight.md) have their hands free and can strike raiders below them.
- If you are struck while you carry somebody on your shoulder, you drop them.
- The [scapegoat](scapegoat-and-chronicle.md) draws raiders, takes a quarter less damage and hits a quarter harder.

[All pages](README.md) · [Houses and raids](houses-and-raids.md) · [Defence](defence.md) · [Serpents](serpents.md) · [The crooked serpent](crooked-serpent.md)
