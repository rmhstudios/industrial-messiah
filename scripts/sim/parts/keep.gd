class_name KeepRules extends Part
## The rules of the keeps of the captains, see `Keeps` for their maps and Data.KEEPS for the numbers. A garrison is a list of who lives in each chamber until somebody
## comes in or is heard, then a band of kind "hold" for each chamber, see Wrath. What is told of a keep is a few masks: [house, flags, awake, cleared, caskets, living, captain].

const K := Data.KEEPS
const STANDS := 1; const BAR1 := 2; const BAR2 := 4; const SHUT := 8; const ANGEL := 16; const FALLEN := 32; const OWN := 64   ## flags
const SLEEPS := 0; const WAKING := 1; const FIGHTS := 2; const DOWN := 3   ## the captain
const COURT := 11; const OUT := 0   ## chambers that are none: the court of the captain, and everywhere else

# ---------------------------------------------------------------- the map, worked out once
static var _plans := {}
## {of: tile -> chamber, near: chamber -> {chamber: true} through one door, doors: [[middle in map metres, chamber, chamber]], posts: chamber -> tiles, shots: chamber -> tiles,
## keepers: [[chamber, tile]], caskets: [[chamber, tile]], angel: which keeper holds the angel's chamber, chambers: numbers in use}
static func plan(id: String) -> Dictionary:
	if _plans.has(id): return _plans[id]
	var region := {}; var lands := []   # flood fill between doors and walls
	for r in Keeps.N:
		for c in Keeps.N:
			var first := Vector2i(c, r); if region.has(first) or " #UDGI".contains(Keeps.at(id, c, r)): continue
			var todo: Array[Vector2i] = [first]; var tiles: Array[Vector2i] = []
			while not todo.is_empty():
				var q: Vector2i = todo.pop_back(); if region.has(q) or " #UDGI".contains(Keeps.at(id, q.x, q.y)): continue
				region[q] = lands.size(); tiles.append(q)
				for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]: todo.append(q + d)
			lands.append(tiles)
	# a number for each land: the court, the least digit in it, the next free one for a keeper's hall without a digit
	var num := []; var halls := []
	for i in lands.size():
		var n := -1; var hall := false
		for q: Vector2i in lands[i]:
			var k := Keeps.at(id, q.x, q.y); hall = hall or k == "K"
			if k == "B": n = COURT; break
			if k >= "1" and k <= "9": n = int(k) if n < 0 else mini(n, int(k))
		num.append(n); if n < 0 and hall: halls.append(i)
	var free := 9
	for i: int in halls:
		while num.has(free): free += 1
		num[i] = free
	# doors: which lands they join. A leaf of two tiles that lie west to east is gone through from north to south
	var doors := []
	for letter in ["D", "G", "I"]:
		for d: Array in Keeps.pairs(id, letter):
			var side := Vector2(0.5, 2.0) if d[1] else Vector2(2.0, 0.5); var other := Vector2(side.x, -side.y) if d[1] else Vector2(-side.x, side.y)
			var a: Vector2i = Keeps.tile(d[0] + side); var b: Vector2i = Keeps.tile(d[0] + other)
			doors.append([d[0], region.get(a, -1), region.get(b, -1)])
	# what has no number of its own, casket rooms and the angel's cell, belongs to the chamber beyond its door
	for pass_ in 3:
		for d: Array in doors:
			for s in [[d[1], d[2]], [d[2], d[1]]]:
				if s[0] >= 0 and s[1] >= 0 and num[s[0]] < 0 and num[s[1]] >= 0 and num[s[1]] != COURT: num[s[0]] = num[s[1]]
	var p := {of = {}, near = {}, doors = [], posts = {}, shots = {}, keepers = [], caskets = [], angel = 0, chambers = []}
	for q: Vector2i in region: p.of[q] = maxi(OUT, num[region[q]])
	for d: Array in doors:
		var a: int = OUT if d[1] < 0 else maxi(OUT, num[d[1]]); var b: int = OUT if d[2] < 0 else maxi(OUT, num[d[2]]); p.doors.append([d[0], a, b])
		p.near.get_or_add(a, {})[b] = true; p.near.get_or_add(b, {})[a] = true
	for letter in ["D", "G", "I"]:   # who stands in a doorway counts to one of its two sides
		for t in Keeps.all(id, letter):
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if region.has(t + d) and not p.of.has(t): p.of[t] = p.of[t + d]
	for r in Keeps.N:
		for c in Keeps.N:
			var t := Vector2i(c, r); var k := Keeps.at(id, c, r); var n: int = p.of.get(t, OUT)
			if n == OUT or n == COURT: continue
			if not n in p.chambers: p.chambers.append(n); p.posts[n] = []; p.shots[n] = []
			if k >= "1" and k <= "9": p.posts[n].append(t)
			elif k == "s": p.shots[n].append(t)
			elif k == "K": p.keepers.append([n, t])
			elif k == "c": p.caskets.append([n, t])
	p.chambers.sort()
	for n: int in p.chambers:   # the hall of a keeper in which nobody else is marked: they stand around him
		if p.posts[n].is_empty() and p.shots[n].is_empty():
			for q: Array in p.keepers:
				if q[0] != n: continue
				for d: Vector2i in [Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-2, -2), Vector2i(2, 2), Vector2i(-3, 0), Vector2i(3, 0)]:
					if p.of.get(q[1] + d, OUT) == n and Keeps.walked(Keeps.at(id, q[1].x + d.x, q[1].y + d.y)): p.posts[n].append(q[1] + d)
	var a: Vector2i = Keeps.all(id, "a")[0]; var best := INF
	for i in p.keepers.size(): var d := Vector2(p.keepers[i][1] - a).length(); if d < best: best = d; p.angel = i
	_plans[id] = p; return p
