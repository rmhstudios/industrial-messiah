extends CaptainWay
## What Nimrod does that no other captain does, see `CaptainWay`: he keeps his distance and leaps back, the mark is lost on whoever goes out of his sight,
## rain falls on who hides, and right after a leap whoever reaches him finds the string empty. His arrows are the lines of Data.CAPTAINS with a speed.

const SHOTS := ["mark", "arrow1", "arrow2", "arrow3"]
var since_leap := 99.0; var since_rain := 99.0; var from := Vector2.ZERO; var away := Vector2.ZERO
var rings: Array = []   ## [place, the time of the world at which it falls]
var shields := {}        ## ordinal in Keeps.things of the shields on wheels that have been moved or broken: [middle in map metres, quarter turns, whole]
var since_hunt := 0.0
var hunts: Array = []    ## [aim in the world, from in the world, the time at which the arrow lands]

const SHIELD := "nimrod_mantlet"
const HALF := Vector2(1.15, 0.55)   ## as `Keeps.SIZE.nimrod_mantlet`
const HATCHES := [10, 11, 12, 13]   ## the shutters in the walls of the court, by their place in Keeps.things, where the hunters shoot from
## [middle in map metres, quarter turns, whole] of shield `k` as it stands now.
static func shield(moved: Dictionary, k: int) -> Array:
	if moved.has(k): return moved[k]
	var t: Array = Keeps.things("nimrod", SHIELD)[k]; return [t[1], int(t[2]), true]
static func half(q: int) -> Vector2: return HALF if q % 2 == 0 else Vector2(HALF.y, HALF.x)
## The nearest whole shield that the way from a to b (in the world) goes through, or -1.
static func between(ter: Terrain, a: Vector2, b: Vector2, moved: Dictionary) -> int:
	var p := Keeps.to_map(ter, "nimrod", a); var q := Keeps.to_map(ter, "nimrod", b); var best := -1; var near := INF
	for k in Keeps.things("nimrod", SHIELD).size():
		var h := shield(moved, k); if not h[2]: continue
		var along := Vector2(HALF.x, 0.0) if h[1] % 2 == 0 else Vector2(0.0, HALF.x)
		var x: Variant = Geometry2D.segment_intersects_segment(p, q, h[0] - along, h[0] + along)
		if x != null and p.distance_to(x) < near: near = p.distance_to(x); best = k
	return best
## A shield stands where it is told, in the walls of this side.
static func set_shield(ter: Terrain, k: int, at: Vector2, q: int, whole: bool) -> void:
	var w := KeepWalls.of(ter, "nimrod"); if w == null: return
	var prop: int = Keeps.things("nimrod", SHIELD)[k][0]; w.move(prop, at, q); w.block(prop, whole)
func _keep_shield(k: int, at: Vector2, q: int, whole: bool) -> void:
	shields[k] = [at, q, whole]; set_shield(s.terrain, k, at, q, whole); tell(["shield", k, at.x, at.y, q, whole])
## All of them back where the keep has them.
func _reset() -> void:
	for k in Keeps.things("nimrod", SHIELD).size(): var h := shield({}, k); set_shield(s.terrain, k, h[0], h[1], true)
	shields.clear(); tell(["whole"])
func risen() -> void: _reset()
## He never goes where a shield comes between him and whoever is nearest.
func may(to: Vector2) -> bool:
	var p := _nearest(part.court_folk(f)); return p == null or between(s.terrain, to, p.p2(), shields) < 0
## "push" [which, x, z]: somebody walks against it, that way of the map. It rolls with its broad side first.
func request(p: Sim.P, a: Array) -> void:
	if a.size() != 4 or a[0] != "push" or not a[1] is int or not a[2] is int or not a[3] is int: return
	var k: int = a[1]; var d := Vector2i(a[2], a[3])
	if k < 0 or k >= Keeps.things("nimrod", SHIELD).size() or absi(d.x) + absi(d.y) != 1: return
	var h := shield(shields, k); if not h[2]: return
	var me := Keeps.to_map(s.terrain, "nimrod", p.p2()); if not Rect2(h[0] - half(h[1]), half(h[1]) * 2.0).grow(1.0).has_point(me): return
	var q := 0 if d.y != 0 else 1; var to: Vector2 = h[0] + Vector2(d) * Data.CAPTAINS.nimrod.shove; var r := Rect2(to - half(q), half(q) * 2.0)
	for x in [0.0, 0.5, 1.0]: for y in [0.0, 0.5, 1.0]: if KeepRules.plan("nimrod").of.get(Keeps.tile(r.position + r.size * Vector2(x, y)), KeepRules.OUT) != KeepRules.COURT: return
	for i in Keeps.things("nimrod", SHIELD).size(): var o := shield(shields, i); if i != k and o[2] and r.intersects(Rect2(o[0] - half(o[1]), half(o[1]) * 2.0)): return
	if r.grow(Data.CAPTAINS.nimrod.size).has_point(Keeps.to_map(s.terrain, "nimrod", f.e.pos)): return
	_keep_shield(k, to, q, true)
