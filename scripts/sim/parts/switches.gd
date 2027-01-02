class_name Switches extends Part
## Single machines that somebody has switched off. They stand still, take no power and give none, until somebody wakes them.
## Who did it is kept in `Factory.rested`, on the host and on every other machine: there everybody can ask.
## All hear `rested`: [ids, who]. Nobody: they work again.

const REACH := 64.0                ## metres, as for building, and a little for the way it takes to get here

static func may(b: Factory.B) -> bool: return b.kind in Data.RESTS
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "rest": return false
	if a.size() != 2 or not (a[0] is Array or a[0] is PackedInt32Array) or not a[1] is bool or p.dead > 0.0: return true
	var now := {}   # who -> ids, as it is afterwards: whoever asked and was refused hears that, too
	for bid in Array(a[0]).slice(0, Data.CLEAR.pieces):
		var b: Factory.B = s.fac.all.get(bid) if bid is int else null; if b == null or not may(b): continue
		if Factory.gap(b, p.p2()) <= REACH and s.fac.rested.has(b.id) != a[1]: _turn(b.id, p.name if a[1] else "")
		var who: String = s.fac.rested.get(b.id, ""); if not now.has(who): now[who] = PackedInt32Array()
		now[who].append(b.id)
	for who in now: s.emit.call("rested", [now[who], who], 0)
	return true
func _turn(id_: int, who: String) -> void:
	if who == "": s.fac.rested.erase(id_)
	else: s.fac.rested[id_] = who
	s.fac.hinder(id_, "switch", 0.0 if who != "" else 1.0)
## What was wrecked or taken down can come back under its number, and then it rests as before.
func second() -> void:
	var there := {}
	for id_: int in s.fac.rested.keys():
		if s.fac.all.has(id_): s.fac.hinder(id_, "switch", 0.0); continue
		if there.is_empty(): there[0] = true; for r in s.ruins: if r.size() > 7: there[r[7]] = true
		if not there.has(id_) and not s.parts.undo.knows(id_): s.fac.rested.erase(id_)

func hello(_p: Sim.P) -> Dictionary: return {off = s.fac.rested.duplicate()} if s.fac.rested else {}
func keep() -> Dictionary: return {off = s.fac.rested.duplicate()} if s.fac.rested else {}
func take(d: Dictionary) -> void:
	for id_ in s.fac.rested.keys(): _turn(id_, "")
	if d.get("off") is Dictionary: for k in d.off: if k is int and d.off[k] is String and d.off[k] != "" and s.fac.all.has(k) and may(s.fac.all[k]): _turn(k, d.off[k].strip_escapes().left(20))
