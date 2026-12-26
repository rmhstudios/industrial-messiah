extends Node
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)

## The seat of every machine: view inside and outside remembered apart, the eye goes with the hull, smoothly and alike at any frame rate, and the hull gets its missing piece back.
class Bench:   # as much of the world and the player as a cockpit asks for
	var ents = self; var st := {techs = {}}; var fx = self; var sky = self; var spice = self; var nat = self; var terrain = self; var view := {}; var _dust := {}
	var vehicle := 0; var overview := false; var dead := false; var puppet := false; var yaw := 0.0; var pitch := -0.1; var trauma := 0.0; var cam := Camera3D.new(); var _fov := 70.0; var vspd := 0.0; var vpos := Vector2.ZERO; var vyaw := 0.0; var helm := Vector3.ZERO; var dig := false; var first_person := false; var _in := 0.0; var _eye := Vector3.ZERO
	func sun_dir() -> Vector3: return Vector3(0.0, -0.2, -1.0).normalized()
	func rich_at(_p: Vector2) -> float: return 0.5
	func my_stat() -> Array: return [0, 0, 0, 0, 0, 0, 70.0]
	func height(_x: float, _z: float) -> float: return 0.0
func test_cockpit() -> void:
	var conf = Settings; conf.temp = true; var kept := [conf.v.cab, conf.v.eyes, conf.v.shake]; var pl := Player.new(); conf.v.cab = true; conf.v.eyes = true; pl.first_person = true
	pl.vehicle = 7; pl.see(false); ok(not conf.v.cab and conf.v.eyes and pl.first_person and not pl.seeing(), "outside in a vehicle, still own eyes on foot"); pl.vehicle = 0; ok(pl.seeing(), "on foot it is as it was"); pl.see(false); pl.vehicle = 7; pl.see(true); ok(conf.v.cab and not conf.v.eyes and not pl.first_person, "and the other way round"); pl.free()
	var b := Bench.new(); add_child(b.cam); for k in ["soft", "thin", "smoke", "spice"]: b._dust[k] = ShaderMaterial.new()
	var c := Cockpit.new(); c.w = b; c.p = b; add_child(c); conf.v.shake = 1.0; var id := 0
	for k: String in Cockpit.CABS:
		var ends := []; id += 1
		for fps in [20, 60, 60.5]:   # 60.5: frames of uneven length
			var n: Node3D = Mats.node(k); var hull: MeshInstance3D = n.get_node("body"); var e := {id = id, kind = "harvester" if k in ["harvester", "behemoth", "leviathan"] else k, sub = k if Data.GIANTS.has(k) else "", node = n, hp = 0.8, hopper = 300.0, pos = Vector2.ZERO}
			if k == "airlifter": n = Lifter.new(); hull.owner = null; n.body = hull.get_parent(); e.node = n; n.add_child(hull.get_parent()); e.hopper = 0.0; e.dock = 0.0
			add_child(n); b.view = {id: e}; b.vehicle = id; b.yaw = 0.0; b.trauma = 0.0; var t := 0.0; var bad := 0; var last := Vector3.ZERO; var was := Vector3.ZERO; var worst := 0.0; var off := 0.0; 
			var i := 0
			while t < 4.0 - 0.001:
				var dt: float = 1.0 / fps if fps != 60.5 else [0.008, 0.025, 0.016, 0.017][i % 4]; dt = minf(dt, 4.0 - t); t += dt; i += 1; var s := smoothstep(0.3, 1.5, t); b.vspd = 12.0 * s; b.helm = Vector3(sin(t), s, 0.2); b.trauma = maxf(0.0, 0.5 - t) if t < 0.5 else 0.0; b.dig = t > 2.0
				var h := t - dt; s = smoothstep(0.3, 1.5, h)   # hulls stand where the frame before put them
				n.transform = Transform3D(Basis.from_euler(Vector3(sin(h * 1.3) * 0.08, h * 0.3 * s, sin(h) * 0.10)), Vector3(0, 40, 0) + Vector3(0, 0, -1) * 6.0 * maxf(0.0, h - 0.9) * s); b.vyaw = n.rotation.y; if not c.look(dt): bad += 1; continue
				var at: Vector3 = n.global_transform.orthonormalized().affine_inverse() * c.eye.origin; if not c.eye.is_finite() or not b.cam.global_transform.is_finite(): bad += 1
				var seat: Vector3 = Cockpit.CABS[k].at + Cockpit.CABS[k].eye; off = maxf(off, at.distance_to(seat)); var v := (at - was) / dt; if i > 2: worst = maxf(worst, (v - last).length()); 
				last = v; was = at
				for m in c._cab.get_children(): if not m.transform.is_finite(): bad += 1
				for m in c._hands.values(): if not m.transform.is_finite() or m.position.distance_to(Cockpit.CABS[k].eye) > 1.2: bad += 1
			ok(bad == 0, "%s at %s fps: view and controls stay whole, hands in reach (%d bad)" % [k, fps, bad]); ok(off < 0.16 and worst < 0.35, "%s at %s fps: the head stays within %.3f m of its place, no jerk over %.2f m/s" % [k, fps, off, worst]); ends.append([n.global_transform.orthonormalized().affine_inverse() * c.eye, c._x.speed.x, c._x.steer.x])
			if fps == 60:
				var t0 := Time.get_ticks_usec(); for q in 300: c.look(0.0166)
				print("    %s: %.0f us a frame" % [k, (Time.get_ticks_usec() - t0) / 300.0])
			ok(hull.get_surface_override_material(0) != null and c._cab.visible, "%s: the hull makes room" % k); conf.v.cab = false; ok(not c.look(0.016) and hull.get_surface_override_material(0) == null and not c._cab.visible and not c._lamp.visible, "%s: and is whole from outside" % k); conf.v.cab = true; n.free()
		for q in [1, 2]: ok(ends[0][0].origin.distance_to(ends[q][0].origin) < 0.03 and ends[0][0].basis.z.angle_to(ends[q][0].basis.z) < 0.02 and absf(ends[0][1] - ends[q][1]) < 0.03 and absf(ends[0][2] - ends[q][2]) < 0.06, "%s: the same end at any frame rate %s" % [k, [ends[0], ends[q]]])
	conf.v.shake = 0.0; b.vehicle = 0; c.look(0.1); ok(not c.on, "nobody drives: no cockpit"); c.free(); b.cam.free(); conf.v.cab = kept[0]; conf.v.eyes = kept[1]; conf.v.shake = kept[2]

## As much of a client as being held needs, on the land of a real sim.
class Hall:
	var terrain: Terrain; var fac: Factory; var figs = self; var nat := NativeFigures.new(); var ents := EntView.new(); var player := Player.new(); var hud = self; var tempo = self; var sky = self; var clock := 0.5; var slow := 1.0; var my_id := 1; var st := {techs = {}}; var looks := {}
	func wear(_fig: int, _look: PackedByteArray, _key: Variant) -> void: pass
	func undress(_fig: int) -> void: pass
	func on_build(_t: String) -> void: pass
	func has_gear(_k: String, _id := 0) -> bool: return false
	func feature(_id: String) -> Feature: return null
	func busy() -> Feature: return null
	func strike(_k: int) -> void: pass
