extends "res://tests/view_spec.gd"
## Lines that are slow or cut, hosts that leave, worlds online and updates.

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
## The same id twice: a game that crashed is silent, and its place is taken over. One that still speaks was started twice on one machine.
func test_again() -> void:
	var s := Sim.new(5); Net.sim = s; var A := "00000000000000aa"; var h := s.join(1, "Host", A); var p := s.join(2, "Asher", "00000000000000bb"); var at_now := Time.get_ticks_msec(); Net.ready_peers = {1: true, 2: true}; Net.ears = {1: true, 2: true}
	h.heard = at_now - 60000; ok(Net._again(A) == "", "the host's own game cannot be gone"); ok(s.players.size() == 2, "and stays")
	Net._apply_state(2, [Vector3.ZERO, 0.0, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, 1.0, 0, 0.0]); ok(p.heard >= at_now, "every word counts"); ok(Net._again("00000000000000BB") == "" and Net.ready_peers.has(2), "it still speaks: the new one is a stranger")
	p.heard = Time.get_ticks_msec() - 2100; ok(Net._again("00000000000000BB") == "00000000000000BB" and not Net.ready_peers.has(2), "silent for 2 s: its place is free, and it hears nothing more"); ok(Net.ears == {1: true}, "no voices either"); ok(Net._again("cccccccccccccccc") == "cccccccccccccccc", "somebody else"); ok(Net._again([5]) == "", "nonsense")
	Net.welcome_to(3, "Asher", "00000000000000bb"); ok(not s.players.has(2) and s.players[3].name == "Asher" and s.players[3].heard > Time.get_ticks_msec() + 5000, "taken over. While they load nobody counts them as silent")
	Net.sim = null; Net.ready_peers = {}; Net.ears = {}
	var had = Settings.profile.id; Settings.profile.id = "x"; var a: String = Settings.me(); ok(SimRoster.hex_id(a) == a and a != "" and Settings.me() == a and Settings.profile.id == a, "a machine has one id: made once"); Settings.profile.id = had; Settings.save_in = -1.0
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
		if version != Data.VERSION: turn_away(id, "Version mismatch: host runs %s" % Data.VERSION); return
		welcome_to(id, name_)
## A game with our number and ids, from before builds told each other what they can do. As a host it has no parts to greet with.
class IdNet extends OldNet:
	func _ready() -> void:
		super(); for c in multiplayer.connected_to_server.get_connections(): multiplayer.connected_to_server.disconnect(c.callable)
		multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, my_name, "%s %s" % [Data.VERSION, who if who != "" else "-"]))
	@rpc("any_peer", "reliable") func _hello(name_: String, version: String) -> void:
		var id := multiplayer.get_remote_sender_id(); if ready_peers.has(id): return
		if version.get_slice(" ", 0) != Data.VERSION: turn_away(id, "Version mismatch: host runs %s" % Data.VERSION); return
		var had := sim.parts.duplicate(); sim.parts.clear(); welcome_to(id, name_, version.get_slice(" ", 1)); sim.parts.merge(had)   # the rules need them with the next second
