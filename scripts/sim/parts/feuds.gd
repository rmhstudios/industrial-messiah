class_name Feuds extends Part
## Whose land each field is, and the fights of the houses over it. This is the only place that says whose a field is, see `of`. Fortresses, manna works, keeps and captains
## stay with the house that built them. Now and then a house claims a field of another and both ask the crew to take its side, which the part `demands` asks as a matter of
## the kind "side". Then they fight, and after a while it is decided. The numbers are in Data.FEUDS.

const D := Data.FEUDS

var owner: Array = defaults()   ## of each field, the house whose land it is
var fight := {}          ## {attacker, defender, field, left: seconds, side: the house that the crew backs, or -1}, or {}
var wait := 0.0          ## seconds until the next claim, 0: not drawn yet
var had := false         ## there has been one in this garden
var still := false       ## for tests that count in plain numbers: nobody claims anything and no fight goes on
var rigged := -1.0       ## for tests: what the next throw is, 0 to 1. -1: the dice
var _rng := RandomNumberGenerator.new()   ## its own, so that nothing else that chance decides is changed

static func defaults() -> Array: return range(Data.ERGS.size()).map(func(i): return i % 4)
## The house whose land that field is.
func of(field: int) -> int: return owner[field]
## Can that house claim that field of that other one? No house falls below `D.least` fields or holds more than `D.most`.
static func may(owners: Array, attacker: int, defender: int, field: int) -> bool: return attacker != defender and owners[field] == defender and owners.count(attacker) < D.most and owners.count(defender) > D.least
## The chance that the attacker takes the field. side: the house that the crew backs, or -1.
static func chance(owners: Array, attacker: int, defender: int, side: int) -> float:
	var c: Dictionary = D.chance; var help: float = c.backed if side == attacker else -c.backed if side == defender else 0.0
	return clampf(c.even + help + c.field * maxi(0, owners.count(attacker) - owners.count(defender)), c.least, c.most)
## [attacker, defender, [fields that it can claim]] of every claim there could be. Only fields that the world has.
func claims() -> Array:
	var l := []
	for a in 4: for d in 4:
		var f := range(owner.size()).filter(func(i): return may(owner, a, d, i) and s.spice.bears(i))
		if f: l.append([a, d, f])
	return l
func _off() -> bool: return s.ending() or not s.resting() and s.mod("raids") <= 0.0
func _roll(what: String) -> void: _rng.seed = hash([s.seed, s.planet, int(s.time * 10.0), s.parts.demands.ids, what, "feuds"])
## One of them, by these weights.
func _pick(l: Array, weights: Array) -> Variant:
	var x: float = _rng.randf() * weights.reduce(func(sum, k): return sum + k, 0.0)
	for i in l.size(): x -= weights[i]; if x < 0.0: return l[i]
	return l[-1]

# ---------------------------------------------------------------- how it begins
## A claim now, of those two or drawn. False if a fight is on, a matter is open or nothing can be claimed. The attacker by its leader's nerve, its rival rather than another.
func call_now(attacker := -1, defender := -1) -> bool:
	var dem: Demands = s.parts.demands
	if not fight.is_empty() or not dem.matter.is_empty() or _off(): return false
	var l := claims().filter(func(one): return (attacker < 0 or one[0] == attacker) and (defender < 0 or one[1] == defender)); if l.is_empty(): return false
	_roll("claim"); var houses := []; for one: Array in l: if not one[0] in houses: houses.append(one[0])
	var a: int = _pick(houses, houses.map(func(h): return s.parts.leaders.nerve(h))); l = l.filter(func(one): return one[0] == a)
	var claim: Array = _pick(l, l.map(func(x): return D.rival if x[1] == Wrath.rival(a) else 1)); var f: int = claim[2][_rng.randi() % claim[2].size()]
	had = true; wait = 0.0; var war: War = s.parts.war
	if war.at_war(a) and war.at_war(claim[1]):   # whom would they ask?
		s.toast("The %s and the %s fight over the %s" % [Data.HOUSES[a].name, Data.HOUSES[claim[1]].name, Data.ERGS[f].name]); march(a, claim[1], f, -1)
	else: dem.ask_side(a, claim[1], f)
	return true
