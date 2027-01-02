class_name Angels extends Part
## The four angels in bonds, see docs/designs/2026-12-30-23-strife-and-the-garden-design.md, "Four angels in bonds". Once freed they are the crew's for good, in
## every garden. One goes with the crew at a time: it follows whoever chose it, else it stands on a watchmen's tower. Nobody sends where it is: each machine puts
## it beside its friend. What saves or shields somebody is decided on their own machine, see World.struck. Numbers in Data.ANGELS.

const A := Data.ANGELS

var have: Array = []   ## ids of the keeps whose angel is free
var chosen := ""       ## the one of them that goes with the crew
var who := ""          ## name of whom it follows, "": it stands on its tower
var tower := 0         ## that tower, 0: none yet
var down := 0.0        ## seconds it is still gone after it was struck down
var ready := 0.0       ## seconds until the sword stands in the way again
var _wear := 0.0; var _cast := 0.0; var _stones: Array = []   ## _stones: [seconds until it lands, where]
var _blows := {}       ## name -> blows that landed since the last that burned

func freed(id_: String, p: Sim.P) -> void:
	if not id_ in Keeps.IDS or id_ in have: return
	have.append(id_); chosen = id_; who = p.name; down = 0.0; _wear = 0.0
func leader() -> Sim.P:
	for p: Sim.P in s.players.values(): if p.name == who: return p
	return null
## Where it stands, or INF: it is nowhere now. p: whom it follows, if anybody does.
func at() -> Vector2:
	if chosen == "" or down > 0.0: return Vector2(INF, INF)
	var p := leader(); if p: return beside(p.p2(), p.yaw, chosen)
	var b: Factory.B = s.fac.all.get(tower); return b.center() if b else Vector2(INF, INF)
## Behind the shoulder of its friend, or before them when it shows the way.
static func beside(at_: Vector2, yaw: float, one: String) -> Vector2: return at_ + Vector2(sin(yaw), cos(yaw)) * (-2.4 if one == "nimrod" else 1.5) + Vector2(cos(yaw), -sin(yaw)) * 1.3
func _with(p: Sim.P, one: String) -> bool: return chosen == one and down <= 0.0 and p.name == who and p.dead <= 0.0

## [tower]: take the next one. The crew's angel comes to whoever asks; asked again by them it is the next, and after the last it stays on the tower.
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act == "warded": ward(p); return true
	if act != "angel": return false
	if have.is_empty() or p.dead > 0.0 or a.is_empty() or not a[0] is int: return true
	var b: Factory.B = s.fac.all.get(a[0]); if b == null or b.kind != "barracks" or Factory.gap(b, p.p2()) > Data.WATCH.reach + Data.WATCH.slack: return true
	tower = b.id; _stones.clear()
	if who == p.name:
		var i := have.find(chosen) + 1
		if i >= have.size(): who = ""; s.toast("%s stands on the tower" % A[chosen].name, "good", p.peer)
		else: chosen = have[i]
	else:
		if who == "" and have.size() > 1: chosen = have[(have.find(chosen) + 1) % have.size()]
		who = p.name
	if who != "": s.toast("%s goes with %s" % [A[chosen].name, who], "good")
	return true
## The blow that would fell them does not, once in a while. False: not theirs, or too soon.
func ward(p: Sim.P) -> bool:
	if not _with(p, "agag") or ready > 0.0: return false
	ready = A.agag.again; s.emit.call("angel", ["ward", p.pos, p.peer]); return true
## A blow of theirs with a blade. hits: ids of what it met, as their machine saw it. Every fifth burns.
func struck(p: Sim.P, hits: Array) -> void:
	if not _with(p, "tubal"): return
	var met := hits.map(func(i): return s.ents.get(i) if i is int else null).filter(func(e): return e != null and SimFight.on_foot(e) and e.pos.distance_to(p.p2()) < 14.0)
	if met.is_empty(): return
	_blows[p.name] = _blows.get(p.name, 0) + 1
	if _blows[p.name] < A.tubal.fifth: return
	_blows.erase(p.name); var n: float = A.tubal.burn * s.parts.arms.hit("sword", maxi(1, s.parts.arms.tier(p.name, "sword")), 0)
	for e: Sim.Ent in met: s.parts.arms.set_alight(e, n, p.peer, [])

func tick(dt: float) -> void:
	ready = maxf(0.0, ready - dt)
	for i in range(_stones.size() - 1, -1, -1):
		_stones[i][0] -= dt; if _stones[i][0] > 0.0: continue
		_lands(_stones[i][1]); _stones.remove_at(i)
	if down > 0.0: down = maxf(0.0, down - dt); return
	var here := at(); if not here.is_finite(): return
	var near := s.ents.values().any(func(e: Sim.Ent): return SimFight.on_foot(e) and e.sub != "works" and e.pos.distance_to(here) < A.near)
	_wear = _wear + dt if near else maxf(0.0, _wear - dt)
	if _wear >= A.wear: _wear = 0.0; down = A.down; _stones.clear(); s.toast("%s is struck down" % A[chosen].name, "bad"); s.emit.call("angel", ["down", s.terrain.at(here), 0]); return
	if chosen != "og": return
	_cast = maxf(0.0, _cast - dt); if _cast > 0.0: return
	var foe: Sim.Ent = null; var best: float = A.og.far if who != "" else A.at_home; var p := leader()
	for e: Sim.Ent in s.ents.values():
		if not SimFight.on_foot(e) or e.sub == "works" or Strongholds.idle(e) and (p == null or e.pos.distance_to(p.p2()) > Data.WATCH.close): continue
		var d := e.pos.distance_to(here); if d < best: best = d; foe = e
	if foe == null: return
	_cast = A.og.every; _stones.append([A.og.fall, foe.pos]); s.emit.call("angel", ["stone", s.terrain.at(foe.pos), 0])
## The millstone: all within its ring are hurt and thrown down. A captain only feels it, he falls to a parry alone.
func _lands(at_: Vector2) -> void:
	for e: Sim.Ent in s.ents.values():
		if not SimFight.on_foot(e) or e.sub == "works" or e.pos.distance_to(at_) > A.og.ring: continue
		if not Data.CAPTAINS.has(e.sub): SimFight.reel(e, true, s.time)
		s.fight.hurt_enemy(e, A.og.dmg * s.mod("strike") * s.parts.arms.best())

func state() -> Dictionary: return {h = have.duplicate(), c = chosen, w = who, t = tower, d = ceili(down), r = ceili(ready), n = _blows.duplicate()} if have else {}
func hello(_p: Sim.P) -> Dictionary: return state()
func renamed(from: String, to: String, shared: bool) -> void:
	if not shared and who == from: who = to
func keep() -> Dictionary: return {have = have.duplicate(), chosen = chosen, who = who, tower = tower, down = down, ready = ready} if have else {}
func take(d: Dictionary) -> void:
	var l: Variant = d.get("have"); have = []; if l is Array: for x in l: if x is String and x in Keeps.IDS and not x in have: have.append(x)
	var c: Variant = d.get("chosen"); chosen = c if c is String and c in have else have[0] if have else ""
	who = d.who if d.get("who") is String else ""; tower = d.tower if d.get("tower") is int else 0
	var num := func(x: Variant, hi: float) -> float: return clampf(x, 0.0, hi) if (x is float or x is int) and is_finite(x) else 0.0
	down = num.call(d.get("down"), A.down); ready = num.call(d.get("ready"), A.agag.again)
## Over into the next garden: whoever is free stays free. The towers stay behind in the water.
func follow(old: Part) -> void: have = old.have.duplicate(); chosen = old.chosen; who = old.who; tower = 0
