# 13. Naming the Beasts

**Goal.** "Whatsoever Adam called every living creature, that was the name thereof." (Genesis 2:19) The first to meet a kind names it, for everybody, for good.

**Approaches.** Named animals only (no story), a name per single animal (forgotten at once), **a name per kind that then stands everywhere** (chosen).

## The beasts
Eight kinds, each with its own model, walk and place, in groups of 1 to 5. In code: `lamb, hart, fox, hare, dove, raven, ass, lion`. On screen never these words, only the given name, and before that "a beast without a name".

They live where the land is alive (spec 17, `Land.at(p) > 0.6`), away from machines, at most 28 at once within 220 m of players. They graze, wander, flee from running people and from machines, and lie down at night. The lion is harmless, and lies down with the lamb. They cannot be hurt or killed: blows pass and they run off.

## Naming
Within 7 m of a kind nobody has named, without running: E, "Name this beast". A small field, 2 to 24 letters. Whoever asked first has 40 s, others are told to wait. Then everybody reads: "*And NAME called it Kevin; and that was the name thereof.*" From then on it is Kevin in prompts, messages, chronicle, map and the page "Beasts" under Deeds, with who named it and when. Plural by adding s.

The name is text from a player: control characters, line breaks and markup are cut, it is always shown as plain text. The host may rename or unname in "Beasts". Whoever opted out of pranks is not asked about.

## Taming
Kneel within 4 m of a named beast with 5 raw manna in the pack, 3 s: it follows. One per person. It follows on foot, waits by vehicles, comes to the bed at night. E sends it off.

| Kind | Helps |
|---|---|
| ass | Carries: 60 more in the pack |
| dove | Flies ahead to the richest manna within 150 m, when you kneel |
| raven | Warns 8 s before a serpent rises within 120 m of you |
| fox | Finds: brings 3 of an ore or a scale's worth of parts every 5 minutes, on open land |
| hart | You run 12 % faster beside it |
| hare | Hears raids 60 s earlier |
| lamb | Mends you: 3 health a second at rest beside it |
| lion | Raiders within 8 m of you flinch once each: they lose their first blow |

## Engine
Server: `scripts/sim/parts/beasts.gd`, walking in Rust (`native/src/herd.rs`), sent 5 times a second only to players within 250 m, as kind, place, heading, gait. Client: one MultiMesh per kind, legs and necks moved in the vertex shader. Under 0.3 ms a frame for 28.

## Tests
Naming race of two, time out, cleaning of bad text, rename, unname, kept in saves. Never in withered land or inside a building. Each helper's number. Tame one leaves with its owner and is back with them. Budget with `tests/frames.sh`. All eight looked at, standing and walking.
