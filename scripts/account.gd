extends Node
## Signed in with RMH Studios: the browser asks the player, this game only gets a key for the worlds on the site (OAuth 2.1 with PKCE, RFC 7636 and 8252, no
## secret in the game). And every question to the site goes through here, see `api`. The contract with the site: docs/NETWORKING.md, "Online worlds".

signal changed
signal step        ## once a frame, and while the game stands still for a last word to the site. Whatever goes on there and here waits for this and not for a frame
signal _settled    ## the key has been renewed, or not
const SITE := "https://rmhstudios.com"; const CLIENT := "industrial-messiah"; const SCOPE := "openid profile offline_access worlds"
const PATIENCE := 300000   ## ms the browser may take
const AWAY := "RMH Studios does not answer"
var state := "out"         ## "out", "asking" while the browser is open, "in"
var user := {}             ## {id, name, handle, who}. who: 16 hex letters, the same person in every world
var error := ""            ## why it did not work, for the player
var site := SITE; var at := {}   ## at: {tls, host, port}
var _key := {access = "", refresh = "", until = 0.0}   ## never logged, never sent anywhere but to `site`, never in settings.cfg
var _door: TCPServer; var _guests: Array = []; var _word := ""; var _proof := ""; var _back := ""; var _until := 0; var _round := 0; var _renewing := false
var _skew := 0.0           ## seconds that the clock of the site is ahead of ours

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; site = SITE; at = _address(SITE); var a := OS.get_cmdline_user_args(); var i := a.find("--site"); var other := a[i + 1] if i >= 0 and i + 1 < a.size() else OS.get_environment("MESSIAH_SITE")
	if other != "": var q := _address(other); if q: at = q; site = other.trim_suffix("/")
	if other != "" and site == SITE: printerr("ERROR: --site has to be https, or http://127.0.0.1")
	_load()
func _exit_tree() -> void: Errand.sweep(true)
## Without encryption only on this very machine, for tests.
static func _address(u: String) -> Dictionary: return Update.address(u.trim_suffix("/"), u.begins_with("http://127.0.0.1"))
func local() -> bool: return not at.tls

# ---------------------------------------------------------------- waiting
func _process(_dt: float) -> void: _hear(); Errand.sweep(); step.emit()
func wait(ms: int) -> void: var end := Time.get_ticks_msec() + ms; while Time.get_ticks_msec() < end: await step
func until(f: Callable, ms: int) -> bool:
	var end := Time.get_ticks_msec() + ms
	while not f.call():
		if Time.get_ticks_msec() >= end: return false
		await step
	return true

# ---------------------------------------------------------------- the key
## Kept in a file of its own that only this player can read. It names the site: a key of one is never shown to another.
const FILE := "user://account.json"
func _load() -> void:
	if Settings.temp or not FileAccess.file_exists(FILE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)); if not d is Dictionary or d.get("site") != site or not d.get("refresh") is String or d.refresh == "" or not d.get("user") is Dictionary or not d.user.has_all(["id", "name", "who"]): return
	_key = {access = str(d.get("access", "")), refresh = d.refresh, until = float(d.get("until", 0.0))}; user = d.user; state = "in"
func _store() -> void:
	if Settings.temp: return
	if _key.refresh == "":
		if FileAccess.file_exists(FILE): DirAccess.remove_absolute(FILE)
		return
	var t := FILE + ".tmp"; var f := FileAccess.open(t, FileAccess.WRITE); if f == null: return
	if OS.get_name() != "Windows": FileAccess.set_unix_permissions(t, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)   # before anything is in it
	f.store_string(JSON.stringify(_key.merged({site = site, user = user}))); f.close(); DirAccess.rename_absolute(t, FILE)
