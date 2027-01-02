extends Node
## The player's own worlds, kept on their account as well, so that they can go on with them on any computer. The file on this disk is always the first: it is
## written as ever, and goes up afterwards, in the background. What has not gone up yet is found out by comparing, never by remembering, so nothing is lost by
## a line that breaks, a crash or a month without the internet. Two computers never write over each other: the site refuses a save that was not made from the
## newest it has, and then the player chooses. Whatever is replaced stays among the earlier saves. The contract: docs/networking/cloud.md, "Worlds on the account".

signal changed
const AT := "/api/cloud-saves"; const LEDGER := "user://cloud.json"
const NO_ROOM := "The world could not be saved on this computer. Free some space on its disk and try again"
const LOOK := 4000          ## ms that somebody who wants to play waits for what the site has. Then the save here is opened, and the site sorts it out later
const LAST := 4000          ## ms the end of the game waits for the last save to go up
const AGAIN := [15000, 30000, 60000, 120000, 300000]   ## ms between two tries while the site does not answer
var busy := "": set = _say  ## what is under way, for the player. "" for nothing
var known := false          ## has the site said what it has since we signed in?
var _there := {}            ## id -> the newest version of each world on the account, as the site describes it
var _due := {}              ## names of worlds whose save has still to go up
var _sending := ""; var _tries := 0; var _next := 0; var _told := {}; var _looking := false; var _who := ""; var _turn := 0
var _disk := NativeSaves.new(); var _book := {}; var _dirty := false

func _say(t: String) -> void: if t != busy: busy = t; changed.emit()
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; Account.changed.connect(_someone); Net.saved.connect(_on_saved); _someone()
func _someone() -> void:
	var now := _me(); if now == _who: return
	_who = now; _there = {}; known = false; _due = {}; _tries = 0; _next = 0; _told = {}; changed.emit()   # `_process` looks
## Whose worlds these are. The same person on another site is somebody else.
func _me() -> String: return "%s %s" % [Account.site, Account.user.get("id", "")] if Account.state == "in" and not Settings.temp else ""
func on() -> bool: return _who != ""
func _process(_dt: float) -> void:
	_write(); if not on() or Time.get_ticks_msec() < _next: return
	if not known and not _looking: _next = Time.get_ticks_msec() + AGAIN[mini(_tries, AGAIN.size() - 1)]; _tries += 1; look()   # nothing goes up before the site has said what it has
	elif known and not _due.is_empty() and _sending == "": _pump()
## The game ends. The last save gets a moment to go up. If that is not enough, it goes up the next time the game is started.
func _exit_tree() -> void:
	var end := Time.get_ticks_msec() + LAST; _next = 0; _tries = 0; while known and (not _due.is_empty() or _sending != "") and _tries == 0 and Time.get_ticks_msec() < end: _process(0.0); Account.step.emit(); OS.delay_msec(3)
	_disk.finish(); _write(); _disk.finish()

# ---------------------------------------------------------------- what belongs together
## name of the save here -> {id, rev, sha, at, sent, off, clash}. rev and sha: the version on the site and the file here when they were last the same.
## sent: what has gone out without an answer. off: the player does not want it there. clash: what the site has instead of ours.
func _all() -> Dictionary:
	if _dirty or _disk.busy(): return _book
	for f in [LEDGER, LEDGER + ".bak"]: var d = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null; if d is Dictionary: return d
	return {}
func _links() -> Dictionary:
	var d = _all().get(_who); var r := {}; if d is Dictionary: for n in d: if d[n] is Dictionary and _hex(d[n].get("id"), 32) and d[n].get("rev") is float: r[n] = d[n]
	return r
func _link(n: String) -> Dictionary: return _links().get(n, {})
## {} forgets it. Read anew each time, since a second game on this computer may have written it. Without this file nothing would be lost, only every world would have to be matched again.
func _note(n: String, e: Dictionary) -> void:
	var d := _all(); var l: Dictionary = d.get(_who) if d.get(_who) is Dictionary else {}; if e: l[n] = e
	else: l.erase(n)
	d[_who] = l; _book = JSON.parse_string(JSON.stringify(d)); _dirty = true; _write()
