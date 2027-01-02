<!-- from: scripts/sim/parts/parley.gd scripts/sim/parts/war.gd scripts/client/features/parley.gd scripts/client/features/war.gd scripts/sim/parts/crowns.gd scripts/client/features/crowns.gd scripts/sim/parts/demands.gd scripts/client/features/demands.gd scripts/sim/parts/leaders.gd scripts/client/features/leaders.gd scripts/sim/parts/feuds.gd scripts/sim/parts/envoys.gd scripts/client/features/envoys.gd scripts/sim/parts/fealty.gd scripts/client/features/fealty.gd scripts/sim/parts/council.gd scripts/client/features/council.gd Data.COUNCIL Data.FEALTY Data.ENVOYS Data.PARLEY Data.DEMANDS Data.FEUDS Data.WAR Data.LEADERS Data.TRIAL Data.CROWNS -->
# Negotiations and war

From rank 2 you can sit down with each of the [four houses](houses-and-raids.md). Whoever speaks for it stands before you, and you agree on pacts, goods and talents. Here you also declare war, which you have to do before you attack a house.

![Agag in his hall, with what he is like below and why his house likes you at the top left. Beside him the terms: what you give, the five pacts, what they give, and what they think of it](img/negotiations.jpg)

Open the market (P), choose *Contracts* and press *Negotiate* beside a house, or *The great houses* in the journal. You need a [trade mast](trade.md#the-mast). Nobody negotiates while a raid of that house is on.

## Making a bargain

1. Choose what you want: a pact, talents from them, or both.
2. Put talents or goods under *You give*. They only take goods from [their own list](houses-and-raids.md#the-four-houses), and value them 30% above the base price.
3. Look at the line below. It says at once whether they agree, and what speaks for and against it. *Balance it* fills in the talents that are just enough.
4. Press *Propose*.

## The leader

At the top left of the picture stands [why his house thinks what it does](houses-and-raids.md#how-they-think-of-you): each reason with its points and the time until it has faded.

Each house has a leader. Below his name stands what you know of him: what he is after, his two traits, and a **?** for each trait you have not found out. Point at one to read what it does. He and what he is like are new in every garden, and what you found out there stays behind.

### What he is after

You know this from the start.

<!-- data:aims -->

| He is | What you notice | Deeds count | In a bargain |
|---|---|---|---|
| **Hoarder** | Filled contracts please him more, gifts less. | gifts ×0.5, contracts you deliver ×1.5 | goods you give ×1.25, talents you give ×0.85 |
| **Landholder** | He resents charters and digging on his land more. | charters ×1.5, loads you dig by hand ×1.25, giants on his land ×1.25, autopilot loads ×1.25 | what Right to dig costs ×1.5 |
| **Man of honour** | Broken works, broken strongholds and failed contracts anger him more. | broken works ×1.5, broken fortresses ×1.5, contracts you miss ×1.5 | your broken word ×1.5 |
| **Lover of splendour** | Gifts please him more, filled contracts less. | gifts ×1.5, contracts you deliver ×0.75 | talents you give ×1.15 |

<!-- /data -->

"Deeds count" multiplies the favour a deed gains or costs you. "In a bargain" multiplies what that part of an offer is worth to him.

### His traits

<!-- data:traits -->

| Trait | What you notice | In numbers |
|---|---|---|
| **Greedy** | Gifts please him more. | gifts ×1.5 |
| **Proud** | Gifts please him less. | gifts ×0.5 |
| **Faithful** | He nearly always keeps his word. | keeps his word 98 times in 100 |
| **Faithless** | He breaks his word as often as he keeps it. | keeps his word 50 times in 100 |
| **Vengeful** | Wrongs anger him more and are forgotten slowly. | everything that costs you favour ×1.25, how fast wrongs fade ×0.5 |
| **Forgiving** | Wrongs anger him less and are soon forgotten. | everything that costs you favour ×0.75, how fast wrongs fade ×2 |
| **Bold** | His house raids sooner. | what it takes until his house raids ×0.77 |
| **Cautious** | His house waits longer before it raids. | what it takes until his house raids ×1.43 |

<!-- /data -->

- You find out a trait after three deeds that touch it: gifts for **Greedy** and **Proud**, wrongs against his house for **Vengeful** and **Forgiving**.
- **Faithless** shows when he breaks a pact with you.
- **Faithful** shows after 2 pacts with him have run their full time, trade pacts not counted.
- **Bold** and **Cautious** show when his house raids you because of what you did to it. The first raid at rank 3 tells you nothing.

A leader may break a pact in the middle of its time, but never a trade pact. A message tells you and the pact is over. You lose no favour, but you get back nothing you gave for it. A leader who is neither faithful nor faithless keeps his word 80 times in 100.

## Pacts

<!-- data:pacts -->

| Pact | What it does | Lasts | They must be at least | Points |
|---|---|--:|---|---|
| **Peace** | No parties and no raids from them | 1 h |  | -5 for a neutral house, -14 for a hostile one, -30 for a sworn enemy |
| **Right to dig** | Digging on their fields costs no favour | 1 h |  | -12 |
| **Trade pact** | Their contracts pay 15% more and come twice as often | 1.5 h | Neutral | +4 |
| **Help in raids** | Their fighters come when another house raids you | 1.5 h | Friend | -12 |
| **Hold back a house** | That house sends nobody, and thinks 10 less of you | 1 h | Neutral | -20 |

<!-- /data -->

A pact can be made again once less than a quarter of its time is left. You can end one early: that costs 5 favour, and you get nothing back.

## What they think of an offer

They agree when all of it together comes to 0 or more. What the first [gift](trade.md#gifts) costs at your rank is worth 10 points.

| | Points |
|---|---|
| Talents and goods you give | 10 for each gift's worth |
| Talents you ask for | -11 for each gift's worth |
| A pact | see the table above |
| How they feel about you | a fifth of their favour. Good favour only pays for pacts, not for talents |
| They fear you | 4 for each of their fortresses you hold, 3 for each of their broken works, 6 once you have defeated their captain, 15 at most. Friends do not fear you |
| Their rival is your friend | -8 |
| You broke your word | -15 for 2 hours |
| They owe you, and you [call in a debt](#debts) | up to 12, for pacts only |

- A house gives out talents worth one and a half gifts at most, and has as much again after 2 hours.
- A bargain with a pact in it raises their favour by 3, at most once in 30 minutes. If you only take talents, it costs you 5.

## Their offers

Every 15 to 25 minutes a house makes an offer of its own, a tenth cheaper than what it would agree to otherwise. An enemy sells peace, a neutral house a trade pact or the right to dig, a friend its help. The offer stands for 10 minutes. *Accept* it, *Refuse* it, or change the terms and propose that instead.

## Envoys

From rank 3 you can send envoys to the courts of the houses. Press *Envoys* beside what a house thinks of you. You need no [trade mast](trade.md#the-mast). The crew has 1 envoy from rank 3, 2 from rank 6 and 3 from rank 9, and one house takes one envoy at a time.

![The envoys at the court of Gihon: three jobs with their cost, what they bring and the chance to be caught](img/envoys.jpg)

An envoy costs half of what a first [gift](trade.md#gifts) costs at your rank, and his job takes 24 minutes. The time stands still during a raid, during the rest of the [seventh day](seventh-day.md), during the [flood](flood.md) and while nobody is in the world.

<!-- data:envoys -->

| Job | What you get | Caught |
|---|---|--:|
| **Court them** | +7 favour | never |
| **Spy on them** | a trait of the leader, or with both known a debt | 2 in 10 |
| **Stir up a fight** | their claim on a field of the house you choose | 4 in 10 |

<!-- /data -->

- *Call him home* brings him back at any time. The talents do not come back.
- A caught envoy comes home with nothing, and the house thinks 10 less of you. [The leader](#the-leader) can change this number, and the +10 of courting.
- *Stir up a fight*: the house claims a field of the house you choose, and both [ask you to take a side](#when-a-house-asks-something-of-you). If another claim or a question is open, the envoy waits until it is settled. You can only choose a house whose field [can be claimed](houses-and-raids.md#houses-at-war-with-each-other). Under the covenant *Swords into plowshares* no house claims anything.
- *Stir up a fight* cannot be chosen for a house that is sworn to you, and an envoy who is at it comes home when it swears.
- You cannot send an envoy to a house you are at war with, during the truce for its captain or while its raid is on the field. An envoy at a house that you go to war with comes home with nothing, and you lose no favour.

## Debts

A house can owe you a debt, up to 3 of them. The number stands beside what it thinks of you.

You earn one:

- when your envoy spies on a leader whose two traits you know,
- when the house whose side you took in a [fight](houses-and-raids.md#houses-at-war-with-each-other) wins, together with its other thanks. Not if you are at war with it by then.

You use one:

- **In a bargain:** turn on *Call in a debt*. It is worth up to 12 points, and only pays for pacts, not for talents they give. The debt is used when the bargain is made. Their own offers never ask for it.
- **On a demand or a tribute:** press *Remind them*. The matter is settled. You pay nothing, lose no favour and there is no war.

## Houses sworn to you

From rank 7 a house can swear an oath to you, at most 3 of the 4. Press *Ask for an oath* in its window. You need no [trade mast](trade.md#the-mast).

A house agrees in either case:

- **In the truce for its captain:** it costs nothing, whatever the house thinks of you.
- **As your ally** (60 favour or more): it costs three first [gifts](trade.md#gifts) at your rank, in talents.

No house swears while you are at war with it, while its raid is on the field, or in the [flood](flood.md).

A house that is sworn to you:

- sends no parties and no raids, asks for nothing and claims no [field](houses-and-raids.md#houses-at-war-with-each-other),
- lets you dig, take lost harvesters and buy charters on its land at no cost in favour,
- sends its fighters when another house raids you, like an ally,
- pays you talents every 24 minutes of play: a fiftieth of what a first gift costs at your rank.

The map (M) puts a second ring in your colour round its fields.

### Loyalty

Each oath has a loyalty from 0 to 100, which starts at 60. The window shows it, with what the house pays a day.

<!-- data:oaths -->

| What happens | Loyalty |
|---|--:|
| A minute goes by, for an even-tempered leader | −0.5 |
| You send them a gift | +25 |
| You deliver a contract of theirs | +10 |
| You take their side in a fight of two houses | +15 |
| You use up a debt they owe you | +30 |
| A raid is beaten that their fighters helped against | +5 |
| You take the side of the other house | −25 |
| Their rival swears to you | −15 |

<!-- /data -->

- A bold leader's house loses loyalty faster, a cautious one slower.
- The time stands still during a raid, during the rest of the [seventh day](seventh-day.md), during the flood and while nobody is in the world.
- At 25 a message warns you.
- At 0 the house breaks its oath and [declares war on you](#declaring-war). It swears no new oath for 2 hours.
- *Release them* ends the oath without a war. It costs 10 favour.
- [Declaring war](#declaring-war) on a house ends its oath. An attack on it without that is [treachery](#treachery), and the oath is over as well.

With two or more players in the world, the crew [votes](multiplayer.md#votes) before an oath is asked for or released. The same holds for a declaration of war.

## When a house asks something of you

A house also sends word unasked: first a greeting, later demands, a tribute or the call to take its side. A card at the left shows which house it is, what you have of what it asks, and the time left. Press **F5** to receive its leader (controller: View + B), and answer in the window of the great houses. You need no trade mast. The first answer of anybody in the crew counts, and one matter is open at a time.

![Agag asks for 120 glass: what you have, the time left, Give and Refuse with the favour each brings, and what silence costs](img/demand.jpg)

- **The greeting:** once in a garden, 20 seconds after you become a Gleaner, the leader of the House of Hiddekel greets you.
- **Demands:** from rank 2 (Husbandman). The first comes 5 to 10 minutes after you reach it, each further one 25 to 35 minutes after the last was settled.
- A demand is worth half of what a first [gift](trade.md#gifts) costs at your rank. It asks for talents, or, every second time, for one of the [goods the house wants](houses-and-raids.md#the-four-houses), if you have made more than 30 of it.
- A neutral house is twice as likely to ask as any other. A house makes no demand while you are at war with it or war is declared, during the truce for its captain, while its raid is on the field or on the way, or under a pact of peace.
- **Tribute:** from rank 4, a house that holds 3 or more [fields](houses-and-raids.md#houses-at-war-with-each-other) asks for tribute where it would make a demand, and is twice as likely to ask as it would be. It is worth one first gift, in talents. If you refuse or do not answer, it [declares war on you](#declaring-war).
- **A side:** when a house [claims a field of another](houses-and-raids.md#houses-at-war-with-each-other), both want your help. Help one of them, for talents worth one first gift, or stand aside for nothing. The window shows how likely the claim is to succeed in each case. You cannot help a house that you are at war with.
- *Give* takes all of it at once from your stores or talents. With too little you cannot give, and the demand stays open.
- *Remind them* settles a demand or a tribute with a [debt](#debts) they owe you.
- A warning comes 2 minutes before the time is up. No answer counts as an insult, and for a tribute it means war.

<!-- data:demands -->

| The house | Your answer | Favour | Time to answer |
|---|---|--:|--:|
| Greets you | *Honour* | +10, and -5 with its rival | 10 min |
|  | *Greet* | +3 |  |
|  | *Defy* | -10, and +5 with its rival |  |
| Demands goods or talents | *Give* | +8 | 15 min |
|  | *Refuse* | -6 |  |
| Demands, or asks for tribute | *Remind them*, if they owe you a debt | 0 |  |
| Greets you or demands | none | -12 |  |
| Asks for tribute | *Give* | +8 | 15 min |
|  | *Refuse*, or none | war |  |
| Claims a field | *Help* one side | +12, and -12 with the other | 15 min |
|  | *Stand aside* | -3 with both |  |
|  | none | -8 with both |  |

<!-- /data -->

The table is for an even-tempered leader. His [aim and traits](#the-leader) change the numbers. The window counts in those you know.

The time stands still during a raid, during the rest of the [seventh day](seventh-day.md) and while nobody is in the world. Under the covenant *Swords into plowshares* and during the [flood](flood.md) no house asks anything.

On a controller, View + B opens the house while a matter is open, in place of the tongue of angels. A question to the crew comes first.

## The council of the houses

From rank 6 the houses meet every seventh day, on the day after the [day of rest](seventh-day.md), and the first time one day after you reach the rank. Two rules are put up for the coming week, one good for you and one a burden. Neither is the rule in force now.

A card at the left shows that they sit. Press **F5** (controller: View + B) to see the two rules, or press *Council* in the window of the great houses. While a house [asks something of you](#when-a-house-asks-something-of-you), that comes first and F5 opens it.

- The council is open for 15 minutes, with a warning 2 minutes before it ends. The time stands still during a raid, during the rest of the seventh day, in the [flood](flood.md) and while nobody is in the world.
- Each of the four houses has one vote and the crew has one. The rule with more votes is in force until the next council. A tie goes to the burden.
- Alone, press a rule to vote for it. With two or more players, the crew [votes](multiplayer.md#votes) on it. You can change the vote until the time is up.
- If the crew does not vote, every house thinks about 3 less of you.
- The top of *Contracts* in the market shows the rule in force.

### How a house votes

The window always shows which way each house votes, and why.

| The house | It votes |
|---|---|
| Is at war with you, or war is declared | For the burden |
| Is [sworn to you](#houses-sworn-to-you), or you called in a debt | As you do. With no vote from you it does not vote |
| Is [hostile](houses-and-raids.md) to you (favour below −20) | For the burden |
| Is your friend (favour 20 or more) | For the good rule |
| Otherwise | For the rule its [leader's aim](#what-he-is-after) likes more |

### Calling in a debt

*Call in a debt* uses one [debt](#debts) a house owes you, and it votes as you do in this council. A house at war with you or sworn to you cannot be bought this way. A [gift](trade.md#gifts) buys no vote, but the favour it brings counts.

### The rules

<!-- data:council -->

| Rule | What it does | For you | Hoarder | Landholder | Man of honour | Lover of splendour |
|---|---|---|--:|--:|--:|--:|
| **Busy mills** | Machines work 10% faster | Good | 1 | 6 | 5 | 5 |
| **Cheap learning** | Research costs 15% less | Good | 5 | 2 | 3 | 1 |
| **Deep spades** | Harvesters, giants and spires dig 15% faster | Good | 3 | 8 | 8 | 3 |
| **Sharp watch** | Watching eyes, great bows and watchmen strike 20% harder | Good | 7 | 4 | 1 | 7 |
| **Poor market** | The market pays 15% less | Burden | 2 | 5 | 7 | 4 |
| **Heavy yoke** | Everything needs 10% more power | Burden | 8 | 3 | 2 | 8 |
| **Restless serpents** | Serpents come 25% more often | Burden | 6 | 1 | 6 | 6 |
| **Thin fields** | Manna grows back 20% slower | Burden | 4 | 7 | 4 | 2 |

<!-- /data -->

The numbers under a kind of leader show how much he likes a rule: 1 most. A neutral house votes for the rule of the two with the lower number.

## Breaking your word

Break works or a fortress of a house, or defeat its captain, while a pact with it runs, and every pact with it is over. It costs 10 favour on top, and all four houses trust you less for 2 hours.

To attack a house you have a pact with, declare war first. That ends the pacts, and nobody calls it breaking your word.

## Declaring war

You may attack manna works, a fortress or a captain only in a war, but for a [trial of arms](#a-trial-of-arms). You are told so when you come near one. Fighting off parties and raids needs no war.

![Agag at war: swords on the names of the houses, the league that stands against you, and only peace left to choose](img/war.jpg)

*Declare war* stands beside what a house thinks of you. You can declare it on any house at any time. With two or more players, the crew [votes](multiplayer.md#votes) first. A house declares war on you if you refuse it [tribute](#when-a-house-asks-something-of-you): the war begins and ends as below, but its rival likes you no better for it.

- It begins 2 minutes later. An attack before that is treachery.
- All pacts with that house end, and so does a captain's truce. Its favour falls to -30 if it was higher, and its rival likes you 5 better.
- In the war your attacks cost the [usual favour](houses-and-raids.md#what-angers-them) and no more.
- The house takes no gifts and agrees to nothing but peace, which costs 10 points more than usual.
- A hostile house that raids your base is at war with you as well, without a word from you.

A war ends when you make peace, when you [defeat its captain](keeps.md#when-the-captain-has-fallen), or when its favour is back at -20.

## A trial of arms

An ally (60 favour or more) or a house that is [sworn to you](#houses-sworn-to-you) can agree to a trial of arms. You fight its [captain in his keep](keeps.md) without war and without treachery.

Press *Victory* in the window of the great houses, then *Ask for a trial of arms*. With two or more players, the crew [votes](multiplayer.md#votes) first.

No trial can be had:

- while you are at war with the house, while its raid is on the field or in the [flood](flood.md),
- when you have already defeated its captain in this garden, or his keep does not stand,
- while a trial with another house is agreed.

The trial holds for 30 minutes of play. It ends when you defeat him, when all of you who are in the keep have died, when the time is up, or when a war comes of something else. A fight with him that has begun is not cut off by the time.

- Only his defeat is allowed by it. Works and fortresses of the house are still attacked only in a war.
- The garrison of the keep fights as ever.
- He counts as defeated: for [ranks](manna-and-ranks.md#fights-that-ranks-ask-for) and for [what beating him gives](keeps.md#what-beating-them-gives-for-good).
- The house thinks 5 better of you: he lost with honour. No truce comes of it.

## Three ways to win the game of houses

Press *Victory* in the window of the great houses to see how far you are.

<!-- data:crowns -->

| Way | What it takes | First time | Second time | Third time |
|---|---|---|---|---|
| **Won by the sword** | Have 3 houses sworn to you at once | Machines work 8% faster | Machines work 10% faster | Machines work 12% faster |
| **Won by gold** | Have all four houses owe you a debt at once | The market pays 10% more | The market pays 13% more | The market pays 15% more |
| **Won by peace** | 7 days without war, treachery or a raid lost, with no house below 0 favour | Harvesters and spires dig 8% faster | Harvesters and spires dig 10% faster | Harvesters and spires dig 12% faster |

<!-- /data -->

- Each way is won once in a garden, in any order. The crew is told, and the chronicle notes it.
- Its bonus lasts, and goes along into the [next garden](flood.md#the-next-garden). There each way can be won again, and each further time adds a quarter of the first bonus on top.
- Peace is counted from rank 9 on. A war, treachery, a raid you lose or a house below 0 favour sets the count back to nothing. Days are not counted while nobody is in the world or in the [flood](flood.md).

## Treachery

If you attack without a war:

- That house thinks 50 less of you, and no better than -40. For a friend it is -55, for an ally -70.
- Every other house thinks 15 less of you.
- You are at war with that house at once. A captain you defeat this way leaves you no truce.
- **The league:** each other house that now thinks less than 0 of you goes to war with you too, and its favour falls to -30 if it was higher. The rival of the house you attacked joins only if it is hostile.

The league lasts 2 hours. Half a minute into a raid by one of them, a band of another arrives. Whoever makes peace with you leaves the league, and peace with the house you attacked ends it. The wars with the others go on until you end them.

[All pages](README.md) · [Houses and raids](houses-and-raids.md) · [Trade](trade.md) · [Held ground](held-ground.md) · [Keeps](keeps.md)
