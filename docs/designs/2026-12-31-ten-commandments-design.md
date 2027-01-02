# The Ten Commandments

Approved as idea 1 of the brainstorm of 2026-12-31. The crew carves up to ten rules that the factory keeps. Each is a sentence built from menus: "When iron plates are over 2,000, thou shalt not make iron plates". Two tables of stone at home show them, and everybody reads who carved which.

**Why.** Automation that thinks, which the game lacks. The limit of ten makes every rule a choice.

**Not in it.** No ANDs, no wires, no rules for defence or streams, nothing that makes a machine faster.

## Approaches

1. **Rules at a place, for the whole factory (chosen).** One building, one list of ten. Easy to read, easy to argue about, and saves need one small list.
2. A rule on every machine. More exact, but nobody sees what the crew has decided, and a limit of ten means nothing.
3. A text language like the console's. Strong, and closed to most players.

## Names

In code everything is `law`: the technology, the building, `Data.LAW`, the part `Law`, the feature. On screen: *The law* (research), *Tables of stone* (building), *commandment* (a rule). Never "tablet": that is a carved pattern.

## Rules

A rule is `[when, good, amount, act, aim]`, see `Law`:

| when | Applies while |
|---|---|
| `over`, `under` | the stores hold more, or less, of `good` than `amount` |
| `power` | more power is asked for than there is, by `fac.gen` and `fac.draw` |
| `night` | the clock is before 0.25 or from 0.75 on |
| `raid` | `Sim.raid` is not empty |

| act | What stands still |
|---|---|
| `make` | crafters set to the recipe `aim` |
| `rest` | machines of the type `aim`, only those in `Data.LAW.rest` |
| `give` | wellhouses set to the good `aim` |

- They stand by `Factory.hinder(id, "law", 0.0)`: no power, no work, what they hold stays. Looked at once a second, machines newly built or newly set included.
- **Only while the tables stand** (`fac.count.law`). Taken down, the rules sleep and are kept. Raised again, they apply.
- Once a rule applies it is kept for at least `hold` seconds, so nothing flutters at a limit.
- **Power rules come one by one**, one a second in the order they are carved, while power is still short, and go in the reverse order. One goes only when there is power for what it rests: the sum of `-power * (0.2 + 0.8 * share)` of its machines, times `mod("draw")`, where `share` is the part of them that was at work when it came. A rule whose machines do not exist is passed over at once.
- Serpent baskets are never stopped: a hungry serpent breaks out, and one that could rest would be a way round that.
- On the seventh day and in the flood everything stands anyway. Nothing special.
- In the next garden the rules go along (`follow`) and sleep until tables stand there.

Requests, both at the tables only (`Sim._at(p, "law")`), refused with a toast:

- `law_carve [id, rule]`: id 0 is a new one, else that rule gets new words, keeps its place and is now by whoever changed it. Refused: more than `most`, a rule that is there already word for word, an id that is gone.
- `law_break [id]`: anybody may. All read who did.

When the crew is more than one, all read `"%s carved commandment %s"` / `"%s broke commandment %s"`. A carved rule happens as `commanded`, data `[act_says]`, for the chronicle.

Message `law`, to all, after every change of either: `[laws, on]`. `hello` gives `{laws, on}`. Saved: `{laws = ...}`, read back through `Law.sound`, bad rows are left out.

## On screen

- **Window** (`hud.open("law")`, by E at the tables, and by a page in the pause menu while tables stand, for reading). Title *Commandments*, the way to the tables where stations have theirs, "3 / 10". A row for each: numeral, the sentence, who carved it, a mark while it applies, buttons to change and to break it. Below, or in place of the row being changed: the sentence as menus. Carving asks for the tables, reading does not.
- **Amount**: a field to type any number.
- **In the world**: numerals I to V on the left table, VI to X on the right, each with its sentence where one is carved. What applies glows.
- **A machine that rests** says so where you look at it and in its window: "rests by commandment III".
- Everything works with a controller, and is made behind the loading cover.

## Power groups

Another change gives machines three groups by which they slow down. Both get along: a rule stops a machine altogether and asks only for `gen` and `draw`.

## Balance

It costs research (15,000 talents, rank 4) and a building, and gives no speed. `tests/balance.sh` must stay between 30 and 75 hours.
