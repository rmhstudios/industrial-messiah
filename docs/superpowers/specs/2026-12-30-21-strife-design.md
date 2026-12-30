# 21. Strife

**Goal.** Fights come from what you decide to do, enemies hold ground you want, and friends may cross blades when both wish it. "Go not forth hastily to strive." (Proverbs 25:8)

**Status.** Agreed, and built in the order of `docs/superpowers/plans/2026-12-30-21-strife-and-armoury.md`. The weapons are in `2026-12-30-22-armoury-design.md`.

## What is wrong today

| | Found in |
|---|---|
| One clock sends all enemies: a raid every 33 to 48 minutes, whatever anybody does | `Data.RAID_EVERY`, `Sim._raid_second` |
| Nothing at all before rank 3. The balance bot gets there after 1.5 h alone, 0.8 h with four | `tests/balance_sim.gd` |
| Filled contracts and gifts slow that clock to a fourth, so playing well removes the fighting: a raid every 2.2 to 3.2 h | `Sim.hostility` |
| More people, fewer enemies for each. At rank 3: 3.0 for one alone, 1.4 each for four, 0.9 each for eight | `Sim.raid_budget` |
| Raids only ever go for the base. Fields, wrecks and the seven outer rocks hold nobody | `foes.rs` |
| No player can fight another | `Sim._player_attack` |

## Approaches

A faster clock (more of the same, and a chore while building). Random meetings (nobody can name a cause). **Every decision angers the house whose land it touches, and that house answers there** (chosen).

## 1. Wrath: what you do brings them

Each field belongs to a house, two fields each: field `i` to house `i % 4`. So where you dig decides whom you fight, and with which mix of raiders.

| Decision | Wrath | Whose |
|---|---|---|
| You drive a harvester and it begins to dig. Once for each load | 16 | The field's |
| A Behemoth or Leviathan is set down to dig | 25 | The field's |
| A load an autopilot brings home, all of them together at most 1 a minute | 0.5 | The field's |
| A charter signed | 30 | The field's |
| A lost harvester hooked on | 15 | The nearest field's |
| A stronghold broken | 20 | Whoever held it |
| A contract filled | 10 | The rival's: Hiddekel and Pison, Gihon and Euphrates |
| A contract failed | 15 | Theirs |
| A gift | −25 | Theirs |

Standing still halves what a friend feels, and never more than that (`hostility` goes down to a fourth today). A friend's rival is not your friend, so there is always somebody.

- **A party** comes each time a house's wrath has grown by 16, to the place of the decision that did it. One load dug by hand is enough. At least 5 minutes lie between two parties anywhere.
- **A raid** comes at 130, for the base, from rank 3 on. For each person beyond the first it takes 35 % more. Wrath of that house then begins at 0. At least 30 minutes lie between two raids. Below rank 3 wrath stops short of it.
- **No decision, no enemies.** There is no clock left. Whoever builds, plans or trades at home is left alone.
- The toast names the cause: "The House of Gihon saw thy harvester dig". The Market's *Standing* cards show the wrath of each house. The map colours fields by house.

Expected, from a small model of 150 h for each row. How often people decide things is my assumption, not a measurement:

| Playing at | Parties an hour | Raids an hour | Usual gap between fights |
|---|---|---|---|
| Rank 1 and 2, alone | 4.7 | 0 | 8.5 min |
| Rank 3 and 4, alone | 5.8 | 1.0 | 5 min |
| Rank 6 to 9, alone | 5.1 | 0.8 | 7 min |
| Rank 11 to 15, alone | 6.4 | 1.2 | 5 min |
| Rank 11 to 15, four people, all over the map | 9.3 | 1.8 | 5 min |
| All houses are friends, rank 6 to 9, alone | 2.9 | 0.4 | 15 min |
| Only a fleet of ten on autopilot | 3.4 | 0.4 | 11 min |
| Building at home, no fleet | 0 | 0 | never |

### What a party does

- 2 raiders at first, then `raid_size(rank)` × 0.35, times 1 + 0.55 for each further person within 150 m. No halo before the first raid is won, as now.
- It comes over open ground from 120 m, on the side of the house's rock, 20 to 40 s after the decision. You see it coming.
- **It goes for what angered the house.** Raiders cast chains on a harvester: it stands still, but is not hurt. Drive off in time and you outrun them (8 m/s against 4.6). Fell them and the chains drop. After 3 minutes they take the load in the hopper and leave. So nobody has to be there, and the worst loss is one load.
- An autopilot runs for the rock from raiders as it does from serpents.
- A towed wreck is ambushed half way home. The first one by two raiders without halos.

### Raids

Announced and led as now, 45 s after the horn, 60 s more for whoever has the hare. New: **a second wave** 40 s into the fight, 35 % of the first for each person beyond the first within 120 m of home. An empty base meets exactly the raid of today, so the promises of `tests/defence.sh` stand. More friends at the walls, more enemies for each.

## 2. Strongholds: ground that is held

