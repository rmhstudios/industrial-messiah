class_name ConCommands
extends RefCounted
## What the console can do on this machine: settings, keys, files and sessions. What is seen of it in a world is in
## scripts/client/features/dev.gd, what changes the shared world in scripts/sim/parts/dev.gd.

const LOST := "Can't \"%s\", not connected"
const MINE := 4711                     ## `device` of a key that a bind presses for the game: never taken for a real one
const DEEP := 64                       ## files run within one frame. More is a circle
const BIG := 1 << 20                   ## bytes of one file
static var con: Node; static var c: Cvars
static var first := ""                 ## `--exec`: run once, as soon as there is something to run it on
static var dir := "user://cfg/"        ## tests have their own

static func add(on: Node) -> void:
	con = on; c = on.c; c.remote = _remote; c.cheats = func() -> bool: return c.on("sv_cheats")
	_host_side(); _settings(); _keys(); _files(); _sessions(); _views()
	Net.failed.connect(func(t): if t != "": say(t, "warn")); on.tree_exiting.connect(keep)
static func say(t: String, kind := "") -> void: con.say(t, kind)
static func world() -> World: return con.w if con and is_instance_valid(con.w) and not con.w.is_queued_for_deletion() else null
static func _dev() -> Feature: var w := world(); return w.feature("dev") if w else null
static func frame(_con: Node, dt: float) -> void:
	if not _begun: _begun = true; _start()
	_ear_in -= dt / maxf(Engine.time_scale, 0.01); if Net.dedicated and _ear_in <= 0.0: _ear_in = 0.1; _hear(); Engine.time_scale = maxf(c.num("host_timescale"), 0.01) if Net.sim and c.vars.has("host_timescale") else 1.0   # no world is drawn there that would do it, and whoever has the word changes it from afar
	if con.get_tree().paused and not Net.dedicated: Engine.time_scale = 1.0   # the world stands and does not set it. Its windows go by the clock on the wall
	_serve(); _sync(); if first != "" and _stands(): var l := first; first = ""; con.run(l)
	_keep_in -= dt / maxf(Engine.time_scale, 0.01); if _keep_in > 0.0: return
	_keep_in = 1.0; _landed(); keep(); for v: Cvars.Var in c.vars.values(): if v.flags & Cvars.CHEAT and not v.flags & Cvars.SERVER and v.value != v.def: did(v.name)
static var _ear_in := 0.0
static func _stands() -> bool:
	if Net.dedicated: return Net.sim != null
	var m := _main(); return world() != null and not Net.hold or m != null and m.menu != null

# ---------------------------------------------------------------- what the host does
static func _host_side() -> void:
	for n: String in Dev.CMDS:
		var d: Array = Dev.CMDS[n]; if n != "rcon": c.add_cmd(n, Callable(), d[0], d[1] | Cvars.SERVER, _offer.bind(d[2]))
	var l := Dev.vars()
	for n: String in l:
		var d: Array = l[n]; var o := {}; if d.size() > 3: o.low = _limit(d[3])
		if d.size() > 4: o.high = _limit(d[4])
		c.add_var(n, _plain(d[0]), d[1], d[2] | Cvars.SERVER, o)
	c.add_var("rcon_password", "", "Remote console password.", Cvars.PROTECTED); c.add_cmd("rcon", _rcon, "Issue an rcon command.")
static func _limit(x: Variant) -> float: return float(x) if x is int or x is float else NAN
static func _plain(x: Variant) -> String: return str(int(x)) if x is bool else str(x)
static func _offer(args: PackedStringArray, lists: Array) -> Array:
	var i := args.size() - 1; if i < 0 or i >= lists.size() or lists[i] == "": return []
	var w := world(); return Dev.choices(lists[i]) if lists[i] != "player" else w.st.players.map(func(p): return p[1]) if w else []
static func _remote(name: String, args: PackedStringArray) -> void:
	if Net.dedicated and Net.sim: Net.sim.parts.dev.say = say; Net.sim.parts.dev.act(null, true, name, Array(args)); _hear(); return
	var f := _dev(); if f == null or Net.hold: say(LOST % name, "warn"); return
	Net.send("dev", [name, Array(args), f.ctx()]); _hear()
## The next command of the same line may ask for what this one has set, and the state is only told twice a second.
static func _hear() -> void: if Net.sim and Net.sim.parts.has("dev"): told(Net.sim.parts.dev.state().get("vars", {}))
static var _said := {}
## The host's variables, without those at their default.
static func told(d: Dictionary) -> void:
	if d == _said: return
	var say_ := c.out; if Net.dedicated or not room(d.size() + _said.size()): c.out = func(_t: String, _k := ""): pass   # the host's half has said it there
	if c.on("sv_cheats") and _plain(d.get("sv_cheats", 0)).to_float() == 0.0: over()
	for n in _said: if not d.has(n) and _its(n): c.tell(str(n), _its(n).def)
	for n in d: if _its(n): c.tell(str(n), _plain(d[n]).left(LONG))
	_said = d.duplicate(); c.out = say_