## Which chamber that place of the world lies in.
static func room(ter: Terrain, id: String, at: Vector2) -> int: return plan(id).of.get(Keeps.tile(Keeps.to_map(ter, id, at)), OUT)
## The middle of a tile in the world.
static func spot(ter: Terrain, id: String, t: Vector2i) -> Vector2: return Keeps.frame(ter, id) * Keeps.spot(t.x, t.y)
## Where the angel and the altar are, in the world.
static func angel_at(ter: Terrain, id: String) -> Vector2: return Keeps.frame(ter, id) * (Keeps.pairs(id, "a")[0][0] as Vector2)
static func altar_at(ter: Terrain, id: String) -> Vector2: return Keeps.frame(ter, id) * (Keeps.pairs(id, "A")[0][0] as Vector2)
## Rows for `Factory.keep_out`, on both sides: the whole of a keep that stands, the walls of one that is the crew's own, and the court of one that fell.
static func rows(ter: Terrain, id: String, flags: int) -> Array:
	var name: String = K.names[Keeps.IDS.find(id)]; var f := Keeps.frame(ter, id)
	if flags & STANDS and not flags & OWN: return [[f.origin, Keeps.N * Keeps.TILE * 0.5 + K.margin, name + " stands here"]]
	if not flags & STANDS:
		var lo := Vector2(INF, INF); var hi := -lo
		for t: Vector2i in plan(id).of: if plan(id).of[t] == COURT: var q := Keeps.spot(t.x, t.y); lo = lo.min(q); hi = hi.max(q)
		return [[f * ((lo + hi) * 0.5), maxf(hi.x - lo.x, hi.y - lo.y) * 0.5 + 1.0, "The court of %s still stands" % K.captains[Keeps.IDS.find(id)]]]
	var out := []; var wall := {}   # walls and pillars, as few squares as cover them
	for t in Keeps.all(id, "#UP"): wall[t] = true
	for size in [3, 2, 1]:
		for r in Keeps.N:
			for c in Keeps.N:
				var block := []; for y in size: for x in size: block.append(Vector2i(c + x, r + y))
				if block.all(func(t): return wall.get(t, false)):
					for t in block: wall[t] = false
					out.append([f * Keeps.spot(c + (size - 1) * 0.5, r + (size - 1) * 0.5), size * Keeps.TILE * 0.5, "That is a wall of the keep"])
	for o: Dictionary in ter.ores: if Keeps.here(ter, o.pos) == id: out.append([o.pos, o.r, "The ore under the keep stays shut", true])
	out.append([altar_at(ter, id), 2.0, "The altar stands here"])
	return out

# ---------------------------------------------------------------- what is only known here
class Held:
	var id := ""; var h := 0; var never := false; var stood := false   ## never: somebody had built here. stood: it was decided that it stands
	var stands := false; var own := false; var fallen := false; var angel := false; var bars := 0; var shut := false; var called := false
	var living := {}   ## chamber -> who lives there, sorts of ENEMIES and "keeper". No entry: nobody has counted them yet
	var caskets := 0; var paid := 0; var met := 1; var away := 0.0; var empty := 0.0
	var band := {}; var inside := {}; var keeper := {}   ## chamber -> band, those for whom there was no room yet, id of the keeper who is out
	var cap := 0; var waking := 0.0; var given := false; var trophy := ""   ## trophy: who may place what goes home, "" until there is one
	var mid := Vector2.INF; var bed := Vector2.INF   ## its middle and where its angel lies, looked up once: they never move
	var asking := false; var striker := ""; var rows: Array = []; var by := 0   ## by: what was found built there last
var list: Array[Held] = []
var _on := false; var _near := {}; var _prev := {}   ## _near: peer -> [keep, seconds beside its angel]. _prev: id of an enemy -> where it was after the last tick

## Not under *Swords into plowshares*, not in the flood, nor in a world to which nobody comes at all, see `never` in Data.WRATH.
func _may() -> bool: return s.promise().get("mods", {}).get("raids", 1.0) > 0.0 and not s.ending() and s.raid_t <= Data.WRATH.never
func _find(id: Variant) -> Held:
	if id is String: for k in list: if k.id == id and _on and not k.never: return k
	return null
func _fill() -> void:
	if list.is_empty(): for i in Keeps.IDS.size(): var k := Held.new(); k.id = Keeps.IDS[i]; k.h = i; list.append(k)
