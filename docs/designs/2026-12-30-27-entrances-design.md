# 27. Entrances

**Goal.** Whoever comes to a keep for the first time gets a scene that they will tell of: moved, lit and scored, in the world itself. "Lift up your heads, O ye gates." (Psalm 24:7)

**Status.** Asked for: fully animated entrance scenes for the dungeons. The four below are a proposal.

## Approaches

Films (large, foreign to the painted look, and nobody of you is in them). A camera that only pans (cheap, seen once). **Acted in the game with its own figures and light, you and your friends in it** (chosen).

## Rules

- Two for each keep: **the gate**, 12 to 18 s, when somebody passes it for the first time, and **the captain**, 6 to 8 s, when the inner gate falls shut behind the last.
- **It takes nothing from anybody.** Who watches cannot be hurt and hurts nobody, and enemies in sight wait. A friend outside goes on playing. The captain does not begin until all who were in the court have seen or skipped it, at most 8 s.
- Hold {use} to skip, each for themselves. The second time in one garden there is only its last 3 s. *Settings, Game* has *Entrance scenes*.
- **You are in it as you look**, with your weapon, and with whoever stands near.
- The way into it and out of it is one movement of the camera. It ends behind your eyes, where you stand, and you can move at once. No cut to black, no bars that jump in.
- One title: the name of the keep, one line of scripture below. Nothing else is written, nobody speaks.
- A raid, a call for help or a serpent on a friend ends it at once.
- Everything in it is warmed when the crew comes within 250 m. Not one frame over 33 ms on the machine for which *Medium* is meant.
- God is never shown.

## The four

**The king's bedchamber.** Dusk falls on the wall, whatever the hour. The camera goes low over the grass along footprints, each as long as you are, and comes up at the gate as the horns on the crown begin to sound, one after another. Dust runs from the stones: a step. Another, nearer. Between the bars a brazier is there, and then a hand as large as a man closes over it, and it is dark. The bars rise. *"Behold, his bedstead was a bedstead of iron."* You go in.
**Og:** he sits on the bed with his back to you. He sets one foot down and the shields fall from the wall. He takes the bedpost out of its socket as one draws a sword.

**The house of veils.** Wind, and then none. A hundred veils hang still. They breathe in, and on each stands the shape of somebody. They breathe out: nobody. The camera goes through them, each a little darker, one shape is always one veil further on. The last falls by itself, and there is the forecourt, empty, and a shadow on the floor with nobody to it. *"Surely the bitterness of death is past."*
**Agag:** he comes walking on the tips of his feet between two veils, bows, and when he has bowed there are three.

**The hunter's lodge.** A drum, far off. An arrow leaves a tower and the camera rides it, over the wall, through both galleries past shutters that open and eyes that open behind them, out over the gate, and it stands trembling in the post beside your head. The camera is behind you now. *"He was a mighty hunter."* The drum stops. The bars rise.
**Nimrod:** hides hang in the court. A lamp behind them throws him ten times his size upon them, drawing his bow. He cuts the lamp down.

**The first forge.** Black. A blow, and for a moment all of it stands there in sparks. Black. A blow: nearer. On the third the fire runs out of the furnace, down the channels, through hall after hall, and the camera runs before it, out under the gate, where it writes the edge of each stone. The bars glow, and part. *"An instructer of every artificer in brass and iron."*
**Tubal-cain:** he does not look up. He finishes the blade he is at, holds it to the light, breaks it over his knee, and takes the hammer.

And for the last fight: **the crooked serpent** wakes when the horn has sounded. The rings in the deep widen, all birds go up at once, the ground of the whole deep turns, and it is not the ground.

## Underneath

- `scripts/client/scene.gd`: a scene is a row of things with a time: where the camera is and what it looks at (a curve), which figure does what, doors, lights, sounds, title. The same clock for all who watch together. Written as data in `scripts/client/scenes/NAME.gd`, so another one needs no code of its own.
- The camera asks nobody's keys and goes through no wall. It gives back exactly the view that `Player` has at that moment.
- Bodies act through `Figures`, the captain with the bones he fights with.
- The host only says: who entered first, and that a captain wakes. Everything else is each machine's own.
- `tools/shot.sh OUT scene_og:6.5` shows any second of any scene, `tools/scene.sh OUT og` a strip of twelve.

## Tests

Two clients enter 5 s apart: each has their whole scene, no blow falls, the captain begins once. Skipped at every tenth of a second: the view is where it should be and keys work. Friend falls or leaves in the middle. Turned off. Joined late. Every second of every scene looked at.
