extends Feature
## What a serpent that swallows does to you. Your own machine says whether you got away from its jaws, and flies you when it coughs you up.
## The rules are in scripts/sim/parts/jonah.gd.

var _jaws := []   ## [seconds until they are seen to close, serpent id, reach]

func on(m: String, d: Variant) -> bool:
	match m:
		"gulp": _jaws.append([w.ents.beat.lag, d[0], d[1]])   # as with every blow, see World.blows
		"coughed": if d[0] == w.my_id: w.player.fling(d[2], d[1])
		"swallowed", "writhe": pass   # where they are is in the snapshots, and so is what it does
		_: return false
	return true
func step(dt: float) -> void:
	for j: Array in _jaws.duplicate(): j[0] -= dt; if j[0] <= 0.0: _jaws.erase(j); _close(j[1], j[2])
## reach 0: out of a vehicle, there is no way to roll.
func _close(of: int, reach: float) -> void:
	var p := w.player; var e: Dictionary = w.ents.view.get(of, {}); if p.dead or p.below() or e.is_empty(): return
	if reach == 0.0 or p.dodge_t <= 0.0 and e.pos.distance_to(p.p2()) <= reach + 1.0: Net.send("gulped", [of])
