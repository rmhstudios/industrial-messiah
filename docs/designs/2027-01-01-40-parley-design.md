# 40. Parley: negotiating with the great houses

**Goal.** You sit down with a house as in the diplomacy screen of a Total War: whoever speaks for it stands before you in 3D, you lay terms on the table, see what they think of them and why, and strike a treaty that changes how the garden runs. "Agree with thine adversary quickly, whiles thou art in the way with him." (Matthew 5:25)

**Status.** Asked for by Alex on 1 January 2027: "a total war style negotiation system with the great houses complete with the 3d model showing itself". Every number is a first proposal.

## 1. Who speaks

| House | Speaker | If he has been defeated |
|---|---|---|
| 0 Hiddekel | Og of Bashan (`og`) | the steward of the house |
| 1 Gihon | Agag (`agag`) | the same |
| 2 Pison | Nimrod (`nimrod`) | the same |
| 3 Euphrates | Tubal-cain (`tubal`) | the same |

The steward is a figure of the crowd in the colour of the house. Defeated means `parts.keep` has him `fallen`.

## 2. Terms

What goes over the line, and what both sides weigh:

```
terms = {give = talents, item = good or "", n = how many, take = talents, pacts = [id, ...], foe = house or -1}
```

| Pact | On screen | What it does | Lasts | Needs |
|---|---|---|--:|---|
| `peace` | Peace | That house sends no party and no raid. What is out on the field goes home, a raid on its way is called off | 1 h | not a friend yet, no captain's truce |
| `passage` | Right to dig | Digging, giants and autopilots on its fields cost no favour and stir up nobody | 1 h | |
| `trade` | Trade pact | Its contracts pay 15% more, and it makes offers twice as often as the others | 1.5 h | neutral |
| `aid` | Help in raids | It sends fighters when another house raids you, as an ally does | 1.5 h | friend, no ally yet |
| `hold` | Hold back a house | The house `foe` sends no party and no raid. `foe` takes it ill: -10 | 1 h | neutral, `foe` is not its friend (only rivals never are) and not yourself at peace with it |

A pact that runs cannot be struck again until less than a quarter of its time is left.

## 3. What they think of it

One function, `Parley.weigh`, the same on host and client, so the screen answers at once and the host decides by the same sum. 10 points are worth one first gift (`Wrath.price_at(rank, mul, 0)`).

| Row | Points |
|---|---|
| `give` | 10 for each gift's worth of talents |
| `goods` | the same by their value: ×1.3, only what the house wants can be given |
| `take` | -11 for each gift's worth |
| a pact | `cost` in `Data.PARLEY.pacts`, peace by how hostile they are |
| `mood` | a fifth of the relationship, -20 to 20 |
| `fear` | 4 for each fortress of theirs you hold, 3 for each broken works, 6 if their captain is down, at most 15. Only if they are no friend |
| `rival` | -8 if their rival is a friend of yours |
| `oath` | -15 as long as you are known to break your word |

`mood` above 0 counts for no more than the pacts on the table cost, so a friend grants a pact for it but hands out no talents. `fear` does both. The purse is the limit. They agree from 0 on. Nothing on the table is no proposal.

- **Purse.** A house hands out at most 1.5 gifts' worth of talents, and has that much again 2 hours later.
- **Goodwill.** A bargain with a pact in it raises their favour by 3, once in 30 minutes. One in which you only take costs 5.
- **Breaking your word.** Break their works or a fortress, or defeat their captain, while any pact with them runs: all pacts with them end, -10 on top of what it costs anyway, and for 2 hours every house holds it against you (`oath`).
- **Calling it off.** A pact can be ended by you at any time: -5, no other harm. Nothing is paid back.
- **They come to you.** From rank 2 every 15 to 25 minutes a house makes an offer that fits how it stands: an enemy sells peace, a neutral house a trade pact or the right to dig, a friend its help or to hold back another house. It is a tenth cheaper than what they would agree to, and stands for 10 minutes. You accept, refuse, or change the terms and propose your own.
- Nobody parleys with a house whose raid is on the field, below rank 2, or without a trade mast.

