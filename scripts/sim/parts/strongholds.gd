class_name Strongholds extends Part
## Ground that somebody else holds: squatters on the four outer veins of the plateau, a house on the rock beside each of the fields 1 to 3. Nobody
## builds near a banner that stands. Whoever fells them all and cuts it has the ground, for as long as anything of theirs stands there.
## A garrison is a few numbers until somebody comes near, then a band of kind "hold", see Wrath. And what fallen enemies leave behind lies here.
## A house's stronghold is a fortress: what stands there is in `Forts`, its walls stop the raiders through `fort`, and its numbers are Data.HELD.fort.
## Host and clients read the same static functions, so what stands in a camp is never sent. The numbers are in Data.HELD.

const H := Data.HELD
const F := Data.HELD.fort
const SQUATTERS := 0; const HOLD := 1; const KEEP := 2   ## kinds. The rocks of the fields 4 to 7 get keeps, ids 7 to 10. Until then they are free
const STILL := 0.1                 ## metres of leash of whoever has seen nobody: they keep their post, whoever is out there
## Metres from the middle of a model in which nothing else stands.
const ROOM := {banner = 1.0, campfire = 1.4, tent_big = 4.2, tent_small = 3.0, stakes = 1.9, rack = 1.7, bales = 1.7}

## What is only known here. free: 0 held or broken by hand, 1 settled before anybody was driven out, so there is nothing to see, 2 the same and for good.
## left: who of the garrison lives, sorts of ENEMIES, null: all, and nobody has counted them yet. inside: those of them for whom there was no room yet.
class Camp:
	var q: Dictionary; var broken := false; var free := 0; var ever := false; var left: Variant = null; var met := 0
	var band := 0; var inside := []; var alert := false; var calm := 0.0; var gone := 0.0; var empty := 0.0; var by := 0; var row := []; var hp := 0.0
## What you walk around: x and z in the model, and metres around that. Tents and stakes are cloth and wood in a row, so a few circles each. Players go by
## the circles (the feature), raiders by one capsule from the first circle to the last (`past`): convex, so that whoever follows its side comes round.
const ROUND := {banner = [Vector3(0, 0, 0.35)], campfire = [Vector3(0, 0, 0.75)], tent_big = [Vector3(-1.9, 0.1, 1.35), Vector3(0, 0.2, 1.6), Vector3(1.9, 0.1, 1.35)], tent_small = [Vector3(0, -0.6, 1.1), Vector3(0, 0.6, 1.1)],
	stakes = [Vector3(-1.6, -0.3, 0.45), Vector3(-0.8, -0.3, 0.45), Vector3(0, -0.3, 0.45), Vector3(0.8, -0.3, 0.45), Vector3(1.6, -0.3, 0.45)], rack = [Vector3(-0.7, 0, 0.5), Vector3(0.7, 0, 0.5)], bales = [Vector3(0, 0, 1.2)]}
const BODY := 0.35                 ## metres: half a raider
var list: Array[Camp] = []
var fort := NativeFort.new()       ## the walls of the fortresses that stand, asked by the raiders
var _way := {}                     ## id of a raider -> [side he goes round by: -1 or 1, where he last headed, when]
var spoils := {}                   ## id -> [number in LEFT, place, seconds until it is gone]
var _next := 1; var _turn := 0; var awake := false; var _near := {}; var _rng := RandomNumberGenerator.new()   ## _near: peer -> [id, seconds beside its banner while nobody defends it]
static var LEFT: Array = H.leaves.values()   ## the five things, by the number that is sent

# ---------------------------------------------------------------- where, the same on every machine
static var _known := {}
## [{id, kind, field, house, at, vein}]. at: where the banner stands. Squatters wear the colours of a house and answer to none.
static func places(ter: Terrain) -> Array:
	if _known.has(ter.seed): return _known[ter.seed]
	var l := []; var tops := ter.ores.filter(func(o): return not Data.apart(o.pos.x)); var veins := tops.slice(0, tops.size() - 2 * (ter.outposts.size() - 1)); var free := {}
	for k in H.free: var of := veins.filter(func(o): return o.item == k); of.sort_custom(func(a, b): return a.pos.length() < b.pos.length()); for o in of.slice(0, H.free[k]): free[o.pos] = true
	veins = veins.filter(func(o): return not free.has(o.pos)); veins.sort_custom(func(a, b): return a.pos.length() < b.pos.length())
	for i in veins.size(): l.append({id = i, kind = SQUATTERS, field = 0, house = i % 4, at = _beside(ter, veins[i].pos, free.keys()), vein = veins[i].pos})
	for f in H.fields: l.append({id = H.squat.size() + f - 1, kind = HOLD, field = f, house = f % 4, at = ter.outposts[f], vein = ter.outposts[f]})
	if _known.size() > 3: _known.clear()
	_known[ter.seed] = l; return l
