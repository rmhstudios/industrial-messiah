class_name Brood extends Part
## Serpents that carry people: whoever has overcome the crooked serpent is answered by its brood. It comes to a ram's horn, the crooked one
## itself for whoever laid a hand on it, and no serpent of the grass comes where that one has swum round. Numbers in Data.BROOD.

const D := Data.BROOD
const OURS := ["brood", "crooked"]   ## `sub` of serpents that carry: they bite nothing, and no rule about serpents hears of them
var folk := {}                    ## name -> what theirs is called, for whoever laid a hand on the crooked one
var open := false                 ## a world from before, where somebody has ridden: it comes to anybody with a crook
var owner := {}                   ## id of a serpent -> whom it came for. One without answers anybody who has a crook
var coming := {}                  ## name -> [seconds until it rises, the horn]
var again := {}                   ## name -> seconds until theirs, that dived hurt, comes again
var kept := {}                    ## field -> seconds for which serpents of the grass stay away
var skins: Array = []             ## [x, z, yaw, times the usual size, seconds left] of what has been shed
var _round := {}                  ## [serpent, field] -> [angle about the middle, how far round so far]

static func ours(sub: String) -> bool: return sub in OURS
## How large a serpent of that kind is.
static func girth(sub: String) -> float: return Data.SERPENT.big if sub == "crooked" else (Data.OLD_WORM.size if sub == "old" else (Data.GAMES.race.size if sub == "young" else 1.0))

## The crooked serpent has bowed to these.
func tamed(tamed_ones: Array) -> void:
	for n: String in tamed_ones: folk[n] = D.names[absi(hash(n)) % D.names.size()]
	_crook()
## May a serpent carry them at all?
func may(p: Sim.P) -> bool: return open or folk.has(p.name)
## Does that one carry them, if they have a crook?
func answers(p: Sim.P, e: Sim.Ent) -> bool: return owner.get(e.id, p.name) == p.name
## The shepherd's crook is nobody's research: it comes to everybody at once.
func _crook() -> void:
	if "hooks" in s.gear.get("*", []): return
	s.gear["*"] = s.gear.get("*", []) + ["hooks"]; s.toast("%s is yours" % Data.GEAR.hooks.name, "good")

## The serpent that came for them and has not left.
func theirs(name: String) -> Sim.Ent:
	for eid: int in owner:
		var e: Sim.Ent = s.ents.get(eid); if owner[eid] == name and e and e.state != "leave": return e
	return null
## A ram's horn sounded at `at`, by them.
func horn(p: Sim.P, at: Vector2) -> void:
	if not may(p) or not s.economy.has_gear(p, "hooks") or p.worm or coming.has(p.name) or p.p2().distance_to(at) > D.near or s.terrain.is_rock(at.x, at.y): return
	if again.has(p.name): s.toast("Your serpent is hurt. It returns in %d min" % ceili(again[p.name] / 60.0), "info", p.peer); return
	var e := theirs(p.name)
	if e:
		if e.driver: return
		if e.pos.distance_to(p.p2()) < D.near: e.t = 0.0; return   # it is here: it waits anew
		e.state = "leave"; e.t = 0.0
	coming[p.name] = [maxf(D.come - 5.0, 0.0), at]; s.toast("%s comes" % folk[p.name] if folk.has(p.name) else "A serpent of the brood comes", "good", p.peer)
## Where nothing of it would lie on rock or in a keep.
func _clear(q: Vector2) -> bool: return SimWorms.open_ground(s.terrain, q) and not s.terrain.is_rock(q.x, q.y) and not s.fac.kept(q)
## It comes up beside them, so that the ring it swims while it waits lies about them.
func _rise(p: Sim.P, at: Vector2) -> void:
	var sub := "crooked" if folk.has(p.name) else "brood"; var r: float = D.ring * girth(sub); var best := Vector2.INF; var most := -1
	for c: Vector2 in [p.p2(), at]:
		for i in 16:
			var q := c + Vector2.from_angle(i * TAU / 16.0) * r; if not _clear(q): continue
			var n := range(16).filter(func(k): return _clear(c + Vector2.from_angle(k * TAU / 16.0) * r)).size() * 16 + (i * 7) % 16
			if n > most: most = n; best = q
		if most >= 0: break
	if most < 0: s.toast("There is not enough room for it here", "bad", p.peer); return
	var dir := (best - p.p2()).normalized(); var e := s.spawn("worm", best, sub)
	e.state = "emerge"; e.dist = -1.0; e.yaw = atan2(-dir.y, dir.x); e.maxhp = s.serpents.worm_hp() * D.hp; e.hp = e.maxhp; e.target = best; owner[e.id] = p.name; s.fx("emerge", s.terrain.at(best), e.id)
