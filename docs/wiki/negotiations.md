<!-- from: scripts/sim/parts/parley.gd scripts/sim/parts/war.gd scripts/client/features/parley.gd scripts/client/features/war.gd Data.PARLEY Data.WAR -->
# Negotiations and war

From rank 2 you can sit down with each of the [four houses](houses-and-raids.md). Whoever speaks for it stands before you, and you agree on pacts, goods and talents. Here you also declare war, which you have to do before you attack a house.

![Agag in his hall beside the terms: what you give, the five pacts, what they give, and below what they think of it](img/negotiations.jpg)

Open the market (P), choose *Contracts* and press *Negotiate* beside a house, or *The great houses* in the journal. You need a [trade mast](trade.md#the-mast). Nobody negotiates while a raid of that house is on.

## Making a bargain

1. Choose what you want: a pact, talents from them, or both.
2. Put talents or goods under *You give*. They only take goods from [their own list](houses-and-raids.md#the-four-houses), and value them 30 % above the base price.
3. Look at the line below. It says at once whether they agree, and what speaks for and against it. *Balance it* fills in the talents that are just enough.
4. Press *Propose*.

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

- A house gives out talents worth one and a half gifts at most, and has as much again after 2 hours.
- A bargain with a pact in it raises their favour by 3, at most once in 30 minutes. If you only take talents, it costs you 5.

## When they come to you

Every 15 to 25 minutes a house makes an offer of its own, a tenth cheaper than what it would agree to otherwise. An enemy sells peace, a neutral house a trade pact or the right to dig, a friend its help. The offer stands for 10 minutes. *Accept* it, *Refuse* it, or change the terms and propose that instead.

## Breaking your word

Break works or a fortress of a house, or defeat its captain, while a pact with it runs, and every pact with it is over. It costs 10 favour on top, and all four houses trust you less for 2 hours.

To attack a house you have a pact with, declare war first. That ends the pacts, and nobody calls it breaking your word.

## Declaring war

You may attack manna works, a fortress or a captain only in a war. You are told so when you come near one. Fighting off parties and raids needs no war.

![Agag at war: swords on the names of the houses, the league that stands against you, and only peace left to choose](img/war.jpg)

*Declare war* stands beside what a house thinks of you. You can declare it on any house at any time.

- It begins 2 minutes later. An attack before that is treachery.
- All pacts with that house end, and so does a captain's truce. Its favour falls to -30 if it was higher, and its rival likes you 5 better.
- In the war your attacks cost the [usual favour](houses-and-raids.md#what-angers-them) and no more.
- The house takes no gifts and agrees to nothing but peace, which costs 10 points more than usual.
- A hostile house that raids your base is at war with you as well, without a word from you.

A war ends when you make peace, when you [defeat its captain](keeps.md#when-the-captain-has-fallen), or when its favour is back at -20.

## Treachery

If you attack without a war:

- That house thinks 50 less of you, and no better than -40. For a friend it is -55, for an ally -70.
- Every other house thinks 15 less of you.
- You are at war with that house at once. A captain you defeat this way leaves you no truce.
- **The league:** each other house that now thinks less than 0 of you goes to war with you too, and its favour falls to -30 if it was higher. The rival of the house you attacked joins only if it is hostile.

The league lasts 2 hours. Half a minute into a raid by one of them, a band of another arrives. Whoever makes peace with you leaves the league, and peace with the house you attacked ends it. The wars with the others go on until you end them.

[All pages](README.md) · [Houses and raids](houses-and-raids.md) · [Trade](trade.md) · [Held ground](held-ground.md) · [Keeps](keeps.md)
