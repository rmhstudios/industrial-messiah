class_name Envoys extends Part
## Envoys of the crew at the courts of the houses, each on one job that takes a while: he wins the house over, spies on its leader or sets it against another. And the debts,
## what a house owes the crew: earned by a secret that a spy finds and by a fight won with the crew's help, spent in a bargain or on a demand. The numbers are in Data.ENVOYS,
## the screen is the feature of the same name. No mast is needed for any of it.

const D := Data.ENVOYS

var out := {}             ## house -> {job, foe: a house for "sow", else -1, left: seconds, 0: the claim waits to be made, caught: what is left when he is found out, 0: never}
var owed := [0, 0, 0, 0]  ## debts of each house, 0 to D.owed
var still := false        ## for tests that count in plain numbers: no envoy gets anywhere
var rigged := -1.0        ## for tests: what the next throws are, 0 to 1. -1: the dice
var _rng := RandomNumberGenerator.new()   ## its own, so that nothing else that chance decides is changed

# ---------------------------------------------------------------- the same on host and client
## How many envoys a crew of that rank has.
static func room(level: int) -> int: return D.ranks.filter(func(r): return level >= r).size()
static func cost(level: int, mul: float) -> int: return int(maxf(10.0, snappedf(D.share * Parley.unit(level, mul), 10.0)))
## The fields of foe that house could claim. bears: the fields that the world has.
static func fields(owners: Array, house: int, foe: int, bears: Array) -> Array: return bears.filter(func(i): return Feuds.may(owners, house, foe, i))
## Why no envoy can be sent to that house on that job, in words for players, or "". c: {house, level, rep: of all four, busy: houses where one is, war, truce: seconds, raid:
## theirs is on the field, sworn: houses sworn to the crew, known: traits of its leader, owed: its debts, owners, bears, off: nobody claims anything}. foe counts for "sow" only, -1: nobody is chosen yet.
static func why_not(c: Dictionary, job: String, foe := -1) -> String:
	if c.level < D.ranks[0]: return "Envoys go out once you are a %s" % Data.PROPHECIES[D.ranks[0]].title
	if c.house in c.busy: return "Your envoy is there already"
	if c.war: return "You are at war with them"
	if c.truce > 0.0: return "No envoys during the truce for their captain"
	if c.raid: return "Not while their raid is on"
	if c.busy.size() >= room(c.level): return "All your envoys are away"
	match job:
		"court": if c.rep[c.house] >= (Data.BONDS.levels.friend - 1.0 if c.rep[Wrath.rival(c.house)] >= Data.BONDS.levels.friend else 100.0): return "They cannot think any better of you now"
		"learn": if c.known >= 2 and c.owed >= D.owed: return "You know all about him, and they owe you %d debts" % D.owed
		"sow":
			if c.off: return "No house claims anything under this covenant"
			if c.house in c.sworn: return "They are sworn to you. They claim nothing"
			if not range(4).any(func(f): return not fields(c.owners, c.house, f, c.bears).is_empty()): return "They can claim no field now"
			if foe < 0: return "Choose a house"
			if fields(c.owners, c.house, foe, c.bears).is_empty(): return "They can claim no field of that house now"
	return ""
## What this side knows of a house, for `why_not`.
func sight(house: int) -> Dictionary:
	var war: War = s.parts.war
	return {house = house, level = s.level, rep = s.rep, busy = out.keys(), sworn = s.parts.fealty.oath.keys(), war = war.at_war(house), truce = s.parts.wrath.truce[house], raid = s.raid.get("house", -1) == house and not s.parts.raids.told().is_empty(),
		known = s.parts.leaders.known(house).size(), owed = owed[house], owners = s.parts.feuds.owner, bears = range(Data.ERGS.size()).filter(s.spice.bears), off = s.mod("raids") <= 0.0 and not s.resting()}

# ---------------------------------------------------------------- debts
## That house owes the crew one more. False if it owes as much as it can.
func owe(house: int) -> bool:
	if owed[house] >= D.owed: return false
	owed[house] += 1; s.toast("The %s owes you a debt" % Data.HOUSES[house].name, "good"); return true
## One debt is used up. False if there is none.
func spend(house: int) -> bool:
	if owed[house] <= 0: return false
	owed[house] -= 1; s.parts.fealty.rise(house, "debt"); return true

# ---------------------------------------------------------------- what is asked
## "envoy" [house, job, foe or -1], "envoy_home" [house].
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["envoy", "envoy_home"]: return false
	if a.is_empty() or not a[0] is int or a[0] < 0 or a[0] > 3 or s.ending(): return true
	var h: int = a[0]
	if act == "envoy_home":
		if out.erase(h): s.toast("%s called the envoy home from the %s" % [p.name, Data.HOUSES[h].name])
		return true
	if a.size() != 3 or not a[1] is String or not D.jobs.has(a[1]) or not a[2] is int or a[2] < -1 or a[2] > 3: return true
	var job: String = a[1]; var foe: int = a[2] if job == "sow" else -1
	var why := why_not(sight(h), job, foe); var c := cost(s.level, s.cost_mul())
	if why == "" and not s.parts.dev.gratis() and s.credits < c: why = "You need %s talents more" % Data.fmt(ceilf(c - s.credits))
	if why != "": s.toast(why, "bad", p.peer); return true
	s.pay({}, float(c)); _send(h, job, foe); s.toast("%s sent an envoy to the %s" % [p.name, Data.HOUSES[h].name]); return true
