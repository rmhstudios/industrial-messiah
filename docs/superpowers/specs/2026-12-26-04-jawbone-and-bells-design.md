# 4. The Jawbone and the Bells

**Goal.** Two things that exist only to be used on friends, and turn out to be useful.

## The jawbone of an ass (Judges 15:15)
Made at the carpenter's shop for everyone once, like other gear: 4 serpent scales are too dear, so 20 gearsets and 10 steel, with *Tempered blade* known. Key 4, a slow swing (0.5 s), reach 3 m, a wide arc.

- **On a friend**: no damage. They fly 14 m/s away and 8 up, tumbling, unhurt. "NAME smote NAME with the jawbone of an ass." Their machine flies them. The same victim for 5 s cannot be hit again. Blocking in time (the parry) throws the one who struck instead.
- **On a raider**: 6 damage, thrown 9 m. If a wall, a machine or a bulwark stands in the way within that, 45 more and a stagger. Champions move 2 m. Raiders thrown from the plateau's edge into a serpent's grass are the serpent's problem.
- It cannot hurt a building.

## The golden bells (Exodus 28:34)
Pressed at the carpenter's shop: 2 plates give 3 bells, at most 3 carried, not saved in the pack. Sneaking behind a friend within 1.6 m, E: "Pin the bells". No sound, no word.

- Every step the friend takes rings, heard by all within 40 m, and by themselves as if from someone else, quieter.
- On open ground the ringing counts as 8 in `noises()`. A serpent that comes for the bells circles, roars and rushes past: it takes nobody's life for a joke. It leaves the wearer with at least 25 health and does not take their pack.
- They fall off after 180 s, or when the wearer kneels for 2 s. Then everybody reads who did it: "NAME had hanged bells upon NAME."
- One set of bells per person. The host's switch and opting out count, see the foundation. Opted-out friends show no prompt.

**Useful.** A crew that wants a serpent sends somebody with bells into the grass. So you may pin them on yourself: E while kneeling with bells.

## Numbers
`Data.JAWBONE`, `Data.BELLS`, all of the above.

## Approaches
Knockback as damage type on every weapon (changes balance), **a separate tool** (chosen). Bells as a building (no).

## Tests
Friend: speed, no damage, 5 s rest, refusal. Parry reverses. Raider into wall and into open ground. Bells raise `noises()`, only when moving, end at 180 s, by kneeling, on leaving, on falling. A belled player bitten at 30 health lives. Names appear in the line. Strip of the swing, icon, models looked at.
