class_name Update extends Node
## The game keeps itself up to date: asks GitHub for the newest numbered version, loads it in a thread, also while somebody plays, unpacks it beside the game,
## starts it once for a trial and writes `ready`. The next start puts it in the place of this one, see scripts/core.gd. Nothing in here touches the game that
## is installed, and whatever goes wrong is printed and otherwise kept quiet. The whole way, and what can go wrong on it: "Updates" in docs/architecture/updates.md.

signal changed   ## `state` or `version`, on the main thread
const RELEASES := "https://github.com/rmhstudios/industrial-messiah/releases/"; const ASK := "https://api.github.com/repos/rmhstudios/industrial-messiah/releases/latest"
const AGAIN := 3600   ## seconds between two looks
const TRIES := 5      ## lost lines one after the other without a single byte
const SILENT := 30000 ## ms without a byte: the line is lost
const PACE := 500000  ## bytes a second while others are in the game. So much a narrow line has left beside it
const LIMIT := 60     ## seconds the new version has for its trial
const CORE := preload("res://scripts/core.gd")   ## its static functions, which the autoload `Core` is not to be asked for
var version := ""     ## of the newer one, "" if there is none
var state := ""       ## "", "coming", "ready" or "byhand": there is one, but this folder cannot be written, or it could not take over
var share := 0.0      ## while it is coming
var staged := false; var server := false
var _feed := OS.get_environment("MESSIAH_UPDATE_FEED")   ## tests/update.py in the place of GitHub
var _th: Thread; var _stop := false; var _slow := false; var _due := 0; var _on := true; var _clean := false; var _bad := {}; var _free := 0; var _waits := false
var _here := {}; var _mine   ## holds the lock of who loads: only one game at a time does, and until it ends

## null where the game does not do this: under Steam, which does it itself, in tests, and on a server that was not asked to.
static func make(args: Dictionary) -> Update:
	if args.get("update", "") in ["coming", "ready", "byhand"] and (args.has("menushot") or args.get("bot", "") == "title"):
		var u := Update.new(); u.staged = true; u.version = "0.9.0"; u.state = args.update; u.share = 0.43; return u   # for pictures and tests/title.sh, does nothing
	if not able() or Settings.temp or (args.has("server") and not args.has("update")): return null
	var r := Update.new(); r.server = args.has("server"); return r
## Whether this build can do it at all. Where not, the settings do not speak of it.
static func able() -> bool: return Core.nat != null and OS.get_environment("SteamAppId") in ["", "0"] and file(OS.get_name(), Engine.get_architecture_name(), _single()) != ""
static func _single() -> bool: return FileAccess.file_exists("res://native/bin/one")
## What this build ends in on the Releases page. In front of it stands the tag, see `called` and tools/ci/release.sh.
static func file(system: String, chip: String, single: bool) -> String:
	match system:
		"Windows": return "windows.exe" if single else "windows.zip"
		"Linux": return "linux.tar.gz" if chip == "x86_64" else ""
		"macOS": return "macos.zip"
	return ""
static func called(tag: String, end: String) -> String: return "IndustrialMessiah-%s-%s" % [tag, end]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; set_process(not staged); if staged: return
	_here = Core.here; _mine = ClassDB.instantiate("NativeInstall"); _due = Time.get_ticks_msec() + 2000
func _exit_tree() -> void: _halt()
func _halt() -> void:
	_stop = true; if _th: _joined()
## What the thread has started ends with it.
func _joined() -> void: _th.wait_to_finish(); _th = null; _mine.end()
func _process(_dt: float) -> void:
	_slow = Net.online and (Net.sim == null or Net.sim.players.size() > (0 if Net.dedicated else 1)); var now := Time.get_ticks_msec()
	if _th and not _th.is_alive(): _joined()
	var on: bool = server or Settings.v.update
	if on != _on: _on = on; _stop = not on; _due = now + 2000; _clean = not on
	if not on:   # nothing stays that would still take over
		if _th: return
		if _clean and DirAccess.dir_exists_absolute(_here.beside) and not DirAccess.dir_exists_absolute(_here.beside + "/old") and not _others() and _mine.take([_here.beside + "/lock"], true): _mine.leave(); wipe(_here.beside)   # old/ is for core.gd: it may be all there is of a file
		_clean = false; _say("", ""); return
	if state == "ready":
		if server: _over(now)
	else: _free = now + 10000
	if state != "ready" and _th == null and now >= _due: _due = now + AGAIN * 1000; _stop = false; _th = Thread.new(); _th.start(_look, Thread.PRIORITY_LOW)