- **The seven rocks beside the fields 1 to 7** (`Terrain.outposts`), the only flat rock and ore away from home, are held by the house of that field. Tents, a fire, stakes and a banner in its colour.
- **The four outer veins of your own plateau** (88 to 95 m out) are held by squatters: 1, 2, 2 and 3 raiders. The two nearest iron veins and the nearest copper stay free, so the first machines go up as they do now. This is where a player learns the sword, when they choose to, long before the first raid. The guide gets one step for it, after the first gearsets.
- **Nobody builds within 45 m of a banner that stands.** The ghost is red and says "The House of Gihon holds this ground". `Factory._barred` already answers such questions.
- A garrison is `raid_size(rank of the field)` × 0.8, times 1 + 0.55 for each further person near: from 2 at the Valley of Achor to about 15 in the Land of Nod, alone. The number hangs on the field, not on you, so they become easier with time. Health follows your rank as everywhere, because the client reckons it so (`EntView.wound`).
- They keep to their post, see 26 m, and follow no further than 45 m from the banner. Watchmen at the edge call the rest, so it can be crept up on.
- **Breaking one**: fell them all, then hold {use} at the banner for 3 s. It gives parts like a lost harvester, a weapon's pattern (see the armoury), one writing for the works (see `24`), and the ground.
- It is yours as long as anything of yours stands there. Left empty for 20 minutes of play, the house comes back.
- Worlds from before: ground with a building on it, or beside a field with a charter, counts as broken.

## 3. High places: a walled keep, full of enemies, with a captain in the middle

The four farthest rocks, beside the fields 4 to 7, are one for each house. On each stands a whole keep that is walked through and fought through, chamber by chamber. It stands in the world itself: no loading, friends come in through the gate whenever they like, and its fires are seen from the field. Each rock is flat over a disc of 80 m, so a keep is some 70 m across.

**The way through.** Gate, a ring of six to eight chambers and passages round the outside, an inner gate, and in the middle the court of the captain, 26 m wide. Passages and most chambers have a roof and are lit by fires alone, courts are open. The inner gate has two bars. Each is held by a keeper, a champion, in a chamber of his own on either side. Friends may part and take one each, someone alone takes them one after the other. 10 to 15 minutes for whoever has the weapons for it.

| Where, house | The keep | What is only there | Captain, and how he fights | What he leaves, once and finished |
|---|---|---|---|---|
| Vale of Siddim, Hiddekel | **The king's bedchamber**: huge halls, doors for a giant, everything too large | Slime pits (Genesis 14:10) that hold whoever steps into them, friend and foe | **Og of Bashan** (Deuteronomy 3:11). Slow, wide, the ground shakes. The iron bedpost sticks in the earth after the great blow, and then he is open | **The iron bed**: a heavy blow sends a wave through the ground |
| Valley of Dry Bones, Gihon | **The house of veils**: narrow, hung with cloth, heaps of bones | Veils that hide who stands behind them. A blade cuts them down, a fire burns them away | **Agag** (1 Samuel 15:32), who came delicately, with two shrouded ones. He turns every quick blow, answers it, and is open after his own third | **The delicate step**: the first blow after a roll strikes twice and no guard holds it |
| Field of Blood, Pison | **The hunter's lodge**: long galleries with ledges above them | Shooters on ledges, and shields of hide on wheels to push before you | **Nimrod**, a mighty hunter (Genesis 10:9). He keeps his distance, marks one of you and shoots three times. Out of his sight the mark is gone | **The hunter's eye**: whoever you struck last is seen through walls, and each blow on them counts a little more |
| Land of Nod, Euphrates | **The first forge**: channels of fire, hammers, bellows as large as a house | Fire that breathes over the way in a beat one can learn, and hammers that fall | **Tubal-cain** (Genesis 4:22), who taught every artificer. He heats his hammer at an anvil, and the anvil can be cooled with a water skin or broken | **The first furnace**: whoever you fell bursts into fire that catches the next |

- **Who is in it.** 16 enemies in the first, 26 in the last, in groups of 2 to 5 to a chamber, times 1 + 0.35 for each person beyond the first inside. A chamber wakes when somebody comes in or is heard, not all at once. At most 40 are awake anywhere. Whoever flees through a door is followed one chamber far.
- **They know the way.** Inside, raiders walk round walls and through doors: Rust keeps the way to each person on a grid of 1 m.
- **Whoever falls** wakes at home as always. What has been cleared stays cleared as long as somebody of the crew has been inside within the last 10 minutes, so there is a way back. After that the keep fills again, and the keepers with it.
- **The captain** has the health for one, times 1 + 0.55 for each further person in the court. The inner gate falls shut behind the last who is in, opens again if all are dead or gone, and he is whole again then. At half his health he does something new.
- **Caskets** stand in side chambers, three to a keep: spoils, parts, and in one of them the pattern of a weapon.
- What he leaves is finished and cannot be made. One for everybody who was in the court. An altar with five hollows stands there: five seals of wrath call him back, alone.
- **When he has fallen the wall falls down flat** (Joshua 6:20), and the ground with its ore is free to build on. The court and the altar stay. Nothing built there after 20 minutes of play: the keep rises again, whole.
- Nobody builds, lands or digs within the walls while it stands. They are 6 m high, too high to climb.
- One plan for host and client: a map in letters, one for each tile of 2 m, in `scripts/sim/keeps.gd`. Walls, doors, posts, fires, caskets and what is drawn all come from it, so a new keep is a new map and a captain.

