class_name Binds
## Which key or mouse button does what, and what the player has changed about it. Whoever wants to know asks with the name of the
## action, never for a key: `of(event)` when one goes down, `down(action)` while it is held, `{action}` in a hint.
## A code is a physical key, or a button of the mouse below 16. Controllers are in pad.gd.

enum {TAP, HOLD, WINDOW}   ## happens at once, is asked for every frame, or counts while a window is open too (`HUD.command`)
const PARTS := ["Moving", "Hands", "Building", "Vehicles and view", "Windows", "Crew and screen"]
## name = [what the page calls it, part, kind, key, second key]. A new action is one row, and `Player.command` or `HUD.command` hears its name.
## Keys of features have their row in `Pad.EXTRA`. Names must not be those of buttons in `Pad.BUTTONS`. tests/unit.gd notices what is given twice.
const ROWS := {
	walk_on = ["Forward", 0, HOLD, KEY_W, 0], walk_back = ["Back", 0, HOLD, KEY_S, 0], walk_left = ["Left", 0, HOLD, KEY_A, 0], walk_right = ["Right", 0, HOLD, KEY_D, 0],
	run = ["Run", 0, HOLD, KEY_SHIFT, 0], jump = ["Jump, fly up", 0, HOLD, KEY_SPACE, 0], sneak = ["Sneak, slide, fly down", 0, HOLD, KEY_CTRL, 0], roll = ["Dash", 0, TAP, KEY_ALT, 0], kneel = ["Kneel", 0, HOLD, KEY_C, 0],
	hit = ["Strike, dig, place", 1, HOLD, MOUSE_BUTTON_LEFT, 0], guard = ["Guard, stop building, turn the view", 1, HOLD, MOUSE_BUTTON_RIGHT, 0], use = ["Use, get in, get out", 1, HOLD, KEY_E, 0], swap = ["Next tool", 1, TAP, KEY_Q, 0],
	sword = ["Sword", 1, TAP, KEY_1, 0], tool = ["Tool", 1, TAP, KEY_2, 0], bare_hands = ["Empty hands", 1, TAP, KEY_3, 0], shield = ["Halo", 1, TAP, KEY_G, 0], plant = ["Plant a ram's horn", 1, TAP, KEY_H, 0],
	turn = ["Turn. With Shift: back", 2, TAP, KEY_R, 0], remove = ["Take down", 2, TAP, KEY_X, 0],
	auto = ["Autopilot, chariot orders", 3, TAP, KEY_F, 0], lifter = ["Call the cherub", 3, TAP, KEY_L, 0], overview = ["Look from above", 3, TAP, KEY_TAB, 0], sight = ["First or third person", 3, TAP, KEY_V, 0], closer = ["Camera closer", 3, TAP, MOUSE_BUTTON_WHEEL_UP, 0], farther = ["Camera farther", 3, TAP, MOUSE_BUTTON_WHEEL_DOWN, 0],
	build = ["Build", 4, WINDOW, KEY_B, 0], research = ["Research", 4, WINDOW, KEY_T, 0], market = ["Market", 4, WINDOW, KEY_P, 0], map = ["Map", 4, WINDOW, KEY_M, 0], stores = ["Stores", 4, WINDOW, KEY_I, 0], deeds = ["Deeds", 4, WINDOW, KEY_J, 0], recipes = ["Recipes", 4, WINDOW, KEY_F2, 0], find = ["Search the build menu", 4, WINDOW, KEY_SLASH, 0],
	chat = ["Write to the crew", 5, WINDOW, KEY_ENTER, 0], talk = ["Talk", 5, HOLD, KEY_N, MOUSE_BUTTON_XBUTTON1], tongue = ["Tongue of angels", 5, WINDOW, KEY_K, 0], bare = ["Hide everything on screen", 5, WINDOW, KEY_F1, 0], full = ["Full screen", 5, WINDOW, KEY_F11, 0], picture = ["Save a picture", 5, WINDOW, KEY_F12, 0]}
