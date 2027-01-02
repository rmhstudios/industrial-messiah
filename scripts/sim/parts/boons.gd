class_name Boons extends Part
## What beating the captains and the crooked serpent gives for good: a gain to the works of the whole crew, and a part of it on top for every further win. Numbers
## and words: `Data.BOONS`. The keep and the serpent tell of a win, the feature of the same name shows what one would give. Without this part nothing else changes.

const B := Data.BOONS
const MOST := 999     ## wins of one that are counted

var won := {}          ## id of Data.BOONS.of -> how often it was beaten

func wins(id: String) -> int: return won.get(id, 0)
## What that many wins over one multiply its key by. What makes something less is multiplied step by step, so that it never reaches nothing.
static func factor(id: String, n: int) -> float:
	if n <= 0: return 1.0
	var gain: float = B.of[id].gain; var steps: float = 1.0 + B.later * (n - 1)
	return pow(1.0 + gain, steps) if gain < 0.0 else 1.0 + gain * steps
static func says(id: String, n: int, how := "say") -> String: return B.of[id][how] % roundi(absf(factor(id, n) - 1.0) * 100.0)
## Seals that calling a captain back costs, and how much more health he then has.
static func price(n: int) -> int: return Data.KEEPS.seals * maxi(1, n)
static func health(n: int) -> float: return 1.0 + B.health * n
## For the captain of that keep who wakes now. The first fight in a garden is as ever. One who has fallen here before is hardier, called back or risen.
func tough(id: String) -> float: return health(wins(id)) if s.parts.has("keep") and id in s.parts.keep.felled() else 1.0

func win(id: String) -> void:
	if not B.of.has(id): return
	won[id] = mini(wins(id) + 1, MOST); s.mods_changed(); s.toast("Won for the works: %s" % says(id, won[id]), "good")
## A world from before this was counted: one win for whatever has been beaten in it.
func recall() -> void:
	for k in s.parts.keep.list: if k.given: won[k.id] = maxi(wins(k.id), 1)
	if s.parts.serpent.tamed: won["crooked"] = maxi(wins("crooked"), 1)
	s.mods_changed()

func mod(key: String) -> float:
	var k := 1.0; for id: String in won: if B.of[id].key == key: k *= factor(id, won[id])
	return k
func state() -> Dictionary: return {won = won.duplicate()} if won else {}
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary: return state()
func take(d: Dictionary) -> void:
	won = {}
	if d.get("won") is Dictionary:
		for id in d.won:
			var n: Variant = d.won[id]; if (id is String or id is StringName) and B.of.has(id) and (n is int or n is float) and is_finite(n) and n >= 1: won[String(id)] = int(minf(n, MOST))
	s.mods_changed()
## What was won goes along into the next garden, where the first win over each adds another step.
func follow(old: Part) -> void: won = old.won.duplicate(); s.mods_changed()
