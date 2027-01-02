extends "res://tests/crew/naming.gd"
## The guest wins an ass by night while a raid is called out: it does not lie down by their bed before that is over. Then they ride a chariot without it, hang over the host's shoulder, fall and are raised:
## it waits where it was, or it comes along. Beside the body lies a lamb, for the one who kneels there could have that, too.

const LOAD := {plate = 100, gear = 50}   ## more than anybody carries without an ass
var _rail: CrewScene = load("res://tests/crew/chariots.gd").new()   ## for its track

## How far it has got from there, as it is drawn here.
func _off(b, who: int, from: Vector3) -> float: var at: Vector3 = _f(b)._place_of(_of(b, who)); return Vector2(at.x - from.x, at.z - from.z).length() if at.is_finite() else INF
func _at(b, who: int) -> Vector3: return _f(b)._place_of(_of(b, who))
func _comes(b, who: int, limit := 8.0) -> void: await b.until(func(): return _gap(b, who) < 5.0, limit, "the ass beside them")

func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var q: Sim.P = s.players[g]; var p: Player = b.w.player; var me: int = b.w.my_id; var part: Beasts = s.parts.beasts; var at := _lawn(b, 60.0); _listen(b); p.weapon = 0; s.clock = 0.4; s.rules.pranks = true
	s.techs.merge({chariots = true}); s.credits = 50000.0
	for k in [["ass", "Bill"], ["lamb", PLAIN]]: Net.send("name_set", k)
	part.bring("ass", at, 1); q.pack = {raw_spice = 5}; _put(b, at + Vector2(9, 0)); b.mark("ass")
	# 1. a raid begins while they kneel. It is called off before anybody comes
	var bed := s.fac.add("bed", Factory.tile(b.w.terrain.at(at + Vector2(0, -26))), 0); s.beds.Guest = bed.id; await b.wait_mark("kneels", 25); s.start_raid(0); s.clock = 0.9; await b.wait_mark("tame", 10); b.ok(not s.raid.is_empty() and part.tame.get("Guest") == "ass" and q.pack.is_empty(), "theirs, for 5 manna: %s" % [q.pack]); q.pack = LOAD.duplicate(); b.ok(s.pack_max(q) == Data.PACK + 60, "room for %d" % s.pack_max(q))
	var ass: int = part.mine[g]; var off := [0.0]; var lay := [false]; var t0: float = b.t; await b.until(func(): var r: PackedFloat32Array = part.herd.row(ass); off[0] = maxf(off[0], Vector2(r[1], r[2]).distance_to(q.p2())); lay[0] = lay[0] or r[4] == 4.0; return b.t - t0 > 4.0, 6, "4 s of the raid"); b.ok(not lay[0] and off[0] < 6.0, "it keeps its feet, and beside them: %.1f m at most" % off[0]); s.raid = {}; s.raid_t = 1e9
	await b.until(func(): var r: PackedFloat32Array = part.herd.row(ass); return r[4] == 4.0 and Vector2(r[1], r[2]).distance_to(bed.center()) < 2.5, 9, "it to lie by the bed when the raid is off"); s.clock = 0.4; s.fac.remove(bed); await _comes(b, g)
	# 2. a chariot, with the guest on its cart
	var y: int = _rail._row(s); if not b.ok(y > 0, "room for a track"): return
	for k in ["steel", "plate", "motor", "gear"]: s.storage[k] = 400   # with nothing to keep it in, all but 60 is gone a moment later
	_put(b, Vector2(-3, y * 2 + 6)); await b.wait(0.3)   # nobody builds from afar
	b.w.guess.act("line", ["track", range(-17, 18).map(func(x): return [Vector2i(x, y), 1])]); b.w.guess.act("build", ["stop", Vector2i(-2, y - 4), 1]); var c: Feature = b.w.feature("chariots"); await b.until(func(): return not c.stops.is_empty(), 3, "the stop to have a name")
	var stop: Factory.B = s.fac.machines.filter(func(o): return o.kind == "stop")[0]; Net.send("chariot_buy", [stop.id]); await b.until(func(): return _rail._id(b) != 0 and b.w.ents.view.has(_rail._id(b)), 3, "the chariot"); b.mark("bought")
	await b.wait_mark("seated", 25); var e: Dictionary = b.w.ents.view[_rail._id(b)]; _put(b, e.pos + Vector2(0, 3.0)); await b.wait(0.2); await b.look_at(b.w.terrain.at(e.pos) + Vector3.UP); await b.press(KEY_E); await b.until(func(): return p.on == e.id and p.seat == 8, 1, "the reins")
	var from: Vector3 = _at(b, g); var start: Vector2 = e.pos; var most := [0.0]; b.key(KEY_W, true); await b.until(func(): most[0] = maxf(most[0], _off(b, g, from)); return e.pos.distance_to(start) > 24.0, 14, "24 m on the way"); b.key(KEY_W, false); b.key(KEY_S, true); await b.until(func(): return _rail._speed(b) < 0.05, 8, "it to stand"); b.key(KEY_S, false)
	b.ok(most[0] < 4.0, "the ass waits: %.1f m" % most[0]); await b.press(KEY_E); b.mark("there"); await b.wait_mark("off", 10); await _comes(b, g); await b.wait_mark("beside", 10)
	# 3. over a shoulder
	_put(b, at + Vector2(3, 0)); await b.wait_mark("lawn", 15); await _comes(b, g); var people: Dictionary = b.w.ents.people; var face := func() -> void: var d: Vector3 = people[g].at - p.pos; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.15
	await b.until(func(): face.call(); b.key(KEY_W, p.pos.distance_to(people[g].at) > 1.7); return p.target.get("use", "") == "lift" and p.target.id == g, 6, "the prompt to carry the guest"); b.key(KEY_W, false)
	await b.press(KEY_E); await b.until(func(): return q.on == -me, 1, "the guest on the shoulder"); await b.wait(0.4); p.yaw = 0.0; b.key(KEY_W, true); start = p.p2(); most[0] = 0.0; await b.until(func(): most[0] = maxf(most[0], _gap(b, g)); return p.p2().distance_to(start) > 12.0, 7, "12 m with them"); b.key(KEY_W, false); await b.press(KEY_E); await b.until(func(): return q.on == 0, 1, "them on the ground"); b.ok(most[0] < 6.5, "it comes along: %.1f m at most" % most[0]); b.mark("down")
	# 4. fallen, and raised where they lie
	await b.wait_mark("stands", 15); p.weapon = 0; var lie: Vector2 = q.p2(); s.players[me].pack = {raw_spice = 5}; var lamb: int = part.bring("lamb", lie + Vector2(2.6, 1.0), 1); s.harm.take_hit(q, 200.0, lie, false, ""); b.ok(q.dead > 100.0, "down"); await b.until(func(): return b.w.feature("lazarus").bodies.has(g) and people[g].get("dead", false), 2, "the body")
	from = _at(b, g); most[0] = 0.0; _put(b, lie + Vector2(0, 1.6)); await b.wait(0.4); face.call(); await b.wait(0.2); b.key(KEY_ALT, true); await b.until(func(): most[0] = maxf(most[0], _off(b, g, from)); return q.dead == 0.0, 13, "the guest to rise"); b.key(KEY_ALT, false)
	b.ok(most[0] < 4.0, "the ass waits by them: %.1f m" % most[0]); b.ok(part.herd.row(lamb)[5] == 0.0 and not part.tame.has("Host") and s.players[me].pack == {raw_spice = 5}, "whoever kneels to a friend wins no lamb"); b.ok(q.pack == {plate = 50, gear = 25}, "half of the load: %s" % [q.pack]); await b.wait_mark("up", 20); await _comes(b, g)

