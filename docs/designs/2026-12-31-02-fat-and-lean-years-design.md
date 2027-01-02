# 2. Seven fat years, seven lean

**Goal.** A price that moves for another reason than what the crew sells, and that can be foretold. Now and then whoever wakes in bed is told a dream. It hints at two goods. First the houses have too much of them and pay little, then they starve for them and pay several times the value. Whoever read the dream has filled the granaries. (Genesis 41)

**Not the goal.** A tax on those who do not care: without a dream nothing happens, and only two goods are ever touched. No window of its own, no new art.

## Design

**Who dreams.** Somebody wakes: they rose in bed after a fall, or came into the world. So that nobody has to fall for it, a bed also offers *Sleep here* while a dream waits. Being called forth by a friend is not waking in bed, and neither is another machine taking over the world.

**The dream.** One riddle for each of the two goods, then the lean kine that eat them up. A riddle fits its good, but another one nearly as well (wheels with teeth, or a mouth full of them). The dreamer sees it before their eyes. Everybody else hears who dreamed, and the words stand in the market for the whole crew until it is over.

**What comes of it.** A while later seven fat years: both goods sell for a part of their value. It is said that they began, not for which goods. The market shows it, so the bet is over then. Then seven lean years, and these are named. Selling brings the price down as ever, and it recovers as ever, but starving houses buy less: the market takes only half as much before the price falls, and less the more people there are. With the usual depth crews of eight were through in 28.8 h, and 30 is the least. Then a long time nothing.

**Which goods.** Two that the crew has made enough of. No ore, sand, water, residue or raw manna.

**Merchants.** A sample lifts a price to 125 % of the value at most, and in the fat years to 125 % of what is paid then. So nobody stores up a high price for the famine, and a price that famine has lifted above that is no business of theirs.

**What stays as it is.** What parts cost to buy, contracts, and what giants sell abroad.

## Interface

- `Data.YEARS`, `Verses.DREAMS` (item -> riddles, only these goods can be dreamed of), `Verses.dream(goods, signs) -> String`
- Part and feature `years`, `class_name Years`. `phase`: `""`, `"told"`, `"fat"`, `"lean"`. `left`: seconds of it. `wait`: seconds until a dream may come. `goods`, `signs` (a riddle for each), `who`
- `state()`: `{}`, `{sleep = true}` while a dream waits, else `{phase, left, who, goods, signs}`
- To the dreamer: message `dream`, `[goods, signs]`
- `Sim.season(item)`: 1, or what the years make of it. `price = value * season * exp(-glut / depth)`, and `market_sell` alike. `World.season(item)` says the same. `slow_state().price` always holds the goods of fat and lean years
- `Years.slept(p)`: called by `bed` and `deck_bed`

## Edge cases
- The day of rest: the years stand still. The flood: they are over, and another garden begins without.
- The dreamer leaves: it comes all the same. A save, another host: it goes on where it was.
- Somebody falls while no dream waits: nothing, and no word of it.
- A strange save: unknown goods, phases or numbers mean that nothing is going on.
