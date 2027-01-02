class_name Raids extends Part
## How a raid on the base goes from the first word of it to the last raider. Which house comes, and when, is decided by the part `wrath`.
## `Sim.raid` is the raid that is on: {house, state: "warn", "fight" or "leave", t: seconds of it, ang, budget, lost, n: how many are left, band, share, style, ...}.
## Each house has a style, a name out of WAYS. The first raid has none, and is a plain one. The great one is announced and cannot be bought off, whoever sends it.
## More in it: hush: nobody hears of it before they are there. price: a toll is asked. dark: they flee at dawn. chief: id of their leader, fallen: he is dead.
## The numbers are in Data.RAIDS.

## How raiders fight, by number in `Ent.way`, as native/src/foes.rs knows them.
## plain: whoever is near, else the nearest building. wall: slowly and side by side, bulwarks and eyes first. hunt: people, however far, buildings only if there
## is nobody. shoot: keeps its distance, goes back from whoever comes near. sap: machines, and nobody on the way.
const WAYS := ["plain", "wall", "hunt", "shoot", "sap"]
const R := Data.RAIDS
const KEY := "toll"
const LAST: float = R.last   ## seconds a raid lasts at most

var _wait := {}            ## an ambush that waits for night: {house, scale, share, t: seconds it still waits at most}. Nothing of it is in `Sim.raid`, so the world goes on as ever
var _at := {}              ## id -> where it is: shields on wheels, and raiders who flee. Those are led from here and not by native/src/foes.rs
var _off := {}             ## id of an ally who goes home -> seconds until they are gone

static func thing(e: Sim.Ent) -> bool: return Data.ENEMIES[e.sub].get("thing", false)
## What a raid of that house is like, and how one of that sort fights in it.
func style(house: int) -> String: return "plain" if s.raids_won == 0 else R.way[house]
static func way(style_: String, sub: String) -> int:
	if style_ == "shoot" and Data.ENEMIES[sub].range <= Data.SHOT_FROM: style_ = "plain"   # they run ahead of the archers
	if style_ == "hunt" and sub == "saboteur": style_ = "sap"
	return maxi(0, WAYS.find(style_))
func size() -> float: return Data.raid_size(s.level) * s.measure("raids") * float(s.crew_def().raid) * s.difficulty * (R.alone + R.crew * maxi(1, s.players.size()) / float(s.crew_def().players))
## Raiders, shields and friends: together never more than Data.WRATH.awake.
func awake() -> int: return s.count_ents("enemy") + s.ents.values().filter(func(e): return e.kind == "guard" and e.band != 0).size()
## Those who have to fall.
func men() -> Array: return s.parts.wrath.of_band(s.raid.get("band", 0)).filter(func(e): return not thing(e)) if s.raid.get("band", 0) else []
## What everybody may know of it, for `Sim.views.slow_state`.
func told() -> Dictionary: return {} if s.raid.get("hush", false) and s.raid.state == "warn" else s.raid
## Seconds until a raid nobody has been told of yet, for whoever has ears for it. INF: none, or nobody can say.
func unheard() -> float:
	if s.raid: return s.raid.t if told().is_empty() else INF
	var w: Wrath = s.parts.wrath; var k := s.mod("raids"); return s.raid_t / k if w.coming >= 0 and not w.fighting() and k > 0.0 and style(w.coming) != "hunt" else INF

# ---------------------------------------------------------------- they set out
## Now, whatever hour it is.
func start(house: int, scale: float) -> void: _begin(house, scale)
func _begin(house: int, scale: float, great := false, share := -1.0) -> void:
	if not s.raid.is_empty(): return
	if house < 0: house = s.parts.wrath.angriest()
	var w: Wrath = s.parts.wrath; var lesson := w.lesson; var ang := s.rng.randf() * TAU; var how := style(house); _wait = {}; _at.clear()
	s.raid = {house = house, state = "warn", t = R.warn, ang = ang, budget = size() * scale * w.might(house), lost = 0, n = 0, band = 0, share = w.sent(house, scale > 1.0) if share < 0.0 else share, style = how}
	if great or lesson: s.raid.joined = -1   # nobody else comes along to these
	if s.parts.has("visions"): s.raid.ang = s.parts.visions.side(house, ang)
	if how == "hunt" and not great: s.raid.hush = true; s.raid.t = R.near; s.raid.dark = _dark(); s.happen("raid", "", [house]); return
	if how == "shoot" and not great and _ask(): return
	_announce()
