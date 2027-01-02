# 25. The serpent

**Goal.** The last and hardest fight of the garden. The crooked serpent cannot be overcome by anybody who has not been through most of the keeps, and it is not killed: who overcomes it rides. "In that day the Lord with his sore and great and strong sword shall punish leviathan the piercing serpent, even leviathan that crooked serpent." (Isaiah 27:1)

**Status.** Agreed: it can be fought, only to be tamed; it is very hard, and impossible until most of the keeps are done; **nobody rides before that**. The numbers are a beginning.

## What it is today

From rank 6 anybody with a shepherd's crook climbs on a serpent that circles, without a blow. It throws them off after 150 s (`Data.WORM_TIRE`). Struck, it hardly answers, and in the end it dies.

## 1. Two kinds

**The serpents of the grass** stay what they are, the danger to whoever digs. They come for noise, are led away with a horn, and can be struck. At the end of their health they **shed their skin and flee**: the scales and the gall of today. They cannot be climbed any more, tamed neither.

**The crooked serpent** is one, three times as large, pale, with old scars. It lies under the largest of the deeps, and nothing wakes it but a ram's horn that is sounded there by someone with a seal of wrath in hand. It never comes to the base and never for a harvester. A great furrow round that place and bones in the grass tell of it from the first day.

## 2. Why nobody can do it early

No lock and no message that says no. It can be called at any time, and it will win. It has four guards, and **what each captain leaves breaks one of them**:

| Its guard | What it does to you | What breaks it | From |
|---|---|---|---|
| **Scales shut up together as with a close seal** (Job 41:15) | Blows do a twentieth | The iron bed: the wave through the ground lifts the scales for 8 s | Og |
| **It turns every way** | It rears back from each blow | The delicate step: a blow out of a roll lands before it can | Agag |
| **It goes under the earth** | It heals there, a tenth in 10 s, and comes up where it likes | The hunter's eye: whoever is marked is seen through the ground, and a blow where it swims drives it up | Nimrod |
| **Its breath kindleth coals** (Job 41:21) | The ground round it burns | The first furnace: fire of yours meets its own and puts it out | Tubal-cain |

- With **none to two** broken it heals faster than the best weapons of eight people hurt it. That is reckoned in a test, for every size of crew, not left to feeling.
- With **three** it can be done, and is the hardest thing in the game: the guard that is left has to be lived with.
- With **four**, and an angel, it is hard and fair.
- It is enough that somebody in the crew brings each of them. So friends have parts to play, and someone alone puts two into their weapon and carries the others in the second. Each weapon still holds one gift of a captain; for this fight the angel that goes along may bear a third.
- Whoever tries too early sees what stops them: the blow rings on the scales, the wound closes under the earth. The scroll says one line afterwards of what they lacked.

## 3. The fight

In the deep, a place of 120 m (`Data.DEEP_R`), open to all sides. 8 to 12 minutes with four guards broken and weapons of tier 5. Its health counts everybody within 100 m, 1 + 0.7 for each further one.

1. **It circles.** Rears and strikes down (roll, the head lies there for 1.5 s), sweeps with the body (jump, or stand at the head), swallows whoever stands still, if a friend can get them out.
2. **From 65 % it goes under.** The furrow runs at one of you, then at two. It comes up in a ring of teeth 8 m wide.
3. **From 30 % it burns.** Its breath draws lines of fire, it coils round part of the field and closes it, and what is inside has to break out through a gap.

Each move can be seen 0.7 s before at the least, and no blow fells somebody in full health but two in a row do. Whoever falls wakes at home as always; the rest fight on. If nobody is left within 100 m for 20 s it lies down again, whole. The seal is spent.

## 4. It bows, and is yours

It lays down its head and is still. **With a shepherd's crook** hold {use} for 3 s. Everybody who fought may lay a hand on it. It gets a name.

- From then on a ram's horn in your hand, on any grass, brings within 10 s a serpent of its brood for each who has a crook, **and the crooked serpent itself for whoever tamed it**, with room for eight.
- You ride as long as you like. It tramples enemies, goes neither on rock nor into keeps, harms nothing of the crew's.
- **The serpents of the grass keep away** from fields it has swum round, for an hour each. So the works win by it, too: the greatest danger to a fleet becomes its shepherd.
- Hurt to the end it dives, and comes again after 5 minutes. It is never lost.
- It sheds one skin, enough scales for three *living waters* at the rank of the crew, and is not fought twice in one garden.

## 5. What this moves

- **Riding goes from rank 6 to about rank 13.** The guide's step *ride* goes, and with it the lesson of climbing. In its place stands *Break the hold of a house*. The last steps are the captains, the crooked serpent, and to fill the measure of the garden.
- The shepherd's crook is found with the third captain, not researched at rank 6. Worlds where it is known keep it.
- **Worlds from before** where somebody has ridden: a serpent of the brood comes to them as to anybody who has tamed. They can still fight the crooked one.
- The young serpents of the games stay for anybody, so all have sat on one long before.
- *Swords into plowshares*: there are no captains there. The crooked serpent is fed, not fought: 600 serpent feed brought to the deep, a thing for the works, and it bows.
- The next garden has one of its own, larger by a tenth each time.
- **The old serpents** that come for the giants stay as they are, and do not come while the crooked one is ridden within 200 m.

## What changes underneath

