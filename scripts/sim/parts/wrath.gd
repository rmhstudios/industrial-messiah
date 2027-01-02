class_name Wrath extends Part
## What each house thinks of the crew, and what comes of it. Everything the crew does moves one relationship per house, `Sim.rep`, from sworn enemy to ally: see Data.BONDS.
## Whatever lowers it also stirs that house up, in points that nobody is shown: see Data.WRATH. How it stands with you says what it may send, and how stirred up it is says when:
## a party each time that has grown by a step, a raid on the base when the measure is full. No clock sends anybody: whoever does nothing is left alone.
## It also knows every band of raiders there is, so that whatever counts them or sends them home means those of one band.

const W := Data.WRATH; const B := Data.BONDS
const CALLED := {sworn = "a sworn enemy", friend = "a friend", ally = "an ally"}   ## a level in a sentence, where its id will not do
## What moved a relationship, in words for players.
const WHY := {works = "a works broken", dig = "a load dug by hand", giant = "a giant on its land", load = "loads of the autopilot", charter = "a charter on its land", wreck = "a lost harvester taken", stronghold = "a stronghold broken", failed = "a contract failed",
	filled = "a contract filled", bargain = "a bargain struck", beg = "talents for nothing", broken = "a pact broken", quit = "a pact ended", held = "held back by a bargain", war = "war declared", released = "you let them go", glad = "war on its rival", treachery = "treachery", gift = "a gift", rival = "a favour to its rival", heal = "left in peace", fade = "old favours are forgotten", before = "how you stood before", captain = "its captain fell", told = "somebody said so",
	greeted = "a greeting returned", slighted = "a greeting thrown back", defied = "you defied its rival", met = "a demand met", refused = "a demand refused", silence = "silence taken as an insult",
	stood = "you stood with them", against = "you stood against them", aside = "you stood aside", won = "a fight won with your help",
	courted = "your envoy at their court", caught = "your envoy caught spying", trial = "he lost with honour"}
var last := [[], [], [], []]          ## what moved each relationship last, and by how much: [key of WHY, change]
var dear := [0.0, 0.0, 0.0, 0.0]      ## seconds until a gift to that house costs what the first did
var truce := [0.0, 0.0, 0.0, 0.0]     ## seconds of peace that are left after its captain fell
var held := [0, 0, 0, 0]              ## how many of its strongholds are broken
var eased := 0.0                      ## seconds until loads of the autopilot count again
var full_of := [0.0, 0.0, 0.0, 0.0]   ## how stirred up each house is. At `need()` it raids, if it is hostile
var grown := [0.0, 0.0, 0.0, 0.0]     ## by how much since its last party. Below 0: a gift is worth more than what was done
var party_t := 0.0                    ## seconds until another party may come
var coming := -1                      ## the house whose raid is only waiting for `Sim.raid_t`
var lesson := false                   ## it is the first of all, which comes however that house thinks of you
var parties := 0                      ## how many have come. The first is a small one
var towed := []                       ## numbers in Data.WRECKS that somebody has hooked on before
## id -> {kind: "party", "raid" or "hold", house, at, from: where they came from, t: seconds of `state`, after: what they want, or 0, ...}. A party's state is
## "gather" (nobody is there yet), "lie" (in wait), "go" or "leave". hold: {id, at, yaw, left}, the harvester in their chains.
var bands := {}
var _ids := 1; var _ask := [{}, {}, {}, {}]; var _fleet := 1.0; var _came := -1e9   ## _ask: the last decision against each house that has a place: {what, id or at, sure}. _fleet: points that autopilots may still bring. _came: when the last raid was sent

# ---------------------------------------------------------------- how it stands with whom
## "sworn", "hostile", "neutral", "friend" or "ally".
static func bond(x: float) -> String:
	var r := "sworn"; for k: String in B.levels: if x >= B.levels[k]: r = k
	return r
