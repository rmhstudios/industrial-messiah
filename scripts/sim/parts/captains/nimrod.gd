extends CaptainWay
## What Nimrod does that no other captain does, see `CaptainWay`: he keeps his distance and leaps back, the mark is lost on whoever goes out of his sight,
## rain falls on who hides, and right after a leap whoever reaches him finds the string empty. His arrows are the lines of Data.CAPTAINS with a speed.

const SHOTS := ["mark", "arrow1", "arrow2", "arrow3"]
var since_leap := 99.0; var since_rain := 99.0; var from := Vector2.ZERO; var away := Vector2.ZERO
var rings: Array = []   ## [place, the time of the world at which it falls]

func _nearest(folk: Array) -> Sim.P:
	var o: Sim.P
	for p: Sim.P in folk: if o == null or p.p2().distance_squared_to(f.e.pos) < o.p2().distance_squared_to(f.e.pos): o = p
	return o
func _sees(p: Sim.P) -> bool: var w := KeepWalls.of(s.terrain, f.id); return w == null or w.sees(part._up(f.e.pos), part._up(p.p2()))
## Where to jump: straight away from whoever is near, and where a wall is behind him, round to the side that is open.
func _leap(p: Sim.P) -> void:
	var d := (f.e.pos - p.p2()).normalized(); var best := -1.0; var w := KeepWalls.of(s.terrain, f.id)
	for a: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4]:
		var to: Vector2 = f.e.pos + d.rotated(a) * Data.CAPTAINS.nimrod.leap
		if w: var q := w.slide(s.terrain.at(f.e.pos), Vector3(to.x - f.e.pos.x, 0.0, to.y - f.e.pos.y), Data.CAPTAINS.nimrod.size, 0.5); to = Vector2(q.x, q.z)
		var got: float = to.distance_to(p.p2()) if part._in_court(f.id, to) else -1.0
		if got > best: best = got; away = to
	if best < 0.0: away = f.e.pos
	from = f.e.pos; since_leap = 0.0; f.queue = []; part._turn(f, p.p2(), PI); part._begin(f, "leap", p.peer)
func _rain(p: Sim.P) -> void:
	since_rain = 0.0; f.queue = []; part._turn(f, p.p2(), PI); part._begin(f, "rain", p.peer)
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
	if f.act == "leap": part._go(f, (away - from) * (clampf(f.t / (c.acts.leap.len * 0.75), 0.0, 1.0) - clampf((f.t - dt) / (c.acts.leap.len * 0.75), 0.0, 1.0)))
	elif f.act == "walk":
		var p := _nearest(folk); var far: float = p.p2().distance_to(f.e.pos) if p else 99.0
		if far < c.back and far > c.close: part._go(f, (f.e.pos - p.p2()).normalized() * c.step * dt)
	for r: Array in rings.duplicate():
		if s.time < r[1]: continue
		rings.erase(r)
		if not s.trust: for p: Sim.P in folk: if p.p2().distance_to(r[0]) <= c.rain_r and p.dodge <= 0.0: s.take_hit(p, c.acts.rain.dmg, r[0], false, "")
func after(folk: Array) -> bool:
	var c: Dictionary = Data.CAPTAINS.nimrod
	if f.act == "leap":
		var p := _nearest(folk)
		if p and p.p2().distance_to(f.e.pos) < c.reach: part._begin(f, "stuck"); return true   # they are on him before the next arrow is laid on
		f.rest = 0.4; part._begin(f, "walk"); return true
	if not f.act in SHOTS or f.queue.is_empty(): return false
	var prey: Sim.P = s.players.get(f.prey)
	if prey == null or not prey in folk: return false
	if not _sees(prey): _rain(prey); return true   # out of his sight the mark is gone
	if f.raged and f.act != "mark" and folk.size() > 1: var l := folk.filter(func(q: Sim.P): return q.peer != f.prey); f.prey = l[s.rng.randi() % l.size()].peer   # in the dark the mark goes from one to another
	return false
func hurt(n: float, _peer: int) -> float: return n * Data.CAPTAINS.nimrod.weak if f.act == "long" else n   # whenever he kneels
func over() -> void: rings.clear(); tell(["clear"])
func state() -> Dictionary: return {r = rings.map(func(r): return [r[0].x, r[0].y, r[1] - s.time]), dark = f.raged}
