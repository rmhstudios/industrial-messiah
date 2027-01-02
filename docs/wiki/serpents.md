<!-- from: scripts/sim/sim.gd scripts/sim/core/serpents.gd scripts/sim/core/worms.gd scripts/sim/core/jaws.gd scripts/sim/parts/brood.gd Data.BROOD scripts/client/player.gd scripts/client/player/riding.gd scripts/client/player/tools.gd scripts/client/player/use.gd scripts/sim/parts/jonah.gd scripts/sim/parts/village.gd native/src/ride.rs scripts/sim/parts/fertile.gd Data.FERTILE Data.WORM_HP Data.WORM_TURN Data.WORM_RIDE Data.WORM_TIRE Data.DEEP_R Data.DEEPS Data.DRUM_TIME Data.DRUM_CALL Data.PEN Data.OLD_WORM Data.ROGUE scripts/sim/factory.gd scripts/sim/parts/chariots.gd scripts/client/features/jonah.gd Data.TOW Data.FLEET_NOISE Data.CHARIOT Data.PLANT Data.DISMOUNT Data.OFFER Data.APPROACH_BLOCKED Data.APPROACH_LONGEST Data.BITE_BUILDING Data.BITE_BUILDING_OLD Data.BITE_DRIVER Data.BITE_HARVESTER Data.BITE_KEEPS Data.BITE_KEEPS_GIANT Data.BITE_PLAYER Data.BITE_PLAYER_MOST Data.BITE_RAIDER Data.BITE_SMALL Data.BITE_WALLS Data.CIRCLE_AFTER Data.CIRCLE_BUMP Data.CIRCLE_HURT Data.CIRCLE_SPEED Data.CIRCLE_TIME Data.CIRCLE_TURN Data.CIRCLE_WITHIN Data.EMERGE_BITE Data.EMERGE_TIME Data.HARVESTER_NOTICED Data.HEARD_LOW Data.HEARING_NEAR Data.HORN_REACH Data.LEAVE_SPEED Data.LEAVE_TIME Data.MAW Data.MAW_GIANT Data.NOISE_DERRICK Data.NOISE_GIANT Data.NOISE_HALO Data.NOISE_HARVESTER Data.NOISE_HARVESTER_DIG Data.NOISE_PEN Data.NOISE_RUN Data.NOISE_THUMPER Data.NOISE_WALK Data.RIDE_FAR Data.ROGUE_KILLS Data.SERPENT_CREW_HP Data.SERPENT_FAR Data.SERPENT_FAR_SPEED Data.SERPENT_FROM Data.SERPENT_NEAR_SPEED Data.SERPENT_RANK_HP Data.SERPENT_REST Data.SERPENT_RETRY Data.SERPENT_SEEN Data.SERPENT_SKIRT Data.SERPENT_STEER Data.THREAT_EASE Data.THREAT_GAIN Data.THREAT_LOUDEST Data.THREAT_QUIET Data.TIRE_WARN Data.TRAMPLE Data.TRAMPLE_REACH -->
# Serpents

Serpents swim under the grass and hunt by noise. One can kill you or wreck a harvester. No serpent can be killed, and none of the grass can be ridden.

![A serpent rising out of the grass](../../media/worm.jpg)

## What calls them

Everything loud on open ground fills the serpent gauge, the arc round the compass. At 100% one comes. When it is quiet, the gauge falls by 0.4% a second.