## By the clock of the site, in unix seconds. Ours may be wrong, and tickets run out by the other one.
func now() -> float: return Time.get_unix_time_from_system() + _skew
func _clock(date: String) -> void:   # "Tue, 29 Dec 2026 10:00:00 GMT"
	var q := date.replace(",", "").split(" ", false); if q.size() < 5: return
	var m := "JanFebMarAprMayJunJulAugSepOctNovDec".find(q[2]); if m < 0 or m % 3: return
	var t := Time.get_unix_time_from_datetime_string("%s-%02d-%02dT%s" % [q[3], m / 3 + 1, int(q[1]), q[4]]); if t > 0: _skew = t + 0.5 - Time.get_unix_time_from_system()
## A key that still holds, or "". `stale`: the site has just refused this one. Whoever comes while it is being renewed waits for the same one:
## the old one is worth nothing after its first use.
func key(stale := "") -> String:
	while _renewing: await _settled
	if _key.refresh == "": return ""
	if _key.access != "" and _key.access != stale and now() < _key.until - 20.0: return _key.access
	_renewing = true; var me := _round; var was: String = _key.refresh; if not Settings.temp: _seen_elsewhere()
	if _key.refresh == was: var bad := await _trade({grant_type = "refresh_token", refresh_token = was}); if bad and me == _round and _key.refresh == was: if Settings.temp or not _seen_elsewhere(): _forget("You were signed out. Sign in again")
	_renewing = false; _settled.emit(); return _key.access if now() < _key.until else ""
## A second game on this computer has renewed it meanwhile.
func _seen_elsewhere() -> bool: var was: String = _key.refresh; _load(); return _key.refresh != was
## True when the site says no. Silence is no answer, and the key stays.
func _trade(q: Dictionary) -> bool:
	var me := _round; var a := Errand.send(at, HTTPClient.METHOD_POST, "/api/auth/oauth2/token", _FORM, _form(q.merged({client_id = CLIENT}))); await until(a.done, 20000); _note("renewing the key" if q.has("refresh_token") else "signing in", a); if me != _round or a.code == 0 or a.code >= 500 or a.code == 429: return false
	if a.head.has("date"): _clock(a.head.date)
	var d = JSON.parse_string(a.body.get_string_from_utf8()); if a.code != 200 or not d is Dictionary or not d.get("access_token") is String: return true
	_key = {access = d.access_token, refresh = d.refresh_token if d.get("refresh_token") is String else _key.refresh, until = now() + float(d.get("expires_in", 600))}; _store(); return false
const _FORM: PackedStringArray = ["Content-Type: application/x-www-form-urlencoded", "Accept: application/json"]
static func _form(q: Dictionary) -> PackedByteArray: return "&".join(q.keys().map(func(k): return "%s=%s" % [k, str(q[k]).uri_encode()])).to_utf8_buffer()
func _forget(why := "") -> void: _round += 1; _key = {access = "", refresh = "", until = 0.0}; user = {}; state = "out"; error = why; _store(); changed.emit()

# ---------------------------------------------------------------- asking the site
## What it says, or {error, code}: words for a player, and which of the site's codes it was. "away" is nobody there. body: a Dictionary, or bytes as they are.
## What is no JSON comes as {bytes}.
func api(method: int, path: String, body: Variant = null, ms := 20000, most := 1 << 20) -> Dictionary:
	var k: String = await key(); if k == "": return {error = AWAY, code = "away"} if state == "in" else {error = "Sign in with RMH Studios first", code = "sign_in"}
	for i in 2:
		var h: PackedStringArray = ["Authorization: Bearer " + k, "Accept: application/json, application/octet-stream"]; var b := PackedByteArray()
		if body is Dictionary: b = JSON.stringify(body).to_utf8_buffer(); h.append("Content-Type: application/json")
		elif body is PackedByteArray: b = body; h.append("Content-Type: application/octet-stream")
		var a := Errand.send(at, method, path, h, b, most); if not await until(a.done, ms): _note(_plain(method, path), a); a.stop(); return {error = AWAY, code = "away"}
		if a.code != 401 or i == 1: _note(_plain(method, path), a)
		if a.code == 0: return {error = AWAY, code = "away"}
		if a.head.has("date"): _clock(a.head.date)
		if a.code == 401 and i == 0: k = await key(k); if k != "": continue
		return _answer(a)
	return {}
