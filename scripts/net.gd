extends Node
## Session and transport. One process may be server, client or both. The host's own client gets messages by direct
## call, remote clients by RPC, so both follow exactly the same path. See docs/NETWORKING.md.

signal message(name: String, data: Variant)
signal ents(stamp: float, rows: Array, part: int, parts: int)
signal people(rows: Array)
signal belts(bytes: PackedByteArray)
signal failed(text: String)
signal voice(from: int, bytes: PackedByteArray)
signal swift(id: String, bytes: PackedByteArray)
signal saving                  ## a save takes down now how things stand. `saved` tells of the same one
signal saved(error: String)   ## a save is on the disk, or why not
const SPARE := 2   ## lines beyond the crew: for who comes back while the host still believes in their old one, and to tell others that there is no room
const PORT := 24545; const LAN_PORT := 24546; const WAY_LINES := 24   ## WAY_LINES: lines of the port of a world of the site, see `Online._open_port`
var sim: Sim; var dedicated := false; var online := false; var save_name := ""; var my_name := "Worker"; var who := ""   ## who: id of this machine, see Settings.me. "" is nobody known
var ready_peers := {}; var _acc := 0.0; var _te := 0.0; var _tb := 0.0; var _ts := 0.0; var _tsp := 0.0; var _save_t := 0.0; var _nth := 0; var sim_ms := 0.0
var sent := 0; var _soon := false; var _stuck := 0; var _ta := 0.0; var _tm := 0.0; var _me := {}   ## sent: number of requests so far. The server reports how many it has handled, see Guess
var title := false   ## a world for artwork, tools/trailer/still.gd: never saved, never open to others
var halt := false   ## Time stands still. Only alone: while the menu is open, see `hud.alone`, or by the console
## Set while we are in a world that lives on the site, or on the way into one: Online. It decides then who comes in, what becomes of a dead line and what
## happens before we leave. `ticket`: what a guest shows the host of such a world.
var keeper: Node = null; var ticket := ""
var returning: Node = null   ## Returning: calls again when the line of a guest breaks in any other game. null for a bare `Net` and a server
var _lan: PacketPeerUDP; var _lan_t := 0.0; var upnp_status := ""; var host_label := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; (multiplayer as SceneMultiplayer).server_relay = false   # nobody talks to anyone but the host
	multiplayer.peer_disconnected.connect(_goes); left.connect(func(id): if sim: _gone(id, "left"); sim.leave(id); _lose(id)); get_tree().auto_accept_quit = false   # a closed window asks us first, see `_may_close`
	multiplayer.peer_connected.connect(_be_patient)
	multiplayer.connected_to_server.connect(func(): reached = GREETED; _heard = ms(); _hello.rpc_id(1, my_name, ("%s %s %s %s" % [Data.VERSION, "-", build(), ticket]).strip_edges()))
	multiplayer.connection_failed.connect(func(): _fail(NOBODY % _joined, true))
	multiplayer.server_disconnected.connect(func(): _fail(_why_over(), true))
## It is over. dead: nobody has said so, the line is gone.
func _fail(why: String, dead := false) -> void:
	var by := keeper if keeper else returning; if by == null or not by.fell(why, dead): stop(); failed.emit(why)

## Whoever stands still for a while (a window that is dragged, a slow disk) is not gone. By itself ENet gives up after 5 s on a good
## line, and does not say so to the one it gives up. PATIENCE, LONGEST: ms without a sign of life.
## ENet looks at them only when it sends something again, so a dead line is noticed after 21 to 40 s as measured. Both sides wait equally long.
const PATIENCE := 20000; const LONGEST := 30000
## A host that closes says so, and was heard until then. A line that ENet gives up has been silent for PATIENCE, and the engine tells of both alike. When it was
## our own game that stood still so long, the host has let go of us, and nobody closed anything.
var _heard := 0; var _frame := 0; var _woke := 0; var _stood := 0   ## ms on the clock: the last word from the host, our last frame, and when we last went on after we had stood still for `_stood` ms
func _why_over() -> String:
	_look_back(); if _stood > 0: return "Your game stood still for %d seconds. The line to the host was lost" % roundi(_stood * 0.001)
	return LOST if _frame - _heard >= PATIENCE - 1000 else OVER
const LOST := "The line to the host was lost"; const OVER := "The host closed the session"
func _look_back() -> void:
	var now := ms(); if now - _frame >= PATIENCE - 1000: _stood = now - _frame; _woke = now
	if reached in [CALLING, GREETED]: _heard += maxi(now - _frame - HITCH, 0)   # nobody can answer a game that stands still: see _patience
	_frame = now
## Nor does it keep anything back. When the round trip gets longer than it was, ENet throws away up to 31 of 32 packets that are not reliable, and
## goes on with that for seconds, in which others stand still. 5000: as ENet has it. 32: at once back to full. 0: it never slows down. What that costs: docs/NETWORKING.md.
func _be_patient(id: int) -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): _came.append(id); return   # see _meanwhile
	var q := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id); q.set_timeout(32, PATIENCE, LONGEST); q.throttle_configure(5000, 32, 0)

## Does work that takes seconds in one go and answers the others meanwhile, from a thread: a guest the host, a host who builds a world their guests. Else
## the other side measures those seconds as the round trip, and sends whatever is lost afterwards again only after 10 to 20 s: no order and no message
## arrives until then, or the line is given up. What comes in is kept and handed out afterwards. `_wire` keeps what we send and the thread apart.
## Somebody comes or leaves meanwhile: `peer_connected` and `peer_disconnected` come on the thread, where even `multiplayer` is out of reach, so nothing that
## touches the world or a node may be connected to them. Who came gets our patience afterwards. Who left is told by `left`: always on the main thread,
## and never in the middle of the work. So is `server_disconnected`: a guest is told when their world is done.
signal left(id: int)
var _went := PackedInt32Array()   ## who left meanwhile
var _came := PackedInt32Array()   ## who called meanwhile
func _goes(id: int) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id(): left.emit(id)
	else: _went.append(id)
var _wire := Mutex.new()
func _meanwhile(work: Callable) -> void:
	if sim and not online: work.call(); return   # alone
	var p := multiplayer.multiplayer_peer; var busy := [true]; var th := Thread.new(); th.start(_answer_for_us.bind(p, busy)); work.call(); busy[0] = false; th.wait_to_finish(); _frame = ms()   # we have not stood still
	var c := _came; _came = PackedInt32Array(); for id in c: if _alive(id): _be_patient(id)
	var l := _went; _went = PackedInt32Array(); for id in l: left.emit(id)
func _answer_for_us(p: MultiplayerPeer, busy: Array) -> void:
	var n := 0; if p == null: return   # nobody to answer: the line is gone
	while busy[0]:
		_wire.lock(); if p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED: p.poll(); if p.get_available_packet_count() > n: n = p.get_available_packet_count(); _heard = ms()
		_wire.unlock(); OS.delay_msec(10)

## A world that comes up in steps, see World.up, hears nothing until it stands. Messages wait here in their order. Snapshots are dropped: a newer
## one is never far. Our own simulation waits with them.
var hold := false: set = _held
var _late := []
func _held(x: bool) -> void:
	hold = x; if x: return
	var l := _late; _late = []; for q in l: _hand(q[0], q[1])
func _hand(msg: String, data: Variant) -> void:
	if hold: _late.append([msg, data])
	elif msg == "welcome" and sim: _meanwhile(message.emit.bind(msg, data))   # our own world is built in there, and others may be here already
	else: message.emit(msg, data)

## Seconds since the last word from the host, for a guest. Counted from the first `state` on, so not while the world is built, else -1.
## In small steps: after a hitch of our own, what came in meanwhile is not read yet. A host has no way to pause while others are there.
var quiet := -1.0; const QUIET := 3.0
func unanswered() -> bool: return quiet >= QUIET
func _word() -> void:
	quiet = minf(quiet, 0.0); _heard = ms(); if _heard - _woke > 2000: _stood = 0   # until then it may have been said before we stood still