## The host believes nobody's own word about where they are while something holds them, and the client sits where it is drawn.
func test_held() -> void:
	var s := Sim.new(5); var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var net = Net.get_script().new(); net.sim = s; var at := s.terrain.at(Vector2(70, 70)); for p: Sim.P in [a, b, c]: p.pos = at
	var h := s.spawn("harvester", Vector2(70, 70)); var say := func(to: Vector3, more := []) -> void: net._apply_state(2, [to, 1.5, 0.25, 37, 48, Vector2(500, 500), 9.0, 2.0, true, 7.0, more[0] if more else 0, 1.25] + more)
	say.call(at + Vector3(5, 0, 0)); ok(b.pos == at + Vector3(5, 0, 0), "on foot your own machine says where you are")
	s.hold(b, h.id, 0); var held := b.pos; b.yaw = 0.0; b.pitch = 0.0; b.anim = 0; b.look = 0.0; say.call(at + Vector3(300, 0, 0)); ok(b.pos == held and b.on == h.id, "held, it does not"); ok(b.yaw == 1.5 and b.pitch == 0.25 and b.anim == 37 and b.look == 1.25, "but where you look and what you do")
	say.call(at, [h.id, 7, -1, 0]); ok(b.on == h.id and b.seat == 0 and h.driver == 0 and h.pos == Vector2(70, 70), "nor takes the wheel by saying so"); s.let_go(b); say.call(at, [-1, 7]); ok(b.on == 0 and b.pos == at, "nor holds on by saying so"); net.free()
	# the client
	var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var v := w.ents; var p := w.player; Net.sim = s; s.trust = true; s.emit = func(m, d, to = 0): if m == "held" and to == 1: p.told(d)
	var folk := func() -> void: v.crowd(Wire.unpack_people(Wire.pack_people(s.player_snapshot())))
	var draw := func() -> void:
		for i in 3: v._carried(0.016, false); p._held(0.016) if p.on else null; v.own(0.016); w.nat.update(0.016, p.pos, 200.0, [], 8)
	var n3 := Node3D.new(); n3.transform = Transform3D(Basis.from_euler(Vector3(0.1, 2.0, 0.05)), at + Vector3(0, 0.3, 0)); v.view[h.id] = {id = h.id, kind = "harvester", sub = "", pos = h.pos, yaw = 2.0, x = 0.0, node = n3}
	b.anim = 0; b.stamp = 1.0; c.stamp = 1.0; p.pos = at; s.hold(b, h.id, 0); s.hold(c, -2, 0); folk.call(); v._up_person(2, v.people[2], 0.016); draw.call(); var top: Vector3 = n3.transform * (EntView.SEATS.harvester[0] as Transform3D).origin
	ok(v.people[2].at.distance_to(top) < 0.01 and absf(angle_difference(v.people[2].yaw, 2.0)) < 0.02, "drawn on the seat, whatever the host rounds it to"); var up: Vector3 = v.people[3].at - top; ok(up.y > 1.2 and up.y < 1.8 and Vector2(up.x, up.z).length() < 0.5, "and whoever they carry on their shoulder: %s" % up); ok(absf(angle_difference(v.people[3].yaw, 2.0 + PI)) < 0.02, "looking back")
	n3.position += Vector3(4, 0, 0); v._carried(0.016, false); ok(v.people[2].at.distance_to(top + Vector3(4, 0, 0)) < 0.01 and v.people[3].at.distance_to(top + up + Vector3(4, 0, 0)) < 0.1, "both come along in the same frame")
	ok(v.seat_at(h.id, 7, 2).origin.is_equal_approx(s.terrain.at(h.pos) + Vector3.UP * 1.5), "a place nobody has made is above the middle"); ok(v.seat_at(999, 0, 2).origin == v.people[2].at and v.seat_at(-9, 0, 2).origin == v.people[2].at, "what is not here moves nobody")
	s.let_go(c); s.let_go(b); folk.call(); ok(v.people[2].on == 0 and v.people[2].track.pos.distance_to(v.people[2].at) < 0.01, "they walk on from there"); ok(p.on == 0 and p.hands(), "all that was about others")
	p.weapon = 1; p.lmb = true; p.act = 5; p.dodge_t = 0.2; p.set_build("belt1"); s.hold(a, h.id, 0); ok(p.on == h.id and p.build == "" and p.act == 0 and not p.lmb and p.dodge_t == 0.0, "whatever you were doing ends"); draw.call(); ok(p.pos.distance_to(n3.transform * (EntView.SEATS.harvester[0] as Transform3D).origin) < 0.01 and v.people[1].at == p.pos, "you sit"); p.control = true
	ok(p.hands(), "with your hands free"); p.set_build("belt1"); p.command("remove"); p.command("jump"); p.command("roll"); ok(p.build == "" and not p.removing and p.vel == Vector3.ZERO and p.dodge_t == 0.0, "but not to build, jump or roll")
	p._use(); ok(p.on == 0 and a.on == 0 and p.p2().distance_to(h.pos) > 4.0 and absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 0.01, "off with the use key, on both sides at once"); p._use(); ok(p.on == 0, "once")
	s.hold(a, -2, 0); ok(p.on == -2 and not p.hands(), "carried: no hands"); p._use(); ok(p.on == -2 and a.on == -2, "and no getting off"); s.let_go(a, at); ok(p.on == 0 and p.pos == at, "until they set you down")
	s.hold(a, h.id, 100); ok(p.on == h.id and not p.hands(), "nor in a belly"); p._use(); ok(p.on == h.id, "nor out of it"); s.hold(a, h.id, 0); p.fall(); ok(p.dead and p.on == 0, "who falls, falls off")
	Net.sim = null; s.emit = func(_m, _d, _p = 0): pass
	n3.free(); v.free(); p.free()

class Bench_ extends Part:   # stands for any feature with seats
	func request(p: Sim.P, act: String, a: Array) -> bool:
		if act != "sit": return false
		if a[1] != 9: s.hold(p, a[0], a[1])   # 9: too far away, it does not even get to hold
		return true
