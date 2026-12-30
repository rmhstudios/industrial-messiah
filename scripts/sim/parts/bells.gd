class_name Bells extends Part
## Golden bells, pinned on a friend from behind. They ring with every step, and serpents hear them. Nobody is told who did it until they
## come off: neither a message nor what the clients are sent may give it away before. So only you are told how many you have left.
## Their serpents are not those of the works: bells neither draw one off the harvesters nor bring one upon them, and they kill nobody.

const B := Data.BELLS; const FAR := 4.0; const KNEEL := 15; const LINE := 30.0   ## FAR: metres at which the host still believes the pinner's machine. KNEEL: the pose, as in Figures. LINE: seconds a line may stand still, see Net.LONGEST
var have := {}    ## peer -> bells in hand
var worn := {}    ## peer -> {by, t, knelt, stood}: whose doing, or "" if they pinned them on themselves, seconds worn, seconds on their knees, and have they stood since
var _owed := {}   ## peer -> [[when, how much]]: blows of serpents their machine may not have answered yet
var call_ := 0.0  ## seconds of steps that rang since the last one came, or since somebody has worn any

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"cast_bells":
			if p.dead <= 0.0: _cast(p)
			_tell(p)
		"pin_bells":
			var q: Sim.P = s.players.get(a[0]) if a and a[0] is int else null; if q: _pin(p, q)
			_tell(p)   # their machine has taken one off already, and may be wrong
		_: return false
	return true
func _tell(p: Sim.P) -> void: s.emit.call("bells", [have.get(p.peer, 0)], p.peer)
func hello(p: Sim.P) -> Dictionary: return {n = have.get(p.peer, 0)}
func _cast(p: Sim.P) -> void:
	if have.has(p.peer): s.toast("You carry bells already", "bad", p.peer); return
	if s._at(p, "workshop") == null: return
	if not s.can_afford(B.cost): s.toast("Not enough materials in company storage", "bad", p.peer); return
	s.pay(B.cost); have[p.peer] = B.most
func _pin(p: Sim.P, q: Sim.P) -> void:
	if not have.has(p.peer) or worn.has(q.peer) or p.dead > 0.0 or not _afoot(p) or not _afoot(q) or s._safe(q): return
	if p != q and not s.may_prank(p, q) or not (_near(p, q) if s.trust else _sees(p, q)): return
	have[p.peer] -= 1; if have[p.peer] <= 0: have.erase(p.peer)
	worn[q.peer] = {by = "" if p == q else p.name, t = 0.0, knelt = 0.0, stood = false}
static func _afoot(p: Sim.P) -> bool: return p.vehicle == 0 and p.worm == 0 and Sim.stands(p.on, p.seat)
static func _kneels(p: Sim.P) -> bool: return p.anim & 31 == KNEEL
## The pinner's machine saw whether it was from behind, on broken steps or on their own knees. The host would judge it by where they stand by now:
## who lets go of the key right after may be seen standing before the request is here.
static func _near(p: Sim.P, q: Sim.P) -> bool: return p.pos.distance_to(q.pos) <= FAR
static func _sees(p: Sim.P, q: Sim.P) -> bool:
	if p == q: return _kneels(p)
	return p.sneak and p.pos.distance_to(q.pos) <= B.pin and Vector2(-sin(q.yaw), -cos(q.yaw)).dot(p.p2().direction_to(q.p2())) > B.back

func tick(dt: float) -> void:
	for k: int in worn.keys():
		var p: Sim.P = s.players[k]; var w: Dictionary = worn[k]; w.t += dt
		if not _kneels(p): w.stood = true; w.knelt = 0.0
		elif w.stood: w.knelt += dt   # whoever pinned them on their own robe is still kneeling from that
		# `fair` is also false while somebody loads, but nobody pins bells on them then: here it can only have become so by their own wish
		if w.t > B.time - 0.001 or w.knelt > B.kneel - 0.001 or p.dead > 0.0 or w.by != "" and not (s.rules.pranks and (p.fair or s.parts.games.plays(p))): _off(p)
## They come off, and now everybody reads whose doing it was.
func _off(p: Sim.P) -> void:
	var by: String = worn[p.peer].by; worn.erase(p.peer); if by == "": return
	s.toast("%s had hanged bells upon %s." % [by, p.name]); s.happen("belled", by, [p.name])
func left(p: Sim.P) -> void:
	if worn.has(p.peer): _off(p)
	have.erase(p.peer); _owed.erase(p.peer)
func luggage(p: Sim.P) -> Dictionary:
	var r := {}; if have.has(p.peer): r.n = have[p.peer]
	if worn.has(p.peer): r.by = worn[p.peer].by; r.t = worn[p.peer].t
	return r
func unpack(p: Sim.P, d: Dictionary) -> void:
	if d.get("n") is int and d.n > 0: have[p.peer] = mini(d.n, B.most)
	if d.get("by") is String: worn[p.peer] = {by = d.by.left(20), t = Passing.num(d.get("t"), 0.0, B.time, 0.0), knelt = 0.0, stood = false}
func state() -> Dictionary: return {worn = worn.keys()} if worn else {}

func noises() -> Array:
	var r := []
	for k: int in worn: var p: Sim.P = s.players[k]; if p.moving and p.dead <= 0.0 and _afoot(p) and not s.terrain.is_rock(p.pos.x, p.pos.z) and p.pos.y < s.terrain.height(p.pos.x, p.pos.z) + 3.0: r.append([p.p2(), B.noise, 0, k])
	return r
func second() -> void:
	var l := noises(); if worn.is_empty(): call_ = 0.0
	if s.calm():   # none begins, and one that a joke called goes home
		for e: Sim.Ent in s.ents.values(): if e.kind == "worm" and e.home != 0 and e.driver == 0 and e.state != "leave": e.state = "leave"; e.t = 0.0
		return
	if s.ents.values().any(func(e): return e.kind == "worm" and e.home != 0): return   # one at a time
	if l: call_ += 1.0   # it does not fall while they stand, or somebody who rests now and then would never see one
	if call_ >= B.call and l: call_ = 0.0; var n: Array = l[s.rng.randi() % l.size()]; s.spawn_worm(n[0], false, true, "", "", n[3])
## A serpent that bells have called takes nobody's life for a joke, theirs who wear them or anybody else's, worn still or not. Any other
## bites a wearer like everybody, or bells would be a cheap life insurance. Online their machine answers a blow a moment later, so the one before may still be on its way.
func spare(p: Sim.P, n: float, e: Sim.Ent) -> float:
	if e.home == 0: return n
	var l: Array = _owed.get(p.peer, []).filter(func(o): return s.time - o[0] < LINE); var through := clampf(p.hp - l.reduce(func(sum, o): return sum + o[1], 0.0) - B.spare, 0.0, n)
	if s.trust and through > 0.0: l.append([s.time, through])
	_owed[p.peer] = l; return through
