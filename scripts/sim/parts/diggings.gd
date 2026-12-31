class_name Diggings extends Part
## Manna works: where a house digs and refines, outside its walls, at the edge of each field whose rock it holds. A thing among the enemies with guards
## round it. Broken it pays what it has stored, the house takes no share of that field and raids are smaller, until it is mended.
## Asleep it is a few numbers, as a camp of `Strongholds` is. Host and clients read the same `places`. The numbers are in Data.DIGGINGS.

const D := Data.DIGGINGS
const H := Data.HELD

## present: it stands or lies broken there. broken, mends: it lies, and so many seconds at least. stored: 0 to 1 of its store. hp: share. guards: who of them lives,
## sorts of ENEMIES, null: all. id: of the thing, 0 asleep. band, inside, met, alert, calm, gone: as in `Strongholds.Camp`. seen_hp: to notice a blow. row: its keep_out.
class Works:
	var q: Dictionary; var present := false; var broken := false; var mends := 0.0; var stored := 1.0; var hp := 1.0; var guards: Variant = null
	var id := 0; var band := 0; var inside := []; var met := 0; var alert := false; var calm := 0.0; var gone := 0.0; var seen_hp := 0.0; var row := []
var list: Array[Works] = []
var _on := false

# ---------------------------------------------------------------- where, the same on every machine
static var _known := {}
## [{field, house, at, yaw}], one for each of `D.fields`: on rock, dry, as even as it gets, towards the field but beside the way there, away from ore.
static func places(ter: Terrain) -> Array:
	if _known.has(ter.seed): return _known[ter.seed]
	var l := []
	for f: int in D.fields:
		var o: Vector2 = ter.outposts[f]; var to := (Data.erg_center(f) - o).angle(); var best := Vector2.ZERO; var least := INF
		for r in range(int(D.near.x), int(D.near.y) + 1):
			for i in 55: for side: float in [1.0, -1.0]:
				var off: float = D.turn + i * 0.05; var c: Vector2 = o + Vector2.from_angle(to + off * side) * r; var bad := off * 0.25 + (r - D.near.x) * 0.02
				if bad >= least: continue
				for q: Dictionary in ter.ores: if q.pos.distance_to(c) < D.level + q.r: bad += 100.0
				bad += _rough(ter, c, least - bad)
				if bad < least: least = bad; best = c
		var d := Data.erg_center(f) - best; l.append({field = f, house = f % 4, at = best, yaw = atan2(-d.x, -d.y)})
	if _known.size() > 3: _known.clear()
	_known[ter.seed] = l; return l
## How bad the ground is there: how far it goes up and down within `D.level`, and much for every spot that is no dry rock. It only grows, so
## it is not looked at further once it is `most`.
static func _rough(ter: Terrain, c: Vector2, most: float) -> float:
	var lo := INF; var hi := -INF; var bad := 0.0
	for k in 17:
		var p: Vector2 = c + Vector2.from_angle(k * TAU / 8.0) * (D.level if k < 8 else D.level * 0.5 if k < 16 else 0.0); var y := ter.height(p.x, p.y); lo = minf(lo, y); hi = maxf(hi, y)
		if not ter.is_rock(p.x, p.y) or ter.wet(p.x, p.y): bad += 3.0
		if bad + hi - lo >= most: break
	return bad + hi - lo
## How far up and down the ground goes within `D.level` of each, [metres of height, spots of 17 that are no dry rock].
static func uneven(ter: Terrain, at: Vector2) -> Array:
	var lo := INF; var hi := -INF; var off := 0
	for k in 17:
		var p: Vector2 = at + Vector2.from_angle(k * TAU / 8.0) * (D.level if k < 8 else D.level * 0.5 if k < 16 else 0.0); var y := ter.height(p.x, p.y); lo = minf(lo, y); hi = maxf(hi, y); off += int(not ter.is_rock(p.x, p.y) or ter.wet(p.x, p.y))
	return [hi - lo, off]

