extends SceneTree
const Door := preload("res://tests/door.gd")
## godot --headless --path . -s tests/goodbye.gd   Real games that are told to end (SIGTERM, as when a terminal closes or the system goes down) while they play, load, connect or wait. They say goodbye, so nobody has to find out by silence, and a server saves. ~25 s, tests/run.sh runs it.
const SOON := 2.0   ## seconds until the host knows. By silence it takes 21 to 40
const GONE := 5.0   ## until the game itself is gone, which takes longer on a busy machine
const BUILT := 90.0 ## until a world is built at the very most. Alone it takes 10, beside other tests it has taken 32
var n := 0; var fails := 0; var pids := []
func ok(c: bool, what: String) -> void: n += 1; if not c: fails += 1; print("  FAIL ", what)
func _initialize() -> void:
	if OS.get_cmdline_user_args().has("hang"): _hang(int(OS.get_cmdline_user_args()[1])); return
	await process_frame; root.get_node("Settings").temp = true
	await _told_to_end(); await _twice(); await _lost_word(); await _quit_button(); for p in pids: if OS.is_process_running(p): OS.kill(p)
	print("%d checks, %d failed" % [n, fails]); quit(1 if fails or n < 40 else 0)   # no `await` after the button: the tree is about to end
func _wait(f: Callable, secs: float) -> bool:
	var e := Time.get_ticks_msec() + int(secs * 1000.0); while Time.get_ticks_msec() < e and not f.call(): await process_frame
	return f.call()
## A game of its own. `timeout` hands a signal on, twice as it happens, and ends the game for good should this test break off.
func _start(args: Array, before := []) -> int:
	var p := OS.create_process("timeout", ["-s", "KILL", "150"] + before + [OS.get_executable_path(), "--headless", "--path", ProjectSettings.globalize_path("res://"), "--max-fps", "60"] + args); pids.append(p); return p
func _game(port: int, more := [], before := []) -> int: return _start(["--", "--nosave", "--join", "127.0.0.1:%d" % port] + more, before)
const NOHUP := ["sh", "-c", "trap '' HUP; exec \"$@\"", "sh"]   ## what `nohup` does, without its file
func _end(pid: int) -> void: OS.execute("kill", ["-TERM", str(pid)])
## To `timeout` and its game directly: once it has handed a signal on, it is deaf to the next one. Several come within a few milliseconds, but not at once, or the system makes one of them. Not with `read -t`: bash 5.1, which CI has, waits forever about once in 10000 times.
func _tell(pid: int, sig: String, times := 1) -> void: OS.execute("bash", ["-c", "for i in {1..%d}; do kill -%s -- -%d 2>/dev/null; sleep 0.0004; done" % [times, sig, pid]])
func _ended(pid: int, who: String) -> void:
	ok(await _wait(func(): return not OS.is_process_running(pid), GONE), "%s: ended within %.0f s" % [who, GONE]); ok(OS.get_process_exit_code(pid) == 0, "%s: by itself, not cut off: %d" % [who, OS.get_process_exit_code(pid)])

## A bare ENet peer on a thread of its own, see tests/line.gd. As a host it lets people connect and never says a word.
class Far:
	var p := ENetMultiplayerPeer.new(); var th := Thread.new(); var go := true; var here := false
	func start(port: int) -> Error:
		var e := p.create_server(port, 4); if e != OK: return e
		p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); th.start(_run); return OK
	func _run() -> void:
		while go:
			p.poll(); while p.get_available_packet_count() > 0: p.get_packet()
			here = p.host.get_peers().any(func(x): return x.get_state() == ENetPacketPeer.STATE_CONNECTED); OS.delay_msec(5)
	func stop() -> void: go = false; th.wait_to_finish(); p.close()
