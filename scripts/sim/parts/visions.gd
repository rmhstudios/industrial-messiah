class_name Visions extends Part
## Visions: a light stands in the open for a night, and whoever kneels there sees something that is true here or about to be. What it was a sign of stands
## in `signs` for as long as it holds. Whoever does not go loses nothing. Which one comes hangs on the seed, the day and what is true. Numbers in Data.VISIONS.

const V := Data.VISIONS; const KINDS := ["bones", "wheels", "statue", "writing", "ladder"]
const WAYS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
const KNEEL := 15                  ## the pose, as in Figures
var light := {}                    ## {at, kind, data}: it stands there and nobody has seen all of it yet
var signs := {}                    ## kind -> what was seen and still holds. All have `until`, in days since the garden began, INF: as long as it is true
var fast := 0.0                    ## until when the machines run faster, in days
var last := -99                    ## the night of the last one, counted by the midnight in it
var was := ""                      ## which it was
var run := 0.0                     ## seconds of it that were shown, 0: nobody sees it
var seers := {}                    ## peer -> true, whoever sees it now
var _knee := {}; var _stood := {}; var _pause := 0.0   ## peer -> seconds on their knees. peer -> have they stood since the ladder bore them
var _who := ""; var _good := 0.0; var _struck := {}    ## who knelt first. Seconds for which nothing was wanting any more. peer -> when they struck the wall last

func now() -> float: return s.days + s.clock
func night() -> bool: return s.clock >= V.dusk or s.clock < V.dawn
static func way(ang: float) -> String: return WAYS[posmod(roundi(ang / (TAU / 8.0)), 8)]
static func kneels(p: Sim.P) -> bool: return p.anim & 31 == KNEEL and p.dead <= 0.0 and p.vehicle == 0 and p.worm == 0 and p.on == 0
func _foe(at: Vector2, far: float) -> bool: return s.ents.values().any(func(e): return (SimFight.on_foot(e) or e.kind == "worm") and e.pos.distance_to(at) < far)

# ---------------------------------------------------------------- what is true
## What could be shown there, and what it would say. {} when there is nothing of that kind to tell.
func truth(kind: String, at: Vector2, r: RandomNumberGenerator) -> Dictionary:
	match kind:
		"bones":
			var h := next_house(); if h < 0 or signs.has("bones"): return {}
			return {house = h, ang = snappedf(r.randf() * TAU, 0.01), dark = s.parts.raids.style(h) == "hunt"}
		"wheels": var q := _hoard(at, r); return {place = q} if q.is_finite() else {}
		"statue":
			if signs.has("statue"): return {}
			var l: Array = s.parts.strongholds.list.filter(func(c): return s.parts.strongholds.holds(c.q.field) and c.q.kind == Strongholds.HOLD and Forts.WEAK.has(c.q.house)); if l.is_empty(): return {}
			return {field = l[r.randi() % l.size()].q.field}
		"writing": return {} if signs.has("writing") or fast > now() else lack()
		"ladder": return {stone = at} if s.players.values().any(func(p): var b := bed(p); return b != null and b.center().distance_to(at) > V.ladder.far) else {}
	return {}
## The house whose raid is the next, or -1: it is on its way, or its measure is so full that nobody can come before it.
func next_house() -> int:
	var w: Wrath = s.parts.wrath; if s.level < 3 or s.raid or s.great or s.mod("raids") <= 0.0 or s.raid_t > Data.WRATH.never: return -1
	if w.coming >= 0: return w.coming
	var best := -1; for h in 4: if w.hostile(h) and w.full_of[h] >= w.need(h) * V.bones.full and (best < 0 or w.full_of[h] / w.need(h) > w.full_of[best] / w.need(best)): best = h
	return best
