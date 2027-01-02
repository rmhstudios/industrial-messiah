class_name Older
## Brings the dictionary of a save from any published version to today's layout, before `SimSaveClean.cleaned` looks at it and anything is built from it, so that
## those, `Sim.from_save` and the parts know only today's. It runs after `SimSaveCheck.fault`, which has seen the kinds of the larger things and nothing of what is
## in them: a step leaves what it does not understand as it is, for `cleaned` or a part's `take` to judge.
## A save laid out anew gets one step for the format it leaves, and what came without a higher format goes by the key that is missing or still there.

## What a published version wrote into saves and data.gd no longer has, because a step below or a part translates or drops it: group as in
## tools/lint_saves.gd -> ids. That check lets such an id go only if it is named here.
const GONE := {
	GEAR = ["bag", "bag2", "bag3"],
	OBJECTIVES = ["ride"],
	TECHS = ["hooks"],
}

const WRATH_TAKES := 0.3   ## what a point of wrath in a world from before takes from the relationship, see `_bonds`

## `d` in today's layout: a copy, though the tables inside that nothing is added to are still those of `d`. Where a step needs the world to be built
## first, it leaves a key that `from_save` asks for: `amt`, the whole ground, and `settle`, no camp has been pitched yet. `lost` gets what a step has to
## throw away, as `cleaned` says it.
static func bring(d: Dictionary, lost: Array = []) -> Dictionary:
	var r := d.duplicate(); r.erase("settle")
	var was: int = r.format
	if was >= 6: r.erase("amt")
	for f in range(was, Sim.FORMAT):
		match f:   # the others only brought new buildings
			1: _from_1(r)
			2: _from_2(r)
			6: _from_6(r)
	_goals(r); _step(r); _days(r); _gifts_and_gear(r); _crook(r, lost); _ridden(r); _bonds(r); _won(r)
	r.format = Sim.FORMAT
	return r

## 0.1.0 had two sizes of group, now kept behind the new one.
static func _from_1(d: Dictionary) -> void:
	if d.crew > 0: d.crew += 1

## There were no parts.
static func _from_2(d: Dictionary) -> void:
	if not d.has("parts"): d.parts = {}

## No camps before 0.6.0. Where they are pitched hangs on the world, see `Strongholds.settle`.
static func _from_6(d: Dictionary) -> void: d.settle = true

## Until 0.5.7 there was one goal, and always research.
static func _goals(d: Dictionary) -> void:
	if not d.has("goals"): d.goals = [["tech"] + d.pin] if d.get("pin", []).size() == 2 else []

## The step of the guide was a number, and to overcome the serpent was to ride it.
static func _step(d: Dictionary) -> void:
	if d.get("step") is String:
		if d.step == "ride": d.step = "serpent"
		return
	if not d.has("step"): d.obj_n = 0.0
	var i: Variant = d.get("objective"); d.step = Data.OLD_STEPS[i] if i is int and i >= 0 and i < Data.OLD_STEPS.size() else ""

## The days were not counted.
static func _days(d: Dictionary) -> void:
	if not d.has("days"): d.days = maxi(0, roundi(clampf(d.time, 0.0, 1e12) / 1440.0 + 0.30 - fposmod(d.get("clock", 0.30), 1.0)))

## Stations: the first of each kind is free. Gear was research, and what is made no more is taken off.
static func _gifts_and_gear(d: Dictionary) -> void:
	if not d.has("gifts"): d.gifts = {study = 1, garage = 1}; if Data.knows(Data.BUILDINGS.airfield, d.techs): d.gifts.airfield = 1
	if not d.has("gear"):
		d.gear = {"*": (Data.GEAR.keys() + ["blade2", "blade3"]).filter(func(k): return d.techs.has(k))}; if Data.knows(Data.BUILDINGS.workshop, d.techs): d.gifts.workshop = 1
	for who in d.gear: if d.gear[who] is Array: d.gear[who] = d.gear[who].filter(func(k): return Data.GEAR.has(k) or k in ["blade2", "blade3"])

## The crook was researched once: whoever knew it keeps it.
static func _crook(d: Dictionary, lost: Array) -> void:
	if not d.techs.has("hooks"): return
	var all: Variant = d.gear.get("*", []); if not all is Array: lost.append("gear *: %s" % SimSaveClean.short(all)); all = []
	d.techs.erase("hooks"); if not "hooks" in all: d.gear["*"] = all + ["hooks"]

## Somebody has ridden here, which was before serpents had to be tamed: they come to anybody with a crook.
static func _ridden(d: Dictionary) -> void:
	var n: Variant = d.stats.get("rides", 0); if not SimSaveCheck.number(n) or n <= 0: return
	var parts: Dictionary = d.get("parts", {}).duplicate(); var b: Variant = parts.get("brood")
	parts.brood = (b if b is Dictionary else {}).merged({open = true}, true); d.parts = parts

## Before `bonds` there was wrath beside the relationship with a house. What there was is in the relationship now, and nobody wakes up to a sworn enemy
## or to a raid that was due.
static func _bonds(d: Dictionary) -> void:
	var w: Variant = d.parts.get("wrath"); if not w is Dictionary or w.has("bonds"): return
	var full := Wrath._four(w.get("w"), 0.0, 1e6); var rep := Wrath._four(d.get("rep"), -100.0, 100.0)
	d.rep = range(4).map(func(i): return maxf(Data.BONDS.levels.neutral - 1.0, roundf(rep[i] - WRATH_TAKES * full[i])))
	var t: Dictionary = w.duplicate(); t.erase("w"); t.erase("grown"); t.bonds = 1
	var coming := int(Wrath._num(t.get("coming"), -1.0, 3.0, -1.0)); t.lesson = coming >= 0 and d.get("raids_won", 0) <= 0; t.coming = coming if t.lesson else -1
	d.parts = d.parts.duplicate(); d.parts.wrath = t

## Captains and the crooked serpent gave nothing for good: one win for each that has been beaten here.
static func _won(d: Dictionary) -> void:
	if d.parts.get("boons") is Dictionary: return
	var won := {}; var keeps: Variant = d.parts.get("keep"); var serpent: Variant = d.parts.get("serpent")
	if keeps is Dictionary:
		for id in Keeps.IDS:
			var k: Variant = keeps.get(id); if k is Dictionary and ["given", "fallen", "own"].any(func(q): return is_same(k.get(q), true)): won[id] = 1   # as `keep` reads it
	if serpent is Dictionary and is_same(serpent.get("tamed"), true): won.crooked = 1
	if won: d.parts = d.parts.duplicate(); d.parts.boons = {won = won}
