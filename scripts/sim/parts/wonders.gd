class_name Wonders extends Part
## Four wonders. At an altar the crew gives goods for one, and it waits until somebody calls it, wherever they stand. Each can be called
## once a day, and one of each can wait. The numbers are `Data.WONDERS`.
## What they do hangs on other rules: `Sim.tide` asks `dry`, `Sim.noises` asks `hidden`, the clock asks `mod("day")`.

const D := Data.WONDERS
const STILL := 1e9                 ## times as long as usual the day is while the sun stands
const NO_ROAD := "Stand on a bank and look straight over the water"; const NO_ROCK := "There is no room for a rock before you"; const NO_SUN := "There is no sun to be seen"
const STEP := 0.5                  ## metres between two looks at the ground
var ready := {}                    ## id -> true: offered for, and not called yet
var called := {}                   ## id -> the day it was called last
var on := {}                       ## id -> {t: seconds left, who: a name, and what it needs: a and b, at, yaw}

# ---------------------------------------------------------------- the ground, asked by the client as well
static func way(yaw: float) -> Vector2: return Vector2(-sin(yaw), -cos(yaw))
## The road through the water from whoever stands there and looks that way: [bank, other bank], or [] when there is no water or no other bank near enough.
## A sandbar on which two feet have no room is not the other bank.
static func crossing(t: Terrain, at: Vector2, yaw: float) -> Array:
	var d := way(yaw); var m := D.waters; if t.open(at.x, at.y): return []
	var s := 0.0; while s <= m.shore and not t.open(at.x + d.x * s, at.y + d.y * s): s += STEP
	if s > m.shore: return []
	var from := s; var land := 0.0
	while s <= from + m.long:
		s += STEP; land = land + STEP if not t.open(at.x + d.x * s, at.y + d.y * s) else 0.0
		if land >= 3.0: return [at + d * maxf(0.0, from - 2.0), at + d * s]
	return []
## Where the rock would stand, INF: not here.
static func site(f: Factory, t: Terrain, at: Vector2, yaw: float) -> Vector2:
	var q := at + way(yaw) * float(D.rock.ahead); var lo := INF; var hi := -INF
	for i in 9:
		var o := q + (Vector2.from_angle(i * TAU / 8.0) * float(D.rock.room) if i else Vector2.ZERO); var k := Factory.tile(Vector3(o.x, 0, o.y)); var y := t.bed_height(o.x, o.y); lo = minf(lo, y); hi = maxf(hi, y)
		if t.wet(o.x, o.y) or f.kept(o) or f.at(k) or f.piece(k, 0) or maxf(absf(o.x), absf(o.y)) > 930.0: return Vector2.INF
	return q if hi - lo <= D.rock.steep else Vector2.INF
## Is that on the road from a to b?
static func between(a: Vector2, b: Vector2, at: Vector2, wide: float) -> bool:
	var d := b - a; var l := d.length(); if l < 0.01: return false
	var u := (at - a).dot(d) / l; return u >= 0.0 and u <= l and absf((at - a).cross(d)) / l <= wide

# ---------------------------------------------------------------- what the other rules ask
func dry(at: Vector2) -> bool: return on.has("waters") and between(on.waters.a, on.waters.b, at, D.waters.wide)
func under(at: Vector2) -> bool: return on.has("cloud") and on.cloud.at.distance_to(at) <= D.cloud.wide
func by_rock(at: Vector2) -> bool: return on.has("rock") and on.rock.at.distance_to(at) <= D.rock.near
func mod(key: String) -> float: return STILL if key == "day" and on.has("sun") else 1.0
## Under the cloud serpents hear nothing but giants and a ram's horn.
func hidden(l: Array) -> Array: return l if not on.has("cloud") else l.filter(func(n): return n[1] >= D.cloud.loud or not under(n[0]))
## And one that circles there passes over whoever is under it.
func spare(p: Sim.P, n: float, e: Sim.Ent) -> float: return 0.0 if e and e.state == "circle" and under(p.p2()) else n

# ---------------------------------------------------------------- offered and called
static func price(id_: String, mul: float) -> Dictionary: return Data.scaled(D[id_].cost, mul)
func spent(k: String) -> bool: return called.get(k, 0) >= s.day()
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["wonder_offer", "wonder"]: return false
	if not a or not a[0] is String or not D.has(a[0]) or p.dead > 0.0: return true
	if act == "wonder_offer": _offer(p, a[0])
	else: _call(p, a[0], a.slice(1))
	return true
func _offer(p: Sim.P, k: String) -> void:
	if s._at(p, "altar") == null: return
	var no := _no(k); if ready.has(k): no = "It waits already for somebody to call it"
	if no != "": s.toast(no, "bad", p.peer); return
	var c := price(k, s.cost_mul()); if not s.can_afford(c): s.toast("Not enough materials in company storage", "bad", p.peer); return
	s.pay(c); ready[k] = true; s.toast("%s made an offering. %s: call it where you need it" % [p.name, D[k].name], "faith"); s.fx("wonder", p.pos, k)
func _no(k: String) -> String:
	if s.ending(): return "This garden is at its end"
	return "It has been called today" if spent(k) else ""