func _told_to_end() -> void:
	var hall := Node.new(); hall.name = "Hall"; root.add_child(hall); set_multiplayer(SceneMultiplayer.new(), hall.get_path()); var host: Node = load("res://scripts/net.gd").new(); host.name = "Net"; host.dedicated = true; host.awake = true; hall.add_child(host)
	var port := Door.open(func(p): return host.host({seed = 5, name = "bye", lock = "manna"}, true, p), ok); ok(port > 0, "a host"); var came := {}; host.multiplayer.peer_connected.connect(func(id): came[id] = true); host.multiplayer.peer_disconnected.connect(func(id): came[id] = false)
	var who := func(name: String): for p in host.sim.players.values(): if p.name == name: return p
	# at the title again, after a crew that did not want them
	var a := _game(port, ["--name", "Nobody"]); ok(await _wait(func(): return came.values().has(false), 30.0), "turned away"); await _wait(func(): return false, 0.5); _end(a); await _ended(a, "at the title")
	# while the world is built, which is done first, and in the middle of it
	var b := _game(port, ["--name", "Load", "--password", "manna"]); var c := _game(port, ["--name", "Play", "--password", "manna"], NOHUP); ok(await _wait(func(): return who.call("Load") != null, 30.0), "let in"); _end(b)
	# both build at once and take as long as the machine needs. So the one that plays says when the other should be done, and no clock
	ok(await _wait(func(): return who.call("Play") != null and who.call("Play").stamp > 0.0, BUILT), "playing"); await _wait(func(): return false, 0.5)
	ok(await _wait(func(): return who.call("Load") == null, GONE), "while loading: they leave as soon as the world is built"); await _ended(b, "while loading")
	_tell(c, "HUP"); await _wait(func(): return false, 0.5); ok(OS.is_process_running(c) and who.call("Play") != null, "with nohup they play on when the terminal closes")
	_end(c); var t := Time.get_ticks_msec(); ok(await _wait(func(): return who.call("Play") == null, SOON), "playing: gone at once, not after a long silence"); print("  the host knew after %d ms" % (Time.get_ticks_msec() - t)); await _ended(c, "playing")
	host.stop(); hall.free()
	# connected, but nobody has said anything yet, as while a password is looked at. And nobody there at all
	var far := Far.new(); port = Door.open(far.start, ok); var hole := PacketPeerUDP.new(); var nowhere := Door.open(func(p): return hole.bind(p, "127.0.0.1"), ok); var d := _game(port); var e := _game(nowhere)
	ok(await _wait(func(): return far.here, 30.0), "at the door"); _end(d); ok(await _wait(func(): return not far.here, SOON), "at the door: gone at once"); await _ended(d, "at the door"); far.stop()
	ok(await _wait(func(): return hole.get_available_packet_count() > 0, 30.0), "knocks where nobody is"); _end(e); await _ended(e, "still connecting")

## The same signal again long before the next frame, as `timeout` and a closing terminal send it, is one wish to end. Again after more than a second it is a player who has had enough.
func _twice() -> void:
	var far := Far.new(); var port := Door.open(far.start, ok); var g := _game(port); var hole := PacketPeerUDP.new(); var door := Door.open(func(port_no): return hole.bind(port_no, "127.0.0.1"), ok); var h := _start(["-s", "tests/goodbye.gd", "--", "hang", str(door)])
	var home := OS.get_user_data_dir().path_join("bye_%d" % door); var there := Door.free_one(ok); var s := _start(["--", "--server", "x", "--port", str(there), "--name", "Bye", "--awake", "x"], NOHUP + ["env", "XDG_DATA_HOME=" + home])
	ok(await _wait(func(): return far.here, 30.0), "a guest"); _tell(g, "TERM", 3); ok(await _wait(func(): return not far.here, SOON), "told twice: gone at once"); await _ended(g, "a guest told twice"); far.stop()
	var p := ENetMultiplayerPeer.new(); p.create_client("127.0.0.1", there); p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); ok(await _wait(func(): p.poll(); return p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, 30.0), "a server"); p.close()
	var kept := func() -> bool: var o := []; OS.execute("find", [home, "-name", "Bye.sav"], o); return o[0] != ""
	_tell(s, "HUP"); await _wait(func(): return false, 0.5); ok(OS.is_process_running(s) and not kept.call(), "with nohup it goes on when the terminal closes"); _tell(s, "TERM", 3); await _ended(s, "a server told twice"); ok(kept.call(), "and its world is saved"); OS.execute("rm", ["-r", home])
	ok(await _wait(func(): return hole.get_available_packet_count() > 0, 30.0), "a game that hangs"); _tell(h, "TERM", 3); await _wait(func(): return false, 0.7); ok(OS.is_process_running(h), "hangs: told twice at once it is given time")
	await _wait(func(): return false, 0.6); _tell(h, "TERM"); ok(await _wait(func(): return not OS.is_process_running(h), GONE), "hangs: told again it ends")