func _look() -> void:
	if _may() == _on: return
	_on = not _on; _fill()
	for k in list:
		var rose := false
		if _on and not k.stood and not k.never:
			if _built(k, false): k.never = true
			else: k.stood = true; k.stands = true; rose = true
		if not _on: _sleep(k); k.shut = false; k.cap = DOWN if k.fallen else SLEEPS; k.called = false; s.parts.votes.drop(_key(k))
		_show(k)
		if rose: _turn_out(k)
func joined(_p: Sim.P) -> void: _look()
func left(p: Sim.P) -> void: _near.erase(p.peer)
## Is anything built within the walls, and a little beyond? home: only what makes a place lived in, a bed or a machine. What was found last is asked first, for
## a large works elsewhere has many thousand pieces and this is asked every second.
func _built(k: Held, home: bool) -> bool:
	var m := Keeps.middle(s.terrain, k.id); var far: float = Keeps.N * Keeps.TILE * 0.5 + K.margin
	var counts := func(b: Factory.B) -> bool: var q := (b.center() - m).abs(); return maxf(q.x, q.y) < far and (not home or b.type == "bed" or b.kind != "shell" and b.kind not in Factory.RAILS and b.kind != "belt")
	var last: Factory.B = s.fac.all.get(k.by); if last and counts.call(last): return true
	var r := int(far / Data.TILE); var o := Vector2i((m / Data.TILE).floor())
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var b: Factory.B = s.fac.all.get(s.fac.nat.id_at(o.x + x, o.y + y))
			if b and counts.call(b): k.by = b.id; return true
	for at: Vector3i in s.fac.shell: if absi(at.x - o.x) <= r and absi(at.y - o.y) <= r and counts.call(s.fac.shell[at]): k.by = s.fac.shell[at].id; return true
	return false
## What follows from what a keep is now: where nobody builds, how the ground lies, and what stands in the way.
func _show(k: Held) -> void:
	for r in k.rows: s.fac.keep_out.erase(r)
	k.rows = rows(s.terrain, k.id, _flags(k)) if _on and not k.never and k.stood else []
	s.fac.keep_out.append_array(k.rows)
	if _on and not k.never and k.stood: _shut(k)
	else: KeepWalls.fall(s.terrain, k.id)
func _flags(k: Held) -> int: return (STANDS if k.stands else 0) | (k.bars * BAR1) | (SHUT if k.shut else 0) | (ANGEL if k.angel else 0) | (FALLEN if k.fallen else 0) | (OWN if k.own else 0)

## A keep rises round what was left standing there: whatever has a driver's seat and nobody in it is put before the gate, side by side. Else its own walls would hold it.
func _turn_out(k: Held) -> void:
	var f := Keeps.frame(s.terrain, k.id); var gate: Vector2 = Keeps.pairs(k.id, "G")[0][0]; var n := 0
	for e: Sim.Ent in s.ents.values():
		if not e.kind in Data.DRIVEN or e.driver != 0 or e.state not in ["idle", "wait"] or Keeps.here(s.terrain, e.pos, 1.0) != k.id: continue
		n += 1; e.pos = f * (gate + Vector2(-8.0 - 6.0 * ((n - 1) / 5), ((n - 1) % 5 - 2) * 7.0)); e.to = e.pos
		if e.kind in Data.FLIES: e.y = s.terrain.height(e.pos.x, e.pos.y)
## Merchants do not camp within walls that stand: they move on.
func _move_on(k: Held) -> void:
	if not s.parts.has("caravan"): return
	var c: Caravan = s.parts.caravan; if c.at.is_finite() and Keeps.here(s.terrain, c.at, Data.CARAVAN.room) == k.id: c._go()

# ---------------------------------------------------------------- walls
## What NativeKeep is told, see KeepWalls: it stands or has fallen, and which of its gates are shut. A terrain is shared by all who look at it, so whoever
## reads the world calls this anew.
func _shut(k: Held) -> void:
	var ter := s.terrain
	ter.level_keep(k.id)   # a fallen one leaves its ground flat, for whoever built on it since
	if not k.stands: KeepWalls.fall(ter, k.id); return
	var w := KeepWalls.raise(ter, k.id); w.block(KeepWalls.INNER, k.shut or k.bars != 3 and not k.own); w.block(KeepWalls.GATE, false); w.block(KeepWalls.CELL, not k.angel and not k.bars & (1 << plan(k.id).angel))
func _walls(k: Held) -> KeepWalls: var w := KeepWalls.of(s.terrain, k.id); return w if w else KeepWalls.raise(s.terrain, k.id)
## The next corner on the way there, for whoever walks in a keep or near it, in the world. Elsewhere straight on.
func way(from: Vector2, to: Vector2) -> Vector2:
	var id := Keeps.here(s.terrain, from, 12.0); if id == "": id = Keeps.here(s.terrain, to, 12.0)
	var k := _find(id); return to if k == null or not k.stands else _walls(k).way(from, to)

# ---------------------------------------------------------------- asked by others
func renamed(from: String, to: String, shared: bool) -> void:
	if shared: return
	for k in list:
		if k.trophy == from: k.trophy = to
		if k.striker == from: k.striker = to
