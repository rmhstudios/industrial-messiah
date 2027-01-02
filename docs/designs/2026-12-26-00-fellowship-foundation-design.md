# Fellowship: what the sixteen features share

**Goal.** Sixteen approved features turn a co-op factory into a co-op factory with a crew worth telling stories about. This document fixes what they share. Each feature has its own spec, `2026-12-26-NN-name-design.md`, with the number of the proposal. Where a feature spec and this one disagree, this one wins.

**Not part of this.** Proposals 8, 10, 11 and 20 (oaths, Jericho, Goliath, the singing factory) were not approved. Nothing here may build them by the back door.

## The three rules of a prank

A prank is anything one player does to another that they did not ask for.

1. **It costs the victim seconds, never progress.** No lost pack, no lost gear, no wrecked building, no death that a prank alone caused.
2. **The game says who did it.** Always by name, to everybody, in one line.
3. **It can be refused.** The host switches pranks off for the whole world. Any player opts out for themselves, and then nobody can prank them. Whoever opts out cannot prank others either.

`Sim.may_prank(by, on)` is the only place that decides. Every prank asks it on the server, and the client asks its mirror before it shows the prompt.

## Approaches weighed

| | For | Against |
|---|---|---|
| Each feature adds to `sim.gd`, `world.gd`, `hud.gd` directly | No new idea to learn | `sim.gd` is 1267 dense lines. Sixteen features would double it, and any two of them would conflict |
| **A part per feature, hung into small hooks** (chosen) | Each feature reads alone, is tested alone, saves alone | One level of indirection |
| Rewrite `Sim` into parts | Cleanest end | Risks every existing rule for no gain to a player |

## Parts: the server side

`scripts/sim/part.gd`, class `Part`, one subclass per feature in `scripts/sim/parts/NAME.gd`. `Sim.parts` maps the name to the part, made in `Sim._init` from the list `Sim.PARTS`.

| Method | Called |
|---|---|
| `request(p: Sim.P, act: String, a: Array) -> bool` | For an action that `Sim.request` does not know. True when it was this part's |
| `tick(dt: float)` | After everything else moved, 10 times a second |
| `second()` | At the end of `Sim._second` |
| `joined(p)`, `left(p)` | After a player came, before they go |
| `heard(what: String, who: String, data: Array)` | When something worth telling happened, see below |
| `state() -> Dictionary` | Part of `slow_state`, twice a second, under the part's name. Keep it small. Empty means: leave out |
| `hello(p) -> Dictionary` | Part of `welcome`, what somebody who joins must know in full |
| `keep() -> Dictionary`, `take(d: Dictionary)` | What is saved, and back. `take` must bear a missing or strange key: it keeps the default |

**Happenings.** `Sim.happen(what, who := "", data := [])` tells every part. Existing rules call it once each for: `joined`, `built` [type], `removed` [type], `lost` [type] (destroyed by an enemy), `rank` [level], `research` [id], `sold` [talents], `raid` [house], `raid_won`, `raid_lost`, `fell`, `rose`, `worm_slain`, `worm_ridden`, `giant_lost` [sub], `parry`. Features add their own names. This is not an event bus for logic: a part may record or count what it hears, and nothing more depends on it.

## Features: the client side

`scripts/client/feature.gd`, class `Feature extends Node3D`, one subclass per feature in `scripts/client/features/NAME.gd`, made by `World` from the list `World.FEATURES`.

| Method | Called |
|---|---|
| `on(m: String, d: Variant) -> bool` | For server messages `World.on_message` does not know |
| `state(d: Dictionary)` | When this part's piece of the slow state arrives |
| `aim(o: Vector3, dir: Vector3) -> Dictionary` | From `Player._aim`, before buildings. A target `{use, text, ...}` or `{}` |
| `use(target: Dictionary) -> bool` | From `Player._use` |
| `command(a: String) -> bool` | For keys and buttons that `player.gd` and `hud.gd` do not know |
| `step(dt: float)` | Every frame |
| `warm(stand: Node3D)` | Behind the loading cover: show everything once, see rule 5 in `CLAUDE.md` |
| `page() -> Control` or null | A window of its own, built like the others in `hud.gd` |

## Held and seated: one way to be attached

Being carried, sitting on a harvester, riding behind a serpent's driver, lying in its belly and standing in a chariot are the same thing: a person whose place is given by something else.

- `P.on: int` is what holds them: 0 nothing, above 0 an entity id, below 0 minus the peer that carries them. `P.seat: int` is which place there.
- The people snapshot carries both. Whoever is attached is drawn at `EntView.seat_at(on, seat) -> Transform3D` and not at a sent position, so they never swim behind what carries them.
- The attached player's own machine stops walking them and lets them look round. `use` leaves the seat, unless the holder is a serpent's belly.
- A holder that vanishes, dies or disconnects sets everybody down where it was, on ground they can stand on. Driving stays as it is: `P.vehicle` and `P.worm`. A driver has no seat.

`Sim.hold(p, on, seat) -> bool` and `Sim.let_go(p, pos := Vector3.INF)` are the only places that change it.

## World rules and options

- `Sim.rules := {pranks = true, plagues = true}`, saved. The host changes them in the pause menu under *World rules*, and when an expedition is made.
- `Settings.DEFS.pranked`: "Pranks", in "Game", on by default, sent when joining and when changed.

## Save, version

`Sim.FORMAT` becomes 3 once, for everything: a new key `parts`, name to `keep()`. Worlds of format 1 and 2 open with every part at its default. `Data.VERSION` is raised once, when all features are done. After the foundation no feature may raise `FORMAT`: a missing key means the default.

## Keys

| Key | Controller | |
|---|---|---|
| U | View + X | Hold to pick a colour, let go to dye |
| O | View + L3 | Tablets |
| 4 | Y goes round to it | Jawbone, once you have one |
| E, LMB, SPACE | as now | Everything else goes through a prompt |

Taken by the voice chat that came from `main` in 0.4.13: N and View + RT (talk), K and View + B (tongue of angels). Whoever needs a key that is taken moves. Speaking is that voice chat, so it has no key here. Each key comes with its feature, as a row in `Pad.EXTRA`.

## Look and words

The art guide rules: no black, plum lines, red with black only for wrath. The messiah is never comic and never named: jokes happen to the crew. On screen only King James wording or plain words, never the old names, no line that repeats what is seen. God is never shown and never speaks.

## Pace

Nothing here may push the campaign out of 30 to 75 hours, or a frame out of the limits in `docs/PERFORMANCE.md`. A solo player must never be locked out of a gift, only out of jokes that need two.
