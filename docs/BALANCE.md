# Balance

All numbers are in `scripts/data.gd` and, for what a tier costs and gives, `scripts/tiers.gd`. `tests/balance.sh` plays the whole campaign for one person and for groups of 2, 4 and 8 with a greedy bot that has human limits: 1.1 minutes per machine placed, building 54 % of the time, travel, breaks for raids and for parties in the fields, it makes what is offered and raises what it can with the trowel. It is there for whoever tunes numbers: nothing runs it before a merge, and no length is wrong. It marks a row as FAIL if the last rank is never reached, if rank 3 takes over 4 hours, if any wait between purchases passes 240 minutes, if one in the first 8 hours passes 60 (that is when people decide whether to stay), or if a crew without tiers is not at least 10 % slower.

| Crew | To the last rank | Longest wait | Longest in the first 8 h | Manna in the 10 h after the last rank, against the start |
|---|---|---|---|---|
| Alone | 37.7 h | 66 min | 25 min | +93 % |
| Group of 2 | 40.3 h | 101 min | 32 min | +88 % |
| Group of 4 | 35.8 h | 95 min | 34 min | +88 % |
| Group of 8 | 35.2 h | 56 min | 36 min | +88 % |

**One row is one path.** The bot buys what it can in order of price, so a small change moves a single row by 2 to 3 hours, and more where an offering is involved. Judge a change by several rows, for example plain, `sabbath=1` and `land=dress`.

## Servants of clay

The bot builds up to three potter's houses once it has learned of them, and each makes its own work 4 % quicker (`SERVED` in `tests/balance_sim.gd`, a guess: four servants with 20 pieces in their hands do the odd job, not the building). All rows of `tests/balance.sh` then lie between 34.7 and 61.8 hours. With three times that share the shortest ones stay at 35.7 h (eight, dressed), 37.8 h (eight, mixed, fruit and rest) and 45.0 h (alone, dressed): hands are not what a crew waits for that late.

## Tiers and offerings

A crew gets on by making its works better (`docs/superpowers/specs/2026-12-30-31-tiers-design.md`). Three things make it so:

