class_name Tents extends Part
## One light tent in the field, of which the crew has one: whoever pitched it wakes there after a fall, and whoever chose it. The bed each had before stays
## theirs (`Sim.beds`) and counts again when the tent is gone or they make a bed theirs. Serpents and raiders tear it down, see `tick` and `Wrath._party`.
## What is seen of it is in scripts/client/features/tent.gd, the numbers are `Data.TENT`.

const T := Data.TENT
const HELD := 64             ## names kept of those who were away

var sleepers := []           ## names of those who wake at it
var untold := {}             ## name -> where it stood: it was torn down while they were away
var _at := Vector2.ZERO      ## where it stands, or stood

func standing() -> Factory.B:
	var l := s.fac.of("tent"); return l[0] if l else null
## The tent that one wakes at, or null.
func wakes(name: String) -> Factory.B: return standing() if name in sleepers else null
## On free ground before the way in, else beside another side of it.
func beside(b: Factory.B) -> Vector3:
	var c := b.center(); var far := b.size * Data.TILE * 0.5 + 0.9
	for i: int in [0, 1, 3, 2]:
		var q := c + Vector2(Factory.DIRS[(b.rot + i) % 4]) * far; var at := s.terrain.at(q)
		if s.building_at(q) == null and s.fac.wall(at, s.terrain.at(c), false) == null: return s.seats.ground(at) + Vector3.UP
	return s.seats.unbuilt(s.terrain.at(c)) + Vector3.UP

## Somebody pitched it. Who had chosen the one that stood before goes with it, and hears where to.
func pitched(p: Sim.P, b: Factory.B) -> void:
	var at := b.center()
	if _at != at: for q: Sim.P in s.players.values(): if q != p and q.name in sleepers: s.toast("The tent is pitched anew", "info", q.peer, at)
	_at = at; _take_in(p.name)
## A bed of their own again.
func leave(name: String) -> void: sleepers.erase(name); untold.erase(name)
func _take_in(name: String) -> void:
	untold.erase(name); if not name in sleepers: sleepers.append(name)
	while sleepers.size() > HELD: sleepers.pop_front()

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "tent": return false
	var b: Factory.B = s.fac.all.get(a[0]) if a.size() == 1 and a[0] is int else null
	if b and b.kind == "tent" and p.dead <= 0.0 and Factory.gap(b, p.p2()) <= T.reach and not p.name in sleepers:
		_at = b.center(); _take_in(p.name); s.toast("You will wake here", "good", p.peer)
	return true

func tick(_dt: float) -> void:
	if s.fac.of("tent").is_empty():
		if sleepers: _fell()
		return
	_at = standing().center()
	if s.measure("serpents") > 0.0: _serpents()
## One that comes up near it flattens it, and so does a rogue one that only goes by.
func _serpents() -> void:
	for e: Sim.Ent in s.ents.values():
		if e.kind != "worm" or Brood.ours(e.sub): continue
		var far: float = T.rises if e.state == "emerge" else T.passes if e.rogue and e.state == "approach" else 0.0
		if far == 0.0: continue
		for b: Factory.B in s.fac.of("tent").duplicate(): if b.center().distance_to(e.pos) <= far: s.construction.hurt(b, b.hp)
func _fell() -> void:
	for name: String in sleepers:
		var here := s.players.values().filter(func(p: Sim.P): return p.name == name)
		if here: s.toast("The tent is torn down", "bad", here[0].peer, _at)
		else: untold[name] = _at
	sleepers.clear()
	while untold.size() > HELD: untold.erase(untold.keys()[0])
func renamed(from: String, to: String, shared: bool) -> void:
	if shared: return
	if from in sleepers: sleepers.erase(from); if not to in sleepers: sleepers.append(to)
	Part.pass_on(untold, from, to)
## Once they can be told anything, see `Sim.greeted`.
func greeted(p: Sim.P) -> void:
	if untold.has(p.name): s.toast("The tent is torn down", "bad", p.peer, untold[p.name]); untold.erase(p.name)

func state() -> Dictionary: return {sleepers = sleepers.duplicate()} if sleepers else {}
func hello(_p: Sim.P) -> Dictionary: return state()
func keep() -> Dictionary: return {sleepers = sleepers.duplicate(), untold = untold.duplicate(), at = _at} if sleepers or untold else {}
func take(d: Dictionary) -> void:
	sleepers = []; untold = {}; _at = Vector2.ZERO
	var l: Variant = d.get("sleepers"); if l is Array: for n: Variant in l.slice(0, HELD): if _name(n) and not n in sleepers: sleepers.append(n)
	var u: Variant = d.get("untold"); if u is Dictionary: for n: Variant in u.keys().slice(0, HELD): if _name(n) and _place(u[n]): untold[n] = u[n]
	if _place(d.get("at")): _at = d.at
static func _name(n: Variant) -> bool: return n is String and n != "" and n.length() <= 24
static func _place(q: Variant) -> bool: return q is Vector2 and q.is_finite() and maxf(absf(q.x), absf(q.y)) <= 2048.0
