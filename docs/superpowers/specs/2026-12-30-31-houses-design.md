# Houses: relationships and a fight of their own

**Goal.** House attacks become a real threat, each house fights in its own way, and how you treat a house decides what it does to you.

**Status.** Alex agreed to the direction on 30 December 2026. Sections marked *Agreed* are Alex's decisions. Every number, and everything marked *Proposed*, is a starting point that the builder may change to make the tests hold.

It replaces section 1 of `2026-12-30-21-strife-design.md` (wrath) where the two differ, and the line in the armoury design that raiders need no more health.

## 1. What is wrong today (from the code on `main`, not from timed fights)

| Problem | Where |
|---|---|
| A slow blow staggers everybody in front for 0.9 s, every time, champions too. The next may follow after 0.62 s | `Sim._player_attack` |
| Raiders walk up and swing. They never guard, sidestep or circle | `native/src/foes.rs` |
| A raider at rank 3 falls to 5 quick blows of the first sword (about 1.2 s), and at rank 12 to 4 of the flaming sword. He needs 8 hits on you at rank 3 and strikes every 2 s or so | `Data.ENEMIES`, `Data.GEAR` |
| All four houses do the same two things: a party on a harvester, a raid on the base | `wrath.gd` |
| Standing (`rep`) and wrath (`full_of`) are two numbers for one feeling | `sim.gd`, `wrath.gd` |
| Beating a house never weakens it | `21`, `23` |
| `tests/raid.sh` demands that a bot which only runs up and swings wins at ranks 3, 5 and 8 | `client_bot.gd` |

## 2. One relationship for each house

*Agreed:* one scale from sworn enemy to ally in place of standing and wrath. Digging in their fields, attacking their camps and strongholds, failing their contracts and helping their rival lower it. Gifts, filled contracts and leaving their land alone raise it. Repeated gifts cost more. No more than two allies at once.

*Proposed:* -100 to 100, starting at 0.

| Level | From | What the house does |
|---|---|---|
| Ally | 60 | Sends fighters when another house raids you. No parties, no raids |
| Friend | 20 | No parties, no raids. Contracts pay more |
| Neutral | -20 | Defends its own fields and camps: parties, but no raids on the base |
| Hostile | -60 | Parties and raids |
| Sworn enemy | -100 | Raids more often and in larger groups |

| What you do | Change (proposed) |
|---|---|
| Dig a load by hand | -3 |
| Set a giant digging | -5 |
| Loads of the autopilot, all together | at most -1 in 10 minutes |
| Buy a charter | -8 |
| Hook on a lost harvester | -4 |
| Break a camp or stronghold | -12 |
| Fail a contract | -8 |
| Fill a contract | +10, and -5 with the rival |
| Send a gift | +15, and -5 with the rival. Each further gift to that house costs twice the last; the price falls back a step in every hour of play |
| Leave their land alone for 20 minutes | +2, only up to 0 |

- **Rivals** (they exist already): Hiddekel and Pison, Gihon and Euphrates. While one is a friend or an ally, the other cannot rise above neutral. That is what keeps it at two.
- **Still no clock.** Whoever builds, plans and trades at home is left alone. Every drop also adds to a hidden provocation of that house. A hostile house raids when that is full, a sworn enemy at about 60 % of it. At least 30 minutes lie between raids, 20 with a sworn enemy.
- **The first raid**, 4 minutes after rank 3, stays as a lesson. It comes from the house that likes you least. The large raid at rank 15 stays, too.
- **On screen:** the market shows one bar with its level for each house, its rival, and what the last change was. The price of the next gift stands on its button. The map keeps the colours. A toast names the cause when a level changes, not at every point.
- **Allies in a raid:** 2 to 4 fighters in the colour of their house arrive 20 s into the fight and leave after it. They count toward the 40 that may be awake.

## 3. Four ways to attack

*Agreed:* the four styles and how each is beaten. *Proposed:* the details.

