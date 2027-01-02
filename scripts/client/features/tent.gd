extends Feature
## The tent in the field: whether you wake at it, and what it says where you look at it or pitch it. Its rules are in scripts/sim/parts/tent.gd.

var names := []      ## who wakes at it, as the host has it or as you have just changed it
var _asked := 0      ## number of your last request that changes it, until the host has handled it

func hello(d: Dictionary) -> void: names = d.get("sleepers", [])
func state(d: Dictionary) -> void:
	if _asked == 0: names = d.get("sleepers", [])
## The host has handled every request up to `q`, see `Guess.caught_up`: from now on its word counts again, also when it would not have it.
func caught_up(q: int) -> void:
	if q >= _asked: _asked = 0
func mine() -> bool: return w.my_stat()[Rows.Crew.NAME] in names
## What is shown on your machine before the host has said so. `q`: the number of the request.
func wake_here(q: int) -> void:
	if Net.sim: return   # answered before this is over
	_asked = q; if not mine(): names = names + [w.my_stat()[Rows.Crew.NAME]]
## What you can do where you look at it.
func offer(b: Factory.B) -> Dictionary: return {use = "", text = "You wake here"} if mine() else {use = "tent", text = "Wake here", b = b}
func ghost_word(type: String, _at: Vector2) -> String: return "moves the tent" if Data.BUILDINGS[type].kind == "tent" and w.fac.of("tent") else ""
