<!-- from: scripts/sim/parts/fruit.gd scripts/client/features/fruit.gd Data.FRUIT Data.FOLD -->
# Forbidden fruit

One tree near home bears a fruit at every new rank. Eating it gives the whole crew a gift for good and a curse for 20 minutes.

![The tree beside the cottage, with a red fruit on its lowest branch](img/fruit.jpg)

## The tree

- It stands on flat rock near the cottage, between 16 and 90 m away. A light over it can be seen from afar while a fruit hangs.
- Nothing can be built within 7 m of it.
- If there is no room for it, it looks for a place again every minute. Clear some flat rock near home. If you have a rank by then, it bears a fruit at once.

## Ripening

- One fruit ripens at each new [rank](manna-and-ranks.md), 16 in all.
- Only one hangs at a time. A fruit nobody has eaten is replaced at the next rank, so eat it before.
- Research steps after the last rank bear no fruit.

## Eating

1. Go to the tree on foot and look at the fruit. You read which gift it holds, but not which curse.
2. Hold **E** for 1.5 seconds. You have to be within 5 m.

The first bite takes the fruit, and everybody in the crew gets both the gift and the curse.

Anyone may eat, unless the host has switched off the world rule *Anyone may eat of the forbidden fruit*. Then only the host may. See [Multiplayer](multiplayer.md).

## Gifts

<!-- data:gifts -->

| Gift | For good |
|---|---|
| **Fruitfulness** | Machines 3 % faster |
| **Abundance** | Harvesters and spires dig 2 % faster |
| **Dominion** | Eyes, bows and watchmen strike 15 % harder |
| **Discernment** | The market takes 1 % more before prices fall |
| **Lightness** | Everybody walks and runs 6 % faster |
| **Increase** | Stores hold 20 % more |
| **Husbandry** | Fields grow back 15 % faster |
| **Understanding** | Research costs 2 % fewer talents |

<!-- /data -->

Gifts add up and never end. Each comes at most twice, and none comes a second time before all eight have come once. A gift can also take a place in the gopher ark, see [The flood](flood.md).

## Curses

A curse lasts 20 minutes of play and hits the whole crew. It is shown at the bottom of the screen with the time left.

- It waits while the [seventh day](seventh-day.md) is kept, and does nothing in that time.
- Several curses can run side by side, and their effects multiply.
- The same curse again starts its 20 minutes anew.

<details><summary>Spoiler: all curses and how they are picked</summary>

<!-- data:curses -->

|  | Curse | While it lasts |
|---|---|---|
| <img src="../../assets/icons/curse_thorns.png" width="32" alt=""> | **Thorns and thistles** | Machines a quarter slower |
| <img src="../../assets/icons/curse_sweat.png" width="32" alt=""> | **Sweat of thy face** | Nobody can run |
| <img src="../../assets/icons/curse_enmity.png" width="32" alt=""> | **Enmity** | Serpents hear twice as well |
| <img src="../../assets/icons/curse_nakedness.png" width="32" alt=""> | **Nakedness** | No halo works |
| <img src="../../assets/icons/curse_dust.png" width="32" alt=""> | **Dust** | Harvesters a third slower |
| <img src="../../assets/icons/curse_exile.png" width="32" alt=""> | **Exile** | Nobody can fly |
| <img src="../../assets/icons/curse_toil.png" width="32" alt=""> | **Toil** | Building costs half as much again |
| <img src="../../assets/icons/curse_shame.png" width="32" alt=""> | **Shame** | Robes turn to fig leaves |

<!-- /data -->

The curse is drawn at random when the fruit ripens. Waiting does not change it. Three pairs never come together, because the curse would undo the gift:

- Fruitfulness with Thorns and thistles
- Abundance with Dust
- Lightness with Sweat of thy face

When Exile begins, whoever is in the air has 20 seconds to come down. After that the wings fold and you are put on the ground. This goes for the wheel of eyes and the cherub.

Two reach further than the table says. Under *Sweat of thy face* you cannot dash or dive either. *Toil* also raises the price of tablets, chariots and what you build on the [Behemoth's deck](behemoth-village.md).

</details>

[All pages](README.md) · [Manna and ranks](manna-and-ranks.md) · [The seventh day](seventh-day.md) · [Research](research.md)
