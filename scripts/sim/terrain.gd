class_name Terrain
extends RefCounted
## Deterministic planet surface. Same seed gives the same planet on server and clients,
## so terrain is never sent over the network. The heavy lifting is in native/src/terrain.rs.

const N := 2049
const STEP := 2.0
const HALF := 2048.0
const OUTPOST_R := 40.0
const PLATEAU_H := 5.0

var seed := 1
var nat := NativeTerrain.new()
var walls := {}                     ## keeps that stand, id -> KeepWalls, see there
var fort: NativeFort                ## walls of the fortresses that stand, see the parts and features `strongholds` and `forts`
var standing: Array[NativeKeep] = []
var levelled := {}                  ## ids of the keeps the ground has been made flat for
signal levelling(where: Rect2)      ## the ground there is about to be another: whoever stands something on it remembers how high above it that is
signal relevelled(where: Rect2)     ## the ground there is another than it was
const BLEND := 14.0                 ## metres beyond the walls of a keep over which the flat ground goes back into the land
var ores: Array = []               ## {item, pos: Vector2, r}
var outposts := PackedVector2Array() ## one per erg
var landmarks: Dictionary = {}     ## easter egg places
var wrecks := PackedVector2Array() ## where `Data.WRECKS` lie
var deeps := PackedVector2Array()  ## middles of the deep sand, nearest to the hub first
static var _cache := {}
## How high the water stands, on this planet everywhere the same.
var level: float: get = _level
var _sea := NAN
func _level() -> float:
	if is_nan(_sea): _sea = nat.sea(Data.WATER_SHARE)
	return _sea
## Water there, under ice or not.
func wet(x: float, z: float) -> bool: return bed_height(x, z) < level - 0.05
## Water there that is open to the sky: what a ship swims in and a staff parts.
func open(x: float, z: float) -> bool: return wet(x, z) and not nat.frozen(x, z)
## Winter on still water, see native/src/ice.rs: while it is frozen `height` is the top of the ice there, and everything that walks walks on it. What is
## made from the land itself asks `bed_height`. Host and its own client share this object, so to say it twice changes nothing.
func freeze(on: bool) -> void: nat.freeze(on)
## Is there ice right there, now?
func frozen(p: Vector2) -> bool: return nat.frozen(p.x, p.y)
## Would it freeze there?
func still(p: Vector2) -> bool: return nat.still(p.x, p.y)

## Planets are immutable, so the host's server and client share one.
static func of(s: int) -> Terrain:
	if not _cache.has(s):
		if _cache.size() > 2: _cache.clear()
		_cache[s] = Terrain.new(s)
	return _cache[s]
## Flat ground under a keep that stands, at `Keeps.floor_y`, the same on host and client, and its walls up, see `KeepWalls`. Once: whoever asks again
## changes nothing, also when the walls have fallen since.
func level_keep(id: String) -> void:
	if levelled.has(id): return
	var m := Keeps.middle(self, id); var half := Keeps.N * Keeps.TILE * 0.5; var where := Rect2(m, Vector2.ZERO).grow(half + BLEND); var _sea_of_the_rough_land := level; levelling.emit(where); nat.level_square(m, half, BLEND, bed_height(m.x, m.y)); levelled[id] = true; KeepWalls.raise(self, id)
	relevelled.emit(where)
## For a new world: a planet of which nothing has been levelled or frozen. Whoever holds the old one keeps it as it is.
static func clean(s: int) -> Terrain:
	if _cache.has(s) and not _cache[s].levelled.is_empty(): _cache[s] = Terrain.new(s, _cache[s])
	var t := of(s); t.freeze(false); return t
## A game is over: nobody after it gets ground that was made for it.
static func drop_levelled() -> void:
	for s in _cache.keys():
		_cache[s].freeze(false)
		if not _cache[s].levelled.is_empty(): _cache.erase(s)
static var _soon := []             ## [seed, NativeTerrain at work]
## Begins to make a planet that will be wanted later, on a thread, so that `of` is quick by then. Asked as often as you like. Not on the
## WorkerThreadPool: native classes live on the main thread alone, so the thread is a native one, see `NativeTerrain::begin`.
static func ahead(s: int) -> void:
	if _cache.has(s) or _soon and _soon[0] == s: return
	var n := NativeTerrain.new(); n.begin.callv(_plan(s)); _soon = [s, n]