## Only its own variables are the host's to set: no setting, no file and no word of this machine.
static func _its(n: Variant) -> Cvars.Var: var v: Cvars.Var = c.vars.get(str(n).to_lower()); return v if v and v.flags & Cvars.SERVER else null
const ROWS := 600; const PACE := 200.0; const LONG := 256; const KINDS := ["", "echo", "warn", "bad", "good", "dev"]   ## rows another machine may say at once and how many more each second, letters of a value
static var _room := float(ROWS); static var _room_at := 0; static var _full := false
## May a host that is not this machine say so many rows now? It may be anybody.
static func room(n: int) -> bool:
	if Net.sim: return true
	var t := Net.ms(); _room = minf(ROWS, _room + (t - _room_at) * 0.001 * PACE); _room_at = t; if _room >= ROWS: _full = false
	if _room >= n: _room -= n; return true
	if not _full: _full = true; say("The host says more than there is room for", "warn")
	return false
static func heard(text: String, kind: String) -> void: var t := text.left(LONG * 16); if room(t.count("\n") + 1): say(t, kind if kind in KINDS else "")
## No cheats any more, whoever ended them.
static func over() -> void: c.reset(Cvars.CHEAT); var f := _dev(); if f: f.honest()
## The world is gone.
static func left() -> void: over(); c.reset(Cvars.SERVER); _said = {}; _asked.clear(); _cheated.clear(); _sync()
static var _cheated := {}
## A cheat of this machine has had an effect. The host sees nothing of it and has to hear it, once for each: such a world gives no more deeds.
static func did(n: String) -> void: if not _cheated.has(n) and world() and not Net.hold and c.on("sv_cheats"): _cheated[n] = true; Net.send("dev_did", [n])

static var _asked := []                ## lines that wait for a salt, one after the other: the host knows only the last it gave
static func _rcon(args: PackedStringArray, raw: String) -> void:
	if args.is_empty(): say("Usage:  rcon <command>"); return
	var line := args[0] if args.size() == 1 else raw
	if Net.sim: c.run(line); return
	if world() == null or Net.hold: say(LOST % "rcon", "warn"); return
	if c.text("rcon_password") == "": say("You must set 'rcon_password' before issuing an rcon command.", "warn"); return
	if _asked.size() < 16: _asked.append(line); if _asked.size() == 1: Net.send("rcon_ask", [])
static func salted(salt: Variant) -> void:
	if _asked.is_empty() or not salt is PackedByteArray: return
	var line: String = _asked.pop_front(); Net.send("rcon", [Dev.mac(salt, line, c.text("rcon_password")), line]); if _asked: Net.send("rcon_ask", [])

# ---------------------------------------------------------------- settings
## What Source calls them. Whoever is not here is called by its group and its id. An id with an old word of the game needs a row.
const NAMES := {scale = "mat_viewportscale", target = "mat_dynres_target", gen = "mat_framegen", swift = "r_low_latency", fps = "fps_max", vsync = "mat_vsync", aa = "mat_antialias", bg = "engine_no_focus_sleep",
	shadow = "r_shadows", shadow_dist = "r_shadowdist", glow = "mat_bloom", view = "r_farz", lod = "r_lodscale", sand = "r_ground", meadow = "cl_detaildist", soft = "mat_depthfeather_enable", crowd = "r_people",
	fov = "fov", eyes = "cl_firstperson", cab = "cl_firstperson_vehicle", ui = "hud_scaling", pranked = "cl_pranks", hush = "snd_mute_losefocus", console = "con_enable",
	sens = "sensitivity", invert = "m_invert", pad_sens = "joy_sensitivity", pad_invert = "joy_inverty", pad_zone = "joy_deadzone", pad_buzz = "cl_rumblescale", pad_face = "joy_labels",
	master = "volume", music = "snd_musicvolume", voice = "voice_enable", voice_vol = "voice_scale", mic = "voice_device", tongue = "voice_tongue"}
const GROUPS := {Display = "mat_", Lighting = "r_", World = "r_", Game = "cl_", Controls = "joy_", Sound = "snd_"}
static var kept := {}                  ## name of a variable -> the setting that keeps it, so that no file has to
static func named(k: String) -> String: return NAMES.get(k, GROUPS.get(Settings.DEFS[k][1], "cl_") + k)
static func _settings() -> void:
	for k: String in Settings.DEFS:
		var n := named(k); kept[n] = k; if c.vars.has(n): continue
		var d: Array = Settings.DEFS[k]; var o := {read = _read.bind(k), write = _write.bind(k)}; var help: String = d[0] + ("." if d[6] == "" else ". " + d[6].replace("{talk}", "N"))
		match d[2]:
			"range": o.low = d[4][0]; o.high = d[4][1]
			"bool": o.options = ["0", "1"]
			"opt": o.options = _options(k)
			"mic": help += " Default, or the name of a device."
		c.add_var(n, _spell(k, d[3]), help, Cvars.ARCHIVE, o)
## The limit is a number for whoever types it, and 0 is none, as in Source.
static func _options(k: String) -> Array:
	var l: Array = Settings.DEFS[k][4].duplicate(); if k == "fps": l[0] = "0"
	return l
static func _spell(k: String, x: Variant) -> String:
	if Settings.DEFS[k][2] == "opt": var l := _options(k); return l[clampi(int(x), 0, l.size() - 1)]
	return _plain(x)