func _say(s: String, v: String, why := "") -> void:
	if why != "": Note.info("UPDATE", why)
	if s == state and v == version: return
	state = s; version = v; changed.emit()
	if s != "": Note.info("UPDATE", "%s %s" % [v, {coming = "is on its way", ready = "is ready and takes over with the next start", byhand = "is there. It has to be put here by hand: " + RELEASES + "latest"}[s]])
func _tell(s: String, v := "", why := "") -> void: _say.call_deferred(s, v, why)   # from the thread

func page() -> void: if not staged: OS.shell_open(RELEASES + "latest")
## Ends as if the player had, and begins again: then core.gd lets the new version in.
func restart() -> void:
	if staged or state != "ready": return
	Net.stop(); OS.set_restart_on_exit(true, Core.nat.args()); get_tree().quit()
## A server goes over once nobody has been on it for ten seconds. Its world is on the disk before anything else happens.
func _over(now: int) -> void:
	if Net.sim == null or not Net.sim.players.is_empty() or not Net.multiplayer.get_peers().is_empty(): _free = now + 10000; return
	if now < _free: return
	_free = now + 60000; var e := Net.save_now(); if e != "": Note.error("SAVE", "FAILED " + e); return
	if not Core.alone():
		if not _waits: _waits = true; Note.info("UPDATE", "%s waits: another game runs from this folder" % version)
		return
	Note.info("SERVER", "goes over to " + version); _halt(); Net.stop(false); if Settings.save_in >= 0.0: Settings.write()
	Settings.writer.finish(); e = Core.again(onward(Core.nat.args(), "" if Settings.temp else Net.save_name)); Note.error("UPDATE", e); get_tree().quit(1)

## What a server goes over with: `--fresh` was meant for the first start, now it goes on with the world it has. "" is one that is not saved, and there is nothing to go on with.
static func onward(a: PackedStringArray, world: String) -> PackedStringArray:
	var i := a.find("--fresh"); if world == "" or i < 0 or i < a.find("--"): return a
	a.remove_at(i); if i < a.size() and not a[i].begins_with("--"): a.remove_at(i)
	return a + PackedStringArray(["--load", world])

# ---------------------------------------------------------------- everything below runs in the thread
## Rust may only be called from the main thread, so this has it done there and waits. Null when somebody wants to quit.
func _there(f: Callable) -> Variant:
	var done := Semaphore.new(); var r := []; (func() -> void: r.append(f.call()); done.post()).call_deferred()
	while not done.try_wait():
		if _stop: return null
		OS.delay_msec(4)
	return r[0]
## Forced onto the disk, file or folder. "" when it is.
func _settle(what: String) -> String:
	_there(func() -> bool: _mine.settle(what); return true); while _there(func() -> bool: return _mine.busy()): _nap(0.05)
	var e = _there(func() -> String: return _mine.finish()); return "stopped" if e == null else e
## Removes a file or a folder with everything in it, but nothing a link leads to. False if something is left.
static func wipe(p: String) -> bool:
	var d := DirAccess.open(p) if DirAccess.dir_exists_absolute(p) and not _link(p) else null; if d == null: return not (FileAccess.file_exists(p) or _link(p)) or DirAccess.remove_absolute(p) == OK
	d.include_hidden = true; for f in d.get_files() + d.get_directories(): wipe(p + "/" + f)
	return DirAccess.remove_absolute(p) == OK
## Windows holds a program for a while after it has ended, sometimes longer than 15 s. If it is still held after a minute, `_sweep` comes back for it.
func _rid(p: String) -> void:
	for i in 240:
		if wipe(p) or _stop: return
		_nap(0.25)
