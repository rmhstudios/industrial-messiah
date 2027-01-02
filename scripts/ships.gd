extends Node
## Speaks with RMH Studios for the harbour of the world that runs here (docs/harbours.md in the repo of the site): that it is open, what its crew has
## said, and what has come ashore. One question at a time. Which goods go where is decided in the part `harbour`.

const PATH := "/api/harbours/"; const GAME := "industrial-messiah"
const REST := 30.0; const SOON := 6.0         ## seconds from one look to the next, and while somebody stands at the harbour
const LATER := ["away", "too_many", "sign_in", "not_host"]   ## no answer, or one that may be another in a while. Any other no stays one
var _of: Sim; var _busy := false; var _open := false   ## _open: the site has heard in this session that the harbour is there
var _in := 0; var _down := 0                  ## the serial that goes into the save under way, and the last one on this disk
var _wait := 0.0; var _since := INF           ## seconds until we do anything, and since the site told us how things stand

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; Net.saving.connect(func(): if Net.sim: _in = Net.sim.parts.harbour.serial)
	Net.saved.connect(func(e: String): if e == "" and Net.sim and Net.sim == _of: _down = _in)
## What a save knows may be spoken of. One of our own is safe on this disk. A world of the site is opened from there next time, so there it has to be.
func _look() -> void:
	var p: Harbour = _of.parts.harbour
	if not Net.saves(): p.kept = p.serial
	elif _down > p.kept and not (Online.is_host() and Online.owes()): p.kept = _down
func _process(dt: float) -> void:
	var s := Net.sim
	if s != _of: _of = s; _open = false; _since = INF; _wait = 1.0; _in = 0; _down = 0; if s and Online.is_host(): s.parts.harbour.serial = 1   # taken over from another machine: what it did last may be in no save yet
	if s == null or Net.title: return
	_since += dt; _wait -= dt; if _wait > 0.0 or _busy: return
	_wait = 0.25; var p: Harbour = s.parts.harbour; if not p.stands() and p.mark == "": return
	var why := "server" if s.dedicated else "" if Account.state == "in" else "sign_in"
	if why != p.trouble and (why != "" or p.trouble in ["server", "sign_in"]): p.trouble = why; p.tell()
	if why != "": return
	_look(); _busy = true; await _talk(s, p); _busy = false
func _talk(s: Sim, p: Harbour) -> void:
	p.settle(Online.world.id if Online.is_host() else "own"); var w := p.next(); var done := p.done()
	if _open and w: await _speak(s, p, w)
	elif _open and done: _hear(s, p, await _ask(p, "/landed", {ids = done.slice(0, 50)}))
	elif _since >= (SOON if s.fac.of("harbour").any(func(b): return b.timer > 0.0) else REST):
		if not _open and p.kept < p.serial: return   # first a save knows whose harbour it is
		var d := {game = GAME, name = _name(s), about = p.about()}; if Online.is_host(): d.world = Online.world.id
		if p.before != "": d.after = p.before
		var r := await _ask(p, "", d, HTTPClient.METHOD_PUT); if Net.sim != s: return
		if r.get("code") == "not_found": p.place = ""; return   # it belongs to another account: we draw one of our own
		if not r.has("error"): _open = true; p.before = ""
		_hear(s, p, r)
func _speak(s: Sim, p: Harbour, w: Dictionary) -> void:
	var r: Dictionary
	match w.do:
		"send": r = await _ask(p, "/voyages", {id = w.id, to = w.to, cargo = w.cargo, pay = w.pay})
		"answer": r = await _ask(p, "/answer", {id = w.id, rev = w.rev, say = w.say}.merged({take = w.take, pay = w.pay} if w.say == "offer" else {}))
		"friend": r = await _ask(p, "/friends", {code = w.code})
		"part": r = await _ask(p, "/part", {friend = w.friend})
	if Net.sim != s: return
	if r.has("error") and not r.code in LATER: p.refused(w, r.error); _since = INF; return   # and now we want to know how things stand
	if not r.has("error"): p.said(w)
	_hear(s, p, r)
func _hear(s: Sim, p: Harbour, r: Dictionary) -> void:
	if Net.sim != s: return
	if not r.has("error"): _since = 0.0; p.hear(r); return
	_wait = 15.0; _since = INF; if p.trouble != r.error: p.trouble = r.error; p.tell()
func _ask(p: Harbour, more: String, d: Dictionary, how := HTTPClient.METHOD_POST) -> Dictionary:
	if Online.is_host(): d.epoch = Online.host_epoch
	return await Account.api(how, PATH + p.mark + more, d)
static func _name(s: Sim) -> String: var n := s.save_name.strip_edges().left(60); return n if n != "" else "A garden"
