extends Part
## Chariots of fire: what they carry, where they are told to go, who rides and whom they run over. How they move along the track is in
## `Factory.rails`, which the host ticks here and every client runs for itself. A chariot is an `Ent` for all to see: pos and yaw are the
## chariot's middle, y the metres along its way, hopper its speed, t the number of its way, house its carts. `driver` stays 0.

const REINS := 8
const NAME := 20                        ## letters
enum {FULL, EMPTY, WAIT}               ## how long it stays: until its carts are full, until there is nothing more to do, so many seconds
enum {LOAD, UNLOAD}                    ## what a stop does with a chariot

var list: Array = []       ## {id, name, carts, load: item -> n, orders: [[stop, how, seconds]], at, with, say, low, there, stay, tile, flow, reins}. at: the order it is at. with: the number of those it shares its orders with, 0 for none. there: it stands at that stop, for `stay` seconds
var stops := {}            ## id of the building -> {name, mode, item, pos}. One that was broken stays until it is mended or something else stands there
var _thrown := {}          ## peer -> when a chariot last threw them
var _struck := {}          ## id of a raider -> when

func of(car: int) -> Dictionary:
	for c in list: if c.id == car: return c
	return {}
func _cap(c: Dictionary) -> int: return c.carts * Data.CHARIOT.cart
static func _sum(freight: Dictionary) -> int: return freight.values().reduce(func(a, b): return a + b, 0)
## The first name nobody has, then the same again with a number.
static func free_name(pool: Array, used: Array) -> String:
	for i in used.size() + 1:
		var tail: String = ["", " II", " III", " IV"][i] if i < 4 else " %d" % (i + 1)
		for n: String in pool: var name := n.left(NAME - tail.length()).strip_edges() + tail; if not name in used: return name
	return pool[0]
## Which stops there are. One that raiders broke keeps its name and its place in the orders, and the one that is mended in its place takes them.
func _sync() -> void:
	var fresh := {}; for b: Factory.B in s.fac.of("stop"): if not stops.has(b.id): fresh[b.pos] = b
	for stop in stops.keys():
		if s.fac.all.has(stop): continue
		var was: Dictionary = stops[stop]; var b: Factory.B = fresh.get(was.pos)
		if b == null and s.ruins.any(func(r): return r[0] == "stop" and r[1] == was.pos): continue
		stops.erase(stop); var to := 0; if b and was.lost: to = b.id; fresh.erase(was.pos); was.lost = false; stops[to] = was; _filter(b, was.item)
		for c in list:
			for i in range(c.orders.size() - 1, -1, -1):
				if c.orders[i][0] != stop: continue
				if to == 0: _drop(c, i); continue
				c.orders[i][0] = to; if i == c.at: _leave(c)
	for pos in fresh: var b: Factory.B = fresh[pos]; stops[b.id] = {name = free_name(Data.STOP_NAMES, _names(stops.values())), mode = LOAD, item = b.filter, pos = b.pos, lost = false}
	for stop in stops: stops[stop].lost = not s.fac.all.has(stop)
func _drop(c: Dictionary, i: int) -> void:
	c.orders.remove_at(i); if i == c.at: _leave(c)
	elif i < c.at: c.at -= 1
	if c.at >= c.orders.size(): c.at = 0
func _filter(b: Factory.B, item: String) -> void: if b.filter != item: s.fac.set_filter(b, item); s.construction.update(b)