| House | The raid | How it is beaten |
|---|---|---|
| **Hiddekel, the siege** | One side, announced by the horn. A wall of shields walks slowly in front, champions and raiders behind it, and goes for bulwarks and eyes first | Slow blows and parries break the wall, or come at it from behind |
| **Gihon, the ambush** | At night and without a horn. Duelists hunt people, not the base. Lamps near them burn low shortly before, and the hare still hears them. They leave at dawn | Guard and parry, stay near friends and light |
| **Pison, the toll** | A messenger names a price first. Anybody in the crew may pay within 60 s and they go. If not, archers shoot from 18 to 22 m behind shields on wheels | Pay, or close in quickly. Walls stop darts |
| **Euphrates, the sabotage** | Three or four small groups from different sides, aimed at machines. They avoid people | Split up, eyes on every side |

- Nobody at home: Gihon strikes the nearest building, weakly. Pison takes silence as a no.
- The toll grows with rank and never costs less than a gift. Paying changes no relationship.
- Parties carry the same handwriting in small: Hiddekel blocks the way home, Gihon lies in wait, Pison shoots at the driver who gets out, Euphrates chains fastest. Chains stay as they are.
- **From rank 5 a leader comes with every raid**: a tougher fighter in the style of the house, seen by his banner. If he falls, the others lose heart: they no longer guard.

## 4. Fighters that fight back

*Agreed:* all of this. The seconds are proposed.

1. **No freezing.** After a stagger from a slow blow an enemy resists the next for 4 s. Damage still counts. Champions, leaders and captains are staggered by a parry alone. Weapons and imbuements that stagger or lift follow the same rule.
2. **They guard and step aside.** Raiders hold up a guard against rows of quick blows and are open after it. When you draw back for a slow blow some step out of reach. It must be seen before it happens and never be a throw of dice without a sign.
3. **They surround you.** They circle to your back and strike from several sides, two or three at a time, not all at once.
4. **Health and damage grow more at high ranks**, tuned last, after 1 to 3 have been played.

The new states run in Rust beside `WALK`, `WIND` and `STAGGER`, and the client shows them with actions a body has already (all 32 are taken).

**How hard:** with an up-to-date sword one person who only swings can lose, and one who guards and parries well usually wins. The very first raid stays winnable by a beginner.

## 5. After a captain falls

*Agreed:* a long truce. *Proposed:* 3 hours of play. The relationship with his house is set to 0 and does not go below neutral in that time, so it sends no raids, and its fields send no parties either. Calling the captain back at the altar does not end or renew the truce. Broken strongholds make the raids of that house smaller by a fifth each, for as long as you hold them.

## 6. What must stay true

- Campaigns between 30 and 75 h. The major plan has only about 6 minutes left above 30 h, and better contract pay, fewer raids and truces all shorten a campaign. **Run `tests/balance.sh` on the numbers before building.** Levers: price of gifts, contract pay, salvage.
- Nobody must stand guard: `tests/defence.sh` holds for each of the four styles with nobody at home. The four will differ, so each gets its own row.
- No parties or raids on the seventh day, in thick darkness, in the flood or under *Swords into plowshares*.
- 40 enemies awake at most, allies and shields included.
- Names and words from scripture or plain words, wiki pages `houses-and-raids`, `combat`, `defence` in the same change, `Net.WIRE` raised if messages change.

## 7. Old worlds

`rep` becomes the relationship, less a share of the wrath that is there. Nobody wakes up as a sworn enemy: at worst at the top of hostile. Provocation begins at 0.

## 8. Order and tests

1. **Fighters that fight back** (4.1 to 4.3). It helps every camp, keep and captain of the plan, so it comes before their fights are tuned.
2. **Relationship** in place of standing and wrath, with the market.
3. **The four raids and the leader**, one house first, played by Alex before the other three.
4. Allies, truce, numbers at high ranks.

