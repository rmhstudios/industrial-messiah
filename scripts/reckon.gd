class_name Reckon
## What a good is made of and goes into, and what so many of it a minute take: machines, what is dug, and power. It only reads data.gd,
## so whoever knows more (gifts, psalms, a covenant) hands in how fast machines are.

const DIGS := {ore_fe = "miner", ore_cu = "miner", sapphire = "miner", onyx = "miner", sand = "sandpump", water = "windtrap"}   ## what brings goods nobody makes. Raw manna comes with harvesters

## The recipes that give this good, also beside another one. The usual one comes first, writings after it: the sums go by the first.
static func makes(item: String) -> Array: return Data.RECIPES.keys().filter(func(r): return Data.RECIPES[r].output.has(item)).map(func(r): return String(r))
## {recipes, burns, builds, raises}: recipes that eat it, buildings that burn it, those that cost some of it, and those that take it when they are raised.
static func uses(item: String) -> Dictionary:
	var B := Data.BUILDINGS
	var of := func(l: Dictionary, f: Callable) -> Array: return l.keys().filter(func(k): return f.call(l[k])).map(func(k): return String(k))
	return {recipes = of.call(Data.RECIPES, func(r): return r.input.has(item)), burns = of.call(B, func(b): return b.get("burn", "") == item), builds = of.call(B, func(b): return b.cost.has(item)), raises = of.call(Tiers.OF, func(t): return t.up.any(func(u): return u.cost.has(item)))}
## What one machine makes of it a minute.
static func each(item: String) -> float:
	var l := makes(item); if l: return 60.0 / Data.RECIPES[l[0]].time * Data.RECIPES[l[0]].output[item]
	return Data.BUILDINGS[DIGS.get(item, "derrick")].rate * hard(item)
## How much of its usual rate a machine gets out of a vein of it.
static func hard(item: String) -> float: return Data.ITEMS[item].get("hard", 1.0)
## Whole machines for so much work.
static func whole(n: float) -> int: return ceili(n - 0.0001)

## What `per_min` of a good take. made: [recipe, machine, how many of them exactly, times a minute], from the good down to the first step.
## ores: good -> a minute. pits: good -> how many machines dig it, exactly. over: what comes along and nobody eats. power: kW with all of them at work.
static func plan(item: String, per_min: float, speed := 1.0) -> Dictionary:
	var r := {made = [], ores = {}, pits = {}, over = {}, power = 0.0}; if per_min <= 0.0 or speed <= 0.0: return r
	var line: Array = []; _down(item, line, {}); line.reverse(); var need := {item: per_min}
	for k: String in line:   # whoever eats something comes before whoever makes it, so by now all of it has been asked for
		var d: Dictionary = Data.RECIPES[k]; var runs := 0.0; for o in d.output: runs = maxf(runs, need.get(o, 0.0) / d.output[o])
		for o in d.output: var more: float = runs * d.output[o] - need.get(o, 0.0); need.erase(o); if more > 0.0001: r.over[o] = more
		for i in d.input: need[i] = need.get(i, 0.0) + runs * d.input[i]
		var n: float = runs * d.time / 60.0 / (1.0 if Data.BUILDINGS[d.machine].kind == "grower" else speed); r.made.append([k, d.machine, n, runs]); r.power -= whole(n) * Data.BUILDINGS[d.machine].power
	for i in need:
		r.ores[i] = need[i]; if not DIGS.has(i): continue
		var b: Dictionary = Data.BUILDINGS[DIGS[i]]; r.pits[i] = need[i] / b.rate / hard(i) / speed; r.power -= whole(r.pits[i]) * b.power
	return r
static func _down(item: String, line: Array, seen: Dictionary) -> void:
	var l := makes(item); if l.is_empty() or seen.has(l[0]): return
	seen[l[0]] = true; for i in Data.RECIPES[l[0]].input: _down(i, line, seen)
	line.append(l[0])
