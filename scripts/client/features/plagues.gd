extends Feature
## Frogs, locusts, darkness and blood as the host knows them, and what your own hands do about them: that shows at once, and the host's
## word replaces it as soon as it has handled the request. The rules are in scripts/sim/parts/plagues.gd, the numbers are `Data.PLAGUE`.

const D := Data.PLAGUE
const HAND := 1.0; const BEAT := 0.4          ## metres you may stray while you cut. Seconds between the two blows
const FAR := 200.0; const FIELD := 64.0       ## metres in which a tree is looked for, and the side of a field of trees, as in Garden.LAYERS
const TREES := ["olive", "cypress", "pomegranate", "deadtree"]   ## as in Garden.KIND, without the shapes for far away: they are the same trees once more
const LATE := 20.0                            ## seconds an omen waits for other news, a third of its time
var seen := {}            ## what the part says, see its `state`
var frogs := {}           ## number -> {at, by, head, pos}: every frog as you see it. `at`: the stream it sits on, `by`: who has it in hand or on their head
var mine: Array = []      ## those in your hands
var cloud := {}           ## the locusts: {from, to, t}, see `swarm`
var _said := {}           ## number -> the same by the host's word
var _wish := {}           ## number -> [number of your request, what you did with it: as in `frogs`, or {} for gone]
var _wood := []           ## [number of your request, wood that came or went, the spring it healed or -1]
var _stand := {}          ## streams that stand for a frog, by the host's word: goods go by what the host does
var _omen := []; var _by := 0.0; var _tell := ""   ## title and line, and when they are shown at the latest. What to do, for who came in the middle
var _now := 0.0; var _left := 0.0
var _cutting := {}; var _cut := {}            ## {at, t, from, tool}. Trees that have no more to give, by their tile -> number of your request, 0 by the host's word
var _lit := {}; var _unlit := {}             ## lampstands: number of the request with which you lit one, and those that are out by the host's word
var _way := []; var _rim := false; var _from := Vector2.INF; var _ring := 0.0   ## with frogs in your hands: [the nearest water or the edge, its name], where that was asked, and how far the search is, below zero: done
var _woods := {}; var _near := []; var _ver := -1   ## field -> its trees, for the mark. Those near enough to be cut, and by which state of the garden

var view: PlagueView      ## what all of it looks and sounds like

func _ready() -> void: w.builds.changed.connect(_built); view = PlagueView.new(w, self); add_child(view)
func warm(stand: Node3D) -> void: view.warm(stand)
func here(kind: String) -> bool: return seen.get("kind", "") == kind and seen.get("on", false)
## Seconds until it ends by itself.
func left() -> float: return _left
## The middle of the locusts now. INF: there are none.
func swarm() -> Vector2: return (cloud.from as Vector2).move_toward(cloud.to, cloud.t * D.locusts.speed) if cloud else Vector2.INF
func wood() -> int: return clampi(_wood.reduce(func(n, q): return n + q[1], seen.get("wood", {}).get(w.my_id, 0)), 0, D.blood.carry)
func healed(i: int) -> bool: return seen.springs[i][2] or _wood.any(func(q): return q[2] == i)
func hands() -> bool: return not mine.is_empty()
func busy() -> bool: return hands()
var turns := 0            ## how often `frogs` has changed
func press() -> bool: _let_go(); return true
func guard(down: bool) -> bool:
	if down: _let_go()
	return down
func hint() -> String:
	if w.player.decked(): return "Let them go on the ground"
	return "{hit} let them go" if _away(w.player.p2()) or _way.is_empty() else "%s     {hit} let them go" % ("Over the edge" if _rim else "To the water")
func goal() -> Array: return _way if mine and not _away(w.player.p2()) else []
## Does that lampstand burn, as far as nobody took its power?
func burns(bid: int) -> bool: return _lit.has(bid) or not _unlit.has(bid)