## What each captain that fell left for the home, and who may place it: keep -> name.
func trophies() -> Dictionary:
	var d := {}; for k in list: if k.trophy != "": d[K.trophies[k.h]] = k.trophy
	return d
## Does a keep stand by that field that is not the crew's?
func holds(field: int) -> bool: var k := _find(Keeps.of_field(field)); return k != null and k.stands and not k.own

# ---------------------------------------------------------------- the garrison
func _alive(p: Sim.P) -> bool: return p.dead <= 0.0
## Every tick, for each of the four: so it asks only whether they are here, not where they are. No two keeps are near each other.
func _folk(k: Held) -> Array:
	if not k.mid.is_finite(): k.mid = Keeps.middle(s.terrain, k.id)
	var l := []; for p: Sim.P in s.players.values(): if _alive(p) and maxf(absf(p.pos.x - k.mid.x), absf(p.pos.z - k.mid.y)) < Keeps.N * Keeps.TILE * 0.5: l.append(p)
	return l
## How many live in a chamber when so many people are inside.
static func share(h: int, id: String, c: int, n: int) -> int:
	var rooms: Array = plan(id).chambers; var i := rooms.find(c); var t := roundi(K.garrison[h] * (1.0 + K.crew * maxi(0, n - 1))); return t / rooms.size() + int(i < t % rooms.size())
## Who is there. The same for the same place, and with more people the same and some more. The keeper first, then the shooters on their ledges.
func _crowd(k: Held, c: int, n: int) -> Array:
	var p := plan(k.id); var l := []; var comp: Dictionary = Data.HOUSES[k.h].comp
	for q: Array in p.keepers: if q[0] == c: l.append("keeper")
	for i in p.shots[c].size(): l.append("gunner")
	var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, k.id, c]); var sum := 0; for x in comp: sum += comp[x]
	var want := maxi(share(k.h, k.id, c, n), 1); var champion := false
	while l.size() < want:
		var x := r.randi_range(1, sum); var pick := "raider"
		for e in comp: x -= comp[e]; if x <= 0: pick = e; break
		if pick == "champion" and champion: pick = "raider"   # one such in a chamber is enough, besides a keeper
		champion = champion or pick == "champion"; l.append(pick)
	return l.slice(0, want)
func _living(k: Held, c: int) -> int: return k.living[c].size() if k.living.has(c) else share(k.h, k.id, c, k.met)
static func cleared(k: Held, c: int) -> bool: return k.living.has(c) and k.living[c].is_empty()
func _wake(k: Held, c: int) -> void:
	if not k.living.has(c): k.living[c] = _crowd(k, c, k.met)
	if k.living[c].is_empty(): return
	k.inside[c] = k.living[c].duplicate(); k.band[c] = 0; _rise(k, c)
## Out they come, as many as there is room for among those who are awake anywhere.
func _rise(k: Held, c: int) -> void:
	var w: Wrath = s.parts.wrath; var p := plan(k.id); var at: Array = p.posts[c] + p.shots[c]; var n: int = w.of_band(k.band[c]).size() if k.band[c] else 0
	while k.inside[c]:
		var sort: String = k.inside[c][0]; var real := "champion" if sort == "keeper" else sort; var post := Vector2.ZERO; var shot := false
		if sort == "keeper":
			for q: Array in p.keepers: if q[0] == c: post = spot(s.terrain, k.id, q[1])
		elif sort == "gunner" and not p.shots[c].is_empty() and _shots(k, c) < p.shots[c].size(): post = spot(s.terrain, k.id, p.shots[c][_shots(k, c)]); shot = true
		else: post = spot(s.terrain, k.id, at[n % at.size()] if not at.is_empty() else p.keepers[0][1])
		var id := w.muster("hold", k.h, post, Data.ENEMIES[real].cost, {only = real, sure = true, band = k.band[c], spread = 0.0, pay = K.pay, leash = Strongholds.STILL}); if id == 0: return
		k.inside[c].pop_front(); k.band[c] = id; n += 1; var e: Sim.Ent = s.ents[s.next_ent - 1]; e.post = post; e.pos = post; e.yaw = atan2(-(Keeps.middle(s.terrain, k.id).x - post.x), -(Keeps.middle(s.terrain, k.id).y - post.y)); _prev[e.id] = post
		if sort == "keeper": k.keeper[c] = e.id; e.maxhp *= K.keeper; e.hp = e.maxhp
		if shot: e.dug = post   # whoever stands on a ledge stays there
func _shots(k: Held, c: int) -> int: return s.parts.wrath.of_band(k.band[c]).filter(func(e): return e.dug.is_finite()).size() if k.band.get(c, 0) else 0
## Who of a chamber is out and lives, and whether its keeper still does.
func _count(k: Held, c: int) -> void:
	var L: Array = s.parts.wrath.of_band(k.band[c]) if k.band[c] else []
	var boss: int = k.keeper.get(c, 0)
	k.living[c] = L.map(func(e): return "keeper" if e.id == boss else e.sub) + k.inside[c]
	if boss and not s.ents.has(boss): k.keeper.erase(c); _bar(k, c)
