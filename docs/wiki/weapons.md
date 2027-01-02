<!-- from: scripts/client/bench.gd scripts/sim/parts/arms.gd scripts/sim/sim.gd scripts/sim/core/fight.gd Data.WEAPONS Data.ARM_TIERS Data.IMBUE Data.ARMS -->
# Weapons

Five weapons, five tiers each, and imbuements set into them. You start with the sword. You carry two. A weapon is never lost.

<!-- data:weapons -->

| Weapon | Quick | Every, s | Slow | Reach, m | Hands |
|---|--:|--:|--:|--:|---|
| **Sword** | 18 | 0.34 | 42 | 3.2 | one |
| **Sword of Gideon** | 27 | 0.55 | 55 | 3.5 | two |
| **Spear of Abishai** | 26.5 | 0.55 | 46 | 4.4 | two |
| **Rock breaker** | 46 | 0.95 | 80 | 2.9 | two |
| **Rahab's Fang** | 12.5 | 0.26 | 28 | 2.2 | one |

<!-- /data -->

The numbers are those of tier 1. All do about the same damage a second with quick blows. What differs is reach, risk and how many you hit.

## What only each one does

**6** does it (controller: guard and press the right stick). The sword thrusts, only just after a parry. The spear is set against the ground until you press again, move off or strike. The others strike a blow of their own, no oftener than a heavy one.

| Weapon | |
|---|---|
| **Sword** | A blow within half a second of your parry is a thrust that no guard and no halo stops. At tier 5 it is the **Flaming sword**, with the coal from the altar in it |
| **Sword of Gideon** | Strikes everybody in the half circle before you. The third quick blow cannot be stopped |
| **Spear of Abishai** | Set it against the ground: an enemy who runs onto it is stopped and takes a quick blow |
| **Rock breaker** | The slow blow runs 6 m along the ground |
| **Rahab's Fang** | Each cut leaves a drop of venom. Five within 6 s stagger, and for 4 s everybody does a third more harm to that enemy |

## Against a halo

Each gets past it in its own way and in no other.

| Weapon | How |
|---|---|
| Sword | A slow blow, or the thrust after a parry |
| Sword of Gideon | A slow blow, or the third quick blow |
| Spear of Abishai | A thrust while you run |
| Rock breaker | A slow blow puts the halo out for 6 s, for everybody |
| Rahab's Fang | Strike from behind. A raised guard does not help them there either |

Champions, leaders and captains stagger from a parry only, venom and set spear included. See [Combat](combat.md).

## Getting a weapon

Make it at a carpenter's shop, each player for themselves, out of company stores.

![The workshop window: the five weapons on the left, the Sword of Gideon with its tier, what raising it costs, and the imbuements below](img/armoury.jpg)

In the shop's window, **Weapons** lists the five; **Gear** has everything else made there. Choose a weapon on the left, then:

| Button | |
|---|---|
| **Make**, **Raise** | Makes it, or raises it one tier |
| **First**, **Second** | Carries it in that place. **Second** again puts it down |
| An imbuement below | Shows what it does. **Make** it, or **Set** it into the weapon shown |
| A filled place under the weapon | Takes the imbuement out |

With a controller the shoulder buttons turn between **Weapons** and **Gear**.

| Weapon | First you need |
|---|---|
| Spear of Abishai | The stronghold of the first field broken once, by anybody of the crew. See [Held ground](held-ground.md) |
| Rock breaker | The stronghold of the second field |
| Sword of Gideon | The stronghold of the third field |
| Rahab's Fang | A serpent's tooth. Every grown serpent that is put to flight leaves one in the stores. It cannot be bought |

Under *Swords into plowshares* nobody holds anything, and you learn these at the ranks that open those fields.

A new weapon begins one tier under your best, never above tier 4, and costs what that tier costs below. The fang also costs one tooth, two if it begins at tier 3 or higher.

## Tiers

<!-- data:armtiers -->

