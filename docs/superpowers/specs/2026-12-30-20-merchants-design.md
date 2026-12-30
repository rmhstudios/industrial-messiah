# 20. A company of merchants

**Goal.** A flooded market gives you something to do instead of a timer to sit out. Merchants are camped somewhere in the garden. Bring them a sample of one thing you make, and word of it raises its price, wherever it had fallen to. (Genesis 37:25, Proverbs 25:25)

**Not the goal.** Living off one product. Low prices are there to prevent that, so the merchants never take the same thing twice in a row, and waiting works as it always did. Nobody has to go.

**Approaches.** Something done at home, such as a feast or a crier (no reason to leave the factory, and a button that resets a price is what the market is there to prevent). A shortage that comes by itself (that is waiting again). **A place to go to** (chosen by the maintainer: it sends somebody out just when the factory runs by itself, and wheels, serpents and chariots get another use).

## Design

**The camp.** From rank 2 on there is always exactly one, on flat solid ground away from home, so serpents do not reach whoever stands in it. It is on the map and the radar by name, and marked in the picture from near by. Nothing can be built on it.

**The sample.** 20 of one item out of the pack. On foot, within reach, use: "Give 20 refined manna  ◎ 4.10 → 10.08". The pack may hold several things that would do. Then it is the one whose price has the most to gain, and the prompt names it before you press. Without enough of anything the prompt says what they want, and of the thing they had last it says that they still have it.

**What it does.** That item's price goes up as if so many fewer had been sold, never above 125 % of its value. If it sells for more already it stays there. Alone a price of 37 % becomes 91 %, and one of 50 % becomes 123 %. The more of you there are the less one sample does, because more of you can go: `lift` is divided by how many are here to the power of `crowd`. The prompt says what the price is and what it will be, since nobody could guess that. From then on it is a price like any other: it goes back to 100 % with `MARKET_RECOVERY`, and selling brings it down sooner.

**Why not always 125 %.** It was tried in `tests/balance_sim.gd`. With a trip every ten minutes that makes no difference to one or two players, but crews of four and eight were through in 25.5 h, and 30 is the least. They have hands to spare, and talents are what they wait for.

| `lift` of the solo depth, a trip every 10 min | 1.25 whole | 0.5 | 0.4 | 0.3 |
|---|---|---|---|---|
| Shortest campaign of eight, dressed, with fruit (1816 min without merchants) | 1551 | 1777 | 1791 | 1807 |

With the pace of 0.5.2 the root of the crew was not enough: that campaign took 1795 min, and with a power of 0.75 it takes 1806. Since raids come from wrath eight who rest needed 1791 with that, and it is 0.85. One player feels nothing of it.

**They move on.** At once to another place, well away from the last. Nobody waits for them. What you see of the old camp stays until you are out of sight of it, so nothing vanishes before your eyes.

**What everybody hears.** Who brought what. The first time they come, what they are for. The chronicle has a row for it.

## Numbers
In `Data.CARAVAN`: level 2, sample 20, high 1.25, lift 0.9, crowd 0.85, reach 7.0, near 220.0, far 600.0, apart 250.0, room 7.0, flat 1.6.

## Who decides
The host: where they are, whether the sample counts, the price. The client shows at once that the 20 are out of the pack and the camp has had its sample. Two who give in the same moment: the first counts, and the other keeps theirs, because the host moves the camp before it hears the second.

## Edge cases
- `Sim.glut` holds what was sold lately. Below zero it means a price above the value. Everything that reads it has to bear that, above all the recovery, which used to drop whatever was under a half.
- Buying costs 4 times the value, so nobody can buy parts and sell them at 125 %.
- No place is found: no camp, and it is tried again. The world ends with the flood: they are gone, and come again in the next garden.
- Somebody builds a home next to them: they stay until the next sample.
- An old save without them: they come with the next second.

## Tests
Price lifted, but never above 125 %, less with more people, from there down again by time and by selling, never lowered by a sample. Refused: too few, too far, dead, the same twice, nonsense from a client. The camp: solid ground, distances, the same after a save, away from the old one. The client: prompt in each state, the pack at once, the gauge in the market above full. The campaign stays within 30 to 75 h with somebody who goes every ten minutes.

**Not here.** Trading other things with them, escorting them, robbing them.
