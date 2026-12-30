# Balance

All numbers are in `scripts/data.gd`. `tests/balance.sh` plays the whole campaign for solo and for groups of 2, 4 and 8 with a greedy bot that has human limits: 1.1 minutes per machine placed, building 54 % of the time, travel, breaks for raids and for parties in the fields, and it raises what it can with the trowel. It fails outside 30 to 75 hours, if rank 3 takes over 4 hours, if any wait between purchases passes 240 minutes, or if one in the first 8 hours passes 60: that is when people decide whether to stay.

| Crew | To the last rank | Longest wait | Longest in the first 8 h | Manna in the 10 h after the last rank, against the start |
|---|---|---|---|---|
| Solo | 35.6 h | 56 min | 31 min | +121 % |
| Group of 2 | 37.4 h | 52 min | 29 min | +105 % |
| Group of 4 | 35.2 h | 49 min | 28 min | +105 % |
| Group of 8 | 35.6 h | 53 min | 35 min | +107 % |

`fruit=1` to `fruit=8` let somebody eat at every rank at once what the tree bears, gift and curse, each in another order of gifts. Hours to the last rank:

| Crew, order | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Solo | 33.8 | 34.5 | 34.3 | 34.0 | 33.8 | **33.7** | 34.4 | 34.6 |
| Group of 2 | 36.2 | **35.8** | 36.1 | 35.9 | 36.2 | 36.0 | 36.2 | 35.8 |
| Group of 4 | 34.5 | 34.4 | 34.5 | 34.7 | **34.2** | 34.4 | 34.5 | 34.8 |
| Group of 8 | 34.7 | 34.2 | 34.1 | 34.9 | 34.3 | **33.8** | 34.3 | 34.8 |

Four and eight people are closest to the limit, so more orders were played for them. The shortest of 24 for four is order 18 with 34.0 h, of 64 for eight order 46 with 33.6 h.

**The dove and the eagle** are in the hours of what `balance.sh` plays, not in the tables over all orders, which are older. The bot learns both and flies neither, so they only cost.

`balance.sh` plays orders 2, 7, 6 and 20, which were the shortest before there were tiers:

| Crew, with fruit | To the last rank | Longest wait | Longest in the first 8 h | Manna in the 10 h after the last rank, against the start |
|---|---|---|---|---|
| Solo | 34.5 h | 46 min | 27 min | +125 % |
| Group of 2 | 36.2 h | 51 min | 26 min | +109 % |
| Group of 4 | 34.4 h | 46 min | 35 min | +110 % |
| Group of 8 | 35.1 h | 51 min | 33 min | +102 % |

The gains are as large as 30 hours in all of them allowed when they were set. Discernment weighs most: every percent of it costs eight people some 20 minutes. After a change to a gift, to the pace or to the rest, play all these orders again and put the shortest into `balance.sh`.

`sabbath=1` keeps every seventh day (`SABBATH`): 5 minutes in every 168 without digging, making, selling or contracts, then machines 8 % faster until the next one. It goes with fruit and with both ways of living with the land. Hours to the last rank, with fruit in the shortest of the orders that `balance.sh all` plays:

| Crew, resting every seventh day | Land left out | Dress | Subdue | With fruit (order) | Dress, fruit | Subdue, fruit | Mixed, fruit |
|---|---|---|---|---|---|---|---|
| Solo | 34.9 | 35.0 | 34.8 | 33.7 (5) | 34.4 (3) | 33.8 (5) | 33.7 (4) |
| Group of 2 | 38.0 | 38.0 | 37.3 | 36.0 (6) | 36.2 (8) | 36.2 (8) | 36.3 (6) |
| Group of 4 | 36.0 | 36.3 | 35.8 | 34.6 (16) | 34.6 (2) | 34.5 (6) | 34.8 (17) |
| Group of 8 | 36.8 | 35.3 | 35.5 | 33.9 (54) | 33.8 (36) | 33.8 (18) | 34.0 (36) |