static func _read(k: String) -> String: return _spell(k, Settings.v[k])
static func _write(s: String, k: String) -> void:
	var d: Array = Settings.DEFS[k]; var x: Variant = s
	match d[2]:
		"range": x = snappedf(s.to_float(), d[4][2]); if d[3] is int: x = int(x)
		"bool": x = s.to_float() != 0.0
		"opt": x = maxi(0, _options(k).find(s))
		"mic":
			x = ""; for n in ["Default"] + Array(AudioServer.get_input_device_list()): if n.to_lower() == s.to_lower(): x = n
			if x == "": say("No microphone is called \"%s\"" % s.left(80), "warn"); return
	if Settings.v[k] == x: return
	Settings.put(k, x); if d[1] in ["Game", "Controls"]: Settings.changed.emit()   # the others apply themselves

# ---------------------------------------------------------------- keys
const KEYS := {"space": KEY_SPACE, "tab": KEY_TAB, "enter": KEY_ENTER, "escape": KEY_ESCAPE, "backspace": KEY_BACKSPACE, "ins": KEY_INSERT, "del": KEY_DELETE, "home": KEY_HOME, "end": KEY_END, "pgup": KEY_PAGEUP, "pgdn": KEY_PAGEDOWN,
	"uparrow": KEY_UP, "downarrow": KEY_DOWN, "leftarrow": KEY_LEFT, "rightarrow": KEY_RIGHT, "shift": KEY_SHIFT, "ctrl": KEY_CTRL, "alt": KEY_ALT, "lwin": KEY_META, "apps": KEY_MENU, "capslock": KEY_CAPSLOCK, "numlock": KEY_NUMLOCK, "scrolllock": KEY_SCROLLLOCK, "pause": KEY_PAUSE,
	"semicolon": KEY_SEMICOLON, "'": KEY_APOSTROPHE, ",": KEY_COMMA, ".": KEY_PERIOD, "/": KEY_SLASH, "\\": KEY_BACKSLASH, "-": KEY_MINUS, "=": KEY_EQUAL, "[": KEY_BRACKETLEFT, "]": KEY_BRACKETRIGHT, "`": KEY_QUOTELEFT, "<": KEY_SECTION,
	"kp_ins": KEY_KP_0, "kp_end": KEY_KP_1, "kp_downarrow": KEY_KP_2, "kp_pgdn": KEY_KP_3, "kp_leftarrow": KEY_KP_4, "kp_5": KEY_KP_5, "kp_rightarrow": KEY_KP_6, "kp_home": KEY_KP_7, "kp_uparrow": KEY_KP_8, "kp_pgup": KEY_KP_9,
	"kp_del": KEY_KP_PERIOD, "kp_enter": KEY_KP_ENTER, "kp_slash": KEY_KP_DIVIDE, "kp_multiply": KEY_KP_MULTIPLY, "kp_minus": KEY_KP_SUBTRACT, "kp_plus": KEY_KP_ADD}
const BUTTONS := {mouse1 = MOUSE_BUTTON_LEFT, mouse2 = MOUSE_BUTTON_RIGHT, mouse3 = MOUSE_BUTTON_MIDDLE, mouse4 = MOUSE_BUTTON_XBUTTON1, mouse5 = MOUSE_BUTTON_XBUTTON2, mwheelup = MOUSE_BUTTON_WHEEL_UP, mwheeldown = MOUSE_BUTTON_WHEEL_DOWN}
const ALSO := {"kp_0": "kp_ins", "kp_1": "kp_end", "kp_2": "kp_downarrow", "kp_3": "kp_pgdn", "kp_4": "kp_leftarrow", "kp_6": "kp_rightarrow", "kp_7": "kp_home", "kp_8": "kp_uparrow", "kp_9": "kp_pgup", "kp_.": "kp_del", "~": "`", ";": "semicolon", "lshift": "shift", "lctrl": "ctrl", "lalt": "alt", "return": "enter", "delete": "del", "insert": "ins", "esc": "escape"}
const NEVER := ["`", "escape"]         ## the console itself and the way out of everything
## The game's own action for each pair, whose first key of the moment is pressed, key or mouse button. 0: a view of its own.
const PAIRS := {forward = "forward", back = "back", moveleft = "left", moveright = "right", jump = "jump", duck = "sneak", speed = "run", use = "use", attack = "hit", attack2 = "guard", voicerecord = "talk", showscores = 0}
const SEATED := {forward = "throttle", back = "rein", jump = "climb", duck = "descend"}   ## what they are at a wheel, on a mount or in a chariot
static func _code_of(n: String) -> int:
	if PAIRS[n] is int: return PAIRS[n]
	var p: Player = world().player; var sits: bool = p.vehicle != 0 or p.worm != 0 or p.on > 0 and world().ents.view.get(p.on, {}).get("kind", "") == "chariot"
	return Binds.code(SEATED[n] if sits and SEATED.has(n) else PAIRS[n])