# ---------------------------------------------------------------- the host's word
func hello(d: Dictionary) -> void:
	_wish.clear(); _wood.clear(); _cut.clear(); _woods.clear(); _omen = d.get("omen", []) + ([d.kind] if d.get("omen", []) else []); _by = _now + LATE; _tell = d.get("say", ""); _cutting = {}; _frogs(d.get("frogs", [])); cloud = {}; if d.has("cloud"): _fly(d.cloud[0], d.cloud[1])
	state(d)
func state(d: Dictionary) -> void:
	seen = d; _left = d.get("left", 0.0); w.fac.horn_anywhere = here("locusts"); if not here("locusts"): cloud = {}
	if not here("blood"): _cut.clear(); _woods.clear()
	_unlit.clear(); for i: int in d.get("out", []): _unlit[i] = true
	var done: int = w.my_stat()[Rows.Crew.SEQ]; for i: int in _lit.keys(): if _lit[i] <= done or not here("darkness"): _lit.erase(i)
	for t: Vector2i in _cut.keys(): if _cut[t] <= done: _cut.erase(t)   # one that was refused has its wood still
	for t: Vector2i in d.get("cut", []): _cut[t] = 0
	_wood = _wood.filter(func(q): return q[0] > done and here("blood"))
	var n := _wish.size(); for i: int in _wish.keys(): if _wish[i][0] <= done: _wish.erase(i)
	if _wish.size() != n: _lay()
func on(m: String, d: Variant) -> bool:
	match m:
		"plague":
			if d[1] == 0: _omen = d[3] + [d[0]]; _by = _now + LATE
			elif d[1] == 1: _omen = []; state({kind = d[0], on = true, left = d[2], n = 0, springs = [], out = d[3]})
			else: _omen = []; state({})
		"frogs": _frogs(d)
		"locusts": _fly(d[0], d[1])
		_: return false
	return true
func _fly(from: Vector2, to: Vector2) -> void: cloud = {from = from, to = to, t = 0.0}
func _frogs(l: Array) -> void:
	_said.clear(); var on_ := {}
	for f: Array in l:
		var b: Factory.B = w.fac.all.get(f[1]); if f[1]: on_[f[1]] = true
		_said[f[0]] = {at = f[1], by = f[2], head = f[3], pos = _on(b) if b else w.terrain.at(Vector2(f[4], f[5]))}
	for bid: int in _stand: if not on_.has(bid): w.builds.hinder(bid, "frogs", 1.0)
	for bid: int in on_: if not _stand.has(bid): w.builds.hinder(bid, "frogs", 0.0)
	_stand = on_; _lay()
## A stream came back or was replaced, and the host has a frog on it.
func _built(b: Factory.B, there: bool) -> void: if there and _stand.has(b.id): w.builds.hinder(b.id, "frogs", 0.0)
## On top of the water.
func _on(b: Factory.B) -> Vector3: return w.terrain.at(b.center()) + Vector3.UP * 0.35
## The host's word, and over it what you have done since.
func _lay() -> void:
	frogs = _said.duplicate()
	for i: int in _wish:
		if not _wish[i][1]: frogs.erase(i)
		elif _said.has(i): frogs[i] = _wish[i][1]
	mine = frogs.keys().filter(func(i): return frogs[i].by == w.my_id and not frogs[i].head); turns += 1; if w.player: w.player.tools.armful = Figures.ARMFUL if mine else 0
## Number of a request, for whoever compares it with those the host has handled. On your own machine it is handled already.
func _ask(act: String, args := []) -> int: var q := Net.send(act, args); return q if Net.sim == null else 0
func _do(act: String, args: Array, l: Array, how: Dictionary) -> void:
	var q := _ask(act, args); for i: int in l: _wish[i] = [q, how]
	_lay()

