extends "res://tests/view_spec.gd"
## Seats and what carries you: cockpits, riding along, serpents, wings and the crane.

## The seat of every machine: view inside and outside remembered apart, the eye goes with the hull, smoothly and alike at any frame rate, and the hull gets its missing piece back.
class Stand:   # as much of the world and the player as a cockpit asks for
	var ents := {view = {}}; var st := {techs = {}}; var fx = self; var sky = self; var spice = self; var nat = self; var terrain = self; var _dust := {}
	var view := {fov = 70.0, own_blend = 0.0, first_person = false}; var camera := {eye = Vector3.ZERO}; var riding := {helm = Vector3.ZERO}   # the player's parts, as far as it reads them
	var vehicle := 0; var overview := false; var dead := false; var puppet := false; var yaw := 0.0; var pitch := -0.1; var trauma := 0.0; var cam := Camera3D.new(); var vspd := 0.0; var vpos := Vector2.ZERO; var vyaw := 0.0; var dig := false
	func sun_dir() -> Vector3: return Vector3(0.0, -0.2, -1.0).normalized()
	func rich_at(_p: Vector2) -> float: return 0.5
	func gift(_what: String) -> float: return 1.0
	func my_stat() -> Array: return [0, 0, 0, 0, 0, 0, 70.0]
	func height(_x: float, _z: float) -> float: return 0.0
func test_cockpit() -> void:
	var conf = Settings; conf.temp = true; var kept := [conf.v.cab, conf.v.eyes, conf.v.shake]; var pl := Player.new(); conf.v.cab = true; conf.v.eyes = true; pl.view.first_person = true
	pl.vehicle = 7; pl.view.see(false); ok(not conf.v.cab and conf.v.eyes and pl.view.first_person and not pl.view.seeing(), "outside in a vehicle, still own eyes on foot"); pl.vehicle = 0; ok(pl.view.seeing(), "on foot it is as it was"); pl.view.see(false); pl.vehicle = 7; pl.view.see(true); ok(conf.v.cab and not conf.v.eyes and not pl.view.first_person, "and the other way round"); pl.free()
	var b := Stand.new(); add_child(b.cam); for k in ["soft", "thin", "smoke", "spice"]: b._dust[k] = ShaderMaterial.new()
	var c := Cockpit.new(); c.w = b; c.p = b; add_child(c); conf.v.shake = 1.0; var id := 0
	for k: String in Cockpit.CABS:
		var ends := []; id += 1
		for fps in [20, 60, 60.5]:   # 60.5: frames of uneven length
			var count: Node3D = Mats.node(k); var hull: MeshInstance3D = count.get_node("body"); var e := {id = id, kind = "harvester" if k in ["harvester", "behemoth", "leviathan"] else k, sub = k if Data.GIANTS.has(k) else "", node = count, hp = 0.8, hopper = 300.0, pos = Vector2.ZERO}
			if k == "airlifter": count = Lifter.new(); hull.owner = null; count.body = hull.get_parent(); e.node = count; count.add_child(hull.get_parent()); e.hopper = 0.0; e.dock = 0.0
			add_child(count); b.ents.view = {id: e}; b.vehicle = id; b.yaw = 0.0; b.trauma = 0.0; var t := 0.0; var bad := 0; var last := Vector3.ZERO; var was := Vector3.ZERO; var worst := 0.0; var off := 0.0; 
			var i := 0
			while t < 4.0 - 0.001:
				var dt: float = 1.0 / fps if fps != 60.5 else [0.008, 0.025, 0.016, 0.017][i % 4]; dt = minf(dt, 4.0 - t); t += dt; i += 1; var s := smoothstep(0.3, 1.5, t); b.vspd = 12.0 * s; b.riding.helm = Vector3(sin(t), s, 0.2); b.trauma = maxf(0.0, 0.5 - t) if t < 0.5 else 0.0; b.dig = t > 2.0
				var h := t - dt; s = smoothstep(0.3, 1.5, h)   # hulls stand where the frame before put them
				count.transform = Transform3D(Basis.from_euler(Vector3(sin(h * 1.3) * 0.08, h * 0.3 * s, sin(h) * 0.10)), Vector3(0, 40, 0) + Vector3(0, 0, -1) * 6.0 * maxf(0.0, h - 0.9) * s); b.vyaw = count.rotation.y; if not c.look(dt): bad += 1; continue
				var at: Vector3 = count.global_transform.orthonormalized().affine_inverse() * c.eye.origin; if not c.eye.is_finite() or not b.cam.global_transform.is_finite(): bad += 1
				var seat: Vector3 = Cockpit.CABS[k].at + Cockpit.CABS[k].eye; off = maxf(off, at.distance_to(seat)); var v := (at - was) / dt; if i > 2: worst = maxf(worst, (v - last).length()); 
				last = v; was = at
				for m in c._cab.get_children(): if not m.transform.is_finite(): bad += 1
			ok(bad == 0, "%s at %s fps: view and controls stay whole (%d bad)" % [k, fps, bad]); ok(off < 0.16 and worst < 0.35, "%s at %s fps: the head stays within %.3f m of its place, no jerk over %.2f m/s" % [k, fps, off, worst]); ends.append([count.global_transform.orthonormalized().affine_inverse() * c.eye, c._x.speed.x, c._x.steer.x])
			if fps == 60:
				var t0 := Time.get_ticks_usec(); for q in 300: c.look(0.0166)
				print("    %s: %.0f us a frame" % [k, (Time.get_ticks_usec() - t0) / 300.0])
			ok(hull.get_surface_override_material(0) != null and c._cab.visible, "%s: the hull makes room" % k); conf.v.cab = false; ok(not c.look(0.016) and hull.get_surface_override_material(0) == null and not c._cab.visible and not c._lamp.visible, "%s: and is whole from outside" % k); conf.v.cab = true; count.free()
		for q in [1, 2]: ok(ends[0][0].origin.distance_to(ends[q][0].origin) < 0.03 and ends[0][0].basis.z.angle_to(ends[q][0].basis.z) < 0.02 and absf(ends[0][1] - ends[q][1]) < 0.03 and absf(ends[0][2] - ends[q][2]) < 0.06, "%s: the same end at any frame rate %s" % [k, [ends[0], ends[q]]])
	conf.v.shake = 0.0; b.vehicle = 0; c.look(0.1); ok(not c.on, "nobody drives: no cockpit"); c.free(); b.cam.free(); conf.v.cab = kept[0]; conf.v.eyes = kept[1]; conf.v.shake = kept[2]
## The host believes nobody's own word about where they are while something holds them, and the client sits where it is drawn.
func test_held_ride() -> void:
	var s := Sim.new(5); var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var net = Net.get_script().new(); net.sim = s; var at := s.terrain.at(Vector2(70, 70)); for p: Sim.P in [a, b, c]: p.pos = at
	var h := s.spawn("harvester", Vector2(70, 70)); var say := func(to: Vector3, more := []) -> void: net._apply_state(2, [to, 1.5, 0.25, 37, 48, Vector2(500, 500), 9.0, 2.0, true, 7.0, more[0] if more else 0, 1.25] + more)
	say.call(at + Vector3(5, 0, 0)); ok(b.pos == at + Vector3(5, 0, 0), "on foot your own machine says where you are")
	s.seats.hold(b, h.id, 0); var held := b.pos; b.yaw = 0.0; b.pitch = 0.0; b.anim = 0; b.look = 0.0; say.call(at + Vector3(300, 0, 0)); ok(b.pos == held and b.on == h.id, "held, it does not"); ok(b.yaw == 1.5 and b.pitch == 0.25 and b.anim == 37 and b.look == 1.25, "but where you look and what you do")
	say.call(at, [h.id, 7, -1, 0]); ok(b.on == h.id and b.seat == 0 and h.driver == 0 and h.pos == Vector2(70, 70), "nor takes the wheel by saying so"); s.seats.let_go(b); say.call(at, [-1, 7]); ok(b.on == 0 and b.pos == at, "nor holds on by saying so"); net.free()
	# the client
	var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var v := w.ents; var p := w.player; Net.sim = s; s.trust = true; s.emit = func(m, d, to = 0): if m == "held" and to == 1: p.seating.told(d)
	var folk := func() -> void: v.crowd(Wire.unpack_people(Wire.pack_people(s.views.player_snapshot())))
	var draw := func() -> void:
		@warning_ignore("standalone_ternary")
		for i in 3: v._carried(0.016, false); p.seating.carried(0.016) if p.on else null; v.own(0.016); w.nat.update(0.016, p.pos, 200.0, [], 8)
	var n3 := Node3D.new(); n3.transform = Transform3D(Basis.from_euler(Vector3(0.1, 2.0, 0.05)), at + Vector3(0, 0.3, 0)); v.view[h.id] = {id = h.id, kind = "harvester", sub = "", pos = h.pos, yaw = 2.0, x = 0.0, node = n3}
	b.anim = 0; b.stamp = 1.0; c.stamp = 1.0; p.pos = at; s.seats.hold(b, h.id, 0); s.seats.hold(c, -2, 0); folk.call(); v._up_person(2, v.people[2], 0.016); draw.call(); var top: Vector3 = n3.transform * (EntView.SEATS.harvester[0] as Transform3D).origin
	ok(v.people[2].at.distance_to(top) < 0.01 and absf(angle_difference(v.people[2].yaw, 2.0)) < 0.02, "drawn on the seat, whatever the host rounds it to"); var up: Vector3 = v.people[3].at - top; ok(up.y > 1.2 and up.y < 1.8 and Vector2(up.x, up.z).length() < 0.5, "and whoever they carry on their shoulder: %s" % up); ok(absf(angle_difference(v.people[3].yaw, 2.0 + PI)) < 0.02, "looking back")
	n3.position += Vector3(4, 0, 0); v._carried(0.016, false); ok(v.people[2].at.distance_to(top + Vector3(4, 0, 0)) < 0.01 and v.people[3].at.distance_to(top + up + Vector3(4, 0, 0)) < 0.1, "both come along in the same frame")
	ok(v.seat_at(h.id, 7, 2).origin.is_equal_approx(s.terrain.at(h.pos) + Vector3.UP * 1.5), "a place nobody has made is above the middle"); ok(v.seat_at(999, 0, 2).origin == v.people[2].at and v.seat_at(-9, 0, 2).origin == v.people[2].at, "what is not here moves nobody")
	s.seats.let_go(c); s.seats.let_go(b); folk.call(); ok(v.people[2].on == 0 and v.people[2].track.pos.distance_to(v.people[2].at) < 0.01, "they walk on from there"); ok(p.on == 0 and p.hands(), "all that was about others")
	p.weapon = 1; p.lmb = true; p.act = 5; p.dodge_t = 0.2; p.builder.set_build("belt1"); s.seats.hold(a, h.id, 0); ok(p.on == h.id and p.builder.build == "" and p.act == 0 and not p.lmb and p.dodge_t == 0.0, "whatever you were doing ends"); draw.call(); ok(p.pos.distance_to(n3.transform * (EntView.SEATS.harvester[0] as Transform3D).origin) < 0.01 and v.people[1].at == p.pos, "you sit"); p.control = true
	ok(p.hands(), "with your hands free"); p.builder.set_build("belt1"); p.deeds.command("remove"); p.deeds.command("jump"); p.deeds.command("roll"); ok(p.builder.build == "" and not p.builder.removing and p.vel == Vector3.ZERO and p.dodge_t == 0.0, "but not to build, jump or roll")
	p.use.now(); ok(p.on == 0 and a.on == 0 and p.p2().distance_to(h.pos) > 4.0 and absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 0.01, "off with the use key, on both sides at once"); p.use.now(); ok(p.on == 0, "once")
	s.seats.hold(a, -2, 0); ok(p.on == -2 and not p.hands(), "carried: no hands"); p.use.now(); ok(p.on == -2 and a.on == -2, "and no getting off"); s.seats.let_go(a, at); ok(p.on == 0 and p.pos == at, "until they set you down")
	s.seats.hold(a, h.id, 100); ok(p.on == h.id and not p.hands(), "nor in a belly"); p.use.now(); ok(p.on == h.id, "nor out of it"); s.seats.hold(a, h.id, 0); p.fall(); ok(p.dead and p.on == 0, "who falls, falls off")
	Net.sim = null; s.emit = func(_m, _d, _p = 0): pass
	n3.free(); v.free(); p.free()

