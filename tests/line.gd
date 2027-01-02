extends SceneTree
const Door := preload("res://tests/door.gd")
## godot --headless --path . -s tests/line.gd   What must not cost anybody the game: a machine that stands still for a while, on either side, a world that takes long to build, and lines on which nobody says hello. ~25 s, tests/run.sh runs it.
## Beside each real `Net` stands a bare ENet peer on a thread of its own, so it goes on while this side is busy. It only answers and pings.
const FREEZE := 12.0   ## seconds. ENet by itself gives up after 5 to 10 on a good line
var n := 0; var fails := 0
func ok(c: bool, what: String) -> void: n += 1; if not c: fails += 1; print("  FAIL ", what)
func _initialize() -> void:
	await process_frame; var set_: Node = root.get_node("Settings"); set_.temp = true
	await _slow_loading(); await _slow_host(); await _in_full(); await _left_alone(); await _standstill(); await _silent(); print("%d checks, %d failed" % [n, fails]); quit(1 if fails or n < 35 else 0)

## The far side. still: it stands still until then. here: somebody is at the other end.
## worst: the longest round trip it believed in, which is about what it waits before it sends a lost packet again.
class Far:
	var p := ENetMultiplayerPeer.new(); var th := Thread.new(); var go := true; var still := 0; var here := false; var worst := 0.0
	func start() -> void: p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); th.start(_run)
	func _run() -> void:
		while go:
			if Time.get_ticks_msec() >= still:
				p.poll(); while p.get_available_packet_count() > 0: p.get_packet()
				var q: Array = p.host.get_peers().filter(func(x): return x.get_state() == ENetPacketPeer.STATE_CONNECTED) if p.host else []; here = not q.is_empty()
				if here: q[0].ping_interval(50); worst = maxf(worst, q[0].get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
			OS.delay_msec(5)
	func stop() -> void: go = false; th.wait_to_finish(); p.close()
func _wait(f: Callable, secs: float) -> bool:
	var e := Time.get_ticks_msec() + int(secs * 1000.0); while Time.get_ticks_msec() < e and not f.call(): await process_frame
	return f.call()

## While a guest builds its world for seconds in one go, the host must still hear from it.
func _slow_loading() -> void:
	var net: Node = root.get_node("Net"); var far := Far.new(); var port := Door.open(func(p): return far.p.create_server(p, 1), ok); ok(port > 0, "a host"); far.start(); net.join("127.0.0.1", port)
	ok(await _wait(func(): return far.here, 5.0), "in"); await create_timer(1.5).timeout; far.worst = 0.0; var heard := []; var build := func(m, _d): heard.append(m); OS.delay_msec(2500)
	net.message.connect(build); net._msg("welcome", {parts = load("res://scripts/sim/sim.gd").PARTS}); net.message.disconnect(build); await _wait(func(): return false, 0.5)
	ok(heard == ["welcome"], "the world is built once"); ok(far.here and far.worst < 100.0, "the host hears from a guest who is loading. It took the line for one of %.0f ms" % far.worst); net.stop(); far.stop()

## Whoever says hello while the host draws for long has all the time to answer: the frame that took long is not counted as theirs.
func _in_full() -> void:
	await process_frame; OS.delay_msec(1500); await process_frame; var t := Time.get_ticks_msec(); await root.get_node("Net")._wait(1.0)
	ok(Time.get_ticks_msec() - t > 900, "a second is a second: %d ms" % (Time.get_ticks_msec() - t))

## A `Net` of its own beside ours, in which others can be.
func _hall(name: String, alone: bool) -> Array:
	var hall := Node.new(); hall.name = name; root.add_child(hall); set_multiplayer(SceneMultiplayer.new(), hall.get_path()); var host: Node = load("res://scripts/net.gd").new(); host.name = "Net"; host.dedicated = alone; host.awake = true; hall.add_child(host)
	var port := Door.open(func(p): return host.host({seed = 5, name = "line"}, true, p), ok); ok(port > 0, "a host of our own"); return [host, port]
## The ark has landed: the host builds its own next world for seconds, and the guests are there already. It must answer them all the same: else it takes their lines
## for as slow as that, sends what is lost again only after 10 to 20 s, and then gives them up. Whoever leaves meanwhile is gone afterwards, not in the middle of it.
func _slow_host() -> void:
	var h := _hall("Slow", false); var host: Node = h[0]; var far := Far.new(); far.p.create_client("127.0.0.1", h[1]); far.start()
	ok(await _wait(func(): return far.here and host.multiplayer.get_peers().size() == 1, 5.0), "a guest is in"); var id: int = host.multiplayer.get_peers()[0]; host.sim.join(id, "Far"); host.ready_peers[id] = true
	host.multiplayer.multiplayer_peer.get_peer(id).ping_interval(50); await create_timer(1.5).timeout; far.worst = 0.0; var on := []; var mine: Array = [0.0]
	var build := func(m, _d): if m == "welcome": on.append(OS.get_thread_caller_id() == OS.get_main_thread_id()); OS.delay_msec(2500); host._emit("toast", ["Here", "good", 0]); host.sim.request(1, "fair", [true])
	host.message.connect(build); host._greet(1, true); host.message.disconnect(build); var e := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < e: mine[0] = maxf(mine[0], host.multiplayer.multiplayer_peer.get_peer(id).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)); await process_frame
	ok(on == [true], "its world is built once"); ok(far.worst < 100.0 and mine[0] < 100.0, "a guest hears from a host who is building, and the host from them. They took the line for one of %.0f and %.0f ms" % [far.worst, mine[0]])
	# somebody new calls in the middle of it, which the engine says on the thread
	var ear := Ear.new(); OS.add_logger(ear); var new := Far.new(); new.p.create_client("127.0.0.1", h[1]); var called := []
	build = func(m, _d): if m == "welcome": new.start(); OS.delay_msec(800); called.append(new.here); called.append(host._came.size())
	host.message.connect(build); host._greet(1, true); host.message.disconnect(build); await _wait(func(): return false, 0.3); OS.remove_logger(ear)
	ok(called == [true, 1] and host._came.is_empty() and host.multiplayer.get_peers().size() == 2, "whoever calls while it is built is let in: %s" % [called]); ok(ear.heard.is_empty(), "and nobody complains: %s" % [ear.heard]); new.stop()
	var there := []; build = func(m, _d): if m == "welcome": far.stop(); OS.delay_msec(800); there.append(host.sim.players.has(id))
	host.message.connect(build); host._greet(1, true); host.message.disconnect(build); there.append(host.sim.players.has(id)); await _wait(func(): return not host.sim.players.has(id), 2.0)
	ok(there[0] and not host.sim.players.has(id) and not host.ready_peers.has(id), "whoever leaves meanwhile is still there while it is built, and gone then: %s" % [there]); host.stop(false); host.get_parent().queue_free()

