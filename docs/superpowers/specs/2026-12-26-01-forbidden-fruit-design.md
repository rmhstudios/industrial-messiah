# 1. The Forbidden Fruit

**Goal.** One tree, one rule everybody knows, and nobody who can stop the friend who breaks it. One bites, all are changed.

**Approaches.** A vote (no story), a shop (no risk), **any single player, at once, for everybody** (chosen: the argument afterwards is the feature).

## Design

**The tree** stands in the middle of the garden: a broad, old, beautiful tree, 9 m high, not to be cut, on the free ground nearest to the landing at least 12 m from the first cottage. In a new world its place comes from the seed and nothing can be built within 3 tiles. In an old world the part picks the nearest free ground once and keeps it.

**The fruit.** Reaching a rank ripens one fruit, seen from afar. It carries one gift and one curse. Look at it: the gift stands there in full, and below it only "*and a curse*". It hangs until it is eaten or the next rank replaces it. One fruit at a time.

**The bite.** E, hold 1.5 s, cannot be undone. Everybody reads, large: "*NAME did eat.*" Then the gift, then the curse, by name and with its time.

**Gifts are for good. Curses last 20 minutes of play** and are over when they are over: leaving does not help, dying does not help. They stop while the Sabbath rests.

| Gift (at most twice each) | |
|---|---|
| Fruitfulness | Machines 3 % faster |
| Abundance | Harvesters and spires dig 2 % faster |
| Dominion | Eyes, bows and watchmen strike 15 % harder |
| Discernment | The market takes 1 % more before prices fall |
| Lightness | Everybody walks and runs 6 % faster |
| Increase | Stores hold 20 % more |
| Husbandry | Fields grow back 15 % faster |
| Understanding | Research costs 2 % fewer talents |

| Curse | For 20 minutes |
|---|---|
| Thorns and thistles | Machines a quarter slower |
| Sweat of thy face | Nobody can run |
| Enmity | Serpents hear twice as well |
| Nakedness | No halo works |
| Dust | Harvesters a third slower |
| Exile | Nobody can fly |
| Toil | Building costs half as much again |
| Shame | Robes turn to fig leaves, and stay so for the time |

The pair is drawn when the fruit ripens, from the world's own dice, and kept in the save, so opening an older save gives the same fruit. Gifts come like a shuffled pack: none a second time before every one has come once. No pair cancels itself (Fruitfulness never with Thorns, Abundance never with Dust, Lightness never with Sweat).

**The curse shows** as one icon with its time beside the gauges, and in the pages of the guide it is nowhere explained before it happens.

**Solo** it is the same: a true gamble.

**Rules.** This is not a prank in the sense of the three rules: no one is singled out. But a host may choose, under *World rules*, that the fruit asks: `rules.fruit_free = true` by default; off, only the host may bite.

## Balance
Seventeen ranks give up to sixteen fruits. All of them eaten must keep the campaign within 30 to 75 h: the balance bot gets `fruit=1` (eats at once) beside the usual run without. If eating all falls under 30 h, lower the gifts, not the curses. That holds for every crew in each order of gifts that was played (eight for one and two people, 24 for four, 64 for eight; the shortest is 30.1 h), which is why the four gifts that shorten the way are small.

## Tests
Ripens on rank, holds one, replaced at the next. Bite by two players in the same tick: one wins, the other is told nothing was left. Gift and curse act and end. Kept across saving in the middle of a curse. No gift a third time. Old save gets a tree that overlaps no building, and one fruit on it if its first rank is behind it. Screenshots: tree by day and at night, the message, the fig leaves.