## Elsewhere, for a disk can take its time and somebody is playing. Until it is done `_book` is what counts.
func _write() -> void:
	if not _dirty or _disk.busy(): return
	var why: String = _disk.finish(); if why != "": Note.error("CLOUD", why)
	_dirty = false; _disk.put(ProjectSettings.globalize_path(LEDGER), JSON.stringify(_book).to_utf8_buffer(), true)
func _written() -> bool: return not _dirty and not _disk.busy()
static func _hex(x: Variant, long: int) -> bool:
	if not x is String or x.length() != long: return false
	for c in x: if c not in "0123456789abcdef": return false
	return true
static func sha(b: PackedByteArray) -> String:
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); if not b.is_empty(): h.update(b)
	return h.finish().hex_encode()
static func _here(n: String) -> PackedByteArray: return FileAccess.get_file_as_bytes(Saves.file(n)) if FileAccess.file_exists(Saves.file(n)) else PackedByteArray()
static func _fine(s: Variant) -> bool: return s is Dictionary and _hex(s.get("id"), 32) and _hex(s.get("sha256"), 64) and s.get("name") is String and s.get("rev") is float and s.rev >= 1 and s.get("format") is float and s.get("playedSeconds") is float

# ---------------------------------------------------------------- what there is
## How a world here and the one on the account stand to each other.
## "": nobody is signed in. "here": only on this computer. "there": only on the account. "same". "up": ours is newer. "down": theirs is newer. "both": each has gone on without the other.
func state(n: String) -> String:
	if not on(): return ""
	var e := _link(n); if e.get("off", false): return "here"
	if e.get("clash") is Dictionary: return "both"
	if int(e.get("rev", 0)) == 0: return "up" if _due.has(n) or _sending == n else "here"   # it has never got there
	var ours: bool = sha(_here(n)) != e.get("sha", ""); var theirs: bool = _there.has(e.id) and int(_there[e.id].rev) > int(e.rev) and _there[e.id].sha256 not in e.get("sent", [])
	return ("both" if theirs else "up") if ours else "down" if theirs else "same"
## Every world, here or on the account, the last played first: {name, title, at, born, time, v, state, id}. name is that of its file, see `Saves.called`. Of one that is newer on the account it says what stands there.
func rows() -> Array:
	var r := []; var linked := {}
	for s in Saves.list():
		var st := state(s.name); var e := _link(s.name); if e and not e.get("off", false): linked[e.id] = true; s.id = e.id; if st == "same" and e.has("at"): s.at = mini(s.at, int(e.at))
		if st == "down": var was: Dictionary = s.duplicate(); s.merge(_row(_there[e.id]), true); s.name = was.name; s.born = was.born
		s.state = st; r.append(s)
	for id in _there: if not linked.has(id): var s := _row(_there[id]); s.state = "there"; s.merge(_shown.get(_there[id].sha256, {}), true); r.append(s)
	r.sort_custom(func(a, b): return a.at > b.at); return r
static func _row(s: Dictionary) -> Dictionary: return {name = Saves.key(s.name), title = Saves.called(s.name) if Saves.called(s.name) != "" else "Expedition", at = _unix(s.get("savedAt")), born = _unix(s.get("createdAt")) if s.get("createdAt") is String else _unix(s.get("savedAt")), time = float(s.playedSeconds), v = str(s.get("version", "")), id = s.id, device = str(s.get("device") if s.get("device") != null else "").left(20)}
static func _unix(t: Variant) -> int: return int(Time.get_unix_time_from_datetime_string(t.left(19))) if t is String and t.length() >= 19 else 0
## How a world looks that is only on the account, and who played there, stands in its save. They are small, so whoever sees the row gets one, one after the other.
var _shown := {}   ## sha -> {sum, view}
var _showing := false
func show(s: Dictionary) -> void:
	var t: Dictionary = _there.get(s.get("id", ""), {}); if _showing or not t or _shown.has(t.sha256): return
	_showing = true; _shown[t.sha256] = {}; var r: Dictionary = await Account.api(HTTPClient.METHOD_GET, "%s/%s/data?rev=%d" % [AT, t.id, int(t.rev)], null, 30000, Online.MOST); _showing = false
	if r.get("bytes") is PackedByteArray and sha(r.bytes) == t.sha256: var m := Saves.about(r.bytes); _shown[t.sha256] = {sum = m.get("sum", {}), view = m.get("view", PackedByteArray())}
	changed.emit()