static func rival(house: int) -> int: return (house + 2) % 4
func friendly(house: int) -> bool: return s.rep[house] >= B.levels.friend
## Nobody of theirs sets out against you.
func at_peace(house: int) -> bool: return truce[house] > 0.0 or friendly(house) or _still(house)
## Do they raid at all?
func hostile(house: int) -> bool: return truce[house] <= 0.0 and not _still(house) and s.rep[house] < B.levels.neutral
## What was bargained, see the part `parley`, or sworn, see the part `fealty`.
func _still(house: int) -> bool: var p: Part = s.parts.get("parley"); return p != null and p.still(house) or _sworn(house)
func _sworn(house: int) -> bool: var p: Part = s.parts.get("fealty"); return p != null and p.sworn(house)
func _loyal(house: int, what: String) -> void: var p: Part = s.parts.get("fealty"); if p: p.rise(house, what)
func _pact(house: int, id: String) -> bool: var p: Part = s.parts.get("parley"); return p != null and p.holds(house, id)
## A blow without a war: then `War` has taken the price of it already.
func _struck(house: int) -> bool: var p: Part = s.parts.get("war"); return p != null and p.struck(house)
func _war(house: int) -> bool: var p: Part = s.parts.get("war"); return p != null and p.at_war(house)
## As far as it can go: in a truce it stays neutral at least, and next to a friend its rival is neutral at most.
func clamped(house: int, to: float) -> float: return clampf(to, B.levels.neutral if truce[house] > 0.0 else -100.0, B.levels.friend - 1.0 if friendly(rival(house)) else 100.0)
## The one place where a deed changes a relationship. Why it did is noted by the part `opinions`, which lets it fade.
func move(house: int, to: float, why: String, loud := true) -> void:
	var was: float = s.rep[house]; to = clamped(house, to); if to == was: return
	s.rep[house] = to; s.parts.opinions.note(house, why, to - was); last[house] = [why, roundi(to - was)]; var k := bond(to)
	if loud and k != bond(was): s.toast("%s is now %s: %s" % [Data.HOUSES[house].name, CALLED.get(k, k), WHY[why]], "good" if to > was else "bad")
	if to > was and to >= B.levels.neutral: var war: Part = s.parts.get("war"); if war: war.ease(house)   # back at neutral: the war is over
## Something done to a house, or for it. What is good for one is first of all bad for its rival.
func deed(house: int, what: String) -> void:
	var L: Leaders = s.parts.leaders; var n: float = B[what] * L.weigh(house, what)
	if n > 0.0: move(rival(house), s.rep[rival(house)] + B.rival * L.weigh(rival(house), "rival"), "rival"); anger(rival(house), W.filled)
	move(house, s.rep[house] + n, what); L.notice(house, what)
## Works or a stronghold of theirs are broken. In a war it costs what it costs, without one it is treachery, see `War.struck`.
func broke(house: int, what: String, at: Vector2) -> void:
	if not _struck(house): move(house, s.rep[house] + B[what] * s.parts.leaders.weigh(house, what), what)
	s.parts.leaders.notice(house, what); anger(house, W[what], {what = what, at = at})
## What a gift costs whoever has that rank and size of crew. `step`: how many of the last ones that house still remembers.
static func price_at(rank: int, mul: float, step: int) -> float: return snappedf(200.0 * pow(2.1, minf(rank, 12)) * mul, 10.0) * pow(B.dearer, step)
func step_of(house: int) -> int: return ceili(dear[house] / B.cool)
func price(house: int) -> float: return price_at(s.level, s.cost_mul(), step_of(house))
func gift(p: Sim.P, house: int) -> void:
	var c := price(house); if s.rep[house] >= 100.0: return
	if _war(house): s.toast("They take no gifts in a war. Offer them peace", "bad", p.peer); return
	if s.credits < c: s.toast("A gift to them costs %s talents" % Data.fmt(c), "bad", p.peer); return
	s.credits -= c; dear[house] = minf(dear[house] + B.cool, B.cool * 20.0); deed(house, "gift"); soothe(house); _loyal(house, "gift")
func filled(house: int) -> void: deed(house, "filled"); _loyal(house, "filled")
func failed(house: int) -> void: deed(house, "failed"); anger(house, W.failed)
## `Raids` and the keeps tell when they break one. As long as you hold it their raids are smaller.
func stronghold(house: int, at: Vector2) -> void: held[house] += 1; broke(house, "stronghold", at)
func regained(house: int) -> void: held[house] = maxi(0, held[house] - 1)
## The captain in the keep of that house has fallen. In a war they keep the peace for a while and the war is over. Without one it is treachery, and there is no peace.
func captain(house: int) -> void:
	var war_: Part = s.parts.get("war"); if war_ and war_.tried(house): war_.lost_trial(house); return
	if _struck(house): anger(house, W.stronghold); return
	if truce[house] > 0.0: return
	truce[house] = B.truce; full_of[house] = 0.0; grown[house] = 0.0; _ask[house] = {}; move(house, 0.0, "captain", false); s.parts.opinions.only(house, "captain")
	var war: Part = s.parts.get("war"); if war: war.over(house)
	s.toast("%s keeps the peace for %d hours: you defeated its captain" % [Data.HOUSES[house].name, roundi(B.truce / 3600.0)], "good")
