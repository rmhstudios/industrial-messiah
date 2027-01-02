class_name Fish extends Part
## Fish in the rivers and lakes. Where their shoals stand is reckoned in native/src/fish.rs from the land alone. How many are in one hangs on the life of the
## land around it and on what was taken lately, and that is here. What a player catches their own machine decides. The numbers are `Data.FISH`.

const F := Data.FISH; const N := Data.SEINE
var nat := NativeFish.new()
var low := {}                      ## cell of a shoal -> how many fish are missing there. Only those where some are
var lines := {}                    ## peer -> [cell, where the cork lies]: what others see of somebody who fishes
var _open := false

func shoals() -> NativeFish:
	if not _open: _open = true; nat.setup(s.terrain.nat, s.terrain.level)
	return nat
## How many fish have room where the land lives so much.
static func room(vigor: float, of: Dictionary = F) -> int: var k: float = of.get("least", F.least); return roundi(of.full * (k + (1.0 - k) * NativeLand.green(vigor) - k * NativeLand.dry(vigor)))
static func stay(vigor: float, missing: float, of: Dictionary = F) -> int: return maxi(0, floori(room(vigor, of) - missing + 0.001))
## The numbers of those in that shoal, and what they are as goods.
static func sort(cell: int) -> Dictionary: return F.great if NativeFish.great(cell) else F.deep if NativeFish.deep(cell) else F
static func kind(cell: int) -> String: return "greatfish" if NativeFish.great(cell) else "deepfish" if NativeFish.deep(cell) else "fish"
## A moment with the great fish on the line. `f`: {force, strain: 0..1, runs: whether it does, left: seconds until that changes}. Returns 1 once it gives in, -1 when the line breaks, else 0.
static func tug(f: Dictionary, pulls: bool, friends: int, dt: float) -> int:
	var G := F.great; f.left -= dt; if f.left <= 0.0: f.runs = not f.runs; var r: Vector2 = G.runs if f.runs else G.rests; f.left = randf_range(r.x, r.y)
	f.force = clampf(f.force + (G.calm if not pulls else -G.tire * (1.0 + G.help * friends)) * dt, 0.0, 1.0); f.strain = maxf(0.0, f.strain + ((G.tear if f.runs else G.pull) if pulls else -G.slack) * dt)
	return 1 if f.force <= 0.0 else -1 if f.strain >= 1.0 else 0
## How many come back in a second.
static func back(vigor: float, of: Dictionary = F) -> float: return (0.5 + 0.5 * NativeLand.green(vigor)) / of.back
## One second for all of them. The client reckons the same, so nobody has to be told.
static func heal(low_: Dictionary, vigor: Callable, dt: float) -> void:
	for c: int in low_.keys(): low_[c] -= back(vigor.call(c), sort(c)) * dt; if low_[c] <= 0.0: low_.erase(c)
func life(cell: int) -> float: var i := shoals().find(cell); return s.parts.land.at(nat.at(i)) if i >= 0 else 0.0
func many(cell: int) -> int: return stay(life(cell), low.get(cell, 0.0), sort(cell)) if shoals().find(cell) >= 0 else 0

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"angle":
			if a.size() == 2 and a[0] is int and a[1] is Vector2 and a[1].is_finite() and _may(p, a[0]): lines[p.peer] = a
			else: lines.erase(p.peer)
		"fish":   # [cell, how many, where, with a line]
			if a.size() == 4 and a[0] is int and a[1] is int and a[2] is Vector2 and a[2].is_finite() and a[3] is bool and _may(p, a[0]): _catch(p, a[0], a[1], a[2], a[3])
		_: return false
	return true
func _may(p: Sim.P, cell: int) -> bool:
	if not s.techs.has("fishing") or s.ending() or s.parts.plagues.is_plague("blood") or p.dead > 0.0 or not (p.on == 0 and s.afoot(p) or Boats.aboard(s, p)): return false
	var i := shoals().find(cell); return i >= 0 and not s.terrain.frozen(nat.at(i)) and nat.at(i).distance_to(p.p2()) < F.away + F.near + (F.slack if s.trust else 0.0)
