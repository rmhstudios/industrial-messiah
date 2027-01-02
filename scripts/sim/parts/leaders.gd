class_name Leaders extends Part
## Who leads each of the four houses: what he is after and what sort of man he is, see Data.LEADERS. All of it follows from the garden's seed alone, so it is the same on
## every machine and after loading, and another in the next garden. His aim is known from the start, his traits only once the crew has found them out: a hidden one is
## never sent. Rules only, what a deed counts with him is asked with `weigh`.

const L := Data.LEADERS
var learned := [[], [], [], []]       ## the traits of each that the crew knows, in the order they were found out
var seen := [{}, {}, {}, {}]          ## hidden trait -> how many deeds have touched it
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
static func _lowers(what: String) -> bool: var n = Data.BONDS.get(what); return n is float and n < 0.0
## How many times `does` counts a deed of that key.
static func _times(does: Dictionary, what: String) -> float: return does.get(what, 1.0) * (does.get("lower", 1.0) if _lowers(what) else 1.0)
## By how much what a deed does to what this house thinks of you is multiplied. `what` is a key of Data.BONDS.
func weigh(house: int, what: String) -> float:
	var n := _times(L.aims[aim(house)].does, what); for t: String in _leader(house)[1]: n *= _times(L.traits[t].get("does", {}), what)
	return n
## Chance that he keeps his word.
func word(house: int) -> float: return _temper(house, "word")
## How willing he is to go to war, 1.0 for as most are.
func nerve(house: int) -> float: return _temper(house, "nerve")
func _temper(house: int, key: String) -> float:
	for t: String in _leader(house)[1]: if L.traits[t].has(key): return L.traits[t][key]
	return L[key]
## A deed of that key happened with this house. Whoever sees enough of them that touch a trait knows it.
func notice(house: int, what: String) -> void:
	for t: String in _leader(house)[1]:
		if t in learned[house] or _times(L.traits[t].get("does", {}), what) == 1.0: continue
		seen[house][t] = seen[house].get(t, 0) + 1
		if seen[house][t] >= L.notice: learn(house, t); s.toast(L.learned % [Data.HOUSES[house].name, L.traits[t].name])
## Found out at once. False if he has no such trait or it is known already.
func learn(house: int, trait_id: String) -> bool:
	if not trait_id in _leader(house)[1] or trait_id in learned[house]: return false
	learned[house].append(trait_id); seen[house].erase(trait_id); return true

func state() -> Dictionary: return {aims = range(4).map(aim), known = learned.duplicate(true)}
func keep() -> Dictionary:
	return {} if learned.all(func(l): return l.is_empty()) and seen.all(func(d): return d.is_empty()) else {known = learned.duplicate(true), seen = seen.duplicate(true)}
func take(d: Dictionary) -> void:
	learned = [[], [], [], []]; seen = [{}, {}, {}, {}]; var k = d.get("known"); var c = d.get("seen")
	for h in 4:
		if k is Array and h < k.size() and k[h] is Array:
			for t in k[h]: if t is String: learn(h, t)
		if c is Array and h < c.size() and c[h] is Dictionary:
			for t in traits(h): var n = c[h].get(t); if n is int and n > 0 and not t in learned[h]: seen[h][t] = mini(n, L.notice - 1)