func used() -> int: return _there.size()
## Asks what the account has. {} or {error, code}.
func look() -> Dictionary:
	if not on(): return {error = "Sign in with RMH Studios first", code = "sign_in"}
	if _looking: await Account.until(func(): return not _looking, 20000); return {} if known else {error = Account.AWAY, code = "away"}
	_looking = true; var me := _who; var a := {}; var t := -1
	while t != _turn: t = _turn; a = await Account.api(HTTPClient.METHOD_GET, AT + "?game=" + Online.GAME)   # once more if one of ours went up meanwhile: the answer may be from before
	_looking = false
	if me != _who or a.has("error"): return a if a.has("error") else {error = Account.AWAY, code = "away"}
	if not a.get("saves") is Array: return {error = Account.AWAY, code = "away"}
	_there = {}; for s in a.saves: if _fine(s): _there[s.id] = s
	if not known: known = true; _tries = 0; _next = 0
	_match(); changed.emit(); return {}
## After a look: what was taken off elsewhere, what belongs together although nobody here knows it any more, and what has still to go up.
func _match() -> void:
	var l := _links(); var linked := {}
	for n: String in l:
		if not Saves.exists(n): _note(n, {}); continue   # its files are gone from here. What the account has is a world of its own again
		var e: Dictionary = l[n]; if e.get("off", false) or n == _sending: linked[e.get("id")] = true; continue
		linked[e.id] = true
		if int(e.rev) > 0 and not _there.has(e.id): _note(n, {id = _new(), rev = 0, off = true}); continue
		if e.get("clash") is Dictionary and _there.has(e.id): e.clash = _there[e.id]; _note(n, e)
		if state(n) == "up": _due[n] = true
		elif state(n) == "both" and not e.get("clash") is Dictionary: e.clash = _there[e.id]; _note(n, e)
	var lone := _there.keys().filter(func(id): return not linked.has(id)); if not lone.is_empty():
		var ours := {}; for s in Saves.list(): if _link(s.name).is_empty(): ours[sha(_here(s.name))] = s.name
		for id in lone: if ours.has(_there[id].sha256): _note(ours[_there[id].sha256], _linked(_there[id], _there[id].sha256)); ours.erase(_there[id].sha256)
	_gather()
## Whoever signs in has all the worlds of this computer on the account, without being asked. Not one they took off, and none of somebody else's
## who has signed in on this computer.
func _gather() -> void:
	for s in Saves.list(): if int(_link(s.name).get("rev", 0)) == 0 and _may(s.name) and FileAccess.file_exists(Saves.file(s.name)): _due[s.name] = true
## May a world that is played here go up by itself?
func _may(n: String) -> bool:
	var e := _link(n); if not e.is_empty(): return not e.get("off", false)
	var d := _all(); return not d.keys().any(func(k): return k != _who and d[k] is Dictionary and d[k].has(n))
static func _new() -> String: return Crypto.new().generate_random_bytes(16).hex_encode()
static func _linked(s: Dictionary, own: String) -> Dictionary: return {id = s.id, rev = int(s.rev), sha = own, at = _unix(s.get("savedAt"))}

# ---------------------------------------------------------------- up
## A save is on the disk. Worlds of the site see to themselves, see Online.
const REST := 180000; var _rest := 0   ## ms. The save of every minute goes up every third time, any other at once
func _on_saved(e: String) -> void:
	if e != "" or not on() or Net.keeper or Net.title or Net.dedicated or Net.save_name == "": return
	var now := Time.get_ticks_msec(); if Net.routine and now < _rest: return
	if _may(Net.save_name): _due[Net.save_name] = true; _rest = now + REST