static var binds := {}                 ## key -> line
static var _names := {}                ## physical code -> key, buttons as negative numbers
static var _held := {}                 ## bound keys that are down -> [the line they ran, the pairs it began at once]
static var _want := {}; static var _out := {}   ## pairs that are on -> {the key that holds it, "" for a line that was typed: true}, and those whose key is pressed for the game -> the picture in which that began
static var _by := ""; static var _did := {}     ## the key whose line runs now, and the pairs it has begun
static var _owed := {}                 ## pair -> how many `+` are still on their way, behind a `wait`, from keys that are up again: those begin nothing
static var _real := {}; static var _mute := {}  ## game keys that somebody holds as well, and presses that only the engine is to hear, so that nothing is done twice
static var _played := false
static func _keys() -> void:
	for n in KEYS: _names[KEYS[n]] = n
	for n in BUTTONS: _names[-BUTTONS[n]] = n
	for i in 26: _names[KEY_A + i] = char(97 + i)
	for i in 10: _names[KEY_0 + i] = str(i)
	for i in 12: _names[KEY_F1 + i] = "f%d" % (i + 1)
	for n in ["shift", "ctrl", "alt"]: _names["r" + n] = "r" + n
	c.add_cmd("bind", _bind, "Bind a key.", 0, _these_keys); c.add_cmd("unbind", _unbind, "Unbind a key.", 0, _these_bound); c.add_cmd("unbindall", func(_a, _r): binds.clear(), "Unbind all keys.")
	c.add_cmd("key_listboundkeys", func(_a, _r): _list(""), "List bound keys with bindings."); c.add_cmd("key_findbinding", _find, "Find key bound to specified command string.")
	for n in PAIRS: c.add_cmd("+" + n, func(_a, _r): _plus(n)); c.add_cmd("-" + n, func(_a, _r): _minus(n))
## As in Source a pair is on for as long as one of its keys is down, and whatever is typed ends it for all of them.
static func _plus(n: String) -> void:
	if _by != "": _did[n] = true
	elif _owed.get(n, 0) > 0: _owed[n] -= 1; return
	if world() == null: return   # in the menu and in a config there is nobody to walk on for ever
	_sync(); if not _want.has(n): _want[n] = {}
	_want[n][_by] = true; _sync()
static func _minus(n: String) -> void:
	if _by == "": _want.erase(n)
	elif _want.has(n):
		for k in [_by, ""]: _want[n].erase(k)
		if _want[n].is_empty(): _want.erase(n)
	_sync()
static func on(pair: String) -> bool: return _want.has(pair) and _played
static func _key(s: String) -> String: var n := s.to_lower(); n = ALSO.get(n, n); return n if _names.values().has(n) else ""
static func _these_keys(args: PackedStringArray) -> Array: return _names.values().filter(func(n): return not n in NEVER) if args.size() == 1 else c.cmds.keys() if args.size() == 2 else []
static func _these_bound(args: PackedStringArray) -> Array: return binds.keys() if args.size() == 1 else []
static func _bind(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): say("Usage:  bind <key> [command] : attach a command to a key"); return
	var n := _key(args[0]); if n == "": say("\"%s\" isn't a valid key" % args[0].left(80), "warn"); return
	if args.size() == 1: say("\"%s\" = \"%s\"" % [n, binds[n]] if binds.has(n) else "\"%s\" is not bound" % n); return
	if n in NEVER: say("\"%s\" can't be bound" % n, "warn"); return
	binds[n] = " ".join(args.slice(1))
static func _unbind(args: PackedStringArray, _raw: String) -> void:
	if args.size() != 1: say("Usage:  unbind <key> : remove commands from a key"); return
	var n := _key(args[0]); if n == "": say("\"%s\" isn't a valid key" % args[0].left(80), "warn")
	else: binds.erase(n)
static func _list(part: String) -> void: var l := binds.keys(); l.sort(); for n in l: if part == "" or part in binds[n].to_lower(): say("\"%s\" = \"%s\"" % [n, binds[n]])
static func _find(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): say("Usage:  key_findbinding <string>")
	else: _list(" ".join(args).to_lower())
static func _called(e: InputEvent) -> String:
	if e is InputEventMouseButton: return _names.get(-e.button_index, "")
	if not e is InputEventKey: return ""
	var n: String = _names.get(int(e.physical_keycode if e.physical_keycode else e.keycode), ""); return "r" + n if e.location == KEY_LOCATION_RIGHT and n in ["shift", "ctrl", "alt"] else n
## Real keys and buttons, while nobody types. True: a bind took it, and the game never hears of it.
static func key(on_: Node, e: InputEvent) -> bool:
	var n := _called(e); if n == "": return false
	if e.device == MINE:
		var code: int = on_._code(e); if not e.is_pressed() and _held.has(n): on_._bound[code] = true   # that was only the game's half. The real end of it is still to come
		if not e.is_pressed() or _mute.get(code, 0) <= 0: return false
		_mute[code] -= 1; return true
	var wheel: bool = e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	if not e.is_pressed():
		if not _held.has(n): return wheel and binds.has(n)
		var was: Array = _held[n]; _held.erase(n); _end(was[0], n, was[1]); return true
	if e.is_echo() or _held.has(n): return _held.has(n)
	if not binds.has(n) or not (playing() or n.length() > 1 and n[0] == "f" and n.substr(1).is_valid_int()): return false
	var l := [binds[n], {}]; _by = n; _did = l[1]; if not wheel: _held[n] = l; _quiet(e)
	c.run(l[0]); _by = ""; if wheel: _end(l[0], n, l[1])   # a wheel is never down: not every system says that a notch is over
	return true
