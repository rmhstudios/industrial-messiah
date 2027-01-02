class_name Parley extends Part
## Bargains with the great houses: what lies on the table, what they think of it, and the pacts that come of it. The numbers are in Data.PARLEY, the
## relationship itself is in `Wrath`, which asks here whether a pact stands in the way. The screen is the feature of the same name.
## terms: {give: talents, item: good or "", n: how many, take: talents, pacts: [id, ...], foe: house or -1, debt: one of theirs is called in}

const D := Data.PARLEY
const CAPTAINS := ["og", "agag", "nimrod", "tubal"]   ## who speaks for each house
const MOST := 1e15

# ---------------------------------------------------------------- what they think of it, the same on host and client
static func nothing() -> Dictionary: return {give = 0.0, item = "", n = 0, take = 0.0, pacts = [], foe = -1, debt = false}
## Talents that a first gift costs: what everything on the table is measured by.
static func unit(level: int, mul: float) -> float: return Wrath.price_at(level, mul, 0)
## What `weigh` has to know of a house. rep: of all four. pacts: [[house, id, seconds, foe], ...]. truce: seconds, of that house. war: declared or begun, with that house. owed: its debts, see the part `envoys`.
static func see(house: int, level: int, mul: float, rep: Array, dread: float, money: float, sworn: float, agreed: Array, truce: float, war := false, aim := "", owed := 0) -> Dictionary:
	return {owed = owed, aim = aim, house = house, unit = unit(level, mul), level = level, rep = rep, fear = dread, purse = money, oath = sworn, pacts = agreed, truce = truce, war = war}
static func time_left(agreed: Array, house: int, which: String) -> float:
	for q: Array in agreed: if q[0] == house and q[1] == which: return q[2]
	return 0.0
## Does a pact that somebody else gave hold that house back?
static func held_back(agreed: Array, house: int) -> bool: return agreed.any(func(q): return q[1] == "hold" and q[3] == house)
## Why that pact cannot be had now, in words for players, or "". foe counts for "hold" only, -1: nobody is chosen yet.
static func why_not(c: Dictionary, which: String, foe := -1) -> String:
	var p: Dictionary = D.pacts[which]; var rep: float = c.rep[c.house]; var k := Wrath.bond(rep)
	if c.war and which != "peace": return "You are at war with them"
	if time_left(c.pacts, c.house, which) > p.last * D.again: return "This pact already holds"
	if rep < Data.BONDS.levels[p.from]: return "They must be a friend first" if p.from == "friend" else "They must be neutral first"
	match which:
		"peace": if not c.war and (k in ["friend", "ally"] or c.truce > 0.0): return "They keep the peace already"
		"aid": if k == "ally": return "An ally helps without a pact"
		"hold":
			if foe < 0: return "Choose a house"
			if foe == c.house or c.rep[foe] >= Data.BONDS.levels.friend: return "That house is your friend"
			if held_back(c.pacts.filter(func(q): return q[0] != c.house), foe) or time_left(c.pacts, foe, "peace") > 0.0: return "That house keeps the peace already"   # one's own may be renewed
	return ""
## What a pact costs them, in points. Below 0: they want it themselves.
static func cost(c: Dictionary, which: String) -> float: var x: Variant = D.pacts[which].cost; return (x.get(Wrath.bond(c.rep[c.house]), 0.0) if x is Dictionary else x) + (Data.WAR.peace if c.war and which == "peace" else 0.0)
static func worth(c: Dictionary, item: String, n: int) -> float: return n * float(Data.ITEMS[item].value) * D.wants / c.unit * D.gift if item != "" else 0.0
## [[key, points], ...] in the order they are shown, and what is not worth a word left out. Keys: give, goods, take, the pacts by their ids, mood, debt, fear, rival, oath.
static func weigh(c: Dictionary, t: Dictionary) -> Array:
	var r := []; var k := Wrath.bond(c.rep[c.house])
	var add := func(key: String, x: float) -> void: x *= Leaders.deal(c.get("aim", ""), key); if absf(x) >= 0.05: r.append([key, x])
	add.call("give", t.give / c.unit * D.gift); add.call("goods", worth(c, t.item, t.n)); add.call("take", -t.take / c.unit * D.take)
	for which: String in t.pacts: add.call(which, -cost(c, which))
	var bought := 0.0; for which: String in t.pacts: bought += maxf(0.0, cost(c, which))
	var mood := minf(c.rep[c.house] * D.mood, bought)
	add.call("mood", mood)   # a friend grants a pact for it, and hands out no talents
	if t.get("debt", false) and c.get("owed", 0) > 0: add.call("debt", clampf(bought - maxf(mood, 0.0), 0.0, Data.ENVOYS.term))   # neither does a debt
	if not k in ["friend", "ally"]: add.call("fear", minf(c.fear, D.fear.most))
	if c.rep[Wrath.rival(c.house)] >= Data.BONDS.levels.friend: add.call("rival", D.rival)
	if c.oath > 0.0: add.call("oath", D.oath)
	return r
