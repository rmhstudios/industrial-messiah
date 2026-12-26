# 15. Tablets of the Pattern

**Goal.** "Look that thou make them after their pattern, which was shewed thee in the mount." (Exodus 25:40) Build something once, then again.

**Approaches.** Copy and paste only (gone after use), ghosts built by helpers over time (a new system), **tablets: carved, kept, shared, placed and paid at once** (chosen).

## Design
**Carve.** O opens "Tablets": the crew's list, up to 40. "Carve new": drag a rectangle on the ground from above, up to 32 by 32 tiles. Everything in it that is wholly inside is taken: type, place, turn, recipe, filter, and rooms. Not: cottage, statue, serpent basket's inhabitant, contents. Name it, 1 to 32 letters.

**Place.** Pick one: the pattern hangs at the crosshair as ghosts, R turns it by quarters (streams, walls and burrows turn rightly), LMB places. Tiles that are taken by the same thing already are skipped, others show red. If anything is red or a technology is missing, those pieces are left out and the rest is built. It is paid as one: what the stores cannot pay is told as a list and nothing is built. Up to 1024 pieces, spread by the host over ticks, 64 a tick, so nobody feels a hitch.

**Share.** "Copy text": `EDEN1.` and a packed, checked text (deflate, base64url, CRC-32), at most 24 kB. "Paste" reads it. It comes from strangers, so nothing in it is trusted: sizes, types, ranges and counts are checked before use, unknown types are dropped with a word. Never evaluated, never `bytes_to_var` with objects.

**The tablet as a thing.** "Take it up": two stone tablets in your hands (tool 7), shown to all. You can hand it over (E at a friend) or place from it. If you are thrown, smitten or fall while holding it, it drops and breaks: "*And NAME brake them beneath the mount.*", by whoever caused it. The pattern itself is always still in the list, only the stone is gone, and a new one takes 5 s of kneeling to carve.

**Undo.** For 20 s after placing, "Take back" removes exactly what that placing built, for the full price.

## Tests
Round trip of a mixed base in 4 turns: turned four times it is the same. A turned smelter line still produces. Partly blocked, too dear, missing technology, over the limit. Text: round trip, one changed letter refused, 200 random texts and cut texts refused without error, a bomb that unpacks to 100 MB refused early. Take back refunds exactly. Two people place over each other in one tick. Tablet breaks and stays in the list. `tests/frames.sh` for 1024 pieces.