## Two games in one: what the guest is told, "in" or why not, and "" if nobody answers it. Between real connections, since a call with an argument too many is lost there.
func _knock(host: Node, guest: Node, id: String) -> String:
	var said := [""]; for q in [["HallA", host], ["HallB", guest]]: var hall := Node.new(); hall.name = q[0]; add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); q[1].name = "Net"; hall.add_child(q[1])
	host.dedicated = true; host.awake = true; var port: int = Door.open(func(p): return host.host({seed = 5, name = "door"}, true, p), ok); guest.who = id; guest.my_name = "Asher"
	guest.message.connect(func(m, _d): if m == "welcome": said[0] = "in"); guest.failed.connect(func(t): said[0] = t); guest.join("127.0.0.1", port)
	var end := Time.get_ticks_msec() + 5000; while said[0] == "" and Time.get_ticks_msec() < end: await get_tree().process_frame
	if said[0] == "in": var p: Sim.P = host.sim.players.values()[0]; said[0] = "in as %s, %s" % [p.name, "known" if host.sim.folk.has(p.id) and p.id != host.sim.roster.folk_key(id) else "not known"]
	host.stop(); guest.stop(); for q in [host, guest]: q.get_parent().free()
	return said[0]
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
	var x: Dictionary = q[-1][1].duplicate(true); var y: Dictionary = bytes_to_var(var_to_bytes(s.views.slow_state())); for k in ["time", "clock", "players", "raid_t", "threat"]: x.erase(k); y.erase(k)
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
	ok(await _within(5.0, func(): most[0] = maxi(most[0], c._box.size()); return not c._boxed.is_empty()), "it has begun"); var ic: int = c.my_id(); host.emit_message("toast", ["first"], ic); host._greet(ic, false); host.emit_message("toast", ["second"], ic); host.emit_message("toast", ["third"], ic)
	ok(await _within(5.0, func(): return lc.msgs.any(func(q): return q[0] == "toast" and q[1] == ["third"])), "all of it comes"); var heard: Array = lc.msgs.filter(func(q): return q[0] in ["welcome", "toast"]).map(func(q): return q[1][0] if q[0] == "toast" else "welcome")
	ok(heard.slice(-3) == ["welcome", "second", "third"] and (heard.size() == 3 or heard == ["welcome", "first", "welcome", "second", "third"]), "in the order it was said: %s" % [heard]); ok(lc.msgs.filter(func(q): return q[0] == "welcome")[-1][1].buildings.size() == s.fac.all.size(), "nothing is missing"); ok(host._load.is_empty() and c._boxed.is_empty() and c._after.is_empty(), "and nothing left over")
	host.stop(); ok(host.stands.is_empty() and host._told.is_empty(), "nothing is left of it"); for g in [a, b, c]: g.stop(); g.get_parent().free()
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
	ok(await _within(3.0, walk.bind(3.0, 7.0, func(): return host.ears.size() == 2 and old.views.looks().size() == 2 and old.players[ia].stamp == 7.0 and la.people > 0 and la.ents > 0 and la.msgs.any(func(q): return q[0] == "ears" and q[1].size() == 2))), "both play"); ok(old.players[ib].name == "Asher 2", "one is the second of that name")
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
	b.hold = true; host.emit_message("toast", ["of the old world"], ib); ok(await _within(5.0, func(): return not b._late.is_empty()), "somebody's world is still being made")   # what they are told until then waits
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
	var had: int = Settings.profile.planets; w.player.clock = 12.0; Voice.muted = {7: true}; w.guess.spent.append([1, {plate = 5}, 0.0]); w.hud.open("map"); w.stuck = {3: "flood"}; w.player.on = 0; var sim := Net.sim; Stage.shrines(sim, 3); sim.parts.land.fix(1.0); var folk: Multitude = sim.parts.multitude; folk.love = {You = 70.0}; folk._gather(); w.on_message("multi", [30, folk.shrines, 1, PackedInt32Array([0]), 1.0, 50.0, true, PackedInt32Array([5]), 7.0, true]); w.feature("multitude").step(0.1); ok(w.feature("multitude").crowd.count() == 30, "pilgrims"); sim.hush = true; ok(await _within(2.0, func(): return Net._still), "silence"); w.features.flood.state({phase = Flood.LAND}); ok(not w.hud.visible and Net.quiet == -1.0, "nothing on the screen, and no worry about the host")
	var dis := Discord.new(); dis.main = m; dis.pipe = Pipe_.new(); dis._process(5.0); var began := dis._began; var was: int = dis.pipe.said.size(); ok(was == 1 and not dis.pipe.said[0].contains("title screen"), "Discord knows what you do")
	sim.heir = Sim.new(6, 0, 2); var gap := [0]; var stands := func() -> bool:
		if m.world == null: gap[0] += 1; dis._process(5.0)
		return m.world != null and not is_same(m.world, w) and not Net.hold
	ok(await _within(20.0, stands), "the next one stands"); ok(gap[0] > 0 and dis.pipe.said.size() == was, "and says nothing new on the way: %s" % [dis.pipe.said.slice(was)]); dis._process(5.0); ok(dis._began == began and not dis.pipe.said.back().contains("title screen"), "the time you play goes on"); dis.free(); var x: World = m.world; ok(not is_instance_valid(w) and here.call() == 1, "and the old one is gone")
	ok(x.planet == 2 and x.terrain.seed == 6 and x.player.clock >= 12.0 and x.hud.visible and x.hud.win == null and x.guess.spent.is_empty() and x.stuck.is_empty(), "nothing came along but the clock: %.1f" % x.player.clock); ok(Voice.w == x and Voice.muted.has(7) and not Voice.over, "whom I do not want to hear"); ok(Settings.profile.planets == had + 1 and Settings.achievements.has("ng_plus"), "a second garden")
	var many := x.feature("multitude"); ok(many.crowd.count() + many.crowd.leaving() == 0 and many.shrines.is_empty() and many.lead == 0 and not many.alarm and not many._dark and many._behind == 0.0 and many._ate.is_empty() and many._solid.is_empty() and many._now < 30.0 and x.fac.water == -INF, "and none of the pilgrims, nor their time: %.1f" % many._now); ok(Net.sim.parts.multitude.love.is_empty(), "nor what they thought of anybody")
	ok(is_instance_valid(Crossing.now) and Crossing.now.leaving and not is_instance_valid(Loading.now), "behind the light, and no loading picture"); ok(await _within(4.0, func(): return not is_instance_valid(Crossing.now)), "which fades"); ok(Net.sent == Net.sim.players[1].seq, "every request is counted")
	# somebody whose machine is so slow that yet another one begins before this one stands
	var d: Dictionary = Net.sim.views.welcome(1); d.merge({you = 1, pos = x.player.pos, over = true}); m._on("welcome", d.merged({planet = 3}, true)); await get_tree().process_frame; await get_tree().process_frame; ok(m.next != null and Net.hold and here.call() == 1, "on the way"); m._on("welcome", d.merged({planet = 4}, true)); ok(await _within(20.0, func(): return m.world != null), "stands"); ok(m.world.planet == 4 and here.call() == 1 and m.next == null and not Net.hold, "the last one counts")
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
		ok(g[1] == "in" and not p.fair and not lift.call(p) and p.on == 0, "%s: nobody lifts them while they load" % host_name); ok(s.views.slow_state().players.filter(func(q): return q[0] == p.peer)[0][10] == false, "and nobody is offered to")
		for word in [false, true]:
			g[0].send("fair", [word]); var end := Time.get_ticks_msec() + 3000; while (not p.seq or p.fair != word) and Time.get_ticks_msec() < end: await get_tree().process_frame
			await get_tree().create_timer(0.1).timeout; ok(p.fair == word and lift.call(p) == word, "%s: their word is %s" % [host_name, word]); s.seats.let_go(p)
		p.heard = Time.get_ticks_msec() - 3000; var back := await _guest(port, "Abel", id); p = of.call(); ok(s.players.size() == 2 and back[1] == "in" and p.name == "Abel" and not p.fair and not lift.call(p), "%s: nor when they come back" % host_name)
		host.stop(); for q in [g, back]: q[0].stop()
		for q in [g, back]: q[0].get_parent().free()
		hall.free()
	Settings.temp = was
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
	count._stood = 0; count._frame = Time.get_ticks_msec(); count.meanwhile(func(): count._frame -= 25000); count._process(0.016); said = over.call(30); ok(said == closed, "after a long time of building: %s" % said)
	count._answer_for_us(null, [true]); ok(count._wire.try_lock(), "with no line left there is nobody to answer, and nothing stays locked"); count._wire.unlock()   # it comes back at once
	count._stood = 0; count._frame = Time.get_ticks_msec(); for i in 3: count._frame -= 10000; count._process(0.016)
	said = over.call(30); ok(said == closed, "half a minute in which no frame took long: %s" % said); hall.free()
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

