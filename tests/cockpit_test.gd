extends Node
const Door := preload("res://tests/door.gd")
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)

## The seat of every machine: view inside and outside remembered apart, the eye goes with the hull, smoothly and alike at any frame rate, and the hull gets its missing piece back.
class Stand:   # as much of the world and the player as a cockpit asks for
	var ents = self; var st := {techs = {}}; var fx = self; var sky = self; var spice = self; var nat = self; var terrain = self; var view := {}; var _dust := {}
	var vehicle := 0; var overview := false; var dead := false; var puppet := false; var yaw := 0.0; var pitch := -0.1; var trauma := 0.0; var cam := Camera3D.new(); var vspd := 0.0; var vpos := Vector2.ZERO; var vyaw := 0.0; var helm := Vector3.ZERO; var dig := false; var first_person := false
	@warning_ignore("unused_private_class_variable")
	var _fov := 70.0   # cockpit.gd reads and writes these three through a player it does not type
	@warning_ignore("unused_private_class_variable")
	var _in := 0.0
	@warning_ignore("unused_private_class_variable")
	var _eye := Vector3.ZERO
	func sun_dir() -> Vector3: return Vector3(0.0, -0.2, -1.0).normalized()
	func rich_at(_p: Vector2) -> float: return 0.5
	func gift(_what: String) -> float: return 1.0
	func my_stat() -> Array: return [0, 0, 0, 0, 0, 0, 70.0]
	func height(_x: float, _z: float) -> float: return 0.0
func test_cockpit() -> void:
	var conf = Settings; conf.temp = true; var kept := [conf.v.cab, conf.v.eyes, conf.v.shake]; var pl := Player.new(); conf.v.cab = true; conf.v.eyes = true; pl.first_person = true
	pl.vehicle = 7; pl.see(false); ok(not conf.v.cab and conf.v.eyes and pl.first_person and not pl.seeing(), "outside in a vehicle, still own eyes on foot"); pl.vehicle = 0; ok(pl.seeing(), "on foot it is as it was"); pl.see(false); pl.vehicle = 7; pl.see(true); ok(conf.v.cab and not conf.v.eyes and not pl.first_person, "and the other way round"); pl.free()
	var b := Stand.new(); add_child(b.cam); for k in ["soft", "thin", "smoke", "spice"]: b._dust[k] = ShaderMaterial.new()
	var c := Cockpit.new(); c.w = b; c.p = b; add_child(c); conf.v.shake = 1.0; var id := 0
	for k: String in Cockpit.CABS:
		var ends := []; id += 1
		for fps in [20, 60, 60.5]:   # 60.5: frames of uneven length
			var count: Node3D = Mats.node(k); var hull: MeshInstance3D = count.get_node("body"); var e := {id = id, kind = "harvester" if k in ["harvester", "behemoth", "leviathan"] else k, sub = k if Data.GIANTS.has(k) else "", node = count, hp = 0.8, hopper = 300.0, pos = Vector2.ZERO}
			if k == "airlifter": count = Lifter.new(); hull.owner = null; count.body = hull.get_parent(); e.node = count; count.add_child(hull.get_parent()); e.hopper = 0.0; e.dock = 0.0
			add_child(count); b.view = {id: e}; b.vehicle = id; b.yaw = 0.0; b.trauma = 0.0; var t := 0.0; var bad := 0; var last := Vector3.ZERO; var was := Vector3.ZERO; var worst := 0.0; var off := 0.0; 
			var i := 0
			while t < 4.0 - 0.001:
				var dt: float = 1.0 / fps if fps != 60.5 else [0.008, 0.025, 0.016, 0.017][i % 4]; dt = minf(dt, 4.0 - t); t += dt; i += 1; var s := smoothstep(0.3, 1.5, t); b.vspd = 12.0 * s; b.helm = Vector3(sin(t), s, 0.2); b.trauma = maxf(0.0, 0.5 - t) if t < 0.5 else 0.0; b.dig = t > 2.0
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

## As much of a client as being held needs, on the land of a real sim.
class Hall:
	var terrain: Terrain; var fac: Factory; var figs = self; var nat := NativeFigures.new(); var ents := EntView.new(); var player := Player.new(); var garden := {level = -99.0}; var hud = self; var tempo = self; var sky = self; var clock := 0.5; var slow := 1.0; var my_id := 1; var st := {techs = {}}; var looks := {}
	func wear(_fig: int, _look: PackedByteArray, _key: Variant) -> void: pass
	func undress(_fig: int) -> void: pass
	func on_build(_t: String) -> void: pass
	func has_gear(_k: String, _id := 0) -> bool: return false
	func feature(_id: String) -> Feature: return null
	func busy() -> Feature: return null
	func full() -> bool: return false
	func strike(_k: int) -> void: pass
	func gasps() -> void: pass
	func dry(_at: Vector3) -> bool: return false
## The host believes nobody's own word about where they are while something holds them, and the client sits where it is drawn.
func test_held_ride() -> void:
	var s := Sim.new(5); var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var net = Net.get_script().new(); net.sim = s; var at := s.terrain.at(Vector2(70, 70)); for p: Sim.P in [a, b, c]: p.pos = at
	var h := s.spawn("harvester", Vector2(70, 70)); var say := func(to: Vector3, more := []) -> void: net._apply_state(2, [to, 1.5, 0.25, 37, 48, Vector2(500, 500), 9.0, 2.0, true, 7.0, more[0] if more else 0, 1.25] + more)
	say.call(at + Vector3(5, 0, 0)); ok(b.pos == at + Vector3(5, 0, 0), "on foot your own machine says where you are")
	s.hold(b, h.id, 0); var held := b.pos; b.yaw = 0.0; b.pitch = 0.0; b.anim = 0; b.look = 0.0; say.call(at + Vector3(300, 0, 0)); ok(b.pos == held and b.on == h.id, "held, it does not"); ok(b.yaw == 1.5 and b.pitch == 0.25 and b.anim == 37 and b.look == 1.25, "but where you look and what you do")
	say.call(at, [h.id, 7, -1, 0]); ok(b.on == h.id and b.seat == 0 and h.driver == 0 and h.pos == Vector2(70, 70), "nor takes the wheel by saying so"); s.let_go(b); say.call(at, [-1, 7]); ok(b.on == 0 and b.pos == at, "nor holds on by saying so"); net.free()
	# the client
	var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var v := w.ents; var p := w.player; Net.sim = s; s.trust = true; s.emit = func(m, d, to = 0): if m == "held" and to == 1: p.told(d)
	var folk := func() -> void: v.crowd(Wire.unpack_people(Wire.pack_people(s.player_snapshot())))
	var draw := func() -> void:
		@warning_ignore("standalone_ternary")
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

## What the site has not got yet is known whenever the game is killed: the note is never there by halves, not even for a moment.
func test_owed() -> void:
	var o: Node = Online; var had := FileAccess.get_file_as_string(Online.DEBTS) if FileAccess.file_exists(Online.DEBTS) else ""; o._owe("w1", 3); ok(int(o._debts().w1.epoch) == 3, "noted")
	var was := FileAccess.get_file_as_string(Online.DEBTS); var old := FileAccess.open(Online.DEBTS, FileAccess.READ) if OS.get_name() != "Windows" else null
	o._owe("w2", 4); if old: ok(old.get_buffer(old.get_length()).get_string_from_utf8() == was, "the old note stays whole until the new one is"); old.close()
	ok(o._debts().has("w1") and o._debts().has("w2") and not FileAccess.file_exists(Online.DEBTS + ".tmp"), "both, and nothing left beside it"); o._owe("w1", 0); o._owe("w2", 0); ok(not o._debts().has("w1") and not o._debts().has("w2"), "paid")
	if had == "": DirAccess.remove_absolute(Online.DEBTS)

## Worlds that live on the site: codes, tickets, the crossing's packets, addresses. How it all plays together: tests/online.sh.
func test_online_words() -> void:
	@warning_ignore_start("static_called_on_instance")
	for q in ["ABCD-EFGH", "abcd efgh", " abcdefgh ", "abcd - efgh", "https://rmhstudios.com/join/ABCD-EFGH", "https://rmhstudios.com/im/join/ABCD-EFGH", "https://rmhstudios.com/en/im/join/abcd-efgh?from=x", "Come in: https://rmhstudios.com/im/join/ABCD-EFGH!", "the code is ABCD-EFGH, hurry"]: ok(Online.code_in(q) == "ABCD-EFGH", "a code in '%s': %s" % [q, Online.code_in(q)])
	for q in ["", "ABCD-EFG", "ABCDEFGHJ", "ABCI-EFGH", "ABC0-EFGH", "xABCD-EFGH", "ABCD-EFGH-JKLM", "come to my garden", "192.168.1.20", "https://rmhstudios.com/join/ABCD-EFGHJ", "ABCD EFGH and more"]: ok(Online.code_in(q) == "", "no code in '%s': %s" % [q, Online.code_in(q)])
	ok(Online.link("ABCD-EFGH") == Account.site + "/join/ABCD-EFGH" and Online.code_in(Online.link("QRST-2345")) == "QRST-2345", "a link and back")
	var word := "0f1e2d"; var sign_ := func(item: String, k: String) -> String: return item + "." + Account.b64(Crypto.new().hmac_digest(HashingContext.HASH_SHA256, k.to_utf8_buffer(), item.to_utf8_buffer()))
	var made := func(entry: Dictionary, k := word) -> String: return sign_.call(Account.b64(JSON.stringify(entry).to_utf8_buffer()), k)
	var d := {w = "w1", e = 3, u = "u1", i = "00ff00ff00ff00ff", n = "Zoë of Ur", x = 2000}; var t: String = made.call(d); ok(Online.vouch(t, word, "w1", 3, 1000.0) == {u = "u1", n = "Zoë of Ur", i = "00ff00ff00ff00ff"}, "a good ticket: %s" % Online.vouch(t, word, "w1", 3, 1000.0))
	for q in [["another world", t, word, "w2", 3, 1000.0], ["another epoch", t, word, "w1", 4, 1000.0], ["too late", t, word, "w1", 3, 2001.0], ["another key", t, "0f1e2e", "w1", 3, 1000.0], ["no key", made.call(d, ""), "", "w1", 3, 1000.0], ["changed", Account.b64(JSON.stringify(d.merged({u = "u2"}, true)).to_utf8_buffer()) + "." + t.get_slice(".", 1), word, "w1", 3, 1000.0], ["no proof", t.get_slice(".", 0), word, "w1", 3, 1000.0],
		["a short proof", t.left(-4), word, "w1", 3, 1000.0], ["nothing", "", word, "w1", 3, 1000.0], ["long", "a".repeat(5000) + "." + t.get_slice(".", 1), word, "w1", 3, 1000.0], ["no words in it", sign_.call("!!", word), word, "w1", 3, 1000.0], ["no list", sign_.call(Account.b64("[1]".to_utf8_buffer()), word), word, "w1", 3, 1000.0]]: ok(Online.vouch(q[1], q[2], q[3], q[4], q[5]).is_empty(), "no way in with: %s" % q[0])
	for k in [["i", "xyz"], ["i", null], ["u", ""], ["u", 5], ["n", null], ["x", "9999"], ["e", "3"]]: var x := d.duplicate(); x[k[0]] = k[1]; ok(Online.vouch(made.call(x), word, "w1", 3, 1000.0).is_empty(), "nor with %s" % [k])
	@warning_ignore_restore("static_called_on_instance")
	ok(CrossingLine.packet("H", "to.ken") == "RMHXHto.ken".to_ascii_buffer() and CrossingLine.packet("L", "", 24601) == "RMHXL".to_ascii_buffer() + PackedByteArray([0x60, 0x19]), "what we say to the crossing")
	ok(CrossingLine.read(CrossingLine.packet("g", "", 24601)) == {kind = "g", port = 24601} and CrossingLine.read(CrossingLine.packet("l", "", 65535)) == {kind = "l", port = 65535}, "and what it says"); ok(CrossingLine.read("RMHXw".to_ascii_buffer()).kind == "w", "wait")
	for b: PackedByteArray in [PackedByteArray(), "RMHX".to_ascii_buffer(), "abcdefghij".to_ascii_buffer(), "RMHXg\u0001".to_ascii_buffer(), "RMHXg".to_ascii_buffer()]: ok(CrossingLine.read(b).is_empty(), "nothing in %s" % b)
	ok(not CrossingLine.sane(null) and not CrossingLine.sane({host = "h", port = 0, token = "t"}) and CrossingLine.sane({host = "h", port = 24600.0, token = "t"}), "a crossing that is none")
	@warning_ignore("static_called_on_instance")
	ok(Account._address("http://rmhstudios.com").is_empty() and Account._address("ftp://x").is_empty() and Account._address("http://127.0.0.1:27000").port == 27000 and Account._address("https://example.org").tls, "without encryption only on this machine")
	@warning_ignore("static_called_on_instance")
	ok(Account.b64(PackedByteArray([251, 255, 254])) == "-__-" and Account.un64("-__-") == PackedByteArray([251, 255, 254]) and Account.un64("a b").is_empty() and Account.un64("abcde").is_empty(), "letters for bytes")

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
		var had := sim.parts.duplicate(); sim.parts.clear(); _welcome(id, name_, version.get_slice(" ", 1)); sim.parts.merge(had)   # the rules need them with the next second
## Two games in one: what the guest is told, "in" or why not, and "" if nobody answers it. Between real connections, since a call with an argument too many is lost there.
func _knock(host: Node, guest: Node, id: String) -> String:
	var said := [""]; for q in [["HallA", host], ["HallB", guest]]: var hall := Node.new(); hall.name = q[0]; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); q[1].name = "Net"; hall.add_child(q[1])
	host.dedicated = true; host.awake = true; var port: int = Door.open(func(p): return host.host({seed = 5, name = "door"}, true, p), ok); guest.who = id; guest.my_name = "Asher"
	guest.message.connect(func(m, _d): if m == "welcome": said[0] = "in"); guest.failed.connect(func(t): said[0] = t); guest.join("127.0.0.1", port)
	var end := Time.get_ticks_msec() + 5000; while said[0] == "" and Time.get_ticks_msec() < end: await get_tree().process_frame
	if said[0] == "in": var p: Sim.P = host.sim.players.values()[0]; said[0] = "in as %s, %s" % [p.name, "known" if host.sim.folk.has(p.id) and p.id != host.sim.folk_key(id) else "not known"]
	host.stop(); guest.stop(); for q in [host, guest]: q.get_parent().free()
	return said[0]
## Eight are a crew. A game that crashed holds its line to the host for up to 40 s, and whoever plays it still comes back at once. A ninth is told why not.
func _guest(port: int, name_: String, id: String, word := "") -> Array:
	var g: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Guest_%d" % get_child_count(); add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); g.name = "Net"; hall.add_child(g); g.my_name = name_; g.who = id; g.key = word
	var said := [""]; g.message.connect(func(m, _d): if m == "welcome": said[0] = "in"); g.failed.connect(func(t): said[0] = t); g.join("127.0.0.1", port); var end := Time.get_ticks_msec() + 6000; while said[0] == "" and Time.get_ticks_msec() < end: await get_tree().process_frame
	return [g, said[0]]
class Slow_ extends Node:
	var ms := 10
	func _process(_dt: float) -> void: OS.delay_msec(ms)
## A calm line that gets slower is no reason to keep quiet: ENet would throw away nearly every snapshot for seconds, see `Net._be_patient`.
func test_uneven() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var host: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Uneven"; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); host.name = "Net"; hall.add_child(host); host.dedicated = true; host.awake = true; var port: int = Door.open(func(port_no): return host.host({seed = 5, name = "uneven"}, true, port_no), ok)
	var slow := Slow_.new(); add_child(slow)   # every picture takes as long, so the round trip does: from the first word on, by which ENet judges the rest
	var a: Node = (await _guest(port, "Asher", "00000000000000aa"))[0]; var ia: int = a.my_id(); var came := [0]; a.swift.connect(func(id, _b): came[0] += int(id == "test")); var sent := 0; var count := 0; var low := [32, 32]; var heard := 0; var p: Sim.P = host.sim.players[ia]; var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() < t0 + 6000:
		count += 1; slow.ms = 10 if Time.get_ticks_msec() < t0 + 1000 else 45; host._swift.rpc_id(ia, "test", PackedByteArray([1])); sent += 1; a.send_state([Vector3(3, 0, 0), 0.0, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, float(count), 0, 0.0]); await get_tree().process_frame
		heard += int(p.stamp > 0.0); p.stamp = 0.0
		for i in 2: low[i] = mini(low[i], int(([host, a][i].multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer([ia, 1][i]).get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE)))
	for i in 10: await get_tree().process_frame
	ok(low == [32, 32], "neither side slows down: %s of 32" % [low]); ok(came[0] > sent * 0.95, "the guest gets what the host sends: %d of %d" % [came[0], sent]); ok(heard > count * 0.9, "and the host where the guest is: %d of %d" % [heard, count])
	slow.free(); host.stop(); a.stop(); a.get_parent().free(); hall.free(); Settings.temp = was
## A guest whose world is still being built throws every picture of it away, and on a narrow line they would keep the world itself from arriving. What it is told of
## the state of things is all of it once and then only what is new, and still it always holds the whole.
func _alike(l: Dictionary, s: Sim) -> bool:
	var q: Array = l.msgs.filter(func(m): return m[0] == "state"); if q.is_empty(): return false
	var x: Dictionary = q[-1][1].duplicate(true); var y: Dictionary = bytes_to_var(var_to_bytes(s.slow_state())); for k in ["time", "clock", "players", "raid_t", "threat"]: x.erase(k); y.erase(k)
	return Wire.diff(x, y) == [] and Wire.diff(y, x) == []
func test_lean() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var host: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Lean"; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); host.name = "Net"; hall.add_child(host); host.dedicated = true; host.awake = true; var port: int = Door.open(func(p): return host.host({seed = 5, name = "lean"}, true, p), ok)
	@warning_ignore("integer_division")
	var s: Sim = host.sim; s.spawn("harvester", Vector2(50, 60)); for i in 300: s.fac.add("belt1", Vector2i(-60 + i % 100, 40 + i / 100), 0)
	var a: Node = (await _guest(port, "Asher", "00000000000000aa"))[0]; var la := _tap(a)
	var no := func() -> bool: return false
	await _within(1.5, no)
	ok(la.ents + la.people + la.belts + la.swift == 0 and la.msgs.any(func(q): return q[0] == "state"), "no pictures for whoever has no world yet: %d, %d, %d" % [la.ents, la.people, la.belts])
	var clock := [1.0]; var stand := func(g: Node, done: Callable) -> bool: clock[0] += 0.03; g.send_state([Vector3(3, 0, 0), 0.0, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, clock[0], 0, 0.0]); return done.call()
	ok(await _within(3.0, stand.bind(a, func(): return la.ents > 0 and la.people > 0 and la.belts > 0)), "with the first word on where they are it begins")
	s.storage.plate = 7; s.storage.wire = 9; s.gifts.wall = 2; s.credits = 5.0; ok(await _within(3.0, _alike.bind(la, s)), "it has the whole state"); la.msgs[-1][1].get("storage", {}).clear(); for m in la.msgs: if m[0] == "state": m[1].storage.plate = -1   # what a guess does to it
	s.storage.erase("plate"); s.gifts.clear(); s.storage.gear = 3; la.msgs.clear(); ok(await _within(3.0, _alike.bind(la, s)), "also after something has gone, and whatever was done to the one before")
	var b: Node = (await _guest(port, "Bo", "00000000000000bb"))[0]; var lb := _tap(b); ok(await _within(3.0, _alike.bind(lb, s)), "whoever comes later has it too"); s.storage.gear = 4; await _within(0.7, no); ok(_alike(la, s) and _alike(lb, s), "and both go on with it"); ok([la, lb].all(func(l): return l.msgs.any(func(q): return q[0] == "active" and q[1].is_empty())), "that no machine works is said anew to all of them, too"); ok(lb.people == 0, "but only the one is shown anything")
	# machines at work and the rows of players travel by themselves, and everybody puts the whole together again
	var works := func(l: Dictionary) -> Array: var q: Array = l.msgs.filter(func(q_): return q_[0] == "active"); var r := Array(q[-1][1]) if q else []; r.sort(); return r
	var x := [s.fac.add("study", Vector2i(-60, 60), 0), s.fac.add("study", Vector2i(-50, 60), 0)]; for m: Factory.B in x: m.timer = 30.0
	ok(await _within(3.0, func(): return [la, lb].all(func(l): return works.call(l) == [x[0].id, x[1].id])), "both begin: %s" % [works.call(la)]);
	x[0].timer = 0.0; ok(await _within(3.0, func(): return [la, lb].all(func(l): return works.call(l) == [x[1].id])), "one stops: %s" % [works.call(lb)]); x[1].timer = 0.0; ok(await _within(3.0, func(): return works.call(la).is_empty()), "and the other")
	s.players[a.my_id()].hp = 55.0; var rows := func(l: Dictionary) -> Array: return l.msgs.filter(func(q): return q[0] == "state")[-1][1].players.map(func(q): return [q[0], q[1], q[2]])
	ok(await _within(3.0, func(): return [la, lb].all(func(l): return rows.call(l) == s.slow_state().players.map(func(q): return [q[0], q[1], q[2]]))), "who is there, in the same order: %s" % [rows.call(lb)])
	# somebody comes, and before their world is all there things happen in it, and then it is another one
	var c: Node = load("res://scripts/net.gd").new(); var h2 := Node.new(); h2.name = "Third"; add_child(h2); get_tree().set_multiplayer(SceneMultiplayer.new(), h2.get_path()); c.name = "Net"; h2.add_child(c); c.my_name = "Cy"; c.who = "00000000000000cc"; var lc := _tap(c); c.join("127.0.0.1", port); var most := [0]
	ok(await _within(5.0, func(): most[0] = maxi(most[0], c._box.size()); return not c._boxed.is_empty()), "it has begun"); var ic: int = c.my_id(); host._emit("toast", ["first"], ic); host._greet(ic, false); host._emit("toast", ["second"], ic); host._emit("toast", ["third"], ic)
	ok(await _within(5.0, func(): return lc.msgs.any(func(q): return q[0] == "toast" and q[1] == ["third"])), "all of it comes"); var heard: Array = lc.msgs.filter(func(q): return q[0] in ["welcome", "toast"]).map(func(q): return q[1][0] if q[0] == "toast" else "welcome")
	ok(heard.slice(-3) == ["welcome", "second", "third"] and (heard.size() == 3 or heard == ["welcome", "first", "welcome", "second", "third"]), "in the order it was said: %s" % [heard]); ok(lc.msgs.filter(func(q): return q[0] == "welcome")[-1][1].buildings.size() == s.fac.all.size(), "nothing is missing"); ok(host._load.is_empty() and c._boxed.is_empty() and c._after.is_empty(), "and nothing left over")
	host.stop(); ok(host._stands.is_empty() and host._told.is_empty(), "nothing is left of it"); for g in [a, b, c]: g.stop(); g.get_parent().free()
	hall.free(); Settings.temp = was
func test_full() -> void:
	var was: bool = Settings.temp; Settings.temp = true
	for word in ["", "manna"]:
		var host: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Inn"; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); host.name = "Net"; hall.add_child(host); host.dedicated = true; host.awake = true; var port: int = Door.open(func(p): return host.host({seed = 5, name = "inn", lock = word}, true, p), ok)
		var crew := []; for i in Data.MAX_PLAYERS: crew.append(await _guest(port, "P%d" % i, "%016x" % (16 + i), word))
		ok(crew.all(func(g): return g[1] == "in") and host.sim.players.size() == 8, "a full crew: %s" % [crew.map(func(g): return g[1])])
		var lost: Node = crew[3][0]; var line = lost.multiplayer.multiplayer_peer; lost.multiplayer.multiplayer_peer = null; for p: Sim.P in host.sim.players.values(): if p.name == "P3": p.heard = Time.get_ticks_msec() - 3000   # no goodbye: the host still believes in the line
		var back := await _guest(port, "P3", "%016x" % 19, word); ok(back[1] == "in" and host.sim.players.size() == 8 and host.sim.players.values().filter(func(p): return p.name == "P3").size() == 1, "who crashed comes back to a full crew: \"%s\"" % back[1])
		var ninth := await _guest(port, "Late", "%016x" % 99, word); ok(ninth[1] == "This crew is full", "a ninth is told: \"%s\"" % ninth[1]); var twice := await _guest(port, "P5", "%016x" % 21, word); ok(twice[1] == "This crew is full" and host.sim.players.size() == 8, "nor does a second game on one machine get in: \"%s\"" % twice[1])
		host.stop(); for g in crew + [back, ninth, twice]: g[0].stop()   # the host first: here it cannot hear a goodbye while a guest waits for that
		line.close(); for q in crew + [back, ninth, twice]: q[0].get_parent().free()
		hall.free()
	Settings.temp = was
## One garden ends and the next begins on the lines that are open. A guest here is only its Net: nothing answers for it by itself, so it stays deaf until the test lets it say where it is.
func _tap(g: Node) -> Dictionary:
	var l := {msgs = [], ents = 0, people = 0, belts = 0, swift = 0, voice = 0}
	g.message.connect(func(m, d): l.msgs.append([m, d])); g.ents.connect(func(_a, _b, _c, _d): l.ents += 1); g.people.connect(func(_a): l.people += 1); g.belts.connect(func(_a): l.belts += 1); g.swift.connect(func(_a, _b): l.swift += 1); g.voice.connect(func(_a, _b): l.voice += 1); return l
## sec: by the wall and by the clock of the game, whichever takes longer. What fades goes by pictures, 60 to a second, and a busy machine makes fewer.
func _within(sec: float, f: Callable) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000); var left := int(sec * 60)
	while Time.get_ticks_msec() < end or left > 0:
		if f.call(): return true
		left -= 1; await get_tree().process_frame
	return false
## ENet throws away what is not reliable as soon as the round trip gets uneven, and here that is the length of a picture: up to 97 of 100 were gone,
## for as long as the test ran. So these lines never slow down. Otherwise nothing comes, or what must not come seems to be held back.
func _even(g: Node) -> void:
	var m := g.multiplayer.multiplayer_peer as ENetMultiplayerPeer; for id in g.multiplayer.get_peers(): if id == 1 or g.sim: m.get_peer(id).throttle_configure(5000, 32, 0)
func test_pass_on() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var A := "00000000000000aa"; var B := "00000000000000bb"
	var host: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Ark"; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); host.name = "Net"; hall.add_child(host); host.dedicated = true; host.awake = true; var port: int = Door.open(func(port_no): return host.host({seed = 5, name = "ark", lock = "manna"}, true, port_no), ok)
	var a: Node = (await _guest(port, "Asher", A, "manna"))[0]; var b: Node = (await _guest(port, "Asher", B, "manna"))[0]; var la := _tap(a); var lb := _tap(b); var ia: int = a.my_id(); var ib: int = b.my_id(); var old: Sim = host.sim
	var no := func() -> bool: return false
	var at := func(x: float, clock: float) -> Array: return [Vector3(x, 0, 0), 0.0, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, clock, 0, 0.0]
	for g in [host, a, b]: _even(g)
	for g in [a, b]: g.listen(true); g.send("look", [Look.any(g.my_id())])
	var walk := func(x: float, clock: float, done: Callable) -> bool: a.send_state(at.call(x, clock)); return done.call()   # again with every picture, as in the game: one packet may get lost
	ok(await _within(3.0, walk.bind(3.0, 7.0, func(): return host.ears.size() == 2 and old.looks().size() == 2 and old.players[ia].stamp == 7.0 and la.people > 0 and la.ents > 0 and la.msgs.any(func(q): return q[0] == "ears" and q[1].size() == 2))), "both play"); ok(old.players[ib].name == "Asher 2", "one is the second of that name")
	# silence
	old.hush = true; await _within(0.4, no); la.msgs.clear(); la.ents = 0; la.people = 0; la.belts = 0; la.swift = 0; var t0 := old.time; var word: Array = NativeMouth.at(48000.0, 1).feed(_tone(), true, false); var say := func() -> bool:
		if word.is_empty(): word.append_array(NativeMouth.at(48000.0, 1).feed(_tone(), true, false))
		a.talk(word.pop_back())
		return lb.voice > 5 and old.time > t0 + 1.2
	ok(await _within(10.0, say), "time goes on, and people talk: %d, %.1f s" % [lb.voice, old.time - t0])
	ok(la.msgs.is_empty() and la.ents + la.people + la.belts + la.swift == 0, "nothing more by itself: %s" % [la])
	var c: Node = (await _guest(port, "Cyrus", "00000000000000cc", "manna"))[0]; var lc := _tap(c); ok(old.players.size() == 3, "somebody joins in the last moment"); la.msgs.clear(); lb.msgs.clear()
	# over
	old.players[a.my_id()].heard = Time.get_ticks_msec(); old.players[c.my_id()].heard = Time.get_ticks_msec() - 5000   # that game has crashed, and the line does not know it yet
	b.hold = true; host._emit("toast", ["of the old world"], ib); ok(await _within(5.0, func(): return not b._late.is_empty()), "somebody's world is still being made")   # what they are told until then waits
	var next := Sim.new(6, 0, 2); next.salt = old.salt; next.folk = old.folk.duplicate(true); next.kin = old.kin.duplicate(); var ida: String = old.players[ia].id; var idb: String = old.players[ib].id; old.heir = next; var party: String = host.party.id
	ok(await _within(5.0, func(): return [la, lb, lc].all(func(l): return l.msgs.any(func(q): return q[0] == "welcome"))), "everybody is welcomed again"); var w: Dictionary = la.msgs.filter(func(q): return q[0] == "welcome")[0][1]
	ok(old.dedicated and next.dedicated, "both know that nobody plays on this machine"); ok(host.sim == next and next.save_name == "ark" and next.trust and next.archive.is_valid() and old.parts.is_empty(), "the host has let go of the old one"); ok(w.over and w.seed == 6 and w.planet == 2 and w.you == ia and w.looks.size() == 2 and w.looks[ib] == Look.any(ib), "with everything one has to know: %s" % [w.looks.keys()]); ok(la.msgs.filter(func(q): return q[0] == "toast").is_empty(), "nobody has joined")
	ok(next.players.values().map(func(pilgrim): return pilgrim.name) == ["Asher", "Asher 2", "Cyrus"] and next.players[ia].id == ida and next.folk.has(ida), "who they were, in the order they came"); ok(host._deaf.size() == 3 and host.ears.size() == 2 and host.lock == "manna" and host.party.id == party and a.party.id == party and host.online, "the lines and all about them stay")
	b.hold = false; ok(not lb.msgs.any(func(q): return q[0] == "toast" and q[1] == ["of the old world"]), "what waited about the old world is not told in the new one")
	# deaf: what they still say is about the old one
	var p: Sim.P = next.players[ia]; var from := p.pos; await _within(0.3, no); la.ents = 0; la.people = 0; a.send("look", [Look.any(99)]); a.send("here", [5, 8.0]); await _within(0.7, walk.bind(20.0, 8.0, no))
	ok(p.guise == Look.any(ia) and p.pos == from and host._deaf.has(ia), "not heard"); ok(p.seq == a.sent, "but counted: %d of %d" % [p.seq, a.sent]); ok(la.ents + la.people + la.belts == 0, "and they get no pictures of a world they do not know of")
	a.send("here", [6, 9.0]); ok(await _within(3.0, func(): return not host._deaf.has(ia)), "here they are"); await _within(0.4, no); ok(la.ents + la.people + la.belts + la.swift == 0, "but their world is still being built, so no pictures yet: %s" % [[la.ents, la.people, la.belts, la.swift]]); await _within(0.2, walk.bind(21.0, 8.9, no)); await _within(0.2, walk.bind(21.0, 9.0, no)); ok(p.pos == from, "a step they made in the old world comes late"); ok(await _within(2.0, walk.bind(22.0, 9.1, func(): return p.pos.x == 22.0)), "and this is one in the new"); a.send("look", [Look.any(99)]); ok(await _within(3.0, func(): return p.guise == Look.any(99) and la.ents > 0 and la.people > 0), "all is as ever")
	ok(await _within(3.0, func(): return la.msgs.any(func(q): return q[0] == "me" and q[1][5] == a.sent)) and p.seq == a.sent, "no request was lost or done twice"); ok(await _within(3.0, func(): return la.msgs.any(func(q): return q[0] == "ears") and la.msgs.any(func(q): return q[0] == "stuck")), "who listens and what stands still is told anew")
	# one goes in the middle of it and comes back, one comes for the first time
	b.stop(); ok(await _within(5.0, func(): return not next.players.has(ib)) and not host._deaf.has(ib) and not host.ears.has(ib), "somebody leaves who was still deaf"); var b2: Array = await _guest(port, "Asher", B, "manna"); ok(b2[1] == "in" and not host._deaf.has(b2[0].my_id()) and next.players[b2[0].my_id()].name == "Asher 2" and next.players[b2[0].my_id()].id == idb and idb != "", "and is known when they come back")
	var c2: Array = await _guest(port, "Cyrus", "00000000000000cc", "manna"); ok(next.players.values().filter(func(q): return q.name.begins_with("Cyrus")).map(func(q): return [q.peer, q.name]) == [[c2[0].my_id(), "Cyrus"]], "whose game had crashed before it is no stranger either")
	await _within(0.2, walk.bind(22.0, 9.2, no)); var a2: Array = await _guest(port, "Asher", A, "manna"); ok(next.players[a2[0].my_id()].name != "Asher" and next.players.has(ia), "and whoever is still here is not put out by a second game of theirs")
	var d: Array = await _guest(port, "Dan", "00000000000000dd", "bread"); ok(d[1] == "Wrong password", "the password is still the same")
	host.stop(); ok(host._deaf.is_empty() and host._since.is_empty(), "nothing is left of it"); for g in [a, b, b2[0], c, c2[0], a2[0], d[0]]: g.stop(); g.get_parent().free()
	hall.free(); Settings.temp = was
