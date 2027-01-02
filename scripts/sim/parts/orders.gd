class_name Orders extends Part
## What the crew tells its autopilots: a field and a pad for each harvester, and fields where none of them digs. Whoever sits at the wheel does as
## they like. `Sim.harvest.tick` and `Sim.crawlers.tick` ask here in every tick, so an order counts at once, whatever they are doing.

var shut := []            ## fields closed to autopilots
var of := {}              ## id of a harvester -> [its field or -1, id of its pad or 0]
var _mask := 0            ## `shut` as bits, for NativeSpice.seek

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"order": if a.size() > 2 and a[0] is int and a[1] is int and a[2] is int: _order(a[0], a[1], a[2])
		"shut": if a.size() > 1 and a[0] is int and a[1] is bool: _shut(p, a[0], a[1])
		"pilot": if a.size() > 1 and a[0] is int and a[1] is bool: _pilot(p, s.ents.get(a[0]), a[1])
		"pilots": _pilots(p)
		_: return false
	return true
## Switches the autopilot of one, from afar. Whoever sits at the wheel keeps it, only their own one do they hand over, as with the key.
func _pilot(p: Sim.P, e: Sim.Ent, on: bool) -> void:
	if not takes(e) or not s.techs.has("autopilot") or e.auto == on or e.state == "out": return
	if e.driver and (e.driver != p.peer or e.lift > 0.0): s.toast("Somebody is at the wheel" if e.driver != p.peer else "Not in the air", "bad", p.peer); return
	if e.driver: s.vehicles.leave_wheel(p)
	s.vehicles.self_drive(e, on)
## All that nobody drives, but for one with a wreck on its cable: that is somebody's work.
func _pilots(p: Sim.P) -> void:
	if not s.techs.has("autopilot"): return
	var l := s.ents.values().filter(func(e): return takes(e) and not e.auto and e.driver == 0 and e.state != "out" and not _pulls(e)); for e: Sim.Ent in l: s.vehicles.self_drive(e, true)
	if l and s.players.size() > 1: s.toast("%s put all harvesters on autopilot" % p.name)
func _pulls(e: Sim.Ent) -> bool: return s.ents.values().any(func(o): return o.kind == "wreck" and int(o.hopper) == e.id)
func _ours(erg: int) -> bool: return erg >= 0 and erg < s.claims.size() and s.claims[erg]
func _pad(id_: int) -> Factory.B: var b: Factory.B = s.fac.all.get(id_); return b if b and b.kind == "pad" else null
static func takes(e: Sim.Ent) -> bool: return e != null and e.kind == "harvester" and e.sub not in Data.LENT
func _order(who: int, erg: int, to: int) -> void:
	var e: Sim.Ent = s.ents.get(who); if not takes(e) or erg != -1 and not _ours(erg) or to != 0 and (e.sub != "" or _pad(to) == null): return
	if erg < 0 and to == 0: of.erase(who)
	else: of[who] = [erg, to]
func _shut(p: Sim.P, erg: int, on: bool) -> void:
	if not _ours(erg) or on == (erg in shut): return
	if on: shut.append(erg)
	else: shut.erase(erg)
	_count(); if s.players.size() > 1: s.toast("%s %s %s to harvesters" % [p.name, "closed" if on else "opened", Data.ERGS[erg].name])
func _count() -> void: _mask = 0; for i in shut: _mask |= 1 << i

# ---------------------------------------------------------------- what an autopilot asks
func field(e: Sim.Ent) -> int: return of[e.id][0] if e.auto and of.has(e.id) else -1
## The only pad it unloads at, or null: any. While that one is switched off, any will do.
func pad(e: Sim.Ent) -> Factory.B: return _pad(of[e.id][1]) if e.auto and of.has(e.id) and of[e.id][1] and not s.fac.rested.has(of[e.id][1]) else null
## Does an order say where it digs?
func binds(e: Sim.Ent) -> bool: return e.auto and (_mask != 0 or field(e) >= 0)
## May it dig there? Outside of all fields there is nothing to forbid.
func may(e: Sim.Ent, at: Vector2) -> bool:
	if not binds(e): return true
	var f := s.spice.erg_at(at); var own := field(e); return f < 0 or not f in shut and (own < 0 or f == own)
## The cell to dig next, rather not where others are at work. -1: there is none.
func seek(e: Sim.Ent, avoid: Array) -> int:
	var closed := _mask if e.auto else 0; var k := s.spice.seek(e.pos, avoid, field(e), closed); return k if k >= 0 else s.spice.seek(e.pos, [], field(e), closed)
func why(e: Sim.Ent) -> String: var r := halt(field(e), shut if e.auto else [], range(s.claims.size()).filter(func(i): return s.claims[i] and s.spice.bears(i))); return r if r else "No manna left on your fields"
## Why one finds nothing to dig, as far as an order is to blame, else "". ours: the fields the crew has. The hud asks the same.
static func halt(own: int, closed: Array, ours: Array) -> String:
	if own >= 0: return "Its field is closed" if own in closed else "No manna left on its field"
	if closed.is_empty(): return ""
	return "All your fields are closed" if ours.all(func(i): return i in closed) else "No manna left on your open fields"

# ---------------------------------------------------------------- what is kept
func second() -> void:
	for k: int in of.keys():
		if of[k][1] and _pad(of[k][1]) == null: of[k][1] = 0   # taken down: any pad will do again
		if not takes(s.ents.get(k)) or of[k] == [-1, 0]: of.erase(k)
func state() -> Dictionary: return keep()
func keep() -> Dictionary:
	var r := {}; if shut: r.shut = shut.duplicate()
	if of: r.of = of.duplicate(true)
	return r
func take(d: Dictionary) -> void:
	shut = []; of = {}; if d.get("shut") is Array: for i in d.shut: if i is int and _ours(i) and not i in shut: shut.append(i)
	_count(); if d.get("of") is Dictionary: for k in d.of: var q = d.of[k]; if k is int and q is Array and q.size() == 2 and q[0] is int and q[1] is int: _order(k, q[0], q[1])
