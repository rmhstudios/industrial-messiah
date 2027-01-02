extends Node
## One of the two games in which tests/crew.sh plays scenes, `--bot crew --part host|guest --port N`. For each scene it opens or joins a world of its own
## and lets a new bot play in it, see tests/crew_bot.gd.
##   --pool DIR --turns PORT   one after the other as long as DIR has any, in simulated time
##   --scene NAME              that one and then the end, on the clock of the wall: for a bad line, whose delays are real
## Simulated: by `--fixed-fps 60` every picture is 1/60 s, however long it takes, and the two games take turns, one picture each. While one works the
## other stands still. So neither runs ahead, what one sends is there in the same picture every time, and a scene goes as fast as the processor makes it: a
## slow machine sees what a quick one sees. The word that passes the turn also carries the clock, `Net.clock`, so both read the same.
## Not simulated is ENet, whose clock is the engine's. While nothing gets lost that only decides when it says the same thing again. A scene about
## just that has `const REAL := true`: there both run side by side on the wall.

const NICK := {host = "Host", guest = "Guest"}; const ID := {host = "00000000000000aa", guest = "00000000000000bb"}
const APART := 60000   ## ms on the wall until the two have found each other
var a := {}; var part := "host"; var real := false   ## real: no turns, and pictures as long as they are on the wall
var _line: StreamPeerTCP; var _first := true; var _say := ""; var _told := ""; var _ms := 0.0; var _at := 0; var bot: Node

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; part = a.part; run()
func run() -> void:
	if a.has("scene"): await _play(a.scene); get_tree().quit(); return
	await get_tree().process_frame; if not _meet(): print("CREW %s never met the other game" % part); get_tree().quit(1); return
	multiplayer.peer_connected.connect(_never_give_up); get_tree().process_frame.connect(_pass); _pass(); TerrainView.kept = {}   # all worlds are on the same planet
	while true:
		var s := await _next(); if s == "": break
		await _play(s); _say = "through"; while _told != "through": await get_tree().process_frame
		_clear(); for i in 2: await get_tree().process_frame   # until the other one has read it, too
		_say = ""
	get_tree().process_frame.disconnect(_pass); get_tree().quit()

## A machine that stood still for half a minute has lost nothing: both games stood. But ENet looks at the wall and would let go, see `Net.PATIENCE`.
## Net's own handler comes first, and this has the last word. If a game dies, `_alone` says so at once.
func _never_give_up(id: int) -> void: if not real: (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id).set_timeout(32, 600000, 600000)
func _meet() -> bool:
	var end := Time.get_ticks_msec() + APART; var port := int(a.turns); var s := TCPServer.new(); if part == "host" and s.listen(port, "127.0.0.1") != OK: return false
	while Time.get_ticks_msec() < end:
		if part == "host" and s.is_connection_available(): _line = s.take_connection()
		if part == "guest" and _line == null: _line = StreamPeerTCP.new(); _line.connect_to_host("127.0.0.1", port)
		if _line: _line.poll()
		if _line and _line.get_status() == StreamPeerTCP.STATUS_CONNECTED: _line.set_no_delay(true); return true
		if part == "guest" and _line.get_status() != StreamPeerTCP.STATUS_CONNECTING: _line = null   # not there yet
		OS.delay_msec(5)
	return false
## At the beginning of every picture: the turn goes to the other game, and this one waits until it comes back. The host has the first one.
func _pass() -> void:
	if real:
		@warning_ignore("integer_division")
		var left := 1000000 / 60 - (Time.get_ticks_usec() - _at); if left > 0: OS.delay_usec(left)
		var now := Time.get_ticks_usec(); _ms += (now - _at) / 1000.0; _at = now; Net.clock = int(_ms); return
	if part == "host" or not _first: _ms += 1000.0 / 60.0; _give()
	_first = false; var h := _line.get_data(4); if h[0] == OK: h = _line.get_data((h[1] as PackedByteArray).decode_u32(0))
	if h[0] != OK: _alone(); return
	var x: Array = bytes_to_var(h[1]); _told = x[1]; if part == "guest": _ms = x[0]
	Net.clock = int(_ms); _carry()
func _give() -> void: var b := var_to_bytes([_ms, _say]); var n := PackedByteArray([0, 0, 0, 0]); n.encode_u32(0, b.size()); _line.put_data(n + b)
func _alone() -> void:
	get_tree().process_frame.disconnect(_pass); if is_instance_valid(bot) and bot.good and not bot.over: bot.over = true; print("CREW %s stops: the other game was gone while this one waited for %s" % [part, bot._doing])
	get_tree().quit(1)