## What the engine complains about, from any thread.
class Ear extends Logger:
	var heard := []
	func _log_error(_f: String, _file: String, _line: int, code: String, why: String, _edit: bool, _type: int, _trace: Array[ScriptBacktrace]) -> void: heard.append(why if why != "" else code)
## The host closes the game while a guest builds the world. The guest builds it to the end, says what it has to say to nobody, and is told then.
func _left_alone() -> void:
	var net: Node = root.get_node("Net"); var far := Far.new(); var port := Door.open(func(p): return far.p.create_server(p, 1), ok); far.start(); net.join("127.0.0.1", port); ok(await _wait(func(): return far.here, 5.0), "in again")
	var ear := Ear.new(); OS.add_logger(ear); var on := []; var gone := []; var told := func(t): on.append(t)
	var left := func(id): gone.append([id, OS.get_thread_caller_id() == OS.get_main_thread_id()])
	var build := func(_m, _d): net.send("look", []); far.stop(); OS.delay_msec(600); net.send("fair", [true]); net.listen(true); net.send_state([]); on.append("built")
	net.failed.connect(told); net.multiplayer.peer_disconnected.connect(left); net.message.connect(build); net._msg("welcome", {parts = load("res://scripts/sim/sim.gd").PARTS}); net.message.disconnect(build); await _wait(func(): return on.size() > 1, 5.0); OS.remove_logger(ear)
	ok(on == ["built", "The host closed the session"], "first the world is done, then the news: %s" % [on]); ok(gone == [[1, false]], "peer_disconnected came once, on the thread: %s" % [gone]); ok(ear.heard.is_empty(), "nothing is sent to nobody: %s" % [ear.heard]); ok(not net.online, "and it is over")
	net.failed.disconnect(told); net.multiplayer.peer_disconnected.disconnect(left)