static func sum(rows: Array) -> float: return rows.reduce(func(x, q): return x + q[1], 0.0)
## Talents they can still hand out.
static func most(c: Dictionary) -> float: return floorf(c.purse * D.purse * c.unit)
## Why this is no proposal at all, or "". Whether they take it is another question, see `agrees`.
static func refuses(c: Dictionary, t: Dictionary) -> String:
	if c.level < D.level: return "They listen once you are a %s" % Data.PROPHECIES[D.level].title
	for which: String in t.pacts: var w := why_not(c, which, t.foe); if w: return w
	if t.get("debt", false):
		if c.get("owed", 0) <= 0: return "They owe you nothing"
		if not weigh(c, t).any(func(q): return q[0] == "debt"): return "A debt only pays for a pact"
	if t.pacts.is_empty() and t.take <= 0.0: return "Ask for something in return"
	if t.take > most(c): return "They can spare %s talents at most" % Data.fmt(most(c))
	return ""
static func agrees(c: Dictionary, t: Dictionary) -> bool: return refuses(c, t) == "" and sum(weigh(c, t)) >= -0.001
## The same terms with so many talents from you that they just agree. What they pay stays as it is.
static func balanced(c: Dictionary, t: Dictionary) -> Dictionary:
	var q := t.duplicate(true); q.give = 0.0; var x := sum(weigh(c, q)); if x < 0.0: q.give = ceilf(-x / (D.gift * Leaders.deal(c.get("aim", ""), "give")) * c.unit / 10.0) * 10.0
	return q
## Terms from another machine or an old save, or {} if they make no sense.
static func read(x: Variant) -> Dictionary:
	if not x is Dictionary: return {}
	var t := nothing()
	for k: String in ["give", "take"]: var v: Variant = x.get(k, 0.0); if not (v is float or v is int) or not is_finite(v) or v < 0.0 or v > MOST: return {}
	t.give = floorf(x.get("give", 0.0)); t.take = floorf(x.get("take", 0.0))
	if x.get("item", "") is String and Data.ITEMS.has(x.get("item", "")) and x.get("n", 0) is int and x.n > 0 and x.n <= 1000000000: t.item = x.item; t.n = x.n
	if not x.get("pacts", []) is Array: return {}
	for which: Variant in x.get("pacts", []): if which is String and D.pacts.has(which) and not which in t.pacts: t.pacts.append(which)
	t.debt = x.get("debt") is bool and x.debt
	if "hold" in t.pacts: if x.get("foe") is int and x.foe >= 0 and x.foe < 4: t.foe = x.foe
	return t

# ---------------------------------------------------------------- what is only the host's
var pacts: Array = []                  ## [[house, id, seconds left, foe], ...], foe only for "hold", else -1
var purse := [1.0, 1.0, 1.0, 1.0]      ## how full the purse of each house is, 0 to 1
var calm := [0.0, 0.0, 0.0, 0.0]       ## seconds until a bargain raises their favour again
var oath := 0.0                        ## seconds for which you are known to break your word
var offers := {}                       ## house -> {terms, left}
var wait := 0.0                        ## seconds until the next offer of theirs, 0: not drawn yet
var _rng := RandomNumberGenerator.new()   ## its own, so that offers change nothing else that chance decides

func holds(house: int, pact: String) -> bool: return time_left(pacts, house, pact) > 0.0
## Does that house send nobody, by its own word or by somebody else's?
func still(house: int) -> bool: return holds(house, "peace") or held_back(pacts, house)
## Those whose contracts are drawn once more, see `SimContracts.second`.
func traders() -> Array: return range(4).filter(func(h): return holds(h, "trade"))
## Their works, a fortress of theirs or their captain: with that every pact with them is over. True if there was one, then it costs `D.broken` on top.
func broke_word(house: int) -> bool:
	var had := _of(house); if had.is_empty(): return false
	pacts = pacts.filter(func(q): return q[0] != house); offers.erase(house); oath = D.shame
	emit_(house, "broken", had, ""); s.toast("You broke your word to the %s, and every pact with them is over" % Data.HOUSES[house].name, "bad"); return true