func _bar(k: Held, c: int) -> void:
	var p := plan(k.id)
	for i in p.keepers.size():
		if p.keepers[i][0] == c and not k.bars & (1 << i): k.bars |= 1 << i; s.toast("A keeper has fallen, and a bar of the inner gate with him", "good"); s.fx("keep", s.terrain.at(spot(s.terrain, k.id, p.keepers[i][1])), [k.h, "bar", i]); _show(k)
## From here on they are numbers again. Those who fell stay away, wounds do not.
func _sleep(k: Held) -> void:
	for c: int in k.band.keys():
		if k.band[c] and s.parts.wrath.bands.has(k.band[c]): _count(k, c); s.parts.wrath.drop(k.band[c])
	k.band.clear(); k.inside.clear(); k.keeper.clear()

# ---------------------------------------------------------------- each tick
func tick(dt: float) -> void:
	_look(); if not _on: return
	for p: Sim.P in s.players.values(): _beside(p, dt)
	for k in list:
		if k.never: continue
		if k.stands and not k.own: _garrison(k, dt)
		if k.cap != DOWN or k.called or k.shut: _captain(k, dt)
func _garrison(k: Held, dt: float) -> void:
	var folk := _folk(k); var p := plan(k.id)
	if folk.size() > k.met:   # more have come: more come out
		for c: int in k.living.keys():
			if k.living[c].is_empty(): continue
			var more := _crowd(k, c, folk.size()).slice(_crowd(k, c, k.met).size()); k.living[c] += more; if k.band.has(c): k.inside[c] += more
		k.met = folk.size()
	for q: Sim.P in folk: var c := room(s.terrain, k.id, q.p2()); if c != OUT and c != COURT and c in p.chambers and not k.band.has(c): _wake(k, c)
	for c: int in k.band.keys():
		if k.band[c] and not s.parts.wrath.bands.has(k.band[c]): k.band.erase(c); k.inside.erase(c); continue   # sent home by something else
		_count(k, c)
		if k.living[c].is_empty(): if k.band[c]: s.parts.wrath.drop(k.band[c]); k.band.erase(c); k.inside.erase(c); continue
		if k.inside[c]: _rise(k, c)
		if k.band[c]: _lead(k, c, dt)
## Where they go and whom they are after. A blow at somebody they cannot see is not struck, and nobody walks through a wall, see NativeKeep.
## Whoever flees is followed one chamber far.
func _lead(k: Held, c: int, dt: float) -> void:
	var p := plan(k.id); var may: Dictionary = p.near.get(c, {}); var walls := _walls(k); var rest := s.resting(); var sees: float = Data.HELD.rest if rest else K.see
	var folk := s.players.values().filter(func(q: Sim.P): return _alive(q) and s.exposed(q) and not s.parts.dev.unseen.has(q.peer))
	var after := folk.filter(func(q: Sim.P): var r := room(s.terrain, k.id, q.p2()); return (r == c or may.has(r)) and (r != OUT or q.p2().distance_to(Keeps.middle(s.terrain, k.id)) < Keeps.N * Keeps.TILE * 0.5 + K.sleep))
	for e: Sim.Ent in s.parts.wrath.of_band(k.band[c]):
		var prey: Sim.P = null; var best := sees
		for q: Sim.P in after: var d: float = q.p2().distance_to(e.pos); if d < best: best = d; prey = q
		var goal := prey.p2() if prey else e.post; e.leash = e.post.distance_to(goal) + 3.0 if prey else Strongholds.STILL
		var was: Vector2 = _prev.get(e.id, e.pos); var seen: bool = walls.sees(_up(was), _up(goal))
		if e.state == "wind" and not walls.sees(_up(e.pos), _up(e.target)): e.state = "walk"; e.t = 0.0
		if e.dug.is_finite(): e.pos = e.post
		elif seen and prey: e.pos = _slide(walls, was, e.pos - was)
		elif e.state == "walk" or e.state == "idle":
			var to: Vector2 = walls.way(was, goal) if not seen else goal; var d := to - was
			if d.length() > 0.2 and (prey or was.distance_to(e.post) > 1.0): e.pos = _slide(walls, was, d.limit_length(Data.ENEMIES[e.sub].speed * dt)); e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * 7.0)
			else: e.pos = was
		_prev[e.id] = e.pos
func _up(q: Vector2) -> Vector3: return s.terrain.at(q) + Vector3.UP * 1.2
func _slide(walls: KeepWalls, from: Vector2, mv: Vector2) -> Vector2: var q: Vector3 = walls.slide(s.terrain.at(from), Vector3(mv.x, 0.0, mv.y), 0.4, 0.5); return Vector2(q.x, q.z)