static func _link(p: String) -> bool: var d := DirAccess.open(p.get_base_dir()); return d != null and d.is_link(p)
func _look() -> void:
	var b: String = _here.beside; var r := CORE.staged(_here); if r and r.by == Data.VERSION and CORE.newer(r.version, Data.VERSION): _tell("ready", r.version); return
	if r or _others(): return   # the next start decides about that one, see Core._go_over
	var rel := _newest(); if rel.is_empty(): return   # nobody answered
	if rel.has("none"): _tell(""); return
	var was: String = CORE.noted(Core.exe).tags.get(rel.tag, ""); if was == "installed" or _bad.has(rel.tag): _tell(""); return
	if was == "failed": _sweep()
	if was == "failed" or not _room(): _tell("byhand", rel.version); return
	if not _there(func() -> bool: return _mine.take([b + "/lock"], true)): return   # another game is at it
	var why := _bring(rel); if why == "": _tell("ready", rel.version); return
	if why.begins_with("!") and not _stop: CORE.note(Core.exe, rel.tag, "failed")   # first of all, so that it is not loaded again if the game ends meanwhile
	_clear(b)
	if _stop: return
	if why.begins_with("!"): _tell("byhand", rel.version, why.trim_prefix("!"))
	else: _tell("", "", why)

## Throws away what was laid down beside the game, and lets go of it.
func _clear(b: String) -> void:
	for f in ["ready", "ready.tmp", "new", "tried", "trial.log", "trial2.log"]: _rid(b + "/" + f)
	_there(func() -> bool: _mine.leave(); return true); wipe(b + "/lock"); DirAccess.remove_absolute(b)   # the folder only if no part of a file waits in it
## What an earlier try could not throw away: 400 MB that would else lie there until the next version.
func _sweep() -> void:
	var b: String = _here.beside; if DirAccess.dir_exists_absolute(b) and _there(func() -> bool: return _mine.take([b + "/lock"], true)): _clear(b)

## Two games may lie in one folder, the single exe and the unpacked one. What waits there for the other stays, unless that one is gone.
func _others() -> bool:
	var f: String = _here.beside + "/ready"; var d = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
	return d is Dictionary and d.get("own") is String and d.own != _here.own and FileAccess.file_exists(_here.dir + "/" + d.own)
## {tag, version, url, sha, size}, {none} if nothing is newer, {} if nobody answered.
func _newest() -> Dictionary:
	var b := PackedByteArray(); if _fetch(_feed if _feed else ASK, 0, Callable(), func(x: PackedByteArray) -> bool: b.append_array(x); return b.size() < 1 << 22) != 200: return {}
	var d: Variant = JSON.parse_string(b.get_string_from_utf8()); var end := file(OS.get_name(), Engine.get_architecture_name(), _single()); var r := pick(d, PIECED.get(end, end), Data.VERSION, _feed)
	if not r.has("list") and PIECED.has(end): r = pick(d, end, Data.VERSION, _feed)
	return r if r else {none = true}
const PIECED := {"linux.tar.gz": "linux.tar"}   ## the same, but not packed: nothing can be put together inside of one that is
## What GitHub says of its newest version, as far as we can use it. Only a file from our own releases with a SHA-256 counts.
static func pick(d: Variant, end: String, mine: String, feed := "") -> Dictionary:
	if not d is Dictionary or d.get("draft") or d.get("prerelease") or not d.get("tag_name") is String or not d.get("assets") is Array: return {}
	var tag: String = d.tag_name; var v := tag.trim_prefix("v"); if end == "" or not CORE.newer(v, mine): return {}
	for a in d.assets:
		if not a is Dictionary or a.get("name") != called(tag, end) or not a.get("browser_download_url") is String or not a.get("digest") is String or not a.get("size") is float: continue
		var u: String = a.browser_download_url; var sha: String = a.digest.to_lower().trim_prefix("sha256:")
		if not a.digest.begins_with("sha256:") or sha.length() != 64 or not sha.is_valid_hex_number() or a.size < 1.0 or a.size > 4e9: continue
		if not ours(u, feed): continue
		var r := {tag = tag, version = v, url = u, sha = sha, size = int(a.size)}
		for l in d.assets: if l is Dictionary and l.get("name") == called(tag, end) + Pieces.END and l.get("browser_download_url") is String and ours(l.browser_download_url, feed): r.list = l.browser_download_url
		return r
	return {}
