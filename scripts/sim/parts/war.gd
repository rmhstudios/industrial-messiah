class_name War extends Part
## War with a house: whoever breaks their works or their fortress or defeats their captain does it in a war, or it is treachery. War begins some time after
## it was declared, at once when their raid comes upon the base or by treachery, and ends with peace, with their captain's truce, or when their favour is
## back at neutral. After treachery other houses stand together against the crew for a while. `Wrath` asks here before a blow has its price, and tells when
## favour rises. An ally or a sworn house may agree to a trial of arms instead, in which their captain is fought without either. The numbers are in Data.WAR and
## Data.TRIAL.

const D := Data.WAR; const T := Data.TRIAL

var begun: Array = []    ## houses at war with the crew
var soon := {}           ## house -> seconds until the war that was declared on it begins
var league := {}         ## {victim, left: seconds, others: [house, ...]}, empty: none
var trial := {}          ## the trial of arms that is agreed: {house, left: seconds of play}, empty: none
var _warned := {}        ## peer -> {house, or house + 4 once war is declared: seconds until they are told again}

func at_war(house: int) -> bool: return house in begun or soon.has(house)
## May that house be struck? The one place that says so.
func fair(house: int) -> bool: return house in begun
func members() -> Array: return [league.victim] + league.others if league else []
func tried(house: int) -> bool: return trial.get("house", -1) == house

# ---------------------------------------------------------------- how it begins
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["war", "trial"]: return false
	if a.size() != 1 or not a[0] is int or a[0] < 0 or a[0] > 3: return true
	var h: int = a[0]
	if act == "trial": _ask_trial(p, h)
	elif at_war(h): s.toast("You are at war with them already" if fair(h) else "War with them is declared already", "bad", p.peer)
	else: s.parts.fealty.put_to_crew("war%d" % h, "%s asks: declare war on the %s?" % [p.name, Data.HOUSES[h].name], p, _voted.bind(h, p.name))
	return true
func _voted(h: int, who: String) -> void:
	if at_war(h): s.toast("War with the %s is declared already" % Data.HOUSES[h].name, "bad"); return
	declare(h, who)
## Whatever they thought of you and whatever was agreed: it is all over now, and nobody calls that breaking your word.
func declare(house: int, who: String) -> void:
	var rival := Wrath.rival(house); _arm(house); s.parts.wrath.move(rival, s.rep[rival] + D.glad, "glad")
	s.toast("%s declared war on the %s. It begins in %s" % [who, Data.HOUSES[house].name, _span(D.arm)], "bad"); s.happen("war", who, [house])
## The house declares it on the crew, for a tribute refused. No rival is glad of it: nobody of the crew chose this.
func declared_by(house: int, what := "war_on") -> void:
	if at_war(house): return
	_arm(house); s.toast("The %s declares war on you. It begins in %s" % [Data.HOUSES[house].name, _span(D.arm)], "bad"); s.happen(what, "", [house])
func _arm(house: int) -> void:
	var w: Wrath = s.parts.wrath; w.truce[house] = 0.0; _drop(house); _unswear(house)
	w.move(house, minf(s.rep[house], D.declared), "war", false)
	soon[house] = float(D.arm); _tell(house, "declared")
## A raid of a hostile house has come upon the base: they struck first. The first raid of all and the great one may be of a house that is not, and mean no war.
func raided(house: int) -> void:
	var w: Wrath = s.parts.wrath; if fair(house) or not w.hostile(house): return
	_enter(house); _tell(house, "begun"); s.toast("You are at war with the %s: they struck first" % Data.HOUSES[house].name, "bad")
## Works or a stronghold of theirs are broken, or their captain is defeated, asked before it has its price. In a war false, and the price is the plain one.
## Without one it is treachery: the price is paid here, and true.
func struck(house: int) -> bool:
	if fair(house): return false
	var w: Wrath = s.parts.wrath; var parley: Part = s.parts.get("parley"); var was: float = s.rep[house]; w.truce[house] = 0.0
	var word: bool = parley != null and parley.broke_word(house)
	_enter(house); w.move(house, minf(was + D.treachery, D.worst[Wrath.bond(was)]) + (Data.PARLEY.broken if word else 0.0), "treachery", false)
	for h in 4: if h != house: w.move(h, s.rep[h] + D.others, "treachery", false)
	var others := range(4).filter(func(h): return h != house and w.truce[h] <= 0.0 and not s.parts.fealty.sworn(h) and s.rep[h] < D.joins and (h != Wrath.rival(house) or s.rep[h] < Data.BONDS.levels.neutral))
	for h: int in others: _enter(h); w.move(h, minf(s.rep[h], D.declared), "treachery", false)
	if others: league = {victim = house, left = float(D.league), others = others}
	s.emit.call("war", [house, "treachery", others.duplicate()], 0)
	var name: String = Data.HOUSES[house].name; var with: String = Part.names(others.map(func(h): return "the " + Data.HOUSES[h].name)) if others else ""
	s.toast("Treachery against the %s. Every house thinks less of you" % name + (", and you are at war with %s too" % with if others else ""), "bad")
	s.happen("treachery", "", [house]); return true
