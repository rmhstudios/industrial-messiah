# 17. To Dress It or Subdue It

**Goal.** The land already withers in the picture. Now it matters, and either way of living with it can win. (Genesis 1:28, 2:15)

**Approaches.** Pollution as punishment (every other factory game), a single choice at the start (forgotten), **two ways, each with gifts and pains, place by place** (chosen).

## Land
What `NativeGarden.tend` reckons for the picture moves into the rules: a native `NativeLand`, 256 by 256 cells of 8 m, 0 withered to 1 alive, run on the host every 2 s and sent to clients as changes. The picture then uses the host's map, so everybody sees the same. Old worlds get theirs by letting it settle once while opening.

Sources of withering stay those of today: smoking machines, digging, spent manna. **New**: `grove`, an olive grove: 2 by 2 tiles, no power, 10 plates and 40 water, tech "groves" at rank 4 (16000 talents, 200 water, 200 plates). It heals the land within 26 m by up to 0.6 against the smoke. Healing is slow: 10 minutes from dead to alive.

## What it does
By the land's life at a machine's middle, smooth between the limits:

| | Living, over 0.65 | Withered, under 0.25 |
|---|---|---|
| Crafting machines | 6 % of crafts give one more, for nothing (bees) | 12 % faster |
| Streams | | Thorns: see below |
| Dew lilies, wind flowers | 20 % more | 20 % less |
| Fields | Grow back 25 % faster | |
| People | Water lasts, slow healing | Thirst as in full sun |
| Beasts, pilgrims | Come | Stay away |

**Thorns.** On withered land a thorn grows over a stream tile about once in 4 minutes for every 100 stream tiles there, at most 6 % of them at once. Under it the stream runs at half speed. One blow with anything clears it, a jawbone clears three, and the balm of Gilead clears those in its reach. A grove prevents them.

The machine window shows a leaf or a thorn with its number. The map has a layer "Land".

## Balance
Three runs of the balance bot: as now, `land=dress` (a grove for every 12 machines), `land=subdue` (none, 4 % lost to thorns). All between 30 and 75 h, and dress and subdue within 12 % of each other. Change the numbers above until it holds, in `Data.LAND`.

## Tests
Same input, same map on host and client. Bonus and speed measured on a smelter in each land. Thorns: rate, limit, half speed, cleared, saved. Grove heals, taken down it withers again. Old save opens with settled land. Tick on the largest base in `tests/frames.sh` no slower than 0.3 ms more. Screenshots: the same base, dressed and subdued.
