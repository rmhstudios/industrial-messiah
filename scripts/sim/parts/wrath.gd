class_name Wrath extends Part
## What the crew decides angers the house whose land it touches, and that house answers there: with a party whenever its wrath has grown by a step,
## with a raid on the base when it is full. No clock sends anybody: whoever decides nothing is left alone. The numbers are in Data.WRATH.
## It also knows every band of raiders there is, so that whatever counts them or sends them home means those of one band.

const W := Data.WRATH
var full_of := [0.0, 0.0, 0.0, 0.0]   ## the wrath of each house. At `full()` it raids
var grown := [0.0, 0.0, 0.0, 0.0]     ## by how much since its last party. Below 0: a gift is worth more than what was done
var party_t := 0.0                    ## seconds until another party may come
var coming := -1                      ## the house whose raid is only waiting for `Sim.raid_t`
var parties := 0                      ## how many have come. The first is a small one
var towed := []                       ## numbers in Data.WRECKS that somebody has hooked on before
## id -> {kind: "party", "raid" or "hold", house, at, from: where they came from, t: seconds of `state`, after: what they want, or 0, ...}. A party's state is
## "gather" (nobody is there yet), "lie" (in wait), "go" or "leave". hold: {id, at, yaw, left}, the harvester in their chains.
var bands := {}
var _ids := 1; var _ask := [{}, {}, {}, {}]; var _fleet := 1.0; var _came := -1e9   ## _ask: the last decision against each house that has a place: {what, id or at, sure}. _fleet: points that autopilots may still bring. _came: when the last raid was sent

# ---------------------------------------------------------------- what angers whom
## The house of the field there, or of the nearest.
func house_at(q: Vector2) -> int:
	var i := s.spice.erg_at(q); var bd := INF; if i >= 0: return i % 4
	for k in Data.ERGS.size(): var d := q.distance_to(Data.erg_center(k)) - float(Data.ERGS[k].r); if d < bd: bd = d; i = k
	return i % 4
## What a full measure is for as many as are here.
func full() -> float: return W.raid * (1.0 + W.more * (maxi(1, s.players.size()) - 1))
## How much of it a house feels: 1 if it does not know you, half from a standing of 40 on, more if you have offended it.
func grudge(house: int) -> float: return maxf(W.friend, 1.0 - s.rep[house] / 80.0)
## Before rank 3 nobody raids, so it stops just short of that. Parties go on.
func anger(house: int, n: float, ask := {}) -> void:
	n *= grudge(house) * s.mod("raids"); if n <= 0.0: return
	full_of[house] += n; grown[house] += n; if s.level < 3: full_of[house] = minf(full_of[house], full() - 1.0)
	if ask: _ask[house] = ask
func dug(e: Sim.Ent) -> void: e.wroth = true; anger(house_at(e.pos), W.giant if Data.GIANTS.has(e.sub) else W.dig, {what = "dig", id = e.id})
## An autopilot has unloaded. What it still carries of a load that a house saw dug by hand counts no second time.
func brought(e: Sim.Ent) -> void:
	if e.wroth: e.wroth = false; return
	var n := minf(W.load, _fleet); if n > 0.0 and e.dug.is_finite(): _fleet -= n; anger(house_at(e.dug), n, {what = "load", id = e.id})
func chartered(field: int) -> void: anger(field % 4, W.charter, {what = "charter", at = Data.erg_center(field)})
## They lie in wait for it, whatever else was done to them.
func hooked(e: Sim.Ent) -> void: if not e.home in towed: towed.append(e.home); anger(house_at(e.pos), W.wreck, {what = "wreck", id = e.id, sure = true})
func stronghold(house: int, at: Vector2) -> void: anger(house, W.stronghold, {what = "stronghold", at = at})
## A bargain has no place: it counts, and whoever is angry comes after the next decision that has one. Hiddekel and Pison are rivals, Gihon and Euphrates.
func filled(house: int) -> void: s.rep[house] = minf(100.0, s.rep[house] + 10.0); anger((house + 2) % 4, W.filled)
func failed(house: int) -> void: s.rep[house] = maxf(-40.0, s.rep[house] - 8.0); anger(house, W.failed)
func gift(_p: Sim.P, house: int) -> void:
	var c := s.gift_cost(); if s.credits < c: return
	s.credits -= c; s.rep[house] = minf(100.0, s.rep[house] + 15.0); s.toast("%s accepts your gift." % Data.HOUSES[house].name, "good"); soothe(house)
