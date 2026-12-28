extends Feature
## Frogs, locusts, darkness and blood as the host knows them. The rules are in scripts/sim/parts/plagues.gd, the numbers are `Data.PLAGUE`.

var seen := {}            ## what the part says, see its `state`
var _stand := {}          ## streams that stand for a frog

func _ready() -> void: w.builds.changed.connect(_built)
func hello(d: Dictionary) -> void: _frogs(d.get("frogs", [])); state(d)
func state(d: Dictionary) -> void: seen = d; w.fac.horn_anywhere = d.get("kind", "") == "locusts" and d.on
func on(m: String, d: Variant) -> bool:
	match m:
		"plague", "locusts": pass   # nothing to show yet
		"frogs": _frogs(d)
		_: return false
	return true
func _frogs(l: Array) -> void:
	var on_ := {}; for f: Array in l: if f[1]: on_[f[1]] = true
	for id: int in _stand: if not on_.has(id): w.builds.hinder(id, "frogs", 1.0)
	for id: int in on_: if not _stand.has(id): w.builds.hinder(id, "frogs", 0.0)
	_stand = on_
## A stream came back or was replaced, and the host has a frog on it.
func _built(b: Factory.B, there: bool) -> void: if there and _stand.has(b.id): w.builds.hinder(b.id, "frogs", 0.0)
