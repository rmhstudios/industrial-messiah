class_name Caverns extends Part
## The caverns below the rock of home. They lie beside the planet, `Data.CAVERN.aside` tiles along x, and what is straight above a place there is
## `Data.across`. So one place has one height, and all that knows places, tiles and streams works down there as it does above. What the rock is like is in
## native/src/caverns.rs, which every machine makes from the seed: only what was dug is told and saved. Whoever digs decides when a tile is through.

const D := Data.CAVERN
const OPEN := "open"                   ## the recipe of a shaft one can climb. Before that it is how many blows it has had
var dug := {}                          ## tile -> seconds the rock over it still holds, INF: for good
var _due := true                       ## a pillar or the rock is another
var _struck := {}                      ## peer -> when they last struck a shaft or cut a tile

static func open(b: Factory.B) -> bool: return b.kind == "shaft" and b.recipe == OPEN
## Does air come down there? From a shaft that is open, or through a hoist.
static func airy(fac: Factory, p: Vector2) -> bool:
	for b: Factory.B in fac.of("shaft"): if open(b) and Data.across(b.center()).distance_to(p) < D.air: return true
	for b: Factory.B in fac.vents.values(): if b.center().distance_to(p) < D.air: return true
	return false
func _nat() -> NativeTerrain: return s.terrain.nat

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"sink": if a and a[0] is int: _sink(p, s.fac.all.get(a[0]))
		"delve": if a and a[0] is Vector2i: _delve(p, a[0])
		_: return false
	return true
func _can(p: Sim.P, wait: float) -> bool: return p.dead <= 0.0 and p.on == 0 and p.vehicle == 0 and p.worm == 0 and s.time - _struck.get(p.peer, -1e9) >= wait
func _sink(p: Sim.P, b: Factory.B) -> void:
	if b == null or b.kind != "shaft" or open(b) or not _can(p, 0.25) or Factory.gap(b, p.p2()) > D.reach + 2.0: return
	_struck[p.peer] = s.time; b.recipe = str(int(b.recipe) + 1)
	if int(b.recipe) >= D.shaft:
		b.recipe = OPEN; _cut(room(b)); s.toast("The shaft is open", "good"); s.happen("shaft", p.name)
	s.construction.update(b, p)
## The tiles one comes down into: those under the shaft, and one around them.
static func room(b: Factory.B) -> Array:
	@warning_ignore("integer_division")
	var r := []; var o := Data.other_end(b.pos); for i in 16: r.append(o + Vector2i(i % 4 - 1, i / 4 - 1))
	return r
func _delve(p: Sim.P, t: Vector2i) -> void:
	var c := (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE
	if not _nat().solid(t) or not _can(p, 0.4) or c.distance_to(p.p2()) > D.reach + 2.0 or not Factory.DIRS.any(func(d): return _nat().hollow(t + d)): s.emit.call("rock", [t, _nat().hollow(t)], p.peer); return
	_struck[p.peer] = s.time; _cut([t], p.peer)
func _cut(l: Array, by := 0) -> void:
	for t: Vector2i in l:
		if not _nat().solid(t): continue
		_nat().dig(t, true); dug[t] = float(D.fall); s.emit.call("rock", [t, true, by], 0)
	_due = true

## A shaft, a pillar or a hoist stands. A hoist is two: what stands below lifts, what stands above gives it out.
func built(b: Factory.B) -> void:
	_due = true; if b.kind != "hoist": return
	var o := Data.other_end(b.pos); if s.fac.at(o): return
	# the list is a row of `Rows.Built`
	var n := s.fac.add("hoist", o, b.rot); s.emit.call("badd", [n.id, n.type, n.pos, n.rot, n.hp, "", ""], 0)
func gone(b: Factory.B) -> void:
	_due = true; if b.kind != "hoist": return
	var o := s.fac.at(Data.other_end(b.pos)); if o and o.kind == "hoist": s.fac.remove(o); s.emit.call("bdel", [o.id, false], 0)
## Would somebody never come up again without this shaft?
func needed(b: Factory.B) -> bool: return open(b) and s.fac.of("shaft").filter(open).size() < 2 and s.players.values().any(func(p): return Data.below(p.pos.x))

func second() -> void:
	if _due: _weigh()
	var creaks := []; var falls := []
	for t: Vector2i in dug:
		if dug[t] == INF: continue
		dug[t] -= 1.0; if dug[t] <= 0.0: falls.append(t)
		elif dug[t] <= D.creak and int(dug[t]) % 5 == 0: creaks.append(t)
	if creaks: s.emit.call("creak", creaks.slice(0, 64), 0)
	if falls: _fall(falls)
	for p: Sim.P in s.players.values(): _breathe(p)
## Which dug tiles hold: near a hall, a pillar or a shaft.
func _weigh() -> void:
	_due = false; var held := {}; var n := ceili(D.hold / Data.TILE)
	for q: Array in s.fac.of("pillar").map(func(b): return [b.pos, b.center()]) + s.fac.of("shaft").filter(open).map(func(b): return [Data.other_end(b.pos), Data.across(b.center())]):
		for y in range(-n, n + 2): for x in range(-n, n + 2): var t: Vector2i = q[0] + Vector2i(x, y); if ((Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE).distance_to(q[1]) <= D.hold: held[t] = true
	for t: Vector2i in dug:
		if held.has(t) or _nat().firm(t): dug[t] = INF
		elif dug[t] == INF: dug[t] = float(D.fall)
func _fall(l: Array) -> void:
	for t: Vector2i in l:
		var b := s.fac.at(t); dug.erase(t); _nat().dig(t, false); if b: s.construction.destroy(b, false)
		for p: Sim.P in s.players.values(): if p.dead <= 0.0 and Factory.tile(p.pos) == t: s.harm.hurt_player(p, D.crush, p.p2(), false)
	s.emit.call("cavein", l, 0); s.happen("cavein")
func _breathe(p: Sim.P) -> void:
	if p.dead > 0.0 or not Data.below(p.pos.x) or s.economy.has_gear(p, "ephod") or s.harm.safe(p) or s.parts.dev.god.has(p.peer) or airy(s.fac, p.p2()): return
	p.hp -= D.choke; p.hurt_t = maxf(p.hurt_t, 2.0); if p.hp <= 0.0: s.harm.kill_player(p)

func hello(_p: Sim.P) -> Dictionary: return {dug = _nat().dug()} if dug else {}
func left(p: Sim.P) -> void: _struck.erase(p.peer)
func keep() -> Dictionary: return {dug = _nat().dug()} if dug else {}
func take(d: Dictionary) -> void:
	dug = {}; _nat().dig_all(d.dug if d.get("dug") is PackedInt32Array and d.dug.size() <= 32768 else PackedInt32Array())   # the rock itself throws out what cannot be
	var l := _nat().dug(); for i in range(0, l.size(), 2): dug[Vector2i(l[i], l[i + 1])] = float(D.fall)
	_due = true