func _catch(p: Sim.P, cell: int, n: int, at: Vector2, line: bool) -> void:
	var k := kind(cell); if k != "fish" and not line: return
	n = mini(clampi(n, 0, 1 if line else F.haul), mini(many(cell), s.pack_max(p) - p.load())); var coin: bool = line and n > 0 and randf() < F.coin
	if n > 0:
		p.pack[k] = p.pack.get(k, 0) + n; low[cell] = low.get(cell, 0.0) + n; s.ach("fishing", p.peer); s.stats.fished = s.stats.get("fished", 0) + n
		if s.stats.fished >= Data.BOAT.full: for q: Sim.P in s.players.values(): s.ach("draught", q.peer)
		if k == "greatfish": s.ach("great_fish", p.peer); s.happen("great_fish", p.name); s.toast("%s has landed the great fish" % p.name, "good")
		elif coin: s.credits += F.worth; s.stats.earned = s.stats.get("earned", 0.0) + F.worth; s.ach("stater", p.peer); s.happen("stater", p.name); s.toast("A coin in its mouth: +%d talents" % F.worth, "good", p.peer)
	s.emit.call("fish", [p.peer, cell, n, at, line, low.get(cell, 0.0)], 0)
# ---------------------------------------------------------------- nets from bank to bank
## Where the water before it begins and where it ends, in metres from the middle of the building. ZERO without water, x alone without another bank.
static func span(t: Terrain, pos: Vector2i, rot: int) -> Vector2:
	var c := (Vector2(pos) + Vector2.ONE) * Data.TILE; var d := Vector2(Factory.DIRS[posmod(rot, 4)]); var a := Data.TILE; while a < Data.TILE + N.before and not t.wet(c.x + d.x * a, c.y + d.y * a): a += 0.5
	if not t.wet(c.x + d.x * a, c.y + d.y * a): return Vector2.ZERO
	var b := a; while b - a <= N.far and t.wet(c.x + d.x * b, c.y + d.y * b): b += 0.5
	return Vector2(a, b if b - a <= N.far else 0.0)
static func bars(t: Terrain, pos: Vector2i, rot: int) -> String:
	var q := span(t, pos, rot); if q == Vector2.ZERO: return "Its front needs water"
	return "No other bank within %d m" % N.far if q.y == 0.0 else "The water is too narrow" if q.y - q.x < N.least else ""
## How much of a full catch one gets in: narrow water has fewer fish, and nets close to each other share them.
static func share(t: Terrain, b: Factory.B, all: Array) -> float:
	var q := span(t, b.pos, b.rot); var mid := func(o: Factory.B, u: Vector2) -> Vector2: return o.center() + Vector2(Factory.DIRS[o.rot]) * (u.x + u.y) * 0.5
	if q.y == 0.0: return 0.0
	var at: Vector2 = mid.call(b, q); var n := 1; for o: Factory.B in all: if o.id != b.id: n += int(at.distance_to(mid.call(o, span(t, o.pos, o.rot))) < N.apart)
	return minf(1.0, (q.y - q.x) / N.full) / n
## Does it hang in ice?
static func iced(t: Terrain, b: Factory.B) -> bool: var q := span(t, b.pos, b.rot); var c := b.center() + Vector2(Factory.DIRS[b.rot]) * (q.x + q.y) * 0.5; return q.y > 0.0 and t.frozen(c)
var _had := []
func _nets() -> void:
	var l: Array = s.fac.of("seine"); if l.is_empty(): return
	var now := l.map(func(b): return [b.id, b.rot, iced(s.terrain, b), b.pos]); now.append(s.fac.again); now.append(s.parts.plagues.is_plague("blood")); if now == _had: return
	_had = now; for i in l.size(): s.fac.hinder(l[i].id, "water", 0.0 if now[-1] or now[i][2] else share(s.terrain, l[i], l))

func left(p: Sim.P) -> void: lines.erase(p.peer)
func second() -> void:
	_nets()
	if not s.resting(): heal(low, life, 1.0)
	for k: int in lines.keys(): if not s.players.has(k) or not _may(s.players[k], lines[k][0]): lines.erase(k)

func state() -> Dictionary: return {lines = lines.duplicate()} if lines else {}
func hello(_p: Sim.P) -> Dictionary:
	var d := state(); if low: d.low = low.duplicate()
	return d
func keep() -> Dictionary: return {low = low.duplicate()} if low else {}
func take(d: Dictionary) -> void:
	low = {}; lines = {}; _had = []; if d.get("low") is Dictionary: for k in d.low: if k is int and d.low[k] is float and is_finite(d.low[k]) and d.low[k] > 0.0: low[k] = minf(d.low[k], F.full)