func bed(p: Sim.P) -> Factory.B: var b: Factory.B = s.fac.all.get(s.beds.get(p.name, 0)); return b if b and b.kind == "bed" else null
## Machines that have stood for a while because that good does not come, and those that have it and work.
func waiting(item: String) -> Vector2i:
	var n := Vector2i.ZERO
	for b: Factory.B in s.fac.of("crafter"):
		var d: Dictionary = Data.RECIPES.get(b.recipe, {}).get("input", {}); if not d.has(item): continue
		if b.nat.status(b.id).z < V.writing.still: n.y += 1
		elif b.inv.get(item, 0) < d[item]: n.x += 1
	return n
## What is wanting at home: {what: "power" or a good, n: how many wait for it, or kW that are asked for}. {} when nothing is.
func lack() -> Dictionary:
	if s.fac.draw > 0.0 and s.fac.sat < V.writing.power: return {what = "power", n = roundi(s.fac.draw)}
	var best := ""; var most: int = V.writing.least - 1; var seen := {}
	for b: Factory.B in s.fac.of("crafter"): seen.merge(Data.RECIPES.get(b.recipe, {}).get("input", {}))
	for k: String in seen: var n := waiting(k).x; if n > most: most = n; best = k
	return {what = best, n = most} if best else {}
func _righted(d: Dictionary) -> bool:
	if d.what == "power": return s.fac.sat >= 0.98 and s.fac.draw >= d.n * 0.5
	var n := waiting(d.what); return n.x * 2 <= d.n and n.y * 2 >= d.n

# ---------------------------------------------------------------- where
## Dry and even ground that nobody holds and nothing stands on. The smaller the better, INF: not there.
func _ground(c: Vector2, wide: float, far: float) -> float:
	if maxf(absf(c.x), absf(c.y)) > 900.0 or s.fac.kept(c) or Array(s.terrain.outposts).slice(1).any(func(o): return o.distance_to(c) < far) or s.parts.strongholds.near(c, far): return INF
	var lo := INF; var hi := -INF; var bad := 0.0
	for k in 25:
		@warning_ignore("integer_division")
		var p := c + Vector2.from_angle(k * TAU / 8.0) * wide * (0.0 if k == 24 else (k / 8 + 1) / 3.0); var y := s.terrain.height(p.x, p.y); lo = minf(lo, y); hi = maxf(hi, y)
		if y < s.tide(p) + 0.4 or s.building_at(p): return INF
		bad += 0.1 * float(not s.terrain.is_rock(p.x, p.y))
	return bad + hi - lo
## So far from one of the crew and from none nearer than that.
func _place(r: RandomNumberGenerator) -> Vector2:
	var folk := s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0); if folk.is_empty(): return Vector2.INF
	var c: Vector2 = folk[r.randi() % folk.size()].p2(); var best := Vector2.INF; var least: float = V.even
	for i in 60:
		var q := c + Vector2.from_angle(r.randf() * TAU) * r.randf_range(V.near.x, V.near.y); if folk.any(func(p): return p.p2().distance_to(q) < V.near.x): continue
		var bad := _ground(q, V.wide, 90.0); if bad < least and not _foe(q, 70.0): least = bad; best = q
	return best
func _hoard(at: Vector2, r: RandomNumberGenerator) -> Vector2:
	var best := Vector2.INF; var least := INF; var d: Vector2 = V.wheels.near
	for i in 40: var q := at + Vector2.from_angle(r.randf() * TAU) * r.randf_range(d.x, d.y); var bad := _ground(q, 5.0, 90.0); if bad < least and q.distance_to(s.home()) > 40.0: least = bad; best = q.snapped(Vector2(0.1, 0.1))
	return best

# ---------------------------------------------------------------- it comes
func _dice(n: int) -> RandomNumberGenerator: var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, n, "visions"]); return r
func _offer() -> void:
	var n := roundi(now()); if s.level < V.rank or s.clock < V.dusk or n - last < V.every or light or s.calm() or s.raid or s.storming or s.storm_in() > 0.0 or s.parts.plagues.now: return
	if s.parts.years.phase == "told": return   # they dreamed, and wait for that
	var r := _dice(n); var at := _place(r); if not at.is_finite(): return
	var may := {}; for k: String in KINDS: var d := truth(k, at, r); if d: may[k] = d
	if may.size() > 1: may.erase(was)
	if may.is_empty(): return
	var kind: String = may.keys()[r.randi() % may.size()]; last = n; begin(kind, at, may[kind])