## What a contract with that house pays, of the usual.
func pays(house: int) -> float: return B.pays.get(bond(s.rep[house]), 1.0) * (Data.PARLEY.pays if _pact(house, "trade") else 1.0)
## Another house is at the walls: who sends fighters to help, or -1. The best friend of those who are allies, or who promised their help.
func ally_for(foe: int) -> int:
	var best := -1; for h in 4: if h != foe and (s.rep[h] >= B.levels.ally or _pact(h, "aid") or _sworn(h)) and not _war(h) and (best < 0 or s.rep[h] > s.rep[best]): best = h
	return best
## How large a raid of that house is, of the usual.
func might(house: int) -> float: var works: Part = s.parts.get("diggings"); return (B.large if bond(s.rep[house]) == "sworn" else 1.0) * maxf(0.2, 1.0 - B.held * held[house] - (Data.DIGGINGS.less * works.broken_of(house) if works else 0.0))
## In a world from before two rivals may both be friends.
func _pairs() -> void: for h in 4: if friendly(h) and s.rep[rival(h)] >= s.rep[h]: s.rep[h] = B.levels.friend - 1.0
## Once a second, whatever day it is.
func _bonds_second() -> void:
	_pairs(); eased = maxf(0.0, eased - 1.0)
	for h in 4:
		dear[h] = maxf(0.0, dear[h] - 1.0)
		if truce[h] > 0.0: truce[h] -= 1.0; if truce[h] <= 0.0: truce[h] = 0.0; s.toast("The truce with the %s is over" % Data.HOUSES[h].name, "bad")

# ---------------------------------------------------------------- what stirs up whom
## The house of the field there, or of the nearest.
func house_at(q: Vector2) -> int:
	var i := s.spice.erg_at(q); var bd := INF; if i >= 0: return s.parts.feuds.of(i)
	for k in Data.ERGS.size(): var d := q.distance_to(Data.erg_center(k)) - float(Data.ERGS[k].r); if d < bd: bd = d; i = k
	return s.parts.feuds.of(i)
## What a full measure is for as many as are here.
func full() -> float: return W.raid * (1.0 + W.more * (maxi(1, s.players.size()) - 1))
## And for that house: a sworn enemy does not wait for all of it, and neither does a bold leader.
func need(house: int) -> float: return full() * (B.sworn if bond(s.rep[house]) == "sworn" else 1.0) / s.parts.leaders.nerve(house)
## A friend is not stirred up by anything, and a house that keeps the peace by nothing at all. Before rank 3 nobody raids, so it stops just short of that. Parties go on.
func anger(house: int, n: float, ask := {}) -> void:
	n *= s.mod("raids"); if n <= 0.0 or truce[house] > 0.0 or friendly(house) or _pact(house, "peace") or _sworn(house): return
	full_of[house] += n; grown[house] += n; if s.level < 3: full_of[house] = minf(full_of[house], need(house) - 1.0)
	if ask: _ask[house] = ask
func dug(e: Sim.Ent) -> void:
	var k := "giant" if Data.GIANTS.has(e.sub) else "dig"; var h := house_at(e.pos); e.wroth = true; if _pact(h, "passage") or _sworn(h): return
	deed(h, k); anger(h, W[k], {what = "dig", id = e.id})
## An autopilot has unloaded. What it still carries of a load that a house saw dug by hand counts no second time.
func brought(e: Sim.Ent) -> void:
	if e.wroth: e.wroth = false; return
	if not e.dug.is_finite(): return
	var h := house_at(e.dug); if _pact(h, "passage") or _sworn(h): return
	var n := minf(W.load, _fleet); if n > 0.0: _fleet -= n; anger(h, n, {what = "load", id = e.id})
	if eased <= 0.0: eased = B.loads; deed(h, "load")
