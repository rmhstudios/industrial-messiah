<!-- from: Data.HOUSES Data.WRATH Data.BONDS Data.OPINIONS Data.FEUDS scripts/sim/parts/wrath.gd scripts/sim/parts/feuds.gd scripts/client/features/feuds.gd scripts/sim/parts/opinions.gd scripts/client/features/opinions.gd scripts/client/features/wrath.gd -->
# Houses and raids

Four houses buy your goods, and the fields are theirs. What you do there changes how they think of you. They send a party after your harvester, and when one of them has had enough, a raid on your base.

![Raiders round a pilgrim on open grass, one of them with a halo](../../media/raid.jpg)

## The four houses

<!-- data:houses -->

| House | Wants | Sends most |
|---|---|---|
| **House of Hiddekel** | refined manna, pot of manna, fireforged steel, bread | raider 67%, champion of wrath 22%, dart gunner 11% |
| **House of Gihon** | glass, circuit, logic core | shrouded duelist 50%, raider 38%, saboteur 13% |
| **House of Pison** | pot of manna, manna essence, living water, wine | dart gunner 63%, raider 38% |
| **House of Euphrates** | water, serpent gall, motor, honey cake | saboteur 56%, raider 33%, shrouded duelist 11% |

<!-- /data -->

## How they think of you

Each house has one opinion of your crew, from -100 to 100. It begins at 0. The market (P) shows it under *Contracts*, with the last thing that changed it.

