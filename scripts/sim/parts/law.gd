class_name Law extends Part
## The ten commandments: rules the crew carves and the factory keeps, as long as the tables of stone stand. See docs/superpowers/specs/2026-12-31-ten-commandments-design.md.

const D := Data.LAW
const WHEN := ["over", "under", "power", "night", "raid"]   ## the first two name a good and an amount
const ACTS := ["make", "rest", "give"]                    ## what is aimed at: a recipe, a type of machine, a good
var laws: Array = []               ## [id, rule, who carved it], the first carved first. A rule is [when, good or "", amount or 0, act, aim]
var on: Array = []                 ## ids of those that apply right now, the last one to come last

static func numeral(i: int) -> String: return ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][i]
static func goods(item: String) -> String: return D.many.get(item, Data.ITEMS[item].name.to_lower())
static func when_says(r: Array) -> String:
	match r[0]:
		"power": return "When power is short"
		"night": return "When it is night"
		"raid": return "When a raid cometh"
	return "When %s %s %s %s" % [goods(r[1]), "are" if D.many.has(r[1]) else "is", r[0], Data.fmt(r[2])]
static func act_says(r: Array) -> String:
	match r[3]:
		"make": return "thou shalt not make " + goods(Data.RECIPES[r[4]].output.keys()[0])
		"rest": return "thou shalt rest the " + D.rest[r[4]]
	return "thou shalt not give out " + goods(r[4])
static func says(r: Array) -> String: return when_says(r) + ", " + act_says(r)
## Recipes that may be forbidden.
static func makes() -> Array: return Data.RECIPES.keys().filter(func(k): return Data.RECIPES[k].machine not in D.fed)
## Is this a rule? It comes from other machines and out of saves.
static func sound(r: Variant) -> bool:
	if not r is Array or r.size() != 5 or not r[0] is String or not r[1] is String or not r[2] is int or not r[3] is String or not r[4] is String: return false
	var counts: bool = r[0] in ["over", "under"]; if counts and (not Data.ITEMS.has(r[1]) or r[2] < 0 or r[2] > D.top): return false
	if not counts and (r[0] not in WHEN or r[1] != "" or r[2] != 0): return false
	match r[3]:
		"make": return r[4] in makes()
		"rest": return D.rest.has(r[4])
		"give": return Data.ITEMS.has(r[4])
	return false
## Whether a rule is about this machine. Host and clients ask the same.
static func aims(r: Array, b: Factory.B) -> bool:
	match r[3]:
		"make": return b.kind == "crafter" and b.recipe == r[4]
		"rest": return b.type == r[4]
	return b.kind == "port" and b.filter == r[4]