class Bench_ extends Part:   # stands for any feature with seats
	func request(p: Sim.P, act: String, a: Array) -> bool:
		if act != "sit": return false
		if a[1] != 9: s.seats.hold(p, a[0], a[1])   # 9: too far away, it does not even get to hold
		return true
## Every host hears another word from us, so none can take our place with another. A world that has moved knows us all the same, and one that only says it is that world does not.
func test_who() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var had: Array = Settings.profile.met; Settings.profile.met = []; var A := "00000000000000aa"; var words := []; var halls := []
	var open := func(name_: String, s: Sim) -> Array:
		var h: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "W%d" % get_child_count(); add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); h.name = "Net"; hall.add_child(h); h.dedicated = true; h.awake = true; halls.append(h)
		var o := {seed = 5, name = name_}; if s: o.state = bytes_to_var(var_to_bytes(s.to_save()))
		return [h, Door.open(func(p): return h.host(o, true, p), ok)]
	var go := func(h: Array) -> Sim.P:
		var g: Array = await _guest(h[1], "Asher", A); ok(g[1] == "in", "in: " + g[1]); var p: Sim.P = h[0].sim.players.values()[-1]; words.append(g[0].word(A, h[0].sim.roster.mark(), Settings.profile.met[0][1])); g[0].stop(); g[0].get_parent().free(); await _within(2.0, func(): return h[0].sim.players.is_empty()); return p
	var one: Array = open.call("one", null); var two: Array = open.call("two", null); var p1: Sim.P = await go.call(one); var p2: Sim.P = await go.call(two)
	ok(words[0] != words[1] and words[0] != A and p1.id != "" and p2.id != "", "another word for each"); ok(one[0].sim.folk_key(words[1]) != p1.id and one[0].sim.folk_key(A) != p1.id, "and with that of the other nobody takes the place here")
	ok((await go.call(one)).id == p1.id and words[2] == words[0] and one[0].sim.folk.size() == 1, "known when they come back")
	var moved: Array = open.call("one", one[0].sim); var p3: Sim.P = await go.call(moved); ok(p3.id == p1.id and words[3] == words[0], "the world has moved, and knows them"); ok(Settings.profile.met.size() == 2, "kept once for each: %s" % [Settings.profile.met])
	var thief: Array = open.call("thief", null); thief[0].sim.salt = "feed"; var mark: String = one[0].sim.roster.mark(); var false_ := Sim.new(5); var sham := Claims_.new(false_); sham.shown = mark; false_.roster = sham; false_.trust = true; thief[0].sim.forget(); false_.emit = thief[0].emit_message; false_.archive = thief[0]._archive; false_.desk = thief[0].desk; thief[0].sim = false_
	await go.call(thief); ok(words[4] != words[0], "one that only shows its mark hears another word"); ok((await go.call(one)).id == p1.id, "and the true one the old one")
	for h in halls: h.stop(); h.get_parent().free()
	Settings.profile.met = had; Settings.temp = was
class Claims_ extends SimRoster:
	var shown := ""
	func mark() -> String: return shown
## Climbing on and off shows at once, and whatever the host makes of it, both sides agree in the end.
func test_seats() -> void:
	var s := Sim.new(5); s.add_part("bench", Bench_.new()); var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var at := s.terrain.at(Vector2(70, 70)); for q: Sim.P in [a, b, c]: q.pos = at
	var h := s.spawn("harvester", Vector2(75, 70)); h.maxhp = 600.0; h.hp = 600.0; var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var v := w.ents; var p := w.player; Net.sim = s; Net.sent = 0; s.trust = true; p.control = true
	var post := []; s.emit = func(m, d, to = 0): if to == 1 and m == "held": post.append(d)
	var mail := func() -> void: while post: p.seating.told(post.pop_front())
	var same := func() -> bool: return p.on == a.on and p.seat == a.seat
	var n3 := Node3D.new(); n3.position = s.terrain.at(h.pos); v.view[h.id] = {id = h.id, kind = "harvester", sub = "", pos = h.pos, yaw = 0.0, x = 0.0, node = n3, driver = 0, track = NativeTrack.new()}
	# two want one seat
	s.request(3, "sit", [h.id, 0]); p.seating.climb("sit", [h.id, 0], h.id, 0, p.pos); ok(p.on == h.id, "shown at once"); mail.call(); ok(c.on == h.id and p.on == 0 and a.on == 0 and p.pos == a.pos, "the slower one stands again"); s.request(3, "leave_seat", [])
	p.seating.climb("sit", [h.id, 9], h.id, 9, p.pos); mail.call(); ok(p.on == 0, "also when the feature itself refuses"); p.seating.climb("sit", [h.id, 0], h.id, 0, p.pos); mail.call(); ok(p.on == h.id and same.call(), "free: it stays")
	# the host's own player hears the answer before the call is over
	s.emit = func(m, d, to = 0): if to == 1 and m == "held": p.seating.told(d)
	s.seats.let_go(a); s.seats.hold(c, h.id, 0); p.seating.climb("sit", [h.id, 0], h.id, 0, p.pos); ok(p.on == 0 and same.call(), "the same on the host"); s.seats.let_go(c); p.seating.climb("sit", [h.id, 0], h.id, 0, p.pos); ok(p.on == h.id and same.call(), "and when it is free")
	# off and on again within one round trip
	s.emit = func(m, d, to = 0): if to == 1 and m == "held": post.append(d)
	p.use.now(); ok(p.on == 0 and a.on == 0, "off"); p.seating.climb("sit", [h.id, 0], h.id, 0, p.pos); var kept := true
	while post: p.seating.told(post.pop_front()); kept = kept and p.on == h.id
	ok(kept and same.call(), "the late answer to the first does not throw you off"); p.use.now(); s.seats.hold(a, -2, 0); mail.call(); ok(p.on == -2 and same.call(), "what the host does on its own counts"); s.seats.let_go(a); mail.call()
	s.seats.hold(a, h.id, 0); mail.call(); s.seats.hold(a, -2, 0); p.use.now(); mail.call(); ok(p.on == -2 and same.call(), "lifted off the seat just as you got up")
	# whoever carries you gets into a vehicle: nobody follows them out of sight
	var folk := func() -> void: v.crowd(Wire.unpack_people(Wire.pack_people(s.views.player_snapshot())))
	var draw := func() -> void:
		for i in 3: for k in [2, 3]: if not v.people[k].on: v._up_person(k, v.people[k], 0.016)
		@warning_ignore("standalone_ternary")
		for i in 3: v._carried(0.016, false); p.seating.carried(0.016) if p.on else null; v.own(0.016); w.nat.update(0.016, p.pos, 200.0, [], 8)
	b.stamp = 1.0; c.stamp = 1.0; b.pos = at; folk.call(); draw.call(); s.request(2, "enter", [h.id]); ok(b.vehicle == h.id, "they drive"); folk.call(); draw.call(); ok(p.pos.y > at.y - 2.0, "drawn above ground before you hear of it: %.1f" % p.pos.y); mail.call(); ok(p.on == 0 and p.pos.distance_to(at) < 3.0, "then you stand"); s.request(2, "exit", [])
	# you carry and get in: it shows before the host knows
	s.seats.hold(c, -1, 0); p.pos = at; p.yaw = 0.0; folk.call(); draw.call(); ok(v.people[3].at.y > at.y + 1.0, "on your shoulder"); p.riding.enter(h.id, h.pos, h.yaw); draw.call(); ok(v.people[3].on == 0, "you let go"); folk.call(); draw.call(); var q: Vector3 = v.people[3].at; ok(v.people[3].on == 0 and q.distance_to(at) < 3.0 and absf(q.y - s.terrain.height(q.x, q.z)) < 0.6, "beside where you stood, though the host still says otherwise: %s" % (q - at))
	s.request(1, "enter", [h.id]); ok(c.on == 0, "now it knows"); folk.call(); draw.call(); ok(v.people[3].at.distance_to(q) < 1.5, "and nobody jumps")
	# at the wheel, on a serpent or fallen you climb nowhere: else you would have got off here while the host keeps you there
	var asks := Net.sent; p.seating.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.vehicle == h.id and p.on == 0 and a.vehicle == h.id and Net.sent == asks, "not from the wheel"); p.riding.enter(0, p.vpos, p.vyaw); s.request(1, "exit", [])
	p.worm = 77; p.seating.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.worm == 77 and p.on == 0 and Net.sent == asks, "nor from a serpent"); p.worm = 0; p.dead = true; p.seating.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.on == 0 and Net.sent == asks, "nor when fallen"); p.dead = false
	# a rider or somebody on a seat is drawn where they are, so they can carry
	var e := s.spawn("worm", Vector2(300, 0)); e.state = "ride"; e.driver = 2; b.worm = e.id; v.view[e.id] = {id = e.id, kind = "worm", sub = "", pos = e.pos, yaw = 0.0, x = 0.0, node = null, grip = Vector3.ZERO, perch = 1.0, state = "ride", driver = 2, track = NativeTrack.new()}; v.people[2].sat = e.id; s.seats.hold(c, -2, 0); folk.call(); draw.call()
	var up: Vector3 = v.people[3].at - v.people[2].at; ok(up.y > 0.8 and up.y < 1.8 and v.people[2].at.y > s.terrain.height(300, 0), "on a serpent: %s" % up)
	b.worm = 0; s.seats.let_go(c); s.seats.hold(b, h.id, 0); s.seats.hold(c, -2, 0); folk.call(); draw.call(); up = v.people[3].at - v.people[2].at; ok(up.y > 1.2 and up.y < 1.8 and v.people[2].at.y > at.y + 4.0, "on a seat: %s" % up)
	Net.sim = null; Net.sent = 0; s.emit = func(_m, _d, _p = 0): pass
	n3.free(); v.free(); p.free()

