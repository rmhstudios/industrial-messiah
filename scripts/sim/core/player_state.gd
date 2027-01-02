extends RefCounted
## One person in the world, as the rules keep them: `Sim.P`.

var peer := 1
var name := "Worker"
var pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var anim := 0
var hp := 100.0
var pack := {}
var mine := false
var macc := 0.0
var run := false
var sneak := false
var arm := 0
var only := 0 ## the weapon in hand and what only it is doing, as their machine says it, see `Arms.byte`
var block := false
var block_t := 0.0
var dodge := 0.0
var shield := false
var shield_hp := 0.0
var hurt_t := 0.0
var vehicle := 0
var worm := 0
var greet := 0
var dead := 0.0
var deaths := 0
var parries := 0
var press := ""
var press_t := 0.0
var cd := 0.0
var heavy := 0.0
var moving := false
var inside := false
var land: float = Data.LAND.neither
## `seq`: requests handled. `stamp`: time of the last position. `steer` and on: what they steer.
var seq := 0
var stamp := 0.0
var steer := Vector3.ZERO
var steer_yaw := 0.0
var guise := PackedByteArray()
var look := 0.0
var hum := false
var place := 0 ## which of the places round the shack is theirs when they come or rise. Nobody else here has it
var asked := "" ## the name they came with, until `greeted`
## `id`: `folk_key` of their machine, never told to anybody. `heard`: Net's, ms of the last word from them.
var id := ""
var heard := 0
## `fair`: takes part in pranks, giving and taking. `out`: has said themselves that they do not. Whoever is still
## loading may be neither.
var fair := true
var out := false
## What gives them their place (`on`: an entity, or minus the peer of a friend) and which place there (`seat`). Only
## `hold` and `let_go` change them.
var on := 0
var seat := 0
var turn := 0.0 ## where the hull under them looked when their yaw and eyes were last counted from it
var deck := Vector3.ZERO ## where they are on the deck, in the frame of the hull. Counts for seat Sim.WALKS
var from := 0 ## the hull their last word about their place counted from, or 0: the ground. See Net._apply_state
var deeds := {} ## what `Sim.deed` has told them
var left := -1e9 ## when something last let go of them
## [yaw, pitch] for whoever has come back to where they were, see Passing: their own machine takes it from `welcome`
var view := []


func p2() -> Vector2:
	return Vector2(pos.x, pos.z)


## Metres to somebody else. On the deck they are counted there: while it drives or flies every machine has the hull a
## little elsewhere.
func apart(q: Sim.P) -> float:
	return (
			deck.distance_to(q.deck) if on > 0 and on == q.on and seat == Sim.WALKS and q.seat == Sim.WALKS
			else pos.distance_to(q.pos)
	)


func load() -> int:
	var n := 0
	for k in pack:
		n += pack[k]
	return n