## The same id twice: a game that crashed is silent, and its place is taken over. One that still speaks was started twice on one machine.
func test_again() -> void:
	var s := Sim.new(5); Net.sim = s; var A := "00000000000000aa"; var h := s.join(1, "Host", A); var p := s.join(2, "Asher", "00000000000000bb"); var now := Time.get_ticks_msec(); Net.ready_peers = {1: true, 2: true}; Net.ears = {1: true, 2: true}
	h.heard = now - 60000; ok(Net._again(A) == "", "the host's own game cannot be gone"); ok(s.players.size() == 2, "and stays")
	Net._apply_state(2, [Vector3.ZERO, 0.0, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, 1.0, 0, 0.0]); ok(p.heard >= now, "every word counts"); ok(Net._again("00000000000000BB") == "" and Net.ready_peers.has(2), "it still speaks: the new one is a stranger")
	p.heard = Time.get_ticks_msec() - 2100; ok(Net._again("00000000000000BB") == "00000000000000BB" and not Net.ready_peers.has(2), "silent for 2 s: its place is free, and it hears nothing more"); ok(Net.ears == {1: true}, "no voices either"); ok(Net._again("cccccccccccccccc") == "cccccccccccccccc", "somebody else"); ok(Net._again([5]) == "", "nonsense")
	Net._welcome(3, "Asher", "00000000000000bb"); ok(not s.players.has(2) and s.players[3].name == "Asher" and s.players[3].heard > Time.get_ticks_msec() + 5000, "taken over. While they load nobody counts them as silent")
	Net.sim = null; Net.ready_peers = {}; Net.ears = {}
	var had = Settings.profile.id; Settings.profile.id = "x"; var a: String = Settings.me(); ok(Sim.hex_id(a) == a and a != "" and Settings.me() == a and Settings.profile.id == a, "a machine has one id: made once"); Settings.profile.id = had; Settings._save_in = -1.0
## The host is gone before the world is all shown: the loading picture lies over the menu and must go, or nobody can click anything any more.
class Main_ extends "res://scripts/client/main.gd":
	func _ready() -> void: pass
	func _live() -> void: pass
class Menu_ extends Node:
	var said := ""
	func notice(t: String) -> void: said = t
func test_gone() -> void:
	var m := Main_.new(); m.menu = Menu_.new(); m.add_child(m.menu); add_child(m); var l := Loading.open(get_tree()); await get_tree().process_frame; ok(l.is_inside_tree() and not l.leaving, "loading"); m._failed("The host closed the session"); ok(l.leaving and m.menu.said == "The host closed the session", "told, and the cover goes"); l.queue_free(); m.free()
## A game as it was before people were known by their machine: it says and hears nothing but the version.
class OldNet extends "res://scripts/net.gd":
	func _ready() -> void:
		super(); for c in multiplayer.connected_to_server.get_connections(): multiplayer.connected_to_server.disconnect(c.callable)
		multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, my_name, Data.VERSION))
	@rpc("any_peer", "reliable") func _hello(name_: String, version: String) -> void:
		var id := multiplayer.get_remote_sender_id(); if ready_peers.has(id): return
		if version != Data.VERSION: _turn_away(id, "Version mismatch: host runs %s" % Data.VERSION); return
		_welcome(id, name_)
## A game with our number and ids, from before builds told each other what they can do. As a host it has no parts to greet with.
class IdNet extends OldNet:
	func _ready() -> void:
		super(); for c in multiplayer.connected_to_server.get_connections(): multiplayer.connected_to_server.disconnect(c.callable)
		multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, my_name, "%s %s" % [Data.VERSION, who if who != "" else "-"]))
	@rpc("any_peer", "reliable") func _hello(name_: String, version: String) -> void:
		var id := multiplayer.get_remote_sender_id(); if ready_peers.has(id): return
		if version.get_slice(" ", 0) != Data.VERSION: _turn_away(id, "Version mismatch: host runs %s" % Data.VERSION); return
		sim.parts.clear(); _welcome(id, name_, version.get_slice(" ", 1))
## Two games in one: what the guest is told, "in" or why not, and "" if nobody answers it. Between real connections, since a call with an argument too many is lost there.
func _knock(host: Node, guest: Node, id: String) -> String:
	var said := [""]; for q in [["HallA", host], ["HallB", guest]]: var hall := Node.new(); hall.name = q[0]; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); q[1].name = "Net"; hall.add_child(q[1])
	var port := randi_range(25000, 60000); host.dedicated = true; host.awake = true; host.host({seed = 5, name = "door"}, true, port); guest.who = id; guest.my_name = "Asher"
	guest.message.connect(func(m, _d): if m == "welcome": said[0] = "in"); guest.failed.connect(func(t): said[0] = t); guest.join("127.0.0.1", port)
	var end := Time.get_ticks_msec() + 5000; while said[0] == "" and Time.get_ticks_msec() < end: await get_tree().process_frame
	if said[0] == "in": var p: Sim.P = host.sim.players.values()[0]; said[0] = "in as %s, %s" % [p.name, "known" if p.id == host.sim.folk_key(id) and p.id != "" else "not known"]
	host.stop(); guest.stop(); for q in [host, guest]: q.get_parent().free()
	return said[0]
## Eight are a crew. A game that crashed holds its line to the host for up to 40 s, and whoever plays it still comes back at once. A ninth is told why not.
func _guest(port: int, name_: String, id: String, word := "") -> Array:
	var g: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Guest_%d" % get_child_count(); add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); g.name = "Net"; hall.add_child(g); g.my_name = name_; g.who = id; g.key = word
	var said := [""]; g.message.connect(func(m, _d): if m == "welcome": said[0] = "in"); g.failed.connect(func(t): said[0] = t); g.join("127.0.0.1", port); var end := Time.get_ticks_msec() + 6000; while said[0] == "" and Time.get_ticks_msec() < end: await get_tree().process_frame
	return [g, said[0]]
func test_full() -> void:
	var was: bool = Settings.temp; Settings.temp = true
	for word in ["", "manna"]:
		var host: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Inn"; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); host.name = "Net"; hall.add_child(host); host.dedicated = true; host.awake = true; var port := randi_range(25000, 60000); host.host({seed = 5, name = "inn", lock = word}, true, port)
		var crew := []; for i in Data.MAX_PLAYERS: crew.append(await _guest(port, "P%d" % i, "%016x" % (16 + i), word))
		ok(crew.all(func(g): return g[1] == "in") and host.sim.players.size() == 8, "a full crew: %s" % [crew.map(func(g): return g[1])])
		var lost: Node = crew[3][0]; var line = lost.multiplayer.multiplayer_peer; lost.multiplayer.multiplayer_peer = null; for p: Sim.P in host.sim.players.values(): if p.name == "P3": p.heard = Time.get_ticks_msec() - 3000   # no goodbye: the host still believes in the line
		var back := await _guest(port, "P3", "%016x" % 19, word); ok(back[1] == "in" and host.sim.players.size() == 8 and host.sim.players.values().filter(func(p): return p.name == "P3").size() == 1, "who crashed comes back to a full crew: \"%s\"" % back[1])
		var ninth := await _guest(port, "Late", "%016x" % 99, word); ok(ninth[1] == "This crew is full", "a ninth is told: \"%s\"" % ninth[1]); var twice := await _guest(port, "P5", "%016x" % 21, word); ok(twice[1] == "This crew is full" and host.sim.players.size() == 8, "nor does a second game on one machine get in: \"%s\"" % twice[1])
		host.stop(); for g in crew + [back, ninth, twice]: g[0].stop()   # the host first: here it cannot hear a goodbye while a guest waits for that
		line.close(); for q in crew + [back, ninth, twice]: q[0].get_parent().free()
		hall.free()
	Settings.temp = was
