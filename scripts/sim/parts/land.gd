class_name Land extends Part
## Living and withered land, place by place: thorns on streams, thirst and healing, pilgrims. How much life is left where is reckoned in
## native/src/land.rs, what it does to machines in factory.rs, the numbers are `Data.LAND`. Nothing is known of it before `_open`.

const D := Data.LAND
const SLICES := 20; const CELLS := 65536
const MOST := 400                 ## cells in one message, 1200 bytes
const NEAR := 8.0; const BLOW := 3   ## metres from which thorns can be cleared, and how many at once
var nat := NativeLand.new()
var thorns := {}                  ## stream id -> true
var told := false                 ## they know what thorns are
var _begun := false; var _still := false; var _saved := PackedByteArray()
var _slice := 0; var _digs := PackedFloat32Array(); var _due := 0.0; var _rng := RandomNumberGenerator.new()

## The first time anybody asks. A new world and one from before all this begin with land at rest, any other as it was left.
func _open() -> void:
	if _begun: return
	_begun = true; _rng.seed = s.seed + 17; nat.grove = Vector2(D.grove.reach, D.grove.full); nat.setup(s.terrain.nat, s.seed); nat.fill(_saved)
	if _saved.size() != CELLS: _rest(); nat.fill(nat.bytes())   # so that nobody is told of it as if it had changed
	_saved = PackedByteArray(); var had := thorns; thorns = {}
	for id in had: if _stream(id): _thorn(id)
	_feel()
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
func _spread() -> void: _feel(); _count(); _tell(CELLS)
func _tell(most: int) -> void: var b := nat.drain(most); if b: s.emit.call("land", [b], 0)
func _feel() -> void: s.fac.nat.feel(nat, PackedFloat32Array([D.more, D.fast * s.mod("dry_gift"), D.lily]))
## Harvesters that dig right now.
func _look() -> void:
	_digs.clear()
	for e: Sim.Ent in s.ents.values(): if e.kind == "harvester" and e.dig and e.t > 0.0: _digs.append_array([e.pos.x, e.pos.y, D.dig.giant if Data.GIANTS.has(e.sub) else D.dig.reach, D.dig.by])

func tick(_dt: float) -> void:
	_open(); if _slice == 0: _look()
	if not _still: nat.tend(_slice, s.spice.nat, s.fac.nat, s.spice.fraction(), _digs, D.heal / maxf(0.01, s.mod("land_heal")), D.wither)
	_slice = (_slice + 1) % SLICES; if _slice == 0: _feel(); _count(); _tell(MOST)

# ---------------------------------------------------------------- pilgrims
## How many the shrines house. Nobody walks to one on withered land.
func pilgrims() -> int:
	var n := 0; for b: Factory.B in s.fac.of("shrine"): n += roundi(10.0 * (1.0 - NativeLand.dry(nat.at(b.center()))))
	return n
func _count() -> void: if s.fac.of("shrine") and pilgrims() != s._pil: s._count_buildings()

# ---------------------------------------------------------------- thorns
func second() -> void:
	_open(); clear(thorns.keys().filter(func(id): return not _stream(id) or _kept(s.fac.all[id].center())))
	var dry := _streams(); _due += dry.size() / float(D.thorn.per) / float(D.thorn.every); if _due < 1.0: return
	_due -= 1.0; if thorns.size() >= floori(dry.size() * float(D.thorn.most)): return
	for i in 8:
		var id := dry[_rng.randi() % dry.size()]; if thorns.has(id): continue
		if _kept(s.fac.all[id].center()): return
		_thorn(id); s.emit.call("thorns", [PackedInt32Array([id]), PackedInt32Array()], 0)
		if not told: told = true; s.toast("Thorns also and thistles. One blow clears them")
		return
func _thorn(id: int) -> void: thorns[id] = true; s.fac.hinder(id, "thorn", D.thorn.pace)
func _stream(id: Variant) -> bool: var b: Factory.B = s.fac.all.get(id) if id is int else null; return b != null and b.kind == "belt"
## Streams that thorns may grow over: on withered land, in the open, no grove near.
func _streams() -> PackedInt32Array:
	var r: PackedInt32Array = s.fac.nat.dry_streams(nat, D.dry); if s.fac.shell.is_empty(): return r
	var o := PackedInt32Array(); for id in r: if not s.fac.indoors(s.fac.all[id].pos): o.append(id)
	return o
## Does a grove or a balm that has power keep thorns away from there? Not `fac.sat`: that is 0.12 even where nothing gives power.
func _kept(p: Vector2) -> bool:
	for b: Factory.B in s.fac.of("grove"): if b.center().distance_to(p) <= D.grove.reach: return true
	if s.fac.gen > s.fac.draw * 0.1: for b: Factory.B in s.fac.of("repair"): if b.center().distance_to(p) < b.def.range: return true
	return false
## Takes these thorns away, whoever did it. How many there were.
func clear(ids: Array) -> int:
	var gone := PackedInt32Array(); for id in ids: if thorns.erase(id): s.fac.hinder(id, "thorn", 1.0); gone.append(id)
	if gone: s.emit.call("thorns", [PackedInt32Array(), gone], 0)
	return gone.size()
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "thorns": return false
	if p.dead > 0.0 or a.is_empty() or not a[0] is Array: return true
	var hit := []; for id in (a[0] as Array).slice(0, 16): if hit.size() < BLOW and not id in hit and thorns.has(id) and _stream(id) and s.fac.all[id].center().distance_to(p.p2()) <= NEAR: hit.append(id)
	clear(hit); return true

# ---------------------------------------------------------------- who joins, and saves
func hello(_p: Sim.P) -> Dictionary: _open(); return _all(nat.told())
## A world that nobody has begun has nothing to keep, it opens with the same land.
func keep() -> Dictionary:
	if not _begun and _saved.is_empty() and thorns.is_empty(): return {}
	_open(); var r := _all(nat.bytes()); if told: r.told = true
	return r
func _all(life: PackedByteArray) -> Dictionary: return {life = life.compress(FileAccess.COMPRESSION_ZSTD), thorns = PackedInt32Array(thorns.keys())}
func take(d: Dictionary) -> void:
	clear(thorns.keys()); _begun = false; _saved = PackedByteArray(); told = d.get("told") is bool and d.told
	if d.get("life") is PackedByteArray and d.life.size() > 16: _saved = d.life.decompress(CELLS, FileAccess.COMPRESSION_ZSTD)
	if _saved.size() != CELLS: _saved = PackedByteArray()
	if d.get("thorns") is Array or d.get("thorns") is PackedInt32Array: for id in d.thorns: if id is int: thorns[id] = true