## Next to a vein, rather on the side away from home, where the rock is even. Not within sight of a house, and off the veins that are free.
static func _beside(ter: Terrain, vein: Vector2, open: Array) -> Vector2:
	var best := vein + vein.normalized() * 13.0; var least := INF
	for r: float in [12.0, 14.0, 16.0]: for i in 15:
		@warning_ignore("integer_division")
		var c := vein + vein.normalized().rotated((i + 1) / 2 * (0.25 if i % 2 else -0.25)) * r; var lo := INF; var hi := -INF; var bad := i * 0.03 + (r - 12.0) * 0.04
		for q: Vector2 in ter.outposts.slice(1): bad += maxf(0.0, 46.0 - q.distance_to(c)) * 0.3
		for q: Vector2 in open: bad += maxf(0.0, H.build + 7.0 - q.distance_to(c)) * 0.3
		for k in 17: var o := c + Vector2.from_angle(k * TAU / 8.0) * (9.0 if k < 8 else 5.0 if k < 16 else 0.0); var y := ter.bed_height(o.x, o.y); lo = minf(lo, y); hi = maxf(hi, y); bad += 9.0 * float(not ter.is_rock(o.x, o.y) or ter.wet(o.x, o.y))
		bad += hi - lo; if bad < least: least = bad; best = c
	return best
static func place(ter: Terrain, camp_id: int) -> Dictionary:
	for q in places(ter): if q.id == camp_id: return q
	return {}
static func _facing(d: Vector2) -> float: return atan2(-d.x, -d.y)
## What stands in a camp: [[model of assets/models/camps, place in the world, heading], ...], the banner first. A heading is that of everything here:
## the way in of a tent and the points of the stakes look to -z of the model.
static func camp(ter: Terrain, camp_id: int) -> Array:
	var q := place(ter, camp_id); if q.is_empty(): return []
	var c: Vector2 = q.at; var front: Vector2 = (Data.erg_center(q.field) if q.kind != SQUATTERS else Vector2.ZERO) - c; if q.kind == HOLD: return [["banner", c, _facing(front)]]   # the rest is the fortress
	var a := front.angle(); var fire := c + front.normalized() * 3.6; var l := [["banner", c, _facing(front)], ["campfire", fire, 0.0]]
	var put := func(m: String, turn: float, r: float, look: int) -> void:   # as near to that side as there is room. look: 1 to the fire, -1 away from the banner
		for i in 25:
			@warning_ignore("integer_division")
			var p := c + Vector2.from_angle(a + turn + (i + 1) / 2 * (0.13 if i % 2 else -0.13)) * r; if not _clear(ter, l, p, ROOM[m]): continue
			l.append([m, p, _facing(fire - p if look > 0 else p - c)]); return
	if q.kind == SQUATTERS:
		for t in [2.6, -2.6].slice(0, 1 if camp_id == 0 else 2): put.call("tent_small", t, 6.4, 1)
		put.call("bales", 1.5, 4.4, 1); if camp_id: put.call("stakes", 0.8, 9.5, -1)
		return l
	put.call("tent_big", PI, 7.0, 1); for t in [2.0, -2.0, 1.2].slice(0, mini(3, 1 + q.field)): put.call("tent_small", t, 8.0, 1)
	put.call("rack", -1.0, 6.0, 1); put.call("bales", 1.7, 4.6, 1); put.call("bales", -2.5, 11.0, 1)
	for i in 19: var turn := 0.62 + i * (TAU - 1.24) / 18.0; var p := c + Vector2.from_angle(a + turn) * 14.5; if (i + 1) % 7 and _clear(ter, l, p, ROOM.stakes): l.append(["stakes", p, _facing(p - c)])   # open towards the field, and with two gaps for whoever comes on tiptoe
	return l