## 4. Spoils

What an enemy was tells what they leave. It lies there and glows until somebody walks over it, or for 5 minutes. It goes into the stores.

| Who | What |
|---|---|
| Raider | Broken blade |
| Shrouded duelist | Shroud |
| Dart gunner | Black quill |
| Saboteur | Live ember |
| Champion of wrath, and every captain | Seal of wrath |

Houses send different people, so whoever needs embers digs in the fields of Euphrates. Half of the ordinary ones leave something, a champion always. They sell for next to nothing.

## 5. Friends who cross blades

Off until wanted, like pranks: `Data.RULES` gets *Blades* for the world, and each player has their own option. `Sim.may_fight(by, on)` alone decides, next to `may_prank`. It costs seconds, never progress: at the last of your health you **yield**. You kneel for 4 s and stand again. No death is counted, no pack is lost, no building can be hurt.

| | What sets it off | How it goes |
|---|---|---|
| **The duel** | You face a friend with a weapon drawn and hold {use}. They have 10 s to raise theirs, or it is forgotten | A ring of 12 m. Whoever yields or leaves it has lost. Best of one, or of three when both ask again |
| **The banner** | You have broken a stronghold and hold its banner. *Cast it down*, or *take it up* | Whoever takes it up bears it for 5 minutes, seen by all on the map, and everybody with *Blades* on may strike them. Whoever strikes them down bears it on. The last to bear it wears a sash in the colour of that house until the next seventh day, and the pilgrims hear of it |
| **The contest of houses** | Called at a broken stronghold where nothing is built, or on the day of rest | Two sides, each sworn to a house, 8 minutes. Carry their banner to yours, three times wins. Uses the calling, joining and sending home of `Games` |

- Nobody is worth more than somebody else: neither tiers nor imbuements count between players, every weapon strikes with its plain numbers, a player has 100 health. A fight should take 4 blows that were meant, or 10 quick ones.
- A raider, a serpent or a raid within 30 m ends a duel, and nobody has lost.
- Over the line it goes as the jawbone does: your machine says whom you met, the machine of whoever is struck says whether they blocked, parried or rolled. The host refuses who is too far off, who struck too soon after the last blow, and whoever `may_fight` refuses.
- One line for everybody: who, whom, with what.

**Not in this:** two crews with a base each in one world. Stores, money, research and charters belong to the world as a whole. That would be a different game, and its own design.

## What changes underneath

- `Ent.band`: which party, garrison or raid an enemy belongs to. Today `_end_raid` clears every enemy there is, and `raid.n` counts them all.
- `foes.rs` learns a post to keep, a leash, and a harvester as a goal. Beyond 250 m from everybody a garrison is a number, as beasts are.
- At most 40 enemies are awake at once. That is what fits the messages now (`test_wire`).
- New parts `wrath`, `strongholds`, `blades`, each with its feature of the same name. `raid_t` goes, and the hare, the guide, the plagues and `mod("raids")` ask `wrath`.
- No party comes on the day of rest, in the flood, or during thick darkness, and wrath stands still. Under *Swords into plowshares* there is none and the strongholds are empty.
- Messages and saves change: `Data.VERSION`, and `Sim.FORMAT` with it.

## Balance

Fights take some 6 % of play now. This makes it about 13 %. The bot with 8 points less time to build, so with a little more than that: alone 32.9 → 33.1 h, two 33.8 → 35.4, four 32.1 → 32.3, eight 32.2 → 31.5. Within its usual spread of 5 %, because goods and ranks hold it up more than hands do. Kills and salvage must pay no more in an hour than raids do today, shared as half to raids, a third to strongholds, the rest to parties, or campaigns fall below 30 h.

## Order of work

1. `band`, wrath and parties. The clock goes. 2. Strongholds, squatters and spoils. 3. The first four weapons, tiers and three imbuements. 4. The captains. 5. The duel and the banner. 6. The other classes. 7. The contest of houses.

## Tests

Each decision angers the right house once. An idle hour brings nobody. Never two parties within 5 minutes or raids within 30. Chains drop, a load is lost after 3 minutes, never the harvester. No building near a banner, and an old world keeps its ground. The end of a raid leaves garrisons standing. `defence.sh` as before. A yield costs nothing, whoever has *Blades* off is never struck, a third person's swing hurts neither. `balance.sh`, `raid.sh`, `net.sh` with 40 awake, and a crew scene for the duel at `LAG=75`.