static func ours(u: String, feed := "") -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9._-]*/[A-Za-z0-9_-][A-Za-z0-9._-]*\\z").search(u.trim_prefix(RELEASES + "download/")) != null if u.begins_with(RELEASES + "download/") else feed != "" and _same(u, feed)
static func _same(u: String, feed: String) -> bool: var a := address(u, true); var b := address(feed, true); return a and b and [a.host, a.port, a.tls] == [b.host, b.port, b.tls]
## {tls, host, port, path}, {} for anything strange. Without encryption only for tests.
static func address(u: String, plain := false) -> Dictionary:
	var m := RegEx.create_from_string("^(https?)://([A-Za-z0-9.-]+)(?::(\\d{1,5}))?(/[!-~]*)?\\z").search(u); if m == null or (m.get_string(1) == "http" and not plain): return {}
	var tls := m.get_string(1) == "https"; return {tls = tls, host = m.get_string(2), port = int(m.get_string(3)) if m.get_string(3) else 443 if tls else 80, path = m.get_string(4) if m.get_string(4) else "/"}

## Whether we may write here, and whether it is a game as we publish it. A Mac runs an app that was never moved from a place made up for it.
func _room() -> bool:
	var b: String = _here.beside; if Core.exe.contains("/AppTranslocation/") or not _whole(): return false
	var made := not DirAccess.dir_exists_absolute(b); DirAccess.make_dir_recursive_absolute(b); var f := FileAccess.open(b + "/tried", FileAccess.WRITE)
	if f == null and made: DirAccess.remove_absolute(b)
	if f == null: return false
	f.close(); wipe(b + "/tried"); if OS.get_name() == "Windows": FileAccess.set_hidden_attribute(b, true)
	return true
func _whole() -> bool:
	if OS.get_name() == "macOS": return _here.app.ends_with(".app")
	return FileAccess.file_exists(Core.exe) and (_single() or FileAccess.file_exists(_here.dir + "/" + _here.own.get_basename() + ".pck"))

## From the first byte to `ready`. "" when all is done, else why not. With a "!" in front it is of no use to try this version again.
func _bring(rel: Dictionary) -> String:
	var b: String = _here.beside; var part: String = "%s/%s.part" % [b, rel.sha.left(16)]; for f in DirAccess.get_files_at(b): if f.ends_with(".part") and b + "/" + f != part: wipe(b + "/" + f)
	for f in ["ready", "ready.tmp", "old", "new"]: if not wipe(b + "/" + f): return "%s/%s cannot be removed" % [b, f]   # the game before this one may still be running
	if DirAccess.open(b).get_space_left() + maxi(CORE.weight(part), 0) < rel.size * 3: return "%s does not fit on this disk" % rel.version
	_tell("coming", rel.version); var why := _piece(rel, part); if why == "": why = _load(rel, part)
	if why != "": return why
	why = _unpack(part, b + "/new"); if why != "": _bad[rel.tag] = true; wipe(part); return why
	wipe(part); var to := b + "/new/"; var files := names(DirAccess.get_files_at(to) + DirAccess.get_directories_at(to), _here.own, _single(), OS.get_name())
	if files.is_empty(): _bad[rel.tag] = true; return "that is no game"
	var x: String = to + files[0][0]; if OS.get_name() == "macOS": x += "/Contents/MacOS/"; x += "".join(DirAccess.get_files_at(x).slice(0, 1))
	_run(x, ["--headless", "--log-file", b + "/trial.log", "--", "--trial", b + "/tried"], LIMIT); if not FileAccess.file_exists(b + "/tried"): DirAccess.remove_absolute("user://swift.try")   # else the next start takes the low latency away
	if _stop: return "stopped"
	if not FileAccess.file_exists(b + "/tried"): return "!%s does not run on this machine" % rel.version
	for f: Array in files: f.append(CORE.weight(to + f[0]))
	var e := _settle(b + "/new"); if e != "": _bad[rel.tag] = true; return e   # not again every hour
	var f := FileAccess.open(b + "/ready.tmp", FileAccess.WRITE); if f == null: return "ready cannot be written"
	f.store_string(JSON.stringify({version = rel.version, tag = rel.tag, by = Data.VERSION, own = _here.own, files = files})); f.close()
	e = _settle(b + "/ready.tmp"); if e != "": _bad[rel.tag] = true; return e
	DirAccess.rename_absolute(b + "/ready.tmp", b + "/ready"); _settle(b); return "" if CORE.staged(_here) else "!the names here are too strange"