## Every question that came to nothing is one line in the log, the same one once a minute at most. No key, nothing that was sent and no code of a world: whoever has a log must not get in with it.
var _noted := {}   ## line -> ms
func _note(what: String, a: Errand) -> void:
	var y := a.why(); if y == "": return
	var k := what + y.get_slice(",", 0); var t := Time.get_ticks_msec(); if t - _noted.get(k, -60000) < 60000: return
	if _noted.size() > 99: _noted.clear()
	_noted[k] = t; print("SITE ", what, ": ", y)
static func _plain(method: int, path: String) -> String:   # only the plain words of the address: an id or a code to join by is a *
	var p := PackedStringArray(Array(path.get_slice("?", 0).split("/")).map(func(x: String) -> String: return x if x.length() < 13 and Array(x.to_ascii_buffer()).all(func(c): return c > 96 and c < 123) else "*")); return ["GET", "HEAD", "POST", "PUT", "DELETE", "OPTIONS", "TRACE", "CONNECT", "PATCH"][method] + " " + "/".join(p)
func _answer(a: Errand) -> Dictionary:
	var json: bool = "json" in a.head.get("content-type", ""); var d: Variant = JSON.parse_string(a.body.get_string_from_utf8()) if json else null
	if a.code >= 200 and a.code < 300: return d if d is Dictionary else {bytes = a.body} if not json else {error = AWAY, code = "away"}
	var c: String = d.code if d is Dictionary and d.get("code") is String else "sign_in" if a.code == 401 else "not_found" if a.code == 404 else "too_many" if a.code == 429 else "away" if a.code >= 500 else "bad_input"
	if a.code == 401: _forget("You were signed out. Sign in again")
	var r := {error = d.error.left(300) if d is Dictionary and d.get("error") is String and d.error != "" else AWAY if c == "away" else "RMH Studios said no (%d)" % a.code, code = c}; if d is Dictionary and d.get("save") is Dictionary: r.save = d.save   # what is there instead, see Cloud
	return r

# ---------------------------------------------------------------- signing in
## Opens the browser and waits for it on a port that only this machine can reach.
func sign_in() -> void:
	if state != "out": return
	error = ""; _round += 1; _door = TCPServer.new(); if _door.listen(0, "127.0.0.1") != OK: _door = null; error = "This computer lets no game wait for the browser"; changed.emit(); return
	_word = _random(24); _proof = _random(32); _back = "http://127.0.0.1:%d/callback" % _door.get_local_port(); _until = Time.get_ticks_msec() + PATIENCE; state = "asking"; changed.emit()
	_browse(site + "/api/auth/oauth2/authorize?" + _form({response_type = "code", client_id = CLIENT, redirect_uri = _back, scope = SCOPE, state = _word, code_challenge = b64(_proof.sha256_buffer()), code_challenge_method = "S256"}).get_string_from_ascii())
func cancel() -> void: if state == "asking": _shut(); _round += 1; state = "out"; error = ""; changed.emit()
func sign_out() -> void:
	if state == "asking": cancel()
	if state != "in": return
	var r: String = _key.refresh; if not Online.world.is_empty(): await Online.leave(); Net.failed.emit("")
	_forget(); var a := Errand.send(at, HTTPClient.METHOD_POST, "/api/auth/oauth2/revoke", _FORM, _form({token = r, client_id = CLIENT})); await until(a.done, 10000); _note("signing out", a)
static func b64(b: PackedByteArray) -> String: return Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")
static func un64(t: String) -> PackedByteArray:
	if t == "" or t.length() % 4 == 1: return PackedByteArray()
	for c in t: if not (c >= "a" and c <= "z" or c >= "A" and c <= "Z" or c >= "0" and c <= "9" or c in "-_"): return PackedByteArray()
	return Marshalls.base64_to_raw(t.replace("-", "+").replace("_", "/") + "=".repeat(-t.length() & 3))
