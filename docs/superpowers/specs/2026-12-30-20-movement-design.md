# 20. Swift feet

**Goal.** Moving about is a skill of its own, as in Counter-Strike, Deadlock and Titanfall: momentum is earned, kept and spent. Everybody has all of it from the first minute. It replaces the old walk, there is no switch.

Decided by the owner: the whole set below, **no speed cap**, the old keys stay (Alt dashes instead of rolling, Ctrl slides when you are fast, hops need a timed press), and surfing and wallrunning belong to it.

## What the land gives

Measured on three seeds: 6 to 7 % of the land stands at 45 to 70 degrees, 2.5 % at 70 to 85, little between. Such faces go on for 50 m (median) up to more than 200 and are 20 m tall. So cliffs are the surf ramps and the walls. Nothing is built for it.

| Slope | `normal.y` | Is |
|---|---|---|
| up to 45 degrees | from 0.70 | floor |
| 45 to 68 | 0.38 to 0.70 | a ramp: surfed by who comes fast or from the air, climbed slowly as before by who walks |
| steeper | below 0.38 | a wall: run along, jumped off. Who walks against it still climbs slowly as before, nobody is ever trapped in a hole |

## The moves

- **Ground.** Friction and acceleration as in Source, not a blend: letting go slides out briefly, the opposite key stops at once (counter-strafe). Top speeds stay: walk 4.6, run 8.2, sneak 2.1 and everything that changes them.
- **Air.** Source air acceleration with its small wish speed, so turning with a strafe key gains speed and plain forward does not. Below walking speed there is more say, so that a standing jump still gets onto a crate.
- **Hop.** Jump pressed up to 0.10 s before the feet touch, or up to 0.06 s after, costs no friction. Held does nothing.
- **Slide.** Ctrl above 6 m/s on the ground, or held while landing fast: low friction, a push of 2 m/s at most once in 1.5 s and never above 11, gravity pulls downhill, little steering. Below 4 it becomes broken steps. A jump keeps all of it.
- **Dash.** Alt, along the wish or backwards. Three breaths, one comes back every 4.5 s. On the ground and once in the air. It is the old roll for every blow (`dodge_t` stays 0.42 and means unhurt). 13 m/s, or your own speed when that is more. After it you have the speed you came with, at least the run. A jump out of a dash costs one breath more and keeps most of the dash.
- **Surf.** On a ramp from the air or at speed: no friction, velocity is clipped to the face, gravity pulls along it, air acceleration carves. Leaves it with everything it has. The face is smoothed, or the 2 m cells of the land rattle.
- **Wallrun.** In the air, beside a wall, at 5 m/s or more along it and not wishing away: up to 1.75 s, the first 0.8 s without falling, then more and more. Speeds up to 9.5, never slows who is faster. The picture leans away. Jump leaves it outwards and up and keeps what goes along. The same face is not run twice in one flight unless another was between.
- **Wall jump.** The same jump at any wall within reach without running it. Three in one flight.
- **Vault.** Wishing into something whose top is 0.55 to 2.4 m above the feet, in the air or with jump pressed, and with room up there: up in 0.25 to 0.45 s, and the speed goes on. Walls of a room (4 m) need a wall jump first.
- **Cord.** See below.

**Where it ends.** `heavy`: `bound`, `pace` below 1, `mod("run")` 0, too thirsty to run, both hands full. Then there is only walking, jumping and vaulting, and speed above the wish wears off as on the ground. Water deeper than 0.25 m brakes who wades. `guide`, `tumbling`, seats, vehicles and serpents end every move, and so does falling (dying).

**What hears it.** Serpents: whoever is faster than 5 m/s on open ground counts as running, whatever the legs do, so hops are no way round them. On a wall, a ramp or a cord nobody is on the grass.

**No cap.** Nothing limits speed, so nothing may break at 60 m/s: the way is done in pieces of at most 0.3 m, no wall is passed through, land is hit as a face and never lifts somebody up a cliff, and at the edge of the world speed ends. The result is the same within 5 % at 30, 60, 144 and 240 pictures a second.

## Swimming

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

## The scarlet cord (Joshua 2:18)

`cord`, a post of one tile, 4.5 m, in *Logistics*, from the start. Plates 6, wire 4. A post ties itself to the nearest other within 80 m that sees it. With E at its foot you take up a cord, with E at another you tie or untie it. Four cords to a post. Between posts it sags a little.

E near a cord takes hold of it, up to 3.5 m away. You go the way you look, at 14 m/s or your own speed, faster downhill. At a post you go on along the cord that lies most nearly ahead. Jump or E lets go, with all the speed and a small leap. The body is led by `Player.guide`, so the line is never waited for. Friends see `HANG`. Whoever is struck by something that throws falls off.

Which posts are tied is kept by the part `cords`, keyed by tile, so it survives saving, tablets and rebuilding. A post that falls takes its cords along.

## Poses

`anim & 31`: `SLIDE` 27, `WALL_L` 28 (wall at the left hand), `WALL_R` 29, `VAULT` 30, `HANG` 31. `DODGE` 7 becomes a low lunge and is no somersault any more. All numbers are given away with that. Arms and weapon stay usable (`upper`) while sliding and on a wall.

## Where it lives

- `native/src/gait.rs`, `NativeGait`: velocities, timers, breaths and which move it is. It knows no world: contacts come in, velocity and mode come out. So it can be tested alone, and works in the frame of the Behemoth's hull as well.
- `Player`: finds the contacts (floor, face, ledge), moves the body in pieces, asks the core.
- `Data.GAIT`: every number. `Data.CORD`: the cord.
- Part and feature `cords`.
- HUD: three breaths, only seen while one is missing.

## Approaches

Godot's physics engine (none is running, thousands of bodies for nothing). All of it in Rust with the collision (the tiles, rooms, decks and what features put in the way are asked in GDScript). **Core in Rust, contacts in GDScript** (chosen).

## Tests

Counter-strafe stops within 0.12 s. A strafing hop gains, a straight one does not, a late one loses. Same result at every frame rate. Slide downhill gains, uphill ends. Three breaths and their return. Dash is unhurt. Surf on a real cliff gains speed and never sinks in or jitters. Wallrun on a real cliff and along a room, its end, its jump. Vault onto crates, not through roofs. 60 m/s into a wall, a cliff, a machine and the edge. Heavy means heavy. Swimming: into a lake at speed, dive, rise, leap out, climb out, in the flood as before. Cord: tie, untie, save, load, lose a post, ride, change over, let go. The deck of the Behemoth as before.