# ---------------------------------------------------------------- what players ask for
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act.begins_with("chariot_") and act != "stop_set": return false
	if a.is_empty() or not a[0] is int or p.dead > 0.0: return true
	if act == "chariot_buy": _buy(p, s.fac.all.get(a[0])); return true
	if act == "stop_set":
		if not stops.has(a[0]): _sync()
		var q: Dictionary = stops.get(a[0], {}); if q.is_empty() or a.size() < 4: return true
		q.name = free_name([named(a[1], q.name)], _names(stops.values(), q)); if a[2] is int and a[2] in [LOAD, UNLOAD]: q.mode = a[2]
		if a[3] is String and (a[3] == "" or Data.ITEMS.has(a[3])): q.item = a[3]; if s.fac.all.has(a[0]): _filter(s.fac.all[a[0]], a[3])
		return true
	var c := of(a[0]); if c.is_empty(): return true
	var e: Sim.Ent = s.ents[c.id]; var x: Variant = a[1] if a.size() > 1 else null
	match act:
		"chariot_name": c.name = free_name([named(x, c.name)], _names(list, c))
		"chariot_orders": if x is Array: for q: Dictionary in group(list, c): _order(q, x)
		"chariot_copy": if x is int and a.size() > 2 and a[2] is bool: _copy(c, of(x), a[2])
		"chariot_own": c.with = 0; lone(list)
		"chariot_cart": if x is int: _cart(p, c, signi(x))
		"chariot_away": sell(c); s.toast("%s sent %s away" % [p.name, c.name])
		"chariot_ride": if x is int and x >= 0 and (x < c.carts * 2 or x == REINS): _ride(p, c, e, x)
		"chariot_pull": if p.on == c.id and p.seat == REINS and a.size() > 2 and (x is float or x is int) and a[2] is int: s.fac.rails.pull(c.id, x, a[2])
		"chariot_hit": if x is bool and x: _run_over(p, c, e)
		_: return false
	return true
## What the others are called.
static func _names(all: Array, but := {}) -> Array: return all.filter(func(q): return not is_same(q, but)).map(func(q): return q.name)
static func named(v: Variant, old: String) -> String:
	if not v is String: return old
	var n := Pattern.clean(v.replace("{", "").replace("}", "") + ".").trim_suffix(".").strip_edges().left(NAME).strip_edges(); return n if n else old   # the dot: `clean` has a word of its own for nothing
## Where among `new` the stop is that it was going to, at `at` of `old`. -1: it is gone from them, and it begins with the first.
static func going(old: Array, at: int, new: Array) -> int:
	var now: int = old[at][0] if old else 0
	if at < new.size() and new[at][0] == now: return at
	for i in new.size(): if new[i][0] == now: return i
	return -1
## Those whose orders are one with those of `c`, itself among them.
static func group(all: Array, c: Dictionary) -> Array: return all.filter(func(q): return q.with == c.with) if c.with else [c]
## One that shares with nobody shares not.
static func lone(all: Array) -> void: for c in all: if c.with and group(all, c).size() < 2: c.with = 0
## `c` leaves those it was with and goes over to `from`. Who had nobody gets the smallest number that is free.
static func join(all: Array, c: Dictionary, from: Dictionary) -> void:
	c.with = 0; lone(all)
	if from.with == 0:
		var n := 1; while all.any(func(q): return q.with == n): n += 1
		from.with = n
	c.with = from.with
## A chariot and its first cart. `k`: what building costs just now, see `Sim.mod`.
static func price(k: float, covenant := "") -> Dictionary:
	var d := Data.chariot(covenant); var cost := Data.scaled(d.cost, k).duplicate(); var cart := Data.scaled(d.cart_cost, k); for i in cart: cost[i] = cost.get(i, 0) + cart[i]
	return cost
func _buy(p: Sim.P, b: Factory.B) -> void:
	if b == null or b.kind != "stop" or not s.economy.has_tech(b.def): return
	_sync(); var d := Data.chariot(s.covenant); var gap := Factory.gap(b, p.p2()); if gap > 30.0: s.toast("Go to the chariot stop, %d m away" % gap, "bad", p.peer); return
	if list.size() >= d.max: s.toast("You can have %d chariots at most" % d.max, "bad", p.peer); return
	var t := s.fac.stop_tile(b); if t == Vector2i.MAX: s.toast("There is no track in front of the stop", "bad", p.peer); return
	var cost := price(s.mod("build_cost"), s.covenant)
	var c: float = d.price * s.cost_mul(); if s.economy.lacks(p, cost, c): return
	if not s.fac.rails.put(s.next_ent, t.x, t.y, 1): s.toast("The track is taken. Split it with a signal lamp" if _long(t) else "Track too short: %d tiles to one side" % d.tiles, "bad", p.peer); return
	s.economy.pay(cost, c); var q := _add(free_name(Data.CHARIOT_NAMES, _names(list)), 1); s.toast("%s is ready" % q.name, "good"); s.happen("chariot_bought", p.name, [q.name])
