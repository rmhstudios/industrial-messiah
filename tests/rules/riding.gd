extends "res://tests/rules_spec.gd"
## Riding along, on friends' vehicles and on serpents.

## The body of a worm through everything it does: no ring spins round, folds or jumps, the picture does not depend on the frame rate, and the tail goes under before it is taken away.
func _crawl(fps: float) -> Dictionary:
	var ter := Sim.new(5).terrain; var count := NativeWorms.new(); count.setup(ter.nat); var yaw := 0.3; var pos := Data.erg_center(0) + Vector2(sin(yaw), cos(yaw)) * 60.0; var r := {spin = 0.0, fold = 0.0, jump = 0.0, marks = []}; var was := []; var vel := []
	for q in [["approach", 4, 15.0, 0.0], ["emerge", 5, 0.0, 0.0], ["circle", 12, 9.0, 0.32], ["ride", 6, 21.0, 0.0], ["leave", 26, 12.0, 0.0]]:
		for i in int(q[1] * fps):
			var dt := 1.0 / fps; yaw += q[3] * dt * 0.5; pos += Vector2(-sin(yaw), -cos(yaw)) * float(q[2]) * dt; yaw += q[3] * dt * 0.5; count.begin(); count.step(1, q[0], (i + 1) * dt, pos, yaw, 1.0, dt); var l: Array = count.rings(); var v := []
			for k in l.size():
				var x: Transform3D = l[k]; var o: Transform3D = was[k] if was else x; v.append((x.origin - o.origin) * fps); if x.origin.y < ter.height(x.origin.x, x.origin.z) - 5.0 or not was: continue
				r.spin = maxf(r.spin, x.basis.y.normalized().angle_to(o.basis.y.normalized()) * fps); if vel and (q[0] != "leave" or i < 6 * fps): r.jump = maxf(r.jump, v[k].distance_to(vel[k]))
				if k > 0: r.fold = maxf(r.fold, rad_to_deg(x.basis.z.normalized().angle_to((l[k - 1] as Transform3D).basis.z.normalized())))
			vel = v if was else []; was = l; if i % int(fps) == 0 and q[0] != "leave": r.marks.append_array([l[0].origin, l[12].origin])
	r.under = count.under(1); return r
func test_worm_crawl() -> void:
	var a := _crawl(60.0); var b := _crawl(20.0); var off := 0.0; for i in a.marks.size(): off = maxf(off, a.marks[i].distance_to(b.marks[i]))
	ok(a.spin < 6.0, "no ring spins round, %.1f rad/s" % a.spin); ok(a.fold < 45.0, "no fold, %.0f degrees between two rings" % a.fold); ok(a.jump < 5.0, "no jump, %.1f m/s from one frame to the next" % a.jump)
	ok(off < 2.5, "the same at 20 and 60 pictures a second, %.2f m apart" % off); ok(a.under and b.under, "the tail is under at the end")
	var s := Sim.new(5); var count := NativeWorms.new(); count.setup(s.terrain.nat); var c := Data.erg_center(0); count.begin(); count.step(1, "circle", 1.0, c, 0.0, 1.0, 0.016); var from := s.terrain.at(c + Vector2(9, 14)); count.grab(1, from); var last := from; var far := 0.0
	for i in 61: var p := count.climb(1, from, i / 60.0); far = maxf(far, p.distance_to(last)); last = p
	ok(far < 0.8 and last.distance_to(count.seat(1)) < 0.05, "climbs on without a jump, %.2f m at most, and ends on the seat" % far)

