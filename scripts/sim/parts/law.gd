class_name Law extends Part
## The ten commandments: rules the crew carves and the factory keeps, as long as the tables of stone stand. See docs/designs/2026-12-31-ten-commandments-design.md.

const D := Data.LAW
const WHEN := ["over", "under", "power", "night", "raid"]   ## the first two name a good and an amount
const ACTS := ["make", "rest", "give"]                    ## what is aimed at: a recipe, a type of machine, a good
var laws: Array = []               ## [id, rule, who carved it], the first carved first. A rule is [when, good or "", amount or 0, act, aim]
var on: Array = []                 ## ids of those that apply right now, the last one to come last
var _next := 1                     ## the id of the next one
var _held := {}                    ## id of one that applies -> [seconds it has, share of its machines that were at work when it came]
var _still := {}                   ## id of a machine that stands -> id of the commandment by which it does

static func numeral(i: int) -> String: return ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][i]
static func goods(item: String) -> String: return D.many.get(item, Data.ITEMS[item].name.to_lower())
static func when_says(r: Array) -> String:
	match r[0]:
		"power": return "When power is short"
		"night": return "When it is night"
		"raid": return "When a raid cometh"
	return "When %s %s %s %s" % [goods(r[1]), "are" if D.many.has(r[1]) else "is", r[0], Data.fmt(r[2])]
static func act_says(r: Array) -> String:
	match r[3]:
		"make": return "thou shalt not make " + goods(Data.RECIPES[r[4]].output.keys()[0])
		"rest": return "thou shalt rest the " + D.rest[r[4]]
	return "thou shalt not give out " + goods(r[4])
static func says(r: Array) -> String: return when_says(r) + ", " + act_says(r)
## Recipes that may be forbidden. Another way to the same good (`of`) goes by the usual one: who shall not make gearsets shall not cast them either. What grows is not made.
static func makes() -> Array: return Data.RECIPES.keys().filter(func(k): return Data.BUILDINGS[Data.RECIPES[k].machine].kind == "crafter" and Data.RECIPES[k].machine not in D.fed and not Data.RECIPES[k].has("of"))
## Is this a rule? It comes from other machines and out of saves. The keys of `Data` are StringNames, and `plain` makes words of them.
static func sound(r: Variant) -> bool:
	if not r is Array or r.size() != 5 or not r[2] is int or not [0, 1, 3, 4].all(func(i): return r[i] is String or r[i] is StringName): return false
	var counts: bool = r[0] in ["over", "under"]; if counts and (not Data.ITEMS.has(r[1]) or r[2] < 0 or r[2] > D.top): return false
	if not counts and (r[0] not in WHEN or r[1] != "" or r[2] != 0): return false
	match r[3]:
		"make": return r[4] in makes()
		"rest": return D.rest.has(r[4])
		"give": return Data.ITEMS.has(r[4])
	return false
static func plain(r: Array) -> Array: return [str(r[0]), str(r[1]), r[2], str(r[3]), str(r[4])]
## Whether a rule is about this machine. Host and clients ask the same.
static func aims(r: Array, b: Factory.B) -> bool:
	match r[3]:
		"make": return b.kind == "crafter" and b.recipe != "" and str(Data.RECIPES[b.recipe].get("of", b.recipe)) == r[4]
		"rest": return b.type == r[4]
	return b.kind == "port" and b.filter == r[4]

# ---------------------------------------------------------------- carving
func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"law_carve": if a.size() == 2 and a[0] is int and sound(a[1]) and s.economy.station_for(p, "law"): _carve(p, a[0], plain(a[1]))
		"law_break": if a.size() == 1 and a[0] is int and s.economy.station_for(p, "law"): _break(p, a[0])
		_: return false
	return true
func place(law: int) -> int:
	for i in laws.size(): if laws[i][0] == law: return i
	return -1
func _carve(p: Sim.P, law: int, r: Array) -> void:
	var i := place(law); if law != 0 and i < 0: s.toast("That commandment is gone", "bad", p.peer); return
	if i >= 0 and laws[i][1] == r: return
	if laws.any(func(l): return l[1] == r): s.toast("That is written already", "bad", p.peer)
	elif i < 0 and laws.size() >= D.most: s.toast("There is no room for another", "bad", p.peer)
	else:
		if i < 0: i = laws.size(); laws.append([_next, r, p.name]); _next += 1
		else: _lift(law); laws[i] = [law, r, p.name]   # other words: it has yet to be seen whether they apply
		_told(p, "carved", i); s.happen("commanded", p.name, [act_says(r)])
