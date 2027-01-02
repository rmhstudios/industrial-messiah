class_name Leaders extends Part
## Who leads each of the four houses: what he is after and what sort of man he is, see Data.LEADERS. All of it follows from the garden's seed alone, so it is the same on
## every machine and after loading, and another in the next garden. His aim is known from the start, his traits only once the crew has found them out: a hidden one is
## never sent. Rules only, what a deed counts with him is asked with `weigh`. Whether he keeps the word of a pact is decided here as well, when it is struck.

const L := Data.LEADERS
var learned := [[], [], [], []]       ## the traits of each that the crew knows, in the order they were found out
var seen := [{}, {}, {}, {}]          ## hidden trait -> how many deeds have touched it
var doomed := [{}, {}, {}, {}]        ## pact -> seconds it has left when he breaks it. Nobody is told
var kept := [0, 0, 0, 0]              ## pacts that a faithful one has kept to the end
var plain := false                    ## for tests that count in plain numbers: nobody's aim or temper changes anything, and all keep their word
var _dice := RandomNumberGenerator.new()   ## whoever knows the seed of the world must not know this
var _cast := []; var _of := []        ## [aim, [trait, trait]] of each house, and the seed and garden they were drawn for

static func _mix(l: Array, r: RandomNumberGenerator) -> Array:
	for i in range(l.size() - 1, 0, -1): var j := r.randi_range(0, i); var x = l[i]; l[i] = l[j]; l[j] = x
	return l
## Out of dice of their own: `s.rng` would shift everything else.
func _leader(house: int) -> Array:
	if _of != [s.seed, s.planet]:
		_of = [s.seed, s.planet]; var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, s.planet, "leaders"]); var aims := _mix(L.aims.keys(), r); _cast = []
		var pairs := []; for t: String in L.traits: if not L.traits[t].against in pairs: pairs.append(t)
		for h in 4:
			var two := _mix(pairs.duplicate(), r).slice(0, 2); _cast.append([aims[h], two.map(func(t): return t if r.randi() % 2 else L.traits[t].against)])
	return _cast[house]
func aim(house: int) -> String: return _leader(house)[0]
func traits(house: int) -> Array: return _leader(house)[1].duplicate()
func known(house: int) -> Array: return learned[house].duplicate()
static func _lowers(what: String) -> bool: var n = Data.BONDS.get(what); return n is float and n < 0.0 or what in ["slighted", "refused", "silence", "against", "aside", "caught"]   # the last six: see the parts `demands` and `envoys`
## How many times `does` counts a deed of that key.
static func _times(does: Dictionary, what: String) -> float: return does.get("gift" if what == "met" else what, 1.0) * (does.get("lower", 1.0) if _lowers(what) else 1.0)
## The same for whoever knows only that aim ("": none) and those traits.
static func known_weigh(aim_: String, traits_: Array, what: String) -> float:
	var n := _times(L.aims.get(aim_, {}).get("does", {}), what); for t: String in traits_: n *= _times(L.traits[t].get("does", {}), what)
	return n
## By how much what a deed does to what this house thinks of you is multiplied. `what` is a key of Data.BONDS.
func weigh(house: int, what: String) -> float:
	if plain: return 1.0
	var n := _times(L.aims[aim(house)].does, what); for t: String in _leader(house)[1]: n *= _times(L.traits[t].get("does", {}), what)
	return n
## Chance that he keeps his word.
func word(house: int) -> float: return _temper(house, "word")
## How willing he is to go to war, 1.0 for as most are.
func nerve(house: int) -> float: return 1.0 if plain else _temper(house, "nerve")
func _temper(house: int, key: String) -> float:
	for t: String in _leader(house)[1]: if L.traits[t].has(key): return L.traits[t][key]
	return L[key]
## A deed of that key happened with this house. Whoever sees enough of them that touch a trait knows it.
func notice(house: int, what: String) -> void:
	if plain: return
	for t: String in _leader(house)[1]:
		if t in learned[house] or _times(L.traits[t].get("does", {}), what) == 1.0: continue
		seen[house][t] = seen[house].get(t, 0) + 1
		if seen[house][t] >= L.notice: learn(house, t); tell_found(house, t)