## Whether the track from here on would do for a chariot and a cart if nobody were on it.
func _long(t: Vector2i) -> bool:
	var r := NativeRails.new(); var n: int = Data.CHARIOT.tiles; for y in range(-n, n + 1): for x in range(-n, n + 1): if s.fac.rails.has_rail(t.x + x, t.y + y): r.lay(t.x + x, t.y + y, false)
	return r.put(1, t.x, t.y, 1)
## One that lies on the rails already, by the next number.
func _add(name: String, carts: int) -> Dictionary:
	var e := s.spawn("chariot", Vector2.ZERO); e.maxhp = 1.0; e.hp = 1.0; e.state = "idle"
	var c := {id = e.id, name = name, carts = carts, load = {}, orders = [], at = 0, with = 0, say = "", low = 0.0, there = false, stay = 0.0, tile = Vector2i.MAX, flow = 0.0, reins = false, still = false, under = false, wait = "", no = false}
	list.append(c); _show(c); return c
## Taken apart, and what it cost goes back into the stores.
func sell(c: Dictionary) -> void:
	var d := Data.chariot(s.covenant); s.economy.refund(s.economy.back(d.cost)); for i in c.carts: s.economy.refund(s.economy.back(d.cart_cost))
	_apart(c)
## Taken apart. Its load goes into the stores, over the limit if need be.
func _apart(c: Dictionary) -> void:
	s.economy.refund(c.load); s.seats.holder_gone(c.id); s.fac.rails.take_off(c.id); s.ents.erase(c.id); list.erase(c); lone(list); s.emit.call("chariot_gone", [c.id], 0)
func _cart(p: Sim.P, c: Dictionary, more: int) -> void:
	var n: int = c.carts + more; if more == 0 or n < 1 or n > Data.CHARIOT.carts: return
	if s.ents[c.id].hopper > 0.0 or _aloft(c.id): s.toast("Stop the chariot first", "bad", p.peer); return
	var cost := Data.scaled(Data.chariot(s.covenant).cart_cost, s.mod("build_cost")); if more > 0 and s.economy.lacks(p, cost): return
	if not s.fac.rails.carts(c.id, n): s.toast("Track behind too short or taken", "bad", p.peer); return
	c.carts = n; s.ents[c.id].house = n; if more > 0: s.economy.pay(cost); return
	s.economy.refund(s.economy.back(Data.chariot(s.covenant).cart_cost)); for q: Sim.P in s.seats.held_by(c.id): if q.seat < REINS and q.seat >= n * 2: s.seats.let_go(q)
	for k in c.load.keys():
		var over := mini(_sum(c.load) - _cap(c), c.load[k]); if over <= 0: continue
		s.economy.refund({k: over}); c.load[k] -= over; if c.load[k] == 0: c.load.erase(k)
func _order(c: Dictionary, rows: Array) -> void:
	if rows.any(func(r): return r is Array and r and not stops.has(r[0])): _sync()
	var w := _orders(rows); var i := going(c.orders, c.at, w); c.orders = w; c.at = maxi(0, i)
	if i < 0: _leave(c)
## The orders of another: once, or from now on as one with it. With those it shares with already nothing is left to share.
func _copy(c: Dictionary, from: Dictionary, share: bool) -> void:
	if from.is_empty() or from.id == c.id: return
	if not share:
		for q: Dictionary in group(list, c): _order(q, from.orders)
	elif c.with == 0 or c.with != from.with: join(list, c, from); _order(c, from.orders)