## The crew has had its say, or none: now they fight.
func march(attacker: int, defender: int, field: int, side: int) -> void:
	if may(owner, attacker, defender, field): fight = {attacker = attacker, defender = defender, field = field, left = float(D.march), side = side}

# ---------------------------------------------------------------- time, and how it ends
func second() -> void:
	if still or s.players.is_empty() or not s.raid.is_empty() or s.resting() or _off(): return
	if not fight.is_empty():
		fight.left -= 1.0; if fight.left <= 0.0: _decide()
		return
	if s.parts.demands.matter.get("kind") == "side" or s.level < D.level or not s.parts.wrath.been_raided(): return
	if wait <= 0.0: _roll("wait"); var span: Vector2 = D.every if had else D.first; wait = _rng.randf_range(span.x, span.y)
	wait -= 1.0
	if wait <= 0.0 and not call_now(): wait = D.retry
func _decide() -> void:
	var a: int = fight.attacker; var d: int = fight.defender; var f: int = fight.field; var side: int = fight.side; fight = {}; wait = 0.0
	if not may(owner, a, d, f): return
	_roll("fight"); var won: bool = (rigged if rigged >= 0.0 else _rng.randf()) < chance(owner, a, d, side)
	var winner := a if won else d; var field_: String = Data.ERGS[f].name
	if won: owner[f] = a; s.toast("The %s took the %s from the %s" % [Data.HOUSES[a].name, field_, Data.HOUSES[d].name], "good" if side == a else "bad" if side == d else "")
	else: s.toast("The %s held the %s against the %s" % [Data.HOUSES[d].name, field_, Data.HOUSES[a].name], "good" if side == d else "bad" if side == a else "")
	s.emit.call("feud", [a, d, f, won, side], 0); s.happen("field_taken" if won else "field_held", "", [winner])
	if side == winner: _thank(side)
## What the side that the crew backed gives for it, once it has won.
func _thank(house: int) -> void:
	if s.parts.war.at_war(house): return
	s.parts.demands._move(house, D.won, "won"); s.parts.parley.grant(house, D.pact)
	s.toast("The %s thanks you: %s, free of charge" % [Data.HOUSES[house].name, Data.PARLEY.pacts[D.pact].name], "good"); s.parts.envoys.owe(house)

# ---------------------------------------------------------------- told and kept
## owner: only where it is not as it began. fight: {attacker, defender, field, left}.
func state() -> Dictionary:
	var d := {}
	if owner != defaults(): d.owner = owner.duplicate()
	if not fight.is_empty() and not _off(): d.fight = {attacker = fight.attacker, defender = fight.defender, field = fight.field, left = ceili(fight.left)}
	return d
func keep() -> Dictionary:
	var d := {}
	if owner != defaults(): d.owner = owner.duplicate()
	if not fight.is_empty(): d.fight = fight.duplicate()
	if wait > 0.0: d.wait = wait
	if had: d.had = true
	return d
static func _house(x: Variant) -> bool: return x is int and x >= 0 and x < 4
## A world from before, or a save that makes no sense: every field is as it began, and nothing runs.
func take(d: Dictionary) -> void:
	owner = defaults(); fight = {}; had = d.get("had") is bool and d.had; wait = Wrath._num(d.get("wait"), 0.0, maxf(D.first.y, D.every.y), 0.0)
	var x: Variant = d.get("owner")
	if x is Array and x.size() == owner.size() and x.all(_house) and range(4).all(func(h): return x.count(h) >= D.least and x.count(h) <= D.most): owner = x.duplicate()
	x = d.get("fight")
	if not x is Dictionary: return
	var a: Variant = x.get("attacker"); var b: Variant = x.get("defender"); var f: Variant = x.get("field"); var side: Variant = x.get("side", -1); var seconds: float = Wrath._num(x.get("left"), 0.0, D.march, 0.0)
	if not (_house(a) and _house(b) and f is int and f >= 0 and f < owner.size() and side is int and side in [-1, a, b]) or seconds <= 0.0: return
	march(a, b, f, side); if fight: fight.left = seconds