## Against a wall there is nowhere to go with the push.
func harm(p: Sim.P) -> float:
	if f.act != "push": return 1.0
	var w := KeepWalls.of(s.terrain, "nimrod"); var d := (p.p2() - f.e.pos).normalized()
	return Data.CAPTAINS.nimrod.pinned if w and w.reach(part.is_up(p.p2()), Vector3(d.x, 0.0, d.y), 1.8) < 1.7 else 1.0
## The long arrow that has just flown breaks the shield it met.
func _break() -> void:
	var w := KeepWalls.of(s.terrain, "nimrod"); var d := Vector2(-sin(f.e.yaw), -cos(f.e.yaw)); var k := between(s.terrain, f.e.pos, f.e.pos + d * 32.0, shields)
	if k < 0: return
	var h := shield(shields, k); var far: float = (Keeps.frame(s.terrain, "nimrod") * (h[0] as Vector2)).distance_to(f.e.pos)
	if w == null or w.reach(part.is_up(f.e.pos), Vector3(d.x, 0.0, d.y), 32.0) >= far - 1.6: _keep_shield(k, h[0], h[1], false)
## The hunters behind the hatches shoot at whoever wears the mark.
func _hunt(folk: Array, dt: float) -> void:
	var c: Dictionary = Data.CAPTAINS.nimrod
	for h: Array in hunts.duplicate():
		if s.time < h[2]: continue
		hunts.erase(h)
		if s.trust: continue
		var w := KeepWalls.of(s.terrain, "nimrod")
		for p: Sim.P in folk:
			if p.p2().distance_to(h[0]) <= 0.9 and p.dodge <= 0.0 and (w == null or w.sees(h[1], part.is_up(p.p2()))): s.harm.take_hit(p, c.acts.hunt.dmg, Vector2(h[1].x, h[1].z), true, "block" if p.block else "")
	var prey: Sim.P = s.players.get(f.prey)
	if not f.act in SHOTS or prey == null or not prey in folk: return
	since_hunt += dt; if since_hunt < c.hunt_wait: return
	since_hunt = 0.0; var n: int = HATCHES[s.rng.randi() % HATCHES.size()]; var from_ := hatch(s.terrain, n)
	hunts.append([prey.p2(), from_, s.time + c.hunt_fly]); tell(["hunt", n, prey.p2().x, prey.p2().y])
## Where an arrow leaves hatch `n`, a little before the wall.
static func hatch(ter: Terrain, n: int) -> Vector3:
	var t: Array = Keeps.things("nimrod", "nimrod_shutter")[n]; var out := Vector2(0, 1).rotated(-int(t[2]) * PI * 0.5) * 1.1
	var m: Vector2 = t[1]; var tl := Keeps.tile(m + out)
	if KeepRules.plan("nimrod").of.get(tl, KeepRules.OUT) != KeepRules.COURT: out = -out
	var at := Keeps.frame(ter, "nimrod") * (m + out); return Vector3(at.x, Keeps.floor_y(ter, "nimrod") + float(t[3]) + 0.3, at.y)

func _nearest(folk: Array) -> Sim.P:
	var o: Sim.P = null
	for p: Sim.P in folk: if o == null or p.p2().distance_squared_to(f.e.pos) < o.p2().distance_squared_to(f.e.pos): o = p
	return o