## 4. The window

`hud.open("parley")`, opened by *Negotiate* in each house's row under *Contracts* in the market, and from the journal. 1192 x 690.

- **Left, over the whole height: the speaker**, from the knees up, in the light and the cloth of his house, his eyes on you, breathing. He greets you with a verse that fits how you stand, nods and speaks when he agrees, turns away when he refuses, threatens when he is an enemy.
- **Right:** the four houses as tabs, how it stands with this one, the pacts that run with their time. Then the table: *You give* | *Treaty* | *They give*. Under it a balance with the rows of `weigh` and the verdict, and the buttons *Balance it* (fills in the talents that make it just acceptable), *Propose*, or for their offer *Accept* and *Refuse*.

## 5. Between host and client

- **Asked:** `Net.send("parley", [house, terms])` proposes. `("parley_answer", [house, yes])` answers their offer. `("parley_quit", [house, pact])` ends a pact. The host believes none of it unread.
- **Told:** `emit("parley", [house, what, pact ids, name of who spoke])` to everybody, what: `yes`, `no`, `offer`, `broken`, `quit`. The speaker's gesture follows it, except that your own proposal is answered on your machine at once by `weigh`.
- **State of the part**, twice a second from rank 2 on: `{fear = [4 numbers], purse = [4, share of a full purse in hundredths], down = [houses whose captain has been defeated], pacts = [[house, id, seconds left, foe], ...], offers = {house: [terms, seconds left]}, oath = seconds}`. What is empty is left out.
- `Parley.see(...)` makes from it what `weigh` needs, `Parley.sight(house)` the same on the host. Seconds are sent in whole minutes, rounded up, and the client counts down by itself.

## 6. Declaring war

Alex, 1 January 2027: "We should have a system where you need to declare war, and if you attack without doing so it massively decreases relationships and can spawn alliances against you".

Whoever breaks works or a fortress or defeats a captain does it in a war, or it is treachery. Fighting off parties and raids never needs one. The part is `war`, its numbers are `Data.WAR`.

**At war with a house** is on or off. It begins
- when you declare it, 2 minutes later: they have time to arm. Every pact with them ends at once, and nobody calls that breaking your word. Their favour falls to -30 at least, their rival likes you 5 better. It can be declared on any house at any time, in a captain's truce too, which it ends.
- when that house raids your base and is hostile. They struck first. The very first raid may be of a neutral house and means no war.
- at once with treachery, see below.

It ends when you make peace (the pact), when their captain is defeated (the truce), or when their favour is back at neutral. In a war, works, fortress and captain cost what they always cost, without the extra for a friend: the declaration has made an enemy of him already. Peace is the only pact to be had, and costs them 10 points more. They take no gifts: one would undo a declaration for little money.

**Treachery** is the same without a war, once: the war is on with it.
- Their favour falls by 50, and to -40 at least, -55 for a friend, -70 for an ally. There is no truce for a captain defeated that way.
- Every other house thinks 15 less of you.
- With pacts running it is broken word as well, see section 3.
- **The league.** Each other house that now thinks less than 0 of you joins the victim, its rival only if it is hostile. All of them are at war with you, their favour falls to -30 at least, and for 2 hours a raid of one brings a band of another along. Whoever makes peace with you leaves it, and if that is the victim it is over.

This takes the place of the multiplied costs for friends and allies of pull request 244.

**Nobody stumbles into it.** Who comes near works, a fortress or the gate of a keep of a house without a war is told so, once in 10 minutes: what it would be, and where war is declared.

**In the window:** *Declare war* beside the level, with a question that names what ends and when it begins. While it is declared, the time until it begins, then *At war*. The houses in the league are named with the time left.

- Asked: `("war", [house])`. Told: `emit("war", [house, what, others])`, what: `declared`, `begun`, `treachery`, `over`. State: `{at = [houses], soon = {house: seconds}, league = [victim, seconds, others]}`, left out when empty.
- For later layers: what a house thinks changes only in `Wrath.move`, whether it agrees only in `Parley.weigh`, and whether you may strike only in `War.fair(house)`.