func chartered(field: int) -> void:
	var h: int = s.parts.feuds.of(field); if _sworn(h): return
	deed(h, "charter"); anger(h, W.charter, {what = "charter", at = Data.erg_center(field)})
## They lie in wait for it, whatever else was done to them.
func hooked(e: Sim.Ent) -> void:
	if e.home in towed: return
	towed.append(e.home); if _pact(house_at(e.pos), "passage") or _sworn(house_at(e.pos)): return
	deed(house_at(e.pos), "wreck"); anger(house_at(e.pos), W.wreck, {what = "wreck", id = e.id, sure = true})
## However many are sent at once, they buy no more than one gift's worth of quiet beforehand.
func soothe(house: int) -> void: full_of[house] = maxf(0.0, full_of[house] - W.gift); grown[house] = maxf(-W.gift, grown[house] - W.gift)
## The house that likes you least. Of several the one that is stirred up the most, or any of them. One that keeps the peace only if they all do.
func angriest() -> int:
	var l := range(4).filter(func(h): return truce[h] <= 0.0 and not _still(h)); if l.is_empty(): l = range(4)
	var least: float = l.map(func(h): return s.rep[h]).min(); l = l.filter(func(h): return s.rep[h] == least); var most: float = l.map(func(h): return full_of[h]).max()
	l = l.filter(func(h): return full_of[h] == most); return l[s.rng.randi() % l.size()]
## Rank 3 is a decision, too: the first raid is on its way, whatever was done until now.
func grown_up() -> void: if s.raid_t < W.never: coming = angriest(); lesson = true; s.raid_t = W.first

# ---------------------------------------------------------------- who comes when
## Asked every second: the house that raids now, or -1. A minute goes by between the last drop and the horn, and the raid waits until a party is gone.
func due() -> int:
	if s.level < 3 or s.mod("raids") <= 0.0: return -1
	var seen: Visions = s.parts.get("visions"); var next := seen.bound() if seen else -1   # a vision has said who comes, and when
	if coming >= 0 and (_still(coming) or not lesson and not hostile(coming)): coming = -1; lesson = false   # they think better of you by now, or gave their word
	if next >= 0 and seen.early(): return -1
	if coming < 0:
		for h in 4: if _raids(h) and (next < 0 or h == next) and (coming < 0 or full_of[h] / need(h) > full_of[coming] / need(coming)): coming = h
		if coming >= 0: s.raid_t = W.warn
	if coming >= 0 and fighting(): s.raid_t = maxf(s.raid_t, W.warn)
	return coming if s.raid_t <= 0.0 else -1
## Enough was done to it, and enough time has gone by since the last raid. A sworn enemy rests less.
func _raids(h: int) -> bool: return hostile(h) and full_of[h] >= need(h) and s.raid_t <= W.warn + (W.raid_rest - B.rest if bond(s.rep[h]) == "sworn" else 0.0)
## A raid was sent. What share of the usual salvage it will leave.
func sent(house: int, great := false) -> float:
	if not lesson and not great: s.parts.leaders.raided(house)
	var share := clampf((s.time - _came) / W.fair, 0.0, 1.0); full_of[house] = 0.0; grown[house] = 0.0; coming = -1; lesson = false; _came = s.time
	s.raid_t = maxf(s.raid_t, W.raid_rest); party_t = maxf(party_t, W.rest); return 1.0 if great else share
## Has the first raid of all been? `_came` for a world in which it was lost.
func been_raided() -> bool: return s.raids_won > 0 or _came > 0.0
func fighting() -> bool: return bands.values().any(func(b): return b.kind == "party")
func second() -> void:
	_bonds_second(); var k := s.mod("raids"); _fleet = minf(1.0, _fleet + 1.0 / W.loads); party_t = maxf(0.0, party_t - k)
	if k <= 0.0 or party_t > 0.0 or coming >= 0 or not s.raid.is_empty() or s.raid_t > W.never: return
	var best := -1; for h in 4: if not at_peace(h) and (grown[h] >= W.step or _ask[h].has("sure")) and (best < 0 or grown[h] > grown[best]) and _there(h): best = h
	if best >= 0: _set_out(best)