func begin(kind: String, at: Vector2, data: Dictionary) -> void:
	end_showing(); light = {at = at, kind = kind, data = data}; was = kind; var o := at - s.home(); s.toast("A light stands in the %s. Kneel there to see a vision" % way(o.angle()), "faith", 0, at)
## For the console: that one, there. -> why not
func force(kind: String, at: Vector2) -> String:
	signs.erase(kind); if kind == "writing": fast = 0.0
	var d := truth(kind, at, _dice(randi()))
	if d.is_empty() and kind == "bones":
		var h: int = s.parts.wrath.angriest(); if s.level >= 3 and not s.raid and s.parts.wrath.hostile(h): s.parts.wrath.full_of[h] = maxf(s.parts.wrath.full_of[h], s.parts.wrath.need(h) * V.bones.full + 0.1); d = truth(kind, at, _dice(randi()))
	if d.is_empty(): return {bones = "No house is about to come", statue = "No fortress with a weak wall stands", writing = "Nothing is wanting at home", ladder = "Nobody has a bed so far away"}.get(kind, "There is no place for it")
	last = roundi(now()); begin(kind, at, d); light.called = true; return ""   # it stands by day, too

# ---------------------------------------------------------------- it is seen
func tick(dt: float) -> void:
	for p: Sim.P in s.players.values(): _knee[p.peer] = _knee.get(p.peer, 0.0) + dt if kneels(p) else 0.0
	if light: _show(dt)
	if signs.has("wheels"): _dig(dt)
	if signs.has("ladder"): _climb()
	_host()
func _show(dt: float) -> void:
	_pause = maxf(0.0, _pause - dt); var at: Vector2 = light.at
	if run <= 0.0:
		if not night() and not light.get("called", false): light = {}; return
		if _pause > 0.0: return
		for p: Sim.P in s.players.values():
			if _knee[p.peer] >= V.knees and p.p2().distance_to(at) < V.reach and not _foe(at, V.danger): _who = p.name; run = 0.001; break
		if run <= 0.0: return
	for p: Sim.P in s.players.values():
		if not seers.has(p.peer) and _knee[p.peer] > 0.0 and p.p2().distance_to(at) < V.circle: seers[p.peer] = true; s.emit.call("vision", [light.kind, at, light.data, run], p.peer)
	var hurt := _foe(at, V.danger)
	for k: int in seers.keys():
		var p: Sim.P = s.players.get(k); if p == null or p.dead > 0.0 or p.p2().distance_to(at) > V.leave: _leave(k)
		elif p.hurt_t > 0.0: hurt = true
	if hurt and seers:
		for k: int in seers: s.toast("Danger ended the vision. Kneel there again when it is quiet", "faith", k)
	if hurt or seers.is_empty(): end_showing(); _pause = V.pause; return
	run += dt; if run >= V.time[light.kind]: _seen()
func _leave(peer: int) -> void: if seers.erase(peer): s.emit.call("vision_off", [], peer)
func end_showing() -> void:
	for k: int in seers.keys(): _leave(k)
	run = 0.0