func _tone() -> PackedVector2Array:
	var x := PackedVector2Array(); x.resize(48000); for i in x.size(): var s := 0.3 * sin(i * 0.02) + 0.2 * sin(i * 0.05); x[i] = Vector2(s, s)
	return x
class Read_ extends Ahead:
	func _ready() -> void: pass
	func _process(_dt: float) -> void: pass
	func done() -> bool: return true
class Pipe_:
	var said := []
	func take() -> Array: return []
	func ready() -> bool: return true
	func send(t: String) -> void: said.append(t)
## The same as whoever plays sees it: the old world is gone at once, one light lies over everything, and nothing of the old one is left in what outlives a world.
func test_over() -> void:
	var m := Main_.new(); add_child(m); Net.message.connect(m._on); Net.host({seed = 5, crew = 0, name = "over"}, false); var w: World = m.world; var here := func() -> int: return m.get_children().filter(func(q): return q is World).size()
	var had: int = Settings.profile.planets; w.player.clock = 12.0; Voice.muted = {7: true}; w.guess._spent.append([1, {plate = 5}, 0.0]); w.hud.open("map"); w.stuck = {3: "flood"}; w.player.on = 0; var sim := Net.sim; Stage.shrines(sim, 3); sim.parts.land.fix(1.0); var folk: Multitude = sim.parts.multitude; folk.love = {You = 70.0}; folk._gather(); w._on("multi", [30, folk.shrines, 1, PackedInt32Array([0]), 1.0, 50.0, true, PackedInt32Array([5]), 7.0, true]); w.feature("multitude").step(0.1); ok(w.feature("multitude").crowd.count() == 30, "pilgrims"); sim.hush = true; ok(await _within(2.0, func(): return Net._still), "silence"); w.features.flood.state({phase = Flood.LAND}); ok(not w.hud.visible and Net.quiet == -1.0, "nothing on the screen, and no worry about the host")
	var dis := Discord.new(); dis.main = m; dis.pipe = Pipe_.new(); dis._process(5.0); var began := dis._began; var was: int = dis.pipe.said.size(); ok(was == 1 and not dis.pipe.said[0].contains("title screen"), "Discord knows what you do")
	sim.heir = Sim.new(6, 0, 2); var gap := [0]; var stands := func() -> bool:
		if m.world == null: gap[0] += 1; dis._process(5.0)
		return m.world != null and not is_same(m.world, w) and not Net.hold
	ok(await _within(20.0, stands), "the next one stands"); ok(gap[0] > 0 and dis.pipe.said.size() == was, "and says nothing new on the way: %s" % [dis.pipe.said.slice(was)]); dis._process(5.0); ok(dis._began == began and not dis.pipe.said.back().contains("title screen"), "the time you play goes on"); dis.free(); var x: World = m.world; ok(not is_instance_valid(w) and here.call() == 1, "and the old one is gone")
	ok(x.planet == 2 and x.terrain.seed == 6 and x.player.clock >= 12.0 and x.hud.visible and x.hud.win == null and x.guess._spent.is_empty() and x.stuck.is_empty(), "nothing came along but the clock: %.1f" % x.player.clock); ok(Voice.w == x and Voice.muted.has(7) and not Voice.over, "whom I do not want to hear"); ok(Settings.profile.planets == had + 1 and Settings.achievements.has("ng_plus"), "a second garden")
	var many := x.feature("multitude"); ok(many.crowd.count() + many.crowd.leaving() == 0 and many.shrines.is_empty() and many.lead == 0 and not many.alarm and not many._dark and many._behind == 0.0 and many._ate.is_empty() and many._solid.is_empty() and many._now < 30.0 and x.fac.water == -INF, "and none of the pilgrims, nor their time: %.1f" % many._now); ok(Net.sim.parts.multitude.love.is_empty(), "nor what they thought of anybody")
	ok(is_instance_valid(Crossing.now) and Crossing.now.leaving and not is_instance_valid(Loading.now), "behind the light, and no loading picture"); ok(await _within(4.0, func(): return not is_instance_valid(Crossing.now)), "which fades"); ok(Net.sent == Net.sim.players[1].seq, "every request is counted")
	# somebody whose machine is so slow that yet another one begins before this one stands
	var d: Dictionary = Net.sim.welcome(1); d.merge({you = 1, pos = x.player.pos, over = true}); m._on("welcome", d.merged({planet = 3}, true)); await get_tree().process_frame; await get_tree().process_frame; ok(m.next != null and Net.hold and here.call() == 1, "on the way"); m._on("welcome", d.merged({planet = 4}, true)); ok(await _within(20.0, func(): return m.world != null), "stands"); ok(m.world.planet == 4 and here.call() == 1 and m.next == null and not Net.hold, "the last one counts")
	m.world.free(); m.world = null; if is_instance_valid(Crossing.now): Crossing.now.free()
	# from the menu, in the last seconds of a garden: the loading picture stays until the new one stands
	m.menu = Menu_.new(); m.add_child(m.menu); m.ahead = Read_.new(); m.add_child(m.ahead); d.over = false; m._on("welcome", d); await get_tree().process_frame; await get_tree().process_frame; m._on("welcome", d.merged({over = true, planet = 5}, true)); ok(await _within(20.0, func(): return m.world != null and not Net.hold), "stands"); ok(m.world.planet == 5 and here.call() == 1 and is_instance_valid(Loading.now) and not is_instance_valid(Crossing.now), "one world, one cover")
	# the host is gone while it is made
	m.world.free(); m.world = null; Voice.over = true; Crossing.open(get_tree()); m.menu = Menu_.new(); m.add_child(m.menu); m._failed("The host closed the session"); ok(Crossing.now.leaving and not Voice.over and Voice.ears.is_empty(), "nothing lies over the menu"); Crossing.now.free(); if is_instance_valid(Loading.now): Loading.now.free()
	Net.message.disconnect(m._on); Voice.muted = {}; m.free()
## Somebody else has the port: the next one will do, and a guest comes in all the same. What is no matter of ports fails the test, once.
func test_port_taken() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var New: GDScript = load("res://scripts/net.gd"); var other := PacketPeerUDP.new(); var said := []; var no := func(c: bool, what: String) -> void: said.append([c, what])
	seed(7); var port := Door.open(func(p): return other.bind(p), ok); seed(7); var got: String = await _knock(New.new(), New.new(), "00000000000000aa"); ok(Door.tried > 1 and got == "in as Asher, known", "port %d is taken, %d tried: \"%s\"" % [port, Door.tried, got])
	randomize(); other.close(); ok(Door.open(func(_p): return "No room", no) == 0 and Door.tried == 1 and said == [[false, "a port opens: No room"]], "no port helps there: %s" % [said])
	said.clear(); ok(Door.open(func(_p): return ERR_CANT_CREATE, no) == 0 and said.size() == 1 and not said[0][0], "nor when all are in use: %s" % [said]); Settings.temp = was
## Old and new hosts and guests, all with the same number: whoever does not fit is told so, and nobody waits for ever.
func test_calls() -> void:
	var l: Array = (load("res://scripts/net.gd") as GDScript).get_rpc_config().keys().map(func(k): return str(k)); l.sort(); var old := "_answer _belts _folk _hello _listen _msg _req _snap _state _swift _talk _voice".split(" ")
	ok(l.slice(0, old.size()) == Array(old), "a call added since sorts before one that other versions know, so they cannot even tell each other why not. Give it a name behind _voice: %s" % [l])
## Every host hears another word from us, so none can take our place with another. A world that has moved knows us all the same, and one that only says it is that world does not.
func test_who() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var had: Array = Settings.profile.met; Settings.profile.met = []; var A := "00000000000000aa"; var words := []; var halls := []
	var open := func(name_: String, s: Sim) -> Array:
		var h: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "W%d" % get_child_count(); add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); h.name = "Net"; hall.add_child(h); h.dedicated = true; h.awake = true; halls.append(h)
		var o := {seed = 5, name = name_}; if s: o.state = bytes_to_var(var_to_bytes(s.to_save()))
		return [h, Door.open(func(p): return h.host(o, true, p), ok)]
	var go := func(h: Array) -> Sim.P:
		var g: Array = await _guest(h[1], "Asher", A); ok(g[1] == "in", "in: " + g[1]); var p: Sim.P = h[0].sim.players.values()[-1]; words.append(g[0].word(A, h[0].sim.mark(), Settings.profile.met[0][1])); g[0].stop(); g[0].get_parent().free(); await _within(2.0, func(): return h[0].sim.players.is_empty()); return p
	var one: Array = open.call("one", null); var two: Array = open.call("two", null); var p1: Sim.P = await go.call(one); var p2: Sim.P = await go.call(two)
	ok(words[0] != words[1] and words[0] != A and p1.id != "" and p2.id != "", "another word for each"); ok(one[0].sim.folk_key(words[1]) != p1.id and one[0].sim.folk_key(A) != p1.id, "and with that of the other nobody takes the place here")
	ok((await go.call(one)).id == p1.id and words[2] == words[0] and one[0].sim.folk.size() == 1, "known when they come back")
	var moved: Array = open.call("one", one[0].sim); var p3: Sim.P = await go.call(moved); ok(p3.id == p1.id and words[3] == words[0], "the world has moved, and knows them"); ok(Settings.profile.met.size() == 2, "kept once for each: %s" % [Settings.profile.met])
	var thief: Array = open.call("thief", null); thief[0].sim.salt = "feed"; var mark: String = one[0].sim.mark(); var false_ := Claims_.new(5); false_.shown = mark; false_.trust = true; thief[0].sim.forget(); false_.emit = thief[0]._emit; false_.archive = thief[0]._archive; false_.desk = thief[0]._desk; thief[0].sim = false_
	await go.call(thief); ok(words[4] != words[0], "one that only shows its mark hears another word"); ok((await go.call(one)).id == p1.id, "and the true one the old one")
	for h in halls: h.stop(); h.get_parent().free()
	Settings.profile.met = had; Settings.temp = was
class Claims_ extends Sim:
	var shown := ""
	func mark() -> String: return shown
func test_hello() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var New: GDScript = load("res://scripts/net.gd"); var A := "00000000000000aa"; var V := Data.VERSION; var B: String = New.build(); var other: String = New.OTHER; ok(other.contains(V) and not other.contains("mismatch"), "in plain words: %s" % other); ok(B.length() == 8 and B == New.build() and not B.contains(" "), "a short word for this build: %s" % B); var abc := PackedStringArray(Sim.PARTS.keys()); abc.sort(); ok(B == ("%d %s" % [New.WIRE, " ".join(abc)]).md5_text().left(8), "and the same on every machine, whatever lies where in its memory")
	for q in [["new to new", New.new(), New.new(), A, "in as Asher, known"], ["without an id", New.new(), New.new(), "", "in as Asher, not known"], ["old to old", OldNet.new(), OldNet.new(), A, "in as Asher, not known"],
		["old to new", New.new(), OldNet.new(), A, "The host runs a newer build of %s" % V], ["new to old", OldNet.new(), New.new(), A, "The host runs an older build of %s" % V],
		["ids to new", New.new(), IdNet.new(), A, other], ["new to ids", IdNet.new(), New.new(), A, other]]:
		var got: String = await _knock(q[1], q[2], q[3]); ok(got == q[4], "%s: \"%s\"" % [q[0], got])
	for q in [[V + " " + A + " " + B, ""], [V + " - " + B, ""], [V + " - " + B + " and more tomorrow", ""], [V + " " + A, other], [V + " -", other], [V + " - 00000000", other], [V + " - ", other], ["0.1 " + A + " " + B, "Version mismatch: host runs %s" % V], [V, "The host runs a newer build of %s" % V], ["0.1 " + A, "Version mismatch: host runs %s" % V], ["0.1", "Version mismatch: host runs %s" % V], ["", "Version mismatch: host runs %s" % V], [" " + V, "Version mismatch: host runs %s" % V]]: ok(New.misfit(q[0]) == q[1], "\"%s\": %s" % [q[0], New.misfit(q[0])])
	Settings.temp = was
## Until somebody's own word is there, nobody plays pranks on them: their world takes seconds to load, and they may have opted out. True for whoever hosts, joins or comes back.
func test_word() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var id := "%016x" % 77
	for alone in [true, false]:
		var host: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Inn"; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); host.name = "Net"; hall.add_child(host); host.dedicated = alone; host.awake = true; var port: int = Door.open(func(port_no): return host.host({seed = 5, name = "inn"}, true, port_no), ok)
		var s: Sim = host.sim; var c: Sim.P = s.players.get(1); var host_name := "a server" if alone else "a host who plays"
		if c == null: c = s.join(9, "Cain")
		else: ok(not c.fair, "the host before their world stands"); host.send("fair", [true])
		ok(c.fair, "%s: one who takes part" % host_name); var g: Array = await _guest(port, "Abel", id); var of := func() -> Sim.P: return s.players.values().filter(func(q): return q != c)[0]
		var p: Sim.P = of.call(); var lift := func(q: Sim.P) -> bool: c.pos = q.pos; s.time += 20.0; return s.parts.carry.lift(c, q)
		ok(g[1] == "in" and not p.fair and not lift.call(p) and p.on == 0, "%s: nobody lifts them while they load" % host_name); ok(s.slow_state().players.filter(func(q): return q[0] == p.peer)[0][10] == false, "and nobody is offered to")
		for word in [false, true]:
			g[0].send("fair", [word]); var end := Time.get_ticks_msec() + 3000; while (not p.seq or p.fair != word) and Time.get_ticks_msec() < end: await get_tree().process_frame
			await get_tree().create_timer(0.1).timeout; ok(p.fair == word and lift.call(p) == word, "%s: their word is %s" % [host_name, word]); s.let_go(p)
		p.heard = Time.get_ticks_msec() - 3000; var back := await _guest(port, "Abel", id); p = of.call(); ok(s.players.size() == 2 and back[1] == "in" and p.name == "Abel" and not p.fair and not lift.call(p), "%s: nor when they come back" % host_name)
		host.stop(); for q in [g, back]: q[0].stop()
		for q in [g, back]: q[0].get_parent().free()
		hall.free()
	Settings.temp = was
## A game of the day of rest takes you from wherever you are, and puts you back to the metre, whatever you were in the middle of.
func test_put_back() -> void:
	var s := Sim.new(5); s.trust = true; s.days = 6; s.clock = 0.4; var a := s.join(1, "A"); s.join(2, "B"); var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var p := w.player; Net.sim = s; s.parts.sabbath.begin()
	s.emit = func(m, d, to = 0):
		if to == 1 and m == "held": p.told(d)
		elif to == 1 and m == "ride": p.ridden(d)
		elif to == 1 and m == "drive": p.driven(d)
	for id in ["race", "derby", "hide"]:
		var at := s.terrain.at(Vector2(70, 70)); a.pos = at; p.pos = at; p.bound = true; p.manner = Figures.TUMBLE; p.tumbling = true; p._asked = 99; p._steered = 99; s.request(1, "game_call", [id]); s.request(2, "game_join", []); for i in 31: s.tick()
		var g: Games = s.parts.games; ok(g.phase == "set" and p.worm == a.worm and p.vehicle == a.vehicle and p.worm + p.vehicle == g.who[1].ent and not p.bound, "%s: on what is lent" % id); if id == "hide": ok(p.pos == a.pos and p.pos != at and not p.tumbling and p.manner == 0, "on your own feet, elsewhere")
		p.pos = Vector3(300, 50, 300); s.request(2, "game_leave", []); ok(g.phase == "" and p.worm == 0 and p.vehicle == 0 and p.pos == at and p.vel == Vector3.ZERO, "%s: back where you stood: %s" % [id, p.pos])
	Net.sim = null; s.emit = func(_m, _d, _p = 0): pass
## Climbing on and off shows at once, and whatever the host makes of it, both sides agree in the end.
func test_seats() -> void:
	var s := Sim.new(5); s.add_part("bench", Bench_.new()); var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var at := s.terrain.at(Vector2(70, 70)); for q: Sim.P in [a, b, c]: q.pos = at
	var h := s.spawn("harvester", Vector2(75, 70)); h.maxhp = 600.0; h.hp = 600.0; var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var v := w.ents; var p := w.player; Net.sim = s; Net.sent = 0; s.trust = true; p.control = true
	var post := []; s.emit = func(m, d, to = 0): if to == 1 and m == "held": post.append(d)
	var mail := func() -> void: while post: p.told(post.pop_front())
	var same := func() -> bool: return p.on == a.on and p.seat == a.seat
	var n3 := Node3D.new(); n3.position = s.terrain.at(h.pos); v.view[h.id] = {id = h.id, kind = "harvester", sub = "", pos = h.pos, yaw = 0.0, x = 0.0, node = n3, driver = 0, track = NativeTrack.new()}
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
		@warning_ignore("standalone_ternary")
		for i in 3: v._carried(0.016, false); p._held(0.016) if p.on else null; v.own(0.016); w.nat.update(0.016, p.pos, 200.0, [], 8)
	b.stamp = 1.0; c.stamp = 1.0; b.pos = at; folk.call(); draw.call(); s.request(2, "enter", [h.id]); ok(b.vehicle == h.id, "they drive"); folk.call(); draw.call(); ok(p.pos.y > at.y - 2.0, "drawn above ground before you hear of it: %.1f" % p.pos.y); mail.call(); ok(p.on == 0 and p.pos.distance_to(at) < 3.0, "then you stand"); s.request(2, "exit", [])
	# you carry and get in: it shows before the host knows
	s.hold(c, -1, 0); p.pos = at; p.yaw = 0.0; folk.call(); draw.call(); ok(v.people[3].at.y > at.y + 1.0, "on your shoulder"); p.enter(h.id, h.pos, h.yaw); draw.call(); ok(v.people[3].on == 0, "you let go"); folk.call(); draw.call(); var q: Vector3 = v.people[3].at; ok(v.people[3].on == 0 and q.distance_to(at) < 3.0 and absf(q.y - s.terrain.height(q.x, q.z)) < 0.6, "beside where you stood, though the host still says otherwise: %s" % (q - at))
	s.request(1, "enter", [h.id]); ok(c.on == 0, "now it knows"); folk.call(); draw.call(); ok(v.people[3].at.distance_to(q) < 1.5, "and nobody jumps")
	# at the wheel, on a serpent or fallen you climb nowhere: else you would have got off here while the host keeps you there
	var asks := Net.sent; p.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.vehicle == h.id and p.on == 0 and a.vehicle == h.id and Net.sent == asks, "not from the wheel"); p.enter(0, p.vpos, p.vyaw); s.request(1, "exit", [])
	p.worm = 77; p.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.worm == 77 and p.on == 0 and Net.sent == asks, "nor from a serpent"); p.worm = 0; p.dead = true; p.climb("sit", [h.id, 1], h.id, 1, p.pos); ok(p.on == 0 and Net.sent == asks, "nor when fallen"); p.dead = false
	# a rider or somebody on a seat is drawn where they are, so they can carry
	var e := s.spawn("worm", Vector2(300, 0)); e.state = "ride"; e.driver = 2; b.worm = e.id; v.view[e.id] = {id = e.id, kind = "worm", sub = "", pos = e.pos, yaw = 0.0, x = 0.0, node = null, grip = Vector3.ZERO, perch = 1.0, state = "ride", driver = 2, track = NativeTrack.new()}; v.people[2].sat = e.id; s.hold(c, -2, 0); folk.call(); draw.call()
	var up: Vector3 = v.people[3].at - v.people[2].at; ok(up.y > 0.8 and up.y < 1.8 and v.people[2].at.y > s.terrain.height(300, 0), "on a serpent: %s" % up)
	b.worm = 0; s.let_go(c); s.hold(b, h.id, 0); s.hold(c, -2, 0); folk.call(); draw.call(); up = v.people[3].at - v.people[2].at; ok(up.y > 1.2 and up.y < 1.8 and v.people[2].at.y > at.y + 4.0, "on a seat: %s" % up)
	Net.sim = null; Net.sent = 0; s.emit = func(_m, _d, _p = 0): pass
	n3.free(); v.free(); p.free()

## In and out again within one round trip: the answer to the first comes when you have long done the second, and must not undo it.
func test_late_wheel() -> void:
	var s := Sim.new(5); s.trust = true; var a := s.join(1, "A"); var w := Hall.new(); w.terrain = s.terrain; w.fac = s.fac; w.ents.w = w; w.player.w = w; w.nat.setup(8); var p := w.player; Net.sim = s; Net.sent = 0; p.control = true
	var post := []; s.emit = func(m, d, to = 0): if to == 1 and m in ["drive", "ride"]: post.append([m, d])
	var mail := func(far: bool) -> bool:   # far: whether what you showed by yourself stands after every single one
		var spot := [p.vehicle, p.worm]; var kept := true
		while post: var q: Array = post.pop_front(); if q[0] == "drive": p.driven(q[1]) else: p.ridden(q[1]); kept = kept and (not far or [p.vehicle, p.worm] == spot)
		return kept and p.vehicle == a.vehicle and p.worm == a.worm
	var h := s.spawn("harvester", Vector2(75, 70)); var at := s.terrain.at(Vector2(70, 70)); a.pos = at; p.pos = at; var count := Node3D.new(); count.position = s.terrain.at(h.pos); w.ents.view[h.id] = {id = h.id, kind = "harvester", sub = "", pos = h.pos, yaw = 0.0, x = 0.0, node = count, driver = 0, track = NativeTrack.new()}
	var into := func(): p.enter(h.id, h.pos, h.yaw); p._steer("enter", [h.id])
	var out := func(): p._steer("exit", [p.vpos, p.vy, p.vyaw]); p.enter(0, p.vpos, p.vyaw)
	into.call(); out.call(); ok(post.size() == 2 and mail.call(true) and p.vehicle == 0, "in and out: you stay out")
	into.call(); out.call(); into.call(); ok(post.size() == 3 and mail.call(true) and p.vehicle == h.id, "and in again: you stay in")
	s._exit(a); ok(mail.call(false) and p.vehicle == 0, "what the host does on its own counts"); h.driver = 7; into.call(); ok(mail.call(false) and p.vehicle == 0, "and that somebody else was quicker"); h.driver = 0
	p.ride(77); p._steer("mount", [77]); ok(mail.call(false) and p.worm == 0, "no such serpent: you stand")
	p.ride(77); p._steer("mount", [77]); p._steer("dismount"); p.ride(0); p.ride(77); p._steer("mount", [77]); var last: Array = post.pop_back(); while post: p.ridden(post.pop_front()[1])
	ok(p.worm == 77, "the no to the first does not throw you off the second time"); p.ridden(last[1]); ok(p.worm == 0, "the last one does")
	Net.sim = null; Net.sent = 0; s.emit = func(_m, _d, _p = 0): pass
	count.free(); w.ents.free(); p.free()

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
	var long := "W".repeat(40); for k in Verses.GREAT:
		for q in Verses.ROWS[k][1]:
			var said := Verses.fill(q, Verses.words(k, long, [long], 12, 77)); var l := Leaf.lay(said); ok(l.fits, "no room for: " + said)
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
func test_fruit_seen() -> void:
	var was: Array = [Settings.temp, Settings.v.guide]; Settings.temp = true; var s := Sim.new(5); s.join(1, "Ada"); s.join(2, "Ben"); var t: Fruit = s.parts.fruit; var A: Sim.P = s.players[1]; Net.sim = s; var w := World.new(); add_child(w); w.set_process(false); var d0 := s.welcome(1); d0.you = 1; d0.pos = A.pos; w.setup(d0)
	s.emit = func(m, d, to = 0): if to in [0, 1]: w._on(m, d)
	var f := w.feature("fruit"); var p := w.player; var h = w.hud; var tell := func() -> void: w._on("state", s.slow_state())
	var e := func(on: bool) -> void: var k := InputEventKey.new(); k.physical_keycode = KEY_E; k.pressed = on; Input.parse_input_event(k); Input.flush_buffered_events()
	var go := func(sec: float) -> void: for i in roundi(sec * 20.0): p._features(); p._aim(); f.step(0.05)
	ok(f.at == t.at and not f._fruit.visible, "the tree stands where the host has it, without fruit"); ok(w.statics.any(func(row): return row[0] == "knowledge" and row[1].origin.distance_to(w.terrain.at(t.at)) < 0.01), "the rays know of it")
	var tile := Vector2i((t.at / Data.TILE).floor()); ok(w.fac.can_place("belt1", tile + Vector2i(3, 0)) == "Nothing may stand by the tree" and s.fac.can_place("belt1", tile + Vector2i(3, 0)) == "Nothing may stand by the tree", "nor may anything be built there")
	p.pos = w.terrain.at(t.at + Vector2(0.2, 0)); w.garden._boles(p.pos); var out: Vector2 = w.garden.nat.round(p.p2(), 0.35); ok(out.distance_to(t.at) > 0.9, "you are pushed out of the trunk, to %.2f m" % out.distance_to(t.at))
	var grass := func() -> Array: var room: PackedByteArray = w.garden.nat.room_bytes(); return [Vector2i(60, 45), Vector2i(63, 45)].map(func(entry): return room[(entry.y + 512) * 1024 + entry.x + 512])
	ok(grass.call().min() > 0, "grass in the meadow: %s" % [grass.call()]); w.garden.root(Vector2(121, 91), 0.9, 3); ok(grass.call()[0] == 0 and grass.call()[1] > 0, "none through the roots of a tree there: %s" % [grass.call()]); w.garden._built(); ok(grass.call()[0] == 0, "nor when all is counted anew"); w.garden.unroot(Vector2(121, 91)); ok(grass.call()[0] > 0, "and it comes back: %s" % [grass.call()])
	# aiming
	t.hang = ["discernment", "toil", 1]; tell.call(); var hang: Vector3 = f._fruit.global_position; var under := Vector2(hang.x, hang.z); ok(f._fruit.visible and absf(under.distance_to(t.at) - Fruit.BOUGH.length()) < 0.01 and under.distance_to(s.home()) < t.at.distance_to(s.home()) - 1.0, "it hangs on the low bough, on the side of home")
	var stand := func(far: float, off := 0.0) -> void: var d: Vector2 = (under - t.at).normalized(); p.pos = w.terrain.at(under + d * far); A.pos = p.pos; p.cam.look_at_from_position(p.pos + Vector3.UP * 1.6, f._fruit.transform * f.HEART); p.cam.rotate_y(deg_to_rad(off)); p._aim()
	p.control = true; stand.call(6.0); ok(p.target.get("by") != "fruit", "too far"); stand.call(4.0); ok(p.target.get("use") == "bite" and p.target.by == "fruit", "in reach: %s" % p.target); stand.call(2.0, 20.0); ok(p.target.get("by") != "fruit", "not looked at"); stand.call(2.0); h._frame(0.1); f.step(0.05)
	ok(f._plate.visible and f._name.text == "Discernment" and f._say.text == "The market takes %d%% more before prices fall" % roundi(Data.FRUIT.gifts.discernment.gain * 100.0) and not f._ring.visible, "what it would give: \"%s\"" % f._say.text)
	# seen from afar
	var star := func(far: float) -> Vector3: var o: Vector3 = p.cam.position; p.cam.position = f._fruit.global_position + Vector3(0.6, 0, 0.8) * far; f.step(0.0); var r: Vector3 = f._star.global_position; p.cam.position = o; return r
	var heart: Vector3 = f._fruit.transform * f.HEART; var crown: float = w.terrain.at(t.at).y + 9.0; var near: Vector3 = star.call(15.0); ok(near.distance_to(heart) < 0.6 and (near - heart).dot(Vector3(0.6, 0, 0.8)) < 0.0, "at 15 m its light is behind the fruit"); ok(star.call(45.0).y > crown + 1.5 and star.call(200.0).y > crown + 1.5, "at 45 m it stands over the crown and every roof")
	var wide := []; for far in [15.0, 30.0, 45.0, 60.0, 120.0, 300.0]: star.call(far); wide.append(f._star.scale.x / far * 540.0 / (2.0 * tan(deg_to_rad(30.0))))
	ok(wide.min() > 45.0, "and is nowhere smaller than a star, pixels of 540: %s" % [wide.map(func(x): return roundi(x))])
	# holding
	Net.sent = 0; e.call(true); p.command("use"); go.call(1.0); ok(f._ring.visible and absf(f._ring.value - 0.667) < 0.05 and Net.sent == 0, "the ring fills: %.2f" % f._ring.value); e.call(false); go.call(0.1); ok(not f._ring.visible and f.hold == 0.0, "let go, and it is empty")
	e.call(true); p.command("use"); go.call(1.0); p.cam.rotate_y(0.6); go.call(0.1); p.cam.rotate_y(-0.6); go.call(1.0); ok(Net.sent == 0 and f._fruit.visible, "who looks away begins again"); e.call(false); go.call(0.1)
	var his := s.slow_state(); his.parts.fruit.only = 2; e.call(true); p.command("use"); go.call(0.5); w._on("state", his); p._aim(); ok(p.target.get("text") == "Only the host may eat" and p.target.use == "", "kept by the host: %s" % p.target); go.call(2.0); ok(Net.sent == 0, "nobody else can"); e.call(false); go.call(0.1)
	# with a jawbone in hand, and struck by one
	p.weapon = Figures.JAWBONE; s.gear = {"*": ["jawbone"]}; tell.call(); p._aim(); e.call(true); p.command("use"); go.call(1.0); ok(w.busy() == w.feature("jawbone") and f._ring.visible and f.hold > 0.9, "held with a jawbone in hand as with bare ones: %.2f" % f.hold)
	p.tumbling = true; go.call(0.1); ok(f.hold == 0.0 and not f._ring.visible, "a blow ends it"); p.tumbling = false; go.call(1.0); ok(f.hold == 0.0 and Net.sent == 0, "and it does not go on by itself"); e.call(false); go.call(0.1); p.weapon = 0; s.gear = {}; tell.call(); p._aim()
	tell.call(); A.dead = 5.0; p._aim(); e.call(true); p.command("use"); go.call(1.6); ok(Net.sent == 1 and not f._fruit.visible, "a bite: asked once, and gone at once"); go.call(1.0); tell.call(); ok(not f._fruit.visible, "the host may not have heard yet"); go.call(1.0); ok(Net.sent == 1, "asked once for good"); tell.call(); ok(f._fruit.visible, "it was not to be: there it hangs"); A.dead = 0.0; e.call(false); go.call(0.1)
	# eaten
	var said := []; var last := [""]; var clock := [0.0]; var hear := func(sec: float) -> void:
		for i in roundi(sec * 20.0):
			f.step(0.05); clock[0] += 0.05; if h._news and h._news.is_valid(): h._news.custom_step(0.05)
			if not h.banner.visible: last[0] = ""
			elif h.ban_t.text != last[0]: last[0] = h.ban_t.text; said.append([snappedf(clock[0], 0.1), h.ban_t.text, h.ban_s.text])
	t.hang = ["discernment", "shame", 2]; tell.call(); stand.call(2.0); var old := s.slow_state(); e.call(true); p.command("use"); go.call(1.45); ok(t.eaten.is_empty(), "not yet"); p._features(); p._aim(); var t0 := Time.get_ticks_usec(); f.step(0.05); print("    the bite: %d us" % (Time.get_ticks_usec() - t0)); e.call(false); ok(t.eaten == {discernment = 1} and Net.sent == 2 and not f._fruit.visible, "eaten"); hear.call(1.0)
	var horn := AudioStreamPlayer.new(); w.add_child(horn); var full := [Sfx.muted, Sfx.bank, Sfx.flat]; Sfx.muted = false; Sfx.bank = {prophecy = [AudioStreamWAV.new()]}; Sfx.flat = [horn]; Sfx._last.erase("prophecy"); h.prophecy(3); hear.call(6.0); var early: bool = Sfx._last.has("prophecy"); hear.call(14.0); ok(not early and Sfx._last.has("prophecy"), "the fanfare of a rank waits with its banner")
	ok(said.map(func(row): return row[1]) == ["Ada did eat.", "Discernment", "Shame", Data.PROPHECIES[3].title] and said[1][2] == f.words("discernment") and said[2][2] == "Robes turn to fig leaves, for 20 minutes" and said[1][0] - said[0][0] > 3.0 and said[2][0] - said[1][0] > 3.4 and said[3][0] - said[2][0] > 3.4, "told one after the other, and a rank waits for it: %s" % [said]); ok(not h.banner.visible, "and then it is quiet")
	said.clear(); h.prophecy(4); hear.call(1.0); Sfx._last.erase("prophecy"); h.warn("serpent"); hear.call(1.0); h.warn("raid", [0]); hear.call(20.0); ok(said.map(func(row): return row[1]) == [Data.PROPHECIES[4].title, "SERPENT", "House of Hiddekel approaches", Data.PROPHECIES[4].title], "a warning does not wait, and what it cut off is said again: %s" % [said]); ok(not Sfx._last.has("prophecy"), "but not with the fanfare once more"); Sfx.muted = full[0]; Sfx.bank = full[1]; Sfx.flat = full[2]; horn.free(); h.big("A", "", UI.BONE, 1.0); h.banner.visible = false; h.big("B", "", UI.BONE, 1.0); ok(h.ban_t.text == "B" and h.banner.visible, "nobody waits for what is gone")
	old.parts.fruit.hang = ["discernment", 2]; w._on("state", old); ok(not f._fruit.visible and f.hang.is_empty(), "a state from before does not hang it up again"); t.curses.shame = 1191.0; tell.call()
	# the curses
	var q: Array = f._marks.shame; f.step(0.05); ok(q[0].visible and absf(f.curses.shame - 1190.9) < 2.0 and q[2].text.begins_with("19:5"), "counted down between two states: %s" % q[2].text); h._show_known(true); ok(h.keep_vitals and h.vit.visible, "and to be seen though no gauge asks for it")
	t.curses.sweat = 1300.0; tell.call(); f.step(0.05); ok(f._marks.sweat[0].get_index() < q[0].get_index() and not f._marks.toil[0].visible, "the longest first"); s.add_part("rest", Rest_.new()); s.mods_changed(); tell.call(); var left: float = f.curses.shame; f.step(1.0); ok(f.curses.shame == left and not w.figs.bare, "a curse that rests stands still and does nothing"); s.parts.erase("rest"); s.mods_changed(); tell.call(); ok(w.figs.bare, "and goes on after that")
	t.curses.clear(); tell.call(); f.step(0.05); h._show_known(true); ok(not q[0].visible and not h.keep_vitals and not w.figs.bare, "lifted"); Net.sim = null; w.free(); Settings.temp = was[0]
