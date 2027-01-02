class_name Cvars
extends RefCounted
## The language of the console: variables, commands, aliases and the lines that use them, as in Source. Knows nothing of the game.
##
## A command gets `run(args, raw)`: args without the name of the command, raw the same as it was typed, with its quotes. `complete(args)` gets the
## words so far, the last one unfinished or "", and gives everything that can stand in its place: what does not begin like it is left out here.
## `run` inside a command, as `exec` does it, comes after that command has returned and before the rest of the line. So nothing calls itself.

enum {CHEAT = 1, SERVER = 2, ARCHIVE = 4, NOTIFY = 8, ADMIN = 16, PROTECTED = 32, HIDDEN = 64}
const _FLAGS := {CHEAT: "cheat", SERVER: "server", ARCHIVE: "archive", NOTIFY: "notify", ADMIN: "admin", PROTECTED: "protected", HIDDEN: "hidden"}
const _MASK := "***PROTECTED***"
const DEEP := 100                      ## texts that call each other within one frame
const MANY := 20000                    ## commands that come out of aliases and files within one frame: a few short aliases can make millions
const HELD := 256                      ## texts that wait at the same time
const LINE := 4096                     ## nothing is completed in a longer one
static var _words := RegEx.create_from_string("\"([^\"\\n]*+)\"?|//[^\\n]*+|[;\\n]|(?:[^\\s\";/]|/(?!/))++")
static var _apart := RegEx.create_from_string("[\\x{0}-/:-@\\[-`{-\\x{BF}\\x{2000}-\\x{206F}\\x{3000}-\\x{3003}]++")   ## letters of every tongue stay: people have names
class Var:
	var name := ""; var def := ""; var flags := 0; var help := ""; var low := NAN; var high := NAN; var options: Array = []
	var changed := Callable(); var read := Callable(); var write := Callable(); var number := false
	var value := "":
		get: return Cvars._tidy(self, str(read.call())) if read.is_valid() else value
class Cmd:
	var name := ""; var help := ""; var flags := 0; var run := Callable(); var complete := Callable()
var vars := {}; var cmds := {}; var aliases := {}   ## by name in small letters. An alias is its text
var out: Callable = func(_text: String, _kind := ""): pass
var cheats: Callable = func() -> bool: return false
var remote: Callable = func(_name: String, _args: PackedStringArray): pass
var _names := PackedStringArray()      # sorted, without the hidden ones. Empty: to be made again
var _stack := []                       # texts at work, the innermost last: [rows, next row, how deep]
var _late := []                        # texts that wait: [rows, next row, frames]
var _new := []; var _hold := 0; var _busy := false; var _spent := 0

# methods and no lambdas: a lambda that knows `self` would keep this alive for ever
func _init() -> void:
	add_cmd("alias", _alias, "Alias a command.", 0, _these_aliases); add_cmd("unalias", _unalias, "Remove an alias.", 0, _these_aliases); add_cmd("echo", _echo, "Echo text to console."); add_cmd("wait", _wait, "Hold the rest of this line for a number of frames.")
	add_cmd("help", _help, "Find help about a convar/concommand.", 0, _these_names); add_cmd("find", _find, "Find convars/concommands with the specified string in their name/help text."); add_cmd("cvarlist", _cvarlist, "Show the list of convars."); add_cmd("cmdlist", _cmdlist, "Show the list of concommands."); add_cmd("differences", _differences, "Show all convars which are not at their default values.")
	add_cmd("toggle", _toggle, "Toggles a convar on or off, or cycles through a set of values.", 0, _these_vars); add_cmd("incrementvar", _increment, "Increment specified convar value.", 0, _these_vars); add_cmd("multvar", _multiply, "Multiply specified convar value.", 0, _these_vars); add_cmd("reset", _reset, "Set a convar to its default value.", 0, _these_vars)

func add_var(name: String, def: String, help := "", flags := 0, o := {}) -> Var:
	var v := Var.new(); v.name = name; v.help = help; v.flags = flags; for k in o: v.set(k, o[k])
	v.options = v.options.map(func(q): return str(q)); v.number = v.options.is_empty() and (def.is_valid_float() or not is_nan(v.low) or not is_nan(v.high))
	v.def = _tidy(v, def); v.value = v.def; vars[name.to_lower()] = v; _names.clear(); return v