## Whether and when he is found out is settled as he leaves. Nobody is told.
func _send(house: int, job: String, foe: int) -> void:
	_rng.seed = hash([s.seed, s.planet, int(s.time * 10.0), house, job, "envoys"])
	var found: bool = _throw() < D.jobs[job].catch
	out[house] = {job = job, foe = foe, left = float(D.time), caught = maxf(1.0, D.time * _throw()) if found else 0.0}
func _throw() -> float: return rigged if rigged >= 0.0 else _rng.randf()

# ---------------------------------------------------------------- time
func second() -> void:
	var war: War = s.parts.war
	for h: int in out.keys():
		if war.at_war(h): out.erase(h); s.toast("Your envoy comes home from the %s: you are at war with them" % Data.HOUSES[h].name, "bad")
	if still or s.players.is_empty() or not s.raid.is_empty() or s.resting() or s.ending(): return
	for h: int in out.keys():
		var q: Dictionary = out[h]
		if q.left <= 0.0: _sow(h, q.foe); continue
		q.left -= 1.0
		if q.caught > 0.0 and q.left <= q.caught: out.erase(h); _move(h, D.caught, "caught"); s.toast("The %s caught your envoy" % Data.HOUSES[h].name, "bad")
		elif q.left <= 0.0: _done(h, q)
func _done(house: int, q: Dictionary) -> void:
	var name: String = Data.HOUSES[house].name
	if q.job == "sow": s.toast("Your envoy has set the %s against the %s" % [name, Data.HOUSES[q.foe].name], "good"); _sow(house, q.foe); return
	out.erase(house)
	if q.job == "court": _move(house, D.court, "courted"); s.toast("Your envoy is back from the %s. They think better of you" % name, "good"); return
	var L: Leaders = s.parts.leaders; var hidden := L.traits(house).filter(func(t): return not t in L.known(house))
	if hidden:
		var t: String = hidden[_rng.randi() % hidden.size()]; s.toast("Your envoy is back from the %s" % name); L.learn(house, t); L._found(house, t)
	elif owed[house] < D.owed: s.toast("Your envoy is back from the %s with a secret" % name, "good"); owe(house)
	else: s.toast("Your envoy is back from the %s with nothing new" % name)
## The claim is made as soon as no fight is on and no matter is open. Until then he stays.
func _sow(house: int, foe: int) -> void:
	var f: Feuds = s.parts.feuds
	if fields(f.owner, house, foe, range(Data.ERGS.size()).filter(s.spice.bears)).is_empty():
		out.erase(house); s.toast("Your envoy comes home: the %s can claim no field of the %s now" % [Data.HOUSES[house].name, Data.HOUSES[foe].name]); return
	if f.call_now(house, foe): out.erase(house)
## As `Demands._move` does: what the leader is like counts.
func _move(house: int, n: float, why: String) -> void:
	var L: Leaders = s.parts.leaders; s.parts.wrath.move(house, s.rep[house] + n * L.weigh(house, why), why); L.notice(house, why)

# ---------------------------------------------------------------- told and kept
## out: house -> [job, foe, seconds in whole minutes, 0: waiting]. owed: of each house. Whether somebody will be caught is never told.
func state() -> Dictionary:
	var d := {}
	if out:
		d.out = {}; for h: int in out: d.out[h] = [out[h].job, out[h].foe, ceili(out[h].left / 60.0) * 60]
	if owed.max() > 0: d.owed = owed.duplicate()
	return d
func keep() -> Dictionary:
	var d := {}
	if out: d.out = out.duplicate(true)
	if owed.max() > 0: d.owed = owed.duplicate()
	return d
## A world from before, or a save that makes no sense: nobody is away and nobody owes anything.
func take(d: Dictionary) -> void:
	out = {}; owed = [0, 0, 0, 0]; var x: Variant = d.get("owed")
	if x is Array and x.size() == 4:
		for h in 4: if x[h] is int: owed[h] = clampi(x[h], 0, D.owed)
	x = d.get("out")
	if not x is Dictionary: return
	for h: Variant in x:
		var q: Variant = x[h]
		if not (h is int and h >= 0 and h < 4 and q is Dictionary and out.size() < D.ranks.size()): continue
		var job: Variant = q.get("job"); var foe: Variant = q.get("foe"); var left: float = Wrath._num(q.get("left"), 0.0, D.time, -1.0)
		if not (job is String and D.jobs.has(job) and foe is int and (foe >= 0 and foe < 4 and foe != h if job == "sow" else foe == -1)) or left < 0.0 or left == 0.0 and job != "sow": continue
		out[h] = {job = job, foe = foe, left = left, caught = Wrath._num(q.get("caught"), 0.0, D.time, 0.0)}