static func _clear(ter: Terrain, l: Array, p: Vector2, r: float) -> bool:
	return ter.is_rock(p.x, p.y) and not ter.wet(p.x, p.y) and l.all(func(o): return o[1].distance_to(p) >= r + ROOM[o[0]]) and ter.ores.all(func(o): return o.pos.distance_to(p) >= r + o.r - 1.0)
## Where they stand, as many as there is room for: those by the stakes first, who see somebody coming.
static func posts(ter: Terrain, camp_id: int) -> Array:
	var q := place(ter, camp_id); var l := camp(ter, camp_id); var r := []; if q.is_empty(): return r
	if q.kind == HOLD: return Forts.posts(q.house).map(func(p: Vector2) -> Vector2: return Forts.out(ter, q.field, p))
	for far: float in ([11.5, 6.0, 8.8, 4.2] if q.kind else [7.6, 4.6]): for i in 9:
		var p: Vector2 = q.at + Vector2.from_angle(i * 2.399963 + far) * far; if _clear(ter, l, p, 0.5) and r.all(func(o): return o.distance_to(p) > 2.2): r.append(p)
	return r
## A row for `Factory.keep_out`, on both sides. Round, unlike the others.
static func bar(kind: int, house: int, at: Vector2) -> Array: return [at, F.build if kind == HOLD else H.build, "Squatters hold this ground" if kind == SQUATTERS else "The %s holds this ground" % Data.HOUSES[house].name, true]

# ---------------------------------------------------------------- walked around by raiders
static var _caps := {}
## [[from, to, radius], ...] of what is seen standing in a camp. Of a house's stronghold that is the banner only, the rest is another feature's.
static func caps(ter: Terrain, camp_id: int) -> Array:
	var key := Vector2i(ter.seed, camp_id); if _caps.has(key): return _caps[key]
	var l := []; var kind: int = place(ter, camp_id).get("kind", SQUATTERS)
	for m: Array in camp(ter, camp_id):
		if kind != SQUATTERS and m[0] != "banner": continue
		var c: Array = ROUND.get(m[0], []); if c.is_empty(): continue
		var x := Transform3D(Basis(Vector3.UP, m[2]), Vector3(m[1].x, 0, m[1].y)); var a := x * Vector3(c[0].x, 0, c[0].y); var b := x * Vector3(c[-1].x, 0, c[-1].y); var r := 0.0
		for q: Vector3 in c: r = maxf(r, q.z)
		l.append([Vector2(a.x, a.z), Vector2(b.x, b.z), r])
	if _caps.size() > 40: _caps.clear()
	_caps[key] = l; return l
## [metres a body at p is inside the deepest of them, the way out of that one]
static func deep(l: Array, p: Vector2) -> Array:
	var most := -INF; var out := Vector2.RIGHT
	for q: Array in l:
		var d := p - Geometry2D.get_closest_point_to_segment(p, q[0], q[1]); var n := d.length(); if q[2] + BODY - n > most: most = q[2] + BODY - n; out = d / n if n > 0.01 else Vector2.RIGHT
	return [most, out]
## Where a raider comes to who wants to go from there to there. Whoever walks into something feels along it with one hand, always the same one, until the
## way he wants is open: so he comes round a tent and out of the corner between two stakes, and never steps to and fro.
func past(e: Sim.Ent, from: Vector2, to: Vector2) -> Vector2:
	if not awake or from == to: return to
	for h in list:
		if h.broken or h.q.at.distance_squared_to(from) > 330.0: continue
		var l := caps(s.terrain, h.q.id); var step := from.distance_to(to); var here := deep(l, from)
		if here[0] > 0.02: return from + here[1] * minf(step, here[0])   # set down inside: out first
		var want := (to - from) / step; var had: Array = _way.get(e.id, []); if had and s.time - had[2] > 1.5: had = []
		if deep(l, to)[0] <= 0.0:
			if had: had[1] = want
			return to
		var side: float; var head: Vector2
		if had: side = had[0]; head = had[1]
		else:   # the smaller turn, and head on by who he is
			head = want; var first := 1.0 if e.id % 2 else -1.0; side = first
			for i in 18:   # +, -, a little more +, ...
				@warning_ignore("integer_division")
				var k := (i / 2 + 1) * 0.35 * (-first if i % 2 else first); if deep(l, from + want.rotated(k) * step)[0] <= 0.0: side = signf(k); break
		var turn := head.rotated(-side * 1.75)
		for i in 18:
			var d := turn.rotated(side * i * TAU / 18.0); if deep(l, from + d * step)[0] > 0.0: continue
			if _way.size() > 200: _way.clear()
			_way[e.id] = [side, d, s.time]; return from + d * step
		return from
	return to

