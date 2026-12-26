# 18. The Multitude

**Goal.** Pilgrims are a number. Now they are people, and they do what you do.

**Approaches.** Real figures (128 rows, far too dear for hundreds), pictures that turn to you (flat up close), **a simple body with movements baked into a texture, one MultiMesh** (chosen).

## Design
**Who comes.** Each shrine houses 10, as now. Seen are as many as there are pilgrims, up to 240, limited by an option "Pilgrims" (0, 60, 120, 240). In living land, within 30 m of shrines, they stand, sit, talk, walk between shrines, and at dusk gather with lights and sing: the existing choir of the music, from where they are.

**Whom they follow.** They are impressed by what is done within 60 m of them or told of far away: a raid won 30, a champion felled 10, a parry 2, a serpent ridden 20, a rank 25 to whoever stands nearest to the shrine, called forth 25, feeding them (E at a shrine, 10 pots of manna) 15, being sold −20, scapegoat −30. It fades by half in 20 minutes. Whoever leads by 10 becomes the one they follow: up to 50 of them walk behind that player when they pass within 30 m, until 12 minutes are over, they get into a vehicle, or they walk into withered land or a fight.

**They copy.** The crowd does what its leader does, in a wave from the front to the back over 1.5 s: kneel, lie down, jump, turn, stand still, dance (sneak and stand three times), raise hands (jawbone lifted). This is the joke and the wonder of it. Nobody says who the leader is, the text never uses the word messiah for a player.

**They help.** With 10 or more behind you: your pack empties itself into the stores while you are within 80 m of them, one item per follower every 2 s, seen as people walking off with baskets.

**In danger** they run to the shrines. Raiders ignore them. They cannot be hurt, pushed off or used as a wall: you walk through and they make way.

## Engine
`native/src/crowd.rs`, `NativeCrowd`: places and movements are reckoned on each machine from the few things the host sends (leader, start, shrines, count, seed), so nothing is sent per person. Two pilgrims on two machines may stand a metre apart. 240 within 0.5 ms a frame, one draw. Body from `people.py`, about 900 corners, robes in 12 colours, movements baked by the same Rust that poses figures.

## Tests
Count follows shrines and option. Who leads: points, fading, change, leaver. Same input gives the same places in two instances. Copying delay. Goods arrive exactly. Frame cost. Pictures: 50 kneeling behind one, dusk with lights, from 3 m and from 60 m.