So the shortest way of every crew is one without the rest, by 23 to 34 minutes, and the Sabbath brings nobody nearer to the limit. A single row moves by up to 5 % when the bot buys two things in another order, so compare averages. Over orders 1 to 8 and with land left out:

| Crew | Never resting | Resting | Resting, no blessing (`bless=1.0`) | The blessing as a gift (`free=1`) |
|---|---|---|---|---|
| Solo | 34.1 | 34.1 | 34.4 | 33.6 |
| Group of 2 | 36.0 | 36.4 | 36.7 | 35.9 |
| Group of 4 | 34.5 | 35.0 | 34.9 | 34.6 |
| Group of 8 | 34.4 | 34.7 | 34.7 | 34.3 |

The rest costs about 1 % of the time and the blessing makes up for part of it: what is short late in the game are fields and hands, not machines. The last column is no way to play, it shows what the rest would be if it cost nothing at all. So 8 % is no danger to the 30 hours, whatever a crew makes of those five minutes.

`ass=1` gives everybody an ass from the first minute on, long before anybody can have one: 60 more in the pack are fewer ways home while manna is dug by hand. That is the only beast that brings a campaign forward by itself (the fox brings a handful of ore). `balance.sh all ass=1` plays all 832 campaigns. Before there were tiers the shortest took 1815 minutes, and 1816 without.

**Dress or subdue.** `land=dress` plants an olive grove for every 12 machines as soon as it is known how, `land=subdue` lets the land wither: machines are faster, thorns take 4 % of that back, and the shrines lose their pilgrims with the manna that is taken, down to half. Without `land=` the bot plays as if land did nothing. Hours to the last rank:

| Crew | Land left out | Dress | Subdue | Dress, fruit | Subdue, fruit |
|---|---|---|---|---|---|
| Solo | 35.6 | 34.9 | 34.8 | 33.9 (order 2) | 33.4 (5) |
| Group of 2 | 37.4 | 37.6 | 36.7 | 35.6 (6) | 35.4 (6) |
| Group of 4 | 35.2 | 35.7 | 35.3 | 34.2 (11) | 34.0 (5) |
| Group of 8 | 35.6 | 34.8 | 35.5 | 33.4 (15) | 33.4 (48) |

With fruit it is the shortest of the orders that `balance.sh all` plays: 8 for one or two people, for four people 24, for eight 64. `balance.sh` plays both ways, and fails too when dress and subdue of a crew are over 12 % apart. **Run `tests/balance.sh all` after any change to `LAND`, to the gifts in `MODS` or to `bless`.** It plays every order for every crew and way, with the rest and without, prints the shortest of each and fails below 30 h. Write the orders it finds into the lists in `balance.sh` and into this table. The shortest of all 832 takes 1996 minutes (alone, the mixed way, order 8), 1800 is the limit.

`land=mixed` is the way in between, groves at the shrines and smoke at the smelters: full haste, and the pilgrims still come. Eight people need 35.2 h that way, 33.6 with fruit (order 15, 2014 minutes). Both are played by `balance.sh`, with the rest and without. Whatever new thing joins the two halves of this bargain has to be played with it, too.

The bot believes that one grove keeps 12 machines green (`TENDS`). By the real rules that is a little too kind: machines under one grove a dozen give 2 to 5 % more, with two groves 6 %. So to dress the land is slightly weaker, or dearer, than the table says. The limit below is safe from that, since it only makes campaigns longer.

