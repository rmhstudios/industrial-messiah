class_name Servants extends Part
## Servants of clay: figures woken at a potter's house, who carry goods between chests, lay what is planned, raise what lies broken and fill the
## defences within reach of it. They need water, crack in the sun on withered land and hide from raiders. Numbers in `Data.CLAY`, what is seen of
## them in scripts/client/features/servants.gd, their way round buildings in native/src/clay.rs.
##
## A servant has a job of one or two legs. Each leg is a square of tiles to walk to and a deed to do beside it. What is in their hands is
## the crew's: whatever becomes of them, it goes back into the stores.

const C := Data.CLAY
enum {IDLE, WALK, WORK, RUN, INSIDE}
const HAUL := 1; const BUILD := 2; const RUBBLE := 4; const SUPPLY := 8; const ALL := 15   ## bits, in the order of Data.CLAY.jobs
const DEFENCES := ["turret", "harpoon", "barracks"]

class One:
	var id := 0; var at := Vector2.ZERO; var yaw := 0.0; var state := IDLE; var wet := 1.0; var crack := 0.0; var item := ""; var n := 0
	var legs := []                     ## [{do, pos, size, ...}], the first is under way. Empty: nothing to do
	var path := PackedVector2Array(); var step := 0; var built := []   ## the corners of their way, which is next, and what stood when it was found
	var t := 0.0; var wait := 0.0      ## seconds until the deed is done, and until they look for work again

var houses := {}                       ## id of a potter's house -> {bits, all: [One, ...], scare: seconds they still hide}
var marks := {}                        ## id of a chest -> [item, how many it shall hold], or ["", 0] for one they empty
var _next := 1; var _foes := PackedVector2Array(); var _foes_t := 0.0; var _not := {}   ## _not: what could not be done -> when it is tried again
var _warned := -1e9

func house(b: Factory.B) -> Dictionary: return houses.get_or_add(b.id, {bits = ALL, all = [], scare = 0.0})
## A chest is served by every house that reaches it.
static func reaches(home: Factory.B, at: Vector2) -> bool: return home.center().distance_to(at) <= C.reach
static func served(fac: Factory, b: Factory.B) -> bool: return b.type == "crate" and fac.of("potter").any(func(h): return reaches(h, b.center()))

# ---------------------------------------------------------------- what players ask
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["clay_wake", "clay_jobs", "clay_chest"]: return false
	if a.is_empty() or not a[0] is int or p.dead > 0.0: return true
	var b: Factory.B = s.fac.all.get(a[0]); if b == null or Factory.gap(b, p.p2()) > C.wake + (20.0 if s.trust else 0.0): return true
	match act:
		"clay_wake" when b.kind == "potter":
			var h := house(b); if h.all.size() >= C.most: return true
			if s.economy.lacks(p, C.cost): return true
			s.economy.pay(C.cost); _wake(b); s.emit.call("clay_woke", [b.id], 0)
		"clay_jobs" when b.kind == "potter" and a.size() > 1 and a[1] is int: house(b).bits = a[1] & ALL
		"clay_chest" when b.type == "crate":
			if a.size() < 2: _mark(b.id, []); return true
			if not a[1] is String or a.size() < 3 or not a[2] is int: return true
			if a[1] == "": _mark(b.id, ["", 0])
			elif Data.ITEMS.has(a[1]): _mark(b.id, [a[1], clampi(a[2], 1, int(b.def.cap))])
	return true
func _mark(id_: int, m: Array) -> void:
	if m: marks[id_] = m
	else: marks.erase(id_)
	s.emit.call("clay_mark", [id_, m], 0)
func _wake(b: Factory.B) -> One:
	var v := One.new(); v.id = _next; _next = _next % 65000 + 1; v.at = _door(b); v.wait = 1.0; house(b).all.append(v); return v
@warning_ignore("integer_division")
static func _sill(b: Factory.B) -> Vector2i: return b.pos + Vector2i.ONE * (b.size / 2) + Factory.DIRS[b.rot] * (b.size / 2 + 1)   ## the tile before its door
static func _door(b: Factory.B) -> Vector2: return (Vector2(_sill(b)) + Vector2.ONE * 0.5) * Data.TILE

