extends Part
## What is made and used a minute, see native/src/ledger.rs. It is counted all the time and told once a second, to those only
## who have the page of the stores window open.

const KEEP := 7   ## seconds a page is taken to be open after its last word, see the feature
var nat := NativeLedger.new()
var watching := {}   ## peer -> seconds left
var _sent := {}      ## peer -> time of the world when they were last told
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
	var b := PackedByteArray()
	for peer: int in watching.keys():
		watching[peer] -= 1
		if watching[peer] <= 0 or not s.players.has(peer): watching.erase(peer); continue
		if s.time - _sent.get(peer, -INF) < 0.95: continue
		if b.is_empty(): b = nat.pack()
		_tell(peer, b)
func _tell(peer: int, b: PackedByteArray) -> void: _sent[peer] = s.time; s.emit.call("ledger", b, peer)
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "ledger": return false
	if a.size() > 0 and a[0] is bool and a[0]:
		watching[p.peer] = KEEP
		if s.time - _sent.get(p.peer, -INF) >= 0.95 and not is_nan(_had): _tell(p.peer, nat.pack())
	else: watching.erase(p.peer)
	return true
func left(p: Sim.P) -> void: watching.erase(p.peer); _sent.erase(p.peer)
## What NativeLedger.pack makes: row -> [made and used a minute over one minute, over ten, line of made, line of used].
static func decode(b: PackedByteArray) -> Dictionary:
	var out := {}; if b.size() < 3: return out
	var points := b[2]; var at := 3
	for i in b.decode_u16(0):
		var row := b.decode_u16(at); at += 2; var v := []; for k in 4: v.append(b.decode_float(at + k * 4))
		at += 20; v.append(b.slice(at, at + points)); v.append(b.slice(at + points, at + points * 2)); at += points * 2; out[row] = v
	return out