const ACCOUNT := preload("res://scripts/account.gd")   ## its static functions, which the autoload `Account` is not to be asked for

## A host names the size of what it sends, and that much room is made before the first byte is read.
func test_hostile_sizes() -> void:
	var net = Net.get_script().new(); var got := []; net.belts.connect(func(q): got.append(q)); var raw := PackedByteArray([1, 2, 3, 4]); net._belts(raw.compress(FileAccess.COMPRESSION_ZSTD), 4); ok(got == [raw], "streams arrive")
	net._belts(raw.compress(FileAccess.COMPRESSION_ZSTD), 1500000000); net._belts(raw, -1); ok(got.size() == 1, "none of a size nobody has"); net.free()

## The save of every minute looks for a frame that has time for it.
func test_save_waits() -> void:
	ok(not Online.NET.calm(59.0, false, 0.016, 0.016), "not before its minute"); ok(Online.NET.calm(60.1, false, 0.016, 0.016), "a frame with time for it")
	ok(not Online.NET.calm(60.1, true, 0.016, 0.016), "the world moved on in this one"); ok(not Online.NET.calm(60.1, false, 0.04, 0.016), "right after a slow one"); ok(Online.NET.calm(70.1, true, 0.1, 0.016), "but it never waits long")
## The log says at which step a question to the site came to nothing, and holds nothing by which somebody could get in.
func test_why_no_answer() -> void:
	var t := TCPServer.new(); t.listen(0, "127.0.0.1"); var at := {tls = false, host = "127.0.0.1", port = t.get_local_port()}; var ask := func(p: String) -> Errand: return Errand.send(at, HTTPClient.METHOD_GET, p, [])
	var said := {"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok": "", "HTTP/1.1 503 No\r\nServer-Timing: total;dur=3, trace;desc=\"ab12\"\r\nContent-Length: 0\r\n\r\n": "503, trace ab12", "HTTP/1.1 404 No\r\nContent-Length: 0\r\n\r\n": "404", "HTTP/1.1 200 OK\r\nContent-Length: 9\r\n\r\nok": "the answer broke off"}
	for q: String in said:
		var a: Errand = ask.call("/"); var end := Time.get_ticks_msec() + 5000; while not t.is_connection_available() and Time.get_ticks_msec() < end: await get_tree().process_frame
		var s := t.take_connection(); if s == null: ok(false, "nobody asked"); return
		while s.get_available_bytes() == 0 and Time.get_ticks_msec() < end: s.poll(); await get_tree().process_frame
		ok(a.why().begins_with("no answer in time"), "while it waits: " + a.why()); var asked: String = s.get_data(s.get_available_bytes())[1].get_string_from_ascii(); ok("User-Agent: IndustrialMessiah/%s\r\n" % Data.VERSION in asked, "says which game asks"); s.put_data(q.to_ascii_buffer()); await get_tree().process_frame; s.disconnect_from_host()
		while not a.done() and Time.get_ticks_msec() < end: await get_tree().process_frame
		ok(a.why() == said[q], "%s for %s" % [a.why(), q.get_slice("\r", 0)])
	t.stop(); var b: Errand = ask.call("/"); var till := Time.get_ticks_msec() + 20000; while not b.done() and Time.get_ticks_msec() < till: await get_tree().process_frame
	ok(b.why() == "no connection", "nobody there: " + b.why())
	ok(ACCOUNT._plain(HTTPClient.METHOD_GET, "/api/worlds/code/KQ7M-2XHD") == "GET /api/worlds/code/*" and ACCOUNT._plain(HTTPClient.METHOD_PUT, "/api/worlds/w_0a1b2c3d4e5f/save?epoch=3") == "PUT /api/worlds/*/save", "no code and no id")
func test_update_newer() -> void:
	@warning_ignore_start("static_called_on_instance")
	for q in [["0.5.10", "0.5.9"], ["0.10.0", "0.9.9"], ["1", "0.99"], ["0.5.2.1", "0.5.2"]]: ok(Core.newer(q[0], q[1]) and not Core.newer(q[1], q[0]), "%s is newer than %s" % q)
	for q in [["0.5.2", "0.5.2"], ["0.5", "0.5.0"], ["latest", "0.5.2"], ["", "0.5.2"], ["1.0.0-beta", "0.5.2"], ["1.0.0\n", "0.5.2"], ["9999999999999999999", "1"], ["1..2", "1"]]: ok(not Core.newer(q[0], q[1]), "%s is not newer than %s" % q)
	var row := ["0.5.2", "0.5.2.1", "0.5.3", "0.5.10"]; for i in 4: for k in 4: ok(Core.newer(row[i], row[k]) == (i > k), "%s and %s" % [row[i], row[k]])
	for q in [["0.5.2", "0.5.2.0"], ["0.5.2.0", "0.5.2"], ["v0.5.3", "0.5.2"], ["0.5.3a", "0.5.2"], [".5.3", "0.5.2"], ["0.5.3.", "0.5.2"], ["0.5. 3", "0.5.2"], ["-1.0.0", "0.5.2"], ["+9.0.0", "0.5.2"], ["9,0,0", "0.5.2"]]: ok(not Core.newer(q[0], q[1]), "%s is not newer than %s" % q)
	@warning_ignore_restore("static_called_on_instance")