## In and out again within one round trip: the answer to the first comes when you have long done the second, and must not undo it.
func test_late_wheel() -> void:
	var s := Sim.new(5); s.trust = true; var a := s.join(1, "A"); var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var p := w.player; Net.sim = s; Net.sent = 0; p.control = true
	var post := []; s.emit = func(m, d, to = 0): if to == 1 and m in ["drive", "ride"]: post.append([m, d])
	var mail := func(far: bool) -> bool:   # far: whether what you showed by yourself stands after every single one
		var spot := [p.vehicle, p.worm]; var kept := true
		while post: var q: Array = post.pop_front(); if q[0] == "drive": p.riding.driven(q[1]) else: p.riding.ridden(q[1]); kept = kept and (not far or [p.vehicle, p.worm] == spot)
		return kept and p.vehicle == a.vehicle and p.worm == a.worm
	var h := s.spawn("harvester", Vector2(75, 70)); var at := s.terrain.at(Vector2(70, 70)); a.pos = at; p.pos = at; var count := Node3D.new(); count.position = s.terrain.at(h.pos); w.ents.view[h.id] = {id = h.id, kind = "harvester", sub = "", pos = h.pos, yaw = 0.0, x = 0.0, node = count, driver = 0, track = NativeTrack.new()}
	var into := func(): p.riding.enter(h.id, h.pos, h.yaw); p.riding.ask("enter", [h.id])
	var out := func(): p.riding.ask("exit", [p.vpos, p.vy, p.vyaw]); p.riding.enter(0, p.vpos, p.vyaw)
	into.call(); out.call(); ok(post.size() == 2 and mail.call(true) and p.vehicle == 0, "in and out: you stay out")
	into.call(); out.call(); into.call(); ok(post.size() == 3 and mail.call(true) and p.vehicle == h.id, "and in again: you stay in")
	s.vehicles.leave_wheel(a); ok(mail.call(false) and p.vehicle == 0, "what the host does on its own counts"); h.driver = 7; into.call(); ok(mail.call(false) and p.vehicle == 0, "and that somebody else was quicker"); h.driver = 0
	p.riding.ride(77); p.riding.ask("mount", [77]); ok(mail.call(false) and p.worm == 0, "no such serpent: you stand")
	p.riding.ride(77); p.riding.ask("mount", [77]); p.riding.ask("dismount"); p.riding.ride(0); p.riding.ride(77); p.riding.ask("mount", [77]); var last: Array = post.pop_back(); while post: p.riding.ridden(post.pop_front()[1])
	ok(p.worm == 77, "the no to the first does not throw you off the second time"); p.riding.ridden(last[1]); ok(p.worm == 0, "the last one does")
	Net.sim = null; Net.sent = 0; s.emit = func(_m, _d, _p = 0): pass
	count.free(); w.ents.free(); p.free()
## The serpent's jaws reach your machine, it says whether you got away, and flies you when you are coughed up.
func test_swallowed() -> void:
	var c := Data.erg_center(0); var r := await _shore(c); var s: Sim = r.s; var p: Player = r.p; var a: Sim.P = s.players[1]; s.raid_t = 1e9; s.join(2, "Benjamin").pos = s.terrain.at(c + Vector2(80, 0)); var part: Part = s.parts.jonah
	var see := func(sec: float, each := Callable()) -> void: r.go.call(sec, func(): r.w.ents.snapshot(s.time, s.views.ent_snapshot(), 0, 1); if each: each.call())
	var jaws := func(at: Vector2) -> Sim.Ent: var worm := s.spawn("worm", at); worm.state = "circle"; worm.maxhp = 900.0; worm.hp = 900.0; see.call(0.3); worm.pos = at; s.jaws.bite(worm); return worm
	var w: Sim.Ent = jaws.call(p.p2() + Vector2(8, 0)); see.call(0.6, func(): p.dodge_t = 0.3); ok(p.on == 0 and a.on == 0 and a.hp == 100.0 and part.bites == 0, "rolled away"); p.dodge_t = 0.0; s.ents.erase(w.id)
	run_away_(s, p, c); w = jaws.call(p.p2() + Vector2(8, 0)); run_away_(s, p, c + Vector2(40, 0)); see.call(0.6); ok(a.on == 0 and part.bites == 0, "far away by then"); s.ents.erase(w.id); see.call(4.0)
	run_away_(s, p, c); w = jaws.call(p.p2() + Vector2(8, 0)); see.call(0.6); ok(p.on == w.id and p.seat == Sim.BELLY and s.seats.in_belly(a) and part.bites == 1, "swallowed")
	part.out(w.id, "wound"); ok(p.on == 0 and p.tumbling and absf(p.vel.length() - 12.0) < 0.01, "coughed up: %s" % p.vel); var from := p.p2(); see.call(3.0); ok(not p.tumbling and p.grounded and p.p2().distance_to(from) > 5.0 and p.p2().distance_to(from) < 14.0 and p.p2().distance_to(a.p2()) < 0.5 and a.hp == 100.0, "on their feet again, %.1f m away" % p.p2().distance_to(from))
	_leave(r)
func run_away_(s: Sim, p: Player, to: Vector2) -> void: p.pos = s.terrain.at(to); s.players[1].pos = p.pos
## A friend drives beside your works. What you look at there goes first, and their seat is what E does when there is nothing else.
func test_along_yields() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var b := s.join(2, "Benjamin"); p.view.first_person = true; p.view.own_blend = 1.0
	var works: Factory.B = r.put.call("smelter", Vector2i(60, 70)); var home: Factory.B = r.put.call("shack", Vector2i(60, 40)); var hurt: Factory.B = r.put.call("turret", Vector2i(60, 60)); var h := s.spawn("harvester", Vector2.ZERO); h.driver = 2; b.vehicle = h.id
	var holy: Factory.B = r.put.call("shrine", Vector2i(60, 50)); s.storage.plate = 0   # room for what is in the pack
	for q in [["a machine", works, 4.2, 0, "panel"], ["a store with a full pack", home, 5.4, 5, "deposit"], ["a store", home, 5.4, 0, "stores"], ["something broken", hurt, 3.2, 0, "mend"], ["a shrine", holy, 3.2, 0, "feed"], ["nothing", null, 0.0, 0, ""]]:
		var at: Vector2 = q[1].center() + Vector2(0, q[2]) if q[1] else Vector2(76, 77); w.my_stat()[Rows.Crew.PACK] = {plate = q[3]} if q[3] else {}; for x: Factory.B in [hurt, w.fac.at(hurt.pos)]: x.hp = x.maxhp * 0.4
		p.pos = s.terrain.at(at); p.vel = Vector3.ZERO; p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.2
		for near in [false, true]:
			h.pos = at + Vector2(6, 0) if near else at + Vector2(60, 0); b.pos = s.terrain.at(h.pos); b.steer = Vector3(h.pos.x, 0, h.pos.y); w.ents.view.erase(h.id); r.go.call(0.5, func(): w.ents.snapshot(s.time, s.views.ent_snapshot(), 0, 1)); var does: String = p.target.get("use", "")
			ok(does == (q[4] if q[4] or not near else "along"), "%s, a friend's harvester %s: \"%s\"" % [q[0], "beside you" if near else "far away", p.target])
	_leave(r); w.queue_free(); await get_tree().process_frame
## Called back while it is still leaving, the crane swings round from the speed it has: that frame is no sharper than the ones after it.
func test_crane() -> void:
	var turn := func(a: Basis, b: Basis) -> Vector3: var q := (b * a.inverse()).get_rotation_quaternion(); return q.get_axis() * wrapf(q.get_angle(), -PI, PI) if q.get_angle() > 1e-5 else Vector3.ZERO
	var dt := 1.0 / 30.0; var g: Dictionary = Lifter.HOLD.behemoth; var hull := Transform3D(Basis(Vector3.UP, 0.7), Vector3(40, 5, 30)); var way := Vector3(-40, 0, -30)
	for away: float in [0.5, 3.0, 5.0, 7.0, 9.0, 11.0, 13.0]:
		var l := Lifter.new(); l.kind = "airlifter"; l.body = Mats.node("airlifter"); l._dust = GPUParticles3D.new(); for count in [l.body, l._dust, l._lamp]: l.add_child(count)
		add_child(l); var tape := []; var fly := func(left: float, held: bool) -> void: l.fly(dt, left, held, hull, 0.0, false, 0.0); tape.append([l.position, l.basis])
		l.fetch(g, 20.0, hull, way, dt); for i in 600: fly.call(20.0 - i * dt, false)
		for i in 30: fly.call(0.0, true)
		for i in roundi(away / dt): fly.call(0.0, false)
		var at := tape.size(); l.fetch(g, 20.0, hull, way, dt); for i in 600: fly.call(20.0 - i * dt, false)
		var then := 0.0; var spin := 0.0; var later := 0.0
		for i in range(at - 1, tape.size()):
			var j: float = ((tape[i][0] - tape[i - 1][0]) - (tape[i - 1][0] - tape[i - 2][0])).length() / dt
			if i < at + 3: then = maxf(then, j); spin = maxf(spin, rad_to_deg((turn.call(tape[i - 1][1], tape[i][1]) - turn.call(tape[i - 2][1], tape[i - 1][1])).length() / dt))
			else: later = maxf(later, j)
		ok(then < later * 1.2 + 0.1 and spin < 45.0, "called back %.1f s after it let go: %.2f m/s and %.1f degrees/s of jerk, %.2f m/s after that" % [away, then, spin, later]); l.queue_free()

