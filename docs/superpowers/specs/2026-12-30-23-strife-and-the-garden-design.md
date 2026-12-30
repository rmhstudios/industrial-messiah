# 23. Strife and the rest of the garden

**Goal.** The fights of `21` and the weapons of `22` become part of the game that is there: its helpers, its other enemies, its guide, its economy and its worlds. "For he shall give his angels charge over thee, to keep thee in all thy ways." (Psalm 91:11)

**Status.** To agree on: the angels (section 1). The rest follows from what the code does today and is built with each task.

## 1. Those who help

Today three watchmen stand by each tower and run at any raider within 70 m of **where they are**, with no way back (`Sim._guard`). Squatters live 88 to 95 m from home. So they would walk from one enemy to the next, right into the camps, and either clear them for you or die there and leave the base empty. That has to change whatever else is built.

| Who | Today | In the new system |
|---|---|---|
| **Watchmen** (rank 7) | Stand at the tower, chase what comes near | They keep the base: no further than 60 m from their tower. {use} at the tower: **its three go with you**, into camps and keeps, until you send them home. One tower for each person. Meanwhile the base does without them |
| **Watching eyes** | Strike raiders within 26 m | The same, and now worth building at a field: they strike the party that chains your harvester. Not within 45 m of a banner, and a keep's walls stop them |
| **Seraph** (rank 8) | Lifts up to 3 harvesters away from a serpent | Lifts them away from a party, too, before the chains reach them. A chained one it cannot lift |
| **Great bow** | Strikes full grown serpents alone | The same |
| **Lion, hare** | The lion makes raiders flinch, the hare hears a raid 60 s early | The same, and the lion comes along into camps and keeps. The hare hears parties as well, 10 s before they are seen |
| **Wheel of eyes** | Flies | Sees camps and keeps from above. Lands nowhere within a keep that stands |

- Watchmen who go with you count as one more person when a garrison is measured (× 1.55 in camps, × 1.35 in keeps). So the fight grows with them and leaves more spoils, and does not become a walk.
- They use the way through a keep that raiders use. Whoever of them falls stands at the tower again after 2 minutes. No loss but the time.
- They strike as hard as the best sword of whom they follow, as today with the crew's (`Data.sword`), and gain by Psalm of Shelter and Dominion.

### Four angels in bonds

"But the prince of the kingdom of Persia withstood me one and twenty days: but, lo, Michael, one of the chief princes, came to help me." (Daniel 10:13) In each keep an angel is held, in chains, in a chamber behind one of the keepers. Hold {use} for 3 s and it is free, and it fights beside you there until the captain falls. Then it comes home with you for good.

| Keep | The angel | What it does |
|---|---|---|
| Og's | With the millstone (Revelation 18:21) | Every 20 s it casts a stone that throws down all within 4 m |
| Agag's | That stood in the way (Numbers 22:22) | Once in 3 minutes the blow that would fell you does not |
| Nimrod's | That went before the camp (Exodus 14:19) | Shows every enemy within 40 m through walls, and lights dark halls |
| Tubal-cain's | In the flame of the altar (Judges 13:20) | Fire does you no harm. Every fifth blow of yours burns |

- **One goes with the crew at a time**, chosen at the watchmen's tower. It follows whoever chose it. At home it stands on the tower and guards it.
- An angel is not a pet and not a servant: it has no health bar, cannot be ordered, carried, thrown or sold, and says nothing. Struck down it is gone for 2 minutes.
- They are seen as angels are here: white open eyes, wings of quills, a light round them. None is named, and nobody asks them anything.

## 2. The other enemies

| What | How it meets the new fights |
|---|---|
| Serpents | Bite raiders as today. So a horn planted beside a party is an answer to it. None comes onto rock, so camps and keeps are safe from them |
| Plagues | Darkness: no party comes. Frogs, locusts and blood do not wait for a party, but no plague begins during one |
| The day of rest | Wrath stands still, garrisons sit by their fires and strike only whoever comes within 10 m |
| The flood | Ends everything as now. No party, no garrison, keeps stand empty in the water |
| Jawbone, chariots | Throw raiders as today, garrisons too. No track within a banner's reach |
| The scapegoat | Raids and parties go for them first, garrisons do not leave their post for them |
| Pilgrims | Flee from parties as from raids. Whoever breaks a camp is praised as for a raid won, a captain counts twice |
| The scroll | A line for a first camp, a keep and each captain. Parties are too many to be told, but for the first of each house |
| Lazarus | Nobody is woken with an enemy near, as today. In a keep a cleared chamber will do |

## 3. The way through the game

| Rank | What is new | What a player learns by it |
|---|---|---|
| 0 | Squatters on the four outer veins | To strike, to guard, to roll. A step in the guide after the first gearsets |
| 1 | The first harvester, the first party: two raiders | That digging has a price |
| 2 | Tempered weapons, spoils | That enemies carry what one needs |
| 3 | The first raid, from the house angered most. Watching eyes | To defend. The guide's step *Survive a raid* stays |
| 3 to 7 | The rocks beside fields 1 to 3, first imbuement | A charter alone is not enough: the ground has to be taken |
| 7 | Watchmen who come along | Not to go alone |
| 8 to 13 | A keep for each far field, a captain, an angel | |

The guide gets two new steps, *Drive the squatters from the vein* and *Break the hold of a house*. `tests/play.sh` plays both.

## 4. What is replaced

- `blade2` and `blade3` go into weapons of tier 3 and 5, for each person who had them. Their research stays and opens tiers instead. The jawbone stays what it is.
- *Swords into plowshares* says "No house comes against you", for it is no longer raids alone. No parties, camps empty, keeps closed. Squatters stay out as well. Weapons can still be made, imbuements cannot, and the game must not hint that they are missing.
- **Worlds that are there already** keep every building. Ground with a building on it is free ground. No keep rises where something stands, and a rock that is empty gets one. Whoever has passed a rank is not led back to its lesson.
- The garden after the flood: weapons and imbuements are brought in the gopher ark as gear is now, an angel of its own accord. Its keeps are full again.
- Deeds: *They Never Learn* counts raids as before. New ones for the first camp, each captain and all four angels.
- Discord, the music, the radar and the map know parties, camps and keeps. The battle music asks for enemies near you, not for a raid anywhere.

## 5. What must stay true

- 30 to 75 h for every crew size, `tests/balance.sh`, and no covenant far from the others.
- An empty base stands (`tests/defence.sh`), also with its watchmen away: then a raid may hurt, never ruin.
- Never more than one trouble at a time that asks for the same person: no party while a raid or a plague is on, or within 60 s after one. A serpent may still come, it is called by noise.
- Whoever does not want to fight can play: gifts, *Swords into plowshares*, a fleet with the seraph and eyes at its fields.
- 40 enemies, 24 watchmen and 1 angel fit the messages and the frame (`tests/net.sh`, `tests/frames.sh`).

## Tests

Watchmen turn back at 60 m and never walk into a camp by themselves. They follow, fall, and stand again. A seraph takes a harvester from a party. A world of 0.5.1 with buildings at every rock loads and loses nothing, one of rank 0 meets the squatters. `play.sh`, `defence.sh` with the watchmen away, `flood.sh` with imbuements in the ark.