class Rest_ extends Part:
	func mod(key: String) -> float: return 0.0 if key == "wane" else 1.0
## A world for artwork: its features show themselves, but offer nothing and say nothing.
func test_still() -> void:
	var kept := Pad.EXTRA.duplicate(); Net.title = true; var s := Sim.new(5); s.join(1, "Ada"); Net.sim = s; var w := World.new(); add_child(w); w.set_process(false); var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w.setup(d); w.hud.visible = false; var f := Eager_.new(); w.add_feature("eager", f); Pad.EXTRA.hum = [KEY_U, "x", false, "Hum"]
	for i in 3: w.feature("fruit").step(0.05); f.step(0.05)
	w.player.control = true; w.player._aim(); w.player.command("hum"); w.player._press(); w.hud.open("eager"); ok(f.steps == 3 and f.asked == 0 and w.player.target.is_empty() and w.hud.win == null, "features are seen there but offer nothing: %d" % f.asked)
	w._on("chronicle", [1, ["And it was evening."], 0]); var book: Feature = w.feature("chronicles"); book.step(0.1); ok(book.days.size() == 1 and book._lines.is_empty() and not book._label.visible, "it reads nothing aloud: %s" % [book._lines]); w._on("vote", ["test", "Who?", ["A", "B"], 5.0, true]); ok(w.feature("votes").open_ and not w.feature("votes").asks(), "nor asks anybody")
	w._on("ate", ["Ada", "discernment", "toil", 1200.0]); ok(not w.hud.banner.visible, "nor tells who did eat"); Pad.EXTRA.assign(kept); Net.sim = null; Net.title = false; w.free()
class Eager_ extends Feature:
	var asked := 0; var steps := 0
	func aim(_o: Vector3, _d: Vector3) -> Dictionary: asked += 1; return {use = "x", text = "Do it"}
	func command(_a: String) -> bool: asked += 1; return true
	func busy() -> bool: asked += 1; return true
	func step(_dt: float) -> void: steps += 1
	func _input(_e: InputEvent) -> void: asked += 1
## In fig leaves and back into what everybody wore, also who came or changed meanwhile.
func test_leaves() -> void:
	var g := Figures.new(); add_child(g); var a := g.nat.spawn(0, 1.0); var b := g.nat.spawn(0, 1.0); var c := g.nat.spawn(0, 1.0); var look := Look.any(4); look[Look.ROBE] = 2; look[Look.CLOAK] = 1; var other := Look.any(9); other[Look.ROBE] = 3
	g.wear(a, look, 1); while not g.dressed(): OS.delay_msec(5); g._arrive()
	var had: PackedInt32Array = g._on[a].parts.duplicate(); var slots := Look.PARTS.keys(); var R := slots.find(Look.ROBE); var K := slots.find(Look.CLOAK); ok(had[R] > 0 and had[K] > 0, "a robe and a cloak"); g.dress(true); var now: PackedInt32Array = g._on[a].parts; var fig: int = g._made.robe_leaves
	ok(now[R] == fig and now[K] == 0 and range(now.size()).all(func(i): return i in [R, K] or now[i] == had[i]), "leaves instead, all else stays: %s, %s" % [had, now]); g.wear(b, other, 2); g.wear(a, other, 1); while not g.dressed(): OS.delay_msec(5); g._arrive()
	ok(g._on[a].parts[R] == fig and g._on[b].parts[R] == fig, "who comes or changes is clothed the same"); g.dress(false); g.wear(c, other, 3); while not g.dressed(): OS.delay_msec(5); g._arrive()
	ok(g._on[a].parts == g._on[c].parts and g._on[b].parts == g._on[c].parts and g._on[c].parts[R] not in [0, fig], "then everybody has what they chose"); ok(Look.PARTS[Look.ROBE].size() == 6 and Look.PARTS[Look.CLOAK].size() == 2 and not Look.PARTS[Look.ROBE].has(Figures.LEAVES), "nobody can choose them"); g.free()
## Somebody puts on the same as another whose clothes are loaded but not on yet: both wear them.
func test_same_clothes() -> void:
	var g := Figures.new(); add_child(g); var a := g.nat.spawn(0, 1.0); var b := g.nat.spawn(0, 1.0); var look := Look.any(9); look[Look.ROBE] = 3; look[Look.CLOAK] = 1; g.wear(a, look, 1)
	while g._coming.keys().any(func(k): return ResourceLoader.load_threaded_get_status("res://assets/models/wear/%s.glb" % k) == ResourceLoader.THREAD_LOAD_IN_PROGRESS): OS.delay_msec(5)
	g.wear(b, look, 2); while not g.dressed(): g._arrive()
	ok(g._on[a].parts == g._on[b].parts and g._on[a].parts[Look.PARTS.keys().find(Look.ROBE)] > 0, "both: %s, %s" % [g._on[a].parts, g._on[b].parts]); g.free()
## Called forth in linen, one person alone: over fig leaves, never dyed, no slime on it, and in no look.
func test_linen() -> void:
	var g := Figures.new(); add_child(g); var a := g.nat.spawn(0, 1.0); var b := g.nat.spawn(0, 1.0); var look := Look.dyed(Look.any(4), Color("5f8fd0")); look[Look.ROBE] = 2; look[Look.CLOAK] = 1; look[Look.HAIR] = 1; look[Look.BEARD] = 2; look[Look.CROWN] = 5; look[Look.TRIM] = 3
	var wait := func() -> void: while not g.dressed(): OS.delay_msec(5); g._arrive()
	g.wear(a, look, 1); g.wear(b, look, 2); wait.call(); var had: PackedInt32Array = g._on[a].parts.duplicate(); var row: int = g._on[a].row; var S := Look.PARTS.keys()
	var pal := func() -> Array: return range(16).map(func(i): return g._paint.get_pixel(i, row))
	var was: Array = pal.call(); var at := func(k: int) -> int: return g._on[a].parts[S.find(k)]
	g.wrap(1, true); ok(at.call(Look.ROBE) == g._made.robe_linen and at.call(Look.CROWN) == g._made.crown_linen and at.call(Look.HAIR) == 0 and at.call(Look.BEARD) == 0 and at.call(Look.CLOAK) == 0 and at.call(Look.LIGHT) == had[S.find(Look.LIGHT)], "strips from head to foot, and the light stays"); ok(g._on[b].parts == had, "nobody else")
	var linen: Array = pal.call(); var dye: Color = linen[5].linear_to_srgb() - Color("efe2c8"); ok(absf(dye.r) + absf(dye.g) + absf(dye.b) < 0.01 and linen[11].a == 0.0, "undyed, without a pattern: %s" % linen[5]); ok(linen[0].is_equal_approx(was[0]) and linen[12].is_equal_approx(was[12]) and linen[13].is_equal_approx(was[13]), "the same skin and face")
	g.soil(1, true); ok(pal.call() == linen, "no slime on it"); g.dress(true); ok(at.call(Look.ROBE) == g._made.robe_linen and g._on[b].parts[S.find(Look.ROBE)] == g._made.robe_leaves, "over fig leaves"); g.dress(false); g.wear(a, look, 1); ok(at.call(Look.ROBE) == g._made.robe_linen, "whoever changes keeps it on")
	g.wrap(1, false); ok(g._on[a].parts == had, "back in what they wore"); ok(pal.call()[6] != was[6], "now the slime shows"); g.soil(1, false); ok(pal.call() == was, "and comes off"); for l: Array in Look.PARTS.values(): ok(not l.any(func(q): return "linen" in q[0]), "nobody can choose it")
	g.free()
## You alone in a world with streams, for what needs no friend: {s, w, p, f, go: runs both sides so many seconds, key: a key down or up, put: something built there}
func _shore(at: Vector2) -> Dictionary:
	var s := Sim.new(5); Stage.rich(s, 9, false); s.trust = true; var a := s.join(1, "Asher"); Settings.temp = true; a.pos = s.terrain.at(at); Net.sim = s; Net.ready_peers = {}; var w := World.new(); add_child(w); w.set_process(false)
	s.emit = func(m, d, to = 0): if to in [0, 1] or to < -1: w._on(m, d)
	var hi := s.welcome(1); hi.you = 1; hi.pos = a.pos; w.setup(hi); var p := w.player; p.control = true; p.weapon = 0; var clock := [0.0]
	var go := func(sec: float, each := Callable(), dt := 0.02) -> void:
		for i in roundi(sec / dt):
			clock[0] += dt; if clock[0] >= 0.0999: clock[0] = 0.0; s.tick(); w._on("state", s.slow_state())
			for q: Sim.P in s.players.values(): q.stamp = s.time
			if p.on == 0: a.pos = p.pos; a.yaw = p.body_yaw; a.anim = p.anim
			w.ents.crowd(Wire.unpack_people(Wire.pack_people(s.player_snapshot()))); w._process(dt); w.hud._frame(dt); if each: each.call()
	var key := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	var put := func(type: String, t: Vector2i, rot := 0) -> Factory.B: var b := s.fac.add(type, t, rot); ok(b != null, "room for %s at %s" % [type, t]); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); return b
	await get_tree().process_frame; go.call(0.3); return {s = s, w = w, p = p, f = w.feature("carry"), go = go, key = key, put = put}
func _leave(r: Dictionary) -> void: Net.sim = null; r.s.emit = func(_m, _d, _p = 0): pass
## What a stream says of itself, the sides that go first and their arrows, and the windows where one chooses them, five goods and a group of power.
func test_flow_windows() -> void:
	var r := await _shore(Vector2(61, 121)); var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("flow"); var h = w.hud; s.raid_t = 1e9; s.storm_t = 1e9; s.storage.plate = 900
	var texts := func() -> Array: return h.win.find_children("*", "Button", true, false).map(func(b): return b.text)
	var press := func(what: String) -> void: for b: Button in h.win.find_children("*", "Button", true, false): if (b.text == what or b.tooltip_text == what) and not b.disabled: b.pressed.emit(); return
	var pt: Factory.B = r.put.call("port", Vector2i(24, 60)); s.request(1, "filter", [pt.id, "plate"]); for x in 6: r.put.call("belt1", Vector2i(25 + x, 60), Factory.DIRS.find(Vector2i.RIGHT))
	var right := Factory.DIRS.find(Vector2i.RIGHT); r.put.call("crate", Vector2i(31, 60)); var mid: Factory.B = w.fac.at(Vector2i(28, 60)); r.go.call(12.0); f.word(mid); r.go.call(0.2)
	var says: String = f.word(mid); ok(says.begins_with(Data.ITEMS.plate.name) and " of 120 a minute" in says and "%" in says, "what it carries: %s" % says); ok(not f.forks(mid), "no fork"); ok(f._first.is_empty(), "no arrow")
	r.put.call("belt1", Vector2i(28, 59), Factory.DIRS.find(Vector2i.DOWN)); r.go.call(0.2); ok(f.forks(mid), "two streams meet")
	h.machine = mid; h.open("machine"); await get_tree().process_frame; var ways: Array = texts.call().filter(func(q): return Data.BUILDINGS.belt1.name in q); ok(ways.size() == 2, "two sides to choose from: %s" % [texts.call()])
	press.call(ways[0]); r.go.call(0.2); ok(Factory.first(s.fac.at(mid.pos).filter) >= 1 and f._first.has(mid.id) and f._mm.multimesh.visible_instance_count == 1, "one is first, for the host as well, with an arrow: %s" % s.fac.at(mid.pos).filter)
	press.call(ways[0]); r.go.call(0.2); ok(s.fac.at(mid.pos).filter == "" and f._mm.multimesh.visible_instance_count == 0, "pressed again they are equal")
	r.put.call("sorter", Vector2i(20, 64), right); r.go.call(0.1); var eye: Factory.B = w.fac.at(Vector2i(20, 64)); h.machine = eye; h._rebuild(); var some := Data.ITEMS.keys().slice(0, 6)
	for k in some: press.call(Data.ITEMS[k].name); r.go.call(0.1)
	ok(",".join(Factory.picks(s.fac.at(eye.pos).filter)) == ",".join(some.slice(0, 5)), "five and no more: %s" % s.fac.at(eye.pos).filter); press.call("All but these"); r.go.call(0.1); ok(s.fac.at(eye.pos).filter.begins_with(Factory.BUT) and Factory.picks(s.fac.at(eye.pos).filter).size() == 5, "turned round")
	press.call(Data.ITEMS[some[0]].name); r.go.call(0.1); ok(",".join(Factory.picks(s.fac.at(eye.pos).filter)) == ",".join(some.slice(1, 5)), "one taken out: %s" % s.fac.at(eye.pos).filter)
	r.put.call("turret", Vector2i(20, 68)); r.go.call(0.1); var tower: Factory.B = w.fac.at(Vector2i(20, 68)); ok(Factory.group(tower) == 0, "an eye that watches is first"); h.machine = tower; h._rebuild(); press.call("Last"); r.go.call(0.1); ok(Factory.group(s.fac.at(tower.pos)) == 2 and Factory.group(tower) == 2, "and last if you want")
	h.close(); _leave(r); w.queue_free(); await get_tree().process_frame
## The card under the prompt about the machine one looks at.
func test_readout() -> void:
	var r := await _shore(Vector2(61, 121)); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var h = w.hud; s.raid_t = 1e9; s.storm_t = 1e9; s.parts.land.fix(0.45)
	var f: Factory.B = r.put.call("smelter", Vector2i(24, 60)); r.put.call("turbine", Vector2i(28, 60)); var c: Factory.B = r.put.call("crate", Vector2i(32, 60)); var wall: Factory.B = r.put.call("wall", Vector2i(36, 60))
	s.request(1, "recipe", [f.id, "plate"]); s.fac.all[f.id].inv = {ore_fe = 50}; s.fac.all[c.id].inv = {plate = 120}; r.go.call(2.0)
	var says := func(b: Factory.B) -> String: p.target = {b = w.fac.all[b.id], text = b.def.name} if b else {}; h._frame(0.6); return " ".join(h.readout.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text))
	var t: String = says.call(f); var full := roundi(60.0 / Data.RECIPES.plate.time * Data.RECIPES.plate.output.plate * s.faith_boost()); ok(h.readout.visible and "→" in t and "%d a minute" % full in t and "Power %d kW" % -f.def.power in t, "a machine: %s" % t)
	t = says.call(c); ok(h.readout.visible and "120 / 400" in t and not "a minute" in t, "another: %s" % t)
	says.call(wall); ok(not h.readout.visible, "nothing to say of a wall")
	says.call(f); says.call(null); ok(not h.readout.visible, "nor of nothing")
	_leave(r); w.queue_free(); await get_tree().process_frame
## What lies on the ground under the hull means nothing to somebody on its deck: water, thorns, fruit, ore, beds, serpents.
func test_deck_below() -> void:
	var r := await _shore(Vector2(61, 121)); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var a: Sim.P = s.players[1]; var c = r.f; var v = w.feature("village"); s.raid_t = 1e9; s.worm_cd = 1e9; for t in Data.TECHS: s.techs[t] = true
	for x in 8: r.put.call("belt1", Vector2i(30 + x, 60))
	p.pos = s.terrain.at(Vector2(63, 121)); r.go.call(0.4); ok(c._wet(p.pos), "in the water"); c._dry = 0.0; c._down(); ok(c.drift != null, "which takes whoever lands in it"); p.command("jump"); r.go.call(1.0); p.pos = s.terrain.at(Vector2(63, 121)); p.vel = Vector3.ZERO; a.pos = p.pos
	var e := s.spawn("harvester", Vector2(63, 119), "behemoth"); e.quiet = 1e9; e.state = "idle"; var see := func(sec: float) -> void: r.go.call(sec, func(): w.ents.snapshot(s.time, s.ent_snapshot(), 0, 1))
	see.call(0.5); s.hold(a, e.id, 255); v.put(e.id, Vector3(0, Deck.Y, 2)); see.call(0.3); v.q = on_deck_(w, e, Vector3(63, p.pos.y, 121)) * Vector3(1, 0, 1) + Vector3(0, Deck.Y, 0); see.call(0.3); var at := p.pos; ok(p.decked() and c._wet(at) and at.y > w.terrain.height(at.x, at.z) + 12.0, "on the deck, over the stream: %s" % at)
	c._dry = 0.0; c._down(); ok(c.drift == null, "nobody swims up there"); p.fling(Vector3(0, 5, 0)); see.call(2.0); ok(c.drift == null and p.decked() and p.manner == 0 and p.grounded, "nor after a throw")
	# a friend who was thrown and has come down there
	var b := s.join(2, "Benjamin"); b.fair = true; a.fair = true; s.rules.pranks = true; v.put(e.id, Vector3(-3, Deck.Y, 2)); p.yaw = -PI * 0.5; b.deck = Vector3(-2, Deck.Y, 2); s.hold(b, e.id, 255); see.call(0.6); s.hold(b, -1, 0); see.call(0.2); p._press(); ok(b.on == 0 and c._air.has(2), "thrown along it"); var swam := false; for i in 30: see.call(0.05); swam = swam or w.ents.people[2].act == Figures.FLOAT
	ok(not swam, "nor does a friend: %s" % on_deck_(w, e, w.ents.people[2].at)); s.hold(b, e.id, 255)
	# thorns
	var land = w.feature("land"); var under := Vector2(at.x, at.z); var belt := w.fac.at(Vector2i((under / 2.0).floor())); ok(belt != null, "a stream below"); w._on("thorns", [PackedInt32Array([belt.id]), PackedInt32Array()]); see.call(0.1); ok(land.stands(belt.id), "with a thorn")
	var way := Vector3(belt.center().x - at.x, 0, belt.center().y - at.z + 0.01).normalized(); var foot := Vector3(belt.center().x, 0, belt.center().y) - way * 0.6; land.blow(Vector3(foot.x, at.y, foot.z), way, 3); ok(land.stands(belt.id), "a blow up there leaves it"); land.blow(Vector3(foot.x, w.terrain.height(foot.x, foot.z), foot.z), way, 3); ok(not land.stands(belt.id), "one down there does not")
	# a bed, the ram's horn
	var laz = w.feature("lazarus"); var h2: Vector2 = r.put.call("bed", Vector2i(36, 66)).center(); var high := Vector3(h2.x, w.terrain.height(h2.x, h2.y) + 17.0, h2.y); ok(laz.place(w.terrain.at(h2)) and not laz.place(high), "a bed below is not one where you stand")
	Settings.v.guide = false; p.weapon = 0; e.pos = Data.erg_center(0); see.call(1.0); ok(not w.terrain.is_rock(p.pos.x, p.pos.z) and p.decked(), "over grass"); w.hud._hint(); ok("build" in w.hud.hint.text and not "ram's horn" in w.hud.hint.text, "no horn up here: " + w.hud.hint.text); s.let_go(a, s.terrain.at(Data.erg_center(0) + Vector2(60, 0))); see.call(1.0); w.hud._hint(); ok("ram's horn" in w.hud.hint.text, "down there: " + w.hud.hint.text)
	_leave(r)
## The serpent's jaws reach your machine, it says whether you got away, and flies you when you are coughed up.
func test_swallowed() -> void:
	var c := Data.erg_center(0); var r := await _shore(c); var s: Sim = r.s; var p: Player = r.p; var a: Sim.P = s.players[1]; s.raid_t = 1e9; s.join(2, "Benjamin").pos = s.terrain.at(c + Vector2(80, 0)); var part: Part = s.parts.jonah
	var see := func(sec: float, each := Callable()) -> void: r.go.call(sec, func(): r.w.ents.snapshot(s.time, s.ent_snapshot(), 0, 1); if each: each.call())
	var jaws := func(at: Vector2) -> Sim.Ent: var worm := s.spawn("worm", at); worm.state = "circle"; worm.maxhp = 900.0; worm.hp = 900.0; see.call(0.3); worm.pos = at; s._bite(worm); return worm
	var w: Sim.Ent = jaws.call(p.p2() + Vector2(8, 0)); see.call(0.6, func(): p.dodge_t = 0.3); ok(p.on == 0 and a.on == 0 and a.hp == 100.0 and part.bites == 0, "rolled away"); p.dodge_t = 0.0; s.ents.erase(w.id)
	run_away_(s, p, c); w = jaws.call(p.p2() + Vector2(8, 0)); run_away_(s, p, c + Vector2(40, 0)); see.call(0.6); ok(a.on == 0 and part.bites == 0, "far away by then"); s.ents.erase(w.id); see.call(4.0)
	run_away_(s, p, c); w = jaws.call(p.p2() + Vector2(8, 0)); see.call(0.6); ok(p.on == w.id and p.seat == Sim.BELLY and s.in_belly(a) and part.bites == 1, "swallowed")
	part.out(w.id, "wound"); ok(p.on == 0 and p.tumbling and absf(p.vel.length() - 12.0) < 0.01, "coughed up: %s" % p.vel); var from := p.p2(); see.call(3.0); ok(not p.tumbling and p.grounded and p.p2().distance_to(from) > 5.0 and p.p2().distance_to(from) < 14.0 and p.p2().distance_to(a.p2()) < 0.5 and a.hp == 100.0, "on their feet again, %.1f m away" % p.p2().distance_to(from))
	_leave(r)
func on_deck_(w: World, e: Sim.Ent, at: Vector3) -> Vector3: return w.ents.view[e.id].node.transform.affine_inverse() * at
func run_away_(s: Sim, p: Player, to: Vector2) -> void: p.pos = s.terrain.at(to); s.players[1].pos = p.pos
## Two streams that run past each other into machines. Whoever is spat out of one falls into the other, but it does not take them.
func test_streams_one() -> void: await _streams(0)
func test_streams_three() -> void: await _streams(1)
func test_streams_two() -> void: await _streams(2)
func test_streams_four() -> void: await _streams(3)
func test_streams_six() -> void: await _streams(4)
func _streams(count: int) -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var f: Feature = r.f
	# belt, tiles, does the second one run the other way
	for q in [[["belt1", 1, true], ["belt1", 3, true], ["belt2", 2, true], ["belt3", 4, true], ["belt1", 6, false]][count]]:
		@warning_ignore("integer_division")
		var O := Vector2i(5 + 14 * (count % 3), 57 + 9 * (count / 3)); var l: int = q[1]; var what := "%d tiles of %s, %s" % [l, q[0], "one against the other" if q[2] else "side by side"]
		for i in l: r.put.call(q[0], O + Vector2i(i, 0), 0); r.put.call(q[0], O + Vector2i(i, 1), 2 if q[2] else 0)
		r.put.call("crate", O + Vector2i(l, 0)); if q[2]: r.put.call("crate", O + Vector2i(-2, 1))
		else: r.put.call("crate", O + Vector2i(l - 2, 2)); r.put.call("crate", O + Vector2i(l + 2, 0))
		r.go.call(0.3); var c := (Vector2(O) + Vector2(l - 0.5, 0.5)) * 2.0; var far := 0.0
		for k in [KEY_NONE, KEY_W, KEY_S, KEY_A, KEY_D]:
			p.unbind(); p.pos = r.s.terrain.at(c) + Vector3(-6, 0.3, 0); p.vel = Vector3.ZERO; p.yaw = PI * 0.5; r.go.call(0.1); p.fling(Vector3(8, 7, 0), p.pos); if k: r.key.call(k, true)   # as a throw comes in on their own machine
			var saw := {spat = 0, was = true, free = 0.0, least = INF, all = 0.0, afloat = false}
			r.go.call(5.0 if k else 14.0, func():
				if p.tumbling and not saw.was: saw.spat += 1
				saw.was = p.tumbling; saw.afloat = saw.afloat or f.drift != null
				if f.drift == null and p.hands(): saw.free += 0.02; saw.all += 0.02
				else: saw.least = minf(saw.least, saw.free) if saw.free > 0.0 else saw.least; saw.free = 0.0)
			if k: r.key.call(k, false); ok(not saw.afloat and saw.free > 3.5, "%s, %s held: on their feet, free for %.1f s" % [what, OS.get_keycode_string(k), saw.free])
			else: ok(saw.spat > 0 and saw.all > 4.0 and minf(saw.least, saw.free) >= 2.0, "%s: spat out %d times in 14 s, free for %.1f s of it, %.1f s at least" % [what, saw.spat, saw.all, minf(saw.least, saw.free)])
			if k in [KEY_A, KEY_D]: far = maxf(far, absf(p.pos.z - c.y - 1.0))
		ok(far > 5.0, "%s: walking gets them away, %.1f m" % [what, far])
	# but a stream still takes whoever falls into it later, and whoever lies down in it
	if count < 4: _leave(r); r.w.queue_free(); await get_tree().process_frame; return
	var there: Vector3 = r.s.terrain.at((Vector2(5 + 14, 57 + 9) + Vector2(0.5, 0.5)) * 2.0); r.go.call(2.1); p.unbind(); p.fling(Vector3(0, 5, 0), there); r.go.call(1.0); ok(f.drift != null, "2 s later it takes them again"); f._spit(); r.go.call(1.0); p.unbind(); p.pos = there + Vector3.UP * 0.4; p.vel = Vector3.ZERO; r.key.call(KEY_ALT, true); r.go.call(0.7); r.key.call(KEY_ALT, false); ok(f.drift != null, "and by your own wish at any time")
	_leave(r); r.w.queue_free(); await get_tree().process_frame
## What E does beside a friend, and what the row of keys says about lying down.
func test_carry_words() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var b := s.join(2, "Benjamin"); var ruin: Factory.B = r.put.call("turret", Vector2i(60, 60)); var tree: Factory.B = r.put.call("smelter", Vector2i(60, 70))
	var home: Factory.B = r.put.call("shack", Vector2i(60, 40)); p.dist = 4.4; p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.2
	# where, from there in metres, what is there without a friend, and with one straight ahead of you but not under the crosshair. Under it, it is always the friend
	for q in [["home with a full pack", home, 5.4, 5, false, "Unload pack", "Unload pack"], ["a broken machine", ruin, 3.2, 0, true, "Mend everything near", "Mend everything near"], ["home, away from it", home, 5.4, 0, false, "Open the", "Carry Benjamin"], ["on the grass", null, 0.0, 0, false, "", "Carry Benjamin"], ["a machine", tree, 4.2, 0, false, "Refiner", "Refiner"]]:
		r.w.my_stat()[3] = {plate = q[3]} if q[3] else {}; ruin.hp = ruin.maxhp * (0.4 if q[4] else 1.0); r.w.fac.at(ruin.pos).hp = ruin.hp; var c: Vector2 = q[1].center() + Vector2(0, q[2]) if q[1] else Vector2(76, 77); if q[0] == "home, away from it": p.yaw = PI
		else: p.yaw = 0.0
		p.body_yaw = p.yaw; p.pos = s.terrain.at(c); p.vel = Vector3.ZERO
		for eyes in [true, false]:
			p.first_person = eyes; b.pos = p.pos + Vector3(30, 0, 0); r.go.call(0.9); var said: String = p.target.get("text", ""); ok(said.begins_with(q[5]) and (q[5] != "" or said == ""), "%s, eyes %s, nobody there: \"%s\"" % [q[0], eyes, said])
			b.pos = s.terrain.at(p.p2() + Vector2(p.fwd().x, p.fwd().z) * 1.5); r.go.call(0.8); said = p.target.get("text", ""); ok(said.begins_with("Carry Benjamin" if eyes else q[6]), "%s, eyes %s, a friend ahead: \"%s\"" % [q[0], eyes, said])
	s.leave(2)
	# in running water on your own feet, and nowhere else
	for x in 8: r.put.call("belt1", Vector2i(30 + x, 60))
	p.first_person = true; var row := func() -> String: r.w.hud._hint(); return r.w.hud.hint.text
	var says := "hold {kneel} lie down"; var wet: Vector3 = s.terrain.at(Vector2(61, 121)) + Vector3.UP * 0.4; p.pos = wet + Vector3(0, 0, 8); r.go.call(0.4); ok(not says in row.call(), "not on the grass: " + row.call())
	for sword in [1, 0]: p.pos = wet; p.weapon = sword; r.go.call(0.3); ok(row.call().ends_with(says), "in the water: " + row.call())
	p.set_build("belt1"); ok(not says in row.call(), "not while you build"); p.set_build(""); p.command("remove"); ok(not says in row.call(), "nor dismantle"); p.command("remove"); r.f._into(true); ok(not says in row.call(), "nor once you lie there"); r.f._stand(Vector3.ZERO); r.w.fac.remove(r.w.fac.at(Vector2i(30, 60)))
	ok(Pad.say("{kneel}") == "ALT", "on the keyboard"); Pad.on = true; ok(Pad.say("{kneel}") == ("R1 + L3" if Pad.sony else "RB + LS"), "on a controller: " + Pad.say("{kneel}")); Pad._down = {rb = "sneak", l3 = "run"}; ok(p.held("kneel"), "and these two do it"); Pad._down = {}; Pad.on = false
	_leave(r); r.w.queue_free(); await get_tree().process_frame
## A friend drives beside your works. What you look at there goes first, and their seat is what E does when there is nothing else.
func test_along_yields() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var b := s.join(2, "Benjamin"); p.first_person = true; p._in = 1.0
	var works: Factory.B = r.put.call("smelter", Vector2i(60, 70)); var home: Factory.B = r.put.call("shack", Vector2i(60, 40)); var hurt: Factory.B = r.put.call("turret", Vector2i(60, 60)); var h := s.spawn("harvester", Vector2.ZERO); h.driver = 2; b.vehicle = h.id
	var holy: Factory.B = r.put.call("shrine", Vector2i(60, 50)); s.storage.plate = 0   # room for what is in the pack
	for q in [["a machine", works, 4.2, 0, "panel"], ["a store with a full pack", home, 5.4, 5, "deposit"], ["a store", home, 5.4, 0, "stores"], ["something broken", hurt, 3.2, 0, "mend"], ["a shrine", holy, 3.2, 0, "feed"], ["nothing", null, 0.0, 0, ""]]:
		var at: Vector2 = q[1].center() + Vector2(0, q[2]) if q[1] else Vector2(76, 77); w.my_stat()[3] = {plate = q[3]} if q[3] else {}; for x: Factory.B in [hurt, w.fac.at(hurt.pos)]: x.hp = x.maxhp * 0.4
		p.pos = s.terrain.at(at); p.vel = Vector3.ZERO; p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.2
		for near in [false, true]:
			h.pos = at + Vector2(6, 0) if near else at + Vector2(60, 0); b.pos = s.terrain.at(h.pos); b.steer = Vector3(h.pos.x, 0, h.pos.y); w.ents.view.erase(h.id); r.go.call(0.5, func(): w.ents.snapshot(s.time, s.ent_snapshot(), 0, 1)); var does: String = p.target.get("use", "")
			ok(does == (q[4] if q[4] or not near else "along"), "%s, a friend's harvester %s: \"%s\"" % [q[0], "beside you" if near else "far away", p.target])
	_leave(r); w.queue_free(); await get_tree().process_frame
