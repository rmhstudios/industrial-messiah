class_name Council extends Part
## The council of the houses: every seventh day two rules for the week are put up, one good for the crew and one a burden. Each house has a vote and the crew has one,
## and the rule with more votes is in force until the next council, through `Sim.mod`. The numbers and rules are in Data.COUNCIL, the screen is the feature of the same name.

const C := Data.COUNCIL; const KEY := "council"

var next := 0         ## the day on which the houses meet next, 0: not set yet
var open := {}        ## {id, pair: [good, burden], left: seconds, crew: -1 none or the place in pair, bought: [house, ...], warned}. {} : none
var rule := ""        ## in force, a key of C.decrees, or ""
var ids := 0          ## the last id given out, so that a late answer never hits the next council
var still := false    ## for tests that count in plain numbers: no council meets and no clock runs
var _rng := RandomNumberGenerator.new()   ## its own, so that nothing else that chance decides is changed

func mod(key: String) -> float: return C.decrees[rule].mods.get(key, 1.0) if rule else 1.0

# ---------------------------------------------------------------- the same on host and client
## Do the two touch the same key of Data.MODS?
static func clash(a: String, b: String) -> bool: return C.decrees[a].mods.keys().any(func(k): return C.decrees[b].mods.has(k))
## [the place in c.pair that this house votes for, or -1, why]. c: {pair: [good, burden], rep: of all four, war: of each, sworn: houses that are, bought: houses whose debt was called in,
## aims: of each house, "" if none, crew: the crew's vote, -1: none}.
static func lean(house: int, c: Dictionary) -> Array:
	if c.war[house]: return [1, "war"]
	if house in c.bought: return [c.crew, "debt"]
	if house in c.sworn: return [c.crew, "sworn"]
	if c.rep[house] < C.burden: return [1, "cold"]
	if c.rep[house] >= C.good: return [0, "likes"]
	var l: Array = C.likes.get(c.aims[house], [])
	return [1 if l.find(c.pair[1]) < l.find(c.pair[0]) else 0, "leader"]
## [votes for the good rule, for the burden], the crew's among them.
static func count(c: Dictionary) -> Array:
	var n := [0, 0]; for side: int in range(4).map(func(h): return lean(h, c)[0]) + [c.crew]: if side >= 0: n[side] += 1
	return n
## The place in c.pair that passes. A tie goes to the burden.
static func winner(c: Dictionary) -> int: var n := count(c); return 0 if n[0] > n[1] else 1
## What this side knows, for `lean`.
func sight() -> Dictionary:
	var war: War = s.parts.war
	return {pair = open.pair, rep = s.rep, war = range(4).map(war.at_war), sworn = s.parts.fealty.oath.keys(), bought = open.bought, aims = range(4).map(s.parts.leaders.bargains), crew = open.crew}

# ---------------------------------------------------------------- time
## The clock stands still as in `Demands`: nobody there, a raid, the day of rest, the flood.
func second() -> void:
	if still or s.players.is_empty() or not s.raid.is_empty() or s.resting() or s.ending(): return
	if not open.is_empty():
		open.left -= 1.0
		if open.left <= 0.0: _end()
		elif open.left <= C.warn and not open.warned: open.warned = true; s.toast("%d minutes left to vote in the council" % roundi(C.warn / 60.0), "bad")
		return
	if s.level < C.rank: return
	if next == 0: next = s.day() + 1
	if s.day() >= next and s.clock >= Data.SABBATH.clock: meet()
## The houses meet now. a, b: the rules to put up, "" for drawn. False if a council is open already or the two cannot be put up together.
func meet(a := "", b := "") -> bool:
	if not open.is_empty(): return false
	_rng.seed = hash([s.seed, s.planet, int(s.time * 10.0), ids, "council"])
	var pair := ["", ""]
	for x: String in [a, b]:
		if x == "": continue
		var i := 0 if C.decrees[x].good else 1
		if pair[i] != "" or x == rule: return false
		pair[i] = x
	for i in 2:
		if pair[i] != "": continue
		var l := C.decrees.keys().filter(func(k): return C.decrees[k].good == (i == 0) and k != rule and (pair[1 - i] == "" or not clash(k, pair[1 - i])))
		if l.is_empty(): return false
		pair[i] = String(l[_rng.randi() % l.size()])
	if clash(pair[0], pair[1]): return false
	ids += 1; open = {id = ids, pair = pair, left = C.open, crew = -1, bought = [], warned = false}
	var d := s.day() + 2; next = d + posmod(1 - d, C.every)   # the next day after a day of rest, and never tomorrow
	s.toast("The houses meet in council. Vote for a rule")
	return true