## Writes as much of the file as it can from what is here, and loads only the pieces that are not, see pieces.gd. It grows from its first byte to its last, so `_load`
## goes on from wherever this ends: it checks the sum, loads what is left, and all of it anew if the sum is wrong. "" also when there is no list or it is of no use.
func _piece(rel: Dictionary, part: String) -> String:
	if not rel.has("list"): return ""
	var b := PackedByteArray(); var take := func(x: PackedByteArray) -> bool: b.append_array(x); return b.size() <= Pieces.MOST
	var list := []
	for i in 3:   # a line that was cut looks like the end, so a list that does not add up is asked for again
		b.clear(); var code := _fetch(rel.list, 0, Callable(), take); if _stop: return "stopped"
		if code == 200: list = Pieces.read(b.get_string_from_ascii(), rel.size)
		if list or not code in [0, 200]: break
		_nap(1 << i)
	if list.is_empty(): return ""
	var pck: String = Core.exe if _single() else _here.dir + "/" + _here.own.get_basename() + ".pck"
	if OS.get_name() == "macOS": var d := Core.exe.get_base_dir().get_base_dir() + "/Resources"; for f in DirAccess.get_files_at(d): if f.ends_with(".pck"): pck = d + "/" + f
	var todo := Pieces.plan(list, Pieces.own(Core.exe, pck)); var all := Pieces.missing(todo); if all > rel.size * 0.8: return ""
	if CORE.weight(part) > rel.size: wipe(part)
	var o := FileAccess.open(part, FileAccess.READ_WRITE if FileAccess.file_exists(part) else FileAccess.WRITE); if o == null: return "%s cannot be written" % part
	Note.info("UPDATE", "%s: %d of %d MB are here already" % [rel.version, (rel.size - all) >> 20, rel.size >> 20]); var at := o.get_length(); o.seek(at); var got := 0; var lost := 0; var source: FileAccess; var open := ""
	for q: Array in todo:
		if at >= q[1]: got += q[1] - q[0] if q[2] == "" else 0; continue
		if q[2] == "": got += at - q[0]
		if not q[2] in ["", "0", open]: open = q[2]; source = FileAccess.open(open, FileAccess.READ); if source == null: return ""
		if not q[2] in ["", "0"]: source.seek(q[3] + at - q[0])
		while at < q[1]:
			if _stop: return "stopped"
			if q[2] == "":
				var from := at; var c := [at, got]; share = float(got) / all
				var code := _fetch(rel.url, at, func() -> bool: return false, _add.bind(o, c, q[1], all), q[1])
				at = c[0]; got = c[1]; if at >= q[1]: lost = 0; break
				if not code in [0, 206] and not _stop: return ""   # no pieces to be had there, so all that is left in one go
				lost = 0 if at > from else lost + 1; if lost >= TRIES: return "nobody answers any more, %d of %d bytes are here" % [at, rel.size]
				_nap(1 << lost); continue
			var n: int = mini(1 << 20, q[1] - at); var x := PackedByteArray(); if q[2] == "0": x.resize(n)
			else: x = source.get_buffer(n)
			if x.size() != n or not o.store_buffer(x): return ""
			at += n
	return ""
## Not a byte more than was asked for.
func _add(x: PackedByteArray, o: FileAccess, c: Array, to: int, all: int) -> bool:
	if c[0] + x.size() > to or not o.store_buffer(x): return false
	c[0] += x.size(); c[1] += x.size(); share = float(c[1]) / all; return true

