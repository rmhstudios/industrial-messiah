extends Node
## Game controllers. Knows whether a controller or keyboard and mouse were used last, turns buttons into named actions and
## moves a highlight through menus. Whoever is on screen (hud.gd or menu.gd) sets itself as `host` and answers `pad_*`.
## While a window is open, keys move the same highlight, see `keys`. Nothing else of keyboard and mouse passes through
## here, apart from being noticed. Controls keep their focus_mode, so the engine's own focus is only ever in a text field.

signal changed   ## other device or other labels: redraw every hint
const BUTTONS := {JOY_BUTTON_A: "a", JOY_BUTTON_B: "b", JOY_BUTTON_X: "x", JOY_BUTTON_Y: "y", JOY_BUTTON_BACK: "back", JOY_BUTTON_TOUCHPAD: "back", JOY_BUTTON_START: "start", JOY_BUTTON_LEFT_STICK: "l3", JOY_BUTTON_RIGHT_STICK: "r3", JOY_BUTTON_LEFT_SHOULDER: "lb", JOY_BUTTON_RIGHT_SHOULDER: "rb", JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right"}
## What each button does in each situation. Hints read it too. `more` counts while View is held. Keep the README in step.
const FOOT := {ls = "walk", a = "jump", b = "roll", x = "use", y = "swap", lb = "build", rb = "sneak", lt = "guard", rt = "hit", l3 = "run", r3 = "overview", up = "closer", down = "farther", left = "remove", right = "shield", start = "pause"}
const SEAT := {x = "use", lb = "build", up = "closer", down = "farther", right = "shield", start = "pause"}
const LAY := {rb = "undo", a = "hit", b = "done", x = "turn", y = "turn_back", lt = "done"}
static var MAP := {
	foot = FOOT, place = _with(FOOT, LAY), plan = _with(_with(FOOT, LAY), {right = "swap"}), trowel = _with(FOOT, {rb = "undo", a = "hit", b = "done", x = "copy", y = "swap", lt = "done"}), hang = _with(_with(FOOT, LAY), {lt = "mirror", right = "swap"}), remove = _with(FOOT, {rb = "undo", a = "hit", b = "remove", x = "copy", y = "swap", lt = "done"}),
	row = _with(SEAT, {ls = "throttle", a = "hit", rt = "", lt = ""}),
	drive = _with(SEAT, {a = "dig", y = "auto", left = "lifter", ls = "throttle", rt = "", lt = ""}), fly = _with(SEAT, {ls = "throttle", rt = "climb", lt = "descend"}), soar = _with(SEAT, {ls = "wings", rt = "beat", lt = "stoop", a = "hit"}), ride = _with(SEAT, {ls = "rein", rb = "sneak", l3 = "run"}), reins = _with(SEAT, {y = "auto", ls = "walk"}),   # both together: kneel, see `find`
	more = {up = "research", right = "market", down = "stores", a = "chat", y = "bare", rb = "beckon", lb = "plant", lt = "lifter", rt = "talk", b = "tongue", start = "trowel"}}
## Keys of features, one row each, and nothing else to do for one: its `Feature.command` hears the name. A row comes with the feature that answers it.
## name = [key, button, window] and, where the name does not read well, the words for the page "Keys". button: one that is free under View, or the action whose button does this too. window: it opens
## one, so it also counts while another is open. "": it has places of its own in MAP. A key can ask for another one held down with it. Free on the keyboard: no digit any more. Free under View: none. tests/rules/basics.gd notices what is given twice.
static var EXTRA := {
	only = [KEY_6, "overview", false],   # what only the weapon in hand can, see features/arms.gd
	tablets = [KEY_O, "l3", true],
	dye = [KEY_U, "x", false, "Dye your robe"],
	jawbone = [KEY_4, "swap", false],
	mirror = [KEY_Z, "guard", false, "Mirror a tablet"],
	games = [KEY_Y, "r3", true],
	undo = [KEY_MASK_CTRL | KEY_Z, "", false],
	beckon = [KEY_5, "", false, "Look here"],
	gesture = [KEY_9, "left", false, "Gestures"],   # held: a wheel of signs, see features/gestures.gd
	angel = [KEY_7, "swap", false, "Choose your angel"],   # at a watchmen's tower
	smite = [KEY_F7, "remove", false, "Sword of the LORD"],   # on a controller while a blade is in hand
	damage = [KEY_8, "", true, "Damage report"],
	lens = [KEY_F9, "", false, "Camera for pictures"],   # on a controller a button in the journal
	wiki = [KEY_F4, "", true, "Wiki, on what you look at"],
}
static func extra(e: InputEventKey, window: bool) -> String: var a := Binds.action(e); return a if EXTRA.has(a) and EXTRA[a][2] == window else ""
## What a button does while View is held.
static func under(b: String) -> String:
	b = Binds.from("more", b); if MAP.more.has(b): return MAP.more[b]
	for a in EXTRA: if EXTRA[a][1] == b: return a
	return ""
static func key_of(a: String) -> String: return Binds.hint(a)
const WORDS := {xbox = {a = "A", b = "B", x = "X", y = "Y", lb = "LB", rb = "RB", lt = "LT", rt = "RT", l3 = "LS", r3 = "RS", back = "View", start = "Menu", up = "D-pad up", down = "D-pad down", left = "D-pad left", right = "D-pad right"}, sony = {a = "Cross", b = "Circle", x = "Square", y = "Triangle", lb = "L1", rb = "R1", lt = "L2", rt = "R2", l3 = "L3", r3 = "R3", back = "Create", start = "Options", up = "D-pad up", down = "D-pad down", left = "D-pad left", right = "D-pad right"}}
const SIDES := {up = Vector2.UP, down = Vector2.DOWN, left = Vector2.LEFT, right = Vector2.RIGHT}
const ARROWS := {KEY_UP: "up", KEY_DOWN: "down", KEY_LEFT: "left", KEY_RIGHT: "right"}
const PRESSES := [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
const SCROLLS := [KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END]
## What of the keys works while a window is open, besides the rows of `EXTRA` that open one, and what moves the map while that is the window.
const IN_WINDOWS := ["bare", "build", "chat", "deeds", "find", "map", "market", "picture", "recipes", "research", "stores", "tidings", "tongue"]
const ON_MAP := ["back", "forward", "left", "map_in", "map_out", "map_turn", "right"]

var grab := Callable()   ## the next button goes there and nowhere else
var keys := false        ## the keys have the highlight. Not a controller: `on` stays false, hints show keys and the pointer stays
var on := false; var sony := false; var host: Node; var dev := 0; var view: PadView; var at: Control   ## at: the highlighted control
var _ax := PackedFloat32Array([0, 0, 0, 0, 0, 0]); var _rest := PackedFloat32Array([0, 0, 0, 0, 0, 0]); var _down := {}; var _pulled := {}; var _more := false; var free_to_move := true; var _still := 0.0; var _nudge := 0.0; var _boost := 0.0
var window_id := 0; var _slot := ""; var _path: Array = []; var _what := ""; var _rect := Rect2(); var _where := {}; var _fresh := false; var _side := ""; var _next := 0.0; var _reps := 0; var _hum := 0.0; var _hum_t := 0.0; var _busy := 0.0

var _braces := RegEx.create_from_string("\\{(\\w+)\\}")
static func _with(a: Dictionary, b: Dictionary) -> Dictionary: var r := a.duplicate(); r.merge(b, true); return r
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; view = PadView.new(); add_child(view); Input.joy_connection_changed.connect(_plug); Settings.labels.connect(relabel); relabel()

# ---------------------------------------------------------------- which device
func lit() -> bool: return on or keys   ## there is a highlight
func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton:
		var b: String = BUTTONS.get(e.button_index, ""); if b == "": return
		if e.pressed: _from(e.device); switch_to(true)
		if e.device == dev: _button(b, e.pressed)
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadMotion: _axis(e); get_viewport().set_input_as_handled()
	elif e is InputEventKey:
		if on and e.pressed: switch_to(false)
		if e.pressed and _key(e): get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed:
		_keys(false); if on: switch_to(false)
	elif lit() and e is InputEventMouseMotion and _still <= 0.0: _nudge += e.relative.length(); if _nudge > 24.0: _keys(false); switch_to(false)
func _from(d: int) -> void: if d != dev: dev = d; _ax.fill(0.0); _rest.fill(0.0); _pulled.clear(); let_go(); relabel()
## A worn stick reports small movements all the time, and may rest off centre. Neither may take over from the keyboard:
## only a deliberate push does, measured from where the stick was when the keyboard took over.
func _axis(e: InputEventJoypadMotion) -> void:
	if e.axis < 0 or e.axis > 5: return
	var push: bool = absf(e.axis_value) > 0.5 and (e.device != dev or absf(e.axis_value - _rest[e.axis]) > 0.4); if e.device != dev and push: _from(e.device)
	if e.device != dev: return
	_ax[e.axis] = e.axis_value; if not on: if push: switch_to(true)
	if not on or e.axis < JOY_AXIS_TRIGGER_LEFT: return
	var b := "lt" if e.axis == JOY_AXIS_TRIGGER_LEFT else "rt"; var was: bool = _pulled.get(b, false)   # not _down: a trigger still held when a window opens must be let go before it counts again
	if not was and e.axis_value > 0.35: _pulled[b] = true; _button(b, true)
	elif was and e.axis_value < 0.2: _pulled[b] = false; _button(b, false)
func switch_to(x: bool) -> void:
	_nudge = 0.0; if x: keys = false
	if on == x: return
	on = x; let_go(); _side = ""; if not on: _rest = _ax.duplicate(); view.shut(true)
	else: get_viewport().gui_release_focus(); for q in get_tree().root.get_embedded_subwindows(): if q is Popup: q.hide()
	_cursor(); changed.emit()
func relabel() -> void:
	var n := Input.get_joy_name(dev).to_lower(); var f: int = Settings.v.pad_face; sony = f == 2 or f == 0 and ["ps3", "ps4", "ps5", "sony", "playstation", "dualsense", "dualshock"].any(func(q): return n.contains(q)); changed.emit()
func _plug(d: int, here: bool) -> void:
	if here or d != dev or not on: return
	_ax.fill(0.0); switch_to(false); _rest.fill(0.0); _pulled.clear(); if is_instance_valid(host) and host.has_method("pad_lost"): host.pad_lost()
func _notification(what: int) -> void: if what == NOTIFICATION_APPLICATION_FOCUS_OUT and on: _ax.fill(0.0); let_go()
## free: there is something to point at. Otherwise the mouse looks around.
func mouse(free: bool) -> void: free_to_move = free; _cursor()
var _points := false   ## the pointer is free for the world itself, whatever windows say, see SkyEye
func point(on_: bool) -> void: if on_ != _points: _points = on_; _cursor()
func _cursor() -> void: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not free_to_move and not _points else (Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE); _still = 0.25

# ---------------------------------------------------------------- playing
## Round dead zone, then the full range again up to just before the rim, which many sticks never quite reach.
static func zone(v: Vector2, dz: float) -> Vector2: var l := v.length(); return Vector2.ZERO if l <= dz else v / l * minf(1.0, (l - dz) / (0.95 - dz))
func move() -> Vector2: return zone(Vector2(_ax[0], _ax[1]), Settings.v.pad_zone) if on else Vector2.ZERO
## The right stick as it points, for a choice among directions.
func aim() -> Vector2: return zone(Vector2(_ax[2], _ax[3]), Settings.v.pad_zone) if on else Vector2.ZERO
## For vehicles: pushing almost straight ahead means straight ahead.
func steer() -> Vector2: var m := move(); return Vector2(signf(m.x) * maxf(0.0, absf(m.x) - 0.15) / 0.85, signf(m.y) * maxf(0.0, absf(m.y) - 0.15) / 0.85)
## A trigger pulled for something else, with View held, moves nothing.
func trigger(b: String) -> float: return 0.0 if under(b) != "" and _down.get(b, "") == under(b) else clampf((_ax[JOY_AXIS_TRIGGER_LEFT if b == "lt" else JOY_AXIS_TRIGGER_RIGHT] - 0.08) / 0.9, 0.0, 1.0) if on else 0.0
## How far to turn in this frame, in radians. Fine near the centre, and a stick held at the rim speeds up.
func look(dt: float) -> Vector2:
	if not on: return Vector2.ZERO
	var v := zone(Vector2(_ax[2], _ax[3]), Settings.v.pad_zone); _boost = move_toward(_boost, float(absf(v.x) > 0.9), dt * 2.5); v *= pow(v.length(), 0.8) * float(Settings.v.pad_sens) * dt; return Vector2(v.x * 2.9 * (1.0 + _boost * 0.6), v.y * (-2.0 if Settings.v.pad_invert else 2.0) * float(Settings.v.pad_sens_y))
func held(a: String) -> bool: return on and _down.values().has(a)
func let_go() -> void: _down.clear(); _more = false; _hum = 0.0; if is_instance_valid(host) and host.has_method("pad_let_go"): host.pad_let_go()
func _button(b: String, press: bool) -> void:
	if not is_instance_valid(host): return
	if not press:
		if not _down.has(b): return
		var action: String = _down[b]; _down.erase(b); if b == "back" and _more: _more = false; if action == "more": host.pad_do("map", true)
		if root() == null and action != "" and b != "back": host.pad_do(action, false)
		return
	if grab.is_valid(): var f := grab; grab = Callable(); _down[b] = ""; f.call(b); return   # the page of the keys asks for a button
	if root(): _down[b] = ""; _menu(b); return
	if not host.has_method("pad_do"): return
	if b == "back": _down[b] = "more"; _more = true; return
	var m: String = host.pad_mode(); var a: String = under(b) if _more else MAP[m].get(Binds.from(Binds.pad_group(m), b), ""); if _more and a != "": _down.back = ""
	_down[b] = a; if a != "": host.pad_do(a, true, b)

# ---------------------------------------------------------------- shaking
func buzz(weak: float, strong: float, secs: float) -> void:
	if on and Settings.v.pad_buzz > 0.0: _busy = secs; Input.start_joy_vibration(dev, weak * Settings.v.pad_buzz, strong * Settings.v.pad_buzz, secs)
## A lasting tremor. Say it every frame, it ends by itself.
func hum(x: float) -> void: _hum = maxf(_hum, x)

# ---------------------------------------------------------------- names of buttons
func mode() -> String: return host.pad_mode() if is_instance_valid(host) and host.has_method("pad_mode") else "foot"
## The buttons for an action right now: one, or two that are pressed together. Names of buttons stand for themselves.
func find(a: String) -> Array:
	if a == "map": return ["back"]
	if a == "vote" or a == "audience": a = "tongue"   # they have no button of their own, see HUD.pad_do
	if a == "kneel": return find("sneak") + find("run")   # both held, see Player.held
	if EXTRA.has(a) and EXTRA[a][1] != "": var b: String = EXTRA[a][1]; return ["back", Binds.to("more", b)] if WORDS.xbox.has(b) else find(b)
	var now := mode(); var m: Dictionary = MAP[now]; for b in m: if m[b] == a: return [Binds.to(Binds.pad_group(now), b)]
	for b in MAP.more: if MAP.more[b] == a: return ["back", Binds.to("more", b)]
	for b in FOOT: if FOOT[b] == a: return [Binds.to("foot", b)]
	for k in MAP: for b in MAP[k]: if MAP[k][b] == a: return [Binds.to(Binds.pad_group(k), b)]   # told on foot about something you do in a vehicle
	return [a]
## A row of hints while View is held: only what is pressed together with it, whatever has a button of its own.
func held_row(t: String) -> String:
	if held("more"): for m in _braces.search_all(t): t = t.replace(m.get_string(), "{%s}" % find(m.get_string(1))[-1])
	return t
## Fills in {action} in a sentence.
func say(t: String) -> String:
	for a in Binds.hints(): if t.contains("{" + a + "}"): t = t.replace("{%s}" % a, " + ".join(find(a).map(func(b): return WORDS.sony[b] if sony else WORDS.xbox[b])) if on else ("LEFT MOUSE" if a == "hit" and Binds.code(a) == MOUSE_BUTTON_LEFT else key_of(a)))
	return t

# ---------------------------------------------------------------- the keys in menus
func _keys(x: bool) -> void:
	_nudge = 0.0; if keys == x: return
	keys = x; if x: _track(); view.jump(); view.told()
## Is this key the window's own already? Then it keeps it. Tab gets to the controls of a map that the arrows move.
func _theirs(r: Control, e: InputEventKey) -> bool:
	if not host.has_method("pad_do"): return false   # the title menu knows no keys of the game
	var a := Binds.action(e); if a == "chat" and e.physical_keycode in PRESSES: a = ""   # with a highlight, Enter presses it
	if a in IN_WINDOWS or EXTRA.has(a) and EXTRA[a][2]: return true
	return r.has_meta("pan") and ON_MAP.any(func(q): return Binds.codes(q).any(func(c): return c & KEY_CODE_MASK == e.physical_keycode))
## A key that is pressed. True if it was for the highlight. With no window open none is: arrows may walk.
func _key(e: InputEventKey) -> bool:
	var r := root(); if r == null or r == view.board or Binds.grabbing or Con.shown() or get_tree().root.get_embedded_subwindows().any(func(q): return q is Popup and q.visible): return false
	var k := e.physical_keycode; var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit and f.is_editing() or f is TextEdit:   # it belongs to the field, but for the two that leave it
		if not r.is_ancestor_of(f): return false
		if k == KEY_ESCAPE and keys: f.release_focus.call_deferred()   # the field has its own say first
		if k != KEY_TAB: return false
		f.release_focus(); if not keys: _keys(true); focus(f)
	if e.alt_pressed or e.meta_pressed or _theirs(r, e): return false
	if e.ctrl_pressed:
		if k != KEY_TAB or tabs() == null: return false
		_keys(true); _tab(-1 if e.shift_pressed else 1); return true
	if k in SCROLLS:
		if not rolls(): return false
		var sc := _list(); var far := sc.size.y * 0.9 if k == KEY_PAGEDOWN or k == KEY_PAGEUP else 1e6
		_roll(Vector2(0, -far if k == KEY_PAGEUP or k == KEY_HOME else far)); return true
	if k in PRESSES:
		if not keys: return false
		if e.echo or not is_instance_valid(at): return true
		if e.shift_pressed and at.has_meta("also"): view.pulse(); at.get_meta("also").pressed.emit()   # the small button on a large one, X on a controller
		else: _press()
		return true
	if k != KEY_TAB and not ARROWS.has(k): return false
	if not keys: _keys(true)
	elif k == KEY_TAB: _step(-1 if e.shift_pressed else 1)
	else: _reps = _reps + 1 if e.echo else 0; _go(ARROWS[k])
	return true
## To the next or the one before in reading order, round and round.
func _step(d: int) -> void:
	var r := root(); var l := targets(r); var i := l.find(at); if l.is_empty(): return
	focus(l[posmod(i + d, l.size())] if i >= 0 else _first(r)); Sfx.play("click", null, 0.3)

# ---------------------------------------------------------------- menus
## The window to move through, or null while playing.
func root() -> Control:
	if view.board.visible: return view.board
	var r: Control = host.pad_root() if is_instance_valid(host) else null; return r if is_instance_valid(r) and not r.is_queued_for_deletion() else null
func typing() -> bool: return view.board.visible
func _process(dt: float) -> void:
	_still = maxf(0.0, _still - dt); _nudge = maxf(0.0, _nudge - dt * 60.0); _busy -= dt; _hum_t += dt
	if _hum_t > 0.1: _hum_t = 0.0; if on and _hum > 0.02 and _busy <= 0.0: Input.start_joy_vibration(dev, minf(1.0, _hum * 0.7) * Settings.v.pad_buzz, minf(1.0, _hum * 0.45) * Settings.v.pad_buzz, 0.16)
	if _hum_t == 0.0: _hum = 0.0
	view.block.visible = on and root() != null
	if keys and (root() == null or Con.shown()): _keys(false)
	elif keys: _track()
	if not on: return
	_track(); var r := root(); if r == null: return
	var ls := zone(Vector2(_ax[0], _ax[1]), 0.3); var rs := zone(Vector2(_ax[2], _ax[3]), 0.2); var pan = r.get_meta("pan") if r.has_meta("pan") else null
	if pan: pan.call(ls, rs.y, dt)
	elif rs != Vector2.ZERO and r.has_meta("turn"): r.get_meta("turn").call(rs, dt)
	elif rs != Vector2.ZERO: _roll(rs * 1100.0 * dt)
	var s := ""; for k in SIDES: if _down.has(k): s = k
	if s == "" and pan == null and ls.length() > 0.4: s = ("right" if ls.x > 0 else "left") if absf(ls.x) > absf(ls.y) else ("down" if ls.y > 0 else "up")
	if _side == "wait": if s != "": return
	if s != _side: _reps = -1; _next = 0.0
	var again := s == _side; _side = s; _next -= dt; if s == "" or _next > 0.0: return
	_next = 0.085 if again else 0.38; _reps += 1; _go(s)
## Notices that windows come, go and are rebuilt, and keeps the highlight on the same thing.
func _track() -> void:
	var r := root(); var id := r.get_instance_id() if r else 0
	if id == window_id:
		if r and (not is_instance_valid(at) or not at.is_visible_in_tree()): focus(_again(r, _path))
		elif r: _rect = at.get_global_rect()
		return
	if window_id == 0: let_go(); _side = "wait"   # whatever was held while playing does not move the highlight
	window_id = id; if r == null: at = null; _slot = ""; return
	var slot: String = r.get_meta("slot", ""); var same := slot != "" and slot == _slot and not _fresh; _slot = slot; _fresh = false
	if same: focus(_again(r, _path))
	elif _where.has(slot): _rect = _where[slot][1]; focus(_again(r, _where[slot][0]))
	else: focus(_first(r))
	view.jump()
func targets(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		if not c is Control or not c.visible: continue
		if c is BaseButton or c is Slider or c is UI.Switch or c is LineEdit: out.append(c)
		else: targets(c, out)
	return out
func _way(r: Node, c: Node) -> Array:
	var p := []
	while c != r and c != null: p.push_front(c.get_index()); c = c.get_parent()
	return p
func scroll_of(c: Node) -> ScrollContainer:
	while c != null and not c is ScrollContainer: c = c.get_parent()
	return c
## The same thing if it says what it is (`what`), else the same place in the tree, else whatever is nearest to where it was.
func _again(r: Control, way: Array) -> Control:
	var l := targets(r); var best: Control = null; var d := INF; var n: Node = r; if _what != "": for c in l: if c.get_meta("what", "") == _what: return c
	for i in way: n = n.get_child(i) if n and i < n.get_child_count() else null
	if n and n in l: return n
	for c in l: var q := (c as Control).get_global_rect().get_center().distance_to(_rect.get_center()) + (4000.0 if _rect.size == Vector2.ZERO else 0.0); if q < d: d = q; best = c
	return best if _rect.size != Vector2.ZERO else _first(r)
## The window's own choice, else the first thing in the list, else the first thing below the title row.
func _first(r: Control) -> Control:
	if r.has_meta("first") and is_instance_valid(r.get_meta("first")): return r.get_meta("first")
	var l := targets(r); for c in l: if scroll_of(c): return c
	for c in l: var p := _way(r, c); if p.size() < 2 or p[1] > 0: return c
	return l[0] if l else null
func focus(c: Control) -> void:
	at = c; if c == null: return
	_what = c.get_meta("what", "")
	var r := root(); _path = _way(r, c); var sc := scroll_of(c)
	if sc:
		sc.ensure_control_visible(c); var l := targets(sc); var body: Rect2 = sc.get_child(0).get_global_rect(); var b := c.get_global_rect(); var room := sc.size.y * 0.7   # first and last also show the heading or the rest beyond them
		if l and c == l[0] and b.end.y - body.position.y < room: sc.scroll_vertical = 0; sc.scroll_horizontal = 0
		elif l and c == l[-1] and body.end.y - b.position.y < room: sc.scroll_vertical = 1000000
	_rect = c.get_global_rect(); if r.get_meta("keep", false): _where[_slot] = [_path, _rect]
	view.told()
func _go(s: String) -> void:
	var r := root(); var d: Vector2 = SIDES[s]; if not is_instance_valid(at): focus(_first(r)); return
	if at.has_meta("carry") and at.get_meta("carry").call(d): _rect = at.get_global_rect(); return   # a row in the hand, see DragList
	if d.x != 0.0 and _adjust(int(d.x)): return
	if d.y > 0.0 and at.has_meta("down") and at.get_meta("down").is_visible_in_tree(): focus(at.get_meta("down")); Sfx.play("click", null, 0.3); return   # where what lies below could not be got to otherwise
	var a := at.get_global_rect(); var sc := scroll_of(at); var seen := sc == null or sc.get_global_rect().intersects(a)
	var near: Control = null; var best := INF
	for pass_ in 2:   # the list you are in comes first, then the rest of the window. Outside of one all are alike: buttons below a list do not hide it
		for c: Control in targets(r):
			var q := scroll_of(c); if c == at or sc != null and (q == sc) != (pass_ == 0) or (q != null and (q != sc or not seen) and not q.get_global_rect().grow(-4).intersects(c.get_global_rect())): continue
			var b := c.get_global_rect(); var v := b.get_center() - a.get_center()
			if not seen: var far := v.length(); if far < best: best = far; near = c   # scrolled away with the stick: pick up from what is on screen
			if not seen or v.dot(d) < 4.0: continue
			var gap := (maxf(b.position.y - a.end.y, a.position.y - b.end.y) if d.y != 0.0 else maxf(b.position.x - a.end.x, a.position.x - b.end.x)); var side := maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x) if d.y != 0.0 else maxf(b.position.y - a.end.y, a.position.y - b.end.y))
			if gap < -6.0 or d.x != 0.0 and side > 0.0: continue
			var cost := maxf(gap, 0.0) * (20.0 if pass_ == 1 and sc != null and d.y != 0.0 else 2.0) + side + absf(v.x if d.y != 0.0 else v.y) * 0.25; if cost < best: best = cost; near = c
		if not near and not seen and pass_ == 0:   # nothing to pick on this part of the page: back to the closest thing in the list, not out to the close button
			for c: Control in targets(sc): var far := absf(c.get_global_rect().get_center().y - sc.get_global_rect().get_center().y) + absf(c.get_global_rect().get_center().x - a.get_center().x) * 0.25; if far < best: best = far; near = c
		if near: break
	if d.x > 0.0 and at.has_meta("beside"):   # a list of pages: right leads onto the page, level with the row or not
		best = INF; var page: Control = at.get_meta("beside"); for c: Control in targets(page): var b := c.get_global_rect(); var far := absf(b.get_center().y - a.get_center().y) * 4.0 + b.position.x - a.end.x; if far < best and page.get_global_rect().intersects(b): best = far; near = c
	if near: focus(near); Sfx.play("click", null, 0.3)
	elif d.y != 0.0: _roll(d * 90.0)
## The list to scroll: the page that the row you are on belongs to, the one you are in, else the window's.
func _list() -> ScrollContainer:
	var r := root(); if is_instance_valid(at) and at.has_meta("beside"): return at.get_meta("beside")
	var sc := scroll_of(at) if is_instance_valid(at) and r.is_ancestor_of(at) else null; if sc: return sc
	for q in r.find_children("*", "ScrollContainer", true, false): if q.is_visible_in_tree(): return q
	return null
func rolls() -> bool: var sc := _list(); return sc != null and sc.get_child_count() > 0 and ((sc.get_child(0) as Control).size.y > sc.size.y + 8.0 or (sc.get_child(0) as Control).size.x > sc.size.x + 8.0)
func _roll(v: Vector2) -> void:
	var sc := _list(); if sc == null: return
	if sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED: sc.scroll_horizontal += roundi(v.x if v.x != 0.0 else v.y)
	else: sc.scroll_vertical += roundi(v.y)
## Left and right change a slider or a list. A switch is turned by its button alone, so that what stands beside it can be reached.
func _adjust(d: int) -> bool:
	if at is Slider: var step := maxf(at.step, snappedf((at.max_value - at.min_value) / 100.0, at.step)) * (1.0 if _reps < 12 else 4.0); at.value += d * step; return true
	if at is OptionButton: _pick(clampi(at.selected + d, 0, at.item_count - 1)); return true
	return false
func _pick(i: int) -> void: if not at.disabled and i != at.selected: at.select(i); at.item_selected.emit(i); Sfx.play("click")
func _menu(b: String) -> void:
	if view.board.visible and view.key(b): return
	match b:
		"a": _press()
		"x": if is_instance_valid(at) and at.is_visible_in_tree() and at.has_meta("also"): at.get_meta("also").pressed.emit()   # a small button on a large one
		"b": host.pad_back()
		"y": if is_instance_valid(at) and at.is_visible_in_tree() and at.has_meta("mark"): at.get_meta("mark").call(); view.pulse()
		"lb": _tab(-1)
		"rb": _tab(1)
		"l3": var e := search(); if e: view.pulse(); type(e)
		"lt": if host.has_method("pad_turn"): host.pad_turn(-1)
		"rt": if host.has_method("pad_turn"): host.pad_turn(1)
		"back": if host.has_method("pad_do"): host.pad_do("map", true)
		"start": if host.has_method("pad_do"): host.pad_do("pause", true)
func _press() -> void:
	if not is_instance_valid(at) or not at.is_visible_in_tree(): return
	view.pulse()
	if at is LineEdit and on: type(at, at.get_meta("done", Callable()))   # what Start does with it, where something waits for it
	elif at is LineEdit: at.grab_focus(); at.edit(); at.caret_column = at.text.length()
	elif at is UI.Switch: at.flip()
	elif at is Slider: pass
	elif at.disabled: Sfx.play("bad", null, 0.5)
	elif at is OptionButton: _pick((at.selected + 1) % at.item_count)
	else: at.pressed.emit()
func tabs() -> Control:
	var r := root(); if r: for t in get_tree().get_nodes_in_group("tabs"): if r.is_ancestor_of(t) and t.is_visible_in_tree() and (t.get_parent().get_index() == 0 or t.has_meta("main")): return t
	return null
func _tab(d: int) -> void:
	var t := tabs(); if t == null: return
	var l: Array = t.get_child(0).get_children(); _fresh = true; l[posmod(int(t.get_meta("i")) + d, l.size())].pressed.emit()
## The field that searches the window you are in, if it has one. Its button is the left stick, pressed in.
func search() -> LineEdit:
	var r := root(); if r and r != view.board: for e: LineEdit in get_tree().get_nodes_in_group("search"): if r.is_ancestor_of(e) and e.is_visible_in_tree(): return e
	return null
## Opens the letters for a text field. Without `done` the text just stays in the field.
func type(e: LineEdit, done := Callable(), no := Callable()) -> void: view.open(e, done, no)