# ---------------------------------------------------------------- ten times a second
func tick(dt: float) -> void:
	if houses.is_empty(): return
	_foes_t -= dt; if _foes_t <= 0.0: _foes_t = 0.3; _look_out()
	var rest := s.resting() or s.ending(); var sun := s.sunlight() > 0.2
	for id_: int in houses.keys():
		var h: Dictionary = houses[id_]; var b: Factory.B = s.fac.all.get(id_)
		if b == null:
			for v: One in h.all: _drop(v); _crumble(v)
			houses.erase(id_); continue
		if _near(b.center(), C.fear) or h.all.any(func(v): return v.state != INSIDE and _near(v.at, C.fear)): h.scare = C.calm
		else: h.scare = maxf(0.0, h.scare - dt)
		for v: One in h.all.duplicate():
			if h.scare > 0.0 or rest: _flee(v, b, dt, h.scare > 0.0)
			else: _live(v, b, h, dt)
			if v.state != INSIDE and not _suffer(v, b, dt, sun): h.all.erase(v)
func _look_out() -> void:
	_foes.clear(); for e: Sim.Ent in s.ents.values(): if SimFight.on_foot(e) and not Strongholds.idle(e): _foes.append(e.pos)
func _near(p: Vector2, far: float) -> bool:
	for q in _foes: if q.distance_squared_to(p) < far * far: return true
	return false
## Water, sun and raiders. False: that was the end of this one.
func _suffer(v: One, b: Factory.B, dt: float, sun: bool) -> bool:
	if _foes and _near(v.at, C.catch): _drop(v); _crumble(v); return false
	if Factory.gap(b, v.at) < 3.0: return true   # in the shade of the house
	var dry: bool = sun and s.parts.land.at(v.at) < Data.LAND.dry; v.wet = maxf(0.0, v.wet - dt / C.drink * (C.dry if dry else 1.0))
	if v.wet > 0.0: v.crack = maxf(0.0, v.crack - dt / C.crack); return true
	if not dry: return true
	v.crack += dt / C.crack
	if v.crack > 0.3 and s.time - _warned > 120.0: _warned = s.time; s.toast("A servant of clay cracks in the sun. The potter's house needs water", "bad")
	if v.crack < 1.0: return true
	_drop(v); _crumble(v); return false
func _crumble(v: One) -> void: s.emit.call("clay_broke", [s.terrain.at(v.at)], 0)
## What is in their hands goes into the stores, whether or not there is room.
func _drop(v: One) -> void:
	if v.n > 0: s.economy.refund({v.item: v.n})
	v.n = 0; v.item = ""; v.legs = []; v.path.clear()

func _flee(v: One, b: Factory.B, dt: float, scared: bool) -> void:
	if v.state == INSIDE: return
	if v.legs.is_empty() or v.legs[0].do != "hide": v.legs = [_leg("hide", b, {pos = _sill(b), size = 1})]; v.t = 0.0; if not _way(v): v.state = INSIDE; v.legs = []; return
	if _walk(v, dt, C.haste if scared else C.pace): v.state = INSIDE; v.legs = []
	else: v.state = RUN if scared else WALK
func _live(v: One, b: Factory.B, h: Dictionary, dt: float) -> void:
	if v.state == INSIDE: v.state = IDLE; v.at = _door(b); v.wait = 0.3 * (v.id % 4)
	if v.legs and v.legs[0].do == "hide": v.legs = []
	if v.legs.is_empty():
		v.state = IDLE; v.wait -= dt; if v.wait > 0.0: return
		v.wait = 1.0; if not _seek(v, b, h): return
	if v.t > 0.0:
		v.state = WORK; v.t -= dt; if v.t > 0.0: return
		if _deed(v, b): v.legs.pop_front()
		else: v.legs = []
		if v.legs and not _way(v): v.legs = []
		v.wait = 0.0; return
	v.state = WALK; if _walk(v, dt, C.pace * (C.parched if v.wet <= 0.0 else 1.0)):
		if v.legs[0].do == "home": v.legs = []; v.state = IDLE
		else: v.t = C.work

# ---------------------------------------------------------------- walking
static func _leg(what: String, b: Factory.B, more := {}) -> Dictionary: return {do = what, b = b.id, pos = b.pos, size = b.size}.merged(more, true)
func _now() -> Array: return [s.fac.next_id, s.fac.all.size()]
## Finds the way to the first leg. False: there is none.
func _way(v: One) -> bool:
	var l: Dictionary = v.legs[0]; v.built = _now(); v.step = 0
	v.path = s.fac.nat.way(v.at, l.pos.x, l.pos.y, l.size, int(C.reach * 1.5 / Data.TILE), s.terrain.nat, maxf(s.fac.water, s.terrain.level), C.wade)
	if v.path and not v.path[0].is_finite(): v.path.clear(); return false
	if v.path: v.path[-1] += Vector2.from_angle(v.id * 2.4) * 0.5   # so that two who stand there are two
	return true