func _orders(rows: Array) -> Array:
	var w := []; for r in rows: if w.size() < Data.CHARIOT.orders and r is Array and r.size() > 2 and r[0] is int and stops.has(r[0]) and r[1] is int and r[1] in [FULL, EMPTY, WAIT] and r[2] is int: w.append([r[0], r[1], clampi(r[2], Data.CHARIOT.wait[0], Data.CHARIOT.wait[1])])
	return w
func _ride(p: Sim.P, c: Dictionary, e: Sim.Ent, seat: int) -> void:
	if p.on != c.id and (p.on or s.seats.held_by(-p.peer) or _far(p, c) > (20.0 if s.trust else 6.0)): return   # neither out of a belly, nor with somebody on the shoulder
	if seat == REINS and absf(e.hopper) > 0.5 or (seat == REINS or p.on != c.id) and _aloft(c.id): return   # in the air nobody gets on, and nobody drives
	if not c.under and s.seats.hold(p, c.id, seat): _hold_reins(c)
func seat_at(e: Sim.Ent, seat: int) -> Vector3:
	@warning_ignore("integer_division")
	var a: Vector3 = s.fac.rails.car(e.id, 0 if seat == REINS else seat / 2 + 1); return Vector3(a.x, s.terrain.height(a.x, a.y) + 1.0 + s.fac.rails.height(e.id, 0 if seat == REINS else seat / 2 + 1), a.y)
## From when it begins to rise until it stands on the track again.
func _aloft(car: int) -> bool: return s.fac.rails.up(car) or s.fac.rails.height(car, 0) > 0.0
## Metres to the nearest of its cars.
func _far(p: Sim.P, c: Dictionary) -> float:
	var d := INF; for i in c.carts + 1: var a: Vector3 = s.fac.rails.car(c.id, i); d = minf(d, p.p2().distance_to(Vector2(a.x, a.y)))
	return d

# ---------------------------------------------------------------- run over
const SLACK := 0.6   ## seconds that a throw may come early. Their own machine keeps to the full time, but a line does not carry every message equally fast, and a throw that is refused has no name
## Whether chariots leave somebody alone for a moment, `last`: when one threw them.
## How long pranks may go on without a break is counted for all of them together, see `weary` in the part `carry`.
static func spared(last: float, now: float) -> bool: return now - last < Data.CHARIOT.again - SLACK
## They saw it on their own machine, the host only looks whether it can be. Costs them a few seconds and nothing else.
func _run_over(p: Sim.P, c: Dictionary, e: Sim.Ent) -> void:
	if p.on or p.vehicle or p.worm or p.dead > 0.0 or s.parts.games.plays(p) or e.hopper <= 1.0 or e.state == "fly" or _far(p, c) > 12.0: return
	var by := driver(c); if not (s.may_prank(by, p) if by else s.rules.pranks and p.fair): return
	var shared: Part = s.parts.carry; if spared(_thrown.get(p.peer, -INF), s.time) or shared.weary(p): return
	_thrown[p.peer] = s.time; shared.count(p); s.seats.holder_gone(-p.peer); if by: shared.blame[p.peer] = [by.name, s.time]
	s.toast("%s was taken by %s's chariot" % [p.name, by.name] if by else "The chariot did not stop for %s" % p.name); s.happen("run_over", by.name if by else c.name, [p.name])
func driver(c: Dictionary) -> Sim.P:
	for p: Sim.P in s.seats.held_by(c.id): if p.seat == REINS: return p
	return null
