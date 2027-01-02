extends Feature
## Whoever falls beside friends waits where they fell. You carry them home, kneel, and call them forth, or you raise them on the spot.
## Kneeling is counted here. The rules are in scripts/sim/parts/lazarus.gd.

const L := Data.LAZARUS; const HOLD := 0.8; const ANSWER := 1.5   ## seconds the raised one stays on the knees, seconds the host has to answer
var bodies := {}                 ## peers who wait
var _knelt := 0.0; var _whom := 0; var _asked := 0.0; var _near := false   ## seconds you knelt, for whom, seconds since you called them, is an enemy too near
var _woke := INF                 ## you want to wake: what is left of the time until then
var _lain := 0.0                 ## seconds you have lain there
var _up := 0.0                   ## seconds you still kneel after you rose
var _named := []; var _bent := false

func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void:
	bodies.clear(); for who: int in d.get("bodies", []): bodies[who] = true
	var l: Dictionary = d.get("linen", {}); for who: int in w.figs.linen.keys(): if not l.has(who): w.figs.wrap(who, false)
	for who: int in l: w.figs.wrap(who, true)
func on(m: String, d: Variant) -> bool:
	match m:
		"laid":
			var anew := not bodies.has(d[0]); bodies[d[0]] = true; if d[0] == w.my_id and anew: _woke = INF; _lain = 0.0
			if d[0] == w.my_id: _lay(d)
		"risen": _risen(d[0], d[1])
		_: return false
	return true
## Beside what you drove, on the ground, or up on the deck.
func _lay(d: Array) -> void:
	var p := w.player; p.vel = Vector3.ZERO; if d.size() > 2: w.feature("village").put(d[2], d[1]); return
	if SimSeats.stands(p.on, p.seat): p.on = 0; p.seat = 0; p.pos = d[1]
## how: 1 called forth, 2 raised where they fell, 0 up in their bed.
func _risen(who: int, how: int) -> void:
	bodies.erase(who); if who == _whom: _knelt = 0.0; _asked = 0.0
	if how == 0: return
	var p := w.player; var at: Vector3 = p.pos if who == w.my_id else w.ents.people.get(who, {}).get("at", Vector3.INF); if at.is_finite(): w.fx.burst("soul", at + Vector3.UP * 0.6); Sfx.play("rise", at)
	if how == 1: w.figs.wrap(who, true)
	if who == w.my_id: p.unbind(); p.bound = true; p.manner = Figures.KNEEL; _up = HOLD

# ---------------------------------------------------------------- you have fallen
## Do you lie somewhere, or over a shoulder, and wait?
func mine() -> bool: return w.player.dead and (bodies.has(w.my_id) or _woke < INF)
func offer() -> Dictionary: return {use = "wake", by = id, text = "Wake at the tent" if w.feature("tent").mine() and w.fac.of("tent") else "Wake in your bed"} if w.player.dead and bodies.has(w.my_id) and _woke == INF and _lain > L.offer else {}

# ---------------------------------------------------------------- a friend has
## The body on your shoulder, or 0.
func load_() -> int: var q := w.ents.load_(); return q if bodies.has(q) else 0
func busy() -> bool: return load_() != 0
func press() -> bool: return true   # nobody throws the fallen
func guard(down: bool) -> bool: return down
func hint() -> String: return "{kneel} call forth" if place(w.player.pos) else "Kneel at a bed or home"   # how to set them down stands below the crosshair
func tip() -> String: return "" if beside() == 0 else "{kneel} call forth" if place(w.ents.people[beside()].at) else "{kneel} raise, lose half the pack"
## Can somebody be called forth there?
func place(at: Vector3) -> bool:
	if w.feature("village").bed_by(at, L.bed): return true
	if at.y > w.terrain.height(at.x, at.z) + 8.0: return false   # on the deck: what stands down there is out of reach
	var q := Vector2(at.x, at.z); var home := w.fac.home(); if home and home.center().distance_to(q) <= L.home: return true
	return w.fac.of("bed").any(func(b): return b.center().distance_to(q) <= L.bed)