## Can the last thing that angered them still be found where it was done? Somebody digs there, tows it, or is about in the new field.
func _there(h: int) -> bool:
	var q: Dictionary = _ask[h]; if q.has("at"): return _crew(q.at) != null
	var e: Sim.Ent = s.ents.get(q.get("id", 0)); if e == null: _ask[h] = {}; return false
	if e.kind == "wreck": return s.ents.has(int(e.hopper)) and _half(e.pos) >= W.lie
	return e.dig and e.t > 0.0 and e.lift <= 0.0 and _open(e.pos) and house_at(e.pos) == h
## Metres to the middle of the way from there to the rock of home.
func _half(q: Vector2) -> float: return (q.length() - Data.PLATEAU_R) * 0.5
func _set_out(h: int) -> void:
	var q: Dictionary = _ask[h]; _ask[h] = {}; grown[h] = 0.0; party_t = W.rest; var e: Sim.Ent = s.ents.get(q.get("id", 0)); var lie: bool = q.what == "wreck"
	bands[_new()] = {kind = "party", house = h, at = e.pos if e else q.at, from = Vector2.ZERO, state = "gather", t = 0.0 if lie else s.rng.randf_range(W.delay.x, W.delay.y), after = e.id if e else 0, lie = lie, idle = 0.0, hold = {}}
	var say: String = W.say[q.what]; var name: String = Data.HOUSES[h].name; s.toast(say % ([name, e.sub if e.sub else "harvester"] if q.what == "dig" else [name]), "bad", 0, e.pos if e else q.at); s.happen("party", "", [h])

# ---------------------------------------------------------------- bands
func _new() -> int: _ids += 1; return _ids - 1
func of_band(id: int) -> Array[Sim.Ent]:
	var l: Array[Sim.Ent] = []; for e: Sim.Ent in s.ents.values(): if e.kind == "enemy" and e.band == id: l.append(e)
	return l
## Raiders of that house around a place, worth `budget`. Gives the id of their band, or 0 if as many are awake as there may be: ask again later. A large one is cut.
## opts: band: they join that one. only: one sort of them. spread: metres. pay: what one is worth of the usual. leash: each keeps the place where they stand.
func muster(kind: String, house: int, at: Vector2, budget: float, opts := {}) -> int:
	var room: int = W.awake - s.count_ents("enemy"); if room < 1: return 0
	var id: int = opts.get("band", 0); if not bands.has(id): id = _new(); bands[id] = {kind = kind, house = house, at = at, from = at, t = 0.0, after = 0, hold = {}}
	var left := budget; var comp: Dictionary = {opts.only: 1} if opts.has("only") else Data.HOUSES[house].comp; var far: float = opts.get("spread", 22.0)
	while left > 0.4 and room > 0:
		# champions wait for rank 5, and nobody brings a shield to your first raid: that would ask for the slow blade before anything has taught it
		var no := func(k: String) -> bool: return not opts.get("sure", false) and (k == "champion" and (s.level < 5 or left < 6.0) or s.raids_won == 0 and Data.ENEMIES[k].shield)
		var sum := 0; for k in comp: sum += 0 if no.call(k) else comp[k]
		var x := s.rng.randi_range(1, maxi(1, sum)); var pick := "raider"
		for k in comp: x -= 0 if no.call(k) else comp[k]; if x <= 0 and not no.call(k): pick = k; break
		var e := s.spawn("enemy", at + Vector2(s.rng.randf_range(-far, far), s.rng.randf_range(-far, far)), pick); e.house = house; e.maxhp = Data.ENEMIES[pick].hp * (1.0 + s.level * 0.07) * s.difficulty; e.hp = e.maxhp; e.state = "walk"
		e.band = id; e.pay = opts.get("pay", 1.0); e.post = e.pos; e.leash = opts.get("leash", 0.0); if kind == "party" and Data.RAIDS.way[house] == "shoot" and Data.ENEMIES[pick].range > 6.0: e.way = Raids.WAYS.find("shoot")   # her archers keep away here too
		left -= Data.ENEMIES[pick].cost; room -= 1
	return id
## All of them are gone, and nothing is said about it.
func drop(id: int) -> void:
	if not bands.has(id): return
	_free(bands[id]); for e in of_band(id): s.ents.erase(e.id)
	bands.erase(id)
