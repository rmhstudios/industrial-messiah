extends Node
## Worlds that live on the site: anybody who may can open one, and whoever is in first runs it on their own machine. When they leave another one of the crew
## takes over, and the last one puts the save back. So nobody's computer has to stay on. The contract with the site, and how the hosts change:
## docs/networking/online.md, "Online worlds". Every question answers with what the site says, or {error, code}: words for a player and one of the site's codes.

signal changed
const ACCOUNT := preload("res://scripts/account.gd"); const NET := preload("res://scripts/net.gd")   ## their static functions, which the autoloads `Account` and `Net` are not to be asked for
const GAME := "industrial-messiah"; const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; const DIR := "user://online/"
const MOST := 16 << 20      ## bytes of a save, as the site has it
const BEAT := 10000         ## ms between two signs of life for the site. It waits for 30 s
const AGAIN := 2000         ## ms until the next one after one without an answer, which has used up 7000 by then. So two lost in a row still leave the world ours
const QUIET := 8.0          ## seconds without a word from the host until we ask the site who runs the world now
const LOST := 20000         ## ms for which we say that we have lost the host. If the site still hears him, it is only our line
const QUICK := 5000         ## ms for the one new way that is tried to a silent host before that, see `_go_in`
const HEARD := 14000        ## ms after which the site is sure whether it still hears a host
const TAKE := 12000         ## ms the next host has to take over, and one more for every 16 bytes that have to get there first
const PUT := 1500           ## ms the save on the site may hold up a change of hosts
const TRY := 90000          ## ms until we stop looking for a way back
var busy := "": set = _say  ## what is under way, for the player. "" for nothing
var world := {}             ## the `World` we are in, as the site describes it
var main: Node              ## scripts/client/main.gd, whose world we cover and wake
var _part := ""             ## "", "way" on the way in, "guest", "host"
var host_epoch := 0; var _hold_key := ""; var _line: CrossingLine.Host; var _way: CrossingLine.Way; var _run := 0   ## _line: as host, _way: as guest. _run: goes up with everything that ends what is under way
var _me := {}               ## the account we came in with. It counts until we leave, even if the site has signed us out meanwhile
var _people := {}           ## peer -> user id of whoever is in, for the host
var seen := {}             ## where we stood and looked when the picture was covered

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; Net.saved.connect(_on_saved); Account.changed.connect(func(): if Account.state == "in": _pay()); multiplayer.peer_disconnected.connect(func(id): if _people.erase(id): _tell_owner())
	if Account.state == "in": _pay.call_deferred()
func _say(t: String) -> void: if t != busy: busy = t; changed.emit()
func is_host() -> bool: return _part == "host"
## Whose account a peer plays with, as an id of the site, "" if we do not know. Only the host and the owner of the world do.
func who(peer: int) -> String: return _me.get("id", "") if peer == Net.my_id() else _people.get(peer, "")
func _tell_owner() -> void: changed.emit(); for p: int in _people: if is_host() and _people[p] == world.owner.id: Net.emit_message("folk", _people.merged({1: _me.id}), p)
func _set_part(p: String) -> void:
	_part = p; if p == "": TerrainView.kept = null
	elif TerrainView.kept == null: TerrainView.kept = {}   # whoever hosts next shows the same land
	changed.emit()

# ---------------------------------------------------------------- codes
## The join code in what somebody typed or pasted, as "ABCD-EFGH", or "".
static func code_in(text: String) -> String:
	var one := "([A-HJ-NP-Z2-9]{4})"; var t := text.strip_edges()
	for q in [["(?i)/join/%s[-\\s]?%s(?![A-Za-z0-9])" % [one, one], t], ["(?i)^%s[-\\s]*%s$" % [one, one], t], ["(?<![A-Za-z0-9-])%s-%s(?![A-Za-z0-9-])" % [one, one], t]]:   # a link, the code alone in any letters, and in a sentence only as we write it
		var m := RegEx.create_from_string(q[0]).search(q[1]); if m: return (m.get_string(1) + "-" + m.get_string(2)).to_upper()
	return ""
static func link(code: String) -> String: return Account.site + "/join/" + code

# ---------------------------------------------------------------- asking the site
const _AT := "/api/worlds"
static func _of(id: Variant, more := "") -> String: return _AT + "/" + str(id).uri_encode() + more
func _read(path: String) -> Dictionary: return await Account.api(HTTPClient.METHOD_GET, path)
func _write(path: String, d: Dictionary, ms := 20000) -> Dictionary: return await Account.api(HTTPClient.METHOD_POST, path, d, ms)
func list(q := "", cursor := "") -> Dictionary: return await _read(_AT + "?game=" + GAME + ("&q=" + q.uri_encode() if q != "" else "") + ("&cursor=" + cursor.uri_encode() if cursor != "" else ""))
func mine() -> Dictionary: return await _read(_AT + "/mine?game=" + GAME)
func look_up(code: String) -> Dictionary: var c := code_in(code); return await _read(_AT + "/code/" + c) if c != "" else NO_CODE
const NO_CODE := {error = "A join code has eight letters and numbers, such as ABCD-EFGH", code = "bad_input"}
func change(id: String, fields: Dictionary) -> Dictionary:
	var r := await Account.api(HTTPClient.METHOD_PATCH, _of(id), fields); if r.get("world") is Dictionary and world.get("id") == id: world = r.world; changed.emit()
	return r