func _break(p: Sim.P, law: int) -> void:
	var i := place(law); if i < 0: return
	_lift(law); laws.remove_at(i); _told(p, "broke", i)
func _told(p: Sim.P, did: String, i: int) -> void:
	_stop(); _tell(); if s.players.size() > 1: s.toast("%s %s commandment %s" % [p.name, did, numeral(i)])
func _tell() -> void: s.emit.call("law", [laws.duplicate(true), on.duplicate()], 0)

# ---------------------------------------------------------------- keeping them
## On the seventh day all stands and nobody counts power, so it stays as it was.
func second() -> void:
	if laws.is_empty() or s.mod("streams") <= 0.0: return
	var was := on.duplicate(); for law in _held: _held[law][0] += 1.0
	if s.fac.count.get("law", 0) == 0: on = []; _held = {}
	else:
		for l in laws:
			if l[1][0] == "power": continue
			if _applies(l[1]): _begin(l[0], 1.0)
			elif _free(l[0]): _lift(l[0])
		_power()
	_stop(); if on != was: _tell()
func _applies(r: Array) -> bool:
	match r[0]:
		"over": return s.storage.get(r[1], 0) > r[2]
		"under": return s.storage.get(r[1], 0) < r[2]
		"night": return s.clock < 0.25 or s.clock >= 0.75
		"raid": return not s.raid.is_empty()
	return false
func _begin(law: int, share: float) -> void: if law not in on: on.append(law); _held[law] = [0.0, share]
func _lift(law: int) -> void: on.erase(law); _held.erase(law)
func _free(law: int) -> bool: return _held.has(law) and _held[law][0] >= D.hold
## One a second comes while power is short, the first carved first. The last to come goes first, and only when there is power for all that it lets go.
func _power() -> void:
	if s.fac.gen < s.fac.draw - 0.01:
		for l in laws:
			if l[1][0] != "power" or l[0] in on: continue
			var new := _meant(l[1]).filter(func(b: Factory.B): return not _still.has(b.id)); if new.is_empty(): continue
			_begin(l[0], float(new.filter(func(b: Factory.B): return b.active).size()) / new.size()); return
		return
	for i in range(on.size() - 1, -1, -1):
		var law: int = on[i]; if laws[place(law)][1][0] != "power": continue
		if _free(law) and s.fac.gen >= s.fac.draw + _need(law): _lift(law)
		return
## The power that its machines will ask for again. One that waits for goods asks for a fifth.
func _need(law: int) -> float:
	var n := 0.0; for k in _still: if _still[k] == law and s.fac.all.has(k) and not s.fac.rested.has(k): n -= minf(0.0, s.fac.all[k].def.power)
	return n * (0.2 + 0.8 * _held[law][1]) * s.mod("draw")
func _meant(r: Array) -> Array: return s.fac.of({make = "crafter", give = "port"}.get(r[3], r[4])).filter(func(b): return aims(r, b))
## Stops what has to stand, and lets the rest go. The first one in `on` that is about a machine has it.
func _stop() -> void:
	var now := {}; for law in on: for b: Factory.B in _meant(laws[place(law)][1]): if not now.has(b.id): now[b.id] = law
	for k in _still: if not now.has(k): s.fac.hinder(k, "law", 1.0)
	for k in now: if not s.fac.slowed(k, "law"): s.fac.hinder(k, "law", 0.0)
	_still = now

# ---------------------------------------------------------------- told and kept
func hello(_p: Sim.P) -> Dictionary: return {laws = laws.duplicate(true), on = on.duplicate()}
func keep() -> Dictionary: return {laws = laws.duplicate(true)} if laws else {}
func take(d: Dictionary) -> void:
	laws = []; on = []; _held = {}; _next = 1; _stop(); if not d.get("laws") is Array: return
	for l in d.laws:
		if laws.size() >= D.most or not l is Array or l.size() != 3 or not l[0] is int or l[0] < 1 or place(l[0]) >= 0 or not sound(l[1]) or not l[2] is String or laws.any(func(o): return o[1] == plain(l[1])): continue
		laws.append([l[0], plain(l[1]), l[2].strip_escapes().left(20)]); _next = maxi(_next, l[0] + 1)
## They go along, and sleep until tables stand over there.
func follow(old: Part) -> void: take(old.keep())