## The stone of a pattern and friends: hands that hold it lift nobody, and who is lifted holds on to it.
func test_carry_tablets() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var t: Feature = w.feature("tablets"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true; p.first_person = true; p._in = 1.0; p.yaw = 0.0; p.pitch = -0.1
	Stage.belt(s, "belt1", Vector2i(60, 40), Vector2i(62, 40)); s.parts.tablets._add(Pattern.take(s.fac, Rect2i(60, 40, 3, 1)), "Bo"); bo.pos = w.terrain.at(p.p2() + Vector2(0, -1.4)); r.go.call(1.0); ok(p.target.get("use", "") == "lift", "with empty hands: %s" % p.target)
	t._take_up(1); r.go.call(0.5); ok(t.up == 1 and p.target.get("use", "") == "give", "with the stone: %s" % p.target); s.request(2, "lift", [1]); r.go.call(0.6); ok(p.on == -2 and t.up == 1 and p.tool() == Figures.TABLETS and s.parts.tablets.up == {1: 1}, "on a shoulder it stays in hand: %d, %d, %d" % [p.on, t.up, p.tool()]); ok(s.players[1].anim == Figures.CARRIED | Figures.TABLETS << 5, "and everybody sees it there: %d" % s.players[1].anim)
	ok(w.hud.hint.text.contains("{hit} lay") == false, "but there is nothing to do with it: %s" % w.hud.hint.text); s.request(2, "set_down", [s.players[1].pos]); r.go.call(0.6); ok(p.on == 0 and t.up == 1 and s.parts.tablets.list[0].whole, "and set down as well"); r.go.call(6.0)
	s.request(2, "lift", [1]); r.go.call(0.4); s.request(2, "throw", [s.players[1].pos, Vector3(0, 6, -11), 1]); r.go.call(0.2); ok(p.tumbling and t.up == 0 and p.tool() == 0 and not s.parts.tablets.list[0].whole, "thrown it is gone at once: %d, %d" % [t.up, p.tool()]); r.go.call(2.0)
	_leave(r); w.queue_free(); await get_tree().process_frame
## Who may not erase a tablet has a button that does nothing, and learns of it while the page is open.
func test_tablet_page() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var w: World = r.w; var tell := func(may: Array) -> void: w._on("tablets", range(2).map(func(i): return [i + 1, ["Mill", "Hall"][i], "Ann", 2, 2, 4, true, 0, may[i]])); r.go.call(0.1)
	var gone := func() -> Array: return w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Erase").map(func(b): return b.disabled)
	tell.call([false, true]); w.hud.open("tablets"); r.go.call(0.3); ok(gone.call() == [false, true], "the newest first, and hers: %s" % [gone.call()]); tell.call([true, true]); r.go.call(0.3); ok(gone.call() == [false, false], "Ann is gone, and you have the hour: %s" % [gone.call()])
	w.hud.close(); _leave(r); w.queue_free(); await get_tree().process_frame
## Why it is over, by what a guest can know: ENet reports a host that closes and a line that died alike.
func test_why_over() -> void:
	var count: Node = load("res://scripts/net.gd").new(); var P: int = count.PATIENCE; var closed := "The host closed the session"; var lost := "The line to the host was lost"
	var when := func(heard: int, frame: int, stood := 0, woke := 0) -> String: var t := Time.get_ticks_msec(); count._heard = t - heard; count._frame = t - frame; count._stood = stood; count._woke = t - woke; return count._why_over()
	ok(when.call(30, 16) == closed, "heard a moment ago: they closed it"); ok(when.call(9000, 16) == closed, "their game stood still a while and then they closed it"); ok(when.call(P + 5000, 16) == lost, "silent as long as a line may be: %s" % when.call(P + 5000, 16))
	ok(when.call(31000, 31000) == "Your game stood still for 31 seconds. " + lost, "we stood still, and it is over at once: %s" % when.call(31000, 31000)); ok(when.call(26000, 16, 45000, 26000) == "Your game stood still for 45 seconds. " + lost, "or only when nobody has answered since: %s" % when.call(26000, 16, 45000, 26000)); ok(when.call(3000, 3000) == closed, "a hitch is no reason")
	# what was still on its way is no answer, what comes later is
	count._frame = Time.get_ticks_msec() - 25000; count._look_back(); count._word(); ok(count._stood > 24000, "read just after: %d" % count._stood); count._woke -= 2100; count._word(); ok(count._stood == 0 and count._why_over() == closed, "they are still there, and then they close")
	# and all of it where it is needed: every frame looks back, a world that takes long to build is no standing still, and it is what the guest reads
	var hall := Node.new(); hall.name = "Hung"; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); hall.add_child(count); count.set_process(false); var read := []; count.failed.connect(func(m): read.append(m))
	var over := func(heard: int) -> String: read.clear(); count._heard = Time.get_ticks_msec() - heard; count.multiplayer.server_disconnected.emit(); return "" if read.size() != 1 else read[0]
	count._stood = 0; count._frame = Time.get_ticks_msec() - 25000; count._process(0.016); count._process(0.016); var said: String = over.call(25000); ok(said == "Your game stood still for 25 seconds. " + lost, "after a frame that took so long: %s" % said)
	count._stood = 0; count._frame = Time.get_ticks_msec(); count._meanwhile(func(): count._frame -= 25000); count._process(0.016); said = over.call(30); ok(said == closed, "after a long time of building: %s" % said)
	count._answer_for_us(null, [true]); ok(count._wire.try_lock(), "with no line left there is nobody to answer, and nothing stays locked"); count._wire.unlock()   # it comes back at once
	count._stood = 0; count._frame = Time.get_ticks_msec(); for i in 3: count._frame -= 10000; count._process(0.016)
	said = over.call(30); ok(said == closed, "half a minute in which no frame took long: %s" % said); hall.free()
## The dye and friends: a body that is not your own takes no colour, whoever hangs on you is not in your eye, and what hangs before you is put away.
func test_carry_dye() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = r.f; var dye: Feature = w.feature("dye"); var t: Feature = w.feature("tablets"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true
	var had = Settings.profile.look; Settings.profile.look = Look.to_text(Look.saint(1)); var plain := World.mine(); var home := p.pos; var hold := func(down: bool) -> void: r.key.call(KEY_U, down)
	p.first_person = true; p._in = 1.0; p.pitch = -0.1; bo.pos = home + Vector3(1.2, 0, 0); r.go.call(1.0)
	# caught with the key held: over, also when it is let go up there or only once you are free again
	hold.call(true); r.go.call(0.4); ok(dye.held and dye.known, "held"); s.request(2, "lift", [1]); r.go.call(0.06); ok(p.on == -2 and not dye.held, "caught: over"); hold.call(false); r.go.call(0.1); ok(World.mine() == plain, "without a dye")
	hold.call(true); r.go.call(0.3); ok(not dye.held and p.on == -2, "nor does it begin on a shoulder"); s.request(2, "throw", [s.players[1].pos, Vector3(0, 9, -9), 1]); r.go.call(0.2); ok(p.tumbling and not dye.held, "still down when thrown"); hold.call(false); r.go.call(0.02); hold.call(true); r.go.call(0.3); ok(p.tumbling and not dye.held, "nor in the air"); hold.call(false); r.go.call(3.0); ok(p.hands() and World.mine() == plain, "nothing happened")
	hold.call(true); r.go.call(0.3); p.fling(Vector3(0, 6, 0), p.pos); r.go.call(0.1); ok(not dye.held, "flung with it held: over"); hold.call(false); r.go.call(2.0)
	# afloat
	for x in 14: r.put.call("belt1", Vector2i(30 + x, 60))
	p.pos = s.terrain.at(Vector2(61, 121)) + Vector3.UP * 0.4; r.go.call(0.4); hold.call(true); r.go.call(0.2); ok(dye.held, "in the water on your feet"); f._into(true); r.go.call(0.06); ok(f.drift != null and not dye.held, "lying down ends it"); hold.call(false); r.go.call(0.02); hold.call(true); r.go.call(0.3); ok(f.drift != null and not dye.held, "nor does it begin afloat"); hold.call(false); f._stand(Vector3.ZERO); r.go.call(0.5); ok(World.mine() == plain, "and the robe is as it was")
	# somebody on your own shoulder is not what you look at, and stays there
	p.pos = home; p.vel = Vector3.ZERO; r.go.call(7.0); bo.pos = p.pos + p.fwd() * 1.4; r.go.call(0.8); w.looks[2] = Look.dyed(Look.saint(3), Color("b06a90")); f.take_up(2, "lift", Data.CARRY.pace); r.go.call(0.4); ok(bo.on == -1, "Bo is up"); hold.call(true); var seen := 0
	for yaw in 12: p.yaw = yaw * TAU / 12.0; r.go.call(0.3); seen += int(dye.person(p.cam.global_position, -p.cam.global_basis.z) == 2)
	ok(seen == 0, "the one on your shoulder is in the way %d times of 12" % seen); ok(dye.held and dye.known, "the garden is seen past them"); var c: Color = dye.colour; hold.call(false); r.go.call(0.1); ok(Look.robe_of(World.mine()) == c and bo.on == -1 and p.manner == Figures.CARRY, "taken, and Bo is still up"); f._put(p.pos + p.fwd()); r.go.call(0.3)
	# who lies in a stream is there where they lie, not where they would stand
	bo.anim = Figures.FLOAT; bo.pos = p.pos + Vector3(0, 0.3, -3); r.go.call(1.0); var at: Vector3 = w.ents.people[2].at; var o := p.pos + Vector3.UP * 1.7; ok(dye.person(o, (at + Vector3.UP * 0.1 - o).normalized()) == 2 and dye.person(o, (at + Vector3.UP * 1.5 - o).normalized()) == 0, "a floating friend: %d, above them %d" % [dye.person(o, (at + Vector3.UP * 0.1 - o).normalized()), dye.person(o, (at + Vector3.UP * 1.5 - o).normalized())]); bo.pos = home + Vector3(60, 0, 0); bo.anim = 0
	# a tablet that hangs, or the frame to carve one, is put away as a plan is. The stone in your hands stays
	Stage.belt(s, "belt1", Vector2i(60, 40), Vector2i(62, 40)); s.parts.tablets._add(Pattern.take(s.fac, Rect2i(60, 40, 3, 1)), "Bo"); r.go.call(0.3); t._take_up(1); r.go.call(0.4); t.press(); r.go.call(0.6); ok(t.mode == t.HANG, "it hangs"); hold.call(true); r.go.call(0.3); ok(t.mode == t.NONE and dye.held and dye.known and t.up == 1, "put away, the stone is not: %d, %s, %d" % [t.mode, dye.held, t.up])
	# and the mouse takes the colour that is there, it does not hang the pattern over it. Nor does it throw, dig or strike
	w.wear(Look.saint(1)); r.go.call(0.3); var there: Color = dye.colour; p._press(); p._release(); ok(t.mode == t.NONE and t.up == 1 and not dye.held and Look.robe_of(World.mine()) == there and there != Look.robe_of(plain), "dyed: mode %d, held %s" % [t.mode, dye.held]); var worn := World.mine(); r.go.call(0.3); hold.call(false); r.go.call(0.1); ok(World.mine() == worn, "once"); p._press(); r.go.call(0.1); p._release(); ok(t.mode == t.HANG, "without the key it hangs"); t.unhang()
	t._put_down(); r.go.call(0.3); for wp: int in [0, 1]: w.wear(Look.saint(1)); p.weapon = wp; hold.call(true); r.go.call(0.02); p._press(); p._release(); ok(dye.held and World.mine() == plain, "no colour yet"); r.go.call(0.4); p._press(); ok(not p.lmb and not dye.held and World.mine() != plain, "with bare hands and a sword: %s" % p.lmb); p._release(); hold.call(false); r.go.call(0.2)
	Settings.profile.look = had; _leave(r); w.queue_free(); await get_tree().process_frame
## A friend beside the tree, on a shoulder, in the air: who eats has both hands free, and nobody flies through the trunk.
func test_carry_fruit() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var t: Fruit = s.parts.fruit; var f: Feature = w.feature("fruit"); var c: Feature = w.feature("carry"); var a: Sim.P = s.players[1]; var bo := s.join(2, "Bo"); bo.fair = true; a.fair = true; s.rules.pranks = true
	t.hang = ["discernment", "shame", 1]; r.go.call(0.3); var hang: Vector3 = f._fruit.transform * f.HEART; var out := (Vector2(hang.x, hang.z) - t.at).normalized(); var along := out.orthogonal()
	var stand := func(friend: Vector2) -> void: p.pos = s.terrain.at(Vector2(hang.x, hang.z) + out * 1.8); p.vel = Vector3.ZERO; bo.pos = s.terrain.at(p.p2() - out * 1.0 + friend); r.go.call(0.8); var d: Vector3 = hang - (p.pos + Vector3.UP * 1.7); p.yaw = atan2(-d.x, -d.z); p.body_yaw = p.yaw; p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); r.go.call(0.1)
	p.first_person = true; p._in = 1.0
	# beside each other
	stand.call(along * 0.9); ok(p.target.get("use", "") == "bite", "a friend beside the tree is not in the way of the fruit: %s" % [p.target]); p.yaw += 0.7; r.go.call(0.1); var other: String = p.target.get("use", ""); p.yaw -= 1.4; r.go.call(0.1); ok("lift" in [other, p.target.get("use", "")], "look at them and it is them: %s, %s" % [other, p.target])
	# hands that are full
	stand.call(along * 0.9); c.take_up(2, "lift", Data.CARRY.pace); r.go.call(0.3); ok(bo.on == -1 and p.target.get("use", "") == "set_down" and not f._plate.visible, "with a friend on the shoulder E sets them down: %s" % [p.target]); c._put(p.pos + p.fwd().cross(Vector3.UP) * 1.2); r.go.call(0.4); ok(p.target.get("use", "") == "bite", "and then it is the fruit: %s" % [p.target])
	p.extra = 5; ok(f.aim(p.cam.global_position, -p.cam.global_basis.z).is_empty(), "nor with a stone in them"); p.extra = 0
	# caught while eating
	r.go.call(7.0); stand.call(along * 0.9); r.key.call(KEY_E, true); p.command("use"); r.go.call(1.0); ok(f._on and f.hold > 0.8, "eating: %.2f" % f.hold); s.request(2, "lift", [1]); r.go.call(0.1); ok(p.on == -2 and f.hold == 0.0 and not f._ring.visible and not f._plate.visible, "caught: over"); r.go.call(2.0); ok(t.eaten.is_empty() and f._fruit.visible, "and nothing is eaten up there")
	s.request(2, "throw", [a.pos, Vector3(0, 8, 0), 1]); r.go.call(0.4); ok(p.tumbling and f.hold == 0.0, "nor in the air with the key still down"); r.key.call(KEY_E, false); r.go.call(3.0); ok(p.hands() and t.eaten.is_empty(), "down again")
	# the trunk stops a flight
	var near := [INF]; for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0); p.fling(Vector3(-d.x * 11.0, 4.0, -d.y * 11.0), s.terrain.at(t.at + d * 6.0) + Vector3.UP * 1.4); r.go.call(1.6, func(): near[0] = minf(near[0], p.p2().distance_to(t.at)))
	ok(near[0] > 0.9 and near[0] < 2.0, "flung at the trunk from eight sides, no nearer than %.2f m" % near[0]); ok(p.grounded and not p.tumbling, "and each time down again")
	# in fig leaves on a shoulder, with a dye that outlives them
	var blue := Color("5f8fd0"); w.looks[2] = Look.dyed(Look.saint(3), blue); w.ents.dress(2); while not w.figs.dressed(): OS.delay_msec(5); w.figs._arrive()
	var fig: int = w.ents.people[2].fig; var R := Look.PARTS.keys().find(Look.ROBE); var had: int = w.figs._on[fig].parts[R]; t.curses.shame = 600.0; stand.call(along * 0.9); c.take_up(2, "lift", Data.CARRY.pace); r.go.call(0.4); ok(bo.on == -1 and w.figs._on[fig].parts[R] == w.figs._made.robe_leaves, "leaves up there as well"); w.looks[2] = Look.dyed(w.looks[2], Color("b06a90")); w.ents.dress(2); t.curses.clear(); r.go.call(0.4)
	ok(bo.on == -1 and w.figs._on[fig].parts[R] == had and Look.robe_of(w.figs.look_of(fig)) == Color("b06a90"), "the robe is back in the colour it took meanwhile")
	var sewn: Node = load("res://assets/models/wear/robe_leaves.glb").instantiate(); var of := []; for m: MeshInstance3D in sewn.find_children("*", "MeshInstance3D", true, false): for i in m.mesh.get_surface_count(): of.append(m.mesh.surface_get_material(i).resource_name)
	sewn.free(); ok(of.size() > 2 and not of.any(func(q): return Mats.DYE.has(q) and q != "skin"), "nothing on the leaves takes a dye: %s" % [of])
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
## Through a burrow the picture goes over the ground, over the mounds at both ends and whatever stands between them, and never cuts.
func test_burrow() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; p.weapon = 0
	var O := Vector2i(30, 42)
	for q in [["belt1", ""], ["belt2", ""], ["belt1", "smelter"], ["belt3", "smelter"]]:
		O.y += 8; for x in 16: if x <= 4 or x >= 9: r.put.call("tunnel" if x in [4, 9] else q[0], O + Vector2i(x, 0))
		if q[1]: r.put.call(q[1], O + Vector2i(5, -1))
		r.go.call(0.3)
		for eyes in [true, false]: for pitch in [-0.1, -0.5]:
			if f.drift: f._stand(Vector3.ZERO)
			p.first_person = eyes; p._in = float(eyes); p.dist = 4.4; p.pitch = pitch; p.yaw = -PI * 0.5; p.body_yaw = p.yaw; p.pos = s.terrain.at((Vector2(O) + Vector2(0.6, 0.5)) * 2.0) + Vector3.UP * 0.4; p.vel = Vector3.ZERO; r.go.call(0.6); f._into(true); r.go.call(0.3, Callable(), 1.0 / 60.0)
			var saw := {last = p.cam.global_position, most = 0.0, where = 0.0, low = INF, within = 0, deep = 0}; var mouth := (O.x + 4.5) * 2.0
			while f.drift and p.pos.x < mouth + 14.0:
				r.go.call(1.0 / 60.0, Callable(), 1.0 / 60.0); var c: Vector3 = p.cam.global_position; var d: float = c.distance_to(saw.last); saw.last = c; if d > saw.most: saw.most = d; saw.where = p.pos.x - mouth
				saw.low = minf(saw.low, c.y - s.terrain.height(c.x, c.z)); saw.within += int(p.surface(c, 0.0).size() > 2); saw.deep += int(f.drift != null and f.drift.under)
			var fast: float = Data.BUILDINGS[q[0]].speed * 20.0 / 60.0; var what := "%s%s, eyes %s, looking %.1f" % [q[0], " under a machine" if q[1] else "", eyes, pitch]
			ok(saw.deep > 5 and saw.most < fast + 0.4, "%s: %.2f m in a frame at %.1f m from the mouth" % [what, saw.most, saw.where]); ok(saw.low > 0.2 and saw.within == 0, "%s: %.2f m above the ground, %d frames inside something" % [what, saw.low, saw.within])
	_leave(r); r.w.queue_free(); await get_tree().process_frame
## Hands, shoulder, stream and Tower through the real client. The other one is a person of the host's own making.
func test_carry_ride() -> void:
	var s := Sim.new(5); Stage.rich(s, 9, false); s.trust = true; var a := s.join(1, "Asher"); var b := s.join(2, "Benjamin"); var C := Data.CARRY; Settings.temp = true
	# a stream of 8 tiles into a crate, one into a Tower, a mast
	var T := Vector2i(35, 35); for x in 8: s.fac.add("belt1", T + Vector2i(x, 0), 0); s.fac.add("belt1", T + Vector2i(x, 8), 0)
	s.fac.add("crate", T + Vector2i(8, 0), 0); var tower := s.fac.add("seller", T + Vector2i(8, 7), 0); var mast := s.fac.add("mast", T + Vector2i(-12, 0), 0)
	ok(tower != null and mast != null, "a place to try it"); var home := s.terrain.at(Vector2(T) * 2.0 + Vector2(6, 7)); a.pos = home; b.pos = home + Vector3(0, 0, -1.6); b.pos.y = s.terrain.height(b.pos.x, b.pos.z)
	Net.sim = s; Net.ready_peers = {}; var mute := [false]; var w := World.new(); add_child(w); w.set_process(false)
	var lost := []; s.emit = func(m, d, goal = 0):
		if not (goal in [0, 1] or goal < -1): return
		if mute[0]: lost.append([m, d])
		else: w._on(m, d)
	var hi := s.welcome(1); hi.you = 1; hi.pos = home; w.setup(hi); var p := w.player; var v := w.ents; var f: Feature = w.feature("carry"); var clock := [1.0, 0.0]
	var saw := {jump = 0.0, last = Vector3.INF, own = 0.0, was = Vector3.INF, cam = 0.0, eye = Vector3.INF}
	var go := func(sec: float) -> void:
		for i in roundi(sec / 0.02):
			clock[0] += 0.02; clock[1] += 0.02; b.stamp = clock[0]; if clock[1] >= 0.0999: clock[1] = 0.0; s.tick(); w._on("state", s.slow_state())
			if p.on == 0: a.pos = p.pos; a.yaw = p.body_yaw; a.anim = p.anim
			v.crowd(Wire.unpack_people(Wire.pack_people(s.player_snapshot()))); w._process(0.02); w.hud._frame(0.02)
			if v.people.has(2) and v.people[2].has("at"): var spot: Vector3 = v.people[2].at; if saw.last.is_finite(): saw.jump = maxf(saw.jump, spot.distance_to(saw.last)); saw.last = spot
			if saw.was.is_finite(): saw.own = maxf(saw.own, p.pos.distance_to(saw.was)); saw.was = p.pos
			if saw.eye.is_finite(): saw.cam = maxf(saw.cam, p.cam.global_position.distance_to(saw.eye))
			saw.eye = p.cam.global_position
	var press := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	var look := func(spot: Vector3) -> void: var d: Vector3 = spot - (p.pos + Vector3.UP * 1.7); p.yaw = atan2(-d.x, -d.z); p.body_yaw = p.yaw; p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.control = true; p.pos = home; await get_tree().process_frame; look.call(b.pos + Vector3.UP); go.call(0.5)
	ok(p.target.get("use", "") == "lift" and p.target.text == "Carry Benjamin" and p.target.by == "carry", "somebody to carry: %s" % [p.target]); p.yaw += 1.2; go.call(0.1); ok(p.target.get("use", "") != "lift", "only who you look at")
	var near_: bool = p.first_person; p.first_person = false; p.dist = 6.0; p.yaw -= 1.2; p.pitch = -0.1; go.call(1.0); ok(p.target.get("use", "") == "lift", "from behind as well"); p.yaw += 1.2; go.call(0.3); ok(p.target.get("use", "") != "lift", "but not to the side"); p.first_person = near_; go.call(1.0)
	look.call(b.pos + Vector3.UP); b.fair = false; go.call(0.2); ok(p.target.get("use", "") != "lift", "nor who has opted out"); b.fair = true; go.call(0.2)
	# up, seen in the same frame, though the host takes its time
	mute[0] = true; Net.sim = Sim.new(6); p.command("use"); ok(v.people[2].on == -1 and p.manner == Figures.CARRY and p.bound and p.pace == C.pace and f.busy(), "on your shoulder at once"); v.own(0.02); ok(v.people[2].at.y > p.pos.y + 1.2, "and drawn there")
	go.call(0.3); ok(v.people[2].on == -1, "while the host thinks"); go.call(0.5); ok(v.people[2].on == 0 and not p.bound and p.pace == 1.0 and p.manner == 0 and not f.busy(), "it says nothing: all back"); mute[0] = false; Net.sim = s; a.seq = Net.sent
	go.call(0.3); look.call(b.pos + Vector3.UP); go.call(0.1); p.command("use"); ok(b.on == -1, "asked and done"); go.call(0.2); ok(p.anim == Figures.CARRY and p.target.use == "set_down", "hands full"); ok(w.hud.prompt.visible and not w.hud.prompt_g.visible, "a prompt without a bar")
	p.set_build("belt1"); p.command("remove"); p.command("roll"); p.command("swap"); p._guard(true); ok(p.build == "" and not p.removing and p.dodge_t == 0.0 and not p.rmb, "no building, rolling or guarding"); p._guard(false)
	press.call(KEY_W, true); p.yaw = PI; var from := p.pos; go.call(0.2); from = p.pos; var worst := 0.0
	for i in 50: go.call(0.02); worst = maxf(worst, v.people[2].at.distance_to(v.seat_at(-1, 0, 2).origin))
	var ran := p.pos.distance_to(from); ok(ran > 1.5 and ran <= Player.WALK * C.pace + 0.05, "slowly: %.2f m in a second" % ran); ok(worst < 0.15, "never off the shoulder: %.3f" % worst); press.call(KEY_W, false); go.call(0.2)
	# down again
	p.command("use"); ok(b.on == 0 and b.pos.distance_to(p.pos) < 1.3 and v.people[2].on == 0 and not p.bound, "set down a step ahead"); b.anim = 0; go.call(0.3); look.call(b.pos + Vector3.UP); go.call(0.2); ok(p.target.get("use", "") != "lift", "and they rest"); go.call(6.0); look.call(b.pos + Vector3.UP); go.call(0.1); ok(p.target.get("use", "") == "lift", "for six seconds")
	# thrown: their own machine is a quarter of a second behind
	p.command("use"); go.call(0.3); saw.last = Vector3.INF; saw.jump = 0.0; p.yaw = PI; p.body_yaw = PI; go.call(0.1); p._press(); p._release(); ok(b.on == 0 and v.over.has(2) and v.over[2][3] == Figures.TUMBLE and p.act == 0 and not p.lmb, "off they go"); var at: Vector3 = b.pos; var fly: Vector3 = p.fwd() * C.throw.x + Vector3.UP * C.throw.y
	for i in 100:
		if i > 12: b.anim = Figures.TUMBLE; at += fly * 0.02; fly.y -= Player.G * 0.02; at.y = maxf(at.y, s.terrain.height(at.x, at.z)); if at.y <= s.terrain.height(at.x, at.z): fly = Vector3.ZERO; b.anim = 0
		b.pos = at; go.call(0.02)
	ok(saw.jump < 0.35, "nobody jumps: %.2f m in a frame" % saw.jump); ok(not v.over.has(2) and v.people[2].at.distance_to(b.pos) < 0.3 and v.people[2].at.distance_to(p.pos) > 4.0, "and lie where they fell")
	# carried yourself, by the host's word
	p.pos = home; b.pos = home + Vector3(1, 0, 0); b.anim = Figures.CARRY; go.call(1.0); p.weapon = 1; saw.cam = 0.0; s.request(2, "lift", [1]); ok(p.on == -2, "lifted"); go.call(0.3); ok(saw.cam < 0.6, "the view glides up there: %.2f m in a frame" % saw.cam); ok(p.anim == Figures.CARRIED and p.pos.y > b.pos.y + 1.2 and p.pos.distance_to(b.pos) < 1.8, "over their shoulder: %s" % (p.pos - b.pos)); ok(p.target.get("text", "") == "{jump} break free from Benjamin" and w.hud.prompt_g.visible, "told how to get off, and from whom: %s" % p.target.get("text", "")); b.name = "Ben{use}"; go.call(0.2); ok(p.target.get("text", "") == "{jump} break free from Benuse", "a name is no key: %s" % p.target.get("text", "")); b.name = "Benjamin"; go.call(0.1); ok(not p._afoot() and not p.hands(), "no hands")
	p.command("use"); p._press(); p._release(); ok(p.on == -2 and p.act == 0, "nothing else helps"); for i in 5: p.command("jump")
	ok(p.on == -2 and p.target.bar < 0.1, "five kicks"); go.call(0.02); ok(p.target.bar > 0.8, "the bar says how far"); p.command("jump"); ok(p.on == 0 and a.on == 0 and p.vel.y <= 0.0, "the sixth: free on both sides at once"); go.call(0.6); ok(p.grounded and p.anim & 31 != Figures.CARRIED and not f.busy(), "on your feet")
	go.call(6.2); p.pos = home; b.pos = home + Vector3(1, 0, 0); go.call(0.3); s.request(2, "lift", [1]); go.call(7.5); ok(p.on == -2, "held on"); go.call(0.9); ok(p.on == 0, "after eight seconds in any case"); go.call(6.2)
	# help: whoever has fallen lies there quietly
	p.pos = home; go.call(0.1); s.parts.carry.lift(b, a, true); go.call(0.3); ok(p.on == -2 and p.seat == Sim.HELPED and p.target.is_empty() and v.people[1].on == -2, "carried home, nothing to say"); for i in 8: p.command("jump")
	ok(p.on == -2, "nor to kick"); s.let_go(a, home); go.call(0.3); ok(p.on == 0, "set down"); b.pos = home + Vector3(0, 0, -1.2); b.anim = 0; b.dead = 5.0; ok(s.parts.carry.lift(a, b, true), "and the other way round"); go.call(0.3); ok(v.people[2].on == -1 and p.pace == C.help and p.manner == Figures.CARRY and p.target.get("use", "") == "set_down" and not v.people[2].at.is_equal_approx(b.pos), "a fallen friend on your own shoulder"); p._press(); p._release(); ok(b.on == -1, "never thrown"); p.command("use"); ok(b.on == 0, "but set down"); b.dead = 0.0; go.call(0.3)
	# thrown yourself, into the stream
	s.parts.carry.rest.clear(); s.parts.carry.row.clear(); b.pos = home + Vector3(1, 0, 0); go.call(0.3); s.request(2, "lift", [1]); go.call(0.3); ok(p.on == -2, "up again"); var stream := Vector2(T) * 2.0 + Vector2(3, 1); var to := s.terrain.at(stream); var start: Vector3 = p.pos; saw.was = Vector3.INF; saw.own = 0.0
	var t_ := 0.9; s.request(2, "throw", [start, Vector3((to.x - start.x) / t_, 7.0, (to.z - start.z) / t_)]); ok(p.tumbling and p.anim == 0 or p.manner == Figures.TUMBLE, "head over heels"); go.call(0.4); ok(p.tumbling and p.pos.y > start.y and f.busy(), "through the air"); go.call(1.0)
	ok(f.drift != null and p.manner == Figures.FLOAT and absf(p.pos.z - to.z) < 0.1, "down in the stream: %s" % [p.pos - to]); ok(saw.own < 0.6, "without a jump: %.2f" % saw.own); ok(v.middle(v.people[1]).y < p.pos.y + 0.2 and v.face(v.people[1]).distance_to(p.pos) < 1.0, "the light lies down too"); ok(p.target.get("text", "") == "{walk} stand up", "and how to get out"); var x0 := p.pos.x; go.call(1.0); ok(absf(p.pos.x - x0 - 4.0) < 0.3, "as fast as the water: %.2f" % (p.pos.x - x0))
	p.command("jump"); ok(f.drift == null and p.manner == 0 and not p.bound, "up"); go.call(0.5)
	# down by yourself, to the crate
	p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; p.vel = Vector3.ZERO; go.call(0.1); press.call(KEY_ALT, true); go.call(0.4); ok(f.drift == null, "kneeling is not lying yet"); go.call(0.3); ok(f.drift != null, "now it is"); press.call(KEY_ALT, false)
	saw.was = Vector3.INF; saw.own = 0.0; go.call(4.3); ok(f.drift == null and not s.parts.carry.gone.has(1) and p.pos.distance_to(to) > 8.0 and absf(p.pos.z - to.z) > 0.9, "a crate takes nobody: aside: %s" % [p.pos - to]); ok(saw.own < 0.6, "smoothly: %.2f" % saw.own)
	# turned underneath, through a burrow, and struck
	p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; go.call(0.1); f._into(true); go.call(0.4); while fposmod(p.pos.x, 2.0) > 0.12: go.call(0.02)
	var under: Factory.B = w.fac.at(Factory.tile(p.pos)); saw.was = p.pos; saw.own = 0.0; var steep := 0.0; w.fac.set_rot(under, 1)
	for i in 20: go.call(0.02); steep = maxf(steep, saw.own)
	ok(steep < 0.25, "a stream turned underneath takes you round, not across: %.2f m in a frame" % steep); w.fac.set_rot(under, 0); if f.drift: f._stand(Vector3.ZERO)
	for x in [2, 6]: var o: Factory.B = w.fac.at(T + Vector2i(x, 0)); w.gone(o.id, false, true); w.placed([900 + x, "tunnel", T + Vector2i(x, 0), 0, 50.0, "", ""], false)
	go.call(0.3); p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; go.call(0.1); f._into(true); var deep := 0; var eye := 9.0; saw.was = p.pos; saw.own = 0.0
	@warning_ignore("standalone_ternary")
	for i in 150: go.call(0.02); if f.drift and f.drift.under: deep += 1; ok(p.pos.y < s.terrain.height(p.pos.x, p.pos.z) - 2.0, "below") if deep == 5 else null; eye = minf(eye, p.cam.global_position.y - s.terrain.height(p.cam.global_position.x, p.cam.global_position.z)) if deep > 5 else eye
	ok(deep > 34 and deep < 46 and eye > 0.2, "under the ground for %d frames, the camera never: %.2f" % [deep, eye]); ok(p.pos.y > s.terrain.height(p.pos.x, p.pos.z) - 0.1, "and up again"); ok(saw.own < 1.2, "down and up again without a jump: %.2f m in a frame" % saw.own)
	if f.drift: f._stand(Vector3.ZERO)
	go.call(1.0); p.pos = s.terrain.at(Vector2(T) * 2.0 + Vector2(5, 17)) + Vector3.UP * 0.4; go.call(0.1); f._into(true); go.call(0.2); ok(f.drift != null, "in the other one"); w._on("hurt", [5.0, Vector2.ZERO]); go.call(0.04); ok(f.drift == null and not p.bound, "a blow ends it"); go.call(0.5)
	# sold
	p.pos = s.terrain.at(Vector2(T) * 2.0 + Vector2(11, 17)) + Vector3.UP * 0.4; go.call(0.1); f._into(true); var had := s.credits; go.call(3.0); ok(s.credits == had + C.silver and s.parts.carry.gone.has(1) and v.over.get(1, [0]) == [] and p.focus.is_finite() and p.focus.y > s.terrain.height(p.focus.x, p.focus.z) + 8.0, "sold, and gone from sight"); w.aura._process(0.0); ok(w.aura.multimesh.visible_instance_count == 2, "their light with them"); ok(f.busy() and p.target.is_empty(), "hands off")
	go.call(1.6); ok(not v.over.has(1) and not s.parts.carry.gone.has(1) and p.tumbling and p.pos.y > s.terrain.height(p.pos.x, p.pos.z) + 5.0, "out of the sky"); go.call(4.0); ok(p.grounded and not p.bound and p.hands() and p.p2().distance_to(mast.center()) < 9.0 and s.fac.at(Factory.tile(p.pos)) == null and s.players[1].hp == Data.PLAYER_HP, "beside the mast, unhurt: %s" % (p.p2() - mast.center()))
	p.pos = s.terrain.at(Vector2(T) * 2.0 + Vector2(11, 17)) + Vector3.UP * 0.4; go.call(0.1); had = s.credits; f._into(true); go.call(3.4); ok(s.credits == had and f.drift == null and not v.over.has(1), "not twice in two minutes: spat out"); go.call(1.0); ok(p.hands(), "free")
	# whom you look at from behind: not who stands beside you while you look at a machine, and a vehicle goes first
	if f.drift: f._stand(Vector3.ZERO)
	var flat := func(at_: Vector3) -> Vector3: at_.y = s.terrain.height(at_.x, at_.z); return at_
	var lone := func() -> void: s.let_go(b); p.unbind(); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); f.rest.clear(); s.parts.carry.chain.clear(); f.chain.clear(); p.vel = Vector3.ZERO; b.anim = 0; b.stamp = clock[0]
	var works := s.fac.add("smelter", T + Vector2i(2, -4), 0); w.placed([works.id, works.type, works.pos, works.rot, works.hp, "", ""], false); lone.call(); p.pos = flat.call(Vector3(works.center().x, 0, works.center().y + 4.2)); p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.2; p.dist = 4.4; p.weapon = 0
	for third in [true, false]:
		p.first_person = not third
		for o: Vector2 in [Vector2(30, 0), Vector2(1.0, 0), Vector2(-1.0, 0), Vector2(1.3, 0), Vector2(0, 1.5), Vector2(0.5, 1.8), Vector2(0, 2.0), Vector2(-0.9, -0.5)]:
			b.pos = flat.call(p.pos + Vector3(o.x, 0, o.y)); go.call(0.8); ok(p.target.get("use", "") == "panel", "%s, a friend at %s: the machine you look at, not %s" % ["from behind" if third else "through your eyes", o, p.target.get("text", "")])
	p.first_person = false; var side: Vector3 = (p.cam.global_position - p.pos).slide(Vector3.UP); go.call(0.8); side = Vector3((p.cam.global_position - p.pos).x, 0, 0); b.pos = flat.call(p.pos + side + Vector3(0, 0, -1.4)); go.call(0.5); ok(p.target.get("use", "") == "lift", "the crosshair on the friend: the friend, %s" % [p.target.get("text", "")])
	v.view[77] = {id = 77, kind = "harvester", sub = "", driver = 0, state = "", x = 0.0, pos = p.p2() + Vector2(6, 0)}; p._aim(); ok(p.target.get("use", "") == "enter" and p.target.id == 77, "a harvester within reach goes first"); v.view[77].pos = p.p2() + Vector2(20, 0); p._aim(); ok(p.target.get("use", "") == "lift", "not one far away"); v.view.erase(77)
	p.yaw = PI; p.body_yaw = PI; p.pitch = -0.1; b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); go.call(0.8); ok(p.target.get("use", "") == "lift", "straight ahead of the body, with nothing else there"); p.first_person = true
	# both hands full: the pick is out of them, and one text is enough
	lone.call(); p.pos = home; p.yaw = 0.0; p.body_yaw = 0.0; b.pos = flat.call(home + Vector3(0, 0, -1.4)); go.call(0.5); p.weapon = 2; p._press(); go.call(0.4); ok(p.lmb, "digging"); f.take_up(2, "lift", C.pace); ok(b.on == -1 and not p.lmb, "nothing stays pressed"); var dug: float = p.mine_t; go.call(0.4); ok(p.mine_t <= dug and p.anim & 31 == Figures.CARRY, "no digging with full hands"); p._release(); p.weapon = 0
	w.hud._hint(); ok(w.hud.hint.text == "{hit} throw" and p.target.text == "Set down", "said once: %s" % w.hud.hint.text); s.let_go(b); go.call(0.8); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); b.dead = 5.0; s.parts.carry.lift(a, b, true); go.call(0.3); w.hud._hint(); ok(w.hud.hint.text == "", "nothing twice for the fallen: %s" % w.hud.hint.text); s.let_go(b); b.dead = 0.0; go.call(0.3)
	# below nobody gets at you and nothing brings you up before the far end
	b.pos = home + Vector3(30, 0, 0)
	for how in ["jump", "blow", "enemy"]:
		lone.call(); p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; go.call(0.1); f._into(true); for i in 100: go.call(0.02); if f.drift == null or f.drift.under: break
		go.call(0.2); ok(f.drift != null and f.drift.under, "below"); var life: float = w.my_stat()[2]
		match how:
			"jump": p.command("jump")
			"blow": w._on("hurt", [5.0, Vector2.ZERO])
			"enemy": w._struck([5.0, p.p2() + Vector2(1, 0), true, 0, 0.0])
		go.call(0.04); ok(f.drift != null and f.drift.under and p.pos.y < s.terrain.height(p.pos.x, p.pos.z) - 2.0, "still below: " + how); ok(how != "enemy" or w.my_stat()[2] == life, "and unhurt"); for i in 100: go.call(0.02); if f.drift == null or not f.drift.under: break
		ok(p.p2().distance_to(w.fac.at(T + Vector2i(6, 0)).center()) < 1.2, "up at the far end: %s" % how); go.call(0.2); if f.drift: f._stand(Vector3.ZERO)
	# thrown on a bad line. Their own machine flies `late` seconds behind yours: nobody goes backwards, nobody jumps
	var hurl := func(late: float, walk: bool, how := "") -> Dictionary:
		lone.call(); p.first_person = true; p.pos = flat.call(home + Vector3(0, 0, 14)); p.yaw = PI; p.body_yaw = PI; b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); go.call(0.8); f.take_up(2, "lift", C.pace); go.call(0.5); if walk: press.call(KEY_W, true); go.call(0.6)
		var going := Vector3(p.vel.x, 0, p.vel.z); if how == "loose": mute[0] = true; s.parts.carry._loose(b); mute[0] = false   # free a moment before the throw arrives
		if how == "struck": mute[0] = true; lost.clear(); s.take_hit(b, 1.0, Vector2.ZERO, true, "")
		p._press(); p._release(); mute[0] = false; var from_ := b.pos; var r := {on = b.on, back = 0.0, step = 0.0, up = 0.0, slow = 0.0}; var q: Vector3 = b.pos; var z0 := q.z; var go_: Vector3 = p.fwd() * C.throw.x + Vector3.UP * C.throw.y + going; var far := 0.0; var was: Vector3 = v.people[2].at; r.most = Vector2(go_.x, go_.z).length() * 0.02
		for i in 170:
			if i * 0.02 < late: b.anim = Figures.CARRIED; b.pos = q - going * (late - i * 0.02)   # there you still carry them, and have not come as far
			else:
				b.anim = Figures.TUMBLE; go_.y -= Player.G * 0.02; if how == "hit" and q.z - z0 > 4.0: go_ = Vector3(0, go_.y, 0)
				q += go_ * 0.02; var g: float = s.terrain.height(q.x, q.z); if q.y <= g: q.y = g; go_ = Vector3.ZERO; b.anim = 0
				b.pos = q
			if how == "caught" and i == 40: s.hold(b, -1, 0)
			if how == "dead" and i == 25: b.dead = 5.0
			if b.dead: go_ = Vector3(0, go_.y, 0); b.anim = 0
			if how in ["loose", "struck"]: q = from_; b.pos = q; b.anim = 0; if i == roundi(late * 50.0): for l in [["loose", [2]]] if how == "loose" else lost.filter(func(l): return l[0] == "missed"): w._on(l[0], l[1])
			go.call(0.02); var now_: Vector3 = v.people[2].at; far = maxf(far, now_.z); r.far = far - z0; if v.over.has(2): r.until = i * 0.02
			r.back = maxf(r.back, far - now_.z); r.step = maxf(r.step, Vector2(now_.x - was.x, now_.z - was.z).length()); r.up = maxf(r.up, absf(now_.y - was.y)); was = now_
		if walk: press.call(KEY_W, false)
		r.off = was.distance_to(q); r.over = v.over.has(2); r.way = was.z - z0; return r
	for late in [0.1, 0.2, 0.3, 0.4, 0.5]:
		for walk in [false, true]:
			var r: Dictionary = hurl.call(late, walk); ok(r.on == 0 and r.way > 6.0, "a throw, %.1f m" % r.way); ok(r.back < 0.05, "%.1f s late, walking %s: %.2f m backwards" % [late, walk, r.back]); ok(r.step < r.most + 0.03 and r.up < 0.35, "no jump: %.2f m of %.2f in a frame, %.2f up or down" % [r.step, r.most, r.up]); ok(not r.over and r.off < 0.1, "and their own again: %.2f m off" % r.off)
	var hit: Dictionary = hurl.call(0.2, false, "hit"); ok(hit.step < 0.32 and not hit.over and hit.off < 0.1, "they ran into something you do not see: over to them, %.2f m in a frame, %.2f off" % [hit.step, hit.off]); hurl.call(0.2, false, "caught"); ok(b.on == -1 and not v.over.has(2) and v.people[2].at.distance_to(v.seat_at(-1, 0, 2).origin) < 0.2, "caught again: on the shoulder"); s.let_go(b); go.call(0.5)
	for how in ["loose", "struck"]: hit = hurl.call(0.2, false, how); ok(hit.on == 0 and hit.far < 5.0 and hit.until < 0.8 and hit.off < 0.1 and hit.step < 0.45, "the host says they were free already (%s): back at once, not at the end: %.1f m away, %.1f s, %.2f m in a frame" % [how, hit.far, hit.until, hit.step])
	ok(f.rest.get(2, 0.0) <= f._now, "a blow is no rest")
	# one prank, however often they are caught: nobody is offered whom the host would refuse
	lone.call(); p.first_person = true; p.pos = flat.call(home + Vector3(0, 0, 14)); p.yaw = PI; p.body_yaw = PI; var toss := func() -> void: f.take_up(2, "lift", C.pace); go.call(0.3); p._press(); p._release(); b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); b.anim = 0
	var offered := func() -> bool: go.call(0.1); return p.target.get("use", "") == "lift"
	b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); go.call(0.5); toss.call(); go.call(3.4); ok(offered.call(), "caught"); toss.call(); go.call(3.5); ok(offered.call(), "7.7 s after the first lift"); go.call(0.5); ok(not offered.call(), "8 s: nobody any more"); f.chain.clear(); go.call(0.6); ok(not offered.call(), "nor for whoever joins now"); go.call(0.7); ok(not offered.call(), "5.7 s after the throw"); go.call(0.6); ok(offered.call(), "and again")
	toss.call(); go.call(3.4); ok(offered.call(), "caught once more"); f.take_up(2, "lift", C.pace); go.call(0.3); p.command("use"); ok(b.on == 0, "set down"); go.call(0.5); ok(not offered.call(), "the second rest"); go.call(10.8); ok(not offered.call(), "lasts longer"); go.call(1.0); ok(offered.call(), "twelve seconds")
	# and in their hands yourself: the bar goes on where it was
	lone.call(); s.parts.carry.chain.clear(); p.pos = home; b.pos = flat.call(home + Vector3(1, 0, 0)); go.call(0.5); s.request(2, "lift", [1]); go.call(2.0); for i in 2: p.command("jump")
	go.call(0.1); s.request(2, "throw", [p.pos, Vector3(0, 5, 0), 1]); go.call(2.0); p.pos = flat.call(home + Vector3(0, 0, 0.5)); go.call(0.2); s.request(2, "lift", [1]); go.call(0.1); ok(p.on == -2 and absf(p.target.bar - 4.4 / 8.0) < 0.04, "4.4 s are over: %.2f" % p.target.get("bar", 0.0))
	for i in 3: p.command("jump")
	ok(p.on == -2, "five kicks in two holds"); go.call(0.02); ok(p.target.bar > 0.8, "seen: %.2f" % p.target.get("bar", 0.0)); p.command("jump"); ok(p.on == 0 and a.on == 0, "the sixth"); go.call(6.4)
	p.pos = home; b.pos = flat.call(home + Vector3(1, 0, 0)); go.call(0.3); s.request(2, "lift", [1]); go.call(0.1); ok(p.on == -2 and p.target.bar < 0.05, "and anew after the rest: %.2f" % p.target.get("bar", 1.0)); s.let_go(a, home); go.call(0.3)
	for late in [0.1, 0.3]: hit = hurl.call(late, false, "dead"); ok(hit.step < 0.45 and hit.up < 0.45 and hit.off < 0.1 and v.people[2].act == Figures.DEAD, "whoever falls in the air: %.1f s late, %.2f m in a frame, %.2f up or down" % [late, hit.step, hit.up]); b.dead = 0.0
	# against the wall of a house, on both machines
	@warning_ignore("standalone_ternary")
	lone.call(); var post := Factory.tile(home + Vector3(0, 0, 17)); for x in range(-2, 3): var o := s.fac.add("panel", post + Vector2i(x, 0), 1); ok(o != null, "a wall") if x == 0 else null; if o: w.placed([o.id, o.type, o.pos, o.rot, o.hp, "", ""], false)
	p.pos = flat.call(home + Vector3(0, 0, 14)); p.yaw = PI; p.body_yaw = PI; b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); go.call(0.5); f.take_up(2, "lift", C.pace); go.call(0.3); p._press(); p._release(); var deepest := 0.0; for i in 40: go.call(0.02); deepest = maxf(deepest, v.people[2].at.z)
	ok(b.on == 0 and deepest < post.y * 2.0 and deepest > p.pos.z, "a house wall stops them: %.2f m before it" % (post.y * 2.0 - deepest)); go.call(2.5)
	# nobody stays hidden
	for how in ["thrown", "dead", "vehicle", "left", "nothing"]:
		w._on("sold", [2, "Asher", tower.id]); ok(v.over.get(2, [0]) == [], "gone"); go.call(0.1)
		match how:
			"thrown": w._on("thrown", [2, 0, home, Vector3.ZERO])
			"dead": b.dead = 5.0
			"vehicle": b.vehicle = 99
			"left": s.parts.carry.left(b); s.players.erase(2)
			"nothing": go.call(4.2)
		go.call(0.1); ok(not v.over.has(2) and f.gone.is_empty(), "seen again: " + how); b.dead = 0.0; b.vehicle = 0; if how == "left": s.players[2] = b; go.call(0.1)
	@warning_ignore("standalone_ternary")
	ok(v.people.has(2) and not v.over.has(2), "and back"); f._into(false) if f._wet(p.pos) else null; p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; go.call(0.1); f._into(true); ok(f.drift != null, "once more"); p.fall(); go.call(0.1); ok(f.drift == null and p.manner == 0 and not p.guide.is_valid(), "whoever falls floats no further"); p.dead = false
	Net.sim = null; s.emit = func(_m, _d, _p = 0): pass
	w.queue_free(); await get_tree().process_frame
