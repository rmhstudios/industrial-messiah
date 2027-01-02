# Seedtime and harvest: four seasons

"While the earth remaineth, seedtime and harvest, and cold and heat, and summer and winter, and day and night shall not cease." (Genesis 8:22)

The garden looks and works the same in hour 2 and hour 30. Four seasons change the view, give full stores a purpose and ask for another plan every few evenings.

## The year
- A season lasts 3 garden days (72 minutes), a year 12. A world begins in spring. The season follows from the day alone (`Sim.days / 3 % 4`), so nothing of it is saved and worlds from before join in.
- It turns at midnight, so people wake in another garden. The look glides over in 60 seconds.
- Everybody is told when it turns, and a day before winter that it comes.
- The day of rest changes nothing about it. In the flood there is no ice.

## What each does
| Season | Rule |
|---|---|
| Spring | Fields, vineyards and beehives grow half as fast again. Rivers carry whoever is in them 1.6 times as fast |
| Summer | Sunflowers give a quarter more |
| Autumn | Every harvest of a field or a vineyard is doubled |
| Winter | Fields, vineyards and beehives rest. Still water bears. Burning bushes burn half as much fuel again |

Flocks go on in winter, but they live on wheat from the stores. A machine that rests says why ("rests in winter"). Pillars of fire are not touched.

The covenant *Long summer* keeps its long days and has no storms, and it is always summer there.

## Ice
Water lies in many separate ponds and stretches of river. For each connected body the mean of its flow decides whether it is still, and all of it freezes or none, so there are no edges in the middle of a lake. About half of the area freezes.
Ice is ground: `NativeTerrain.height`, `normal` and `face` answer with the top of it, so people, beasts, raiders, serpents and wheels all walk on it by the same rule, on host and client alike. Nobody builds on it. What stands in water, and everything made from the land itself (meshes, plants, buildings already there), keeps the height of the bed.
Whoever is under water when it freezes stands on it. When it thaws they are in the water.

## Looks
A global shader value `season`, a weight for each of spring, summer, autumn and winter. All zero is the garden as it always was, and summer is close to that.
- Spring: fresh light green, more blossom on trees, petals in the air, clear light.
- Summer: deep green, warm light, a hint of dry gold on the tips of the grass.
- Autumn: crowns in gold, amber and wine red, each tree its own, tawny grass, many falling leaves, low golden haze.
- Winter: snow on the ground, on rock ledges and on the upper side of crowns, pale short grass, white flakes in the air, cool light with a rose in it. Ice on still water, pale blue with white cracks and drifted snow.
Eden stays painted and friendly: winter is a feast for the eye, never grey.

## Steps
1. The looks, seen only in staged pictures (`--shot seasons`).
2. Ice, which nothing calls yet.
3. The year itself, with its rules, the covenant, the wiki and the news. This one opens it to players.