func _of(house: int) -> Array: return pacts.filter(func(q): return q[0] == house).map(func(q): return q[1])
func emit_(house: int, what: String, ids: Array, who: String) -> void: s.emit.call("parley", [house, what, ids.duplicate(), who], 0)

func fear(house: int) -> float:
	var w: Wrath = s.parts.wrath; var works: Part = s.parts.get("diggings"); var keeps: Part = s.parts.get("keep")
	var r: float = D.fear.fort * w.held[house] + (D.fear.works * works.broken_of(house) if works else 0.0)
	if keeps is KeepRules and house < keeps.list.size() and keeps.list[house].fallen: r += D.fear.captain
	return minf(r, D.fear.most)
func sight(house: int) -> Dictionary: return see(house, s.level, s.cost_mul(), s.rep, fear(house), purse[house], oath, pacts, s.parts.wrath.truce[house], _war(house), s.parts.leaders.bargains(house), s.parts.envoys.owed[house])
func _war(house: int) -> bool: var p: Part = s.parts.get("war"); return p != null and p.at_war(house)
## A pact that they give for nothing. One that runs already begins anew.
func grant(house: int, which: String) -> void:
	pacts = pacts.filter(func(q): return q[0] != house or q[1] != which); pacts.append([house, which, float(D.pacts[which].last), -1]); s.parts.leaders.struck(house, which)
	var w: Wrath = s.parts.wrath
	if which == "passage" and w.demands[house].get("what", "") in ["dig", "load"]: w.demands[house] = {}
## Every pact with them is over, and their offer with it. Nobody's word is broken, see `War`.
func drop(house: int) -> void: pacts = pacts.filter(func(q): return q[0] != house); offers.erase(house)

# ---------------------------------------------------------------- what is asked
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["parley", "parley_answer", "parley_quit"]: return false
	if a.size() != 2 or not a[0] is int or a[0] < 0 or a[0] > 3 or not s.market.can_trade(p.peer): return true
	var h: int = a[0]
	if s.raid.get("house", -1) == h and not s.parts.raids.told().is_empty(): s.toast("Not while their raid is on", "bad", p.peer); return true   # one nobody knows of gives nothing away
	match act:
		"parley": _propose(p, h, read(a[1]))
		"parley_answer": if a[1] is bool: _answer(p, h, a[1])
		"parley_quit": if a[1] is String and holds(h, a[1]): _quit(h, a[1], p.name)
	return true
## Only what the house wants can be given, and only what is there.
func _lacks(house: int, t: Dictionary) -> String:
	if t.item != "" and not t.item in Data.HOUSES[house].wants: return "The %s has no use for %s" % [Data.HOUSES[house].name, Data.ITEMS[t.item].name.to_lower()]
	if s.parts.dev.gratis(): return ""
	var l := []
	if s.credits < t.give: l.append("%s talents" % Data.fmt(ceilf(t.give - s.credits)))
	if t.item != "" and s.economy.stock(t.item) < t.n: l.append("%d %s" % [t.n - s.economy.stock(t.item), Data.ITEMS[t.item].name.to_lower()])
	return "You need %s more" % Part.names(l) if l else ""
func _propose(p: Sim.P, h: int, t: Dictionary) -> void:
	if t.is_empty(): return
	var c := sight(h); var no := refuses(c, t); if no == "": no = _lacks(h, t)
	if no: s.toast(no, "bad", p.peer); return
	if not agrees(c, t): emit_(h, "no", t.pacts, p.name); return
	_strike(p, h, t)
## Their offer: the sum is theirs already, everything else has to hold still.
func _answer(p: Sim.P, h: int, yes: bool) -> void:
	if not offers.has(h): s.toast("That offer is gone", "bad", p.peer); return
	var t: Dictionary = offers[h].terms
	if not yes: offers.erase(h); emit_(h, "no", t.pacts, p.name); s.toast("You refused the offer of the %s" % Data.HOUSES[h].name); return
	var no := refuses(sight(h), t); if no: offers.erase(h); s.toast(no, "bad", p.peer); return
	no = _lacks(h, t); if no: s.toast(no, "bad", p.peer); return
	_strike(p, h, t)
