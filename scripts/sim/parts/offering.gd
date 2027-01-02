class_name Offering extends Part
## What a rank asks for besides manna: goods, given at the scriptorium out of the stores, in any portions. `Sim.offer(rank)` says what. What is
## given counts for the next rank alone and does not come back. Everybody hears `offered`: [what is given, the rank it is for]. Some ranks also ask
## for a friend among the houses or for a fight, see `Data.PROPHECIES`: that is judged by what the houses think now and what has fallen in this
## garden, and host and clients ask `foe`.

var _given := {}                   ## item -> how many, for the rank `_for`
var _for := 0
var told := 0                      ## the rank of which the crew has heard that only goods are wanting
var told_foe := 0                  ## and that only a friend or a fight is

## What besides goods is still wanting for `rank`: {} nothing, {friend = level of Data.BONDS} a house that thinks that much of the crew, else what
## of its fights: {captains = how many more} or {serpent = true}. felled: captains who have fallen in this garden, can: how many it can give to fight at
## all, tamed: the crooked serpent is. rep: what each house thinks, `Sim.rep`, sworn: the houses that are sworn to the crew, each of which counts.
static func foe(rank: int, felled: int, can: int, tamed: bool, rep := [], sworn := []) -> Dictionary:
	if rank < 0 or rank >= Data.PROPHECIES.size(): return {}
	var d: Dictionary = Data.PROPHECIES[rank]; var n: int = mini(d.get("captains", 0), can) - felled
	if d.has("bond") and sworn.is_empty() and not rep.any(func(x): return x >= Data.BONDS.levels[d.bond]): return {friend = d.bond}
	if n > 0: return {captains = n}
	return {serpent = true} if d.has("serpent") and not tamed and can >= d.serpent else {}
## What is to be done about it: as the guide and a warning say it, as the line at the top says it, and behind what else a rank asks.
static func task(f: Dictionary) -> String:
	if f.has("friend"): return "Win a house as an ally" if f.friend == "ally" else "Win a house as a friend"
	if f.has("serpent"): return "Overcome the crooked serpent"
	return "Defeat a captain in his keep" if f.captains == 1 else "Defeat %d captains in their keeps" % f.captains
## And how, or what comes before, "" for nothing: without a war a fight is treachery, see the part `war`.
static func first(f: Dictionary) -> String:
	if f.has("friend"): return "Gifts, contracts and met demands raise favour"
	if f.has("serpent"): return ""
	return "Declare war on his house first" if f.captains == 1 else "Declare war on their houses first"
static func short(f: Dictionary) -> String:
	if f.has("friend"): return "Win an ally" if f.friend == "ally" else "Win a friend"
	if f.has("serpent"): return "Overcome the crooked serpent"
	return "Defeat a captain" if f.captains == 1 else "Defeat %d captains" % f.captains
static func until(f: Dictionary, title: String) -> String:
	if f.has("friend"): return ("%s   ·   next when a house is your ally" if f.friend == "ally" else "%s   ·   next when a house is your friend") % title
	if f.has("serpent"): return "%s   ·   next when the crooked serpent is overcome" % title
	return "%s   ·   next when a captain is defeated" % title if f.captains == 1 else "%s   ·   next when %d captains are defeated" % [title, f.captains]
static func besides(f: Dictionary) -> String:
	if f.has("friend"): return "and a house as your ally" if f.friend == "ally" else "and a house as your friend"
	if f.has("serpent"): return "and the crooked serpent overcome"
	return "and a captain defeated" if f.captains == 1 else "and %d captains defeated" % f.captains
## As the guide says what the next rank is while manna is still wanting. goods: and an offering.
static func along(f: Dictionary, goods: bool) -> String:
	if f.is_empty(): return "Next rank, with an offering" if goods else "Next rank"
	if f.has("friend"):
		if f.friend == "ally": return "Next rank, with an offering and an ally" if goods else "Next rank, with an ally"
		return "Next rank, with an offering and a friend" if goods else "Next rank, with a friend"
	return "Next rank, with an offering and a fight" if goods else "Next rank, with a fight"
## The same of this garden.
func wanted(rank: int) -> Dictionary:
	var k: Dictionary = _fought(); var oath: Part = s.parts.get("fealty"); return foe(rank, k.felled.size(), k.can, k.tamed, s.rep, oath.oath.keys() if oath else [])
func _fought() -> Dictionary:
	var keeps: bool = s.parts.has("keep")
	return {can = s.parts.keep.foes() if keeps else 0, felled = s.parts.keep.felled() if keeps else [], tamed = s.parts.has("serpent") and s.parts.serpent.tamed}

## What is given for the next rank. Whoever set the rank by another way begins anew.
func given() -> Dictionary:
	if _for != s.level + 1: _given = {}; _for = s.level + 1
	return _given
## What is still wanting for the next rank, {} when nothing is.
func lacks() -> Dictionary:
	var r := {}; var had := given(); var asked := s.offer(s.level + 1)
	for k in asked: if asked[k] > had.get(k, 0): r[k] = asked[k] - had.get(k, 0)
	return r
## The manna for the next rank is there, and goods, a friend or a fight are wanting. Said once for each rank, goods first and then the rest.
func want() -> void:
	var rank: int = s.level + 1; var title: String = Data.PROPHECIES[rank].title
	if not lacks().is_empty():
		if told != rank: told = rank; s.toast("Next rank: %s. Bring the offering to the scriptorium" % title, "faith")
		return
	var f := wanted(rank); if f.is_empty() or told_foe == rank: return
	told_foe = rank; s.toast("Next rank: %s. %s" % [title, task(f)], "faith")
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
	if not gave: s.toast("Nothing is needed right now" if need.is_empty() or a[0] != "" and not need.has(a[0]) else "Nothing in the stores to give", "bad", p.peer); return true
	s.fx("research", Vector3.ZERO, ""); _tell()
	if lacks().is_empty(): s.toast("The offering is complete", "faith"); s.happen("offering", p.name, [s.level + 1])
	return true

func state() -> Dictionary: return _fought()
func hello(_p: Sim.P) -> Dictionary: return _fought().merged({given = given().duplicate()})
func keep() -> Dictionary: return {given = given().duplicate(), level = _for, told = told, told_foe = told_foe} if given() or told or told_foe else {}
func take(d: Dictionary) -> void:
	told = d.told if d.get("told") is int else 0; told_foe = d.told_foe if d.get("told_foe") is int else 0
	_for = s.level + 1; _given = {}; if not d.get("given") is Dictionary or not d.get("level") is int or d.level != _for: return
	var asked := s.offer(_for)
	for k in d.given: if (k is String or k is StringName) and asked.has(k) and d.given[k] is int and d.given[k] > 0: _given[String(k)] = mini(d.given[k], asked[k])