func remove(id: String) -> Dictionary: return await Account.api(HTTPClient.METHOD_DELETE, _of(id))
func forget(id: String) -> Dictionary: return await _write(_of(id, "/leave"), {})
func saves(id: String) -> Dictionary: return await _read(_of(id, "/saves"))
func restore(id: String, save_id: String) -> Dictionary: return await _write(_of(id, "/restore"), {saveId = save_id})
func ban(id: String, user_id: String, on: bool) -> Dictionary:
	var r := await _write(_of(id, "/ban"), {userId = user_id, banned = on}); if on and not r.has("error") and is_host() and world.id == id: _out([user_id])
	return r
## A new one. from_save: a world of our own that goes on up there. The one here stays as it is.
func create(name_: String, visibility: String, password: String, from_save := "") -> Dictionary:
	var b := Saves.bytes(from_save) if from_save != "" else PackedByteArray(); if from_save != "" and b.is_empty(): return {error = "This save could not be opened. Open an earlier one under Earlier saves", code = "bad_input"}
	if b.size() > MOST: return {error = "This world is too large to upload", code = "bad_input"}
	var d := {game = GAME, name = name_, visibility = visibility, maxPlayers = Data.MAX_PLAYERS}; if password != "": d.password = password
	var r := await _write(_AT, d); if r.has("error") or b.is_empty() or not r.get("world") is Dictionary: return r
	var j := await _ask_in({id = r.world.id}); var e := j if j.has("error") else {error = Account.AWAY, code = "away"}   # only whoever runs a world may put a save there
	if j.get("role") == "host": e = await _put(r.world.id, int(j.epoch), b); await _write(_of(r.world.id, "/rest"), {epoch = int(j.epoch)})
	if e.has("error"): await remove(r.world.id); return e   # half of it is of no use to anybody
	return r
## The world as it stands on the site: {bytes} or {error, code}. For everybody who has been in it.
func _newest(id: String) -> Dictionary:
	var r := await Account.api(HTTPClient.METHOD_GET, _of(id, "/save"), null, 60000, MOST); if r.has("error"): return r
	return r if r.get("bytes") else {error = "Nobody has played in this world yet, so there is nothing to download", code = "bad_input"}
## The same as a file anywhere, for everybody who plays there. Whoever runs the world has the newest of it, and gets it as it is this moment. A save of a newer game is fine too: nothing is opened here.
func download(id: String, path: String) -> Dictionary:
	if busy != "": return {error = "Something else is still running. Try again in a moment", code = "busy"}
	const SAYS := "Downloading the world"; busy = SAYS; var b := PackedByteArray()
	if is_host() and world.get("id") == id and _leaving == 0:
		var how := []; var on := func(e: String) -> void: how.append(e)
		Net.save(); Net.saved.connect(on); await Account.until(func(): return not how.is_empty() or not is_host(), 30000); Net.saved.disconnect(on); if how == [""]: b = FileAccess.get_file_as_bytes(Saves.file(_file(id)))
	var r := {bytes = b} if b else await _newest(id); if busy == SAYS: busy = ""
	if r.has("error"): return r
	if Saves.about(r.bytes).is_empty(): return {error = "The download was damaged. Try again", code = "bad_save"}
	return {} if Saves.put_out(r.bytes, path) else {error = "The file could not be written there. Choose another folder", code = "disk"}
## And among our own saves. Answers {name}: what it is called there.
func keep_copy(id: String) -> Dictionary:
	var r := await _newest(id); if r.has("error"): return r
	var w := await mine(); var called := "World"; for x in w.get("worlds", []): if x.id == id: called = x.name
	var s := unpack(id, r.bytes); if s.has("error"): return s
	s.sim.forget(); var t := Saves.apart(called); var n := Saves.keep(called, r.bytes, {name = t}); return {name = t} if n != "" else {error = "The world could not be written. Free some space on this disk and try again", code = "disk"}