# ---------------------------------------------------------------- asked by others
## How many strongholds of that house are broken now, and still held by the crew. Squatters are nobody's.
func held_from(house: int) -> int: return list.filter(func(h: Camp): return h.q.kind != SQUATTERS and h.q.house == house and h.broken and h.free == 0).size()
## Does a house hold the rock beside that field (number in Data.ERGS)? `fertile` asks it once a second.
func holds(field: int) -> bool: return awake and list.any(func(h: Camp): return h.q.kind != SQUATTERS and h.q.field == field and not h.broken)
## Was this place ever taken by hand? What one learns there is learnt once.
func won(camp_id: int) -> bool: return list.any(func(h: Camp): return h.q.id == camp_id and h.ever)
## Does a banner stand within so many metres?
func near(p: Vector2, far: float) -> bool: return list.any(func(h: Camp): return not h.broken and h.q.at.distance_to(p) < far)
## Does no wall of a fortress stand between the two?
func sees(from: Vector2, to: Vector2) -> bool: return fort.sees(from, to)
## Where to walk now to get from one to the other: `to` itself unless a wall of a fortress is in the way.
func way(from: Vector2, to: Vector2) -> Vector2:
	var q := fort.way(from, to); return q if q == to or q.distance_to(from) > 2.0 else from + (q - from).normalized() * 2.0
## One of a garrison that has seen nobody. They are no danger to anybody who stays away.
static func idle(e: Sim.Ent) -> bool: return e.leash > 0.0 and e.leash <= STILL
## One that sits in its camp, whether it fights there or not. Watchmen leave them alone.
static func home(e: Sim.Ent) -> bool: return e.leash > 0.0 and e.pos.distance_to(e.post) < H.see
## Not under *Swords into plowshares*, not in the flood, nor in a world to which nobody comes at all, see `never` in Data.WRATH.
func may_raid() -> bool: return s.promise().get("mods", {}).get("raids", 1.0) > 0.0 and not s.ending() and s.raid_t <= Data.WRATH.never
func _look() -> void:
	if may_raid() == awake: return
	awake = not awake
	if awake:
		if list.is_empty(): for q in places(s.terrain): var h := Camp.new(); h.q = q; list.append(h)
		_rng.seed = s.seed * 31 + 7
	else: spoils.clear()
	for h in list: _sleep(h); fence(h)
	if s.parts.has("diggings"): s.parts.diggings.look()   # what they hold goes and comes with them
func fence(h: Camp) -> void:
	s.fac.keep_out.erase(h.row); h.row = []; if awake and not h.broken: h.row = bar(h.q.kind, h.q.house, h.q.at); s.fac.keep_out.append(h.row)
	if h.q.kind != HOLD: return
	if not _planned: _planned = true; var p := Forts.plans(); s.terrain.fort = fort; for n in p: fort.plan(n, p[n])
	if awake and not h.broken and s.parts.has("visions") and s.parts.visions.gap(h.q.field): fort.plan(0, Forts.broken(h.q.house)); fort.put(h.q.id, 0, h.q.at, Forts.heading(s.terrain, h.q.field), F.leash)
	elif awake and not h.broken: fort.put(h.q.id, h.q.house, h.q.at, Forts.heading(s.terrain, h.q.field), F.leash)
	else: fort.drop_(h.q.id)
var _planned := false
func joined(_p: Sim.P) -> void: _look()
func left(p: Sim.P) -> void: _near.erase(p.peer)