## How far a guest has come on the way in, for the menu to say, and how long each part may take. ENet by itself calls for 31 s, and somebody who answers but
## never sends a world, such as a game too old to say why, would be waited for without end.
enum {AWAY, CALLING, GREETED, IN}
var reached := AWAY; const CALL := 15000; const GREET := 20000   ## ms. CALL: ENet has asked four times by then. GREET: without a word, so a slow line that still brings the world has all the time it needs
const NOBODY := "No answer from %s. Is that world open to friends, and its UDP port open in router and firewall?"
const DUMB := "%s answered, but sent no world. Do you both have the same version of the game?"
func way_in() -> String:
	if keeper and reached < GREETED: return keeper.busy
	if reached == CALLING: return "Calling %s" % _joined
	if reached != GREETED: return ""
	return "Connected. Waiting for the world" if _boxed.is_empty() else "Connected. The world is on its way, %d%%" % (100 * _box.size() / maxi(1, _boxed[0]))
## Only time in which we listened counts. A slow computer that makes its shaders for 15 s right after the call would else give up on a host who is there.
const HITCH := 100   ## ms that one frame counts at most
func _patience() -> void:
	var t := ms() - _heard; if not (reached == CALLING and t > CALL or reached == GREETED and t > GREET): return
	_fail((NOBODY if reached == CALLING else DUMB) % _joined, true)

## The clock by which a line is silent, a call has been long enough and a voice has had its share. A test that runs on a time of its own sets `clock`
## to it, see tests/crew_pair.gd. Else it is the wall. Only how long we block the game to say goodbye always goes by the wall.
var clock := -1
func ms() -> int: return clock if clock >= 0 else Time.get_ticks_msec()

func my_id() -> int:   # 0: nobody, the line is gone and we look for another way in
	var p := multiplayer.multiplayer_peer; return 1 if p == null else multiplayer.get_unique_id() if p.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED else 0

## A line on which nobody says `_hello` is closed after HELLO, else bare connections would take every line for good. When none is free, the one who has said
## nothing for longest goes at once, if that is CROWDED or more, so that somebody honest gets in. Counted in `_process` like `quiet`: a hitch of our own does not count.
const HELLO := 10.0; const CROWDED := 1.0   ## seconds
var lines := 0; var _mute := {}   ## lines: how many the port has. _mute: peer -> how long it has said nothing, while it is neither in nor at the door
func _close_mute(dt: float) -> void:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer; if p == null: return
	for id in multiplayer.get_peers():
		if ready_peers.has(id) or _door.has(id): _mute.erase(id); continue
		_mute[id] = _mute.get(id, 0.0) + dt; if _mute[id] >= HELLO: _cut(p, id)
	if _mute.is_empty() or p.host.get_peers().filter(func(q): return q.get_state() != ENetPacketPeer.STATE_DISCONNECTED).size() < lines: return
	var most := 0; for id in _mute: if _mute[id] >= CROWDED and (most == 0 or _mute[id] > _mute[most]): most = id
	if most: _cut(p, most)
## At once: one who never answers would else keep the line for up to LONGEST.
func _cut(p: ENetMultiplayerPeer, id: int) -> void: var q := p.get_peer(id); if q and q.is_active(): q.peer_disconnect_now()

## All that is kept about a line. What is new here has to be in here, in `stop`, and decided upon in `pass_on`.
## For the log of a server. No address in it: whoever has the log does not need to know where somebody lives.
func _gone(id: int, how: String) -> void: if dedicated and ready_peers.has(id) and sim.players.has(id): Note.info("SERVER", "%s %s, %d here" % [sim.players[id].name, how, sim.players.size() - 1])
func _lose(id: int) -> void: for d: Dictionary in [ready_peers, _me, _door, _flow, _deaf, _since, _stands, _load, _asked, _mute, _lines, ears]: d.erase(id)

## o: {crew, planet, seed, rules} or {save = name}; open = accept other players. For a world that lives on the site: keeper, file = what its copy here is
## called, name, party, peer = the port that is open already, and sim if it has been played before.
func host(o: Dictionary, open: bool, port := PORT, upnp := false) -> String:
	stop(); var note := ""
	title = o.has("title"); keeper = o.get("keeper")
	if o.has("file"):
		if not saver.claim(o.file): keeper = null; return "That garden is already open in another window"
		sim = o.sim if o.has("sim") else Sim.new(o.get("seed", randi() % 1000000), o.get("crew", 0), o.get("planet", 1)); save_name = o.file
	elif o.has("save"):
		if not saver.claim(o.save): return "That expedition is already running in another window"
		var r := Saves.open(o.save, o.get("copy", "")); if r.has("error"): saver.release(); return r.error
		sim = r.sim; save_name = o.save; note = r.note
	elif o.has("state"): sim = Sim.from_save(o.state)
	else: sim = Sim.new(o.get("seed", randi() % 1000000), o.get("crew", 0), o.get("planet", 1)); sim.take_rules(o.get("rules", {})); save_name = o.get("name", "Expedition") if Settings.temp or title else saver.fresh(o.get("name", "Expedition"))
	sim.emit = _emit; sim.archive = _archive; sim.desk = _desk; sim.parts.dev.rcon = rcon_word(); sim.save_name = o.name if keeper else saver.title(save_name) if save_name != "" and _saves() else save_name; sim.trust = true; sim.dedicated = dedicated; lock = String(o.get("lock", ""))
	if open:
		var e := open_up(port, upnp, o.get("peer"))
		if e != "": _let_go(sim); sim = null; keeper = null; saver.release(); return e
		if keeper: host_label = o.name; party.id = o.party
	else: multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _saves(): NativeEnd.listen()
	if not dedicated:
		var id_ := ""; if who != "" and keeper == null: id_ = word(who, sim.mark(), ""); sim.claim(id_, my_name, sim.folk_key(who))
		_welcome(1, my_name, id_ if keeper == null else who); if id_ != "": Settings.met(sim.mark(), "", sim.players[1].id, "")
	if note != "": Note.warn("SAVE", note); sim.toast(note, "bad", 1)
	return ""
## Keeps the world as it is under a name of its own, see Sim.archive. What is never saved has nothing to lose.
func _archive(n: String) -> String: return "" if Settings.temp or title else Saves.aside(sim, n, saver.view)
## What the console of the host needs from the machine, see Dev and Sim.desk.
func _desk(what: String, data: Variant) -> Variant:
	match what:
		"kick": _eject(data[0], data[1])
		"lock": lock = data
		"locked": return lock != ""
		"name": host_label = data if data != "" else "%s's expedition" % my_name
		"here": return {name = host_label if online else "", at = "" if not online or keeper else party.at[0] if party.at else "port %d" % my_port}
		"address": return _line_of(data).get_remote_address() if _line_of(data) and keeper == null else ""
		"ping": return roundi(_line_of(data).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if _line_of(data) else -1
	return null
func _line_of(id: int) -> ENetPacketPeer: return (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id) if _alive(id) else null
## Sent away, but not for good: they may knock again.
func _eject(id: int, why: String) -> void:
	if sim == null or not ready_peers.has(id) or id == 1 and not dedicated: return
	_gone(id, "was sent away"); sim.leave(id); _lose(id); _turn_away(id, why)
## The word with which a guest may run commands on this machine: --rcon WORD or MESSIAH_RCON. "": nobody may.
static func rcon_word() -> String:
	var a := OS.get_cmdline_user_args(); var i := a.find("--rcon"); return a[i + 1] if i >= 0 and i + 1 < a.size() and not a[i + 1].begins_with("--") else OS.get_environment("MESSIAH_RCON")
## Lets others into a running expedition.
func open_up(port := PORT, upnp := true, p: ENetMultiplayerPeer = null) -> String:
	if p: lines = WAY_LINES; _open(p, p.host.get_local_port(), upnp); return ""
	if not Invite.port_ok(port): return "The port must be a number from %d to %d" % Invite.PORTS
	if port == LAN_PORT: return "Port %d is where games on a network find each other. Choose another" % port
	p = ENetMultiplayerPeer.new(); lines = Data.MAX_PLAYERS + SPARE - (0 if dedicated else 1); if p.create_server(port, lines) != OK: return "Port %d is already in use" % port
	_open(p, port, upnp); return ""
func _open(p: ENetMultiplayerPeer, port: int, upnp: bool) -> void:
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); multiplayer.multiplayer_peer = p; online = true; _lan = null if keeper else PacketPeerUDP.new(); if _lan: _lan.set_broadcast_enabled(true); _lan.set_dest_address("255.255.255.255", LAN_PORT)
	host_label = sim.parts.dev.value("hostname") if sim else ""; if host_label == "": host_label = "%s's expedition" % my_name
	my_port = port; public_ip = ""; upnp_status = ""; party = {id = "%x" % (randi() << 20 | randi() & 0xfffff), at = []}; _announce()
	if keeper: return   # everybody comes through the crossing of the site: nothing to open, and no address to find out
	if upnp or not dedicated and not Settings.temp: Invite.enough = false; _looking = true; _ask_router(_look.bind(port, upnp))   # a server knows its own address, and tests have no business out there

