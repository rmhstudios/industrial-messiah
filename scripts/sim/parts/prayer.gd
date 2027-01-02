class_name Prayer extends Part
## Whoever kneels at home between the horn and the raiders is stronger until the raid is over, and the more so with friends beside them. And a sword of
## light out of the sky, for refined manna, that strikes one enemy. The numbers are in Data.PRAYER and Data.SWORD.

const Y := Data.PRAYER; const W := Data.SWORD
const KNEEL := 15                  ## the pose, as in Figures
const LINE := 0.5; const SLACK := 8.0   ## seconds and metres that the host lets a slow line have
const NO_FOE := "Look at an enemy"; const NO_SKY := "There is no sky above you"; const NO_FEET := "Stand on your feet to call it"; const SLEEPS := "He has not risen yet"
var knelt := {}                    ## peer -> seconds on their knees, no more than `hold`
var blessed := {}                  ## name of whoever has prayed for this raid -> true
var gift := {}                     ## name -> true: their first sword costs nothing
var rest := {}                     ## name -> until when it rests, in `Sim.time`
var falling := []                  ## {id, at, peer, t}: on their way down

# ---------------------------------------------------------------- the prayer
## Seconds in which one can still pray, 0: now there is nothing to pray for. Of an ambush nobody hears, so there it goes on for a while after they came.
func open() -> float:
	var r := s.raid; if r.is_empty() or r.has("price"): return 0.0
	if r.state == "warn": return 0.0 if r.get("hush", false) else maxf(r.t, 0.0)
	return maxf(0.0, r.t - Raids.LAST + Y.late) if r.state == "fight" and r.get("hush", false) else 0.0
func kneels(p: Sim.P) -> bool: return p.anim & 31 == KNEEL and p.dead <= 0.0 and p.vehicle == 0 and p.worm == 0 and p.on == 0 and p.p2().distance_to(s.home()) <= Y.near
## What friends who prayed too add to it.
static func more(n: int) -> float: return minf(Y.more * maxi(0, n - 1), Y.most)
func has(p: Sim.P) -> bool: return blessed.has(p.name)
func ward(p: Sim.P) -> float: return 1.0 - Y.ward - more(blessed.size()) if has(p) else 1.0
func might(p: Sim.P) -> float: return 1.0 + Y.might + more(blessed.size()) if has(p) else 1.0
func _pray(dt: float) -> void:
	if s.raid.is_empty(): blessed.clear(); gift.clear(); knelt.clear(); return
	var may := open() > 0.0
	for p: Sim.P in s.players.values():
		if has(p): continue
		if not may or not kneels(p): knelt.erase(p.peer); continue
		knelt[p.peer] = knelt.get(p.peer, 0.0) + dt; if knelt[p.peer] < Y.hold - 0.001: continue
		knelt.erase(p.peer); blessed[p.name] = true; gift[p.name] = true; s.emit.call("blessed", [p.peer, blessed.size()], 0); s.happen("prayed", p.name)

# ---------------------------------------------------------------- the sword
## May it strike one of that sort? No building, and nobody who hangs in a talon.
static func foe(sub: String) -> bool: return Data.ENEMIES.has(sub) and sub != "works"
## Falls ordinary raiders. Of all others it takes a share, and of a captain what `Captains.hurt` leaves of a fixed blow.
static func harm(sub: String, hp: float, most: float) -> float:
	if Data.CAPTAINS.has(sub): return W.captain
	return most * W.great if SimFight.steadfast(sub) else hp
static func pause(crew: int) -> float: return W.rest + W.crew * maxi(0, crew - 1)
func left_(p: Sim.P) -> float: return maxf(0.0, rest.get(p.name, 0.0) - s.time)
## What of the price comes out of the stores, after the pack.
static func lacks(pack: Dictionary) -> Dictionary:
	var r := {}
	for k: String in W.cost: var n: int = W.cost[k] - pack.get(k, 0); if n > 0: r[k] = n
	return r
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "sword": return false
	if a and a[0] is int: var no := _call(p, a[0]); if no != "": s.toast(no, "bad", p.peer); s.emit.call("sword_no", a[0], p.peer)
	return true
