class_name Scrolls extends Part
## Scrolls in jars: sealed jars hidden one after the other, each found by the riddle on the one before, and after them the lost treasury. The host picks
## each place only when it becomes the next one, saves it and tells it, so nothing hangs on two machines working out the same. Words: `Riddles`, numbers: Data.SCROLLS.
## A riddle row: [kind, verse, way, hundreds, from, by]. A place: [kind, pos, yaw], in cavern coordinates below. `from`, way and hundreds go by the place straight above.

const C := Data.SCROLLS
const FIRST := "A shepherd tells of sealed jars, hidden in this garden. The riddle is in your journal"
const WHY := ["A sealed jar stands here", "The lost treasury is here"]
const EDGE: float = C.edge     ## nothing lies further out than this to any side
const CLEAR: float = C.clear   ## metres from any building
const APART: float = C.apart   ## metres from where one measures from, above ground
const MORE: float = C.more     ## metres beyond the flat ground round a keep that stay free: it may rise later and level the land
var rows: Array = []     ## riddle rows, oldest first
var at: Array = []       ## the place of what waits, [] when nothing does
var opened: Array = []   ## places of what was opened, the treasury last
var open := false        ## the treasury is open
var help := 0.0          ## seconds somebody has been looking for what waits
var ring: Array = []     ## [Vector2 middle] once help is due
var order: Array = []    ## the kind of place meant for each, `Riddles` numbers
var _held: Array = []    ## its rows in `Factory.keep_out`

## The kinds in the order of this garden: a cliff first and a cavern last of the jars, the three between shuffled.
func plan() -> Array:
	var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, s.planet, "order"]); var mid := [Riddles.LAKE, Riddles.GRASS, Riddles.KEEP]
	for i in range(mid.size() - 1, 0, -1): var j := r.randi_range(0, i); var t: int = mid[i]; mid[i] = mid[j]; mid[j] = t
	return [Riddles.CLIFF] + mid + [Riddles.CAVERN, Riddles.TREASURY]
func _dice(what: String) -> RandomNumberGenerator:   # not `s.rng`: what else happens in the world would move the places
	var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, s.planet, rows.size(), what]); return r
static func above(p: Vector2) -> Vector2: return Data.across(p) if Data.below(p.x) else p

func second() -> void:
	if s.players.is_empty(): return
	if rows.is_empty():
		if s.level < C.rank or s.ending(): return
		order = plan(); _next(""); _tell(); s.toast(FIRST); return
	if open: return
	if at.is_empty(): var by: String = rows.pop_back()[5]; _next(by); _tell(); return   # only a strange save comes to this
	if ring.is_empty():
		help += 1.0
		if help >= C.help: var r := _dice("ring"); ring = [above(at[1]) + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * C.ring * C.inside]; _tell()

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "unseal": return false
	if a.is_empty() and near(p): _unseal(p)
	return true
## Does what waits lie within their reach? Height counts, but loosely: a diver swims above the jar on the bed of the water.
func near(p: Sim.P) -> bool:
	if at.is_empty() or p.dead > 0.0 or p.on != 0 or p.vehicle != 0 or p.worm != 0: return false
	var q: Vector2 = at[1]; var up: float = p.pos.y - s.terrain.height(q.x, q.y)
	return p.p2().distance_to(q) <= C.reach + C.slack and up > -C.under and up < C.over
func _unseal(p: Sim.P) -> void:
	var was := at; var q: Vector2 = was[1]; var spot := s.terrain.at(q); opened.append(was); at = []; ring = []; help = 0.0
	if was[0] != Riddles.TREASURY:
		_next(p.name); s.fx("scroll_jar", spot); s.toast("%s found a scroll" % p.name, "good", 0, q); s.happen("scroll", p.name, [opened.size()])
	else:
		open = true; var talents := roundi(C.pay * (s.level + 1) * float(s.crew_def().cost)); s.credits += talents; s.techs[C.writ] = true; _hold()
		s.fx("treasury", spot); s.toast("%s opened the lost treasury: %s talents, %s for the home, and %s for the refiner's fire" % [p.name, Data.fmt(talents), _low(Data.BUILDINGS[C.relic].name), _low(Data.RECIPES[C.writ].name)], "good", 0, q)
		s.ach("treasury"); s.happen("treasury", p.name); s.due = true
	_tell()
static func _low(t: String) -> String: return t.left(1).to_lower() + t.substr(1)