## His house raids, for what the crew has done to it: how soon he does that shows what nerve he has.
func raided(house: int) -> void:
	if plain: return
	for t: String in _leader(house)[1]: if L.traits[t].has("nerve") and learn(house, t): tell_found(house, t)
func tell_found(house: int, t: String) -> void: s.toast(L.learned % [Data.HOUSES[house].name, L.traits[t].name])
## Found out at once. False if he has no such trait or it is known already.
func learn(house: int, trait_id: String) -> bool:
	if not trait_id in _leader(house)[1] or trait_id in learned[house]: return false
	learned[house].append(trait_id); seen[house].erase(trait_id); return true

# ---------------------------------------------------------------- what he wants of a bargain, and whether he keeps it
## The aim by which he bargains, see `Parley.see`.
func bargains(house: int) -> String: return "" if plain else aim(house)
## How many times a row of `Parley.weigh` is worth to whoever has that aim.
static func deal(aim_: String, row: String) -> float: return L.aims.get(aim_, {}).get("deals", {}).get(row, 1.0)
## A pact was struck: whether he will keep it is settled now. Nobody breaks a trade pact.
func struck(house: int, pact: String) -> void:
	doomed[house].erase(pact); if pact == "trade" or plain or _dice.randf() < word(house): return
	doomed[house][pact] = Data.PARLEY.pacts[pact].last * (1.0 - _dice.randf_range(L.broke.x, L.broke.y))
## A second of a pact has gone by, a row of `Parley.pacts`. True if he breaks it now, which costs the crew nothing.
func ran(q: Array) -> bool:
	var h: int = q[0]; var which: String = q[1]; if which == "trade": return false
	if doomed[h].has(which):
		if q[2] > doomed[h][which]: return false
		doomed[h].erase(which); s.toast("The leader of the %s broke his word. This pact is over: %s" % [Data.HOUSES[h].name, Data.PARLEY.pacts[which].name], "bad"); s.parts.parley.emit_(h, "quit", [which], ""); learn(h, "faithless"); return true
	if q[2] <= 0.0 and "faithful" in _leader(h)[1] and not "faithful" in learned[h]:
		kept[h] += 1; if kept[h] >= L.proven: learn(h, "faithful"); tell_found(h, "faithful")
	return false

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary: return {aims = range(4).map(bargains), known = learned.duplicate(true)}
func keep() -> Dictionary:
	var d := {}
	if not learned.all(func(l): return l.is_empty()) or not seen.all(func(x): return x.is_empty()): d = {known = learned.duplicate(true), seen = seen.duplicate(true)}
	var p: Parley = s.parts.get("parley"); var due := [{}, {}, {}, {}]
	for h in 4: for which: String in doomed[h]: if p != null and p.holds(h, which): due[h][which] = doomed[h][which]
	if not due.all(func(x): return x.is_empty()): d.doomed = due
	if kept.max() > 0: d.kept = kept.duplicate()
	return d
func take(d: Dictionary) -> void:
	learned = [[], [], [], []]; seen = [{}, {}, {}, {}]; doomed = [{}, {}, {}, {}]; kept = [0, 0, 0, 0]; var k = d.get("known"); var c = d.get("seen"); var due = d.get("doomed"); var won = d.get("kept")
	for h in 4:
		if k is Array and h < k.size() and k[h] is Array:
			for t in k[h]: if t is String: learn(h, t)
		if c is Array and h < c.size() and c[h] is Dictionary:
			for t in traits(h): var n = c[h].get(t); if n is int and n > 0 and not t in learned[h]: seen[h][t] = mini(n, L.notice - 1)
		if due is Array and h < due.size() and due[h] is Dictionary:
			for which in due[h]:
				if not (which is String and which != "trade" and Data.PARLEY.pacts.has(which)): continue
				var rest: float = Wrath.num(due[h][which], 0.0, Data.PARLEY.pacts[which].last, 0.0); if rest > 0.0: doomed[h][which] = rest
		if won is Array and h < won.size() and won[h] is int: kept[h] = clampi(won[h], 0, L.proven - 1)