# ---------------------------------------------------------------- saves
static func _file(id: String) -> String: return DIR + id.validate_filename()
## Bytes that came from somebody else, opened with the same care as a save from the disk: whole, no larger than it may be, and sound. {sim} or {error, code}.
func unpack(id: String, b: PackedByteArray) -> Dictionary:
	if b.size() > MOST: return {error = "The save of this world is damaged and could not be opened", code = "bad_save"}
	var at := _file(id) + ".in"; DirAccess.make_dir_recursive_absolute(DIR); var f := FileAccess.open(at, FileAccess.WRITE); if f == null: return {error = "The world could not be written. Free some space on this disk and try again", code = "disk"}
	f.store_buffer(b); f.close(); var r := [{}]; Net.meanwhile(func(): r[0] = Saves.open_file(at)); DirAccess.remove_absolute(at)
	return {sim = r[0].sim} if r[0].has("sim") else {error = "This world was saved by a newer version of the game. Update the game to open it", code = "newer_save"} if r[0].newer else {error = "The save of this world is damaged and could not be opened", code = "bad_save"}
func _put(id: String, epoch: int, b: PackedByteArray, ms := 60000) -> Dictionary: return await Account.api(HTTPClient.METHOD_PUT, _of(id, "/save?epoch=%d" % epoch), b, ms)
## What the site has not got yet: world -> the epoch it was played in. Only here it is on this disk, so it is offered again, also after a new start of
## the game. Once somebody else has gone on with the world the site says no, and that is the end of it.
const DEBTS := DIR + "owed.json"
func _debts() -> Dictionary: var d = JSON.parse_string(FileAccess.get_file_as_string(DEBTS)) if FileAccess.file_exists(DEBTS) else null; return d if d is Dictionary else {}
func _owe(id: String, epoch: int) -> void:
	var d := _debts(); if int(d.get(id, {}).get("epoch", 0)) == epoch: return
	if epoch > 0: d[id] = {epoch = epoch, site = Account.site, user = _me.get("id", "")}
	elif not d.erase(id): return
	Saves.put(DEBTS, JSON.stringify(d))   # whoever is killed or loses power here still has the old one whole
## Has the site not got all of the world we run yet?
func owes() -> bool: return _sending or _debts().has(world.get("id", ""))
var _paying := false
func _pay() -> void:
	if _paying or Account.state != "in": return
	_paying = true; var d := _debts()
	for id: String in d:
		if is_host() and world.get("id") == id or d[id].get("site") != Account.site or d[id].get("user") != Account.user.get("id"): continue
		var b := Saves.bytes(_file(id)); var r := await _put(id, int(d[id].epoch), b) if b and b.size() <= MOST else {}
		if r.get("code") in ["away", "sign_in", "too_many"]: continue
		_owe(id, 0); if not r.has("error"): await _write(_of(id, "/rest"), {epoch = int(d[id].epoch)})
	_paying = false
var _sending := false; var _again := false; var _told_away := false
func _on_saved(e: String) -> void: if is_host() and e == "" and _leaving == 0: _owe(world.id, host_epoch); _send_up()
## The save as it lies on our disk, to the site. One at a time, and the last one always.
func _send_up() -> void:
	if _sending: _again = true; return
	_sending = true; _again = true
	while _again and is_host():
		_again = false; var id: String = world.id; var ep := host_epoch; var r := await _put(id, ep, FileAccess.get_file_as_bytes(Saves.file(_file(id)))); if not is_host() or ep != host_epoch: _again = true; continue
		if not r.has("error"): _owe(id, 0); _told_away = false
		elif r.code == "not_host": _dethroned()
		elif not _told_away: _told_away = true; if Net.sim: Net.sim.toast("%s. Until then the world is saved on this computer" % r.error, "bad", 1)
	_sending = false

# ---------------------------------------------------------------- the way in
## what: {id or code, password}. Leaves whatever is being played. Answers {role, world} once the world is here and only has to be drawn, or {error, code}.
func enter(what: Dictionary) -> Dictionary:
	if _part == "way": return {error = "A world is already loading", code = "busy"}
	if Account.state != "in": return {error = "Sign in with RMH Studios first", code = "sign_in"}
	var q := {}; if what.get("id", "") != "": q.id = what.id
	else: q.code = code_in(what.get("code", "")); if q.code == "": return NO_CODE
	if what.get("password", "") != "": q.password = what.password
	var away: bool = main != null and main.world != null; if away: cover("")
	if is_host(): await leave()
	if Net.sim or Net.online: Net.stop()
	_run += 1; var me := _run; _me = Account.user.duplicate(); Net.keeper = self; seen = {}; _set_part("way"); busy = "Looking for the world"
	await Account.until(func(): return not _paying, 20000); await _pay(); if me != _run: return {error = "", code = "cancelled"}   # what we still have goes first, or we would open an older one
	var r := await _go_in(q, me, true); if me != _run: return {error = "", code = "cancelled"}
	busy = ""; if r.has("error"): Net.keeper = null; Net.stop(false); _end(); if away: Net.failed.emit(r.error)   # what was played before is over
	return r