static func _random(n: int) -> String: return b64(Crypto.new().generate_random_bytes(n))
## MESSIAH_BROWSER: a program that gets the address in place of the browser, for tests/online.sh.
func _browse(url: String) -> void:
	var other := OS.get_environment("MESSIAH_BROWSER"); if other != "": OS.create_process(other, [url]); return
	if OS.shell_open(url) != OK: cancel(); error = "Your browser did not open"; changed.emit()
func _shut() -> void: for g in _guests: g[0].disconnect_from_host()
func _hear() -> void:
	for g: Array in _guests.duplicate():
		var s: StreamPeerTCP = g[0]; s.poll(); if s.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() > g[2]: s.disconnect_from_host(); _guests.erase(g); continue
		if g[3]: continue   # answered. It closes once the browser has, or when its time is up
		var n := s.get_available_bytes(); if n > 0: g[1] += s.get_data(mini(n, 8192))[1].get_string_from_ascii()
		if g[1].contains("\r\n\r\n") or g[1].length() > 8192: g[3] = true; g[2] = Time.get_ticks_msec() + 1000; _reply(s, g[1])
	if state != "asking" and _door: _door.stop(); _door = null
	if _door == null: return
	while _door.is_connection_available(): var s := _door.take_connection(); if _guests.size() < 16: _guests.append([s, "", Time.get_ticks_msec() + 10000, false])   # browsers open some they never use
	if Time.get_ticks_msec() > _until: cancel(); error = "The browser took too long"; changed.emit()
## Anybody on this machine, and any page in the browser, can knock here. Only who knows the word that went out with the question is listened to, and nobody else ends it.
func _reply(s: StreamPeerTCP, said: String) -> void:
	var line := said.get_slice("\r\n", 0).split(" "); var q := {}; if line.size() == 3 and line[0] == "GET" and line[1].begins_with("/callback?"): for p in line[1].get_slice("?", 1).split("&"): q[p.get_slice("=", 0)] = p.substr(p.find("=") + 1).replace("+", " ").uri_decode()
	var ours: bool = state == "asking" and _word != "" and Crypto.new().constant_time_compare(_word.sha256_buffer(), str(q.get("state", "")).sha256_buffer()); var code := str(q.get("code", ""))
	var text := "You can go back to the game." if ours and code != "" else "You are not signed in. You can close this page." if ours else "Nobody waits for this page."
	var page := "<!doctype html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width\"><title>Industrial Messiah</title><body style=\"font:20px/1.5 Georgia,serif;margin:20vh auto;max-width:30em;padding:0 1em;text-align:center;color:#2b2520;background:#f6f0e4\"><p>%s</p></body></html>" % text
	s.put_data(("HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\n\r\n%s" % ["200 OK" if ours else "400 Bad Request", page.length(), page]).to_utf8_buffer())
	if not ours: return
	_word = ""; if code == "": cancel(); error = "You were not signed in"; changed.emit(); return
	DisplayServer.window_request_attention(); _come_in(code)
func _come_in(code: String) -> void:
	var me := _round; var bad := await _trade({grant_type = "authorization_code", code = code, redirect_uri = _back, code_verifier = _proof}); _proof = ""; if me != _round: return
	var u := {}; if not bad and _key.access != "": u = (await api(HTTPClient.METHOD_GET, "/api/worlds/me")).get("user", {}); if me != _round: return
	if not u.has_all(["id", "name", "who"]) or Sim.hex_id(u.who) == "": _forget("RMH Studios did not let you in. Try again"); return
	user = {id = str(u.id), name = str(u.name), handle = u.get("handle"), who = Sim.hex_id(u.who)}; state = "in"; error = ""; _store(); changed.emit()