func _announce() -> void: _struck_first(); s.warn("raid", [s.raid.house], 0, Vector2.from_angle(s.raid.ang) * R.far); s.fx("horn", Vector3.ZERO); s.happen("raid", "", [s.raid.house])
func _struck_first() -> void: var war: Part = s.parts.get("war"); if war: war.raided(s.raid.house)
func _dark() -> bool: return s.clock >= R.night.x or s.clock < R.night.y
func _day() -> bool: return s.clock >= R.dawn and s.clock < R.dusk
## Once a second.
func pace() -> void:
	var w: Wrath = s.parts.wrath; s.raid_t = maxf(0.0, s.raid_t - s.mod("raids")); var r := s.raid
	if r.is_empty():
		if s.great and s.mod("raids") > 0.0: s.great = false; _begin(-1, R.great, true); return
		if _wait: _linger(); return   # nobody else sets out meanwhile
		var h := w.due(); if h < 0: return
		if style(h) == "hunt" and not _dark(): _wait = {house = h, scale = 1.0, share = w.sent(h), t = R.wait}
		else: _begin(h, 1.0)
		return
	if r.has("price") and not _haggle(): return
	r.t -= 1.0; r.n = men().size()
	if r.state == "warn" and r.t <= 0.0: _come()
	elif r.state != "warn":
		if r.state == "fight" and r.get("dark", false) and _day(): r.state = "leave"; r.t = R.leave; r.more = false; s.toast("Day breaks, and they flee", "good")
		if r.get("more", false) and (r.n == 0 or r.t <= LAST - Data.WRATH.wave): r.more = false; w.wave(); fit_to(0); ways(); r.n = men().size()
		if r.state == "fight" and not r.has("helped") and r.t <= LAST - R.ally: _call()
		if r.state == "fight" and not r.has("joined") and r.t <= LAST - Data.WAR.after and s.parts.has("war"): s.parts.war.join_raid(r)
		if r.n == 0: end(true)
		elif r.t <= 0.0: end(false)
## They come in the dark. By day only if the night does not come for so long.
func _linger() -> void:
	if s.ending(): _wait = {}
	if s.mod("raids") <= 0.0 or _wait.is_empty(): return
	if not s.parts.wrath.hostile(_wait.house): _wait = {}; return   # they have been won over meanwhile
	_wait.t -= 1.0; if _dark() or _wait.t <= 0.0: var q := _wait; _begin(q.house, q.scale, false, q.share); s.raid_t = maxf(s.raid_t, Data.WRATH.raid_rest)
func end(won: bool) -> void:
	var r := s.raid; if r.is_empty(): return
	if won:
		s.raids_won += 1; var g: float = r.budget * (R.salvage + s.level * s.level * R.salvage_rank) * lerpf(1.0, s.cost_mul(), R.salvage_cost) * r.get("share", 1.0); s.credits += g; s.toast("Raid broken. Salvage: %s talents%s" % [Data.fmt(g), ". Watching eyes guard while you're away" if s.raids_won == 1 and s.fac.machines.all(func(b): return b.kind != "turret") else ""], "good"); s.progress.advance("raid", 1)
		if r.lost == 0: s.ach("raid_clean")
		if s.raids_won >= R.many: s.ach("raids_25")
	s.parts.votes.drop(KEY); s.parts.wrath.drop(r.get("band", 0)); s.raid = {}; _at.clear(); s.happen("raid_won" if won or r.state == "leave" else "raid_lost")   # whoever fled at dawn has lost, though there is nothing to be had of them

# ---------------------------------------------------------------- the toll
## What they ask for to go away again. Never less than a gift costs.
func price(house := 2) -> float: return snappedf(s.parts.wrath.price(house) * maxf(1.0, R.price), R.price_step)
## Is anybody there to be asked? The first who pays settles it.
func _ask() -> bool:
	if s.players.is_empty(): return false
	var r := s.raid; r.price = price(r.house); r.t = R.toll + R.warn; if not s.parts.votes.ask(KEY, "The %s demands %s talents" % [Data.HOUSES[r.house].name, Data.fmt(r.price)], ["Pay", "Let them come"], s.players.keys(), R.toll, _answered, 1, 0, 0, _pay): r.erase("price"); r.t = R.warn; return false
	_purse(); return true
func _pay(peer: int) -> bool:
	var r := s.raid; if not r.has("price"): return false
	if s.credits < r.price: s.toast(s.economy.missing({}, r.price), "bad", peer); return false
	s.credits -= r.price; return true