## The engine has noted the key before anybody is asked, and the game looks there every frame.
static func _quiet(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: return
	var q: InputEvent = e.duplicate(); q.device = MINE; q.pressed = false; Input.parse_input_event(q)
## by, did: the key that was let go, and what its line began while it was down. A `+` that still waits there comes too late.
static func _end(line: String, by := "", did := {}) -> void:
	for a: PackedStringArray in Cvars.split(line):
		var n := a[0].substr(1).to_lower(); if not a[0].begins_with("+"): continue
		_by = by; c.run("-" + n); _by = ""; if by != "" and PAIRS.has(n) and not did.has(n): _owed[n] = _owed.get(n, 0) + 1
## Somebody walks about, and every key is the game's.
static func playing() -> bool: var w := world(); return w != null and not Net.hold and w.player.control and not con.shown() and not Settings.away
## Nothing stays down when a window or the console opens, the focus goes or the world does. What is typed as `+forward` in the console waits for its end.
static func _sync() -> void:
	var now := playing()
	if _played and not now: var l := _held.values(); _held.clear(); _want.clear(); for q in l: _end(q[0])
	if not now: _real.clear(); _mute.clear(); _owed.clear()   # what is let go meanwhile is not heard here
	_played = now; var t := Engine.get_process_frames()
	for n in PAIRS:
		var x: bool = now and _want.has(n); if not x and not _out.has(n): continue
		var code: int = _out[n][1] if _out.has(n) else _code_of(n)   # let go is what was pressed, whatever has happened since
		if x != _out.has(n):
			if x and _down(code): _real[code] = true
			if x: _out[n] = [t, code]
			else: _out.erase(n)
			if code and (x or not _real.erase(code)): _press(code, x)   # whoever holds the game's own key as well goes on
		elif x and code and t > _out[n][0] + 1 and not _down(code):   # that key was held as well and is up now, and the engine knows only one of the two
			_real.erase(code); if code >= 16: _mute[code] = _mute.get(code, 0) + 1
			_press(code, true)
static func _down(code: int) -> bool: return code > 0 and (Input.is_mouse_button_pressed(code) if code < 16 else Input.is_physical_key_pressed(code))
static func _press(code: int, down: bool) -> void:
	var e: InputEvent
	if code < 16: var b := InputEventMouseButton.new(); b.button_index = code; b.position = con.get_viewport().get_mouse_position(); b.global_position = b.position; b.pressed = down; e = b
	else: var k := InputEventKey.new(); k.physical_keycode = code; k.keycode = code; k.pressed = down; e = k
	e.device = MINE; Input.parse_input_event(e)

# ---------------------------------------------------------------- files
static var _begun := false; static var _loaded := false; static var _served := 0; static var _text := ""; static var _keep_in := 1.0; static var _ran := [0, 0]
static var _name := RegEx.create_from_string("^[A-Za-z0-9_-][A-Za-z0-9_ -]{0,60}\\z"); static var _device := RegEx.create_from_string("(?i)^(con|prn|aux|nul|com\\d|lpt\\d) *$")   ## the second: what Windows takes for a machine, with blanks behind it too
static func _files() -> void:
	c.add_cmd("exec", _exec, "Execute script file.", 0, func(a): return _here() if a.size() == 1 else [])
	c.add_cmd("host_writeconfig", _save_as, "Store current settings to config.cfg, or to the file named.")
static func _here() -> Array: return Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".cfg")).map(func(f): return f.trim_suffix(".cfg")) if DirAccess.dir_exists_absolute(dir) else []
## Only what lies in the folder itself, whatever it is called.
static func file(n: String) -> String: var s := n.trim_suffix(".cfg"); return dir + s + ".cfg" if _name.search(s) and not _device.search(s) else ""
static func _exec(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): say("Usage:  exec <filename>: execute a script file")
	elif not run_file(" ".join(args)): say("exec: couldn't exec %s" % " ".join(args).left(80), "warn")
static func run_file(n: String) -> bool:
	var p := file(n); if p == "" or not FileAccess.file_exists(p): return false
	if _ran[0] != Engine.get_process_frames(): _ran = [Engine.get_process_frames(), 0]
	_ran[1] += 1; if _ran[1] > DEEP: say("Too many files in one go, %s left out." % p.get_file(), "bad"); return true
	var f := FileAccess.open(p, FileAccess.READ); if f == null or f.get_length() > BIG: return false
	say("execing " + p.get_file()); c.run(f.get_buffer(f.get_length()).get_string_from_utf8().trim_prefix("\ufeff")); return true
static func _start() -> void:
	if Settings.temp or Net.dedicated: return
	run_file("config"); _text = config(); _loaded = true; run_file("autoexec")
## A world that starts on this machine.
static func _serve() -> void:
	if Net.sim == null: _served = 0; return
	if Net.title or Net.sim.get_instance_id() == _served or not Net.dedicated and (world() == null or Net.hold): return
	_served = Net.sim.get_instance_id(); if Net.dedicated: Net.sim.parts.dev.say = say
	_hear(); if Net.dedicated or not Settings.temp: run_file("server")
