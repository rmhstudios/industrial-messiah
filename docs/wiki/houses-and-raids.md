<!-- from: Data.HOUSES Data.WRATH Data.BONDS scripts/sim/parts/wrath.gd scripts/client/features/wrath.gd -->
# Houses and raids

Four houses buy your goods, and the fields are theirs. What you do there angers them. They send a party after your harvester, and when one of them has had enough, a raid on your base.

![Raiders of a house attacking the settlement](../../media/raid.jpg)

## The four houses

<!-- data:houses -->

| House | Wants | Sends most |
|---|---|---|
| **House of Hiddekel** | refined manna, pot of manna, fireforged steel | raider 67 %, champion of wrath 22 %, dart gunner 11 % |
| **House of Gihon** | glass, circuit, logic core | shrouded duelist 50 %, raider 38 %, saboteur 13 % |
| **House of Pison** | pot of manna, manna essence, living water | dart gunner 63 %, raider 38 % |
| **House of Euphrates** | water, serpent gall, motor | saboteur 56 %, raider 33 %, shrouded duelist 11 % |

<!-- /data -->

Your standing with each house starts at 0 and runs from -40 to 100. You see it in the market (P) under Contracts.

| What you do | Standing |
|---|---|
| Deliver a contract | +10 |
| Send a gift | +15 |
| Accept a contract and miss its time | -8 |
| Ignore an offer | no change |

A gift costs 200 talents at rank 0 and about twice as much with every rank. In a world for a [Group](multiplayer.md#crew-size) it costs double.

## Contracts

From rank 2 a house makes an offer every 5 to 9 minutes. Up to three lie in the market at once, each for 10 minutes. Once you accept, you have 20 minutes to deliver from your stores.

A contract pays 1.6 times the base price, whatever the [market](trade.md) does at the time. Houses ask for goods from their own list that you have already made more than 30 of. If you make none of them, they ask for plates or gearsets.

## What angers them

Every field belongs to a house, and what you do there angers it. Nobody comes without a reason, except for the raids at ranks 3 and 15.

| House | Its fields |
|---|---|
| Hiddekel | First Meadow, Vale of Siddim |
| Gihon | Valley of Achor, Valley of Dry Bones |
| Pison | Singing Hills, Field of Blood |
| Euphrates | Sea of Glass, Land of Nod |

The map (M) rings each field in the colour of its house. The market (P) shows under *Contracts* how angry each house is. At *Wrath 100 %* it raids.

| What you do | Wrath, with one of you there | Whom it angers |
|---|--:|---|
| Buy a [charter](manna-and-ranks.md#fields) | 23 % | the house of that field |
| Set a [giant](giants-and-flight.md) digging | 19 % | the house of the field |
| Dig a load with a [harvester](harvesters.md) you drive | 12 % | the house of the field |
| Miss the time of a contract you accepted | 12 % | the house that made the offer |
| Tie a lost harvester to yours | 12 % | the house of the nearest field |
| Deliver a contract | 8 % | the rival: Hiddekel and Pison, Gihon and Euphrates |
| Loads that the autopilot brings home | under 0.5 % a minute, all together | the house of the field |
| Send a gift | 19 % less | |

- A house at a standing of 40 or more is angered only half as easily. One you have offended is angered more easily, at -40 by half.
- For every further player who is there, a house bears 35 % more before it raids.
- Sifting by hand, building and trading anger nobody.
- Wrath does not fade by itself. A raid takes that of the house that comes back to nothing.

## Parties

A party comes out to where you angered a house, at any rank. It wants your harvester and its load, not your base.

1. A line tells you which house, and what it saw. The party appears 20 to 40 seconds later, 120 m away, and marches on you. The map and the radar show a banner in its colour. Those who come for a lost harvester lie in wait beside your way home, and nothing shows them.
2. If they reach the harvester, they lay it in chains. It neither drives nor digs, but nobody damages it.
3. Fell them all within 3 minutes and it is free with its load. Otherwise they take the load and go.

- They run at 4 to 6 m/s, a harvester drives at 9.5: leave in time and they do not catch you. After 4 minutes they give up. Autopilots run for the rock by themselves.
- For a new charter they come once one of you is out in that field.
- No party follows you onto the rock at home.
- A party is about a third as strong as a raid for one person, never less than two raiders, and half as strong again for each further person near. The very first one is two common raiders.
- At least 5 minutes lie between two parties. One in every 16 points of wrath, about one hand-driven load, is enough for the next.

## When raids come

- The first horn sounds 4 minutes after you reach rank 3, whatever you have done. Below rank 3 there is no raid.
- After that a house raids when its wrath is full. At least 30 minutes lie between two raids.
- A raid more than twice as large comes when you reach rank 15.

Neither raids nor parties come on the [seventh day](seventh-day.md), in thick darkness ([plagues](plagues.md)), during the [flood](flood.md) or under the covenant Swords into plowshares.

[All pages](README.md) · [Raids](raids.md) · [Combat](combat.md) · [Defence](defence.md) · [Trade](trade.md)