## Every question on the way in.
func _ask_in(q: Dictionary, lost := 0) -> Dictionary:
	var d := q.merged({game = GAME, version = Data.VERSION, build = NET.build(), format = Sim.FORMAT}); if lost: d.lost = lost
	var j := await _write(_AT + "/join", d, 10000); if j.has("error"): return j
	if not j.get("world") is Dictionary or not j.world.get("id") is String or not j.world.get("owner") is Dictionary or not j.get("role") in ["host", "guest", "wait"]: return {error = Account.AWAY, code = "away"}
	return j
## Until we are in, one way or the other. lost: the epoch whose host does not answer. dead: a line that may still come back, and then nothing has happened.
## Often it is only our line that broke. So the first question goes without `lost`, and if he still hosts, one new line to him is tried at once.
func _go_in(q: Dictionary, me: int, first: bool, lost := 0, dead := false) -> Dictionary:
	var t0 := Time.get_ticks_msec(); var since := t0; var last := {}; var fresh := lost != 0   ## fresh: that first question is still to be answered
	while true:
		if Time.get_ticks_msec() - since > LOST and lost: lost = 0; since = 1 << 60   # he lives: the site hears him
		var j := await _ask_in(q, 0 if fresh else lost); if me != _run: return {}
		if dead and _heard_again(): return {back = true}
		var late := Time.get_ticks_msec() - t0 > (TRY if not first else 45000)
		if j.has("error"):
			if fresh and j.code == "full": fresh = false; continue   # only `lost` asks whether he is gone, and then there may be room
			if not j.code in ["away", "too_many"] or late or first: return j
			await Account.wait(1500); if me != _run: return {}
			continue
		q = {id = j.world.id}   # from here on we are a member
		var quick: bool = fresh and j.role == "guest" and int(j.epoch) == lost; fresh = false
		match j.role:
			"wait":
				if first and lost and Time.get_ticks_msec() - since > HEARD: return last   # the site hears him, so the way to him is what is missing
				if lost == 0: last = {error = "This world is changing hosts. Try again in a moment", code = "wait"}; if first: busy = "The world is changing hosts"
			"host": return await _run_it(j, me)
			"guest":
				if first: busy = "Connecting to %s" % j.world.name
				var side := {}; if quick: side = {on = true, out = false, got = {}}; _ask_beside(q, lost, me, side)
				var how := await _join(j, me, dead, side); if me != _run: return {}
				if how == "": return {role = "guest", world = world}
				if how == "back": return {back = true}
				if how == "ours": return await _run_it(side.got, me)
				if quick: since = Time.get_ticks_msec(); continue   # more than the way is wrong. On with `lost`, and `LOST` counts from here
				last = {error = how, code = "no_way"}; if first and not how in NO_WAY.values(): last.code = "refused"; return last
				if first and lost == 0: lost = int(j.epoch); since = Time.get_ticks_msec(); busy = how   # he may be gone, and then the world is ours in a few seconds
		if late: return last
		await Account.wait(clampi(int(j.get("retryMs", 1000)), 200, 2000)); if me != _run: return {}
	return {}
func _heard_again() -> bool: return Net.sim == null and Net.quiet >= 0.0 and Net.quiet < 1.5 and Net.linked()
## While that line is tried the site is asked with `lost` as ever: if he has crashed, nobody waits for our try. side: {on, out: a question is under way,
## got: an answer of another epoch, so the world is ours or another's already}.
func _ask_beside(q: Dictionary, lost: int, me: int, side: Dictionary) -> void:
	while side.on and me == _run:
		side.out = true; var j := await _ask_in(q, lost); side.out = false
		if int(j.get("epoch", lost)) != lost: side.got = j; return
		await Account.wait(clampi(int(j.get("retryMs", 1000)), 200, 2000))
## "" when we are in, "back" when the old line speaks again, "ours" when the world is ours meanwhile, "moved" when another has it, else why not.
## side: see `_ask_beside`, for a short try.
func _join(j: Dictionary, me: int, dead: bool, side := {}) -> String:
	var w: CrossingLine.Way = null
	if CrossingLine.sane(j.get("crossing")):
		w = CrossingLine.Way.new(j.crossing, QUICK) if side else CrossingLine.Way.new(j.crossing)
		await Account.until(func(): return me != _run or w.poll() != "" or dead and _heard_again() or side and not side.got.is_empty(), 20000)
	if side:   # an answer that is under way may give us the world, and then it is ours whatever the line does
		side.on = false; await Account.until(func(): return me != _run or not side.out, 11000)
		if me == _run and side.got:
			if w: w.stop(); if w.peer: w.peer.close()
			return "ours" if side.got.role == "host" else "moved"
	if w == null: return CLOSED
	if me != _run or w.how == "": w.stop(); return "back" if me == _run and dead and _heard_again() else NO_WAY[w.far]
	if w.peer == null: Note.warn("ONLINE", "no way, as far as: %s" % w.far); return NO_WAY[w.far]
	_why = ""; _people = {}; cover(""); _drop(); _way = w; Net.my_name = _me.name; Net.who = ""; Net.take(w.peer, j.world.name, str(j.get("ticket", "")), self); _is_in(j); _set_part("way")
	await Account.until(func(): return me != _run or _why != "" or Net.reached == Net.IN, 60000); if me != _run: return ""
	if Net.reached != Net.IN: return _why if _why != "" else NO_WAY.line
	Note.info("ONLINE", "guest"); _set_part("guest"); return ""