## Old and new hosts and guests, all with the same number: whoever does not fit is told so, and nobody waits for ever.
func test_hello() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var New: GDScript = load("res://scripts/net.gd"); var A := "00000000000000aa"; var V := Data.VERSION; var B: String = New.build(); var other: String = New.OTHER; ok(other.contains(V) and not other.contains("mismatch"), "in plain words: %s" % other); ok(B.length() == 8 and B == New.build() and not B.contains(" "), "a short word for this build: %s" % B)
	for q in [["new to new", New.new(), New.new(), A, "in as Asher, known"], ["without an id", New.new(), New.new(), "", "in as Asher, not known"], ["old to old", OldNet.new(), OldNet.new(), A, "in as Asher, not known"],
		["old to new", New.new(), OldNet.new(), A, "The host runs a newer build of %s" % V], ["new to old", OldNet.new(), New.new(), A, "The host runs an older build of %s" % V],
		["ids to new", New.new(), IdNet.new(), A, other], ["new to ids", IdNet.new(), New.new(), A, other]]:
		var got: String = await _knock(q[1], q[2], q[3]); ok(got == q[4], "%s: \"%s\"" % [q[0], got])
	for q in [[V + " " + A + " " + B, ""], [V + " - " + B, ""], [V + " - " + B + " and more tomorrow", ""], [V + " " + A, other], [V + " -", other], [V + " - 00000000", other], [V + " - ", other], ["0.1 " + A + " " + B, "Version mismatch: host runs %s" % V], [V, "The host runs a newer build of %s" % V], ["0.1 " + A, "Version mismatch: host runs %s" % V], ["0.1", "Version mismatch: host runs %s" % V], ["", "Version mismatch: host runs %s" % V], [" " + V, "Version mismatch: host runs %s" % V]]: ok(New.misfit(q[0]) == q[1], "\"%s\": %s" % [q[0], New.misfit(q[0])])
	Settings.temp = was
## Climbing on and off shows at once, and whatever the host makes of it, both sides agree in the end.
func test_seats() -> void:
	var s := Sim.new(5); s.add_part("bench", Bench_.new()); var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var at := s.terrain.at(Vector2(70, 70)); for q: Sim.P in [a, b, c]: q.pos = at
	var h := s.spawn("harvester", Vector2(75, 70)); h.maxhp = 600.0; h.hp = 600.0; var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var v := w.ents; var p := w.player; Net.sim = s; Net.sent = 0; s.trust = true; p.control = true
	var post := []; s.emit = func(m, d, to = 0): if to == 1 and m == "held": post.append(d)
	var mail := func() -> void: while post: p.told(post.pop_front())
	var same := func() -> bool: return p.on == a.on and p.seat == a.seat
	var n3 := Node3D.new(); n3.position = s.terrain.at(h.pos); v.view[h.id] = {id = h.id, kind = "harvester", sub = "", pos = h.pos, yaw = 0.0, x = 0.0, node = n3, driver = 0, track = Track.new()}
	# two want one seat
	s.request(3, "sit", [h.id, 0]); p.climb("sit", [h.id, 0], h.id, 0, p.pos); ok(p.on == h.id, "shown at once"); mail.call(); ok(c.on == h.id and p.on == 0 and a.on == 0 and p.pos == a.pos, "the slower one stands again"); s.request(3, "leave_seat", [])
	p.climb("sit", [h.id, 9], h.id, 9, p.pos); mail.call(); ok(p.on == 0, "also when the feature itself refuses"); p.climb("sit", [h.id, 0], h.id, 0, p.pos); mail.call(); ok(p.on == h.id and same.call(), "free: it stays")
	# the host's own player hears the answer before the call is over
	s.emit = func(m, d, to = 0): if to == 1 and m == "held": p.told(d)
	s.let_go(a); s.hold(c, h.id, 0); p.climb("sit", [h.id, 0], h.id, 0, p.pos); ok(p.on == 0 and same.call(), "the same on the host"); s.let_go(c); p.climb("sit", [h.id, 0], h.id, 0, p.pos); ok(p.on == h.id and same.call(), "and when it is free")
	# off and on again within one round trip
	s.emit = func(m, d, to = 0): if to == 1 and m == "held": post.append(d)
	p._use(); ok(p.on == 0 and a.on == 0, "off"); p.climb("sit", [h.id, 0], h.id, 0, p.pos); var kept := true
	while post: p.told(post.pop_front()); kept = kept and p.on == h.id
	ok(kept and same.call(), "the late answer to the first does not throw you off"); p._use(); s.hold(a, -2, 0); mail.call(); ok(p.on == -2 and same.call(), "what the host does on its own counts"); s.let_go(a); mail.call()
	s.hold(a, h.id, 0); mail.call(); s.hold(a, -2, 0); p._use(); mail.call(); ok(p.on == -2 and same.call(), "lifted off the seat just as you got up")
	# whoever carries you gets into a vehicle: nobody follows them out of sight
	var folk := func() -> void: v.crowd(Wire.unpack_people(Wire.pack_people(s.player_snapshot())))
	var draw := func() -> void:
		for i in 3: for k in [2, 3]: if not v.people[k].on: v._up_person(k, v.people[k], 0.016)
		for i in 3: v._carried(0.016, false); p._held(0.016) if p.on else null; v.own(0.016); w.nat.update(0.016, p.pos, 200.0, [], 8)
	b.stamp = 1.0; c.stamp = 1.0; b.pos = at; folk.call(); draw.call(); s.request(2, "enter", [h.id]); ok(b.vehicle == h.id, "they drive"); folk.call(); draw.call(); ok(p.pos.y > at.y - 2.0, "drawn above ground before you hear of it: %.1f" % p.pos.y); mail.call(); ok(p.on == 0 and p.pos.distance_to(at) < 3.0, "then you stand"); s.request(2, "exit", [])
	# you carry and get in: it shows before the host knows
	s.hold(c, -1, 0); p.pos = at; p.yaw = 0.0; folk.call(); draw.call(); ok(v.people[3].at.y > at.y + 1.0, "on your shoulder"); p.enter(h.id, h.pos, h.yaw); draw.call(); ok(v.people[3].on == 0, "you let go"); folk.call(); draw.call(); var q: Vector3 = v.people[3].at; ok(v.people[3].on == 0 and q.distance_to(at) < 3.0 and absf(q.y - s.terrain.height(q.x, q.z)) < 0.6, "beside where you stood, though the host still says otherwise: %s" % (q - at))
	s.request(1, "enter", [h.id]); ok(c.on == 0, "now it knows"); folk.call(); draw.call(); ok(v.people[3].at.distance_to(q) < 1.5, "and nobody jumps")
	# at the wheel, on a serpent or fallen you climb nowhere: else you would have got off here while the host keeps you there
	var asks := Net.sent; p.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.vehicle == h.id and p.on == 0 and a.vehicle == h.id and Net.sent == asks, "not from the wheel"); p.enter(0, p.vpos, p.vyaw); s.request(1, "exit", [])
	p.worm = 77; p.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.worm == 77 and p.on == 0 and Net.sent == asks, "nor from a serpent"); p.worm = 0; p.dead = true; p.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.on == 0 and Net.sent == asks, "nor when fallen"); p.dead = false
	# a rider or somebody on a seat is drawn where they are, so they can carry
	var e := s.spawn("worm", Vector2(300, 0)); e.state = "ride"; e.driver = 2; b.worm = e.id; v.view[e.id] = {id = e.id, kind = "worm", sub = "", pos = e.pos, yaw = 0.0, x = 0.0, node = null, grip = Vector3.ZERO, perch = 1.0, state = "ride", driver = 2, track = Track.new()}; v.people[2].sat = e.id; s.hold(c, -2, 0); folk.call(); draw.call()
	var up: Vector3 = v.people[3].at - v.people[2].at; ok(up.y > 0.8 and up.y < 1.8 and v.people[2].at.y > s.terrain.height(300, 0), "on a serpent: %s" % up)
	b.worm = 0; s.let_go(c); s.hold(b, h.id, 0); s.hold(c, -2, 0); folk.call(); draw.call(); up = v.people[3].at - v.people[2].at; ok(up.y > 1.2 and up.y < 1.8 and v.people[2].at.y > at.y + 4.0, "on a seat: %s" % up)
	Net.sim = null; Net.sent = 0; s.emit = func(_m, _d, _p = 0): pass
	n3.free(); v.free(); p.free()

