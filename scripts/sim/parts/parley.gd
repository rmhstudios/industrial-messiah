class_name Parley extends Part
## Bargains with the great houses: what lies on the table, what they think of it, and the pacts that come of it. The numbers are in Data.PARLEY, the
## relationship itself is in `Wrath`, which asks here whether a pact stands in the way. The screen is the feature of the same name.
## terms: {give: talents, item: good or "", n: how many, take: talents, pacts: [id, ...], foe: house or -1}

const D := Data.PARLEY
const CAPTAINS := ["og", "agag", "nimrod", "tubal"]   ## who speaks for each house
const MOST := 1e15

# ---------------------------------------------------------------- what they think of it, the same on host and client
static func nothing() -> Dictionary: return {give = 0.0, item = "", n = 0, take = 0.0, pacts = [], foe = -1}
## Talents that a first gift costs: what everything on the table is measured by.
static func unit(level: int, mul: float) -> float: return Wrath.price_at(level, mul, 0)
## What `weigh` has to know of a house. rep: of all four. pacts: [[house, id, seconds, foe], ...]. truce: seconds, of that house.
static func see(house: int, level: int, mul: float, rep: Array, fear: float, purse: float, oath: float, pacts: Array, truce: float) -> Dictionary:
	return {house = house, unit = unit(level, mul), level = level, rep = rep, fear = fear, purse = purse, oath = oath, pacts = pacts, truce = truce}
static func left(pacts: Array, house: int, id: String) -> float:
	for q: Array in pacts: if q[0] == house and q[1] == id: return q[2]
	return 0.0
## Does a pact that somebody else gave hold that house back?
static func held_back(pacts: Array, house: int) -> bool: return pacts.any(func(q): return q[1] == "hold" and q[3] == house)
## Why that pact cannot be had now, in words for players, or "". foe counts for "hold" only, -1: nobody is chosen yet.
static func why_not(c: Dictionary, id: String, foe := -1) -> String:
	var p: Dictionary = D.pacts[id]; var rep: float = c.rep[c.house]; var k := Wrath.bond(rep)
	if left(c.pacts, c.house, id) > p.last * D.again: return "This pact already holds"
	if rep < Data.BONDS.levels[p.from]: return "They must be a friend first" if p.from == "friend" else "They must be neutral first"
	match id:
		"peace": if k in ["friend", "ally"] or c.truce > 0.0: return "They keep the peace already"
		"aid": if k == "ally": return "An ally helps without a pact"
		"hold":
			if foe < 0: return "Choose a house"
			if foe == c.house or c.rep[foe] >= Data.BONDS.levels.friend: return "That house is your friend"
			if held_back(c.pacts, foe) or left(c.pacts, foe, "peace") > 0.0: return "That house keeps the peace already"
	return ""
## What a pact costs them, in points. Below 0: they want it themselves.
static func cost(c: Dictionary, id: String) -> float: var x: Variant = D.pacts[id].cost; return x.get(Wrath.bond(c.rep[c.house]), 0.0) if x is Dictionary else x
static func worth(c: Dictionary, item: String, n: int) -> float: return n * float(Data.ITEMS[item].value) * D.wants / c.unit * D.gift if item != "" else 0.0
## [[key, points], ...] in the order they are shown, and what is not worth a word left out. Keys: give, goods, take, the pacts by their ids, mood, fear, rival, oath.
static func weigh(c: Dictionary, t: Dictionary) -> Array:
	var r := []; var k := Wrath.bond(c.rep[c.house])
	var add := func(key: String, x: float) -> void: if absf(x) >= 0.05: r.append([key, x])
	add.call("give", t.give / c.unit * D.gift); add.call("goods", worth(c, t.item, t.n)); add.call("take", -t.take / c.unit * D.take)
	for id: String in t.pacts: add.call(id, -cost(c, id))
	add.call("mood", c.rep[c.house] * D.mood); if not k in ["friend", "ally"]: add.call("fear", minf(c.fear, D.fear.most))
	if c.rep[Wrath.rival(c.house)] >= Data.BONDS.levels.friend: add.call("rival", D.rival)
	if c.oath > 0.0: add.call("oath", D.oath)
	return r
static func sum(rows: Array) -> float: return rows.reduce(func(x, q): return x + q[1], 0.0)
## Talents they can still hand out.
static func most(c: Dictionary) -> float: return floorf(c.purse * D.purse * c.unit)
## Why this is no proposal at all, or "". Whether they take it is another question, see `agrees`.
static func refuses(c: Dictionary, t: Dictionary) -> String:
	if c.level < D.level: return "They listen once you are a %s" % Data.PROPHECIES[D.level].title
	for id: String in t.pacts: var w := why_not(c, id, t.foe); if w: return w
	if t.pacts.is_empty() and t.take <= 0.0: return "Ask for something in return"
	if t.take > most(c): return "They can spare %s talents at most" % Data.fmt(most(c))
	return ""
static func agrees(c: Dictionary, t: Dictionary) -> bool: return refuses(c, t) == "" and sum(weigh(c, t)) >= -0.001
## The same terms with so many talents from you that they just agree. What they pay stays as it is.
static func balanced(c: Dictionary, t: Dictionary) -> Dictionary:
	var q := t.duplicate(true); q.give = 0.0; var x := sum(weigh(c, q)); if x < 0.0: q.give = ceilf(-x / D.gift * c.unit / 10.0) * 10.0
	return q
## Terms from another machine or an old save, or {} if they make no sense.
static func read(x: Variant) -> Dictionary:
	if not x is Dictionary: return {}
	var t := nothing()
	for k: String in ["give", "take"]: var v: Variant = x.get(k, 0.0); if not (v is float or v is int) or not is_finite(v) or v < 0.0 or v > MOST: return {}
	t.give = floorf(x.get("give", 0.0)); t.take = floorf(x.get("take", 0.0))
	if x.get("item", "") is String and Data.ITEMS.has(x.get("item", "")) and x.get("n", 0) is int and x.n > 0 and x.n <= 1000000000: t.item = x.item; t.n = x.n
	if not x.get("pacts", []) is Array: return {}
	for id: Variant in x.get("pacts", []): if id is String and D.pacts.has(id) and not id in t.pacts: t.pacts.append(id)
	if "hold" in t.pacts: if x.get("foe") is int and x.foe >= 0 and x.foe < 4: t.foe = x.foe
	return t
