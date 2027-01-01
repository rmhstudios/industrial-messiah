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

`mood` above 0 and `fear` only help to get a pact or talents, they are never paid out beyond the purse. They agree from 0 on. Nothing on the table is no proposal.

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