## Nobody is offered to pay what is not there. What is sold meanwhile counts.
func _purse() -> void: var v: Vote = s.parts.votes.of(KEY); if v and v == s.parts.votes.now(): v.bar(0, s.credits < s.raid.price)
func _answered(i: int, v: Vote) -> void:
	var r := s.raid; if not r.has("price"): return
	if i == 0: var h: int = r.house; s.raid = {}; s.toast("The %s takes its toll and leaves" % Data.HOUSES[h].name, "good"); s.happen("toll", v.names.get(v.settled, ""), [h])
	else: _refuse()
func _refuse() -> void: s.raid.erase("price"); s.raid.t = minf(s.raid.t, R.warn); _announce()
## Once a second while they wait for an answer. False: they are gone.
func _haggle() -> bool:
	var v: Votes = s.parts.votes; if s.calm(): v.drop(KEY); s.raid = {}; return false
	if v.of(KEY) == null and s.raid.t > R.warn and s.players:   # the world was opened again, and nobody has answered yet
		if not _ask(): _announce()
	elif v.of(KEY) != v.now(): s.raid.t += 1.0   # another question is on the plate
	elif s.raid.t < R.warn - R.late: v.drop(KEY); _refuse()
	else: _purse()
	return true

# ---------------------------------------------------------------- they are here
## Who can be hunted: on foot at home, or as near to it as the second wave counts.
func _prey() -> Array: return s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and s.exposed(p) and p.p2().distance_to(s.home()) <= Data.WRATH.home and not s.parts.dev.unseen.has(p.peer) and not s.parts.games.plays(p))
func _come() -> void:
	var r := s.raid; var w: Wrath = s.parts.wrath; var room: int = Data.WRATH.awake - awake(); if room < 1: r.t = 1.0; return   # as many as can be are awake already
	var far := Vector2.from_angle(r.ang) * R.far; var unspent: float = r.budget; var spots := [[far, R.spread]]; var hunted := _prey() if r.style == "hunt" else []
	if r.style == "hunt" and hunted.is_empty(): r.style = "plain"; unspent *= R.few   # they came for somebody who is not there
	elif r.get("hush", false): spots = _around(hunted); unspent *= R.ambush   # they are upon somebody who has no time to make ready
	elif r.style == "sap": var k: int = R.sap_groups.x if unspent < R.sap_big else R.sap_groups.y; spots = range(k).map(func(i): return [Vector2.from_angle(r.ang + i * TAU / k + s.rng.randf_range(-0.3, 0.3)) * R.far, R.sap_spread])
	if s.level >= R.lead and s.raids_won > 0 and room > R.lead_room:
		r.band = w.muster("raid", r.house, spots[0][0], 0.5, {band = r.band, only = "chief%d" % r.house, spread = R.lead_spread}); r.chief = w.of_band(r.band)[0].id; unspent -= minf(Data.ENEMIES["chief%d" % r.house].cost, unspent * R.lead_share)   # he is worth some of them
	var covers := mini(R.covers, ceili(unspent * R.shooters / R.behind)) if r.style == "shoot" else 0; unspent -= covers * Data.ENEMIES.cover.cost
	if r.style == "wall": var ahead: float = unspent * R.front; r.band = w.muster("raid", r.house, far, ahead, {band = r.band, only = "duelist"}); unspent -= ahead
	for q in spots: var eid := w.muster("raid", r.house, q[0], unspent / spots.size(), {band = r.band, spread = q[1]}); if eid: r.band = eid
	r.state = "fight"; r.t = LAST; r.more = true
	if r.style == "wall": _rows(far)
	elif r.style == "shoot": _covers(far, covers)
	fit_to(0); ways(); r.n = men().size()
	for e: Sim.Ent in men(): while s.building_at(e.pos) and e.pos.distance_to(far) > 2.0: e.pos = e.pos.move_toward(far, 1.0); e.post = e.pos   # nobody rises out of a wall
	if r.get("hush", false): _struck_first(); s.warn("raid_sudden", [r.house])
## They rise out of the dark around those they hunt, up to three at once. Whoever stands together is hunted together.
func _around(hunted: Array) -> Array:
	var l := []; var out := []
	while hunted and l.size() < R.hunted: var p: Sim.P = hunted.pop_at(s.rng.randi() % hunted.size()); if l.all(func(q): return q.distance_to(p.p2()) > R.off): l.append(p.p2())
	for c: Vector2 in l: out.append([_ground(c, s.rng.randf() * TAU), R.ambush_spread])
	return out
