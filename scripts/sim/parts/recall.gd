class_name Recall extends Part
## Sends a flyer home that somebody left out there. `Data.HOMES` says which and to what station. It flies as one does that has just been bought: state
## "land", see `Sim._land`.

const H := Data.HOMING
const LOW := 10.0                  ## metres up at which one flies at full speed
var _was := {}                     ## id of one in the air -> where it was in the last tick

## What it is called, for both sides.
static func title(kind: String) -> String: return Data.TECHS[kind].name
static func gone(state: String) -> bool: return state in ["land", "out", "away", "home"]   # any other says nothing about it: one out of a save has "seek"
## Whether one stands at home there already: on its station or right beside it, or by the cottage while there is no station.
static func there(fac: Factory, kind: String, at: Vector2) -> bool:
	var l := bases(fac, kind); if l: return l.any(func(b): return Factory.gap(b, at) < 12.0)
	var h := fac.home(); return h != null and h.center().distance_to(at) < H.here
static func bases(fac: Factory, kind: String) -> Array: return fac.of("station").filter(func(b): return b.type == Data.HOMES[kind])

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "recall": return false
	var e: Sim.Ent = s.ents.get(a[0]) if a.size() == 1 and a[0] is int else null; if e == null or not Data.HOMES.has(e.kind): return true
	var why := ""
	if e.driver or s.players.values().any(func(q): return q.on == e.id): why = "Somebody sits in it"
	elif gone(e.state): why = "It is on its way"
	elif s.mod("flight") <= 0.0: why = "Nobody can fly now"
	elif there(s.fac, e.kind, e.pos): why = "It is home already"
	if why: s.toast(why, "bad", p.peer); return true
	e.to = _goal(e); e.y = s.fac.floor_at(e.pos, s.terrain.height(e.pos.x, e.pos.y)); e.state = "land"; _was[e.id] = e.pos; s.toast("The %s flies home" % title(e.kind).to_lower(), "good"); return true
## The nearest station with nothing on it, else beside the nearest, else by the cottage.
func _goal(e: Sim.Ent) -> Vector2:
	var l := bases(s.fac, e.kind); l.sort_custom(func(a, b): return a.center().distance_squared_to(e.pos) < b.center().distance_squared_to(e.pos))
	for b: Factory.B in l: if _free(b.center(), e): return b.center()
	return s._apron(l[0].center() + Vector2(Factory.DIRS[l[0].rot]) * 14.0 if l else s.home() + Vector2(18, -18))
func _free(c: Vector2, e: Sim.Ent) -> bool: return s.ents.values().all(func(o): return o == e or o.kind != "harvester" and not o.kind in Data.FLIES or (o.to if o.state == "land" else o.pos).distance_to(c) > H.room)
## Whether it can still come down where it wants to: nobody has built there, and nobody stands there.
func _clear(e: Sim.Ent) -> bool:
	if not _free(e.to, e): return false
	var b := s._tile(e.to); if b and b.type == Data.HOMES[e.kind]: return true
	for x in range(-2, 3): for y in range(-2, 3): if s._tile(e.to + Vector2(x, y) * Data.TILE): return false
	return true

func tick(dt: float) -> void:
	for e: Sim.Ent in s.ents.values():
		if e.state != "land" or not Data.HOMES.has(e.kind): continue
		var d := e.to - e.pos; if d.length() > 8.0: e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * 1.5)
		if d.length() > 40.0 and _was.has(e.id): var up := e.y - s.fac.floor_at(e.pos, s.terrain.height(e.pos.x, e.pos.y)); e.pos = (_was[e.id] as Vector2).lerp(e.pos, clampf(up / LOW, 0.05, 1.0))   # it rises before it is off
		_was[e.id] = e.pos
	for id_: int in _was.keys(): if not s.ents.has(id_) or s.ents[id_].state != "land": _was.erase(id_)
func second() -> void: for id_: int in _was: var e: Sim.Ent = s.ents.get(id_); if e and e.state == "land" and not _clear(e): e.to = _goal(e)