const NO_WAY := {   ## by CrossingLine.Way.far: whose line it is that fails
	away = "The server that connects players does not answer. It is off, or a firewall blocks UDP 24600 to 25000",
	host = "The host of this world cannot reach the server that connects players",
	line = "The host of this world does not answer. Try again"}
const UNHEARD := "Nobody can join: the server that connects players does not answer. It is off, or a firewall blocks UDP 24600 to 25000"
const CLOSED := "Worlds of other players cannot be joined at the moment. Try again later"
var _why := ""
func _is_in(j: Dictionary) -> void: world = j.world; host_epoch = int(j.epoch); changed.emit()
## The line there was, without a long goodbye: whoever was at its end does not hear us or knows it already.
func _drop() -> void:
	Net.keeper = null; var p := Net.multiplayer.multiplayer_peer as ENetMultiplayerPeer; if p and Net.sim == null and Net.quiet > 2.0: p.close()

# ---------------------------------------------------------------- the host
func _party(id: String) -> String: return ("crew " + id).sha256_text().left(16)   # the same whoever runs it, and nobody reads the world out of it
## The world is ours. `sim`: as the last host gave it to us, else it comes from the site. ready: called once others can come in.
func _run_it(j: Dictionary, me: int, sim: Sim = null, opened := Callable()) -> Dictionary:
	_is_in(j); _hold_key = str(j.get("hostKey", "")); var id: String = j.world.id; var ep := host_epoch; var o := {keeper = self, name = str(j.world.name), file = _file(id), party = _party(id), crew = 0}; var lease := [true]
	if sim: o.sim = sim
	elif j.get("hasSave", false):
		busy = "Downloading the world"; cover("")
		_beating(id, ep, lease); var b := await Account.api(HTTPClient.METHOD_GET, _of(id, "/save?epoch=%d" % ep), null, 60000, MOST); if me != _run: lease[0] = false; _rest(id, ep); return {}
		var r: Dictionary = b if b.has("error") else unpack(id, b.bytes) if b.get("bytes") else {error = Account.AWAY, code = "away"}
		if r.has("error"): lease[0] = false; await _rest(id, ep); return r   # never an empty garden in the place of one that cannot be read
		o.sim = r.sim
	lease[0] = false; o.peer = _open_port(); if o.peer == null: await _rest(id, ep); return {error = "No network port is free on this computer. Close other programs that use the network and try again", code = "no_port"}
	_people = {}; _line = CrossingLine.Host.new(j.crossing, o.peer.host) if CrossingLine.sane(j.get("crossing")) else null
	if opened.is_valid(): await opened.call(); if me != _run: _rest(id, ep); return {}
	_drop(); Net.my_name = _me.name; Net.who = _me.who; _set_part("host"); _held = false; var e := Net.host(o, true, 0)
	if e != "": _line = null; await _rest(id, ep); return {error = e, code = "no_port"}
	_until_it_stands(ep); Note.info("ONLINE", "host, epoch %d, UDP %d" % [ep, Net.my_port]); Net.save_t = 50.0 if not o.has("sim") else 30.0; _keep(ep); return {role = "host", world = world}   # a new garden is on the site after a few seconds
func _rest(id: String, ep: int) -> void: await _write(_of(id, "/rest"), {epoch = ep}, 5000)
## Any port: everybody comes through the crossing. More lines than people, for one who comes back while his old line is still dying.
static func _open_port() -> ENetMultiplayerPeer: var p := ENetMultiplayerPeer.new(); return p if p.create_server(0, Net.WAY_LINES) == OK else null
func _beat(id: String, ep: int) -> Dictionary:
	var l := _people.values(); l.append(_me.id); return await _write(_of(id, "/beat"), {epoch = ep, players = l, seconds = int(Net.sim.time) if Net.sim else 0}, 7000)
## How long until the next beat. `too_many` is an answer, and gets the long one.
static func _pause(r: Dictionary) -> int: return AGAIN if r.get("code") == "away" else BEAT
## Before the world stands: only that the lease stays ours.
func _beating(id: String, ep: int, on: Array) -> void:
	await Account.wait(BEAT)
	while on[0]: var r := await _beat(id, ep); await Account.wait(_pause(r))
func _until_it_stands(ep: int) -> void:   # while our own world is built nothing goes out, and the others would take us for dead
	while is_host() and ep == host_epoch and Net.hold: _tell_all("passing", []); await Account.wait(1000)