- `raid.sh` turns round: the bot that only swings loses most raids from rank 5 on, a second bot that guards and parries wins at least four of five. Both win the first.
- A champion struck by slow blows alone still strikes back.
- Each decision moves the right house once. Rivals never both stand above neutral. An idle hour brings nobody.
- Each style is raided once with a full crew, once alone, once with nobody at home.
- Truce, toll paid and unpaid, two people paying at once: paid once.

## 9. How it is built

Three builders side by side, each in a worktree and on a branch of its own. **Nobody edits a file that is not theirs.** Whoever needs something there says so in their report, and it is put in when the branches come together.

| Builder | Owns |
|---|---|
| **fight** (section 4) | `native/src/foes.rs`, `native/src/figures.rs`, `scripts/sim/sim.gd`, `scripts/client/ents.gd`, `scripts/client/player.gd`, `scripts/client/figures.gd`, `scripts/wire.gd`, `scripts/sim/parts/jawbone.gd`, `tests/fights.gd`, `tests/fights_client.gd`, `tests/client_bot.gd`, `tests/raid.sh`, `docs/wiki/combat.md` |
| **house** (sections 2, 5, 7) | `scripts/sim/parts/wrath.gd`, `scripts/client/features/wrath.gd`, `scripts/client/hud.gd`, `scripts/sim/parts/dev.gd`, `scripts/client/director.gd`, `tests/unit.gd`, `tests/client_test.gd`, `tests/cockpit_test.gd`, `tests/balance_sim.gd`, `tools/wiki.gd`, `docs/BALANCE.md`, `docs/GAME_DESIGN.md`, `docs/wiki/houses-and-raids.md`, `trade.md` and all other wiki pages not named here |
| **raid** (section 3) | `scripts/sim/parts/raids.gd`, `scripts/client/features/raids.gd`, `scripts/client/discord.gd`, `scripts/client/sfx.gd`, `scripts/verses.gd`, `scripts/sim/parts/votes.gd`, `scripts/sim/vote.gd`, `scripts/sim/parts/beasts.gd`, `tools/blender/`, `tests/raids.gd`, `tests/raids_client.gd`, `tests/defence.gd`, `tests/defence.sh`, `docs/wiki/raids.md`, `docs/wiki/defence.md` |
| Nobody while they work | `scripts/data.gd`. Try numbers in your worktree, do not commit them, and list what should change, as a patch, in your report. The same for `docs/ARCHITECTURE.md` |

What they agree on, all of it there already as a stub that does what the game did before:

| | Meaning |
|---|---|
| `Sim.rep[h]` | The one relationship, -100 to 100. Everybody may read it, only `Wrath` writes it |
| `Wrath.gift(p, h)`, `filled(h)`, `failed(h)`, `pays(h)`, `captain(h)`, `stronghold(h, at)`, `regained(h)` | What the rest of the game calls. The combat update calls the last three |
| `Wrath.might(h)` | How large a raid of that house is, of the usual: larger for a sworn enemy, smaller for broken strongholds |
| `Wrath.ally_for(foe)` | Which house sends fighters against that one, or -1 |
| `Wrath.due()`, `sent(h, great)`, `muster(...)`, `of_band`, `drop`, `near` | Unchanged from outside. The combat update uses `muster` with `band`, `only`, `spread`, `pay`, `leash` |
| `Raids.start(h, scale)`, `pace()`, `end(won)`, `size()`, `ally(e, dt)` | The course of a raid. `Sim._guard` gives every guard with a `band` to `ally` |
| `Raids.WAYS`, `Ent.way` | How a raider fights: **raid** sets it after `muster`, **fight** makes Rust do it |
| `Ent.heart` | 1, and 0 once their leader has fallen: then they guard and step aside no more. **raid** sets it, **fight** heeds it |
| `Data.BONDS`, `Data.FIGHT`, `Data.RAIDS` | The numbers of section 2, 4 and 3 |

Tests of the rules: `tests/unit.gd`, `tests/fights.gd` and `tests/raids.gd` are one chain, `tests/run.sh NAME` finds a test in any of them. Helpers in `unit.gd` (`sim`, `run`, `calm_`, `fell_`) are there for all three.