func _call(p: Sim.P, k: String, a: Array) -> void:
	if not ready.has(k): return
	var no := _no(k); var r := {t = float(D[k].last), who = p.name}; if no == "" and not s.stands(p.on, p.seat) and p.on or p.vehicle or p.worm: no = "Stand on your feet to call it"
	if no == "" and k in ["waters", "rock"]:
		var at := Vector2(a[0], a[1]) if a.size() == 3 and a.all(func(x): return x is float and is_finite(x)) else Vector2.INF
		if not at.is_finite() or p.on or at.distance_to(p.p2()) > D[k].slack: no = "You are too far away from there"
		else: no = _lay(k, r, at, a[2])
	if no == "" and k == "sun" and (s.sunlight() <= 0.0 or s.clock >= 0.75): no = NO_SUN
	if no != "": s.toast(no, "bad", p.peer); s.emit.call("wonder_no", k, p.peer); return
	if k == "cloud": r.at = p.p2()
	ready.erase(k); called[k] = s.day(); if on.has(k): _end(k)
	on[k] = r; _begin(k); s.emit.call("wonder", [k, p.name, p.peer, state()], 0); s.happen("wonder", p.name, [k])
## Finds the road or the place for the rock, or says why there is none.
func _lay(k: String, r: Dictionary, at: Vector2, yaw: float) -> String:
	if k == "rock": r.at = site(s.fac, s.terrain, at, yaw); r.yaw = yaw; return "" if r.at.is_finite() else NO_ROCK
	var l := crossing(s.terrain, at, yaw); if l.is_empty(): return NO_ROAD
	r.a = l[0]; r.b = l[1]; return ""
func _begin(k: String) -> void:
	if k == "rock": on.rock.bare = [on.rock.at, D.rock.room, "Nothing may stand by the rock"]; s.fac.keep_out.append(on.rock.bare)
	if k == "sun": s.mods_changed()
func _end(k: String) -> void:
	var r: Dictionary = on[k]; on.erase(k)
	match k:
		"rock": s.fac.keep_out.erase(r.bare)
		"sun": s.mods_changed()
		"waters": _return(r)
## And the waters returned: raiders on the road are gone, people swim.
func _return(r: Dictionary) -> void:
	for e: Sim.Ent in s.ents.values(): if e.kind == "enemy" and between(r.a, r.b, e.pos, D.waters.wide) and s.terrain.wet(e.pos.x, e.pos.y): s.hurt_enemy(e, e.hp + 1.0)

# ---------------------------------------------------------------- while they last
func tick(dt: float) -> void:
	for k: String in on.keys(): on[k].t -= dt; if on[k].t <= 0.0 or s.ending(): _end(k)
	if on.has("cloud"): var p := leader(); if p: on.cloud.at = on.cloud.at.move_toward(p.p2(), D.cloud.speed * dt)
## Whoever called the cloud, and when they are not here, whoever is nearest to it.
func leader() -> Sim.P:
	var best: Sim.P = null; var near := INF
	for p: Sim.P in s.players.values():
		if p.name == on.cloud.who: return p
		var d := p.p2().distance_to(on.cloud.at); if d < near: near = d; best = p
	return best
## The rock heals whoever stands near, also right after a blow and while the rivers are blood.
func second() -> void: for p: Sim.P in s.players.values(): if p.dead <= 0.0 and s.afoot(p) and by_rock(p.p2()): p.hp = minf(Data.PLAYER_HP, p.hp + D.rock.mend)

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary:
	var r := {}; if ready: r.ready = ready.keys()
	var l := D.keys().filter(spent); if l: r.spent = l
	if on: r.on = {}
	for k: String in on: var o: Dictionary = on[k].duplicate(); o.erase("bare"); r.on[k] = o
	if on.has("cloud"): var p := leader(); r.on.cloud.by = p.peer if p else 0
	return r
func hello(_p: Sim.P) -> Dictionary: return state()
## The cloud follows whoever called it.
func renamed(from: String, to: String, shared: bool) -> void:
	if not shared: for o: Dictionary in on.values(): if o.who == from: o.who = to
func keep() -> Dictionary:
	if not (ready or called or on): return {}
	var r := {ready = ready.keys(), called = called.duplicate(), on = {}}; for k: String in on: var o: Dictionary = on[k].duplicate(); o.erase("bare"); r.on[k] = o
	return r
func take(d: Dictionary) -> void:
	for k: String in on.keys(): if k == "rock": s.fac.keep_out.erase(on.rock.bare)
	ready = {}; called = {}; on = {}
	if d.get("ready") is Array: for k in d.ready: if _known(k): ready[str(k)] = true
	if d.get("called") is Dictionary: for k in d.called: if _known(k) and d.called[k] is int: called[str(k)] = mini(d.called[k], s.day())
	if d.get("on") is Dictionary: for k in d.on: if _known(k) and d.on[k] is Dictionary: _again(str(k), d.on[k])
static func _known(k: Variant) -> bool: return (k is String or k is StringName) and D.has(k)
static func _spot(x: Variant) -> bool: return x is Vector2 and x.is_finite() and maxf(absf(x.x), absf(x.y)) <= 1000.0
func _again(k: String, o: Dictionary) -> void:
	if not (o.get("t") is float and is_finite(o.t) and o.t > 0.0 and o.get("who") is String): return
	var r := {t = minf(o.t, D[k].last), who = o.who}
	match k:
		"waters":
			if not (_spot(o.get("a")) and _spot(o.get("b")) and o.a.distance_to(o.b) <= D.waters.long + D.waters.shore + 5.0): return
			r.a = o.a; r.b = o.b
		"rock", "cloud":
			if not _spot(o.get("at")): return
			r.at = o.at; if k == "rock": r.yaw = o.yaw if o.get("yaw") is float and is_finite(o.yaw) else 0.0
	on[k] = r; _begin(k)