func _keep(ep: int) -> void:
	while is_host() and ep == host_epoch and _leaving == 0:
		var r := await _beat(world.id, ep); if not is_host() or ep != host_epoch or _leaving: return
		if r.get("code") == "not_host": _dethroned(); return
		var bad: Array = r.banned if r.get("banned") is Array else []; if _me.id in bad or r.get("code") == "banned": await leave(); Net.failed.emit(OUT); return
		if _line and CrossingLine.sane(r.get("crossing")): _line.renew(r.crossing)
		if not r.has("error"): _out(bad); if _debts().has(world.id) and not _sending: _send_up()
		await Account.wait(_pause(r))
const OUT := "The owner of this world has banned you"
func _out(ids: Array) -> void: for p: int in _people.keys(): if _people[p] in ids: _people.erase(p); Net.eject(p, OUT)
## Somebody knocks, with a ticket from the site.
func greet(peer: int, ticket: String) -> void:
	var t := vouch(ticket, _hold_key, world.id, host_epoch, Account.now()); if t.is_empty(): Net.turn_away(peer, "The host could not confirm who you are. Join from the list of worlds or with a join code"); return
	if t.u == _me.id: Net.turn_away(peer, "You are in this world already"); return
	for p: int in _people.keys(): if _people[p] == t.u: _people.erase(p); Net.eject(p, "You joined this world from another computer")
	_people[peer] = t.u; Net.welcome_to(peer, t.n, t.i); _tell_owner()
## What a ticket says, or {}: made by the site for this world, this epoch and this moment. Its proof is looked at before anything that stands in it.
static func vouch(ticket: String, hold_key: String, id: String, epoch: int, at: float) -> Dictionary:
	var q := ticket.split("."); if q.size() != 2 or hold_key == "" or ticket.length() > 2048: return {}
	var mac := ACCOUNT.un64(q[1]); if mac.size() != 32 or not Crypto.new().constant_time_compare(Crypto.new().hmac_digest(HashingContext.HASH_SHA256, hold_key.to_utf8_buffer(), q[0].to_utf8_buffer()), mac): return {}
	var d = JSON.parse_string(ACCOUNT.un64(q[0]).get_string_from_utf8()); if not d is Dictionary or d.get("w") != id or not d.get("e") is float or int(d.e) != epoch or not d.get("x") is float or d.x < at: return {}
	if not d.get("u") is String or d.u == "" or not d.get("n") is String or SimRoster.hex_id(d.get("i")) == "": return {}
	return {u = d.u, n = d.n, i = d.i}
## The site has given the world to somebody else, for we were silent for too long. What we have since then stays on our disk, and we go in again like anybody.
func _dethroned() -> void:
	if not is_host() or _leaving: return
	Note.info("ONLINE", "no longer host, epoch %d" % host_epoch); _run += 1; var me := _run; _owe(world.id, 0); _held = true; cover("Another player is the host now. Joining them"); _tell_all("moved", []); _line = null
	await Account.wait(400); if me != _run: return
	Net.keeper = null; Net.saver.finish(); Net.stop(false); Net.keeper = self; _set_part("way"); _again_in(me)

# ---------------------------------------------------------------- hosts change: the one who goes
var _held := false      ## time stands still in the world we ran
var _leaving := 0       ## the peer who shall take over, -1 while there is none
var _took := 0          ## 1: they have, -1: they cannot
func stands_still() -> bool: return is_host() and _held
func _tell_all(msg: String, d: Array) -> void: for id: int in Net.ready_peers: if id != 1: Net.emit_message(msg, d, id)
func _heirs() -> Array:   # whoever stands in the world, the best line first
	var l := _people.keys().filter(func(id): return Net.stands.has(id) and Net.is_alive(id)); l.sort_custom(func(a, b): return Net.desk("ping", a) < Net.desk("ping", b)); return l