**The plagues** are in all of these numbers. From rank 4 on one comes every 95 minutes, in turn, and for three minutes everybody does nothing but answer it, or longer, if there are too many frogs for that: one person who knows where they sit, and the map shows it, needs 20 seconds and then 8 for each, running, four at once to the nearest water or edge. That was measured by the way they have to go, over the staged base and over squares of 120 to 240 m, and makes 3 to 6 minutes for one alone. Two need three. Frogs leave about 3.3 machines idle each, measured, 14 to 38 of them and fewer from minute to minute. That locusts sit on 20 flowers and lilies at a time is an estimate on the high side: in the staged base it is 6 of 18, side by side it could be 78. Lampstands are built once, for later darknesses they are only lit again. The hours do not hang on any of it: with no harm at all (`plagues=0`) the shortest campaign is still over 30 h. In the darkness there is no sun, with the blood no water and nothing that is made of it. Minutes to the last rank over all orders and ways, never resting and resting, measured before there were tiers:

| Crew | Shortest, no plagues (`plagues=0`) | Shortest | Average, no plagues | Average |
|---|---|---|---|---|
| Solo | 1871, 1890 | 1887, 1893 | 1935, 1929 | 1937, 1945 |
| Group of 2 | 1876, 1963 | 1948, 1968 | 1979, 2009 | 1993, 2013 |
| Group of 4 | 1853, 1884 | 1866, 1892 | 1889, 1918 | 1891, 1923 |
| Group of 8 | 1816, 1832 | 1813, 1838 | 1876, 1904 | 1882, 1907 |

So some 18 plagues make a campaign 6 minutes longer, 0.3 %: one costs about 20 seconds of earning, because what is short are ranks and fields, not three minutes of works. **That is why an answered one pays no talents.** With 30 seconds of the crew's earnings for each the average was that of a campaign without plagues, with 60 already shorter by up to 14 minutes. Thanks are a wreath and a line in the chronicle.

All switches go together, `tests/balance_sim.gd -- 1 players=8 fruit=48 land=subdue` plays one campaign.

The game does not end there. Fields grow back (`REGROW`, storms not counted here), so the model also plays ten hours past the last rank and fails if less than 10 % of the first load comes in.

**Psalms** (`PSALMS`) are research without an end: labour, harvest, shelter and plenty. Each verse costs `PSALM_GROWTH` times the one before and gives a little more of the same. They are there for the hours between two big purchases, so that manna and money always have somewhere to go. Before them the longest wait was 101 minutes.

The bot buys both giants by itself. `idle=1` lets them stand still, which shows what they are worth:

| Crew | To the last rank, idle | $ an hour after it, idle | working |
|---|---|---|---|
| Solo | 40.4 h | 1.81 M | 2.37 M |
| Group of 2 | 49.8 h | 2.92 M | 4.89 M |
| Group of 4 | 47.4 h | 3.22 M | 4.44 M |
| Group of 8 | 46.3 h | 3.50 M | 4.77 M |

Late stores are always full, so digging more is worth nothing by itself. That is why a giant sells far away what the stores cannot take (`bulk`).

**Tiers** (`Tiers.OF`, `scripts/tiers.gd`) are raised with the trowel, 0.12 minutes a building (`RAISE_MIN`), since one draws it over many. The bot raises a line where it would else have built one, and busy lines in rows of `BATCH` when the goods lie about and none of what they take in is short. Stores are raised only when what it saves for would not fit: larger stores for their own sake make it sit on manna it could have sold. Of the defence it pays for 6 eyes and 2 bows (`WATCH`), which give nothing in this model. By the end practically all miners, fires and halls stand at III or IV. `tiers=0` plays with the lessons bought and nothing raised:

| Crew, plain and with fruit | With tiers | `tiers=0` |
|---|---|---|
| Solo | 35.6, 34.5 h | 35.7, 35.0 h |
| Group of 2 | 37.4, 36.2 h | 36.9, 36.2 h |
| Group of 4 | 35.2, 34.4 h | 35.6, 34.5 h |
| Group of 8 | 35.6, 35.1 h | 34.7, 34.2 h |

So the hours hardly move: what is short for the ranks are fields, not machines. What a tier saves (ground, streams, hands, fuel) the model barely knows. The eleven lessons are what the campaign pays: a bot that never learns them is 2.4 to 4.4 h quicker than one that does (30.7 to 35.0 h over the same campaigns). Their price in talents is what weighs, their goods hardly matter. Half the talents or all of them moves the hours by less than the bot's own scatter, none at all by some 3 h.