## An illuminated page: its file, its name, and that everything the chronicle may say has room on it.
func test_leaf() -> void:
	var dir := "user://test_pages_%d" % (randi() % 100000); var path := dir + "/deep/one.png"; var img := Image.create(320, 200, false, Image.FORMAT_RGBA8); img.fill(Color.CORAL)
	ok(Leaf.write(img, path) == OK, "written into a folder that was not there"); var back := Image.load_from_file(path); ok(back != null and back.get_size() == Vector2i(1600, 2000) and back.get_format() == Image.FORMAT_RGB8, "and it is a picture of that size"); ok(img.get_size() == Vector2i(320, 200), "the picture it came from stays as it was")
	Engine.print_error_messages = false; var e := Leaf.write(img, path + "/two.png"); Engine.print_error_messages = true; ok(e != OK, "a file in the way is said so");   # the engine would complain about it, too
	DirAccess.remove_absolute(path); DirAccess.remove_absolute(dir + "/deep"); DirAccess.remove_absolute(dir)
	var f := Leaf.file(9, "worm_slain"); ok(f.begins_with("user://pages/day-009-worm_slain-") and f.ends_with(".png") and f.length() == "user://pages/day-009-worm_slain-153012.png".length(), f)
	var odd := Leaf.file(9, "../../a/b\\c:..d").trim_prefix("user://pages/"); ok(not "/" in odd and not ".." in odd and not "\\" in odd and not ":" in odd, odd)
	var had := DirAccess.dir_exists_absolute("user://pages"); DirAccess.make_dir_recursive_absolute("user://pages"); var made := []; for i in 12: var one := Leaf.file(9, "test_twice"); made.append(one); FileAccess.open(one, FileAccess.WRITE).store_8(1)
	var other := {}; for q in made: other[q] = 1; DirAccess.remove_absolute(q)
	ok(other.size() == 12 and made.all(func(q): return q.ends_with(".png")), "kept within one second they do not write over each other: %s" % [other.keys()]); if not had: DirAccess.remove_absolute("user://pages")
	var P = load("res://scripts/client/features/chronicles.gd").Press; P._come(PackedByteArray([1]), 999); ok(P.mail.is_empty(), "an answer nobody waits for is not kept")
	var long := "W".repeat(40); var small := 0; for k in Verses.GREAT:
		for q in Verses.ROWS[k][1]:
			var said := Verses.fill(q, Verses.words(k, long, [long], 12, 77)); var l := Leaf.lay(said); small += int(l.px < 64); ok(l.fits, "no room for: " + said)
			var again: String = said.left(1) + " ".join(l.rows.map(func(r): return r[1])); ok(again.replace(" ", "") == said.replace(" ", ""), "nothing is lost of: " + said)
			for r in l.rows: var wide: float = UI.font("title", 600).get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, l.px).x; ok(r[0].x + wide <= 1460.5 and r[0].x >= (470.0 if r[0].y < 1530.0 else 140.0) and r[0].y + l.px <= Leaf.LOW, "inside the border: %s" % [r])
	ok(Leaf.lay("And it was so.").px == 64 and Leaf.lay("And they laughed. ".repeat(30)).px < 64, "small letters only when it must be"); ok(Leaf.lay("").rows.is_empty() and Leaf.lay("A").rows.is_empty(), "nothing to say is no trouble")
	var book = load("res://scripts/client/features/chronicles.gd").new(); for i in 14: book.put({key = "worm_slain", day = i, line = str(i), tex = null})
	ok(book.pages.size() == 12 and book.pages[0].day == 13 and book.pages[-1].day == 2, "the last twelve are kept, newest first"); book.free()
## A line or a field is as good as its worst tile, not as its first.
func test_line() -> void:
	var s := Sim.new(5); s.fac.keep_out = [[Vector2(41, 41), 7.0]]; var w := Hall.new(); w.fac = s.fac; w.terrain = s.terrain; var p := w.player; p.w = w; var no := "Nothing may stand by the tree"
	p.build = "belt1"; p.path = []; for x in range(14, 28): p.path.append([Vector2i(x, 20), 0])
	ok(s.fac.can_place("belt1", Vector2i(14, 20)) == "" and p._blocked() == no, "a stream drawn past the tree: \"%s\"" % p._blocked()); p.path = p.path.slice(0, 3); ok(p._blocked() == "", "beside it: \"%s\"" % p._blocked())
	s.fac.add("belt1", Vector2i(15, 20), 0); ok(p._blocked() == "", "over a stream that runs the same way"); s.fac.add("crate", Vector2i(16, 20), 0); ok(p._blocked() == "Something is in the way", "not through a chest"); s.fac.remove(s.fac.at(Vector2i(16, 20)))
	p.build = "floor"; p.path = []; for y in 2: for x in range(10, 19): p.path.append([Vector2i(x, 14 + y * 4), 0])
	ok(s.fac.can_place("floor", Vector2i(10, 14)) == "" and p._unfit() == no, "a floor into its square: \"%s\"" % p._unfit()); p.path = p.path.filter(func(q): return q[0].x < 17); ok(p._unfit() == "", "and outside: \"%s\"" % p._unfit())
	for y in range(8, 11): for x in range(8, 11): s.fac.add("floor", Vector2i(x, y), 0)
	s.fac.add("panel", Vector2i(8, 8), 0); p.build = "roof"; p.path = []; for y in range(8, 11): for x in range(8, 11): p.path.append([Vector2i(x, y), 0])
	ok(p._unfit() == "", "a roof rests on what is laid before it: \"%s\"" % p._unfit()); p.path.append([Vector2i(11, 8), 0]); ok(p._unfit() == "Needs a mosaic floor", "not over nothing: \"%s\"" % p._unfit()); p.free()