## The line between the two. By itself a word and its answer would take two pictures, as long as a tap on a key: whatever is to be there "at once" could as
## well have waited for the host, and no scene would see it. So the host's game carries every packet from one socket to another once in a picture, and an
## answer takes three, 50 ms, as between two homes. Nothing gets lost and nothing overtakes.
var _door := UDPServer.new(); var _lines := []   ## [to the guest, to the host], a new one whenever they join
func _open() -> void: _lines = []; _door.stop(); if part == "host" and _door.listen(int(a.port) + 1, "127.0.0.1") != OK: printerr("ERROR: port %d is in use" % (int(a.port) + 1))
func _carry() -> void:
	if not _door.is_listening(): return
	_door.poll(); while _door.is_connection_available(): var h := PacketPeerUDP.new(); h.connect_to_host("127.0.0.1", int(a.port)); _lines.append([_door.take_connection(), h])
	for l: Array in _lines: for i in 2: while l[i].get_available_packet_count() > 0: l[1 - i].put_packet(l[i].get_packet())

## The host takes the first that nobody has and says so. "": there are none any more.
func _next() -> String:
	if part == "guest":
		while not _told.begins_with("play"): await get_tree().process_frame
		return _told.trim_prefix("play").strip_edges()
	var l := DirAccess.get_files_at(a.pool); l.sort()
	for f in l: if DirAccess.rename_absolute(a.pool.path_join(f), a.pool + ".taken".path_join(f)) == OK: return f
	_say = "play"; _give(); return ""   # it waits for that, and answers no more
func _play(s: String) -> void:
	var t0 := Time.get_ticks_msec(); var name_ := s.get_slice(".", s.get_slice_count(".") - 1); _keep(); print("CREW %s begins %s" % [part, s]); if a.has("turns"): seed(hash(name_))   # what a look or a sound is drawn from. The world has a seed of its own
	bot = load("res://tests/crew_bot.gd").new(); bot.pair = self; bot.scene = name_; bot.part = part; get_parent().add_child(bot)
	Net.my_name = NICK[part]; Net.who = ID[part]; var wall: bool = a.has("turns") and load("res://tests/crew/%s.gd" % name_).get_script_constant_map().has("REAL")
	if a.has("turns"): _open()
	var e: String = Net.host({seed = 5, crew = 1, name = "test"}, true, int(a.port)) if part == "host" else Net.join("127.0.0.1:%d" % (int(a.port) + int(a.has("turns") and not wall))); if e != "": printerr("ERROR: ", e); get_tree().quit(1)
	_say = "play " + s if part == "host" else ""
	if wall: if part == "host": _give()
	if wall: real = true; _at = Time.get_ticks_usec()
	if not await bot.ended: get_tree().quit(1); await get_tree().create_timer(APART).timeout
	real = false; _first = wall; await get_tree().process_frame   # out of what the bot was doing, or it could not be freed
	print("CREW %s ends %s after %.1f s, %.1f s of the game" % [part, s, (Time.get_ticks_msec() - t0) / 1000.0, bot.t])

# ---------------------------------------------------------------- as in a new game
func _all() -> Array: return [Net, Settings, Sfx, Pad, Voice, Con, get_tree()]
func _wires(o: Object) -> Array:
	var r := []; for q in o.get_signal_list(): for c in o.get_signal_connection_list(q.name): r.append([q.name, c.callable, c.flags])
	return r
var _kept := {}
func _keep() -> void: _kept = {v = Settings.v.duplicate(true), profile = Settings.profile.duplicate(true), achievements = Settings.achievements.duplicate(), wires = _all().map(_wires)}
## What a world leaves behind when it goes: nothing that the next scene could notice.
func _clear() -> void:
	bot.free(); var m := get_parent(); for k in ["world", "next", "menu", "ahead"]:
		if is_instance_valid(m.get(k)): m.get(k).free()
		m.set(k, null)
	for q in [Loading.now, Crossing.now]: if is_instance_valid(q): q.free()
	if multiplayer.multiplayer_peer: multiplayer.multiplayer_peer.close()   # both go at once, so nobody waits for a goodbye
	Net.stop(false); Con.close(); if Con.view: Con.view.free(); Con.view = null
	Engine.time_scale = 1.0; get_tree().paused = false; for k in ["v", "profile", "achievements"]: Settings.set(k, _kept[k])
	for k in ["_acc", "_te", "_tb", "_ts", "_tsp", "_ta", "_tm", "_save_t", "_nth"]: Net.set(k, 0)   # how far it is on the way to the next word of each kind: a scene is the same after any other
	var l := _all(); for i in l.size(): for c in _wires(l[i]): if not c in _kept.wires[i] and _of_scene(c[1].get_object()): (l[i] as Object).disconnect(c[0], c[1])
## What a scene has connected to something that outlives it. Nodes of the world are gone, and with them what they had connected.
func _of_scene(o: Object) -> bool: return o == null or o is CrewScene or o is Script