static func config() -> String:
	var l := ["// Written by the game. Your own lines belong into autoexec.cfg.", "unbindall"]; var ks := binds.keys(); ks.sort(); for n in ks: if _open(binds[n]): l.append("bind %s %s" % [Cvars.quote(n), Cvars.quote(binds[n])])
	var al := c.aliases.keys(); al.sort(); for n in al: if _open(c.aliases[n]): l.append("alias %s %s" % [Cvars.quote(n), c.aliases[n] if "\"" in c.aliases[n] else Cvars.quote(c.aliases[n])])   # quotes inside cannot be quoted. One that has some was typed without any around it, and is written the same way
	var vs := c.vars.keys(); vs.sort()
	for n in vs: var v: Cvars.Var = c.vars[n]; if v.flags & Cvars.ARCHIVE and not v.flags & (Cvars.PROTECTED | Cvars.SERVER) and not kept.has(n) and v.value != v.def: l.append("%s %s" % [v.name, Cvars.quote(v.value)])
	return "\n".join(l) + "\n"
## A line with a password in it stays in here.
static func _open(line: String) -> bool: return con.hide(line) == line
## By itself, when something has changed.
static func keep() -> void:
	if Settings.temp or not _loaded: return
	var t := config(); if t != _text and _put(file("config"), t): _text = t
static func _save_as(args: PackedStringArray, _raw: String) -> void:
	var n := " ".join(args) if args else "config"; var p := file(n)
	if p == "": say("\"%s\" is no name for a file" % n.left(80), "warn")
	elif Settings.temp and p == file("config"): say("Nothing is kept in this game", "warn")
	elif _put(p, config()): say("Wrote %s" % p.get_file())
	else: say("Couldn't write %s" % p.get_file(), "bad")
## Beside it first, so that a full disk does not cost what was there.
static func _put(p: String, t: String) -> bool:
	var new := "%s.%d.new" % [p, OS.get_process_id()]   # two games on one machine do not write into each other's
	DirAccess.make_dir_recursive_absolute(dir); var f := FileAccess.open(new, FileAccess.WRITE); if f == null: return false
	var ok := f.store_string(t); f.flush(); ok = ok and f.get_error() == OK; f.close(); ok = ok and DirAccess.rename_absolute(new, p) == OK; if not ok: DirAccess.remove_absolute(new)
	return ok

# ---------------------------------------------------------------- sessions
static func _sessions() -> void:
	c.add_cmd("map", _map, "Start a new expedition in the garden with that number. A second number above 0 is for a crew."); c.add_cmd("maps", func(_a, _r): _maps(), "Which garden this is.")
	c.add_cmd("load", _load, "Go on with an expedition.", 0, func(a): return Saves.list().map(func(s): return s.title) if a.size() == 1 else []); c.add_cmd("saves_list", func(_a, _r): _saves(), "List your expeditions.")
	c.add_cmd("disconnect", func(_a, _r): _disconnect(), "Disconnect game from server."); c.add_cmd("killserver", func(_a, _r): _kill(), "Shutdown the server."); c.add_cmd("connect", _connect, "Connect to specified server.", 0, func(a): return [Settings.profile.last_ip] if a.size() == 1 and Settings.profile.last_ip != "" else [])
	c.add_cmd("retry", func(_a, _r): _retry(), "Retry connection to last server."); c.add_cmd("ping", func(_a, _r): _ping(), "Display ping to server."); for n in ["quit", "exit"]: c.add_cmd(n, func(_a, _r): _quit(), "Exit the engine.")
	c.add_cmd("benchmark", func(_a, _r): _bench(), "Measure how fast the game runs here: the same lap over the same base for everybody.")
	c.add_cmd("version", func(_a, _r): say("Industrial Messiah %s   %s" % [Data.VERSION, Net.build()]), "Print version info string.")
	c.add_cmd("pause", func(_a, _r): var w := world(); _pause("pause", not (w and w.hud.frozen)), "Toggle the server pause state. Only alone."); c.add_cmd("setpause", func(_a, _r): _pause("setpause", true), "Set the pause state of the server."); c.add_cmd("unpause", func(_a, _r): _pause("unpause", false), "Unpause the game.")
	c.add_var("password", "", "Current server access password.", Cvars.PROTECTED, {read = func(): return Net.key, write = func(x): Net.key = x})
	c.add_var("name", "", "Current user name. Counts from the next session on.", 0, {read = func(): return Settings.profile.name, write = func(x): Settings.profile.name = x.strip_edges().left(32); Settings.save()})
## The lap runs in a game of its own beside this one, with your settings and window, so that nothing here changes. What it found comes back in a file. Nothing is sent.
const LAP := "user://benchmark.txt"; static var _lap := 0
static func _bench() -> void:
	if world() or Net.dedicated or _main() == null or _main().menu == null: say("Only from the menu: a garden beside it would slow it down", "warn"); return
	if _lap: say("It is running", "warn"); return
	DirAccess.remove_absolute(LAP); _lap = maxi(0, OS.create_instance(["--", "--shot", "bench", "--report", LAP])); say("A second window flies over a base. Leave it in front until it closes" if _lap else "The system did not start it", "" if _lap else "bad")