## One step on. True: there.
func _walk(v: One, dt: float, pace: float) -> bool:
	if v.built != _now() and not _way(v): v.legs = [{do = "home"}]; return true   # something was built or taken down meanwhile, and now nobody can get there
	var go := pace * dt
	while v.step < v.path.size():
		var to := v.path[v.step]; var d := v.at.distance_to(to); if d > 0.05: v.yaw = rotate_toward(v.yaw, atan2(-(to.x - v.at.x), -(to.y - v.at.y)), dt * 8.0)
		if d > go: v.at = v.at.move_toward(to, go); return false
		v.at = to; go -= d; v.step += 1
	var l: Dictionary = v.legs[0]; if l.has("pos"): var c: Vector2 = (Vector2(l.pos) + Vector2.ONE * l.size * 0.5) * Data.TILE - v.at; if c.length() > 0.1: v.yaw = atan2(-c.x, -c.y)
	return true

# ---------------------------------------------------------------- looking for work
func _begin(v: One, key: Variant, legs: Array) -> bool:
	v.legs = legs; if _way(v): v.t = 0.0; return true
	v.legs = []; _not[key] = s.time + C.again; return false
func _may(key: Variant) -> bool: return s.time >= _not.get(key, -INF)
func _within(b: Factory.B, l: Array) -> Array: return l.filter(func(q): return reaches(b, q.center()))
func _nearest(l: Array, at: Vector2) -> Factory.B:
	var best: Factory.B = null; var bd := INF
	for b: Factory.B in l: var d := b.center().distance_squared_to(at); if d < bd and _may(b.id): bd = d; best = b
	return best
## Where the crew's stores can be reached.
func _stores(home: Factory.B) -> Array: return _within(home, s.fac.stores + s.fac.of("silo"))
func _seek(v: One, b: Factory.B, h: Dictionary) -> bool:
	var jar: int = b.inv.get("water", 0)
	if v.wet < C.thirsty and jar > 0 and _begin(v, b.id, [_leg("drink", b)]): return true
	if v.n > 0:   # they were called away with it
		var to := _nearest(_stores(b), v.at); if to and _begin(v, to.id, [_leg("give", to)]): return true
		_drop(v)
	@warning_ignore("integer_division")
	if jar + _coming(b.id, "water") < C.jar / 2 and _fetch(v, b, "water", C.jar - jar, b): return true
	if h.bits & SUPPLY and _supply(v, b): return true
	if h.bits & RUBBLE and _rubble(v, b): return true
	if h.bits & BUILD and _build(v, b): return true
	if h.bits & HAUL and _haul(v, b): return true
	if Factory.gap(b, v.at) > 3.0: return _begin(v, 0, [_leg("home", b, {pos = _sill(b), size = 1})])
	return false
func _all_legs() -> Array:
	var r := []; for h: Dictionary in houses.values(): for v: One in h.all: r.append_array(v.legs)
	return r
## How many of an item others are bringing there, and how many they are about to take from there.
func _coming(id_: int, item: String) -> int:
	var n := 0; for h: Dictionary in houses.values(): for v: One in h.all: for l: Dictionary in v.legs: if l.do == "give" and l.b == id_ and l.get("item", v.item) == item: n += l.get("n", v.n)
	return n
func _going(id_: int, item: String) -> int:
	var n := 0; for h: Dictionary in houses.values(): for v: One in h.all: for l: Dictionary in v.legs: if l.do == "take" and l.item == item and (l.b == id_ or id_ == 0 and not marks.has(l.b)): n += l.n
	return n
## Brings up to n of it to `to`: out of a chest that is to be emptied, else out of the stores.
func _fetch(v: One, home: Factory.B, item: String, n: int, to: Factory.B) -> bool:
	if not _may([to.id, item]): return false
	for from: Factory.B in _chests(home, true):
		var have: int = from.inv.get(item, 0) - _going(from.id, item); if have <= 0 or from == to: continue
		var q := mini(mini(n, have), C.carry); return _begin(v, from.id, [_leg("take", from, {item = item, n = q}), _leg("give", to, {item = item, n = q})])
	var some: int = int(s.storage.get(item, 0)) - _going(0, item); var at := _nearest(_stores(home), v.at) if some > 0 else null; if at == null: return false
	var m := mini(mini(n, some), C.carry); return _begin(v, at.id, [_leg("take", at, {item = item, n = m}), _leg("give", to, {item = item, n = m})])
## The chests they empty, or those they fill, that this house reaches.
func _chests(home: Factory.B, empty: bool) -> Array:
	var r := []; for id_: int in marks: var b: Factory.B = s.fac.all.get(id_); if b and (marks[id_][0] == "") == empty and reaches(home, b.center()) and _may(id_): r.append(b)
	return r
