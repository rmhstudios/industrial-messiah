# The major update: strife, arms and the crooked serpent

One plan over the seven designs `specs/2026-12-30-21` to `27`. Agreed on 30 December, with tiers and entrances added. It says what is done, what has changed since they were written, what comes in which order, and when a part is finished. Where it differs from a design or from `2026-12-30-21-strife-and-armoury.md`, this one holds. "What the tasks agree on" in that older plan still holds, but for what is named in section 3.

**In one sentence:** the garden is full of ground worth having that somebody else holds, and what you take there makes your works better, as your works make you strong enough to take it.

## 1. Where we stand, 30 December

| | State |
|---|---|
| **Enemies come for what you do** (`wrath`): parties, chains, raids without a clock, on the map and in the market | **Done and in `main`.** Goes to players with the next release, whichever that is |
| Models: four weapons with five tiers each | Done, in `main`, used by nothing yet |
| Models: camps, banners, five spoils | Done, in `main`, used by nothing yet |
| Model: Og's keep, whole, with its map in letters | Done, in `main`. **Waits to be liked**, the other three follow its style |
| Weapon animations | Begun, never looked at: `wip/weapon-animations.patch`. Clashes with the new movement in `figures.rs`, in 11 places |
| Designs: strife, armoury, joining the garden, works, serpent | Agreed |
| Boss designs, angel designs | Promised, to be seen before their fights are built |
| Held ground, spoils, tiers, imbuements, writings, supplied defence, keeps as places, captains, angels, the crooked serpent, duels | Not begun |

## 2. What is in it, and what is not

**In 0.6.0:** held ground, spoils, four weapons with five tiers, eight imbuements that are made and four that are won, eight writings, supplied defence, four keeps with captains and angels, the crooked serpent and riding as its prize, the duel between friends, **tiers for whatever has a better one of itself, and the trowel that raises them** (`26`), **entrance scenes for each keep and captain** (`27`).

**After it:** the other fourteen weapons (slings and bows first), the banner and the contest of houses, champions that bear imbuements. The armoury is built so that a weapon more is a model, a set of strokes and a row.

**One release.** All of it is collected on one branch and goes into `main` when the last part is finished, so nobody plays half of it. `main` is merged into it after every piece, never less often: eight pull requests a day land there. The price is a little more work at each merge. The one thing that could be given out earlier without harm is part 1, should players wait too long.

## 3. What has changed since the designs were written