static func _landed() -> void:
	if _lap == 0 or OS.is_process_running(_lap): return
	_lap = 0; var t := FileAccess.get_file_as_string(LAP); if t == "": say("It was closed before the end", "warn"); return
	DisplayServer.clipboard_set(t); say(t); say("It is in your clipboard")
static func _main() -> Node: var s := con.get_tree().current_scene if con and con.is_inside_tree() else null; return s if s and "menu" in s else null
## Out of the world as the pause menu does it. False: it could not be saved, and nobody has said twice that this does not matter.
static var _sure := false
static func _out_of_it() -> bool:
	var w := world(); if w == null and Net.sim == null: Net.stop(false); return true
	var e := Net.save_now(); if e != "" and not (w.hud._sure if w else _sure):
		if w: w.hud._sure = true
		_sure = true; say("Could not save: %s. Enter it again to leave without saving." % e, "bad"); return false
	_sure = false; Net.stop(false); left(); return true   # at once: the rest of the line is no longer in that world
static func _go(what: String, f: Callable) -> void:
	var m := _main(); if m == null or Net.dedicated: say("Can't \"%s\" from here" % what, "warn"); return
	if Net.hold or world() == null and is_instance_valid(Loading.now) and not Loading.now.leaving: say("A garden is already on its way", "warn"); return
	if not _out_of_it(): return
	if m.menu == null: Net.failed.emit("")
	f.call(m.menu)
static func _map(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): say("Usage:  map <number> [crew]"); return
	if not args[0].is_valid_int() or args[0].length() > 9 or args[0].to_int() < 0: say("map load failed: %s not found or invalid" % args[0].left(80), "warn"); return
	var crew := 1 if args.size() > 1 and args[1].to_int() > 0 else 0
	_go("map", func(m): m.o.crew = crew; m.o.open = crew > 0; m._host({seed = args[0].to_int(), crew = crew, name = "Expedition", rules = m.o.rules}))
static func _maps() -> void:
	var w := world(); if w: say("%d   this garden" % w.terrain.seed)
	say("Every number up to 999999999 is a garden")
static func _load(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): say("Usage:  load <savename>"); return
	var n := " ".join(args); var l := Saves.list().filter(func(s): return s.title.to_lower() == n.to_lower()); if l.is_empty(): say("Can't load '%s', file missing!" % n.left(80), "warn"); return
	_go("continue", func(m): m._host({save = l[0].name}))
static func _saves() -> void:
	var l := Saves.list(); for s in l: say("%s   %s" % [s.title, Saves.when(s.at)])
	if l.is_empty(): say("No expeditions yet")
static func _disconnect() -> void:
	if Net.dedicated: _kill(); return
	if world() == null and Net.reached == Net.AWAY and Net.sim == null: say("Not connected"); return
	if _main() == null: say("Can't \"disconnect\" from here", "warn"); return
	if _out_of_it(): Net.failed.emit("")
static func _kill() -> void:
	if Net.sim == null: say(LOST % "killserver" if world() == null else "You are not the host", "warn")
	elif Net.dedicated: _quit()
	else: _disconnect()
static func _quit() -> void: if _out_of_it(): con.get_tree().quit()
static func _connect(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): say("Usage:  connect <server>"); return
	if Invite.parse(args[0], Net.PORT).is_empty(): say("That address does not look right", "warn"); return   # before the world is left for nothing
	_go("connect", _call.bind(args[0]))
static func _call(m: Node, a: String) -> void: say("Connecting to %s..." % a); m._join(a); if Net.reached == Net.AWAY: say(m.note.text, "warn")
static func _retry() -> void:
	var a: String = Net._joined if Net._joined != "" else Settings.profile.last_ip; if a == "": say("Can't retry, no previous connection", "warn"); return
	_go("retry", _call.bind(a))