## Hold over a colour, let go, and the robe takes it. Anything that comes between ends it and nothing happens.
class Page_:
	func on_build(_t: String) -> void: pass
func test_dye_ride() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var had = Settings.profile.look; var s := Sim.new(5); Net.sim = s; var a := s.join(1, "A"); s.join(2, "B"); var told := []; s.emit = func(m, row, _to = 0): if m == "look": told.append(row[1])
	var w := World.new(); w.terrain = s.terrain; w.fac = s.fac; w.hud = Page_.new(); w.ents.w = w; w.player.w = w; add_child(w.player); add_child(w.fx); var p := w.player; w.my_id = 1
	var at := s.terrain.at(Vector2(4, 60)); p.pos = at; var cam := p.cam; w.ents.people = {1: {fig = -1, pos = at, at = at}, 2: {fig = -1, pos = Vector3(0, 900, 0)}}
	var f: Feature = load(World.FEATURES.dye).new(); f.id = "dye"; f.w = w; w.features.dye = f; add_child(f); Settings.profile.look = Look.to_text(Look.saint(1)); var plain := World.mine(); ok(not f.eye.sees() and f.eye.render_target_update_mode == SubViewport.UPDATE_DISABLED, "no picture without a screen")
	@warning_ignore("integer_division")
	for q: Vector2i in [Vector2i(960, 540), Vector2i(1600, 900), Vector2i(2561, 1439)]: f.eye.fit(q); ok(f.eye._pic.size == Vector2(q) and f.eye._pic.position == -Vector2((q - Vector2i(9, 9)) / 2), "one to one in a window of %s" % q)
	var look := func(to: Vector3) -> void: cam.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.6).looking_at(to)
	var key := func(down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = KEY_U; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	var frames := func(times: int) -> void: for i in times: p._features(); f.step(0.05)
	var hold := func(times := 5) -> void: key.call(true); p.command("dye"); frames.call(times)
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
	key.call(true); p.command("dye"); var count: int = f._asked + 1; f._seen(px, count - 1); ok(not f.known, "an answer from the time before"); f._seen(px, count + 1); ok(f.colour == Color("f4a592"), "its own"); f._seen(PackedByteArray(), count); ok(f.colour == Color("f4a592"), "an older one overtaken"); f._end(); f._seen(px, count + 9); ok(not f.known, "nobody asks any more"); key.call(false); p._kept.clear()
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

## Key 4 and the swap, a blow at a friend and at a raider as you see it yourself, and a blow the host would refuse shows nothing.
func test_jawbone_ride() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("jawbone"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true; p.yaw = 0.0; p.pitch = 0.0; s.raid_t = 1e9; s.storm_t = 1e9
	var said := []; var sent := []; s.emit = func(m, d, to = 0): said.append([m, d, to]); sent.append(m); if to in [0, 1] or to < -1: w._on(m, d)
	var tap := func(k: Key) -> void: r.key.call(k, true); r.key.call(k, false)
	var toasts := func() -> int: return w.hud.toasts.get_child_count()
	s.techs.erase("blade2"); s.gear = {}; r.go.call(0.2); var before: int = toasts.call(); tap.call(KEY_4); ok(p.weapon == 0 and toasts.call() == before, "nobody has heard of a jawbone yet"); s.techs.blade2 = true; r.go.call(0.2); tap.call(KEY_4); ok(p.weapon == 0 and w.hud.toasts.get_child(-1).find_children("*", "Label", true, false)[0].text.begins_with("Make a jawbone"), "it is made first")
	for k in 3: p.command("swap"); ok(p.weapon == (k + 1) % 3, "without one the swap knows three: %d" % p.weapon)
	s.gear = {Asher = ["jawbone"]}; r.go.call(0.2); p.weapon = 0; w.hud._hint(); ok(w.hud.hint.text.contains("{jawbone} jawbone"), "the row says the key: %s" % w.hud.hint.text); tap.call(KEY_4); ok(p.weapon == Figures.JAWBONE and p.tool() == Figures.JAWBONE and w.busy() == f, "in hand"); w.hud._hint(); ok(w.hud.hint.text.contains("swing") and not w.hud.hint.text.contains("{jawbone}"), "and what it does: %s" % w.hud.hint.text)
	var l := []; for k in 4: p.command("swap"); l.append(p.weapon)
	ok(l == [0, 1, 2, Figures.JAWBONE], "the swap goes through all four: %s" % [l])
	# a friend. bo stands still for the host: his machine says nothing here
	bo.pos = w.terrain.at(p.p2() + Vector2(0, -2.2)); r.go.call(0.3); said.clear(); p._press(); ok(p.act == Figures.SMITE, "a swing"); r.go.call(0.2); ok(s.parts.jawbone._open.is_empty() and p.anim == Figures.SMITE | Figures.JAWBONE << 5, "which takes its time"); p._release(); r.go.call(0.15); ok(s.parts.jawbone._open.has(2) and said.any(func(m): return m[0] == "smitten" and m[2] == 2) and f.rest.get(2, 0.0) > f._now, "and meets him"); r.go.call(0.4); ok(p.act == 0, "it ends")
	s.parts.jawbone._open.clear(); s.parts.carry.chain.clear(); f._struck.clear(); r.go.call(0.3); ok(f._rests(2), "the host says he rests"); p._press(); r.go.call(0.35); p._release(); ok(s.parts.jawbone._open.is_empty() and f._struck.is_empty(), "so a blow at him shows nothing"); r.go.call(0.4)
	s.parts.jawbone._rest.clear(); bo.fair = false; r.go.call(0.3); p._press(); r.go.call(0.35); p._release(); ok(f._struck.is_empty(), "nor at whoever wants no pranks"); r.go.call(0.4); bo.fair = true
	bo.pos = w.terrain.at(p.p2() + Vector2(0, 2.0)); r.go.call(0.4); p._press(); r.go.call(0.35); p._release(); ok(f._struck.is_empty(), "nor behind you"); r.go.call(0.4)
	bo.pos = w.terrain.at(p.p2() + Vector2(0, -2.0)); s.parts.carry.rest[2] = s.time + 5.0; r.go.call(0.6); p._press(); r.go.call(0.35); p._release(); ok(f._struck.is_empty(), "nor while the prank with a friend's shoulder rests"); r.go.call(0.4); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); bo.pos = w.terrain.at(Vector2(110, 77)); r.go.call(0.6)
	p._press(); r.go.call(1.4); ok(s.time - s.parts.jawbone._swung[1] < 0.5, "held it swings on"); p._release(); r.go.call(0.6); var t: float = s.parts.jawbone._swung[1]; r.go.call(0.8); ok(s.parts.jawbone._swung[1] == t, "until you let go")
	# a raider: off at once, in a curve, and where the host has them in the end
	var e := s.spawn("enemy", p.p2() + Vector2(0, -2.4), "raider"); var see := func(sec: float, each := Callable()) -> void: r.go.call(sec, func(): w.ents.snapshot(s.time, s.ent_snapshot(), 0, 1); if each: each.call())
	see.call(0.3); e.hp = 60.0; e.maxhp = 60.0; e.cd = 9.0; var v: Dictionary = w.ents.view.get(e.id, {}); ok(not v.is_empty(), "a raider is seen"); var from: Vector2 = v.pos; p._press(); var high := [0.0]; var modes := {}
	see.call(0.30); p._release(); ok(v.state == "thrown" and v.has("toss"), "struck, and in the air at once: %s" % v.state); see.call(0.45, func(): var y: float = w.figs.nat.joint(v.fig, 0).origin.y - w.terrain.height(v.pos.x, v.pos.y); high[0] = maxf(high[0], y); modes[v.state] = 1)
	ok(high[0] > 1.8 and v.pos.distance_to(from) > 6.0, "in a curve, %.1f m up and %.1f m away" % [high[0], v.pos.distance_to(from)]); see.call(0.5); ok(not v.has("toss") and v.pos.distance_to(e.pos) < 1.5, "and lands where the host has them: %.2f m" % v.pos.distance_to(e.pos)); see.call(0.8); ok(not v.has("slip"), "the picture catches up")
	e.pos = p.p2() + Vector2(0, -2.0); e.hp = 1.0; see.call(0.5); p._press(); see.call(0.3); p._release(); ok(not w.ents.view.has(e.id) and not s.ents.has(e.id), "the last blow is seen at once: %s %s %s %s" % [w.ents.view.has(e.id), s.ents.has(e.id), e.pos - p.p2(), e.hp]); see.call(0.5)
	# a raider somebody else struck: every machine but his hears of it late, and shows all of it as late: up and away in the same moment. And your own blow over a slow
	# line: the host throws them when you have long seen them land. They lie there until then, and do not go back to fly a second time
	s.gear.Bo = ["jawbone"]
	for own in [false, true]:
		bo.pos = w.terrain.at(p.p2() + Vector2(6, -4)); e = s.spawn("enemy", bo.p2() + Vector2(0, -2.4), "raider"); e.hp = 900.0; e.maxhp = 900.0; e.cd = 99.0; e.home = 0; see.call(1.0); bo.pos = w.terrain.at(e.pos + Vector2(0, 2.4)); v = w.ents.view[e.id]; var o := {last = v.pos, start = v.pos, slid = 0.0, back = 0.0, flights = 0, air = false}
		var watch := func() -> void:
			var way: float = o.last.y - v.pos.y; var air: bool = w.figs.nat.joint(v.fig, 0).origin.y - w.terrain.height(v.pos.x, v.pos.y) > 1.15; o.last = v.pos
			if o.flights == 0 and not air: o.slid += way
			elif v.has("toss"): o.back += maxf(0.0, -way)   # once they stand they may well walk home
			if air and not o.air: o.flights += 1
			o.air = air
		if own: w.ents.toss(v, v.pos + Vector2(0, -Data.JAWBONE.throw)); see.call(0.5, watch)
		s.request(2, "smite", [0.0, [], [e.id]]); ok(e.state == "thrown", "the host throws them"); see.call(1.0, watch)
		ok(o.flights == 1 and o.slid < 0.9 and o.back < 0.05 and v.pos.distance_to(e.pos) < 0.6, "%s: %d flight, slid %.1f m before it, %.2f m back in the air, %.2f m off at the end" % ["your own blow over a slow line" if own else "somebody else's blow", o.flights, o.slid, o.back, v.pos.distance_to(e.pos)]); s.ents.erase(e.id); s.parts.jawbone._swung.clear(); see.call(0.3)
	# struck again before they are down, or as they land: another flight, never a glide on their feet. A second throw is the same state as the first.
	# [what, [who, seconds after the one before] ...]. "seen": your own blow as you see it, before the host has heard of it. 0: by hand, 0.28 s after the click
	var cy := s.join(3, "Cy"); s.gear.Cy = ["jawbone"]; p.weapon = Figures.JAWBONE
	for q in [["Bo, then Cy, seen by you", 2, [2, 0.0], [3, 0.25]], ["Bo, then Cy at once", 2, [2, 0.0], [3, 0.1]], ["you, then Bo as they land", 2, [0, 0.0], [2, 0.6]], ["Bo, then you, 250 ms away", 3, ["seen", 0.0], [2, 0.15], [3, 0.35]], ["Bo, then you in the middle of it", 2, [2, 0.0], [0, 0.3]]]:
		e = s.spawn("enemy", p.p2() + Vector2(0, -2.4), "raider"); e.hp = 900.0; e.maxhp = 900.0; e.cd = 99.0; e.home = 0; see.call(0.4); e.pos = p.p2() + Vector2(0, -2.4); bo.pos = w.terrain.at(p.p2() + Vector2(0.5, 0)); cy.pos = bo.pos; see.call(0.4); v = w.ents.view[e.id]; var o := {last = v.pos, glide = 0.0, flights = 0, air = false, leap = 0.0}
		var watch := func() -> void:
			var step: float = v.pos.distance_to(o.last); var air: bool = w.figs.nat.joint(v.fig, 0).origin.y - w.terrain.height(v.pos.x, v.pos.y) > 1.15; o.last = v.pos; o.leap = maxf(o.leap, step)
			if not air and step > 0.2: o.glide += step
			if air and not o.air: o.flights += 1
			o.air = air
		for z: Array in q.slice(2):
			if z[1] > 0.0: see.call(z[1], watch)
			if z[0] is String: w.ents.toss(v, v.pos + Vector2(0, -Data.JAWBONE.throw))
			elif z[0] == 0: p._press(); see.call(0.3, watch); p._release()
			else: s.request(z[0], "smite", [0.0, [], [e.id]])
		see.call(1.3, watch); ok(o.glide < 0.8 * o.flights and o.flights <= q[1] and o.leap < 1.5 and v.pos.distance_to(e.pos) < 0.6, "%s: %d flights, %.1f m on their feet, %.2f m at most in a picture, %.2f m off at the end" % [q[0], o.flights, o.glide, o.leap, v.pos.distance_to(e.pos)]); s.ents.erase(e.id); s.parts.jawbone._swung.clear(); see.call(0.5)
	s.leave(3)
	# hands that are full
	p.extra = Figures.TABLETS; ok(not f.busy() and p.tool() == Figures.TABLETS, "a stone in the hands hides it"); p.extra = 0; bo.pos = w.terrain.at(p.p2() + Vector2(0, -1.4)); r.go.call(0.6); ok(p.target.get("use", "") == "lift", "a jawbone leaves the shoulder free: %s" % p.target); p._use(); r.go.call(0.4); ok(p.anim == Figures.CARRY and w.busy() == w.feature("carry"), "whom you carry comes first"); p._use(); r.go.call(0.5); ok(p.tool() == Figures.JAWBONE and w.busy() == f, "and then it is back in the hand")
	p.set_build("belt1"); ok(not f.busy() and p.tool() == Figures.LAMP, "a plan puts it away"); p.set_build(""); _leave(r); w.queue_free(); await get_tree().process_frame

## Against you: you fly, are told who it was, and the one who struck flies instead if you raise the blade in time.
func test_smitten() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("jawbone"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true; p.yaw = 0.0; s.raid_t = 1e9; s.storm_t = 1e9; s.gear = {Bo = ["jawbone"]}
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to]); if to in [0, 1] or to < -1: w._on(m, d)
	var to_bo := func(m: String) -> Array: return said.filter(func(q): return q[0] == m and q[2] == 2)
	bo.pos = w.terrain.at(p.p2() + Vector2(0, -2)); bo.yaw = PI; r.go.call(0.4); var from := p.pos; s.request(2, "smite", [PI, [1], []]); ok(p.tumbling and p.vel.y > 5.0, "off you go"); r.go.call(0.1); ok(p.target.get("text", "") == "Bo smote you", "and you know at once who it was: %s" % p.target); ok(p.anim & 31 == Figures.TUMBLE, "head over heels"); p.command("jump"); p._press(); ok(p.tumbling, "nothing to be done about it"); p._release()
	r.go.call(1.6); ok(not p.tumbling and p.pos.distance_to(from) > 8.0 and not p.target.has("text"), "%.1f m, and it is over" % p.pos.distance_to(from)); ok(said.any(func(q): return q[0] == "toast" and q[1][0] == "Bo smote Asher with the jawbone of an ass."), "everybody reads it"); ok(w.my_stat()[2] == 100.0, "it did not hurt")
	r.go.call(5.0); bo.pos = w.terrain.at(p.p2() + Vector2(0, -2)); p.yaw = 0.0; p.weapon = 1; r.go.call(0.4); said.clear(); p.rmb = true; r.go.call(0.1); s.request(2, "smite", [PI, [1], []]); ok(not p.tumbling, "the blade was up"); r.go.call(0.1); var back: Array = to_bo.call("smitten"); ok(back.size() == 1 and back[0][1][3] == true, "so Bo flies: %s" % [back]); p.rmb = false
	# on something by the time it arrives: no flight, no word
	s.parts.jawbone._rest.clear(); s.parts.jawbone._swung.clear(); s.parts.carry.chain.clear(); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); r.go.call(1.5); said.clear(); p.vehicle = 99; f.on("smitten", [2, bo.p2(), Vector3(0, 8, 14), false]); p.vehicle = 0; ok(not p.tumbling and said.is_empty(), "at a wheel nothing happens and nothing is said")
	f.on("smitten", [2, bo.p2(), Vector3(0, 8, 14), true]); r.go.call(0.1); ok(p.tumbling and p.target.get("text", "") == "Bo turned it upon you", "your own blow, turned: %s" % p.target); r.go.call(2.0)
	w._fx("smite", bo.pos, 1); w._fx("smite", bo.pos, 2); _leave(r); w.queue_free(); await get_tree().process_frame

## Bells: pressed at the carpenter's shop, pinned from behind on broken steps, heard and seen. Whoever wears them is not told.
func test_bells_hands() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("bells"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true; p.yaw = 0.0; s.raid_t = 1e9; s.storm_t = 1e9; bo.pos = w.terrain.at(p.p2() + Vector2(0, -8))
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to]); if to in [0, 1] or to < -1: w._on(m, d)
	r.put.call("workshop", Factory.tile(p.pos) + Vector2i(1, 0)); r.go.call(0.3); Armoury.page = 1; w.hud.open("workshop"); for i in 20: w.hud._frame(0.05)
	var press: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Press" and b.is_visible_in_tree()); ok(press.size() == 1, "one card to press them: %d" % press.size()); if press: press[0].pressed.emit()
	r.go.call(0.3); for i in 3: w.hud._frame(0.05)
	ok(f.n == 3 and s.parts.bells.have.get(1, 0) == 3, "three of them: %d, %s" % [f.n, s.parts.bells.have]); ok(w.hud.win.find_children("*", "Label", true, false).any(func(q): return q.text == "3 bells" and q.is_visible_in_tree()), "and the card says so"); w.hud.close(); p.control = true
	bo.pos = w.terrain.at(p.p2() + Vector2(0, -1.3)); bo.yaw = 0.0; r.go.call(0.6); ok(p.target.get("use", "") == "lift", "upright you only carry him: %s" % p.target); r.key.call(KEY_C, true); r.go.call(0.2); ok(p.target.get("text", "") == "Pin the bells", "on broken steps: %s" % p.target)
	bo.yaw = PI; r.go.call(0.5); ok(p.target.get("use", "") != "pin", "not to his face"); bo.yaw = 0.0; bo.fair = false; r.go.call(0.5); ok(not p.target.get("text", "").contains("bells"), "whoever wants no pranks is not offered, nor why"); bo.fair = true; r.go.call(0.5)
	said.clear(); r.key.call(KEY_E, true); r.key.call(KEY_E, false); ok(f.n == 2 and 2 in f.worn, "two left at once"); r.go.call(0.3); ok(s.parts.bells.worn.has(2) and s.parts.bells.have[1] == 2 and f.n == 2, "and the host agrees"); ok(not said.any(func(q): return q[0] in ["toast", "fx"]), "not a word: %s" % [said.filter(func(q): return q[0] in ["toast", "fx"])]); ok(p.target.get("use", "") != "pin", "one set for one friend"); r.key.call(KEY_C, false)
	r.go.call(0.3); ok(f._mm.multimesh.visible_instance_count == 1, "seen on his back")
	# at the back of his girdle, or sewn to his cloak: then they go wherever that flies, so they are never further from it than their own size
	for cloaked in [0, 1]:
		var look := Look.plain(); look[Look.CLOAK] = cloaked; w.looks[2] = look; w.ents.dress(2); var gone := 0.0; var out := -INF; var at := Vector3.ZERO; r.go.call(0.6); at = f.hang(w.ents.people[2].fig, 0.0).origin; ok(at.distance_to(bo.pos + Vector3(0, 1.1, 0.22)) < 0.25, "standing, %s from %s" % [at, bo.pos])
		for k in 60: bo.pos = w.terrain.at(bo.p2() + Vector2(0, -0.14)); r.go.call(0.02); at = f.hang(w.ents.people[2].fig, 0.0).origin; var waist: Vector3 = w.figs.nat.joint(w.ents.people[2].fig, 1).origin; gone = maxf(gone, at.distance_to(waist)); out = maxf(out, at.z - waist.z)
		ok(gone < 0.25 if cloaked == 0 else out > 0.3, "running, up to %.2f m from the waist, %.2f behind it" % [gone, out]); bo.pos = w.terrain.at(p.p2() + Vector2(0, -1.3)); r.go.call(0.4)
	f.foot(w.ents.people[2].fig, bo.pos); r.go.call(0.06); ok(absf(f._sway[2][0]) > 0.05, "and they swing"); f.foot(9999, Vector3.ZERO)
	# on your own back by somebody else's hand: you only hear them, from beside you
	s.parts.bells.worn[1] = {by = "Bo", t = 0.0, knelt = 0.0, stood = false}; r.go.call(0.4); ok(1 in f.worn and f._mm.multimesh.visible_instance_count == 1, "nothing tells you that they are yours"); f.foot(w.me().fig, p.pos); ok(absf(f._side) == 1.0 and absf((f.place() - p.pos).dot(p.fwd())) < 0.01 and f.place().distance_to(p.pos) > 5.9, "they ring from beside you")
	s.parts.bells.worn.erase(1); r.go.call(0.6); r.key.call(KEY_ALT, true); r.go.call(0.3); ok(p.target.get("text", "") == "Pin the bells on yourself", "on your knees: %s" % p.target); p._use(); r.go.call(0.3); ok(s.parts.bells.worn.has(1) and f.n == 1 and f._mm.multimesh.visible_instance_count == 2 and p.target.get("use", "") != "pin", "your own doing you may see"); r.key.call(KEY_ALT, false); r.go.call(0.3)
	p.vehicle = 0; bo.vehicle = 7; r.go.call(0.2); ok(f._mm.multimesh.visible_instance_count == 1, "nobody sees them at a wheel"); bo.vehicle = 0; _leave(r); w.queue_free(); await get_tree().process_frame