func _ground(c: Vector2, a: float) -> Vector2:
	for i in 24:
		@warning_ignore("integer_division")
		var q := c + Vector2.from_angle(a + (i + 1) / 2 * (1 if i % 2 else -1) * TAU / 24.0) * R.off
		if not s.terrain.wet(q.x, q.y) and [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)].all(func(d): return s.building_at(q + d) == null): return q
	return c + Vector2.from_angle(a) * R.off
## Halos side by side ahead, three metres behind them everybody else.
func _rows(at: Vector2) -> void:
	var on := -at.normalized(); var by := Vector2(on.y, -on.x); var ahead := men().filter(func(e): return e.sub == "duelist"); var rest := men().filter(func(e): return e.sub != "duelist"); rest.sort_custom(func(a, b): return Data.ENEMIES[a.sub].cost > Data.ENEMIES[b.sub].cost)
	if ahead.is_empty(): return
	for l in [ahead, rest]:
		var wide := maxi(R.rows.wide, ahead.size()); for i in l.size(): var row: int = i / wide; var many := mini(wide, l.size() - row * wide); var e: Sim.Ent = l[i]; e.pos = at + by * (i % wide - (many - 1) * 0.5) * R.rows.side - on * R.rows.back * (row + (0 if l == ahead else 1)); e.post = e.pos; e.yaw = atan2(-on.x, -on.y)
func _covers(at: Vector2, n: int) -> void:
	fit_to(n); var on := -at.normalized()
	for i in n: if s.parts.wrath.muster("raid", s.raid.house, at + on * R.wheels.ahead, 0.5, {band = s.raid.band, only = "cover", spread = R.wheels.spread, pay = 0.0}) == 0: break
## Room for `n` more. Whoever is too many has not been seen yet: they are the last who came.
func fit_to(n: int) -> void:
	var over: int = awake() + n - Data.WRATH.awake; if over <= 0: return
	var l := men().filter(func(e): return not Data.ENEMIES[e.sub].get("lead", false)); while over > 0 and l.size() > 1: s.ents.erase(l.pop_back().id); over -= 1
func ways() -> void:
	for e: Sim.Ent in men(): e.way = way(s.raid.style, e.sub); if s.raid.get("fallen", false): e.heart = 0.0

# ---------------------------------------------------------------- the fight
func tick(dt: float) -> void:
	var r := s.raid; if r.get("band", 0) == 0: return
	if r.get("chief", 0) and not s.ents.has(r.chief):
		r.chief = 0; r.fallen = true; var l := men(); for e: Sim.Ent in l: e.heart = 0.0
		if l: s.toast("%s has fallen. The others lose heart" % Data.ENEMIES["chief%d" % r.house].name, "good")   # Josh 2:11
	if r.state == "leave": for e: Sim.Ent in men().filter(SimFight.on_foot): _lead(e, e.pos + (e.pos - s.home()).normalized() * 9.0, R.flee, dt)
	if r.get("style", "") == "shoot": _roll(dt)
## Goes there, whatever native/src/foes.rs has made of it.
func _lead(e: Sim.Ent, to: Vector2, speed: float, dt: float) -> void:
	var q: Vector2 = _at.get(e.id, e.pos); var d := to - q; if d.length() > 0.05: q = q.move_toward(to, speed * dt)
	if d.length() > 0.5 and not thing(e): e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * R.turn)
	_at[e.id] = q; e.pos = q; e.state = "walk"; e.cd = 9.0
## Shields on wheels stand in a row between the archers and what they shoot at. Without archers nobody pushes them.
func _roll(dt: float) -> void:
	var l: Array = s.parts.wrath.of_band(s.raid.band).filter(thing); if l.is_empty(): return
	var by := men().filter(func(e): return Data.ENEMIES[e.sub].range > Data.SHOT_FROM and SimFight.on_foot(e)); if by.is_empty(): for e in l: _lead(e, _at.get(e.id, e.pos), 0.0, dt); return
	var c: Vector2 = by.reduce(func(sum, e): return sum + e.pos, Vector2.ZERO) / by.size(); var to := _mark(c); var on := c.direction_to(to); if on == Vector2.ZERO: on = Vector2.DOWN
	var side := Vector2(on.y, -on.x); var wide := 0.0; var front := 0.0; for e in by: var d: Vector2 = e.pos - c; wide = maxf(wide, absf(d.dot(side))); front = maxf(front, d.dot(on))
	for i in l.size(): var e: Sim.Ent = l[i]; _lead(e, c + on * minf(clampf(front, R.wheels.front_least, R.wheels.front_most) + R.wheels.lead, c.distance_to(to) * R.wheels.way) + side * (i - (l.size() - 1) * 0.5) * clampf(wide * 2.0 / l.size(), R.wheels.apart_least, R.wheels.apart_most), R.wheels.speed, dt); e.yaw = rotate_toward(e.yaw, atan2(-on.x, -on.y), dt * R.wheels.turn)