## What a contract with that house pays, of the usual.
func pays(_house: int) -> float: return 1.0
## Another house is at the walls: who sends fighters to help, or -1.
func ally_for(_foe: int) -> int: return -1
## How large a raid of that house is, of the usual.
func might(_house: int) -> float: return 1.0
## The captain in the keep of that house has fallen.
func captain(_house: int) -> void: pass
## One of its strongholds that was broken is theirs again.
func regained(_house: int) -> void: pass
## However many are sent at once, they buy no more than one gift's worth of quiet beforehand.
func soothe(house: int) -> void: full_of[house] = maxf(0.0, full_of[house] - W.gift); grown[house] = maxf(-W.gift, grown[house] - W.gift)
## Whoever is angry the most. Where nobody is angry yet any of them, a friend next to never.
func angriest() -> int:
	if full_of.max() > 0.0: return full_of.find(full_of.max())
	var l := range(4).map(func(h): return maxf(0.05, 1.0 - s.rep[h] / 80.0)); var x: float = s.rng.randf() * (l[0] + l[1] + l[2] + l[3])
	for h in 4: x -= l[h]; if x <= 0.0: return h
	return 3
## Rank 3 is a decision, too: the first raid is on its way, whatever was done until now.
func grown_up() -> void: if s.raid_t < W.never: coming = angriest(); s.raid_t = W.first

# ---------------------------------------------------------------- who comes when
## Asked every second: the house that raids now, or -1. A minute goes by between the last drop and the horn, and the raid waits until a party is gone.
func due() -> int:
	if s.level < 3 or s.mod("raids") <= 0.0: return -1
	if coming < 0 and s.raid_t <= W.warn and full_of.max() >= full(): coming = angriest(); s.raid_t = W.warn
	if coming >= 0 and fighting(): s.raid_t = maxf(s.raid_t, W.warn)
	return coming if s.raid_t <= 0.0 else -1
## A raid was sent. What share of the usual salvage it will leave.
func sent(house: int, great := false) -> float:
	var share := clampf((s.time - _came) / W.fair, 0.0, 1.0); full_of[house] = 0.0; grown[house] = 0.0; coming = -1; _came = s.time
	s.raid_t = maxf(s.raid_t, W.raid_rest); party_t = maxf(party_t, W.rest); return 1.0 if great else share
func fighting() -> bool: return bands.values().any(func(b): return b.kind == "party")
func second() -> void:
	var k := s.mod("raids"); _fleet = minf(1.0, _fleet + 1.0 / W.loads); party_t = maxf(0.0, party_t - k)
	if k <= 0.0 or party_t > 0.0 or coming >= 0 or not s.raid.is_empty() or s.raid_t > W.never: return
	var best := -1; for h in 4: if (grown[h] >= W.step or _ask[h].has("sure")) and (best < 0 or grown[h] > grown[best]) and _there(h): best = h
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
	var say: String = W.say[q.what]; var name: String = Data.HOUSES[h].name; s.toast(say % ([name, e.sub if e.sub else "harvester"] if q.what == "dig" else [name]), "bad"); s.happen("party", "", [h])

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
		var no := func(k: String) -> bool: return k == "champion" and (s.level < 5 or left < 6.0) or s.raids_won == 0 and Data.ENEMIES[k].shield
		var sum := 0; for k in comp: sum += 0 if no.call(k) else comp[k]
		var x := s.rng.randi_range(1, maxi(1, sum)); var pick := "raider"
		for k in comp: x -= 0 if no.call(k) else comp[k]; if x <= 0 and not no.call(k): pick = k; break
		var e := s.spawn("enemy", at + Vector2(s.rng.randf_range(-far, far), s.rng.randf_range(-far, far)), pick); e.house = house; e.maxhp = Data.ENEMIES[pick].hp * (1.0 + s.level * 0.07) * s.difficulty; e.hp = e.maxhp; e.state = "walk"
		e.band = id; e.pay = opts.get("pay", 1.0); e.post = e.pos; e.leash = opts.get("leash", 0.0); left -= Data.ENEMIES[pick].cost; room -= 1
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
	var more := of_band(r.band).size() - had; if more: s.toast("Behind them cometh another band", "bad")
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
	for o: Sim.Ent in s.ents.values(): if o.kind == "enemy" and o.pos.distance_to(e.pos) < far and bands.get(o.band, {}).get("kind", "") == "party": return true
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
	var size := maxf(W.least, Data.raid_size(s.level) * W.size * s.difficulty * (1.0 + W.crew * maxi(0, n - 1))); var from := _from(b.at, (-b.at).angle(), _half(b.at)) if b.lie else _from(b.at, _seat(b.house, b.at), W.off)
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
		b.t -= dt; if b.t <= 0.0: _come(id, b)
		return
	var L := of_band(id); if L.is_empty(): _free(b, true); bands.erase(id); s.happen("party_won", "", [b.house]); return
	b.at = L.reduce(func(sum, e): return sum + e.pos, Vector2.ZERO) / L.size()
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
	if b.idle > W.linger or b.t > W.stay and not b.hold: b.state = "leave"; b.t = W.away; return
	if b.state == "lie":
		for e in L: e.goal = e.pos; e.reach = 1.0; if h and e.pos.distance_to(h.pos) < W.lie: b.state = "go"; b.t = 0.0
	elif h:
		for e in L:
			var hull: Vector2 = Data.GIANTS[h.sub].half if Data.GIANTS.has(h.sub) else Vector2.ZERO; var f := Vector2(-sin(h.yaw), -cos(h.yaw))
			e.goal = h.pos + f * clampf((e.pos - h.pos).dot(f), 8.0 - hull.y, hull.y - 10.0) if hull else h.pos; e.reach = hull.x + 2.0 if hull else 5.0
			if b.hold.is_empty() and e.state != "thrown" and Sim.gap("harvester", h.sub, h.pos, h.yaw, e.pos) < W.cast: _cast(id, b, h)