## Somebody drags a window, a disk wakes up, a driver thinks: both sides wait for each other.
func _standstill() -> void:
	var net: Node = root.get_node("Net"); var a := Far.new(); var lost := []; net.failed.connect(func(t): lost.append(t))
	# first the world, which may take seconds on a busy machine, then the lines: nobody would answer meanwhile
	var h := _hall("Hall", true); var host: Node = h[0]; var port: int = h[1]; var b := Far.new(); b.p.create_client("127.0.0.1", port); b.start()
	port = Door.open(func(p): return a.p.create_server(p, 1), ok); a.start(); net.join("127.0.0.1", port)
	ok(await _wait(func(): return a.here and host.multiplayer.get_peers().size() == 1, 5.0), "both in"); net.multiplayer.multiplayer_peer.get_peer(1).ping_interval(50); host._door[host.multiplayer.get_peers()[0]] = []   # or the silent one is sent away for never saying hello
	await create_timer(1.5).timeout
	a.still = Time.get_ticks_msec() + int(FREEZE * 1000.0); b.still = a.still; var end := a.still + 1500
	# how long the host has said nothing. The far side never sends a word itself, so that is up to here
	await create_timer(3.6).timeout; ok(not net.unanswered(), "before the first state nobody is late: the world is still being built"); net._msg("state", {players = {}}); await create_timer(2.0).timeout; ok(not net.unanswered(), "2 s is a bad line")
	await create_timer(1.6).timeout; ok(net.unanswered(), "after 3 s the host does not answer"); net._msg("ears", []); ok(not net.unanswered(), "any word will do"); await create_timer(1.0).timeout; OS.delay_msec(1800); await _wait(func(): return false, 0.2); ok(not net.unanswered(), "a hitch of our own is not theirs")
	await create_timer((end - Time.get_ticks_msec()) / 1000.0).timeout
	ok(lost.is_empty() and net.online, "a guest waits for a host who stands still: %s" % [lost]); ok(host.multiplayer.get_peers().size() == 1 and b.here, "a host waits for a guest who stands still"); a.stop(); b.stop(); host.stop(); net._msg("state", {players = {}}); net.stop(); ok(net.quiet < 0.0 and not net.unanswered(), "nor is anybody late when it is over")

## Bare connections that never say hello. They are only polled, here. Their time is set forward by hand, so nobody waits it out.
func _silent() -> void:
	var net: Node = root.get_node("Net"); var hall := root.get_node("Hall"); var host: Node = load("res://scripts/net.gd").new(); host.name = "Net"; host.dedicated = true; hall.get_child(0).free(); hall.add_child(host)
	var port := Door.open(func(p): return host.host({seed = 5, name = "mute", lock = "word"}, true, p), ok); ok(port > 0, "a host who rests"); var all: Array[ENetMultiplayerPeer] = []
	var call_ := func(): var p := ENetMultiplayerPeer.new(); p.create_client("127.0.0.1", port); p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); all.append(p)
	var poll := func(): for p in all: if p.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED: p.poll()
	var on := func() -> int: return all.filter(func(p): return p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED).size()
	var until := func(f: Callable, secs: float) -> bool: return await _wait(func(): poll.call(); return f.call(), secs)
	call_.call(); ok(await until.call(func(): return host.multiplayer.get_peers().size() == 1, 5.0), "one at the door"); var door: int = host.multiplayer.get_peers()[0]
	call_.call(); ok(await until.call(func(): return host.multiplayer.get_peers().size() == 2 and host._mute.size() == 2, 5.0), "and one who says nothing")
	host._door[door] = [PackedByteArray(), "", ""]; await until.call(func(): return false, 0.3); ok(on.call() == 2 and not host._mute.has(door), "neither is thrown out yet, and at the door no time runs")
	for id in host._mute: host._mute[id] = host.HELLO - 0.2
	ok(await until.call(func(): return on.call() == 1 and host.multiplayer.get_peers() == PackedInt32Array([door]), 3.0), "who said nothing for %d s is gone, who is at the door is not: %s" % [host.HELLO, host.multiplayer.get_peers()]); ok(host._mute.is_empty(), "and forgotten")
	for p in all: p.close()
	all.clear(); host._door.clear(); host.lock = ""; ok(await until.call(func(): return host.multiplayer.get_peers().is_empty(), 5.0), "all gone")
	for i in host.lines: call_.call()
	ok(await until.call(func(): return on.call() == host.lines and host.multiplayer.get_peers().size() == host.lines, 5.0), "every line is taken by silence: %d of %d" % [on.call(), host.lines])
	net.join("127.0.0.1", port); ok(await until.call(func(): return net.reached == net.IN, 6.0), "a guest gets in all the same"); ok(host.ready_peers.size() == 1 and on.call() >= host.lines - 2, "and no more went than had to: %d" % on.call())
	net.stop(); for p in all: p.close()
	host.stop()