## What they shoot at: whoever is in reach, else the building they go for.
func _mark(c: Vector2) -> Vector2:
	var best := Vector2.INF; var bd: float = R.wheels.sight; for p: Sim.P in s.players.values(): var d := p.p2().distance_to(c); if d < bd and p.dead <= 0.0 and s.exposed(p) and not s.out_of_reach(p) and not s.parts.dev.unseen.has(p.peer): bd = d; best = p.p2()
	if best.is_finite(): return best
	var b: Factory.B = s.fac.all.get(s.fac.nat.prey(c.x, c.y)); return b.center() if b else s.home()

# ---------------------------------------------------------------- friends
## Fighters of the house that is with you come from the other side.
func _call() -> void:
	@warning_ignore("integer_division")
	var r := s.raid; var h: int = s.parts.wrath.ally_for(r.house); r.helped = h; var n: int = mini(clampi(R.allies.x + (s.level - R.friends.rank) / R.friends.ranks, R.allies.x, R.allies.y), Data.WRATH.awake - awake()); if h < 0 or n < 1: return
	var from := _ground(s.home() + Vector2.from_angle(r.ang + PI) * R.friends.from, r.ang + PI)
	for i in n: var e := s.spawn("guard", from + Vector2(i * 2.0 - n, 0)); e.house = h; e.band = r.band; e.maxhp = R.friends.hp + s.level * R.friends.rank_hp; e.hp = e.maxhp; e.state = "walk"; e.post = from + from.direction_to(s.home()) * -R.friends.back
	s.toast("The %s fights beside you" % Data.HOUSES[h].name, "good")
## A fighter of a house that is your ally, 10 times a second. `Sim.raiders.guard_tick` calls it for a guard with a band.
func ally(e: Sim.Ent, dt: float) -> void:
	var r := s.raid
	if r.is_empty() or r.get("band", 0) != e.band or r.state == "leave":   # it is over: they go as they came
		var t: float = _off.get(e.id, R.leave) - dt; _off[e.id] = t; _step(e, e.post, dt); e.state = "walk"
		if t <= 0.0 and (t < -R.friends.wait or s.players.values().all(func(p: Sim.P): return p.p2().distance_to(e.pos) > R.friends.unseen)): _off.erase(e.id); s.ents.erase(e.id)
		return
	var foe: Sim.Ent = null; var bd := INF
	for o: Sim.Ent in s.parts.wrath.of_band(e.band): if SimFight.on_foot(o): var q := o.pos.distance_to(e.pos) + (1000.0 if thing(o) else 0.0); if q < bd: bd = q; foe = o
	if foe == null: e.state = "idle"
	elif foe.pos.distance_to(e.pos) >= R.friends.reach: _step(e, foe.pos, dt); e.state = "walk"
	else:
		var d := foe.pos - e.pos; e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * R.turn); e.state = "fight"
		if e.cd <= 0.0: e.cd = R.friends.pause; e.state = "wind"; s.fight.hurt_enemy(foe, (R.friends.harm + s.level * R.friends.rank_harm) * (Data.VISIONS.bones.harm if e.sub == "light" else 1.0))
func _step(e: Sim.Ent, to: Vector2, dt: float) -> void: var d := to - e.pos; if d.length() > 0.5: e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * R.turn); e.pos += d.normalized() * R.friends.pace * dt

# ---------------------------------------------------------------- told and kept
## low: where lamps burn low, for they are near.
func state() -> Dictionary:
	if s.raid.is_empty() or s.raid.state != "warn" or not s.raid.get("hush", false) or s.raid.t > R.low: return {}
	var l := _prey().map(func(p: Sim.P): return p.p2().round()); return {low = l} if l else {}
## The raid itself is in Passing.now. Who only waits for the night does not forget.
func keep() -> Dictionary: return {wait = _wait.duplicate()} if _wait else {}
func take(d: Dictionary) -> void:
	_wait = {}; _at.clear(); _off.clear(); var q: Variant = d.get("wait"); if not q is Dictionary or not q.get("house") is int or q.house < 0 or q.house > 3: return
	_wait = {house = q.house, scale = Wrath.num(q.get("scale"), 0.1, 5.0, 1.0), share = Wrath.num(q.get("share"), 0.0, 1.0, 1.0), t = Wrath.num(q.get("t"), 0.0, R.wait, R.wait)}