func _pump() -> void:
	var n: String = _due.keys()[0]; _due.erase(n); _sending = n; var me := _who; changed.emit(); var r := await _send(n); _sending = ""; if me != _who: return
	if r.get("code") in ["away", "too_many", "sign_in"]: _due[n] = true; _next = Time.get_ticks_msec() + AGAIN[mini(_tries, AGAIN.size() - 1)]; _tries += 1
	else: _tries = 0
	changed.emit()
## One save as it lies on the disk. {} when it is there or has no business there, else {error, code}.
func _send(n: String) -> Dictionary:
	var b := _here(n); var own := sha(b); var e := _link(n); if e.is_empty(): e = {id = _new(), rev = 0, sha = ""}
	if own == e.get("sha") or e.get("off", false) or e.get("clash") is Dictionary: return {}
	var m := Saves.about(b); if m.is_empty() or b.size() > Online.MOST: return {error = "This save is damaged and was not uploaded. Open an earlier one under Earlier saves", code = "damaged"}   # what is damaged here never replaces what is good there
	var sent: Array = e.sent if e.get("sent") is Array else []; if own not in sent: sent.append(own); e.sent = sent.slice(-8); _note(n, e); await Account.until(_written, 5000)   # before it goes: if the answer is lost, we still know our own work
	for i in 2:
		var r: Dictionary = await Account.api(HTTPClient.METHOD_PUT, "%s/%s/data?%s" % [AT, e.id, _asked({game = Online.GAME, name = m.name if m.name != "" else Saves.called(n), base = int(e.rev), sha256 = own, version = m.v if m.v != "" else "0", format = m.format, seconds = int(maxf(m.time, 0.0)), device = OS.get_name()})], b, 60000)
		var there: Dictionary = r.save if _fine(r.get("save")) else {}
		if not r.has("error"):
			if there.is_empty(): return {error = Account.AWAY, code = "away"}
			_note(n, _linked(there, own)); _there[e.id] = there; _turn += 1; return {}
		match r.code:
			"conflict", "newer_save":
				if there.is_empty(): return r
				_there[e.id] = there
				if there.sha256 == own: _note(n, _linked(there, own)); return {}
				if there.sha256 in e.sent: e.rev = int(there.rev); _note(n, e); continue   # an answer was lost, and that is our own save from before
				e.clash = there; _note(n, e); _tell(n, "%s was also played on another computer. Both are kept. Choose one under Continue in the main menu" % m.name); return r
			"full": _tell(n, "Your account has no room left, so %s is saved only on this computer. Delete a world you no longer need" % m.name); return r
			"not_found": _note(n, {id = _new(), rev = 0, off = true}); _there.erase(e.id); _tell(n, "%s was removed from your account. It is still saved on this computer" % m.name); return r
		return r
	return {}
static func _asked(q: Dictionary) -> String: return "&".join(q.keys().map(func(k): return "%s=%s" % [k, str(q[k]).uri_encode()]))
func _tell(n: String, t: String) -> void: if not _told.has(n): _told[n] = true; Note.warn("CLOUD", t); if Net.sim and Net.save_name == n: Net.sim.toast(t, "bad", 1)

# ---------------------------------------------------------------- down
## The bytes of one version, whole and good, with the world in them opened once to see that this game can. {bytes} or {error, code}.
func _load(s: Dictionary) -> Dictionary:
	var r: Dictionary = await Account.api(HTTPClient.METHOD_GET, "%s/%s/data?rev=%d" % [AT, s.id, int(s.rev)], null, 60000, Online.MOST); if r.has("error"): return r
	if not r.get("bytes") is PackedByteArray or sha(r.bytes) != s.sha256: return {error = "The download was damaged. Try again", code = "damaged"}
	var u: Dictionary = Online._unpack("account", r.bytes); if u.has("error"): return {error = "This world was saved by a newer version of the game. Update the game to open it", code = "newer_save"} if u.code == "newer_save" else u
	u.sim.forget(); return r
