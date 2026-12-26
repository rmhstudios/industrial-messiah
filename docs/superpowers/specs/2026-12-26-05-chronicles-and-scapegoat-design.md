# 5. The Chronicles and the Scapegoat

**Goal.** The game remembers who did what and reads it out in the evening. After a disaster somebody carries the blame, on their head, visibly.

**Approaches.** A plain log (nobody reads it), written by a language model (needs the net, unpredictable words), **templates in King James wording filled from what happened** (chosen).

## The chronicle
The part `chronicles` hears every happening. It keeps a day: who, what, how often, how much. At dusk (clock 0.75) it picks up to four, by weight: rare before common, named before nameless, funny before useful, nothing twice in three days. Then it reads them, one line after another at the lower edge of the picture, 5 s each, with a low bell: "*And it came to pass in the ninth day, that Dana removed the stream, and the fires went cold.*"

- `scripts/verses.gd`: at least three wordings for each of 30 happenings, plain and short, in invented King James style. Where a real verse is quoted it is quoted right.
- It joins causes the sim knows: a stream removed and machines starving within 60 s, a horn sounded and a harvester eaten, a bite and a curse. These weigh most.
- A window page "Chronicles", under Deeds, has every day kept, latest first. The last 60 days are saved, 6 lines each at most.
- A day in which nothing happened says so once: "*And there was evening, and there was morning.*"
- In solo it works the same, with your name.

## The scapegoat (Leviticus 16)
**A disaster**: a raid lost, 8 or more buildings destroyed within 120 s, or a giant lost. With two or more people there, a vote opens for 30 s: every name that has not opted out, and "Nobody". In a raid the question waits until the raid is over: one for each raid that was lost or saw a disaster, however long ago the last question was. Outside raids at least 300 s lie between two. It does not stop the game, 1-9 or a click votes, no vote counts as nobody. Most votes wins, a tie is nobody. The host switch closes the whole thing.

**The scapegoat** wears horns until the next raid is over, or for 60 minutes. Raiders within 45 m go for them first. For that they get a quarter less damage and hit a quarter harder, and if they are standing at the end of the raid, the horns fall and the chronicle turns: "*and the goat bore their iniquities, and was not found wanting.*" Voted out by mistake is part of it: the vote shows who voted for whom, afterwards.

## Illuminated pages
Great moments make a page: a rank, a raid won, a serpent slain or ridden, a fruit bitten, a friend sold, a beast named, the flood. The client takes the picture that moment (without gauges), sets it into a painted frame with a drop capital and the line. The last 12 stand in "Chronicles" until the game closes. "Keep" writes a PNG of 1600 by 2000 into `user://pages/`. Taking the picture must not cost a frame over 4 ms: read it back over the next frames.

## Tests
Same seed and same happenings give the same lines. Weights and no repeats. Every verse formats with odd names (empty, 40 letters, braces). Causes join. Vote: majority, tie, opted out, leaver, one person. Horns end. Raiders' target. Save and load. A page is written and is a PNG of that size.
