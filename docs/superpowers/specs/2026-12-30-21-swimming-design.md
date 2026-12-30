# 21. Swimming

Part of 0.5.4, asked for by the owner. Lakes and rivers are up to 7 m deep and 3 % of the land lies under more than 1.25 m. One walked along the bottom. Now the water carries you, by the same rule as in the flood: from `FLOOD.swim` metres on, until you can stand (`FLOOD.stand`). What stood already: the pose `SWIM` lies the body along its way (diving, rising, gliding, leaping out), `ents.gd` tells figures how deep the water is, and one may take hold of a scarlet cord from the water.

All open water, the flood too, stands at one height: `w.garden.level`. Streams on belts are never deep enough.

## The move

- **On top.** 3.6 m/s, 5.0 with Shift, in the flood too. Speed you bring along is kept and wears off (drag about 1 a second), so a dash, a slide or a cord carries far out. Keys never brake faster than that, except against the way you go. A river takes you along.
- **Down.** Ctrl dives, Space rises. Under water you swim where you look, up and down as well. Without either key and wish you drift up slowly. No drowning and no gauge.
- **In.** From a height you go under as deep as the speed carries you, and come up again. No damage and no landing.
- **Out.** Space at the surface leaps out like a fish and keeps the speed along. Whoever comes up fast from below leaves the water by that alone. At a bank or an edge one climbs over it as on land.
- **Dash** works, for a breath, where you look when under water. No slide, hop or wallrun.
- **Hands are busy**, as in the flood. Whoever carries a friend keeps them and stays on top. So does whoever is `heavy`: they swim at the plain pace.
- **Who falls** in deep water floats, so that friends find them.
- **In the flood** nobody dives: the garden down there is gone.
- **Serpents** do not hear who swims.

The velocity is made in `native/src/gait.rs` (a mode SWIM), the same at every frame rate; `Player._swim` does the contacts. Numbers: `Data.SWIM`.

## What is seen and heard

- Under water the eye sees blue-green haze that closes at some 20 m, light from above, the surface from below with the sky in it. During the plague of blood it is red.
- Everything sounds dull, music and voices of friends excepted.
- The eye never stands exactly in the surface: it is a hand above or below.
- Breaking the surface splashes, bubbles go up from a dash and a dive.

It is a file of its own, `scripts/client/depths.gd`, made by `world.gd`. It asks only where the camera is and how high the water stands.

## Tests

Into a lake at speed, dive, rise, leap out, climb out onto a bank, carrying a friend, falling there, the same at 30 and 144 pictures a second, in the flood as before, and two real clients who see each other dive.