func add_cmd(name: String, run_: Callable, help := "", flags := 0, complete_ := Callable()) -> Cmd:
	var d := Cmd.new(); d.name = name; d.run = run_; d.help = help; d.flags = flags; d.complete = complete_; cmds[name.to_lower()] = d; _names.clear(); return d

# ---------------------------------------------------------------- values
static func _tidy(v: Var, s: String) -> String: return _number(s.to_float()) if v.number else s
## As Source prints them: at most six places, and no zeros at the end.
static func _number(x: float) -> String:
	if not is_finite(x): return "0"
	if x == roundf(x) and absf(x) < 1e15: return str(int(x))
	var s := "%.6f" % x; s = s.rstrip("0").trim_suffix("."); return "0" if s == "-0" else s
## What a variable makes of a word. One that is none of its options comes back as it is.
static func fit_value(v: Var, s: String) -> String:
	if v.options:
		for q: String in v.options: if q.to_lower() == s.to_lower(): return q
		return v.options[s.to_int()] if s.length() < 10 and s.is_valid_int() and s.to_int() >= 0 and s.to_int() < v.options.size() else s
	if not v.number: return s
	var x := s.to_float(); if is_nan(x): x = 0.0
	if not is_nan(v.high): x = minf(x, v.high)
	if not is_nan(v.low): x = maxf(x, v.low)
	return _number(x)
func _put(v: Var, to: String, loud := true) -> void:
	var old := v.value; if to == old: return
	v.value = to; if v.write.is_valid(): v.write.call(to)
	if v.value == old: return   # whoever keeps it would not have it
	if loud and v.flags & NOTIFY: out.call(("Server cvar '%s' changed to %s" if v.flags & SERVER else "'%s' changed to %s") % [v.name, _shown(v)], "")
	if v.changed.is_valid(): v.changed.call(v, old)
## Somebody here wants it: false when it may not be.
func _ask(v: Var, s: String) -> bool:
	if v.flags & CHEAT and not cheats.call(): out.call("Can't use cheat cvar %s in multiplayer, unless the server has sv_cheats set to 1." % v.name, "warn"); return false
	var to := fit_value(v, s); if v.options and to not in v.options: out.call("\"%s\" can be: %s" % [v.name, ", ".join(v.options)], "warn"); return false
	if v.flags & SERVER: remote.call(v.name, PackedStringArray([to]))
	else: _put(v, to)
	return true
func tell(name: String, value: String) -> void: var v: Var = vars.get(name.to_lower()); if v: _put(v, fit_value(v, value))
## Here only and without a word: for a world that was left, and for cheats that are over.
func reset(flag: int) -> void: for v: Var in vars.values(): if v.flags & flag: _put(v, v.def, false)
## An option counts as its place in the list, so that `on` is false for the first of "off", "low", "high".
func num(name: String) -> float: var v: Var = vars.get(name.to_lower()); return _num(v) if v else 0.0
static func _num(v: Var) -> float: var s := v.value; return float(v.options.find(s)) if s in v.options and not s.is_valid_float() else s.to_float()
func on(name: String) -> bool: return num(name) != 0.0
func text(name: String) -> String: var v: Var = vars.get(name.to_lower()); return v.value if v else ""
static func _shown(v: Var) -> String: var s := v.value; return _MASK if v.flags & PROTECTED and s != "" else s

# ---------------------------------------------------------------- lines
static func _word(m: RegExMatch) -> String: var s := m.get_string(); return m.get_string(1) if s.begins_with("\"") else s
## [words, everything behind the first one as it was typed] for each command. A quote ends with its line, closed or not.
static func _parse(line: String) -> Array:
	var rows := []; var args := PackedStringArray(); var from := 0; var end := 0
	for m in _words.search_all(line):
		var s := m.get_string()
		if s == ";" or s == "\n":
			if args: rows.append([args, line.substr(from, end - from).strip_edges()]); args = PackedStringArray()
		elif not s.begins_with("//"):
			end = m.get_end(); if args.is_empty(): from = end
			args.append(_word(m))
	if args: rows.append([args, line.substr(from, end - from).strip_edges()])
	return rows