## The next riddle and where it leads. by: who opened the scroll it stands on.
func _next(by: String) -> void:
	if order.size() != C.jars + 1: order = plan()
	var i := opened.size(); var from := above(opened[-1][1]) if opened else Vector2.ZERO; var r := _dice("place")
	at = place(order[mini(i, C.jars)], from, r); var to := above(at[1])
	rows.append([at[0], r.randi_range(0, Riddles.SAID[at[0]].size() - 1), Riddles.way(from, to), Riddles.far(from, to), from, by]); ring = []; help = 0.0; _hold()

# ---------------------------------------------------------------- where
## [kind, pos, yaw] for something of that kind, measured from `from`. Never fails: a kind of which there is no place becomes grass.
func place(kind: int, from: Vector2, r: RandomNumberGenerator) -> Array:
	for k: int in [kind] if kind in [Riddles.TREASURY, Riddles.GRASS] else [kind, Riddles.GRASS]:
		for lax in 3:
			var q := _search(k, from, r, lax); if q: return [k, q[0], q[1]]
	for lax in [1, 2]:
		var q := _search(Riddles.GRASS, from, r, lax); if q: return [kind if kind == Riddles.TREASURY else Riddles.GRASS, q[0], q[1]]
	var ter := s.terrain
	for i in 400:
		var p := from + Vector2.from_angle(r.randf() * TAU) * r.randf_range(APART, C.anywhere)
		if absf(p.x) < EDGE and absf(p.y) < EDGE and not ter.wet(p.x, p.y) and not s.fac.kept(p): return [kind if kind == Riddles.TREASURY else Riddles.GRASS, p, 0.0]
	return [kind if kind == Riddles.TREASURY else Riddles.GRASS, from + Vector2(-C.last if from.x > 0.0 else C.last, 0), 0.0]
## How far the ground goes up and down within `far` to four sides.
func _bumps(p: Vector2, h: float, far: float) -> float:
	var n := 0.0
	for d: Vector2 in [Vector2(far, 0), Vector2(-far, 0), Vector2(0, far), Vector2(0, -far)]: n = maxf(n, absf(s.terrain.height(p.x + d.x, p.y + d.y) - h))
	return n
## May something lie there, but for what the ground is like?
func _free(p: Vector2, from: Vector2, apart: float) -> bool:
	if not Data.below(p.x) and (absf(p.x) >= EDGE or absf(p.y) >= EDGE or Keeps.here(s.terrain, p, Terrain.BLEND + MORE) != ""): return false
	if above(p).distance_to(from) < apart or s.fac.kept(p): return false
	for o: Dictionary in s.terrain.ores: if o.pos.distance_to(p) < o.r + C.ore: return false
	for q: Dictionary in Strongholds.places(s.terrain): if q.at.distance_to(p) < Data.HELD.build: return false
	var m := Vector2i((p / Data.TILE).floor()); var n := int(CLEAR / Data.TILE)
	if s.fac.nat.first_in(m.x, m.y, n): return false
	if not s.fac.shell.is_empty():   # looked up tile by tile: a large works has many thousand pieces
		for y in range(-n, n + 1): for x in range(-n, n + 1): for slot in 4: if x * x + y * y <= n * n and s.fac.shell.has(Vector3i(m.x + x, m.y + y, slot)): return false
	return true
## One of the three best of [score, pos, yaw] that nothing stands in the way of, as [pos, yaw], or [].
func _best(found: Array, from: Vector2, r: RandomNumberGenerator, apart := APART) -> Array:
	found.sort_custom(func(a, b): return a[0] > b[0]); var l := []
	for c: Array in found:
		if _free(c[1], from, apart): l.append([c[1], c[2]])
		if l.size() == C.best: break
	return l[r.randi() % l.size()] if l else []