## A party of that house comes for a harvester you drive, over a line that takes `lag` seconds each way: what the host says arrives late, and so
## does where you steer. Gives what `go` and the rest need, with the raiders standing `far` metres beside it.
func _hunted(sub: String, lag := 0.0, far := 14.0) -> Dictionary:
	var r: Dictionary = await _rest(["Asher"], 0); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var wr: Wrath = s.parts.wrath; r.f = w.feature("wrath"); s.time = 0.0; s.worm_cd = 1e9; var c := Data.erg_center(1)
	var h := s.spawn("harvester", c, sub); h.maxhp = 1e9; h.hp = 1e9; h.driver = 1; h.quiet = 1e9; var me: Sim.P = s.players[1]; me.vehicle = h.id; me.pos = s.terrain.at(h.pos); me.steer = Vector3(h.pos.x, 0, h.pos.y); w.on_message("state", s.views.slow_state()); w.ents.snapshot(s.time, s.views.ent_snapshot(), 1, 1); p.riding.enter(h.id, h.pos, 0.0)
	var down := []; var up := []; var T := {t = 0.0, tick = 0.0, slow = 0.0}; s.emit = func(m, d, to = 0): r.said.append([m, d, to]); if to in [0, 1] or to < -1: down.append([T.t + lag, w.on_message.bind(m, d)])
	r.go = func(sec: float, each := Callable(), dt := 0.02) -> void:
		for i in roundi(sec / dt):
			T.t += dt; T.tick += dt; if p.vehicle: up.append([T.t + lag, p.vehicle, Vector3(p.vpos.x, p.vy, p.vpos.y), p.vyaw, p.dig])
			while up and up[0][0] <= T.t + 0.001: var q: Array = up.pop_front(); if me.vehicle == q[1]: me.steer = q[2]; me.steer_yaw = q[3]; s.ents[q[1]].dig = q[4] and s.ents[q[1]].chain == 0
			if me.vehicle == 0: me.pos = p.pos
			me.stamp = s.time; if T.tick >= 0.0999: T.tick = 0.0; T.slow += 0.1; s.tick(); down.append([T.t + lag, w.ents.snapshot.bind(s.time, s.views.ent_snapshot(), 1, 1)]); if T.slow >= 0.499: T.slow = 0.0; down.append([T.t + lag, w.on_message.bind("state", s.views.slow_state())])
			while down and down[0][0] <= T.t + 0.001: down.pop_front()[1].call()
			w.ents.crowd(Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))); w._process(dt); w.hud._frame(dt)
			if each.is_valid(): each.call()
	r.h = h; r.wr = wr; r.me = me
	r.come = func() -> int:
		wr.demands[1] = {what = "dig", id = h.id}; wr.parties = 1; wr._set_out(1); var id: int = wr.bands.keys().back(); wr.bands[id].t = 0.0; wr._come(id, wr.bands[id]); var count := 0
		@warning_ignore("integer_division")
		for e in wr.of_band(id): var wide: float = wr.bands[id].get("wide", far) + (Data.GIANTS[sub].half.x if sub else 0.0); e.pos = h.pos + Vector2(wide * (1 if count % 2 else -1), 3.0 * (count / 2)); e.post = e.pos; count += 1
		return id
	r.go.call(0.6); return r

## Chains hold a harvester on the machine of whoever drives it as well: it stops where the host holds it, once, and stands there.
func test_chains_hold() -> void:
	for sub in ["", "leviathan"]: for lag in [0.0, 0.08]:
		var what := "%s at %d ms" % [sub if sub else "harvester", lag * 1000]; var r: Dictionary = await _hunted(sub, lag); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var h: Sim.Ent = r.h; var f: Feature = r.f
		r.key.call(KEY_W, true); r.go.call(2.0); ok(p.vspd > 2.0 and not f.holds(h.id), "%s drives %.1f m/s" % [what, p.vspd]); r.come.call(); p.dig = true
		var t := [0.0]; r.go.call(6.0, func(): t[0] += float(h.chain == 0)); ok(h.chain != 0, "%s: they got it" % what); ok(f.holds(h.id) and not p.dig and not h.dig, "%s: it is known, and digs no more" % what)
		var at: Vector2 = s.parts.wrath.bands[h.chain].hold.at; ok(p.vpos.distance_to(at) < 0.03, "%s stands %.3f m from where it is held" % [what, p.vpos.distance_to(at)])
		var was := [p.vpos, w.ents.view[h.id].node.position]; var worst := [0.0, 0.0]; r.key.call(KEY_A, true); p.dig = true
		r.go.call(3.0, func(): worst[0] = maxf(worst[0], p.vpos.distance_to(was[0])); worst[1] = maxf(worst[1], Vector2(w.ents.view[h.id].node.position.x - was[1].x, w.ents.view[h.id].node.position.z - was[1].z).length()))
		ok(worst[0] < 0.01 and worst[1] < 0.12, "%s: full throttle moves it by %.3f m, drawn %.3f m" % [what, worst[0], worst[1]]); ok(not p.dig and p.riding.helm.y > 0.9 and f.tug > 0.9, "%s: the lever is down all the same" % what)
		ok(w.hud.hint.text.contains("{use} get out") and w.hud.hint.text.contains(UI.clock(f.left(h.id))) and f.left(h.id) < 180.0, "%s says how long: %s" % [what, w.hud.hint.text])
		# out at once, whoever holds it, and in again
		p.use.now(); ok(p.vehicle == 0, "%s: out at once" % what); r.go.call(0.4); ok(r.me.vehicle == 0 and f.marks().size() == 1 and f.marks()[0][1] == "Chains " + UI.clock(f.left(h.id)), "%s: and it stands over it: %s" % [what, f.marks()])
		r.me.vehicle = h.id; h.driver = 1; p.riding.enter(h.id, h.pos, h.yaw); r.go.call(0.4); ok(p.vpos.distance_to(at) < 0.03, "%s holds whoever climbs in" % what)
		# your last blow frees it, before the host has heard of it
		for e in s.parts.wrath.of_band(h.chain): w.ents.fallen[e.id] = w.ents.now + 3.0; w.ents.view.erase(e.id)
		ok(not f.holds(h.id), "%s: free with the last of them" % what); for e in s.parts.wrath.of_band(h.chain): s.fight.hurt_enemy(e, 1e9, 1)
		r.go.call(2.5); ok(h.chain == 0 and p.vpos.distance_to(at) > 3.0 and h.pos.distance_to(p.vpos) < 3.0, "%s drives on, %.1f m by now, for the host %.1f m" % [what, p.vpos.distance_to(at), h.pos.distance_to(at)]); ok(f.chained.is_empty(), "%s: nothing is left of it" % what)
		for k in [KEY_W, KEY_A]: r.key.call(k, false)   # or whoever comes next walks off
		_leave(r); w.free()

## Swallowed on your own machine's word, thrown about in there, and coughed up. What the host refuses is taken back, and nothing of the room stays.
func test_belly() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("jonah"); s.worm_cd = 1e9; s.storm_t = 1e9; var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); p.pos = s.terrain.at(c); b.pos = s.terrain.at(c + Vector2(70, 0)); w.stat(2)
	var until := func(k: Callable, most := 4.0) -> bool:
		var till := now() + int(most * 1000.0); while not k.call() and now() < till: b.stamp = s.time; await get_tree().process_frame
		return k.call()
	var worm := func() -> Sim.Ent: var ent := s.spawn("worm", s.players[1].p2() + Vector2(4, 0)); ent.state = "circle"; ent.maxhp = 9e9; ent.hp = 9e9; return ent
	var never := func() -> bool: return false
	var key := func(k: Key) -> void: for down in [true, false]: var ev := InputEventKey.new(); ev.physical_keycode = k; ev.keycode = k; ev.pressed = down; p._unhandled_input(ev)
	await until.call(never, 0.6); var e: Sim.Ent = worm.call(); await until.call(func(): return w.ents.worms.known(e.id)); s.jaws.bite(e)
	ok(await until.call(func(): return f._in == e.id and s.players[1].on == e.id), "swallowed, and the host knows"); await frames(2); ok(p.within and p.view.inside() and w.sky.dim < 0.5 and Sfx.inner == 1.0 and f._room.visible, "you see the room, not the garden"); ok(p.pos.y < s.terrain.height(p.pos.x, p.pos.z) - 10.0 and w.cam_pos().distance_to(p.pos) < 2.0, "through your own eyes, far under the ground: %.1f under, eyes %s" % [s.terrain.height(p.pos.x, p.pos.z) - p.pos.y, w.cam_pos() - p.pos])
	await until.call(never, 1.8); ok(p.on == e.id and p.seat >= Data.JONAH.seat, "and it stays so"); s.join(3, "Ilyra"); s.request(2, "x", []); ok(f.full(e.id) and w.ents.worms.belly(e.id) != Transform3D.IDENTITY, "the serpent is full")
	ok(w.hud._marks().is_empty(), "no mark of the garden is seen in there: %s" % [w.hud._marks()]); var o: Dictionary = w.ents.people[2]; var kept := o.duplicate(); o.on = p.on; o.seat = 101; ok(w.hud._marks().map(func(m): return w.hud._mark(m)) == ["Benjamin"], "only who sits with you, and nobody has to say how far")
	o.pos = p.pos + Vector3(2, 0, 0); ok(Voice._place(2)[1] == Vector2(1, 0), "in one belly you hear each other well"); o.on = 0; o.pos = s.terrain.at(p.p2() + Vector2(3, 0)); var hush := Talk.gains(3.0, false, true); ok(Voice._place(2)[1].is_equal_approx(hush) and hush.x < 0.6, "from outside through the hide: %s" % [Voice._place(2)[1]]); o.on = e.id + 1; o.seat = 100; o.pos = p.pos + Vector3(3, 0, 0); ok(Voice._place(2)[1].is_equal_approx(hush), "nor from another belly"); o.merge(kept, true)
	ok(f.busy() and f.press() and f._pound > 0.0, "a blow on the wall"); var hit: float = f._full[e.id].hit; ok(hit == 0.0, "throws the room about"); await until.call(func(): return f._full[e.id].hit > 0.3); ok(f._full[e.id].hit > 0.3, "once, and not again when the host passes it on"); w.on_message("writhe", [e.id, 2]); ok(f._full[e.id].hit == 0.0, "a friend's blow is felt"); ok(p.anim & 31 == Figures.SIT or p.anim & 31 == Figures.POUND, "you sit"); ok(w.hud._hint_text().contains("strike") if w.hud.has_method("_hint_text") else Pad.say(f.hint()).contains("strike"), "the hint")
	s.parts.jonah.out(e.id, "wound"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "coughed up"); ok(not p.within and w.sky.dim == 1.0 and Sfx.inner == 0.0 and not f._room.visible, "nothing of the room stays"); ok(p.tumbling or p.pos.y >= s.terrain.height(p.pos.x, p.pos.z) - 0.1, "in the air or on the ground"); ok(w.figs._soiled.has(w.my_id) and f._slime.has(w.my_id), "and full of slime")
	ok(await until.call(func(): return f._full.is_empty() and not p.tumbling), "the bulge is gone, and you are down"); o.on = 999; o.seat = 100; o.vehicle = 0; o.pos = p.pos + Vector3(3, -14, 0); ok(Voice._place(2)[1].is_equal_approx(hush), "and out here somebody in a belly: %s" % [Voice._place(2)[1]]); o.merge(kept, true); ok(not w.hud._marks().is_empty(), "the marks are back"); f._slime[w.my_id][0] = 0.0; await frames(2); ok(w.figs._soiled.is_empty(), "it comes off")
	# out of a real bite: its body still comes up through where the room hangs
	Settings.v.eyes = false; p.view.first_person = false; s.parts.jonah.bites = 0; s.parts.jonah._grace.clear(); p.pos = s.terrain.at(c); await until.call(never, 0.6); e = s.spawn("worm", c); e.state = "emerge"; e.maxhp = 9e9; e.hp = 9e9; ok(await until.call(func(): return w.ents.view.has(e.id) and w.ents.view[e.id].node.visible), "there it comes"); ok(await until.call(func(): return f._in == e.id), "swallowed by a real bite"); await frames(2)
	var far := 9e9; var end := now() + 9000; var seen := false; while now() < end and far > 5.0: b.stamp = s.time; await get_tree().process_frame; seen = seen or w.ents.worm_mm.visible or w.ents.view[e.id].node.visible or w.ents.view[e.id].dust.visible or w.ents.view[e.id].pour.visible; for x: Transform3D in w.ents.worms.rings(): far = minf(far, x.origin.distance_to(p.pos))
	ok(far <= 5.0 and not seen, "its hide passes at %.1f m, and nobody in there sees it" % far)
	ok(p.view.seeing() and p.view.inside(), "through your own eyes, whatever the options say"); p.view.see(false); p.deeds.command("overview"); p.deeds.command("remove"); p.weapon = 0; key.call(KEY_1); key.call(KEY_V); w.hud.command("build"); p.builder.set_build("belt1"); ok(not p.view.first_person and not Settings.v.eyes and not p.overview and not p.builder.removing and p.builder.build == "" and p.weapon == 0 and w.hud.win == null, "nothing else can be begun"); w.hud._hint(); ok(w.hud.hint.text == f.hint(), "nor is it offered: " + w.hud.hint.text)
	w.my_stat()[Rows.Crew.HP] = 20.0; w.struck([24.0, c, true, 0, 0.0]); ok(not p.dead and p.on == e.id and w.my_stat()[Rows.Crew.HP] == 20.0, "a blow that was on its way reaches nobody in there"); w.my_stat()[Rows.Crew.HP] = 100.0
	s.parts.jonah.out(e.id, "wound"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "out again"); await frames(2); ok(w.ents.worm_mm.visible and (not w.ents.view.has(e.id) or w.ents.view[e.id].node.visible), "and there it is"); await until.call(func(): return not p.tumbling); p.view.first_person = true; Settings.v.eyes = true
	# the host does not see it so
	var from := p.pos; e = worm.call(); await until.call(func(): return w.ents.worms.known(e.id)); f._close(e.id, 20.0, e.pos, w.stood(w.ents.beat.t)); ok(p.bound, "the lid closes"); ok(await until.call(func(): return f._in == e.id), "your own machine says so"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "refused"); ok(not p.within and w.sky.dim == 1.0 and p.pos.distance_to(from) < 1.5, "back where you stood: %s, %s" % [p.pos, from]); await until.call(func(): return f._shut == 0.0); ok(not f._lid.visible, "and the lid is open")
	p.dodge_t = 0.4; w._stand(); f._close(e.id, 20.0, e.pos, w._stood[-1]); ok(not f._then.is_valid(), "whoever rolls away is not swallowed"); var beat := AudioStreamPlayer.new(); Sfx.add_child(beat); Sfx.amb.belly = beat; leave(w); ok(not Sfx.amb.has("belly") and beat.is_queued_for_deletion(), "no heart beats in the menu")
