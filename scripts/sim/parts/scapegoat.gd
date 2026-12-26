class_name Scapegoat extends Part
## After a disaster the crew lays the blame on one of them (Leviticus 16). Whoever is chosen wears horns until the next raid is over:
## raiders go for them first, they are harder to hurt and hit harder. It goes by name, so leaving and coming back changes nothing.

const KEY := "goat"
var goat := ""                     ## who bears it, "" nobody
var time_left := 0.0                ## seconds until the horns fall by themselves
var _id := ""                      ## of their machine, so that a stranger of the same name does not inherit them
var _asked: Array = []             ## Sim.P behind each option of the open question
var _lost: Array = []              ## when buildings were destroyed lately

func _fair() -> Array: return s.players.values().filter(func(p: Sim.P): return p.fair)
func _is(p: Sim.P) -> bool: return goat != "" and p.name == goat and (_id == "" or p.id == _id)
func _goat() -> Sim.P:
	for p: Sim.P in s.players.values(): if _is(p): return p
	return null

# ---------------------------------------------------------------- the question
func heard(what: String, _who: String, _data: Array) -> void:
	match what:
		"lost":
			_lost.append(s.time); _lost = _lost.filter(func(t): return s.time - t <= Data.GOAT.within); if _lost.size() >= Data.GOAT.lost: _disaster()
		"giant_lost": _disaster()
		"raid_lost": var borne := goat != ""; _over(); if not borne: _disaster()   # one goat for one raid
		"raid_won": _over()
func _disaster() -> void:
	_lost.clear(); if goat != "" or _asked or not s.rules.pranks: return
	var l := _fair(); if l.size() < 2: return
	var v: Votes = s.parts.votes; if v.ask(KEY, "Who shall bear it?", l.map(func(p): return p.name) + ["Nobody"], l.map(func(p): return p.peer), Data.GOAT.vote, _chosen, l.size()): _asked = l
func _stands(p: Sim.P) -> bool: return p.fair and s.players.get(p.peer) == p
## Whoever left or opted out can no longer be chosen, nor choose. With fewer than two there is nothing left to ask.
func _watch() -> void:
	var v: Votes = s.parts.votes; var n := 0
	for i in _asked.size():
		if _stands(_asked[i]): n += 1; continue
		var q := v.of(KEY); q.void_option(i); if not _asked[i].fair: q.leave(_asked[i].peer)
	if n < 2 or not s.rules.pranks: _asked = []; v.drop(KEY)
func _chosen(i: int, _v: Vote) -> void:
	var l := _asked; _asked = []; if i < 0 or i >= l.size() or not _stands(l[i]): return
	goat = l[i].name; _id = l[i].id; time_left = Data.GOAT.time; s.parts.chronicles.tell("goat", goat, [])

# ---------------------------------------------------------------- the horns
func _fall() -> void: goat = ""; _id = ""; time_left = 0.0
## The raid is over, and what it broke is paid for. Whoever still stands has borne it.
func _over() -> void:
	if goat == "": return
	_lost.clear(); var p := _goat(); var name := goat; _fall(); if p and p.dead <= 0.0: s.parts.chronicles.tell("vindicated", name, [])
## Runs before the votes do, so nobody is chosen in the tick they left.
func tick(dt: float) -> void:
	if _asked: _watch()
	if goat == "": return
	time_left -= dt; var p := _goat(); if time_left <= 0.0 or not s.rules.pranks or p and not p.fair: _fall()
## The goat, if raiders there would rather have them than anything else.
func prey(at: Vector2) -> Sim.P:
	if goat == "": return null
	var p := _goat(); return p if p and p.fair and p.dead <= 0.0 and p.vehicle == 0 and p.p2().distance_to(at) <= Data.GOAT.near else null
## What a wound of theirs is multiplied with, and a blow.
func ward(p: Sim.P) -> float: return Data.GOAT.ward if _is(p) else 1.0
func might(p: Sim.P) -> float: return Data.GOAT.might if _is(p) else 1.0

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary: return {goat = goat, left = time_left} if goat != "" and _goat() else {}
func keep() -> Dictionary:
	if goat == "": return {}
	var d := {goat = goat, left = time_left}; if _id != "": d.id = _id
	return d
func take(d: Dictionary) -> void:
	_fall(); var t: float = d.left if d.get("left") is float or d.get("left") is int else 0.0
	if d.get("goat") is String and d.goat != "" and is_finite(t) and t > 0.0: goat = d.goat; time_left = minf(t, Data.GOAT.time); _id = Sim.hex_id(d.get("id", ""))