func guest(b) -> void:
	var p: Player = b.w.player; var me: int = b.w.my_id; var f := _f(b); var at := _lawn(b, 60.0); _listen(b); p.weapon = 0; await b.wait_mark("ass"); _put(b, at - Vector2(9, 0)); await b.until(func(): return _wild(b, "ass") != [] and f.called("ass") == "Bill", 3, "an ass called Bill")
	await _win(b, "ass", func(): b.mark("kneels")); await b.until(func(): return _count("Bill follows you. It carries 60 for you.") == 1, 2, "what it is good for"); await b.until(func(): return b.w.pack_max() == 180 and b.w.pack_load() == 150, 3, "a load nobody carries alone")
	# 2. on the cart
	await b.wait_mark("bought", 20); await b.until(func(): return _rail._id(b) != 0 and b.w.ents.view.has(_rail._id(b)) and _rail._speed(b) == 0.0, 5, "the chariot"); await b.wait(0.7); var id: int = _rail._id(b); var cart: Vector3 = b.w.feature("chariots")._car(id, 1).origin; _put(b, Vector2(cart.x, cart.z + 2.6)); await _comes(b, me, 12.0)
	await b.look_at(cart + Vector3.UP * 0.8); b.ok(p.target.get("text", "") == "Climb on", "a word at the cart: %s" % [p.target.get("text", "")]); await b.press(KEY_E); b.ok(p.on == id, "on the bench"); await b.wait(0.7); var from: Vector3 = _at(b, me); var most := [0.0]; b.mark("seated")
	await b.until(func(): most[0] = maxf(most[0], _off(b, me, from)); return b.heard("there"), 40, "the ride"); await b.wait_mark("there"); b.ok(most[0] < 4.0 and p.pos.distance_to(from) > 18.0, "the ass waits, %.1f m, and is %.0f m behind" % [most[0], p.pos.distance_to(from)])
	await b.press(KEY_E); await b.until(func(): return p.on == 0 and p.grounded, 3, "the ground"); b.mark("off"); await _comes(b, me); b.mark("beside")
	# 3. and over the shoulder
	_put(b, at); await b.wait(0.3); await _comes(b, me, 12.0); b.mark("lawn"); await b.until(func(): return p.on < 0, 15, "a shoulder"); most[0] = 0.0; await b.until(func(): most[0] = maxf(most[0], _gap(b, me)); return b.heard("down"), 12, "the way"); await b.wait_mark("down"); b.ok(most[0] < 6.5, "it comes along: %.1f m at most" % most[0])
	# 4. fallen
	await b.until(func(): return p.on == 0 and p.grounded and p.hands(), 4, "your own feet"); await _comes(b, me); b.mark("stands"); await b.until(func(): return p.dead, 8, "to fall"); await b.until(func(): return not p.dead, 20, "to be raised"); await b.until(func(): return p.hands() and p.grounded, 3, "your own feet"); await b.until(func(): return b.w.pack_load() == 75, 2, "half of the load"); b.mark("up")
	b.key(KEY_W, true); await b.wait(1.5); b.key(KEY_W, false); await _comes(b, me); await b.until(func(): return _see(b, _at(b, me)) == "Send Bill away", 4, "it is still yours")