## You lie as a body, seen from above, are carried and may wake. A friend who lies is carried home with the real keys and called forth, in linen.
func test_body() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("lazarus"); s.worm_cd = 1e9; var me: Sim.P = s.players[1]; var b := s.join(2, "Benjamin"); var L := Data.LAZARUS
	var until := func(k: Callable, most := 4.0) -> bool:
		var till := now() + int(most * 1000.0); while not k.call() and now() < till: b.stamp = s.time; await get_tree().process_frame
		return k.call()
	var never := func() -> bool: return false
	var press := func(k: Key, down: bool) -> void: var event := InputEventKey.new(); event.physical_keycode = k; event.keycode = k; event.pressed = down; Input.parse_input_event(event)
	p.pos = s.terrain.at(Vector2(0, 60)); b.pos = s.terrain.at(Vector2(1.2, 60)); await until.call(never, 0.6); s.harm.kill_player(me); ok(await until.call(func(): return f.mine()), "you wait"); await frames(2); ok(p.target.is_empty(), "not offered in the moment of the fall"); p.deeds.command("use"); await until.call(never, 0.4); ok(me.dead > 100.0 and f.mine() and s.parts.lazarus.bodies.has(1), "a key pressed in the fight gives up nothing"); await until.call(func(): return p.target.get("use", "") == "wake", 2.0)
	var stick := func() -> float: var was := [Pad.on, p.yaw]; Pad.on = true; Pad._ax[2] = 0.9; await frames(20); Pad._ax[2] = 0.0; Pad.on = was[0]; return absf(angle_difference(was[1], p.yaw))
	var turned: float = await stick.call(); ok(turned > 0.05, "the stick turns the view while you lie: %.2f" % turned); await until.call(never, 0.6); var eye: Vector3 = p.cam.global_position - p.pos; ok(eye.y > 3.0 and eye.length() > 4.0 and p.cam.global_rotation.x < -0.85, "seen from above: %s, %.2f" % [eye, p.cam.global_rotation.x])
	for k in ["overview", "remove", "jump", "roll", "swap", "plant", "shield", "dye"]: p.deeds.command(k)
	var halo: bool = w.me().get("shield_on", false); p.weapon = 0; for k in [KEY_1, KEY_V, KEY_G, KEY_X]: var ev := InputEventKey.new(); ev.physical_keycode = k; ev.pressed = true; p._unhandled_input(ev)
	p.deeds.press(); p.builder.set_build("belt1"); w.hud.command("build"); ok(not p.overview and not p.builder.removing and p.builder.build == "" and p.weapon == 0 and not p.lmb and w.me().get("shield_on", false) == halo and w.hud.win == null and p.view.first_person == Settings.v.eyes, "nothing can be begun while you lie there"); w.hud._hint(); var line: String = w.hud.hint.text; ok(line.contains("{map}") and not ["build", "swap", "plant", "dye", "overview", "tablets", "remove", "hit"].any(func(q): return line.contains("{%s}" % q)), "only what works is offered: " + line); w.hud.command("map"); ok(w.hud.win != null, "the map opens"); w.hud.close()
	ok(p.target.get("use", "") == "wake", "you may wake: %s" % p.target); s.request(2, "bear", [1]); ok(await until.call(func(): return p.on == -2 and w.me().get("act", 0) == Figures.CARRIED), "over a shoulder"); await until.call(never, 0.5); turned = await stick.call(); ok(turned > 0.05, "and while you are carried: %.2f" % turned); ok(p.target.get("use", "") == "wake" and p.cam.global_position.y > p.pos.y + 3.0, "still from above"); p.deeds.command("use"); await frames(2); ok(p.target.is_empty() and w.my_stat()[Rows.Crew.DEAD] <= L.soon, "the time is short at once: %.1f" % w.my_stat()[Rows.Crew.DEAD]); ok(await until.call(func(): return not p.dead, 30.0), "and up"); ok(p.on == 0 and p.hands() and not f.mine() and me.hp == 100.0, "on your own feet")
	# the other way round
	var home := s.fac.home().center(); var far := home + Vector2(0, 40); p.pos = s.terrain.at(far); b.pos = s.terrain.at(far + Vector2(0, -1.2)); b.pack = {plate = 5}; p.yaw = 0.0; p.pitch = -0.9; await until.call(never, 0.6); s.harm.kill_player(b); ok(await until.call(func(): return f.beside() == 2 and w.titles.has(2)), "a body beside you, and its name says so"); await frames(2); ok(p.target.get("use", "") == "bear", "you may carry them: %s" % p.target); ok(f.tip().contains("half"), "or raise them here")
	press.call(KEY_ALT, true); await until.call(never, 0.5); ok(p.target.get("bar", 0.0) > 0.0 and p.target.text.begins_with("Raise") and p.anim & 31 == Figures.KNEEL, "kneeling: %s" % p.target); var e := s.spawn("enemy", far + Vector2(4, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.cd = 99.0; ok(await until.call(func(): return f._near), "an enemy too near"); await frames(1); ok(p.target.bar == 0.0, "the bar starts over"); s.ents.erase(e.id); press.call(KEY_ALT, false); await until.call(func(): return f._whom == 0); ok(f._whom == 0, "letting go"); await frames(2)
	p.deeds.command("use"); ok(await until.call(func(): return b.on == -1 and f.busy()), "on your shoulder"); ok(w.busy() == f and f.press() and w.ents.load_() == 2 and is_equal_approx(p.pace, Data.CARRY.help), "nobody is thrown"); press.call(KEY_ALT, true); await until.call(never, 0.4); ok(f._whom == 0 and not f.hint().contains("{kneel}"), "nothing out here"); press.call(KEY_ALT, false); await frames(2)
	p.pos = s.terrain.at(home + Vector2(0, L.home - 2.0)); await until.call(never, 0.4); ok(f.hint().contains("{kneel}"), "at home"); press.call(KEY_ALT, true); await until.call(never, 0.6); ok(p.target.get("text", "").begins_with("Call") and p.anim & 31 == Figures.KNEEL, "called forth: %s" % p.target); ok(await until.call(func(): return b.dead == 0.0), "and up"); press.call(KEY_ALT, false); await until.call(never, 0.4)
	ok(b.pack == {plate = 5} and b.on == 0 and not w.titles.has(2), "with all they carried"); ok(p.hands() and p.pace == 1.0 and p.manner == 0 and not f.busy(), "your hands are free: %s %s" % [p.bound, p.manner]); var fig: int = w.ents.people[2].fig; ok(w.figs.linen.has(2) and w.figs.worn_by[fig].parts[Look.PARTS.keys().find(Look.ROBE)] == w.figs.made.robe_linen, "in linen"); s.parts.lazarus.linen[2] = 0.01; ok(await until.call(func(): return not w.figs.linen.has(2)), "until it comes off")
	leave(w)

# ---------------------------------------------------------------- wings
func bird_(w: World, kind: String, at: Vector2) -> Sim.Ent:
	var s: Sim = Net.sim; var e := s.spawn(kind, at); e.maxhp = 200.0; e.hp = 200.0; e.y = s.terrain.at(at).y; e.state = "idle"; for i in 120: if not w.ents.view.has(e.id): await frames(1)
	return e
## The silver dove by its keys: up by beating, on by gliding, breath out and in, down again, and off it in the air.
func test_wings_flown() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; s.raid_t = 1e9; var p := w.player; var f := w.feature("wings"); var c := Data.erg_center(0); p.pos = s.terrain.at(c); var cab: bool = Settings.v.cab; Settings.v.cab = false; var e: Sim.Ent = await bird_(w, "dove", c + Vector2(4, 0))
	var high := func() -> float: return p.vy - s.terrain.height(p.vpos.x, p.vpos.y)
	await seconds(0.3); ok(p.target.get("text", "") == "Fly silver dove", "offered: %s" % p.target); ok(not f.gauge.visible, "no breath on foot"); p.deeds.command("use"); await frames(2); ok(p.vehicle == e.id and e.driver == 1, "on it"); ok(f.gauge.visible and p.gamepad.pad_mode() == "soar" and f.hint().contains("{beat}") and not f.hint().contains("seize"), "a gauge and its keys: %s" % f.hint())
	var node: Node3D = w.ents.view[e.id].node; ok(node.get_node("handR").transform.origin.distance_to(node.get_node("armR").transform.origin) > 0.3 and w.ents.view[e.id].rest > 0.9, "it stands with its wings let down"); p.yaw = 0.7; p.pitch = 0.1; key_(KEY_SPACE, true); await seconds(5.0); key_(KEY_SPACE, false)
	ok(high.call() > 8.0, "five seconds of beating: %.1f m up" % high.call()); var had: float = f.gauge.value; ok(had < 0.95, "which costs breath: %.2f" % had); ok(w.ents.view[e.id].rest < 0.05 and w.ents.view[e.id].gear < 0.3, "wings out, feet in"); var me: Dictionary = w.ents.people[1]; ok(me.act == Figures.SIT and me.at.distance_to(node.transform * (Flyer.BIRDS.dove.pilot as Transform3D).origin) < 0.02, "and you are seen on its back: %d" % me.act)
	p.pitch = 0.0; var y := p.vy; await seconds(2.0); ok(f.gauge.value > had, "gliding brings it back: %.2f" % f.gauge.value); ok(y - p.vy < 9.0, "%.1f m lost in two seconds" % (y - p.vy)); ok(p.p2().distance_to(e.pos) < 2.0 and e.y > 1.0, "the host has it there too")
	key_(KEY_S, true); for i in 1500: if not w.ents.view[e.id].stands: await frames(1)
	key_(KEY_S, false); ok(w.ents.view[e.id].stands and high.call() < 0.2, "spread wings bring it down: %.2f m" % high.call()); var hp: float = w.my_stat()[Rows.Crew.HP]; p.deeds.command("use"); await frames(2); ok(p.vehicle == 0 and not f.gauge.visible and w.my_stat()[Rows.Crew.HP] == hp, "off, unhurt")
	await seconds(0.5); p.pos = s.terrain.at(e.pos + Vector2(3, 0)); await seconds(0.3); p.deeds.command("use"); await frames(2); ok(p.vehicle == e.id, "on again: %s" % p.target); key_(KEY_SPACE, true); await seconds(5.0); key_(KEY_SPACE, false); var up: float = high.call(); p.deeds.command("use"); await frames(1); ok(p.vehicle == 0 and up > 5.0 and p.pos.y - s.terrain.height(p.pos.x, p.pos.z) > up - 3.0, "off in the air: %.1f m" % up)
	for i in 900: if e.state != "idle" or not p.grounded: await frames(1)
	ok(p.grounded and e.state == "idle" and absf(e.y - s.terrain.height(e.pos.x, e.pos.y)) < 0.3, "and both come down"); Settings.v.cab = cab; leave(w)
## The same through a controller: the trigger beats, the button that hits seizes.
func test_wings_pad() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; s.raid_t = 1e9; var p := w.player; var f := w.feature("wings"); var c := Data.erg_center(0); p.pos = s.terrain.at(c); var e: Sim.Ent = await bird_(w, "eagle", c + Vector2(5, 0)); await seconds(0.3); p.deeds.command("use"); await frames(2)
	var axis := func(a: JoyAxis, v: float) -> void: var ev := InputEventJoypadMotion.new(); ev.device = 0; ev.axis = a; ev.axis_value = v; Input.parse_input_event(ev); Input.flush_buffered_events()
	var push := func(b: JoyButton, down: bool) -> void: var ev := InputEventJoypadButton.new(); ev.device = 0; ev.button_index = b; ev.pressed = down; Input.parse_input_event(ev); Input.flush_buffered_events()
	axis.call(JOY_AXIS_TRIGGER_RIGHT, 1.0); await seconds(2.0); ok(Pad.on and p.riding.helm.z > 0.9 and p.vy - s.terrain.height(p.vpos.x, p.vpos.y) > 3.0, "the right trigger beats: %s, %.1f m" % [p.riding.helm, p.vy - s.terrain.height(p.vpos.x, p.vpos.y)]); axis.call(JOY_AXIS_TRIGGER_RIGHT, 0.0); axis.call(JOY_AXIS_TRIGGER_LEFT, 1.0); await frames(3); ok(p.riding.helm.z < -0.9 and w.ents.view[e.id].folds > 0.8, "the left one folds: %s" % p.riding.helm); axis.call(JOY_AXIS_TRIGGER_LEFT, 0.0)
	axis.call(JOY_AXIS_LEFT_Y, 1.0); await frames(3); ok(w.ents.view[e.id].flares > 0.8, "the stick back spreads: %s" % p.riding.helm); axis.call(JOY_AXIS_LEFT_Y, 0.0); push.call(JOY_BUTTON_A, true); await frames(2); ok(f._holds, "A reaches out"); push.call(JOY_BUTTON_A, false); await frames(2); ok(not f._holds, "until it is let go"); Input.joy_connection_changed.emit(0, false); await frames(2); Pad.on = false; leave(w)
## The claws: a raider and a friend, seized at once and let go at once, taken back when the host will not have it. Then you hang there.
func test_claws_seen() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; s.raid_t = 1e9; var p := w.player; var f := w.feature("wings"); var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); b.pos = s.terrain.at(c + Vector2(60, 0)); p.pos = s.terrain.at(c)
	var until := func(k: Callable, most := 4.0) -> bool:
		var till := now() + int(most * 1000.0); while not k.call() and now() < till: b.stamp = s.time; await get_tree().process_frame
		return k.call()
	var over := func(at: Vector2, up: float) -> void: p.vpos = at; p.vyaw = 0.0; p.vspd = 0.0; p.yaw = 0.0; p.pitch = 0.0; p.vy = s.terrain.at(at).y + up; w.ents.ride.take(at, 0.0, p.vy); b.stamp = s.time; await frames(2)
	var e: Sim.Ent = await bird_(w, "eagle", c + Vector2(5, 0)); await until.call(func(): return p.target.get("use", "") == "enter"); ok(p.target.get("text", "") == "Fly great eagle", "offered: %s" % p.target); p.deeds.command("use"); await frames(2)
	var foe := s.spawn("enemy", c + Vector2(20, 0), "raider"); foe.maxhp = 60.0; foe.hp = 60.0; foe.cd = 1e9; var big := s.spawn("enemy", c + Vector2(-30, 0), "champion"); big.maxhp = 1e6; big.hp = 1e6; big.cd = 1e9; await until.call(func(): return w.ents.view.has(foe.id) and w.ents.view.has(big.id))
	await over.call(big.pos, 6.0); ok(f.near() == 0, "a champion is too heavy"); await over.call(foe.pos, 25.0); ok(f.near() == 0, "too far down"); await over.call(foe.pos, 6.0); ok(f.near() == foe.id and p.target.get("text", "").contains("{hit}"), "within reach: %s" % p.target)
	p.deeds.press(); var x: Dictionary = w.ents.view[foe.id]; ok(f.mine == foe.id and x.state == "seized", "seized in the same frame"); p.deeds.release(); ok(foe.state == "seized", "the host agrees"); await until.call(func(): return not x.has("from"), 1.0); await frames(2); var g := Flyer.grip(w.ents.view[e.id]).origin; ok(f.hung(x, 0.0)[0].distance_to(g) < 0.01 and f.hung(x, 0.0)[2] == Figures.CARRIED, "hangs in the claws"); ok(f.hint().contains("let go"), "and the keys say so: %s" % f.hint())
	await over.call(c + Vector2(0, 20), 9.0); p.deeds.press(); p.deeds.release(); ok(f.mine == 0 and f._fell.has(foe.id), "let go at once"); await until.call(func(): return not f._fell.has(foe.id) and x.state != "seized", 4.0); ok(foe.state != "seized" and foe.hp < 60.0 and foe.hp > 0.0, "9 m down it hurts: %.0f of 60" % foe.hp); ok(f.hung(x, 0.0).is_empty(), "and then they walk again")
	# the host says no
	foe.hp = 60.0; foe.state = "idle"; await until.call(func(): return x.state != "seized"); var part = s.parts.wings; await over.call(foe.pos, 6.0); s.parts.erase("wings"); p.deeds.press(); p.deeds.release(); ok(f.mine == foe.id, "shown"); await until.call(func(): return f.mine == 0, 3.0); ok(f.mine == 0 and x.state != "seized", "and taken back"); s.parts.wings = part
	# a friend
	s.ents.erase(foe.id); s.ents.erase(big.id); b.pos = s.terrain.at(c + Vector2(0, -20)); await until.call(func(): return w.ents.people.has(2) and w.ents.people[2].get("at", Vector3.ZERO).distance_to(b.pos) < 1.0); await seconds(0.3); await over.call(Vector2(b.pos.x, b.pos.z), 5.0); ok(f.near() == -2 and p.target.get("text", "").contains("Benjamin"), "a friend: %s" % p.target)
	p.deeds.press(); p.deeds.release(); var q: Dictionary = w.ents.people[2]; ok(q.on == e.id and q.seat == Data.CLAWS.seat, "at once"); await frames(3); ok(b.on == e.id and q.act == Figures.CARRIED and q.at.distance_to(Flyer.grip(w.ents.view[e.id]).origin) < 0.6, "hangs there: %d, %.2f m" % [q.act, q.at.distance_to(Flyer.grip(w.ents.view[e.id]).origin)]); await until.call(func(): return false, 1.0); ok(f.mine == -2, "and stays")
	p.deeds.press(); p.deeds.release(); ok(q.on == 0 and f.mine == 0 and w.ents.over.has(2), "and falls when you let go"); await frames(2); ok(b.on == 0, "the host agrees"); await until.call(func(): return not w.ents.over.has(2), 5.0); p.deeds.command("use"); await until.call(func(): return p.vehicle == 0 and p.grounded, 6.0)
	# the other way round
	await until.call(func(): return e.state == "idle" and e.driver == 0, 15.0); s.parts.carry.chain.clear(); s.parts.carry.rest.clear(); b.pos = s.terrain.at(e.pos); s.request(2, "enter", [e.id]); ok(e.driver == 2, "he flies it"); var y: float = e.y + 6.0; e.y = y; b.steer = Vector3(e.pos.x, y, e.pos.y); p.pos = s.terrain.at(e.pos); s.players[1].pos = p.pos; await until.call(func(): return w.ents.view[e.id].driver == 2 and w.ents.people[2].vehicle == e.id)
	await frames(3); q = w.ents.people[2]; ok(q.act == Figures.SIT and q.at.distance_to(w.ents.view[e.id].node.transform * (Flyer.BIRDS.eagle.pilot as Transform3D).origin) < 0.05, "seen on its back: %d" % q.act); s.request(2, "seize", [-1]); await frames(3); ok(p.on == e.id and p.seat == Data.CLAWS.seat and p.bound and not p.hands() and w.ents.people[1].act == Figures.CARRIED, "seized: %s" % [[p.on, p.seat, p.bound, w.ents.people[1].act]]); ok(w.busy() == f and f.hint() == "{use} let go", "one way out: %s" % f.hint())
	p.deeds.command("use"); await frames(2); ok(p.on == 0 and not p.bound and s.players[1].on == 0, "taken"); var hp: float = w.my_stat()[Rows.Crew.HP]; await until.call(func(): return p.grounded and not p.tumbling, 5.0); ok(p.grounded and w.my_stat()[Rows.Crew.HP] == hp, "down, unhurt: %s" % [[p.grounded, p.tumbling, p.pos, p.vel, p.vehicle, p.on, p.dead, p.bound, p.ground.surface(p.pos), w.my_stat()[Rows.Crew.HP], hp]]); leave(w)

# ---------------------------------------------------------------- riding along
## Benjamin drives, you ride along: offered, seated at once, carried without a tremble, and off with the speed of what carried you.
func test_along_seen() -> void:
	for k: String in Data.VILLAGE.seats: ok(EntView.SEATS.get(k, []).size() == Data.VILLAGE.seats[k] or k == "worm", "%s: a place for each of %d" % [k, Data.VILLAGE.seats[k]])
	@warning_ignore("static_called_on_instance")
	ok(EntView.SEATS.keys().all(func(k): return Data.VILLAGE.seats.has(k)) and Data.VILLAGE.seats.worm < Sim.BELLY, "and none that nobody may take"); ok(Voice._room(0, 7, 255) == 0 and Voice._room(0, 7, 2) == 0 and Voice._room(0, 7, 100) == 7 and Voice._room(3, 0, 0) == 3, "only a hull or a belly shuts sound in"); ok(Voice.with(3, 0, 0) == Voice.with(0, 3, 1) and Voice.with(0, 3, 100) != Voice.with(0, 3, 1) and Voice.with(0, 3, 255) == 0 and Voice.with(0, -3, 0) == 0, "a driver and their passenger are together, nobody else")
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var p := w.player; var me: Sim.P = s.players[1]; var f := w.feature("village"); var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); var cc := s.join(3, "Cy"); w.stat(2)
	var until := func(k: Callable, most := 4.0) -> bool:
		var e := now() + int(most * 1000.0); while not k.call() and now() < e: b.stamp = s.time; cc.stamp = s.time; await get_tree().process_frame
		return k.call()
	for k in [["harvester", ""], ["thopter", ""], ["airlifter", ""], ["harvester", "leviathan"]]:
		s.ents.clear(); p.pos = s.terrain.at(c); p.vel = Vector3.ZERO; b.pos = p.pos; cc.pos = s.terrain.at(c + Vector2(60, 0)); var e := s.spawn(k[0], c + Vector2(13.5 if k[1] else 5.0, 0), k[1]); e.maxhp = 1e6; e.hp = 1e6; e.y = s.terrain.at(e.pos).y; e.state = "idle"
		ok(await until.call(func(): return w.ents.view.has(e.id) and p.target.get("use", "") == "enter"), "%s: empty it is yours to drive: %s" % [k, p.target]); s.request(2, "enter", [e.id]); s.seats.hold(cc, e.id, 0)
		ok(await until.call(func(): return p.target.get("use", "") == "along"), "%s: offered: %s" % [k, p.target]); if p.target.get("use", "") != "along": continue
		p.deeds.command("use"); ok(p.on == e.id and p.seat == 1 and me.on == e.id and me.seat == 1, "%s: the first free place, at once" % [k]); ok(p.hands() and p.aboard(), "hands are free"); p.builder.set_build("belt1"); ok(p.builder.build == "", "but not to build"); await frames(2)
		var L: Transform3D = EntView.SEATS[k[1] if k[1] else k[0]][1]; var off := 0.0
		var seen: Vector3 = w.ents.view[e.id].node.position; for i in 90:   # it goes 9 m/s under them, as its driver's machine says
			e.pos += Vector2(9.0 * get_process_delta_time(), 0); e.yaw += 0.3 * get_process_delta_time(); b.steer = Vector3(e.pos.x, e.y, e.pos.y); b.steer_yaw = e.yaw; b.stamp = s.time; await get_tree().process_frame
			off = maxf(off, p.pos.distance_to(w.ents.view[e.id].node.transform * L.origin)); off = maxf(off, w.ents.people[1].at.distance_to(p.pos)); off = maxf(off, w.ents.people[3].at.distance_to(w.ents.view[e.id].node.transform * (EntView.SEATS[k[1] if k[1] else k[0]][0] as Transform3D).origin))
		var way: float = seen.distance_to(w.ents.view[e.id].node.position); ok(off < 0.002 and way > 3.0, "%s: %.3f m from their places on the way of %.1f m" % [k, off, way]); ok(w.ents.people[1].act == EntView.POSES.get(k[0], Figures.IDLE), "%s: they sit as it is made for: %d" % [k, w.ents.people[1].act])
		p.weapon = 1; p.blade.attack(false); await frames(2); ok(w.ents.people[1].act == Figures.LIGHT and p.act == Figures.LIGHT, "%s: a blade is swung from there" % [k]); await until.call(func(): return p.act == 0, 1.0); p.weapon = 0
		s.request(2, "exit", [e.pos, e.y, e.yaw]); await frames(1); ok(p.on == e.id and s.seats.held_by(e.id).size() == 2, "%s: the driver goes, you stay" % [k]); f._vel = Vector3(9, 0, 3); p.deeds.command("use"); ok(p.on == 0 and me.on == 0, "off"); await frames(1); ok(p.vel.x > 6.0 and p.vel.z > 1.5 and p.vel.y > 1.0 and not p.tumbling and not p.grounded, "%s: with its speed, %s" % [k, p.vel]); await until.call(func(): return p.grounded, 3.0); s.seats.let_go(cc)
	# full
	s.ents.clear(); var h := s.spawn("harvester", p.p2() + Vector2(5, 0)); h.maxhp = 1e6; h.hp = 1e6; b.vehicle = h.id; h.driver = 2; b.steer = Vector3(h.pos.x, h.y, h.pos.y); b.steer_yaw = h.yaw; s.seats.hold(cc, h.id, 0); for i in 2: s.seats.hold(s.join(8 + i, "R%d" % i), h.id, i + 1)
	await until.call(func(): return w.ents.people.has(9) and w.ents.people[9].on == h.id); await frames(2); ok(p.target.get("use", "") != "along", "full: not offered: %s" % p.target); var at := p.pos; p.seating.climb("along", [h.id, 1], h.id, 1, p.pos); await frames(2); ok(p.on == 0 and p.pos.distance_to(at) < 0.5 and Vector2(p.vel.x, p.vel.z).length() < 0.5, "and whoever is refused stands where they stood: %s" % (p.pos - at))
	# below you is out of a blade's reach
	var low := s.spawn("enemy", p.p2() + Vector2(0, -1.5), "raider"); low.maxhp = 1e6; low.hp = 1e6; low.cd = 99.0; low.state = "stagger"; await until.call(func(): return w.ents.view.has(low.id)); p.pos = s.terrain.at(low.pos + Vector2(0, 1.5)); var y := p.pos.y; p.pos.y = y + 7.0; ok(low.id in w.ents.cut(false, 0.0), "7 m under you"); p.pos.y = y + 9.0; ok(low.id not in w.ents.cut(false, 0.0), "not 9 m"); s.ents.clear(); p.pos.y = y; leave(w)