| What | So |
|---|---|
| **Swift feet** ([rmhstudios/industrial-messiah#100](https://github.com/rmhstudios/industrial-messiah/pull/100), nearly done): dash with three breaths in place of the roll, slides, wallruns, no limit of speed | Everywhere a design says *roll*, it is the *dash*. A blow of a captain never comes alone: he strikes in rows that three breaths do not cover, so guard, jump and distance count as well. A garrison that has gone back to its post is whole again after 10 s, or one would strike and run for ever |
| Walls can be climbed by jumping off them, a keep's 6 m too | It is allowed, it is a skill. But the captain **sleeps** until both bars of the inner gate are off, and nothing wakes or hurts him before. Caskets and angels are under roofs and behind their keepers |
| All 32 actions of a body are taken now | Weapons bring no new action. What only a weapon can do goes into a byte beside weapon and tier, sent only while it lasts. Decided in piece 2.1 |
| Scarlet cords and swift feet carry people across the garden from the first hour | So riding as a late prize costs less than it did when it was decided |
| Merchants camp somewhere in the garden | Never within 60 m of a banner or a keep, and no garrison goes for whoever stands with them |
| Buildings are solid where their models are (`solid.rs`) | Walls of keeps and stakes of camps use it. Less to build in part 4 |
| `building` of the balance bot is down to 54 % for the fights | What the designs wanted to take from it is taken. **The shortest campaign of eight has 6 minutes left to the limit of 30 h**, see section 6 |
| The wiki belongs to every change, `tests/all.sh` before every merge, `Net.WIRE` for messages, `Data.VERSION` only for a release | Each piece ends with them. No piece raises the version |
| Names: the seraph lifts harvesters, the **cherub** giants. Serpent *basket* | In all new words |

Of the four weapons the sword is there at once, and three strongholds give the others: field 1 Abishai's spear, field 2 the rock breaker, field 3 Gideon's sword. The flaming sword stays what tier 5 of the sword is until the other weapons come.

## 4. The parts

Each ends in something that can be played, and is not begun before the one it needs is finished. **Look** means: pictures or a build go to the owner, and the work waits for the answer.

### Part 0. Firm ground
| | Piece | Finished when |
|---|---|---|
| 0.1 | Swift feet is in `main`, merged here | `tests/all.sh` green |
| 0.2 | The sums: all writings, gifts, costs of weapons **and tiers of buildings** go into `balance_sim.gd` as numbers, before anything is built | No crew under 30 h or over 75 h, with and without writings less than a tenth apart. Numbers in design 24 changed until it holds |
| 0.3 | **Look:** Og's keep | Liked, or changed |

### Part 1. Held ground
| | Piece | Finished when |
|---|---|---|
| 1.1 | Rules: squatters on the four outer veins, strongholds on the rocks of fields 1 to 3, the banner, no building on held ground, watchmen on a leash of 60 m, old worlds | Every way to put something down is refused there, `play.sh` goes through, worlds of 0.5.2 lose nothing |
| 1.2 | Spoils: five things, who leaves them, picked up by walking over them | They reach the stores, no machine takes them |
| 1.3 | On screen: camps, banners, red ghost, spoils in the grass, map, the guide's two steps | **Look:** pictures. Two real clients break a camp together |

*Then one can play:* a first fight that one chooses, and land that is won.

### Part 2. Arms
| | Piece | Finished when |
|---|---|---|
| 2.1 | Rules: four weapons, two carried, tiers, the shop, old blades turned into them, the byte in the message | Damage a second within a tenth, nobody weaker than before |
| 2.2 | Strokes: each class its own, two hands really on the shaft, seen from outside and through your own eyes, on top of the movement of swift feet | **Look:** a strip of every stroke, one weapon first and the rest after it is liked |
| 2.3 | What only each weapon can do, how it meets a halo, sounds, stops, traces | A staged fight for each |
| 2.4 | Imbuements: eight made from spoils, moved from weapon to weapon, their particles | **Look:** each on a blade, by day and night. Under 0.3 ms with 8 people and 40 enemies |
| 2.5 | The shop's window | Fits all seven sizes and the pad |

*Then one can play:* weapons that grow with the works.

### Part 3. Swords and works
| | Piece | Finished when |
|---|---|---|
| 3.1 | Writings: eight second recipes, three of them found in strongholds | Each has a case in which the old one is better |
| 3.2 | Supplied defence: glass, steel and manna by stream into eyes, bows, towers | Nothing is used in peace, nothing is weaker without |
| 3.3 | On screen: the choice in the machine's window, the mark on a defence | **Look** |

### Part 3b. Tiers and the trowel
| | Piece | Finished when |
|---|---|---|
| 3.4 | Rules: `Data.TIERS`, rows made from the first, `raise`, tablets, saves, covenants, two lessons. After 1.1, before 3.1 | Every building at every tier goes through all that asks for an id. Tier I is 0.5.2 to the number |
| 3.5 | Looks: bands and lamps for II, gold and blossoms for III, on every building that has them | **Look** |
| 3.6 | The trowel, the tier in the build menu, pips | Drawn over a hundred machines without a hitch, on the pad as well |
| 3.7 | Sums again with what was really built | `balance.sh all` |

### Part 4. The first keep
| | Piece | Finished when |
|---|---|---|
| 4.1 | The place: walls that hold bodies, blows and sight, roofs, darkness, far view, what falls down flat | One walks through it at 60 m/s and never through a wall. `frames.sh` as before |
| 4.2 | Who is in it: the way through doors, chambers that wake, keepers, two bars, caskets, filling again | A bot clears it to the inner gate, alone and with four |
| 4.3 | **Look:** the four captains and the four angels, as models and in words, before any fight is built | Liked |
| 4.4 | Og: his fight, the iron bed, the angel with the millstone | One person with the right weapons wins in 10 to 15 minutes in all, one with a rough sword does not |
| 4.6 | The entrance and Og's waking, and the player of scenes that the others use | **Look:** a strip of each. Skipped at any moment nothing is wrong |
| 4.5 | **Played by the owner** | It is fun. If it is not, it is changed here, before three more are built |

### Part 5. Three more keeps
Agag and the house of veils, Nimrod and the hunter's lodge, Tubal-cain and the first forge. For each: the model (**look**), its own danger, captain, gift, angel, and what it leaves for the works. One after the other, two pieces each, and its two scenes.

### Part 6. The garden joins in
| | Piece | Finished when |
|---|---|---|
| 6.1 | Watchmen and the lion go along, seraph and hare against parties, plagues, day of rest, flood, pilgrims, merchants, scroll, deeds, Discord, music | Never two troubles at once that want the same person |
| 6.2 | *Swords into plowshares* and the other covenants, the next garden | `balance.sh covenants` |
| 6.3 | The duel between friends, off until wanted | Costs seconds, never progress. Two real clients at 75 ms |

### Part 7. The crooked serpent
| | Piece | Finished when |
|---|---|---|
| 7.1 | **Look:** its model and its fight in words | Liked |
| 7.2 | Its fight, four guards, taming | Reckoned for 1, 2, 4 and 8: with two gifts it cannot be won, with three just, with four in 8 to 12 minutes |
| 7.3 | Riding as its prize, serpents of the grass flee and are not climbed any more, worlds from before keep their ride | In one piece with 7.2, never before |

### Part 8. Release
All orders of balance, frames over a huge base in a keep with 8 people, a bad line, old worlds from every version, the Mac's core, wiki and pictures, *What's new*, trailer. **Played by the owner from the first hour to the last.** Then, and only when told to, `Data.VERSION` 0.6.0.

## 5. How it is worked on

- **Several builders side by side**, as asked for on 30 December, four at most: the machine has four cores. Never two in one file. `scripts/data.gd` and `scripts/sim/sim.gd` are in nearly everything, so **one builder of rules at a time**, and beside it models, sums, screens.
- Waves: **1.** held ground (1.1, 1.2), the sums (0.2), captains and angels (4.3), three more keeps (5). **2.** tiers (3.4), screens of part 1 (1.3), looks of tiers (3.5), keep as a place (4.1). **3.** arms (2.1), strokes (2.2, needs swift feet), trowel (3.6), writings (3.1). **4.** specials and imbuements, garrisons of keeps, supplied defence. **5.** captains and scenes. **6.** the garden, the duel, the serpent. **7.** release.
- Every piece: read, build, test, look, wiki, my review, commit, `main` merged in. It is pushed at its end, so a pause costs nothing.
- After each part I say what can be played and what it took. Work goes on meanwhile, but for what is marked **Look** and hangs on it, and for the release.
- Hard ones, for which Fable is asked: the way through a keep (4.2), two hands on a shaft during a wallrun (2.2), the serpent's body in a fight (7.2).

## 6. What can go wrong

| Risk | Answer |
|---|---|
| **Writings and gifts make campaigns too short.** 6 minutes are left | Reckoned first (0.2). If it does not hold: writings cost talents to learn, before they are made weaker |
| Fights feel alike, or are won by dashing | One weapon (2.2) and one captain (4.5) are played before the rest is built |
| Fighting swallows the building game | At most 13 % of the time. Whoever provokes nobody is left alone, all products can be made without a fight |
| The branch drifts from `main` | Merged after every piece. Movement first (0.1) |
| Keeps cost too many frames | Measured in 4.1 with nobody in it, before anything else is built on it |
| Tiers make machines so good that nobody places a second one | More of the lower one is always cheaper in goods and power, tested for every row |
| It grows | New wishes go into "After it", unless something else goes out |

## 7. Ideas that wait for a yes

The owner asked for them on 30 December. None is built before it is said. Size: one piece is what one builder does at one go.

| | Idea | Why | Size | |
|---|---|---|---|---|
| a | **The ledger**: made and used a minute for each good, and what holds the line up | One sees a single machine's trouble today, never the whole. Tiers need it: where is raising worth it? | 1 | open |
| b | **Keys that can be changed** | They cannot today, all 26 letters are taken, and movement, weapons and trowel bring more | 1 to 2 | open |
| c | **Take one like it**: point at a machine, have the same in hand, with tier and recipe | Saves the menu a hundred times an hour | under 1 | open |
| d | **Take it back**: undo the last thing built or dismantled | | 1 | open |
| e | **Look here**: a friend's mark in the world, seen for some seconds | Keeps and captains with friends who do not talk | under 1 | open |
| f | **Keep the keep**: whose captain has fallen can fall flat, or stand and be yours, to build in | The best places in the garden vanish today when they are won | 1 to 2 | open |
| g | **Spoils of kings**: from each captain a thing for home, Og's bed to wake in, the veils, the antlers, the anvil | Shows friends what one has done | 1 | open |