static func split(line: String) -> Array: return _parse(line).map(func(r): return r[0])
## Source knows no way to write a quote inside quotes, so it becomes a single one.
static func quote(s: String) -> String: return "\"%s\"" % s.replace("\"", "'").replace("\r", "").replace("\n", " ")
static func _spell(s: String) -> String:
	if s.is_valid_ascii_identifier(): return s
	var r := _parse(s); return s if r.size() == 1 and r[0][0].size() == 1 and r[0][0][0] == s else quote(s)

func run(line: String) -> void:
	var rows := _parse(line); if _busy: _new.append(rows); return
	_spent = 0; _stack.append([rows, 0, 0]); _work()
func frame() -> void:
	if _late.is_empty() or _busy: return
	for t in _late: t[2] -= 1
	var due := _late.filter(func(t): return t[2] <= 0); if due.is_empty(): return
	_late = _late.filter(func(t): return t[2] > 0); due.reverse(); for t in due: _stack.append([t[0], t[1], 0])
	_spent = 0; _work()
func _work() -> void:
	_busy = true
	while _stack:
		var t: Array = _stack.back(); if t[1] >= t[0].size(): _stack.pop_back(); continue
		var row: Array = t[0][t[1]]; t[1] += 1; _new = []; _hold = 0; if t[2] > 0: _spent += 1
		_do(row[0], row[1])
		if _hold > 0:
			_stack.pop_back(); if t[1] < t[0].size(): _late.append([t[0], t[1], _hold])
			if _late.size() > HELD: out.call("Too many lines are waiting, all of them dropped.", "bad"); _late.clear(); _stack.clear()
		elif _new and (t[2] >= DEEP or _spent > MANY): out.call("Endless loop, stopped at: %s" % row[0][0].left(80), "bad"); _stack.clear()
		else: _new.reverse(); for r in _new: _stack.append([r, 0, t[2] + 1])
	_new = []; _busy = false
func _do(args: PackedStringArray, raw: String) -> void:
	var name := args[0].to_lower(); var rest := args.slice(1); if name == "": return
	if aliases.has(name): _new.append(_parse(aliases[name]))   # before the commands, as in Source: that is how one is replaced
	elif cmds.has(name):
		var d: Cmd = cmds[name]
		if d.flags & CHEAT and not cheats.call(): out.call("Can't use cheat command %s in multiplayer, unless the server has sv_cheats set to 1." % d.name, "warn")
		elif d.flags & SERVER: remote.call(d.name, rest)
		elif d.run.is_valid(): d.run.call(rest, raw)
	elif vars.has(name):
		if rest.is_empty(): describe(name)
		else: _ask(vars[name], rest[0] if rest.size() == 1 else raw.replace("\"", ""))   # a name of several words needs no quotes
	elif not (name.begins_with("-") and (aliases.has("+" + name.substr(1)) or cmds.has("+" + name.substr(1)))): out.call("Unknown command: %s" % args[0].left(80), "warn")   # a key that goes up may find nothing to end

# ---------------------------------------------------------------- what can be read
func describe(name: String) -> void:
	var v: Var = vars.get(name.to_lower()); var d: Cmd = cmds.get(name.to_lower()); if v == null and d == null: out.call("Unknown command: %s" % name.left(80), "warn"); return
	out.call(_line(v) if d == null else "\"%s\"" % d.name, ""); var f := _flags(v.flags if d == null else d.flags); if f: out.call(" " + f, "")
	var h := v.help if d == null else d.help; if h: out.call(" - " + h, "")
static func _line(v: Var) -> String:
	var s := "\"%s\" = \"%s\"" % [v.name, _shown(v)]; if v.value != v.def and not v.flags & PROTECTED: s += " ( def. \"%s\" )" % v.def
	if not is_nan(v.low): s += " min. " + _number(v.low)
	if not is_nan(v.high): s += " max. " + _number(v.high)
	return s + (" ( %s )" % ", ".join(v.options) if v.options else "")
