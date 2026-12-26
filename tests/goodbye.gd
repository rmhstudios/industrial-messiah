extends SceneTree
## godot --headless --path . -s tests/goodbye.gd   Real games that are told to end (SIGTERM, as when a terminal closes or the system goes down) while they play, load, connect or wait. They say goodbye, so nobody has to find out by silence. ~12 s, tests/run.sh runs it.
const SOON := 2.0   ## seconds. By silence it takes 21 to 40
var n := 0; var fails := 0; var pids := []
func ok(c: bool, what: String) -> void: n += 1; if not c: fails += 1; print("  FAIL ", what)
func _initialize() -> void:
	await process_frame; root.get_node("Settings").temp = true
	await _told_to_end(); await _lost_word(); for p in pids: if OS.is_process_running(p): OS.kill(p)
	print("%d checks, %d failed" % [n, fails]); quit(1 if fails or n < 16 else 0)
func _wait(f: Callable, secs: float) -> bool:
	var e := Time.get_ticks_msec() + int(secs * 1000.0); while Time.get_ticks_msec() < e and not f.call(): await process_frame
	return f.call()
func _port() -> int: return randi_range(25000, 60000)
## A game of its own that joins there. `timeout` hands the signal on, and ends the game for good should this test break off.
func _game(port: int, more := []) -> int:
	var p := OS.create_process("timeout", ["-s", "KILL", "50", OS.get_executable_path(), "--headless", "--path", ProjectSettings.globalize_path("res://"), "--max-fps", "60", "--", "--nosave", "--join", "127.0.0.1:%d" % port] + more); pids.append(p); return p
func _end(pid: int) -> void: OS.execute("kill", ["-TERM", str(pid)])
func _ended(pid: int, secs: float, who: String) -> void:
	ok(await _wait(func(): return not OS.is_process_running(pid), secs), "%s: ended within %.0f s" % [who, secs]); ok(OS.get_process_exit_code(pid) == 0, "%s: by itself, not cut off: %d" % [who, OS.get_process_exit_code(pid)])

## A bare ENet peer on a thread of its own, see tests/line.gd. As a host it lets people connect and never says a word.
class Far:
	var p := ENetMultiplayerPeer.new(); var th := Thread.new(); var go := true; var here := false
	func start(port: int) -> void: p.create_server(port, 4); p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); th.start(_run)
	func _run() -> void:
		while go:
			p.poll(); while p.get_available_packet_count() > 0: p.get_packet()
			here = p.host.get_peers().any(func(x): return x.get_state() == ENetPacketPeer.STATE_CONNECTED); OS.delay_msec(5)
	func stop() -> void: go = false; th.wait_to_finish(); p.close()
func _told_to_end() -> void:
	var hall := Node.new(); hall.name = "Hall"; root.add_child(hall); set_multiplayer(SceneMultiplayer.new(), hall.get_path()); var host: Node = load("res://scripts/net.gd").new(); host.name = "Net"; host.dedicated = true; host.awake = true; hall.add_child(host)
	var port := _port(); ok(host.host({seed = 5, name = "bye", lock = "manna"}, true, port) == "", "a host"); var came := {}; host.multiplayer.peer_connected.connect(func(id): came[id] = true); host.multiplayer.peer_disconnected.connect(func(id): came[id] = false)
	var who := func(name: String): for p in host.sim.players.values(): if p.name == name: return p
	# at the title again, after a crew that did not want them
	var a := _game(port, ["--name", "Nobody"]); ok(await _wait(func(): return came.values().has(false), 30.0), "turned away"); await _wait(func(): return false, 0.5); _end(a); await _ended(a, SOON, "at the title")
	# while the world is built, which is done first, and in the middle of it
	var b := _game(port, ["--name", "Load", "--password", "manna"]); var c := _game(port, ["--name", "Play", "--password", "manna"]); ok(await _wait(func(): return who.call("Load") != null, 30.0), "let in"); _end(b)
	ok(await _wait(func(): return who.call("Load") == null, 15.0), "while loading: they leave as soon as the world is built"); await _ended(b, SOON, "while loading")
	ok(await _wait(func(): return who.call("Play") != null and who.call("Play").stamp > 0.0, 30.0), "playing"); await _wait(func(): return false, 0.5); _end(c); var t := Time.get_ticks_msec(); ok(await _wait(func(): return who.call("Play") == null, SOON), "playing: gone at once, not after a long silence"); print("  the host knew after %d ms" % (Time.get_ticks_msec() - t)); await _ended(c, SOON, "playing")
	host.stop(); hall.free()
	# connected, but nobody has said anything yet, as while a password is looked at. And nobody there at all
	var far := Far.new(); port = _port(); far.start(port); var hole := PacketPeerUDP.new(); var nowhere := _port(); hole.bind(nowhere, "127.0.0.1"); var d := _game(port); var e := _game(nowhere)
	ok(await _wait(func(): return far.here, 30.0), "at the door"); _end(d); ok(await _wait(func(): return not far.here, SOON), "at the door: gone at once"); await _ended(d, SOON, "at the door"); far.stop()
	ok(await _wait(func(): return hole.get_available_packet_count() > 0, 30.0), "knocks where nobody is"); _end(e); await _ended(e, SOON, "still connecting")

## A line that swallows everything the guest says for a moment, on a thread. The word that somebody leaves is lost like any other.
class Hole:
	var front := UDPServer.new(); var th := Thread.new(); var go := true; var deaf := 0
	func start(from: int, to: int) -> void: front.listen(from, "127.0.0.1"); th.start(_run.bind(to))
	func _run(to: int) -> void:
		var a: PacketPeerUDP; var b := PacketPeerUDP.new(); b.connect_to_host("127.0.0.1", to)
		while go:
			front.poll(); if front.is_connection_available(): a = front.take_connection()
			while a and a.get_available_packet_count() > 0: var x := a.get_packet(); if Time.get_ticks_msec() >= deaf: b.put_packet(x)
			while a and b.get_available_packet_count() > 0: a.put_packet(b.get_packet())
			OS.delay_msec(1)
	func stop() -> void: go = false; th.wait_to_finish(); front.stop()
func _lost_word() -> void:
	var net: Node = root.get_node("Net"); var far := Far.new(); var port := _port(); far.start(port); var hole := Hole.new(); var way := _port(); hole.start(way, port); net.join("127.0.0.1", way)
	ok(await _wait(func(): return far.here, 5.0), "in, over a bad line"); await create_timer(3.0).timeout; hole.deaf = Time.get_ticks_msec() + 30; var t := Time.get_ticks_msec(); net.stop(); t = Time.get_ticks_msec() - t; ok(t < 700, "leaving takes no time: %d ms" % t)
	ok(await _wait(func(): return not far.here, SOON), "the word gets there although it was lost once"); far.stop()
	# nor does it hold anybody up when nobody is there to hear it
	far = Far.new(); far.start(port); net.join("127.0.0.1", way); ok(await _wait(func(): return far.here, 5.0), "in again"); hole.deaf = 1 << 40; t = Time.get_ticks_msec(); net.stop(); t = Time.get_ticks_msec() - t; ok(t < 700, "half a second at most: %d ms" % t); hole.stop(); far.stop()