# ---------------------------------------------------------------- chains
## It stands where it is and digs no more. Nobody hurts it.
func _cast(id: int, b: Dictionary, h: Sim.Ent) -> void:
	h.chain = id; h.dig = false; b.hold = {id = h.id, at = h.pos, yaw = h.yaw, left = W.hold}; s.toast("Chains hold thy %s. Fell them, or they take its load" % (h.sub if h.sub else "harvester"), "bad"); s.fx("hook", s.terrain.at(h.pos), h.id)
## Back to where they caught it: whoever steers it does so on their own machine, and may not know yet.
func _hold(q: Dictionary) -> void:
	var e: Sim.Ent = s.ents[q.id]; if e.lift > 0.0: return
	e.pos = q.at; e.yaw = q.yaw; e.dig = false; var p: Sim.P = s.players.get(e.driver); if p and p.vehicle == e.id: p.pos = s.terrain.at(e.pos)
func _held(b: Dictionary, h: Sim.Ent, dt: float) -> void:
	if h == null or h.id != b.hold.id: _free(b); return   # lifted out, or a serpent comes for it
	b.hold.left -= dt; if b.hold.left > 0.0: return
	var n := h.hopper; h.hopper = 0.0; h.wroth = false; _free(b); b.state = "leave"; b.t = W.away
	s.toast("They took %s manna and went their way" % Data.fmt(n) if n >= 1.0 else "They found nothing to take, and went their way", "bad"); if n >= 1.0: s.happen("robbed", "", [b.house])
func _free(b: Dictionary, say := false) -> void:
	var e: Sim.Ent = s.ents.get(b.hold.get("id", 0)); b.hold = {}; if e == null: return
	e.chain = 0; if say: s.toast("And the chains fell off", "good")

# ---------------------------------------------------------------- told and kept
## bands: [id, kind, house, x, z, how many live, id of what they are after]. Nobody lives as long as they gather. chains: [harvester, seconds until its load is gone].
func state() -> Dictionary:
	var l := []; var held := []
	for id: int in bands:
		var b: Dictionary = bands[id]; if b.kind == "hold": continue
		var L := of_band(id); var at: Vector2 = b.at if L.is_empty() else L.reduce(func(sum, e): return sum + e.pos, Vector2.ZERO) / L.size(); l.append([id, b.kind, b.house, roundi(at.x), roundi(at.y), L.size(), b.after]); if b.hold: held.append([b.hold.id, ceili(b.hold.left)])
	if l.is_empty() and full_of.max() <= 0.0: return {}
	var d := {w = full_of.map(func(x): return floori(x)), full = ceili(full()), bands = l}; if held: d.chains = held
	return d
## No more of a fight is saved than of a raid: whoever is out there has gone when the world is opened again.
func keep() -> Dictionary:
	var d := {}
	if full_of.max() > 0.0: d.w = full_of.duplicate()
	if grown.any(func(x): return x != 0.0): d.grown = grown.duplicate()
	if party_t > 0.0: d.rest = party_t
	if coming >= 0: d.coming = coming
	if parties: d.parties = parties
	if towed: d.towed = towed.duplicate()
	if _came > 0.0: d.came = _came
	return d
static func _num(x: Variant, lo: float, hi: float, other: float) -> float: return clampf(x, lo, hi) if (x is float or x is int) and is_finite(x) else other
func take(d: Dictionary) -> void:
	for id: int in bands.keys(): drop(id)
	_ask = [{}, {}, {}, {}]; _fleet = 1.0
	for i in 4:
		full_of[i] = _num(d.w[i], 0.0, 1e6, 0.0) if d.get("w") is Array and d.w.size() == 4 else 0.0
		grown[i] = _num(d.grown[i], -W.gift, 1e6, 0.0) if d.get("grown") is Array and d.grown.size() == 4 else 0.0
	party_t = _num(d.get("rest"), 0.0, W.rest, 0.0); coming = int(_num(d.get("coming"), -1.0, 3.0, -1.0)); parties = int(_num(d.get("parties"), 0.0, 1e6, 0.0)); _came = _num(d.get("came"), -1e9, s.time, -1e9)
	towed = d.towed.filter(func(i): return i is int and i >= 0 and i < Data.WRECKS.size()) if d.get("towed") is Array else []