func _supply(v: One, home: Factory.B) -> bool:
	var best: Factory.B = null; var least: float = C.full * 0.5
	for k: String in DEFENCES:
		for b: Factory.B in s.fac.of(k): if reaches(home, b.center()) and _may([b.id, b.def.burn]): var n: float = s.fac.nat.supply(b.id) + _coming(b.id, b.def.burn); if n < least: least = n; best = b
	if best == null: return false
	if _fetch(v, home, best.def.burn, C.full - int(least), best): return true
	_not[[best.id, best.def.burn]] = s.time + C.again; return false
const FIRST := {0: 0, 2: 1, 1: 2}   ## a floor before its walls, and those before their roof
func _rubble(v: One, home: Factory.B) -> bool:
	var best := []; var bd := INF; var taken := {}
	for l: Dictionary in _all_legs(): if l.do == "raise": taken[l.key] = true
	for r: Array in s.ruins:
		var key := [r[0], r[1], r[2]]; if not reaches(home, r[5]) or taken.has(key) or not _may(key): continue
		var d: float = v.at.distance_to(r[5]) + 1000.0 * FIRST.get(Data.BUILDINGS[r[0]].get("layer", -1), 4 if r[0] == "beacon" else 3)
		if d < bd and s.fac.can_place(r[0], r[1], r[2]) == "": bd = d; best = key
	return best and _begin(v, best, [{do = "raise", b = 0, key = best, pos = best[1], size = Data.BUILDINGS[best[0]].size}])
## What is planned belongs to the part `plans`: it says what comes next, pays for it and puts it up.
func _build(v: One, home: Factory.B) -> bool:
	var skip := {}; for k: Variant in _not: if k is Array and k.size() == 2 and not _may(k): skip[k] = true
	for l: Dictionary in _all_legs(): if l.do == "lay": skip[l.key] = true
	var key: Array = s.parts.plans.next(home.center(), C.reach, skip); if key.is_empty(): return false
	var at: Vector2 = s.parts.plans.where(key[0], key[1]); return at.is_finite() and _begin(v, key, [{do = "lay", b = 0, key = key, pos = Vector2i((at / Data.TILE).floor()) - Vector2i.ONE, size = 3}])
func _haul(v: One, home: Factory.B) -> bool:
	var best: Factory.B = null; var least := 1.0
	for b: Factory.B in _chests(home, false):
		var m: Array = marks[b.id]; var f: float = float(b.inv.get(m[0], 0) + _coming(b.id, m[0])) / m[1]; if f < least and _may([b.id, m[0]]): least = f; best = b
	if best:
		var m: Array = marks[best.id]; var lack: int = m[1] - best.inv.get(m[0], 0) - _coming(best.id, m[0])
		@warning_ignore("integer_division")
		if lack >= mini(C.carry, m[1]) / 2 or least < 0.5: if _fetch(v, home, m[0], lack, best): return true
	var to := _nearest(_stores(home), v.at); if to == null: return false
	for b: Factory.B in _chests(home, true):
		var inv := b.inv
		for k: String in inv:
			var n := mini(mini(inv[k] - _going(b.id, k), C.carry), int(s._cap) - int(s.storage.get(k, 0))); if n <= 0: continue
			return _begin(v, b.id, [_leg("take", b, {item = k, n = n}), _leg("give", to, {item = k, n = n})])
	return false

# ---------------------------------------------------------------- deeds
## The first leg is done. False: nothing came of it, and what would follow is off.
func _deed(v: One, _home: Factory.B) -> bool:
	var l: Dictionary = v.legs[0]; var b: Factory.B = s.fac.all.get(l.b); if l.b and b == null: return false
	match l.do:
		"drink": var n: int = s.fac.nat.fetch(b.id, Data.IDX.water, ceili(C.sip * (1.0 - v.wet))); v.wet = minf(1.0, v.wet + float(n) / C.sip); v.crack = 0.0 if n else v.crack
		"take":
			var n: int = s.fac.nat.fetch(b.id, Data.IDX[l.item], l.n) if b.kind == "crate" else mini(l.n, int(s.storage.get(l.item, 0)))
			if n <= 0: return false
			if b.kind != "crate": s.storage[l.item] -= n
			v.item = l.item; v.n = n; for q: Dictionary in v.legs: if q.do == "give": q.n = n
		"give":
			var n := 0
			if b.kind == "crate": n = s.fac.nat.give(b.id, Data.IDX[v.item], v.n)
			elif b.def.get("burn", "") == v.item: n = mini(v.n, maxi(0, 20 - int(b.inv.get(v.item, 0)))); s.fac.nat.put_inv(b.id, Data.IDX[v.item], n)
			else: n = s.economy.deposit(v.item, v.n)
			v.n -= n; if v.n <= 0: v.item = ""
			elif n == 0: _not[b.id] = s.time + C.again; _drop(v); return false
		"raise":
			for r: Array in s.ruins:
				if [r[0], r[1], r[2]] != l.key: continue
				if s.repair.raise_ruin(r) == "": return true
				_not[l.key] = s.time + C.again; return false
		"lay": if s.parts.plans.put(l.key[0], l.key[1]) == null: _not[l.key] = s.time + C.again; return false
	return true