func test_update_file() -> void:
	ok(Update.file("Windows", "x86_64", true) == "windows.exe" and Update.file("Windows", "x86_64", false) == "windows.zip", "both for Windows"); ok(Update.file("Linux", "arm64", false) == "" and Update.file("Android", "arm64", false) == "", "none where there is none")
	var pack := FileAccess.get_file_as_string("res://tools/ci/pack.sh"); var up := FileAccess.get_file_as_string("res://tools/ci/release.sh"); for q in [["Windows", true], ["Windows", false], ["Linux", false], ["macOS", false]]: var f: String = Update.file(q[0], "x86_64", q[1]); ok(pack.contains("\"$O/%s\"" % f), "pack.sh packs the file for %s" % [q])
	var line := RegEx.create_from_string("for f in (.*); do ln").search(up); ok(line != null and [["Windows", true], ["Windows", false], ["Linux", false], ["macOS", false]].all(func(q): return Update.file(q[0], "x86_64", q[1]) in line.get_string(1).split(" ")), "under the names games look for as well, not only those for people")
	ok(up.contains("UP+=(\"out/%s#" % Update.called("$1", "$f")) and up.contains("called \"$1\"") and up.contains("version \"$V\""), "and calls it after its tag, as the game expects")
	ok(Update.make({}) == null and Update.make({server = "x", update = "x"}) == null, "never in the editor"); var u := Update.make({update = "coming", menushot = "home"}); ok(u.staged and u.state == "coming" and u.version == "0.9.0", "one for pictures"); u.restart(); u.free()
func test_update_pick() -> void:
	ok(Update.onward(["--headless", "--", "--server", "x", "--fresh", "x", "--update", "x"], "Keep 2") == PackedStringArray(["--headless", "--", "--server", "x", "--update", "x", "--load", "Keep 2"]), "a server goes on with the world it has"); var bare := PackedStringArray(["--", "--nosave", "--fresh"]); ok(Update.onward(bare.duplicate(), "") == bare, "one that saves nothing has none to load"); ok(Update.onward(["--", "--fresh"], "A") == PackedStringArray(["--", "--load", "A"]) and Update.onward(["--", "--name", "A"], "A").size() == 3, "only --fresh")
	var count := "linux.tar.gz"; var url := Update.RELEASES + "download/v9.0.0/" + Update.called("v9.0.0", count); var sha := "ab".repeat(32)
	var say := func(tag: Variant, a: Dictionary, more := {}) -> Dictionary: return Update.pick(JSON.parse_string(JSON.stringify({tag_name = tag, draft = false, prerelease = false, assets = [{name = "other"}, {name = Update.called(str(tag), count), browser_download_url = url, size = 300, digest = "sha256:" + sha}.merged(a, true)]}.merged(more, true))), count, "0.5.2")
	ok(say.call("v9.0.0", {}) == {tag = "v9.0.0", version = "9.0.0", url = url, sha = sha, size = 300}, "a newer one")
	for t in ["v0.5.2.1", "0.5.2.1", "v0.5.3", "v0.5.10"]: ok(say.call(t, {}).get("version") == t.trim_prefix("v"), "tag " + t)
	for t in ["v0.5.2", "v0.5.2.0", "v0.5.1", "v0.5.1.9", "latest", "", "v", "vv9.0.0", "V9.0.0", "v9.0.0-rc1", "v9.0.0 ", "release-9.0.0", null, 9]: ok(say.call(t, {}).is_empty(), "not %s" % [t])
	for a in [{digest = null}, {digest = ""}, {digest = "sha256:12"}, {digest = "md5:" + sha}, {digest = "sha256:" + "x".repeat(64)}, {size = 0}, {size = -5}, {size = 1e12}, {size = "300"}, {name = "else"}, {name = "IndustrialMessiah-linux.tar.gz"}, {name = "IndustrialMessiah-latest-linux.tar.gz"}, {name = "IndustrialMessiah-v9.0.0-windows.zip"}]: ok(say.call("v9.0.0", a).is_empty(), "not with %s" % [a])
	for m in [{draft = true}, {prerelease = true}, {assets = null}, {assets = ["x", null]}]: ok(say.call("v9.0.0", {}, m).is_empty(), "not with %s" % [m])
	for x in [null, [], "v9.0.0", {}]: ok(Update.pick(x, count, "0.5.2").is_empty(), "not %s" % [x])
	for bad: String in ["http" + url.trim_prefix("https"), url.replace("github.com", "github.com.evil.org"), url.replace("rmhstudios", "someone"), url.replace("v9.0.0/", "../../../x/"), url.replace("v9.0.0/", "../"), Update.RELEASES + "download/v9.0.0/../" + count, url + "?a", url + "#a", "https://a@github.com", "file:///etc/passwd", "http://127.0.0.1:80/" + count, ""]: ok(say.call("v9.0.0", {browser_download_url = bad}).is_empty(), "not from " + bad)
	ok(Update.ours("http://127.0.0.1:81/x", "http://127.0.0.1:81/latest") and not Update.ours("http://127.0.0.1:82/x", "http://127.0.0.1:81/latest"), "a test may name its own place, and only that")
	ok(Update.address("https://a.b/c?d=e%2F") == {tls = true, host = "a.b", port = 443, path = "/c?d=e%2F"}, "an address"); for bad in ["http://a.b/", "https://u@a.b/", "https://a.b/\r\nx", "ftp://a.b/", "a.b", ""]: ok(Update.address(bad).is_empty(), "no address: " + bad)
