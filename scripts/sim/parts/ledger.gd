extends Part
## What is made and used a minute, see native/src/ledger.rs. It is counted all the time and told once a second, to those only
## who have the page of the stores window open, each over the span they chose. The longer spans are saved with the world.

const KEEP := 7   ## seconds a page is taken to be open after its last word, see the feature
const SPANS := 4  ## ten minutes, an hour, ten hours, the whole garden
const SOONEST := 0.2   ## seconds between two answers to somebody who goes from span to span
const MOST_SAVED := 4000000   ## bytes a saved ledger may unpack to
const ZSTD_MAGIC := 0xfd2fb528
var nat := NativeLedger.new()
var watching := {}   ## peer -> seconds left
var spans := {}      ## peer -> the span they look at
var _sent := {}      ## peer -> time of the world when they were last told
var _said := {}      ## peer -> the span they were last told of
var _had := NAN; var _earned := 0.0; var _spent := 0.0

## Talents change in many places, so they are looked at instead of each one being asked.
func tick(_dt: float) -> void:
	if is_nan(_had): nat.begin(s.fac.nat, Data.KEYS.size()); _had = s.credits; return
	var d := s.credits - _had
	if d > 0.0: _earned += d
	else: _spent -= d
	_had = s.credits
## What a harvester or another vehicle brought from a field. The factory counts what it makes by itself.
func got(item: String, n: int) -> void: nat.add(Data.IDX[item], n)
func second() -> void:
	if is_nan(_had): return
	nat.second(s.fac.nat, _earned, _spent, s.fac.gen, s.fac.draw); _earned = 0.0; _spent = 0.0
	if watching.is_empty(): return
	var packs := {}   ## span -> what is told of it, made once for all who ask for it
	for peer: int in watching.keys():
		watching[peer] -= 1
		if watching[peer] <= 0 or not s.players.has(peer): watching.erase(peer); continue
		var span: int = spans.get(peer, 0)
		if s.time - _sent.get(peer, -INF) < 0.95 and _said.get(peer) == span: continue
		if not packs.has(span): packs[span] = nat.pack(span)
		_tell(peer, span, packs[span])
func _tell(peer: int, span: int, b: PackedByteArray) -> void: _sent[peer] = s.time; _said[peer] = span; s.emit.call("ledger", b, peer)
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "ledger": return false
	if a.size() > 0 and a[0] is bool and a[0]:
		var span: int = a[1] if a.size() > 1 and a[1] is int and a[1] >= 0 and a[1] < SPANS else 0
		watching[p.peer] = KEEP; spans[p.peer] = span
		var gap: float = s.time - _sent.get(p.peer, -INF)
		if not is_nan(_had) and (gap >= 0.95 or _said.get(p.peer) != span and gap >= SOONEST): _tell(p.peer, span, nat.pack(span))
	else: watching.erase(p.peer)
	return true
func left(p: Sim.P) -> void: watching.erase(p.peer); spans.erase(p.peer); _sent.erase(p.peer); _said.erase(p.peer)
## By the names of the goods, as their numbers change from version to version.
func keep() -> Dictionary:
	var raw := nat.save(PackedStringArray(Data.KEYS))
	return {} if raw.is_empty() else {n = raw.size(), z = raw.compress(FileAccess.COMPRESSION_ZSTD)}
## May come from anywhere. What cannot be read is left, and the ledger begins anew.
func take(d: Dictionary) -> void:
	var n: Variant = d.get("n"); var z: Variant = d.get("z")
	if not (n is int and n > 0 and n <= MOST_SAVED and z is PackedByteArray and z.size() > 8 and z.decode_u32(0) == ZSTD_MAGIC): return
	nat.load(z.decompress(n, FileAccess.COMPRESSION_ZSTD), PackedStringArray(Data.KEYS))
## What NativeLedger.pack makes: row -> [made and used a minute over one minute, over ten and over the span, line of made, line of used].
## The span it tells of is `b[2]`.
static func decode(b: PackedByteArray) -> Dictionary:
	var out := {}; if b.size() < 4: return out
	var points := b[3]; var at := 4
	for i in b.decode_u16(0):
		if at + 30 + points * 2 > b.size(): break   ## cut short, or a host that claims more than it sent
		var row := b.decode_u16(at); at += 2; var v := []; for k in 6: v.append(b.decode_float(at + k * 4))
		at += 28; v.append(b.slice(at, at + points)); v.append(b.slice(at + points, at + points * 2)); at += points * 2; out[row] = v
	return out