# ---------------------------------------------------------------- what you see and press
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	var p := w.player; if not p.able() or p.on and not p.decked() or p.tools.extra or p.tumbling or _cutting or seen.is_empty() or w.ents.load_(): return {}
	o += dir * maxf(0.0, (p.pos - o).dot(dir))   # from where you stand on, not from the camera behind you
	if here("darkness"): var i := _wick(o, dir); if i: return {use = "light", id = i, text = "Light the lampstand"}
	if p.on: return {}   # up there nothing else of it can be reached
	if here("frogs"):
		var i := _looked_at(o, dir); if i: return {use = "frog", id = i, text = "Take the frog"}
	if mine:
		var q := _friend(o, dir); if q: return {use = "head", id = q, text = "Set a frog on %s's head" % String(w.stat(q)[Rows.Crew.NAME]).replace("{", "").replace("}", "")}
		if _away(p.p2()): return {use = "free", text = "Let them go", late = true, aside = true}   # these two hang on where you stand, not on where you look
	if not here("blood"): return {}
	var room: bool = wood() + D.blood.wood <= D.blood.carry
	if room: var t := _tree(o, dir); if t.is_finite(): return {use = "cut", at = t, text = "Cut bitter wood"}
	if wood() >= D.blood.wood: for i: int in seen.springs.size(): if not healed(i) and _spring(i).distance_to(p.p2()) <= D.blood.reach: return {use = "cast", id = i, text = "Cast the wood in", late = true, aside = true}
	if room and _mast(dir): return {use = "buy", text = "Buy %d bitter wood   ◎ %s" % [D.blood.wood, Data.fmt(_price())]}
	return {}
static func _off(o: Vector3, dir: Vector3, reach: float, at: Vector3) -> float: return Geometry3D.get_closest_point_to_segment(at, o, o + dir * reach).distance_to(at)
func _looked_at(o: Vector3, dir: Vector3) -> int:
	if mine.size() >= D.frogs.hands: return 0
	var best := 0; var near := 0.6
	for i: int in frogs:
		var f: Dictionary = frogs[i]; if f.by or not f.at or f.pos.distance_to(w.player.pos) > D.frogs.reach: continue
		var d := _off(o, dir, D.frogs.reach + 2.0, f.pos + Vector3.UP * 0.15); if d < near: near = d; best = i
	return best
func _friend(o: Vector3, dir: Vector3) -> int:
	for who: int in w.ents.people:
		var a: Dictionary = w.ents.people[who]; if who == w.my_id or a.on or a.dead or a.vehicle or a.worm or not a.has("at") or w.ents.over.has(who) or a.at.distance_to(w.player.pos) > D.frogs.give: continue
		if not w.may_prank(who) or w.feature("carry").weary(who) or frogs.values().any(func(f): return f.head and f.by == who): continue
		var l := Geometry3D.get_closest_points_between_segments(o, o + dir * 5.0, a.at, a.at + Vector3.UP * 1.9); if l[0].distance_to(l[1]) < 0.45: return who
	return 0
## The foot of a lampstand, INF if there is none. Below zero: one on the Behemoth.
func stand_at(i: int) -> Vector3:
	if i < 0: return w.feature("village").lamps().get(i, Transform3D(Basis.IDENTITY, Vector3.INF)).origin
	var b: Factory.B = w.fac.all.get(i); return w.terrain.at(b.center()) if b else Vector3.INF
## Those up there need no power.
func _wick(o: Vector3, dir: Vector3) -> int:
	var best := 0; var near := 0.7; var up := w.player.decked()
	for i: int in _unlit:
		if _lit.has(i) or (i < 0) != up or not up and w.fac.all.has(i) and w.fed(w.fac.all[i]) <= 0.3: continue
		var at := stand_at(i); if not at.is_finite() or Vector2(at.x, at.z).distance_to(w.player.p2()) > D.darkness.reach: continue
		var l := Geometry3D.get_closest_points_between_segments(o, o + dir * (D.darkness.reach + 2.0), at, at + Vector3.UP * PlagueView.FLAME * 1.2); var d := l[0].distance_to(l[1]); if d < near: near = d; best = i
	return best