## The whole world as a client has it: the tree, eating, what is told of it, and fig leaves.
func test_fruit() -> void:
	var was: Array = [Settings.temp, Settings.v.guide]; Settings.temp = true; var s := Sim.new(5); s.join(1, "Ada"); s.join(2, "Ben"); var t: Fruit = s.parts.fruit; var A: Sim.P = s.players[1]; Net.sim = s; var w := World.new(); add_child(w); w.set_process(false); var d0 := s.welcome(1); d0.you = 1; d0.pos = A.pos; w.setup(d0)
	s.emit = func(m, d, to = 0): if to in [0, 1]: w._on(m, d)
	var f := w.feature("fruit"); var p := w.player; var h = w.hud; var tell := func() -> void: w._on("state", s.slow_state())
	var e := func(on: bool) -> void: var k := InputEventKey.new(); k.physical_keycode = KEY_E; k.pressed = on; Input.parse_input_event(k); Input.flush_buffered_events()
	var go := func(sec: float) -> void: for i in roundi(sec * 20.0): p._features(); p._aim(); f.step(0.05)
	ok(f.at == t.at and not f._fruit.visible, "the tree stands where the host has it, without fruit"); ok(w.statics.any(func(q): return q[0] == "knowledge" and q[1].origin.distance_to(w.terrain.at(t.at)) < 0.01), "the rays know of it")
	var tile := Vector2i((t.at / Data.TILE).floor()); ok(w.fac.can_place("belt1", tile + Vector2i(3, 0)) == "Nothing may stand by the tree" and s.fac.can_place("belt1", tile + Vector2i(3, 0)) == "Nothing may stand by the tree", "nor may anything be built there")
	p.pos = w.terrain.at(t.at + Vector2(0.2, 0)); w.garden._boles(p.pos); var out: Vector2 = w.garden.nat.round(p.p2(), 0.35); ok(out.distance_to(t.at) > 0.9, "you are pushed out of the trunk, to %.2f m" % out.distance_to(t.at))
	# aiming
	t.hang = ["discernment", "toil", 1]; tell.call(); var hang: Vector3 = f._fruit.global_position; var under := Vector2(hang.x, hang.z); ok(f._fruit.visible and absf(under.distance_to(t.at) - Fruit.BOUGH.length()) < 0.01 and under.distance_to(s.home()) < t.at.distance_to(s.home()) - 3.0, "it hangs on the bough that points home")
	var stand := func(far: float, off := 0.0) -> void: var d: Vector2 = (under - t.at).normalized(); p.pos = w.terrain.at(under + d * far); A.pos = p.pos; p.cam.look_at_from_position(p.pos + Vector3.UP * 1.6, f._fruit.transform * f.HEART); p.cam.rotate_y(deg_to_rad(off)); p._aim()
	p.control = true; stand.call(6.0); ok(p.target.get("by") != "fruit", "too far"); stand.call(4.0); ok(p.target.get("use") == "bite" and p.target.by == "fruit", "in reach: %s" % p.target); stand.call(2.0, 20.0); ok(p.target.get("by") != "fruit", "not looked at"); stand.call(2.0); h._frame(0.1); f.step(0.05)
	ok(f._plate.visible and f._name.text == "Discernment" and f._say.text == "The market takes %d %% more before prices fall" % roundi(Data.FRUIT.gifts.discernment.gain * 100.0) and not f._ring.visible, "what it would give: \"%s\"" % f._say.text)
	# holding
	Net.sent = 0; e.call(true); p.command("use"); go.call(1.0); ok(f._ring.visible and absf(f._ring.value - 0.667) < 0.05 and Net.sent == 0, "the ring fills: %.2f" % f._ring.value); e.call(false); go.call(0.1); ok(not f._ring.visible and f.hold == 0.0, "let go, and it is empty")
	e.call(true); p.command("use"); go.call(1.0); p.cam.rotate_y(0.6); go.call(0.1); p.cam.rotate_y(-0.6); go.call(1.0); ok(Net.sent == 0 and f._fruit.visible, "who looks away begins again"); e.call(false); go.call(0.1)
	var his := s.slow_state(); his.parts.fruit.only = 2; e.call(true); p.command("use"); go.call(0.5); w._on("state", his); p._aim(); ok(p.target.get("text") == "Only the host may eat" and p.target.use == "", "kept by the host: %s" % p.target); go.call(2.0); ok(Net.sent == 0, "nobody else can"); e.call(false); go.call(0.1)
	# refused, for the host sees it otherwise
	tell.call(); A.dead = 5.0; p._aim(); e.call(true); p.command("use"); go.call(1.6); ok(Net.sent == 1 and not f._fruit.visible, "a bite: asked once, and gone at once"); go.call(1.0); tell.call(); ok(not f._fruit.visible, "the host may not have heard yet"); go.call(1.0); ok(Net.sent == 1, "asked once for good"); tell.call(); ok(f._fruit.visible, "it was not to be: there it hangs"); A.dead = 0.0; e.call(false); go.call(0.1)
	# eaten
	var said := []; var last := [""]; var clock := [0.0]; var hear := func(sec: float) -> void: for i in roundi(sec * 20.0): f.step(0.05); clock[0] += 0.05; if h.banner.visible and h.ban_t.text != last[0]: last[0] = h.ban_t.text; said.append([snappedf(clock[0], 0.1), h.ban_t.text, h.ban_s.text])
	t.hang = ["discernment", "shame", 2]; tell.call(); stand.call(2.0); var old := s.slow_state(); e.call(true); p.command("use"); go.call(1.45); ok(t.eaten.is_empty(), "not yet"); p._features(); p._aim(); var t0 := Time.get_ticks_usec(); f.step(0.05); print("    the bite: %d us" % (Time.get_ticks_usec() - t0)); e.call(false); ok(t.eaten == {discernment = 1} and Net.sent == 2 and not f._fruit.visible, "eaten"); hear.call(9.0)
	ok(said == [[0.1, "Ada did eat.", ""], [3.7, "Discernment", f.words("discernment")], [7.9, "Shame", "Robes turn to fig leaves, for 20 minutes"]], "told one after the other: %s" % [said])
	old.parts.fruit.hang = ["discernment", 2]; w._on("state", old); ok(not f._fruit.visible and f.hang.is_empty(), "a state from before does not hang it up again"); t.curses.shame = 1191.0; tell.call()
	# the curses
	var q: Array = f._marks.shame; f.step(0.05); ok(q[0].visible and absf(f.curses.shame - 1190.9) < 2.0 and q[2].text.begins_with("19:5"), "counted down between two states: %s" % q[2].text); h._show_known(true); ok(h.keep_vitals and h.vit.visible, "and to be seen though no gauge asks for it")
	t.curses.sweat = 1300.0; tell.call(); f.step(0.05); ok(f._marks.sweat[0].get_index() < q[0].get_index() and not f._marks.toil[0].visible, "the longest first"); s.add_part("rest", Rest_.new()); s.mods_changed(); tell.call(); var left: float = f.curses.shame; f.step(1.0); ok(f.curses.shame == left and not w.figs.bare, "a curse that rests stands still and does nothing"); s.parts.erase("rest"); s.mods_changed(); tell.call(); ok(w.figs.bare, "and goes on after that")
	t.curses.clear(); tell.call(); f.step(0.05); h._show_known(true); ok(not q[0].visible and not h.keep_vitals and not w.figs.bare, "lifted"); Net.sim = null; w.free(); Settings.temp = was[0]
