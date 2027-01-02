class_name Callings extends Part
## What everybody is best at: smith, shepherd, watchman, scribe, farmer or pilot. One calling at a time, it grows with what they do, and what was learned
## stays when they take up another one at a bed. The numbers and words are `Data.CALLINGS`, `Data.GIFTS` and `Data.CALLING`.

const C := Data.CALLING
var folk := {}                     ## `Pins.key` of somebody -> {now: their calling or "", had: calling -> how much they have learned of it}
var _room := {}                    ## peer -> how much they can learn right now, see `C.pace`
var _calm := {}                    ## `Pins.key` -> `Sim.time` from which on they can calm the next serpent
var _way := {}                     ## peer -> [what they drove a second ago, where]
var _new := {}                     ## peers whose own numbers have changed since they were told
var _here := {}                    ## peer -> seconds without a calling, until they are told that there are any

# ---------------------------------------------------------------- shared with the client
static func grade(amount: float) -> int: return C.steps.filter(func(n): return amount >= n).size()
static func numeral(k: String, amount: float) -> String: return Data.CALLINGS[k].name + " " + ["I", "II", "III"][grade(amount) - 1]
## What a gift is worth to somebody of that calling, or what everybody else has instead.
static func worth(current: String, amount: float, boon: String) -> float:
	var i: int = Data.CALLINGS[current].gifts.find(boon) if current != "" else -1; return float(Data.GIFTS[boon][0 if i >= 0 and grade(amount) > i else 1])
static func says(boon: String) -> String: var g: Array = Data.GIFTS[boon]; return g[2] % int(g[0]) if "%d" in g[2] else g[2]
## Can this one be calmed? Not one that carries people, that hunts a lure, that has swallowed somebody, or the old one.
static func calms(sub: String, state_: String) -> bool: return sub == "" and state_ in ["approach", "circle"]

# ---------------------------------------------------------------- who is what
func now(p: Sim.P) -> String: return folk.get(Pins.key(p), {}).get("now", "") if p else ""
func had(p: Sim.P, k: String) -> float: return folk.get(Pins.key(p), {}).get("had", {}).get(k, 0.0) if p else 0.0
func gift(p: Sim.P, what: String) -> float: var k := now(p); return worth(k, had(p, k), what)
func named(who: String) -> Sim.P:
	for p: Sim.P in s.players.values(): if p.name == who: return p
	return null

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"calling": if a.size() == 1 and (a[0] is String or a[0] is StringName) and Data.CALLINGS.has(a[0]): _take_up(p, str(a[0]))
		"calm": if a.size() == 1 and a[0] is int: _soothe(p, s.ents.get(a[0]))
		_: return false
	return true
## The first one anywhere, another one only at a bed.
func _take_up(p: Sim.P, k: String) -> void:
	var was := now(p)
	if was != k and p.dead <= 0.0:
		if was != "" and not by_bed(p): s.toast("Change your calling at a bed", "bad", p.peer)
		else:
			var q: Dictionary = folk.get_or_add(Pins.key(p), {now = "", had = {}}); q.now = k; _here.erase(p.peer); _tell_all()
			if s.players.size() > 1: s.toast("%s is a %s now" % [p.name, String(Data.CALLINGS[k].name).to_lower()])
	_tell(p)   # also after a no: their machine shows it as done
func by_bed(p: Sim.P) -> bool:
	var far: float = C.bed + (4.0 if s.trust else 0.0)
	return s.fac.of("bed").any(func(b): return b.center().distance_to(p.p2()) <= far) or p.seat == Sim.WALKS and s.parts.village.bed_by(p.deck, far)
func _soothe(p: Sim.P, e: Sim.Ent) -> void:
	var far := gift(p, "calm"); if far <= 0.0 or p.dead > 0.0: return
	if e and e.kind == "worm" and calms(e.sub, e.state) and e.home == 0 and not s.parts.jonah.full(e.id) and s.time >= _calm.get(Pins.key(p), -INF) - 1.0 and e.pos.distance_to(p.p2()) <= far + (25.0 if s.trust else 0.0):
		e.state = "leave"; e.t = 0.0; e.rogue = false; _calm[Pins.key(p)] = s.time + gift(p, "lull"); learn(p, "shepherd", 10.0)
		var n := s.economy.deposit("tooth", int(gift(p, "scales"))) if gift(p, "scales") > 0.0 else 0; if n: s.parts.brood.shed(e)
		s.emit.call("calmed", [e.id, p.peer], 0); s.toast("%s calmed the serpent" % p.name + (". It left %d scales" % n if n else ""), "good")
	elif e and e.home != 0: s.toast("It follows a lure and cannot be calmed", "bad", p.peer)
	_tell(p)

