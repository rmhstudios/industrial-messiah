class_name Binds
## Which key does what, and where the player has moved it. One table for keyboard and mouse, and for the controller which button stands
## for which of `Pad.MAP`. A key is its place on the keyboard, a physical code, with KEY_MASK_SHIFT, _CTRL or _ALT for two together.
## A mouse button or the wheel is its MouseButton, below the codes of all keys. An action has a first key and may have a second, 0: none.
## Rows of `Pad.EXTRA` are actions too: a feature's key is changeable without a line here. Not called Keys: that is `UI.Keys`.

const FOOT := 1; const SEAT := 2; const ALL := 3   ## where an action counts. Two that count in one place may not share a key
## action: [words on the page, group, where, the key as the game comes]
const ACTIONS := {
	forward = ["Walk forward", "Moving", FOOT, KEY_W], back = ["Walk back", "Moving", FOOT, KEY_S], left = ["Left", "Moving", ALL, KEY_A], right = ["Right", "Moving", ALL, KEY_D],
	run = ["Run", "Moving", FOOT, KEY_SHIFT], jump = ["Jump", "Moving", FOOT, KEY_SPACE], sneak = ["Broken steps, slide, dive", "Moving", FOOT, KEY_C], roll = ["Dash", "Moving", FOOT, KEY_CTRL], kneel = ["Kneel", "Moving", ALL, KEY_ALT],
	hit = ["Strike, dig, place", "Hands", ALL, MOUSE_BUTTON_LEFT], guard = ["Guard, stop building", "Hands", ALL, MOUSE_BUTTON_RIGHT], use = ["Use, get in and out", "Hands", ALL, KEY_E], sword = ["Sword", "Hands", FOOT, KEY_1], tool = ["Tool", "Hands", FOOT, KEY_2], hands = ["Empty hands", "Hands", FOOT, KEY_3], swap = ["Next in hand, next tier", "Hands", FOOT, KEY_Q], shield = ["Halo", "Hands", ALL, KEY_G], plant = ["Ram's horn", "Hands", FOOT, KEY_H],
	remove = ["Take down", "Building", FOOT, KEY_X], trowel = ["Trowel", "Building", FOOT, KEY_MASK_SHIFT | KEY_X], turn = ["Turn", "Building", FOOT, KEY_R], turn_back = ["Turn back", "Building", FOOT, KEY_MASK_SHIFT | KEY_R], copy = ["Take one like it", "Building", FOOT, MOUSE_BUTTON_MIDDLE],
	throttle = ["Go", "Vehicles and mounts", SEAT, KEY_W], rein = ["Slow down, back", "Vehicles and mounts", SEAT, KEY_S], climb = ["Climb, beat the wings", "Vehicles and mounts", SEAT, KEY_SPACE], descend = ["Descend, stoop", "Vehicles and mounts", SEAT, KEY_CTRL], auto = ["Autopilot, orders", "Vehicles and mounts", ALL, KEY_F], lifter = ["Call the cherub", "Vehicles and mounts", ALL, KEY_L],
	build = ["Build", "Windows", ALL, KEY_B], research = ["Research", "Windows", ALL, KEY_T], market = ["Market", "Windows", ALL, KEY_P], audience = ["Receive a house", "Windows", ALL, KEY_F5], map = ["Map", "Windows", ALL, KEY_M], map_in = ["Map: closer", "Windows", ALL, KEY_EQUAL], map_out = ["Map: farther", "Windows", ALL, KEY_MINUS], map_turn = ["Map: turn with you", "Windows", ALL, KEY_0], stores = ["Stores", "Windows", ALL, KEY_I], deeds = ["Deeds", "Windows", ALL, KEY_J], tidings = ["News", "Windows", ALL, KEY_F3], recipes = ["Recipes", "Windows", ALL, KEY_F2], find = ["Search", "Windows", ALL, KEY_SLASH],
	chat = ["Write to the crew", "Crew", ALL, KEY_ENTER], talk = ["Talk", "Crew", ALL, KEY_N], tongue = ["Tongue of angels", "Crew", ALL, KEY_K],
	view = ["First or third person", "Screen", ALL, KEY_V], closer = ["Camera closer", "Screen", ALL, MOUSE_BUTTON_WHEEL_UP], farther = ["Camera farther", "Screen", ALL, MOUSE_BUTTON_WHEEL_DOWN], overview = ["Look from above", "Screen", ALL, KEY_TAB], bare = ["Hide the screen", "Screen", ALL, KEY_F1], picture = ["Save a picture", "Screen", ALL, KEY_F12],
}
## Where these came until 0.6.0. Whoever has put something of their own on the new key keeps both, see `read`.
const BEFORE := {sneak = KEY_CTRL, roll = KEY_ALT, kneel = KEY_C}
## Second keys as the game comes. One of these gives way as soon as another action has it.
const SECOND := {talk = MOUSE_BUTTON_XBUTTON1}
const GROUPS := ["Moving", "Hands", "Building", "Vehicles and mounts", "Windows", "Crew", "Screen"]
## Held, not pressed: each of its keys is one key, never two together.
const HELD := ["hit", "guard", "forward", "back", "left", "right", "run", "jump", "sneak", "kneel", "use", "throttle", "rein", "climb", "descend", "talk", "dye", "beckon", "gesture", "map_in", "map_out"]
## Only asked for while held, so a press is never theirs.
const POLLED := ["forward", "back", "left", "right", "run", "sneak", "kneel", "throttle", "rein", "climb", "descend", "talk", "map_in", "map_out"]
## Never to be had: the way out of everything, the console, the window.
const NEVER := [KEY_NONE, KEY_ESCAPE, KEY_QUOTELEFT, KEY_F11, KEY_META]
const MOUSE := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB", MOUSE_BUTTON_WHEEL_UP: "WHEEL UP", MOUSE_BUTTON_WHEEL_DOWN: "WHEEL DOWN", MOUSE_BUTTON_XBUTTON1: "MOUSE 4", MOUSE_BUTTON_XBUTTON2: "MOUSE 5"}
const WHEEL := [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]   ## turned, not held
const MODS := KEY_MASK_SHIFT | KEY_MASK_CTRL | KEY_MASK_ALT
const PURE := [KEY_SHIFT, KEY_CTRL, KEY_ALT]
## What hints name and no key of this table is: digits of a vote, two or four keys in one, and the same key under another word.
const FIXED := {vote = "1-9", favourite = "1-9"}
const SEVERAL := {walk = ["forward", "left", "back", "right"], wings = ["throttle", "rein"]}
const ALIAS := {dig = "hit", done = "guard", tilt = "guard", beat = "climb", stoop = "descend"}
## The buttons of a controller that can change places, in each of three groups. Sticks, View and Menu stay, and a vehicle's triggers are analog.
const PADS := {foot = ["a", "b", "x", "y", "lb", "rb", "lt", "rt", "l3", "r3", "up", "down", "left", "right"], seat = ["a", "b", "x", "y", "lb", "rb", "l3", "r3", "up", "down", "left", "right"], more = ["a", "b", "x", "y", "lb", "rb", "lt", "rt", "l3", "r3", "up", "down", "left", "right"]}
const SEATS := ["drive", "fly", "soar", "ride", "reins", "row"]   ## rows of `Pad.MAP` that go by the group `seat`