## The more friends stand at the walls, the more come behind the first. Gives how many.
func wave() -> int:
	var r := s.raid; var n := s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and p.p2().distance_to(s.home()) <= W.home).size(); if n < 2: return 0
	var had := of_band(r.band).size(); muster("raid", r.house, Vector2.from_angle(r.ang) * 215.0, r.budget * W.wave_size * (n - 1), {band = r.band, pay = W.pay})
	var more := of_band(r.band).size() - had; if more: s.toast("More raiders follow them", "bad", 0, Vector2.from_angle(r.ang) * 215.0)
	return more

# ---------------------------------------------------------------- a party
func _open(q: Vector2) -> bool: return q.length() > Data.PLATEAU_R + 5.0 and not s.terrain.is_rock(q.x, q.y)
## The nearest of the crew within reach who can be had, on foot or in a harvester. Never one at home: a party has no business there.
func _crew(at: Vector2, far: float = W.near) -> Sim.P:
	var best: Sim.P = null
	for p: Sim.P in s.players.values():
		var e: Sim.Ent = s.ents.get(p.vehicle); var d := p.p2().distance_to(at)
		if d < far and p.dead <= 0.0 and p.p2().length() > Data.PLATEAU_R + 5.0 and not s.parts.dev.unseen.has(p.peer) and (s.exposed(p) or e and e.kind == "harvester") and not s.parts.games.plays(p): far = d; best = p
	return best
## Raiders of a party so near that nobody at the wheel means: run.
func near(e: Sim.Ent) -> bool:
	if not fighting(): return false
	var far: float = W.flee + (Data.GIANTS[e.sub].half.y if Data.GIANTS.has(e.sub) else 0.0)
	for o: Sim.Ent in s.ents.values(): if Sim.on_foot(o) and o.pos.distance_to(e.pos) < far and bands.get(o.band, {}).get("kind", "") == "party": return true
	return false
## Open ground so far off, with as little rock between as there is, rather on the side of `a`.
func _from(at: Vector2, a: float, far: float) -> Vector2:
	var best := at; var least := INF
	for i in 16:
		var d := Vector2.from_angle(a + (i + 1) / 2 * (1 if i % 2 else -1) * TAU / 16.0) * far; var q := at + d; var n := i * 0.3
		for k in 10: n += float(not _open(at + d * (k + 1) * 0.1))
		if not _open(q) or maxf(absf(q.x), absf(q.y)) > 930.0: n += 100.0
		if n < least: least = n; best = q
	return best
## Where they sit, so they come from there: the nearer rock of that house.
func _seat(h: int, at: Vector2) -> float:
	var l: Array = [h, h + 4].filter(func(i): return i > 0).map(func(i): return s.terrain.outposts[i]); l.sort_custom(func(a, b): return a.distance_to(at) < b.distance_to(at)); return (l[0] - at).angle()
func _come(id: int, b: Dictionary) -> void:
	if b.after: var e: Sim.Ent = s.ents.get(b.after); if e and _open(e.pos): b.at = e.pos
	var n := s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and p.p2().distance_to(b.at) < W.near).size()
	var size := maxf(W.least, Data.raid_size(s.level) * s.measure("raids") * W.size * s.difficulty * (1.0 + W.crew * maxi(0, n - 1))); var from := _from(b.at, (-b.at).angle(), _half(b.at)) if b.lie else _from(b.at, _seat(b.house, b.at), W.off)
	if muster("party", b.house, from, size if parties else W.least, {band = id, spread = 6.0, pay = W.pay}.merged({} if parties else {only = "raider"})) == 0: b.t = 1.0; return
	parties += 1; b.from = from; b.at = from; b.state = "lie" if b.lie else "go"; b.t = 0.0
## The harvester they came for, or the one that pulls the wreck, as long as they can get at it: in the open, and with no serpent after it. That one they leave to the serpent.
func _prey(b: Dictionary) -> Sim.Ent:
	var e: Sim.Ent = s.ents.get(b.after); if e and e.kind == "wreck": e = s.ents.get(int(e.hopper))
	return e if e and e.kind == "harvester" and e.lift <= 0.0 and _open(e.pos) and s.hunter(e) == null else null
func tick(dt: float) -> void:
	for id: int in bands.keys():
		var b: Dictionary = bands[id]
		if b.kind == "party": _party(id, b, dt)
		elif b.kind == "raid" and id != s.raid.get("band", 0): drop(id)   # called off
