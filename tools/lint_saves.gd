extends RefCounted
## Whether saves of the newest published version still fit what is here, called by tools/check.gd. tests/data/published.json says what that version
## had, tools/published.sh writes it after a release. It never asks what version this one is.

const PUBLISHED := "res://tests/data/published.json"
## What of Data stands in a save by its id.
const GROUPS := ["BEASTS", "BIG", "BIRDS", "BUILDINGS", "CALLINGS", "CAPTAINS", "COVENANTS", "DRIVEN", "ENEMIES", "GEAR", "GIANTS", "IMBUE", "ITEMS", "MEASURES", "OBJECTIVES", "PRESS", "PSALMS", "RECIPES", "RULES", "TECHS", "WEAPONS", "WONDERS"]
const INSIDE := {"FRUIT.curses" = ["FRUIT", "curses"], "FRUIT.gifts" = ["FRUIT", "gifts"], "TEMPLE.gifts" = ["TEMPLE", "gifts"]}

## group -> ids, out of a data.gd: today's, or that of a release. A script's constant map holds its own only, so also those of all that it extends.
static func ids(data: GDScript) -> Dictionary:
	var c := {}; var s := data; var r := {}
	while s: c.merge(s.get_script_constant_map()); s = s.get_base_script()
	for g: String in GROUPS: r[g] = names_(c[g] if c.has(g) else data.get(g))   # RULES is a variable
	for g: String in INSIDE: r[g] = names_(c[INSIDE[g][0]][INSIDE[g][1]])
	return r
static func names_(v: Variant) -> Array:
	var l: Array = v.keys() if v is Dictionary else v.map(func(x): return x.id if x is Dictionary else x)
	return l.map(func(x): return String(x))

## What is wrong, one line each. published: as in PUBLISHED. now: `ids` of today. gone: Older.GONE.
static func wrong(published: Dictionary, now: Dictionary, format: int, gone: Dictionary) -> Array:
	var r := []; var v: String = published.version; var old := int(published.format)
	if format < old: r.append("Sim.FORMAT is %d, and %s was published with %d: it never goes down" % [format, v, old])
	var new_: Array = now.BUILDINGS.filter(func(k): return not k in published.ids.BUILDINGS)
	if new_ and format == old: r.append("New buildings (%s) and Sim.FORMAT is still %d, that of the published %s: raise it by one in scripts/sim/sim.gd, once for all that is new until the next version is out" % [", ".join(new_), format, v])
	for g: String in published.ids:
		var lost: Array = published.ids[g].filter(func(k): return not k in now.get(g, []) and not k in gone.get(g, []))
		if lost: r.append("%s of %s is gone from Data: %s. Saves hold these ids. Keep them, or translate them in scripts/sim/older.gd and name them in Older.GONE" % [g, v, ", ".join(lost)])
	return r

static func run() -> Array:
	var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(PUBLISHED))
	if not p is Dictionary or not p.get("ids") is Dictionary or not p.ids.get("BUILDINGS") is Array: return [PUBLISHED + " cannot be read: tools/published.sh writes it"]
	return wrong(p, ids(load("res://scripts/data.gd")), Sim.FORMAT, Older.GONE)