func left(p: Sim.P) -> void: seers.erase(p.peer); _knee.erase(p.peer); _stood.erase(p.peer); _struck.erase(p.peer)
## All of it was seen: what it was a sign of holds from now on.
func _seen() -> void:
	var kind: String = light.kind; var d: Dictionary = light.data.duplicate(); var at: Vector2 = light.at; light = {}; run = 0.0; seers.clear()
	d.until = roundi(now()) + 1.0; signs[kind] = d; var say := ""; var where := at
	match kind:
		"bones":
			d.from = roundi(now()) + float(V.bones.hour); d.until = INF; var h: String = Data.HOUSES[d.house].name
			say = ("The %s comes next, and by night. A host of light will fight beside you" % h) if d.dark else "The %s comes next, from the %s, and not before noon. A host of light will wait there" % [h, way(d.ang)]; where = s.home() + Vector2.from_angle(d.ang) * 100.0
		"wheels": d.dug = 0.0; say = "Under the beam lie jars in the ground. Dig there before tomorrow is over"; where = d.place
		"statue": d.blows = V.statue.blows; d.open = false; where = Forts.out(s.terrain, d.field, Forts.WEAK[d.field % Data.HOUSES.size()][0]); say = "One wall of the %s stands on clay. A few blows bring it down" % Data.HOUSES[d.field % Data.HOUSES.size()].name
		"writing": _good = 0.0; where = s.home(); say = "%s at home. Put it right before tomorrow is over, and all machines run faster for a day" % ("Power is short" if d.what == "power" else "Machines wait for %s" % Data.ITEMS[d.what].name.to_lower())
		"ladder": say = "Kneel at this stone to get to your bed. Kneel by the bed to come back"; for p in s.players: _stood[p] = false
	s.toast(say, "faith", 0, where); s.happen("vision", _who, [kind])

# ---------------------------------------------------------------- what it was a sign of
func second() -> void:
	if s.ending(): end_showing(); light = {}; signs.clear(); return
	if light.is_empty(): _offer()
	if fast and now() >= fast: fast = 0.0; s.mods_changed()
	for k: String in signs.keys():
		var d: Dictionary = signs[k]
		if k == "bones":
			if not s.raid and not s.parts.wrath.hostile(d.house) and s.parts.wrath.coming != d.house: signs.erase(k)   # they have been won over
		elif k == "statue":
			var by: bool = d.open and s.players.values().any(func(p): return p.p2().distance_to(s.terrain.outposts[d.field]) < 90.0)   # no wall rises again before your eyes
			if not s.parts.strongholds.holds(d.field) or now() >= d.until and not by: signs.erase(k); _wall(d.field)
		elif now() >= d.until: signs.erase(k)
	if signs.has("writing"):
		_good = _good + 1.0 if _righted(signs.writing) else 0.0
		if _good >= V.writing.keep: signs.erase("writing"); fast = now() + 1.0; s.mods_changed(); s.toast("Nothing is found wanting. All machines run faster for a day", "good"); s.fx("research", Vector3.ZERO, "")
func mod(key: String) -> float: return V.writing.fast if key == "machines" and fast > 0.0 and now() < fast else 1.0

## Which house comes next, once it was seen, or -1. `Wrath.due` asks it, for what was shown is true.
func bound() -> int: return signs.bones.house if signs.has("bones") else -1
## And it does not come before the hour that was shown.
func early() -> bool: return signs.has("bones") and now() < signs.bones.from
## From where they come. `Raids` asks it.
func side(house: int, ang: float) -> float: return signs.bones.ang if signs.has("bones") and signs.bones.house == house else ang
## The host of light stands up when they are here and is dust when it is over. None of it is saved: a raid that goes on after loading finds it standing again.
func _host() -> void:
	var fights: bool = s.raid.get("state", "") == "fight" and s.raid.get("band", 0) != 0; var d: Dictionary = signs.get("bones", {})
	if fights and d and not d.get("up", false) and s.raid.house == d.house: d.up = true; _rise(d)
	elif d.get("up", false) and s.raid.is_empty(): signs.erase("bones")
	if fights: return
	for e: Sim.Ent in s.ents.values(): if e.kind == "guard" and e.sub == "light": s.ents.erase(e.id); s.fx("light_dust", s.terrain.at(e.pos))