static func _flags(flags: int) -> String: return " ".join(_FLAGS.keys().filter(func(f): return flags & f).map(func(f): return _FLAGS[f]))
func _sorted() -> PackedStringArray:
	if _names.is_empty():
		for t: Dictionary in [cmds, vars]: for k: String in t: if not t[k].flags & HIDDEN and (is_same(t, cmds) or not cmds.has(k)): _names.append(k)
		_names.sort()
	return _names
func _all(of: Dictionary) -> Array: return Array(_sorted()).filter(func(k): return of.has(k))
func _find(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): out.call("Usage:  find <string>", ""); return
	var s := " ".join(args).to_lower(); for k in _sorted(): if s in k or s in (cmds[k] if cmds.has(k) else vars[k]).help.to_lower(): describe(k)
func _help(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): out.call("Usage:  help <cvarname>", "")
	elif cmds.has(args[0].to_lower()) or vars.has(args[0].to_lower()): describe(args[0])
	else: out.call("help:  no cvar or command named %s" % args[0].left(80), "warn")
func _cvarlist(args: PackedStringArray, _raw: String) -> void: _list("cvar list", "convars", vars, args)
func _cmdlist(args: PackedStringArray, _raw: String) -> void: _list("cmd list", "concommands", cmds, args)
func _list(title: String, what: String, of: Dictionary, args: PackedStringArray) -> void:
	var s := args[0].to_lower() if args else ""; var l := _all(of).filter(func(k): return k.begins_with(s)); out.call(title, ""); out.call("--------------", "")
	for k in l: out.call("\t: ".join([of[k].name] + ([_shown(vars[k])] if is_same(of, vars) else []) + [_flags(of[k].flags), of[k].help]), "")
	out.call("--------------", ""); out.call("%d %s for [%s]" % [l.size(), what, args[0]] if s else "%d total %s" % [l.size(), what], "")
func _differences(_args: PackedStringArray, _raw: String) -> void: for k in _all(vars): if vars[k].value != vars[k].def: out.call(_line(vars[k]), "")

# ---------------------------------------------------------------- the entry line
## Rows [what the line becomes, the value a variable has]. Without a space at the end, and only for the last command of the line.
func complete(line: String) -> Array:
	if line.length() > LINE: return []
	var args := PackedStringArray(); var at := 0; var end := 0
	for m in _words.search_all(line):
		var s := m.get_string(); if s.begins_with("//"): return []
		if s == ";" or s == "\n": args.clear()
		else: args.append(_word(m)); at = m.get_start(); end = m.get_end()
	if args.is_empty(): return []
	if end < line.length(): args.append(""); at = line.length()
	var head := line.left(at); var word := args[-1].to_lower(); if args.size() == 1: return _begin(head, word)
	var name := args[0].to_lower(); var l := []; if aliases.has(name): return []
	if cmds.has(name): l = Array(cmds[name].complete.call(args.slice(1))) if cmds[name].complete.is_valid() else []; l = l.map(func(q): return str(q)); l.sort()
	elif vars.has(name) and args.size() == 2: l = vars[name].options   # these keep their order: low, medium, high
	var rows := []; for q: String in l: if q.to_lower().begins_with(word): rows.append([head + _spell(q), ""])
	return rows
func _begin(head: String, word: String) -> Array:
	var l := _from(word); var had := l.size(); var rows := []; for k: String in aliases: if k.begins_with(word) and not (k in l): l.append(k)
	if l.size() > had: l.sort()
	for k in l:
		if aliases.has(k): rows.append([head + _spell(k), ""])
		elif cmds.has(k): rows.append([head + cmds[k].name, ""])
		else: var v: Var = vars[k]; rows.append([head + v.name, "" if v.flags & PROTECTED else v.value])
	return rows
## Every name that begins so, sorted.
func _from(word: String) -> PackedStringArray:
	var l := _sorted(); var i := l.bsearch(word); var n := i; while n < l.size() and l[n].begins_with(word): n += 1
	return l.slice(i, n)
func _these_names(args: PackedStringArray) -> Array: return Array(_from(args[0].to_lower())) if args.size() == 1 else []
func _these_vars(args: PackedStringArray) -> Array: return Array(_from(args[0].to_lower())).filter(func(k): return vars.has(k)) if args.size() == 1 else Array(vars[args[0].to_lower()].options) if vars.has(args[0].to_lower()) else []
func _these_aliases(args: PackedStringArray) -> Array: return aliases.keys() if args.size() == 1 else []

