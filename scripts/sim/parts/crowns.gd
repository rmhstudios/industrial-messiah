class_name Victories extends Part
## The three ways to win the game of houses: by the sword with three houses sworn at once, by gold with all four in your debt at once, and by peace with days
## without war, defeat or treachery. Each is won once in a garden and gives a gain to the works through `Sim.mod`, which goes along into the next garden as the
## captains' boons do. The numbers are in Data.CROWNS, the screen is the feature of the same name.

const C := Data.CROWNS
const MOST := 999      ## gardens in which one way is counted

var won := {}          ## way -> in how many gardens it was won
var here: Array = []   ## ways that are won in this garden
var calm := 0.0        ## days of peace in a row

## What a way that was won in that many gardens multiplies its key by.
static func factor(id: String, n: int) -> float: return 1.0 if n <= 0 else 1.0 + C.of[id].gain * (1.0 + C.later * (n - 1))
static func says(id: String, n: int) -> String: return C.of[id].say % roundi((factor(id, n) - 1.0) * 100.0)
func mod(key: String) -> float:
	var k := 1.0; for id: String in won: if C.of[id].key == key: k *= factor(id, won[id])
	return k

# ---------------------------------------------------------------- the same on host and client
## What a way asks for.
static func need(id: String) -> String:
	match id:
		"sword": return "Have %d houses sworn to you at once" % C.sworn
		"gold": return "Have all four houses owe you a debt at once"
	return "%d days without war, treachery or a raid lost, with no house below 0 favour" % int(C.days)
## Why no day of peace is counted right now, in words for players, or "". c: {level, war: with any house, rep: of all four}.
static func unpeaceful(c: Dictionary) -> String:
	if c.level < C.rank: return "Counted once you are a %s" % Data.PROPHECIES[C.rank].title
	if c.war: return "Not counted while you are at war"
	if c.rep.min() < 0.0: return "Not counted while a house has less than 0 favour"
	return ""
func sight() -> Dictionary: return {level = s.level, war = range(4).any(s.parts.war.at_war), rep = s.rep}

# ---------------------------------------------------------------- time
## Nothing is won in an empty world or in the flood, and no day is counted there.
func second() -> void:
	if s.players.is_empty() or s.ending(): return
	if not "sword" in here and s.parts.fealty.oath.size() >= C.sworn: _win("sword")
	if not "gold" in here and range(4).all(func(h): return s.parts.envoys.owed[h] > 0): _win("gold")
	if "peace" in here: return
	if unpeaceful(sight()) != "": calm = 0.0; return
	calm += Data.day_step(s.clock, 1.0, s.mod("day"))
	if calm >= C.days: _win("peace")
func heard(what: String, _who: String, _data: Array) -> void: if what in ["raid_lost", "treachery"]: calm = 0.0
func _win(id: String) -> void:
	here.append(id); won[id] = mini(won.get(id, 0) + 1, MOST); s.mods_changed(); s.toast("%s. %s" % [C.of[id].name, says(id, won[id])], "good"); s.happen("crown", "", [id]); s.ach(C.of[id].deed)

# ---------------------------------------------------------------- told and kept
## won, here. calm: days of peace, told in quarters and kept whole.
func state() -> Dictionary:
	var d := keep(); if d.has("calm"): d.calm = floorf(calm * 4.0) / 4.0
	return d
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary:
	var d := {}
	if won: d.won = won.duplicate()
	if here: d.here = here.duplicate()
	if calm > 0.0: d.calm = calm
	return d
func take(d: Dictionary) -> void:
	won = {}; here = []; calm = Wrath._num(d.get("calm"), 0.0, C.days, 0.0)
	var x: Variant = d.get("won")
	if x is Dictionary:
		for id: Variant in x: if (id is String or id is StringName) and C.of.has(id) and x[id] is int and x[id] >= 1: won[String(id)] = mini(x[id], MOST)
	x = d.get("here")
	if x is Array:
		for id: Variant in x.slice(0, 2 * C.of.size()): if (id is String or id is StringName) and won.has(String(id)) and not String(id) in here: here.append(String(id))
	s.mods_changed()
## What was won goes along into the next garden, where each way can be won once more.
func follow(old: Part) -> void: won = old.won.duplicate(); here = []; calm = 0.0; s.mods_changed()
