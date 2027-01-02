extends Feature
## Why each house thinks of the crew what it does, as this machine is told. The rules are in scripts/sim/parts/opinions.gd, what is seen of it
## in the window of the great houses, see features/parley.gd.

var why: Array = []   ## of each house [[key of Wrath.WHY, points, minutes until it is gone], ...], the weightiest first, or []

func state(d: Dictionary) -> void: why = d.get("why", []).duplicate(true)
func reasons(h: int) -> Array: return why[h] if h < why.size() else []
