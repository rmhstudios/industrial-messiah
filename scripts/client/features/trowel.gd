extends Feature
## What is seen of the part `trowel`: a building becomes another tier of itself where it stands.

func hello(d: Dictionary) -> void:
	var t: Dictionary = d.get("tiers", {}); for id in t: _fit(id, t[id], false)
func on(m: String, d: Variant) -> bool:
	if m != "raised": return false
	for q in d[0]: _fit(q[0], q[1], true)
	return true
## `to` as in Tiers.at. Its view is made anew: a stream has another model, everything else other marks.
func _fit(id: int, to: int, loud: bool) -> void:
	var b: Factory.B = w.fac.all.get(id); if b == null or Tiers.at(b.type, b.tier) == to: return
	w.builds.removed(b, true); w.fac.refit(b, to); w.builds.added(b, true); w.builds.around(b.pos, b.size); if not loud: return
	var c := w.terrain.at(b.center()); if c.distance_to(w.player.pos) < 150.0: w.fx.burst("land", c); Sfx.play("build", c, 0.6 + b.size * 0.1)
