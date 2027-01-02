class_name Land extends Part
## Living and withered land, place by place: thorns on streams, healing, pilgrims. How much life is left where is reckoned in
## native/src/land.rs, what it does to machines in factory.rs, the numbers are `Data.LAND`. Nothing is known of it before `_open`.
## On the day of rest the land rests as well: nothing smokes or digs and no thorn grows, but groves heal.

const D := Data.LAND
const SLICES := 20; const CELLS := 65536
const PARTS := 10                 ## of the thorns, one looked at with every tick
const MOST := 400                 ## cells in one message, 1200 bytes
var nat := NativeLand.new()
var thorns := {}                  ## stream id -> true
var told := false                 ## they know what thorns are
var away := false                 ## and that pilgrims stay away
var _begun := false; var _still := false; var _saved := PackedByteArray()
var _slice := 0; var _dry := PackedInt32Array(); var _found := PackedInt32Array()   ## streams that thorns may grow over, by the last whole round and by the one under way
var _digs := PackedFloat32Array(); var _by := PackedFloat32Array(); var _had := []; var _due := 0.0; var _rng := RandomNumberGenerator.new()

## The first time anybody asks. A new world and one from before all this begin with land at rest, any other as it was left.
func _open() -> void:
	if _begun: return
	_begun = true; _rng.seed = s.seed + 17; nat.grove = Vector2(D.grove.reach, D.grove.full); nat.setup(s.terrain.nat, s.seed); nat.fill(_saved)
	if _saved.size() != CELLS: _rest(); nat.fill(nat.bytes())   # so that nobody is told of it as if it had changed
	_saved = PackedByteArray(); var had := thorns; thorns = {}
	for bid in had: if _stream(bid): _thorn(bid)
	_dry = _streams(); _feel(); _count(false)   # whoever is about to join would not hear it yet
func at(p: Vector2) -> float: _open(); return nat.at(p)
## Height of open water.
func level() -> float: _open(); return nat.level
## The whole land at `v`, where it stays until `fix(-1.0)` lets it live again.
func fix(v: float) -> void:
	_open(); _still = v >= 0.0; if not _still: settle(); return
	nat.fix(v); _spread()
## As it would be if everything stood and smoked for a long time already.
func settle() -> void: _open(); _rest(); _spread()
func _rest() -> void: _look(); nat.settle(s.spice.nat, s.fac.nat, s.spice.fraction(), _digs)
func _spread() -> void: _dry = _streams(); _found.clear(); _feel(); _count(); _tell(CELLS)
func _tell(most: int) -> void: var b := nat.drain(most); if b: s.emit.call("land", [b], 0)
func _feel() -> void: s.fac.nat.feel(nat, PackedFloat32Array([D.more, D.fast * s.mod("dry_gift"), D.lily]))
## Harvesters that dig right now.
func _look() -> void:
	_digs.clear(); if s.resting(): return
	for e: Sim.Ent in s.ents.values(): if e.kind == "harvester" and e.dig and e.t > 0.0 and e.sub not in Data.LENT: _digs.append_array([e.pos.x, e.pos.y, D.dig.giant if Data.GIANTS.has(e.sub) else D.dig.reach, D.dig.by])

func tick(_dt: float) -> void:
	_open()
	match _slice:   # what needs the whole land takes turns after a round, so that no tick has all of it
		0: _look(); _tell(MOST)
		1: _feel()
		2: _count()
	if not _still: nat.tend(_slice, s.spice.nat, s.fac.nat, s.spice.fraction(), _digs, D.heal / maxf(0.01, s.mod("land_heal")), D.wither, not s.resting())
	if thorns: clear(Array(s.fac.nat.cleared(PackedInt32Array(thorns.keys()), D.grove.reach, _balms(), _slice % PARTS, PARTS)))
	_found.append_array(_streams(_slice, SLICES)); _slice = (_slice + 1) % SLICES; if _slice == 0: _dry = _found; _found = PackedInt32Array()

# ---------------------------------------------------------------- pilgrims
## How many the shrines house. Fewer walk to one on withered land.
func pilgrims() -> int:
	var n := 0; for b: Factory.B in s.fac.of("shrine"): n += house(nat.at(b.center()))
	return n
## Of its 10, on land with so much life.
static func house(life: float) -> int: return roundi(10.0 * (1.0 - (1.0 - D.pilgrims) * NativeLand.dry(life)))
func _count(say := true) -> void:
	var l: Array = s.fac.of("shrine"); if l.is_empty(): return
	var n := pilgrims(); if n + s.parts.multitude.home != s._pil: s.construction.recount()
	if n < l.size() * 10 and say and not away: away = true; s.toast("Pilgrims shun withered land. Plant olives by the shrine")