class Rest_ extends Part:
	func mod(key: String) -> float: return 0.0 if key == "wane" else 1.0
## In fig leaves and back into what everybody wore, also who came or changed meanwhile.
func test_leaves() -> void:
	var g := Figures.new(); add_child(g); var a := g.nat.spawn(0, 1.0); var b := g.nat.spawn(0, 1.0); var c := g.nat.spawn(0, 1.0); var look := Look.any(4); look[Look.ROBE] = 2; look[Look.CLOAK] = 1; var other := Look.any(9); other[Look.ROBE] = 3
	g.wear(a, look, 1); while not g.dressed(): OS.delay_msec(5); g._arrive()
	var had: PackedInt32Array = g._on[a].parts.duplicate(); var slots := Look.PARTS.keys(); var R := slots.find(Look.ROBE); var K := slots.find(Look.CLOAK); ok(had[R] > 0 and had[K] > 0, "a robe and a cloak"); g.dress(true); var now: PackedInt32Array = g._on[a].parts; var fig: int = g._made.robe_leaves
	ok(now[R] == fig and now[K] == 0 and range(now.size()).all(func(i): return i in [R, K] or now[i] == had[i]), "leaves instead, all else stays: %s, %s" % [had, now]); g.wear(b, other, 2); g.wear(a, other, 1); while not g.dressed(): OS.delay_msec(5); g._arrive()
	ok(g._on[a].parts[R] == fig and g._on[b].parts[R] == fig, "who comes or changes is clothed the same"); g.dress(false); g.wear(c, other, 3); while not g.dressed(): OS.delay_msec(5); g._arrive()
	ok(g._on[a].parts == g._on[c].parts and g._on[b].parts == g._on[c].parts and g._on[c].parts[R] not in [0, fig], "then everybody has what they chose"); ok(Look.PARTS[Look.ROBE].size() == 6 and Look.PARTS[Look.CLOAK].size() == 2 and not Look.PARTS[Look.ROBE].has(Figures.LEAVES), "nobody can choose them"); g.free()
## Hold over a colour, let go, and the robe takes it. Anything that comes between ends it and nothing happens.
class Page_:
	func on_build(_t: String) -> void: pass
