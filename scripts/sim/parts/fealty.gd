class_name Fealty extends Part
## Houses that are sworn to the crew: who may swear, what each pays in a day and how loyal it is, until it rebels or the crew lets it go. Whoever keeps the peace with a
## sworn house, or passes over its land, asks `sworn`. Also the yes or no that a crew of more than one is asked first. The numbers are in Data.FEALTY, the screen is the
## feature of the same name.

const D := Data.FEALTY

var oath := {}                  ## house -> {loyalty: 0 to D.loyalty, due: seconds until it pays, warned, told: it has said that it pays}
var shun := [0.0, 0.0, 0.0, 0.0]   ## seconds in which a house that broke its oath swears none
var still := false              ## for tests that count in plain numbers: nobody pays and no loyalty falls

# ---------------------------------------------------------------- the same on host and client
## Talents that an oath costs: nothing in the truce for their captain.
static func cost(level: int, mul: float, truce: float) -> float: return 0.0 if truce > 0.0 else D.gifts * Parley.unit(level, mul)
## Talents that one house pays in a day.
static func pays(level: int, mul: float) -> float: return maxf(10.0, snappedf(D.share * Parley.unit(level, mul), 10.0))
## Why that house does not swear, in words for players, or "". c: {house, level, rep: of all four, sworn: houses that are, war, raid: theirs is on the field, flood, truce: seconds, shun: seconds}.
## What it costs is asked apart, see `cost`.
static func why_not(c: Dictionary) -> String:
	if c.level < D.rank: return "A house swears to you once you are a %s" % Data.PROPHECIES[D.rank].title
	if c.house in c.sworn: return "They are sworn to you already"
	if c.war: return "You are at war with them"
	if c.raid: return "Not while their raid is on"
	if c.flood: return "Not in the flood"
	if c.shun > 0.0: return "They broke their oath. Ask again in %d minutes" % ceili(c.shun / 60.0)
	if c.sworn.size() >= D.most: return "%d houses are sworn to you already" % D.most
	if c.truce <= 0.0 and c.rep[c.house] < D.favour: return "They swear as your ally, or in the truce for their captain"
	return ""
## What this side knows of a house, for `why_not`.
func sight(house: int) -> Dictionary:
	return {house = house, level = s.level, rep = s.rep, sworn = oath.keys(), war = s.parts.war.at_war(house), raid = s.raid.get("house", -1) == house and not s.parts.raids.told().is_empty(),
		flood = s.ending(), truce = s.parts.wrath.truce[house], shun = shun[house]}
func sworn(house: int) -> bool: return oath.has(house)

# ---------------------------------------------------------------- asking the crew
## Alone it happens at once. Else the crew votes, and silence is no answer. done: what happens if they say yes, it looks itself whether that still fits.
func put_to_crew(key: String, question: String, p: Sim.P, done: Callable) -> void:
	if s.players.size() < 2: done.call(); return
	if not s.parts.votes.ask(key, question, ["Yes", "No"], s.players.keys(), D.ask, _voted.bind(done)): s.toast("The crew is asked that already", "bad", p.peer)
func _voted(i: int, _v: Vote, done: Callable) -> void:
	if i == 0: done.call()
	else: s.toast("The crew says no")

# ---------------------------------------------------------------- what is asked
## "fealty" [house], "release" [house].
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["fealty", "release"]: return false
	if a.size() != 1 or not a[0] is int or a[0] < 0 or a[0] > 3: return true
	var h: int = a[0]; var name: String = Data.HOUSES[h].name
	if act == "release":
		if not sworn(h): s.toast("They are not sworn to you", "bad", p.peer); return true
		put_to_crew("release%d" % h, "%s asks: release the %s?" % [p.name, name], p, _release.bind(h, p.name)); return true
	var why := _refusal(h)
	if why != "": s.toast(why, "bad", p.peer); return true
	var c := cost(s.level, s.cost_mul(), s.parts.wrath.truce[h])
	put_to_crew("fealty%d" % h, "%s asks: shall the %s swear to you%s?" % [p.name, name, " for %s talents" % Data.fmt(c) if c > 0.0 else ""], p, _swear.bind(h, p.name)); return true
## Why that house cannot be had for an oath now, the talents counted in.
func _refusal(house: int) -> String:
	var why := why_not(sight(house)); if why != "" or s.parts.dev.gratis(): return why
	var c := cost(s.level, s.cost_mul(), s.parts.wrath.truce[house]); return "You need %s talents more" % Data.fmt(ceilf(c - s.credits)) if s.credits < c else ""
func _swear(house: int, who: String) -> void:
	var why := _refusal(house)
	if why != "": s.toast("The %s swears no oath now: %s" % [Data.HOUSES[house].name, why], "bad"); return
	s.pay({}, cost(s.level, s.cost_mul(), s.parts.wrath.truce[house])); swear(house, who)