## Loads the file, from where an earlier try or an earlier start left off. Only one whose SHA-256 is right stays.
var _got := 0; var _out: FileAccess; var _hash: HashingContext
func _load(rel: Dictionary, part: String) -> String:
	for round_ in 2:
		if CORE.weight(part) > rel.size: wipe(part)
		_got = 0; _hash = HashingContext.new(); _hash.start(HashingContext.HASH_SHA256); _out = FileAccess.open(part, FileAccess.READ_WRITE if FileAccess.file_exists(part) else FileAccess.WRITE); if _out == null: return "%s cannot be written" % part
		while _got < _out.get_length():
			if _stop: return _shut("stopped")
			var x := _out.get_buffer(mini(1 << 20, _out.get_length() - _got)); if x.is_empty(): break
			_hash.update(x); _got += x.size()
		var had := _got; _out.seek(_got); var lost := 0; var code := 0
		while _got < rel.size:
			var from := _got; share = float(_got) / rel.size
			code = _fetch(rel.url, _got, _anew.bind(part), func(x: PackedByteArray) -> bool: _hash.update(x); _got += x.size(); share = minf(1.0, float(_got) / rel.size); return _got <= rel.size and _out.store_buffer(x))
			if _stop: return _shut("stopped")
			if code < 0: break
			if _got >= rel.size: break
			if code == 200: had = 0   # it began anew
			lost = 0 if _got > from else lost + 1; if lost >= TRIES: return _shut("nobody answers any more (%d), %d of %d bytes are here" % [code, _got, rel.size])
			_nap(1 << lost)
		var good: bool = _got == rel.size and _out.get_error() == OK and _hash.finish().hex_encode() == rel.sha; _shut(""); if good: return ""
		wipe(part); if had == 0: break   # what was left from before may have been bad, so then once more from the first byte
	_bad[rel.tag] = true; return "the file of %s is not the one that was published" % rel.version
func _shut(why: String) -> String:
	if _out: _out.close(); _out = null
	return why
## The server gives all of it although it was asked for the rest.
func _anew(part: String) -> bool:
	_got = 0; _hash = HashingContext.new(); _hash.start(HashingContext.HASH_SHA256); _out.close(); _out = FileAccess.open(part, FileAccess.WRITE); return _out != null
func _nap(s: float) -> void: var e := Time.get_ticks_msec() + int(s * 1000.0); while Time.get_ticks_msec() < e and not _stop: OS.delay_msec(20)

## Answers 200 or 206 once all of it went to `sink`, another number if the server said so, 0 when the line was lost and -1 when no other try helps.
## GitHub sends us on to an address that is only good for half an hour, so every try begins at the first one.
## `to`: only up to there, and not that byte any more.
func _fetch(u: String, from: int, anew: Callable, sink: Callable, to := 0) -> int:
	for hop in 6:
		var a := address(u, _feed != "" and _same(u, _feed)); if a.is_empty(): return -1
		var c := _client(); if c.connect_to_host(a.host, a.port, TLSOptions.client() if a.tls else null) != OK: return 0
		if not _wait(c, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]) or c.get_status() != HTTPClient.STATUS_CONNECTED: return 0
		if c.request(HTTPClient.METHOD_GET, a.path, ["User-Agent: IndustrialMessiah", "Accept: */*", "Accept-Encoding: identity"] + (["Range: bytes=%d-%s" % [from, str(to - 1) if to else ""]] if from or to else [])) != OK: return 0
		if not _wait(c, [HTTPClient.STATUS_REQUESTING]) or not c.has_response(): return 0
		var code := c.get_response_code(); var h := {}; for l in c.get_response_headers(): h[l.get_slice(":", 0).to_lower()] = l.substr(l.find(":") + 1).strip_edges()
		if code in [301, 302, 303, 307, 308]: u = h.get("location", ""); continue
		if not code in [200, 206]: return code if code > 0 else 0
		if h.get("content-encoding", "identity") != "identity" or ((code == 206 or to) and not String(h.get("content-range", "")).begins_with("bytes %d-" % from)): return -1
		if code == 200 and from and not anew.call(): return -1
		var last := Time.get_ticks_msec()
		while c.get_status() == HTTPClient.STATUS_BODY:
			if _stop: return 0
			c.read_chunk_size = 8192 if _slow else 1 << 18; c.poll(); if c.get_status() != HTTPClient.STATUS_BODY: break
			var x := c.read_response_body_chunk()
			if x.size(): last = Time.get_ticks_msec(); if not sink.call(x): return -1
			if x.is_empty() and Time.get_ticks_msec() - last > SILENT: return 0
			@warning_ignore_start("integer_division")
			if x.is_empty(): OS.delay_msec(4)
			elif _slow: OS.delay_usec(x.size() * 1000000 / PACE)   # what is not read yet holds the server back, so it comes evenly
			@warning_ignore_restore("integer_division")
		return code if c.get_status() == HTTPClient.STATUS_CONNECTED or c.get_status() == HTTPClient.STATUS_DISCONNECTED else 0
	return -1