# ---------------------------------------------------------------- asked by others
## Are the works beside that field (number in Data.ERGS) broken? `fertile` asks it.
func down(field: int) -> bool: return _on and list.any(func(w: Works): return w.q.field == field and w.broken)
## How many works of that house lie broken. `Wrath.might` asks it.
func broken_of(house: int) -> int: return list.filter(func(w: Works): return _on and w.broken and w.q.house == house).size()
## Does a house hold the rock beside its field? The fields of the strongholds, and those of a part `keep` if there is one.
func _held(w: Works) -> bool:
	var k: Part = s.parts.get("keep"); return s.parts.strongholds.holds(w.q.field) or k != null and k.holds(w.q.field)

func _look() -> void:
	if list.is_empty(): for q in places(s.terrain): var w := Works.new(); w.q = q; list.append(w)
	var h: Part = s.parts.strongholds; var may: bool = h.has_method("_may") and h._may(); if may == _on: return   # a test puts its own in their place
	_on = may
	for w in list: _sleep(w); _fence(w)
func _fence(w: Works) -> void:
	s.fac.keep_out.erase(w.row); w.row = []; if not _on or not w.present: return
	if w.q.field in H.fields and w.q.at.distance_to(s.terrain.outposts[w.q.field]) + D.room <= H.build: return   # the stronghold's own says it
	w.row = [w.q.at, D.room, "The manna works of the %s stand here" % Data.HOUSES[w.q.house].name, true]; s.fac.keep_out.append(w.row)
func joined(_p: Sim.P) -> void: _look()
## Did the crew build there before the works came?
func _built(w: Works) -> bool:
	var r := int(D.room / Data.TILE); var m := Vector2i((w.q.at / Data.TILE).floor())
	for y in range(-r, r + 1): for x in range(-r, r + 1): if x * x + y * y <= r * r and s.fac.nat.id_at(m.x + x, m.y + y): return true
	return s.fac.shell.keys().any(func(k): return k.z == 0 and Vector2(k.x - m.x, k.y - m.y).length() <= r)
func _people(at: Vector2, far: float) -> int: return s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and p.p2().distance_to(at) < far).size()

# ---------------------------------------------------------------- it and its guards
## Who guards it when so many people come: about half of a camp of that field. The same for the same world, and with more people the same and some more.
func _crowd(w: Works, n: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, w.q.field, "works"]); var left := Data.raid_size(Data.ERGS[w.q.field].level) * H.size * D.guards * (1.0 + H.crew * maxi(0, n - 1)); var comp: Dictionary = Data.HOUSES[w.q.house].comp; var l := []
	while left > 0.4:
		var may := comp.keys().filter(func(k): return k != "champion" and not (s.raids_won == 0 and Data.ENEMIES[k].shield) and Data.ENEMIES[k].cost <= maxf(1.0, left))
		var x := r.randi_range(1, maxi(1, may.reduce(func(a, k): return a + comp[k], 0))); var pick := "raider"
		for k in may: x -= comp[k]; if x <= 0: pick = k; break
		l.append(pick); left -= Data.ENEMIES[pick].cost
	return l
## Where they stand: round it, on dry rock.
func posts(w: Works) -> Array:
	var l := []
	for i in 40:
		var p: Vector2 = w.q.at + Vector2.from_angle(w.q.yaw + i * 2.399963) * (girth_of() + 3.0 + (i % 3) * 1.6)
		if s.terrain.is_rock(p.x, p.y) and not s.terrain.wet(p.x, p.y) and l.all(func(o): return o.distance_to(p) > 2.2): l.append(p)
	return l if l else [w.q.at]
static func girth_of() -> float: return Data.ENEMIES.works.girth
## Those for whom there was no room yet come out.
func _rise(w: Works) -> void:
	var wr: Wrath = s.parts.wrath; var at := posts(w); var n: int = wr.of_band(w.band).size() if w.band else 0
	while w.inside:
		var k: String = w.inside[0]; var id := wr.muster("hold", w.q.house, w.q.at, Data.ENEMIES[k].cost, {only = k, band = w.band, spread = 0.0, pay = H.pay, leash = Strongholds.STILL}); if id == 0: return
		w.inside.pop_front(); w.band = id; var e: Sim.Ent = s.ents[s.next_ent - 1]; e.post = at[n % at.size()]; e.pos = e.post; var d: Vector2 = e.post - w.q.at; e.yaw = atan2(-d.x, -d.y); n += 1
