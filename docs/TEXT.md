# Text

How the words in the game are written. What needs no words at all is in `docs/ART_GUIDE.md`, "Words on screen".

## Voice

Plain English that somebody who learned it as a second language understands at once. Short sentences, the everyday word, the active voice, "you" for the player. Read it aloud: if nobody would say it, write it anew.

| Instead of | Write |
|---|---|
| It has to stand for that | Stop the chariot first |
| Your serpent is hurt. It comes again in 3 min | Your serpent is hurt. It returns in 3 min |
| Whoever you fell gives you 8 health | Each enemy you defeat restores 8 health |

## Where the theme goes

The names carry it: items, buildings, ranks, deeds. What a player has to understand or act on is plain.

| King James wording | Plain English |
|---|---|
| The chronicle, riddles, dreams, mottos of the houses | Warnings, messages, key hints, buttons |
| The ten commandments and the window that carves them | Descriptions, research, settings, errors |
| Words before a captain, loading lines, names of ranks and deeds | The guide, questions to the crew, the wiki |

Quoted verses are letter for letter, with the place they are from in the code. `tools/lint_text.py` finds old English everywhere else. A line that is allowed to have it stands in `OLD_FILES` or `OLD_LINES` there.

## One word for one thing

| Say | For | Not |
|---|---|---|
| world | a saved game | expedition, planet. *Garden* is the place inside it |
| connection | between a guest and the host | line |
| stores | what the crew owns together | company storage |
| take down | to remove a building | dismantle, demolish |
| turn | to rotate | rotate |
| research | to get a technology | learn, unlock |
| die | to lose all health | fall, which is from a height |
| defeat | to beat an enemy | fell, slay, kill |
| talents | money | coins, credits |
| debt | what a house owes the crew: "They owe you a debt". *Favour* is what it thinks of you | favour, IOU |
| crew | everybody who plays together | company, party, team |

Older texts are brought in line area by area. The words for what has an old name in the code are in `CLAUDE.md`, "Names in code and names on screen".

## Kinds of text

- **Warning:** what happens, then what to do. At most two short sentences. *Raiders have chained your harvester. Defeat them or lose its load*
- **Error:** what did not work, then what helps. Never a dead end, never blame. *The save could not be written. Free some space on this disk*
- **Too little of something:** say of what and how much. *Missing: 12 iron plate, 4 gearset*, as `Sim.lacks` says it
- **Button:** a verb, three words at most. A question before something final names what is lost.
- **Description:** what one could not guess: a rate, a limit, a cost, a place. Research says what it gives. Jokes belong to ranks and deeds.
- **Empty list:** why it is empty and how the first one gets there.

## Form

- Sentence case. Names that the Bible or the game gives keep their capitals: Tower of Babel, House of Pison.
- One sentence or less: no full stop at the end. Two or more: each has one.
- "50%" without a space, "1,500" with a comma, a space before a unit: "24 m", "160 kW". "s", "min" and "h" beside a number in tight places, full words in sentences.
- British spelling: armour, colour, defence.
- A name goes into a sentence so that every name fits. "Next rank: The Awaited", not "a The Awaited".

## Ready for translation

English is the only language for now, but every new text is written so that it can be translated:

- A whole sentence in one piece, with gaps for names and numbers. Do not glue it together from parts.
- One and many are two whole texts. Do not add an "s".
- Never decide anything by what a text says. Pass a code along, and keep a list's ids apart from its words. A button that asks once more: `UI.sure(button, "Erase?")`.