## Is this a place they do not come back from?
func _away(at: Vector2) -> bool: return at.length() > Data.PLATEAU_R or Plagues.shore(w.terrain, at)
func _spring(i: int) -> Vector2: return Vector2(seen.springs[i][0], seen.springs[i][1])
func _price() -> float: return D.blood.price * float(Data.CREWS[w.crew].cost)
func _mast(dir: Vector3) -> bool:
	for i in 14:
		var b: Factory.B = w.fac.at(Factory.tile(w.player.pos + dir * i * 0.6)); if b: return b.type == "mast" and b.center().distance_to(w.player.p2()) <= D.blood.mast
	return false
static func _tile(at: Vector2) -> Vector2i: return Vector2i((at / Data.TILE).floor())
func _tree(o: Vector3, dir: Vector3) -> Vector2:
	if _ver != w.garden.changes: _ver = w.garden.changes; _near = []; for f in w.garden.trees.values(): for q in f.xf: if q[0] in TREES: _near.append(q[1].origin)
	for at: Vector3 in _near:
		if at.distance_to(w.player.pos) > 3.0 or _cut.has(_tile(Vector2(at.x, at.z))): continue
		var l := Geometry3D.get_closest_points_between_segments(o, o + dir * 5.0, at, at + Vector3.UP * 3.0); if l[0].distance_to(l[1]) < 0.7: return Vector2(at.x, at.z)
	return Vector2.INF
func use(t: Dictionary) -> bool:
	var p := w.player
	match t.get("use", ""):
		"frog": p.deeds.drop_work(); p.tools.gesture(Figures.PLACE); Sfx.play("cloth", p.pos); _do("frog_take", [t.id], [t.id], {at = 0, by = w.my_id, head = false, pos = p.pos})
		"free": _let_go()
		"head":
			var i: int = mine[0]; p.tools.gesture(Figures.PLACE); Sfx.play("cloth", p.pos); _do("frog_head", [t.id], [i], {at = 0, by = t.id, head = true, pos = p.pos})
		"light": _lit[t.id] = _ask("lamp_light", [t.id]); p.tools.gesture(Figures.PLACE); view.kindle(t.id)
		"cut": _cutting = {at = t.at, t = 0.0, from = p.p2(), tool = p.weapon}; p.tools.extra = Figures.PICK; p.tools.gesture(Figures.PLACE)
		"cast": _wood.append([_ask("wood_cast", [t.id]), -int(D.blood.wood), t.id]); p.tools.gesture(Figures.PLACE); view.cast(t.id, p.pos + Vector3.UP * 1.2 + p.fwd() * 0.4)
		"buy":
			if w.st.credits < _price(): w.hud.toast("Missing: %s talents" % Data.fmt(ceilf(_price() - w.st.credits)), "bad"); return true
			var q := _ask("wood_buy"); _wood.append([q, int(D.blood.wood), -1]); if q: w.guess.spend(q, {}, _price()); w.hud.refresh()
			p.tools.gesture(Figures.PLACE); Sfx.play("silver", p.pos)
	return true
## Where you stand. In the water or beyond the edge that is the end of them, anywhere else they hop back to a stream.
func _let_go() -> void:
	if mine.is_empty() or w.player.decked() and not w.player.dead: return
	var p := w.player; var gone := _away(p.p2()); if not p.dead: p.tools.gesture(Figures.PLACE); Sfx.play("splash" if gone else "cloth", p.pos)
	_do("frog_free", [p.pos.x, p.pos.z], mine.duplicate(), {} if gone else {at = 0, by = 0, head = false, pos = w.terrain.at(p.p2())})

## With the jawbone: whatever frogs you see before you go for good.
func blow(at: Vector3, way: Vector3, _most: int) -> void:
	if w.player.on: return   # from up there no blade reaches them
	var o := Vector2(at.x, at.z); if cloud and cloud.t * D.locusts.speed >= cloud.from.distance_to(cloud.to) and w.player.tools.mine_t == 0.0 and o.distance_to(cloud.to) <= D.locusts.wide: view.stir(at + way * 1.6)
	if w.player.weapon != Figures.JAWBONE or not here("frogs"): return
	var f := Vector2(way.x, way.z).normalized(); var l := frogs.keys().filter(func(i): var q: Dictionary = frogs[i]; return q.at and Plagues.struck(o, f, Vector2(q.pos.x, q.pos.z)))
	for i: int in l: w.fx.burst("puff", frogs[i].pos)
	if l: _do("frog_smite", [l], l, {})