The opinion is the sum of reasons, good and bad. Each fades away in 1 to 6 hours. [Greetings and demands](negotiations.md#when-a-house-asks-something-of-you) of theirs are reasons too. The [audience window](negotiations.md) shows them, each with its points and the time it has left. The same reason again adds to the first, and its time starts anew. A vengeful leader forgets wrongs half as fast, a forgiving one twice as fast.

<!-- data:bonds -->

| Level | From | What the house does | Its contracts pay |
|---|--:|---|--:|
| **Ally** | 60 | Sends fighters when another house raids you. No parties, no raids | ×1.3 |
| **Friend** | 20 | No parties, no raids | ×1.15 |
| **Neutral** | -20 | Parties, but no raids | ×1 |
| **Hostile** | -60 | Parties and raids | ×1 |
| **Sworn enemy** | -100 | Parties and raids, sooner and 25% larger | ×1 |

<!-- /data -->

The rivals are Hiddekel and Pison, Gihon and Euphrates. While one of the two is a friend or an ally, the other rises no higher than neutral. So you can have two allies at most.

[Rank 5 asks for a friend and rank 9 for an ally](manna-and-ranks.md#friends-that-ranks-ask-for).

A gift costs 200 talents at rank 0 and about twice as much with every rank, see [Trade](trade.md#gifts). Each further gift to the same house costs twice the last. For every hour of play the price falls back by one step.

With a [pact](negotiations.md#pacts) a house keeps the peace, lets you dig or helps you, whatever it thinks of you. A house that is [sworn to you](negotiations.md#houses-sworn-to-you) does all of that.

## Contracts

From rank 2 a house makes an offer every 5 to 9 minutes. Up to three lie in the market at once, each for 10 minutes. Once you accept, you have 20 minutes to deliver from your stores, in as many parts as you like.

A contract pays 1.6 times the base price, more from a friend or an ally, whatever the [market](trade.md) does at the time. Houses ask for goods from their own list that you have already made more than 30 of. If you make none of them, they ask for plates or gearsets.

## What angers them

Every field belongs to a house, and what you do there costs you its favour. Nobody comes without a reason, except for the raids at ranks 3 and 15.

This is whose the fields are when a garden begins. [Houses at war with each other](#houses-at-war-with-each-other) take them from one another.

| House | Its fields |
|---|---|
| Hiddekel | First Meadow, Vale of Siddim |
| Gihon | Valley of Achor, Valley of Dry Bones |
| Pison | Singing Hills, Field of Blood |
| Euphrates | Sea of Glass, Land of Nod |

The map (M) rings each field in the colour of its house, and with [patterns](settings.md#colours-you-can-tell-apart) in a line of its own kind.

<!-- data:favour -->

| What you do | Change | With whom |
|---|--:|---|
| Send a gift | +15 | the house you send it to, and its rival -8 |
| Deliver a contract | +10 | the house that made the offer, and its rival -8 |
| Loads that autopilots bring home, all together | -1, once in 5 minutes at most | the house of the field |
| Dig a load with a [harvester](harvesters.md) you drive | -3 | the house of the field |
| Tie a lost harvester to yours | -4 | the house of the nearest field |
| Set a [giant](giants-and-flight.md) digging | -5 | the house of the field |
| Buy a [charter](manna-and-ranks.md#fields) | -8 | the house of the field |
| Break [manna works](held-ground.md#manna-works) | -6 | the house whose works they are |
| Break a [fortress](held-ground.md#the-fortresses) | -12 | the house that holds it |
| Miss the time of a contract you accepted | -8 | the house that made the offer |

<!-- /data -->

- The table is for an even-tempered leader. His [aim and traits](negotiations.md#the-leader) change what a deed counts.
- Attacking works, a fortress or a captain without [declaring war](negotiations.md#declaring-war) is [treachery](negotiations.md#treachery). It costs far more than this table says, and other houses may turn on you too.
- Whatever costs you its favour also stirs a house up. That sends its parties, and its raids once it is hostile. A friend is not stirred up, and neither is a house under a pact of peace.
- Sifting by hand, building, buying and selling anger nobody.

## Houses at war with each other

From rank 3, after the first raid of all, a house claims a field of another. The first claim comes 10 to 20 minutes after that, each further one 40 to 60 minutes after the last was decided. Both houses [ask you to take a side](negotiations.md#when-a-house-asks-something-of-you). While they ask and while they fight, two crossed swords stand on that field on the map (M).

- They fight for 3 minutes after your answer, or after the time to answer has run out.
- The one that claims wins 5 times in 10. Your help adds 3 to the side you take, and takes them from the other. For every two fields it holds more than the other house it gains 1 more. It always wins at least once in 10 and at most 9 times.
- If it wins, the field is its land from then on: digging and a charter there anger it now, and the map rings the field in its colour.
- If the side you helped wins, that house thinks 6 better of you and gives you the [right to dig](negotiations.md#pacts) on its fields for 1 hour, free. It also owes you a [debt](negotiations.md#debts). Not if you are at war with it by then.
- A house never holds fewer than 1 field or more than 4. A house with 3 or more [asks for tribute](negotiations.md#when-a-house-asks-something-of-you).
- A house claims its rival twice as often as another house. A [bold leader](negotiations.md#his-traits) claims more often than a cautious one.
- Fortresses, manna works and keeps stay with the house that built them, whoever the field belongs to now.
- If you are at war with both houses, neither asks you. They fight it out alone.

The time stands still during a raid, during the rest of the [seventh day](seventh-day.md) and while nobody is in the world. Under the covenant *Swords into plowshares* and during the [flood](flood.md) no house claims anything. The next garden begins with the fields as above.

## Parties

A party comes out to where you angered a house, at any rank, unless that house is a friend or an ally. It wants your harvester and its load, not your base.

1. A line tells you which house, and what it saw. The party appears 20 to 40 seconds later, 120 m away, and marches on you. The map and the radar show a banner in its colour. Those who come for a lost harvester lie in wait beside your way home, and nothing shows them.
2. If they reach the harvester, they lay it in chains. It neither drives nor digs, but nobody damages it, and it calls no serpent.
3. Defeat them all within 3 minutes and it is free with its load. The chains also fall off if a [seraph or cherub](giants-and-flight.md) lifts it out, or if a serpent comes for it. Otherwise they take the load and go.

- They run at 3.6 to 6 m/s, a harvester drives at 9.5: leave in time and they do not catch you. They give up after 4 minutes, or after 30 seconds in which they find no harvester. Autopilots run for the rock by themselves.
- For a new charter they come once one of you is within 150 m of the middle of that field.
- No party follows you onto the rock at home.
- A party has at least 2 raiders. It is about a third as strong as a raid on one player, and 50% stronger for each further player near. The very first one is two common raiders.
- At least 5 minutes lie between two parties. One load you dig at the wheel is enough for the next.

## When raids come

- The first horn sounds 4 minutes after you reach rank 3, whatever you have done. It is the house that likes you least. Below rank 3 there is no raid.
- After that only a hostile house or a sworn enemy raids, once you have done enough on its land: some nine loads dug at the wheel, six giants set down or five charters. For a sworn enemy six in ten of that are enough. A [bold or cautious leader](negotiations.md#his-traits) needs less or more. For every further player it takes 35% more. A raid begins the count anew. The horn sounds about a minute later, but not while a party is still out in the fields.
- At least 30 minutes lie between two raids, 20 before one of a sworn enemy.
- Raise a house to neutral before the horn sounds, and its raid stays away.
- A raid more than twice as large comes when you reach rank 15, from any of the houses.

A house that is [sworn to you](negotiations.md#houses-sworn-to-you) sends neither.

Neither raids nor parties come on the [seventh day](seventh-day.md), in thick darkness ([plagues](plagues.md)), during the [flood](flood.md) or under the covenant Swords into plowshares.

[All pages](README.md) · [Negotiations and war](negotiations.md) · [Raids](raids.md) · [Combat](combat.md) · [Defence](defence.md) · [Trade](trade.md)
