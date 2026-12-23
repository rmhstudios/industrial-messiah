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