## A full serpent: one ring swells and nothing else changes, struck from inside it writhes and comes to rest. Beside its twin, which is left alone.
func test_worm_full() -> void:
	var land := Terrain.new(7); var c := Data.erg_center(0); var a := NativeWorms.new(); var b := NativeWorms.new(); for count in [a, b]: count.setup(land.nat)
	var at := {t = 0.0, pos = c, yaw = 0.3}; var move := func() -> void: at.t += 1.0 / 60; at.yaw += 0.2 / 60; at.pos += Vector2(-sin(at.yaw), -cos(at.yaw)) * 9.0 / 60; for count in [a, b]: count.begin(); count.step(1, "circle", at.t, at.pos, at.yaw, 1.0, 1.0 / 60)
	for i in 180: move.call()
	a.bulge(1, 1.0, 11.0); move.call(); var apart := 0.0; var r: Array = a.rings(); var q: Array = b.rings(); var wide := func(k: int) -> float: return r[k].basis.x.length() / q[k].basis.x.length()
	for k in range(1, r.size()): apart = maxf(apart, absf(r[k].origin.distance_to(r[k - 1].origin) / q[k].origin.distance_to(q[k - 1].origin) - 1.0))
	ok(absf(wide.call(11) - 1.45) < 0.03, "the ring with them in it is %.2f times as wide" % wide.call(11)); ok(absf(wide.call(0) - 1.0) < 0.02 and absf(wide.call(23) - 1.0) < 0.02, "neck and tail are as ever"); ok(apart < 0.03, "no ring comes nearer to the next, %.3f" % apart); ok(r[11].origin.y > q[11].origin.y + 0.5, "and it lies on the ground, not in it")
	var x: Transform3D = a.belly(1); ok(x.origin.distance_to(r[11].origin) < 0.01 and -x.basis.z.dot(-r[11].basis.z.normalized()) > 0.9 and x.basis.y == Vector3.UP, "the belly is there, level, and looks where it goes")
	a.bulge(1, 0.0, 11.0); a.writhe(1); var far := 0.0; var late := 0.0; var jump := 0.0; var was := 0.0
	for i in 240:
		move.call(); r = a.rings(); q = b.rings(); var off: Vector3 = r[11].origin - q[11].origin; var side: float = off.dot(q[11].basis.x.normalized()); jump = maxf(jump, absf(side - was)); was = side; ok(r.all(func(m): return m.is_finite()), "a number"); if i < 30: far = maxf(far, absf(side))
		if i > 180: late = maxf(late, off.length())
		if i == 60: a.writhe(1)
	ok(far > 0.5, "it writhes, %.2f m to the side" % far); ok(late < 0.05, "and rests, %.3f m" % late); ok(jump < 0.25, "never by a jerk, %.2f m in a frame" % jump)
	a.bulge(9, 1.0, 11.0); a.writhe(9); ok(a.belly(9) == Transform3D.IDENTITY and not a.known(9), "nobody knows that one")
# ---------------------------------------------------------------- riding along
func test_along() -> void:
	var s := sim(); s.raid_t = 1e9; for i in 6: s.join(i + 1, "P%d" % (i + 1))
	var e := s.spawn("harvester", Vector2(60, 60)); for p in s.players.values(): p.pos = s.terrain.at(Vector2(63, 60))
	s.request(2, "along", [e.id, 0]); ok(s.players[2].on == 0, "nobody at the wheel, no ride"); s.request(1, "enter", [e.id])
	for i in [2, 3, 4, 5]: s.request(i, "along", [e.id, 0])
	ok(s.seats.held_by(e.id).map(func(p): return p.seat) == [0, 1, 2] and s.players[5].on == 0, "three on the roof, the fourth walks")
	e.pos += Vector2(200, 0); run(s, 0.2); ok(s.players[3].p2().distance_to(e.pos) < 3.0, "carried along"); s.request(1, "exit", [e.pos, 0.0, 0.0]); run(s, 0.2); ok(s.players[2].on == e.id, "they stay when the driver goes")
	s.ents.erase(e.id); s.seats.holder_gone(e.id); run(s, 0.2); ok(s.seats.held_by(e.id).is_empty() and s.players[2].p2().distance_to(e.pos) < 6.0, "set down where it was")
