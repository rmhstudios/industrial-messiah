extends Node
## The console: its log, its window and its keys. What the commands do is in ConCommands and in the part `dev`, the window in
## scripts/client/con_view.gd. A server has it too, there the log goes to the standard output.

signal printed(text: String, kind: String)
const KEEP := 2000; const PAST := 64; const WIDE := 2000   ## rows of log, lines remembered over starts, letters in a row
const FILE := "user://console.cfg"
@warning_ignore("shadowed_global_identifier")
var c := Cvars.new(); var w: World; var log: Array = []
var total := 0          ## rows there have been. `log` has the last of them
var past: Array = []    ## what was typed, the last at the end
var place := Rect2()    ## of the window, as somebody left it. Empty: nobody has moved it
var deaf := false       ## no key opens it: there is no picture, or a film is made
var view: CanvasLayer; var _ears := Ears.new(); var _film := false; var dirty := false; var bound := {}   ## bound: keys a bind has answered, which hears of their end wherever they are let go

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; c.out = say; var a := OS.get_cmdline_user_args(); _film = a.has("--trailer"); deaf = DisplayServer.get_name() == "headless" or _film or a.has("--server")
	_commands(); ConCommands.add(self); _mic.con = self; OS.add_logger(_mic); Pad.changed.connect(func(): if Pad.on: close())
	_ears.con = self; get_tree().root.add_child.call_deferred(_ears); if not Settings.temp: _recall(FILE)
	if not deaf: _make.call_deferred(true)
func _exit_tree() -> void: OS.remove_logger(_mic); _store(); if _file: _file.close()

# ---------------------------------------------------------------- the log
var _mic := Mic.new(); var _lock := Mutex.new(); var _far: Array = []; var _busy := false; var _dev := false; var _file: FileAccess; var _late := false
## Hears what the engine and all scripts write, on whatever thread that happens. It only puts it aside: `_process` takes it from there.
class Mic extends Logger:
	var con
	func _log_message(t: String, bad: bool) -> void: con._hear(t, "bad" if bad else "dev")
	func _log_error(_f: String, file: String, line: int, code: String, why: String, _e: bool, type: int, s: Array) -> void:
		for q: ScriptBacktrace in s: if q.get_frame_count() > 0: file = q.get_frame_file(0); line = q.get_frame_line(0); break   # the script that asked for it says more than the place in the engine
		con._hear("%s   %s:%d" % [why if why != "" else code, file.trim_prefix("res://"), line], "warn" if type == ERROR_TYPE_WARNING else "bad")
## What this machine writes while a row is on its way must not become a row, or one error would call the next without end.
func _hear(t: String, kind: String) -> void:
	if kind == "dev" and not _dev or _busy and _here(): return
	_aside([t, kind, true])
func _aside(q: Array) -> void:
	_lock.lock(); if _far.size() < KEEP: _far.append(q)
	_lock.unlock()
static func _here() -> bool: return OS.get_thread_caller_id() == OS.get_main_thread_id()
## One text, from any thread. kind: "", "echo", "warn", "bad", "good", or "dev", which only counts with `developer 1`.
func say(text: String, kind := "") -> void:
	if kind == "dev" and not _dev: return
	if _here(): _put(text, kind, false)
	else: _aside([text, kind, false])
## out: the standard output has it already.
func _put(text: String, kind: String, out: bool) -> void:
	if _busy: return
	_busy = true
	for l: String in text.trim_suffix("\n").replace("\r", "").split("\n"):
		if kind != "echo" and _filtered(l): continue
		if l.length() > WIDE: l = l.left(WIDE) + "…"
		if kind == "": l = _secret(1).sub(l, "$1$2 ***", true)
		log.append([l, kind]); total += 1; if log.size() > KEEP: log.pop_front()
		if Net.dedicated and not out: print(l)
		if _file: _file.store_line(l); _late = true
		printed.emit(l, kind)
	_busy = false
func _filtered(l: String) -> bool:
	if not c.on("con_filter_enable"): return false
	var only := c.text("con_filter_text"); var no := c.text("con_filter_text_out"); return only != "" and l.findn(only) < 0 or no != "" and l.findn(no) >= 0