- **Fittings.** A step to II is paid in brass fittings, to III in gold fittings, to IV in cunning work (`Tiers.OF`). Each is made of the one before and takes long: 12, 60 and 180 seconds.
- **Offerings** (`offer` in `PROPHECIES`, for one, times the crew's `cost`). From rank 5 the next rank asks for goods besides manna. The first ones are small. Later ones are thousands of fittings: too many for halls that stand at I.
- **The Psalm of Skill** makes whatever is raised 5 % quicker, verse after verse, paid in cunning work.

`tiers=0` raises nothing and learns none of the eleven tier lessons, `tiers=2` and `tiers=3` stop at II and III. Hours to the last rank, the average of plain, `sabbath=1` and `land=dress`:

| Crew | `tiers=0` | Up to II | Up to III | All |
|---|---|---|---|---|
| Alone | 63.7 | 38.9 | 38.1 | 36.9 |
| Group of 2 | 64.6 | 41.8 | 41.1 | 40.8 |
| Group of 4 | 46.3 | 36.5 | 36.2 | 35.6 |
| Group of 8 | 41.4 | 35.4 | 35.2 | 35.4 |

So tiers are the way forward: a crew without them needs 17 to 73 % longer, most where there are few hands, since a hall raised takes a tenth of the time of a hall built. It stands at single offerings for 6 to 18 hours. II is what matters most. III and IV each save an hour or two for one, less for more, and nothing that can be measured for eight: their lessons and fittings cost about what they give until the last rank. With all tiers the longest wait for goods alone is mostly under 90 minutes, and the rank that binds is mostly the eleventh or twelfth (brass, then gold fittings). For one or two people offerings hardly bind at all.

**What the model believes about tiers.** It builds at most 60 halls of a kind for one crew of one and 120 for larger ones, so without raising it runs out. Somebody who builds three times as many would not. It knows what is asked only once the rank before has come, and wants it made within half an hour. It never spends on raising what is asked of it, unless that helps to make it. It raises 6 eyes and 2 bows (`WATCH`), which give nothing here. Ground, streams, room and fuel saved it barely knows.

## Fruit, rest and the land

**A world that grows.** Every world begins with `CREWS[0]`. When a second person has played in it for an hour (`FLOOD.played`), `Sim.grow` doubles the manna in the ground and the manna taken, so the share taken stays the same, and prices, raids and fleet are those of `CREWS[1]` from then on. `grow=10` does that after 10 hours, `with=4` has four people from then on, `with=1` has the other one leave at once and for good. Hours to the last rank, longest wait:

| Grows after | Two people | Four people | One, the other left |
|---|---|---|---|
| 1 h | 35.9 h, 54 min | 32.8 h, 64 min | 43.3 h, 85 min |
| 10 h | 38.6 h, 63 min | 34.2 h, 62 min | 39.8 h, 87 min |
| 20 h | 36.7 h, 72 min | 36.2 h, 71 min | |

Whoever is left alone in a world that has grown needs up to 10 hours more than one who never had company.

`fruit=1` to `fruit=8` let somebody eat at every rank at once what the tree bears, gift and curse, each in another order of gifts. Hours to the last rank:

| Crew, order | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Alone | 36.2 | 40.5 | 35.7 | **34.6** | 36.6 | 37.2 | 35.2 | 35.8 |
| Group of 2 | 40.7 | 39.4 | **39.2** | **39.2** | 43.3 | 40.7 | 41.2 | 40.8 |
| Group of 4 | 34.0 | 35.8 | 34.8 | 34.0 | 34.4 | 34.5 | **33.9** | 34.2 |
| Group of 8 | 34.9 | 35.5 | 35.9 | 36.9 | 35.1 | **34.7** | 34.9 | **34.7** |

**Farming** (`Data.FARM`) is played by every crew but the one that subdues the land. The bot lays out at most ten plots of each kind for each person who counts (`CREWS.cost`), for the market takes no more. Crops go by neither power, faith nor haste. Dressing the land is about 2 % quicker with farms than without, on average over the crews, and single rows move by up to 10 % when a price changes by a tenth. So judge a new price by several rows. The bonus of a feast is not in the model: it does nothing for a machine.

`sabbath=1` keeps every seventh day (`SABBATH`): 5 minutes in every 168 without digging, making, selling or contracts, then machines 8 % faster until the next one. Average of the orders 1 to 8: never resting 36.5, 40.6, 34.5 and 35.3 h for 1, 2, 4 and 8, resting 36.9, 39.5, 36.0 and 36.0 h. So the rest shortens the campaign for nobody by much.

**Dress or subdue.** `land=dress` plants an olive grove for every 12 machines as soon as it is known how, `land=subdue` lets the land wither: machines are faster, thorns take 4 % of that back, and the shrines lose their pilgrims with the manna that is taken, down to half. `land=mixed` is the way between, groves at the shrines and smoke at the smelters. Without `land=` the bot plays as if land did nothing. `balance.sh` marks it when dress and subdue of a crew are over 12 % apart.

| Crew | Land left out | Dress | Subdue | Dress, fruit | Subdue, fruit |
|---|---|---|---|---|---|
| Alone | 37.7 | 35.6 | 36.8 | 34.5 (order 5) | 35.0 (1) |
| Group of 2 | 40.3 | 39.8 | 41.7 | 37.7 (2) | 37.8 (6) |
| Group of 4 | 35.8 | 34.9 | 34.8 | 32.9 (14) | 33.3 (23) |
| Group of 8 | 35.2 | 34.0 | 35.8 | 31.4 (59) | 33.8 (16) |

**`tests/balance.sh all`** plays 832 campaigns: every order of fruit for every crew (8 for one or two, 24 for four, 64 for eight) and way of living with the land, with and without the rest. It prints the shortest of each. The orders it finds go into the lists in `balance.sh`. The shortest of all takes 1887 minutes (eight, dressed, order 59).

| Crew, resting, shortest order | Land left out | Dress | Subdue | Mixed |
|---|---|---|---|---|
| Alone | 35.8 (3) | 34.3 (2) | 35.5 (8) | 35.7 (6) |
| Group of 2 | 38.6 (1) | 37.7 (8) | 37.8 (6) | 38.5 (1) |
| Group of 4 | 33.9 (21) | 33.2 (8) | 34.3 (6) | 33.8 (6) |
| Group of 8 | 34.0 (54) | 31.8 (59) | 33.0 (4) | 34.2 (9) |

The bot believes that one grove keeps 12 machines green (`TENDS`). By the real rules that is a little too kind: machines under one grove a dozen give 2 to 5 % more, with two groves 6 %. So to dress the land is slightly weaker, or dearer, than the tables say.

**The plagues** are in all of these numbers. From rank 4 on one comes every 95 minutes, in turn, and for three minutes everybody does nothing but answer it, or longer, if there are too many frogs for that: one person who knows where they sit, and the map shows it, needs 20 seconds and then 8 for each, running, four at once to the nearest water or edge. That was measured by the way they have to go, over the staged base and over squares of 120 to 240 m, and makes 3 to 6 minutes for one alone. Two need three. Frogs leave about 3.3 machines idle each, measured, 14 to 38 of them and fewer from minute to minute. That locusts sit on 20 flowers and lilies at a time is an estimate on the high side: in the staged base it is 6 of 18, side by side it could be 78. Lampstands are built once, for later darknesses they are only lit again. With no harm at all (`plagues=0`) the crews need 36.5, 40.4, 34.8 and 35.6 h: within the scatter, what is short are ranks and fields, not three minutes of works. **That is why an answered one pays no talents.** Thanks are a wreath and a line in the chronicle.

All switches go together, `tests/balance_sim.gd -- 1 players=8 fruit=48 land=subdue` plays one campaign.

The game does not end there. Fields grow back (`REGROW`, storms not counted here), so the model also plays ten hours past the last rank and fails if less than 10 % of the first load comes in.

**Psalms** (`PSALMS`) are research without an end: labour, harvest, shelter, plenty and skill. Each verse costs `PSALM_GROWTH` times the one before and gives a little more of the same. They are there for the hours between two big purchases and after the last rank, so that manna, money and fittings always have somewhere to go. The bot sings some 12 verses of skill.

**The temple of Solomon** (`TEMPLE`) takes the goods of the second half of a campaign. `temple=1` raises it as soon as it is known how, `temple=2` and so on with the gifts in another order. What the stage at work lacks is made on purpose and goes there once no goal needs it, `CARRIED` of each good a minute. Without `temple` the bot does not learn it. Hours at which each stage stands, beside the last rank, played on the rules after 0.6.0:

| Crew, `temple=1` | 1 | 2 | 3 | 4 | 5 | 6 | 7 | Last rank | Without a temple |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Alone | 19.4 | 22.5 | 24.1 | 24.6 | 48.4 | 49.5 | | 45.5 | 47.7 |
| Group of 2 | 19.8 | 21.1 | 22.4 | 22.9 | 28.6 | 32.5 | 35.5 | 51.4 | 56.6 |
| Group of 4 | 17.1 | 18.6 | 19.8 | 20.2 | 23.4 | 24.6 | 27.3 | 46.1 | 48.1 |
| Group of 8 | 15.5 | 17.1 | 18.3 | 18.8 | 21.4 | 22.3 | 28.0 | 37.6 | 39.0 |

So the last rank comes 4 to 9 % sooner with it. With the shortest orders of fruit, eight people need 36.2 and 37.5 hours. The bot alone stands still at the holy place, because its psalms want the same pots of manna. **Its price keeps the temple from making campaigns too short:** the earning is left alone by every gift, but whoever makes a stage much cheaper has to play `tests/balance.sh all temple=1`. `gifts=1` with it is no way to play, there nobody pays or carries anything.

The bot buys both giants by itself. `idle=1` lets them stand still, which shows what they are worth:

| Crew | To the last rank, idle | $ an hour after it, idle | working |
|---|---|---|---|
| Alone | 40.8 h | 2.59 M | 2.71 M |
| Group of 2 | 48.6 h | 3.46 M | 4.76 M |
| Group of 4 | 43.9 h | 3.15 M | 4.42 M |
| Group of 8 | 43.5 h | 3.07 M | 4.35 M |

Late stores are always full, so digging more is worth nothing by itself. That is why a giant sells far away what the stores cannot take (`bulk`).

**From hand to machine.** Driving the first harvester is fun for two hours, not for four. The autopilot used to cost 12000 and came at 4.2 h, and manna stood still at 65 a minute from the first hour until then. At 5000 it comes at 2.9 h, four more harvesters follow within half an hour, and the flow is five times as large. Look for such flat stretches with `--verbose`: `raw/min` should grow every hour.

**This is a model, not a playtest.** It is good at finding dead ends and runaway growth. It cannot say what is fun. A bot that starves one line of another can stand for hours where a person would look and lay a stream: when a row jumps, read its `--verbose` log before changing a number. Treat the first real playtests as more important than these tables.

`houses=1` plays a crew with two allies and two neutral houses: no raids, half of the parties, nothing of what raids leave, and contracts at what allies pay. Four houses offer in turn, so that is 15 % more on average. No gift is in it, because contracts alone get there. `houses=-1` plays four sworn enemies: a raid in 20 minutes, a quarter larger. Shortest of the rows of `balance.sh`, in minutes:

| | Shortest |
|---|--:|
| As ever | 1815 |
| Two allies (`houses=1`) | 1862 |
| Four sworn enemies (`houses=-1`) | 1809 |

Peace is no short cut: the time it saves is worth less than what raids leave.

## Defence

Nobody should have to stand guard. `tests/defence.sh` raids a base that nobody is at: 40 smelters and 12 turbines, with its defences around them. `all` prints this table. Buildings lost, on average over four raids, by rank and by what defends:

| Rank | Nothing | 2 turrets | 4 | 8 | 12 | 24 | 8 and 2 barracks | 12 and 4 barracks |
|---|---|---|---|---|---|---|---|---|
| 3 | 13 | 0 | 0 | 0 | 0 | 0 | | |
| 5 | 30 | 11 | 3 | 0 | 0 | 0 | | |
| 7 | 37 | 25 | 10 | 1 | 0 | 0 | 0 | 0 |
| 9 | 50 | 32 | 16 | 3 | 0 | 0 | 0 | 0 |
| 11 | 52 | 42 | 25 | 6 | 1 | 0 | 0 | 0 |
| 13 | 52 | 44 | 26 | 8 | 2 | 1 | 0 | 0 |
| 15 | 52 | 44 | 28 | 13 | 4 | 2 | 0 | 0 |

At 52 the whole base is gone. Two turrets are enough for the first raids, more turrets carry the middle of the game, and guards beside them make the end safe. Fighting yourself is quicker and pays, but is never needed.

## Callings

`callings=1` gives everybody in the bot's crew a calling from the first minute. Without the option → with it, hours to the last rank:

| Crew | plain | `sabbath=1` | `land=dress` | mean |
|---|--:|--:|--:|--:|
| alone, a pilot | 46.9 → 43.5 h | 48.4 → 46.3 h | 42.8 → 44.2 h | 46.0 → 44.7 h, -2.9 % |
| two: pilot, scribe | 55.5 → 55.3 h | 52.5 → 53.9 h | 49.5 → 50.3 h | 52.5 → 53.2 h, +1.2 % |
| four: pilot, scribe, smith, husbandman | 48.4 → 45.2 h | 47.5 → 45.9 h | 45.2 → 43.7 h | 47.0 → 44.9 h, -4.4 % |
| eight: two of each | 39.0 → 37.1 h | 36.2 → 35.5 h | 36.1 → 35.6 h | 37.1 → 36.1 h, -2.9 % |

By the mean of the three, a campaign ends between 4 % sooner and 1 % later. Single rows move by up to 7 %, which is less than a run of the bot moves by when anything new can be learned, so read the mean only.

The model knows two gifts of eighteen: a pilot's harvester digs a fifth faster, and a scribe's research costs a tenth less talents. Steps come after as long as `Data.CALLING` says at a quarter of the fastest pace: II after 80 minutes, III after 5.3 hours. It leaves out every other gift (mending, serpents, fights, laying and taking back tablets, tending and feasts, a faster and tougher harvester), who learns faster or slower than that, anybody changing their calling, and a pilot who goes on driving after the autopilot: from then on the bot's harvesters drive by themselves, and no gift of a pilot counts.

## Fertile land

Fertility (`Data.FERTILE`) changes how fast a field's manna is dug, not how much there is. The balance bot takes each field's share of manna on Rich ground from the world of seed 1, digs that first and the rest after it.

## Levers

| To change | Use |
|---|---|
| Time to the last rank | `RESERVE`, then `CREWS[].reserve` |
| How much tiers are needed | `offer` in `PROPHECIES`, the later the more. The halls of a kind a crew builds decide where it binds |
| What tiers cost | `cost` of the eleven tier lessons, then the fittings of each step in `Tiers.OF`, times in `RECIPES` |
| How long a field needs to recover | `REGROW`, `STORM_GROW` |
| What a giant is worth | `bulk`, `rate` in `GIANTS` |
| How long the temple takes, and what it gives | `cost` and `gain` in `TEMPLE` |
| Steps after the last rank | `LEGEND`, `LEGEND_DEPTH` |
| Something to buy between two goals | `PSALMS`, `PSALM_GROWTH` |
| What a forbidden fruit is worth | `gain` in `FRUIT.gifts`. Dominion, Lightness, Increase and Husbandry hardly move the hours |
| Resting every seventh day | `rest` and `bless` in `SABBATH`. The hours hardly feel either |
| An altar | `cost` and `last` in `WONDERS`. `wonders=1` lets the sun stand still every day, the only wonder that makes goods. It costs about what it gives, so the hours hardly feel it |
| Visions | `VISIONS`: `every` for how often, `gives` of the wheels and `fast` of the writing for how much. `visions=1` to `5` plays all five in turn, beginning with that one. Over five orders of fruit: two people 48.1 h without and 48.5 h with them, four 43.1 and 42.7 h, eight 36.8 and 37.4 h. That is no more than one row alone moves by |
| Plagues | `every` in `PLAGUE`. The hours hardly feel them, but a pay for them they would |
| What a covenant is worth | its row in `COVENANTS`, and its `say` with it |
| What living and withered land give | `LAND`: `more` and `fast` for machines, `lily` for water and wind, `field`, `pilgrims`. How soon it comes and goes: `heal`, `wither`, `grove`, `smoke` |
| Pace of one phase | that rank's `pct`, the `cost` of its tech |
| Harvesters against factory | `HARVESTER_GROWTH`, the `value` of refined goods |
| Punishing monoculture | `MARKET_RECOVERY`: selling one thing floods its price |
| What a sample for the merchants does | `lift` in `CARAVAN`, `crowd` for how much less it does the more of you there are, then `high`. The bot goes every ten minutes. Money is what holds up four people and more, so they feel it most: a sample that lifts a price all the way takes them to the end in 25 h, which is why there is a `crowd`. `caravan=0` plays without |
| What a foretold famine is worth | `thin` in `YEARS`: how much of the two goods the market takes before their price falls in the lean years, `crowd` for how much less of it the more of you there are, then `rest`. The bot reads every dream aright and keeps both goods until the famine. Before tiers and offerings the usual depth took crews of eight through in 28.8 h, so the depth is half, and 27 % for eight. With tiers and offerings goods hold a crew up more than talents do: over four sizes of crew, plain, dressed and resting, a campaign is on average as long as without the years, single ones 7 % shorter to 13 % longer. `years=0` plays without, `years=2`, `3` .. with other goods, `deaf=1` with a crew that heeds nothing |
| What friends can send | `ashore` and `grows` in `SHIPS`. Goods of friends cannot be sold, and money and digging are what holds a crew up, so they save work and hardly any hours. `tests/balance.sh ships=1` plays with friends who always send just what is short, as much as comes ashore: 34 h and more for every crew. `ships=3` is three times as fast. Without it the bot has no friends and leaves the research out |
| How soon a house turns, what friends pay and gifts cost | `BONDS` |
| Crew scaling | `CREWS[].cost` and `raid` |

Use `tests/balance.sh --verbose` to see what the bot bought and when each rank fell.