# ---------------------------------------------------------------- once a second
func second() -> void:
	if not _on: return
	for k in list:
		if k.never: continue
		var folk := _folk(k)
		if k.stands and not k.own:
			_move_on(k); _heard(k)
			if folk.is_empty() and s.players.values().all(func(q: Sim.P): return not _alive(q) or q.p2().distance_to(Keeps.middle(s.terrain, k.id)) > Keeps.N * Keeps.TILE * 0.5 + K.sleep): _sleep(k)
		if k.asking: _ask(k)
		if k.stands and not k.fallen:   # what was cleared stays cleared as long as somebody has been inside lately
			k.away = 0.0 if not folk.is_empty() else k.away + 1.0
			if k.away >= K.refill and (not k.living.is_empty() or k.bars): _sleep(k); k.living.clear(); k.bars = 0; k.met = 1; _show(k)
		elif not k.asking and (k.own or not k.stands):   # nothing of theirs there for long: it rises again, whole
			k.empty = 0.0 if _built(k, k.stands) else k.empty + 1.0
			if k.empty >= K.rise and folk.is_empty(): _raise(k)
## Somebody is heard at a door: one chamber at a time wakes. On tiptoe they are heard late.
func _heard(k: Held) -> void:
	var p := plan(k.id); var f := Keeps.frame(s.terrain, k.id)
	for q: Sim.P in s.players.values():
		if not _alive(q) or not s.exposed(q) or s.parts.dev.unseen.has(q.peer): continue
		var far: float = K.creep if q.sneak else K.hear
		for d: Array in p.doors:
			if (f * (d[0] as Vector2)).distance_to(q.p2()) > far: continue
			for c: int in [d[1], d[2]]:
				if c in p.chambers and not k.band.has(c) and not cleared(k, c): _wake(k, c); return
func _raise(k: Held) -> void:
	_sleep(k); k.stands = true; k.own = false; k.fallen = false; k.living.clear(); k.bars = 0; k.shut = false; k.called = false; k.cap = SLEEPS; k.empty = 0.0; k.away = 0.0; k.met = 1; _show(k); _turn_out(k)
	s.toast("%s is raised again" % K.names[k.h], "bad")

# ---------------------------------------------------------------- the captain
## Who of the crew stands in the court, past the gate.
func _court(k: Held) -> Array: return _folk(k).filter(func(p: Sim.P): var at := Keeps.tile(Keeps.to_map(s.terrain, k.id, p.p2())); return plan(k.id).of.get(at, OUT) == COURT and Keeps.at(k.id, at.x, at.y) != "I")
## The inner gate falls shut behind the last of those in the inner half, and opens again when all of them are dead or gone.
func _captain(k: Held, dt: float) -> void:
	if not s.parts.has("captains") or not Data.CAPTAINS.has(k.id): return   # nobody would come
	var court := _court(k)
	if k.shut or k.called and k.cap != SLEEPS:
		if court.is_empty(): _still(k); return
	elif k.stands and not k.fallen and not k.own and k.bars == 3:
		if court.is_empty() or not s.aboard.is_empty(): return   # a world has just passed to another machine: nobody is shut out who is still on the way
		var half: float = Keeps.N * Keeps.TILE * 0.25; var m := Keeps.middle(s.terrain, k.id)
		if s.players.values().any(func(p: Sim.P): var q := (p.p2() - m).abs(); return _alive(p) and maxf(q.x, q.y) < half and not p in court): return
		k.shut = true; _show(k); _call(k); s.toast("The inner gate has shut", "bad")
	if k.cap == WAKING: k.waking -= dt; if k.waking <= 0.0: k.cap = FIGHTS
func _call(k: Held) -> void: k.cap = WAKING; k.waking = K.waking; s.parts.captains.wake(k.id)
func _still(k: Held) -> void:
	k.shut = false; k.called = false; k.cap = DOWN if k.fallen else SLEEPS; _show(k); if s.parts.has("captains") and s.parts.captains.has_method("sleep"): s.parts.captains.sleep(k.id)
## Which captains have fallen in this garden, and how many it can give to fight at all. That is for good: a flood takes none away, and a keep that
## has not been decided on yet counts.
func felled() -> Array: return list.filter(func(k): return k.given).map(func(k): return k.id)
func foes() -> int:
	if s.promise().get("mods", {}).get("raids", 1.0) <= 0.0 or s.raid_t > Data.WRATH.never: return 0
	return Keeps.IDS.size() - list.filter(func(k): return k.never).size()
## For a trial of arms, see the part `war`. Does the captain of that house sit in his keep?
func awaits(house: int) -> bool: var k := _find(Keeps.IDS[house]); return k != null and k.stands and not k.own and not k.fallen
## Is the inner gate shut behind somebody, so that he is being fought?
func fighting(house: int) -> bool: var k := _find(Keeps.IDS[house]); return k != null and k.shut
## Everybody within the walls of that house's keep, whether they stand or have fallen.
func within(house: int) -> Array:
	var id: String = Keeps.IDS[house]; return s.players.values().filter(func(p: Sim.P): return Keeps.here(s.terrain, p.p2()) == id)