func _raise(w: Works) -> void:
	var e := s.spawn("enemy", w.q.at, "works"); e.house = w.q.house; e.maxhp = D.hp[w.q.field - 1] * (1.0 + s.level * 0.07) * s.difficulty; e.hp = e.maxhp * w.hp; e.state = "walk"
	e.yaw = w.q.yaw; e.post = e.pos; e.leash = Strongholds.STILL; w.id = e.id; w.seen_hp = e.hp
func _wake(w: Works, n: int) -> void:
	if w.guards == null: w.met = maxi(1, n); w.guards = _crowd(w, w.met)
	w.inside = w.guards.duplicate(); w.alert = false; w.calm = 0.0; _rise(w)
## From here on they are numbers again. Those who fell stay away, wounds do not.
func _sleep(w: Works) -> void:
	var wr: Wrath = s.parts.wrath
	if w.band and wr.bands.has(w.band): _count(w, wr.of_band(w.band)); wr.drop(w.band)
	if w.id: s.ents.erase(w.id)
	w.id = 0; w.band = 0; w.inside = []; w.alert = false; w.calm = 0.0
func _count(w: Works, L: Array) -> void: w.guards = L.map(func(e): return e.sub) + w.inside

func tick(dt: float) -> void:
	_look(); if not _on: return
	for w in list:
		if w.id and not s.ents.has(w.id): w.id = 0   # gone by another hand
		if w.id: var e: Sim.Ent = s.ents[w.id]; w.hp = clampf(e.hp / e.maxhp, 0.0, 1.0)
		if w.band and not s.parts.wrath.bands.has(w.band): w.band = 0; w.inside = []
		var L: Array = s.parts.wrath.of_band(w.band) if w.band else []
		if w.band: _count(w, L)
		if w.id or L: _watch(w, L, dt)
## One who sees somebody calls the others, and so does a blow on the works. See `Strongholds._watch`.
func _watch(w: Works, L: Array, dt: float) -> void:
	var rest := s.resting(); var sees: float = H.rest if rest else H.see; var at: Vector2 = w.q.at
	var folk := s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and s.exposed(p) and not s.parts.dev.unseen.has(p.peer) and p.p2().distance_to(at) < H.leash)
	var seen := folk.any(func(p: Sim.P): var far: float = minf(H.creep, sees) if p.sneak and not w.alert else sees; return L.any(func(e): return e.pos.distance_to(p.p2()) < far))
	var hp: float = L.reduce(func(n, e): return n + e.hp, 0.0) + (s.ents[w.id].hp if w.id else 0.0); seen = seen or hp < w.seen_hp - 0.01 and not folk.is_empty(); w.seen_hp = hp
	if seen: w.alert = true; w.calm = 0.0
	elif w.alert and (folk.is_empty() or rest): w.alert = false
	for e: Sim.Ent in L: e.leash = Strongholds.STILL if not w.alert else H.rest if rest else maxf(1.0, H.leash - e.post.distance_to(at))
	if w.alert or L.any(func(e): return e.pos.distance_to(e.post) > 3.0): w.calm = 0.0; return
	w.calm += dt
	if w.calm >= H.whole: for e: Sim.Ent in L: e.hp = e.maxhp

