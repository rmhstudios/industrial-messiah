class_name Flow extends Part
## What flows in a stream, told to whoever looks at one. The core counts while it moves the goods, see `reading` in native/src/factory.rs, and only it can:
## of the fastest stream the reports to the machines of the crew look the same however much goes by.

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "flow": return false
	var b: Factory.B = s.fac.all.get(a[0]) if a and a[0] is int else null; if b == null or not Factory.beltlike(b): return true
	var r := s.fac.nat.reading(b.id); if s.mod("streams") <= 0.0: r[0] = 0.0
	s.emit.call("flow", [b.id, r], p.peer); return true