## A new version is put together from the old one, and only what is missing is loaded.
func test_update_pieces() -> void:
	var at := OS.get_user_data_dir() + "/pieces"; DirAccess.make_dir_recursive_absolute(at); var was := PackedByteArray(); was.resize(300000); was.fill(7); var stays := was.duplicate(); stays.fill(9)
	for q in [["a", was], ["b", stays]]: var o := FileAccess.open(at + "/" + q[0], FileAccess.WRITE); o.store_buffer(q[1]); o.close()
	var k := PCKPacker.new(); k.pck_start(at + "/g.pck"); k.add_file("res://a", at + "/a"); k.add_file("res://b", at + "/b"); k.flush(); _put_file(at + "/g", "the program"); var pack := FileAccess.get_file_as_bytes(at + "/g.pck")
	var one := FileAccess.open(at + "/one", FileAccess.WRITE); one.store_buffer("the program".to_utf8_buffer() + pack); one.store_64(pack.size()); one.store_buffer(Pieces.MAGIC); one.close(); var key := "%s %d" % [Pieces.md5(stays), stays.size()]; var prog := "%s 11" % Pieces.md5("the program".to_utf8_buffer())
	for q in [[at + "/g", at + "/g.pck"], [at + "/one", at + "/one"]]:
		var has := Pieces.own(q[0], q[1]); ok(has.size() == 3 and has.get(prog) == [q[0], 0] and has.has(key), "what is in %s: %s" % [q[1].get_file(), has]); var f := FileAccess.open(q[1], FileAccess.READ); f.seek(has[key][1]); ok(f.get_buffer(stays.size()) == stays, "and where")
	for f in ["nothing", "a", "g"]: ok(Pieces.own(at + "/g", at + "/" + f).is_empty(), "no game in " + f)
	var m := "ab".repeat(16); var other := "cd".repeat(16); ok(Pieces.read("%s 5\n0 3\n" % m, 8) == [[m, 5], ["0", 3]], "a list")
	for t in ["", "x", m + " 5", m + " 5\n0 4", m + " -5\n0 13", m + " 8.0", m + " 0\n0 8", "zz 8", "zz".repeat(16) + " 8", m + " 99999999999", "0 1\n".repeat(Pieces.COUNT + 1)]: ok(Pieces.read(t, 8).is_empty(), "no list of eight bytes: " + t.left(50))
	var mine := {m + " 90000": ["x", 7], m + " 10": ["x", 1]}; ok(Pieces.plan([[other, 5], [m, 90000], [other, 6], [m, 10], ["0", 4], [other, 7], ["0", 2]], mine) == [[0, 5, "", 0], [5, 90005, "x", 7], [90005, 90032, "", 0], [90032, 90034, "0", 0]], "what lies close together is one request")
	ok(Pieces.missing(Pieces.plan([[other, 5], [m, 90000], [other, 6]], mine)) == 11, "so much has to come"); Update.wipe(at)
	var said := {tag_name = "v9.0.0", assets = []}; for e in ["linux.tar", "linux.tar.parts"]: said.assets.append({name = Update.called("v9.0.0", e), browser_download_url = Update.RELEASES + "download/v9.0.0/" + Update.called("v9.0.0", e), size = 3.0, digest = "sha256:" + "ab".repeat(32)})
	ok(Update.pick(said, "linux.tar", "0.5.2").get("list") == said.assets[1].browser_download_url, "the list beside the file"); said.assets[1].browser_download_url = "https://else.org/x"; ok(not Update.pick(said, "linux.tar", "0.5.2").has("list"), "but from nowhere else")
func test_update_names() -> void:
	ok(Update.names(["IndustrialMessiah.pck", "libmessiah_native.so", "IndustrialMessiah.x86_64"], "My Garden.x86_64", false, "Linux") == [["IndustrialMessiah.x86_64", "My Garden.x86_64"], ["libmessiah_native.so", "libmessiah_native.so"], ["IndustrialMessiah.pck", "My Garden.pck"]], "under the player's name, the .pck last")
	ok(Update.names(["IndustrialMessiah.x86_64", "IndustrialMessiah.pck"], "messiah", false, "Linux")[1][1] == "messiah.pck", "a name without an ending")
	@warning_ignore("static_called_on_instance")
	ok(Update.names(["IndustrialMessiah-windows.exe"], "game (1).exe", true, "Windows") == [["IndustrialMessiah-windows.exe", "game (1).exe"]], "the single exe"); var mac := Core.place("/Applications/Garden.app/Contents/MacOS/Industrial Messiah", "macOS")
	ok(mac == {dir = "/Applications", app = "/Applications/Garden.app", own = "Garden.app/Contents/MacOS/Industrial Messiah", beside = "/Applications/IndustrialMessiah-update"} and Update.names(["Industrial Messiah.app"], mac.own, false, "macOS") == [["Industrial Messiah.app", "Garden.app"]], "the app: %s" % mac)
	for q in [[["IndustrialMessiah.pck"], "Linux"], [["IndustrialMessiah.x86_64", "x"], "Linux"], [[], "macOS"], [["a", "b.app"], "macOS"], [["IndustrialMessiah.x86_64", "IndustrialMessiah.pck"], "Windows"]]: ok(Update.names(q[0], "a.x86_64", false, q[1]).is_empty(), "no game: %s" % [q])
	@warning_ignore("static_called_on_instance")
	for f in ["../x", "a/b", "", "..", 3, null, "a\\b"]: ok(not Core.is_plain_name(f), "no name: %s" % [f])