func second() -> void:
	_look(); if not _on: return
	for w in list:
		if not _held(w):   # the stronghold fell: it goes too, and comes back whole
			if w.present or w.broken: _sleep(w); w.present = false; w.broken = false; w.hp = 1.0; w.mends = 0.0; w.guards = null; _fence(w)
			continue
		var at: Vector2 = w.q.at
		if not w.present:
			if _built(w): continue
			w.present = true; _fence(w)
		elif w.row.is_empty(): _fence(w)
		if w.broken:
			w.mends = maxf(0.0, w.mends - 1.0)
			if w.mends <= 0.0 and _people(at, D.clear) == 0: w.broken = false; w.hp = 1.0; w.stored = 0.0; w.guards = null; _sleep(w)
		else: w.stored = minf(1.0, w.stored + 1.0 / D.fill)
		var n := _people(at, D.wake)
		if (w.id or w.band) and _people(at, D.wake + 20.0) == 0: _sleep(w)
		elif n > 0 and not w.broken:
			if w.id == 0: _raise(w)
			if w.band == 0 and (w.guards == null or w.guards.size() > 0): _wake(w, _people(at, H.near[Strongholds.HOLD]))
			elif w.band:
				var here := _people(at, H.near[Strongholds.HOLD]); if here > w.met and w.guards: var more := _crowd(w, here).slice(_crowd(w, w.met).size()); w.met = here; w.inside.append_array(more); w.guards.append_array(more)
				if w.inside: _rise(w)
		# once everybody has been away for long enough the fallen are replaced, and it is mended
		w.gone = 0.0 if _people(at, H.far) else w.gone + 1.0
		if w.gone >= H.refill and w.band == 0 and w.id == 0 and not w.broken: w.guards = null; w.met = 0; w.hp = 1.0

## Somebody, or something of theirs, broke it: see `Sim.hurt_enemy`. peer 0: nobody can say who.
func broke(e: Sim.Ent, peer: int) -> void:
	for w in list:
		if w.id != e.id or w.broken: continue
		var house: int = w.q.house; var got := {}
		for k: String in D.pay: var n := roundi(D.pay[k][w.q.field - 1] * float(s.crew_def().reserve) * w.stored); if n > 0: got[k] = n
		w.id = 0; w.broken = true; w.mends = D.down; w.stored = 0.0; w.hp = 1.0
		var p: Sim.P = s.players.get(peer); var who: String = p.name if p else ""; var of: String = Data.HOUSES[house].name
		s.refund(got); var what := ", ".join(got.keys().map(func(k): return "%s %s" % [Data.fmt(got[k]), Data.ITEMS[k].name.to_lower()]))
		s.toast(("%s broke the manna works of the %s" % [who, of] if who else "The manna works of the %s are broken" % of) + (": " + what if what else ""), "good")
		s.fx("works_broken", s.terrain.at(w.q.at), w.q.field); s.parts.wrath.deed(house, "works"); s.parts.wrath.anger(house, Data.WRATH.works, {what = "works", at = w.q.at}); s.happen("works", who, [house])
		return

# ---------------------------------------------------------------- told and kept
## at: [field, broken, percent of its health] of every one that stands or lies broken. Where it is, see `places`.
func state() -> Dictionary:
	if not _on: return {}
	var l := list.filter(func(w: Works): return w.present).map(func(w: Works): return [w.q.field, int(w.broken), ceili(w.hp * 100.0)])
	return {at = l} if l else {}
func keep() -> Dictionary:
	var d := {}
	for w in list: if w.broken or w.stored < 1.0 or w.hp < 1.0 or w.guards != null: d[w.q.field] = [w.broken, w.mends, w.stored, w.hp, w.guards]
	return {at = d} if d else {}
func take(d: Dictionary) -> void:
	for w in list: _sleep(w); s.fac.keep_out.erase(w.row)
	list.clear(); _on = false; var at: Dictionary = d.at if d.get("at") is Dictionary else {}
	var num := func(x: Variant, most: float, other: float) -> float: return clampf(x, 0.0, most) if (x is float or x is int) and is_finite(x) else other
	for q in places(s.terrain):
		var w := Works.new(); w.q = q; list.append(w); var r: Variant = at.get(q.field); if not r is Array or r.size() < 5 or not r[0] is bool: continue
		w.broken = r[0]; w.present = w.broken; w.mends = num.call(r[1], D.down, D.down) if w.broken else 0.0; w.stored = num.call(r[2], 1.0, 1.0); w.hp = num.call(r[3], 1.0, 1.0)
		if w.hp <= 0.0: w.hp = 1.0
		w.guards = r[4].filter(func(k): return k is String and Data.ENEMIES.has(k) and k != "works").slice(0, Data.WRATH.awake) if r[4] is Array else null
	_look()
