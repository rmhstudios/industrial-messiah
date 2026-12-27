extends Feature
## The games of the day of rest: which one is on, who plays, and who wears a wreath. The rules are in scripts/sim/parts/games.gd.

var now := {}             ## {id, phase, left, spot, seeker, who} as the host told it last, {}: none
var best := {}            ## name -> seconds for the race
var wreaths := []         ## names

func hello(d: Dictionary) -> void: now = d.get("game", {}); best = d.get("best", {})
func state(d: Dictionary) -> void: wreaths = d.get("wreaths", [])
func on(m: String, d: Variant) -> bool:
	match m:
		"game": now = d[0]
		"game_end": if d[0] == "race" and d[1] and d[2] > 0.0: best[d[1][0]] = minf(d[2], best.get(d[1][0], INF))
		_: return false
	return true
func step(dt: float) -> void: if now: now.left = maxf(0.0, now.left - dt)