## Other names in hints for what the same key does somewhere else.
const ALSO := {dig = "hit", done = "guard", tilt = "guard", throttle = "walk_on", rein = "walk_back", climb = "jump", descend = "sneak"}
## Stands for several keys, or for some that stay as they are.
const SEVERAL := {walk = ["walk_on", "walk_left", "walk_back", "walk_right"], turn_back = ["", "turn"], vote = [], favourite = []}
const NEVER := [KEY_ESCAPE, KEY_QUOTELEFT, KEY_META]   ## the way out of everything, the console, and the key of the system
const WHEEL := [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
const MOUSE := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB", MOUSE_BUTTON_WHEEL_UP: "WHEEL UP", MOUSE_BUTTON_WHEEL_DOWN: "WHEEL DOWN", MOUSE_BUTTON_XBUTTON1: "MOUSE 4", MOUSE_BUTTON_XBUTTON2: "MOUSE 5"}

static var own := {}: set = _set_own   ## action -> [key, second key], only what the player has changed. Kept by Settings
static var _mine := {}                 ## code -> action, of these. They win over a default that a newer version brings
static func _set_own(x: Dictionary) -> void:
	own = x; _mine.clear(); for a in own: for c in own[a]: if c: _mine[c] = a

# ---------------------------------------------------------------- asking
## `Pad.EXTRA`, without the name `Pad`: Settings need this script, and tests read them before there are autoloads.
static var _pad: GDScript
static func _extra() -> Dictionary:
	if _pad == null: _pad = load("res://scripts/client/pad.gd")
	return _pad.EXTRA
static func all() -> Array: return ROWS.keys() + _extra().keys()
static func has(a: String) -> bool: return ROWS.has(a) or ALSO.has(a) or SEVERAL.has(a) or _extra().has(a)
static func kind(a: String) -> int: return ROWS[a][2] if ROWS.has(a) else WINDOW if _extra()[a][2] else HOLD
static func label(a: String) -> String: return ROWS[a][0] if ROWS.has(a) else _extra()[a][3]
static func part(a: String) -> int: return ROWS[a][1] if ROWS.has(a) else 4 if _extra()[a][2] else 1
static func preset(a: String) -> Array: return [ROWS[a][3], ROWS[a][4]] if ROWS.has(a) else [_extra()[a][0], 0] if _extra().has(a) else [0, 0]
static func codes(a: String) -> Array:
	if own.has(a): return own[a]
	return preset(a).map(func(c): return 0 if _mine.has(c) else c)
## Is one of its keys down now?
static func down(a: String) -> bool:
	for c: int in codes(a): if c and (Input.is_mouse_button_pressed(c) if c < 16 else Input.is_physical_key_pressed(c)): return true
	return false
static func who(code: int) -> String:
	if code == 0: return ""
	if _mine.has(code): return _mine[code]
	for a in all(): if code in codes(a): return a
	return ""
static func code(e: InputEvent) -> int:
	if e is InputEventMouseButton: return e.button_index
	return (e.physical_keycode if e.physical_keycode else e.keycode) if e is InputEventKey else 0
## The action of a key or button that went down or up, "" if it has none.
static func of(e: InputEvent) -> String: return who(code(e))

# ---------------------------------------------------------------- changing
## A key that is asked for every frame cannot be a notch of the wheel, and what works over a window must leave the pointer alone.
static func may(a: String, c: int) -> bool:
	if c in NEVER or c < 16 and not MOUSE.has(c): return c == 0
	return not (c in WHEEL and kind(a) != TAP or c in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and kind(a) == WINDOW)
## Gives an action a key, or takes it away with 0. Whatever had that key gets the old one for it, so that nothing is lost unseen. Returns its name, or "".
static func put(a: String, i: int, c: int) -> String:
	if not may(a, c): return ""
	var l: Array = codes(a).duplicate(); var was: int = l[i]; if was == c: return ""
	var b := who(c); var j: int = codes(b).find(c) if b != "" else -1; l[i] = c; if b == a: l[j] = was
	var x := own.duplicate(); x[a] = l; if b != "" and b != a: var q: Array = codes(b).duplicate(); q[j] = was if may(b, was) else 0; x[b] = q
	for k in x.keys(): if x[k] == preset(k): x.erase(k)
	own = x; return "" if b == a else b
## What a settings file says, as far as it makes sense. A key that stands there twice counts once.
static func clean(d: Variant) -> Dictionary:
	var r := {}; var seen := {}; if not d is Dictionary: return r
	for a in d:
		if not a is String or not (ROWS.has(a) or _extra().has(a)) or not d[a] is Array or d[a].size() != 2: continue
		r[a] = d[a].map(func(c): return c if c is int and may(a, c) and not seen.has(c) else 0); for c in r[a]: if c: seen[c] = true
	return r

# ---------------------------------------------------------------- names
## As the key is called on this keyboard: what lies where an English one has Y says Z on a German one. Digits and other alphabets keep the English name.
static func cap(c: int) -> String:
	if c == 0: return "–"
	if MOUSE.has(c): return MOUSE[c]
	var l := c; if c < KEY_SPECIAL and not (c >= KEY_0 and c <= KEY_9) and DisplayServer.get_name() != "headless": l = DisplayServer.keyboard_get_label_from_physical(c); if l <= 32 or l > 0x24f: l = c
	return OS.get_keycode_string(l).to_upper()
## The key for an action, as short as a hint needs it.
static func name_of(a: String) -> String:
	if a in ["vote", "favourite"]: return "1-9"
	if a == "turn_back": return "SHIFT + " + name_of("turn")
	if SEVERAL.has(a): return " ".join(SEVERAL[a].map(name_of))
	if not has(a): return a
	var l := codes(ALSO.get(a, a)); return cap(l[0] if l[0] else l[1])
