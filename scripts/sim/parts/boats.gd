class_name Boats extends Part
## Fishing boats: where a jetty may stand and its boat lies, how one is bought, and that one left alone goes home. Where a boat goes says who rows it, like with every
## vehicle, by native/src/ride.rs. What is caught from it is the business of the part `fish`.

const B := Data.BOAT
var _alone := {}      ## id of a boat -> seconds in which nobody was near

## Do they row a boat or sit in one?
static func aboard(sim: Sim, p: Sim.P) -> bool: var e: Sim.Ent = sim.ents.get(p.vehicle if p.vehicle else p.on); return e != null and e.kind == "boat"
## Where the boat of a jetty lies: along its front, in the first water deep enough for all of it. INF: there is none within reach.
static func slip(t: Terrain, pos: Vector2i, rot: int) -> Vector2:
	var n: float = Data.BUILDINGS.jetty.size * 0.5; var c := (Vector2(pos) + Vector2(n, n)) * Data.TILE; var d := Vector2(Factory.DIRS[posmod(rot, 4)]); var side := d.orthogonal(); var a := n * Data.TILE + 3.6
	while a <= n * Data.TILE + B.off:
		var at := c + d * a; if [-1.0, 0.0, 1.0].all(func(u): return [-1.0, 1.0].all(func(v): var q: Vector2 = at + side * u * (B.half.y + 0.3) + d * v * (B.half.x + 0.2); return t.bed_height(q.x, q.y) < t.level - B.draft - 0.1)): return at
		a += 0.5
	return Vector2.INF
static func bars(t: Terrain, pos: Vector2i, rot: int) -> String: return "" if slip(t, pos, rot).is_finite() else "Its front needs deep water"
func boats() -> Array: return s.ents.values().filter(func(e): return e.kind == "boat")
## How high it floats: on the river, or on the flood.
func high() -> float: return maxf(s.terrain.level, s.fac.water)

func request(p: Sim.P, act: String, _a: Array) -> bool:
	if act != "boat": return false
	if not s.techs.has("boat") or boats().size() >= B.most: return true
	var b := s._at(p, "jetty"); if b == null: return true
	var c: float = B.price * s.cost_mul(); if not s.can_afford(B.cost, c): s.toast("Not enough talents or materials", "bad", p.peer); return true
	var at := _berth(b, null); if not at.is_finite(): s.toast("The water is frozen" if s.terrain.frozen(slip(s.terrain, b.pos, b.rot)) else "No room at the jetty", "bad", p.peer); return true
	s.pay(B.cost, c); s._reached("buy", "boat"); var e := s.spawn("boat", at); e.maxhp = B.hp; e.hp = B.hp; e.state = "idle"; e.yaw = _along(b); e.y = high(); s.toast("Your fishing boat is ready", "good"); return true
static func _along(b: Factory.B) -> float: var d := Vector2(Factory.DIRS[b.rot]).orthogonal(); return atan2(-d.x, -d.y)
## Where another one can lie at a jetty: before it, or further along the same water. INF: nowhere.
func _berth(b: Factory.B, but: Sim.Ent) -> Vector2:
	var c := slip(s.terrain, b.pos, b.rot); if not c.is_finite(): return c   # at home there is no base with a river, only the cottage
	var side := Vector2(Factory.DIRS[b.rot]).orthogonal()
	for k: float in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0]:
		var at := c + side * k * (B.room + 0.5); if not _deep(at, side): continue
		if boats().all(func(o): return o == but or o.pos.distance_to(at) > B.room): return at
	return Vector2.INF
## Under ice nowhere.
func _deep(at: Vector2, side: Vector2) -> bool: return [-1.0, 0.0, 1.0].all(func(u): var q: Vector2 = at + side * u * B.half.y; return s.terrain.height(q.x, q.y) < s.terrain.level - B.draft)

func second() -> void:
	for id: int in _alone.keys(): if not s.ents.has(id): _alone.erase(id)
	for e: Sim.Ent in boats():
		if e.driver: _alone.erase(e.id); _crew(e); continue
		e.y = high()
		if s.fac.water > s.terrain.level or s.ending() or s.players.values().any(func(p): return p.on == e.id or p.p2().distance_to(e.pos) <= B.near): _alone.erase(e.id); continue
		_alone[e.id] = _alone.get(e.id, 0.0) + 1.0; if _alone[e.id] < B.home: continue
		_alone.erase(e.id); _home(e)
func _crew(e: Sim.Ent) -> void:
	var l := s.held_by(e.id); if l.is_empty(): return
	s.ach("fishers", e.driver); for p: Sim.P in l: s.ach("fishers", p.peer)
## To the nearest jetty with room, unless it lies at one.
func _home(e: Sim.Ent) -> void:
	var l: Array = s.fac.of("station").filter(func(b): return b.type == "jetty"); if l.any(func(b): return b.center().distance_to(e.pos) < 24.0): return
	l.sort_custom(func(a, b): return a.center().distance_squared_to(e.pos) < b.center().distance_squared_to(e.pos))
	for b: Factory.B in l: var at := _berth(b, e); if at.is_finite(): e.pos = at; e.yaw = _along(b); return
