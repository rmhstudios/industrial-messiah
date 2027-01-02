class_name Boons extends Part
## What beating the captains and the crooked serpent gives for good: a gain to the works of the whole crew, and a part of it on top for every further win. Numbers
## and words: `Data.BOONS`. The keep and the serpent tell of a win, the feature of the same name shows what one would give. Without this part nothing else changes.

const B := Data.BOONS
const MOST := 999     ## wins of one that are counted

var won := {}          ## id of Data.BOONS.of -> how often it was beaten

func wins(boss: String) -> int: return won.get(boss, 0)
## What that many wins over one multiply its key by. What makes something less is multiplied step by step, so that it never reaches nothing.
static func factor(boss: String, n: int) -> float:
	if n <= 0: return 1.0
	var gain: float = B.of[boss].gain; var steps: float = 1.0 + B.later * (n - 1)
	return pow(1.0 + gain, steps) if gain < 0.0 else 1.0 + gain * steps
static func says(boss: String, n: int, how := "say") -> String: return B.of[boss][how] % roundi(absf(factor(boss, n) - 1.0) * 100.0)
## Seals that calling a captain back costs, and how much more health he then has.
static func price(n: int) -> int: return Data.KEEPS.seals * maxi(1, n)
static func health(n: int) -> float: return 1.0 + B.health * n
## For the captain of that keep who wakes now. The first fight in a garden is as ever. One who has fallen here before is hardier, called back or risen.
func tough(boss: String) -> float: return health(wins(boss)) if s.parts.has("keep") and boss in s.parts.keep.felled() else 1.0

func win(boss: String) -> void:
	if not B.of.has(boss): return
	won[boss] = mini(wins(boss) + 1, MOST); s.mods_changed(); s.toast("Won for the works: %s" % says(boss, won[boss]), "good")

func mod(key: String) -> float:
	var k := 1.0; for boss: String in won: if B.of[boss].key == key: k *= factor(boss, won[boss])
	return k
func state() -> Dictionary: return {won = won.duplicate()} if won else {}
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary: return state()
func take(d: Dictionary) -> void:
	won = {}
	if d.get("won") is Dictionary:
		for boss in d.won:
			var n: Variant = d.won[boss]; if (boss is String or boss is StringName) and B.of.has(boss) and (n is int or n is float) and is_finite(n) and n >= 1: won[String(boss)] = int(minf(n, MOST))
	s.mods_changed()
## What was won goes along into the next garden, where the first win over each adds another step.
func follow(old: Part) -> void: won = old.won.duplicate(); s.mods_changed()