func _client() -> HTTPClient: return HTTPClient.new()
func _wait(c: HTTPClient, while_: Array) -> bool:
	var e := Time.get_ticks_msec() + SILENT; c.poll()
	while c.get_status() in while_:
		if _stop or Time.get_ticks_msec() > e: return false
		OS.delay_msec(5); c.poll()
	return true

## The single exe is what was loaded. Everything else is unpacked by what the system has, only Windows gets it from us.
func _unpack(part: String, to: String) -> String:
	DirAccess.make_dir_recursive_absolute(to)
	if _single(): return "" if DirAccess.rename_absolute(part, to + "/IndustrialMessiah-windows.exe") == OK else "it cannot be put in its place"
	match OS.get_name():
		"Linux": return "" if _run("tar", ["xf", part, "--no-same-owner", "-C", to]) == 0 else "tar could not unpack it"
		"macOS": return "" if _run("ditto", ["-x", "-k", part, to]) == 0 else "ditto could not unpack it"
	return unzip(part, to, func() -> bool: return _stop)
static func unzip(part: String, to: String, stop: Callable) -> String:
	var z := ZIPReader.new(); if z.open(part) != OK: return "it cannot be opened"
	for n in z.get_files(): if not CORE.is_plain_name(n) or n.contains("/") or n.contains("\\"): return "a strange name in it: " + n
	for n in z.get_files():
		if stop.call(): return "stopped"
		var x := z.read_file(n); var f := FileAccess.open(to + "/" + n, FileAccess.WRITE); if f == null or not f.store_buffer(x) or x.is_empty(): return n + " cannot be written"
		f.flush(); var ok := f.get_error() == OK; f.close(); if not ok: return n + " cannot be written"
	return ""
## Its exit code, -1 if it did not start, took longer than `limit` seconds or had to be stopped: then `_joined` ends it.
func _run(program: String, args: PackedStringArray, limit := 600) -> int:
	var why = _there(func() -> String: return _mine.start(program, args)); if why: Note.warn("UPDATE", "the system does not start %s: %s" % [program.get_file(), why])
	if why != "": return -1
	var e := Time.get_ticks_msec() + limit * 1000; while _there(func() -> bool: return _mine.runs()) and Time.get_ticks_msec() < e: _nap(0.05)
	var r = _there(func() -> int: return _mine.end()); return -1 if r == null else r

## [name in the new version, name here] of every file, the program first and the .pck last, see Core.swap. The player may call the game what they like,
## and the .pck has to be called like it. [] if that is no game.
static func names(got: PackedStringArray, own: String, single: bool, system: String) -> Array:
	if system == "macOS" or single: return [[got[0], own.get_slice("/", 0)]] if got.size() == 1 and got[0].ends_with(".app" if system == "macOS" else ".exe") else []
	var program := "IndustrialMessiah." + ("exe" if system == "Windows" else "x86_64"); if not program in got or not "IndustrialMessiah.pck" in got: return []
	var r := []; for f in got: if f != program and f != "IndustrialMessiah.pck": r.append([f, own.get_basename() + f.trim_prefix("IndustrialMessiah") if f.begins_with("IndustrialMessiah.") else f])
	return [[program, own]] + r + [["IndustrialMessiah.pck", own.get_basename() + ".pck"]]