**From hand to machine.** Driving the first harvester is fun for two hours, not for four. The autopilot used to cost 12000 and came at 4.2 h, and manna stood still at 65 a minute from the first hour until then. At 5000 it comes at 2.9 h, four more harvesters follow within half an hour, and the flow is five times as large. Look for such flat stretches with `--verbose`: `raw/min` should grow every hour.

**This is a model, not a playtest.** It is good at finding dead ends and runaway growth. It cannot say what is fun. The long waits are all late in the game. Treat the first real playtests as more important than this table.

## The second garden

After the flood (see "The flood" in `docs/GAME_DESIGN.md`) a garden holds 1.7 times the manna and goes by one covenant (`Data.COVENANTS`). `tests/balance.sh covenants` plays each of them, for one and for four, plain and with fruit in four orders. It fails outside 30 to 90 h, and when the average of a covenant is over 15 % from *The first garden*: then the choice is no choice. Hours to the last rank, plain and the average of those five, and how far that is from the first garden:

| Garden | Alone | Four |
|---|---|---|
| The first garden | 40.5, 39.6, 0 % | 41.9, 41.3, 0 % |
| Long summer | 41.0, 39.8, 0 % | 42.1, 41.3, 0 % |
| The narrow way | 40.3, 40.3, +2 % | 42.0, 41.2, 0 % |
| Giants in the earth | 40.3, 39.8, 0 % | 42.5, 41.6, +1 % |
| The full ear | 38.6, 38.1, -4 % | 41.2, 40.1, -3 % |
| Swords into plowshares | 42.6, 43.0, +9 % | 46.1, 45.4, +10 % |
| Every man under his vine, dressed | 40.1, 39.8, +1 % | 42.5, 41.5, 0 % |
| Tongues of fire | 40.6, 40.0, +1 % | 42.3, 41.1, 0 % |
| *Dressed* | 40.5, 39.6, 0 % | 42.4, 41.6, +1 % |
| *Gold* | 39.1, 39.1, -1 % | 41.7, 40.7, -2 % |

The last two rows are no covenants. *Dressed* is the first garden with `land=dress`, which *Every man under his vine* is measured against, since it is played that way. *Gold* is the first garden with 38000 talents in the pocket: two stacks of living water, the dearest goods that fit into one place, sold at the full price. The dearest goods in all eight places are 113000, and with that (`gold=113000`) it is 1 % shorter still.

Would anybody choose it?

| Covenant | Who takes it, and why |
|---|---|
| Long summer | Who builds more than they fight. Sunflowers give half as much again and no storm stops them, but storms no longer grow the fields either |
| The narrow way | Who wants a railway. Machines side by side and chariots between them, and streams only where they must be. The hours are the same, the base is another one |
| Giants in the earth | Who likes serpents. A basket of scales is worth twice as much from then on, and every quarter of an hour something old comes by that wants the harvesters |
| The full ear | Who wants few ways and full loads. With four fields fewer to buy and to walk to it is the shortest, by a little, but the second charter comes late and there is seldom another field to go to |
| Swords into plowshares | Who has had enough of raids, or plays with children. It is the longest: a tenth off every price costs more than the time that raids take. That is the price of peace |
| Every man under his vine | Who dresses the land anyway, and they lose nothing by it. Not for whoever subdues it. Fields twice as soon back are felt after the last rank, not on the way there |
| Tongues of fire | Who likes a large factory. Late in a campaign fields and hands are short, not machines, so the fifth is felt in the middle and the power bill always |
| The first garden | Who liked it as it was. Nothing to remember and nothing to pay |

Two have other numbers than they were given at first. *Swords into plowshares* took a third off every price and was 30 % longer than all others, with a quarter off 21 %, with a fifth 17 %, with nothing off 2 %. *Every man under his vine* healed only the land. That settles where it always does, just sooner, so the covenant cost something and gave nothing.

