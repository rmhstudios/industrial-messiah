# Art guide

The mood is a desert film shot in natural light: bleached days, long amber evenings, blue nights. Monuments are huge, plain and matte. People are small.

## Colour

Bone `#efe3cf`, umber ink `#0f0c09`, spice `#e8843c`, spice-eye blue `#6fb1ff`. Blue is rare and means *alive* or *powered by spice*. Greens and saturated reds belong to houses only.

## Form

- Brutalist mass: wide foot, tapering walls, one dark opening, deep ribs. No bolts-everywhere clutter
- Machines are heavy and low. Flying things are insects
- Worms are geology that moves: overlapping rings, lengthwise folds, a ring of baleen. No eyes
- Dust settles on everything facing up. The surface shader does this, do not paint it

## Models

`tools/blender/models.py` builds every model from code with the helpers in `kit.py` (box, lathe, tube, cloth, ball). Units are metres, Z up, front is +Y. Material names (`concrete`, `hull`, `glow`, ...) map to game materials in `Mats.SLOTS`. Parts that move are separate objects made with `M.part(name, pivot)`.

```bash
python tools/blender/models.py worm_head worm_seg
```

Needs `pip install bpy numpy`.

## Interface

Apple's clarity with the film's restraint. Frosted dark glass, generous space, one accent colour, short soft motion. Titles are thin, wide and in capitals. Body text is Inter. Gauges are rings, like eclipses. Sounds are small wooden ticks, never beeps. Use `UI.Glass`, `UI.title`, `UI.button`, `UI.Ring`.

### Words on screen

Most things need no explanation. Add words only when a player would otherwise get something wrong or miss it.

- **No eyebrows.** Do not put a small label above a title, a card or a line of text. `UI.caps` is for naming a group in a list, or a number that means nothing alone. Each use is listed in `HEADINGS` in `tools/lint_text.py`.
- **Do not restate.** If the name, icon, value or control already says it, leave the description `""`. This goes for buildings, technologies, settings, windows, tooltips and placeholders.
- **Do explain what cannot be guessed:** rates, limits, costs, side effects, where something must stand, what else it needs, and jargon such as SDFGI.
- **Put units on the value** ("260 m"), not in a sentence below it.
- **Prefer a control to an instruction.** The map has a *Charters* button, not a line that says where charters are.
- **Say it once.** A window does not repeat the tooltip. If only part of a description is useful there, set `panel` next to `desc` in `data.gd`.
- **Tutorial goals, warnings, empty states and errors stay.** They say what to do next. Keep them to one short sentence.
- **A joke or a line of lore is fine** in ranks, deeds and research, as long as it is not posing as an explanation.

| Element | Redundant | Better |
|---|---|---|
| Storage silos (research) | More room at the hub. | *(empty)* |
| Bulwark | Raiders have to cut through it. | *(empty)* |
| View distance | Metres. | *(empty, the value reads "1600 m")* |
| Dart turret | Shoots raiders. Shields stop half the damage. | Shields stop half the damage. |
| Spice derrick | | Drains the spice under it, 36 a minute. Hums, and worms can hear it. *(keep)* |