func _end() -> void:
	var v: Vote = s.parts.votes.of(KEY)   # a question of the crew that is still open counts as it stands
	if v:
		if v.result() >= 0: open.crew = v.result()
		s.parts.votes.drop(KEY)
	var c := sight(); var n := count(c); var i := winner(c); var silent: bool = open.crew < 0
	rule = open.pair[i]; open = {}; s.mods_changed()
	if silent:
		var L: Leaders = s.parts.leaders
		for h in 4: s.parts.wrath.move(h, s.rep[h] + C.silence * L.weigh(h, "silence"), "silence", false); L.notice(h, "silence")
		s.toast("You did not vote in the council, and every house thinks less of you", "bad")
	s.toast("The council chose %s, %d votes to %d. %s." % [C.decrees[rule].name, n[i], n[1 - i], C.decrees[rule].say], "good" if C.decrees[rule].good else "bad")
	s.happen("council", "", [rule])

# ---------------------------------------------------------------- what is asked
## "council" [id, 0 or 1]: the crew's vote. "sway" [id, house]: a debt buys the vote of that house.
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["council", "sway"]: return false
	if a.size() != 2 or not a[0] is int or not a[1] is int: return true
	if open.is_empty() or a[0] != open.id or s.ending(): s.toast("That council is over", "bad", p.peer); return true
	if act == "sway": _sway(p, a[1]); return true
	var i: int = a[1]
	if i < 0 or i > 1: return true
	if s.players.size() < 2: _vote(i, open.id); return true
	var names: Array = open.pair.map(func(k): return C.decrees[k].name)
	if not s.parts.votes.ask(KEY, "%s asks: what does the crew vote for in the council?" % p.name, names, s.players.keys(), C.vote, _voted.bind(open.id)): s.toast("The crew is asked that already", "bad", p.peer)
	return true
## No answer, or a tie, leaves the crew's vote as it was.
func _voted(i: int, _v: Vote, id: int) -> void:
	if i >= 0: _vote(i, id)
	else: s.toast("The crew could not agree on a vote", "bad")
func _vote(i: int, id: int) -> void:
	if open.get("id", -1) != id or open.crew == i: return
	open.crew = i; s.toast("The crew votes for %s" % C.decrees[open.pair[i]].name)
func _sway(p: Sim.P, h: int) -> void:
	if h < 0 or h > 3: return
	var name: String = Data.HOUSES[h].name
	if s.parts.war.at_war(h): s.toast("You are at war with the %s" % name, "bad", p.peer); return
	if s.parts.fealty.sworn(h): s.toast("The %s is sworn to you and votes as you do" % name, "bad", p.peer); return
	if h in open.bought: s.toast("You have their vote already", "bad", p.peer); return
	if not s.parts.envoys.spend(h): s.toast("They owe you nothing", "bad", p.peer); return
	open.bought.append(h); s.toast("%s called in a debt: the %s votes as you do" % [p.name, name])

# ---------------------------------------------------------------- told and kept
## rule: in force. open: id, pair, left: seconds in whole minutes, crew, bought. Nothing of either when there is none.
func state() -> Dictionary:
	var d := {}
	if rule: d.rule = rule
	if open and not s.ending(): d.open = {id = open.id, pair = open.pair.duplicate(), left = ceili(open.left / 60.0) * 60, crew = open.crew, bought = open.bought.duplicate()}
	return d
func keep() -> Dictionary:
	var d := {}
	if next > 0: d.next = next
	if ids > 0: d.ids = ids
	if rule: d.rule = rule
	if open: d.open = open.duplicate(true)
	return d
## A world from before, or a save that makes no sense: no rule is in force and no council sits.
func take(d: Dictionary) -> void:
	var n: Variant = d.get("next"); next = n if n is int and n > 0 and n <= s.day() + C.every + 1 else 0
	ids = int(Wrath._num(d.get("ids"), 0.0, 1e9, 0.0))
	var r: Variant = d.get("rule"); rule = r if r is String and C.decrees.has(r) else ""
	open = _read(d.get("open"))
	if not open.is_empty(): ids = maxi(ids, open.id)
	s.mods_changed()
## A council of a save, or {} if it makes no sense.
static func _read(x: Variant) -> Dictionary:
	if not x is Dictionary: return {}
	var id: Variant = x.get("id"); var pair: Variant = x.get("pair"); var crew: Variant = x.get("crew"); var bought: Variant = x.get("bought")
	if not (id is int and id > 0 and id <= 1000000000 and pair is Array and pair.size() == 2 and crew is int and crew >= -1 and crew <= 1 and bought is Array): return {}
	if not pair.all(func(k): return k is String and C.decrees.has(k)) or not C.decrees[pair[0]].good or C.decrees[pair[1]].good or clash(pair[0], pair[1]): return {}
	var left: float = Wrath._num(x.get("left"), 0.0, C.open, 0.0)
	if left <= 0.0: return {}
	var l := []; for h: Variant in bought.slice(0, 4): if h is int and h >= 0 and h < 4 and not h in l: l.append(h)
	return {id = id, pair = [pair[0], pair[1]], left = left, crew = crew, bought = l, warned = x.get("warned") is bool and x.warned}