func second() -> void:
	for b: Factory.B in s.fac.of("potter"): house(b)
	for id_: int in marks.keys(): if not s.fac.all.has(id_): _mark(id_, [])
	for k: Variant in _not.keys(): if s.time >= _not[k]: _not.erase(k)

# ---------------------------------------------------------------- told and saved
func state() -> Dictionary:
	var r := {}; for id_: int in houses: var b: Factory.B = s.fac.all.get(id_); if b: r[id_] = [houses[id_].bits, houses[id_].all.size(), b.inv.get("water", 0)]
	return r
func hello(_p: Sim.P) -> Dictionary: return {marks = marks.duplicate(true)} if marks else {}
const NEAR := 170.0; const ROW := 10; const MOST := 119
## The moment in milliseconds, then those near somebody, ten bytes each: number, place, where they look, what they do, what is in their hands, how wet they are.
func swift(p: Sim.P) -> PackedByteArray:
	var r := PackedByteArray(); var n := 0; r.resize(4); r.encode_u32(0, int(s.time * 1000.0) & 0xffffffff)
	for h: Dictionary in houses.values():
		for v: One in h.all:
			if v.state == INSIDE or n >= MOST or v.at.distance_to(p.p2()) > NEAR: continue
			r.resize(4 + (n + 1) * ROW); var i := 4 + n * ROW; n += 1; r.encode_u16(i, v.id); r.encode_s16(i + 2, roundi(v.at.x * 28.0)); r.encode_s16(i + 4, roundi(v.at.y * 28.0))
			r[i + 6] = posmod(roundi(v.yaw / TAU * 256.0), 256); r[i + 7] = v.state; r[i + 8] = Data.IDX[v.item] if v.n > 0 else 0; r[i + 9] = roundi(clampf(v.wet if v.crack <= 0.0 else -v.crack, -1.0, 1.0) * 100.0) + 100
	return r if n else PackedByteArray()
func keep() -> Dictionary:
	var l := {}; for id_: int in houses: l[id_] = [houses[id_].bits, houses[id_].all.map(func(v): return [v.at, v.wet, v.crack, v.item, v.n])]
	return {houses = l, marks = marks.duplicate(true)} if l or marks else {}
func take(d: Dictionary) -> void:
	houses = {}; marks = {}; _not.clear(); var hs: Variant = d.get("houses"); var ms: Variant = d.get("marks")
	for id_ in (hs if hs is Dictionary else {}):
		var b: Factory.B = s.fac.all.get(id_) if id_ is int else null; var q: Variant = hs[id_]; if b == null or b.kind != "potter" or not q is Array or q.size() < 2 or not q[0] is int or not q[1] is Array: continue
		var h := house(b); h.bits = q[0] & ALL
		for r: Variant in q[1].slice(0, C.most):
			if not r is Array or r.size() < 5 or not r[0] is Vector2 or not r[0].is_finite() or not SimSaveCheck.number(r[1]) or not SimSaveCheck.number(r[2]): continue
			var v := _wake(b); if r[0].distance_to(b.center()) < C.reach * 2.0: v.at = r[0]
			v.wet = clampf(r[1], 0.0, 1.0); v.crack = clampf(r[2], 0.0, 0.99); if r[3] is String and Data.ITEMS.has(r[3]) and r[4] is int and r[4] > 0 and r[4] <= C.carry: v.item = r[3]; v.n = r[4]
	for id_ in (ms if ms is Dictionary else {}):
		var b: Factory.B = s.fac.all.get(id_) if id_ is int else null; var m: Variant = ms[id_]
		if b and b.type == "crate" and m is Array and m.size() == 2 and m[0] is String and m[1] is int and (m[0] == "" or Data.ITEMS.has(m[0])): marks[id_] = ["", 0] if m[0] == "" else [m[0], clampi(m[1], 1, int(Data.BUILDINGS.crate.cap))]