func wipe() -> void: log.clear(); if view: view.wipe()

func _process(dt: float) -> void:
	_busy = false; _lock.lock(); var some := _far.slice(0, 400); _far = _far.slice(400); _lock.unlock(); for q in some: _put(q[0], q[1], q[2])
	if _late: _late = false; if _file: _file.flush()
	c.frame(); ConCommands.frame(self, dt); if shown() and not may(): close()

# ---------------------------------------------------------------- lines
var _veiled := {}   ## lines of `past` that stay in here
func run(line: String) -> void:
	var l := line.strip_edges(); if l == "": return
	var h := hide(l); if h != l: _veiled[l] = true
	say("] " + h, "echo"); if past.is_empty() or past[-1] != l: past.append(l); dirty = true; if past.size() > KEEP: past.pop_front()
	c.run(l)
## What follows the name of a PROTECTED variable or command is never shown or written down, wherever in a line it stands: behind a `;`, in an alias, in a bind.
func hide(l: String) -> String: return _secret(0).sub(l, "$1 ***", true)
var _re := [null, null]; var _known := -1
## 0: for a line that is typed. 1: for a row that comes out, where the name counts only as the beginning of a command, as `alias x` lists it.
func _secret(which: int) -> RegEx:
	if _known != c.vars.size() + c.cmds.size():
		_known = c.vars.size() + c.cmds.size(); var names := []; for t: Dictionary in [c.vars, c.cmds]: for k: String in t: if t[k].flags & Cvars.PROTECTED: names.append(k)
		var at := "(%s)(?!\\w)\"?+\\s*+(?![=:*])(?:\"[^\"\\n]*\"?|[^;\"\\n])+" % ("|".join(names) if names else "(?!)"); _re = [RegEx.create_from_string("(?i)(?<!\\w)" + at), RegEx.create_from_string("(?i)((?:[;\"]|: |rcon )\\s*)" + at)]
	return _re[which]
func _store(to := FILE) -> void:
	if to == FILE and (Settings.temp or not dirty): return
	var f := ConfigFile.new(); f.set_value("console", "place", place); f.set_value("console", "past", past.filter(func(l): return not _veiled.has(l)).slice(-PAST)); Saves.put(to, f.encode_to_text()); dirty = false
func _recall(from: String) -> void:
	var f := ConfigFile.new(); if not FileAccess.file_exists(from): return
	var e := f.load(from); if e != OK: Note.warn("CONSOLE", "%s is left out, it cannot be read: %s" % [from.get_file(), error_string(e)]); return
	var r = f.get_value("console", "place", place); if r is Rect2 and r.is_finite(): place = r
	var l = f.get_value("console", "past", []); if l is Array: past = l.filter(func(q): return q is String and q != "").slice(-PAST)

# ---------------------------------------------------------------- the window
## Nobody has it on a server, in the painting's world or in the film.
func may() -> bool: return Settings.v.console and not Net.dedicated and not Net.title and not _film
func shown() -> bool: return view != null and view.up
func typing() -> bool: return shown()
func toggle() -> void:
	if shown(): close()
	else: open()
func _make(warm := false) -> void: if view == null: view = load("res://scripts/client/con_view.gd").new(); view.con = self; add_child(view); if warm: view.warm()
func _playing() -> bool: return is_instance_valid(w) and w.hud != null and w.hud.is_node_ready()
func open() -> void:
	if shown() or not may(): return
	_make(); if Pad.on: Pad.switch_to(false)
	view.rise(); hold(); if is_instance_valid(w): w.player.gamepad.pad_let_go()
	Sfx.play("open")
## While it is up the keys are its own and the pointer is free, whatever closes, opens or arrives below.
func hold() -> void:
	if is_instance_valid(w): w.player.control = false
	if not Pad.free_to_move: Pad.mouse(true)
	if _ears.is_inside_tree() and _ears.get_index() < _ears.get_parent().get_child_count() - 1: _ears.get_parent().move_child(_ears, -1)
func close() -> void:
	if not shown(): return
	view.sink(); Sfx.play("close"); _store()
	if _playing(): w.hud.settle()
	else: Pad.mouse(true)