## Frogs, bitter wood and what is said about all four plagues, on your own machine first and by the host's rules after it.
func test_plague_hands() -> void:
	ok(Data.RULES.has("plagues"), "a crew can do without them")
	var r: Dictionary = await _shore(Vector2(20, 60)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("plagues"); var q: Plagues = s.parts.plagues; var me: Sim.P = s.players[1]; s.raid_t = 1e9; s.storm_t = 1e9; s.level = 9; ok(f != null, "there is a feature"); if f == null: return
	s.emit = func(msg, d, goal = 0): if goal in [0, 1] or goal < -1: w._on(msg, d)
	# everything it asks for is known to the rules
	var asked := {}; for m in RegEx.create_from_string("(?:_ask|_do)\\(\"(\\w+)\"").search_all(FileAccess.get_file_as_string("res://scripts/client/features/plagues.gd")): asked[m.get_string(1)] = true
	for a: String in asked: ok(q.request(me, a, []) and q.request(me, a, ["x"]) and q.request(me, a, [null, {}]), "the rules answer " + a)
	ok(asked.size() == 8, "eight requests: %s" % [asked.keys()])
	# what is said, from made-up states
	w.st.shares = PackedFloat32Array([1.0, 1.0, 1.0]); var says := func(d: Dictionary, t: String) -> void: f.state(d); ok(f.line() == t, "%s, not %s" % [t, f.line()])
	says.call({}, ""); says.call({kind = "frogs", on = false, left = 40.0, n = 0}, "")
	says.call({kind = "frogs", on = true, left = 380.0, n = 0}, "Frogs   ·   6:20"); f.on("frogs", range(9).map(func(i): return [i + 1, 0, 0, false, 0.0, 0.0]) + [[10, 0, 2, true, 0.0, 0.0]]); says.call({kind = "frogs", on = true, left = 380.0, n = 0}, "Frogs   ·   9 left   ·   6:20"); f.on("frogs", []); says.call({kind = "locusts", on = true, left = 310.0, n = 1}, "Locusts   ·   driven off 1 of 3   ·   5:10")
	ok(w.fac.horn_anywhere, "a horn can be set up on rock"); var stand := w.fac.add("lampstand", Vector2i(60, 60), 0); var was: int = w.fac.count.lampstand - 1; w.fac.count.lampstand = 4
	says.call({kind = "darkness", on = true, left = 210.0, n = 4}, "Darkness   ·   4 of 7 lampstands burn   ·   3:30"); ok(not w.fac.horn_anywhere, "but not after them")
	w.st.shares = PackedFloat32Array([1.0, 0.2, 0.2]); says.call({kind = "darkness", on = true, left = 210.0, n = 0}, "Darkness   ·   lampstands lack power   ·   3:30"); w.st.shares = PackedFloat32Array([1.0, 1.0, 1.0]); w.fac.count.lampstand = was + 1; w.fac.remove(stand)
	var springs := [[0.0, 0.0, true], [30.0, 0.0, false], [60.0, 0.0, false]]
	says.call({kind = "blood", on = true, left = 480.0, n = 1, springs = springs, wood = {1: 10}}, "Blood   ·   1 of 3 springs healed   ·   10 wood   ·   8:00"); says.call({kind = "blood", on = true, left = 480.0, n = 1, springs = springs, wood = {}}, "Blood   ·   1 of 3 springs healed   ·   8:00")
	ok(f.marks().filter(func(msg): return msg[1] == "Spring").size() == 2, "the two that are left are marked"); f.state({})
	r.go.call(0.6); ok(f.line() == "" and w.hud.rank.text != "", "over, and the rank is back")
	# a frog
	var a: Factory.B = r.put.call("crate", Vector2i(-32, 20)); a.inv = {plate = 2000}; for i in 60: r.put.call("belt1", Vector2i(i - 30, 20))
	r.put.call("crate", Vector2i(30, 20)); for i in 300: s.tick()
	q.begin("frogs"); r.go.call(0.6); ok(w.hud.rank.text.begins_with("Frogs   ·   ") and f.frogs.size() == q.frogs.size() and f.mine.is_empty(), "seen: %s, %d of %d" % [w.hud.rank.text, f.frogs.size(), q.frogs.size()])
	var to := func(spot: Vector3) -> void:   # beside it, with an eye on it
		p.pos = w.terrain.at(Vector2(spot.x, spot.z) + Vector2(0, 2.0)); p.vel = Vector3.ZERO; for i in 8: _look_at(p, spot); r.go.call(0.04)
	var take := func() -> int:
		var l: Array = f.frogs.keys().filter(func(i): return f.frogs[i].at != 0); for i: int in l: to.call(f.frogs[i].pos); if p.target.get("use", "") == "frog": break
		ok(p.target.get("text", "") == "Take the frog", "offered: %s" % p.target); var count: int = f.mine.size(); p.lmb = true; p._use(); ok(f.mine.size() == count + 1 and not p.lmb, "in hand at once"); r.go.call(0.3); ok(f.mine.size() == count + 1 and q._in_hand(me).size() == count + 1, "and by the host's word"); return f.mine[-1]
	p.weapon = 1; take.call(); ok(p.able() and not p.hands() and p.tool() == Figures.ARMFUL, "both arms full, blade put away")
	p.set_build("belt1"); ok(p.build == "", "no building"); p.command("remove"); ok(not p.removing, "no digging"); p.command("swap"); ok(p.weapon == 1, "no other tool"); w.hud.open("stores"); ok(w.hud.win != null, "windows open"); w.hud.close(); p.control = true
	var pad_: bool = Pad.on; Pad.on = true; p._run = true; p._slow = 0.0; p._pad(0.02); Pad.on = pad_; ok(p._run, "whoever runs with a controller runs on")
	take.call(); p._press(); ok(f.mine.is_empty() and p.act == 0, "one press lets both go and strikes nobody"); p.lmb = false; r.go.call(0.4); ok(q._in_hand(me).is_empty() and f.frogs.values().all(func(o): return o.at != 0), "back on streams"); ok(p.hands() and p.tool() == 1, "the blade is back")
	take.call(); p._guard(true); ok(f.mine.is_empty() and p.act != Figures.BLOCK, "so does the other button"); p._guard(false); r.go.call(0.4)
	for i in 4: take.call()
	to.call(f.frogs.values().filter(func(o): return o.at != 0)[0].pos); ok(p.target.get("use", "") != "frog", "four are enough")
	# on a bad line an older word comes after what you did, and one that is refused goes back
	var some: Dictionary = f._said.duplicate(true); var there: int = some.keys().filter(func(i): return some[i].at != 0)[0]; f._wish[there] = [1000, {at = 0, by = 1, head = false, pos = p.pos}]; f._lay(); ok(f.mine.size() == 5, "one more, asked for")
	q._told(); ok(f.mine.size() == 5, "the host has not heard of it yet"); for a_ in w.st.players: if a_[0] == 1: a_[7] = 1000
	f.state(q.state()); ok(f.mine.size() == 4, "now it has, and has not agreed")
	# with somebody over your shoulder there is no hand left
	p._press(); p.lmb = false; r.go.call(0.4); var ann := s.join(3, "Ann"); ann.pos = w.terrain.at(p.p2() + Vector2(0, 1.0)); s.hold(ann, -1, 0); r.go.call(0.4); ok(w.ents.load_() == 3, "carried"); to.call(f.frogs.values().filter(func(o): return o.at != 0)[0].pos); ok(p.target.get("use", "") != "frog", "no frog with a friend in your arms: %s" % p.target); s.let_go(ann); s.leave(3); r.go.call(0.4)
	for i in 4: take.call()
	# on a friend's head
	var bo := s.join(2, "Bo {x}"); bo.fair = true; me.fair = true; s.rules.pranks = true; bo.pos = w.terrain.at(p.p2() + Vector2(0, -2.0)); r.go.call(0.6); to.call(bo.pos + Vector3.UP); ok(p.target.get("text", "") == "Set a frog on Bo x's head", "offered: %s" % p.target)
	bo.fair = false; r.go.call(0.6); ok(p.target.get("use", "") != "head", "not to whoever wants no pranks"); bo.fair = true; r.go.call(0.6); p._use(); ok(f.mine.size() == 3, "gone at once"); r.go.call(0.3); ok(q.heads.has(2) and f.frogs.values().any(func(o): return o.head and o.by == 2) and p.target.get("use", "") != "head", "there it sits, and one is enough"); s.leave(2)
	# the jawbone, while the host is far away: gone where you see them, and it takes your word, though it has you a little behind
	p._press(); p.lmb = false; r.go.call(0.4); s.gear["*"] = Data.GEAR.keys(); p.weapon = Figures.JAWBONE; var one: Dictionary = f.frogs.values().filter(func(o): return o.at != 0)[0]; to.call(one.pos); p.yaw = 0.0
	var i_: int = f.frogs.find_key(one); var had_: Array = q.frogs.map(func(o): return o.i); var old: Vector3 = w.terrain.at(p.p2() + Vector2(0, 3.0)); me.pos = old; Net.sim = null; var asks: int = Net.sent; w.blow(p.pos, p.fwd(), 3); var flung: Array = had_.filter(func(i): return not f.frogs.has(i)); ok(i_ in flung and Net.sent == asks + 1 and flung.all(func(i): return f._wish[i] == [asks + 1, {}]), "gone at the blow: %s" % [flung]); ok(q.frogs.size() == had_.size(), "of which the host knows nothing yet")
	q._told(); ok(flung.all(func(i): return not f.frogs.has(i)), "an older word does not bring them back"); me.pos = old; s.request(1, "frog_smite", [flung]); ok(q.frogs.size() == had_.size() - flung.size() and w.fac.hindered.size() == q.frogs.size(), "and it takes your word"); Net.sim = s
	for a_ in w.st.players: if a_[0] == 1: a_[7] = asks + 1
	f.state(q.state()); ok(f._wish.is_empty() and flung.all(func(i): return not f.frogs.has(i)), "both agree")
	p.weapon = 1; var all_: int = f.frogs.size(); w.blow(p.pos, p.fwd()); ok(f.frogs.size() == all_, "a blade does nothing to them")
	take.call()
	# at a wheel nobody holds frogs
	var h_ := s.spawn("harvester", p.p2() + Vector2(4, 0)); w.ents.snapshot(s.time, s.ent_snapshot(), 0, 1); r.go.call(0.04); p.enter(h_.id, h_.pos, h_.yaw); r.go.call(0.04); ok(f.mine.is_empty(), "entering lets them go"); p.enter(0, h_.pos, 0.0); s.ents.erase(h_.id); r.go.call(0.4); ok(q._in_hand(me).is_empty(), "by the host's word too")
	# at the water
	take.call(); var h: Array = q._waters()[0]; p.pos = w.terrain.at(Vector2(h[0], h[1])); p.vel = Vector3.ZERO; r.go.call(0.1); ok(p.target.get("text", "") == "Let them go", "offered at the water: %s" % p.target)
	var by_ := Vector2(0, -1) if s.fac.can_place("smelter", Factory.tile(p.pos + Vector3(-1, 0, -6))) == "" else Vector2(0, 1); var oven: Factory.B = r.put.call("smelter", Factory.tile(p.pos + Vector3(-1, 0, by_.y * 5.0 - 1.0))); for i in 4: _look_at(p, w.terrain.at(oven.center()) + Vector3.UP); r.go.call(0.04)
	ok(p.target.get("use", "") == "panel", "but not in front of a machine: %s" % p.target); w.fac.remove(w.fac.at(oven.pos)); s.fac.remove(oven); r.go.call(0.1); ok(p.target.get("use", "") == "free", "and then again: %s" % p.target); var many: int = q.frogs.size(); p._use(); ok(f.mine.is_empty() and f.frogs.values().filter(func(o): return not o.head).size() == many - 1, "one less at once"); r.go.call(0.3); ok(q.frogs.size() == many - 1, "for good"); q.finish(false); r.go.call(0.6); ok(w.fac.hindered.is_empty() and f.line() == "", "nothing stands after them")
	# blood
	s.parts.land.fix(1.0); w.garden.nat.follow(s.parts.land.nat); q.begin("blood"); r.go.call(0.6); var trees: Array = []; for i in 200: r.go.call(0.02); trees = f.marks().filter(func(msg): return msg[1] == "Tree"); if trees and f._woods.size() >= 81: break
	ok(f.marks().filter(func(msg): return msg[1] == "Spring").size() == 3 and trees.size() == 1, "three springs and a tree to find: %s" % [f.marks()]); if trees.is_empty(): _leave(r); w.free(); return
	var at: Vector2 = f._nearest(); f._ver = -1; f._near = [w.terrain.at(at)]; f._ver = w.garden.changes; to.call(w.terrain.at(at) + Vector3.UP); f._near = [w.terrain.at(at)]; f._ver = w.garden.changes; r.go.call(0.02); ok(p.target.get("text", "") == "Cut bitter wood", "offered: %s" % p.target)
	for why: String in ["blow", "plan", "swap"]:
		p._use(); r.go.call(0.2); ok(not f._cutting.is_empty(), "cutting")
		match why:
			"blow": p.attack(false)
			"plan": p.set_build("belt1")
			"swap": p.command("swap")
		r.go.call(0.9); ok(f._cutting.is_empty() and f.wood() == 0 and p.extra == 0, why + " ends it"); p.set_build(""); p.weapon = 1; r.go.call(0.4)
	p._use(); r.go.call(0.5); ok(f.wood() == 0 and p.tool() == Figures.PICK, "not before the second blow"); r.go.call(0.4); ok(f.wood() == 10 and p.tool() != Figures.PICK, "then it falls"); r.go.call(0.6); ok(f.wood() == 10 and q._wood(me) == 10, "by the host's word: %d" % q._wood(me)); ok(p.target.get("use", "") != "cut" and f._nearest() != at, "that tree is done with"); ok(f.line().contains("   ·   10 wood   ·   "), f.line())
	f._cut[Vector2i(5, 5)] = 0; f._cut[Vector2i(6, 6)] = 1 << 40; f.state(q.state()); ok(f._cut.has(f._tile(at)) and not f._cut.has(Vector2i(5, 5)) and f._cut.has(Vector2i(6, 6)), "a cut the host refused gives the tree back, one it has not heard of does not"); f._cut.erase(Vector2i(6, 6))
	p.pos = w.terrain.at(Vector2(h[0], h[1])); r.go.call(0.1); ok(p.target.get("text", "") == "Cast the wood in", "offered: %s" % p.target); p._use(); ok(f.wood() == 0 and f.line().begins_with("Blood   ·   1 of 3 springs healed"), "healed at once: %s" % f.line()); r.go.call(0.6); ok(f.wood() == 0 and q.now.springs[0][2] and f.line().begins_with("Blood   ·   1 of 3"), "and by the host's word")
	# the trade mast sells it, as much as one can carry
	s.credits = 5000.0; var m: Factory.B = r.put.call("mast", Vector2i(0, 34)); r.go.call(0.6); p.pos = w.terrain.at(m.center() + Vector2(0, 5.0)); p.vel = Vector3.ZERO; for i in 8: _look_at(p, w.terrain.at(m.center()) + Vector3.UP); r.go.call(0.04)
	ok(p.target.get("text", "") == "Buy 10 bitter wood   ◎ %s" % Data.fmt(600.0 * s.cost_mul()), "offered: %s" % p.target); for i in 3: p._use()
	ok(f.wood() == 30, "at once: %d" % f.wood()); r.go.call(0.6); ok(f.wood() == 30 and q._wood(me) == 30 and s.credits < 5000.0 - 1799.0 * s.cost_mul() + 100.0, "and paid"); ok(p.target.get("use", "") != "buy", "no more than that")
	q.finish(false); r.go.call(0.6)
	# what is said before one comes waits for other news, but not for long
	w.hud.toast("News"); w._on("plague", ["frogs", 0, 60.0, ["Frogs", "And the frogs came up, and covered the land."]]); f.step(1.0); ok(not f._omen.is_empty(), "it waits"); f.step(20.0); ok(f._omen.is_empty() and w.hud.banner.visible, "then it is said")
	# who comes in the middle, or opens a save
	r.go.call(7.0); w.hud.banner.visible = false; f.hello({kind = "frogs", on = false, left = 40.0, n = 0, omen = ["Frogs", "And the frogs came up, and covered the land."]}); f.step(21.0); ok(w.hud.banner.visible and w.hud.ban_t.text == "Frogs", "an omen is not lost: %s" % w.hud.ban_t.text)
	f.hello({kind = "darkness", on = true, left = 40.0, n = 0, say = "Seven burning lampstands near home end it"}); f.step(0.02); ok(w.hud.toasts.get_child(-1).find_children("*", "Label", true, false)[0].text.begins_with("Seven burning"), "nor what to do")
	# the horn is offered where it is needed
	f.state({kind = "locusts", on = true, left = 100.0, n = 0}); w.st.techs = ["thumpers"]; p.pos = w.terrain.at(Vector2(20, 60)); p.weapon = 0; p.target = {}; w.hud._hint(); ok(w.terrain.is_rock(p.pos.x, p.pos.z) and w.hud.hint.text.contains("ram's horn"), "on rock: %s" % w.hud.hint.text); f.state({}); w.hud._hint(); ok(not w.hud.hint.text.contains("ram's horn"), "but not without locusts")
	_leave(r); w.free()
## The mark you set yourself is back once your hands are empty, and in the darkness only lampstands that count are marked.
func test_plague_marks() -> void:
	var r: Dictionary = await _shore(Vector2(20, 60)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("plagues"); var q: Plagues = s.parts.plagues; s.raid_t = 1e9; s.storm_t = 1e9; s.level = 9
	var asked := []; var pic := Control.new(); add_child(pic); var where := func(at: Vector2) -> Vector2: asked.append(at); return Vector2.INF
	r.put.call("study", Vector2i(-30, 40)); w.hud.go_to("study"); var own: Array = w.hud.goal(); ok(w.hud.way == "study" and own.size() > 1 and own[1] == Data.BUILDINGS.study.name, "your own mark: %s" % [own]); if own.is_empty(): return
	r.put.call("belt1", Vector2i(10, 32)); q.begin("frogs"); q.frogs = [{i = 1, at = 0, by = 1, x = p.pos.x, z = p.pos.z}]; q._told(); r.go.call(0.6); ok(f.mine.size() == 1 and w.hud.goal() == f.goal() and not f.goal().is_empty() and f.goal() != own, "with a frog in hand the way to be rid of it: %s" % [w.hud.goal()])
	f._let_go(); r.go.call(0.4); ok(f.mine.is_empty() and w.hud.goal() == own, "then yours again: %s" % [w.hud.goal()]); q.finish(false); r.go.call(0.4)
	r.put.call("generator", Vector2i(30, 40)).inv = {fuel = 500}; var by: Factory.B = r.put.call("lampstand", Vector2i(4, 24)); var off: Factory.B = r.put.call("lampstand", Vector2i(4, 44)); ok(off.center().distance_to(s.home()) > Data.PLAGUE.darkness.near and by.center().distance_to(s.home()) < Data.PLAGUE.darkness.near, "one near home, one not")
	r.go.call(1.0); q.begin("darkness"); r.go.call(0.4); asked.clear(); f.map(pic, where); ok(f._unlit.size() == 2 and asked == [by.center()], "both are out, one is marked: %s" % [asked]); pic.free(); _leave(r); w.free()
## Where the harm is and where to go with it, lampstands lit by hand, how far one sees in the darkness, and what answers a blow at the swarm.
func test_plague_signs() -> void:
	var r: Dictionary = await _shore(Vector2(20, 60)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("plagues"); var q: Plagues = s.parts.plagues; s.raid_t = 1e9; s.storm_t = 1e9; s.level = 9; var view: PlagueView = f.view
	s.emit = func(m, d, goal = 0): if goal in [0, 1] or goal < -1: w._on(m, d)
	var asked := []; var pic := Control.new(); add_child(pic); pic.size = Vector2(400, 400); var where := func(at: Vector2) -> Vector2: asked.append(at); return Vector2.INF   # what is asked for is drawn, where it can be seen
	var on_map := func() -> Array: asked.clear(); f.map(pic, where); return asked
	r.put.call("crate", Vector2i(-32, 20)).inv = {plate = 2000}; for i in 60: r.put.call("belt1", Vector2i(i - 30, 20))
	r.put.call("crate", Vector2i(30, 20)); for i in 300: s.tick()
	# frogs: all of those on streams, and with some in hand the way to the water
	ok(on_map.call().is_empty() and w.hud.goal().size() < 3, "nothing without a plague"); q.begin("frogs"); r.go.call(0.6); var sit: Array = q.frogs.map(func(other): return Vector2(other.x, other.z)); ok(on_map.call().size() == sit.size() and sit.all(func(c): return asked.any(func(a): return a.distance_to(c) < 0.1)), "every frog is on the map: %d of %d" % [asked.size(), sit.size()])
	var o: Dictionary = q.frogs[0]; p.pos = w.terrain.at(Vector2(o.x, o.z)); r.go.call(0.2); f._do("frog_take", [o.i], [o.i], {at = 0, by = w.my_id, head = false, pos = p.pos}); r.go.call(0.6); ok(f.mine.size() == 1 and on_map.call().size() == sit.size() - 1, "not the one in hand")
	var g: Array = w.hud.goal(); var best := INF; for i in 72: for d in range(2, 270, 2): var c := p.p2() + Vector2.from_angle(i * TAU / 72.0) * d; if w.terrain.wet(c.x, c.y): best = minf(best, d); break
	var rim: float = Data.PLATEAU_R - p.p2().length(); ok(g.size() == 2 and f._away(g[0]) and p.p2().distance_to(g[0]) < minf(best, rim + 3.0) + 8.0, "the nearest place they do not come back from: %s, water at %.0f m, the edge at %.0f m" % [g, best, rim]); if g.size() != 2: return
	ok(g[1] == ("Water" if best < rim else "Edge"), "by its name"); ok(f.hint() == ("To the water" if best < rim else "Over the edge") + "     {hit} let them go", f.hint())
	var level: float = w.terrain.level; w.terrain.level = -1e3; f._from = Vector2.INF; for i in 40: f.step(0.02)
	ok(f.goal()[1] == "Edge" and absf(f.goal()[0].length() - Data.PLATEAU_R) < 4.0 and f.hint().begins_with("Over the edge"), "a dry world has an edge: %s" % [f.goal()]); w.terrain.level = level
	p.pos = w.terrain.at(Vector2(Data.PLATEAU_R + 4.0, 0)); p.vel = Vector3.ZERO; f.step(0.02); ok(f.goal().is_empty() and f.hint() == "{hit} let them go", "there it is enough to let go: %s" % f.hint()); f._let_go(); r.go.call(0.4); ok(f.goal().is_empty(), "and with empty hands there is nowhere to go")
	# what is drawn keeps its place while others go
	p.pos = w.terrain.at(Vector2(20, 60)); r.go.call(0.4); var kept: Dictionary = view._seats._of.duplicate(); ok(kept.size() == q.frogs.size() and view._seats.drawn() == kept.size(), "each has a place: %d, %d" % [kept.size(), view._seats.drawn()]); var l: Array = q.frogs.slice(0, 5); for x: Dictionary in l: q.frogs.erase(x)
	q._changed(); r.go.call(1.2); ok(view._seats.drawn() == q.frogs.size() and q.frogs.all(func(x): return view._seats._of[x.i] == kept[x.i]), "none has moved into another's: %d drawn" % view._seats.drawn()); r.go.call(1.0); ok(view._lively.is_empty() and view._calm.size() == q.frogs.size(), "who sits still is not asked again with every picture: %d of %d" % [view._lively.size(), q.frogs.size()]); ok(q.frogs.all(func(x): return view.frogs[x.i].x.origin.distance_to(f.frogs[x.i].pos) < 0.02 and view._seats._rest.has(kept[x.i])), "all are where they sit"); var last: Dictionary = q.frogs.filter(func(x): return kept[x.i] == view._frogs.multimesh.visible_instance_count - 1)[0]; q.frogs.erase(last); q._changed(); r.go.call(1.2); var top_: int = q.frogs.map(func(x): return kept[x.i]).max() + 1; ok(view._frogs.multimesh.visible_instance_count == top_, "nor is the place of the last to go still counted: %d, not %d" % [view._frogs.multimesh.visible_instance_count, top_]); q.finish(false); r.go.call(1.0); ok(view._seats.drawn() == 0 and view._frogs.multimesh.visible_instance_count == 0, "all gone")
	# what goes is made too small to see while it still counts as visible: what does not is never sent to the graphics card, and would be back with the next one
	var field := Mats.multi(QuadMesh.new(), 8); var few := PlagueView.Places.new(field.multimesh); for count in 4: few.put(count, Transform3D(Basis.IDENTITY, Vector3(count, 0, 0)))
	few.close(); ok(few.mm.visible_instance_count == 4 and few.drawn() == 4, "four"); few.put(1, Transform3D.IDENTITY); few.close(); ok(few.drawn() == 1 and few.mm.visible_instance_count == 4, "three go, and that is still drawn"); few.put(1, Transform3D.IDENTITY); few.close(); ok(few.mm.visible_instance_count == 2 and not few.idle(), "then they are not")
	few.close(); ok(few.drawn() == 0 and few.mm.visible_instance_count == 2 and not few.idle(), "the last one as well"); few.close(); ok(few.mm.visible_instance_count == 0 and few.idle(), "then nothing is")
	few.put(2, Transform3D.IDENTITY); few.close(); few.rest(2, Transform3D.IDENTITY); for count in 3: few.close()
	ok(few.drawn() == 1 and few.mm.visible_instance_count == 3, "one that rests stays without a word"); few.rise(2); few.close(); ok(few.drawn() == 0 and not few.idle(), "until it rises"); few.close(); ok(few.idle(), "and is gone"); field.free()
	# the swarm: a ring, and a blow at it is answered
	r.put.call("turbine", Vector2i(10, 40)); q.begin("locusts"); r.go.call(0.3); ok(on_map.call().size() == 41 and asked.all(func(a): return absf(a.distance_to(f.swarm()) - Data.PLAGUE.locusts.wide) < 0.1), "a ring as wide as the swarm, round it")
	p.pos = w.terrain.at(q.now.cloud.to + Vector2(0, 6.0)); p.yaw = 0.0; w.blow(p.pos, p.fwd()); ok(view._stir == 0.0, "nothing while it flies"); r.go.call(20.0); ok(q._settled() and view._lift == 0.0, "it sits: %.2f" % view._lift); w.blow(p.pos, p.fwd()); ok(view._stir > 0.0, "at once"); r.go.call(0.4); ok(view._lift > 0.2, "they rise: %.2f" % view._lift); r.go.call(2.0); ok(view._lift == 0.0, "and sit again")
	p.mine_t = 0.3; w.blow(p.pos, p.fwd()); ok(view._stir == 0.0, "a shovel is no blow"); p.mine_t = 0.0; p.pos = w.terrain.at(q.now.cloud.to + Vector2(0, 26.0)); w.blow(p.pos, p.fwd()); ok(view._stir == 0.0, "nor one from outside"); q.finish(false); r.go.call(0.4)
	# springs
	q.begin("blood"); q.now.springs[1][2] = true; r.go.call(0.6); ok(on_map.call() == [f._spring(0), f._spring(2)], "the two red ones: %s" % [asked]); ok(w.fx._dust.water.get_shader_parameter("blood") > 0.05 and w.fx._dust.water.get_shader_parameter("healed").size() == 3, "what splashes out of it is red as well"); q.finish(false); r.go.call(6.0); ok(w.fx._dust.water.get_shader_parameter("blood") == 0.0, "and blue again")
	# lampstands: out as it falls, lit by hand and at once
	r.put.call("generator", Vector2i(30, 40)).inv = {fuel = 500}; var lamps := []; for i in 3: lamps.append(r.put.call("lampstand", Vector2i(i * 4, 24))); r.go.call(3.0); ok(view._lit.size() == i + 1 and view._flames.drawn() == i + 1, "by day as well each has its flame, whether others burned before or not: %d of %d" % [view._flames.drawn(), i + 1])
	ok(view._lit.size() == 3, "they burn by day: %d" % view._lit.size()); var place: Dictionary = view._flames._of.duplicate(); q.begin("darkness"); r.go.call(0.4); ok(view._lit.is_empty() and view._flames.drawn() == 0, "all out"); ok(on_map.call().size() == 3, "and on the map: %s" % [asked]); ok(f.line().begins_with("Darkness   ·   0 of 7 lampstands burn"), f.line())
	var to := func(b: Factory.B) -> void: p.pos = w.terrain.at(b.center() + Vector2(0, 2.0)); p.vel = Vector3.ZERO; for i in 8: _look_at(p, w.terrain.at(b.center()) + Vector3.UP * 1.3); r.go.call(0.04)
	to.call(lamps[1]); ok(p.target.get("text", "") == "Light the lampstand", "offered: %s" % p.target); r.key.call(KEY_E, true); r.key.call(KEY_E, false); f.step(0.02); ok(f.burns(lamps[1].id) and view._lit.keys() == [lamps[1].id] and f.line().begins_with("Darkness   ·   1 of 7"), "it burns at once: %s" % f.line()); r.go.call(0.7); ok(q.now.deeds == {Asher = 1} and f._lit.is_empty() and f.burns(lamps[1].id) and f.line().begins_with("Darkness   ·   1 of 7") and on_map.call().size() == 2, "and by the host's word: %s" % f.line()); ok(p.target.get("use", "") != "light", "one that burns is not lit")
	ok(view._flames._of.get(lamps[1].id) == place.get(lamps[1].id), "it has the place it had")
	# by pad: the button for using things
	to.call(lamps[2]); var pad_: bool = Pad.on; ok(p.target.get("use", "") == "light" and Pad.FOOT.x == "use", "offered again"); w.hud._hint(); Pad.on = true; w.hud._frame(0.02); ok(w.hud.prompt.visible and w.hud.prompt_b.visible, "with the button's sign"); p.command("use"); Pad.on = pad_; ok(f.burns(lamps[2].id), "lit"); r.go.call(0.6)
	# refused: it goes out again
	Net.sim = null; f._lit[lamps[0].id] = 1000; ok(f.burns(lamps[0].id), "asked for"); f.state(q.state()); ok(f.burns(lamps[0].id), "the host has not heard of it"); for a_ in w.st.players: if a_[0] == 1: a_[7] = 1000
	f.state(q.state()); ok(not f.burns(lamps[0].id), "it has, and has not agreed"); Net.sim = s; for a_ in w.st.players: if a_[0] == 1: a_[7] = 0
	to.call(lamps[0]); w.st.shares = PackedFloat32Array([1.0, 0.1, 0.1]); ok(f.aim(p.cam.global_position, -p.cam.global_basis.z).is_empty(), "without power there is nothing to light"); w.st.shares = PackedFloat32Array([1.0, 1.0, 1.0])
	var new: Factory.B = r.put.call("lampstand", Vector2i(-6, 24)); r.go.call(3.0); ok(view._lit.has(new.id) and f.line().begins_with("Darkness   ·   3 of 7"), "one set up in the dark burns: %s" % f.line())
	# how far one sees counts from the person, wherever the camera stands
	p.pos = w.terrain.at(Vector2(-60, 60)); p.vel = Vector3.ZERO; p.first_person = true; r.go.call(4.0); ok(p.inside() and absf(w.sky.sight - Data.PLAGUE.darkness.sight) < 0.01, "9 m through their eyes: %.1f" % w.sky.sight); p.first_person = false; p.dist = 12.0; r.go.call(3.0); var back: float = p.cam.global_position.distance_to(p.pos + Vector3.UP * 1.6); ok(back > 6.0 and absf(w.sky.sight - back - Data.PLAGUE.darkness.sight) < 0.6, "9 m from the person, %.1f from a camera %.1f behind" % [w.sky.sight, back]); var mist: float = w.sky.env.fog_density; ok(absf(mist - 3.0 / w.sky.sight) < 0.02, "in the fog as well: %.3f" % mist)
	var cab_: bool = Settings.v.cab; Settings.v.cab = false; var big := s.spawn("harvester", Vector2(-60, 60), "leviathan"); w.ents.snapshot(s.time, s.ent_snapshot(), 0, 1); r.go.call(0.04); p.enter(big.id, big.pos, 0.0); p.dist = 5.0; r.go.call(3.0); back = p.cam.global_position.distance_to(p.pos + Vector3.UP * 1.6); var bow: float = Data.GIANTS.leviathan.half.y
	ok(back > 20.0 and absf(w.sky.sight - back - bow - Data.PLAGUE.darkness.sight) < 1.0, "at the wheel of a giant 9 m from its bow: %.1f from a camera %.1f behind" % [w.sky.sight, back]); p.enter(0, big.pos, 0.0); s.ents.erase(big.id); Settings.v.cab = cab_; r.go.call(0.5); p.dist = 12.0
	p.pos = w.terrain.at(lamps[1].center() + Vector2(0, 12.0)); p.yaw = 0.0; p.pitch = -0.1; r.go.call(3.0); back = p.cam.global_position.distance_to(p.pos + Vector3.UP * 1.6); ok(p.cam.global_position.distance_to(w.terrain.at(lamps[1].center())) > 16.0 and w.sky.sight - back > Data.PLAGUE.darkness.light - 0.6, "a lampstand 12 m from the person gives its light, though the camera is further: %.1f" % (w.sky.sight - back))
	ok(w.ink.get_shader_parameter("murk") > 0.05, "outlines go under in it"); w.sky.dim = 0.5; r.go.call(0.1); ok(w.ink.get_shader_parameter("murk") == 0.0, "but not in a belly, where there is no fog: %.3f" % w.ink.get_shader_parameter("murk")); w.sky.dim = 1.0
	pic.free(); _leave(r); w.free()
func _look_at(p: Player, at: Vector3) -> void:
	var d := at - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())

# ---------------------------------------------------------------- the beasts of the field
## Somebody on open land with one beast before them, told of it as by a host. `see` lets time pass, `look` turns to it and that many degrees past it.
func _meadow(kind: String, count := 1) -> Dictionary:
	var r: Dictionary = await _shore(Vector2(300, 0)); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; s.raid_t = 1e9; s.storm_t = 1e9; s.worm_cd = 1e9; s.parts.land.fix(1.0); s.players[1].pack = {}; p.yaw = 0.0; p.first_person = true
	var f: Feature = w.feature("beasts"); var b: Beasts = s.parts.beasts; b._open(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to]); if to in [0, 1] or to < -1: w._on(m, d)
	var go: Callable = r.go   # by itself: a function in `r` that holds `r` would keep it, and the world, for good
	r.see = func(sec: float, each := Callable()) -> void:
		var last := [-1.0]; go.call(sec, func():
			if s.time - last[0] >= 0.19: last[0] = s.time; f.swift(b.swift(s.players[1])); var q: Sim.P = s.players[1]; w._on("me", [q.hp, q.pack, q.dead, q.shield_hp, 100.0, q.seq])
			if each: each.call())
	r.look = func(id: int, past := 0.0) -> void: var at: Vector3 = f._place_of(id) + Vector3.UP * 0.6; var to: Vector3 = at - (p.pos + Vector3.UP * 1.66); p.yaw = atan2(-to.x, -to.z) + deg_to_rad(past); p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	r.id = b.bring(kind, p.p2() + Vector2(0, -4.5), count); r.f = f; r.b = b; r.said = said; r.see.call(1.0); return r
func _toasts(w: World) -> Array: return w.hud.toasts.get_children().filter(func(c): return not c.is_queued_for_deletion()).map(func(c): return c.find_children("*", "Label", true, false)[0].text)
## Whoever meets a beast first finds its name: the field, the ring, a refusal, and what everybody reads.
func test_beast_field() -> void:
	var r: Dictionary = await _meadow("hart"); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b
	ok(f._place_of(r.id).distance_to(s.terrain.at(beast_(b, r.id))) < 0.6, "seen where it is: %s" % [f.near]); var a := w.garden._wade(p.pos); ok(Array(a).any(func(q): return Vector3(q.x, q.y, q.z).distance_to(f._place_of(r.id)) < 0.1), "the grass makes way for it: %s" % a); ok(f.treads(p.pos + Vector3(90, 0, 0)).is_empty(), "not for one far away"); r.look.call(r.id); r.see.call(0.3); ok(p.target.get("text", "") == "Name this beast" and not p.target.has("late"), "at your crosshair: %s" % p.target)
	r.look.call(r.id, 10.0); r.see.call(0.1); ok(p.target.get("use", "") == "name" and p.target.has("aside"), "a little beside it: %s" % p.target); r.look.call(r.id, 20.0); r.see.call(0.1); ok(p.target.get("use", "") != "name", "not when you look elsewhere"); r.look.call(r.id)
	r.see.call(0.1); r.key.call(KEY_E, true); r.see.call(0.1); ok(f.open_ and f.plate.is_visible_in_tree() and f.busy() and not p.control and b.asks.has("hart"), "the field is open and it is yours to find"); ok(p.target.is_empty(), "nothing else is offered"); r.key.call(KEY_E, false); ok(f.edit.has_focus() and f.edit.max_length == 24, "ready to write")
	f.edit.text = "x"; f.edit.text_submitted.emit("x"); r.see.call(0.2); ok(f.open_ and f.edit.text == "x" and _toasts(w).has("At least two letters"), "refused, and what you wrote stays: %s" % [_toasts(w)])
	var at := p.pos; p.pos += Vector3(13, 0, 0); r.see.call(0.1); ok(not f.open_ and p.control and b.asks.is_empty() and not f.plate.visible, "walked away: somebody else may"); p.pos = at; r.see.call(0.4); r.look.call(r.id); r.see.call(0.1); p._use(); r.see.call(0.1); ok(f.open_, "again"); r.key.call(KEY_ESCAPE, true); r.key.call(KEY_ESCAPE, false); ok(not f.open_ and p.control and w.hud.win == null, "Escape closes it and nothing else"); r.see.call(0.3); ok(b.asks.is_empty(), "and lets go of it")
	var bo := s.join(2, "Bo {use} %s"); bo.pos = p.pos; s.request(2, "name_ask", [r.id]); r.look.call(r.id); r.see.call(0.1); p._use(); r.see.call(0.2); ok(not f.open_ and p.control and _toasts(w).has("Bo use %s is finding a name for it"), "somebody was first: %s" % [_toasts(w)]); ok(p.target.get("text", "") == "Bo use %s is finding a name for it" and p.target.use == "", "said there, too: %s" % p.target)
	s.request(2, "name_drop", ["hart"]); f._taken.clear(); r.see.call(0.1); p._use(); r.see.call(0.1); f.edit.text = "[b]100 %d {kneel}[/b]"; f._give(); r.see.call(0.2); ok(not f.open_ and b.given.hart[0] == "100 %d kneel" and f.given.hart == ["100 %d kneel", "Asher", s.day()], "named: %s" % [f.given])
	ok(_toasts(w).has("And Asher called it 100 %d kneel; and that was the name thereof."), "everybody reads it: %s" % [_toasts(w)]); ok(p.target.get("text", "") == "100 %d kneel   {kneel} beside it with 5 raw manna", "and what to do now: %s" % p.target); f.given.hart[0] = "early"; ok(b.given.hart[0] == "100 %d kneel", "the rules keep their own")
	s.request(1, "name_set", ["hart", ""]); r.see.call(0.2); ok(f.given.is_empty() and p.target.get("use", "") == "name", "the host took it away"); f._open("hart"); f._left = 0.05; r.see.call(0.1); ok(not f.open_ and p.control and _toasts(w).has("You took too long to find a name"), "time runs out"); _leave(r); w.queue_free(); await get_tree().process_frame
## Keys as a keyboard sends them: a letter stays a letter in the field, also after a refusal, and F1 does not take the field out of the picture.
func test_beast_letters() -> void:
	var r: Dictionary = await _meadow("hart"); var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var h = w.hud; r.look.call(r.id); r.see.call(0.3)
	var tap := func(k: Key, c := "") -> void:
		for down in [true, false]: var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.unicode = c.unicode_at(0) if c and down else 0; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	h.root.visible = false; tap.call(KEY_E, "e"); r.see.call(0.1); await get_tree().process_frame; ok(f.open_ and f.plate.is_visible_in_tree() and f.edit.text == "" and f.edit.is_editing(), "open, also with nothing else in the picture: \"%s\"" % f.edit.text)
	tap.call(KEY_X, "x"); tap.call(KEY_ENTER); r.see.call(0.1); await get_tree().process_frame; ok(f.open_ and f.edit.text == "x" and _toasts(w).has("At least two letters"), "refused: \"%s\" %s" % [f.edit.text, _toasts(w)]); tap.call(KEY_B, "b"); r.see.call(0.1); ok(f.edit.text == "xb" and h.win == null, "B is a letter: \"%s\"" % f.edit.text)
	tap.call(KEY_F1); r.see.call(0.1); ok(f.open_ and f.plate.is_visible_in_tree(), "F1 waits"); tap.call(KEY_ESCAPE); r.see.call(0.1); ok(not f.open_ and p.control and not h.root.visible, "closed, and the picture is as it was"); tap.call(KEY_F1); ok(h.root.visible, "F1 again"); _leave(r); w.queue_free(); await get_tree().process_frame
## A friend's beast, or a wild one with a name, takes nothing from the machine behind it. One without a name does: there E asks for it.
func test_beast_aim() -> void:
	var r: Dictionary = await _meadow("ass"); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; var at := Factory.tile(p.pos + Vector3(0, 0, -9)); var m: Factory.B = r.put.call("smelter", at); var q: Vector2 = m.center()
	var ahead: float = b.swift(s.players[1]).decode_u32(0) / 1000.0 - s.time; var aim := func(whose: int) -> void:   # a beast that stands still between you and the smelter, `whose` 128: somebody's
		p.pos = s.terrain.at(q + Vector2(0, 8.2)); p.yaw = 0.0; p.pitch = -0.27; var last := [-1.0]
		r.go.call(0.6, func(): if s.time - last[0] >= 0.19: last[0] = s.time; var l := Stage.beasts(s.time + ahead + 0.2, [["ass", q + Vector2(0, 4.6), 1.0, 0, 0.0, 0.0]]); l[6] |= whose; f.swift(l))
	var behind := func() -> bool: return p.target.get("b") != null and p.target.b.id == m.id and p.target.get("use", "") == "panel"
	aim.call(0); ok(p.target.get("use", "") == "name", "without a name: %s, %s, %s from %s" % [p.target, f.near, -p.cam.global_basis.z, p.cam.global_position]); f.given = {ass = ["Bill", "Asher", 1]}; aim.call(0); ok(behind.call(), "a wild one with a name: %s" % p.target); aim.call(128); ok(behind.call(), "a friend's: %s" % p.target)
	s.fac.remove(m); w.fac.remove(w.fac.all[m.id]); aim.call(0); ok(p.target.get("text", "").begins_with("Bill"), "with nothing behind it you read how it is tamed: %s, %s, %s, %s" % [p.target, f.near, f.aim(p.cam.global_position, -p.cam.global_basis.z), p.pos]); _leave(r); w.queue_free(); await get_tree().process_frame
## Eight friends in the grass leave room for the beasts.
func test_beast_grass() -> void:
	var r: Dictionary = await _meadow("lamb", 3); var w: World = r.w; var s: Sim = r.s; for i in 7: s.join(i + 2, "P%d" % i).pos = r.p.pos + Vector3(i - 3, 0, 2)
	r.see.call(0.8); var a := Array(w.garden._wade(r.p.pos)); var count := func(l: Array) -> int: return a.filter(func(q): return l.any(func(o): return Vector3(q.x, q.y, q.z).distance_to(o) < 0.1)).size()
	ok(count.call(w.ents.people.values().filter(func(o): return o.has("at")).map(func(o): return o.at)) == 8 and count.call([r.f._place_of(r.id)]) == 1 and a.size() == 11, "eight people and three lambs: %s, %s, %s" % [a, r.f._place_of(r.id), w.ents.people.values().map(func(o): return o.get("at"))]); _leave(r); w.queue_free(); await get_tree().process_frame
func beast_(b: Beasts, id: int) -> Vector2: var q := b.herd.row(id); return Vector2(q[1], q[2])
## Two who press E at the same beast in the same moment: one of them may, the other loses nothing but the field.
func test_beast_both() -> void:
	var r: Dictionary = await _meadow("lamb", 2); var s: Sim = r.s; var f: Feature = r.f; var p: Player = r.p; s.join(2, "Bo").pos = p.pos; s.request(2, "name_ask", [r.id]); f._open("lamb"); f.edit.text = "Kev"; f._typed.lamb = "Kev"; Net.send("name_ask", [r.id]); r.see.call(0.2)
	ok(not f.open_ and p.control and r.b.asks.lamb[0] == 2, "Bo was first"); s.request(2, "name_drop", ["lamb"]); f._taken.clear(); f._open("lamb"); ok(f.edit.text == "Kev", "what you had written is still there"); f.drop(); r.see.call(0.1); s.request(2, "name_ask", [r.id]); s.request(2, "name_give", ["lamb", "Shaun"]); r.see.call(0.1); f._open("lamb"); f.edit.text = "Late"; f._give(); r.see.call(0.1)
	ok(r.b.given.lamb[0] == "Shaun" and _toasts(r.w).has("Somebody has already named it Shaun"), "a late one is answered: %s" % [_toasts(r.w)]); f.drop(); _leave(r); r.w.queue_free(); await get_tree().process_frame
## On your knees beside it: a ring fills, five raw manna are gone and it is yours. A friend who has fallen comes first.
func test_beast_kneel() -> void:
	var r: Dictionary = await _meadow("ass"); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; s.request(1, "name_ask", [r.id]); s.request(1, "name_give", ["ass", "Bill"]); p.pos = s.terrain.at(beast_(b, r.id) + Vector2(0, 3.0)); r.see.call(0.4); ok(f.given.has("ass"), "named")
	r.key.call(KEY_ALT, true); r.see.call(1.0); ok(p.anim & 31 == Figures.KNEEL and not f._tamer.visible, "with empty hands nothing happens"); s.players[1].pack = {raw_spice = 6}; r.see.call(1.5); ok(f._tamer.visible and f._tamer.value > 0.2 and f._tamer.value < 0.9 and b.mine.is_empty(), "the ring fills: %.2f" % f._tamer.value)
	r.key.call(KEY_ALT, false); r.see.call(0.3); ok(not f._tamer.visible and f._t == 0.0, "standing up ends it"); s.join(2, "Bo").pos = p.pos + Vector3(1, 0, 0); r.see.call(0.2); s.kill_player(s.players[2]); r.see.call(0.6); r.key.call(KEY_ALT, true); r.see.call(1.0); ok(w.feature("lazarus").beside() == 2 and not f._tamer.visible and f._t == 0.0, "a friend who has fallen comes first")
	r.key.call(KEY_ALT, false); r.see.call(0.2); s.leave(2); r.see.call(0.6); ok(w.pack_max() == 120 and is_equal_approx(w.hud.r_pack.value, 0.05), "a pack of 120: %.3f" % w.hud.r_pack.value); r.id = b.bring("ass", p.p2() + Vector2(0, -2), 1); r.see.call(0.5); r.key.call(KEY_ALT, true); r.see.call(3.8); r.key.call(KEY_ALT, false); ok(b.mine.has(1) and s.players[1].pack == {raw_spice = 1} and f.mine == [r.id, "ass"], "yours: %s %s" % [b.mine, f.mine]); ok(_toasts(w).any(func(t): return t.begins_with("Bill follows you.")), "and it is said")
	ok(w.pack_max() == 180 and is_equal_approx(w.hud.r_pack.value, 1.0 / 180.0), "it carries 60 more"); s.storage.plate = 500; w.st.storage = s.storage; Net.sim = null; w.guess.act("withdraw", ["plate", 170]); Net.sim = s; ok(w.pack_load() == 171, "taken out at once: %d" % w.pack_load())
	r.see.call(3.0); r.look.call(r.id); r.see.call(0.3); ok(p.target.get("text", "") == "Send Bill away" and p.target.has("aside"), "or sent away: %s" % p.target); p._use(); ok(f.mine.is_empty() and w.pack_max() == 120, "at once"); r.see.call(0.7); ok(b.mine.is_empty() and f.mine.is_empty(), "for good"); _leave(r); w.queue_free(); await get_tree().process_frame
## With frogs in your hands you win no beast, and what you had begun is lost. In the darkness you read a name no farther off than you see.
func test_beast_plague() -> void:
	var r: Dictionary = await _meadow("ass", 1); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; var g := w.feature("plagues"); b.given.ass = ["Bill", "Asher", 1]; f.given = b.given.duplicate(true); s.players[1].pack = {raw_spice = 5}
	p.pos = s.terrain.at(beast_(b, r.id) + Vector2(0, 2.6)); r.see.call(0.4); r.key.call(KEY_ALT, true); r.see.call(1.6); ok(f._tamer.visible and f._t > 0.5, "the ring fills: %.1f" % f._t); g.on("frogs", [[1, 0, 1, false, p.pos.x, p.pos.z]]); r.see.call(0.1); ok(w.full() and p.anim & 31 == Figures.KNEEL and not f._tamer.visible and f._t == 0.0, "a frog in your hands: no ring, %.1f" % f._t)
	r.see.call(3.5); ok(b.mine.is_empty() and s.players[1].pack == {raw_spice = 5}, "and nothing is paid"); g.on("frogs", []); r.see.call(3.6); ok(b.mine.has(1), "with free hands it is yours"); r.key.call(KEY_ALT, false); r.see.call(0.3)
	ok(Data.HERD.name < Data.PLAGUE.darkness.sight and Data.HERD.tame < Data.PLAGUE.darkness.sight, "names end before sight does"); _leave(r); w.queue_free(); await get_tree().process_frame
## Two kneel at the same beast. Whoever comes second sees the ring empty when it is gone, and has the next one beside it without getting up.
func test_beast_taken() -> void:
	var r: Dictionary = await _meadow("ass", 1); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; b.given.ass = ["Bill", "Asher", 1]; f.given = b.given.duplicate(true); var two := b.bring("ass", beast_(b, r.id) + Vector2(1.6, 0.4), 1)
	p.pos = s.terrain.at(beast_(b, r.id) + Vector2(0, 2.6)); s.players[1].pack = {raw_spice = 5}; var bo := s.join(2, "Bo"); bo.pack = {raw_spice = 5}; bo.pos = p.pos; r.see.call(0.4); r.key.call(KEY_ALT, true); r.see.call(1.6); ok(f._with == r.id and f._t > 0.5, "on your knees beside the first: %d, %.1f" % [f._with, f._t])
	s.request(2, "tame", [r.id]); ok(b.mine.get(2) == r.id, "Bo was quicker"); r.see.call(1.0); ok(f._with != r.id and f._t < 1.1 and not f._done, "the ring begins again: %d, %.1f" % [f._with, f._t]); r.see.call(4.0); ok(b.mine.get(1) == two and f.mine == [two, "ass"], "and the other is yours: %s" % [b.mine]); r.key.call(KEY_ALT, false); _leave(r); w.queue_free(); await get_tree().process_frame
## A line that waits to be read changes with the book, and what was put right long after is not read aloud again.
func test_beast_line() -> void:
	var r: Dictionary = await _meadow("lion"); var w: World = r.w; var book: Feature = w.feature("chronicles"); book._lines.clear(); w._on("chronicle", [1, ["And Bo called it Leo; and that was the name thereof.", "And it rained."], 0]); ok(book._lines.size() == 2, "both wait")
	w._on("chronicle", [1, ["Therefore is the name of it called Aslan; and nobody asked the beast.", "And it rained."], 2]); ok(book._lines == ["And it rained."] and book.days[0][1].size() == 2 and "Aslan" in book.days[0][1][0], "the old one is not read any more: %s %s" % [book._lines, book.days]); book._lines.clear(); _leave(r); w.queue_free(); await get_tree().process_frame
## With rays there are no shadow maps: a beast that is not on this list floats over the grass. No card that can trace is asked.
func test_rays_beasts() -> void:
	var r: Dictionary = await _meadow("hart"); var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var b: Beasts = r.b; b.bring("dove", p.p2() + Vector2(3, -6), 1); b.bring("lion", p.p2() + Vector2(160, 0), 1); r.see.call(1.0); w.rt._build(); w.rt._frame(); var fx: RTEffect = w.rt.fx
	var got: Array = fx._dy.filter(func(d): return String(d[0]).begins_with("beast_")); ok(got.map(func(d): return d[0]) == ["beast_hart/body", "beast_dove/body"] and got.all(func(d): return fx.geos.has(d[0])), "both near ones: %s" % [got.map(func(d): return d[0])]); if got.is_empty(): _leave(r); w.queue_free(); return
	var x: Transform3D = got[0][1]; var v: PackedFloat32Array = f.view.buffer(1); ok(x.origin.distance_to(f._place_of(r.id)) < 0.05 and x.basis.x.is_equal_approx(Vector3(v[0], v[4], v[8])) and x.basis.z.is_equal_approx(Vector3(v[2], v[6], v[10])), "where it is drawn: %s" % x)
	# How much of each can throw a shadow at noon: what is higher than the sun's ray is when it begins to look for them. In the rays of a Mac, too
	var starts := func(path: String, pat: String) -> float: var m := RegEx.create_from_string(pat).search(FileAccess.get_file_as_string(path)); return float(m.get_string(1)) if m else 9.0
	var start: float = starts.call("res://scripts/rt/raygen.txt", "tlas, f, LOW, 0, 0, 0, o \\+ n \\* bias, ([0-9.]+)"); ok(start == starts.call("res://native/src/mac_rays.metal", "blocked\\(LOW, o \\+ n \\* bias, d, ([0-9.]+)f"), "the same on a Mac: %.2f" % start); var up: float = Data.sun_dir(0.5).y; var low := {}
	for k: String in Data.BEASTS:
		var vs := PackedVector3Array(); for m in Mats.model("beast_" + k): for i in m.mesh.get_surface_count(): vs.append_array(m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		var top := 0.0; for v3 in vs: top = maxf(top, v3.y)
		var from_: float = start if fx.layer.get("beast_%s/body" % k, 1) == 16 else 0.7; low[k] = snappedf(1.0 - from_ * up / top, 0.01)
	ok(low.lamb > 0.5 and low.fox > 0.5 and low.hare > 0.4 and low.raven > 0.2 and low.hart > 0.8, "the part of its height that throws a shadow at noon: %s" % low)
	# One that lies: its copy, which stands, goes down with it
	var g: Vector2 = p.p2() + Vector2(2, -5); for i in 16: f.swift(Stage.beasts(i * 0.1, [["lamb", g, 0.0, 4 if i > 2 else 0, 0.0, 0.0]])); f.step(0.1)
	var l: Array = f.bodies(p.pos, 120.0).filter(func(q): return q[0] == "beast_lamb"); var deep: float = f.view.buffer(0)[7] - l[0][1].origin.y if l else -1.0; ok(deep > 0.22 and deep < 0.28, "the copy of one that lies: %.2f m lower" % deep)
	p.within = true; f.step(0.0); w.rt._frame(); ok(not fx._dy.any(func(d): return String(d[0]).begins_with("beast_")), "none while you see the inside of a serpent"); p.within = false; ok(f._mms.all(func(m): return m.custom_aabb.has_volume()), "drawn wherever they are, though unused places lie in the middle of the world"); _leave(r); w.queue_free(); await get_tree().process_frame
## The dove shows manna, the hart lends its legs, a blow scares.
func test_beast_helps() -> void:
	var r: Dictionary = await _meadow("dove"); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; b.given = {dove = ["Coo", "Asher", 1], hart = ["Bucky", "Asher", 1]}; f.given = b.given.duplicate(true)
	s.players[1].pack = {raw_spice = 10}; s.request(1, "tame", [r.id]); r.see.call(0.7); ok(f.own() == "dove", "a dove"); ok(f.marks().is_empty() and f.pace() == 1.0, "nothing yet"); var o := Data.erg_center(0); p.pos = s.terrain.at(o + Vector2(20, 10)); s.players[1].pos = p.pos; r.see.call(0.3)
	r.key.call(KEY_ALT, true); r.see.call(1.5); r.key.call(KEY_ALT, false); var best := s.spice.nat.richest(p.p2(), 150.0); var l: Array = f.marks(); ok(l.size() == 1 and l[0][1] == "Coo" and Vector2(l[0][0].x, l[0][0].z).distance_to(best) < 0.1, "it shows where: %s, %s" % [l, best]); ok(w.hud._marks().any(func(m): return m[1] == "Coo"), "in the picture")
	p.pos = s.terrain.at(best + Vector2(4, 0)); r.see.call(0.1); ok(f.marks().is_empty(), "found"); f._scouted(best); f._now += 61.0; r.see.call(0.1); ok(f.marks().is_empty(), "or forgotten"); f._scouted(Vector2.INF); f._scouted(Vector2.INF); ok(_toasts(w).count("No manna near") == 1, "said once: %s" % [_toasts(w)])
	s.request(1, "send_off", []); var id := b.bring("hart", p.p2() + Vector2(1, 2), 1); s.request(1, "tame", [id]); r.see.call(1.0); ok(f.own() == "hart" and is_equal_approx(f.pace(), 1.12), "faster beside the hart: %.2f" % f.pace()); f.near.clear(); ok(f.pace() == 1.0, "not without it")
	var fox := b.bring("fox", p.p2() + Vector2(0, -2), 1); r.see.call(0.6); w.blow(p.pos + Vector3(0, 0, -1.5), Vector3.FORWARD); r.see.call(1.2); ok(beast_(b, fox).distance_to(p.p2()) > 7.0, "a blow scares it: %.1f m" % beast_(b, fox).distance_to(p.p2())); ok(f.herds().any(func(g): return g[0] == "fox" and g[2] == 1), "on the map: %s" % [f.herds()]); _leave(r); w.queue_free(); await get_tree().process_frame
## The page: eight cards. Whoever decides about the world puts names right.
func test_beast_page() -> void:
	var r: Dictionary = await _meadow("lion"); var w: World = r.w; var s: Sim = r.s; var h = w.hud; var says := func() -> Array: return h.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	s.join(2, "Bo").pos = r.p.pos; s.request(2, "name_ask", [r.id]); s.request(2, "name_give", ["lion", "Leo"]); r.see.call(0.6); h.open("deeds"); for i in 30: h._frame(0.05)
	var to: Array = h.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Beasts"); ok(to.size() == 1, "from the deeds"); if to: to[0].pressed.emit()
	for i in 30: h._frame(0.05)
	ok(h.tab == "beasts" and says.call().count("a beast without a name") == 7 and says.call().any(func(t): return t == "by Bo, day %d" % s.day()) and says.call().has("Raiders flinch at it."), "eight cards: %s" % [says.call()]); var e: Array = h.win.find_children("*", "LineEdit", true, false); ok(e.size() == 1 and e[0].text == "Leo", "one name to put right")
	var book: Feature = w.feature("chronicles"); var kept: Array = book.pages.duplicate(); book.pages.clear(); for q in [["named", "Leo"], ["named", "Leon"], ["fell", "Leo"]]: book.pages.append({key = q[0], line = "And Bo called it %s; and that was the name thereof." % q[1], day = 1, tex = null, kept = 0})
	if e: e[0].text_submitted.emit("Aslan")
	r.see.call(0.2); for i in 30: h._frame(0.05)
	ok(book.pages.map(func(q): return q.key + q.line[17]) == ["namedn", "fell;"] or book.pages.size() == 2 and "Leon" in book.pages[0].line and book.pages[1].key == "fell", "its page is gone, no other: %s" % [book.pages]); book.pages.clear(); book.pages.append_array(kept)
	ok(says.call().has("Day %d" % s.day()) and not says.call().any(func(t): return t.begins_with("by ")), "and nobody is behind the new one: %s" % [says.call()])
	ok(r.b.given.lion == ["Aslan", "", s.day()] and h.tab == "beasts", "put right: %s" % [r.b.given]); var off: Array = h.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Take the name away"); ok(off.size() == 1, "or taken away"); if off: off[0].pressed.emit()
	r.see.call(0.2); for i in 30: h._frame(0.05)
	ok(r.b.given.is_empty() and says.call().count("a beast without a name") == 8, "by everybody read"); h.close(); _leave(r); w.queue_free(); await get_tree().process_frame
# ---------------------------------------------------------------- the seventh day
## A world on the day of rest as Ada sees it, with friends: {s, w, p, f, go: both sides for so many seconds, said: what her machine asked for}
func _rest(names: Array, days := 6) -> Dictionary:
	var s := Sim.new(5); s.trust = true; s.raid_t = 1e9; s.storm_t = 1e9; s.days = days; s.clock = 0.4; s.time = days * 1440.0; s.fac.add("shack", Vector2i(-2, -2), 0); Settings.temp = true
	for i in names.size(): var q := s.join(i + 1, names[i]); q.pos = s.terrain.at(Vector2(8.0 + i * 2.0, 12.0)); q.fair = false
	Net.sim = s; Net.ready_peers = {}; var w := World.new(); add_child(w); w.set_process(false); var said := []; var hi := s.welcome(1); hi.you = 1; hi.pos = s.players[1].pos; w.setup(hi); var p := w.player; p.control = true
	s.emit = func(m, d, to = 0): said.append([m, d, to]); if to in [0, 1] or to < -1: w._on(m, d)
	var clock := [0.0]; var go := func(sec: float, dt := 0.02) -> void:
		for i in roundi(sec / dt):
			clock[0] += dt; var a: Sim.P = s.players[1]
			if clock[0] >= 0.0999: clock[0] = 0.0; s.tick(); w._on("state", s.slow_state()); w.ents.snapshot(s.time, s.ent_snapshot(), 1, 1)
			for q: Sim.P in s.players.values(): q.stamp = s.time
			if p.vehicle or p.worm: a.steer = Vector3(p.vpos.x, p.vy, p.vpos.y); a.steer_yaw = p.vyaw
			elif p.on == 0: a.pos = p.pos; a.yaw = p.body_yaw
			w.ents.crowd(Wire.unpack_people(Wire.pack_people(s.player_snapshot()))); w._process(dt); w.hud._frame(dt)
	var key := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	await get_tree().process_frame; go.call(0.3); return {s = s, w = w, p = p, f = w.feature("games"), go = go, said = said, key = key}
func _words(c: Node) -> String: return "\n".join(c.find_children("*", "Label", true, false).map(func(l): return l.text))
## What a game shows, and what it must not: who hides is on no list of anybody who could look for them.
func test_games_view() -> void:
	var G: GDScript = load("res://scripts/client/features/games.gd"); var at := Vector2(100, 40)
	ok(G.gate_passed(Vector2(100.5, 26.5), Vector2(99.5, 26.5), at), "a step past it, 13.5 m from its middle"); ok(not G.gate_passed(Vector2(100.5, 25.0), Vector2(99.5, 25.0), at), "15 m away it is not"); ok(G.gate_passed(Vector2(80, 38), Vector2(120, 38), at), "nor does a long step jump over it")
	var r: Dictionary = await _rest(["Ada", "Bo", "Cy"]); var s: Sim = r.s; var w: World = r.w; var f: Feature = r.f; var h = w.hud
	ok(not w.resting() and f.page() == [] and w.command("games") == null, "a day of work: no games"); s.parts.sabbath.begin(); r.go.call(0.3); ok(w.resting() and f.page() == ["games", "Games"], "rest"); ok(h.seen().size() == 3, "everybody is shown")
	s.request(2, "game_call", ["hide"]); r.go.call(0.2); ok(h.toasts.get_child(-1) != null and _words(h.toasts).contains("Bo calls hide and seek"), "called: %s" % _words(h.toasts)); s.request(1, "game_join", []); s.request(3, "game_join", []); ok(not f.playing(), "not yet"); r.go.call(20.2); ok(f.playing() and s.parts.games.phase == "set", "it begins")
	s.parts.games.seeker = [1]; s.parts.games._tell(); r.go.call(0.1); ok(w.hidden(2) and w.hidden(3) and not w.hidden(1), "two hide"); ok(h.seen() == [1], "on no radar and no map: %s" % [h.seen()]); var names: Array = h._marks().map(func(m): return m[1]); ok(not "Bo" in names and not "Cy" in names, "without names: %s" % [names])
	w.aura._process(0.02); ok(w.aura.multimesh.visible_instance_count <= 2, "and no light round them"); ok(f._dark.visible and not w.player.control, "who seeks sees nothing yet"); r.go.call(25.0); ok(not f._dark.visible and w.player.control and s.parts.games.phase == "run", "and then may look")
	s.parts.games.seeker = [2]; s.parts.games._tell(); r.go.call(0.1); ok(not w.hidden(1) and not w.hidden(2) and w.hidden(3) and h.seen() == [1, 2], "you know where you are, the finder is seen, others stay hidden from each other"); s.parts.games._found(3); r.go.call(0.1); ok(not w.hidden(3), "found is found"); _leave(r); w.free()
## While you play, a beast is nothing you could name, tame or send away, and has nothing for you. A field that is open closes.
func test_games_beasts() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo", "Cy"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var g: Games = s.parts.games; var f: Feature = w.feature("beasts"); var b: Beasts = s.parts.beasts; b._open(); s.parts.sabbath.begin(); r.go.call(0.3)
	var see := func(sec: float) -> void: for i in roundi(sec / 0.2): r.go.call(0.2); f.swift(b.swift(s.players[1]))
	var look := func(id: int) -> void: var d: Vector3 = f._place_of(id) + Vector3.UP * 0.6 - (p.pos + Vector3.UP * 1.66); p.first_person = true; p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.pos = s.terrain.at(Vector2(200, 0)); see.call(0.4); b.given.hart = ["Bucky", "Ada", 1]; f.given = b.given.duplicate(true); s.players[1].pack = {raw_spice = 5}; var hart := b.bring("hart", p.p2() + Vector2(0, 2), 1); s.request(1, "tame", [hart]); see.call(1.0); ok(f.mine == [hart, "hart"] and f.pace() > 1.1, "a hart of her own: %s, %.2f" % [f.mine, f.pace()])
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.request(3, "game_join", []); var fox := b.bring("fox", p.p2() + Vector2(0, -3), 1); see.call(0.6); f._open("fox"); Net.send("name_ask", [fox]); see.call(0.2); ok(f.open_ and b.asks.has("fox"), "a field is open while it is called")
	g.time_left = 0.0; see.call(0.4); ok(g.phase == "set" and not f.open_ and b.asks.is_empty(), "it closes when it begins"); g.seeker = [2]; g._tell(); g.time_left = 0.0; see.call(0.4); ok(g.phase == "run" and p.control and w.playing(), "she hides")
	var back: Vector3 = g.who[1].back; ok(beast_(b, hart).distance_to(Vector2(back.x, back.z)) < 6.0 and p.p2().distance_to(Vector2(back.x, back.z)) > 60.0, "the hart is where she was")
	for one in [["lamb", ""], ["ass", "Bill"]]:
		if one[1]: b.given[one[0]] = [one[1], "Bo", 1]; f.given = b.given.duplicate(true)
		var id := b.bring(one[0], p.p2() + Vector2(0, -3), 1); see.call(0.8); ok(f._place_of(id).is_finite(), "seen: " + one[0]); look.call(id); r.go.call(0.1); ok(not p.target.get("use", "") in ["name", "send"] and not str(p.target.get("text", "")).begins_with("Bill"), "no word over it: %s" % p.target)
	s.request(1, "send_off", []); s.players[1].pack = {raw_spice = 9}; f.mine = []; r.key.call(KEY_ALT, true); see.call(4.0); ok(not f._tamer.visible and not f.kneels() and b.mine.is_empty(), "on her knees nothing happens"); r.key.call(KEY_ALT, false)
	f.mine = [int(f.near[0]), "hart"]; ok(f.pace() == 1.0, "nor does a hart make her faster"); g._over([]); see.call(0.6); ok(not w.playing(), "over"); _leave(r); w.free()
## Your own machine says when you went through a gate, and says it again until the host has heard.
func test_games_race() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; s.parts.sabbath.begin(); r.go.call(0.3); var home := p.pos
	s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); r.go.call(0.2); ok(f._plate.visible and f._a.text == "Serpent race", "who joined sees how long it takes"); g.time_left = 0.0; r.go.call(0.3)
	ok(p.worm != 0 and w.ents.view[p.worm].sub == "young", "on a serpent"); ok(absf(angle_difference(p.yaw, w.ents.view[p.worm].yaw)) < 0.05, "looking the way it goes"); var at: Vector2 = p.vpos; r.go.call(1.0); ok(p.vpos.distance_to(at) < 0.01, "nobody moves before the start"); ok(f._count.visible and f._count.text in ["1", "2"], "counted down: %s" % f._count.text)
	r.go.call(2.2); ok(g.phase == "run" and not f._count.visible and p.vpos.distance_to(at) > 1.0, "off it goes"); ok(w.hud.goal()[0] == g._gates[0] and f._next == 0 and w.hud._marks().size() <= 1, "the first gate is lit and has the only mark"); var all_: Array = f.now.who; f.now.who = all_.filter(func(q): return q[0] != 1); ok(not f.playing() and not "Gate" in w.hud.goal(), "who only watches is sent to no gate: %s" % [w.hud.goal()]); f.now.who = all_; w.hud._hint(); ok(w.hud.hint.text == "", "no keys to read")
	var there := func(q: Vector2) -> void: var e: Dictionary = w.ents.view[p.worm]; e.pos = q; p.vpos = q; s.ents[g.who[1].ent].pos = q; f._was = q
	there.call(g._gates[0] - Vector2(0, 5)); r.go.call(0.9); ok(f._times.size() == 1 and g.who[1].score == 1 and f._next == 1, "through the first: %s %s" % [f._times, g.who[1].score])
	there.call(g._gates[1]); s.ents[g.who[1].ent].pos = Vector2.ZERO; g.who[1].score = 1; var away: Vector2 = g._gates[1]; f._times.append(f._t); f._asked = 0; r.go.call(0.1, 0.05); r.said.clear(); f._tell = 0.0; f._run_race(0.0); ok(f._times.size() == 2, "yours is seen before the host agrees")
	p.set_physics_process(false); for i in 8: f._clock += 0.6; g.who[1].score = 1; s.ents[g.who[1].ent].pos = Vector2.ZERO; f.now.who[0][1] = 1; f._run_race(0.0)
	ok(f._times.size() == 1 and away == g._gates[1], "and if it never does, once more through that one: %s" % [f._times])
	ok(w.hud.pad_mode() == "ride", "in the saddle"); p.command("use"); r.go.call(0.2); ok(p.worm != 0 and f._leave.visible, "a tap says how to leave"); ok(g.who.has(1), "and does nothing else")
	f._held = false; p._kept.clear(); p.command("use"); p._kept.clear(); f._held = true; r.go.call(1.1); ok(not g.who.has(1) or g.phase == "", "held it leads out"); r.go.call(0.4); ok(p.worm == 0 and p.pos.distance_to(home) < 3.0 and not f._plate.visible, "back where you stood: %s %s" % [p.pos, home]); ok(w.ents.view.values().all(func(e): return e.sub != "young"), "without a ghost"); _leave(r); w.free()
## The line stands still for seconds. What the host says no to is ridden again, what it only says late is not: nobody is ever behind the host.
func test_games_late() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; s.parts.sabbath.begin(); r.go.call(0.3)
	s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.3); p.set_physics_process(false); var me: Dictionary = g.who[1]; var e: Sim.Ent = s.ents[me.ent]
	var on := s.emit; var held := [false]; var kept := []; s.emit = func(m, d, to = 0):
		if held[0] and m in ["game", "gate_no"]: kept.append([m, d.duplicate(true), to])
		else: on.call(m, d, to)
	e.pos = Vector2(0, 0); f._through(0); held[0] = true; for i in 14: f._clock += 0.6; f._t += 0.6; f._run_race(0.0)   # 8 s and not a word
	ok(f._times.size() == 1 and me.score == 0, "silence is no answer: %s" % [f._times]); e.pos = g._gates[0]; f._clock += 0.6; f._run_race(0.0); ok(me.score == 1, "heard at last")
	held[0] = false; for q in kept: on.call(q[0], q[1], q[2])
	f._clock += 0.6; f._run_race(0.0); ok(f._times.size() == 1 and f._mine()[1] == 1 and f._asked == 0, "and nobody is sent back: %s %s" % [f._times, f._mine()])
	f._through(1); var t1: float = f._times[1]; f._t += 4.0; f._through(2); e.pos = Vector2.ZERO; for i in 9: f._clock += 0.6; f._run_race(0.0)
	ok(f._times.size() == 1, "refused is refused"); e.pos = g._gates[1]; s.request(1, "gate", [1, t1]); f._run_race(0.0); ok(f._mine()[1] == 2 and f._times == [f._times[0], t1], "counted after all: the time comes back: %s" % [f._times])
	for i in range(2, 7): e.pos = g._gates[i]; f._t += 5.0; f._through(i); f._clock += 0.6; f._run_race(0.0)
	e.pos = Vector2.ZERO; f._t += 5.0; f._through(7); var t: float = f._t; for i in 9: f._clock += 0.6; f._run_race(0.6)
	ok(f._times.size() == 7 and f._t > t + 5.0, "the clock went on while the last one was asked for: %.1f, then %.1f" % [t, f._t]); ok(f._home == 0.0, "nor is that a time"); f._t += 1.0; e.pos = g._gates[7]; f._through(7); w._process(0.02); ok(f._b.text == f.tenths(f._times[7]), "on the plate stands what counts: %s" % f._b.text); var last: String = f.tenths(f._times[7]); w._on("game", [{}]); w._on("game_end", ["race", [], 0.0]); ok(w.hud._later.any(func(q): return q[0] == last), "alone and slower than before: your time is told all the same: %s" % [w.hud._later]); _leave(r); w.free()