## Behind the rider of a serpent, and thrown off by them. And the other way round: you ride, hold it back, and turn too hard.
func test_along_worm_seen() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var p := w.player; var me: Sim.P = s.players[1]; var f := w.feature("village"); var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); s.gear["*"] = ["hooks"]; w.stat(2)
	var e := s.spawn("worm", c, "brood"); e.yaw = atan2(-c.x, -c.y); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; b.pos = s.terrain.at(c); var pace := [0.0]
	var go := func(k: Callable, most := 4.0) -> bool:   # Benjamin steers it as his own machine would
		var end := now() + int(most * 1000.0)
		while not k.call() and now() < end:
			b.stamp = s.time; if b.worm: var dt := get_process_delta_time(); e.yaw += 0.05 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * pace[0] * dt; b.steer = Vector3(e.pos.x, 0, e.pos.y); b.steer_yaw = e.yaw
			await get_tree().process_frame
		return k.call()
	var never := func() -> bool: return false
	p.pos = s.terrain.at(c + Vector2(100, 100)); await go.call(func(): return w.ents.worms.known(e.id)); s.request(2, "mount", [e.id]); ok(b.worm == e.id, "Benjamin rides"); pace[0] = 9.0; await go.call(never, 2.5)
	var stand := func() -> void: var r: Vector3 = w.ents.worms.back(e.id, 3).origin; p.pos = s.terrain.at(Vector2(r.x, r.z) + Vector2(cos(e.yaw), -sin(e.yaw)) * 9.0); p.vel = Vector3.ZERO
	stand.call(); await go.call(never, 0.2); stand.call(); ok(await go.call(func(): return p.target.get("use", "") == "along", 1.0), "held back, you may climb on: %s, %.1f m/s" % [p.target, w.ents.view[e.id].spd]); p.deeds.command("use"); ok(p.on == e.id and p.seat == 0 and me.on == e.id, "behind him, and no hooks are asked for"); await go.call(never, 0.6)
	ok(p.pos.distance_to(w.ents.worms.back(e.id, 3).origin) < 0.05 and w.ents.people[1].act == Figures.RIDE and p.pos.y > s.terrain.height(p.pos.x, p.pos.z) + 4.0, "on its back: %.2f m off" % p.pos.distance_to(w.ents.worms.back(e.id, 3).origin)); pace[0] = 21.0; await go.call(never, 1.0); ok(f._vel.length() > 12.0, "as fast as it goes: %.1f" % f._vel.length())
	s.request(2, "along_shake", []); ok(p.on == 0 and p.tumbling and p.vel.length() > 20.0, "shaken off, through the air: %s" % p.vel); await frames(2); ok(p.tumbling and p.target.get("text", "") == "Benjamin shook you off" and f.busy(), "and you read who did it: %s" % p.target); await go.call(func(): return not p.tumbling); await frames(2); ok(p.hands() and not f.busy() and p.target.get("text", "") != "Benjamin shook you off", "then you stand")
	# too fast to climb on, and he lets go while you sit there
	stand.call(); await go.call(never, 0.5); stand.call(); await frames(1); ok(p.target.get("use", "") != "along", "not at %.0f m/s" % w.ents.view[e.id].spd); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); s.seats.hold(me, e.id, 0); await go.call(never, 0.5); ok(p.on == e.id, "behind him again"); var at := p.pos; s.request(2, "dismount", []); s.tick(); ok(p.on == 0 and p.pos.distance_to(at) < 3.0, "he is off, so are you, right there: %.1f m" % p.pos.distance_to(at)); await frames(1); await frames(1); ok(p.vel.y > -4.0 and Vector2(p.vel.x, p.vel.z).length() > 8.0, "with its speed: %s" % p.vel)
	# you ride. The host is told where you are: 70 m at one stroke it would otherwise know only a thirtieth of a second later, and the serpent can be there before
	s.ents.clear(); e = s.spawn("worm", c, "brood"); e.yaw = atan2(-c.x, -c.y); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; p.pos = s.terrain.at(c); me.pos = p.pos; await go.call(func(): return w.ents.worms.known(e.id)); p.yaw = e.yaw; Net.send("mount", [e.id]); ok(p.worm == e.id, "you ride"); s.seats.hold(b, e.id, 0); var press := func(k: Key, down: bool) -> void: var v := InputEventKey.new(); v.physical_keycode = k; v.keycode = k; v.pressed = down; Input.parse_input_event(v)
	await go.call(never, 0.4); ok(p.riding.trot == 21.0, "at a run"); p.control = true; press.call(KEY_S, true); ok(await go.call(func(): return p.riding.trot == 9.0, 4.0), "held back: %.1f" % p.riding.trot); w.hud._hint(); ok(w.hud.hint.text.contains("{rein}"), w.hud.hint.text); s.seats.hold(s.join(3, "Cy"), e.id, 101); ok(await go.call(func(): return w.feature("jonah").full(e.id), 2.0), "with somebody in its belly"); w.hud._hint(); ok(w.hud.hint.text == w.hud.RIDING + "     {kneel} make it cough", w.hud.hint.text); s.leave(3); press.call(KEY_S, false); ok(await go.call(func(): return p.riding.trot == 21.0, 4.0), "and off again")
	var hard := now(); while b.on and now() - hard < 12000: p.yaw = e.yaw + 1.5; b.stamp = s.time; await get_tree().process_frame
	ok(b.on == 0 and now() - hard > 1500, "a hard turn for %.1f s shakes him off" % ((now() - hard) * 0.001)); leave(w)