## In a process of its own: listens like any game, says so, and never comes to the next frame.
func _hang(door: int) -> void: NativeEnd.listen(); var u := PacketPeerUDP.new(); u.set_dest_address("127.0.0.1", door); u.put_packet([1]); OS.delay_msec(45000)

## A line that swallows everything the guest says for a moment, on a thread. The word that somebody leaves is lost like any other.
class Hole:
	var front := UDPServer.new(); var th := Thread.new(); var go := true; var deaf := 0
	func start(from: int, to: int) -> Error:
		var e := front.listen(from, "127.0.0.1"); if e == OK: th.start(_run.bind(to))
		return e
	func _run(to: int) -> void:
		var a: PacketPeerUDP; var b := PacketPeerUDP.new(); b.connect_to_host("127.0.0.1", to)
		while go:
			front.poll(); if front.is_connection_available(): a = front.take_connection()
			while a and a.get_available_packet_count() > 0: var x := a.get_packet(); if Time.get_ticks_msec() >= deaf: b.put_packet(x)
			while a and b.get_available_packet_count() > 0: a.put_packet(b.get_packet())
			OS.delay_msec(1)
	func stop() -> void: go = false; th.wait_to_finish(); front.stop()
func _lost_word() -> void:
	var net: Node = root.get_node("Net"); var far := Far.new(); var port := Door.open(far.start, ok); var hole := Hole.new(); var way := Door.open(hole.start.bind(port), ok); net.join("127.0.0.1", way)
	ok(await _wait(func(): return far.here, 5.0), "in, over a bad line"); await create_timer(3.0).timeout; hole.deaf = Time.get_ticks_msec() + 30; var t := Time.get_ticks_msec(); net.stop(); t = Time.get_ticks_msec() - t; ok(t < 700, "leaving takes no time: %d ms" % t)
	ok(await _wait(func(): return not far.here, SOON), "the word gets there although it was lost once"); far.stop()
	# nor does it hold anybody up when nobody is there to hear it
	far = Far.new(); ok(far.start(port) == OK, "the host is back"); net.join("127.0.0.1", way); ok(await _wait(func(): return far.here, 5.0), "in again"); hole.deaf = 1 << 40; t = Time.get_ticks_msec(); net.stop(); t = Time.get_ticks_msec() - t; ok(t < 700, "half a second at most: %d ms" % t); hole.stop(); far.stop()
## Quit on the title, while it connects or the password is looked at.
func _quit_button() -> void:
	var net: Node = root.get_node("Net"); var far := Far.new(); var port := Door.open(far.start, ok); var menu: Node = load("res://scripts/client/menu.gd").new(); root.add_child(menu); menu.join_world("127.0.0.1:%d" % port); ok(await _wait(func(): return far.here, 5.0), "asked at the title")
	for b: Button in menu.row.find_children("*", "Button", true, false): if b.text == "Quit": b.pressed.emit()
	ok(not net.online, "Quit says goodbye"); far.stop(); ok(not far.here, "and it was heard")
