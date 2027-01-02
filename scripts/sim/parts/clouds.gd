class_name Clouds extends Part
## The clouds that Jacob's ladder leads to: bolts for the brazen rods, and what the golden pots gather. The islands are native/src/clouds.rs, where what
## may stand is `Factory._cloudy`, how one moves there and what one sees is in scripts/client/features/clouds.gd. Nothing of it is saved but the buildings.

const D := Data.CLOUD
var _next := 0.0                       ## seconds until the next bolt
var _full := {}                        ## id of a rod -> seconds it is still charged

func tick(dt: float) -> void:
	var rods := s.fac.of("rod"); if rods.is_empty(): _full = {}; return
	for eid: int in _full.keys(): _full[eid] -= dt; if _full[eid] <= 0.0 or not s.fac.all.has(eid): _full.erase(eid)
	_next = minf(_next, _wait()) - dt; if _next > 0.0: return
	_next = _wait(); var to: Factory.B = rods[0]; for b: Factory.B in rods: if _full.get(b.id, 0.0) < _full.get(to.id, 0.0): to = b   # the emptiest
	_full[to.id] = D.charge; s.fac.nat.strike(to.id, D.charge); s.emit.call("bolt", [to.id], 0)
func _wait() -> float: return D.storm if s.storm > 0.0 else D.bolt
## What pots gathered is taken from no field, but it counts for the rank like any other manna.
func second() -> void:
	var n := s.fac.nat.take_skimmed(); if n > 0: s.spice.nat.extracted += n; s.stats.extracted = s.spice.extracted
## Which rods shine, for whoever comes.
func hello(_p: Sim.P) -> Dictionary: return {full = _full.duplicate()} if _full else {}
func heard(what: String, who: String, data: Array) -> void: if what == "built" and data and data[0] == "jacob": s.happen("ladder", who)