static var own := {}                                        ## action -> code, only what was moved
static var second := {}                                     ## action -> second code, only what differs from SECOND, 0: emptied
static var pads := {foot = {}, seat = {}, more = {}}        ## button of `Pad.MAP` -> the button that does it now, only what was moved
static var grabbing := false   ## the page of the settings waits for a key or button, and nothing else is to hear it
static var version := 0        ## counts changes, for whoever keeps a picture with names on it

static func all() -> Array: return (ACTIONS.keys() + Pad.EXTRA.keys()).map(func(a): return String(a))   # keys of a table may be StringNames, which do not compare as lists
static func known(a: String) -> bool: return ACTIONS.has(a) or Pad.EXTRA.has(a)
## The key in slot i as the game comes, 0: the first, 1: the second.
static func first(a: String, i := 0) -> int: return SECOND.get(a, 0) if i else ACTIONS[a][3] if ACTIONS.has(a) else Pad.EXTRA[a][0]
static func code(a: String, i := 0) -> int:
	if i == 0: return own[a] if own.has(a) else first(a)
	if second.has(a): return second[a]
	var c: int = SECOND.get(a, 0); return 0 if own.values().has(c) or second.values().has(c) else c
static func codes(a: String) -> Array: return [code(a), code(a, 1)].filter(func(c): return c != 0)
static func changed() -> bool: return not (own.is_empty() and second.is_empty())
static func where(a: String) -> int: return ACTIONS[a][2] if ACTIONS.has(a) else ALL
static func group(a: String) -> String: return ACTIONS[a][1] if ACTIONS.has(a) else "Windows" if Pad.EXTRA[a][2] else "Hands"
## A row of `Pad.EXTRA` may carry its words as a fourth entry. Without, its name is read.
static func label(a: String) -> String:
	if ACTIONS.has(a): return ACTIONS[a][0]
	var q: Array = Pad.EXTRA[a]; return q[3] if q.size() > 3 else a.capitalize()