func _enter(house: int) -> void:
	soon.erase(house); if not house in begun: begun.append(house); begun.sort()
	_drop(house); _unswear(house)
func _drop(house: int) -> void: var p: Part = s.parts.get("parley"); if p: p.drop(house)
## Whoever is at war with the crew is not sworn to it.
func _unswear(house: int) -> void: var p: Part = s.parts.get("fealty"); if p: p.end(house)
func _tell(house: int, what: String, others := []) -> void: s.emit.call("war", [house, what, others], 0)
static func _span(sec: float) -> String: var m := ceili(sec / 60.0); return "%d seconds" % ceili(sec) if sec < 60.0 else "1 minute" if m == 1 else "%d minutes" % m

# ---------------------------------------------------------------- a trial of arms
## Why that house agrees to no trial, in words for players, or "". c: {house, rep: of that house, sworn: houses that are, war, raid: theirs is on the field,
## flood, stands: its captain sits in his keep, fallen: he was defeated in this garden, trial: the house whose trial is agreed, -1: none}.
static func why_no_trial(c: Dictionary) -> String:
	if c.trial == c.house: return "The trial is agreed"
	if c.war: return "You are at war with them"
	if not c.house in c.sworn and c.rep < T.favour: return "They agree as your ally, or sworn to you"
	if c.fallen: return "You have defeated their captain in this garden"
	if not c.stands: return "Their captain is not in his keep"
	if c.raid: return "Not while their raid is on"
	if c.flood: return "Not in the flood"
	if c.trial >= 0: return "One trial at a time. The %s waits for you" % Data.HOUSES[c.trial].name
	return ""
## What this side knows, for `why_no_trial`.
func sight(house: int) -> Dictionary:
	var keeps: KeepRules = s.parts.keep
	return {house = house, rep = s.rep[house], sworn = s.parts.fealty.oath.keys(), war = at_war(house), raid = s.raid.get("house", -1) == house and not s.parts.raids.told().is_empty(),
		flood = s.ending(), stands = keeps.awaits(house), fallen = Keeps.IDS[house] in keeps.felled(), trial = trial.get("house", -1)}
func _ask_trial(p: Sim.P, h: int) -> void:
	var why := why_no_trial(sight(h)); if why != "": s.toast(why, "bad", p.peer); return
	s.parts.fealty.put_to_crew("trial%d" % h, "%s asks: ask the %s for a trial of arms?" % [p.name, Data.HOUSES[h].name], p, _agree.bind(h))
func _agree(h: int) -> void:
	var why := why_no_trial(sight(h))
	if why != "": s.toast("The %s agrees to no trial now: %s" % [Data.HOUSES[h].name, why], "bad"); return
	trial = {house = h, left = T.time}; s.toast("The %s agrees to a trial of arms. Defeat %s in his keep within %d minutes" % [Data.HOUSES[h].name, Data.KEEPS.captains[h], int(T.time / 60.0)], "good")
## Their captain was defeated in the trial, see `Wrath.captain`: nobody calls that war or treachery, and no truce comes of it.
func lost_trial(h: int) -> void:
	trial = {}; s.parts.wrath.move(h, s.rep[h] + T.honour, "trial")
	s.toast("%s lost the trial with honour" % Data.KEEPS.captains[h], "good")
func _end_trial(words: String) -> void:
	var h: int = trial.house; trial = {}; s.toast(words % Data.HOUSES[h].name, "bad")
## Once a second. It is over if war comes of something else, if the crew is beaten in the keep, or when the time is up. A fight that has begun is fought to its end.
func _trial_second() -> void:
	if trial.is_empty(): return
	var h: int = trial.house; var keeps: KeepRules = s.parts.keep
	if at_war(h) or s.ending() or not keeps.awaits(h): _end_trial("The trial of arms with the %s is off"); return
	if s.players.is_empty(): return
	var folk := keeps.within(h)
	if not folk.is_empty() and folk.all(func(p: Sim.P): return p.dead > 0.0): _end_trial("You were beaten. The trial of arms with the %s is over"); return
	if keeps.fighting(h): trial.left = maxf(trial.left, 120.0); return   # and enough is left to walk back in if another machine takes over the world meanwhile
	trial.left -= 1.0
	if trial.left <= 0.0: _end_trial("The time for the trial of arms with the %s is over")

# ---------------------------------------------------------------- how it ends
## Their favour has risen to neutral or better, see `Wrath.move`.
func ease(house: int) -> void: over(house)
func over(house: int) -> void:
	if not at_war(house): return
	var declared := soon.has(house); soon.erase(house); begun.erase(house)
	if league:
		if league.victim == house: league = {}
		else: league.others.erase(house); if league.others.is_empty(): league = {}
	_tell(house, "over"); s.toast("War is no longer declared on the %s" % Data.HOUSES[house].name if declared else "The war with the %s is over" % Data.HOUSES[house].name, "good")