## Milliseconds there and back, or -1.
static func trip(id: int) -> int:
	var p := con.multiplayer.multiplayer_peer as ENetMultiplayerPeer; if p == null or not id in con.multiplayer.get_peers(): return -1
	return int(p.get_peer(id).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
static func _ping() -> void:
	if Net.sim == null and world() == null: say(LOST % "ping", "warn"); return
	if Net.sim == null: say("%d ms : %s" % [maxi(0, trip(1)), Settings.profile.name]); return
	say("Client ping times:"); for id in Net.sim.players: say("%4d ms : %s" % [maxi(0, trip(id)), Net.sim.players[id].name])
static func _pause(what: String, x: bool) -> void:
	var w := world(); if w == null or w.hud == null: say(LOST % what, "warn")
	elif Net.online or Net.sim == null: say("Only alone can time stand still", "warn")
	elif w.hud.frozen != x: w.hud.waits = false; w.hud._freeze(x); say("Paused" if x else "Unpaused")

# ---------------------------------------------------------------- views
## Sounds whose files still have an old name.
const SOUNDS := {ass = "donkey", thopter = "wheel_of_eyes", worm_roar = "serpent_roar", wormsign = "serpent_sign", drum = "rams_horn", harpoon = "great_bow", shield = "halo", step_sand = "step_grass", catapult = "palm_catapult"}
## Of the feature `dev`: [help, flags].
const HERE := {noclip = ["Toggle. Player becomes non-solid and flies.", Cvars.CHEAT], setpos = ["Move player to specified origin (must have sv_cheats).", Cvars.CHEAT], setang = ["Snap player eyes to specified pitch yaw <roll:optional> (must have sv_cheats).", Cvars.CHEAT], getpos = ["Dump position and angles to the console.", 0],
	thirdperson = ["Switch to thirdperson camera.", 0], firstperson = ["Switch to firstperson camera.", 0], stats = ["Show performance.", 0], screenshot = ["Take a picture of the screen.", 0],
	fadein = ["fadein [time r g b]: Fades the screen in from black or from the specified color over the given number of seconds.", Cvars.CHEAT], fadeout = ["fadeout [time r g b]: Fades the screen to black or to the specified color over the given number of seconds.", Cvars.CHEAT], shake = ["Shake the screen.", Cvars.CHEAT]}
const DRAWS := ["off", "unshaded", "lighting", "overdraw", "normals", "shadow_atlas", "ambient_occlusion", "bounce_light"]
const DRAW_AS := [Viewport.DEBUG_DRAW_DISABLED, Viewport.DEBUG_DRAW_UNSHADED, Viewport.DEBUG_DRAW_LIGHTING, Viewport.DEBUG_DRAW_OVERDRAW, Viewport.DEBUG_DRAW_NORMAL_BUFFER, Viewport.DEBUG_DRAW_DIRECTIONAL_SHADOW_ATLAS, Viewport.DEBUG_DRAW_SSAO, Viewport.DEBUG_DRAW_SSIL]
static func _views() -> void:
	for n: String in HERE: c.add_cmd(n, _there.bind(n), HERE[n][0], HERE[n][1])
	c.add_var("cam_idealdist", "4.4", "Metres from the camera to you in third person.", 0, {low = 2.2, high = 60.0, read = func(): var w := world(); return str(snappedf(w.player.dist, 0.01)) if w else "4.4", write = func(x): var w := world(); if w: w.player.dist = x.to_float()})
	c.add_var("cl_drawhud", "1", "Enable the rendering of the hud.", 0, {options = ["0", "1"], read = func(): var w := world(); return str(int(w.hud == null or w.hud.root.visible)) if w else "1", write = func(x): var w := world(); if w and w.hud: w.hud.root.visible = x == "1"})
	c.add_var("cl_showpos", "0", "Draw current position at top of screen.", 0, {options = ["0", "1"]}); c.add_var("cl_showfps", "0", "Draw fps meter at top of screen (1 = fps, 2 = smooth fps).", 0, {low = 0, high = 2})
	c.add_var("net_graph", "0", "Frame times. 2 also the line to the others, 3 also the host's own work.", 0, {low = 0, high = 3}); c.add_var("host_speeds", "0", "Show main loop execution times.", 0, {options = ["0", "1"]})
	c.add_var("ent_text", "0", "Name, id, health and state: 1 of what you look at, 2 of everything near.", Cvars.CHEAT, {low = 0, high = 2}); c.add_var("mat_debugdraw", "off", "What the picture shows instead of itself.", Cvars.CHEAT, {options = DRAWS, changed = func(_v, _o): draw_as()}); c.add_var("r_drawviewmodel", "1", "Your own hands in first person.", Cvars.CHEAT, {options = ["0", "1"]})
	c.add_cmd("play", _play, "Play a sound.", 0, func(a): return sounds().keys() if a.size() == 1 else []); c.add_cmd("stopsound", func(_a, _r): for p in Sfx.pool + Sfx.flat: p.stop(), "Stop all sounds.")
	c.add_cmd("soundlist", func(_a, _r): var l := sounds().keys(); l.sort(); say("\n".join(l)); say("%d sounds" % l.size()), "List all known sounds.")
static func _there(args: PackedStringArray, raw: String, n: String) -> void:
	var f := _dev()
	if n == "screenshot" and f == null: _picture()
	elif n == "stats": c.run("toggle cl_stats")
	elif f == null or Net.hold: say(LOST % n, "warn")   # behind the loading picture nobody stands anywhere yet
	elif f.does(n, args, raw) and HERE[n][1] & Cvars.CHEAT: did(n)
static func draw_as() -> void:
	var x: int = DRAW_AS[maxi(0, DRAWS.find(c.text("mat_debugdraw")))]; for vp: Viewport in [con.get_viewport(), Settings.scene]: if vp: vp.debug_draw = x
static func sounds() -> Dictionary:
	var r := {}; for n in Sfx.bank: r[SOUNDS.get(n, n)] = n
	return r
static func _play(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): say("Usage:  play <sound>"); return
	var l := sounds(); var n := args[0].to_lower(); if l.has(n): Sfx.play(l[n])
	elif not Sfx.muted: say("Failed to load sound \"%s\", file probably missing" % args[0].left(80), "warn")
## In the menu nothing moves that a pause could spoil.
static func _picture() -> void:
	var i := con.get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null; if i == null: say("There is no picture", "warn"); return
	DirAccess.make_dir_recursive_absolute("user://shots"); var p := "user://shots/%d.png" % Time.get_unix_time_from_system(); if i.save_png(p) == OK: say("Wrote " + ProjectSettings.globalize_path(p))
	else: say("Couldn't write " + ProjectSettings.globalize_path(p), "bad")