# ---------------------------------------------------------------- the router
## What is asked of it is asked on threads, and each waits for the one before: so a port is never closed after it was opened anew, and the game waits
## for none of them. Each hands on `held`, see `look_out`. The last one is waited for when the program ends.
const LEASE := 3600; const RENEW := 1800.0   ## seconds
var _job: Thread; var _ours := {}; var _looking := false; var _renew_t := 0.0   ## _ours: what the router has open for us, while no thread has it
func _ask_router(work: Callable) -> void: var t := Thread.new(); t.start(_then.bind(_job, _ours, work)); _job = t; _ours = {}
static func _then(before: Thread, held: Dictionary, work: Callable) -> Dictionary:
	if before: held = before.wait_to_finish().get("held", {})
	return work.call(held)
static func _look(held: Dictionary, port: int, upnp: bool) -> Dictionary: _unmap(held); return look_out(port, upnp)
## A port that somebody else has meanwhile is not ours to close.
static func _renew(held: Dictionary) -> Dictionary:
	if held and held.u.add_port_mapping(held.port, held.port, "Industrial Messiah", "UDP", held.lease) == UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING: return {}
	return {held = held}
static func _unmap(held: Dictionary) -> Dictionary:
	if held: held.u.delete_port_mapping(held.port, "UDP")
	return {}
func _close_port() -> void:
	Invite.enough = true; _looking = false
	if _job or _ours: _ask_router(_unmap)
func _tend_router(dt: float) -> void:
	if _job and not _job.is_alive():
		var r: Dictionary = _job.wait_to_finish(); _job = null; _ours = r.get("held", {})
		if _looking and r.has("ip"): _looking = false; _renew_t = 0.0; public_ip = r.ip; upnp_status = r.text; _announce()
	if _ours.get("lease", 0) > 0:
		_renew_t += dt; if _renew_t >= RENEW and _job == null: _renew_t = 0.0; _ask_router(_renew)
func _exit_tree() -> void:
	_close_port(); if _job: _job.wait_to_finish(); _job = null

# ---------------------------------------------------------------- being found
## at: addresses under which the crew can be reached. Everyone in it knows them, so everyone can pass them on.
var party := {id = "", at = []}; var public_ip := ""; var my_port := PORT; var _joined := ""
func finding() -> bool: return _looking
func _announce() -> void:
	party.at = [] if dedicated or keeper else (["%s:%d" % [public_ip, my_port]] if public_ip != "" else []) + Invite.home_addresses().slice(0, 3).map(func(a): return "%s:%d" % [a, my_port])
	_emit("party", party)
## Finds out, on a thread, how the crew gets in from outside: our address as the internet sees it, and with `upnp` the router `u` is asked to let them through.
## That it says no does not mean that nobody gets in: the port may be forwarded by hand. So the address is shown either way.
## `held` is there when the router opened the port for us: {u, port, lease}. Only that is ever renewed or closed.
static func look_out(port: int, upnp: bool, ask := Invite.outside, u: Object = null) -> Dictionary:
	var here := Invite.home_addresses(); var me: String = here[0] if here else "this computer"; var by_hand := "Friends get in once your router forwards UDP %d to %s." % [port, me]
	if not upnp: return told(ask.call(), "", "", by_hand)
	if u == null: u = UPNP.new()
	var why := "Your router has no UPnP. "; var out := ""; var held := {}
	if u.discover(2000) == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		out = u.query_external_address(); var lease := _map(u, port); why = "Your router refused UPnP. "; if lease >= 0: why = ""; held = {u = u, port = port, lease = lease}
		if u.get_gateway().igd_our_addr != "": me = u.get_gateway().igd_our_addr
	var r := told(ask.call(), out, why, "" if why == "" else "Friends get in once your router forwards UDP %d to %s." % [port, me]); if held: r.held = held
	return r
## Opens the port for LEASE seconds, so that the router closes it by itself after a crash. Some only do it for good. Returns the lease it took, -1 for a no.
static func _map(u: Object, port: int) -> int:
	for lease: int in [LEASE, 0]: if u.add_port_mapping(port, port, "Industrial Messiah", "UDP", lease) == UPNP.UPNP_RESULT_SUCCESS: return lease
	return -1
## seen: our address as others see it. router: what the router believes it is, "" when it was not asked.
static func told(seen: String, router: String, why: String, by_hand: String) -> Dictionary:
	if router != "" and Invite.shared(router): return {ip = "", text = "Your provider shares one address between homes. Friends need a VPN such as Tailscale."}
	if router != "" and Invite.private(router): router = ""; by_hand = "There is a second router in front of yours. It has to forward the port too."; why = ""
	var ip := seen if seen != "" else router
	return {ip = ip, text = why + by_hand + ("" if ip != "" else (" " if why + by_hand != "" else "") + "Your internet address could not be found.")}

func join(ip: String, port := PORT) -> String:
	stop(); var to := Invite.parse(ip, port); if to.is_empty(): return "That address does not look right"
	ip = to[0]; port = to[1]; _joined = Invite.written(ip, port)
	if not ip.is_valid_ip_address(): var four := IP.resolve_hostname(ip, IP.TYPE_IPV4); if four != "": ip = four   # a home with both kinds of address forwards its port for this one
	_to = [ip, port]; var p := call_again(); if p == null: return "That address does not look right"
	multiplayer.multiplayer_peer = p; online = true; reached = CALLING; _frame = ms(); _heard = _frame; _stood = 0; NativeEnd.listen(); return ""   # told to end, a guest too says goodbye first, see _process
var _to := []   ## the number and port behind `_joined`: nobody waits for a name to be looked up twice
func call_again() -> ENetMultiplayerPeer:
	var p := ENetMultiplayerPeer.new(); if _to.is_empty() or p.create_client(_to[0], _to[1]) != OK: return null
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); return p
## Goes on with a line that stands already, see CrossingLine.Way and Returning. called: what the player reads in place of an address.
func take(p: ENetMultiplayerPeer, called: String, pass_: String, by: Node) -> void:
	stop(); keeper = by; ticket = pass_; _joined = called; multiplayer.multiplayer_peer = p; online = true; reached = CALLING; _frame = ms(); _heard = _frame; _stood = 0; NativeEnd.listen(); p.peer_connected.emit(1)   # it was said before anybody listened
## A guest says that it leaves and waits until the host has heard it, for half a second at most. `close` alone says it once, and when that
## is lost the host takes the guest for silent and keeps their place for up to 40 s.
const GOODBYE := 500   ## ms
func _goodbye(p: ENetMultiplayerPeer) -> void:
	if p == null or p.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED: return
	var q := p.get_peer(1); var end := Time.get_ticks_msec() + GOODBYE; q.peer_disconnect()
	while q.is_active() and q.get_state() != ENetPacketPeer.STATE_DISCONNECTED and Time.get_ticks_msec() < end: p.poll(); OS.delay_msec(2)