# ---------------------------------------------------------------- thorns
## Which thorns a blow from `at` towards `way` clears: in reach and before you or under your feet, nearest first. thorns: [[id, middle of its stream]]. Whoever strikes decides it.
static func reach(all: Array, from_pos: Vector2, way: Vector2, most: int) -> Array:
	var l := all.map(func(q): return [from_pos.distance_to(q[1]), q[0], way.dot(from_pos.direction_to(q[1]))]).filter(func(q): return q[0] <= D.thorn.reach and (q[2] > D.thorn.arc or q[0] < D.thorn.on))
	l.sort_custom(func(a, b): return a[0] < b[0]); return l.slice(0, most).map(func(q): return q[1])
func second() -> void:
	_open(); if s.resting(): return
	_due += _dry.size() / float(D.thorn.per) / float(D.thorn.every); if _due < 1.0: return
	_due -= 1.0; if thorns.size() >= floori(_dry.size() * float(D.thorn.most)): return
	var by := _balms()
	for i in 8:
		var bid := _dry[_rng.randi() % _dry.size()]; if thorns.has(bid): continue
		if s.fac.nat.cleared(PackedInt32Array([bid]), D.grove.reach, by, 0, 1): return   # it would go at once, or the stream is gone since the round
		_thorn(bid); s.emit.call("thorns", [PackedInt32Array([bid]), PackedInt32Array()], 0)
		if not told: told = true; s.toast("Thorns on your streams. One blow clears them", "info", 0, s.fac.all[bid].center() if s.fac.all.has(bid) else Vector2.INF)
		return
## Balms that have power, flat [x, z, reach]. Not `fac.sat`: that is 0.12 even where nothing gives power.
func _balms() -> PackedFloat32Array:
	if s.fac.gen <= s.fac.draw * 0.1: return PackedFloat32Array()
	var l := s.fac.of("repair").filter(func(b): return not s.fac.rested.has(b.id)); if l == _had: return _by
	_had = l; _by = PackedFloat32Array(); for b: Factory.B in l: var c := b.center(); _by.append_array([c.x, c.y, b.def.range])   # asked with every tick, so only when one came or went
	return _by
## A balm reaches further than it did, see Trowel.
func forget_balms() -> void: _had = []
## Streams that thorns may grow over: all of them, or one part of a round.
func _streams(part := 0, of := 1) -> PackedInt32Array: return s.fac.nat.dry_streams(nat, D.dry, part, of)
func _thorn(bid: int) -> void: thorns[bid] = true; s.fac.hinder(bid, "thorn", D.thorn.pace)
func _stream(bid: Variant) -> bool: var b: Factory.B = s.fac.all.get(bid) if bid is int else null; return b != null and b.kind == "belt"
## Takes these thorns away, whoever did it. How many there were.
func clear(ids: Array) -> int:
	var gone := PackedInt32Array(); for bid in ids: if thorns.erase(bid): s.fac.hinder(bid, "thorn", 1.0); gone.append(bid)
	if gone: s.emit.call("thorns", [PackedInt32Array(), gone], 0)
	return gone.size()
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "thorns": return false
	if p.dead > 0.0 or p.vehicle or p.worm or p.on or a.is_empty() or not a[0] is Array: return true
	var hit := []; for bid in (a[0] as Array).slice(0, 16): if hit.size() < D.thorn.blow and not bid in hit and thorns.has(bid) and _stream(bid) and s.fac.all[bid].center().distance_to(p.p2()) <= D.thorn.far: hit.append(bid)
	clear(hit); var none := PackedInt32Array(); for bid in (a[0] as Array).slice(0, 16): if bid is int and not thorns.has(bid) and not bid in hit: none.append(bid)
	if none: s.emit.call("thorns", [PackedInt32Array(), none], p.peer)   # they saw one that is not there: else it would be back for them after every blow
	return true

# ---------------------------------------------------------------- who joins, and saves
func hello(_p: Sim.P) -> Dictionary: _open(); return _all(nat.told().compress(FileAccess.COMPRESSION_ZSTD))
## A world that nobody has begun has nothing to keep, it opens with the same land. As it is, without packing: this is between two ticks,
## and whoever writes the save packs all of it.
func keep() -> Dictionary:
	if not _begun and _saved.is_empty() and thorns.is_empty(): return {}
	_open(); var r := _all(nat.bytes()); if told: r.told = true
	if away: r.away = true
	return r
func _all(life: PackedByteArray) -> Dictionary: return {life = life, thorns = PackedInt32Array(thorns.keys())}
func take(d: Dictionary) -> void:
	clear(thorns.keys()); _begun = false; _saved = PackedByteArray(); told = d.get("told") is bool and d.told; away = d.get("away") is bool and d.away
	if d.get("life") is PackedByteArray and d.life.size() > 16: _saved = d.life if d.life.size() == CELLS else d.life.decompress(CELLS, FileAccess.COMPRESSION_ZSTD)
	if _saved.size() != CELLS: _saved = PackedByteArray()
	if d.get("thorns") is Array or d.get("thorns") is PackedInt32Array: for bid in d.thorns: if bid is int: thorns[bid] = true