# ---------------------------------------------------------------- playing
static func _mods(c: int) -> bool:
	if c & KEY_MASK_SHIFT and not Input.is_physical_key_pressed(KEY_SHIFT): return false
	if c & KEY_MASK_CTRL and not (Input.is_physical_key_pressed(KEY_CTRL) or OS.get_name() == "macOS" and Input.is_physical_key_pressed(KEY_META)): return false
	return not c & KEY_MASK_ALT or Input.is_physical_key_pressed(KEY_ALT)
static func pressed(c: int) -> bool: return Input.is_mouse_button_pressed(c) if MOUSE.has(c) else Input.is_physical_key_pressed(c & KEY_CODE_MASK) and _mods(c)
static func down(a: String) -> bool: return codes(a).any(pressed)
## The modifiers held with a press, without the one that is the key itself. The command key of a Mac counts as Ctrl.
static func held_with(e: InputEventKey) -> int:
	var m := (KEY_MASK_SHIFT if e.shift_pressed else 0) | (KEY_MASK_CTRL if e.ctrl_pressed or e.meta_pressed else 0) | (KEY_MASK_ALT if e.alt_pressed else 0)
	var k := e.physical_keycode; return m & ~(KEY_MASK_SHIFT if k == KEY_SHIFT else KEY_MASK_CTRL if k == KEY_CTRL else KEY_MASK_ALT if k == KEY_ALT else 0)
## The action a press is for, or "". Two keys together go first, then the key alone, so that Shift held to run blocks nothing.
static func action(e: InputEvent) -> String:
	if e is InputEventMouseButton:
		for a: String in all(): if int(e.button_index) in codes(a) and not a in POLLED: return a
		return ""
	var k: int = e.physical_keycode; var m := held_with(e); var best := ""; var most := -1
	for a: String in all():
		if a in POLLED: continue
		for c: int in codes(a):
			var cm := c & MODS; if c & KEY_CODE_MASK != k or cm & m != cm: continue
			var n := int(cm & KEY_MASK_SHIFT != 0) + int(cm & KEY_MASK_CTRL != 0) + int(cm & KEY_MASK_ALT != 0); if n > most: most = n; best = a
	return best

# ---------------------------------------------------------------- names
## As short as a hint wants it, with the letter that stands on this keyboard where the engine knows it.
static func text(c: int) -> String:
	if MOUSE.has(c): return MOUSE[c]
	var k := (c & KEY_CODE_MASK) as Key; var t := ""
	if c & KEY_MASK_CTRL: t += "CMD+" if OS.get_name() == "macOS" else "CTRL+"
	if c & KEY_MASK_ALT: t += "ALT+"
	if c & KEY_MASK_SHIFT: t += "SHIFT+"
	var shown := k
	if k < KEY_SPECIAL and k != KEY_SPACE and DisplayServer.get_name() != "headless":
		var l := DisplayServer.keyboard_get_label_from_physical(k); if l == KEY_NONE: l = DisplayServer.keyboard_get_keycode_from_physical(k)
		if l != KEY_NONE: shown = l
	return t + OS.get_keycode_string(shown).to_upper()
static func name_of(a: String) -> String: return text(code(a))
## What a hint writes for {a} on the keyboard.
static func hint(a: String) -> String:
	if FIXED.has(a): return FIXED[a]
	if SEVERAL.has(a): return " ".join(SEVERAL[a].map(name_of))
	var q: String = ALIAS.get(a, a); return name_of(q) if known(q) else a
static func hints() -> Array: return FIXED.keys() + SEVERAL.keys() + ALIAS.keys() + all()

# ---------------------------------------------------------------- changing
## May this key be that action's at all? A click over a window is the window's, so what the windows listen for takes neither of the two main buttons.
static func fits(a: String, c: int) -> bool:
	if c in WHEEL: return not a in HELD
	if c == MOUSE_BUTTON_LEFT or c == MOUSE_BUTTON_RIGHT: return not (group(a) in ["Windows", "Crew"] or a in ["bare", "picture"])
	if MOUSE.has(c): return true
	var k := c & KEY_CODE_MASK; if c & ~(MODS | KEY_CODE_MASK) or k in NEVER or k < KEY_SPACE or k > 255 and k < KEY_SPECIAL or OS.get_keycode_string(k) == "": return false
	return not (c & MODS and (a in HELD or k in PURE))