# ---------------------------------------------------------------- the garrison
## Who is there when so many people come. The same for the same place as long as it is not broken, and with more people the same and some more.
## A fortress has a number of guards, not a budget, and the higher its field or your rank, the more of them are of the house's own kinds and not plain raiders.
func _crowd(h: Camp, n: int) -> Array:
	var q := h.q; var more: float = 1.0 + H.crew * maxi(0, n - 1); var l := []
	if q.kind == SQUATTERS: l.resize(roundi(H.squat[q.id] * more)); l.fill("raider"); return l
	var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, q.id, h.ever]); var comp: Dictionary = Data.HOUSES[q.house].comp
	if q.kind == HOLD:
		var own := clampf(maxi(Data.ERGS[q.field].level, s.level) / F.own_ranks, F.own_least, F.own_most); var may := comp.keys().filter(func(k): return not (s.raids_won == 0 and Data.ENEMIES[k].shield))
		var share := may.map(func(k): return comp[k] * (1.0 if k == "raider" else own)); var sum: float = share.reduce(func(a, v): return a + v, 0.0)
		while l.size() < mini(F.most, roundi(F.garrison * more)):
			var x := r.randf() * sum; var i := 0
			while i < may.size() - 1 and x > share[i]: x -= share[i]; i += 1
			l.append(may[i])
		return l
	var left_ := Data.raid_size(Data.ERGS[q.field].level) * H.size * more
	while left_ > H.spent:   # who is left out goes by the same rules as in `Wrath.muster`, which would send others in their place
		var may := comp.keys().filter(func(k): return not (k == "champion" and (s.level < H.champion_rank or left_ < H.champion_budget) or s.raids_won == 0 and Data.ENEMIES[k].shield or Data.ENEMIES[k].cost > maxf(1.0, left_))); var x := r.randi_range(1, maxi(1, may.reduce(func(a, k): return a + comp[k], 0))); var pick := "raider"
		for k in may: x -= comp[k]; if x <= 0: pick = k; break
		l.append(pick); left_ -= Data.ENEMIES[pick].cost
	while l.size() < H.least: l.append("raider")
	return l
func _living(h: Camp) -> int: return 0 if h.broken else h.left.size() if h.left != null else _crowd(h, 1).size()
func _people(at: Vector2, far: float) -> int: return s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and p.p2().distance_to(at) < far).size() + s.parts.watchmen.counted(at, far)
func _counted(h: Camp) -> int: return _people(h.q.at, F.near if h.q.kind == HOLD else H.near[h.q.kind])
func _wake(h: Camp) -> void:
	if h.left == null: h.met = maxi(1, _counted(h)); h.left = _crowd(h, h.met)
	h.inside = h.left.duplicate(); h.alert = false; h.calm = 0.0; _rise(h, false)
## Those for whom there was no room come out, too. late: somebody may be looking, so they come out of a tent, or in a fortress stand at a post nobody sees.
func _rise(h: Camp, late: bool) -> void:
	var w: Wrath = s.parts.wrath; var at := posts(s.terrain, h.q.id); var tents := camp(s.terrain, h.q.id).filter(func(m): return m[0].begins_with("tent")); var n: int = w.of_band(h.band).size() if h.band else 0
	while h.inside:
		var k: String = h.inside[0]; var eid := w.muster("hold", h.q.house, h.q.at, Data.ENEMIES[k].cost, {only = k, band = h.band, spread = 0.0, pay = H.pay, leash = STILL}); if eid == 0: return
		h.inside.pop_front(); h.band = eid; var e: Sim.Ent = s.ents[s.next_ent - 1]; e.post = _post(h, e, at, late) if h.q.kind == HOLD else at[n % at.size()] if at else h.q.at; e.pos = _mouth(tents[n % tents.size()]) if late and tents else e.post; e.yaw = _facing(e.post - h.q.at); n += 1