# ---------------------------------------------------------------- those who stand together
## Some way into a raid of one of the league, another of them sends a band along. `Raids.pace` asks until it has come.
func join_raid(r: Dictionary) -> void:
	if not r.house in members() or r.get("band", 0) == 0: return
	var raids: Raids = s.parts.raids; if raids.awake() >= Data.WRATH.awake: return   # as soon as there is room
	var l := members().filter(func(h): return h != r.house); var h: int = l[s.rng.randi() % l.size()]; var far := Vector2.from_angle(r.ang) * 215.0
	if s.parts.wrath.muster("raid", h, far, r.budget * D.share, {band = r.band, pay = Data.WRATH.pay}) == 0: return
	raids._fit(0); raids._ways(); r.n = raids.men().size(); r.joined = h; s.toast("The %s marches with them" % Data.HOUSES[h].name, "bad", 0, far)

# ---------------------------------------------------------------- time, and who comes too near
func second() -> void:
	_trial_second()
	for h: int in soon.keys():
		soon[h] -= 1.0
		if soon[h] <= 0.0: _enter(h); _tell(h, "begun"); s.toast("War with the %s has begun" % Data.HOUSES[h].name, "bad")
	if league: league.left -= 1.0; if league.left <= 0.0: league = {}; s.toast("The houses no longer stand together against you", "good")
	for seen: Dictionary in _warned.values(): for k: int in seen.keys(): seen[k] -= 1.0; if seen[k] <= 0.0: seen.erase(k)
	var l := sites(); if l.is_empty(): return
	for p: Sim.P in s.players.values():
		if p.dead > 0.0: continue
		for q: Array in l:
			var h: int = q[0]; var key := h + (4 if soon.has(h) else 0)
			if fair(h) or p.p2().distance_to(q[1]) > D.warn or _warned.get(p.peer, {}).has(key): continue
			_warned.get_or_add(p.peer, {})[key] = float(D.again); var name: String = Data.HOUSES[h].name
			s.toast("War with the %s begins in %s. An attack on them before that is treachery" % [name, _span(soon[h])] if soon.has(h) else "This %s is held by the %s. To attack it without declaring war is treachery. Declare war in the market, under Contracts" % [q[2], name], "bad", p.peer)
## What of theirs stands and may be attacked: [[house, place, what it is], ...].
func sites() -> Array:
	var l := []; var works: Part = s.parts.get("diggings"); var forts: Part = s.parts.get("strongholds"); var keeps: Part = s.parts.get("keep")
	if works is Diggings and works._on: for w in works.list: if w.present and not w.broken: l.append([w.q.house, w.q.at, "manna works"])
	if forts is Strongholds and forts._on: for h in forts.list: if h.q.kind != Strongholds.SQUATTERS and not h.broken: l.append([h.q.house, h.q.at, "fortress"])
	if keeps is KeepRules and keeps._on: for k in keeps.list: if k.stands and not k.own and not k.fallen and not k.never and not tried(k.h): l.append([k.h, Keeps.frame(s.terrain, k.id) * (Keeps.pairs(k.id, "G")[0][0] as Vector2), "keep"])
	return l

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary:
	var d := {}
	if begun: d.at = begun.duplicate()
	if soon:
		d.soon = {}; for h: int in soon: d.soon[h] = ceili(soon[h])
	if league: d.league = [league.victim, ceili(league.left), league.others.duplicate()]
	if trial: d.trial = [trial.house, ceili(trial.left / 60.0) * 60]
	return d
func keep() -> Dictionary:
	var d := {}
	if begun: d.at = begun.duplicate()
	if soon: d.soon = soon.duplicate()
	if league: d.league = [league.victim, league.left, league.others.duplicate()]
	if trial: d.trial = trial.duplicate()
	return d
static func _house(x: Variant) -> bool: return x is int and x >= 0 and x < 4
func take(d: Dictionary) -> void:
	begun = []; soon = {}; league = {}; trial = {}; _warned = {}
	var x: Variant = d.get("at")
	if x is Array:
		for h: Variant in x: if _house(h) and not h in begun: begun.append(h)
	x = d.get("soon")
	if x is Dictionary:
		for h: Variant in x: if _house(h) and not h in begun: var t: float = Wrath._num(x[h], 0.0, D.arm, 0.0); if t > 0.0: soon[h] = t
	x = d.get("league")
	if x is Array and x.size() == 3 and _house(x[0]) and x[0] in begun and x[2] is Array:
		var others := []; for h: Variant in x[2]: if _house(h) and h != x[0] and h in begun and not h in others: others.append(h)
		var t: float = Wrath._num(x[1], 0.0, D.league, 0.0); if t > 0.0 and others: league = {victim = x[0], left = t, others = others}
	x = d.get("trial")
	if x is Dictionary and _house(x.get("house")) and not at_war(x.house):
		var left: float = Wrath._num(x.get("left"), 0.0, T.time, 0.0); if left > 0.0: trial = {house = x.house, left = left}