One row plays alone with `tests/balance_sim.gd -- 1 players=4 reserve=3.4 covenant=swords`. `gold=38000` is what they bring along, `storms=1` lets the bot feel storms, which it leaves out elsewhere (hardly any difference), and any key of `MODS` overrides that of the covenant: `price=0.8`.

The 60 minutes that no early wait may pass do not count here: whoever makes a covenant has stayed already. What the model believes and does not measure: raids and parties take 14 % of everybody's time from rank 3 on (`RAIDS`, from the length of the fights in `tests/raid.sh`, one raid in half an hour at most and some four parties an hour) and leave half of the income beside the market (`SALVAGE`), old serpents that roam cost 2 % (`HUNTED`). Of what *Giants in the earth* gives it knows only the scales it breeds itself, late and few, and none from the serpents that roam: the 1 % in the table is what they cost, not what they bring. It does not play the narrow way with chariots, it only pays more for streams.

`houses=1` plays a crew with two allies and two neutral houses: no raids, half of the parties, nothing of what raids leave, and contracts at what allies pay. Four houses offer in turn, so that is 15 % more on average. No gift is in it, because contracts alone get there. `houses=-1` plays four sworn enemies: a raid in 20 minutes, a quarter larger. Shortest of the rows of `balance.sh`, in minutes, 1800 is the limit:

| | Shortest |
|---|--:|
| As ever | 1815 |
| Two allies (`houses=1`) | 1862 |
| Four sworn enemies (`houses=-1`) | 1809 |

Peace is no short cut: the time it saves is worth less than what raids leave. Whoever raises `BONDS.pays` or `BONDS.large` plays both again.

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

## Fertile land

Fertility (`Data.FERTILE`) changes how fast a field's manna is dug, not how much there is. The balance bot takes each field's share of manna on Rich ground from the world of seed 1, digs that first and the rest after it.

## Levers

| To change | Use |
|---|---|
| Time to the last rank | `RESERVE`, then `CREWS[].reserve` |
| How long a field needs to recover | `REGROW`, `STORM_GROW` |
| What a giant is worth | `bulk`, `rate` in `GIANTS` |
| Steps after the last rank | `LEGEND`, `LEGEND_DEPTH` |
| Something to buy between two goals | `PSALMS`, `PSALM_GROWTH` |
| What a forbidden fruit is worth | `gain` in `FRUIT.gifts`. Dominion, Lightness, Increase and Husbandry hardly move the hours |
| Resting every seventh day | `rest` and `bless` in `SABBATH`. The hours hardly feel either |
| Plagues | `every` in `PLAGUE`. The hours hardly feel them, but a pay for them they would |
| What a covenant is worth | its row in `COVENANTS`, and its `say` with it |
| What living and withered land give | `LAND`: `more` and `fast` for machines, `lily` for water and wind, `field`, `pilgrims`. How soon it comes and goes: `heal`, `wither`, `grove`, `smoke` |
| Pace of one phase | that rank's `pct`, the `cost` of its tech |
| What tiers cost a campaign | `cost` of the eleven tier lessons, then `cost` of each step in `Tiers.OF`, rates last |
| Harvesters against factory | `HARVESTER_GROWTH`, the `value` of refined goods |
| Punishing monoculture | `MARKET_RECOVERY`: selling one thing floods its price |
| What a sample for the merchants does | `lift` in `CARAVAN`, `crowd` for how much less it does the more of you there are, then `high`. The bot goes every ten minutes. Money is what holds up four people and more, so they feel it most: a sample that lifts a price all the way takes them to the end in 25 h, which is why there is a `crowd`. `caravan=0` plays without |
| How soon a house turns, what friends pay and gifts cost | `BONDS` |
| Crew scaling | `CREWS[].cost` and `raid` |

Use `tests/balance.sh --verbose` to see what the bot bought and when each rank fell.