## From the part `captains`. folk: peers or players who were in the court, the one who struck last first.
func fallen(id: String, folk: Array) -> void:
	var k := _find(id); if k == null or not k.cap in [WAKING, FIGHTS]: return
	var who: Array = folk.map(func(x): return x if x is Sim.P else s.players.get(x)).filter(func(p): return p != null)
	if who.is_empty(): who = _court(k)
	for p: Sim.P in _court(k): if not p in who: who.append(p)
	k.cap = DOWN; k.shut = false
	if s.parts.has("arms") and s.parts.arms.has_method("grant"): for p: Sim.P in who: s.parts.arms.grant(p, K.gifts[k.h])
	if s.parts.has("boons"): s.parts.boons.win(id)   # every time, called for or not
	if k.called: k.called = false; _show(k); return   # a fight that was called for changes nothing else of the keep
	k.fallen = true; k.striker = who[0].name if who else ""
	if not k.given:
		k.given = true; k.trophy = k.striker
		if s.parts.wrath.has_method("captain"): s.parts.wrath.captain(k.h)
		s.stats.captains = s.stats.get("captains", 0) + 1; s.happen("captain", k.striker, [k.h])
	s.toast("%s has fallen" % K.captains[k.h], "good"); k.asking = true; _show(k); _ask(k)

# ---------------------------------------------------------------- the altar
func _key(k: Held) -> String: return "keep_" + k.id
## The crew has a minute. The most voices win, a tie goes to whoever struck last, and silence lets it fall.
func _ask(k: Held) -> void:
	var v: Votes = s.parts.votes; if s.players.is_empty() or v.of(_key(k)): return
	v.ask(_key(k), "%s: shall it fall, or stand?" % K.names[k.h], ["Let it fall", "Let it stand"], s.players.keys(), K.ask, _decided.bind(k.id))
func _decided(result: int, vote: Vote, id: String) -> void:
	var k := _find(id); if k == null or not k.asking: return
	if result < 0: for p: Sim.P in s.players.values(): if p.name == k.striker: result = vote.said.get(p.peer, -1)
	k.asking = false; if result == 1: _stand(k)
	else: _fall(k)
func _fall(k: Held) -> void:
	_sleep(k); k.stands = false; k.own = false; k.shut = false; k.empty = 0.0; _show(k); s.toast("The wall has fallen down flat", "good"); s.fx("keep", s.terrain.at(Keeps.middle(s.terrain, k.id)), [k.h, "fall", 0])
func _stand(k: Held) -> void:
	_sleep(k); k.own = true; k.empty = 0.0; _show(k); s.toast("%s stands, and it is yours" % K.names[k.h], "good")

# ---------------------------------------------------------------- requests
## Near enough to do something there: on their own feet and alive.
func _at(p: Sim.P, at: Vector2, reach: float) -> bool: return _alive(p) and p.on == 0 and s.afoot(p) and p.p2().distance_to(at) < reach + (1.5 if s.trust else 0.0)
## The angel whose bonds they stand by, if its keeper is fallen.
func _angel(p: Sim.P) -> Held:
	if not _on: return null
	for k in list: if k.bars and not k.never and k.stands and not k.angel and k.bars & (1 << plan(k.id).angel) and _at(p, _bed(k), K.bond): return k
	return null
func _bed(k: Held) -> Vector2:
	if not k.bed.is_finite(): k.bed = angel_at(s.terrain, k.id)
	return k.bed
func _beside(p: Sim.P, dt: float) -> void:
	var k := _angel(p); if k == null: _near.erase(p.peer); return
	var had: Array = _near.get(p.peer, [k.id, 0.0]); _near[p.peer] = [k.id, (had[1] if had[0] == k.id else 0.0) + dt]
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act not in ["bond", "casket", "altar"]: return false
	var k := _find(a[0]) if a else null; if k == null or not _alive(p): return true
	match act:
		"bond":
			if _angel(p) != k:
				if not k.angel and k.stands and _at(p, angel_at(s.terrain, k.id), K.bond): s.toast("Defeat its keeper first", "bad", p.peer)
			elif _near.get(p.peer, ["", 0.0])[0] == k.id and _near[p.peer][1] >= K.hold - 0.5:   # half a second for the line
				k.angel = true; _near.erase(p.peer); _show(k); s.toast("%s freed the angel" % p.name, "good"); if s.parts.has("angels") and s.parts.angels.has_method("freed"): s.parts.angels.freed(k.id, p)
		"casket": if a.size() > 1 and a[1] is int and k.stands: _casket(p, k, a[1])
		"altar": if a.size() > 1 and a[1] is String and _at(p, altar_at(s.terrain, k.id), K.altar): _altar(p, k, a[1])
	return true
## Three in a keep, each once: spoils, parts, and in one of them the pattern of a weapon. n: the chamber it stands in.
func _casket(p: Sim.P, k: Held, n: int) -> void:
	var l: Array = plan(k.id).caskets
	for i in l.size():
		if l[i][0] != n or not _at(p, spot(s.terrain, k.id, l[i][1]), K.casket): continue
		if k.caskets & (1 << n): return
		if not cleared(k, n) and not k.own and not k.fallen: s.toast("Sealed until the chamber is cleared", "bad", p.peer); return
		k.caskets |= 1 << n; var kind := posmod(i + s.seed + k.h, 3); var got: Dictionary = (K.parts[k.h] if kind == 1 else K.spoils).duplicate()
		# the pattern of a weapon, once the armoury is here to take it. Until then, and if it asks for something else, more spoils
		if kind == 2 and s.parts.has("arms") and s.parts.arms.has_method("pattern") and s.parts.arms.get_method_argument_count("pattern") == 1: s.parts.arms.pattern(k.id); got = {}
		for x in got: got[x] = roundi(got[x] * float(s.crew_def().reserve))
		s.refund(got); s.toast("%s opened a casket%s" % [p.name, ": " + ", ".join(got.keys().map(func(x): return "%s %s" % [Data.fmt(got[x]), Data.ITEMS[x].name.to_lower()])) if got else ""], "good"); s.fx("keep", s.terrain.at(spot(s.terrain, k.id, l[i][1])), [k.h, "casket", n]); return
