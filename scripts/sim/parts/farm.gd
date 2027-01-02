class_name Farm extends Part
## Milk and honey: fields, vineyards, beehives and flocks, and the table they are eaten at. How fast something grows on living land is reckoned in
## native/src/factory.rs (`Grower`), what a hand does to it and what bees do is here. The numbers are `Data.FARM` and `Data.FEAST`.

const F := Data.FARM; const T := Data.FEAST
@warning_ignore("integer_division")
const ROW := 6; const MOST := 1200 / ROW   ## bytes for one of them on the wire: id, how high it stands, how much is ripe
var fed := {}                      ## player's name -> seconds a feast still does them good
var tables := {}                   ## table id -> {t: seconds until its feast is over and nobody can join it, who: names}
var _had := []; var _n := 0

# ---------------------------------------------------------------- bees
## What blossoms within reach of a hive, no more than it needs.
static func blossoms(at: Vector2, all: Array) -> int:
	var n := 0; for q: Vector2 in all: if q.distance_squared_to(at) <= F.bees * F.bees: n += 1; if n >= F.full: break
	return n
static func flowers(fac: Factory) -> Array:
	var l := []; for k: String in F.flowers: for b: Factory.B in fac.of(k): l.append(b.center())
	return l
static func bees(at: Vector2, fac: Factory) -> bool: return fac.of("hive").any(func(b): return b.center().distance_squared_to(at) <= F.bees * F.bees)
## Something stands elsewhere now.
func recount() -> void: _had = []
## Only when something was built or taken down. What comes back under its old number is in `again`.
func _count() -> void:
	var now := [s.fac.again]; for k: String in ["hive"] + F.flowers: var l: Array = s.fac.of(k); now.append(l.size()); now.append(l.reduce(func(m, b): return maxi(m, b.id), 0))
	if now == _had: return
	_had = now; var all := flowers(s.fac) if s.fac.of("hive") else []
	for b: Factory.B in s.fac.of("hive"): s.fac.hinder(b.id, "bees", blossoms(b.center(), all) / float(F.full))
	for k: String in ["field", "vineyard"]: for b: Factory.B in s.fac.of(k): s.fac.hinder(b.id, "bees", 1.0 if bees(b.center(), s.fac) else F.alone)

# ---------------------------------------------------------------- tended by hand
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "tend" and act != "feast": return false
	var b: Factory.B = s.fac.all.get(a[0]) if a and a[0] is int else null
	var far: float = s.parts.callings.gift(p, "tend") if act == "tend" else F.reach; if s.trust: far += F.slack - F.reach
	if b == null or b.kind != ("grower" if act == "tend" else "table") or p.dead > 0.0 or p.on != 0 or not s.afoot(p) or Factory.gap(b, p.p2()) > far: return true
	if act == "tend": _tend(p, b)
	else: _eat(p, b)
	return true
## What one visit does: [what goes into the pack, water it is given, what it is given out of the pack, and out of the stores]. The client asks the same.
static func visit(b: Factory.B, room: int, pack: Dictionary, stores: Dictionary) -> Array:
	var got := {}; var out := b.out; for k: String in out: var n := mini(out[k], room); if n > 0: got[k] = n; room -= n
	var water := 0; var mine := {}; var ours := {}; var inv := b.inv; var need: Dictionary = Data.RECIPES[b.recipe].input
	for k: String in need:
		var n: int = need[k] * F.tend - inv.get(k, 0); if n <= 0: continue
		if k == "water": water = n; continue
		var m := mini(n, pack.get(k, 0)); if m > 0: mine[k] = m
		var o := clampi(stores.get(k, 0), 0, n - m); if o > 0: ours[k] = o
	return [got, water, mine, ours]
## What a husbandman gets on top of n, see `Data.GIFTS.glean`. The client asks the same.
static func more(n: int, room: int, share: float) -> int: return clampi(int(n * share), 0, maxi(0, room))
func _tend(p: Sim.P, b: Factory.B) -> void:
	var blood: bool = s.parts.plagues.is_plague("blood"); var v := visit(b, maxi(0, s.pack_max(p) - p.load()), p.pack, s.storage); var nat := s.fac.nat
	if s.parts.dev.gratis(): v[3] = {}
	for k: String in v[0]:
		var n: int = v[0][k]; nat.put_out(b.id, Data.IDX[k], -n); p.pack[k] = p.pack.get(k, 0) + n; p.pack[k] += more(n, s.pack_max(p) - p.load(), s.parts.callings.gift(p, "glean")); s.parts.callings.learn(p, "husbandman", n / 6.0)
	if v[1] or v[2] or v[3]: s.parts.callings.learn(p, "husbandman", 1.0)
	if v[1] > 0 and not blood: nat.put_inv(b.id, Data.IDX.water, v[1])
	for k: String in v[2]: nat.put_inv(b.id, Data.IDX[k], v[2][k]); p.pack[k] -= v[2][k]; if p.pack[k] <= 0: p.pack.erase(k)
	for k: String in v[3]: nat.put_inv(b.id, Data.IDX[k], v[3][k]); s.storage[k] -= v[3][k]
	b.touch()

