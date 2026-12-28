class_name Village extends Part
## Friends ride along on whatever somebody drives, and hold on behind whoever rides a serpent. Their own machine shows them on the seat at
## once, see scripts/client/features/village.gd.

const V := Data.VILLAGE; const HIGH := 3.0; const LONG := 15.0; const CLIMB := 60.0   ## HIGH: metres up in the air from where nobody gets onto something. LONG, CLIMB: metres of slack for a slow line, beside a vehicle and at a serpent
const NECK := 8.75; const RING := 5.66   ## metres from the head of a serpent to its first ring, and from each ring to the next, see native/src/worm.rs
var _turn := {}    ## serpent with a rider -> [where it looked last, +1 while it turns left, else -1]
var _shook := {}   ## serpent -> when it last shook somebody off

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"along": if a and a[0] is int: _along(p, s.ents.get(a[0]), a[1] if a.size() > 1 and a[1] is int else 0)
		"along_shake": _shake(p)
		_: return false
	return true

# ---------------------------------------------------------------- riding along
static func seats(e: Sim.Ent) -> int: return V.seats.get(e.sub if Data.GIANTS.has(e.sub) else e.kind, 0)
## About where a serpent's third ring lies, where the first one behind the rider sits, or the one `back` further.
static func ring3(e: Sim.Ent, back := 0) -> Vector2: return e.pos + Vector2(sin(e.yaw), cos(e.yaw)) * (NECK + RING * (3 + back)) * (Data.OLD_WORM.size if e.sub == "old" else 1.0)
func _along(p: Sim.P, e: Sim.Ent, wish: int) -> void:
	if e == null or e.driver == 0 or p.dead > 0.0 or p.on or not s.afoot(p) or s._safe(p) or not _reaches(p, e): return
	var free := range(seats(e)); for q: Sim.P in s.held_by(e.id): free.erase(q.seat)
	if free: s.hold(p, e.id, wish if wish in free else free[0])
	elif seats(e): s.toast("No room left", "bad", p.peer)
func _reaches(p: Sim.P, e: Sim.Ent) -> bool:
	if e.kind == "worm": return e.state == "ride" and ring3(e).distance_to(p.p2()) < (CLIMB if s.trust else V.flank)
	var up := e.y - p.pos.y if e.kind in Data.FLIES else 0.0; return e.lift <= 0.0 and up < HIGH + (LONG if s.trust else 0.0) and Sim.gap(e.kind, e.sub, e.pos, e.yaw, p.p2()) < V.near + (LONG if s.trust else 0.0)
## The last in the row flies off to the outer side of the turn. A prank like any other: whoever will not have it stays, and nobody else goes for them.
func _shake(p: Sim.P) -> void:
	var e: Sim.Ent = s.ents.get(p.worm); if e == null or e.driver != p.peer or s.time - _shook.get(e.id, -1e9) < V.rest - 0.001: return
	var l := s.held_by(e.id).filter(func(q): return q.seat < Sim.BELLY); if l.is_empty(): return
	l.sort_custom(func(x, y): return x.seat > y.seat); var who: Sim.P = l[0]; if not s.may_prank(p, who) or s.parts.carry.weary(who): return
	_shook[e.id] = s.time; var side: float = _turn.get(e.id, [0.0, 1.0])[1]; var v: Vector3 = Vector3(cos(e.yaw), 0, -sin(e.yaw)) * side * V.off + Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * Data.WORM_RIDE + Vector3.UP * V.up
	s.parts.carry.count(who); s.parts.carry.blame[who.peer] = [p.name, s.time]; s.holder_gone(-who.peer); s.let_go(who, who.pos); s.emit.call("flung", [v, p.peer], who.peer)
	s.toast("%s shook %s off the serpent." % [p.name, who.name]); s.happen("thrown", p.name, [who.name])

func tick(_dt: float) -> void:
	for p: Sim.P in s.players.values():
		if p.on <= 0 or p.seat >= Sim.BELLY: continue
		var e: Sim.Ent = s.ents.get(p.on); if e and e.kind == "worm" and e.driver == 0: s.let_go(p, p.pos)   # without its rider a serpent carries nobody
	for p: Sim.P in s.players.values():
		var e: Sim.Ent = s.ents.get(p.worm); if e == null: continue
		var was: Array = _turn.get_or_add(e.id, [e.yaw, 1.0]); var by := angle_difference(was[0], e.yaw); was[0] = e.yaw; if absf(by) > 0.001: was[1] = signf(by)
	for d: Dictionary in [_turn, _shook]: for k in d.keys(): if not s.ents.has(k): d.erase(k)