## A folder with an old game, and beside it a new one that waits. The new one has a file more.
func _waiting(at: String) -> Array:
	Update.wipe(at); var b := at + "/" + Core.BESIDE; DirAccess.make_dir_recursive_absolute(b + "/new"); var r := []
	for q in [["IndustrialMessiah.x86_64", "g.x86_64", "old program"], ["core.so", "core.so", "old core"], ["more.txt", "more.txt", ""], ["IndustrialMessiah.pck", "g.pck", "old rules"]]:
		@warning_ignore("static_called_on_instance")
		_put_file(b + "/new/" + q[0], "new " + q[1]); r.append([q[0], q[1], Core.weight(b + "/new/" + q[0])]); if q[2]: _put_file(at + "/" + q[1], q[2])
	return r
func _all(at: String, new: bool) -> bool:
	for q in [["g.x86_64", "old program"], ["core.so", "old core"], ["g.pck", "old rules"]]: if FileAccess.get_file_as_string(at + "/" + q[0]) != ("new " + q[0] if new else q[1]): return false
	return FileAccess.file_exists(at + "/more.txt") == new
func test_update_swap() -> void:
	var count = ClassDB.instantiate("NativeInstall"); var at := OS.get_cache_dir().path_join("messiah-swap-%d" % OS.get_process_id()); var b: String = at + "/" + Core.BESIDE; var f := _waiting(at)
	@warning_ignore("static_called_on_instance")
	ok(Core.swap(count, b, at, f) == "" and _all(at, true), "all of it goes over"); ok(FileAccess.get_file_as_string(b + "/old/g.pck") == "old rules", "the old one is kept"); ok(Core.swap(count, b, at, f) == "" and _all(at, true), "a second time changes nothing")
	@warning_ignore("static_called_on_instance")
	ok(Core.undo(count, b, at, f) and _all(at, false), "and back")
	for i in 5:   # cut off after so many files
		f = _waiting(at); DirAccess.make_dir_absolute(b + "/old"); for k in i: if k < f.size(): count.trade(b + "/new/" + f[k][0], at + "/" + f[k][1], b + "/old/" + f[k][1])
		@warning_ignore("static_called_on_instance")
		ok(Core.swap(count, b, at, f) == "" and _all(at, true), "goes on after %d files" % i)
	for k in 4:   # a virus scanner took one of the new files away, or left half of it
		@warning_ignore_start("static_called_on_instance")
		f = _waiting(at); DirAccess.remove_absolute(b + "/new/" + f[k][0]); ok(Core.swap(count, b, at, f) != "" and _all(at, false), "%s is gone: nothing changes" % f[k][0])
		f = _waiting(at); _put_file(b + "/new/" + f[k][0], "ne"); ok(Core.swap(count, b, at, f) != "" and _all(at, false), "half of %s: nothing changes" % f[k][0])
	f = _waiting(at); DirAccess.make_dir_recursive_absolute(b + "/old/g.pck.none/x"); DirAccess.remove_absolute(at + "/g.pck"); DirAccess.make_dir_absolute(at + "/g.pck"); _put_file(at + "/g.pck/in", "way"); f[3][2] = 99; ok(Core.swap(count, b, at, f) != "" and FileAccess.get_file_as_string(at + "/core.so") == "old core", "what does not fit is not begun")
	@warning_ignore_restore("static_called_on_instance")
	ok(Update.wipe(at) and not DirAccess.dir_exists_absolute(at), "nothing is left")
func test_update_staged() -> void:
	@warning_ignore_start("static_called_on_instance")
	var at := OS.get_cache_dir().path_join("messiah-ready-%d" % OS.get_process_id()); var h := Core.place(at + "/g.x86_64", "Linux"); DirAccess.make_dir_recursive_absolute(h.beside); var good := {version = "9.0.0", tag = "v9.0.0", by = "0.5.2", own = "g.x86_64", files = [["a", "b", 3]]}
	ok(Core.staged(h).is_empty(), "nothing waits"); _put_file(h.beside + "/ready", JSON.stringify(good)); ok(Core.staged(h).get("version") == "9.0.0", "it waits")
	for bad in [{own = "other"}, {files = [["a", "../b", 3]]}, {files = [["a", "b"]]}, {files = 3}, {by = null}, {tag = 3}]: _put_file(h.beside + "/ready", JSON.stringify(good.merged(bad, true))); ok(Core.staged(h).is_empty(), "not with %s" % [bad])
	_put_file(h.beside + "/ready", "{"); ok(Core.staged(h).is_empty(), "not half of it"); var z := ZIPPacker.new(); var zip := at + "/z.zip"; var out: String = h.beside + "/new"; DirAccess.make_dir_absolute(out)
	@warning_ignore_restore("static_called_on_instance")
	for q in [["a.txt", ""], ["../a.txt", "a strange name in it: ../"], ["in/a.txt", "a strange name in it: in/"]]: z.open(zip); z.start_file(q[0]); z.write_file("hello".to_utf8_buffer()); z.close_file(); z.close(); var said := Update.unzip(zip, out, func() -> bool: return false); ok(said == q[1], "unpacks %s: %s" % [q[0], said])
	ok(FileAccess.get_file_as_string(out + "/a.txt") == "hello" and not FileAccess.file_exists(h.beside + "/a.txt"), "only where it belongs"); Update.wipe(at)
	@warning_ignore("static_called_on_instance")
	var me := "/nowhere/%d" % OS.get_process_id(); Core.note(me, "v1", "installed"); Core.note(me, "v2", "failed"); ok(Core.noted(me).tags == {v1 = "installed", v2 = "failed"} and Core.noted("/else").tags.is_empty(), "it remembers what became of them"); DirAccess.remove_absolute(Core.NOTES + me.md5_text() + ".txt")