## A free post of a fortress for one of its guards. In the House of Pison archers have the posts at the feet of the towers, the last four, and the others leave them
## free. late: rather one that nobody is looking at, else the farthest from everybody.
func _post(h: Camp, who: Sim.Ent, at: Array, late: bool) -> Vector2:
	var taken: Array = s.parts.wrath.of_band(h.band).filter(func(e): return e != who).map(func(e): return e.post); var order := range(at.size())
	if h.q.house == 2: var last := range(at.size() - 4, at.size()); var rest := range(at.size() - 4); order = last + rest if Data.ENEMIES[who.sub].range > Data.SHOT_FROM else rest + last
	var free := order.filter(func(i): return not at[i] in taken).map(func(i): return at[i]); if free.is_empty(): return at[taken.size() % at.size()]
	if not late: return free[0]
	var folk := s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0)
	for q: Vector2 in free: if folk.all(func(p: Sim.P): var d: Vector2 = q - p.p2(); return d.length() > F.unseen and (not sees(p.p2(), q) or d.normalized().dot(Vector2(-sin(p.look), -cos(p.look))) < F.view)): return q
	var far := func(q: Vector2) -> float: return folk.reduce(func(m, p): return minf(m, q.distance_to(p.p2())), INF)
	free.sort_custom(func(a, b): return far.call(a) > far.call(b)); return free[0]
## Before the way in of a tent, which looks to -z of its model.
static func _mouth(m: Array) -> Vector2: return m[1] + Vector2(-sin(m[2]), -cos(m[2])) * 2.3
## From here on they are numbers again. Those who fell stay away, wounds do not.
func _sleep(h: Camp) -> void:
	if h.band and s.parts.wrath.bands.has(h.band): _count(h, s.parts.wrath.of_band(h.band)); s.parts.wrath.drop(h.band)
	h.band = 0; h.inside = []; h.alert = false; h.calm = 0.0; h.hp = 0.0
func _count(h: Camp, L: Array) -> void: h.left = L.map(func(e): return e.sub) + h.inside

func tick(dt: float) -> void:
	_look(); if not awake: return
	if spoils: _pick(dt)
	for h in list:
		if h.band == 0: continue
		if not s.parts.wrath.bands.has(h.band): h.band = 0; h.inside = []; continue   # sent home by something else
		var L: Array = s.parts.wrath.of_band(h.band); _count(h, L); _watch(h, L, dt)
	for p: Sim.P in s.players.values(): _beside_banner(p, dt)
## One who sees somebody calls all the others. Whoever comes on tiptoe is seen late. On the day of rest they sit by their fire.
func _watch(h: Camp, L: Array, dt: float) -> void:
	var rest := s.resting(); var view: float = H.rest if rest else H.see; var folk := s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and s.exposed(p) and not s.parts.dev.unseen.has(p.peer) and p.p2().distance_to(h.q.at) < H.leash)
	var seen := folk.any(func(p: Sim.P): return L.any(func(e): return e.pos.distance_to(p.p2()) < (minf(H.creep, view) if p.sneak and not h.alert else view) and fort.sees(e.pos, p.p2())))
	var hp: float = L.reduce(func(n, e): return n + e.hp, 0.0); seen = seen or hp < h.hp - 0.01 and not folk.is_empty(); h.hp = hp   # struck from out of sight
	if seen: h.alert = true; h.calm = 0.0
	elif h.alert and (folk.is_empty() or rest): h.alert = false
	for e: Sim.Ent in L: e.leash = STILL if not h.alert else H.rest if rest else F.leash if h.q.kind == HOLD else maxf(1.0, H.leash - e.post.distance_to(h.q.at))
	if h.alert or L.any(func(e): return e.pos.distance_to(e.post) > H.post): h.calm = 0.0; return
	h.calm += dt; for e: Sim.Ent in L: e.yaw = rotate_toward(e.yaw, _facing(e.post - h.q.at), dt * H.turn)
	if h.calm >= H.whole: for e: Sim.Ent in L: e.hp = e.maxhp
func second() -> void:
	if not awake: return
	_turn += 1
	for i in list.size():
		var h := list[i]; var due := _turn % list.size() == i   # looking for buildings takes a while, so one place a second
		if h.free == 2: continue
		if h.broken:
			if not due: continue
			h.empty = 0.0 if _stands(h) else h.empty + list.size()
			if h.empty >= H.back and _people(h.q.at, H.far) == 0 and not (s.parts.caravan.at.is_finite() and s.parts.caravan.at.distance_to(h.q.at) < H.merchants): _retake(h)
			continue
		if due and _stands(h, F.build if h.q.kind == HOLD else H.build): _sleep(h); h.broken = true; h.free = 1; h.empty = 0.0; fence(h); continue   # nobody holds what is built on already
		# no garrison keeps a raid from finding room among those who can be awake
		var wake: float = (F.wake if h.q.kind == HOLD else H.wake[h.q.kind]) * (H.raid_wake if s.raid and not h.alert else 1.0)
		if h.band and _people(h.q.at, wake + H.sleep) == 0: _sleep(h)
		elif h.band == 0 and _people(h.q.at, wake) > 0 and (h.left == null or h.left.size() > 0): _wake(h)
		elif h.band:
			var n := _counted(h); if n > h.met and h.left: var more := _crowd(h, n).slice(_crowd(h, h.met).size()); h.met = n; h.inside.append_array(more); h.left.append_array(more)
			if h.inside: _rise(h, true)
		# the fallen are replaced once everybody has been away for long enough
		h.gone = 0.0 if _people(h.q.at, H.far) else h.gone + 1.0; if h.gone >= H.refill and h.band == 0: h.left = null; h.met = 0