| Noise on open ground | Gauge full after |
|---|---|
| Standing, kneeling, broken steps | Never |
| Walking | Never by itself |
| One [serpent basket](#serpent-baskets) | Never by itself |
| Two serpent baskets | 25 minutes |
| Running | 18 minutes |
| A manna spire at work | 17 minutes |
| Harvester driving | 10 minutes |
| [Chariot](chariots.md) running | 7 minutes |
| Harvester digging or towing, or any number of vehicles together | 4 minutes |
| Wearing a [halo](combat.md#halo), even standing still | 2.5 minutes |
| Ram's horn | 1.5 minutes |

These times are for Stony and Lean ground. Noise made on [fertile ground](manna-and-ranks.md#fertile-ground) counts for more: the gauge fills up to 1.4 times as fast on Good ground and about 1.6 times as fast on Rich. There a digging harvester needs 2.5 minutes instead of 4, and a ram's horn under a minute instead of 1.5.

Noises add up, but the gauge never fills faster than in about 1.5 minutes, or a little under 1 minute on Rich ground. On rock, in a vehicle's seat and on a serpent's neck you make no noise yourself. Neither do you on a wall, a steep slope or a [scarlet cord](scarlet-cords.md).

The next serpent comes no sooner than 45 seconds after the last. One is about at a time, two from rank 6 and three from rank 12. While that many are about, the gauge does not fill.

## Staying quiet and safe

- **[Shepherd](callings.md):** can calm a serpent from a distance.
- **[Pillar of cloud](wonders.md#pillar-of-cloud):** nothing under it is heard, not even a harvester.
- **Broken steps:** hold C. You move at 2.1 m/s and make no noise.
- **Rock:** serpents cannot cross it. The rock around the landing reaches about 135 m. A serpent that finds only rock in its way gives up after 12 seconds.
- **Edges:** its bite reaches 10 m, so stand further back than that.
- No serpent comes on the [seventh day](seventh-day.md), and no new one during the [flood](flood.md).

## When one comes

It appears about 330 m away and needs around 20 seconds to reach you. It heads for the loudest noise, and near ones count more than far ones.

1. Run for rock. If it is too far, stop, use broken steps or swim: in deep water they do not hear you. If all noise ends, it swims to where it last heard something and only circles.
2. It rises, and 1.1 seconds later it bites. Dash or parry at that moment and you are unhurt. See [Combat](combat.md#guard-parry-and-dash).
3. It circles for 32 seconds and then dives. Stay more than 5 m from its head, or you lose 15 health every half second.

A bite takes 85 health from everybody within 10 m, 380 from a harvester and 420 from buildings within about 7 m. If a friend is alive in the garden, it may swallow you instead. A parry does not help against that, only a dash. How to get out is in [Pranks and rescue](pranks-and-rescue.md).

## Rogue serpents

From rank 4 a rogue serpent comes every 25 to 40 minutes. Noise does not matter to it. It goes for buildings, first for harvester pads, manna spires and serpent baskets, and it crosses rock up to 70 m from the middle of the garden. It strikes until it has hit five times, then it circles. [Great bows](defence.md) are made for it.

## Deep grass and the ram's horn

To meet a serpent when you want one, plant a ram's horn. Research it at rank 2. It costs 10 plates and 4 gearsets.

- H plants it in front of you on open ground. It sounds for 3 minutes. E at the horn starts it again.
- In deep grass a serpent answers after 12 seconds, and another about every minute while there are fewer than two about. From rank 6 that is three, from rank 12 four.
- Elsewhere it only fills the gauge and draws serpents away from your harvesters.
- The bite destroys the horn. Stand more than 12 m away.

Deep grass is marked on the map with a ring. There are five places, each 60 m to every side: The Hollow, Long Quiet, Swallower, Old Mother's Bed and Mile of Nothing.

## Putting one to flight

A serpent has 900 health and 12% more for every rank. In a [world that has grown](multiplayer.md#a-world-grows-with-its-crew) it has 1.6 times as much. At the end of its health it sheds its skin and flees. Nothing hurts it any more. The skin lies for 2 minutes.

- Strike it while it rises or circles, from within 13 m of its head. The sword does 80% of its damage.
- Great bows shoot it while it circles.
- A grown serpent leaves one serpent's tooth, for [Rahab's Fang](weapons.md).
- It leaves 6 serpent scales, more at higher ranks, and six times as much serpent gall. What does not fit into your stores is lost.

## Riding

![A pilgrim riding a serpent through the grass](../../media/ride.jpg)

Riding is the reward for overcoming the crooked serpent. If you laid a hand on it as it bowed, the crooked serpent itself answers you. In a garden from before this rule, where somebody has ridden, a serpent of its brood comes to anybody.

### The shepherd's crook

Nobody researches or makes it. Everybody has it once three captains of the [keeps](keeps.md) have fallen, or the crooked serpent has bowed.

### Calling yours

1. Sound a ram's horn on open ground, or plant one. Stay within 60 m of it.
2. Within 8 seconds yours comes up beside you and circles for 60 seconds. It answers nobody else and bites nothing.
3. Go up to it and press E for "Climb on". You cannot carry anybody.
4. Look where you want to go. It swims at 21 m/s and goes round rock and keeps.
5. Hold S to hold it back to 9 m/s.
6. Press E to leap off. It dives.

It never tires. Raiders near its head are crushed. Riding onto the rock at home ends the ride. Struck to the end of its health it dives, and comes again after 5 minutes. It is never lost.

### Friends on its back

Four friends can hold on behind you on a serpent of the brood, seven on the crooked serpent. Hold it back with S so they can climb on, because it has to be slower than 12 m/s. When you get off, they all do.

If you turn hard for 2 seconds you shake off the last of them. That works only on friends who take part in pranks.

### Fields it has swum round

Ride the crooked serpent once all the way round a field, within 70 m of its edge. For an hour no noise in that field calls a serpent of the grass. No old serpent comes while you ride it within 200 m.

## Serpent baskets

A serpent basket gives gall and scales without a hunt. Research it at rank 6. It needs open ground and 20 kW.

| Makes | From | Time |
|---|---|---|
| 1 serpent gall | 2 feed | 6 s |
| 1 serpent scale (Shed scales, rank 9) | 10 feed and 4 water | 24 s |

Feed comes from a refinery, see [Items and recipes](items-and-recipes.md). A basket without feed, or without the water for scales, warns you after 3 minutes. One that only lacks power or room for what it makes does not go hungry. After 7 minutes the serpent breaks out, the basket is gone and a rogue serpent stands in your base. The same happens when raiders destroy it. A new basket is safe until its first feed, and you can take one down at any time.

## The old serpent

It is twice the size and has four times the health. It comes for a [giant](giants-and-flight.md) that digs, and under the covenant Giants in the earth it roams by itself ([Flood](flood.md)). It comes from 480 m away, its bite reaches 28 m and it destroys an ordinary harvester at once. One that only passes through on its roaming cannot be struck.

[All pages](README.md) · [Combat](combat.md) · [Harvesters](harvesters.md) · [Pranks and rescue](pranks-and-rescue.md)