## lax: 0 as it is meant, 1 and 2 less and less particular.
func _search(kind: int, from: Vector2, r: RandomNumberGenerator, lax: int) -> Array:
	var ter := s.terrain; var l := []; var sea := ter.level
	match kind:
		Riddles.CLIFF:   # high on rock beside a drop or a wall, the more it stands out the better
			for i in 3000:
				var p := Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf_range(C.first.x * C.first.x, C.first.y * C.first.y * (1.0 + lax)))
				if not ter.is_rock(p.x, p.y): continue
				var h := ter.height(p.x, p.y); if h < sea or _bumps(p, h, 1.0) > C.cliff.bumps[lax]: continue
				var drop := 0.0; var round_ := 0.0
				for k in 8:
					var d := Vector2.from_angle(k * TAU / 8.0); drop = maxf(drop, absf(ter.height(p.x + d.x * 10.0, p.y + d.y * 10.0) - h)); round_ += ter.height(p.x + d.x * 25.0, p.y + d.y * 25.0)
				if drop < C.cliff.drop[lax]: continue
				l.append([h - round_ / 8.0 + minf(drop, 10.0) * 0.3, p, r.randf() * TAU]); if l.size() >= 30: break
			return _best(l, from, r)
		Riddles.LAKE:   # on the bed, the nearer the better
			for i in 2500:
				var p := from + Vector2.from_angle(r.randf() * TAU) * r.randf_range(APART, C.lake.far + i * C.lake.grow)
				if absf(p.x) >= EDGE or absf(p.y) >= EDGE: continue
				var h := ter.height(p.x, p.y)
				if sea - h < C.lake.shallow[lax] or sea - h > C.lake.deep[lax] or _bumps(p, h, 2.0) > C.lake.bumps[lax]: continue
				l.append([-p.distance_to(from), p, r.randf() * TAU]); if l.size() >= 12: break
			return _best(l, from, r)
		Riddles.GRASS:   # in one of the deeps, one of the nearest three
			var deeps := Array(ter.deeps); deeps.sort_custom(func(a, b): return a.distance_squared_to(from) < b.distance_squared_to(from))
			if lax == 0: deeps = deeps.slice(0, C.grass.nearest)
			if deeps.is_empty() or lax == 2: deeps = [from]
			var mine: Vector2 = deeps[r.randi() % deeps.size()]
			for i in 400:
				var p: Vector2 = (mine if i < 200 else deeps[i % deeps.size()]) + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * (Data.DEEP_R * C.grass.within if lax < 2 else C.grass.wide)
				var h := ter.height(p.x, p.y)
				if ter.wet(p.x, p.y) or lax < 2 and (ter.is_rock(p.x, p.y) or _bumps(p, h, 1.5) > C.grass.bumps[lax]): continue
				l.append([r.randf() - int(i >= 200), p, r.randf() * TAU]); if l.size() >= 8: break
			return _best(l, from, r)
		Riddles.KEEP:   # outside the walls of a keep, on the far side from the landing
			var keeper: KeepRules = s.parts.get("keep"); if keeper == null or not keeper.may_raid(): return []
			keeper.fill(); var ids := keeper.list.filter(func(k): return not k.never).map(func(k): return k.id)
			ids.sort_custom(func(a, b): return Keeps.middle(ter, a).distance_squared_to(from) < Keeps.middle(ter, b).distance_squared_to(from))
			if lax == 0: ids = ids.slice(0, C.keep.nearest)
			var half := Keeps.N * Keeps.TILE * 0.5 + Terrain.BLEND
			for keep_id: String in ids:
				var m := Keeps.middle(ter, keep_id); var n := 0
				for i in 500:
					var q := Vector2(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0)) * (half + C.keep.out); if maxf(absf(q.x), absf(q.y)) < half + C.keep.off or q.dot(m) <= 0.0: continue
					var p := m + q; var h := ter.height(p.x, p.y)
					if ter.wet(p.x, p.y) or h < sea or _bumps(p, h, 1.5) > C.keep.bumps[lax]: continue
					l.append([r.randf(), p, r.randf() * TAU]); n += 1; if n >= 8: break
			return _best(l, from, r)
		Riddles.CAVERN:   # on the floor of a hall, away from the seams and, if it can be, from where a shaft comes down
			var halls := Array(ter.nat.halls()); var shut := halls.filter(func(q: Vector3): return not s.fac.of("shaft").any(func(b: Factory.B): return Data.across(b.center()).distance_to(Vector2(q.x, q.z)) < q.y))
			if not shut.is_empty() and lax < 2: halls = shut
			if halls.is_empty(): return []
			for i in 1500:
				var q: Vector3 = halls[r.randi() % halls.size()]; var p := Vector2(q.x, q.z) + Vector2.from_angle(r.randf() * TAU) * r.randf() * q.y * C.cavern.within; var t := Vector2i((p / Data.TILE).floor())
				if not ter.nat.hollow(t) or lax < 2 and not Factory.DIRS.all(func(d): return ter.nat.hollow(t + d)): continue
				if _bumps(p, ter.height(p.x, p.y), 1.0) > C.cavern.bumps[lax]: continue
				l.append([r.randf(), p, r.randf() * TAU]); if l.size() >= 10: break
			return _best(l, from, r, APART if lax == 0 else 0.0)
		Riddles.TREASURY:   # level ground before a steep wall of rock. d: where its door looks, away from the wall
			var need: float = C.treasury.rise[lax]; var even: float = C.treasury.even[lax]
			for i in 6000:
				var p := from + Vector2.from_angle(r.randf() * TAU) * r.randf_range(C.treasury.far.x, C.treasury.far.y); var d := Vector2.from_angle(r.randf() * TAU); var back := p - d * C.treasury.wall
				if absf(p.x) >= EDGE or absf(p.y) >= EDGE or not ter.is_rock(back.x, back.y): continue
				var h := ter.height(p.x, p.y); var rise := ter.height(back.x, back.y) - h; if rise < need or h < sea: continue
				var side := d.orthogonal() * 3.5; var off := 0.0
				for q: Vector2 in [p + d * 2.5, p + d * 5.0, p + side, p - side, p + side + d * 2.5, p - side + d * 2.5]: off = maxf(off, absf(ter.height(q.x, q.y) - h))
				if off > even: continue
				l.append([minf(rise, 9.0) - off * 3.0, p, atan2(-d.x, -d.y)]); if l.size() >= 10: break
			return _best(l, from, r)
	return []