## A world that is over goes out of memory, once nobody is in the middle of it. Unless it goes on: the site gives us one that we had.
func _let_go(old: Sim) -> void: if old: (func(): if sim != old: old.forget()).call_deferred()
## keep: false when it has just been saved. A world of the site is handed over or put away first, and that can take seconds.
## The next world is told from its start: no clock runs on from the one before, and nothing counts as told already.
func _afresh() -> void:
	_me.clear(); _stuck = 0; _ears_told = []; _acc = 0.0; _nth = 0; _te = 0.0; _tb = 0.0; _ts = 0.0; _tsp = 0.0; _ta = 0.0; _tm = 0.1; _soon = false; _still = false; _since.clear()   # `_tm`: what you carry is told at once
func stop(keep := true) -> void:
	if keeper: var k := keeper; k.leave_now(); if keeper == k: keeper = null; keep = false
	ticket = ""
	if sim == null: _goodbye(multiplayer.multiplayer_peer as ENetMultiplayerPeer)
	if sim and keep: var e := save_now(); if e != "": Note.error("SAVE", "could not save: " + e)
	saver.release(); Terrain.drop_levelled()
	_close_port()
	_claim = {}; _let_go(sim); _late = []; hold = false; sim = null; reached = AWAY; title = false; halt = false; sent = 0; _afresh(); _save_t = 0.0; ears.clear(); _flow.clear(); _asked.clear(); ready_peers.clear(); _door.clear(); _deaf.clear(); _stands.clear(); _lines.clear(); _skip.clear(); pings = {}; _told = {}; _whole = {}; _busy = PackedInt32Array(); _at_work.clear(); _load.clear(); _mute.clear(); _box = PackedByteArray(); _boxed = []; _after = []; lock = ""; online = false; _lan = null; party = {id = "", at = []}; quiet = -1.0
	if multiplayer.multiplayer_peer: multiplayer.multiplayer_peer.close(); multiplayer.multiplayer_peer = null

# ---------------------------------------------------------------- saves
var _pace := 0.0   # how long a frame has taken of late
## Whether the save of every minute goes now. Copying the world takes a few milliseconds, so it waits for a frame in which the world did not move on and that does not follow a slow one, but 10 s at most.
static func calm(waited: float, busy: bool, dt: float, pace: float) -> bool: return waited > 60.0 and (waited > 70.0 or not busy and dt < pace * 1.25)
## tell: the player asked for it and wants to hear that it worked.
func save(tell := false) -> void:
	if sim == null or not _saves(): return
	_said(saver.poll(true)); _tell = tell; routine = false; _before_fault(); saving.emit(); saver.start(sim, save_name, sim.players.keys() if keeper else []); _save_t = 0.0
func _saves() -> bool: return keeper != null or not Settings.temp and not title
## Saves and waits for it. Empty when all is well, else what went wrong.
func save_now() -> String:
	if sim == null or not _saves(): return ""
	if eye.is_valid() and keeper == null: eye.call()
	saver.finish(); routine = false; _before_fault(); saving.emit(); saver.start(sim, save_name); var e := saver.finish(); saved.emit(e); if e == "": _kept()
	return e
func _kept() -> void: if dedicated: Note.info("SERVER", "saved, at %.1f s" % sim.time)
var eye := Callable()   ## takes a last picture of the world for its save, see `chronicles.gd`
var saver := Saves.new(); var _tell := false
var routine := false   ## the save on its way is only the one of every minute
## After a fault in the Rust core the world may no longer be whole. So its last save from before the first one is kept for good, as a copy.
var _faults := 0
func _before_fault() -> void: if _faults == 0 and NativeFaults.count() > 0: _faults = NativeFaults.count(); Saves.hold(save_name)
func _said(r: int) -> void:
	if r != Saves.DONE or sim == null: return
	saved.emit(saver.error)
	if saver.error != "": Note.error("SAVE", "could not save: " + saver.error); sim.toast("Could not save: %s" % saver.error, "bad", 1)   # again in a minute
	else: _kept(); if _tell: sim.toast("Saved", "good", 1)
	_tell = false

# ---------------------------------------------------------------- client -> server
## Two arguments for good: a host that takes another number of them never runs this, and the guest waits for ever. Whatever else there is to
## say stands behind the version: "-", where the id of the machine was until 0.6.3, then `build`. "0.7.0 - 1a2b3c4d". To the oldest hosts that is another version, and they say so.
@rpc("any_peer", "reliable") func _hello(name: String, version: String) -> void:
	var id := multiplayer.get_remote_sender_id(); if sim == null: return
	if ready_peers.has(id) or _door.has(id): return
	var why := misfit(version); if why != "": _turn_away(id, why); return
	if keeper: keeper.greet(id, version.get_slice(" ", 3)); return
	_door[id] = [Crypto.new().generate_random_bytes(16), name.left(40)]; _msg.rpc_id(id, "lock", [_door[id][0], sim.mark()])
	await _wait(10.0); if _door.has(id): _turn_away(id, "No answer from you")

## Raise it by hand when a message changes, comes or goes and `Sim.PARTS` stays the same. Several builds can carry one version number, and two that
## speak differently must not play together: the older one would miss buildings without a word.
const WIRE := 13
## Godot numbers the functions behind `@rpc` by the alphabet, and only the number is sent. So a new one needs a name that sorts behind `_voice`: in front
## of `_hello` or `_msg` it moves their numbers, and an older game and this one can no longer tell each other why they do not fit. The guest would wait for
## ever. Nor may any of the older ones go or be renamed. See `test_calls`.
## What this build can do, as a short word. In the order of the alphabet: the keys are StringNames, and those sort by where they lie in memory.
static func build() -> String: var k := PackedStringArray(Sim.PARTS.keys()); k.sort(); return ("%d %s" % [WIRE, " ".join(k)]).md5_text().left(8)
static var OTHER := "You and the host both have %s, but not the same build of it. Both should get the newest one" % Data.VERSION

## Why somebody who says this cannot join, or "". A version alone is a build from before there were ids, even with our own number.
static var MISFIT := "Version mismatch: host runs %s" % Data.VERSION
static func misfit(version: String) -> String:
	var q := version.split(" "); if q[0] != Data.VERSION: return MISFIT
	if q.size() < 2: return "The host runs a newer build of %s" % Data.VERSION
	return "" if q.size() > 2 and q[2] == build() else OTHER