func _strike(p: Sim.P, h: int, t: Dictionary) -> void:
	var w: Wrath = s.parts.wrath; var name: String = Data.HOUSES[h].name
	s.economy.pay({t.item: t.n} if t.item != "" else {}, t.give)
	if t.take > 0.0: s.credits += t.take; purse[h] = maxf(0.0, purse[h] - t.take / (D.purse * unit(s.level, s.cost_mul())))
	offers.erase(h)
	if t.get("debt", false): s.parts.envoys.spend(h)
	for which: String in t.pacts:
		pacts = pacts.filter(func(q): return q[0] != h or q[1] != which); pacts.append([h, which, float(D.pacts[which].last), t.foe if which == "hold" else -1]); s.parts.leaders.struck(h, which)
	if "passage" in t.pacts and w.demands[h].get("what", "") in ["dig", "load"]: w.demands[h] = {}
	if "peace" in t.pacts and s.parts.has("war"): s.parts.war.over(h)
	if "peace" in t.pacts: _call_off(h); w.full_of[h] = 0.0; w.grown[h] = 0.0; w.demands[h] = {}
	if "hold" in t.pacts: _call_off(t.foe); w.move(t.foe, s.rep[t.foe] + D.foe, "held")
	if not t.pacts.is_empty():
		if calm[h] <= 0.0: calm[h] = D.calm; w.move(h, s.rep[h] + D.kind, "bargain")
	elif t.give <= 0.0 and t.item == "": w.move(h, s.rep[h] + D.beg, "beg")
	emit_(h, "yes", t.pacts, p.name)
	s.toast("A bargain with the %s: %s" % [name, Part.names(t.pacts.map(func(which): return D.pacts[which].name))] if t.pacts else "The %s paid you %s talents" % [name, Data.fmt(t.take)], "good")
	s.happen("pact", p.name, [h])
## Whoever of theirs is out or gathering goes home, and a raid on its way is called off.
func _call_off(h: int) -> void:
	var w: Wrath = s.parts.wrath
	for which: int in w.bands.keys():
		var b: Dictionary = w.bands[which]; if b.house != h or b.kind != "party": continue
		if b.state == "gather": w.bands.erase(which)
		elif b.state != "leave": w.release(b); b.state = "leave"; b.t = Data.WRATH.away
	if s.raid.get("house", -1) == h and s.parts.raids.told().is_empty(): s.raid = {}
	if w.coming != h: return
	var other: int = w.angriest() if w.lesson else -1   # the first raid comes all the same, from somebody else
	if other < 0 or still(other): w.coming = -1; w.lesson = false
	else: w.coming = other
func _quit(h: int, which: String, who: String) -> void:
	pacts = pacts.filter(func(q): return q[0] != h or q[1] != which)
	s.parts.wrath.move(h, s.rep[h] + D.quit, "quit"); emit_(h, "quit", [which], who); s.toast("%s ended a pact with the %s: %s" % [who, Data.HOUSES[h].name, D.pacts[which].name])

# ---------------------------------------------------------------- time
func second() -> void:
	oath = maxf(0.0, oath - 1.0)
	for h in 4: calm[h] = maxf(0.0, calm[h] - 1.0); purse[h] = minf(1.0, purse[h] + 1.0 / D.refill)
	for q: Array in pacts.duplicate():
		q[2] -= 1.0; if s.parts.leaders.ran(q): pacts.erase(q); continue
		if q[2] <= 0.0: pacts.erase(q); s.toast("The pact with the %s has run out: %s" % [Data.HOUSES[q[0]].name, D.pacts[q[1]].name], "bad")
	for h: int in offers.keys(): offers[h].left -= 1.0; if offers[h].left <= 0.0: offers.erase(h)
	if s.level < D.level or s.players.is_empty() or not s.fac.trading() or s.ending(): return
	if wait <= 0.0: _draw_wait()
	wait -= 1.0; if wait <= 0.0: offer_now(); _draw_wait()
func _draw_wait() -> void: _rng.seed = hash([s.seed, int(s.time * 10.0)]); wait = _rng.randf_range(D.offers.x, D.offers.y)
## What a house would offer as things stand: [[house, pact, foe], ...]. An enemy sells peace, a neutral house trade or the right to dig, a friend its help or to hold another back.
func offerable() -> Array:
	var out := []
	for h in 4:
		if offers.has(h) or s.raid.get("house", -1) == h: continue
		var c := sight(h); var k := Wrath.bond(s.rep[h])
		for which: String in ["peace"] if c.war or k in ["sworn", "hostile"] else ["trade", "passage"] if k == "neutral" else ["aid", "hold"]:
			if holds(h, which): continue
			var foe := -1
			if which == "hold":
				var l := range(4).filter(func(f): return why_not(c, which, f) == ""); if l.is_empty(): continue
				l.sort_custom(func(x, y): return s.rep[x] < s.rep[y]); foe = l[0]
			if why_not(c, which, foe) == "": out.append([h, which, foe])
	return out