static func _outpost(i: int) -> Vector2: var d: Dictionary = Data.ERGS[i]; return Data.erg_center(i).normalized() * (float(d.dist) - float(d.r) - OUTPOST_R - 12.0) if i > 0 else Vector2.ZERO
## What `NativeTerrain::generate` takes.
static func _plan(s: int) -> Array:
	var e := PackedFloat32Array(); for i in Data.ERGS.size(): var c := Data.erg_center(i); var o := _outpost(i); e.append_array([c.x, c.y, float(Data.ERGS[i].r), o.x, o.y])
	return [s, Data.PLATEAU_R, PLATEAU_H, OUTPOST_R, e, Data.WATER_SHARE]

## from: another one of the same seed, whatever has been levelled there. Then nothing is reckoned again.
func _init(s := 1, from: Terrain = null) -> void:
	if from:
		seed = s; nat = from.nat.untouched(); outposts = from.outposts.duplicate(); ores = from.ores.duplicate(true); landmarks = from.landmarks.duplicate(); deeps = from.deeps.duplicate(); wrecks = from.wrecks.duplicate(); _sea = from._sea; return
	seed = s; for i in Data.ERGS.size(): outposts.append(_outpost(i))
	if _soon and _soon[0] == s: nat = _soon[1]; _soon = []
	nat.generate.callv(_plan(s))
	_place_ores(); _place_seams(); _place_drifts()
	landmarks = {
		peak = nat.peak(), duck = outposts[4] + Vector2(40, 9), pyramid = Data.erg_center(3) + Vector2.from_angle(1.9) * 172.0,
		box = outposts[2] + Vector2(-24, 14), monkey = Data.erg_center(5) + Vector2.from_angle(4.4) * 196.0,
	}

	_find_deeps(); _find_wrecks()

## Spots with the most open sand around them, apart from each other and outside the spice.
func _find_deeps() -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed * 7 + 3; var all := []
	for i in 900:
		var p := Vector2.from_angle(r.randf() * TAU) * r.randf_range(300.0, 860.0); var free := 0
		for k in Data.ERGS.size(): if p.distance_to(Data.erg_center(k)) < float(Data.ERGS[k].r) + 25.0: free = -99
		if free < 0 or is_rock(p.x, p.y): continue
		for ring in [30.0, 55.0, 80.0, 110.0, 150.0]:
			for a in 12: var q: Vector2 = p + Vector2.from_angle(a * TAU / 12.0) * ring; free += int(not nat.was_rock(q.x, q.y))
			if free % 12: break
		all.append([free - p.length() * 0.012, p])
	all.sort_custom(func(a, b): return a[0] > b[0]); var out := []
	for gap in [330.0, 240.0, 150.0]:
		for a in all: if out.size() < Data.DEEPS.size() and not out.any(func(o): return o.distance_to(a[1]) < gap): out.append(a[1])
	out.sort_custom(func(a, b): return a.length() < b.length()); deeps = PackedVector2Array(out)
## Open sand outside the fields, each in another direction. The first is on the side of the first field, so nobody has to search long.
func _find_wrecks() -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed * 13 + 5; var side := Data.erg_center(0).angle() + (0.75 if r.randf() < 0.5 else -0.75)
	for i in Data.WRECKS.size():
		var best := Vector2.ZERO; var most := -1e9
		for n in 220:
			var a := side + i * 2.4 + r.randf_range(-1.3, 1.3); var p := Vector2.from_angle(a) * (float(Data.WRECKS[i].dist) + r.randf_range(-35.0, 35.0)); var v := -absf(angle_difference(a, side + i * 2.4)) * 2.0
			if is_rock(p.x, p.y): continue
			for k in Data.ERGS.size(): if p.distance_to(Data.erg_center(k)) < float(Data.ERGS[k].r) + 25.0: v -= 40.0
			for ring in [9.0, 18.0, 30.0]: for q in 8: var o: Vector2 = p + Vector2.from_angle(q * TAU / 8.0) * ring; v -= 3.0 * float(is_rock(o.x, o.y))
			for d in deeps: if p.distance_to(d) < Data.DEEP_R + 20.0: v -= 20.0
			if v < most: continue
			var gate := Data.erg_center(0).normalized() * 95.0 if i == 0 else p.normalized() * 125.0; var way := gate.distance_to(p); var up := height(gate.x, gate.y)   # an open way home: it has to be towed
			for k in range(1, int(way / 4.0)): var o := gate.lerp(p, k * 4.0 / way); var h := height(o.x, o.y); v -= 6.0 * float(absf(h - up) > 2.4); up = h
			if v > most: most = v; best = p
		wrecks.append(best)