## The keys of an action that nobody else may take without asking: a preset second only gives way, see `code`.
static func _kept(a: String) -> Array: return [code(a), second.get(a, 0)]
## Who has this key already, where `a` counts too.
static func clashes(a: String, c: int) -> Array: return all().filter(func(o): return o != a and c in _kept(o) and where(o) & where(a))
static func clash(a: String, c: int) -> String: var l := clashes(a, c); return l[0] if l else ""
## Can those who have it take over what `a` has in slot i now, without a new clash? With nothing there they only give it up, and need another.
static func can_swap(a: String, c: int, i := 0) -> bool:
	var old := code(a, i); var others := clashes(a, c); if others.is_empty() or old == c or code(a, 1 - i) == c: return false
	for o: String in others:
		if old == 0:
			if code(o) == c and code(o, 1) == 0: return false
			continue
		if not fits(o, old): return false
		for x: String in all(): if x != a and x != o and where(x) & where(o) and (x in others or old in _kept(x)): return false
	return true
static func _set_(a: String, c: int, i := 0) -> void:
	var moved := second if i else own
	if c == first(a, i): moved.erase(a)
	else: moved[a] = c
## The two keys of one action are never equal: what the other one has changes places with this one, and the first is never left empty.
static func _put(a: String, c: int, i: int) -> void:
	if c == 0 or c != code(a, 1 - i):
		if c or i: _set_(a, c, i)
		return
	var old := code(a, i); if old == 0: return
	_set_(a, old, 1 - i); _set_(a, c, i)
static func put(a: String, c: int, i := 0) -> void: _put(a, c, i); told()
static func swap(a: String, c: int, i := 0) -> void:
	var old := code(a, i)
	for o: String in clashes(a, c):
		var at := 0 if code(o) == c else 1; var other := code(o, 1 - at)
		if old and other != old: _set_(o, old, at)
		else:   # it only gives it up, and a second moves up to first
			if at == 0: _set_(o, other)
			_set_(o, 0, 1)
	_put(a, c, i); told()
static func as_it_was() -> void: own.clear(); second.clear(); told()
## Saved, and every hint is drawn anew.
static func told() -> void: version += 1; Settings.save(); Settings.labels.emit()

# ---------------------------------------------------------------- controller
static func pad_group(mode: String) -> String: return "seat" if mode in SEATS else "foot"
## The button that does now what `b` does in `Pad.MAP`, and the other way round.
static func to(g: String, b: String) -> String: return pads[g].get(b, b)
static func from(g: String, b: String) -> String:
	for q: String in pads[g]: if pads[g][q] == b: return q
	return b
static func _pad(g: String, base: String, b: String) -> void:
	if base == b: pads[g].erase(base)
	else: pads[g][base] = b
## The two change places, so that nothing can ever clash.
static func pad_put(g: String, base: String, b: String) -> void:
	if not base in PADS[g] or not b in PADS[g]: return
	var other := from(g, b); var old := to(g, base); _pad(g, base, b); _pad(g, other, old); told()
static func pad_as_it_was() -> void: for g: String in pads: pads[g] = {}
static func pad_changed() -> bool: return pads.values().any(func(m): return not m.is_empty())

# ---------------------------------------------------------------- settings.cfg
## Only what differs from how the game comes. What is unknown or makes no sense is left out.
static func read(c: ConfigFile) -> void:
	own = {}; second = {}; pads = {foot = {}, seat = {}, more = {}}; version += 1
	for a: String in c.get_section_keys("keys") if c.has_section("keys") else PackedStringArray():
		var x: Variant = c.get_value("keys", a); if x is int and known(a) and fits(a, x): _set_(a, x)
	for a: String in c.get_section_keys("keys2") if c.has_section("keys2") else PackedStringArray():
		var x: Variant = c.get_value("keys2", a); if x is int and known(a) and (x == 0 or x != code(a) and fits(a, x)): _set_(a, x, 1)
	var theirs := BEFORE.keys().filter(func(a): return not own.has(a)); if theirs.any(func(a): return clash(a, code(a)) != ""): for a: String in theirs: own[a] = BEFORE[a]
	for g: String in PADS:
		var m := {}; for base: String in PADS[g]: var x: Variant = c.get_value("pad", g + "/" + base, ""); if x is String and x in PADS[g] and x != base: m[base] = x
		var had := m.keys(); var gets := m.values(); had.sort(); gets.sort(); if had == gets: pads[g] = m   # each moved button takes the place of another
static func write(c: ConfigFile) -> void:
	for a: String in own: c.set_value("keys", a, own[a])
	for a: String in second: c.set_value("keys2", a, second[a])
	for g: String in pads: for base: String in pads[g]: c.set_value("pad", g + "/" + base, pads[g][base])