## A whole race over a line that drops everything for a while, places too, and is slow to say what it held back. Nothing is taken back, and the faster one wins.
func test_games_outage() -> void:
	for q in [[[2, 20.0, 3.0]], [[2, 20.0, 6.0]], [[1, 10.0, 6.0], [5, 60.0, 4.0]], [[7, 20.0, 3.0]]]:   # before which gate it begins, how many metres before it, seconds
		var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; s.parts.sabbath.begin(); r.go.call(0.3)
		s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.1); p.set_physics_process(false); f._t = 0.0; f._times.clear(); f._was = Vector2.INF
		var e: Sim.Ent = s.ents[g.who[1].ent]; var way := [e.pos] + Array(g._gates); way.append(way[-1] + (way[-1] - way[-2]).normalized() * 90.0); var sum := [0.0]; for i in range(1, way.size()): sum.append(sum[-1] + (way[i] as Vector2).distance_to(way[i - 1]))
		var dead: Array = q.map(func(o): var from: float = (sum[o[0] + 1] - o[1]) / Data.WORM_RIDE; return [from, from + o[2]]); var most := 0; var back := false; var kept := []; var on := s.emit; var out := [false]; s.emit = func(m, d, to = 0):
			if out[0]: kept.append([m, d.duplicate(true) if d is Array else d, to])
			else: on.call(m, d, to)
		var home: float = sum[8] / Data.WORM_RIDE; var t := 0.0; while g.phase == "run" and t < home + 15.0:
			t += 0.05; var u := minf(t * Data.WORM_RIDE, sum[-1]); var i := 1; while sum[i] < u: i += 1
			var at: Vector2 = way[i - 1].lerp(way[i], (u - sum[i - 1]) / (sum[i] - sum[i - 1])); p.vpos = at; w.ents.view[p.worm].pos = at; var gone: bool = dead.any(func(o): return t > o[0] and t < o[1]); out[0] = dead.any(func(o): return t > o[0] and t < o[1] + 1.0)
			if not out[0]: for k in kept: on.call(k[0], k[1], k[2])
			if not out[0]: kept.clear()
			if not gone: e.pos = at
			f._clock += 0.05; Net.sim = null if out[0] else s; f._run_race(0.05); Net.sim = s; back = back or f._times.size() < most; most = maxi(most, f._times.size()); if roundi(t * 20.0) % 2 == 0: s.time += 0.1; g.tick(0.1)
			for j in 8: if g.phase == "run" and g.who[2].score == j and t >= sum[j + 1] / Data.WORM_RIDE + 1.3: s.ents[g.who[2].ent].pos = g._gates[j]; s.request(2, "gate", [j, t])
		ok(not back and most == 8, "%s: no gate taken back, %d" % [q, most]); ok(g.wreaths.keys() == ["Ada"] and absf(g.best.get("Ada", 0.0) - home) < 0.8, "%s: the faster one has the wreath: %s, %s, ridden in %.1f s" % [q, g.wreaths.keys(), g.best, home]); _leave(r); w.free()