func _party(id: int, b: Dictionary, dt: float) -> void:
	if s.calm(): drop(id); return
	if b.state == "gather":
		b.t -= dt; if at_peace(b.house): bands.erase(id)
		elif b.t <= 0.0: _come(id, b)
		return
	var L := of_band(id); if L.is_empty(): _free(b, true); bands.erase(id); s.happen("party_won", "", [b.house]); return
	var on := L.filter(Sim.on_foot); if on: b.at = on.reduce(func(sum, e): return sum + e.pos, Vector2.ZERO) / on.size()   # not where an eagle bears one of them
	if b.state == "leave":
		b.t -= dt; for e in L: e.goal = b.from; e.reach = 3.0
		if b.t <= 0.0 and (_crew(b.at, 40.0) == null or b.t < -60.0): drop(id)   # nobody vanishes before your eyes
		return
	if b.hold and s.ents.has(b.hold.id): _hold(b.hold)
	var h := _prey(b); b.t += dt
	if b.hold: _held(b, h, dt); if b.state == "leave": return
	if h: b.idle = 0.0
	elif b.state == "go":
		var p := _crew(b.at); b.idle = 0.0 if p else b.idle + dt; if p and p.vehicle: b.after = p.vehicle
		for e in L: e.goal = p.p2() if p else e.pos; e.reach = 1.5
	else: b.idle += dt
	if not h and b.state == "go": _camp(b, L)
	if b.idle > W.linger or b.t > W.stay and not b.hold: b.state = "leave"; b.t = W.away; return
	if b.state == "lie":
		for e in L: e.goal = e.pos; e.reach = 1.0; if h and e.pos.distance_to(h.pos) < W.lie: b.state = "go"; b.t = 0.0
	elif h:
		for e in L:
			var hull: Vector2 = Data.GIANTS[h.sub].half if Data.GIANTS.has(h.sub) else Vector2.ZERO; var f := Vector2(-sin(h.yaw), -cos(h.yaw))
			e.goal = h.pos + f * clampf((e.pos - h.pos).dot(f), 8.0 - hull.y, hull.y - 10.0) if hull else h.pos; e.reach = hull.x + 2.0 if hull else 5.0
			if b.hold.is_empty() and Sim.on_foot(e) and e.state != "thrown" and Sim.gap("harvester", h.sub, h.pos, h.yaw, e.pos) < W.cast: _cast(id, b, h)

## With no harvester to take, a tent in the field that they come near is what they go for: whoever stands before them they fight first, see native/src/foes.rs.
func _camp(b: Dictionary, L: Array) -> void:
	for t: Factory.B in s.fac.of("tent"):
		if t.center().distance_to(b.at) > Data.TENT.raiders: continue
		b.idle = 0.0; for e: Sim.Ent in L: e.reach = 0.0; e.tid = t.id

# ---------------------------------------------------------------- chains
## It stands where it is and digs no more. Nobody hurts it.
func _cast(id: int, b: Dictionary, h: Sim.Ent) -> void:
	h.chain = id; h.dig = false; b.hold = {id = h.id, at = h.pos, yaw = h.yaw, left = W.hold}; s.toast("Raiders have chained your %s. Defeat them or lose its load" % (h.sub if h.sub else "harvester"), "bad", 0, h.pos); s.fx("hook", s.terrain.at(h.pos), h.id)
## Back to where they caught it: whoever steers it does so on their own machine, and may not know yet.
func _hold(q: Dictionary) -> void:
	var e: Sim.Ent = s.ents[q.id]; if e.lift > 0.0: return
	e.pos = q.at; e.yaw = q.yaw; e.dig = false; var p: Sim.P = s.players.get(e.driver); if p and p.vehicle == e.id: p.pos = s.terrain.at(e.pos)
func _held(b: Dictionary, h: Sim.Ent, dt: float) -> void:
	if h == null or h.id != b.hold.id: _free(b); return   # lifted out, or a serpent comes for it
	b.hold.left -= dt; if b.hold.left > 0.0: return
	var n := h.hopper; h.hopper = 0.0; h.wroth = false; _free(b); b.state = "leave"; b.t = W.away
	s.toast("They took %s manna and left" % Data.fmt(n) if n >= 1.0 else "They found nothing and left", "bad", 0, h.pos); if n >= 1.0: s.happen("robbed", "", [b.house])