func left(p: Sim.P) -> void: _thrown.erase(p.peer)
func _strike() -> void:
	for eid in _struck.keys(): if s.time - _struck[eid] > Data.CHARIOT.again: _struck.erase(eid)
	if not list.any(func(c): return s.ents[c.id].hopper > 2.0): return
	for e: Sim.Ent in s.ents.values():
		if not SimFight.on_foot(e) or _struck.has(e.id): continue
		var t := s.fac.rails.touch(e.pos, 0.5); if t.is_empty() or t[4] <= 2.0: continue
		var by := driver(of(int(t[0]))); _struck[e.id] = s.time; s.fight.hurt_enemy(e, Data.CHARIOT.hit, by.peer if by else 0)
## A serpent had it between its teeth, and let go.
func bitten(e: Sim.Ent) -> void:
	var c := of(e.id); if c.is_empty() or c.low > 0.0 or e.state == "fly" or s.terrain.is_rock(e.pos.x, e.pos.y): return
	c.low = Data.CHARIOT.low; s.toast("A serpent has bitten %s. It stands still for a minute" % c.name, "bad", 0, e.pos); s.happen("chariot_bitten", "", [c.name])
func noises() -> Array:
	var r := []; for c in list: var e: Sim.Ent = s.ents[c.id]; if e.hopper > 0.5 and e.state != "fly" and not s.terrain.is_rock(e.pos.x, e.pos.y): r.append([e.pos, Data.CHARIOT.noise, e.id])
	return r

# ---------------------------------------------------------------- on the way
func second() -> void: _sync()
## A stop can be broken and mended within the same second.
func heard(what: String, _who: String, data: Array) -> void: if what == "lost" and data == ["stop"]: _sync()
func tick(dt: float) -> void:
	if list.is_empty(): return
	var rest: bool = s.mod("streams") <= 0.0; var rails := s.fac.rails
	for c in list:
		if c.low > 0.0: c.low = maxf(0.0, c.low - dt)
		var e: Sim.Ent = s.ents[c.id]; c.under = s.fac.water > -INF and not _aloft(c.id) and s.terrain.height(e.pos.x, e.pos.y) < s.fac.water - Factory.DROWN; if c.under: s.seats.holder_gone(c.id)   # the flood is over the track: whoever sat on it swims
		var still: bool = rest or c.low > 0.0 or c.under; if still != c.still: c.still = still; rails.still(c.id, still)
		_hold_reins(c); if not still and not c.reins: _serve(c, dt)
	var h := rails.tick(dt, Data.CHARIOT.whirl)
	for i in range(0, h.size(), 3):
		var c := of(h[i]); if c.is_empty(): continue
		match h[i + 1]:
			1: c.there = true; c.stay = 0.0; c.flow = 0.0; c.wait = ""; c.no = false
			2: c.wait = ""; s.emit.call("chariot_way", _way(c), 0)
			3, 6: c.no = true; c.wait = ""
			4: var o := of(h[i + 2]); c.wait = o.get("name", ""); c.no = false
			5: c.wait = ""
	for c in list: _show(c)
	_strike()
func _hold_reins(c: Dictionary) -> void:
	var on := driver(c) != null; if on == c.reins: return
	c.reins = on; s.fac.rails.reins(c.id, on); _leave(c)
## Its goal has to be given anew.
func _leave(c: Dictionary) -> void: c.there = false; c.tile = Vector2i.MAX; c.wait = ""; c.no = false; s.fac.rails.halt(c.id)
func _serve(c: Dictionary, dt: float) -> void:
	if c.orders.is_empty(): return
	var o: Array = c.orders[c.at]; var b: Factory.B = s.fac.all.get(o[0]); var t := s.fac.stop_tile(b) if b else Vector2i.MAX
	if t != c.tile: _leave(c); c.tile = t; if t != Vector2i.MAX: s.fac.rails.send(c.id, t.x, t.y)
	if t == Vector2i.MAX: c.no = true; return
	if not c.there: return
	c.stay += dt; c.flow = minf(c.flow + Data.CHARIOT.load * dt * s.fac.pace(b.id), Data.CHARIOT.load); var n := int(c.flow); var q: Dictionary = stops[b.id]; if n > 0: c.flow -= n; _move(c, b, q, n)
	if not _done(c, b, q, o): return
	c.at = (c.at + 1) % c.orders.size(); c.stay = 0.0; if c.orders[c.at][0] != b.id: _leave(c)