## One of them comes to you, a little cheaper than they would agree to. Sometimes they want goods of what the crew makes in place of talents.
func offer_now() -> void:
	var l := offerable(); if l.is_empty(): return
	var q: Array = l[_rng.randi() % l.size()]; var h: int = q[0]; var c := sight(h); var t := nothing(); t.pacts = [q[1]]; t.foe = q[2]
	t.give = snappedf(balanced(c, t).give * (1.0 - D.cheap), 10.0)
	var goods: Array = Data.HOUSES[h].wants.filter(func(w): return s.fac.made.get(w, 0) > D.made)
	if t.give > 0.0 and not goods.is_empty() and _rng.randf() < D.goods:
		t.item = goods[_rng.randi() % goods.size()]; t.n = maxi(1, ceili(t.give * Leaders.deal(c.aim, "give") / (float(Data.ITEMS[t.item].value) * D.wants * Leaders.deal(c.aim, "goods")))); t.give = 0.0
	offers[h] = {terms = t, left = float(D.stands)}; emit_(h, "offer", t.pacts, ""); s.toast("The %s has an offer for you" % Data.HOUSES[h].name)

# ---------------------------------------------------------------- told and kept
static func _minutes(x: float) -> int: return ceili(x / 60.0) * 60
func state() -> Dictionary:
	if s.level < D.level: return {}
	var d := {purse = purse.map(func(x): return roundi(x * 100.0))}
	var f := range(4).map(fear); if f.max() > 0.0: d.fear = f
	var keeps: Part = s.parts.get("keep"); var down := range(4).filter(func(h): return keeps is KeepRules and h < keeps.list.size() and keeps.list[h].fallen); if down: d.down = down
	if pacts: d.pacts = pacts.map(func(q): return [q[0], q[1], _minutes(q[2]), q[3]])
	if offers:
		d.offers = {}; for h: int in offers: d.offers[h] = [offers[h].terms.duplicate(true), _minutes(offers[h].left)]
	if oath > 0.0: d.oath = _minutes(oath)
	return d
func keep() -> Dictionary:
	var d := {}
	if pacts: d.pacts = pacts.duplicate(true)
	if purse.min() < 1.0: d.purse = purse.duplicate()
	if calm.max() > 0.0: d.calm = calm.duplicate()
	if oath > 0.0: d.oath = oath
	if offers:
		d.offers = {}; for h: int in offers: d.offers[h] = [offers[h].terms.duplicate(true), offers[h].left]
	if wait > 0.0: d.wait = wait
	return d
static func _house(x: Variant) -> bool: return x is int and x >= 0 and x < 4
## Of a world from before, or a broken save: nothing runs, and every purse is full.
func take(d: Dictionary) -> void:
	pacts = []; offers = {}
	var x: Variant = d.get("purse"); purse = range(4).map(func(i): return Wrath.num(x[i], 0.0, 1.0, 1.0) if x is Array and x.size() == 4 else 1.0)
	calm = Wrath.four(d.get("calm"), 0.0, D.calm); oath = Wrath.num(d.get("oath"), 0.0, D.shame, 0.0); wait = Wrath.num(d.get("wait"), 0.0, D.offers.y, 0.0)
	x = d.get("pacts")
	if x is Array:
		for q: Variant in x:
			if not (q is Array and q.size() == 4 and _house(q[0]) and q[1] is String and D.pacts.has(q[1]) and q[3] is int) or holds(q[0], q[1]): continue
			if q[1] == "hold" and (not _house(q[3]) or q[3] == q[0]): continue
			var left_: float = Wrath.num(q[2], 0.0, D.pacts[q[1]].last, 0.0); if left_ > 0.0: pacts.append([q[0], q[1], left_, q[3] if q[1] == "hold" else -1])
	x = d.get("offers")
	if x is Dictionary:
		for h: Variant in x:
			if not (_house(h) and x[h] is Array and x[h].size() == 2): continue
			var t := read(x[h][0]); var left_: float = Wrath.num(x[h][1], 0.0, D.stands, 0.0)
			if not t.is_empty() and not t.pacts.is_empty() and left_ > 0.0 and (t.item == "" or t.item in Data.HOUSES[h].wants): offers[h] = {terms = t, left = left_}
