extends Feature
## Who leads each house, as this machine is told: what he is after, and the traits of his that the crew has found out. The rules are in
## scripts/sim/parts/leaders.gd, what is seen of it in the window of the great houses, see features/parley.gd.

var aims: Array = []    ## of each house, "" if not told
var known: Array = []   ## of each house, the traits found out

func state(d: Dictionary) -> void: aims = d.get("aims", []).duplicate(); known = d.get("known", []).duplicate(true)
## What the leader of that house is after, a key of Data.LEADERS.aims, or "".
func after(h: int) -> String: return aims[h] if h < aims.size() else ""
func found(h: int) -> Array: return known[h] if h < known.size() else []