func step(dt: float) -> void:
	_now += dt; _left = maxf(0.0, _left - dt); if cloud: cloud.t += dt
	var p := w.player; if mine and (p.dead or p.vehicle or p.worm or p.on and not p.decked() or p.tumbling or p.guide.is_valid() or w.ents.load_()): _let_go()   # with other things to do than hold frogs. The host sees it the same way
	if _cutting: _chop(dt)
	if _omen and (w.hud.quiet() or _now > _by): w.hud.big(_omen[0], _omen[1], UI.AMBER, 6.0, false, "omen_" + _omen[2]); _omen = []
	if _tell: w.hud.toast(_tell, "worm"); _tell = ""
	if here("blood"): _search()
	if mine: _seek()
	else: _way = []; _from = Vector2.INF
	view.step(dt)
## Two blows, and at the second the wood falls.
func _chop(dt: float) -> void:
	var p := w.player; var was: float = _cutting.t; _cutting.t += dt; var at: Vector2 = _cutting.at
	var other: bool = p.act or p.builder.build != "" or p.builder.removing or p.tools.kneel_t > 0.0 or p.tools.extra != Figures.PICK or p.weapon != _cutting.tool or w.ents.load_()   # the hands do something else
	if other or not p.able() or p.on or not here("blood") or p.p2().distance_to(_cutting.from) > HAND: _put_away(); return
	for beat: float in [BEAT, BEAT * 2.0]: if was < beat and _cutting.t >= beat: var c := w.terrain.at(at) + Vector3.UP; w.fx.burst("step", c); Sfx.play("chip", c); Pad.buzz(0.35, 0.2, 0.08); if beat == BEAT: p.tools.gesture(Figures.PLACE)
	if _cutting.t >= BEAT * 2.0: var q := _ask("wood_cut", [at.x, at.y]); _cut[_tile(at)] = q; _wood.append([q, int(D.blood.wood), -1]); _put_away()
## Lampstands near home that you have lit and the host does not count yet.
func _new() -> int: return _lit.keys().filter(func(i): return _unlit.has(i) and _counts(i)).size()
func _counts(i: int) -> bool: var h: Factory.B = w.fac.home(); return Plagues.counts(w.fac.all.get(i), h.center() if h else Vector2.ZERO)
func _put_away() -> void:
	_cutting = {}; if w.player.tools.extra == Figures.PICK: w.player.tools.extra = 0

# ---------------------------------------------------------------- the way there
## One field of trees with every frame, so nobody waits for a look at all of them.
func _search() -> void:
	if wood() >= D.blood.wood: return
	var c := Vector2i((w.player.p2() / FIELD).floor()); var n := ceili(FAR / FIELD)
	for r in n + 1: for y in range(-r, r + 1): for x in range(-r, r + 1):
		var k := c + Vector2i(x, y); if maxi(absi(x), absi(y)) != r or _woods.has(k): continue
		var l: Array = w.garden.nat.field(4, k.x, k.y, FIELD, 1.0, w.tv.traffic); _woods[k] = []
		for i in range(0, l.size(), 2): if Garden.KIND[l[i]] in TREES: var v: PackedFloat32Array = l[i + 1]; for a in range(0, v.size(), 12): _woods[k].append(Vector2(v[a + 3] + (k.x + 0.5) * FIELD, v[a + 11] + (k.y + 0.5) * FIELD))
		return