## Before a world is played: the newest there is, here. s: a row of `rows`. {name}, what it is called here, or {error, code}. "both": the player has to choose first.
func fetch(s: Dictionary) -> Dictionary:
	if not on() or s.state in ["", "here"]: return {name = s.name}
	busy = "Looking for the newest save"; var done := [false]; var ask := func() -> void: await look(); done[0] = true
	ask.call(); await Account.until(func(): return done[0], LOOK); busy = ""
	var st: String = s.state if s.state == "there" else state(s.name)
	if st == "both": return {error = "This world was played on two computers. Choose which one to keep", code = "both"}
	if st not in ["there", "down"]: return {name = s.name}
	if not _there.has(s.id): return {error = "This world is no longer on your account. It may have been deleted on another computer", code = "not_found"}
	return await _bring(s.name if st == "down" else "", _there[s.id])
## n: the save here that it replaces, "" for one that is not here yet. hold: nobody else has that one, so it stays among the copies for good.
func _bring(n: String, there: Dictionary, hold := false) -> Dictionary:
	busy = "Downloading the world"; var r := await _load(there); busy = ""; if r.has("error"): return r
	var why := ""; if n == "": n = Saves.keep(there.name, r.bytes); why = NO_ROOM if n == "" else ""
	else: why = Saves.replace(n, r.bytes, hold)
	if why != "": return {error = why, code = "disk"}
	_note(n, _linked(there, sha(_here(n)))); changed.emit(); return {name = n}
## What the site has instead of ours, as a row. {} if there is no such thing.
func other(n: String) -> Dictionary: var e := _link(n); return _row(_there.get(e.id, e.get("clash"))) if state(n) == "both" else {}
## Of two that went on without each other the player keeps one. The other one stays among the earlier saves of this computer.
func choose(n: String, ours: bool) -> Dictionary:
	busy = "Looking for the newest save"; await Account.until(func(): return _sending != n, 60000); busy = ""   # ours may still be on its way, and the answer to it would undo the choice
	if state(n) != "both": return {name = n}
	var e := _link(n); if not e.get("clash") is Dictionary: e.clash = _there[e.id]; _note(n, e)   # known from a look alone. From here on ours is not sent
	var there: Dictionary = _there.get(e.id, e.clash); if not ours: return await _bring(n, there, true)
	busy = "Downloading the world"; var r := await _load(there); busy = ""
	if r.has("error") and r.code != "newer_save": return r   # one that only a newer game can read stays on the account, under its earlier saves
	if r.has("bytes") and not Saves.shelve(n, r.bytes, _unix(there.get("savedAt"))): return {error = NO_ROOM, code = "disk"}
	e.rev = int(there.rev); e.sha = ""; e.erase("clash"); e.erase("sent"); _note(n, e); _due[n] = true; _next = 0; changed.emit(); return {name = n}
## Puts a world on the account that is only here. {} or {error, code}.
func put(n: String) -> Dictionary:
	busy = "Uploading the world to your account"; _note(n, {}); var b := await _send(n); busy = ""; if not b.has("error"): await look()
	changed.emit(); return b
## Takes it off, with all its versions there. The newest is on this computer before anything goes.
func take_off(s: Dictionary) -> Dictionary:
	var r := await fetch(s); if r.has("error"): return r
	await Account.until(func(): return _sending != r.name, 60000); _due.erase(r.name); var e := _link(r.name)
	if e.is_empty(): _note(r.name, {id = _new(), rev = 0, off = true}); changed.emit(); return r
	busy = "Removing the world from your account"; var a: Dictionary = await Account.api(HTTPClient.METHOD_DELETE, "%s/%s" % [AT, e.id]); busy = ""
	if a.has("error") and a.code != "not_found": return a
	_due.erase(r.name); _there.erase(e.id); _turn += 1; _note(r.name, {id = _new(), rev = 0, off = true}); changed.emit(); return r