# ---------------------------------------------------------------- the ground, told and kept
## Its rows in `Factory.keep_out`, round: round what waits and round the treasury that was opened.
func held() -> Array: return _held
func _hold() -> void:
	for q: Array in _held: s.fac.keep_out.erase(q)
	_held = []
	for q: Array in ([at] if at else []) + opened.filter(func(o): return o[0] == Riddles.TREASURY):
		var t: int = int(q[0] == Riddles.TREASURY); _held.append([q[1], C.hall if t else C.room, WHY[t], true])
	s.fac.keep_out.append_array(_held)
func _tell() -> void: s.emit.call("scrolls", told(), 0)
func told() -> Dictionary:
	if rows.is_empty(): return {}
	var d := {rows = rows.duplicate(true), opened = opened.duplicate(true)}
	if at: d.at = at.duplicate()
	if ring: d.ring = ring.duplicate()
	if open: d.open = true
	return d
func hello(_p: Sim.P) -> Dictionary: return told()
func keep() -> Dictionary: return {} if rows.is_empty() else {rows = rows.duplicate(true), at = at.duplicate(), opened = opened.duplicate(true), help = help, ring = ring.duplicate(), open = open, order = order.duplicate()}
static func _number(x: Variant) -> bool: return (x is float or x is int) and is_finite(x)
static func _is_place(q: Variant) -> bool: return q is Array and q.size() == 3 and q[0] is int and q[0] >= 0 and q[0] < Riddles.SAID.size() and q[1] is Vector2 and q[1].is_finite() and _number(q[2])
static func _is_row(q: Variant) -> bool:
	return q is Array and q.size() == 6 and q[0] is int and q[0] >= 0 and q[0] < Riddles.SAID.size() and q[1] is int and q[1] >= 0 and q[2] is int and q[2] >= 0 and q[2] < 8 and q[3] is int and q[3] >= 1 and q[3] <= 99 and q[4] is Vector2 and q[4].is_finite() and q[5] is String and q[5].length() <= 64
func take(d: Dictionary) -> void:
	rows = []; at = []; opened = []; open = false; help = 0.0; ring = []; order = []
	var list := func(x: Variant) -> Array: return x if x is Array else []
	for q in list.call(d.get("rows")): if _is_row(q) and rows.size() <= C.jars: rows.append(q.duplicate())
	for q in list.call(d.get("opened")): if _is_place(q) and opened.size() <= C.jars: opened.append(q.duplicate())
	open = d.get("open") is bool and d.open and not opened.is_empty()
	if not open:   # one riddle more than what was opened
		opened = opened.slice(0, mini(mini(opened.size(), C.jars), maxi(0, rows.size() - 1))); rows = rows.slice(0, opened.size() + 1)
		var q: Variant = d.get("at"); if not rows.is_empty() and _is_place(q) and q[0] == rows[-1][0]: at = q.duplicate()
	var o: Variant = d.get("order"); if o is Array and o.size() == C.jars + 1 and o.all(func(k): return k is int and k >= 0 and k < Riddles.SAID.size()): order = o.duplicate()
	if _number(d.get("help")): help = clampf(d.help, 0.0, C.help)
	var g: Variant = d.get("ring"); if at and g is Array and g.size() == 1 and g[0] is Vector2 and g[0].is_finite(): ring = g.duplicate()
	_hold()