func _rise(d: Dictionary) -> void:
	var n: int = mini(mini(V.bones.men * maxi(1, s.players.size()), V.bones.most), Data.WRATH.awake - s.parts.raids.awake()); var on := Vector2.from_angle(d.ang); var c := s.home() + on * V.bones.stand
	if d.dark: var near: Array = s.players.values().filter(func(p): return p.dead <= 0.0); if near: c = near[0].p2() + on * 5.0   # they are upon somebody, wherever that is
	for i in n:
		var q := c + Vector2(on.y, -on.x) * (i - (n - 1) * 0.5) * 2.4
		for k in 20: if s.building_at(q) or s.terrain.height(q.x, q.y) < s.tide(q): q += on * 2.0
		var e := s.spawn("guard", q, "light"); e.house = d.house; e.band = s.raid.band; e.maxhp = (160.0 + s.level * 16.0) * V.bones.hp; e.hp = e.maxhp; e.state = "idle"; e.post = q; e.yaw = atan2(-on.x, -on.y); s.fx("light_up", s.terrain.at(q))
	if n > 0: s.toast("A host of light fights beside you", "faith", 0, c)

## Whoever digs there by hand. Several are quicker.
func _dig(dt: float) -> void:
	var d: Dictionary = signs.wheels; var W: Dictionary = V.wheels
	for p: Sim.P in s.players.values(): if p.mine and p.dead <= 0.0 and s.afoot(p) and p.p2().distance_to(d.place) < W.reach: d.dug += dt; _who = p.name
	if d.dug < W.dig: return
	var got := {}; for q: Array in W.gives: if s.level >= q[0]: got = q[1].duplicate()
	for k in got: got[k] = maxi(1, roundi(got[k] * float(s.crew_def().reserve)))
	signs.erase("wheels"); s.economy.refund(got); s.toast("%s dug up jars: %s" % [_who, ", ".join(got.keys().map(func(k): return "%s %s" % [Data.fmt(got[k]), Data.ITEMS[k].name.to_lower()]))], "good"); s.fx("jars", s.terrain.at(d.place))

## A blow at the wall that stands on clay. The machine of whoever strikes saw that it met.
func request(p: Sim.P, act: String, _a: Array) -> bool:
	if act != "vision_blow": return false
	var d: Dictionary = signs.get("statue", {}); if d.is_empty() or d.open or p.dead > 0.0 or not s.afoot(p) or s.time - _struck.get(p.peer, -9.0) < 0.2 or not Forts.at_weak(s.terrain, d.field, p.p2(), V.statue.reach): return true
	_struck[p.peer] = s.time; d.blows -= 1; if d.blows > 0: return true
	d.open = true; _wall(d.field); s.toast("The wall is fallen down flat", "good", 0, Forts.out(s.terrain, d.field, Forts.WEAK[d.field % Data.HOUSES.size()][0])); s.happen("wall", p.name, [d.field % Data.HOUSES.size()])
	for c in s.parts.strongholds.list: if c.q.kind == Strongholds.HOLD and c.q.field == d.field and c.band: c.alert = true   # they hear it
	return true
## Is there a gap in the wall of the fortress beside that field? Whoever sets it up asks, see `Strongholds.fence`.
func gap(field: int) -> bool: return signs.has("statue") and signs.statue.open and signs.statue.field == field
func _wall(field: int) -> void: for c in s.parts.strongholds.list: if c.q.kind == Strongholds.HOLD and c.q.field == field: s.parts.strongholds.fence(c)

## On their knees at the stone, and they are at their bed. On their knees by the bed, and they are back.
func _climb() -> void:
	var L: Dictionary = V.ladder; var stone: Vector2 = signs.ladder.stone
	for p: Sim.P in s.players.values():
		if _knee[p.peer] <= 0.0: _stood[p.peer] = true
		if _knee[p.peer] < L.kneel or not _stood.get(p.peer, true): continue
		var b := bed(p); var here := p.p2(); var up: bool = here.distance_to(stone) < L.reach; if not up and (b == null or here.distance_to(b.center()) > L.reach): continue
		_stood[p.peer] = false; if b == null: s.toast("You have no bed", "bad", p.peer); continue
		if _foe(here, L.quiet): s.toast("Not while enemies are near", "bad", p.peer); continue
		s.fx("ladder", p.pos, p.peer); p.pos = s.roster.arrival(p.peer) if up else s.terrain.at(stone + Vector2(1.6, 0.0)) + Vector3.UP * 0.2; s.emit.call("spawn", p.pos, p.peer); s.fx("ladder", p.pos, p.peer)