# ---------------------------------------------------------------- its own commands
func _alias(args: PackedStringArray, raw: String) -> void:
	if args.is_empty():
		out.call("Current alias commands:", ""); var l := aliases.keys(); l.sort()
		for k in l: out.call("%s : %s" % [k, aliases[k]], "")
		return
	var name := args[0].to_lower(); if name == "": out.call("Usage:  alias <name> <commands>", ""); return
	if args.size() == 1 and aliases.has(name): out.call("%s : %s" % [name, aliases[name]], ""); return   # Source would empty it. To do that: alias name ""
	# without quotes around the whole of it the quotes inside still count
	var body := raw.substr(_words.search(raw).get_end()).strip_edges(); aliases[name] = " ".join(args.slice(1)) if body.begins_with("\"") else body
func _unalias(args: PackedStringArray, _raw: String) -> void:
	if args.is_empty(): out.call("Usage:  unalias <name>", "")
	elif not aliases.erase(args[0].to_lower()): out.call("unalias:  no alias named %s" % args[0].left(80), "warn")
func _echo(args: PackedStringArray, _raw: String) -> void: out.call(" ".join(args), "")
func _wait(args: PackedStringArray, _raw: String) -> void: _hold = int(clampf(args[0].to_float(), 0.0, 1e6)) if args else 1
## The variable a command is about, or null and why.
func _of(args: PackedStringArray, few: int, most: int, usage: String) -> Var:
	if args.size() < few or args.size() > most: out.call("Usage:  " + usage, ""); return null
	var v: Var = vars.get(args[0].to_lower()); if v == null: out.call("cvar \"%s\" not found" % args[0].left(80), "warn")
	return v
func _toggle(args: PackedStringArray, _raw: String) -> void:
	var v := _of(args, 1, MANY, "toggle <cvarname> [value1] [value2] [value3]..."); if v == null: return
	var l: Array = Array(args.slice(1)) if args.size() > 1 else v.options; if l.is_empty(): _ask(v, "0" if _num(v) != 0.0 else "1"); return
	_ask(v, l[(l.map(func(q): return fit_value(v, q)).find(v.value) + 1) % l.size()])
func _increment(args: PackedStringArray, _raw: String) -> void:
	var v := _of(args, 4, 4, "incrementvar varName minValue maxValue delta"); if v == null: return
	var low := args[1].to_float(); var high := args[2].to_float(); var x := _num(v) + args[3].to_float(); _step(v, low if x > high else high if x < low else x)
func _multiply(args: PackedStringArray, _raw: String) -> void:
	var v := _of(args, 4, 4, "multvar varName minValue maxValue factor"); if v == null: return
	_step(v, maxf(minf(_num(v) * args[3].to_float(), args[2].to_float()), args[1].to_float()))
func _step(v: Var, x: float) -> void: var s := _number(x); if _ask(v, s): out.call("%s = %s" % [v.name, _MASK if v.flags & PROTECTED else fit_value(v, s)], "dev")
func _reset(args: PackedStringArray, _raw: String) -> void: var v := _of(args, 1, 1, "reset <cvarname>"); if v: _ask(v, v.def)

# ---------------------------------------------------------------- names
## "Ram's horn" -> "rams_horn": how a thing is called in the console, made from the name on screen.
static func slug(name: String) -> String: return _apart.sub(name.to_lower().replace("'", "").replace("’", ""), "_", true).trim_prefix("_").trim_suffix("_")
static func pick(table: Dictionary, word: String) -> String:
	var low := word.strip_edges().to_lower(); if low == "": return ""
	for k in table: if str(k).to_lower() == low: return str(k)
	var s := slug(low); var same := []; var like := []; if s == "": return ""
	for k in table:
		var d: Variant = table[k]; var q := slug(str(d.get("name", k) if d is Dictionary else d))
		if q == s: same.append(str(k))
		elif q.begins_with(s): like.append(str(k))
	var l := same if same else like; return l[0] if l.size() == 1 else ""