- A part `serpent` with the fight, and a feature of the same name. Moves are chosen by the host, and whether they hit you is judged by your machine. Body, furrow and head move in Rust, as those of all serpents now.
- `Data.SERPENT` holds every number. Who has tamed one is kept by person like gear, with its name, and goes into the next garden.
- `_worm`: no more `mount` on `circle`, `leave` with a shed skin in place of death. `worm_slain` in the scroll gets new lines, the deed *Bruise Thy Head* is for this fight.
- `play.sh`, `opening.sh`, the pad's bot and `stage` that climb on a circling serpent learn the new way.

## Tests

With two guards broken or fewer, eight people with the best weapons who never miss do not win: reckoned for 1, 2, 4 and 8. With three it can be won, with four in 8 to 12 minutes. No serpent dies by any blow. Nobody rides without having tamed. Each move can be escaped by whoever starts 0.5 s late at 75 ms of line. A tame one never hurts the crew. Worlds from before keep their ride.

## 6. As built

Where this section differs from what stands above, this one holds.

It sleeps under one deep, `Serpent.bed(ter)`. Its body, once awake, lies as a ring of `ring` metres round the middle, so everybody fights **inside** it. From wherever its head is on that ring it strikes inward. It never leaves the place.

**Waking.** A ram's horn that sounds within `DEEP_R` of the bed, somebody beside it who holds {use} on it while the crew has a seal of wrath: request `serpent_wake [horn id]`. Costs one seal. Not while `calm()` or the flood. The horn goes. Without a seal the prompt says only `It wants a seal of wrath`.

**Guards.** `gifts`: bed, step, eye, furnace. Whoever has won a gift (`parts.arms.row(name).have`) brings it to this fight in **any** weapon, set or not: that alone keeps it possible for one person. `missing()` is how many of the four nobody within `near` has. Mending is `mend[missing()]` a second, always. With two missing nobody wins, ever.

| Guard | Broken by | While nobody has the gift |
|---|---|---|
| scales | a heavy blow of someone with `bed`: open `open` seconds, for everybody | blows do `rung`, except on the head while it lies (`lies` of the act) |
| it turns | a blow out of a dash of someone with `step`: pinned for `pinned` seconds, for everybody | only one blow of each person in `shy` seconds counts |
| the earth | a blow on its back where it swims, by someone with `eye`: act `caught` | nothing drives it up, and each dive gives `heal` back |
| its breath | a blow of someone with `furnace` within `douse` of a line of coals puts it out | each line feeds it `fed` a second |

With the gift in the crew the guard still stands until the deed is done: scales are shut until the heavy blow, it shies until the dash. Damage: `Arms.hit(weapon, tier, blow)`, times `parts.scapegoat.might(p)`, `parts.farm.might(p)` and `parts.callings.gift(p, "might")`, twice for a blow out of a dash with `step`, times `body` unless on the head. No other imbuement counts.

**Course.** Above `under`: circle, strike, sweep, never the same three times. Below: also a dive every `dive` seconds, `legs` legs of `swim`, then `burst`; below half of its health the furrow changes whom it is after with each leg. Below `burns`: also `breathe`, which leaves two or three lines of coals, and `coil`. Its health is `hp * (1 + crew * (n - 1))` for the most people that were there, growing with them and keeping its share. Nobody within `near` alive for `empty` seconds: it lies down, whole. At 0 health: `lay`, and `spoil` goes to the stores.

**Taming.** Within `reach` of its head with a crook (`s.has_gear(p, "hooks")`) hold {use} for `tame`: request `serpent_tame`. Then everybody who was within `near` during the fight and is still here has tamed: `parts.brood.tamed(names)`, `tamed = true`, `happen("serpent_tamed", name)`, `ach("worm_kill")` for each, `act = ""`. Not fought twice in one garden. A save or a change of host during a fight gives the seal back; one that lies bowed stays so.

### Between host and clients

`emit("serpent", [act, gone, to.x, to.y, ring, since, whom])` for every act that begins. `gone`: metres its head has gone along the ring, so its base is `mid + Vector2.from_angle(gone / D.ring) * D.ring`, frozen but for `circle`, during which it grows by `pace`. `to`: where on the ground the act goes. It is fixed at the beginning; the client shows it from `aim` on. For `swim` one message each leg, `to` where that leg ends and `ring` unused. For `coil` `to` is the middle it closes round and `ring` the metres it closes to.

`state()` (only while it is awake): `{a = [the same seven], hp = share, open = bool, pinned = bool, missing = [names of gifts], coals = [[x, z, x2, z2, id, seconds left], ...]}`. `hello()` the same.

Static and pure in `Serpent`, asked by both sides, all in ground coordinates:
- `head(mid, act, gone, to, ring, since) -> Vector2`: roughly where its head is.
- `meets(mid, act, gone, to, ring, since_a, since_b, at: Vector2, air: float) -> bool`: does it hurt somebody standing there between those two moments. `air`: metres over the ground.
- `lies(act, since) -> bool`.

**Blows on people**: each machine asks `meets` for its own player every frame, `Net.send("took", [dmg, from, true, how])` through the same way as raiders' blows (`World._blow`/`guess`, see how `blows` are handled in `world.gd`). A dash makes safe for as long as it does with raiders; guard and parry do nothing. Where `s.trust` is off the host asks it.

**Blows on it**: `EntView.cut` asks the feature `w.feature("serpent").cut(o, yaw, weapon, blow) -> String`, "" or the part, and sends `"serpent_hit" [weapon, blow, part, dashed]` itself. The host believes the part, and that `p` is within `near`. Where `trust` is off the host judges by `head` and the ring.

`serpent_hit`, `serpent_wake`, `serpent_tame` are answered by the part `serpent`.