func taken(peer: int, ok: bool) -> void: if peer == _leaving: _took = 1 if ok else -1
## Gives the world away or puts it back. Afterwards nobody needs us any more. See "Online worlds" in docs/networking/online.md for the order, which matters.
func _hand_over() -> void:
	var id: String = world.id; var ep := host_epoch; var heirs := _heirs(); _leaving = -1; _held = true; _run += 1; var t0 := Time.get_ticks_msec()
	cover("%s becomes the host" % _name(heirs[0]) if heirs else "Saving and closing the world"); _tell_all("passing", [heirs[0], _name(heirs[0])] if heirs else [0, ""]); var talk := [true]; _go_on_talking(talk)
	Net.saver.finish(); Net.saver.start(Net.sim, Net.save_name, heirs); var e: String = Net.saver.finish(); if e != "": Note.error("SAVE", "could not save: " + e)
	_owe(id, ep); var b := FileAccess.get_file_as_bytes(Saves.file(_file(id))) if e == "" else Saves.bytes(_file(id)); var up := [{}]; var send := func() -> void: up[0] = await _put(id, ep, b, 30000) if b else {error = e, code = "disk"}
	send.call(); var given := false
	for p: int in heirs if b else []:
		if not Net.is_alive(p): continue
		_leaving = p; _took = 0; if p != heirs[0]: _tell_all("passing", [p, _name(p)])
		Net.emit_message("yours", b, p); var r := await _write(_of(id, "/pass"), {epoch = ep, to = _people.get(p, "")}, 5000)
		if r.get("code") == "too_many": await Account.wait(1000); r = await _write(_of(id, "/pass"), {epoch = ep, to = _people.get(p, "")}, 5000)
		if r.get("code") in ["not_host", "away"]: break   # somebody else has it already, or nobody can get it now
		if r.has("error"): continue   # the site does not want this one
		await Account.until(func(): return not up[0].is_empty(), maxi(0, PUT - (Time.get_ticks_msec() - t0)))   # the save first, but nobody waits long for it: the next host brings his own
		@warning_ignore("integer_division")
		Net.emit_message("go", [ep], p); given = await Account.until(func(): return _took != 0 or not Net.is_alive(p), TAKE + b.size() / 16) and _took == 1; if given: break
	_leaving = -1
	if not given: await Account.until(func(): return not up[0].is_empty(), 30000)
	var there: bool = not up[0].is_empty() and up[0].get("code", "not_host") == "not_host"; if not given and there: await _rest(id, ep)   # else the world stays ours for half a minute, and nobody opens an older one so soon
	_tell_all("moved", []); await Account.until(func(): return Net.multiplayer.get_peers().is_empty(), 5000)
	if given or there: _owe(id, 0)   # it is there, or they have it. Else it is offered again, see `_pay`
	talk[0] = false; Note.info("ONLINE", "left after %d ms, %s" % [Time.get_ticks_msec() - t0, "handed over" if given else "put away" if there else "kept here"])
## So that nobody takes us for dead.
func _go_on_talking(on: Array) -> void: await Account.wait(1000); while on[0] and Net.sim: _tell_all("passing", []); await Account.wait(1000)
func _name(peer: int) -> String: return Net.sim.players[peer].name if Net.sim and Net.sim.players.has(peer) else "Another player"
## Out of the world, back to the menu or on to the next one. The menu comes with `Net.failed.emit("")`, as always.
func leave() -> void:
	if is_host() and _leaving == 0: await _hand_over()
	elif _leaving: await Account.until(func(): return _part == "", 60000)
	_end(); Net.keeper = null; Net.stop(false)
## The same for whoever cannot wait: the game ends now. Everything stands still meanwhile, only the lines and the site do not.
func leave_now() -> void:
	if _part == "": return
	if is_host():
		var done := [false]; var go := func() -> void: await leave(); done[0] = true
		go.call(); var end := Time.get_ticks_msec() + 45000
		while not done[0] and Time.get_ticks_msec() < end: Net.multiplayer.poll(); _tick(); Account.step.emit(); OS.delay_msec(3)
	_end()
## The window was closed, or the system ends the game. True when we do that ourselves, once the world is in good hands.
func close() -> bool:
	if not is_host(): return false
	if not _closing: _closing = true; _quit.call_deferred()
	return true
var _closing := false
func _quit() -> void: await leave(); get_tree().quit()
func _end() -> void:
	_run += 1; _leaving = 0; _held = false; _people = {}; host_epoch = 0; _hold_key = ""; _asking = false; busy = ""; world = {}; _sim = null; seen = {}
	if _line: _line.close(); _line = null
	_way = null
	_set_part("")

# ---------------------------------------------------------------- hosts change: those who stay
var _sim: Sim; var _asking := false   ## _sim: the world that was given to us, not ours yet
func _tick() -> void:
	if _way and _part == "guest" and Net.sim == null and Net.quiet * 1000.0 > CrossingLine.SILENT: _way.again()
	if _line == null: return
	_line.poll(_silent()); if not _line.unheard(): _mute = null
	elif Net.sim and not Net.hold and _mute != _line: _mute = _line; Note.warn("ONLINE", "the crossing does not answer"); Net.sim.toast(UNHEARD, "bad", 1)
var _mute: CrossingLine.Host   ## the line of which we have said so, once
func _silent() -> Array:
	var p := Net.multiplayer.multiplayer_peer as ENetMultiplayerPeer; if Net.sim == null or Net.hold or p == null: return []
	return Net.sim.players.values().filter(func(q: Sim.P): return Net.ms() - q.heard > CrossingLine.SILENT and Net.ready_peers.has(q.peer) and Net.is_alive(q.peer)).map(func(q: Sim.P): return p.get_peer(q.peer).get_remote_port())
