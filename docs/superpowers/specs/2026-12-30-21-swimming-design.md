# 21. Swimming

**Not built yet.** The owner put it off to the update after 0.5.2. What stands already: the pose `SWIM` lies the body along its way (diving, rising, gliding, leaping out), `ents.gd` tells figures how deep the water is, and one may take hold of a scarlet cord from the water. Missing: `Player._swim` in lakes and rivers with momentum, the eye and ear under water, floating of who falls there, the tests. It builds on `NativeGait`, see `2026-12-30-20-movement-design.md`.

Asked for by the owner. Lakes and rivers are up to 7 m deep and 3 % of the land lies under more than 1.25 m. One walked along the bottom. Now the water carries you, by the same rule as in the flood: from `FLOOD.swim` metres on, until you can stand (`FLOOD.stand`).

- **On top.** 3.6 m/s, 5.0 with Shift. Speed you bring along is kept and wears off (drag about 1 a second), so a dash, a slide or a cord carries far out. A river takes you along.
- **Down.** Ctrl dives, Space rises. Under water you swim where you look. Without either you drift up slowly. There is no drowning and no gauge.
- **Out.** Space at the surface leaps out like a fish and keeps the speed along: faster from below, up to what clears a low bank. At a bank you vault as on land.
- **Dash** works in the water, for a breath. No slide, no hop, no wallrun.
- **Hands are busy**, as in the flood. Whoever carries a friend keeps them, and stays on top.
- **Who falls** in deep water floats, so that friends find them.
- **Under water** the eye sees blue-green haze that closes at some 20 m, light from above, and hears everything dull. The eye never stands exactly in the surface.
- **In the flood** nobody dives: the garden down there is gone.
- Serpents do not hear who swims.

The pose stays `SWIM` 26. `figures.rs` lies the body along its way, so diving and rising show without a new number.

## Tests

Into a lake at speed, dive, rise, leap out, climb out onto a bank, carrying a friend, falling there, in the flood as before.