# ---------------------------------------------------------------- a feast
## What a guest eats out of these stores: fish as well, if there is enough of it.
static func meal(stores: Dictionary) -> Dictionary: return T.cost.merged({fish = T.fish}) if stores.get("fish", 0) >= T.fish else T.cost
func _eat(p: Sim.P, b: Factory.B) -> void:
	if s.ending(): s.toast("You cannot eat during the flood", "bad", p.peer); return
	var f: Dictionary = tables.get(b.id, {t = 0.0, who = [], fish = false}); if p.name in f.who: s.toast("You have already eaten here", "bad", p.peer); return
	for k: String in T.cost: if s.storage.get(k, 0) < T.cost[k] and not s.parts.dev.gratis(): s.toast("Missing: %s" % ", ".join(T.cost.keys().filter(func(i): return s.storage.get(i, 0) < T.cost[i]).map(func(i): return "%d %s" % [T.cost[i] - s.storage.get(i, 0), Data.ITEMS[i].name.to_lower()])), "bad", p.peer); return
	var eats := meal(s.storage); s.economy.pay(eats); f.fish = f.fish or eats.has("fish"); f.who.append(p.name); f.t = T.together; tables[b.id] = f; var n: int = f.who.size(); var long: float = f.who.reduce(func(x, who): return maxf(x, s.parts.callings.gift(s.parts.callings.named(who), "feast")), 1.0)
	for who: String in f.who: fed[who] = maxf(fed.get(who, 0.0), (T.time + T.more * (n - 1) + (T.longer if f.fish else 0.0)) * long)
	s.emit.call("feast", [p.name, b.id, n], 0); s.happen("feast", p.name, [n])
	if n > 1: for q: Sim.P in s.players.values(): if q.name in f.who: s.ach("feast", q.peer)
func second() -> void:
	_count(); for table in tables.keys(): tables[table].t -= 1.0; if tables[table].t <= 0.0 or not s.fac.all.has(table): tables.erase(table)
	if not s.resting(): for k: String in fed.keys(): fed[k] -= 1.0; if fed[k] <= 0.0: fed.erase(k)
func renamed(from: String, to: String, shared: bool) -> void:
	if shared: return
	Part.pass_on(fed, from, to, func(a, b): return maxf(a, b))
	for t: Dictionary in tables.values(): if from in t.who: t.who.erase(from); if not to in t.who: t.who.append(to)
func might(p: Sim.P) -> float: return T.might if fed.has(p.name) else 1.0

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary:
	var d := {}; if fed: d.fed = fed.duplicate()
	if tables: d.tables = tables.keys()
	return d
func hello(_p: Sim.P) -> Dictionary: return state()
func tick(_dt: float) -> void: _n += 1
## How high it stands: bare soil never, for whoever built it has sown it. What is ripe and not taken stands full.
static func high(ripe: int, prog: float) -> float: return 1.0 if ripe > 0 else lerpf(0.3, 1.0, clampf(prog, 0.0, 1.0))
func swift(p: Sim.P) -> PackedByteArray:
	@warning_ignore("integer_division")
	if _n / 2 % F.every != 0: return PackedByteArray()
	var l := []; var at := p.p2(); for b: Factory.B in s.fac.of("grower"): var d := b.center().distance_squared_to(at); if d < F.near * F.near: l.append([d, b])
	if l.size() > MOST: l.sort_custom(func(x, y): return x[0] < y[0]); l.resize(MOST)
	var r := PackedByteArray(); r.resize(l.size() * ROW)
	for i in l.size():
		var b: Factory.B = l[i][1]; var n := s.fac.nat.out_of(b.id, Data.IDX[b.recipe]); r.encode_u32(i * ROW, b.id); r[i * ROW + 4] = int(high(n, b.prog) * 255.0); r[i * ROW + 5] = mini(n, 255)
	return r
func keep() -> Dictionary: return {fed = fed.duplicate()} if fed else {}
func take(d: Dictionary) -> void:
	fed = {}; tables = {}; _had = []; if d.get("fed") is Dictionary: for k in d.fed: if k is String and (d.fed[k] is float or d.fed[k] is int) and is_finite(d.fed[k]) and d.fed[k] > 0.0: fed[k] = minf(float(d.fed[k]), (T.time + T.more * 7 + T.longer) * Data.GIFTS.feast[0])