func _call(p: Sim.P, id_: int) -> String:
	var e: Sim.Ent = s.ents.get(id_)
	if p.dead > 0.0 or p.vehicle or p.worm or not SimSeats.stands(p.on, p.seat): return NO_FEET
	if Data.below(p.pos.x): return NO_SKY
	if e == null or not SimFight.on_foot(e) or not foe(e.sub) or e.pos.distance_to(p.p2()) > W.reach + SLACK: return NO_FOE
	if Data.CAPTAINS.has(e.sub) and _sleeps(e): return SLEEPS
	if left_(p) > LINE: return "The sword is ready in %d s" % ceili(left_(p))
	var free := gift.has(p.name)
	if not free:
		var c := lacks(p.pack); if not s.economy.can_afford(c): return "The sword needs %d refined manna" % W.cost.refined
		if not s.parts.dev.gratis(): for k: String in W.cost: var n: int = W.cost[k] - c.get(k, 0); if n: p.pack[k] -= n; if p.pack[k] <= 0: p.pack.erase(k)
		s.economy.pay(c)
	gift.erase(p.name); rest[p.name] = s.time + pause(s.players.size()); falling.append({id = e.id, at = e.pos, peer = p.peer, t = W.fall}); s.emit.call("sword", [e.id, e.pos, p.peer, free], 0); s.happen("sword", p.name, [e.sub]); return ""
func _sleeps(e: Sim.Ent) -> bool: var f: Variant = s.parts.captains.fights.get(e.sub); return f == null or f.e != e or f.act in ["sit", "rise"]
func _fall(dt: float) -> void:
	for f: Dictionary in falling.duplicate():
		f.t -= dt; var e: Sim.Ent = s.ents.get(f.id); if e: f.at = e.pos
		if f.t > 0.001: continue
		falling.erase(f); if e == null or not SimFight.on_foot(e): e = _next(f.at)   # somebody else was quicker: it takes who stands next to where he fell
		if e: f.at = e.pos; s.fight.hurt_enemy(e, harm(e.sub, e.hp, e.maxhp), f.peer if s.players.has(f.peer) else 0)
		for o: Sim.Ent in s.ents.values(): if o != e and SimFight.on_foot(o) and foe(o.sub) and o.pos.distance_to(f.at) <= W.near: SimFight.reel(o, false, s.time)
func _next(at: Vector2) -> Sim.Ent:
	var best: Sim.Ent = null; var d: float = W.next
	for e: Sim.Ent in s.ents.values(): if SimFight.on_foot(e) and foe(e.sub) and not (Data.CAPTAINS.has(e.sub) and _sleeps(e)) and e.pos.distance_to(at) < d: d = e.pos.distance_to(at); best = e
	return best

func tick(dt: float) -> void: _pray(dt); _fall(dt)
func left(p: Sim.P) -> void: knelt.erase(p.peer)
## knees: who prays now and for how long. who: those who have prayed. gift: whose sword is free. rest: seconds.
func state() -> Dictionary:
	var d := {}; var o := open(); if o > 0.0: d.open = snappedf(o, 0.1)
	if knelt: d.knees = knelt.duplicate()
	if blessed: d.who = blessed.keys()
	if gift: d.gift = gift.keys()
	var r := {}; for k: String in rest.keys():
		if rest[k] > s.time: r[k] = snappedf(rest[k] - s.time, 0.1)
		else: rest.erase(k)
	if r: d.rest = r
	return d
func keep() -> Dictionary: return {who = blessed.keys(), gift = gift.keys()} if blessed else {}
func take(d: Dictionary) -> void:
	blessed = {}; gift = {}
	for q: Array in [["who", blessed], ["gift", gift]]: var l: Variant = d.get(q[0]); if l is Array: for x: Variant in l: if x is String: q[1][x] = true