## Up to n items between a stop and the carts.
func _move(c: Dictionary, b: Factory.B, q: Dictionary, n: int) -> void:
	var nat := s.fac.nat
	var all: Dictionary = b.inv if q.mode == LOAD else c.load
	for k in [q.item] if q.item else all.keys():
		if n <= 0: break
		var i: int = Data.IDX[k]; var got: int = nat.fetch(b.id, i, mini(n, _cap(c) - _sum(c.load))) if q.mode == LOAD else nat.give(b.id, i, mini(n, c.load.get(k, 0)))
		if got <= 0: continue
		n -= got; c.load[k] = c.load.get(k, 0) + (got if q.mode == LOAD else -got); if c.load[k] <= 0: c.load.erase(k)
## Whether it may go on. Full: the carts are, or at a stop that unloads the stop is. Empty: there is nothing more that this stop gives or takes, or
## no room for more of it.
func _done(c: Dictionary, b: Factory.B, q: Dictionary, o: Array) -> bool:
	if o[1] == WAIT: return c.stay >= o[2] - 0.001
	var here: Dictionary = b.inv; var from: Dictionary = here if q.mode == LOAD else c.load; var none: bool = not from.has(q.item) if q.item else from.is_empty()
	if q.mode == LOAD: return _sum(c.load) >= _cap(c) or o[1] == EMPTY and none
	return none or o[1] == FULL and _sum(here) >= b.def.cap
func _show(c: Dictionary) -> void:
	var e: Sim.Ent = s.ents[c.id]; var r := s.fac.rails.row(c.id); if r.is_empty(): return
	if e.hopper <= 0.0 and r[1] > 0.0: c.no = false   # until it gets on: a cart more is a new way as well, and leads no further
	e.y = r[0]; e.hopper = r[1]; e.pos = Vector2(r[2], r[3]); e.yaw = r[4]; e.t = r[5]; e.house = c.carts
	c.say = "Bitten, %d s left" % ceili(c.low) if c.low > 0.0 else "" if c.still else ("Waiting for %s" % c.wait if c.wait else (("No way to %s" if s.fac.all.has(c.orders[c.at][0]) else "%s is broken") % stops[c.orders[c.at][0]].name if c.no and c.orders and stops.has(c.orders[c.at][0]) else ""))
	e.state = "fly" if s.fac.rails.up(c.id) else "low" if c.low > 0.0 else ("ride" if c.reins else ("idle" if c.there or c.orders.is_empty() or c.still else ("wait" if c.wait or c.no else "go")))

# ---------------------------------------------------------------- what others know of it, and what is saved
func _way(c: Dictionary) -> Array: var r := s.fac.rails; return [c.id, c.carts, int(r.row(c.id)[5]), r.start(c.id), r.way(c.id), r.rest(c.id) if r.up(c.id) and not r.hangs(c.id) else -1.0]   # last: where it will come down
func state() -> Dictionary:
	if list.is_empty() and stops.is_empty(): return {}
	var w := {}; for stop in stops: var q: Dictionary = stops[stop]; w[stop] = [q.name, q.mode, q.item]
	var n := {}; for stop in stops: var b: Factory.B = s.fac.all.get(stop); if b and b.inv: n[stop] = b.inv
	return {c = list.map(func(c): return [c.id, c.name, c.load, c.orders, c.at, c.say, c.with]), s = w, n = n}   # n: what lies in the stops, a client does not know that by itself
