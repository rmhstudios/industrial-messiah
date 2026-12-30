# True shapes: buildings are solid where their models are

**Why.** A building is one box today: its tile square up to `Data.TOP`. So one walks straight through the Tower of Babel (9 m tall, box 0.4 m), the landing flower, manna spire, seraph perch, harvester pad, chariot stop and palm catapult, stands inside the Colossus at 3 of its 27 m, and bumps into air beside the trade mast, the flowers and the Ark. What looks solid should stop and carry you, what looks open should let you through.

**Decided with the maintainer**
- Shapes are made from the models themselves in cells of 12.5 cm, behind the loading cover. A changed model brings its new shape.
- You slide along round walls, walk under arches and between pillars, step on low ledges, stand on whatever is under you. If something is built on top of you, you can still walk out. Nobody can get stuck in a building.
- Moving parts (rotors, drills, swinging arms) and thin leaves and cloth do not block.
- It holds for walking, being thrown, swimming and the camera, on the ground and on the Behemoth's back.
- Unchanged: streams, tracks, walls and doorways of rooms, vehicles, pilgrims, beasts, building rules, saves and messages.

**Approaches.** (1) From the models, as columns of solid spans in Rust: picked, right for every model and cheap to ask. (2) Boxes set by hand for 45 buildings: they drift when a model changes. (3) Exact triangles: costs more and feet snag on ornaments.

**Rules**
- A shape ends at the building's tile square. What hangs over it (at most half a metre) stays without collision, so that streams and paths beside it stay free.
- What no body can get to is filled: hollows, slits, ornaments with gaps.
- A body is a disc of 0.30 m, 1.7 m tall, and steps up 0.55 m as before.
- Whoever is inside something solid, or in a pocket among buildings that has no way out by walking and jumping, walks through everything until they stand on a free tile.
- A thin pole does not pull the camera in, a wall does.
- The host's own rules (shade, where one lies on the deck, sight) keep the boxes of `Data.TOP`.

**Left to the builder:** names, tests, which materials count as leaves and cloth, after a look at the models.