## The nearest who lies within reach, or 0.
func beside() -> int:
	var p := w.player; var best := 0; var near: float = L.reach; if not (p.hands() or p.swims and not p.bound) or not SimSeats.stands(p.on, p.seat) or p.tools.extra or p.tumbling or w.title or w.playing(): return 0
	for q: int in bodies: var a: Dictionary = w.ents.people.get(q, {}); if q != w.my_id and a.get("dead", false) and SimSeats.stands(a.on, a.seat) and a.has("at") and p.pos.distance_to(a.at) <= near: near = p.pos.distance_to(a.at); best = q
	return best
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	var p := w.player; if _whom:
		var n: String = w.stat(_whom)[Rows.Crew.NAME]; if _near: return {text = "An enemy is too close", bar = 0.0}
		return {text = ("Call %s forth" if _long() < L.here else "Raise %s up") % n, bar = minf(_knelt / _long(), 1.0)}
	var q := beside(); if q == 0: return {}
	var at: Vector3 = w.ents.people[q].at; var way := at - p.pos; if Vector2(way.x, way.z).length() > 0.6 and way.normalized().dot(p.fwd()) < 0.3: return {}
	o += dir * maxf(0.0, (p.pos - o).dot(dir)); var l := Geometry3D.get_closest_points_between_segments(o, o + dir * 4.0, at, at + Vector3.UP * 0.5)
	return {use = "bear", id = q, text = "Carry %s" % w.stat(q)[Rows.Crew.NAME], late = true, aside = l[0].distance_to(l[1]) > 0.8}   # a vehicle or a bed you look at comes first
func use(t: Dictionary) -> bool:
	match t.get("use", ""):
		"wake": _woke = maxf(0.05, L.soon - (L.wait - w.my_stat()[Rows.Crew.DEAD])); Net.send("wake")
		"bear": w.feature("carry").take_up(t.id, "bear", Data.CARRY.help, Sim.HELPED)
	return true
func _long() -> float: return L.kneel if place(w.player.pos if w.ents.load_() == _whom else w.ents.people[_whom].at) else L.here
## The same as the host asks, or the bar would fill for nothing.
func _enemy(at: Vector3) -> bool: return w.ents.view.values().any(func(e): return (e.kind == "enemy" and e.sub != "works" or e.kind == "worm" and not Brood.ours(e.sub) and e.state in ["emerge", "circle", "leave"]) and e.pos.distance_to(Vector2(at.x, at.z)) <= L.clear)
func _kneel(dt: float) -> void:
	var p := w.player; var mine_ := load_(); var q := mine_ if mine_ and place(p.pos) else beside() if mine_ == 0 else 0
	if w.title or q == 0 or p.dead or not SimSeats.stands(p.on, p.seat) or not p.grounded or p.builder.build != "" or not p.held("kneel") or mine_ == 0 and (p.walk.wish() != Vector3.ZERO or p.swims): q = 0
	if q != _whom:
		_whom = q; _knelt = 0.0; _asked = 0.0; _near = false
	if _bent != (mine_ != 0 and q != 0):   # with somebody on your shoulder the knees are not your own
		_bent = not _bent
		if _bent: p.manner = Figures.KNEEL; p.pace = 0.0
		elif p.manner == Figures.KNEEL and mine_: p.manner = Figures.CARRY; p.pace = Data.CARRY.help
		elif p.manner == Figures.KNEEL: p.unbind()
	if q == 0: return
	if _asked > 0.0: _asked += dt; if _asked > ANSWER: _asked = 0.0; _knelt = 0.0
	if _asked > 0.0: return
	_near = _long() == L.here and w.ents.people[q].on == 0 and _enemy(w.ents.people[q].at); _knelt = 0.0 if _near else _knelt + dt; if _knelt >= _long(): _asked = dt; Net.send("call", [q])

func step(dt: float) -> void:
	var p := w.player; _kneel(dt); _lain += dt
	if mine():
		if _woke < INF: _woke = maxf(0.0, _woke - dt); w.my_stat()[Rows.Crew.DEAD] = minf(w.my_stat()[Rows.Crew.DEAD], _woke)   # at once, and until the host's count has come down as well
	else: _woke = INF
	if _up > 0.0: _up -= dt; if (_up <= 0.0 or p.dead or not SimSeats.stands(p.on, p.seat)) and p.manner == Figures.KNEEL: p.unbind()
	for q: int in _named: if not bodies.has(q): w.titles.erase(q)
	_named = bodies.keys(); for q: int in _named: w.titles[q] = ["%s, fallen" % w.stat(q)[Rows.Crew.NAME], 1.2, UI.BAD]
