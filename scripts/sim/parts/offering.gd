class_name Offering extends Part
## What a rank asks for besides manna: goods, given at the scriptorium out of the stores, in any portions. `Data.offer(rank, crew)` says what. What is
## given counts for the next rank alone and does not come back. Everybody hears `offered`: [what is given, the rank it is for].

var _given := {}                   ## item -> how many, for the rank `_for`
var _for := 0
var told := 0                      ## the rank of which the crew has heard that only goods are wanting

## What is given for the next rank. Whoever set the rank by another way begins anew.
func given() -> Dictionary:
	if _for != s.level + 1: _given = {}; _for = s.level + 1
	return _given
## What is still wanting for the next rank, {} when nothing is.
func lacks() -> Dictionary:
	var r := {}; var had := given(); var asked := Data.offer(s.level + 1, s.crew)
	for k in asked: if asked[k] > had.get(k, 0): r[k] = asked[k] - had.get(k, 0)
	return r
## The manna for the next rank is there and only goods are wanting. Said once for each rank.
func want() -> void:
	if told == s.level + 1: return
	told = s.level + 1; s.toast("The manna is enough for a %s. Yet an offering is wanting: bring it to the scriptorium" % Data.PROPHECIES[told].title, "faith")
## A new rank: its offering is spent, and the next one asks anew.
func ranked() -> void: _given = {}; _for = s.level + 1; _tell()
func _tell() -> void: s.emit.call("offered", [given().duplicate(), s.level + 1], 0)

## "offer" [item]: as much as the stores hold of what is still wanting. "" for all of it.
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "offer": return false
	if p.dead > 0.0 or a.size() != 1 or not a[0] is String or s._at(p, "study") == null: return true
	var need := lacks(); var gave := false
	for k: String in need:
		if a[0] != "" and a[0] != k: continue
		var n: int = need[k] if s.parts.dev.gratis() else mini(need[k], int(s.storage.get(k, 0))); if n <= 0: continue
		s.pay({k: n}); _given[k] = _given.get(k, 0) + n; gave = true
	if not gave: s.toast("Nothing is asked" if need.is_empty() or a[0] != "" and not need.has(a[0]) else "Nothing in the stores to give", "bad", p.peer); return true
	s.fx("research", Vector3.ZERO, ""); _tell()
	if lacks().is_empty(): s.toast("The offering is complete", "faith"); s.happen("offering", p.name, [s.level + 1])
	return true

func hello(_p: Sim.P) -> Dictionary: return {given = given().duplicate()}
func keep() -> Dictionary: return {given = given().duplicate(), level = _for, told = told} if given() or told else {}
func take(d: Dictionary) -> void:
	told = d.told if d.get("told") is int else 0
	_for = s.level + 1; _given = {}; if not d.get("given") is Dictionary or not d.get("level") is int or d.level != _for: return
	var asked := Data.offer(_for, s.crew)
	for k in d.given: if (k is String or k is StringName) and asked.has(k) and d.given[k] is int and d.given[k] > 0: _given[String(k)] = mini(d.given[k], asked[k])
