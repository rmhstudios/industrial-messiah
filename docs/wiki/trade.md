<!-- from: scripts/sim/sim.gd scripts/sim/core/market.gd scripts/sim/core/contracts.gd scripts/client/hud.gd scripts/client/windows/market.gd scripts/client/windows/wares.gd scripts/client/search.gd scripts/sim/parts/caravan.gd scripts/sim/parts/wrath.gd scripts/client/features/caravan.gd scripts/sim/parts/years.gd scripts/client/features/years.gd Data.CARAVAN Data.YEARS Data.MARKET_RECOVERY Data.MARKET_BACK Data.ITEMS Data.BUYABLE Data.BUY_MARKUP Data.HOUSES Data.CREWS Data.HOARD_MOST Data.CONTRACT_EVERY_LEAST Data.CONTRACT_EVERY_MOST Data.CONTRACT_LEAST Data.CONTRACT_MADE Data.CONTRACT_OPEN Data.CONTRACT_PAY Data.CONTRACT_PLATES Data.CONTRACT_SHARE Data.CONTRACT_TIME -->
# Trade

Talents pay for research, charters, vehicles and gifts. You get them for what you sell, and a price falls when you sell a lot of one thing. Several kinds of goods earn more than one. Talents also come from [contracts](#contracts), [fallen raiders](raids.md#winning) and the steps of the [guide](getting-started.md#the-guide).

## The mast

Raise one trade mast and press P anywhere, or E at the mast: buying and selling work from any distance, and nothing has to be carried. Without a mast the market does not open, so you also have no way to contracts, gifts and charters. A mast on the back of the [Behemoth](behemoth-village.md) will do. Merchants and the Tower of Babel need none.

| Page | |
|---|---|
| Sell | 1, 50, 500 or all of what lies in your stores |
| Fleet | What harvesters, wheels of eyes and giants cost. You buy them at the Ark and the landing flower |
| Contracts | [Contracts](#contracts), [your gifts](#gifts), [negotiations](negotiations.md), and [how the houses think of you](houses-and-raids.md) |
| Charters | [Fields](manna-and-ranks.md#fields) |
| Buy parts | 10, 50 or 200 at a time, see [Buying](#buying) |

## Prices

![The market: each good with its stock, its price, a bar for how much of the full price is left and, under a fallen one, how long until it is back. Each sell button says what it would bring](img/market.jpg)

Every good has a price and a depth, listed under [Items](items-and-recipes.md#items). The bar in the market shows how much of the full price is left. Above the full price it grows longer.

- **Falling.** Once you have sold as many as the depth, the price is down to 37%. After twice as many it is at 14%. It falls with every single piece, so selling in small lots brings no more than selling all at once.
- **Recovering.** The market forgets 63% of what you have sold every 9 minutes, all the time. Each good has its own price: selling plates does not hurt glass. Under the bar of a fallen price you see how long until it is back, if you sell no more of it.
- **Selling all the time.** A line that sells a ninth of the depth every minute settles at 37% of the price, and that is the most one good can earn. A line that sells more earns less. At half that rate you keep 61% of the price and still earn 82% of the most.

For one person that most is reached at 156 refined manna a minute, 122 pots of manna, 78 manna essence or 29 living water. Beyond it, make something else.

**What makes the market deeper:** a [world that has grown](multiplayer.md#a-world-grows-with-its-crew) has twice the depth. Each verse of the [Psalm of Plenty](research.md#psalms) adds 5%, the gift of [Discernment](forbidden-fruit.md) 1%, every [step after the last rank](manna-and-ranks.md#after-the-last-rank) 3%.

Under each button stands what you would earn with it. With fewer in the stores than the button says, it is what those would bring, and under *All* it is what goes beyond what is kept. A button with nothing to sell is greyed out.

*Search* above the list, or /, narrows *Sell* and *Buy parts* to the goods whose names fit. *Sell* still shows only what you have or have sold.

## What is not for sale

*All* sells a good down to the number in the field *Keep* beside it. Type how many shall stay, up to 999,999. The number is the same for the whole crew and is saved with the world.

- What your [goals](research.md#goals) take is kept as well. A flag beside the field shows how many that is.
- The buttons 1, 50 and 500 sell what they say, also from what is kept.
- It holds for *All* alone. Wellhouses, building, contracts and the Tower of Babel take what they need. What a [wellhouse](factory.md#stores) leaves is set there.

## Buying

The market sells iron plates, copper wire, gearsets and glass for four times their full price. That price never moves. What you buy has to fit into your stores.

## Merchants

![The camp of the merchants: a striped awning with two of them behind a table, an ass on each side](img/merchants.jpg)

From rank 2 on merchants are camped somewhere in the garden, on rock 220 to 600 m from home. Bring them a sample and the price of that thing rises at once, for the whole crew.

1. Take at least 20 of one thing into your pack. Pick something whose price has fallen far.
2. Find the camp on the map (M), a green dot.
3. Press **E** in front of them. The line shows the price before and after. If you carry several things, they take the one that gains the most.

- Alone, the price rises to about 2.5 times what it is, but never above 125% of the full price. The more people are in the world, the less one sample does: once the [world has grown](multiplayer.md#a-world-grows-with-its-crew) it adds 28% with two of you and 15% with four.
- Above the full price it sinks back by itself, as fast as a low price recovers.
- They then move on, at least 250 m away, and do not take the same thing twice in a row.
- Nothing can be built within 7 m of the camp.

## Seven fat years, seven lean

![The market in lean years: the dream on top, glass and gearsets marked famine at three times their price](img/famine.jpg)

From rank 3 on you are now and then told a dream when you wake in bed. It hints at two goods that will be worth little for a while and then a great deal.

1. **Dream.** While a dream waits, every bed says *Sleep here*: press **E**. You also dream when you wake after you die or come into the world. Being called forth by a friend is not waking in bed.
2. **Read it.** Each of the two goods has a riddle. The words stand in the market for the whole crew until it is all over.
3. **Fill your stores.** 5 minutes after the dream the seven fat years begin. For 14 minutes both goods sell for 40% of their usual price, and the market marks them *plenty*. Make them, but do not sell: a number under *Keep* stops *All* from it.
4. **Sell in the famine.** Then come the seven lean years, another 14 minutes in which both sell for three times their usual price, marked *famine*.

- In the lean years the price falls sooner while you sell: alone the market takes half as much of these two as usual, with four of you a third, with eight about a quarter.
- A dream is only about goods you have made at least 60 of. It is never about ore, sand, water, manna residue, raw manna, fittings, cunning work or the spoils of captains and serpents.
- The next dream waits 90 to 130 minutes after the lean years. The first comes 15 to 30 minutes after rank 3.
- Without a dreamer nothing happens, and nothing is lost.
- The [day of rest](seventh-day.md) stops the clock. The [flood](flood.md) ends the years.
- [Merchants](#merchants) raise the price of a good in plenty to half its full price at most, and in a famine only once it has sunk below 125%.
- [Contracts](#contracts) and the price of parts you buy stay as they are.

## Tower of Babel

![The Tower of Babel](img/tower.jpg)

It sells by itself whatever streams bring it, up to 600 items a minute with full power, at the same falling price as the market. It takes every kind of good: put a discerning eye before it if something should stay. More towers sell faster, but the price is one for all of them.

Goods for a friend in another garden go by [ship](ships.md).

A friend who lies in a stream can be sold here as well, see [Pranks and rescue](pranks-and-rescue.md).

## Contracts

![The market, page Contracts: two contracts above, the accepted one with *Unpin* and *Deliver*. Below, for each of the four houses, a bar that shows how it thinks of you, its rival, what changed that last and the price of a gift](img/contracts.jpg)

From rank 2 on a house sends an offer every 5 to 9 minutes, up to three at a time. You find them in the market under *Contracts*.

1. **Accept** within 10 minutes. An offer that you let pass costs nothing.
2. **Deliver** within 20 minutes, from anywhere. It takes what lies in your stores, as often as you like, until the order is full. Then the house pays.

An accepted contract shows below your [goals](research.md#goals), on everybody's screen: what lies in your stores of what is still wanted, and the time left. It turns green when all of it is there. 5 minutes before the end the time turns red and you are told. *Unpin* takes a contract off your own screen until you *Pin* it again or leave the world. With a large interface on a small screen it shows only while the guide is off.

- A contract pays 1.6 times the full price of the goods, 15% more from a friend and 30% more from an ally. It does not lower the market price. For a flooded good that is much more than the market gives.
- Each house asks for goods from [its own list](houses-and-raids.md#the-four-houses) of which you have made more than 30. If there are none, it asks for plates or gearsets.
- It wants 20 pieces and 6% of all you ever made of that, but never more than half the depth in the [list of items](items-and-recipes.md#items).
- Filled, it raises you by 10 with the house and lowers you by 8 with its rival. Accepted and not filled, it lowers you by 8. All you delivered comes back, even into full stores.

## Gifts

*Send gift* under *Contracts* raises you by 15 with one house and lowers you by 8 with its rival. The first costs 200 talents at the start and 2.1 times as much with every rank up to rank 12:

| Rank | 0 | 3 | 6 | 9 | 12 and later |
|---|--:|--:|--:|--:|--:|
| Talents | 200 | 1,850 | 17,150 | 158,860 | 1,471,170 |

A world that has grown pays twice that. Each further gift to the same house costs twice the last, and the price falls back by one step in every hour of play. The button shows what the next one costs. A gift also calms a house that has been stirred up, so that its next party or raid is further off. A house [at war](negotiations.md#declaring-war) with you takes none.

What a house does at each level: [Houses and raids](houses-and-raids.md#how-they-think-of-you).

[All pages](README.md) · [Items and recipes](items-and-recipes.md) · [Manna and ranks](manna-and-ranks.md) · [Houses and raids](houses-and-raids.md)
