<!-- from: scripts/client/player.gd native/src/gait.rs Data.GAIT Data.SWIM scripts/client/depths.gd -->
# Moving fast

Walking is 4.6 m/s, running 8.2 m/s. Everything above that you win by how you move, and there is no limit to it. What you win you keep until your feet stay on the ground, or until you hit something.

## Hops

1. Run and hold **Space**. You hop again each time you land, and lose no speed.
2. In the air hold **A** or **D**, let go of W, and turn the view to the same side. A good turn wins about 1 m/s.

W in the air wins nothing. S brakes. If you let go of Space and stay down, the ground takes the extra speed off within a second. Wading in more than 0.25 m of water ends it at once. In [deep water](#swimming) you keep it longer.

## Stamina

You have 3 charges, and one comes back every 4.5 seconds. Three marks over your health show them while one is missing.

| Move | Costs |
|---|---|
| [Dash](#dash), on the ground, in the air or in the water | 1 |
| [Second jump](#second-jump) | 1 |
| Jump out of a dash | 1 more |
| [Jump off a wall](#along-walls) you do not run along | the first before you land nothing, each further one ½ |
| Hops, slides, running along walls, climbing up ledges | nothing |

## Dash

**Ctrl** throws you 8 m the way you are walking, or backwards if you stand still.

- On the ground you go 14.7 m/s, in the air 17 m/s, or as fast as you were if that was more. Nothing hits you for the first 0.42 seconds.
- It works in the air too, once before you land.
- Press Space during a dash and you jump out of it with 85 % of its speed. If you only keep Space held, you dash to the end and then hop.
- While you build, take down or hold the trowel, you dash when you let go of Ctrl, so that Ctrl + Z does not throw you.

## Second jump

Press **Space** again in the air, once before you land. Two jumps take you 2.4 m high, one takes you 1.2 m. Beside a wall you jump off the wall instead.

## Slide

Hold **C** while you are faster than 6 m/s. A slide gives you a push of 2 m/s, at most every 1.5 seconds and not beyond 11 m/s. Downhill you get faster all the way, uphill it ends soon. Jump out of it and you take the speed along. Below 4 m/s you are on [broken steps](serpents.md) again.

## In a stream

A [stream](factory.md#streams) takes you along: 2 m/s, a fast one 5 m/s, a rushing one 10 m/s. Hold **C** and it moves you at only a tenth of that, so you can work there or walk against any of them. In a slide nothing holds you. A river takes you along whether you crouch or not.

## Gliding along steep slopes

A slope too steep to stand on carries you if you come fast or out of the air. Hold the key **towards** the slope, A if it is on your left, D if it is on your right, and look where you want to go. Let go of the key and you sink faster and win speed. Jump off, or glide over the edge and fly on.

Slowly on foot you can still climb every slope.

## Along walls

1. Jump at a cliff, a wall or a tall building at an angle, faster than 5 m/s along it.
2. Keep W held. You run along it for 1.75 seconds, the first 0.8 of them without sinking.
3. Press Space to jump off, away from the wall and up.

After that you need another wall, or the ground: the same one does not hold you twice in one flight. You can also jump off a wall without running along it. The first time before you land is free, each further one costs half a charge of [stamina](#stamina).

## Up ledges

Jump at anything between 0.55 and 2.4 m high and you climb onto it, with the speed you had. In the air hold Space towards the edge. The top needs room for you.

## Swimming

Where the water is deeper than 1.25 m you swim. Nobody drowns. To get across with dry feet, [part the waters](wonders.md#part-the-waters).

- **On top** you swim at 3.6 m/s, and at 5 m/s with **Shift**. Speed you bring along wears off slowly, so a dash, a slide or a leap from a cord carries you far out. A river takes you along.
- **C** dives, **Space** brings you up. Under water you swim where you look, up and down as well. Without a key you slowly rise.
- **Space at the surface** leaps out of the water with the speed you have. Rise with Shift held and you shoot out by yourself. Coming down you are in the water for a quarter of a second before the next leap, and it slows you. Press Space on the way in and you leap as soon as you can.
- **Ctrl** dashes about 5 m in the water, for one charge of [stamina](#stamina). Under water it goes where you look.
- **Falling in** does no harm. The faster you fall, the deeper you go under.
- **Getting out:** swim to a shallow bank and you stand up. At an edge up to about 1.2 m over the water, swim towards it and press Space.

Under water you see about 20 m far, less at night, further down and in a [river of blood](plagues.md). Sounds are dull there, your friends' voices are not. From the bank a diver is a dark shade in the water.

Your hands are busy: no sword, tool or building. You can still take hold of a [scarlet cord](scarlet-cords.md) and pick up a friend who has fallen. Whoever falls in deep water floats at the top.

[Raiders](raids.md#what-raiders-go-for) do not follow or strike you while you swim.

In the [flood](flood.md) you stay on top: no diving, leaping or dashing.

## When you cannot

You only walk, jump and climb while both your hands are full, while a friend holds you, below 25 water, and under the curse *Sweat of thy face*. In the water you then stay on top and swim at 3.6 m/s.

[Serpents](serpents.md) hear every fast foot on open ground, also between two hops and in a slide. They do not hear you on a wall, on a steep slope, on a [scarlet cord](scarlet-cords.md) or while you swim.