func hello(_p: Sim.P) -> Dictionary: return {ways = list.map(_way)} if list else {}
func keep() -> Dictionary:
	if list.is_empty() and stops.is_empty(): return {}
	var w := {}; for stop in stops: var q: Dictionary = stops[stop]; w[stop] = [q.name, q.mode, q.item, q.pos]
	return {c = list.map(func(c): return [c.name, c.carts, c.load.duplicate(), c.orders.duplicate(true), c.at, c.low, s.fac.rails.start(c.id), s.fac.rails.way(c.id), s.fac.rails.rest(c.id), s.fac.rails.hangs(c.id), c.with]), s = w}
func take(d: Dictionary) -> void:
	if d.get("s") is Dictionary:
		for stop in d.s:
			var q: Variant = d.s[stop]; if not stop is int or not q is Array or q.size() < 3 or not (q[0] is String and q[1] is int and q[2] is String): continue
			var b: Factory.B = s.fac.all.get(stop); if b and b.kind != "stop" or b == null and not (q.size() > 3 and q[3] is Vector2i): continue
			stops[stop] = {name = free_name([named(q[0], Data.STOP_NAMES[0])], _names(stops.values())), mode = clampi(q[1], LOAD, UNLOAD), item = q[2] if Data.ITEMS.has(q[2]) else "", pos = b.pos if b else q[3], lost = b == null}
	_sync(); if not d.get("c") is Array: return
	for r in d.c: if r is Array and r.size() > 8 and list.size() < Data.CHARIOT.max: _again(r)
	var first := {}   # who shares holds the same orders, whatever the save says: those of the first
	for c in list:
		if not first.has(c.with): first[c.with] = c
		elif c.with: c.orders = first[c.with].orders.duplicate(true); c.at = clampi(c.at, 0, maxi(0, c.orders.size() - 1))
	lone(list)
## One out of a save, where it was, or where it would come down. One that had no place for that yet is up again. If its track is gone it stands on the nearest that has room, else it goes back into the stores.
func _again(r: Array) -> void:
	var name := named(r[0], ""); name = free_name([name] if name else Data.CHARIOT_NAMES, _names(list))
	var carts := clampi(r[1], 1, Data.CHARIOT.carts) if r[1] is int else 1; var freight := {}; if r[2] is Dictionary: for k in r[2]: if Data.ITEMS.has(k) and r[2][k] is int and r[2][k] > 0: freight[String(k)] = mini(r[2][k], carts * Data.CHARIOT.cart - _sum(freight))
	for k in freight.keys(): if freight[k] <= 0: freight.erase(k)
	var rails := s.fac.rails; var car := s.next_ent; var start: Vector2i = r[6] if r[6] is Vector2i else Vector2i.ZERO; var way: PackedByteArray = r[7] if r[7] is PackedByteArray else PackedByteArray(); var dist: float = r[8] if r[8] is float and is_finite(r[8]) else 0.0
	if way.size() < 20000: rails.follow(car, carts, 1, start, way, -1.0); rails.hear(car, 1, dist, 0.0, false)
	if not rails.sits(car, r.size() > 9 and r[9] is bool and r[9]):
		rails.take_off(car)
		if not _near(car, start, carts):
			var d := Data.chariot(s.covenant); s.economy.refund(freight); s.economy.refund(s.economy.back(d.cost)); for i in carts: s.economy.refund(s.economy.back(d.cart_cost))
			return
	var c := _add(name, carts); c.load = freight; c.orders = _orders(r[3]) if r[3] is Array else []; c.at = clampi(r[4], 0, maxi(0, c.orders.size() - 1)) if r[4] is int else 0; c.low = clampf(r[5], 0.0, Data.CHARIOT.low) if r[5] is float and is_finite(r[5]) else 0.0
	c.with = maxi(0, r[10]) if r.size() > 10 and r[10] is int else 0
func _near(car: int, to: Vector2i, carts: int) -> bool:
	var tiles := s.fac.all.values().filter(func(b): return b.kind == "track"); tiles.sort_custom(func(a, b): return a.pos.distance_squared_to(to) < b.pos.distance_squared_to(to))
	for b in tiles: if s.fac.rails.put(car, b.pos.x, b.pos.y, carts): return true
	return false