## What a host reads about the way in from outside, whatever the router says.
func test_way_out() -> void:
	@warning_ignore_start("static_called_on_instance")
	var hand := "Forward it."; ok(Net.told("203.0.113.9", "", "", hand) == {ip = "203.0.113.9", text = hand}, "forwarded by hand: the address from outside, not the one at home")
	ok(Net.told("203.0.113.9", "", "Refused. ", hand) == {ip = "203.0.113.9", text = "Refused. " + hand}, "a router that says no hides nothing"); ok(Net.told("", "203.0.113.9", "", "") == {ip = "203.0.113.9", text = ""}, "the router alone knows it")
	ok(Net.told("203.0.113.9", "100.70.0.1", "", "").ip == "" and Net.told("203.0.113.9", "192.168.0.2", "", "").ip == "203.0.113.9", "shared by the provider, or a second router"); ok(Net.told("", "", "", "").ip == "" and Net.told("", "", "", "").text != "", "nobody knows it")
	@warning_ignore_restore("static_called_on_instance")
	for p in [0, 80, 70000, Net.LAN_PORT]: var e: String = Net.open_up(p, false); ok(e != "" and not Net.online, "port %d: %s" % [p, e])
## A router that is made up. says: lease -> its answer. slow: ms it takes to open a port.
class Router extends RefCounted:
	var asked := []; var says := {}; var slow := 0; var igd_our_addr := ""
	func discover(_ms: int) -> int: asked.append(["discover"]); return 0
	func get_gateway() -> Router: return self
	func is_valid_gateway() -> bool: return true
	func query_external_address() -> String: return "203.0.113.9"
	func add_port_mapping(port: int, _own: int, _desc: String, _proto: String, lease: int) -> int: OS.delay_msec(slow); asked.append(["add", port, lease]); return says.get(lease, 0)
	func delete_port_mapping(port: int, _proto: String) -> int: asked.append(["delete", port]); return 0
## The router opens the port for an hour, or for good if it only does that, and only what it opened for us is renewed and closed again.
func test_router_port() -> void:
	var none := UPNP.UPNP_RESULT_ONLY_PERMANENT_LEASE_SUPPORTED; var no := UPNP.UPNP_RESULT_ACTION_FAILED; var seen := func(): return "203.0.113.9"
	var settled := func() -> void: var end := Time.get_ticks_msec() + 5000; while Net._job and Time.get_ticks_msec() < end: await get_tree().process_frame
	var net = Net.get_script(); var u := Router.new(); var r: Dictionary = net.look_out(25000, false, seen, u); ok(u.asked.is_empty() and not r.has("held"), "not asked: %s" % [u.asked])
	for c in [[{}, Net.LEASE, [Net.LEASE]], [{Net.LEASE: none}, 0, [Net.LEASE, 0]], [{Net.LEASE: no}, 0, [Net.LEASE, 0]], [{Net.LEASE: no, 0: no}, -1, [Net.LEASE, 0]]]:
		u = Router.new(); u.says = c[0]; Net._ask_router(func(_h): return net.look_out(25000, true, seen, u)); await settled.call()
		ok(u.asked.slice(1) == c[2].map(func(l): return ["add", 25000, l]) and Net._ours.get("lease", -1) == c[1], "asked %s, holds %s" % [u.asked, Net._ours.get("lease")])
		u.asked.clear(); Net._renew_t = Net.RENEW - 0.01; await frames(3); await settled.call(); ok(u.asked == ([["add", 25000, c[1]]] if c[1] > 0 else []), "half an hour later: %s" % [u.asked])
		u.asked.clear(); Net.stop(); await settled.call(); Net.stop(); await settled.call(); ok(u.asked == ([["delete", 25000]] if c[1] >= 0 else []), "closed once, if it was opened: %s" % [u.asked])
	u = Router.new(); u.slow = 500; Net._ask_router(func(_h): return net.look_out(25000, true, seen, u)); var t := Time.get_ticks_msec(); Net.stop(); ok(Time.get_ticks_msec() - t < 300, "leaving does not wait for the router: %d ms" % (Time.get_ticks_msec() - t))
	await settled.call(); ok(u.asked.size() == 3 and u.asked[2] == ["delete", 25000] and Net._ours.is_empty(), "what it opened after we left is closed all the same: %s" % [u.asked])
## A guest is told how far they have come, and is never left waiting without end.
func test_way_in() -> void:
	var said := []; var hear := func(t): said.append(t)
	Net.failed.connect(hear); ok(Net.join("two words") != "" and Net.way_in() == "", "no address, no call")
	for stage in [[Net.CALLING, Net.CALL], [Net.GREETED, Net.GREET]]:
		said.clear(); ok(Net.join(" 127.0.0.1:9 ") == "" and Net.reached == Net.CALLING and "127.0.0.1:9" in Net.way_in(), "calling: " + Net.way_in())
		Net.reached = stage[0]; Net._heard = Time.get_ticks_msec() - stage[1] + 2000; Net._patience(); ok(said.is_empty() and Net.way_in() != "", "waits: " + Net.way_in())
		Net._heard -= 2100; Net._patience(); ok(said.size() == 1 and "127.0.0.1:9" in said[0] and not Net.online and Net.way_in() == "", "gives up and says why: %s" % [said])
		said.clear(); Net.join("127.0.0.1:9"); Net.reached = stage[0]; Net._heard -= 1000; Net._frame -= stage[1] + 1000; Net._heard -= stage[1]; Net._look_back(); Net._patience(); ok(said.is_empty(), "our own game stood still, and that does not count")
		Net._heard -= stage[1]; Net._patience(); ok(said.size() == 1, "after that it does")
	Net.reached = Net.IN; Net._heard = 0; Net._patience(); ok(said.size() == 1, "whoever is in stays in"); Net.reached = Net.AWAY; Net.failed.disconnect(hear)
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); var words := func() -> Array: return m.panel.find_children("*", "Label", true, false).map(func(l): return l.text)
	for p in ["new", "continue"]: m.go(p, false); await frames(1); ok(not words.call().any(func(t): return t in ["Port (UDP)", "Crew", "Let others join"]), p + ": one kind of world, and nobody is asked who may come: %s" % [words.call()])
	for p in m.UP: ok(m.UP[p] in ["continue", "past", "worlds", "own", "stored", "broke"], p + " has a way back")
	m.free()