## The versions the account still has of a world, the newest first.
func versions(s: Dictionary) -> Array:
	if not on() or not s.has("id") or s.state == "here": return []
	var r: Dictionary = await Account.api(HTTPClient.METHOD_GET, "%s/%s/versions" % [AT, s.id]); if not r.get("versions") is Array: return []
	return r.versions.filter(func(x): return x is Dictionary and _fine(x.merged({id = s.id, name = s.name}))).map(func(x): return x.merged({id = s.id, name = s.name}))
## One of those, to land in: {name, copy} for `Net.host`, or {error, code}. What it replaces stays, as with any earlier save.
func earlier(s: Dictionary, v: Dictionary) -> Dictionary:
	var r := await fetch(s); if r.has("error"): return r
	busy = "Downloading the world"; var b := await _load(v); busy = ""; if b.has("error"): return b
	const F := Online.DIR + "earlier.sav"; DirAccess.make_dir_recursive_absolute(Online.DIR); var f := FileAccess.open(F, FileAccess.WRITE); if f == null or not f.store_buffer(b.bytes): return {error = NO_ROOM, code = "disk"}
	f.close(); return {name = r.name, copy = F}

# ---------------------------------------------------------------- what a player does with them
## Something else than a game has written it.
func _touched(n: String) -> void:
	if on() and _may(n): _due[n] = true
	changed.emit()
## Another name, here and on every other computer. {name} or {error, code}, as with all of these. The newest save is brought here first.
func rename(s: Dictionary, t: String) -> Dictionary:
	var r := await fetch(s); if r.has("error"): return r
	var why := Saves.rename(r.name, t); if why != "": return {error = why, code = "disk"}
	_touched(r.name); return r
## The same world once more, to try something out. title: what it is called.
func twice(s: Dictionary) -> Dictionary:
	var r := await fetch(s); if r.has("error"): return r
	var t := Saves.apart(s.title); return _kept(Saves.keep(t, Saves.bytes(r.name), {name = t, born = int(Time.get_unix_time_from_system())}))
func _kept(n: String) -> Dictionary:
	if n == "": return {error = NO_ROOM, code = "disk"}
	_touched(n); return {name = n, title = Saves._entry(n, Saves.file(n), 1).title}
## The save as a file anywhere, to give away or to put aside.
func export(s: Dictionary, path: String) -> Dictionary:
	var r := await fetch(s); if r.has("error"): return r
	return r if Saves.put_out(Saves.bytes(r.name), path) else {error = "The file could not be written there. Choose another folder", code = "disk"}
## A file from anywhere as a world of our own. It is opened once first, since somebody else may have made it.
func bring_in(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ); if f == null: return {error = "This file could not be read. Check that it still exists and that you may open it", code = "disk"}
	if f.get_length() > Online.MOST: return {error = "This file is too large for a saved world. Choose another file", code = "damaged"}
	var b := f.get_buffer(f.get_length()); f.close(); var m := Saves.about(b); if m.is_empty(): return {error = "This file is not a saved world, or it is damaged. Choose another file", code = "damaged"}
	var u: Dictionary = Online._unpack("import", b); if u.has("error"): return u
	u.sim.forget(); return _kept(Saves.keep(path.get_file(), b, {name = Saves.apart(m.name if m.name != "" else path.get_file().get_basename())}))
## Away for good, here and on the account. The account comes first: without a line nothing goes, or it would come back.
func remove(s: Dictionary) -> Dictionary:
	await Account.until(func(): return _sending != s.name, 60000); _due.erase(s.name); var w := Saves.new()
	if s.state != "there": if not w.claim(s.name): return {error = "This world is open in another window. Close it there first", code = "disk"}
	w.release(); if on() and s.has("id") and s.state != "here":
		busy = "Deleting"; var a: Dictionary = await Account.api(HTTPClient.METHOD_DELETE, "%s/%s" % [AT, s.id]); busy = ""; if a.has("error") and a.code != "not_found": return a
		_there.erase(s.id); _turn += 1
	var why := Saves.remove(s.name) if s.state != "there" else ""; if why != "": changed.emit(); return {error = why, code = "disk"}
	if on() and s.state != "there": _note(s.name, {})
	changed.emit(); return {name = s.name}