## Behind the rider of a serpent, and with somebody behind you, on a machine whose pictures never take equally long: how fast it goes, how fast you leave it and how long a hard turn lasts do not hang on that.
func test_along_uneven() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var p := w.player; var me: Sim.P = s.players[1]; var f := w.feature("village"); var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); s.gear["*"] = ["hooks"]; w.stat(2); var pace := [9.0]
	var e := s.spawn("worm", c, "brood"); e.yaw = atan2(-c.x, -c.y); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; b.pos = s.terrain.at(c); p.pos = s.terrain.at(c + Vector2(100, 100))
	var go := uneven_(w, func() -> void: if b.worm: e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * pace[0] * Data.TICK; b.steer = Vector3(e.pos.x, 0, e.pos.y); b.steer_yaw = e.yaw)
	for i in 20: go.call()
	s.request(2, "mount", [e.id]); for i in 120: go.call()
	var off := 0.0; for i in 40: go.call(); off = maxf(off, absf(w.ents.view[e.id].spd - 9.0))
	ok(b.worm == e.id and off < 1.0, "seen as fast as it is: %.1f m/s off" % off)
	s.seats.hold(me, e.id, 0); pace[0] = 21.0; for i in 100: go.call()
	off = 0.0; for i in 40: go.call(); off = maxf(off, absf(f._vel.length() - 21.0))
	ok(p.on == e.id and off < 3.0, "and so would you be, getting off: %.1f m/s off" % off); s.request(2, "dismount", []); for i in 30: go.call()
	s.ents.clear(); e = s.spawn("worm", c, "brood"); e.yaw = atan2(-c.x, -c.y); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; p.pos = s.terrain.at(c); me.pos = p.pos; for i in 20: go.call()
	p.yaw = e.yaw; Net.send("mount", [e.id]); s.seats.hold(b, e.id, 0); for i in 12: go.call()
	var hard := 0.0; while b.on and hard < 12.0: p.yaw = w.ents.view[e.id].yaw + 1.5; hard += go.call()
	ok(p.worm == e.id and b.on == 0 and hard > Data.VILLAGE.whip_t - 0.1 and hard < Data.VILLAGE.whip_t + 0.6, "a hard turn shakes off after %.1f s" % hard); Net.set_process(true); leave(w)