# ---------------------------------------------------------------- told and kept
## light: [x, z, kind, is it shown]. bones: [house, heading, by night]. wheels: [x, z, how far dug]. statue: [field, blows left, is it open]. writing: [what, for how long
## it has been right, 0 to 1]. ladder: [x, z, peer -> bed]. fast: hours left.
func state() -> Dictionary:
	var d := {}; if light: d.light = [snappedf(light.at.x, 0.1), snappedf(light.at.y, 0.1), light.kind, run > 0.0]
	for k: String in signs:
		var q: Dictionary = signs[k]
		match k:
			"bones": d.bones = [q.house, q.ang, q.dark]
			"wheels": d.wheels = [q.place.x, q.place.y, snappedf(q.dug / V.wheels.dig, 0.05)]
			"statue": d.statue = [q.field, q.blows, q.open]
			"writing": d.writing = [q.what, snappedf(_good / V.writing.keep, 0.1)]
			"ladder":
				var l := {}; for p: Sim.P in s.players.values(): if bed(p): l[p.peer] = bed(p).id
				d.ladder = [q.stone.x, q.stone.y, l]
	if fast > now(): d.fast = ceili((fast - now()) * 24.0)
	return d
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary:
	var d := {}; if last > -99: d.last = last; d.was = was
	if fast > 0.0: d.fast = fast
	if light: d.light = light.duplicate(true)
	if signs: d.signs = signs.duplicate(true); if signs.has("bones"): d.signs.bones.erase("up")
	return d
func take(d: Dictionary) -> void:
	end_showing(); light = {}; signs = {}; last = d.last if d.get("last") is int else -99; was = d.was if d.get("was") in KINDS else ""; fast = Passing.num(d.get("fast"), 0.0, now() + 1.0, 0.0)
	if d.get("light") is Dictionary:
		var q: Dictionary = d.light; if q.get("kind") in KINDS and _spot(q.get("at")) and q.get("data") is Dictionary: var x := _sane(q.kind, q.data); if x: light = {at = q.at, kind = q.kind, data = x}
	for k in d.signs if d.get("signs") is Dictionary else {}:
		var q: Variant = d.signs[k]; if not k in KINDS or not q is Dictionary: continue
		var x := _sane(k, q); if x.is_empty(): continue
		x.until = INF if k == "bones" else Passing.num(q.get("until"), 0.0, now() + 2.0, now())
		match k:
			"bones": x.from = Passing.num(q.get("from"), 0.0, now() + 2.0, now())
			"wheels": x.dug = Passing.num(q.get("dug"), 0.0, V.wheels.dig, 0.0)
			"statue": x.blows = int(Passing.num(q.get("blows"), 0.0, V.statue.blows, V.statue.blows)); x.open = q.get("open") is bool and q.open
		signs[k] = x
	if gap(signs.get("statue", {}).get("field", -1)): _wall(signs.statue.field)
	s.mods_changed()
static func _spot(x: Variant) -> bool: return x is Vector2 and x.is_finite() and maxf(absf(x.x), absf(x.y)) < Data.WORLD * 0.5
## What a save says about one of them, or {} if it makes no sense.
static func _sane(kind: String, d: Dictionary) -> Dictionary:
	match kind:
		"bones": if d.get("house") is int and d.house >= 0 and d.house < 4 and d.get("dark") is bool: return {house = d.house, dark = d.dark, ang = Passing.num(d.get("ang"), 0.0, TAU, 0.0)}
		"wheels": if _spot(d.get("place")): return {place = d.place}
		"statue": if d.get("field") is int and d.field in Data.HELD.fields and Forts.WEAK.has(d.field % 4): return {field = d.field}
		"writing": if d.get("what") is String and (d.what == "power" or Data.ITEMS.has(d.what)) and d.get("n") is int: return {what = d.what, n = maxi(0, d.n)}
		"ladder": if _spot(d.get("stone")): return {stone = d.stone}
	return {}