func _retake(h: Camp) -> void:
	h.broken = false; h.free = 0; h.left = null; h.met = 0; h.empty = 0.0; h.by = 0; fence(h)
	s.toast("Squatters are back on their vein" if h.q.kind == SQUATTERS else "The %s has taken back the rock by the %s" % [Data.HOUSES[h.q.house].name, Data.ERGS[h.q.field].name], "bad"); if h.q.kind != SQUATTERS: s.parts.wrath.regained(h.q.house); s.happen("retaken", "", [h.q.house])
## Does anything stand there that somebody has built, so near? What was found last is asked first. A fortress leaves less free than the camp it was, so
## whoever built in between keeps the place: only a fortress that stands asks no farther than it keeps free.
func _stands(h: Camp, far: float = H.build) -> bool:
	var b: Factory.B = s.fac.all.get(h.by); var c: Vector2 = h.q.at; if b and b.center().distance_to(c) < far: return true
	var r := int(far / Data.TILE); var m := Vector2i((c / Data.TILE).floor())
	var bid := s.fac.nat.first_in(m.x, m.y, r); if bid: h.by = bid; return true
	for k in s.fac.shell: if k.z == 0 and Vector2(k.x - m.x, k.y - m.y).length() < r: h.by = s.fac.shell[k].id; return true
	return false
## A world from before anybody held ground: whoever has a charter for the field or anything on the ground keeps it.
func settle() -> void:
	if list.is_empty(): for q in places(s.terrain): var h := Camp.new(); h.q = q; list.append(h)
	for h in list:
		if h.q.field and s.claims[h.q.field]: h.broken = true; h.free = 2
		elif _stands(h): h.broken = true; h.free = 1
		fence(h)

# ---------------------------------------------------------------- the banner
func _beside_banner(p: Sim.P, dt: float) -> void:
	var h := _banner(p); if h == null or not h.left is Array or h.left.size() > 0: _near.erase(p.peer); return
	var had: Array = _near.get(p.peer, [h.q.id, 0.0]); _near[p.peer] = [h.q.id, (had[1] if had[0] == h.q.id else 0.0) + dt]
## The one that stands within their reach.
func _banner(p: Sim.P) -> Camp:
	if p.dead > 0.0 or p.on != 0 or not s.afoot(p): return null
	for h in list: if not h.broken and h.q.at.distance_to(p.p2()) < H.reach + (H.slack if s.trust else 0.0): return h
	return null
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "banner": return false
	var h := _banner(p) if awake and a and a[0] is int else null; if h == null or h.q.id != a[0]: return true
	if _living(h) > 0: s.toast("Defeat them all first", "bad", p.peer); return true
	if _near.get(p.peer, [-1, 0.0])[0] == h.q.id and _near[p.peer][1] >= H.hold - H.hold_slack: _break(h, p)
	return true
func _break(h: Camp, p: Sim.P) -> void:
	_sleep(h); h.broken = true; h.empty = 0.0; h.by = 0; _near.clear(); fence(h); var got := {}
	if not h.ever: var g: Dictionary = H.gives[h.q.field]; for k in g: got[k] = roundi(g[k] * float(s.crew_def().reserve))
	h.ever = true; s.parts.writings.field(h.q.field); s.economy.refund(got); s.stats.camps = s.stats.get("camps", 0) + 1; var who: String = "the squatters" if h.q.kind == SQUATTERS else "the " + Data.HOUSES[h.q.house].name
	s.toast("%s drove out %s%s" % [p.name, who, ": " + ", ".join(got.keys().map(func(k): return "%s %s" % [Data.fmt(got[k]), Data.ITEMS[k].name.to_lower()])) if got else ""], "good"); s.fx("banner", s.terrain.at(h.q.at), h.q.id)
	if h.q.kind == SQUATTERS: s.happen("squatters", p.name)
	else: s.happen("stronghold", p.name, [h.q.house]); s.parts.wrath.stronghold(h.q.house, h.q.at); s.parts.bearer.lay(h.q.house, h.q.at)