func _free(b: Dictionary, say := false) -> void:
	var e: Sim.Ent = s.ents.get(b.hold.get("id", 0)); b.hold = {}; if e == null: return
	e.chain = 0; if say: s.toast("The chains have come off", "good", 0, e.pos)

# ---------------------------------------------------------------- told and kept
## bands: [id, kind, house, x, z, how many live, id of what they are after]. Nobody lives as long as they gather. chains: [harvester, seconds until its load is gone].
## why: `last`. gift: how many gifts each house still remembers. truce: seconds, in whole minutes. The relationships are in the state of the world.
func state() -> Dictionary:
	var l := []; var fast := []
	for id: int in bands:
		var b: Dictionary = bands[id]; if b.kind == "hold": continue
		var L := of_band(id); var at: Vector2 = b.at if L.is_empty() else L.reduce(func(sum, e): return sum + e.pos, Vector2.ZERO) / L.size(); l.append([id, b.kind, b.house, roundi(at.x), roundi(at.y), L.size(), b.after]); if b.hold: fast.append([b.hold.id, ceili(b.hold.left)])
	var d := {}; if l: d.bands = l
	if fast: d.chains = fast
	if last.any(func(q): return q): d.why = last
	if dear.max() > 0.0: d.gift = range(4).map(step_of)
	if truce.max() > 0.0: d.truce = truce.map(func(x): return ceili(x / 60.0) * 60)
	return d
## Bands and who is in them are saved with the raid, see Passing.now.
## `bonds` says that `Sim.rep` is the one relationship, see `Older`.
func keep() -> Dictionary:
	var d := {}
	if full_of.max() > 0.0: d.w = full_of.duplicate()
	if grown.any(func(x): return x != 0.0): d.grown = grown.duplicate()
	if party_t > 0.0: d.rest = party_t
	if coming >= 0: d.coming = coming; d.lesson = lesson
	if parties: d.parties = parties
	if towed: d.towed = towed.duplicate()
	if _came > 0.0: d.came = _came
	if last.any(func(q): return q): d.why = last.duplicate(true)
	if dear.max() > 0.0: d.dear = dear.duplicate()
	if truce.max() > 0.0: d.truce = truce.duplicate()
	if held.max() > 0: d.held = held.duplicate()
	if eased > 0.0: d.eased = eased
	if d or s.rep.any(func(x): return x != 0.0): d.bonds = 1
	return d
static func _num(x: Variant, lo: float, hi: float, other: float) -> float: return clampf(x, lo, hi) if (x is float or x is int) and is_finite(x) else other
static func _four(x: Variant, lo: float, hi: float) -> Array: return range(4).map(func(i): return _num(x[i], lo, hi, 0.0)) if x is Array and x.size() == 4 else [0.0, 0.0, 0.0, 0.0]
func take(d: Dictionary) -> void:
	for id: int in bands.keys(): drop(id)
	_ask = [{}, {}, {}, {}]; _fleet = 1.0
	full_of = _four(d.get("w"), 0.0, 1e6); grown = _four(d.get("grown"), -W.gift, 1e6); dear = _four(d.get("dear"), 0.0, B.cool * 20.0); truce = _four(d.get("truce"), 0.0, B.truce)
	held = _four(d.get("held"), 0.0, 4.0).map(func(x): return int(x)); eased = _num(d.get("eased"), 0.0, B.loads, 0.0); lesson = d.get("lesson") is bool and d.lesson
	last = range(4).map(func(i): return [d.why[i][0], roundi(_num(d.why[i][1], -200.0, 200.0, 0.0))] if d.get("why") is Array and d.why.size() == 4 and d.why[i] is Array and d.why[i].size() == 2 and d.why[i][0] is String and WHY.has(d.why[i][0]) else [])
	party_t = _num(d.get("rest"), 0.0, W.rest, 0.0); coming = int(_num(d.get("coming"), -1.0, 3.0, -1.0)); parties = int(_num(d.get("parties"), 0.0, 1e6, 0.0)); _came = _num(d.get("came"), -1e9, s.time, -1e9)
	s.rep = _four(s.rep, -100.0, 100.0); _pairs(); towed = d.towed.filter(func(i): return i is int and i >= 0 and i < Data.WRECKS.size()) if d.get("towed") is Array else []