func test_dye() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var had = Settings.profile.look; var s := Sim.new(5); Net.sim = s; var a := s.join(1, "A"); s.join(2, "B"); var told := []; s.emit = func(m, d, _to = 0): if m == "look": told.append(d[1])
	var w := World.new(); w.terrain = s.terrain; w.fac = s.fac; w.hud = Page_.new(); w.ents.w = w; w.player.w = w; add_child(w.player); add_child(w.fx); var p := w.player; w.my_id = 1
	var at := s.terrain.at(Vector2(4, 60)); p.pos = at; var cam := p.cam; w.ents.people = {1: {fig = -1, pos = at, at = at}, 2: {fig = -1, pos = Vector3(0, 900, 0)}}
	var f: Feature = load(World.FEATURES.dye).new(); f.id = "dye"; f.w = w; w.features.dye = f; add_child(f); Settings.profile.look = Look.to_text(Look.saint(1)); var plain := World.mine(); ok(not f.eye.sees() and f.eye.render_target_update_mode == SubViewport.UPDATE_DISABLED, "no picture without a screen")
	for q: Vector2i in [Vector2i(960, 540), Vector2i(1600, 900), Vector2i(2561, 1439)]: f.eye.fit(q); ok(f.eye._pic.size == Vector2(q) and f.eye._pic.position == -Vector2((q - Vector2i(9, 9)) / 2), "one to one in a window of %s" % q)
	var look := func(to: Vector3) -> void: cam.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.6).looking_at(to)
	var key := func(down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = KEY_U; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	var frames := func(n: int) -> void: for i in n: p._features(); f.step(0.05)
	var hold := func(n := 5) -> void: key.call(true); p.command("dye"); frames.call(n)
	var go := func() -> void: key.call(false); frames.call(1)
	# what is there gives its colour
	var spot := Factory.tile(at + Vector3(0, 0, -14)); var b := s.fac.add("windtrap", spot, 0); b.data.xf = Transform3D(Basis.IDENTITY, s.terrain.at(b.center())); var top: Vector3 = b.data.xf.origin + Vector3.UP; look.call(top); hold.call(); var c: Color = f.colour
	ok(f.held and f.known and c != f.GROUND and c != f.SKY, "held over a lily: %s" % c.to_html(false)); ok(World.mine() == plain and told.is_empty(), "nothing yet"); go.call(); ok(World.mine() == Look.dyed(plain, c) and Look.robe_of(World.mine()) == c and not f.held, "let go: the robe has it"); ok(told == [World.mine()] and a.guise == World.mine(), "and the host knows")
	look.call(at + Vector3(0, 40, -20)); hold.call(); go.call(); ok(Look.robe_of(World.mine()) == f.SKY, "the sky"); look.call(at + Vector3(20, 0, 20)); hold.call(); go.call(); ok(Look.robe_of(World.mine()) == f.GROUND, "the ground")
	# a friend gives exactly their robe, unless something stands before them
	var theirs := Look.dyed(Look.saint(3), Color("b06a90")); w.looks[2] = theirs; var by := at + Vector3(5, 0, -5); by.y = s.terrain.height(by.x, by.z); w.ents.people[2].at = by; look.call(by + Vector3.UP * 1.2); hold.call(); ok(f.colour == Look.robe_of(theirs), "a friend's robe"); go.call(); ok(Look.robe_of(World.mine()) == Look.robe_of(theirs), "exactly")
	var o := cam.global_position; var aim := func(x: float, y: float) -> int: look.call(by + Vector3(x, y, x)); return f.person(cam.global_position, -cam.global_basis.z)
	ok(aim.call(0.0, 1.2) == 2 and aim.call(0.2, 1.2) == 2 and aim.call(0.6, 1.2) == 0 and aim.call(0.0, 2.6) == 0, "within 0.45 m of them"); w.ents.people[2].at = b.data.xf.origin + Vector3(0, 0, -4); look.call(w.ents.people[2].at + Vector3.UP); ok(f.person(o, -cam.global_basis.z) == 0, "not through a building"); w.ents.people[2].at = at + Vector3(0, 0, 45); ok(f.person(at + Vector3.UP, Vector3.BACK) == 0, "nor 45 m away"); w.ents.people[2].at = Vector3(0, 900, 0)
	# slips and interruptions
	look.call(top); var before := World.mine(); hold.call(2); ok(f.known, "a colour is there"); go.call(); ok(World.mine() == before, "0.1 s is a slip")
	for q in [["a window opens", func(): p.control = false, func(): p.control = true], ["you are lifted", func(): p.on = -2, func(): p.on = 0], ["you are swallowed", func(): p.on = 9; p.seat = Sim.BELLY, func(): p.on = 0; p.seat = 0], ["you fall", func(): p.dead = true, func(): p.dead = false], ["another program comes to the front", func(): f.notification(NOTIFICATION_APPLICATION_FOCUS_OUT), Callable()]]:
		hold.call(); ok(f.known, "held"); q[1].call(); frames.call(1); ok(not f.held, q[0]); if q[2].is_valid(): p._kept.clear(); ok(not f.command("dye"), "the key is free while %s" % q[0]); q[2].call()
		frames.call(3); go.call(); ok(World.mine() == before and not f.held, "nothing happens when %s" % q[0])
	hold.call(); p.dead = true; go.call(); ok(World.mine() == before, "nor when both come in one frame"); p.dead = false
	for q in [["on a seat", func(): p.on = 9], ["at a wheel", func(): p.on = 0; p.vehicle = 9], ["on a serpent", func(): p.vehicle = 0; p.worm = 9]]: Settings.profile.look = Look.to_text(plain); hold.call(); q[1].call(); frames.call(2); go.call(); ok(Look.robe_of(World.mine()) == c, "got %s meanwhile" % q[0]); Settings.profile.look = Look.to_text(plain); hold.call(); go.call(); ok(Look.robe_of(World.mine()) == c, "begun %s" % q[0])
	p.worm = 0; p.removing = true; hold.call(); ok(not p.removing, "what you were about to build is put away"); go.call(); ok(not f.command("else"), "other keys are not its own")
	# answers of the picture come late and may belong to something else by then
	var px := PackedByteArray(); for i in 81: px.append_array([0xf4, 0xa5, 0x92, 255])
	key.call(true); p.command("dye"); var n: int = f._asked + 1; f._seen(px, n - 1); ok(not f.known, "an answer from the time before"); f._seen(px, n + 1); ok(f.colour == Color("f4a592"), "its own"); f._seen(PackedByteArray(), n); ok(f.colour == Color("f4a592"), "an older one overtaken"); f._end(); f._seen(px, n + 9); ok(not f.known, "nobody asks any more"); key.call(false); p._kept.clear()
	# twelve in a moment: the first goes at once, then the last
	w._told -= 500; told.clear(); for i in 12: w.wear(Look.dyed(plain, Color.from_hsv(i / 12.0, 0.3, 0.9)))
	ok(told.size() == 1 and World.mine() == Look.dyed(plain, Color.from_hsv(11 / 12.0, 0.3, 0.9)), "you wear the last, one was told"); w._tell_look(); ok(told.size() == 1, "not before half a second"); w._told -= 500; w._tell_look(); w._told -= 500; w._tell_look(); ok(told.size() == 2 and told[1] == World.mine(), "then the last, once")
	# the same colour on whatever is the robe, the cloak and the wrap, and on nothing else
	var figs := Figures.new(); figs._paint = Image.create_empty(16, 4, false, Image.FORMAT_RGBAH); var d := Color("8fc48a"); var near := func(i: int, x: Color) -> bool: var y := figs._paint.get_pixel(i, 1); x = x.srgb_to_linear(); return absf(y.r - x.r) + absf(y.g - x.g) + absf(y.b - x.b) < 0.003
	for r in Look.ROBES.size(): var l := Look.saint(5); l[Look.ROBE] = r; figs._row(1, l); var bare := range(12).map(func(i): return figs._paint.get_pixel(i, 1)); figs._row(1, Look.dyed(l, d)); var mine := [5 if r == 1 else 6, 8, 9]; ok(mine.all(func(i): return near.call(i, d)) and range(12).all(func(i): return i in mine or i == 5 or figs._paint.get_pixel(i, 1) == bare[i]), "%s, cloak and wrap" % Look.ROBES[r][1]); ok(near.call(5, Look.linen_of(Look.dyed(l, d))) and figs._paint.get_pixel(5, 1) != bare[5], "%s, its linen" % Look.ROBES[r][1])
	# sleeves and body are one linen: what you see of yourself is what the others see
	for r in Look.ROBES:
		var arm := false; var trunk := false
		for part in Mats.model("wear/" + r[0], true, 6):
			for i in part.mesh.get_surface_count():
				var m: ShaderMaterial = part.mesh.surface_get_material(i); if m.get_shader_parameter("dye") != 5: continue
				for v: Vector3 in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: arm = arm or absf(v.x) > 0.22 and v.y > 0.95; trunk = trunk or absf(v.x) < 0.10 and v.y > 0.95
		ok(arm and trunk, "%s: sleeves and body of one linen" % r[1])
	figs.free()
	# the page: a colour for the robe, a ready-made pilgrim and any other end it
	var g := Likeness.new(); add_child(g); var frame := Control.new(); var body := VBoxContainer.new(); g.add_child(frame); frame.add_child(body); var dyed := Look.dyed(Look.saint(1), d); g.look = dyed.duplicate(); g.fill(body, frame, func(): pass); g.go(4)
	var on := func(i: int) -> bool: return body.find_children("*", "", true, false).any(func(q): return q is Likeness.Swatch and q.on and q.color == Color(Look.CLOTHS[g.look[i]]))
	for q in [[Look.CORD, 3], [Look.LINEN, 2], [Look.HAIRC, 1], [Look.TRIM, 0], [Look.ROBE, 4], [Look.CLOAK, 1], [Look.CLOAKC, 7], [Look.BANDC, 7]]: g._choose(q[0], q[1]); ok(Look.robe_of(g.look) == d and g.look[Look.DYE] == 1 and g.look[q[0]] == q[1], "%d leaves the dye" % q[0])
	ok(not on.call(Look.WOOL), "no colour of the row is marked"); g._choose(Look.WOOL, g.look[Look.WOOL]); ok(g.look[Look.DYE] == 0 and World.mine() == g.look and on.call(Look.WOOL), "the colour it had below ends it"); g.undo(); ok(Look.robe_of(g.look) == d, "undone"); g._choose(Look.ROBE, 1); g._choose(Look.WOOL, 4); ok(g.look[Look.DYE] == 1, "linen has no wool"); g._choose(Look.LINEN, 4); ok(g.look[Look.DYE] == 0 and Look.robe_of(g.look) == Color(Look.CLOTHS[4]), "its linen is the robe")
	g.look = dyed.duplicate(); g._become(1); ok(g.look == Look.saint(1), "a ready-made pilgrim is undyed"); g.look = dyed.duplicate(); g._any(); ok(g.look[Look.DYE] == 0, "so is any other"); g.free()
	Net.sim = null; Net.sent = 0; s.emit = func(_m, _d, _p = 0): pass
	Settings.profile.look = had; Settings.temp = was; Settings._save_in = -1.0; for q: Node in [f, p, w.fx]: q.free()
	for q: Node in [w.garden, w.tv, w.sky, w.builds, w.figs, w.ents, w.post, w.ink_quad]: q.free()
	w.free()