# ---------------------------------------------------------------- keys
## The key left of 1, whatever is written on it. With Ctrl, Alt or Cmd it belongs to the system.
func its_key(e: InputEvent) -> bool: return e is InputEventKey and e.physical_keycode == KEY_QUOTELEFT and not e.ctrl_pressed and not e.alt_pressed and not e.meta_pressed and not deaf and may()
func _input(e: InputEvent) -> void:
	if its_key(e):
		get_viewport().set_input_as_handled(); if e.pressed and not e.echo: toggle()
	elif typing() or not (e is InputEventKey or e is InputEventMouseButton) or Net.title or _film: return
	elif not e.pressed: let_go(e)
	elif not Pad.typing() and not _writes() and ConCommands.key(self, e): bound[code_of(e)] = true; get_viewport().set_input_as_handled()
func let_go(e: InputEvent) -> void: if bound.erase(code_of(e)) and ConCommands.key(self, e): get_viewport().set_input_as_handled()
static func code_of(e: InputEvent) -> int: return -e.button_index if e is InputEventMouseButton else (e.physical_keycode if e.physical_keycode else e.keycode)
func _writes() -> bool: var f := get_viewport().gui_get_focus_owner(); return f is LineEdit or f is TextEdit
## The last child of the root is asked first. While the console is up that has to be the console, or a vote would take its digits.
class Ears extends Node:
	var con
	func _init() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
	func _input(e: InputEvent) -> void: if con.shown(): con.view.key(e)
	func _shortcut_input(e: InputEvent) -> void: if con.shown() and e is InputEventKey: get_viewport().set_input_as_handled()   # nothing below hears what is left over

# ---------------------------------------------------------------- commands
func _commands() -> void:
	c.add_cmd("clear", func(_a, _r): wipe())
	c.add_cmd("toggleconsole", func(_a, _r): toggle())
	c.add_cmd("showconsole", func(_a, _r): open())
	c.add_cmd("hideconsole", func(_a, _r): close())
	c.add_cmd("condump", func(_a, _r): _dump(), "Write the log to condump000.txt and count up.")
	c.add_cmd("history", func(_a, _r): for i in past.size(): say("%4d  %s" % [i + 1, hide(past[i])]), "List what was typed.")
	c.add_var("con_logfile", "", "Console output also goes to this file.", 0, {changed = func(v, _o): _log_to(v.value)})
	c.add_var("con_filter_enable", "0", "Filters console output based on con_filter_text and con_filter_text_out.", 0, {low = 0, high = 1})
	c.add_var("con_filter_text", "", "Only rows with this text are kept.")
	c.add_var("con_filter_text_out", "", "Rows with this text are left out.")
	c.add_var("developer", "0", "Also show what the engine and the scripts print.", 0, {low = 0, high = 1, changed = func(v, _o): _dev = v.value.to_float() != 0.0})
func _dump() -> void:
	var i := 0; while FileAccess.file_exists("user://condump%03d.txt" % i): i += 1
	var p := "user://condump%03d.txt" % i; var f := FileAccess.open(p, FileAccess.WRITE); if f == null: say("Couldn't write %s: %s" % [ProjectSettings.globalize_path(p), error_string(FileAccess.get_open_error())], "bad"); return
	for q in log: f.store_line(q[0])
	f.close(); say("Console dumped to " + ProjectSettings.globalize_path(p))
## Beside the saves, and never one of them: it always ends in .log or .txt.
func _log_to(name_: String) -> void:
	if _file: _file.close(); _file = null
	if name_.strip_edges() == "": return
	var p := "user://" + name_.get_file().validate_filename(); if not p.get_extension() in ["log", "txt"]: p += ".log"
	if ConCommands.device_name.search(p.get_file().get_basename()): say("\"%s\" is no name for a file" % name_.left(80), "warn"); return   # on Windows that would be a machine, not a file
	_file = FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE); if _file == null: say("Couldn't write %s: %s" % [ProjectSettings.globalize_path(p), error_string(FileAccess.get_open_error())], "bad"); return
	_file.seek_end(); say("Logging to " + ProjectSettings.globalize_path(p))