| Tier |  | Harm | Costs | Rank | Research |
|--:|---|--:|---|--:|---|
| 1 | **Rough** | ×1 | 20 iron plate, 5 gearset |  |  |
| 2 | **Tempered** | ×1.25 | 15 iron plate, 4 gearset | 2 | [Tempered blade](research.md) |
| 3 | **Fireforged** | ×1.5 | 12 fireforged steel, 6 gearset | 4 | [Tempered blade](research.md) |
| 4 | **Graven** | ×1.75 | 12 circuit, 6 serpent scale | 7 | [Flaming sword](research.md) |
| 5 | **Anointed** | ×2 | 8 motor, 8 serpent scale, 3 seal of wrath | 10 | [Flaming sword](research.md) |

<!-- /data -->

The first row is what a new weapon costs. Raising the fang to tier 3 and to tier 5 costs a tooth each.

[Watchmen](defence.md) strike as hard as the best weapon anybody of the crew has. Worlds from before keep their blades: a tempered blade is a sword of tier 3, a flaming sword one of tier 5.

## Imbuements

Made once at a carpenter's shop out of what [fallen enemies leave](held-ground.md), and yours from then on. A weapon takes one at tier 3, a second at tier 5. At the shop you move them as often as you like. One imbuement sits in one weapon at a time.

<!-- data:imbues -->

| Imbuement | What it does | Made of |
|---|---|---|
| **Coal from the altar** | Burns on for 4 s, past any halo | 12 live ember, 10 broken blade, 1 seal of wrath |
| **Hoary frost** | Each blow slows by 8%, up to 40% | 12 shroud, 10 broken blade, 1 seal of wrath |
| **Lightning** | Every fourth blow leaps to two more enemies within 6 m | 12 black quill, 10 broken blade, 1 seal of wrath |
| **Living water** | Each enemy you defeat restores 8 health | 10 shroud, 10 live ember, 1 seal of wrath |
| **Bees and honey** | The third blow on the same enemy stops them striking for 2 s | 10 black quill, 10 shroud, 2 seal of wrath |
| **Almond blossom** | A parry heals you and friends within 5 m by 6 | 30 broken blade, 2 seal of wrath |
| **Serpent gall** | Enemies you strike deal a quarter less damage for 5 s | 20 serpent gall, 10 live ember, 1 seal of wrath |
| **The stars in their courses** | A heavy blow puts a halo out | 15 black quill, 15 live ember, 3 seal of wrath |
| **The iron bed** | A heavy blow sends a wave ahead | cannot be made |
| **The delicate step** | The first blow after a dash strikes twice and cannot be guarded | cannot be made |
| **The hunter's eye** | Each blow on the same enemy does more. You see them through walls. | cannot be made |
| **The first furnace** | Enemies you defeat burst into fire that spreads to the next | cannot be made |

<!-- /data -->

What is in a weapon is carved into it, and its light shines out of the grooves. The blade has a glow of the same colour. A swing leaves a veil of it and small wisps that float off. With two, the first is the pattern, the second is the groove along the edge and gives glow and veil their colour.

| Imbuement | Carved | Light |
|---|---|---|
| Coal from the altar | Cracks | orange |
| Hoary frost | A feather of ice | pale blue |
| Lightning | A forked vein | yellow |
| Living water | Three waves | teal |
| Bees and honey | A comb | amber |
| Almond blossom | Blossoms on a twig | pink |
| Serpent gall | Round bowls | violet |
| The stars in their courses | Stars of four points | pale gold |
| The iron bed | A riveted lattice | blue |
| The delicate step | Arrowheads | red |
| The hunter's eye | A row of eyes | gold |
| The first furnace | Tongues of fire | deep orange |

On an enemy: orange wisps while burning, pale blue ones about the legs while slowed, green for the fang's venom, violet while the gall weakens them, a broken gold ring overhead while their halo is out, an eye above an enemy you have marked.

The four that cannot be made come from the captains. A weapon holds one of them at most. Imbuements do nothing to serpents.

[All pages](README.md) · [Combat](combat.md) · [Held ground](held-ground.md) · [Research](research.md) · [Serpents](serpents.md)