## How friends are let in: with a code where the world lives on the site, else it can be put there. Nobody reads an address, but for whoever typed one.
func test_invite_page() -> void:
	var w := world(false); await frames(3); var h = w.hud
	var says := func() -> Array: return h.win.find_children("*", "", true, false).filter(func(c): return c is Label or c is Button).map(func(c): return c.text)
	var addresses := func() -> bool: return says.call().any(func(t): return RegEx.create_from_string("\\d+\\.\\d+\\.\\d+\\.\\d+").search(t) != null)
	var was := [Online.world, Account.state, Net.joined, Net.party, Net.online]; Online.world = {}; Account.state = "out"; h.open("invite"); await frames(2); ok("Sign in with RMH Studios" in says.call() and "Open" in says.call(), "not signed in: %s" % [says.call()])
	Account.state = "in"; var till := now() + 3000; while now() < till and not "Put this world online" in says.call(): await get_tree().process_frame
	ok("Put this world online" in says.call(), "the page follows: %s" % [says.call()]); h.close(); await frames(1); Net.party = {id = "x", at = ["203.0.113.9:24545"]}; Net.online = true; h.open("invite"); await frames(2); ok(not addresses.call() and "Open to your network" in says.call(), "open to the network, without an address: %s" % [says.call()]); h.close(); await frames(1); Net.online = was[4]
	Online.world = {id = "w", code = "KQ7M-2XHD", mine = false, locked = false}; h.open("invite"); await frames(2); ok("KQ7M-2XHD" in says.call() and "Copy link" in says.call() and not addresses.call() and not "Put this world online" in says.call(), "a code: %s" % [says.call()]); h.close(); await frames(1); Online.world = {}
	var sim = Net.sim; Net.sim = null; Net.joined = "messiah.example"; h.open("invite"); await frames(2); ok("messiah.example" in says.call() and not addresses.call(), "where you went yourself: %s" % [says.call()]); h.close(); Net.sim = sim
	# only the owner sends people away
	Net.sim.join(2, "Ilyra"); for i in 60: if w.st.players.size() < 2: await get_tree().process_frame
	h.open("crew"); await frames(2); ok(not "Ban" in says.call() and not "Download this world" in says.call(), "in a world of one's own computer: %s" % [says.call()]); h.close(); await frames(1); Online.world = {id = "w", mine = true}; h.open("crew"); await frames(2); ok(not "Ban" in says.call() and "Send away" in says.call(), "whose account it is, is not known yet"); Online._people = {2: "u2"}; till = now() + 3000; while now() < till and not "Ban" in says.call(): await get_tree().process_frame
	ok("Ban" in says.call() and "Send away" in says.call() and "Download this world" in says.call(), "the owner: %s" % [says.call()])
	Online.world.name = "The Long River"; h.win.find_children("*", "Button", true, false).filter(func(x): return x.text == "Download this world")[0].pressed.emit(); await frames(2); var f: FileDialog = h.root.get_children().filter(func(x): return x is FileDialog)[0]; ok(f.visible and f.current_file == "The Long River.sav", "it asks where to: %s" % f.current_file); f.canceled.emit(); await frames(2); ok(not is_instance_valid(f), "and is gone again")
	var b: Button = h.win.find_children("*", "Button", true, false).filter(func(x): return x.text == "Ban")[0]; b.pressed.emit(); ok(b.text == "Really?", "asked once more"); h.close(); await frames(1)
	Online._people = {}; Online.world = was[0]; Account.state = was[1]; Net.joined = was[2]; Net.party = was[3]; Net.online = was[4]; leave(w)

## A tag says that the line is bad: when it takes much longer than at its best, or so long that anybody feels it. Never to a host.
func test_slow_line() -> void:
	var w := await con_(true); var f: Feature = w.feature("wire"); ok(not f.tag.visible, "not at first"); var t := 0.0
	for i in 20: t += 0.5; f.feel(60, t); f._left -= 0.5
	ok(not f.tag.visible, "a good line says nothing")
	for i in 4: t += 0.5; f.feel(260, t)
	ok(f.tag.visible and f._text.text == "Slow connection, 260 ms", "200 ms more than usual: %s" % f._text.text)
	for i in 20: t += 0.5; f._left -= 0.5; f.feel(60, t)
	ok(not f.tag.visible, "over"); f.feel(450, t + 0.5); ok(f.tag.visible, "too long for anybody"); f._left = 0.0; f.feel(-1, t + 1.0); ok(not f.tag.visible and Net.ping() == -1, "the host has no line to itself")
	Net._msg("pings", {5: 140}); ok(Net.pings == {5: 140}, "how the others are"); Net._msg("pings", 3); ok(Net.pings == {}, "nonsense is nothing")