## Which deep this is, or -1.
func deep_at(p: Vector2) -> int:
	for i in deeps.size(): if deeps[i].distance_to(p) < Data.DEEP_R: return i
	return -1

func height(x: float, z: float) -> float: return nat.height(x, z)
## The land itself, whatever lies over it: for what is built or made there, and for where it is to be, which winter must not change.
func bed_height(x: float, z: float) -> float: return nat.bed(x, z)
func bed_at(p: Vector2) -> Vector3: return Vector3(p.x, nat.bed(p.x, p.y), p.y)
## What a load in the air measures its height from: the land all around, so that it does not copy every dune it passes.
func bed(p: Vector2, up: float) -> float:
	var g := height(p.x, p.y); var k := smoothstep(1.0, 40.0, up); if k <= 0.0: return g
	var s := g; for i in 12: var q := p + Vector2.from_angle(i * TAU / 12.0) * (45.0 if i % 2 else 90.0); s += height(q.x, q.y)
	return lerpf(g, s / 13.0, k)
func at(p: Vector2) -> Vector3: return Vector3(p.x, nat.height(p.x, p.y), p.y)
func normal(x: float, z: float) -> Vector3: return nat.normal(x, z)
func is_rock(x: float, z: float) -> bool: return nat.is_rock(x, z)

func _place_ores() -> void:
	for o in [["ore_fe", 58, 40], ["ore_fe", 66, 170], ["ore_fe", 92, 255], ["ore_cu", 60, 330], ["ore_cu", 88, 120], ["ore_cu", 94, 205], ["ore_fe", 95, 10]]:
		ores.append({item = o[0], pos = (Vector2.from_angle(deg_to_rad(o[2])) * o[1]).snapped(Vector2(2, 2)), r = 7.0})
	for e in range(1, outposts.size()):
		var d: Vector2 = outposts[e].normalized().orthogonal() * 20.0
		ores.append({item = "ore_fe", pos = (outposts[e] + d).snapped(Vector2(2, 2)), r = 7.0})
		ores.append({item = "ore_cu", pos = (outposts[e] - d).snapped(Vector2(2, 2)), r = 7.0})

## Seams in the caverns, at the foot of the walls of the larger halls and nowhere near each other: by turns sapphire and onyx.
func _place_seams() -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed * 11 + 9; var halls := Array(nat.halls()); halls.sort_custom(func(a, b): return a.y > b.y); var i := 0
	while i < Data.CAVERN.seams:
		var h: Vector3 = halls[i % halls.size()]; var best := Vector2.INF; var most := -INF
		for k in 24:
			var q := (Vector2(h.x, h.z) + Vector2.from_angle(r.randf() * TAU) * h.y * r.randf_range(0.55, 0.85)).snapped(Vector2(2, 2)); var free := 0
			for a in 9: free += int(nat.hollow(Vector2i(floori(q.x * 0.5) - 1 + a % 3, floori(q.y * 0.5) - 1 + a / 3)))
			var apart := INF; for o in ores: apart = minf(apart, o.pos.distance_to(q))
			var v := free + minf(apart, 14.0); if v > most: most = v; best = q
		ores.append({item = ["sapphire", "onyx"][i % 2], pos = best, r = 5.0}); i += 1

## Drifts of manna in the clouds: two on the large island, one on each of the others, and more on them where there are few.
func _place_drifts() -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed * 17 + 3; var l := nat.islands(); var order := range(l.size()); order.insert(1, 0)
	for i in Data.CLOUD.drifts:
		var h: Vector3 = l[order[i % order.size()]]; var best := Vector2.INF; var most := -INF
		for k in 24:
			var q := (Vector2(h.x, h.z) + Vector2.from_angle(r.randf() * TAU) * h.y * r.randf_range(0.35, 0.65)).snapped(Vector2(2, 2)); var free := 0
			for a in 16: free += int(nat.cloud(Vector2i(floori(q.x * 0.5) - 2 + a % 4, floori(q.y * 0.5) - 2 + a / 4)))
			var apart := INF; for o in ores: apart = minf(apart, o.pos.distance_to(q))
			var v := free * 2 + minf(apart, 16.0); if v > most: most = v; best = q
		ores.append({item = "raw_spice", pos = best, r = Data.CLOUD.r})

func ore_at(p: Vector2) -> String:
	for o in ores:
		if o.pos.distance_squared_to(p) < o.r * o.r: return o.item
	return ""