func _process(_dt: float) -> void:
	_tick(); if _part == "guest" and not _asking and Net.quiet > QUIET: _run += 1; _again_in(_run, true)
## A word from the host about the change.
func told(msg: String, d: Variant) -> void:
	if msg == "folk" and d is Dictionary: _people = d; changed.emit()   # it comes with the world, before we are quite in
	if _part != "guest": return
	match msg:
		"passing": if d is Array and d.size() == 2 and d[0] is int and d[1] is String: cover("The host is closing the world" if d[0] == 0 else "You become the host" if d[0] == Net.my_id() else "%s becomes the host" % d[1].left(20))
		"yours":
			if not d is PackedByteArray: return
			var r := unpack(world.id, d); _sim = r.get("sim"); _given = d; if _sim == null: Net.tell_taken(false)
		"go": if _sim and not _asking: _take_over()
		"moved":
			_passed = true; if not _asking: _run += 1; _again_in(_run)
var _given := PackedByteArray()
func _take_over() -> void:
	_run += 1; var me := _run; var s := _sim; var b := _given; _sim = null; _given = PackedByteArray(); _asking = true; var j := {}; var end := Time.get_ticks_msec() + TAKE - 2000
	while Time.get_ticks_msec() < end:
		j = await _ask_in({id = world.id}); if me != _run: return
		if j.get("role") == "host" or j.has("error") and j.code != "away": break
		await Account.wait(200)
	if j.get("role") != "host": Net.tell_taken(false); _asking = false; return
	var opened := func() -> void:   # we stand and have called the crossing, so everybody may hear that there is a way
		await _beat(j.world.id, int(j.epoch)); if Net.linked(): Net.tell_taken(true)
		_passed = false; await Account.until(func(): return _passed or not Net.linked(), 700)
	var r := await _run_it(j, me, s, opened); if me != _run: return
	if r.has("error"): _again_in(me); return
	busy = ""; _asking = false; Crossing.say("You are the host now"); var up := await _put(world.id, int(j.epoch), b); if up.has("error") and up.code != "away": Note.error("ONLINE", "the world is not on the site: %s" % up.error)   # so that the site has it, whatever became of his own
var _passed := false
## Back into the world, whoever runs it now. silent: nobody has said that the host goes, he only says nothing. Then we may still hear him again.
func _again_in(me: int, silent := false, lost := false) -> void:
	_asking = true; var id: String = world.id; var old := host_epoch; if silent: Note.warn("ONLINE", "the host is silent")
	var r := await _go_in({id = id}, me, false, old if lost or silent else 0, silent); if me != _run: return
	busy = ""; _asking = false; if r.has("back"): _uncover(); return
	if r.has("error"): Net.keeper = null; Net.stop(false); _end(); Net.failed.emit(r.error); return
	Crossing.say("You are the host now" if r.role == "host" else "")
## It is over, says Net. True when we see to that.
func fell(why: String, dead: bool) -> bool:
	if _part == "way": _why = why; return true
	if _part != "guest" or not dead: return false
	if not _asking: _run += 1; _again_in(_run, false, true)
	return true

# ---------------------------------------------------------------- what is on the screen meanwhile
## The last picture stays, and the world behind it stands. It is freed once the next one comes, see `_cross` in main.gd.
func cover(words: String) -> void:
	var w: World = main.world if main else null; if w == null: return
	if Crossing.lies() and words == "": return
	if not Crossing.lies(): seen = {seed = w.terrain.seed, pos = w.player.pos, yaw = w.player.yaw, pitch = w.player.pitch, walks = w.player.vehicle == 0 and w.player.worm == 0 and w.player.on == 0 and not w.player.dead, muted = w.st.players.filter(func(p): return Voice.muted.has(p[Rows.Crew.PEER])).map(func(p): return p[Rows.Crew.NAME])}; w.process_mode = PROCESS_MODE_DISABLED; get_viewport().gui_release_focus()
	Crossing.open(get_tree()).fade = 0.5; Crossing.say(words)
func _uncover() -> void: seen = {}; Crossing.done(); if main and main.world: main.world.process_mode = PROCESS_MODE_INHERIT
## The next one stands: we are where we were and look where we looked.
func back(w: World) -> void:
	if TerrainView.kept: for k in TerrainView.kept.keys(): if not k.begins_with("%d " % w.terrain.seed): TerrainView.kept.erase(k)   # after a flood it is another land
	if seen.is_empty() or seen.seed != w.terrain.seed: seen = {}; return
	var p := w.player; if seen.walks and p.vehicle == 0 and p.worm == 0 and p.on == 0 and not p.dead: p.pos = seen.pos
	p.yaw = seen.yaw; p.pitch = seen.pitch; p.body_yaw = p.yaw; for q in w.st.players: if q[Rows.Crew.NAME] in seen.muted: Voice.mute(q[Rows.Crew.PEER], true)
	seen = {}