## A crew can have a password. It never travels: the host sends 16 random bytes, the guest sends back what those and the
## password make together. One try for each connection, and the refusal takes a second, so guessing is slow.
var lock := ""; var key := ""; var _door := {}   ## lock: ours as host, key: what we try as guest, _door: who still has to answer
static func proof(salt: PackedByteArray, word: String) -> PackedByteArray: return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, ("messiah" + word).to_utf8_buffer(), salt)
@rpc("any_peer", "reliable") func _answer(b: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id(); if sim == null or not _door.has(id) or _door[id].size() < 2: return
	if b.size() > 1 and b[0] == ASK: if _door[id].size() == 2: _door[id].append(true); _msg.rpc_id(id, "lock", [_show(b)])
	if b.size() > 1 and b[0] == ASK: return
	var d: Array = _door[id]; _door[id] = []; var id_ := b.slice(1, 9).hex_encode() if b.size() > 9 and b[0] == SAY else ""; b = b.slice(9)
	if lock == "" and id_ != "" or b.size() == 32 and Crypto.new().constant_time_compare(proof(d[0], lock), b):
		if id_ == NO_WORD: id_ = ""
		_door.erase(id); sim.claim(id_, d[1]); _welcome(id, d[1], id_); return
	await _wait(1.0); _turn_away(id, "This crew has a password" if b.size() < 2 else "Wrong password")
## ---- who is who
## A host who heard the same word from us as every other host could take our place with them. So each world hears another one: made of ours (`who`), of its
## mark (`Sim.mark`) and of the address where we first came to it. Anybody can show a mark. So a world that has moved first shows that it knows us (`ASK`):
## only it and we have been told under what it keeps us. If it does not, it is a new one to us. See "Who is who" in docs/NETWORKING.md.
const SAY := 0; const ASK := 1; const NO_WORD := "0000000000000000"; const CLAIMS := 4
var _claim := {}   ## as guest, from the door to the welcome: {nonce, mark, from, own, met}
static func word(own: String, mark: String, from: String) -> String: return ("%s %s %s" % [own, mark, from]).sha256_text().left(16)
static func _hint(know: String) -> PackedByteArray: return ("who" + know).sha256_buffer().slice(0, 8)
func _at_door(d: Variant) -> void:
	if not d is Array: return
	if d.size() == 1 and _claim.has("own") and d[0] is PackedByteArray:
		for q: Array in _claim.met: if proof(_claim.own, q[2]) == d[0]: _say(q[1]); return
		_say(_joined); return
	if d.size() != 2 or not d[0] is PackedByteArray or d[0].size() != 16 or Sim.hex_id(d[1]) == "" or not _claim.is_empty(): return
	_claim = {nonce = d[0], mark = Sim.hex_id(d[1])}; var l: Array = Settings.profile.met.filter(func(q): return q[0] == _claim.mark); var here := l.filter(func(q): return q[3] == _joined)
	if who == "" or l.is_empty() or here: _say(here[0][1] if here else _joined); return
	_claim.met = l.slice(0, CLAIMS); _claim.own = Crypto.new().generate_random_bytes(16); var b := PackedByteArray([ASK]); b.append_array(_claim.own); for q: Array in _claim.met: b.append_array(_hint(q[2]))
	_answer.rpc_id(1, b)
func _say(from: String) -> void:
	_claim.from = from; var b := PackedByteArray([SAY]); b.append_array((word(who, _claim.mark, from) if who != "" else NO_WORD).hex_decode())
	b.append_array(proof(_claim.nonce, key) if key != "" else PackedByteArray([0])); _answer.rpc_id(1, b)
## What shows that we know one of those who ask, or nothing.
func _show(b: PackedByteArray) -> PackedByteArray:
	if b.size() < 25 or b.size() > 17 + 8 * CLAIMS: return PackedByteArray()
	for i in (b.size() - 17) / 8: for k: String in sim.folk: if _hint(k) == b.slice(17 + i * 8, 25 + i * 8): return proof(b.slice(1, 17), k)
	return PackedByteArray()

## Seconds on the wall. `host_timescale` is about the world: a line is as slow as it was, and guessing a password must not get ten times quicker.
## A timer counts the frame in which it is made in full, and that one may have taken 10 s: a host draws their world for the first time and hears only then who
## has called. So the clock decides, else a guest who has just said hello is turned away in the same frame.
func _wait(sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end: await get_tree().create_timer((end - Time.get_ticks_msec()) * 0.001, true, false, true).timeout
func _turn_away(id: int, why: String) -> void:
	_door.erase(id); if sim == null or not _alive(id): return
	if dedicated: Note.info("SERVER", "turned someone away: " + why)
	_msg.rpc_id(id, "kick", why); await _wait(3.0); if sim and _alive(id) and not ready_peers.has(id): multiplayer.multiplayer_peer.disconnect_peer(id)
## Is somebody with this id here already? Silent, it is what a crash left behind, and its place is free. While it still speaks, one person
## has started the game twice, and the second one plays as a stranger. So does whoever joins their own game: the host cannot be gone.
const SILENT := 2000; const LOADING := 20000   ## ms. Nobody speaks while their world is built
func _again(id_: Variant) -> String:
	var k := sim.folk_key(id_); if k == "": return ""
	for p: Sim.P in sim.players.values():
		if p.id != k: continue
		if p.peer == 1 or ms() - p.heard < SILENT: return ""
		_gone(p.peer, "left without a word"); _lose(p.peer); if _alive(p.peer): multiplayer.multiplayer_peer.disconnect_peer(p.peer)
	return id_
func _welcome(id: int, name: String, id_: Variant = "") -> void:
	var who_ := _again(id_); var k := sim.folk_key(who_); if sim.players.values().filter(func(q): return k == "" or q.id != k).size() >= Data.MAX_PLAYERS: _turn_away(id, "This crew is full"); return   # their own old self takes no place
	sim.join(id, name, who_); ready_peers[id] = true; _greet(id, false); sim.greeted(id); if dedicated: Note.info("SERVER", "%s joined, %d here" % [sim.players[id].name, sim.players.size()])
## over: they come from the garden before this one, on the same line, see `pass_on`.
func _greet(id: int, over: bool) -> void:
	_stands.erase(id); _told = {}; _busy = [-1]   # from here on everything anew, for whoever has only the welcome. No machine has this number, so also that none works
	var p: Sim.P = sim.players[id]; p.fair = false; if not over or ms() - p.heard < SILENT: p.heard = ms() + LOADING   # whose game had crashed by then does not become a stranger when they come back
	var w := sim.welcome(id); if keeper == null and id != 1: w.know = p.id
	w.you = id; w.pos = p.pos; w.over = over; _emit("welcome", w, id); if online: _emit("party", party, id)   # fair: until their own word on pranks is here, which their world sends when it stands

# ---------------------------------------------------------------- into the next world
## The ark has landed: everybody who is here goes over into `next`, on the line they are on. `host` would close it. Who was who and how many of
## their requests are done comes along, and so do the port, the password, the party, who listens and who still stands at the door or has yet to say hello. A guest hears of
## it as of any other world, with a second `welcome`. See "Passing over into another world" in docs/NETWORKING.md.
func pass_on(next: Sim) -> void:
	var old := sim; next.trust = true; next.dedicated = dedicated; next.archive = _archive; next.desk = _desk; next.save_name = old.save_name
	for p: Sim.P in old.players.values(): next.join(p.peer, p.name, "", p)
	next.emit = _emit; old.emit = func(_m, _d, _p = 0): pass
	sim = next; _afresh()
	for id: int in ready_peers: if id != 1 or dedicated: _deaf[id] = true; _greet(id, true)
	if dedicated: Note.info("SERVER", "goes over into garden %d, seed %d" % [sim.planet, sim.seed])
	save(); if ready_peers.has(1) and not dedicated: _greet(1, true)   # ours last: it builds a whole world
	old.forget()
## Whoever has not yet heard that they are in another world. What they still ask is about the old one: it is counted, or their guesses would never
## settle, and not done. `here` with our seed ends it. Snapshots wait until then too: they could arrive before a welcome that got lost once.
var _deaf := {}; var _since := {}   ## _since: peer -> what their clock said when they came over. Movement from then or before is late and counts from the old world
var _still := false                 ## the last word before a hush is out
func _over(id: int, act: String, args: Array) -> void:
	if act == "here" and args.size() > 1 and args[0] is int and args[1] is float and args[0] == sim.seed: _deaf.erase(id); _since[id] = args[1]
	var p: Sim.P = sim.players.get(id); if p: p.seq += 1
func send(act: String, args := []) -> int:
	sent += 1
	if sim: sim.request(1, act, args); _soon = _soon or act != "flow"   # to look at something changes nothing, so nobody needs a new state for it
	elif _linked(): _wire.lock(); _req.rpc_id(1, act, args); _wire.unlock()
	return sent
@rpc("any_peer", "reliable") func _req(act: String, args: Array) -> void:
	if sim: _asks(multiplayer.get_remote_sender_id(), act, args)
var _asked := {}   ## see Allowance
func _asks(id: int, act: String, args: Array) -> void:
	var may := Allowance.ask(_asked, id, act, args, ms() * 0.001)
	if may == Allowance.OUT: _eject(id, "Your game asked for too much at once"); return
	if _deaf.has(id): _over(id, act, args); return
	if may != Allowance.YES:   # not done, but counted: else the guesses of that guest would never settle
		var p: Sim.P = sim.players.get(id); if p: p.seq += 1
		if may == Allowance.QUIET: sim.toast("Wait a moment before you write again", "bad", id)
		return
	sim.request(id, act, args); _soon = _soon or act != "flow"
## s: [pos, yaw, pitch, anim, flags, vehicle pos, vehicle y, vehicle yaw, dig, time, id of the vehicle or worm being steered, where the eyes go,
## the Behemoth on whose deck they walk or 0, and if they like the weapon in hand (`Arms.byte`) and what only it is doing]. Up there place, yaw and eyes count from its hull: two machines never have it in quite the same place.
## Own channel: on a shared one, a lost request would hold back all movement behind it.
func send_state(s: Array) -> void:
	if sim: _apply_state(1, s)
	elif _linked(): _state.rpc_id(1, s)
@rpc("any_peer", "unreliable_ordered", "call_remote", 3) func _state(s: Array) -> void: if sim: _apply_state(multiplayer.get_remote_sender_id(), s)
func _apply_state(id: int, s: Array) -> void:
	var p: Sim.P = sim.players.get(id); if p == null or not Wire.stands(s) or _deaf.has(id) or s[9] <= _since.get(id, -1.0): return
	p.heard = ms(); _stands[id] = true
	var f: int = s[4]; p.stamp = s[9]; if s[10] == (p.vehicle if p.vehicle else p.worm): p.steer = Vector3(s[5].x, s[6], s[5].y); p.steer_yaw = s[7]   # sent before they climbed in, it is about something else
	var deck: int = maxi(0, s[12]) if s.size() > 12 and s[12] is int else 0; var hull: Sim.Ent = sim.ents.get(deck); if hull and hull.sub != "behemoth": deck = 0
	var turn := hull.yaw if hull and deck else 0.0; var new := deck != p.from and (deck == 0 or sim.time - p.left > Data.VILLAGE.late * Engine.time_scale); if new: p.from = deck   # up and off again before the first such word was here: it comes late and puts nobody up. A line is late by the clock on the wall, whatever `host_timescale` says
	p.yaw = s[1] + turn; p.pitch = s[2]; p.anim = s[3]; p.look = s[11] + turn
	p.run = f & 1; p.sneak = f & 2; p.block = f & 4; p.moving = f & 16; p.mine = f & 32
	p.arm = sim.parts.arms.sane(p, s[13] if s.size() > 13 else 0); var o: int = s[14] if s.size() > 14 and s[14] is int else 0; p.only = o if o >= Figures.WAVE and o <= Figures.REST or p.arm and o > 0 and o < Figures.WAVE else 0   # the weapon in hand, and what only it does or a sign, which needs none
	if f & 64 and p.dodge <= 0.0 and p.cd <= 0.0: p.dodge = 0.35
	if new and deck and p.on == 0: sim.parts.village.board(p, hull, s[0])   # `deck_on` got lost and comes again, but here they are up there. Only the first such word: later ones may be from before they left
	if deck and deck == p.on and p.seat == Sim.WALKS and p.dead <= 0.0: p.turn = turn; p.deck = s[0].limit_length(60.0); p.pos = sim.seat_pos(p); return   # an old one from before they climbed up, or after, is about something else
	if p.dead > 0.0 or p.on or deck: return   # what holds them says where they are
	if p.worm:   # the rider steers on their own machine
		var m: Sim.Ent = sim.ents.get(p.worm); if sim.trust and m and m.driver == id and s[10] == m.id: var to := (s[5] as Vector2).limit_length(1300.0); m.dist += m.pos.distance_to(to); m.pos = to; m.yaw = s[7]
		return
	p.pos = s[0]; var e: Sim.Ent = sim.ents.get(p.vehicle)
	if e and e.driver == id and e.lift <= 0.0 and s[10] == e.id: e.pos = (s[5] as Vector2).limit_length(1300.0); e.y = s[6]; e.yaw = s[7]; e.dig = s[8] and e.kind == "harvester"; p.pos = Vector3(e.pos.x, e.y if e.kind in Data.FLIES or e.kind == "boat" else sim.terrain.height(e.pos.x, e.pos.y), e.pos.y)

# ---------------------------------------------------------------- voices
## The host passes packets on, see "Voices" in docs/NETWORKING.md. It never opens one and trusts none: size and kind are
## checked, everyone has a budget, only so many speak at once, and who does not listen gets nothing.
var ears := {}; var _flow := {}; var _ears_told := []   ## ears: who listens. _flow: speaker -> [budget, when last, when last passed on]
func listen(on: bool) -> void:
	if sim: _ear(1, on)
	elif _linked(): _wire.lock(); _listen.rpc_id(1, on); _wire.unlock()   # called while the world is built, see _meanwhile
@rpc("any_peer", "reliable") func _listen(on: bool) -> void:
	var id := multiplayer.get_remote_sender_id(); if sim and ready_peers.has(id): _ear(id, on)
func _ear(id: int, on: bool) -> void:
	if on: ears[id] = true
	else: ears.erase(id)
func talk(b: PackedByteArray) -> void:
	if sim: _pass_on(1, b)
	elif _linked(): _talk.rpc_id(1, b)
@rpc("any_peer", "unreliable", "call_remote", 5) func _talk(b: PackedByteArray) -> void: if sim: _pass_on(multiplayer.get_remote_sender_id(), b)
@rpc("authority", "unreliable", "call_remote", 5) func _voice(b: PackedByteArray) -> void: if b.size() > 4: voice.emit(b.decode_u32(0), b.slice(4))
func _pass_on(id: int, b: PackedByteArray) -> void:
	if not online or not ears.has(id) or not Talk.may(_flow, id, ms() * 0.001) or not NativeEar.sane(b): return
	var c := PackedByteArray(); c.resize(4); c.encode_u32(0, id); c.append_array(b)
	for to in ears:
		if to == id: continue
		if to == 1 and not dedicated: voice.emit(id, b)
		elif _alive(to): _voice.rpc_id(to, c)
func _linked() -> bool: return multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

# ---------------------------------------------------------------- server -> client
## peer: 0 is everyone, a negative number everyone but that peer (who has already shown it).
func _emit(msg: String, data: Variant, peer := 0) -> void:
	var b := PackedByteArray(); var n := 0
	for id in (ready_peers if peer <= 0 else {peer: true}):
		if id == -peer: continue
		if id == 1 and not dedicated: _hand(msg, data); continue
		_wire.lock(); if not ready_peers.has(id) or not _alive(id): _wire.unlock(); continue
		var world := msg in ["welcome", "yours"]; if n == 0: b = var_to_bytes([msg, data]); n = b.size(); if n > BIG or world: b = b.compress(FileAccess.COMPRESSION_ZSTD)
		if world:
			_load[id] = [b, n, 0, [], 1 << 30]; for i in AHEAD: _next(id)
		elif n > BIG: _zip.rpc_id(id, b, n)
		else: _msg.rpc_id(id, msg, data)
		_wire.unlock()
## Everything larger goes compressed: a world to a sixth.
const BIG := 400; const HUGE := 1 << 26; const STREAMS := 1 << 21   ## bytes. The last: two for each tile of a garden that is nothing but streams
@rpc("authority", "reliable") func _zip(b: PackedByteArray, n: int) -> void:
	if n < 0 or n > HUGE: return
	var a: Variant = bytes_to_var(b.decompress(n, FileAccess.COMPRESSION_ZSTD)); if a is Array and a.size() == 2 and a[0] is String: _msg(a[0], a[1])
## A world goes in pieces, only so many ahead of what has arrived. ENet by itself sends all of it at once: the router of a narrow line throws most of
## that away, and what is lost again and again is sent again ever later. 50 kB took 20 s on 256 kbit/s. It begins with AHEAD pieces and with every one that is
## there one more may be under way, until they take longer by SLOWER ms than the quickest: then they wait in line somewhere. What a guest is told meanwhile waits behind it.
const PIECE := 1000; const AHEAD := 6; const SLOWER := 100
var _load := {}   ## peer -> [bytes, how many unpacked, next piece, when each was sent, quickest there and back]
var _box := PackedByteArray(); var _boxed := []; var _after := []   ## the guest: what has come, [how many bytes it will be, how many unpacked], what waits
func _next(id: int) -> void:
	var l: Array = _load.get(id, []); if l.is_empty() or not _alive(id): return
	var b: PackedByteArray = l[0]; var i: int = l[2]; l[2] = i + PIECE; l[3].append(ms()); if l[2] >= b.size(): _load.erase(id)
	_world_piece.rpc_id(id, i, b.size(), l[1], b.slice(i, i + PIECE))
@rpc("any_peer", "reliable") func _world_got() -> void:
	var id := multiplayer.get_remote_sender_id(); if sim == null or not sim.players.has(id) or not _load.has(id): return
	var l: Array = _load[id]; if l[3].is_empty(): return
	var t := ms(); var p: Sim.P = sim.players[id]; if p.heard > t: p.heard = t + LOADING
	var took: int = t - l[3].pop_front(); l[4] = mini(l[4], took); _next(id); if took < l[4] + SLOWER: _next(id)
@rpc("authority", "reliable") func _world_piece(at: int, whole: int, n: int, b: PackedByteArray) -> void:
	if at == 0: _box = PackedByteArray(); _boxed = [whole, n]; _after = []   # another world before the last one was all here: nobody will see that one
	if _boxed.is_empty(): return
	_word(); _box.append_array(b); _world_got.rpc_id(1); if _box.size() < _boxed[0]: return
	var c := _box; var k := _boxed; var l := _after; _box = PackedByteArray(); _boxed = []; _after = []; _zip(c, k[1])
	for q in l: if _linked(): _msg(q[0], q[1])
## The state of the world: all of it once after somebody came, then only what has changed since the last time, as `since`. It comes in order and
## nothing gets lost, so both sides know what the last one was. A guest puts it together again: beyond `_msg` everybody only ever sees a whole `state`.
var _told := {}; var _whole := {}; var _busy := PackedInt32Array(); var _at_work := {}   ## what everybody was told, what we were told, which machines were at work, and which we were told of
func _tell_state() -> void:
	var now := sim.slow_state(); if not dedicated and ready_peers.has(1): _hand("state", now)
	if ready_peers.size() <= (0 if dedicated else 1): return
	now = now.merged({players = _by_peer(now.players)}, true)   # by themselves, so that one who changes does not bring everybody along
	var here := 0 if dedicated else -1; if _told.is_empty(): _emit("state", now, here)
	else: _emit("since", Wire.diff(_told, now), here)
	_told = now.duplicate(true)
static func _by_peer(rows: Array) -> Dictionary:
	var r := {}; for a: Array in rows: r[a[0]] = a
	return r
## Which machines begin to work and which stop. All of them, once somebody is new.
func _tell_busy() -> void:
	var now := sim.active_ids(); if now == _busy: return
	if not dedicated and ready_peers.has(1): _hand("active", now)
	if ready_peers.size() > (0 if dedicated else 1):
		var is_ := {}; for i in now: is_[i] = true
		var was := {}; for i in _busy: was[i] = true
		var on := PackedInt32Array(); for i in now: if not was.has(i): on.append(i)
		var off := PackedInt32Array(); for i in _busy: if not is_.has(i): off.append(i)
		_emit("working", [on, off], 0 if dedicated else -1)
	_busy = now
## A host from before `build` lets everybody in who has its number. It greets with other parts than ours.
static func _fits(welcome: Dictionary) -> bool: var k: Array = welcome.get("parts", {}).keys(); return k.size() == Sim.PARTS.size() and Sim.PARTS.has_all(k)
@rpc("authority", "reliable") func _msg(msg: String, data: Variant) -> void:
	if msg == "kick": _fail(data if data != MISFIT else "The host runs an older build of %s" % Data.VERSION); return   # our own number: from before there were ids
	if not _boxed.is_empty(): _after.append([msg, data]); return
	if msg == "lock": _at_door(data); return
	if msg == "party":   # a dedicated server does not know its own address, but we found it
		party = data; if party.at.is_empty() and keeper == null and not _joined.begins_with("127."): party.at = [_joined]
	if msg == "pings":
		pings = {}
		if data is Dictionary: for id: Variant in data: if id is int and data[id] is int: pings[id] = data[id]
		return
	if msg == "since": Wire.patch(_whole, data); msg = "state"; data = _whole
	elif msg == "state": _whole = data
	elif msg == "working":
		if -1 in data[1]: _at_work.clear()   # all of them anew
		for i in data[1]: _at_work.erase(i)
		for i in data[0]: _at_work[i] = true
		msg = "active"; data = PackedInt32Array(_at_work.keys())
	if msg == "state": quiet = 0.0; data = _whole.duplicate(true); data.players = data.players.values()   # what we do ourselves is shown in it at once, see Guess
	if msg == "welcome" and not _fits(data): _fail(OTHER); return
	if msg == "welcome" and who != "" and _claim.has("from") and Sim.hex_id(data.get("know")) != "": Settings.met(_claim.mark, _claim.from, data.know, _joined); _claim = {}
	if msg in ["passing", "yours", "go", "moved", "folk"]:
		_word(); if keeper: keeper.told(msg, data)
		return
	_word(); if msg == "welcome": reached = IN; _late = []; quiet = -1.0; _meanwhile(message.emit.bind(msg, data)); return   # the whole world is built in there. What still waits is about another one
	_hand(msg, data)
@rpc("authority", "unreliable_ordered", "call_remote", 1) func _snap(b: PackedByteArray) -> void:
	_word(); if hold: return
	var a := Wire.unpack_ents(b); ents.emit(a[0], a[1], a[2], a[3])
@rpc("authority", "unreliable_ordered", "call_remote", 4) func _folk(b: PackedByteArray) -> void: _word(); if not hold: people.emit(Wire.unpack_people(b))
@rpc("authority", "unreliable_ordered", "call_remote", 2) func _belts(b: PackedByteArray, n: int) -> void: if not hold and n > 0 and n <= STREAMS: belts.emit(b.decompress(n, FileAccess.COMPRESSION_ZSTD))   # that much room is made before the first byte is read, whatever it says
@rpc("authority", "unreliable_ordered", "call_remote", 6) func _swift(id: String, b: PackedByteArray) -> void: if not hold: swift.emit(id, b)
func _alive(id: int) -> bool:   # several can leave in the same instant, then some are gone before we hear of it
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer; if p == null or not multiplayer.get_peers().has(id): return false
	var q := p.get_peer(id); return q != null and q.get_state() == ENetPacketPeer.STATE_CONNECTED
## Is it any use to send them snapshots? Not while their world is built: they throw them away, and on a narrow line they keep the world itself from
## arriving. With the first word on where they are it stands.
func _sees(id: int) -> bool: return (id != 1 or dedicated) and _stands.has(id) and not _deaf.has(id) and _alive(id)
var _stands := {}
## Whoever's line cannot keep up gets every second word about what moves, and the next one says all that this one would have. So orders still get through.
var _lines := {}; var _skip := {}   ## _lines: peer -> Narrow. _skip: [peer, what] that was left out last time
func _due(id: int, what: String) -> bool:
	if not _lines.has(id) or not _lines[id].slim: return true
	var k := [id, what]; if _skip.has(k): _skip.erase(k); return true
	_skip[k] = true; return false
func _feel_lines() -> void:
	for id: int in ready_peers:
		if not _sees(id): continue   # their world is still on its way, and that fills every line
		var l: Narrow = _lines.get_or_add(id, Narrow.new()); var was := l.slim
		if l.feel(_line_of(id).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME), ms() * 0.001) != was and dedicated: Note.info("SERVER", "the line of %s %s" % [sim.players[id].name if sim.players.has(id) else str(id), "cannot keep up" if l.slim else "keeps up again"])
## Milliseconds to each guest and back, for the Crew page. The host measures, the others hear of it every 2 s, in steps of 20 or it would never be the same twice.
var pings := {}; var _tl := 0.0
func _tell_pings() -> void:
	var l := {}; for id: int in ready_peers: if _sees(id): l[id] = snappedi(int(_line_of(id).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)), 20)
	if l != pings: pings = l; _emit("pings", l, -1)
