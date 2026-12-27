extends Feature
## The day of rest: how long it still lasts, and for how many days its blessing does. The rules are in scripts/sim/parts/sabbath.gd.

var rest := 0.0           ## seconds, 0 on any working day
var days := 0             ## until the blessing ends

func state(d: Dictionary) -> void: rest = d.get("rest", 0.0); days = d.get("days", 0)