func _sees(p: Sim.P) -> bool: var w := KeepWalls.of(s.terrain, f.id); return w == null or w.sees(part.is_up(f.e.pos), part.is_up(p.p2()))
## Where to jump: straight away from whoever is near, and where a wall is behind him, round to the side that is open.
func _leap(p: Sim.P) -> void:
	var d := (f.e.pos - p.p2()).normalized(); var best := -1.0; var w := KeepWalls.of(s.terrain, f.id)
	for a: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4]:
		var to: Vector2 = f.e.pos + d.rotated(a) * Data.CAPTAINS.nimrod.leap
		if w: var q := w.slide(s.terrain.at(f.e.pos), Vector3(to.x - f.e.pos.x, 0.0, to.y - f.e.pos.y), Data.CAPTAINS.nimrod.size, 0.5); to = Vector2(q.x, q.z)
		var got: float = to.distance_to(p.p2()) if part.in_court(f.id, to) and between(s.terrain, to, p.p2(), shields) < 0 else -1.0
		if got > best: best = got; away = to
	if best < 0.0: away = f.e.pos
	from = f.e.pos; since_leap = 0.0; f.queue = []; part.turn(f, p.p2(), PI); part.begin(f, "leap", p.peer)
func _rain(p: Sim.P) -> void:
	since_rain = 0.0; f.queue = []; part.turn(f, p.p2(), PI); part.begin(f, "rain", p.peer)
	var c: Dictionary = Data.CAPTAINS.nimrod; var wait: float = c.acts.rain.hit[0] + c.rain_after
	rings.append([p.p2(), s.time + wait]); tell(["rain", snappedf(p.p2().x, 0.01), snappedf(p.p2().y, 0.01), wait])
func choose(folk: Array, _dt: float) -> bool:
	var c: Dictionary = Data.CAPTAINS.nimrod; var p := _nearest(folk); if p == null: return false
	if p.p2().distance_to(f.e.pos) < c.close and since_leap >= c.leap_wait: _leap(p); return true
	var prey: Sim.P = s.players.get(f.prey)
	if prey and prey in folk and since_rain >= c.rain_wait and not _sees(prey): _rain(prey); return true
	return false
func tick(folk: Array, dt: float) -> void:
	var c: Dictionary = Data.CAPTAINS.nimrod; since_leap += dt; since_rain += dt
	_hunt(folk, dt)
	var loose: float = c.acts.long.hit[0] + 0.7   # it has flown home by then, on every machine
	if f.act == "long" and f.t >= loose and f.t - dt < loose: _break()
	if f.act == "leap": part.walk(f, (away - from) * (clampf(f.t / (c.acts.leap.len * 0.75), 0.0, 1.0) - clampf((f.t - dt) / (c.acts.leap.len * 0.75), 0.0, 1.0)))
	elif f.act == "walk":
		var p := _nearest(folk); var far: float = p.p2().distance_to(f.e.pos) if p else 99.0
		if far < c.back and far > c.close: part.walk(f, (f.e.pos - p.p2()).normalized() * c.step * dt)
	for r: Array in rings.duplicate():
		if s.time < r[1]: continue
		rings.erase(r)
		if not s.trust: for p: Sim.P in folk: if p.p2().distance_to(r[0]) <= c.rain_r and p.dodge <= 0.0: s.harm.take_hit(p, c.acts.rain.dmg, r[0], false, "")
func after(folk: Array) -> bool:
	var c: Dictionary = Data.CAPTAINS.nimrod
	if f.act == "leap":
		var p := _nearest(folk)
		if p and p.p2().distance_to(f.e.pos) < c.reach: part.begin(f, "stuck"); return true   # they are on him before the next arrow is laid on
		f.rest = 0.4; part.begin(f, "walk"); return true
	if not f.act in SHOTS or f.queue.is_empty(): return false
	var prey: Sim.P = s.players.get(f.prey)
	if prey == null or not prey in folk: return false
	if not _sees(prey): _rain(prey); return true   # out of his sight the mark is gone
	if f.raged and f.act != "mark" and folk.size() > 1: var l := folk.filter(func(q: Sim.P): return q.peer != f.prey); f.prey = l[s.rng.randi() % l.size()].peer   # in the dark the mark goes from one to another
	return false
func hurt(n: float, _peer: int) -> float: return n * Data.CAPTAINS.nimrod.weak if f.act == "long" else n   # whenever he kneels
func over() -> void:
	rings.clear(); hunts.clear(); tell(["clear"])
	if f.e.hp > 0.0: _reset()
func state() -> Dictionary: return {r = rings.map(func(r): return [r[0].x, r[0].y, r[1] - s.time]), dark = f.raged, s = shields}