## Our own line to the host. -1: there is none, as we are the host or nobody has answered yet.
func ping() -> int:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer; if sim or reached != IN or p == null or p.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: return -1
	return int(p.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
func _cast(f: Callable, b: PackedByteArray) -> void:
	var c := b.compress(FileAccess.COMPRESSION_ZSTD); for id in ready_peers: if _sees(id): f.call(id, c, b.size())

func _process(dt: float) -> void:
	if NativeEnd.asked(): if keeper == null or not keeper.close(): stop(); get_tree().quit(); return
	var real := dt / maxf(Engine.time_scale, 0.01)   # `host_timescale` is about the world. The line, the disk and the beacon go by the clock on the wall
	_tend_router(real)
	if sim == null: quiet += minf(real, 0.1) if quiet >= 0.0 else 0.0; _look_back(); _patience(); return
	_close_mute(minf(real, 0.1))   # up here: also while the world rests, is held or hushed
	if keeper and keeper.stands_still(): return
	if hold: _said(saver.poll()); return   # the garden before this one may have left its save half written
	if halt and not online:   # what stands in an open window follows all the same: who has signed in, a rule just changed
		_said(saver.poll()); _ts += dt; if _ts >= 0.5 or (_soon and _ts >= 0.08): _ts = 0.0; _soon = false; _tell_state()
		return
	if _rest(): _said(saver.poll()); _beacon(real); return
	var most := maxi(4, ceili(Engine.time_scale * 0.7))   # ticks in one frame. More with `host_timescale`, or a host at the 15 pictures a second of a window in the background would do 6 times where everybody's clock does 10
	Probe.go(); _acc = minf(_acc + dt, (most + 1) * Data.TICK); var t := Time.get_ticks_usec(); var n := 0
	while _acc >= Data.TICK and n < most and sim.heir == null: _acc -= Data.TICK; sim.tick(); n += 1; _nth += 1
	if n > 0: sim_ms = lerpf(sim_ms, (Time.get_ticks_usec() - t) / 1000.0 / n, 0.1)
	if n > 0: Probe.lap("sim")
	if sim.due: sim.due = false; save()
	if sim.heir: pass_on(sim.heir); return
	if sim.hush:   # one last state, so that everybody knows. After that no packet of this world may still be under way when the next one begins
		if not _still: _still = true; _tell_state()
		_said(saver.poll()); _beacon(real); return
	_still = false
	if n > 0:   # things the server moves: once per tick, stamped with the tick's time
		var a := sim.ent_snapshot(); if not dedicated: ents.emit(sim.time, a, 0, 1)
		if ready_peers.size() > (0 if dedicated else 1): var parts := Wire.pack_ents(sim.time, a); for id in ready_peers: if _sees(id) and _due(id, "snap"): for b in parts: _snap.rpc_id(id, b)
	if _nth >= 2: _nth %= 2; _swifts()   # by ticks and not by the clock, so that each packet holds a new step
	_ta += dt; _tm += dt; _te += dt; _tb += dt; _ts += dt; _tsp += dt; _save_t += real; var remote := ready_peers.size() > (0 if dedicated else 1)
	if _te >= 0.0333:   # people and what they drive: passed on as fast as they send it
		_te = fmod(_te, 0.0333); var q := sim.player_snapshot(); if not dedicated: people.emit(q)
		if remote: var b := Wire.pack_people(q); for id in ready_peers: if _sees(id) and _due(id, "folk"): _folk.rpc_id(id, b)
	if _tm >= 0.1:   # your own health and pack, as soon as they change
		_tm = 0.0; for id in ready_peers: var m := sim.me(id); var h := m.hash(); if _me.get(id) != h: _me[id] = h; _emit("me", m, id)
	if _tb >= 0.2:
		_tb = 0.0; var b := sim.belt_snapshot(); if not dedicated: belts.emit(b)
		if remote and b.size() > 0: _cast(func(id, c, s): if _due(id, "belts"): _belts.rpc_id(id, c, s), b)
	Probe.lap("movement")
	if _ts >= 0.5 or (_soon and _ts >= 0.08): _ts = 0.0; _soon = false; _tell_state(); Probe.lap("state")
	if _ta >= 0.5:
		_ta = 0.0; if remote: _feel_lines()
		_tl += 0.5; if _tl >= 2.0: _tl = 0.0; _tell_pings()
		var l := ears.keys(); if online and l != _ears_told: _ears_told = l; _emit("ears", l)
		_tell_busy()
		var no := sim.fac.nat.stuck(); var h := hash([no, ready_peers.size()]); if h != _stuck: _stuck = h; _emit("stuck", no)
		Probe.lap("active")
	if _tsp >= 1.0:
		_tsp = 0.0; var s := sim.spice.nat.drain_dirty(); if s.size() > 0: _emit("spice", s)
		Probe.lap("spice")
	if calm(_save_t, n > 0 or _ts == 0.0 or _ta == 0.0 or _tsp == 0.0, dt, _pace): Probe.go(); save(); routine = true; Probe.lap("save")
	_pace = lerpf(_pace, dt, 0.1)
	_said(saver.poll())
	_beacon(real)
## What parts have to say to each player by themselves, see `Part.swift`.
func _swifts() -> void:
	for q: Part in sim.parts.values():
		for id: int in ready_peers:
			var p: Sim.P = sim.players.get(id); if p == null: continue
			var b := q.swift(p); if b.is_empty(): continue
			if id == 1 and not dedicated: swift.emit(q.id, b)
			elif _sees(id) and _due(id, q.id): _swift.rpc_id(id, q.id, b)
func _beacon(dt: float) -> void:
	if _lan: _lan_t += dt; if _lan_t > 2.0: _lan_t = 0.0; _lan.put_packet(var_to_bytes(["IMSS", host_label, sim.players.size(), my_port, Data.VERSION]))
## A server with nobody on it saves and waits, so that no raid comes and nothing happens while the crew is asleep. --awake x keeps it going.
var resting := false; var awake := false
func _rest() -> bool:
	var r := dedicated and not awake and sim.players.is_empty()
	if r != resting: resting = r; Note.info("SERVER", "rests, nobody is here, at %.1f s" % sim.time if r else "goes on at %.1f s" % sim.time); _acc = 0.0; if r: save()
	return r
func _notification(what: int) -> void: if what == NOTIFICATION_WM_CLOSE_REQUEST and _may_close(): get_tree().quit()   # nobody else does it, see `_ready`
const SURE := 30000; var _warned := -SURE   ## ms in which closing the window again means it, and when they were told
## The window was closed. False: an online world goes into good hands first and then ends the game, or the world could not be saved and they are told.
func _may_close() -> bool:
	if keeper and keeper.close(): return false
	var e := save_now()
	if e != "":
		Note.error("SAVE", "could not save: " + e); var now := Time.get_ticks_msec()
		if not dedicated and now - _warned > SURE: _warned = now; sim.toast("Could not save: %s. Close the window again to leave without saving." % e, "bad", 1); return false
	stop(false); return true
## A guest to whom the world of the site was given: they run it now, or could not.
@rpc("any_peer", "reliable") func _yours(took: bool) -> void: if keeper and sim: keeper.taken(multiplayer.get_remote_sender_id(), took)