## The mark of a gate comes down its stem rather than leave the picture, at every size of the interface.
func test_gate_mark() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var g: Games = s.parts.games; var h = w.hud; s.parts.sabbath.begin(); s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.3); p.set_physics_process(false); var l := g._gates; var size := get_window().content_scale_factor
	for ui in [1.0, 1.2, 1.4]:
		get_window().content_scale_factor = ui; await get_tree().process_frame; var jump := 0.0; var lost := 0; var count := 0
		for i in range(1, 8):
			r.f._times.resize(i); var a := l[i - 1]; var d := (l[i] - a).normalized(); var last := Vector2.INF; var e: Dictionary = w.ents.view[p.worm]; e.yaw = atan2(-d.x, -d.y)
			for k in 280:
				e.pos = a + d * k * 0.35; if e.pos.distance_to(l[i]) < 26.0: break
				p.vpos = e.pos; p.pos = w.terrain.at(e.pos); p.yaw = e.yaw + 0.22 * sin(k * 0.05); p.pitch = -0.1 + 0.06 * sin(k * 0.031); p._camera(1.0 / 60.0); var m: Array = h._gate_mark(h.goal(), (e.pos as Vector2).distance_to(l[i])); if k < 60: continue   # the camera has come to rest
				count += 1; lost += int(m[1] == Vector2.INF); if last.is_finite(): jump = maxf(jump, last.distance_to(m[0]))
				last = m[0]
		ok(count > 500 and lost == 0 and jump < 30.0 / ui, "size %.1f: %d of %d without its stem, largest step %.0f px" % [ui, lost, count, jump])
	get_window().content_scale_factor = size; _leave(r); w.free()
## What can still be had is offered, what cannot is grey. And a time is remembered whoever won.
func test_games_late_calls() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; var h = w.hud; s.parts.sabbath.begin(); r.go.call(0.3); h.toggle("games")
	var free := func(says: String) -> bool: var l: Array = h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == says and not q.disabled); return not l.is_empty()
	for q in [[21.0, true, true], [19.0, false, true], [14.0, false, false]]: s.parts.sabbath.time_left = q[0]; w._on("state", s.slow_state()); h._live(); ok(free.call("Call") == q[1] and free.call("Work on") == q[2], "%.0f s left: %s" % [q[0], q])
	h.close(); s.parts.sabbath.time_left = 192.0; var own := s.spawn("harvester", Vector2(30, 260)); own.maxhp = 600.0; own.hp = 600.0; p.pos = s.terrain.at(Vector2(33, 260)); r.go.call(0.3); p.enter(own.id, own.pos, 0.0); Net.send("enter", [own.id]); r.go.call(0.3); h._hint(); ok(h.hint.text.ends_with("Rests for another " + UI.clock(w.feature("sabbath").rest)), "how long it rests: " + h.hint.text); p.command("use"); r.go.call(0.3)
	f.best = {}; s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.3); p.set_physics_process(false); var ada: Sim.Ent = s.ents[g.who[1].ent]; var bo: Sim.Ent = s.ents[g.who[2].ent]; var emit := s.emit
	s.emit = func(m, d, to = 0): emit.call(m, d.duplicate(true) if d is Array else d, to)
	f.best = {}; for i in 8: ada.pos = g._gates[i]; f._t = 6.0 * (i + 1); f._through(i); f._clock += 0.6; f._run_race(0.0); bo.pos = g._gates[i]; s.request(2, "gate", [i, 5.0 * (i + 1)])
	r.go.call(1.5); ok(g.phase == "" and g.wreaths.keys() == ["Bo"] and f.best == {Ada = 48.0, Bo = 40.0}, "second, and your best is written down: %s" % [f.best]); _leave(r); w.free()
## A digit is a sword until the question has been read, and nobody answers what is covered.
func test_votes_digit() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f = w.feature("votes"); var h = w.hud; s.parts.votes.ask("x", "Yes?", ["Yes", "No"], [1], 30.0, func(_r, _v): pass); r.go.call(0.1); ok(f.asks(), "asked")
	var one := func() -> int: p.weapon = 0; r.key.call(KEY_1, true); r.key.call(KEY_1, false); return f.picked
	ok(one.call() == -1 and p.weapon == 1, "pressed a moment too early it is a sword"); r.go.call(0.4); ok(one.call() == -1, "0.5 s"); h.covered = true; r.go.call(0.02); w.feature("games")._dark.visible = true; var under: bool = f.asks(); ok(not under and one.call() == -1, "nor under covered eyes"); w.feature("games")._dark.visible = false; h.covered = false; r.go.call(0.5); ok(one.call() == 0 and p.weapon == 0, "read, and answered"); _leave(r); w.free()
## Whoever lies fallen answers like everybody else, but calls no game. And whoever plays does not kneel over the fallen.
func test_fallen_games() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo", "Cy"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f = w.feature("votes"); var h = w.hud; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; s.parts.sabbath.begin(); r.go.call(0.3)
	s.kill_player(a); r.go.call(0.3); ok(p.dead and w.feature("lazarus").bodies.has(1), "fallen"); s.parts.votes.ask("x", "Yes?", ["Yes", "No"], [1, 2], 30.0, func(_r, _v): pass); r.go.call(1.0); ok(f.hears(), "still asked"); r.key.call(KEY_1, true); r.key.call(KEY_1, false); ok(f.picked == 0, "and answers")
	var call_ := func() -> Array: return h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == "Call")
	s.parts.votes.drop("x"); h.toggle("games"); r.go.call(0.1); ok(h.win and call_.call().size() == 4 and call_.call().all(func(q): return q.disabled), "nothing to call"); s.parts.lazarus.raise(a, b, 1); r.go.call(1.5); ok(not p.dead and call_.call().any(func(q): return not q.disabled), "until they are up"); h.close()
	s.kill_player(b); b.pos = p.pos + Vector3(0.8, 0, 0); r.go.call(0.3); ok(w.feature("lazarus").beside() == 2, "one lies there"); s.request(1, "game_call", ["hide"]); s.request(3, "game_join", []); s.parts.games.time_left = 0.0; r.go.call(0.3); ok(w.playing(), "a game")
	p.pos = b.pos + Vector3(0.8, 0, 0); r.go.call(0.2); ok(w.feature("lazarus").beside() == 0 and p.target.get("use", "") != "bear", "in which nobody is borne")
## What you ask for shows at once, and only where it can be had.
func test_games_window() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; var h = w.hud; s.parts.sabbath.begin(); r.go.call(0.3); s.request(1, "game_call", ["hide"])
	var sky = w.sky; sky.gold = 0.0; var moon: Color = sky._tint(0.0, -0.5); sky.gold = 1.0; ok(sky._tint(0.0, -0.5) == moon and sky._tint(0.0, 0.5) != moon, "the gold of the day is not in the night")
	g._clear(); g._tell(); r.go.call(0.2); h.toggle("games"); var line := "Pranks are always allowed in games."; ok(_words(h.win).contains(line), "said where it is so"); var b: Array = h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == "Call")
	var sent := s.emit; s.emit = func(_m, _d, _to = 0): pass
	b[0].pressed.emit(); r.go.call(0.02); ok(b[0].text == "Joined" and b[0].disabled, "called and in it, before the host has said so: %s" % b[0].text); s.emit = sent; g._clear(); g._tell(); r.go.call(2.0)
	s.rules.pranks = false; w._on("state", s.slow_state()); h._rebuild(); await get_tree().process_frame; ok(not _words(h.win).contains(line), "not where the host has none"); h.close()
	s.request(1, "game_call", ["derby"]); s.request(2, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.time_left = 0.0; r.go.call(0.3); ok(f.playing() and f.both(2), "both in it"); ok(not s.may_prank(s.players[1], s.players[2]) and not w.may_prank(2), "and a game brings none in there")
	s.rules.pranks = true; w._on("state", s.slow_state()); ok(s.may_prank(s.players[1], s.players[2]) and w.may_prank(2), "but elsewhere it does")
	ok(h._where("harvester").is_empty() or not w.ents.view.values().any(func(e): return e.sub == "lent" and e.pos == h._where("harvester")[0]), "no guide leads there"); ok(not Discord.works(w).contains("harvester"), "nor does the crew own it: " + Discord.works(w))
	w.command("games"); ok(h.win == null, "no window in a game"); h.open("airfield"); var cards := _words(h.win); ok(w.ents.view.values().any(func(e): return e.sub == "lent") and not cards.contains("m away"), "what is lent is nobody's: %s" % cards); h.close()
	s.emit = func(_m, _d, _to = 0): pass
	p.command("use"); p._kept.clear(); f._held = true; r.go.call(1.1); ok(not g.who.has(1) and f._leave.visible and f._ring.value >= 1.0, "led out, and shown: %.2f" % f._ring.value); f.use({}); r.go.call(0.3); ok(not f._held and f._leave.visible, "asked once"); s.emit = sent; g._tell(); r.go.call(0.1); ok(not f._leave.visible, "until it is so"); _leave(r); w.free()
func test_games_derby() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; var own := s.spawn("harvester", Vector2(30, 260)); own.maxhp = 600.0; own.hp = 600.0
	p.pos = s.terrain.at(Vector2(33, 260)); r.go.call(0.3); p.enter(own.id, own.pos, 0.0); Net.send("enter", [own.id]); r.key.call(KEY_W, true); var at := p.vpos; r.go.call(1.0); ok(p.vpos.distance_to(at) > 1.0, "it drives on a day of work"); s.parts.sabbath.begin(); r.go.call(3.0); at = p.vpos; r.go.call(0.6); ok(p.vpos.distance_to(at) < 0.05, "and rests on the seventh: %.2f m" % p.vpos.distance_to(at)); w.hud._hint(); ok(w.hud.hint.text.contains("Rests for another"), "it says so")
	var old := s.spawn_worm(own.pos); old.state = "approach"; old.pos = p.vpos + Vector2(60, 0); r.go.call(0.8); ok(p.vpos.distance_to(at) > 0.5, "but not with a serpent behind you"); s.ents.erase(old.id); r.key.call(KEY_W, false)
	s.request(1, "game_call", ["derby"]); g.time_left = 0.0; r.go.call(0.4); ok(p.vehicle == g.who[1].ent and p.vehicle != own.id, "in a borrowed one"); r.go.call(3.0); ok(g.phase == "run" and f._b.text == "4 left", f._b.text)
	var foe: Dictionary = {}; for e in w.ents.view.values(): if e.sub == "lent" and e.id != p.vehicle: foe = e
	for m: Dictionary in g._marks.values(): m.pace = 0.0
	var me: Dictionary = w.ents.view[p.vehicle]; f._seen = {me.id: [p.vpos, Vector2(0, -8)], foe.id: [foe.pos, Vector2.ZERO]}; foe.pos = p.vpos + Vector2(0, -4.0); var was := p.trauma; var x := p.vpos; f._bump(me, foe, 0.02); ok(p.trauma > was + 0.2, "you feel it at once"); for i in 10: w.ents.ride.crawl(0.0, 0.0, 9.5, true, 5.0, 0.02)
	p._drive(0.02); ok(p.vpos.y > x.y + 0.05, "and are thrown back: %.2f m" % (p.vpos.y - x.y)); r.said.clear(); p.vpos = g.spot + Vector2(0, 60); w.ents.view[p.vehicle].pos = p.vpos; w.ents.ride.take(p.vpos, 0.0, 0.0); r.go.call(0.9); ok(p.vehicle == 0 and (g.phase == "" or g.who[1].out), "out of the ring is out"); r.go.call(0.4); _leave(r); w.free()
func test_games_seek() -> void:
	var r: Dictionary = await _rest(["Ada", "Bo", "Cy"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var g: Games = s.parts.games; s.parts.sabbath.begin(); r.go.call(0.3)
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.request(3, "game_join", []); g.time_left = 0.0; r.go.call(0.3); g.seeker = [1]; g._tell(); g.time_left = 0.0; r.go.call(0.3); ok(g.phase == "run" and f._a.text == "2 hidden", f._a.text)
	var bo: Sim.P = s.players[2]; var cy: Sim.P = s.players[3]; var T := Vector2(30, 40); for i in 40: if s.terrain.is_rock(T.x, T.y) and s.fac.at(Factory.tile(s.terrain.at(T + Vector2(0, -2)))) == null: break
	cy.pos = s.terrain.at(T + Vector2(20, 0)); bo.pos = s.terrain.at(T + Vector2(0, -4)); p.pos = s.terrain.at(T); p.first_person = true; p._in = 1.0; r.go.call(0.6); f._look = 0.0
	var look := func(to: Vector3) -> void: var d: Vector3 = to - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1, 1))
	# whoever seeks has only their own eyes, whatever they chose, and has it back afterwards
	var eyes: bool = Settings.v.eyes; var off := func() -> float: return p.cam.global_position.distance_to(p.pos + Vector3.UP * 1.6)
	g.seeker = [2]; g._tell(); p.see(false); p.dist = 9.0; p.command("overview"); r.go.call(1.0); ok(off.call() > 15.0, "who hides may look from above: %.1f m" % off.call()); g.seeker = [1]; g._tell(); r.go.call(0.1); ok(p.seeing() and p.inside() and off.call() < 0.7, "who seeks may not, from that moment: %.1f m" % off.call())
	for q in ["overview", "V", "wheel", "farther", "likeness", "focus", "carve"]:
		match q:
			"overview": p.command("overview")
			"V": r.key.call(KEY_V, true); r.key.call(KEY_V, false)
			"wheel": for i in 6: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_DOWN; e.pressed = true; p._unhandled_input(e)
			"farther": p.pad_do("farther", true)
			"likeness": w.hud.open("likeness")
			"focus": p.focus = p.pos + Vector3.UP * 9.0
			"carve": w.feature("tablets")._carve()
		r.go.call(0.6); ok(off.call() < 0.7, "%s shows no more: %.1f m" % [q, off.call()]); ok(w.hud.hint.text.find("{overview}") < 0 and w.hud.hint.text.find("above") < 0, "nor is it offered: " + w.hud.hint.text)
		if q == "carve": w.feature("tablets").unhang()
		w.hud.close(); p.focus = Vector3.INF; p.control = true; g.who[3].t = 0.0   # Cy stands far out
	ok(p.dist == 9.0 and p.overview and not p.first_person and not Settings.v.eyes, "none of it is forgotten: %.1f %s %s" % [p.dist, p.overview, p.first_person])
	var was := s.emit; s.emit = func(_m, _d, _to = 0): pass
	f.now = {}; r.go.call(1.0); ok(off.call() > 15.0, "and it is back when the game is gone, however it went: %.1f m" % off.call()); s.emit = was; g._tell(); p.overview = false; p.see(eyes); p.first_person = true; r.go.call(0.6); f._look = 0.0; g.who[3].t = 0.0
	look.call(bo.pos + Vector3.UP); p.yaw += 0.6; r.go.call(0.3); look.call(bo.pos + Vector3.UP); p.yaw += 0.6; r.go.call(1.0); ok(f._look == 0.0 and w.hidden(2), "beside him it says nothing")
	look.call(bo.pos + Vector3.UP); r.go.call(0.4); ok(f._look > 0.1 and f._eye.visible and w.hidden(2), "a ring closes: %.2f" % f._look); r.go.call(0.6); ok(not w.hidden(2) and 2 in g.seeker, "found"); ok(_words(w.hud.toasts).contains("You found Bo"), "and said once: %s" % _words(w.hud.toasts))
	var toasts := []; w.hud.toasts.child_entered_tree.connect(func(t): toasts.append(t)); f._find(3); ok(w.hud.seen().has(3) and not 3 in g.seeker, "20 m away for the host"); r.go.call(0.3); ok(not 3 in g.seeker and w.hud.seen().has(3), "refused, and still found for me"); r.go.call(1.5); ok(g.phase == "", "asked again until the host agrees"); ok(toasts.size() == 1, "said once: %d" % toasts.size())
	# once more, and touched
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.request(3, "game_join", []); g.time_left = 0.0; r.go.call(0.1); g.time_left = 0.0; r.go.call(0.1); g.seeker = [1, 2]; g._tell(); p.pos = s.terrain.at(T); cy.pos = s.terrain.at(T + Vector2(20, 0)); r.go.call(0.3); ok(g.phase == "run" and w.hidden(3), "hidden again")
	p.yaw += 2.0; cy.pos = s.terrain.at(p.p2() + Vector2(0.8, 0)); r.go.call(0.3); r.go.call(0.4); ok(g.phase == "" and "Bo" not in g.wreaths and toasts.size() > 1, "touched is found, too: %s %s" % [g.phase, g.wreaths]); _leave(r); w.free()
## `host_timescale` is about the world: the host does as many ticks as its clock asks for, and whoever stands at the door is waited for by the clock on the wall.
func ran_(s: Sim, scale: float, fps: float) -> float:
	Engine.time_scale = scale; Net._acc = 0.0; var t := s.time; for i in int(fps): Net._process(scale / fps)
	Engine.time_scale = 1.0; return s.time - t
func test_net_scaled_ticks() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; await get_tree().process_frame
	for q in [[10.0, 60.0], [10.0, 15.0], [4.0, 15.0], [1.0, 30.0]]: var got := ran_(s, q[0], q[1]); ok(absf(got / q[0] - 1.0) < 0.06, "%d times as fast at %d pictures: %.1f s in one" % [q[0], q[1], got])
	var slow := ran_(s, 1.0, 2.0); ok(absf(slow - 0.8) < 0.11, "a host that stood for half a second still does not catch all of it up: %.1f s" % slow); ok(Engine.time_scale == 1.0, "and time is as it was"); Net.stop(false)
func waited_(scale: float) -> int:
	Engine.time_scale = scale; var done := [false]; Net._wait(0.3).connect(func(): done[0] = true); var k := 0
	while not done[0] and k < 200: await get_tree().process_frame; k += 1
	Engine.time_scale = 1.0; return k
func test_net_scaled_door() -> void:
	var one: int = await waited_(1.0); var ten: int = await waited_(10.0); var tenth: int = await waited_(0.1); ok(one >= 15 and one <= 21, "0.3 s at the door: %d pictures" % one); ok(absi(ten - one) <= 1 and absi(tenth - one) <= 1, "the same however fast the world goes: %d and %d" % [ten, tenth])

## A party of that house comes for a harvester you drive, over a line that takes `lag` seconds each way: what the host says arrives late, and so
## does where you steer. Gives what `go` and the rest need, with the raiders standing `far` metres beside it.
func _hunted(sub: String, lag := 0.0, far := 14.0) -> Dictionary:
	var r: Dictionary = await _rest(["Asher"], 0); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var wr: Wrath = s.parts.wrath; r.f = w.feature("wrath"); s.time = 0.0; s.worm_cd = 1e9; var c := Data.erg_center(1)
	var h := s.spawn("harvester", c, sub); h.maxhp = 1e9; h.hp = 1e9; h.driver = 1; h.quiet = 1e9; var me: Sim.P = s.players[1]; me.vehicle = h.id; me.pos = s.terrain.at(h.pos); me.steer = Vector3(h.pos.x, 0, h.pos.y); w._on("state", s.slow_state()); w.ents.snapshot(s.time, s.ent_snapshot(), 1, 1); p.enter(h.id, h.pos, 0.0)
	var down := []; var up := []; var T := {t = 0.0, tick = 0.0, slow = 0.0}; s.emit = func(m, d, to = 0): r.said.append([m, d, to]); if to in [0, 1] or to < -1: down.append([T.t + lag, w._on.bind(m, d)])
	r.go = func(sec: float, each := Callable(), dt := 0.02) -> void:
		for i in roundi(sec / dt):
			T.t += dt; T.tick += dt; if p.vehicle: up.append([T.t + lag, p.vehicle, Vector3(p.vpos.x, p.vy, p.vpos.y), p.vyaw, p.dig])
			while up and up[0][0] <= T.t + 0.001: var q: Array = up.pop_front(); if me.vehicle == q[1]: me.steer = q[2]; me.steer_yaw = q[3]; s.ents[q[1]].dig = q[4] and s.ents[q[1]].chain == 0
			if me.vehicle == 0: me.pos = p.pos
			me.stamp = s.time; if T.tick >= 0.0999: T.tick = 0.0; T.slow += 0.1; s.tick(); down.append([T.t + lag, w.ents.snapshot.bind(s.time, s.ent_snapshot(), 1, 1)]); if T.slow >= 0.499: T.slow = 0.0; down.append([T.t + lag, w._on.bind("state", s.slow_state())])
			while down and down[0][0] <= T.t + 0.001: down.pop_front()[1].call()
			w.ents.crowd(Wire.unpack_people(Wire.pack_people(s.player_snapshot()))); w._process(dt); w.hud._frame(dt)
			if each.is_valid(): each.call()
	r.h = h; r.wr = wr; r.me = me
	r.come = func() -> int:
		wr._ask[1] = {what = "dig", id = h.id}; wr.parties = 1; wr._set_out(1); var id: int = wr.bands.keys().back(); wr.bands[id].t = 0.0; wr._come(id, wr.bands[id]); var count := 0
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
		ok(worst[0] < 0.01 and worst[1] < 0.12, "%s: full throttle moves it by %.3f m, drawn %.3f m" % [what, worst[0], worst[1]]); ok(not p.dig and p.helm.y > 0.9 and f.tug > 0.9, "%s: the lever is down all the same" % what)
		ok(w.hud.hint.text.contains("{use} get out") and w.hud.hint.text.contains(UI.clock(f.left(h.id))) and f.left(h.id) < 180.0, "%s says how long: %s" % [what, w.hud.hint.text])
		# out at once, whoever holds it, and in again
		p._use(); ok(p.vehicle == 0, "%s: out at once" % what); r.go.call(0.4); ok(r.me.vehicle == 0 and f.marks().size() == 1 and f.marks()[0][1] == "Chains " + UI.clock(f.left(h.id)), "%s: and it stands over it: %s" % [what, f.marks()])
		r.me.vehicle = h.id; h.driver = 1; p.enter(h.id, h.pos, h.yaw); r.go.call(0.4); ok(p.vpos.distance_to(at) < 0.03, "%s holds whoever climbs in" % what)
		# your last blow frees it, before the host has heard of it
		for e in s.parts.wrath.of_band(h.chain): w.ents.fallen[e.id] = w.ents.now + 3.0; w.ents.view.erase(e.id)
		ok(not f.holds(h.id), "%s: free with the last of them" % what); for e in s.parts.wrath.of_band(h.chain): s.hurt_enemy(e, 1e9, 1)
		r.go.call(2.5); ok(h.chain == 0 and p.vpos.distance_to(at) > 3.0 and h.pos.distance_to(p.vpos) < 3.0, "%s drives on, %.1f m by now, for the host %.1f m" % [what, p.vpos.distance_to(at), h.pos.distance_to(at)]); ok(f.chained.is_empty(), "%s: nothing is left of it" % what)
		for k in [KEY_W, KEY_A]: r.key.call(k, false)   # or whoever comes next walks off
		_leave(r); w.free()