## One of ours that nobody rides: it comes up, circles for its rider and goes again.
func moves(e: Sim.Ent, dt: float) -> void:
	if e.state == "emerge":
		if e.t > 5.0: e.state = "circle"; e.t = 0.0; e.dist = 0.0
		return
	e.yaw += dt * 9.0 / (D.ring * girth(e.sub)); var np := e.pos + Vector2(-sin(e.yaw), -cos(e.yaw)) * 9.0 * dt
	if s.terrain.is_rock(np.x, np.y) or s.fac.kept(np): e.yaw += dt * 2.0
	else: e.pos = np
	e.state = "circle"; if e.t > D.waits: e.state = "leave"; e.t = 0.0
## Hurt to the end. It is never lost.
func dived(e: Sim.Ent) -> void:
	if not owner.has(e.id): return
	var name: String = owner[e.id]; again[name] = D.again
	for p: Sim.P in s.players.values(): if p.name == name: s.toast("Your serpent dives, hurt. It returns in %d min" % ceili(D.again / 60.0), "bad", p.peer)
## A serpent of the grass goes and leaves its skin behind it.
func shed(e: Sim.Ent) -> void:
	var g := girth(e.sub); var at := e.pos + Vector2(sin(e.yaw), cos(e.yaw)) * 20.0 * g
	skins.append([at.x, at.y, e.yaw, g, D.skin]); if skins.size() > 16: skins.pop_front()

## Do serpents of the grass keep away from there?
func keeps_off(at: Vector2) -> bool: return kept.keys().any(func(i): return at.distance_to(Data.erg_center(i)) < Data.ERGS[i].r)
## Is the crooked one ridden that near?
func ridden_near(at: Vector2, far: float) -> bool: return s.ents.values().any(func(e): return e.kind == "worm" and e.sub == "crooked" and e.state == "ride" and e.pos.distance_to(at) < far)
func _swim_round(e: Sim.Ent) -> void:
	for i in Data.ERGS.size():
		var d: Vector2 = e.pos - Data.erg_center(i); var k := [e.id, i]
		if d.length() > Data.ERGS[i].r + D.wide: _round.erase(k); continue
		var was: Array = _round.get_or_add(k, [d.angle(), 0.0]); was[1] += angle_difference(was[0], d.angle()); was[0] = d.angle()
		if absf(was[1]) < TAU - 0.01: continue
		was[1] = 0.0; if not kept.has(i): s.toast("The serpents of the grass keep away from the %s" % Data.ERGS[i].name, "good")
		kept[i] = D.keeps

func tick(dt: float) -> void:
	for name: String in coming.keys():
		var c: Array = coming[name]; c[0] -= dt; if c[0] > 0.0: continue
		coming.erase(name); for p: Sim.P in s.players.values(): if p.name == name and p.dead <= 0.0: _rise(p, c[1])
	for d: Dictionary in [again, kept]:
		for k in d.keys(): d[k] -= dt; if d[k] <= 0.0: d.erase(k)
	for q: Array in skins: q[4] -= dt
	if skins and skins[0][4] <= 0.0: skins.pop_front()
	for e: Sim.Ent in s.ents.values(): if e.kind == "worm" and e.sub == "crooked" and e.state == "ride": _swim_round(e)
	for eid: int in owner.keys(): if not s.ents.has(eid): owner.erase(eid)
	for k: Array in _round.keys(): if not s.ents.has(k[0]): _round.erase(k)

func second() -> void:
	if s.parts.keep.trophies().size() >= 3 or s.parts.serpent.tamed: _crook()

func renamed(from: String, to: String, shared: bool) -> void:
	if shared: return
	Part.pass_on(folk, from, to); Part.pass_on(coming, from, to); Part.pass_on(again, from, to, func(a, b): return maxf(a, b))
	for beast: int in owner: if owner[beast] == from: owner[beast] = to
func left(p: Sim.P) -> void:
	coming.erase(p.name); var e := theirs(p.name); if e and e.driver in [0, p.peer]: e.driver = 0; e.state = "leave"; e.t = 0.0

func state() -> Dictionary:
	var d := {}; var o := {}
	for eid: int in owner:
		var who := 0; for p: Sim.P in s.players.values(): if p.name == owner[eid]: who = p.peer
		o[eid] = who
	if o: d.o = o
	if skins: d.skins = skins
	return d

func keep() -> Dictionary:
	var d := {}
	if folk: d.folk = folk.duplicate()
	if open: d.open = true
	if again: d.again = again.duplicate()
	if kept: d.kept = kept.duplicate()
	return d
func take(d: Dictionary) -> void:
	open = d.get("open") is bool and d.open
	if d.get("folk") is Dictionary: for n in d.folk: if n is String and d.folk[n] is String: folk[n] = d.folk[n]
	if d.get("again") is Dictionary: for n in d.again: if n is String and d.again[n] is float: again[n] = clampf(d.again[n], 0.0, D.again)
	if d.get("kept") is Dictionary: for i in d.kept: if i is int and i >= 0 and i < Data.ERGS.size() and d.kept[i] is float: kept[i] = clampf(d.kept[i], 0.0, D.keeps)

func follow(old: Part) -> void: folk = old.folk.duplicate(); open = old.open
