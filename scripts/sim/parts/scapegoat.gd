class_name Scapegoat extends Part
## After a disaster the crew lays the blame on one of them (Leviticus 16). Whoever is chosen wears horns until the next raid is over:
## raiders go for them first, they are harder to hurt and hit harder. It goes by name, so leaving and coming back changes nothing.

const KEY := "goat"
var goat := ""                     ## who bears it, "" nobody
var time_left := 0.0                ## seconds until the horns fall by themselves
var _id := ""                      ## of their machine, so that a stranger of the same name does not inherit them
var _asked: Array = []             ## Sim.P behind each option of the open question
var _lost: Array = []              ## when buildings were destroyed lately
var _grave := false                ## the raid that is on has broken enough to ask about, even if it is won
var _rest := 0.0                   ## seconds until the next question that no raid brings
var _due := -1.0                   ## seconds until a question from before the save is put, counted while two are there. Below 0: there is none
const KEY_NONE := ["Nobody", "Not one of us bears it"]   ## the last answer. The second is too long to be a name, for a crew with a Nobody in it

func _fair() -> Array: return s.players.values().filter(func(p: Sim.P): return p.fair)
func _is(p: Sim.P) -> bool: return goat != "" and p.name == goat and (_id == "" or p.id == _id)
func _goat() -> Sim.P:
	for p: Sim.P in s.players.values(): if _is(p): return p
	return null

# ---------------------------------------------------------------- another name
func renamed(from: String, to: String, shared: bool) -> void:
	if not shared and goat == from: goat = to
## Also where another still goes by the old name: the horns are on the machine.
func joined(p: Sim.P) -> void:
	if goat == "" or _id == "" or p.id != _id or goat == p.name: return
	goat = p.name; var m: Multitude = s.parts.get("multitude"); if m: m.blamed = goat   # the same goat, no news to them

# ---------------------------------------------------------------- the question
## Nobody is asked while they fight. A raid brings one question at the most, when it is over: always if it is lost, else if it broke much.
func heard(what: String, _who: String, _data: Array) -> void:
	match what:
		"lost":
			_lost.append(s.time); _lost = _lost.filter(func(t): return s.time - t <= Data.GOAT.within); if _lost.size() >= Data.GOAT.lost: _disaster()
		"giant_lost": _disaster()
		"flood": if _asked: _asked = []; s.parts.votes.drop(KEY)
		"raid":
			_lost.clear(); _grave = false; var v: Votes = s.parts.votes; if _asked and v.now() != v.of(KEY): _asked = []; v.drop(KEY); _grave = true   # it still stood in line
		"raid_lost", "raid_won":
			var ask := what == "raid_lost" or _grave; var borne := goat != ""; _over(); _lost.clear(); _grave = false; if ask and not borne: _ask()   # one goat for one raid
func _disaster() -> void:
	if not s.raid.is_empty(): _grave = true
	elif _rest <= 0.0: _ask()
func _ask() -> void:
	_lost.clear(); if goat != "" or _asked or not s.rules.pranks or s.ending(): return
	var l := _fair(); if l.size() < 2: return
	var none: String = KEY_NONE[int(l.any(func(p): return p.name.to_lower() == "nobody"))]; _due = -1.0
	var v: Votes = s.parts.votes; if v.ask(KEY, Data.GOAT.ask, l.map(func(p): return p.name) + [none], l.map(func(p): return p.peer), Data.GOAT.vote, _chosen, l.size()): _asked = l; _rest = Data.GOAT.rest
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
	if _asked: _rest = Data.GOAT.rest; _watch()   # counts from the answer
	else: _rest = maxf(0.0, _rest - dt)
	if _due >= 0.0 and _fair().size() >= 2: _due -= dt; if _due < 0.0: _grave = not s.raid.is_empty(); if not _grave: _ask()
	if goat == "": return
	time_left -= dt * s.mod("wane"); var p := _goat(); if time_left <= 0.0 or not s.rules.pranks or p and p.out: _fall()
## Where the goat is and how far raiders come for them, nearer than anything else. No reach: nobody to be had.
func bait() -> Vector3:
	var p := _goat() if goat != "" else null; return Vector3(p.pos.x, p.pos.z, Data.GOAT.near) if p and p.fair and p.dead <= 0.0 and s.exposed(p) else Vector3(0, 0, -1)
## What a wound of theirs is multiplied with, and a blow.
func ward(p: Sim.P) -> float: return Data.GOAT.ward if _is(p) else 1.0
func might(p: Sim.P) -> float: return Data.GOAT.might if _is(p) else 1.0

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary: return {goat = goat, left = time_left} if goat != "" and _goat() else {}
func keep() -> Dictionary:
	var d := {}; if goat != "": d = {goat = goat, left = time_left}; if _id != "": d.id = _id
	if _rest > 0.0: d.rest = _rest
	if _grave or _asked or _due >= 0.0: d.due = true   # no question is saved. During a raid it waits for the end of it
	return d
func take(d: Dictionary) -> void:
	_fall(); var t: float = d.left if d.get("left") is float or d.get("left") is int else 0.0
	if d.get("goat") is String and d.goat != "" and is_finite(t) and t > 0.0: goat = d.goat; time_left = minf(t, Data.GOAT.time); _id = SimRoster.hex_id(d.get("id", ""))
	var r: float = d.rest if d.get("rest") is float or d.get("rest") is int else 0.0; _rest = clampf(r, 0.0, Data.GOAT.rest) if is_finite(r) else 0.0; _due = Data.GOAT.gather if d.get("due") is bool and d.due else -1.0