# ---------------------------------------------------------------- spoils
## An enemy has fallen, whoever did it. Its own dice, so that nothing else in the world falls otherwise.
func fell(e: Sim.Ent) -> void:
	if not H.leaves.has(e.sub) or not awake or e.sub != "champion" and _rng.randf() >= H.share: return
	if spoils.size() >= H.most: spoils.erase(spoils.keys()[0])
	spoils[_next] = [LEFT.find(H.leaves[e.sub]), e.pos, H.lie]; _next += 1
func _pick(dt: float) -> void:
	var folk := s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and p.vehicle == 0 and p.worm == 0 and p.on == 0)
	for bid in spoils.keys():
		var q: Array = spoils[bid]; q[2] -= dt; if q[2] <= 0.0: spoils.erase(bid); continue
		for p: Sim.P in folk: if p.p2().distance_to(q[1]) < H.pick: s.economy.refund({LEFT[q[0]]: 1}); spoils.erase(bid); break

# ---------------------------------------------------------------- told and kept
## at: [id, x, z, house, kind, how many live, broken]. What was settled before is not in it: there is nothing to see. spoils: id, number in LEFT, x, z in
## tenths of a metre, for each. Only what has changed is sent, see `Wire.diff`.
func state() -> Dictionary:
	if not awake: return {}
	var d := {at = list.filter(func(h: Camp): return h.free == 0).map(func(h: Camp): return [h.q.id, roundi(h.q.at.x), roundi(h.q.at.y), h.q.house, h.q.kind, _living(h), int(h.broken)])}
	if spoils: var l := PackedInt32Array(); for bid in spoils: l.append_array([bid, spoils[bid][0], roundi(spoils[bid][1].x * 10.0), roundi(spoils[bid][1].y * 10.0)]); d.spoils = l
	return d
func keep() -> Dictionary:
	var d := {}; var p := {}
	for h in list: if h.broken or h.ever or h.left != null: p[h.q.id] = [h.broken, h.free, h.ever, h.left, h.met, h.empty, h.gone]
	if p: d.p = p
	if spoils: d.spoils = spoils.values().map(func(q): return [LEFT[q[0]], q[1], q[2]])
	return d
func take(d: Dictionary) -> void:
	for h in list: _sleep(h); s.fac.keep_out.erase(h.row)
	fort.clear(); list.clear(); spoils.clear(); _near.clear(); awake = false; var p: Dictionary = d.p if d.get("p") is Dictionary else {}; var num := func(x: Variant, most: float) -> float: return clampf(x, 0.0, most) if (x is float or x is int) and is_finite(x) else 0.0
	for q in places(s.terrain):
		var h := Camp.new(); h.q = q; list.append(h); var r: Variant = p.get(q.id); if not r is Array or r.size() < 7 or not r[0] is bool or not r[2] is bool: continue
		h.broken = r[0]; h.free = int(num.call(r[1], 2.0)) if h.broken else 0; h.ever = r[2]; h.left = r[3].filter(func(k): return k is String and Data.ENEMIES.has(k)).slice(0, Data.WRATH.awake) if r[3] is Array else null
		h.met = int(num.call(r[4], Data.MAX_PLAYERS)); h.empty = num.call(r[5], H.back); h.gone = num.call(r[6], H.refill)
	if d.get("spoils") is Array: for r in d.spoils.slice(0, H.most): if r is Array and r.size() == 3 and r[0] in LEFT and r[1] is Vector2 and r[1].is_finite(): spoils[_next] = [LEFT.find(r[0]), r[1].limit_length(Data.WORLD), num.call(r[2], H.lie)]; _next += 1
	_look_again()
func _look_again() -> void: var had := spoils.duplicate(); _look(); spoils = had if awake else {}