# ---------------------------------------------------------------- learning
## Only what belongs to their calling teaches them, and no more in a while than `C.pace` allows.
func learn(p: Sim.P, k: String, n: float) -> void:
	if p == null or now(p) != k: return
	n = minf(n, _room.get(p.peer, C.bank)); var q: Dictionary = folk[Pins.key(p)].had; var was: float = q.get(k, 0.0); var to := minf(was + n, C.steps[-1]); if to <= was: return
	_room[p.peer] = _room.get(p.peer, C.bank) - n; q[k] = to; _new[p.peer] = true
	if grade(to) > grade(was): s.toast("%s: %s" % [numeral(k, to), says(Data.CALLINGS[k].gifts[grade(to) - 1]).to_lower()], "good", p.peer); _tell_all()
func heard(what: String, who: String, data: Array) -> void:
	if what == "raid_won": for p: Sim.P in s.players.values(): learn(p, "watchman", C.teach.raid_won)
	if not C.teach.has(what) or who == "": return
	var n: float = C.teach[what]; var p := named(who); var k := now(p)
	match what:
		"built": if data.size() > 1: learn(p, "scribe", data[1] * n * 0.1)   # so many pieces of a tablet
		else: learn(p, "smith", n)
		"raised": learn(p, "smith", n * data[0])
		_: if what in Data.CALLINGS.get(k, {}).get("hears", []): learn(p, k, n)
func second() -> void:
	_tell_all()   # somebody may have left
	for p: Sim.P in s.players.values():
		_room[p.peer] = minf(C.bank, _room.get(p.peer, C.bank) + C.pace / 60.0)
		if now(p) == "": _hint(p); continue
		if p.dead > 0.0: continue
		var forge := gift(p, "forge"); if forge > 0.0 and p.vehicle == 0: s.defence.balm(p.p2(), forge, 1.0)
		_drives(p)
		if _new.erase(p.peer): _tell(p)
func _hint(p: Sim.P) -> void:
	if s.level < 1 or s.calm() or _here.get(p.peer, 0) > C.hint: return
	_here[p.peer] = _here.get(p.peer, 0) + 1; if _here[p.peer] > C.hint: s.toast("You can choose a calling in the Journal", "faith", p.peer)
func _drives(p: Sim.P) -> void:
	var e: Sim.Ent = s.ents.get(p.vehicle); if e == null or e.sub in Data.LENT: _way.erase(p.peer); return
	var was: Array = _way.get(p.peer, [0]); _way[p.peer] = [e.id, e.pos]; if was[0] != e.id: return
	learn(p, "pilot", minf(e.pos.distance_to(was[1]), 100.0) / C.metres + (C.digs if e.dig else 0.0))

# ---------------------------------------------------------------- what the rules ask
## Where the watchmen stand by whom eyes strike harder.
func posts() -> Array: return s.players.values().filter(func(p): return p.dead <= 0.0 and gift(p, "eyes") > 1.0).map(func(p): return p.p2())
static func watched(at: Vector2, by: Array) -> float: return Data.GIFTS.eyes[0] if by.any(func(q): return at.distance_to(q) <= C.post) else 1.0
## What the one at the wheel of an ordinary harvester does for it.
func wheel(e: Sim.Ent, what: String) -> float: return gift(s.players.get(e.driver), what) if e.driver and e.sub == "" else 1.0

# ---------------------------------------------------------------- told and kept
func left(p: Sim.P) -> void:
	for d: Dictionary in [_room, _way, _new, _here]: d.erase(p.peer)
func joined(_p: Sim.P) -> void: _tell_all()
func _mine(p: Sim.P) -> Array: var q: Dictionary = folk.get(Pins.key(p), {}); return [q.get("now", ""), q.get("had", {}).duplicate(), maxf(0.0, _calm.get(Pins.key(p), 0.0) - s.time)]
func _tell(p: Sim.P) -> void: s.emit.call("calling", _mine(p), p.peer)
## Peer -> [calling, how far]: what everybody may know of the others.
func crew() -> Dictionary:
	var r := {}; for p: Sim.P in s.players.values(): var k := now(p); if k != "": r[p.peer] = [k, grade(had(p, k))]
	return r
func _tell_all() -> void: var r := crew(); if r != _said: _said = r; s.emit.call("callings", r, 0)
var _said := {}
func hello(p: Sim.P) -> Dictionary: return {mine = _mine(p), crew = crew()}
func keep() -> Dictionary: return {folk = folk.duplicate(true)} if folk else {}
func take(d: Dictionary) -> void:
	folk = {}; if not d.get("folk") is Dictionary: return
	for id_ in d.folk:
		var q: Variant = d.folk[id_]; if not id_ is String or id_.length() > 40 or not q is Dictionary or folk.size() >= C.most or not q.get("now") is String or not Data.CALLINGS.has(q.now): continue
		var h := {}; if q.get("had") is Dictionary: for k in q.had: if k is String and Data.CALLINGS.has(k): h[k] = Passing.num(q.had[k], 0.0, C.steps[-1], 0.0)
		folk[id_] = {now = q.now, had = h}
func follow(old: Part) -> void: folk = old.folk.duplicate(true)