func _altar(p: Sim.P, k: Held, what: String) -> void:
	if k.asking:
		var v: Vote = s.parts.votes.of(_key(k)); if v and what in ["fall", "stand"]: v.cast(p.peer, ["fall", "stand"].find(what))
		return
	if not k.fallen or k.cap != DOWN: return
	match what:
		"call":
			if not s.parts.has("captains") or not Data.CAPTAINS.has(k.id): return
			var seals := Boons.price(s.parts.boons.wins(k.id) if s.parts.has("boons") else 0)
			var cost := {seal = seals}; if s.lacks(p, cost): return
			s.pay(cost); k.paid = seals; k.called = true; _call(k); if k.stands: k.shut = true
			_show(k)
		"fall":
			if k.own:
				if _built(k, false): s.toast("Take down what is built here first", "bad", p.peer)
				else: _fall(k)

# ---------------------------------------------------------------- told and kept
func _mask(k: Held, f: Callable) -> int:
	var m := 0; for c: int in plan(k.id).chambers: if f.call(c): m |= 1 << c
	return m
func state() -> Dictionary:
	if not _on: return {}
	var l := []
	for k in list:
		if k.never: continue
		var rooms: Array = plan(k.id).chambers
		l.append([k.h, _flags(k), _mask(k, func(c): return k.band.has(c)), _mask(k, func(c): return cleared(k, c)), k.caskets, rooms.reduce(func(n, c): return n + _living(k, c), 0) if k.stands and not k.own else 0, k.cap])
	return {k = l} if l else {}
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary:
	var d := {}
	for k in list:
		if not k.stood and not k.never: continue
		var who := k.living.duplicate(true)
		for c: int in k.band: who[c] = (s.parts.wrath.of_band(k.band[c]).map(func(e): return "keeper" if e.id == k.keeper.get(c, 0) else e.sub) if k.band[c] else []) + k.inside[c]
		d[k.id] = {never = k.never, stands = k.stands, own = k.own, fallen = k.fallen, angel = k.angel, bars = k.bars, living = who, caskets = k.caskets, met = k.met, away = k.away, empty = k.empty, given = k.given, trophy = k.trophy, asking = k.asking, striker = k.striker, called = k.called, paid = k.paid}
	return d
func take(d: Dictionary) -> void:
	for k in list: _sleep(k); for r in k.rows: s.fac.keep_out.erase(r)
	list.clear(); _near.clear(); _prev.clear(); _on = false; _fill()
	var num := func(x: Variant, lo: float, hi: float, other: float) -> float: return clampf(x, lo, hi) if (x is float or x is int) and is_finite(x) else other
	var yes := func(x: Variant) -> bool: return x is bool and x
	for k in list:
		var r: Variant = d.get(k.id); if not r is Dictionary: continue
		k.never = yes.call(r.get("never")); k.stood = not k.never; k.own = yes.call(r.get("own")); k.fallen = yes.call(r.get("fallen")) or k.own
		k.stands = k.stood and (not k.fallen or k.own or yes.call(r.get("stands")))
		k.angel = yes.call(r.get("angel")); k.bars = int(num.call(r.get("bars"), 0, 3, 0)); k.caskets = int(num.call(r.get("caskets"), 0, 4095, 0)); k.met = int(num.call(r.get("met"), 1, Data.MAX_PLAYERS, 1))
		k.away = num.call(r.get("away"), 0, K.refill, 0); k.empty = num.call(r.get("empty"), 0, K.rise, 0); k.given = yes.call(r.get("given")) or k.fallen
		k.trophy = r.trophy if r.get("trophy") is String else ""; k.striker = r.striker if r.get("striker") is String else ""; k.asking = yes.call(r.get("asking")) and k.fallen and k.stands and not k.own
		k.cap = DOWN if k.fallen else SLEEPS
		if yes.call(r.get("called")) and k.fallen: s.refund({seal = int(num.call(r.get("paid"), 0, Boons.price(Boons.MOST), K.seals))})   # a fight that the save cut short costs nothing. Until 0.6 it was always `seals`
		if r.get("living") is Dictionary:
			for c in r.living:
				if c is int and c in plan(k.id).chambers and r.living[c] is Array: k.living[c] = r.living[c].filter(func(e): return e is String and (e == "keeper" or Data.ENEMIES.has(e))).slice(0, Data.WRATH.awake)
	_look()
	for k in list: _show(k)
