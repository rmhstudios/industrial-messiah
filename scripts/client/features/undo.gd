extends Feature
## What is seen of the part `undo`: your own deeds as the host last told them, so that the newest can be taken back before the line has answered.

var deeds: Array = []      ## [kind, ids that would go, reach], the newest last
var asked := 0             ## number of your last request that does something one can take back, see Guess
var _seen := 0             ## the request the host had handled when it told of `deeds`
var _out: Array = []       ## numbers of your undos that it has not answered
var _kept := {}            ## number -> rows of what was taken from your sight, for when the host keeps it after all

func on(m: String, d: Variant) -> bool:
	if m == "cleared": _restore(d[0], d[1]); return true
	if m != "undo": return false
	_seen = d[0]; deeds = d[1].duplicate()
	if d[2] != null:
		for q in _out: if q == d[0]: _restore(q, d[2]); w.feature("moving").refused(q)
	_out = _out.filter(func(q): return q > d[0]); for i in _out.size(): deeds.pop_back()
	return true
func command(a: String) -> bool:
	if a != "undo": return false
	var p := w.player; if p.dead or p.decked() or w.playing(): return true
	if Net.sim: deeds = Net.sim.parts.undo.summary(w.my_id)
	if (Net.sim != null or _fresh()) and deeds:
		p.tools.gesture(Figures.PLACE); if deeds[-1][0] != "built": Sfx.play("unbuild", p.pos)   # what goes makes its own noise
	w.guess.act("undo"); w.hud.refresh(); return true
## Whether what was last told still is your newest: not while something you did since is on its way, and a tablet may be.
func _fresh() -> bool: return asked <= maxi(_seen, w.my_stat()[Rows.Crew.SEQ]) and w.feature("tablets").asked.is_empty()
## For Guess, on the machine of a guest: request `q` takes back the newest deed.
func guess(q: int) -> void:
	_out.append(q); if not _fresh() or deeds.is_empty(): return
	var d: Array = deeds.pop_back(); var at := w.player.p2()
	if d[0] == "moved": if d[1]: w.feature("moving").put(q, d[1]); return
	if d[0] == "tablet": w.feature("tablets").back_left = 0.0; return
	if d[1].any(func(bid): var o: Factory.B = w.fac.all.get(bid); return o != null and o.center().distance_to(at) > d[2] + Undo.SLACK): return
	var rows := []; var ids: Array = d[1].duplicate(); ids.reverse()
	for bid in ids:
		var b: Factory.B = w.fac.all.get(bid)
		if b == null or b.type in ["hub", "hatch"] or Undo.held(w.fac, b) != "" or b.type == "track" and w.fac.rails.over(b.pos.x, b.pos.y): continue
		rows.append(_row(b)); w.guess.spend(q, w.back(Factory.worth(b, w.covenant)), 0.0, -1); w.guess.forget_built(q, b)
	if rows: _kept[q] = rows
## The same for a whole area that comes down. One noise for all of it.
func guess_clear(q: int, ids: Array) -> void:
	var rows := []; var back := {}
	for bid in ids:
		var b: Factory.B = w.fac.all.get(bid); if b == null: continue
		if rows.is_empty(): Sfx.play("unbuild", w.terrain.at(b.center()))
		rows.append(_row(b)); var c: Dictionary = w.back(Factory.worth(b, w.covenant)); for k in c: back[k] = back.get(k, 0) + c[k]
		w.gone(bid, false, true)
	if rows: _kept[q] = rows; w.guess.spend(q, back, 0.0, -1)
static func _row(b: Factory.B) -> Array: return [b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter, b.tier]
## The host's word on undo `q`: what it did not take stands again.
func _restore(q: int, gone: Array) -> void:
	var rows: Array = _kept.get(q, []); _kept.erase(q); rows.reverse()
	for r in rows:
		if r[0] in gone or w.fac.all.has(r[0]): continue
		w.placed(r.slice(0, 7), false); if r[7] > 1: w.feature("trowel").fit(r[0], r[7], false)
## The line at the bottom while you build, dismantle or hold the trowel.
func hinted(t: String) -> String:
	if deeds.is_empty() or w.player.decked(): return t
	var l := t.split("\n"); l[0] += "     {undo} undo"; return "\n".join(l)
