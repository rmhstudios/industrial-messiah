extends SceneTree
## godot --headless --path . -s tests/line.gd   What must not cost anybody the game: a machine that stands still for a while, on either side, and a world that takes long to build. ~18 s, tests/run.sh runs it.
## Beside each real `Net` stands a bare ENet peer on a thread of its own, so it goes on while this side is busy. It only answers and pings.
const FREEZE := 12.0   ## seconds. ENet by itself gives up after 5 to 10 on a good line
var n := 0; var fails := 0
func ok(c: bool, what: String) -> void: n += 1; if not c: fails += 1; print("  FAIL ", what)
func _initialize() -> void:
	await process_frame; var set_: Node = root.get_node("Settings"); set_.temp = true
	await _slow_loading(); await _standstill(); print("%d checks, %d failed" % [n, fails]); quit(1 if fails or n < 5 else 0)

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
func _port() -> int: return randi_range(25000, 60000)

## While a guest builds its world for seconds in one go, the host must still hear from it.
func _slow_loading() -> void:
	var net: Node = root.get_node("Net"); var far := Far.new(); var port := _port(); ok(far.p.create_server(port, 1) == OK, "a host"); far.start(); net.join("127.0.0.1", port)
	ok(await _wait(func(): return far.here, 5.0), "in"); await create_timer(1.5).timeout; far.worst = 0.0; var heard := []; var build := func(m, _d): heard.append(m); OS.delay_msec(2500)
	net.message.connect(build); net._msg("welcome", {}); net.message.disconnect(build); await _wait(func(): return false, 0.5)
	ok(heard == ["welcome"], "the world is built once"); ok(far.here and far.worst < 100.0, "the host hears from a guest who is loading. It took the line for one of %.0f ms" % far.worst); net.stop(); far.stop()

## Somebody drags a window, a disk wakes up, a driver thinks: both sides wait for each other.
func _standstill() -> void:
	var net: Node = root.get_node("Net"); var a := Far.new(); var port := _port(); a.p.create_server(port, 1); a.start(); var lost := []; net.failed.connect(func(t): lost.append(t)); net.join("127.0.0.1", port)
	var hall := Node.new(); hall.name = "Hall"; root.add_child(hall); set_multiplayer(SceneMultiplayer.new(), hall.get_path()); var host: Node = load("res://scripts/net.gd").new(); host.name = "Net"; host.dedicated = true; host.awake = true; hall.add_child(host)
	port = _port(); ok(host.host({seed = 5, name = "line"}, true, port) == "", "a host of our own"); var b := Far.new(); b.p.create_client("127.0.0.1", port); b.start()
	ok(await _wait(func(): return a.here and host.multiplayer.get_peers().size() == 1, 5.0), "both in"); net.multiplayer.multiplayer_peer.get_peer(1).ping_interval(50); await create_timer(1.5).timeout
	a.still = Time.get_ticks_msec() + int(FREEZE * 1000.0); b.still = a.still; await create_timer(FREEZE + 1.5).timeout
	ok(lost.is_empty() and net.online, "a guest waits for a host who stands still: %s" % [lost]); ok(host.multiplayer.get_peers().size() == 1 and b.here, "a host waits for a guest who stands still"); a.stop(); b.stop(); host.stop(); net.stop()