## Who may climb on, and on what. A refusal of the last place says so, all others are silent.
func test_along_whom() -> void:
	for k in [["harvester", ""], ["thopter", ""], ["airlifter", ""], ["harvester", "leviathan"], ["harvester", "behemoth"]]:
		var got := []; var setup := pair(got); var world: Sim = setup[0]; var pilgrim: Sim.P = setup[1]; var b: Sim.P = setup[2]; world.ents.clear(); var e := world.spawn(k[0], b.p2() + Vector2(3, 0), k[1]); e.y = b.pos.y; b.vehicle = e.id; e.driver = 2; var count: int = Data.VILLAGE.seats.get(k[1] if k[1] else k[0], 0); pilgrim.pos = world.terrain.at(b.p2())
		got.clear(); world.request(1, "along", [e.id, maxi(count - 1, 0)]); ok(pilgrim.on == (e.id if count else 0) and pilgrim.seat == maxi(count - 1, 0), "%s: the place they wished for" % [k]); world.seats.let_go(pilgrim)
		var no := func(why: String) -> void: world.request(1, "along", [e.id, 0]); ok(pilgrim.on in [0, -2] and world.seats.held_by(e.id).is_empty(), "%s: not %s" % [k, why])
		pilgrim.pos = b.pos + Vector3(80, 0, 0); no.call("from 80 m"); pilgrim.pos = b.pos; pilgrim.vehicle = 77; no.call("at another wheel"); pilgrim.vehicle = 0; pilgrim.worm = 77; no.call("from a serpent"); pilgrim.worm = 0; pilgrim.on = -2; no.call("off a shoulder"); pilgrim.on = 0; pilgrim.dead = 5.0; no.call("fallen"); pilgrim.dead = 0.0
		if e.kind in Data.FLIES: e.y += 40.0; no.call("high above"); e.y -= 40.0
		else: e.lift = 0.5; no.call("in the air"); e.lift = 0.0
		for junk in [[], ["x"], [null, 0], [e.id], [e.id, "x"], [e.id + 5, 0], [pilgrim.peer, 0]]: world.request(1, "along", junk); ok(pilgrim.on == 0 or junk and junk[0] is int and junk[0] == e.id, "nonsense: %s" % [junk]); world.seats.let_go(pilgrim)
		for seat in [-1, 9, 100, 255]: world.request(1, "along", [e.id, seat]); ok(pilgrim.on == (e.id if count else 0) and pilgrim.seat < maxi(count, 1), "%s: seat %d is none, so another" % [k, seat]); world.seats.let_go(pilgrim)
		for i in count: var p := world.join(10 + i, "R%d" % i); p.pos = b.pos; world.request(p.peer, "along", [e.id, 0]); ok(p.on == e.id and p.seat == i, "%s: one after the other" % [k])
		got.clear(); world.request(1, "along", [e.id, 1]); ok(pilgrim.on == 0 and said_(got, "toast") == ([["No room left", "bad"]] if count else []), "%s: full, and says so: %s" % [k, got])
	var g := SimCrawlers.gap("harvester", "", Vector2.ZERO, 0.0, Vector2(9, 0)); ok(g == 5.0, "9 m from the middle are 5 from the side: %.1f" % g)
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; s.ents.clear(); var h := s.spawn("harvester", a.p2() + Vector2(9.2, 0)); h.driver = 2; q[2].vehicle = h.id; s.request(1, "along", [h.id, 0]); ok(a.on == 0, "not from 5.2 m"); s.trust = true; s.request(1, "along", [h.id, 0]); ok(a.on == h.id, "but where the line is long")
## Whoever sits behind somebody is not on the ground: no raider, no serpent and no sun gets at them.
func test_along_safe() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); s.clock = 0.5; var h := s.spawn("harvester", a.p2()); h.maxhp = 1e6; h.hp = 1e6; b.pos = a.pos; s.request(2, "enter", [h.id]); s.request(1, "along", [h.id, 0]); s.tick(); ok(a.on == h.id and not s.afoot(a), "riding")
	var e := s.spawn("enemy", h.pos + Vector2(3, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.state = "walk"; run(s, 12.0); ok(a.hp == 100.0, "a raider beside them for 12 s: %.0f health" % a.hp); run(s, 3.0)
	e.pos = a.p2() + Vector2(0, 1); e.yaw = 0.0; e.dist = 1.0; s.raiders.strike(e, Data.ENEMIES.raider); ok(a.hp == 100.0, "no blow finds them"); s.ents.erase(e.id); a.moving = true; a.run = true; ok(not s.serpents.noises().any(func(count): return count[2] == 0), "no serpent hears their feet")
	var w := serpent(s, a.p2()); s.jaws.bite(w); ok(a.hp == 100.0 and s.parts.jonah.bites == 0, "nor swallows them"); h.hp = 100.0; s.jaws.bite(w); s.tick(); ok(not s.ents.has(h.id) and a.on == 0 and absf(a.pos.y - s.terrain.height(a.pos.x, a.pos.z)) < 0.01, "cast down: they stand beside it")
	s.request(1, "leave_seat", []); ok(a.on == 0, "off is off")
## A serpent with a rider takes four more. When the rider goes, all go.
func test_along_serpent() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; w.sub = "brood"; s.gear = {Ada = ["hooks"]}; b.pos = a.pos; s.request(2, "along", [w.id, 0]); ok(b.on == 0, "not on one that nobody rides"); s.request(1, "mount", []); ok(a.worm == w.id, "Ada rides")
	var ring := Village.ring3(w); ok(absf(ring.distance_to(w.pos) - 25.7) < 0.1 and (ring - w.pos).dot(Vector2(sin(w.yaw), cos(w.yaw))) > 25.0, "its third ring is behind its head"); b.pos = s.terrain.at(ring + Vector2(14.5, 0)); s.request(2, "along", [w.id, 0]); ok(b.on == 0, "not from 14.5 m"); b.pos = s.terrain.at(ring + Vector2(13.5, 0)); s.request(2, "along", [w.id, 0]); ok(b.on == w.id and b.seat == 0 and not s.seats.in_belly(b), "from 13.5 m, and with no hooks")
	for i in 4: var p := s.join(3 + i, "R%d" % i); p.pos = s.terrain.at(ring); got.clear(); s.request(p.peer, "along", [w.id, 0]); ok(p.on == (w.id if i < 3 else 0) and p.seat == (i + 1 if i < 3 else 0), "number %d" % (i + 2)); ok(said_(got, "toast") == ([["No room left", "bad"]] if i == 3 else []), "the fifth hears that there is no room: %s" % [got])
	s.tick(); ok(s.players[3].p2().distance_to(w.pos) > 25.0, "they are where they sit"); s.players[6].pos = s.terrain.at(Vector2(0, 60)); s.jaws.bite(serpent(s, b.p2())); ok(s.parts.jonah.bites == 0 and b.hp == 100.0, "another serpent swallows none of them")
	var there := b.p2(); s.request(1, "dismount", []); s.tick(); ok(s.seats.held_by(w.id).is_empty() and b.p2().distance_to(there) < 3.0, "the rider goes, and they go where they are: %.1f m" % b.p2().distance_to(there))
	w.driver = 0; w.state = "circle"; s.request(1, "mount", []); s.leave(1); b.on = w.id; s.tick(); ok(b.on == 0, "also when the rider has left the game")
## A hard turn throws the last one off: a prank, so it is refused by the same rule and rests by the same clock.
func test_along_shake() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; w.state = "stage"; s.gear = {Ada = ["hooks"]}; a.worm = w.id; w.driver = 1; var l := [b]; var told := Probe_.new(); s.add_part("probe", told); for i in 3: l.append(s.join(3 + i, "R%d" % i))
	for i in 4: s.seats.hold(l[i], w.id, i)
	var on := func() -> Array: return l.map(func(p): return p.on != 0)
	s.request(2, "along_shake", []); ok(on.call() == [true, true, true, true], "only the rider"); w.yaw = 0.0; s.tick(); w.yaw = 0.1; s.tick(); got.clear(); told.told.clear(); s.request(1, "along_shake", []); ok(on.call() == [true, true, true, false], "the last place first")
	var v: Vector3 = said_(got, "flung")[0][0]; ok(said_(got, "flung").size() == 1 and said_(got, "flung")[0][1] == 1 and got.filter(func(g): return g[0] == "flung")[0][2] == 5, "only they fly, and hear whose doing it is"); var ahead := Vector3(-sin(w.yaw), 0, -cos(w.yaw)); var right := Vector3(cos(w.yaw), 0, -sin(w.yaw)); ok(absf(v.dot(ahead) - 21.0) < 0.01 and absf(v.dot(right) - 14.0) < 0.01 and v.y == 7.0, "turning left throws to the right: %s" % v)
	ok(said_(got, "toast") == [["Ada shook R2 off the serpent.", "info"]] and told.told == [["thrown", "Ada", ["R2"]]] and s.parts.carry.blame[5][0] == "Ada", "everybody reads who did it: %s, %s" % [got, told.told]); ok(s.parts.carry.chain.has(5), "it counts with all other pranks")
	s.request(1, "along_shake", []); run(s, 2.8); s.request(1, "along_shake", []); ok(on.call() == [true, true, true, false], "3 s rest"); run(s, 0.3); w.yaw -= 0.1; s.tick(); got.clear(); s.request(1, "along_shake", []); ok(on.call() == [true, true, false, false] and said_(got, "flung")[0][0].dot(Vector3(cos(w.yaw), 0, -sin(w.yaw))) < -13.9, "then the next, to the other side")
	run(s, 3.2); l[1].fair = false; got.clear(); s.request(1, "along_shake", []); ok(on.call() == [true, true, false, false] and got.is_empty(), "who opted out stays, and nobody else goes for them"); l[1].fair = true; s.rules.pranks = false; s.request(1, "along_shake", []); ok(on.call() == [true, true, false, false], "nor where the host forbids it"); s.rules.pranks = true
	s.parts.carry.rest[3] = s.time + 5.0; s.request(1, "along_shake", []); ok(on.call() == [true, true, false, false], "nor while they rest from another prank"); s.parts.carry.rest.clear(); s.seats.hold(l[3], -3, 0); s.request(1, "along_shake", []); ok(on.call()[1] == false and l[3].on == 0, "whoever they carry falls too"); a.worm = 0; run(s, 4.0); s.request(1, "along_shake", []); ok(b.on == w.id, "nor by somebody who rides no more")
## Whoever is on its back is not in its belly: they stay when it gives back whom it swallowed, however that comes.
func test_along_belly() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; var part: Part = s.parts.jonah; s.gear = {Cy = ["hooks"]}; var c := s.join(3, "Cy"); s.join(4, "Di"); w.sub = "brood"
	var into := func() -> void: w.state = "circle"; w.t = 0.0; w.driver = 0; c.worm = 0; c.pos = s.terrain.at(w.pos + Vector2(90, 0)); part.bites = 0; part._grace.clear(); a.hp = 100.0; a.pos = s.terrain.at(w.pos); s.jaws.bite(w); s.tick(); c.pos = s.terrain.at(w.pos); s.request(3, "mount", [w.id]); s.seats.hold(b, w.id, 0); got.clear(); ok(a.on == w.id and s.seats.in_belly(a) and c.worm == w.id and b.on == w.id and not s.seats.in_belly(b), "Ada in it, Cy at its head, Bo behind him")
	into.call(); b.fair = false; s.request(3, "cough", [w.id]); ok(a.on == 0 and b.on == w.id and said_(got, "coughed").map(func(d): return d[0]) == [1], "coughing gives back Ada alone: %s" % [said_(got, "coughed")]); ok(["The serpent coughed up Ada", "good"] in said_(got, "toast"), "and nobody else is named")
	got.clear(); s.request(3, "cough", [w.id]); ok(b.on == w.id and said_(got, "coughed").is_empty(), "an empty belly has nothing to cough up")
	into.call(); part._full[w.id].left = 0.01; s.tick(); ok(a.on == 0 and b.on == w.id and said_(got, "coughed").map(func(d): return [d[0], d[3]]) == [[1, "land"]], "time runs out for those inside: %s" % [said_(got, "coughed")])
	into.call(); s.leave(1); s.tick(); ok(not part.full(w.id) and b.on == w.id and w.state == "ride", "nobody in it any more, and it carries on"); s.tick(); ok(said_(got, "coughed").is_empty(), "nobody is thrown out")
	# four on its back take no room in its belly
	q = pair(); s = q[0]; w = q[3]; part = s.parts.jonah; q[2].pos = s.terrain.at(Vector2(0, 0)); for i in 4: s.seats.hold(s.join(10 + i, "R%d" % i), w.id, i)
	s.jaws.bite(w); ok(q[1].on == w.id and s.seats.in_belly(q[1]), "there is room for all in there")
## With a friend on the shoulder nobody climbs into a seat, and who hangs there is as safe as whoever carries them.
func test_along_load() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); var h := s.spawn("harvester", a.p2()); h.maxhp = 1e6; h.hp = 1e6; h.driver = 9; b.pos = a.pos; s.seats.hold(b, -1, 0); ok(s.afoot(b), "carried on foot, all goes for them that goes for whoever carries")
	s.request(1, "along", [h.id, 0]); ok(a.on == 0 and b.on == -1, "set them down first"); s.seats.let_go(b, a.pos); s.request(1, "along", [h.id, 0]); ok(a.on == h.id, "then"); s.seats.hold(b, -1, 0); ok(b.on == -1 and not s.afoot(b), "with a carrier who is aboard they are out of reach")
	var e := s.spawn("enemy", h.pos + Vector2(3, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.state = "walk"; s.clock = 0.5; run(s, 8.0); ok(b.hp == 100.0, "no raider gets at them: %.0f health" % b.hp)
	e.pos = b.p2() + Vector2(0, 1); e.yaw = 0.0; e.dist = 1.0; s.raiders.strike(e, Data.ENEMIES.raider); ok(b.hp == 100.0 and b.on == -1, "no blow"); s.jaws.bite(serpent(s, b.p2())); ok(s.parts.jonah.bites == 0 and b.hp == 100.0, "no serpent"); s.parts.scapegoat.goat = b.name; ok(s.parts.scapegoat.bait().z == -1.0, "and no bait")
	s.seats.let_go(a, a.pos); ok(s.afoot(b) and s.parts.scapegoat.bait().z > 0.0, "on the ground again they are")
## A serpent held back.
func test_steer_slow() -> void:
	var s := Sim.new(5); var c := Data.erg_center(0); var to := SimWorms.steer_worm(s.terrain, c, 0.3, 0.3, Data.TICK, true, Data.VILLAGE.held_back); ok(absf(Vector2(to.x, to.y).distance_to(c) - 0.9) < 0.001, "9 m/s"); to = SimWorms.steer_worm(s.terrain, c, 0.3, 0.3, Data.TICK); ok(absf(Vector2(to.x, to.y).distance_to(c) - 2.1) < 0.001, "21 as ever")
## The places behind the rider lie on the hide, in a row, and face the way it goes.
func test_worm_back() -> void:
	var s := Sim.new(5); var count := NativeWorms.new(); count.setup(s.terrain.nat); var c := Data.erg_center(0); var yaw := 0.3; var pos := c
	for i in 240: yaw += 0.4 / 60.0; pos += Vector2(-sin(yaw), -cos(yaw)) * 21.0 / 60.0; count.begin(); count.step(1, "ride", 3.0 + i / 60.0, pos, yaw, 1.0, 1.0 / 60.0)
	ok((count.back(1, 2) as Transform3D).origin.is_equal_approx(count.seat(1)), "ring 2 is the rider's"); var last := count.seat(1)
	for k in [3, 4, 5, 6]:
		var x: Transform3D = count.back(1, k); var way := (last - x.origin).normalized(); ok(last.distance_to(x.origin) > 4.6 and last.distance_to(x.origin) < 6.9 and (-x.basis.z).dot(way) > 0.8, "ring %d: %.1f m behind the one before, looking ahead" % [k, last.distance_to(x.origin)]); last = x.origin
		ok(x.basis.is_equal_approx(x.basis.orthonormalized()) and x.basis.y.y > 0.8 and x.basis.determinant() > 0.0 and x.origin.y > s.terrain.height(x.origin.x, x.origin.z) + 4.0, "upright, not scaled, on top")
	ok(count.back(9, 3) == Transform3D.IDENTITY and count.back(1, 99).is_finite() and count.back(1, -3).is_finite(), "nonsense harms nobody")
## A body on a roof stays there, whatever stands under it, for as long as the roof does. Under it, it gives way as before.
func test_body_roof() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); s.credits = 1e9; a.pos = s.terrain.at(Vector2(24, 24)); s.request(1, "build", ["room", Vector2i(16, 16), 0]); var roof: Factory.B = s.fac.piece(Vector2i(17, 17), 1); ok(roof != null, "a room with a roof")
	var top := roof.level + Data.ROOM_H + 0.25; s.fac.add("crate", Vector2i(17, 17), 0); b.pos = Vector3(35, top, 35); got.clear(); s.harm.kill_player(b); ok(b.pos.is_equal_approx(Vector3(35, top, 35)) and said_(got, "laid") == [[2, b.pos]], "on the roof over a chest: %s" % b.pos); run(s, 1.0); ok(absf(b.pos.y - top) < 0.01 and said_(got, "laid").size() == 1, "and stays there")
	for r in s.fac.shell.values().filter(func(o): return o.def.layer == 1): s.fac.remove(r)
	s.tick(); ok(b.pos.y < top - 2.0 and s.fac.at(Factory.tile(b.pos)) == null and said_(got, "laid").size() == 2, "the roof is gone: down, and not into the chest"); b.dead = 0.0; s.parts.lazarus.bodies.clear(); b.pos = s.terrain.at(Vector2(35, 35)); s.harm.kill_player(b); ok(s.fac.at(Factory.tile(b.pos)) == null, "under it as ever")
## From a seat a jawbone meets raiders beside it, and no friend.
func test_jawbone_seat() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); s.gear = {Ada = ["jawbone"]}; var h := s.spawn("harvester", a.p2()); s.seats.hold(a, h.id, 1); s.tick(); b.pos = s.terrain.at(a.p2() + Vector2(0, -2)); var e := s.spawn("enemy", a.p2() + Vector2(0, -2), "raider"); e.maxhp = 1e6; e.hp = 1e6
	s.request(1, "smite", [0.0, [2], [e.id]]); ok(e.state == "thrown" and b.on == 0 and s.parts.jawbone._rest.is_empty(), "the raider flies, the friend does not"); e.state = "walk"; run(s, 1.0); s.seats.hold(a, serpent(s, a.p2()).id, 100); var at := e.pos; s.request(1, "smite", [0.0, [], [e.id]]); ok(e.state != "thrown" and e.pos == at, "not out of a belly")
## What is lent for a game carries nobody else, and who plays climbs on nothing.
func test_along_games() -> void:
	var s := seventh(4); s.request(1, "game_call", ["derby"]); s.request(2, "game_join", []); var g: Games = s.parts.games; g.time_left = 0.01; run(s, 3.2); var mine: Sim.Ent = s.ents[g.who[1].ent]; s.players[3].pos = s.terrain.at(mine.pos); s.request(3, "along", [mine.id, 0]); ok(g.phase == "run" and mine.driver == 1 and s.players[3].on == 0, "nobody on a harvester in the ring"); g._over([])
	s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.01; run(s, 3.2); mine = s.ents[g.who[1].ent]; s.players[3].pos = s.terrain.at(Village.ring3(mine)); s.request(3, "along", [mine.id, 0]); ok(mine.sub == "young" and mine.driver == 1 and s.players[3].on == 0, "nor behind a racer"); g._over([])
	var h := s.spawn("thopter", Vector2(30, 60)); h.y = s.terrain.height(30, 60); h.maxhp = 100.0; h.hp = 100.0; s.players[4].pos = s.terrain.at(h.pos); s.request(4, "enter", [h.id]); s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); g.time_left = 0.01; s.tick(); s.players[1].pos = s.terrain.at(h.pos); s.request(1, "along", [h.id, 0]); ok(h.driver == 4 and s.players[1].on == 0, "nor does anybody hide on a wheel of eyes"); s.players[3].pos = s.players[1].pos; s.request(3, "along", [h.id, 0]); ok(s.players[3].on == h.id, "whoever does not play may")
## With a friend on the shoulder nobody climbs onto a serpent.
func test_mount_load() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; w.sub = "brood"; s.gear = {"*": ["hooks"]}; b.pos = a.pos; s.seats.hold(b, -1, 0); s.request(1, "mount", [w.id]); ok(a.worm == 0 and b.on == -1, "set them down first"); s.seats.let_go(b, a.pos); s.request(1, "mount", [w.id]); ok(a.worm == w.id, "then")