## Others change over: off a seat they go on from where you saw them sit, and what is said of them from before they changed over is no place in the new frame.
func test_seen_over() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var b: Sim.P = s.players[2]; var go := uneven_(w); var o: Dictionary = w.ents.people[2]; h[3].pos = s.terrain.at(Vector2(0, 0))
	var big := s.spawn("harvester", Vector2(0, 60), "leviathan"); big.maxhp = 1e6; big.hp = 1e6; big.state = "idle"; s.seats.hold(b, big.id, 1); for i in 30: go.call()
	var sat: Vector3 = o.at; ok(o.on == big.id and o.seat == 1 and sat.distance_to(b.pos) > 2.0, "on a seat, far from where the host counts them: %.1f m" % sat.distance_to(b.pos))
	s.seats.let_go(b, sat); var far := 0.0; for i in 30: go.call(); far = maxf(far, o.at.distance_to(sat))
	ok(o.on == 0 and far < 0.1, "off it they are where you saw them: %.2f m" % far)
	# onto the deck and off it by your own hand: for a moment the host still speaks of the other frame
	for up: bool in [true, false]:
		var q := Vector3(3, Deck.Y, 4) if up else Vector3(2.6, 0.3, 41); var to := to_(w, e, q); var away := func() -> float: return on_(w, e, o.at).distance_to(q) if up else o.at.distance_to(to)
		w.ents.claim(2, e.id if up else 0, Sim.WALKS if up else 0, to); far = 0.0
		for i in 12: go.call(); far = maxf(far, away.call())
		if up: b.deck = q; s.seats.hold(b, e.id, Sim.WALKS)
		else: s.seats.let_go(b, to)
		for i in 20: go.call(); far = maxf(far, away.call())
		ok(o.frame == (e.id if up else 0) and far < 0.1, "%s: never anywhere else: %.2f m" % ["set down up there" if up else "taken down", far])
	Net.set_process(true); leave(w)
## A house holds the harvester you drive: your own machine stands still as well, whether you are the host or a guest who hears and is heard three ticks later,
## and drives on once they are felled or have what they came for.
func test_chained_driver() -> void:
	for guest: bool in [false, true]: for end in ["felled", "robbed"]:
		var who := "%s, %s" % ["guest" if guest else "host", end]; var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("wrath"); var p: Player = w.player; var wr: Wrath = s.parts.wrath; var me: Sim.P = s.players[1]; s.worm_cd = 1e9; s.rogue_t = 1e9; s.storm_t = 1e9
		var h := s.spawn("harvester", Data.erg_center(1)); h.maxhp = 1e9; h.hp = 1e9; h.hopper = 50.0; h.driver = 1; me.vehicle = h.id; me.pos = s.terrain.at(h.pos); await frames(8); var line := [[]]; var own := s.emit; var steers := []
		if guest: Net.sim = null; s.emit = func(m, d, to = 0): if to in [0, 1] or to < -1: line[-1].append([Net.message, m, d])
		var go := func(k: int) -> void:
			for i in k:
				me.hp = 100.0; w.me()["hp"] = 100.0
				if guest and i % 6 == 0:
					steers.append([p.pos, p.yaw, 0.0, 0, 0, p.vpos, 0.0, p.vyaw, p.dig, s.time + 0.05, h.id, p.yaw, 0]); if steers.size() > 3: Net.sim = s; Net._apply_state(1, steers.pop_front()); Net.sim = null
					s.tick(); line[-1].append([Net.ents, s.time, s.views.ent_snapshot()]); line[-1].append([Net.message, "state", s.views.slow_state()]); line.append([])
					if line.size() > 4: for m: Array in line.pop_front(): if m[0] == Net.ents: Net.ents.emit(m[1], m[2], 1, 1) else: Net.message.emit(m[1], m[2])
				await get_tree().process_frame
		var key := func(down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = down; Input.parse_input_event(e)
		p.control = true; p.riding.enter(h.id, h.pos, 0.0); key.call(true); await go.call(90); ok(p.vspd > 3.0 and h.chain == 0, "%s: drives %.1f m/s" % [who, p.vspd])
		wr.parties = 1; wr.demands[1] = {what = "dig", id = h.id}; wr._set_out(1); var id: int = wr.bands.keys().back(); wr.bands[id].t = 0.0; wr._come(id, wr.bands[id]); for i in 100:
			if h.chain: break
			if i % 20 == 0: for e in wr.of_band(id): e.pos = h.pos + Vector2(e.id % 3 * 2.0 - 2.0, -26.0).rotated(-h.yaw)   # ahead of it, once more if it got past them
			await go.call(6)
		await go.call(100); ok(h.chain == id and f.holds(h.id), "%s: they hold it" % who); if h.chain == 0: key.call(false); Net.sim = s; s.emit = own; leave(w); continue
		var at: Vector2 = wr.bands[id].hold.at; p.dig = true; var far := [0.0]; for i in 20: await go.call(6); far[0] = maxf(far[0], maxf(p.vpos.distance_to(at), h.pos.distance_to(at)))
		ok(far[0] < 0.03 and not p.dig and absf(p.vspd) < 0.01, "%s: at full throttle %.2f m from there, digs %s" % [who, far[0], p.dig]); ok("Chains 2:" in w.hud.hint.text and not "{dig}" in w.hud.hint.text, "%s: %s" % [who, w.hud.hint.text]); ok(f._mm.multimesh.visible_instance_count > 20, "%s: %d links are seen" % [who, f._mm.multimesh.visible_instance_count])
		for e in wr.of_band(id) if end == "felled" else []: s.fight.hurt_enemy(e, 1e9, 1)
		if end == "robbed": wr.bands[id].hold.left = 0.1
		await go.call(150); ok(h.chain == 0 and not f.holds(h.id) and f.chained.is_empty() and p.vpos.distance_to(at) > 8.0, "%s: free, %.0f m on" % [who, p.vpos.distance_to(at)]); ok(h.pos.distance_to(p.vpos) < 6.0, "%s: for the host as well: %.1f m" % [who, h.pos.distance_to(p.vpos)]); ok(f._mm.multimesh.visible_instance_count == 0, "%s: nothing is left lying" % who); ok((h.hopper == 0.0) == (end == "robbed"), "%s: %.0f in it" % [who, h.hopper])
		key.call(false); await frames(1); Net.sim = s; s.emit = own; leave(w)