func _release(house: int, who: String) -> void:
	if not sworn(house): s.toast("The %s is not sworn to you any more" % Data.HOUSES[house].name, "bad"); return
	end(house)
	var L: Leaders = s.parts.leaders; s.parts.wrath.move(house, s.rep[house] + D.release * L.weigh(house, "released"), "released"); L.notice(house, "released")
	s.toast("%s released the %s" % [who, Data.HOUSES[house].name])

# ---------------------------------------------------------------- the oath
## The house is sworn from now on: whatever of theirs is on the way or asked goes home. Its rival, if sworn, likes that little.
func swear(house: int, who: String) -> void:
	oath[house] = {loyalty = D.start, due = D.day, warned = false, told = false}
	s.parts.parley.offers.erase(house); s.parts.parley._call_off(house); var w: Wrath = s.parts.wrath; w.full_of[house] = 0.0; w.grown[house] = 0.0; w._ask[house] = {}
	var d: Demands = s.parts.demands; if d.matter.get("house", -1) == house: d.matter = {}
	var e: Envoys = s.parts.envoys; if e.out.get(house, {}).get("job", "") == "sow": e.out.erase(house); s.toast("Your envoy comes home: the %s is sworn to you" % Data.HOUSES[house].name)
	s.toast("The %s is sworn to you" % Data.HOUSES[house].name, "good"); s.happen("fealty", who, [house])
	fall(Wrath.rival(house), D.rival)
## The oath is over, nothing more: what else comes of it is the caller's.
func end(house: int) -> void: oath.erase(house)
## A deed of a key of D.rise. Nothing for a house that is not sworn.
func rise(house: int, what: String) -> void: fall(house, D.rise[what])
## Loyalty changes by so much, up or down. Near the end the crew is told, at the end the house rebels.
func fall(house: int, n: float) -> void:
	if not sworn(house): return
	var q: Dictionary = oath[house]; q.loyalty = clampf(q.loyalty + n, 0.0, D.loyalty)
	if q.loyalty <= 0.001: _rebel(house); return
	if q.loyalty > D.warn + 0.001: q.warned = false
	elif not q.warned: q.warned = true; s.toast("The %s grows tired of its oath" % Data.HOUSES[house].name, "bad")
func _rebel(house: int) -> void:
	end(house); shun[house] = D.shun; s.toast("The %s broke its oath" % Data.HOUSES[house].name, "bad"); s.parts.war.declared_by(house, "rebels")

# ---------------------------------------------------------------- time
func second() -> void:
	var war: War = s.parts.war
	for h in 4: shun[h] = maxf(0.0, shun[h] - 1.0)
	for h: int in oath.keys(): if war.at_war(h): end(h)   # only out of a save that makes no sense
	if still or s.players.is_empty() or not s.raid.is_empty() or s.resting() or s.ending(): return
	for h: int in oath.keys():
		var q: Dictionary = oath[h]; q.due -= 1.0
		if q.due <= 0.0: q.due += D.day; _pay(h, q)
		fall(h, -D.fall / 60.0 * s.parts.leaders.nerve(h))
func _pay(house: int, q: Dictionary) -> void:
	var n := pays(s.level, s.cost_mul()); s.credits += n
	if not q.told: q.told = true; s.toast("The %s paid you %s talents, and will every day" % [Data.HOUSES[house].name, Data.fmt(n)], "good")

# ---------------------------------------------------------------- told and kept
## oath: house -> loyalty, whole points. shun: of each house, seconds in whole minutes.
func state() -> Dictionary:
	var d := {}
	if oath:
		d.oath = {}; for h: int in oath: d.oath[h] = ceili(oath[h].loyalty)
	if shun.max() > 0.0: d.shun = shun.map(func(x): return ceili(x / 60.0) * 60)
	return d
func keep() -> Dictionary:
	var d := {}
	if oath: d.oath = oath.duplicate(true)
	if shun.max() > 0.0: d.shun = shun.duplicate()
	return d
## A world from before, or a save that makes no sense: nobody is sworn.
func take(d: Dictionary) -> void:
	oath = {}; shun = Wrath._four(d.get("shun"), 0.0, D.shun)
	var x: Variant = d.get("oath")
	if not x is Dictionary: return
	for h: Variant in x:
		var q: Variant = x[h]
		if not (h is int and h >= 0 and h < 4 and q is Dictionary and oath.size() < D.most): continue
		var loyalty: float = Wrath._num(q.get("loyalty"), 0.0, D.loyalty, 0.0); if loyalty <= 0.001: continue
		oath[h] = {loyalty = loyalty, due = Wrath._num(q.get("due"), 0.0, D.day, D.day), warned = q.get("warned") is bool and q.warned, told = q.get("told") is bool and q.told}