## Round after round, three with every frame, until one meets water or the edge. Anew after some steps, for then something else may be nearer.
func _seek() -> void:
	var o := w.player.p2(); if not _from.is_finite() or _from.distance_to(o) > 15.0: _from = o; _ring = 0.0
	for k in 3:
		if _ring < 0.0: return
		_ring += 5.0; if _from.length() + _ring >= Data.PLATEAU_R: _way = [(_from.normalized() if _from else Vector2.RIGHT) * (Data.PLATEAU_R + 3.0), "Edge"]; _rim = true; _ring = -1.0; return
		var n := ceili(TAU * _ring / 7.0); for i in n: var q := _from + Vector2.from_angle(i * TAU / n) * _ring; if w.terrain.wet(q.x, q.y): _way = [q, "Water"]; _rim = false; _ring = -1.0; return
func _nearest() -> Vector2:
	var best := Vector2.INF; var near := FAR; var o := w.player.p2()
	for l: Array in _woods.values(): for q: Vector2 in l: var d := q.distance_to(o); if d < near and not _cut.has(_tile(q)): near = d; best = q
	return best
func marks() -> Array:
	var r := []
	if here("blood"):
		for i: int in seen.springs.size(): if not healed(i): var q := _spring(i); r.append([Vector3(q.x, w.terrain.level + 3.0, q.y), "Spring", UI.WATER])
		if wood() < D.blood.wood: var t := _nearest(); if t.is_finite(): r.append([w.terrain.at(t) + Vector3.UP * 4.0, "Tree", UI.SPICE])
	elif here("darkness"):   # HUD shows it from 90 m on, but nobody sees that far now
		var h: Factory.B = w.fac.home(); if h and h.center().distance_to(w.player.p2()) <= 90.0: r.append([w.terrain.at(h.center()) + Vector3.UP * 9.0, h.def.name, UI.BONE])
	return r
## Where the harm is: every frog on a stream, the swarm as wide as it is, lampstands that are out and count, springs that are red.
func map(c: Control, at: Callable) -> void:
	if not seen.get("on", false): return
	var pip := func(x: Vector2, r: float, col: Color) -> void: var q: Vector2 = at.call(x); if q.is_finite(): c.draw_circle(q, r + 1.4, Color(UI.INK, 0.85), true, -1, true); c.draw_circle(q, r, col, true, -1, true)
	match seen.kind:
		"frogs": for f: Dictionary in frogs.values(): if f.at: pip.call(Vector2(f.pos.x, f.pos.z), 2.6, UI.GOOD)
		"darkness": for i: int in _unlit: if not burns(i) and _counts(i): pip.call(w.fac.all[i].center(), 2.6, UI.SPICE)
		"blood": for i: int in seen.springs.size(): if not healed(i): pip.call(_spring(i), 3.6, UI.BAD)
		"locusts":
			var o := swarm(); var last := Vector2.INF; if not o.is_finite(): return
			for i in 41:
				var q: Vector2 = at.call(o + Vector2.from_angle(i * TAU / 40.0) * D.locusts.wide); if q.is_finite() and last.is_finite(): c.draw_line(last, q, Color(UI.INK, 0.85), 4.4, true); c.draw_line(last, q, UI.AMBER, 2.2, true)
				last = q
func line() -> String:
	if not seen.get("on", false): return ""
	var t := []; var n: int = seen.n
	match seen.kind:
		"frogs": var k := frogs.values().filter(func(f): return not f.head).size(); t = ["Frogs", "%d left" % k] if k else ["Frogs"]
		"locusts": t = ["Locusts", "driven off %d of %d" % [n, D.locusts.driven]]
		"darkness": t = ["Darkness", "lampstands lack power" if not w.fac.of("lampstand").is_empty() and w.fac.of("lampstand").all(func(b): return w.fed(b) <= 0.3) else "%d of %d lampstands burn" % [n + _new(), D.darkness.stands]]
		"blood":
			var k: int = seen.springs.size(); t = ["Blood", "%d of %d springs healed" % [range(k).filter(healed).size(), D.blood.springs]]; if wood(): t.append("%d wood" % wood())
	t.append(UI.clock(ceilf(_left))); return "   ·   ".join(t)
