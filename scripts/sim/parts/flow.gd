extends Part
## What flows in a stream and how a machine does, told to whoever looks at one. The core counts while it moves the goods, see `reading` and `gauge` in
## native/src/factory.rs, and only it can: of the fastest stream the reports to the machines of the crew look the same however much goes by.

const KINDS := 6   ## goods of a machine named at most

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "flow": return false
	var b: Factory.B = s.fac.all.get(a[0]) if a and a[0] is int else null; if b == null: return true
	if Factory.beltlike(b):
		var r := s.fac.nat.reading(b.id); if s.mod("streams") <= 0.0: r[0] = 0.0
		s.emit.call("flow", [b.id, r], p.peer); return true
	if b.kind in ["hub", "track"]: return true
	var g := s.fac.nat.gauge(b.id); if g.is_empty(): return true
	if s.mod("streams") <= 0.0: g[0] = 0.0; g[2] = 0.0
	var inv := s.fac.nat.inv(b.id); var out := s.fac.nat.out(b.id); var held := 0
	for n in inv: held += n
	for n in out: held += n
	s.emit.call("flow", [b.id, g, _most(inv), _most(out), held], p.peer); return true
## [item index, count, ...], the largest first.
static func _most(a: PackedInt32Array) -> PackedInt32Array:
	var l := range(a.size()).filter(func(i): return a[i] > 0); l.sort_custom(func(i, j): return a[i] > a[j] if a[i] != a[j] else i < j)
	var r := PackedInt32Array(); for i in l.slice(0, KINDS): r.append(i); r.append(a[i])
	return r
