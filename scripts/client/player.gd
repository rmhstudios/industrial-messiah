class_name Player
extends Node3D
## Local player: camera, movement, building, driving and fighting. Collision is done straight against the
## heightmap, the walls on the tile grid and the shapes of buildings (`Solid`), so there is no physics engine cost at all.

const WALK := 4.6; const RUN := 8.2; const SNEAK := 2.1; const G: float = Data.GAIT.fall
var w; var cam := Camera3D.new(); var pos := Vector3(0, 8, 13); var vel := Vector3.ZERO; var yaw := 0.0; var pitch := -0.15; var body_yaw := 0.0; var ground_speed := 0.0
var anim := 0; var weapon := 0; var first_person := true; var _in := 0.0; var _eye := Vector3(0, 1.66, 0); var _roll := 0.0; var _wyaw := 0.0; var _sit := 0.0; var _ride_y := 0.0; var _out := Vector3.ZERO; var _far := 0.0; var _back := 0.0; var _back_v := 0.0; var grounded := true; var dead := false; var vehicle := 0; var worm := 0; var on := 0; var seat := 0; var sat := false; var control := true; var turning := false
var _bank := Vector2.ZERO; var _dip := 0.0; var _dip_v := 0.0   ## how the picture leans in a slide and on walls and how fast that changes, how far a landing presses it down
var act := 0; var act_t := 0.0; var lmb := false; var lmb_t := 0.0; var rmb := false; var dodge_t := 0.0; var trauma := 0.0; var air_from := Vector3.INF; var launched := false
var vpos := Vector2.ZERO; var vyaw := 0.0; var vspd := 0.0; var vy := 0.0; var dig := false; var dist := 4.4; var _send := 0.0; var clock := 0.0; var block_t := 0.0; var _cam_y := 0.0; var _tilt := 0.0; var _fov := 0.0; var lens := 1.0
# building
var build := ""; var rot := 0; var removing := false; var drag := Vector2i(9999, 0); var ghost: Node3D; var ghost_mat := ShaderMaterial.new(); var over := false; var overview := false; var sky := SkyEye.new(self); var cursor := Vector3.INF; var why := ""; var path: Array = []; var _ghosts: Array = []; var under: Array = []; var _dives: MultiMeshInstance3D; var _no_dive := ""   ## under: the tiles that a drawn stream passes below, _no_dive: why it cannot go under what is in its way
var kneel_t := 0.0; var do_t := 0.0; var doing := 0; var _stake := Vector2i(9999, 0); var _work := 2; var mine_t := 0.0;   ## do_t: a short gesture runs, `doing` says which. _work: pan or pick, whatever the ground asks for
var sink := 0.0   ## metres the feet are let down, for scenes staged by hand
var target := {}; var crouch_t := 0.0; var rhythm := 0.0; var konami := []; var box_t := 0.0; var _run := false; var _slow := 0.0; var camera_owned := true; var cab := Cockpit.new(); var helm := Vector3.ZERO; var pose := -1; var puppet := false   ## puppet: a director poses the figure, no input or physics
# what a feature does with the body. Whoever takes the body over anew ends all of it with `unbind`
var pace := 1.0             ## times the walking speed
var bound := false          ## no running, fighting, building, dodging
var manner := 0             ## this action instead of the chosen one, with empty hands
var guide := Callable()     ## func(dt: float) -> void: moves `pos` and `body_yaw` instead of `_physics`
var focus := Vector3.INF    ## what the camera follows instead of `pos`, from outside
var film: Object; var filmed := false   ## a scene is over your view, see Scene. filmed: you are seen from outside, whole
var tumbling := false       ## through the air without a say in it, see `fling`
var swims := false          ## no ground under the feet, see `_swim`
var _low := 0.0            ## 1: you lie there as a body, seen from above, below the words in the middle
var within := false          ## in a closed room under the ground: seen through your own eyes whatever the options say
signal came_down            ## the end of a fling, before it is seen or heard. A listener may take over with `guide`
## Everything the body was doing ends, too, and so does being unhurt: a horn would be planted wherever the ride goes.
func unbind() -> void: _over = []; gait.still(); drop_deeds(); pace = 1.0; bound = false; manner = 0; guide = Callable(); focus = Vector3.INF; tumbling = false

func _ready() -> void:
	add_child(cam); cam.near = 0.08; cam.far = 4200.0; ghost_mat.shader = load("res://shaders/ghost.gdshader"); cam.current = true; _opts(); Settings.changed.connect(_opts); cab.w = w; cab.p = self; add_child(cab); sky.w = w; _dives = _arrows(80); w.add_child(_dives)   # helm: steering, throttle, lift as they are held now
func _opts() -> void: _fov = Settings.v.fov; first_person = Settings.v.eyes and not puppet
func _exit_tree() -> void: Pad.point(false)
func _notification(what: int) -> void: if what == NOTIFICATION_APPLICATION_FOCUS_OUT: sky.let_go()
func key(a: String) -> bool: return control and Binds.down(a)
## The four keys to walk with: x to the right, y back.
func keys() -> Vector2: return Vector2(float(key("right")) - float(key("left")), float(key("back")) - float(key("forward")))
## The same for either device. A stick pressed in keeps you running until you stop, and so does the key for whoever wants to press it once.
var _knelt := false; var _went := false
func latch(dt: float, walks: bool) -> void:
	if walks: _knelt = _knelt and worm != 0; _went = true; _slow = 0.0
	elif _run and _went: _slow += dt; if _slow > 0.2: _run = false
func held(a: String) -> bool:
	if a in ["run", "jump", "sneak", "kneel"] and sky.on(): return false   # they move the eye and not the body
	match a:
		"run": return key("run") and Settings.v.run_press == 0 or control and _run
		"jump": return key("jump") or control and Pad.held("jump")
		"sneak": return key("sneak") or control and Pad.held("sneak")
		"kneel": return key("kneel") and Settings.v.kneel_press == 0 or control and _knelt or control and Pad.held("sneak") and Pad.held("run")
		"use": return key("use") or control and Pad.held("use")
		"climb": return key("jump") or control and Pad.held("jump")
		"descend": return key("descend") or control and Pad.held("sneak")
		"hurry": return key("run") or control and _run
	return Pad.EXTRA.has(a) and (key(a) or control and Pad.held(a))
func p2() -> Vector2: return Vector2(pos.x, pos.z)
func fwd() -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))
var extra := 0   ## what a feature puts in the hands
var armful := 0  ## what they hold while a feature needs both, or 0: no sword, building, digging or horn until they are empty, and what they held is put away. Moving and windows go on. Whoever sets it takes it back
## What the hands hold now. The job decides, and the tool you chose comes back after it.
func tool() -> int:
	if w.full(): return armful
	if mime: return 0
	if kneel_t > 0.0: return Figures.STAKE if _stake.x != 9999 else 0
	if build != "" or removing: return Figures.LAMP
	if extra: return extra
	return _work if weapon == 2 else weapon
# ---- signs to the others, see features/gestures.gd
var mime := 0; var mime_t := 0.0   ## the sign you are making, `Figures.WAVE` and on, 0: none. It goes with the pose as `only` does, which a weapon fills
var picking := false; var picked := Vector2.ZERO   ## while the wheel is open the mouse moves this and not the view
## Where one can stay as one is: on one's own feet, with free hands.
func _may_stay() -> bool: return _legs() and not bound and not swims and not clings() and not w.full() and stands() and not idle() and not tumbling and not guide.is_valid() and manner == 0
func make_mime(k: int) -> void:
	if k == mime or not (control and _may_stay() and grounded and anim & 31 == Figures.IDLE and act == 0): return
	if build != "" or removing: set_build("")
	only = 0; mime = k; mime_t = 0.0; Sfx.play("cloth", pos)
func pose_only() -> int: return only if only else mime
## It ends with anything else the body does, after its time, and the bow and the seat as soon as you walk.
func _mimes(dt: float, a: int, walking: bool) -> void:
	mime_t += dt; var long: float = Data.GESTURES.time[mime - Figures.WAVE]
	if a or only or not _may_stay() or walking and mime in [Figures.BOW, Figures.REST] or long > 0.0 and mime_t >= long: mime = 0
## A short movement of the hands for something that happens at once.
func gesture(a: int) -> void: doing = a; do_t = 0.36 if a == Figures.PLACE else 0.48; if anim & 31 == a and w.ents.people.has(w.my_id): w.figs.nat.restart(w.ents.people[w.my_id].fig)
var shut := false            ## the door of the ark has fallen to: until the new land there is only the bench, the talk and the question
## Fallen, in a belly or behind that door: nothing is taken up, begun or chosen. What a feature offers meanwhile is its own.
func idle() -> bool: return dead or within or shut
func hands() -> bool: return able() and not w.full()
func drop_deeds() -> void: mime = 0; only = 0; act = 0; _due = -1.0; do_t = 0.0; kneel_t = 0.0; dodge_t = 0.0; _stake = Vector2i(9999, 0)
## The same, whatever is in your hands.
func able() -> bool: return _afoot() and not bound and not swims and not clings()
## In water one may go under in, with free hands and light feet. In the flood everybody stays on top.
func dives() -> bool: return control and _loose()
func _afoot() -> bool: return control and _legs()
func _legs() -> bool: return vehicle == 0 and worm == 0 and not dead and (on == 0 or aboard())
func _loose() -> bool: return swims and _legs() and w.fac.water == -INF and not heavy()   ## the same while a window has your keys: who is under water stays there
## On a seat of something that takes you along: free to use what you hold and to get off, but not to walk, dig or build. Not on a
## friend's shoulder, nor inside of anything.
func aboard() -> bool: return on > 0 and not Sim.inner(seat)
## On your own feet: on the ground, or up on the deck of the Behemoth, where the village walks you.
func stands() -> bool: return Sim.stands(on, seat)
func decked() -> bool: return on > 0 and seat == Sim.WALKS

func _unhandled_input(e: InputEvent) -> void:
	if not control or sky.input(e): return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: turn_by(e.relative)
	elif picking and Favourites.digit(e) >= 0 and Favourites.digit(e) < 6: w.feature("gestures").take(Favourites.digit(e))
	elif build != "" and Favourites.at(Favourites.digit(e)) != "": w.hud.take(Favourites.at(Favourites.digit(e)))
	elif e is InputEventKey or e is InputEventMouseButton: _pressed(e)
## Keys and buttons of the mouse alike, see `Binds`. Two keys can hold one deed: the first to go down begins it, the last to come up ends it.
var _by := {hit = {}, guard = {}}   ## deed -> the keys that hold it down -> did `Input` know of the press? Tests press without
var _lone := 0   ## who builds dashes when Ctrl is let go and nothing was pressed with it: Ctrl+Z takes back what was built
func _pressed(e: InputEvent) -> void:
	var c: int = e.button_index if e is InputEventMouseButton else e.physical_keycode
	if not e.pressed:   # by the bare code, whatever else is held by now
		if _lone == c: _lone = 0; command("roll")
		for a: String in _by: if (_by[a].erase(c) or c in Binds.codes(a)) and _by[a].is_empty(): _hand(a, false)
		return
	if e is InputEventKey:
		if e.echo: return
		_lone = 0; _secret(c)
	for a in ["run", "kneel"]: if c in Binds.codes(a): command(a)   # held, unless the settings say press
	var deed := Binds.action(e)
	match deed:
		"hit", "guard":
			var already: bool = _by[deed].keys().any(func(q): return q != c and (not _by[deed][q] or Binds.pressed(q)))   # one that `Input` knows to be up was let go unheard
			_by[deed][c] = Binds.pressed(c); if not already: _hand(deed, true)
		"closer": _away(0.9)
		"farther": _away(1.1)
		"copy": command(deed)
		"roll" when c in Binds.PURE and (build != "" or removing or w.feature("trowel").out): _lone = c
		_: _deed(deed)
func _hand(a: String, down: bool) -> void:
	if a == "guard":
		_guard(down); if rmb and (build != "" or removing): set_build("")
	elif down: _press()
	else: _release()
func _deed(deed: String) -> void:
	match deed:
		"view": see(not seeing())
		"sword": _take(1)
		"tool": _take(2)
		"hands": _take(0)
		"turn", "turn_back", "swap", "trowel", "remove", "use", "auto", "shield", "plant", "lifter", "overview", "jump", "roll": command(deed)
		_: if Pad.EXTRA.has(deed) and not Pad.EXTRA[deed][2]: command(deed)

func turn_by(v: Vector2) -> void:
	if picking: picked = (picked + v).limit_length(Data.GESTURES.reach); return
	var s: float = 0.0024 * Settings.v.sens; yaw = wrapf(yaw - v.x * s, -PI, PI); pitch = clampf(pitch - v.y * s * Settings.v.sens_y * (-1.0 if Settings.v.invert else 1.0), -1.45, 1.3)
## What a key or a button does. Everything that is held rather than pressed is asked for with `held`.
const DEEDS := ["turn", "turn_back", "swap", "remove", "auto", "shield", "plant", "lifter", "overview", "jump", "roll", "trowel", "copy", "undo"]
func _take(q: int) -> void:
	if idle(): return
	stop_dig()
	if q == 1 and weapon == 1 and hands() and _other(): place = 1 - place
	if q == 1 and (weapon != 1 or _other()): Sfx.play(wielded() + "_draw", pos)
	weapon = q
# ---- the weapon in hand, see features/arms.gd. The key of the blade takes it up, and again changes between the two that are carried
var place := 0; var stage := 0; var only := 0; var parried_at := -1e9
var _blow := 0.0; var _struck := -1e9; var _beat := NativeTempo.beats(1, 0, 1); var _chain := 0.0; var _pushed := true; var _clock := 0.0
const LANDS := 0; const NEXT := 1; const DONE := 2; const PUSH := 5; const SPEED := 6; const RAISE := 7; const BOUND := 3; const FREE := 4   ## places in NativeTempo.beats
func _other() -> bool: return w.feature("arms").held(w.my_id, 1) != ""
## -- what only the weapon in hand can, see Data.WEAPONS. `only` goes with the pose while it is going on: the spear set against the ground, or the stroke of its own
const STRIKE := 2   ## a stroke of its own, `Arms.SPEAR_SET` is the other kind
var _special := false; var _dash_wanted := false
func only_press() -> void:
	if not control or idle() or shut or dead or sky.on() or weapon != 1 or build != "" or not hands(): return
	if only == Arms.SPEAR_SET: only = 0; return
	if not _may_strike(): return
	var n := wielded()
	if n == "abishai" and grounded and act == 0: _unward(); only = Arms.SPEAR_SET; Sfx.play("abishai_draw", pos)
	elif n != "abishai" and (n != "sword" or w.ents.now - parried_at <= Data.ARMS.after): attack(true, true)   # the thrust only answers a parry
## The weapon has you: neither the dash nor anything else cuts this part of a blow short, see NativeTempo.beats.
func _bound() -> bool: return act in [Figures.LIGHT, Figures.HEAVY] and act_t >= _beat[BOUND] and act_t < _beat[FREE]
## The spear stays set only while you stand behind it.
func _still_set() -> bool: return act == 0 and not gait.dashing() and grounded and not rmb and weapon == 1 and hands() and not dead and wielded() == "abishai"
func wielded() -> String:
	var a: Feature = w.feature("arms"); var n: String = a.held(w.my_id, place); return n if n else a.held(w.my_id, 0)
## The byte that goes with the pose.
func arm() -> int: return w.feature("arms").byte(w.my_id, place) if tool() == 1 else 0
func command(a: String) -> void:
	if a in DEEDS and idle() or shut and a != "vote": return
	Settings.learn(a)
	match a:
		"overview" when Pad.on and rmb and weapon == 1: only_press()   # on a controller the key of the weapon is the same stick, while the guard is up
		"turn", "turn_back" when build != "": rot = (rot + (1 if a == "turn" else 3)) % 4
		"trowel": w.command(a)
		"swap" when w.command("swap") != null: pass   # the tier, with the trowel or a plan in hand
		"swap" when _dug.is_finite(): stop_dig(); command(a)   # whatever comes into your hands, the digging ends
		"swap" when hands() and weapon == 1 and place == 0 and _other(): place = 1; Sfx.play(wielded() + "_draw", pos)
		"swap": if hands(): place = 0; var l := [0, 1, 2, Figures.JAWBONE]; weapon = l[(l.find(weapon) + 1) % (4 if w.has_gear("jawbone") else 3)]; Sfx.play(wielded() + "_draw" if weapon == 1 else "cloth", pos)
		"remove" when Pad.on and w.command("remove") != null: pass   # with a blade in hand the same button calls the sword of light
		"remove": var was := removing and build == ""; set_build(""); removing = not was and stands() and not bound and not swims and not clings() and not w.full()
		"use": _use()
		"auto":
			if vehicle: Net.send("auto", [vehicle])
			else: w.command("auto")
		"shield" when w.mod("halo") <= 0.0: w.hud.toast("Halos do not work now", "bad")
		"shield": Net.send("shield", [not w.me().get("shield_on", false)]); w.me()["shield_on"] = not w.me().get("shield_on", false)
		"plant": plant()
		"lifter": var e: Dictionary = w.ents.pick(); if e: Net.send("lifter", [e.id])
		"overview": if not only_eyes(): sky.show(not overview)
		"run": if Settings.v.run_press: _run = not _run; _went = false; _slow = 0.0
		"kneel": if Settings.v.kneel_press: _knelt = not _knelt
		"jump":
			if (bound or on < 0) and w.command("jump"): return
			if _afoot() and stands() and not tumbling and not guide.is_valid() and not sky.on(): _jump()
		"roll" when sky.on(): pass
		"roll":
			if (able() or dives()) and stands() and not guide.is_valid() and not launched and not _over and not heavy() and gait.may_dash(grounded or swims):
				if _bound(): _dash_wanted = true
				else: _dash()
			else: w.hud.gasps()
		_: var f: Feature = w.command(a); if f: _kept[a] = f

# ---------------------------------------------------------------- what belongs to a feature
var _kept := {}; var _lmb: Feature; var _rmb: Feature   ## who took a key or a mouse button also hears that it was let go. _kept: action -> feature
## Letting go is looked up every frame: a window that opens, or another program, swallows the event.
func _features() -> void:
	if not control: _drop()
	for a in _kept.keys(): if not held(a): var f: Feature = _kept[a]; _kept.erase(a); f.released(a)
func _drop() -> void:
	for a: String in _by: _by[a].clear()
	var l := _lmb; var r := _rmb; _lmb = null; _rmb = null
	if l: l.release()
	if r: r.guard(false)
func _guard(down: bool) -> void:
	if _rmb: var r := _rmb; _rmb = null; r.guard(false)
	var f: Feature = w.busy() if down else null; if f and f.guard(true): _rmb = f; return
	if Settings.v.guard_press and weapon == 1 and build == "" and not removing:
		if down: _warded = not (_warded and rmb); rmb = _warded; return
		if _warded: return
	_warded = false; rmb = down

# ---------------------------------------------------------------- what was only pressed, see Settings.v.dig_press and guard_press
var _dug := Vector3.INF   ## where the digging began that goes on by itself
var _warded := false      ## the guard stays up by itself
func stop_dig() -> void: if _dug.is_finite(): _dug = Vector3.INF; lmb = false
func _unward() -> void: if _warded: _warded = false; rmb = false
func _latches() -> void:
	var up := control and not dead and not vehicle and not worm and not idle()
	if _dug.is_finite() and not (up and lmb and on == 0 and weapon != 1 and build == "" and not removing and Vector2(pos.x - _dug.x, pos.z - _dug.z).length() < Data.DIG_LEAVE): stop_dig()
	if _warded and not (up and rmb and weapon == 1 and hands()): _unward()

## A short press of the right button while it turns the view: what is in your hands is done with.
func enough() -> void:
	_guard(true); if rmb and (build != "" or removing): set_build("")
	rmb = false; _guard(false)

# ---------------------------------------------------------------- controller
const CODE := {up = KEY_UP, down = KEY_DOWN, left = KEY_LEFT, right = KEY_RIGHT, a = KEY_A, b = KEY_B}
func pad_mode() -> String:
	if vehicle: return {harvester = "drive", boat = "row", dove = "soar", eagle = "soar"}.get(w.ents.view.get(vehicle, {}).get("kind", ""), "fly")
	if worm: return "ride"
	var f: Feature = w.busy() if build == "" and not removing else null; if f and f.pad_mode(): return f.pad_mode()
	if build != "": return "plan" if w.feature("trowel").choosable(build) else "place"
	return "remove" if removing else "foot"
func pad_do(a: String, press: bool, b := "") -> void:
	if press and CODE.has(b): _secret(CODE[b])
	if not control: return
	match a:
		"hit", "dig":
			if press: _press()
			else: _release()
		"guard": _guard(press); rmb = rmb and not sky.on()
		"done":   # the same button with a plan in hand, where it guards nobody
			_guard(press); if rmb: rmb = false; set_build("")
		"run": if press and not held("sneak") and not worm: _run = true
		"closer": if press and dist < 2.3: see(true)
		"farther": if press and seeing(): see(false)
		_: if press: command(a)
## Something comes into your hands: what they did so far ends.
func drop_work() -> void: lmb = false; rmb = false; drag = Vector2i(9999, 0); removing = false; _lay_down()
func _lay_down() -> void: var t = w.feature("trowel"); if t: t.away()
## The controller was put down, taken away or a window opened: nothing stays pressed.
func pad_let_go() -> void:
	for a in _kept.keys(): if not held(a): var f: Feature = _kept[a]; _kept.erase(a); f.dropped(a)
	_drop(); stop_dig(); lmb = false; rmb = false; _run = false; _knelt = false; drag = Vector2i(9999, 0); path = []
var _turned := 0.0
## Frame generation: the stick turns the view in every frame, and the next `_pad` leaves out what was turned already.
func turn(dt: float) -> void:
	if not Pad.on or not control: _turned = 0.0; return
	var v := Pad.look(dt); _turned += dt; if picking: return
	yaw = wrapf(yaw - v.x, -PI, PI); pitch = clampf(pitch - v.y, -1.45, 1.3)
## Does the view go exactly where the mouse goes? Not on a serpent, which drags it along.
func steers() -> bool: return control and camera_owned and _glass <= 0.0 and not dead and worm == 0 and _sit <= 0.0 and (only_eyes() or glass == null and not overview and not focus.is_finite())
## What the view turns around: your own head, or yourself from behind.
func hub(at: Vector3) -> Vector3: return at if cab.on or seeing() and _in >= 1.0 and vehicle == 0 else pos + Vector3.UP * (1.58 if vehicle == 0 else 5.0 if vy == 0.0 else 2.6)
func _pad(dt: float) -> void:
	if not Pad.on: latch(dt, keys() != Vector2.ZERO or key("jump"))
	if not Pad.on or not control: return
	var v := Pad.look(maxf(dt - _turned, 0.0)); _turned = 0.0; if picking: v = Vector2.ZERO
	yaw = wrapf(yaw - v.x - (Pad.steer().x * dt * 1.6 if worm else 0.0), -PI, PI); pitch = clampf(pitch - v.y, -1.45, 1.3)
	if Pad.held("closer"): _away(exp(-dt * 1.7))
	elif Pad.held("farther"): _away(exp(dt * 1.7))
	_slow = _slow + dt if Pad.move().length() < 0.3 else 0.0; if _slow > 0.2 or not (able() or swims): _run = false   # a flick from left to right does not count as stopping
	Pad.hum(minf(0.55, trauma * trauma) + (0.10 if vehicle and dig else 0.0))

func _secret(k: int) -> void:
	konami.append(k); if konami.size() > 10: konami.pop_front()
	if konami == [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]: Net.send("egg", ["egg_code"]); w.fx.burst("spice", pos); for i in 6: w.fx.burst("blast", pos + Vector3.UP * i)

func set_build(t: String) -> void:
	_lay_down()
	if decked() and not t in Data.DECK_MAY: t = ""
	build = t if stands() and not bound and not swims and not clings() and not idle() and not w.full() else ""; removing = false; if build != "": mime = 0
	drag = Vector2i(9999, 0); path = []; for g in _ghosts: g.queue_free()
	_ghosts = []; _kit_rot = -1; w.hud.on_build(build)
func _press() -> void:
	var dye = w.feature("dye"); if dye and dye.press(): _lmb = dye; return   # whatever is in your hands
	var f: Feature = w.busy(); if f and f.press(): _lmb = f; return
	if vehicle: dig = not dig; return
	if build != "": _edge = rot; drag = tile_at(cursor) if cursor.is_finite() else Vector2i(9999, 0); return
	if removing:
		if target.has("b"): w.guess.act("deck_remove" if decked() else "remove", [target.b.id]); gesture(Figures.PLACE)
		return
	if sky.on(): if target.get("use", "") == "panel": _use()
	if _dug.is_finite(): stop_dig(); return
	lmb = not idle() and not sky.on(); lmb_t = 0.0
	if Settings.v.dig_press and lmb and weapon != 1 and on == 0: _dug = pos
func _release() -> void:
	if _lmb: var f := _lmb; _lmb = null; f.release(); return
	if _dug.is_finite(): return
	if build != "":
		if drag.x != 9999 and cursor.is_finite():
			var no := _blocked(false) if path.size() > 1 and build.begins_with("belt") else ""   # the host would turn and replace the streams it meets
			if no: w.hud.toast(no, "bad")
			elif decked(): w.feature("village").lay()
			elif path.size() > 1: w.guess.act("line", [build, path] + w.feature("copy").more(build))
			elif path: w.guess.act("build", [build, path[0][0], path[0][1]] + w.feature("copy").more(build))
			if no == "": gesture(Figures.PLACE)
		drag = Vector2i(9999, 0); path = []; return
	if lmb and weapon == 1 and hands() and _may_strike(): attack(lmb_t > 0.24)
	lmb = false
var _due := -1.0; var _lean := 1.0   ## when the blade reaches what stands before you
var swung := Vector3.ZERO           ## where you stood when the blow began. A stream carries you metres on before a slow one lands
## Nothing in hand is at work, or the quick blow is far enough along for the next.
func _may_strike() -> bool: return act == 0 or act == Figures.LIGHT and act_t >= _beat[NEXT]
func attack(strong: bool, special := false) -> void:
	_unward(); _special = special; only = STRIKE if special else 0
	var n := wielded(); var d: Dictionary = Data.WEAPONS[n]; var quick := 5 if n == "fang" else 3
	stage = (stage + 1) % quick if not strong and _clock - _struck < _blow else 0
	_beat = NativeTempo.beats(d.num, 4 if special else 3 if strong else stage if stage < 3 else stage + 2, w.feature("arms").tier(w.my_id, n));
	if special: _beat[NEXT] = maxf(_beat[NEXT], float(d.slow) + 0.24)   # it spares the wind-up, so it comes no more often than a held blow
	_struck = _clock; _blow = _beat[NEXT] + 0.5
	# The one before is still being drawn: the others are told of a breath between the two, or they would see one blow that never ends.
	if act == Figures.LIGHT: _chain = 0.07
	var me: Dictionary = w.ents.people.get(w.my_id, {}); if me and not strong: w.figs.nat.lead(me.fig, stage)
	if me and anim & 31 == Figures.LIGHT and not strong: w.figs.nat.restart(me.fig)
	act = Figures.HEAVY if strong else Figures.LIGHT; act_t = 0.0; _due = _beat[LANDS]; swung = pos; _pushed = _beat[PUSH] <= 0.0 and not strong; body_yaw = yaw; Sfx.play(n + "_swing", pos, 1.0, 0.85 if strong else 1.0)
	if _pushed and not strong: _lunge(_beat[SPEED])
func _cut(strong: bool) -> void:
	if dead: return
	var n := wielded(); var blow := 4 if _special else 3 if strong else mini(stage, 2); var hits: Array = w.ents.cut(strong, yaw, n, blow); Net.send("attack", [strong, yaw, hits, w.ents.turned, n, blow]); w.blow(pos, fwd())
	if n == "breaker": _ground(strong)
	if hits: Sfx.play(n + "_hit", w.terrain.at(p2() + Vector2(-sin(yaw), -cos(yaw)) * 1.5) + Vector3.UP)
	trauma = maxf(trauma, (0.05 if hits else 0.0) + (0.05 if strong else 0.0) + (0.07 if n == "breaker" else 0.0))
	_lean = -_lean if absf(_lean) > 0.5 else 1.0; if hits: Pad.buzz(0.5, 0.9 if strong else 0.45, 0.14 if strong else 0.09)
## The head of the rock breaker comes down: the ground cracks and dust stands.
func _ground(strong: bool) -> void:
	for i in 3 if strong else 1:
		var at: Vector3 = w.terrain.at(p2() + Vector2(-sin(yaw), -cos(yaw)) * (1.9 + i * 1.9)); if absf(at.y - pos.y) > 1.5: return
		w.fx.burst("land", at); w.tv.stamp(at, yaw + i * 1.3, 0.9, 0.7, 0.09, 0.04)
## How you meet a blow from there: "parry" if you raised the blade just in time, "block", or "" for not at all.
func guard(from: Vector2) -> String:
	var r := met(from, p2(), yaw, block_t if shields() else -1.0); if r == "parry": parried_at = w.ents.now
	return r
func shields() -> bool: return anim & 31 == Figures.BLOCK
## up: seconds since the blade was raised, below zero while it is not.
static func met(from: Vector2, at: Vector2, yaw_: float, up: float) -> String:
	if up < 0.0 or absf(angle_difference(yaw_, atan2(-(from.x - at.x), -(from.y - at.y)))) > 1.3: return ""
	return "parry" if up < 0.28 else "block"
func fall() -> void:
	sky.show(false); dead = true; unbind(); set_build(""); if worm: ride(0)
	if vehicle: enter(0, vpos, vyaw)
	if not stands(): be_held(0, 0, _off())   # who falls on the deck lies there

## Everything below happens here first. The host is told, and only speaks up if it disagrees.
func _use() -> void:
	if shut: return
	var f: Feature = w.feature(target.get("by", "")); if f and f.use(target): _kept["use"] = f; return
	f = w.feature("games"); if f and f.playing(): f.use({}); _kept["use"] = f; return
	if idle(): return
	if vehicle and w.ents.view.get(vehicle, {}).get("sub", "") in Data.GIANTS and w.ents.high(w.ents.view[vehicle]) > 1.0: return
	if vehicle and w.ents.view.get(vehicle, {}).get("kind", "") == "airlifter":
		var e: Dictionary = w.ents.view[vehicle]; var g: Dictionary = w.ents.beneath(e)
		if e.hopper: Net.send("drop"); return
		if g: Net.send("hook", [g.id]); return
		if vy - maxf(w.terrain.height(vpos.x, vpos.y), water(Vector3(vpos.x, 0, vpos.y))) > 2.0: return   # it is a long way down
	if vehicle:
		_steer("exit", [vpos, vy, vyaw]); if vehicle: enter(0, vpos, vyaw)   # the host of this very machine has put you out already
		return
	if worm: _steer("dismount"); ride(0); return
	if not stands():
		if aboard(): climb("leave_seat", [], 0, 0, _off())
		return
	if target.get("use", "") in ["deposit", "hub", "panel", "station", "thump", "tow"]: gesture(Figures.USE)
	match target.get("use", ""):
		"enter": var e: Dictionary = w.ents.view[target.id]; enter(e.id, e.pos, e.yaw); _steer("enter", [e.id])
		"mount": var id: int = target.id; ride(id); _steer("mount", [id])
		"deposit": w.guess.act("deposit"); Sfx.play("drop", pos)
		"hub": w.hud.open("market")
		"panel": w.hud.open_machine(target.b)
		"stores": w.hud.open("stores")
		"station": w.hud.open_station(target.b)
		"bed": Net.send("bed", [target.b.id]); var c: Feature = w.feature("callings"); if c: c.bed = target.b.id
		"calling": w.hud.open("callings")
		"tent": w.feature("tent").wake_here(Net.send("tent", [target.b.id]))
		"mend": Net.send("mend"); kneel_t = 0.9
		"tow": Net.send("tow", [target.id])
		"thump": Net.send("thump", [target.b.id])
		"launch": launch(target.b)
## A drumstake goes into the sand right in front of you.
func plant() -> void:
	if not hands() or not grounded or on or not w.st.techs.has("thumpers"): return
	var at := p2() + Vector2(-sin(yaw), -cos(yaw)) * 1.7; var t := Vector2i(floori(at.x * 0.5), floori(at.y * 0.5)); var no: String = w.fac.can_place("thumper", t); if no == "": no = w.cant_afford(w.build_cost("thumper"))
	if no: w.hud.toast(no, "bad"); return
	if kneel_t > 0.0: return
	set_build(""); removing = false; kneel_t = 1.05; _stake = t; Sfx.play("cloth", pos)   # it stands when the hands have pushed it in
func launch(b: Factory.B) -> void:
	var d := BuildView.dirv(b.rot); w.builds.throw(b.center()); pos = Vector3(b.center().x, b.data.xf.origin.y + 2.4, b.center().y); vel = d * 40.0 + Vector3.UP * 26.0; grounded = false; launched = true; gait.still(); _over = []; air_from = pos; yaw = atan2(-d.x, -d.z); trauma = 0.8; Net.send("launch"); w.fx.burst("land", pos)

func wish() -> Vector3:
	if sky.on(): return Vector3.ZERO
	var m := Pad.move() if control else Vector2.ZERO; var q := keys(); var v := Vector3(q.x + m.x, 0, q.y + m.y).rotated(Vector3.UP, yaw); return v.limit_length(1.0) if v.length() > 0.1 else Vector3.ZERO
## Walls stand on the edge nearest to where you look. While you draw a line they keep to the side it began with.
func _wall_at(p: Vector3) -> Array:
	var t := Factory.tile(p); var f := Vector2(p.x * 0.5 - t.x, p.z * 0.5 - t.y); var best := []; var bd := 9.0
	for q in [[t, 0, f.x], [t + Vector2i(1, 0), 0, 1.0 - f.x], [t, 1, f.y], [t + Vector2i(0, 1), 1, 1.0 - f.y]]: if q[2] < bd and (drag.x == 9999 or q[1] == _edge): bd = q[2]; best = [q[0], q[1]]
	return best
var _edge := 0; var _kit_rot := -1
func tile_at(p: Vector3) -> Vector2i:
	if build != "" and Data.BUILDINGS[build].get("layer", 0) == 2: return _wall_at(p)[0]
	var n: int = Data.BUILDINGS[build].size if build != "" else 1; return Vector2i(floori((p.x - n + 1.0) / 2.0 + 0.0), floori((p.z - n + 1.0) / 2.0 + 0.0))

## [height of the floor, the building of that tile or null], and a third entry where no body can stand: in or too close to something solid.
func surface(p: Vector3, step := Solid.STEP) -> Array:
	var g: float = w.terrain.height(p.x, p.z); var b: Factory.B = w.fac.at(Vector2i(floori(p.x * 0.5), floori(p.z * 0.5)))
	var k: float = w.fac.deck(p, step); if not is_nan(k) and (p.y + step >= k or b == null): g = maxf(g, k)
	if b and not b.data.has("xf"): b = null
	if b and b.kind == "belt": g = maxf(g, b.data.xf.origin.y + (0.07 if w.pool.nat.deep(p).x > 0.0 else 0.40))   # you wade in a stream and step up on its banks
	var s: Vector2 = solid.ground(p, step); g = KeepWalls.floor_at(w.terrain, p, step, maxf(g, s.x)); return [g, b, true] if s.y > 0.0 else [g, b]

## Height of the ground or of a mosaic floor there, whatever stands on it.
func _low_at(p: Vector3) -> float: var k: float = w.fac.deck(p); return maxf(w.terrain.height(p.x, p.z), -INF if is_nan(k) else k)

## How fast you go at most.
func _best(sneak: bool) -> float:
	var run: bool = held("run") and not sneak and not bound and act == 0 and w.mod("run") > 0.0; var sp: float = (SNEAK if sneak else (RUN if run else WALK)) * pace * w.mod("pace")
	if run: for f: Feature in w.features.values(): sp *= f.pace()
	return sp
func _physics(dt: float) -> void:
	var wd := wish(); var sneak := held("sneak"); var s := surface(pos); var swerve := angle_difference(_yaw, yaw); var whole := dt; _yaw = yaw; _heavy = heavy()
	if on == 0 and not _over and pos.y < w.terrain.level - 0.05 and w.terrain.frozen(p2()) and not w.dry(pos): _surface_up(whole, sneak); return
	if not _over and _swim(dt, wd, swerve, s[0]): return
	if _over or _climbs(wd): dt -= _vault(dt); s = surface(pos)
	elif _grips(wd): dt -= _climb(dt, wd); s = surface(pos)
	if dt <= 0.0: _face(whole, wd); _pose(whole, sneak, false, false, 0.0); return
	var slow := sneak and grounded and gait.mode() != NativeGait.SLIDE and Vector2(vel.x, vel.z).length() <= Data.GAIT.slide_from; var sp := _best(slow)
	var sand: bool = not w.terrain.is_rock(pos.x, pos.z) and s[1] == null; if sand and grounded and not slow: sp *= 0.88
	_wade = clampf(w.pool.deep(pos), 0.0, 1.4) if grounded else 0.0; if _wade > 0.0: sp *= 1.0 - 0.42 * minf(_wade, 1.0)
	push = Vector3.ZERO
	if grounded and s[1] and s[1].kind == "belt": push = BuildView.dirv(s[1].rot) * float(s[1].def.speed) * 10.0 * (1.0 if w.pool.nat.deep(pos).x > 0.0 else 0.0) * (Data.GAIT.brace if slow else 1.0)   # crouched one holds against it, in a slide the feet hold nothing
	elif _wade > 0.25: var c: Vector2 = w.garden.nat.stream_at(Vector2(pos.x, pos.z)); push = Vector3(c.x, 0, c.y) * minf(_wade, 1.0) * 0.6 * w.garden.rush   # a river takes you along
	var n := maxi(ceili(dt * 120.0 - 0.01), ceili((vel + push).length() * dt / PIECE)); var up: float = w.terrain.height(pos.x + wd.x, pos.z + wd.z) - pos.y
	var sea := water()
	for i in n:
		_piece(dt / n, wd.rotated(Vector3.UP, -swerve * (n - 1 - i) / n), swerve / n, sp, up)
		if not grounded and pos.y < sea - Data.FLOOD.stand and i < n - 1 and _swim(dt * (n - 1 - i) / n, wd, swerve * (n - 1 - i) / n, surface(pos)[0]): return   # in the middle of a picture, so a fall goes as deep at every rate
	_face(whole, wd); _pose(whole, sneak, wd.length() > 0.1, sand, pos.y - _low_)
	if gait.mode() in [NativeGait.SLIDE, NativeGait.SURF]: _scrape(dt, sand)

## Under the ice, which only happens to whoever was in the water as it formed, or came into a corner of it: up onto it, gently.
func _surface_up(dt: float, sneak: bool) -> void:
	swims = false; gait.let_go(); vel = Vector3.ZERO; push = Vector3.ZERO; _wade = 0.0; var top: float = w.terrain.level
	pos.y = move_toward(pos.y, top, maxf(1.5, (top - pos.y) * 3.0) * dt); grounded = pos.y >= top - 0.05; _low_ = pos.y; ground_speed = 0.0
	_face(dt, Vector3.ZERO); _pose(dt, sneak, false, false, 0.0)

# ---------------------------------------------------------------- momentum
## The velocity is made by NativeGait, which knows no world. Here is what the body touches and where it may go: in pieces of 0.3 m at most, so
## nothing is passed through however fast one is.
const PIECE := 0.3; const TALL := Solid.TALL; const STICK := 27.0   ## the longest step in one go, metres from feet to crown, m/s at which land may fall away under feet that stay on it
var gait := _new_gait()      ## breaths(), most(): what is left for dashes and jumps in the air, 2.4 while the third comes back
var _yaw := 0.0; var _heavy := false; var _wade := 0.0; var _low_ := 0.0; var _wall := Vector3.ZERO; var _gap := 0.0   ## where you looked a frame ago; see `heavy`; water over the feet; height of the floor below; way out of the wall beside you, metres to it
var _over := []              ## [from, to, seconds of it, how long, velocity after it, where you are] while you climb over something
static func _new_gait() -> NativeGait: var g := NativeGait.new(); g.setup(Data.GAIT, Data.SWIM); return g
## Then there is only walking, jumping and climbing over things.
func heavy() -> bool: return bound or pace < 1.0 or w.full() or w.mod("run") <= 0.0
func _ask() -> int: return (NativeGait.LOW if held("sneak") else 0) | (NativeGait.HEAVY if _heavy else 0) | (NativeGait.FLOWN if launched else 0) | (NativeGait.HOP if _hops() else 0)
## The held key jumps at every landing, but only where a press would get through, see command("jump").
## One that brought you up a wall does so again only once it was let go, or you would hop off the top.
var _climbed := false
func _hops() -> bool:
	if not held("jump"): _climbed = false
	return held("jump") and not _climbed and _afoot() and stands() and not bound and not idle() and not tumbling and not guide.is_valid() and not sky.on()
## Running as serpents hear it: fast on open ground, whatever the legs do. The leaps between two steps count, a wall or a slope one glides down does not.
func _loud() -> bool:
	if ground_speed <= 5.0 or not stands() or vehicle or worm or dead or tumbling or launched or guide.is_valid(): return false
	return gait.mode() in [NativeGait.GROUND, NativeGait.SLIDE] or gait.mode() == NativeGait.AIR and gait.aloft() < 1.0

func _jump() -> void:
	if _over: return
	if clings(): _climbed = false; vel = gait.kick(vel, _wall); Sfx.play("cloth", pos); return
	if swims:
		if (gait.dived() or not _climbs(wish(), true)) and dives(): gait.want()
		return
	var may := not decked() and not bound; _heavy = heavy(); if may and not launched and _climbs(wish(), true): return
	if grounded or gait.late() and not launched: vel = gait.leap(vel, _wade, RUN); _left(); return
	if not bound and not _heavy and not launched and vel.y * float(Data.GAIT.early) + pos.y > _low_:   # or it is for the ground, which is near
		if may:
			var n := _wall if gait.mode() == NativeGait.WALL else _beside_wall(); var v: Vector3 = gait.kick(vel, n) if n else vel; if v != vel: vel = v; Sfx.play("cloth", pos); w.fx.burst("step", pos - n * _gap); return
		if vel.y * float(Data.GAIT.early) + pos.y > water():   # over water a press on the way in is for the leap out of it
			if gait.may_air(): vel = gait.air_jump(vel); Sfx.play("cloth", pos); w.fx.burst("step", pos); return
			if not gait.aired(): w.hud.gasps()
	gait.want()
func _left() -> void: grounded = false; Sfx.play("cloth", pos)
func _dash() -> void:
	var wd := wish(); if swims: _surge(wd)
	else: vel = gait.dash(vel, wd if wd.length() > 0.1 else -fwd(), grounded)
	_unward(); dodge_t = Data.GAIT.unhurt; act = 0; Sfx.play("cloth", pos); Sfx.play("swing", pos, 0.35, 0.8); if grounded and not swims: w.fx.burst("land", pos)
## A blow carries you forward, but nobody gets faster than a run by hitting the air.
func _lunge(by: float) -> void: vel += fwd() * clampf(RUN + 1.4 - vel.dot(fwd()), 0.0, by)

func _piece(h: float, wd: Vector3, yawed: float, sp: float, up: float) -> void:
	var f := Vector3.ZERO; var m := gait.mode(); var surfs := not grounded and m == NativeGait.SURF; _wall = Vector3.ZERO
	if grounded and _built: f = Vector3.UP
	elif grounded or surfs:
		var o: Vector4 = w.terrain.nat.face(pos.x, pos.z); f = Vector3(o.x, o.y, o.z)
		if grounded and o.y < Data.GAIT.floor: f = Vector3(o.x, 0.0, o.z).normalized() * 0.72 + Vector3.UP * 0.6939   # who stands on a ramp does not slide on it
	elif not _heavy and not launched and Vector2(vel.x, vel.z).length() > Data.GAIT.wall_from * 0.7: _wall = _beside_wall(true)
	_stride(h, wd, sp, up, f, _wall, yawed); if surfs and gait.mode() == NativeGait.GROUND: grounded = true
	var mv: Vector3 = gait.way() + push * h
	if gait.mode() == NativeGait.WALL: mv -= _wall * clampf((_gap - 0.45) * minf(h * 14.0, 1.0), -3.0 * h, 3.0 * h)   # it bends, you keep to it
	_go(mv, h)
var _built := false          ## the floor under the feet is built
const HAIR := 0.005          ## metres a head may be in a roof before somebody must have built it into them. Nobody gets that far by themselves
## Where the body gets to and what it meets there.
func _go(mv: Vector3, h: float) -> void:
	var was := pos; var level := Vector3(mv.x, 0, mv.z); var to: Vector3 = _past(feet.go(pos, level, _low_at(pos), w.ents.now))[0]; vel = turned(vel, to - was - level, h)
	if mv.y > 0.0 and feet.loose == 0: var most := maxf(solid.head(to) - TALL - was.y, 0.0); if mv.y > most: mv.y = most; vel.y = minf(vel.y, 0.0)   # a beam
	to.y += mv.y; var top := _ceiling(to)
	var free := was.y + TALL > _ceiling(was) + HAIR
	if free: vel.y = minf(vel.y, 0.0); to.y = minf(to.y, was.y)   # a roof somebody built into you lets you go wherever that is not up
	elif to.y + TALL > top + HAIR:
		if vel.y <= 0.0 or was.y + TALL > top + HAIR or _ceiling(was) > top: to = Vector3(was.x, to.y, was.z); vel.x = 0.0; vel.z = 0.0; top = _ceiling(to)   # the edge of a roof
		if to.y + TALL > top: to.y = maxf(top - TALL, minf(was.y, to.y)); vel.y = minf(vel.y, 0.0)
	var f: float = surface(to, Solid.STEP + maxf(was.y - to.y, 0.0))[0]; var land: bool = f <= w.terrain.height(to.x, to.z) + 0.001; var surfs := not grounded and gait.mode() == NativeGait.SURF
	if swims: _bed(was, to, f, free, h); return
	if land:
		var o: Vector4 = w.terrain.nat.face(to.x, to.z)
		if o.y < Data.GAIT.floor + (0.03 if surfs else 0.0): _built = false; _steep(was, to, o, f, h); return
	if not free and f > was.y + 0.01 and f - sink + TALL > _ceiling(to) + HAIR * 0.5: to = Vector3(was.x, minf(was.y, to.y), was.z); vel.x = 0.0; vel.z = 0.0; f = surface(to)[0]; land = f <= w.terrain.height(to.x, to.z) + 0.001   # no step up into a roof
	_low_ = f - sink; var drop := to.y - _low_
	if drop <= 0.0 or grounded and vel.y <= 0.0 and drop < 0.45 and (not land or drop < STICK * h): _built = not land; pos = Vector3(to.x, _low_, to.z); _touch(pos)
	else: pos = to; grounded = false
## What is left of a velocity when something put the body `by` beside where it would have been, within so many seconds: it loses what led into that, and no more.
static func turned(v: Vector3, by: Vector3, h: float) -> Vector3:
	var far := by.length(); if far < 0.0001: return v
	var n := by / far; return v - n * clampf(v.dot(n), -far / h, 0.0)
## A few centimetres aside, off a face.
func _aside(from: Vector3, by: Vector3) -> Vector3: return _past(feet.by(from, by, feet.loose))[0]
## On land too steep to stand on. Who comes fast or through the air meets it as a face, who walks climbs it slowly.
func _steep(was: Vector3, to: Vector3, o: Vector4, f: float, h: float) -> void:
	var nat: NativeTerrain = w.terrain.nat; var out := Vector3(o.x, 0, o.z).normalized(); var hv := Vector3(vel.x, 0, vel.z)
	if grounded and not gait.dashing() and hv.length() < maxf(Data.GAIT.surf_from, _best_ + 1.0) and not (hv.length() > Data.GAIT.slide_from and not _heavy and held("sneak")):
		var tan_ := sqrt(1.0 - o.y * o.y) / o.y; var into := -hv.dot(out); var most := _best_ / (1.0 + 1.1 * tan_)
		if into > most: var back := out * (into - most); vel += back; to = _aside(to, back * h); f = surface(to)[0]
		_low_ = f - sink; if to.y - _low_ > minf(0.45, STICK * h): grounded = false; pos = to; return
		pos = Vector3(to.x, _low_, to.z); _touch(pos); return
	var surfs := not grounded and gait.mode() == NativeGait.SURF; var way := Vector2(vel.x, vel.z); var touched := false; var n := Vector3(o.x, o.y, o.z); var y := maxf(o.w + nat.clear(to.x, to.z, way) / o.y, f)
	for i in 4:
		var deep := y - to.y; if deep <= 0.001: break
		touched = true; to = _aside(to, Vector3(o.x, 0, o.z) * deep * o.y); to.y += deep * o.y * o.y
		o = nat.face(to.x, to.z); n = Vector3(o.x, o.y, o.z); y = maxf(o.w + nat.clear(to.x, to.z, way) / o.y, surface(to)[0])
	_low_ = y
	if not touched:
		if surfs and (to.y - y) * o.y < 0.3 and vel.dot(n) < 0.5: to.y = y; touched = true   # it stays on the face over its bumps
		else: pos = to; grounded = false; return
	if y - to.y > 0.4: to = Vector3(was.x, maxf(was.y, surface(was)[0]), was.z)   # a corner: no further
	else: to.y = maxf(to.y, y)
	pos = to; f = surface(pos)[0] - sink; var near := pos.y - f < 0.45; vel = gait.meet(vel, n, near); if launched: _ended(pos)
	if near and gait.mode() == NativeGait.GROUND: _low_ = f; pos.y = f; _touch(pos)
	else: grounded = false
var _best_ := WALK           ## how fast the legs go now

## Metres from there to the face of the wall of a room at the edge of the tile that way, INF for none.
const PANE := 0.15           ## metres from the edge of its tile to the face of such a wall
func panel(at: Vector3, d: Vector3) -> float: var x := at.x if d.x else at.z; var gap := absf((floorf(x * 0.5) + (1.0 if d.x + d.z > 0.0 else 0.0)) * 2.0 - x); return maxf(gap - PANE, 0.0) if w.fac.wall(at + Vector3.UP, at + Vector3.UP + d * (gap + 0.05), false) else INF
## The way out of the nearest wall within reach of a body in the air, or ZERO: rooms as squarely as they stand, buildings as they look, cliffs rounded.
## aside: only what one could run along. hands: what they hold on to, which may be narrower and less steep.
func _beside_wall(aside := false, by_hands := false) -> Vector3:
	var far: float = Data.GAIT.climb_reach if by_hands and clings() else Data.GAIT.reach; _rock = false; var best := Vector3.ZERO; _gap = far; var hv := Vector3(vel.x, 0, vel.z).normalized(); if feet.loose: return best
	if not w.fac.shell.is_empty(): for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		if aside and absf(hv.dot(d)) > 0.8: continue
		var gap := panel(pos, d); if gap < _gap: best = -d; _gap = gap
	var s: Vector3 = solid.hold(pos, _gap) if by_hands else solid.beside(pos, _gap); var n := Vector3(s.x, 0, s.z); if s and not (aside and absf(hv.dot(n)) > 0.8): best = n; _gap = s.y
	var o: Vector4 = w.terrain.nat.wall(pos, far, Data.GAIT.climb_to if by_hands else Data.GAIT.ramp); if o.w > 0.0 and o.y < _gap: best = Vector3(o.x, 0, o.z); _gap = o.y; _rock = true
	return best
var _rock := false           ## it is land and not built
## How high the roof of a room over that place is, for whoever is below it. Buildings: `NativeSolid.head`.
func _ceiling(p: Vector3) -> float:
	if w.fac.shell.is_empty() or Data.below(p.x): return w.terrain.nat.ceiling(p.x, p.z)
	var r: Factory.B = w.fac.piece(Factory.tile(p), 1); return r.level + Data.ROOM_H if r and p.y + 0.55 < r.level + Data.ROOM_H else INF
## The same with whatever hangs or stands there.
func _above(p: Vector3) -> float: return minf(_ceiling(p), solid.head(p))
## Does what you go towards end so near above the feet that you climb over it? pressed: with a jump, else only in the air or while the key is held.
func _climbs(wd: Vector3, pressed := false) -> bool:
	if bound or launched or wd.length() < 0.1 or gait.mode() == NativeGait.SURF and not grounded or (grounded or swims) and not pressed and not held("jump"): return false
	var way := wd.normalized(); if (gait.mode() == NativeGait.WALL or clings()) and way.dot(_wall) > -0.7: return false
	for far: float in [0.45, 0.85]:
		var q := pos + way * far; var top: float = solid.ground(Vector3(q.x, pos.y + Data.GAIT.vault.y, q.z), 0.0).x
		if not w.fac.shell.is_empty():
			var e: Factory.B = w.fac.wall(pos + Vector3.UP * 0.1, q + Vector3.UP * 0.1); if e: top = maxf(top, e.level + Data.ROOM_H)
			var r: Factory.B = w.fac.piece(Factory.tile(q), 1); if r and _ceiling(q) < INF and _ceiling(pos) == INF: top = maxf(top, r.level + Data.ROOM_H + 0.25)
		var y: float = w.terrain.height(q.x, q.z); if y > top and y - pos.y > Data.GAIT.vault.x and (w.terrain.nat.face(q.x + way.x * 0.45, q.z + way.z * 0.45) as Vector4).y > Data.GAIT.floor and (w.terrain.nat.face(pos.x + way.x * far * 0.5, pos.z + way.z * far * 0.5) as Vector4).y < Data.GAIT.ramp: top = y   # the lip of a cliff
		var rise := top - pos.y; if rise < Data.GAIT.vault.x or rise > Data.GAIT.vault.y: continue
		var to := q + way * 0.45; to.y = top + 0.1; var s := surface(to); if s.size() > 2 or s[0] > top + 0.6: continue
		to.y = s[0] if s[0] > top - 0.3 else top + 0.02; if minf(_above(pos), minf(_above(q), _above(to))) < to.y + TALL or w.fac.wall(Vector3(pos.x, to.y + 0.3, pos.z), to + Vector3.UP * 0.3): continue
		var k := inverse_lerp(Data.GAIT.vault.x, Data.GAIT.vault.y, rise); var hv := Vector3(vel.x, 0, vel.z); if hv.dot(way) < Data.GAIT.vault_out: hv = way * float(Data.GAIT.vault_out)
		var bend := 1.5; if not _free(pos, to, bend): bend = 3.0; if not _free(pos, to, bend): continue   # straight over it, or up first and then over
		_over = [pos, to, 0.0, lerpf(Data.GAIT.vault_time.x, Data.GAIT.vault_time.y, k), hv, pos, bend]; swims = false; gait.let_go(); gait.forget(); Sfx.play("cloth", pos); return true
	return false
## Where a body that climbs from a to b is after that part of the time. bend: how much later it goes over than up.
static func _arch(a: Vector3, b: Vector3, k: float, bend: float) -> Vector3: var q := a.lerp(b, pow(k, bend)); q.y = lerpf(a.y, b.y, sin(k * PI * 0.5)); return q
## Nothing solid on that way? Who is in something already may always get out.
func _free(a: Vector3, b: Vector3, bend: float) -> bool: return feet.loose != 0 or not range(1, 24).any(func(i): return solid.caught(_arch(a, b, i / 24.0, bend), Solid.STEP))
## A part of the way over it. -> the seconds that took.
func _vault(dt: float) -> float:
	var o := _over; if pos.distance_to(o[5]) > 0.5: _over = []; return 0.0   # something else took you elsewhere
	var by := minf(dt, o[3] - o[2]); o[2] += by; var k: float = o[2] / o[3]; var a: Vector3 = o[0]; var b: Vector3 = o[1]; pos = _arch(a, b, k, o[6]); pos.y = maxf(pos.y, w.terrain.height(pos.x, pos.z)); o[5] = pos; vel = o[4]; grounded = false; dodge_t = maxf(0.0, dodge_t - by); _low_ = pos.y
	if k >= 1.0: _over = []; pos = b; var f: float = surface(pos)[0]; grounded = pos.y - f < 0.05; _low_ = f; _built = true; vel = gait.touch(vel, Vector3.UP, _ask()) if grounded else vel; Sfx.play("step_rock", pos, 0.5)
	return by
# ---------------------------------------------------------------- hand over hand
## On a wall too high to get over in one go. Rock takes you as you walk into it, what is built when you jump at it and hold the key.
func clings() -> bool: return gait.mode() == NativeGait.CLIMB
## Do the hands have hold of a wall, or get it now?
func _grips(wd: Vector3) -> bool:
	if clings(): return true
	if wd.length() < 0.5 or _heavy or bound or launched or swims or _built and grounded or act or lmb or rmb or build != "" or removing or gait.dashing() or do_t > 0.0 or kneel_t > 0.0 or held("sneak"): return false
	var way := wd.normalized()
	_out_by = 0.45
	if grounded:
		var o: Vector4 = w.terrain.nat.wall(pos, Data.GAIT.reach, Data.GAIT.climb_from); if o.w == 0.0 or way.x * o.x + way.z * o.z > -0.7 or w.terrain.height(pos.x - o.x * 1.2, pos.z - o.z * 1.2) < pos.y + Data.GAIT.climb_tall or solid.beside(pos, o.y): return false
		_wall = Vector3(o.x, 0, o.z); _rock = true
	else:
		if gait.mode() not in [NativeGait.AIR, NativeGait.WALL] or vel.y > Data.GAIT.climb_catch or not held("jump") or pos.y - surface(pos)[0] < 0.2: return false
		_wall = _beside_wall(false, true); if _wall == Vector3.ZERO or way.dot(_wall) > -0.7: return false
	if _rock and Data.apart(pos.x) or not gait.grab(_rock): return false   # the rock of the caverns is there to be dug, and cloud holds no hand
	grounded = false; _climbed = held("jump"); drop_work(); Sfx.play("cloth", pos); return true
var _reached := 0.0          ## metres since the last hold
var _out_by := 0.45            ## metres from the wall. Under a ledge the body hangs out as far as the arms go, to get past it
## A part of the way along a wall. -> the seconds until that was over.
func _climb(dt: float, wd: Vector3) -> float:
	var n := maxi(1, ceili(dt * 120.0 - 0.01)); var h := dt / n; _wall = _beside_wall(false, true)
	for i in n:
		if _wall == Vector3.ZERO or _heavy or bound or held("sneak"): gait.let_go(); return h * i
		var into := -wd.dot(_wall); var side := wd + _wall * into; if side.length() < absf(into) * 0.6: side = Vector3.ZERO; into = wd.length() * signf(into)   # who looks a little aside still goes straight up
		var was := pos; var rock := _rock; var out := _wall
		if rock: var o: Vector4 = w.terrain.nat.face(pos.x - _wall.x * _gap, pos.z - _wall.z * _gap); out = Vector3(o.x, o.y, o.z)   # up along the rock, which leans
		vel = gait.climb(h, vel, out, side + (Vector3.UP - out * out.y).normalized() * into, held("run"), rock)
		if not clings(): w.hud.gasps(); return h * i
		_go(gait.way() - _wall * clampf((_gap - _out_by) * minf(h * 14.0, 1.0), -3.0 * h, 3.0 * h), h)
		if rock and into < 0.0 and pos.y - _low_ < 0.05 and (w.terrain.nat.face(pos.x, pos.z) as Vector4).y > Data.GAIT.climb_to: gait.let_go(); return h * (i + 1)   # the steep foot of a cliff: too steep to stand on, but no wall any more, and the hands would hold one above it for good
		var stuck: bool = into > 0.3 and pos.y - was.y < gait.way().y * 0.3; _out_by = move_toward(_out_by, 0.95 if stuck else 0.45, h * (2.0 if stuck else 0.6))
		if grounded:
			if into <= 0.0: return h * (i + 1)
			grounded = false; gait.grab(true)   # past a ledge under the feet, or off the ground
		_wall = _beside_wall(false, true)
		if _wall == Vector3.ZERO and not (rock and pos.y - w.terrain.height(pos.x, pos.z) < 1.2): pos = was; vel = Vector3.ZERO; _wall = _beside_wall(false, true)   # there is nothing to hold on to. Where rock gets less steep the feet take over
		_reached += pos.distance_to(was); if _reached > 0.8: _reached = 0.0; Sfx.play("step_rock", pos, 0.25)
	return dt
var _dust := 0.0             ## metres since the last cloud
## What a slide leaves behind.
func _scrape(dt: float, sand: bool) -> void:
	_dust += ground_speed * dt; if _dust < 1.1: return
	_dust = 0.0; w.fx.burst("step", pos); w.tv.stamp(pos, atan2(-vel.x, -vel.z), 0.5, 1.2, 0.07, 0.04); Sfx.play("sift" if sand else "cloth", pos, 0.4)
## How high open water stands, that of the flood too. -INF: there is none, or `at` is on the dry road through it. What runs in belts is another thing.
func water(at := pos) -> float: return -INF if w.dry(at) else maxf(w.fac.water, w.garden.level if w.garden.level > -90.0 else -INF)
## In deep water. low: how high the ground is there, or the roof. Says whether you swim: then nothing else moves you, and your hands are busy.
func _swim(dt: float, wd: Vector3, yawed: float, low: float) -> bool:
	var y := water(); var was := swims; _foots = _foots and (was or grounded and y - low > Data.FLOOD.stand); swims = Flood.swims(y - low - (Data.SWIM.foot if _foots and not was else 0.0), was and not _foots) and (was or pos.y < y - Data.FLOOD.stand and vel.y <= 0.0)
	if not swims or was and not gait.dived() and _climbs(wd): return false
	if not was:
		_over = []; set_build(""); drop_work(); drop_deeds()
		if launched: _ended(pos)
	_foots = false; var S := Data.SWIM; var free := _loose(); var runs := held("run") and not _heavy; var top: float = (S.run if runs else S.pace) * float(pace > 0.0) * w.mod("pace"); var to := _strokes_to(wd); push = Vector3.ZERO; _wade = 0.0
	if w.fac.water == -INF: var c: Vector2 = w.garden.nat.stream_at(Vector2(pos.x, pos.z)); push = Vector3(c.x, 0, c.y) * 0.6 * w.garden.rush   # a river takes you along
	var n := maxi(ceili(dt * 120.0 - 0.01), ceili((vel + push).length() * dt / PIECE)); var h := dt / n
	for i in n:
		var back := -yawed * (n - 1 - i) / n; if not swims: _piece(h, wd.rotated(Vector3.UP, back), yawed / n, _best(false), 0.0); continue   # out of the water by now
		vel = gait.swim(h, vel, to.rotated(Vector3.UP, back), top, y - pos.y, free); if gait.mode() != NativeGait.SWIM: swims = false; grounded = false
		_go(gait.way() + push * h, h)
	if swims: grounded = true
	dodge_t = maxf(0.0, dodge_t - dt); ground_speed = Vector2(vel.x, vel.z).length(); _strokes += dt
	var face := wd if wd.length() > 0.1 else fwd(); body_yaw = lerp_angle(body_yaw, atan2(-face.x, -face.z), 1.0 - exp(-dt * (6.0 if wd.length() > 0.1 or seeing() else 0.0))); anim = manner if manner else Figures.SWIM
	if ground_speed > 1.0 and fmod(_strokes, 1.45) < dt: Sfx.play("splash", pos, 0.07 if gait.dived() else 0.16)
	return true
var _strokes := 0.0   ## seconds, for what one hears of them
var _foots := false   ## the feet of whoever rests at the top have found a bank or a cliff: they walk up it as on land, and out into a little deeper water than others before they swim again. Without both one would swim and stand by turns
## Where somebody in the water wants to go: level at the top, where they look below it, and up and down by the keys.
func _strokes_to(wd: Vector3) -> Vector3:
	if not dives(): return wd
	var to := wd; if gait.dived(): var along := wd.dot(fwd()); to += fwd() * along * (cos(pitch) - 1.0) + Vector3.UP * along * sin(pitch)
	return (to + Vector3.UP * (float(held("jump")) - float(held("sneak")))).limit_length(1.0)
func _surge(wd: Vector3) -> void:
	var to := _strokes_to(wd); var downward: bool = gait.dived() or to.y < -0.1; if downward and to.length() < 0.1: to = fwd() * cos(pitch) + Vector3.UP * sin(pitch)
	vel = gait.surge(vel, to if downward else wd if wd.length() > 0.1 else fwd(), downward)
## A floor is only something in the way of whoever swims: one glides along it, and off whatever is steep.
func _bed(was: Vector3, to: Vector3, f: float, free: bool, _h: float) -> void:
	var from := to; var top := not gait.dived() and to.y > water() - Data.FLOOD.swim and Vector2(vel.x, vel.z).length() < Data.GAIT.surf_from
	for i in 0 if top else 4:
		var o: Vector4 = w.terrain.nat.face(to.x, to.z); var deep := o.w - to.y; if deep <= 0.001: break
		var n := Vector3(o.x, o.y, o.z); to = _aside(to, Vector3(o.x, 0, o.z) * deep * o.y); to.y += deep * o.y * o.y; vel -= n * minf(vel.dot(n), 0.0)
	if to != from: f = surface(to)[0]
	_foots = top and f > maxf(to.y, water() - Data.SWIM.eyes) - 0.02; if f > to.y: to.y = f; vel.y = maxf(vel.y, 0.0)
	if to.y > was.y + 0.6 or not free and feet.loose == 0 and to.y > was.y + 0.01 and to.y + TALL > _above(to) + HAIR * 0.5: to = Vector3(was.x, maxf(was.y, surface(was)[0]), was.z); vel = Vector3.ZERO   # a corner, or no room over it
	pos = to; _low_ = f
## What the legs make of a wish, the same on the ground and on the deck. up: metres it rises within the next one. floor, wall: the way out of what is touched.
func _stride(dt: float, wd: Vector3, sp: float, up: float, floor_ := Vector3.UP, wall := Vector3.ZERO, yawed := 0.0) -> void:
	if only == Arms.SPEAR_SET: sp *= 0.1
	elif act == Figures.HEAVY or anim & 31 == Figures.MINE or kneel_t > 0.0: sp *= 0.25
	elif anim & 31 == Figures.BLOCK or act: sp *= 0.55
	_best_ = sp; if grounded: sp /= 1.0 + maxf(0.0, up) * 1.1
	dodge_t = maxf(0.0, dodge_t - dt); if not grounded and floor_ == Vector3.UP: floor_ = Vector3.ZERO
	if grounded and gait.mode() == NativeGait.SURF: vel = gait.touch(vel, floor_, _ask())
	vel = gait.step(dt, vel, wd, yawed, sp, floor_, wall, _wade, _ask()); if grounded and gait.mode() == NativeGait.AIR: _left()
## Feet on the floor at `at`.
func _touch(at: Vector3) -> void:
	if not grounded:
		if vel.y < -7.0: w.fx.burst("land", at); Sfx.play("land", pos); trauma = maxf(trauma, minf(0.6, -vel.y * 0.02)); if on == 0: w.tv.stamp(at, yaw, 0.5, 0.5, 0.14, 0.06)
		_dip_v -= minf(-vel.y * 0.16, 3.0); var o: Vector4 = w.terrain.nat.face(at.x, at.z) if on == 0 and not _built else Vector4(0, 1, 0, 0); vel = gait.touch(vel, Vector3(o.x, o.y, o.z), _ask())
	if launched: _ended(at)
	vel.y = 0.0; grounded = true
## The flight from a palm catapult is over.
func _ended(at: Vector3) -> void: launched = false; Net.send("landed", [Vector2(at.x - air_from.x, at.z - air_from.z).length()])
## Where hips and chest turn to.
func _face(dt: float, wd: Vector3) -> void:
	ground_speed = Vector2(vel.x, vel.z).length(); if clings(): body_yaw = lerp_angle(body_yaw, atan2(_wall.x, _wall.z), 1.0 - exp(-dt * 14.0)); return
	var face := wd if act == 0 and not rmb and not lmb else fwd(); if face == wd and ground_speed > 1.0 and gait.mode() >= NativeGait.SLIDE: face = vel / ground_speed   # a slide, a ramp, a wall: the way one goes
	if face.length() > 0.1: body_yaw = lerp_angle(body_yaw, atan2(-face.x, -face.z), 1.0 - exp(-dt * 20.0))
	elif seeing():   # standing: the hips follow once the eyes have gone far enough
		var off := absf(angle_difference(body_yaw, yaw)); if off > 0.7: turning = true
		if turning: body_yaw = rotate_toward(body_yaw, yaw, dt * (3.0 + off * 6.0)); turning = off > 0.08
	elif weapon == 1:   # sword drawn and standing: turn on the spot once the eyes have gone far enough
		var off := absf(angle_difference(body_yaw, yaw)); if off > 1.0: turning = true
		if turning: body_yaw = rotate_toward(body_yaw, yaw, dt * 5.0); turning = off > 0.12

var push := Vector3.ZERO   ## what the water underfoot adds, m/s
const EDGE := 1000.0         ## metres to the end of the world
var solid := NativeSolid.new()   ## where buildings are in the way, see World.solid
var feet: Solid: get = _get_feet   ## what they walk on, see Solid.go
func _get_feet() -> Solid:
	if feet == null: feet = Solid.new(solid, w.fac, func(a: Vector3, b: Vector3) -> bool: return w.fac.wall(a, b) != null or _mouth(a, b))
	return feet
## A stream presses whoever is in it against the machine it runs into, and not onto the narrow ledge at its foot.
func _mouth(a: Vector3, b: Vector3) -> bool:
	var t := Factory.tile(a); var s: Factory.B = w.fac.at(t); if s == null or s.kind != "belt" or Factory.tile(b) != t + Factory.DIRS[s.rot]: return false
	var d := BuildView.dirv(s.rot) * 0.6
	var m: Factory.B = w.fac.at(Factory.tile(b)); return m != null and m.data.get("firm", false) and a.y < s.data.xf.origin.y + 1.0 and solid.ground(b + d, Solid.STEP).y > 0.0
## Up or down by so much, and up no further than what is over the head. -> how high above the feet the floor may be now:
## as high as it was for the way along the ground before. Else an edge one just came over is a wall after a fall of a few centimetres, and one is in it.
func _rise(by: float) -> float:
	if by > 0.0 and feet.loose == 0:
		var most := maxf(KeepWalls.head_at(w.terrain, pos, solid.head(pos)) - Solid.TALL - pos.y, 0.0); if by > most: by = most; vel.y = 0.0
	pos.y += by; return Solid.STEP + maxf(0.0, -by)
## Along the ground, sliding along whatever is in the way. Says which ways were free, as 1 or 0.
func _slide(mv: Vector3) -> Vector3: var r := _past(KeepWalls.body(w.terrain, pos, feet.go(pos, mv, _low_at(pos), w.ents.now))); pos = r[0]; return r[1]
## The same for a body at `from`, whoever it belongs to: [where it comes to, which ways were free]. Caught in something solid nothing holds it.
func slid(from: Vector3, mv: Vector3) -> Array: return _past(KeepWalls.body(w.terrain, from, feet.by(from, mv, 2 if solid.caught(from, Solid.STEP) else 0)))
## Round what grows and stands about.
func _past(r: Array) -> Array:
	var at: Vector3 = r[0]; var free: Vector3 = r[1]; var past: Vector2 = w.garden.nat.round(Vector2(at.x, at.z), 0.30); for f: Feature in w.features.values(): past = f.round(past, 0.30)
	past = w.terrain.nat.hem(past, EDGE); return [Vector3(past.x, at.y, past.y), free]
## Off through the air, head over heels and unhurt, until the ground stops it. from INF: from where you stand.
func fling(v: Vector3, from := Vector3.INF) -> void:
	if dead or vehicle or worm: return
	unbind(); if from.is_finite() or not decked(): on = 0; seat = 0   # struck on the deck you fly over the deck
	set_build(""); pad_let_go(); if from.is_finite(): hop(from)
	vel = v; grounded = false; launched = false; tumbling = true; bound = true; manner = Figures.TUMBLE; target = {}
func _tumble(dt: float) -> void:
	vel.y -= G * dt; var n := maxi(1, ceili(vel.length() * dt / PIECE)); var h := dt / n; var f := -INF
	for i in n:
		var top := water() - Data.FLOOD.eyes; if pos.y < top - Data.SWIM.near: top = -INF   # the water catches who falls into it, not who is under it
		vel *= _slide(Vector3(vel.x, 0, vel.z) * h); f = maxf(surface(pos, _rise(vel.y * h))[0] - sink, top); if pos.y > f: continue
		var o: Vector4 = w.terrain.nat.face(pos.x, pos.z); var out := Vector3(o.x, o.y, o.z); if f - pos.y < 0.3 or o.y > Data.GAIT.ramp or vel.length() < 3.0: break
		var deep := minf((f - pos.y) * o.y, 1.0); _slide(Vector3(o.x, 0, o.z) * deep); pos.y += deep * o.y; vel -= out * minf(vel.dot(out), 0.0); f = surface(pos)[0]; if pos.y <= f: pos.y = maxf(pos.y, f - 0.3)   # off a cliff, not up it
	ground_speed = Vector2(vel.x, vel.z).length(); _roll_on(dt); if pos.y <= f: pos.y = f; _alight()
func _roll_on(dt: float) -> void: anim = manner; if ground_speed > 0.5: body_yaw = lerp_angle(body_yaw, atan2(-vel.x, -vel.z), 1.0 - exp(-dt * 8.0))
## The end of a flight, on the ground or on the deck.
func _alight() -> void:
	var fast := -vel.y; var wet: bool = on == 0 and (pos.y > surface(pos)[0] + 0.1 or pos.y < water() - Data.FLOOD.stand); vel.y = 0.0; grounded = true; unbind(); anim = 0; came_down.emit(); if guide.is_valid() or wet: return
	w.fx.burst("land", pos); if on == 0: w.tv.stamp(pos, yaw, 0.5, 0.5, 0.14, 0.06)
	Sfx.play("land", pos); trauma = maxf(trauma, minf(0.3, fast * 0.02))
## Led along under the ground: nothing up there reaches you.
func below() -> bool: return guide.is_valid() and pos.y < w.terrain.height(pos.x, pos.z) - 1.5
## Somewhere else at once, a step away: the picture glides after.
func hop(to: Vector3) -> void: var d := pos - to; pos = to; if d.length() < 4.0: _eye += d; _slip += Vector3(d.x, 0, d.z)
var _slip := Vector3.ZERO

## What the body does with it. drop: how far the feet are above the floor.
func _pose(dt: float, sneak: bool, walking: bool, sand: bool, drop: float) -> void:
	var before := act_t; act_t += dt * w.slow
	_clock += dt * w.slow; _chain = maxf(0.0, _chain - dt)
	if act == Figures.HEAVY and before < _beat[RAISE] and act_t >= _beat[RAISE]: w.tempo.strike(5)   # the breath before it falls
	if act in [Figures.LIGHT, Figures.HEAVY] and not _pushed and act_t >= _beat[PUSH]: _pushed = true; _lunge(_beat[SPEED])
	if _due >= 0.0 and act and act_t >= _due: _due = -1.0; _cut(act == Figures.HEAVY)
	do_t = maxf(0.0, do_t - dt); kneel_t = maxf(0.0, kneel_t - dt); if _stake.x != 9999 and kneel_t < 0.42: w.guess.act("build", ["thumper", _stake, 0]); w.fx.burst("land", w.terrain.at((Vector2(_stake) + Vector2(0.5, 0.5)) * 2.0)); trauma = maxf(trauma, 0.12); _stake = Vector2i(9999, 0)
	if act in [Figures.LIGHT, Figures.HEAVY] and act_t > _beat[DONE] or act == Figures.SMITE and act_t > Data.JAWBONE.time: act = 0; _due = -1.0
	if only == STRIKE and act != Figures.HEAVY or only == Arms.SPEAR_SET and not _still_set(): only = 0
	if _dash_wanted and not _bound(): _dash_wanted = false; command("roll")
	var a := 0; var mining := false
	if act: a = act
	elif _over: a = Figures.VAULT
	elif gait.dashing(): a = Figures.DODGE
	elif clings(): a = Figures.CLIMB
	elif not grounded and gait.mode() == NativeGait.AIR and stands() and (drop > 0.7 or launched or not (rmb and weapon == 1) and (vel.y > 2.0 or anim & 31 == Figures.FALL)): a = Figures.FALL   # from the push off until the feet touch down
	elif rmb and weapon == 1 and build == "": a = Figures.BLOCK
	elif lmb and weapon == 1 and build == "" and lmb_t > 0.20: a = Figures.WIND   # held for the slow blade: others see it coming
	elif gait.mode() == NativeGait.WALL and on == 0: a = Figures.WALL_R if vel.cross(Vector3.UP).dot(_wall) < 0.0 else Figures.WALL_L
	elif gait.mode() in [NativeGait.SLIDE, NativeGait.SURF]: a = Figures.SLIDE
	elif lmb and weapon != 1 and build == "" and not removing and on == 0: weapon = 2; a = Figures.MINE; mining = true
	elif held("kneel") or kneel_t > 0.0: a = Figures.KNEEL
	elif do_t > 0.0: a = doing
	elif sneak: a = Figures.SNEAK
	if mime: _mimes(dt, a, walking)
	if weapon == 2 and not mining and on == 0: var there := p2() + Vector2(-sin(yaw), -cos(yaw)) * 1.2; _work = Figures.PICK if w.terrain.ore_at(there) != "" else 2
	if a == Figures.WIND and anim & 31 != a: w.ents.drawn(yaw)
	anim = manner if manner else a | (tool() << 5); if lmb: lmb_t += dt
	mine_t = mine_t + dt if mining else 0.0
	if mining and fmod(mine_t + 0.17, 0.6) < dt: var hit := pos + fwd() * 1.1; w.fx.burst("spice" if w.spice.amount_at(Vector2(hit.x, hit.z)) > 0.0 else "step", hit); w.tv.stamp(hit, yaw, 0.35, 0.3, 0.06, 0.03); Sfx.play("sift", pos); w.blow(pos, fwd())
	_eggs(dt, sneak and walking and sand, a == Figures.KNEEL)

## Something gives you your place from now on, or with `what` 0 no longer: then you walk again from `at`. The host says so in `held`.
## What the numbers mean: Sim.hold.
func be_held(what: int, seat_no: int, at: Vector3) -> void:
	if what == on and (what == 0 or seat_no == seat): return
	if what == 0 and decked() and not dead and pos.is_equal_approx(at): on = 0; seat = 0; grounded = false; w.feature("village").refused(); return   # you walked there and walk on, whatever you are doing
	unbind(); _rel = Vector3.INF; if what == 0: on = 0; seat = 0; hop(at); vel = Vector3.ZERO; grounded = false; return
	if vehicle: enter(0, vpos, vyaw)
	if worm: ride(0)
	set_build(""); pad_let_go(); on = what; seat = seat_no; target = {}; swims = false
	launched = false
## Climbing on or off by yourself: shows it at once, sends the request, then asks the host how things stand. So a feature that refuses
## need not say so. `sat`: it has agreed. `at` is where you stand afterwards when getting off.
func climb(action: String, args: Array, what: int, seat_no: int, at: Vector3) -> void:
	if vehicle or worm or dead: return   # get off first: the host would keep you at the wheel
	be_held(what, seat_no, at); _say(action, args)
func _say(action: String, args: Array) -> void: sat = sat and on == 0; _asked = Net.sent + 2; Net.send(action, args); Net.send("seated")
## Onto the deck and off it on your own feet, see Village.walk. Nothing you are doing ends by that, so it is no climbing.
func tread(what: int, action: String, args: Array) -> void: _over = []; on = what; grounded = grounded and not (swims and what); swims = swims and what == 0; seat = Sim.WALKS if what else 0; sat = false; _rel = Vector3.INF; _say(action, args)
var _asked := 0   ## number of the request whose answer counts. An older one does not know yet what you did since
func told(d: Array) -> void:
	if d.size() > 4: _put(d[2]); return
	if d[3] < _asked: return
	be_held(d[0], d[1], pos if d[0] == 0 and not dead and (sat and aboard() or decked()) and pos.distance_to(d[2]) < NEAR else d[2]); sat = on != 0   # the host knows only about where your seat was, so you let go right there. The dead do not fall: they lie where it says
const NEAR := 40.0
## The same for the wheel and the back of a serpent. What the host says mostly confirms what you did yourself, else it puts you in or throws you out. An
## answer to something you have done differently since would do that too. A last word more than usual: a game seats you, whatever you are in the middle of.
var _steered := 0
func _steer(action: String, args := []) -> void: _steered = Net.sent + 1; Net.send(action, args)
func driven(d: Array) -> void:
	if d[4] < _steered and d.size() < 6: return
	if d[0] and vehicle != d[0]: enter(d[0], d[1], d[2])
	elif d[0] == 0 and vehicle == d[3]: enter(0, d[1], d[2])
func ridden(d: Array) -> void:
	if d[2] < _steered and d.size() < 4: return
	if d[0] and worm != d[0]: ride(d[0])
	elif d[0] == 0 and worm == d[1]: ride(0)
## The host puts you there whatever you are in the middle of: a game begins or is over.
func _put(at: Vector3) -> void:
	_asked = 0; if vehicle: enter(0, vpos, vyaw)
	if worm: ride(0)
	be_held(0, 0, at); unbind(); hop(at); vel = Vector3.ZERO; grounded = false; launched = false; body_yaw = yaw
## After everything else has moved, before the camera looks. Turning round is free.
func _held(dt: float) -> void:
	var s: Transform3D = w.ents.seat_at(on, seat, w.my_id); var root: Vector3 = w.ents.people.get(-on, {}).get("at", Vector3.ZERO) if on < 0 else s.origin; var rel := s.origin - root
	if _rel.is_finite(): _rel = _rel.lerp(rel, 1.0 - exp(-dt * 14.0)); pos = root + _rel   # a back sways on twos, eyes must not
	else: _rel = rel; hop(s.origin)
	vel = Vector3.ZERO; ground_speed = 0.0; grounded = false
	body_yaw = lerp_angle(body_yaw, yaw if act or lmb or rmb else s.basis.get_euler().y, 1.0 - exp(-dt * 20.0)); if dead: return
	if aboard(): _pose(dt, false, false, false, 0.0)
	else: act = 0; anim = manner if manner else Figures.CARRIED | (extra << 5 if extra == Figures.TABLETS else 0) if on < 0 else 0
var _rel := Vector3.INF   ## the seat, from the feet of whoever carries you. INF: just got there
## Where you stand after getting off: beside a vehicle, in the air at the height of the seat. From anything else you drop as you are.
func _off() -> Vector3:
	var e: Dictionary = w.ents.view.get(on, {}); if e.get("kind", "") == "chariot": return w.feature("chariots").beside(on, seat)
	if e.is_empty() or e.kind not in Data.DRIVEN: return pos
	vpos = e.pos; vyaw = e.yaw; var at := _out_of(on); at.y = _shore(at); if e.kind in Data.FLIES or w.ents.high(e) > 1.0: at.y = maxf(at.y, pos.y)
	return at

## Riding: you look, it follows. Runs here, so the worm answers at once. The server hears where it went.
func _ride(dt: float) -> void:
	trot = move_toward(trot, Data.VILLAGE.held_back if key("rein") or control and Pad.move().y > 0.4 else Data.WORM_RIDE, dt * (Data.WORM_RIDE - Data.VILLAGE.held_back) / 1.5)
	var e: Dictionary = w.ents.view.get(worm, {}); if e.is_empty(): return
	var young: bool = e.sub == "young"; var to := Sim.steer_worm(w.terrain, e.pos, e.yaw, yaw, dt, not young, Data.WORM_RIDE if young else trot, Callable() if young else w.fac.kept) if not w.feature("games").still() else Vector3(e.pos.x, e.pos.y, e.yaw); var n := Vector2(to.x, to.y)
	if not young and n.length() < Data.PLATEAU_R + 6.0 and w.terrain.is_rock(n.x, n.y): _use(); return   # home
	e.pos = n; e.yaw = to.z
	vpos = e.pos; vyaw = e.yaw; vy = 0.0; pos = w.ents.seat(e); body_yaw = e.yaw
var trot := Data.WORM_RIDE   ## m/s of the serpent you ride. Held back it lets others climb on
func ride(id: int) -> void:
	var old := worm; if id: sky.leave()
	worm = id; trot = Data.WORM_RIDE; unbind()
	if id: set_build(""); vpos = w.ents.view[id].pos if w.ents.view.has(id) else p2(); _wyaw = yaw; if w.ents.view.has(id): w.ents.mount(w.ents.view[id], pos)
	if id: return
	w.ents.release(old); vel = Vector3(-sin(vyaw), 0, -cos(vyaw)) * 11.0 + Vector3.UP * 7.0; grounded = false   # you leap off with its speed

func _eggs(dt: float, walking: bool, kneel: bool) -> void:
	rhythm = rhythm + dt if walking else maxf(0.0, rhythm - dt * 3.0); if rhythm > 60.0: rhythm = -1e9; Net.send("egg", ["egg_rhythm"])
	var L: Dictionary = w.terrain.landmarks; var q := p2()
	if kneel and q.distance_to(L.duck) < 4.0: Net.send("egg", ["egg_duck"])
	if q.distance_to(L.monkey) < 5.0: Net.send("egg", ["egg_monkey"])
	if q.distance_to(L.pyramid) < 4.0: Net.send("egg", ["egg_pyramid"])
	if q.distance_to(L.peak) < 9.0 and (w.sky.clock < 0.02 or w.sky.clock > 0.98): Net.send("egg", ["egg_night"])
	if q.distance_to(L.box) < 3.0 and held("use"):
		box_t += dt
		if box_t > 20.0: box_t = -1e9; Net.send("egg", ["egg_box"])
	elif box_t > 0.0: box_t = 0.0

## On the seventh day no harvester of yours drives, unless a serpent that was on its way is near: nobody has to stay for that.
func rests(e: Dictionary) -> bool: return w.resting() and e.get("kind", "") == "harvester" and e.sub != "lent" and not w.ents.view.values().any(func(o): return o.kind == "worm" and o.sub != "young" and not Brood.ours(o.sub) and o.state in ["approach", "emerge", "circle"] and o.pos.distance_to(e.pos) < 200.0)
func _drive(dt: float) -> void:
	var e: Dictionary = w.ents.view.get(vehicle, {}); if e.is_empty(): return
	var m := Pad.steer() if control else Vector2.ZERO; var pull := Pad.trigger("rt") - Pad.trigger("lt") if control else 0.0
	var th := float(key("throttle")) - float(key("rein")) - m.y; var st := clampf(float(key("left")) - float(key("right")) - m.x, -1.0, 1.0); if e.kind == "harvester": th += pull
	var stuck: bool = e.kind == "harvester" and w.fac.water - w.terrain.height(vpos.x, vpos.y) > Data.FLOOD.stall; if stuck: dig = false   # as Sim.stalled has it
	var halt: bool = e.kind == "harvester" and (stuck or rests(e) or w.feature("games").still()); if halt: th = 0.0; st = 0.0
	th = clampf(th, -1.0, 1.0); helm = Vector3(st, th, 0.0 if e.kind == "harvester" else clampf(float(key("climb")) - float(key("descend")) + pull, -1.0, 1.0))
	var r: PackedFloat32Array
	if e.kind == "harvester":
		if w.ents.aloft(e): vpos = e.pos; vyaw = e.yaw; dig = false; pos = e.node.position; vspd = 0.0; w.ents.ride.take(vpos, vyaw, 0.0); return
		var ch = w.feature("wrath"); if ch.holds(vehicle): _chained(e, ch.place(e), dt); return
		var big: bool = Data.GIANTS.has(e.sub); var way := Vector2(-sin(vyaw), -cos(vyaw)) * (signf(th) if th else signf(vspd)); var free := true
		var h: Vector2 = Data.GIANTS[e.sub].half if big else Vector2.ZERO; var nose := h.y - 1.0 if big else 5.0
		for x in ([h.x * -0.64, 0.0, h.x * 0.64] if big else [0.0]): free = free and not w.feature("forts").bars(vpos + way * nose + way.orthogonal() * x)   # what the crew built is met below
		r = w.ents.ride.crawl(th, st, (Sim.pace(e.sub, e.hp) * (1.0 if not dig else 0.35)) if big else (4.2 if dig else (float(Data.TOW.speed) if w.ents.pulls(vehicle) else 9.5)) * (w.gift("drive") if e.sub == "" else 1.0), free, nose, dt); vy = 0.0; if dig: trauma = maxf(trauma, 0.10)
		var hit_ := Tracks.step(w.fac.roads(), vpos, vyaw, Vector2(r[0], r[1]), r[2], Tracks.half(e.kind, e.sub), big, w.ents.hulls(vehicle)) if e.sub not in Data.LENT else [Vector2.ZERO, 0.0, 1.0]
		if hit_[2] < 1.0 or e.sub not in Data.LENT and hit_[1] != r[2]:
			if absf(r[3]) * (1.0 - float(hit_[2])) > 2.5: trauma = maxf(trauma, 0.3)
			w.ents.ride.bump(hit_[0], hit_[1], hit_[2]); r = PackedFloat32Array([hit_[0].x, hit_[0].y, hit_[1], r[3] * hit_[2]])
		if halt and absf(r[3]) < 0.4: r = PackedFloat32Array([vpos.x, vpos.y, vyaw, 0.0]); w.ents.ride.take(vpos, vyaw, 0.0)   # and does not creep down a slope
	elif e.kind == "airlifter" and w.ents.docking(e, dt): return
	elif e.kind == "boat": r = w.feature("boats").row(th, st, dt); vy = r[4]
	elif Data.BIRDS.has(e.kind): r = w.feature("wings").soar(e, dt); _over_keeps(r, dt); vy = r[4]
	else: r = w.ents.ride.fly(th, -st, clampf(float(key("climb")) - float(key("descend")) + pull, -1.0, 1.0), yaw, pitch, 0.0 if e.kind == "thopter" else (2.0 if e.hopper else 1.0), dt); _over_keeps(r, dt); vy = r[4]; e.bank = r[5]; e.nose = r[6]
	vpos = Vector2(r[0], r[1]); vyaw = wrapf(r[2], -PI, PI); vspd = r[3]
	e.pos = vpos; e.yaw = vyaw; e.x = vy if e.kind in Data.FLIES else e.x; pos = Vector3(vpos.x, maxf(vy, w.terrain.height(vpos.x, vpos.y)), vpos.y)

## Nobody flies low over a standing keep, see KeepWalls.flier. r: what `NativeRide.fly` gave for this frame.
func _over_keeps(r: PackedFloat32Array, dt: float) -> void:
	var p := Vector3(r[0], r[4], r[1]); var q := KeepWalls.flier(w.terrain, p, (p - Vector3(vpos.x, vy, vpos.y)) / maxf(dt, 0.001), dt)
	if q != p: w.ents.ride.nudge(Vector2(q.x, q.z), q.y); r[0] = q.x; r[4] = q.y; r[1] = q.z
## In chains: it is drawn the last step back to where the host holds it, and then stands like a rock. Its engine may pull as it likes.
func _chained(e: Dictionary, to: Array, dt: float) -> void:
	w.feature("wrath").tug = absf(helm.y); dig = false; vy = 0.0; vspd = 0.0; var k := 1.0 - exp(-dt * 9.0)
	vpos = vpos.lerp(to[0], k) if vpos.distance_to(to[0]) > 0.02 else to[0]; vyaw = lerp_angle(vyaw, to[1], k) if absf(angle_difference(vyaw, to[1])) > 0.002 else to[1]
	w.ents.ride.take(vpos, vyaw, 0.0); e.pos = vpos; e.yaw = vyaw; pos = w.terrain.at(vpos)

## Where feet are there: on the ground, or in deep water.
func _shore(at: Vector3) -> float: return maxf(w.terrain.height(at.x, at.z), water(at) - Data.FLOOD.eyes)
## Out on the right, or on the next side where nothing is built and no cliff stands.
func _beside(near := 6.0) -> Vector3:
	for far in [near, near + 3.0, near + 7.0]: for a in [0.0, PI, 0.8, -0.8, PI - 0.8, PI + 0.8, PI * 0.5, -PI * 0.5]:
		var p := Vector3(vpos.x + cos(vyaw + a) * far, 0, vpos.y - sin(vyaw + a) * far); p.y = w.terrain.height(p.x, p.z); if absf(p.y - w.terrain.height(vpos.x, vpos.y)) > 4.0: continue
		if [Vector3.ZERO, Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0.7), Vector3(0, 0, -0.7)].all(func(o): return surface(p + o).size() < 3): return p
	return Vector3(vpos.x + cos(vyaw) * near, 0, vpos.y - sin(vyaw) * near)
## Where one stands after leaving it: from a boat on the nearest bank if there is one.
func _out_of(id: int) -> Vector3:
	if w.ents.view.get(id, {}).get("kind", "") != "boat": return _beside(_half(id) + 2.0)
	var at: Vector3 = w.feature("boats").ashore(vpos); return at if at.is_finite() else _beside(2.6)
## From the middle of a vehicle to its side.
func _half(id: int) -> float: var sub: String = w.ents.view.get(id, {}).get("sub", ""); return Data.GIANTS[sub].half.x if Data.GIANTS.has(sub) else 4.0
func enter(id: int, at: Vector2, yw: float) -> void:
	var old := vehicle; Sfx.play("hatch", pos); unbind(); if id: sky.leave()
	if id: w.ents.set_down(); swims = false; vehicle = id; vpos = at; vyaw = yw; yaw = yw; vspd = 0.0; dig = false; vy = w.terrain.height(at.x, at.y); w.ents.ride.take(at, yw, vy); set_build("")
	else:
		pos = _out_of(old); pos.y = _shore(pos) + (maxf(0.0, vy - maxf(w.terrain.height(vpos.x, vpos.y), water(Vector3(vpos.x, 0, vpos.y)))) if vy > 1.0 else 0.0); vehicle = 0; vel = Vector3.ZERO; grounded = false
		if w.ents.view.get(old, {}).get("kind", "") in Data.FLIES: var q := KeepWalls.landing(w.terrain, p2()); pos.x = q.x; pos.z = q.y   # over a keep: down before its gate
	if id == 0: w.ents.release(old)

const STEP := 0.05   ## seconds, see World.strides
func tick(dt: float) -> void:
	if mime and (vehicle or worm or not _may_stay()): mime = 0   # what never comes to `_pose`: a seat, the water, a fall
	_features(); _latches(); sky.tick(); clock += dt; dt = minf(dt, STEP); block_t = block_t + dt if anim & 31 == Figures.BLOCK else 0.0
	if not puppet: _pad(dt)   # the fallen look round, too
	if not dead and not puppet:
		if vehicle: _drive(dt)
		elif worm: _ride(dt)
		elif on == 0:
			if guide.is_valid(): act = 0; guide.call(dt); anim = manner
			elif tumbling: _tumble(dt)
			else: _physics(dt)
	w.ents.wheel(dt)
	if puppet: pass
	elif decked(): w.feature("village").walk(dt)
	elif on: _held(dt)
	elif not (dead or vehicle or worm or guide.is_valid()): w.feature("village").reach(dt)
	if pose >= 0: anim = pose
	if vehicle or worm or on and not decked() or guide.is_valid() or tumbling or dead: gait.rest(dt)
	if camera_owned:
		if film: film.before()
		_camera(dt); if film: film.shoot(dt)
	w.ents.own(dt)
	_aim(); if film or target.get("use", "") in WORK and w.full(): target = {}
	_send += dt
	if _send >= 0.0333:
		_send = fmod(_send, 0.0333); var a := anim & 31; var fl := int(_loud()) | (int(a == Figures.SNEAK) << 1) | (int(a == Figures.BLOCK) << 2) | (int(ground_speed > 0.3) << 4) | (int(a == Figures.MINE) << 5) | (int(dodge_t > 0.0) << 6)
		var hull: Array = w.feature("village").place_() if decked() and not puppet else [pos, 0.0, 0]
		var seen := anim & ~31 if _chain > 0.0 else anim
		Net.send_state([hull[0], (yaw if a in [Figures.MINE, Figures.BLOCK, Figures.LIGHT, Figures.HEAVY, Figures.SMITE] else body_yaw) - hull[1], pitch, seen, fl, vpos, vy, vyaw, dig, clock, vehicle if vehicle else worm, yaw - hull[1], hull[2], arm(), pose_only()])

## Whoever seeks has nothing but their own eyes: from above or behind they would look over every wall. Asked, never kept: what you chose stays
## as it is and is back the moment the game is gone, however it went.
func only_eyes() -> bool: var f: Feature = w.feature("games") if w else null; return f != null and f.seeks()
func _away(k: float) -> void:
	if sky.on(): sky.zoom(k)
	elif not only_eyes() and not shut: dist = clampf(dist * k, 2.2, 60.0)
## From your own eyes or from behind: on foot and in the saddle or seat are remembered apart.
func seeing() -> bool: return within or only_eyes() or (Settings.v.cab if vehicle or worm else first_person)
func see(own: bool) -> void:
	if idle() or only_eyes(): return
	if vehicle or worm: Settings.put("cab", own)
	else: first_person = own; Settings.put("eyes", own)
## Is the picture taken through your own eyes? In a vehicle the cockpit takes it.
var glass: Likeness; var _glass := 0.0; var _pane := []   ## while you look at yourself, see Likeness
var rest := 0.0   ## degrees the camera sees while nothing widens its view: no speed, no blow. 0: as many as it has. Dabs of paint keep to this, see World._lens
func inside() -> bool: return vehicle == 0 and not dead and not puppet and (within or only_eyes() or seeing() and glass == null and not overview and not focus.is_finite()) and not filmed
func _camera(dt: float) -> void:
	trauma = maxf(0.0, trauma - dt * 0.9); sky.step(dt); if cab.look(dt): rest = _fov; return
	var t := Time.get_ticks_msec() * 0.001; var roll := 0.0; var kick := 0.0; var want := inside(); var lies: bool = dead and w.feature("lazarus").mine(); _in = move_toward(_in, float(want), dt * (1.7 if _low > 0.0 else 3.2)); _low = move_toward(_low, float(lies), dt * 1.7); _sit = 0.0 if vehicle or overview else move_toward(_sit, float(worm != 0), dt * 0.9); var eyes_now := want and only_eyes(); if eyes_now: _in = 1.0; _sit = 0.0; _glass = 0.0   # at once
	var k := smoothstep(0.0, 1.0, _in)
	var b := Basis.from_euler(Vector3(pitch, yaw, 0)); var at := Vector3.ZERO; var look := b; _slip *= exp(-dt * 11.0)
	if k < 1.0:
		var big: bool = Data.GIANTS.has(w.ents.view.get(vehicle, {}).get("sub", "")); var foc := (focus if focus.is_finite() else pos) + _slip + Vector3.UP * (1.10 if anim & 31 == Figures.SLIDE or mime == Figures.REST else 1.58 if on >= 0 else 0.6); var d := dist; var side := _over_shoulder(dt, b.x); var py := pitch; var yw := yaw
		if vehicle and w.ents.view.has(vehicle): foc = pos + Vector3.UP * (5.0 if vy == 0.0 else 2.6); d = maxf(15.0, dist * 3.2) * (Data.GIANTS[w.ents.view[vehicle].sub].half.y * 0.122 if big else 1.0); foc.y += 9.0 if big else 0.0; _far = move_toward(_far, 1.0 if big and w.ents.high(w.ents.view[vehicle]) > 3.0 or w.ents.view[vehicle].get("wait", 0.0) > 0.0 and w.ents.view[vehicle].x < 1.5 else 0.0, dt * 0.35); d *= 1.0 + 0.45 * smoothstep(0.0, 1.0, _far); foc.y += 9.0 * smoothstep(0.0, 1.0, _far) * float(big); if w.ents.view.get(vehicle, {}).get("kind", "") == "airlifter": d *= 4.4; foc.y += 17.0
		if vehicle and Data.BIRDS.has(w.ents.view.get(vehicle, {}).get("kind", "")): var c: Vector2 = Flyer.BIRDS[w.ents.view[vehicle].kind].view; foc.y += c.y - 2.6; d *= c.x
		if vehicle and w.ents.view.get(vehicle, {}).get("kind", "") == "boat": foc.y -= 1.0; d *= 0.62
		if vehicle: side = 0.0
		elif worm or _sit > 0.01:   # low behind the rider's shoulder, dragged along by the animal, with its whole back ahead. Comes and goes gently
			var s := smoothstep(0.0, 1.0, _sit); var g: float = maxf(1.0, EntView.girth(w.ents.view.get(worm, {}).get("sub", ""))); if worm == 0: _wyaw = lerp_angle(_wyaw, yaw, 1.0 - exp(-dt * 6.0))
			_wyaw = lerp_angle(_wyaw, yaw, 1.0 - exp(-dt * 5.0)); yw = lerp_angle(yaw, _wyaw + sin(t * 0.23) * 0.05, s); py = lerpf(pitch, clampf(pitch * 0.8 - 0.04 + sin(t * 0.31) * 0.015, -0.9, 0.45), s); foc = pos + Vector3.UP * lerpf(1.58, 2.3 * g, s); d = lerpf(dist, clampf(dist * 1.9, 6.0, 44.0) * g, s); side = lerpf(0.55, (1.9 + sin(t * 0.17) * 0.4) * g, s)
			roll = clampf(angle_difference(vyaw, yaw) * -0.13, -0.15, 0.15) * s; kick = 9.0 * s
		elif overview and not sky.on(): foc = pos + Vector3.UP * 2.0; d = maxf(26.0, dist); side = 0.0; py = minf(pitch, -0.75)
		if _low > 0.0: var s := smoothstep(0.0, 1.0, _low); d = lerpf(d, 7.0, s); side *= 1.0 - s; py = lerpf(py, minf(py, -0.9), s); foc.y = lerpf(foc.y, minf(foc.y, pos.y + 0.6), s)
		look = Basis.from_euler(Vector3(py, yw, 0)); _cam_y = foc.y if absf(_cam_y - foc.y) > 6.0 else lerpf(_cam_y, foc.y, 1.0 - exp(-dt * (16.0 if not worm else 5.0))); foc.y = _cam_y; var tilt := 0.0; var tied := _tied()
		if not vehicle and not worm and not overview and build == "" and not removing:   # a wall behind you: rise and look down over your head, never from inside it
			var most := -1.0; for u in [0.0, 0.25, 0.5, 0.75, 1.0, 1.25]:
				var q0 := maxf(py - u, -1.45); var free := _stand_off(foc + look.x * side, Basis.from_euler(Vector3(q0, yw, 0)).z, d, tied); if free > most: most = free; tilt = py - q0
				if free >= 1.7: break
		_tilt = lerpf(_tilt, tilt, 1.0 - exp(-dt * 10.0)); look = Basis.from_euler(Vector3(py - _tilt, yw, 0)); at = foc + look.x * side + look.y * 2.4 * smoothstep(0.0, 1.0, _low); _pivot = at; _ease(_stand_off(at, look.z, d, tied), dt); _sinks = move_toward(_sinks, float(gait.dived() and at.y < water(at) - 0.3), dt * 3.0)
		if _sinks > 0.0 and look.z.y > 0.01: _back = lerpf(_back, clampf((maxf(water(at), -1e6) - 0.3 - at.y) / look.z.y, 0.0, _back), smoothstep(0.0, 1.0, _sinks))   # from above the surface hides whoever dives
		at += look.z * _back
		_out = _out.lerp(w.ents.worms.clear(at, lerpf(4.0, 1.6, _sit)) - at if worm else Vector3.ZERO, 1.0 - exp(-dt * 9.0)) if worm or _sit > 0.01 else Vector3.ZERO; at += _out; if worm: at = w.ents.worms.clear(at, 0.7)   # out of the hide without a jolt, and never inside it
		at.y = maxf(at.y, _dry(at) + 0.4); if tied: at = KeepWalls.eye(w.terrain, pos + Vector3.UP * 1.58, at)
		var off := minf(absf(_shoulder - 0.55) * 4.0, 1.0); if off > 0.01 and on == 0: var o: Vector4 = w.terrain.nat.face(at.x, at.z); at += Vector3(o.x, o.y, o.z) * maxf(0.45 - (at.y - o.w) * o.y, 0.0) * off   # where the cliff bends behind you
	if (glass or _glass > 0.0) and not eyes_now:
		_glass = move_toward(_glass, float(glass != null), dt * 1.8); if glass: var ey: Array = glass.eye(pos, body_yaw + PI + glass.turned(), 1.2 + 0.28 * _room(pos + Vector3.UP * 1.5, Basis(Vector3.UP, body_yaw + PI + glass.turned()).z, 0.28)); _pane = ey
		var g := smoothstep(0.0, 1.0, _glass); at = at.lerp(_pane[0].origin, g); look = look.slerp(_pane[0].basis, g); at.y = maxf(at.y, _dry(at) + 0.3)
	if k > 0.0:   # the head of your own body, with most of the bobbing taken out
		var fig: int = w.me().get("fig", -1); var neck: Vector3 = w.figs.nat.neck(fig) if fig >= 0 else Vector3.UP * 1.58
		if tumbling: neck = Vector3.UP * 1.85   # over yourself, not round and round
		elif anim & 31 in [Figures.CARRIED, Figures.FLOAT]: neck.y = maxf(neck.y, 0.12 if on < 0 else 0.42)   # with the head up, or there is only the back of whoever carries you, or your own chest
		elif anim & 31 == Figures.SLIDE: neck = Vector3(clampf(neck.x, -0.4, 0.4), clampf(neck.y, 0.6, 0.95), clampf(neck.z, -0.4, 0.4))   # low over the ground
		elif absf(neck.x) + absf(neck.z) > 1.2 or neck.y < 0.3 or neck.y > 2.2: neck = Vector3.UP * 1.55
		if clings(): neck -= fwd() * 0.17   # the head leans back from the rock, so that the hands are seen
		_eye = NativeFigures.head(_eye, neck, dt); var root := focus if not eyes_now and focus.is_finite() and Vector2(focus.x - pos.x, focus.z - pos.z).length() < 0.1 else pos; var own := root + _eye + Vector3.UP * 0.125 + fwd() * (0.13 + 0.15 * smoothstep(0.35, 1.2, -pitch)); own.y = own.y if within else maxf(own.y, maxf(w.terrain.height(own.x, own.z), w.fac.water - 0.07) + 0.25)
		if worm: _ride_y = own.y if absf(_ride_y - own.y) > 2.0 else lerpf(_ride_y, own.y, 1.0 - exp(-dt * 18.0)); own.y = _ride_y   # the animal goes up and down faster than a stomach likes
		at = own if k >= 1.0 else at.lerp(own, k); look = b if k >= 1.0 else look.slerp(b, k)
	else: _eye = Vector3.UP * 1.55
	if sky.up > 0.0: var g := smoothstep(0.0, 1.0, sky.up); at = at.lerp(sky.last, g); look = look.slerp(sky.look, g)
	at.y += _sway(dt) * (1.0 - k); at.y = _beside_top(at, dt)
	_roll = lerpf(_roll, roll, 1.0 - exp(-dt * (4.0 + w.tempo.heat() * 14.0))); var sh: float = trauma * trauma * Settings.v.shake; roll += w.tempo.heat() * 0.045 * _lean * Settings.v.shake; var q := Vector3(sin(t * 41.0) * 0.03, sin(t * 37.0 + 2.0) * 0.03, sin(t * 29.0) * 0.04) * sh * (0.6 if want else 1.0)
	cam.near = 0.035 if k > 0.5 else 0.08; cam.global_transform = Transform3D(look * Basis.from_euler(q + Vector3(0, 0, _roll + _bank.x * (1.0 - k))), at)
	if _glass > 0.0: cam.fov = lerpf(_fov, _pane[1], smoothstep(0.0, 1.0, _glass)); cam.near = _pane[2] if _glass >= 1.0 else 0.05; rest = 0.0; return
	rest = _fov; cam.fov = lerpf(cam.fov, _fov + kick - w.tempo.heat() * 9.0 * Settings.v.shake + (0.0 if want else 18.0) * (1.0 - exp(-maxf(ground_speed - 5.0, 0.0) / 15.0)) + (minf(absf(vspd), 62.0) * 0.35 if vehicle else 0.0), 1.0 - exp(-dt * 5.0)); cam.far = Settings.v.view * 1.6 + 400.0

## Metres the eye stands to the right behind you: over the shoulder that is not at a wall or a steep ramp.
func _over_shoulder(dt: float, right: Vector3) -> float:
	var n := _leans_off() if stands() and not grounded else Vector3.ZERO; var by := n.dot(right); _shoulder = lerpf(_shoulder, 0.8 * signf(by) if absf(by) > 0.3 else 0.55, 1.0 - exp(-dt * 12.0)); return _shoulder
var _shoulder := 0.55
## The way out of the wall one runs along or of the ramp one glides along, level, or ZERO.
func _leans_off() -> Vector3:
	if gait.mode() == NativeGait.WALL: return _wall
	if gait.mode() != NativeGait.SURF: return Vector3.ZERO
	var o: Vector4 = w.terrain.nat.face(pos.x, pos.z); return Vector3(o.x, 0, o.z)
## From behind the picture leans away from a wall and a ramp and a little in a slide, and a landing presses it down: springs, so that nothing begins with a
## jolt. Through your own eyes the view stays steady. Turned down with the shaking. -> metres up.
func _sway(dt: float) -> float:
	var to := 0.0; var m := gait.mode(); var free: bool = vehicle == 0 and worm == 0 and stands() and not dead and not guide.is_valid()
	if free and not grounded and m >= NativeGait.SURF:
		to = _leans_off().dot(Vector3(cos(yaw), 0, -sin(yaw))) * (-0.17 if m == NativeGait.WALL else -0.085)
	elif free and m == NativeGait.SLIDE: to = 0.035
	_bank.y += ((to * Settings.v.shake - _bank.x) * 81.0 - _bank.y * 18.0) * dt; _bank.x += _bank.y * dt; _dip_v += (-_dip * 256.0 - _dip_v * 32.0) * minf(dt, 0.03); _dip += _dip_v * minf(dt, 0.03); return _dip * Settings.v.shake

## No eye stands in the surface of the water, half below it: it keeps to the side it is on, and when it has to change it is quickly on the other. -> its height.
func _beside_top(at: Vector3, dt: float) -> float:
	var y := water(at); if within or y == -INF or w.terrain.height(at.x, at.z) > y - Data.SWIM.eye: _side = 1.0; return at.y
	var by := at.y - y; var least: float = Data.SWIM.eye; if absf(by) > 3.0: _side = signf(by); _over_top = by > 0.0
	elif by < -least * 0.5: _over_top = false
	elif by > least * 0.5: _over_top = true
	_side = move_toward(_side, 1.0 if _over_top else -1.0, dt * 2.0 / Data.SWIM.cross); return y + lerpf(minf(by, -least), maxf(by, least), _side * 0.5 + 0.5)
var _sinks := 0.0; var _side := 1.0; var _over_top := true   ## 1: behind a diver, below the surface. -1: under water. Which side it goes to
## No eye is under the ground, or under the flood.
func _dry(at: Vector3) -> float: return maxf(w.terrain.height(at.x, at.z), w.fac.water)
## How many steps back the camera can go from there before it meets ground or a building.
func _room(from: Vector3, back: Vector3, step: float) -> int:
	var far: float = KeepWalls.reach_at(w.terrain, from, back, solid.reach(from, back, step * 12.0 + 0.3)) - 0.29
	for i in 12: var n := from + back * step * (i + 1); if step * (i + 1) > far or surface(n, 0.0)[0] + 0.35 > n.y or not overview and w.terrain.nat.ceiling(n.x, n.z) < n.y + 0.3 or w.fac.wall(from + back * step * i, n + back * 0.3) or _roof(from + back * step * i, n + Vector3.UP * 0.3) or decked() and w.feature("village").shut(from + back * step * i, n): return i
	return 12
## Does the camera come closer when something is in between? Else it stays back and looks past it, see `_farthest`. Under a roof, in the temple, in the caverns,
## on the Behemoth and within a keep it always does: out there is nothing to see but the other side of a wall.
func _tied() -> bool: return Settings.v.seen or decked() or Data.below(pos.x) or _under_roof(pos) or _in_temple(pos) or KeepWalls.at(w.terrain, pos) != null
func _under_roof(p: Vector3) -> bool: var r: Factory.B = w.fac.piece(Factory.tile(p), 1); return r != null and p.y < r.level + Data.ROOM_H
func _in_temple(p: Vector3) -> bool: var b: Factory.B = w.fac.at(Factory.tile(p)); return b != null and b.type == "temple"
## Metres from there to where the camera stands, d at most.
func _stand_off(from: Vector3, back: Vector3, d: float, tied: bool) -> float: return d / 12.0 * _room(from, back, d / 12.0) if tied else _farthest(from, back, d)
## The farthest place on the way back where a camera can be, whatever lies before it. Searched from the far end, where it nearly always is.
func _farthest(from: Vector3, back: Vector3, d: float) -> float:
	var step := maxf(d / 48.0, 0.3); var t := d
	while t > 0.0 and not _open(from + back * t): t -= step
	if t == d: return d
	t = maxf(t, 0.0); var blocked := minf(t + step, d)
	for i in 5:
		var m := (t + blocked) * 0.5
		if _open(from + back * m): t = m
		else: blocked = m
	return t
## Room for a camera: not in the ground, in a building, in or against the wall of a room, under its roof, in the halls of the temple or in a keep.
func _open(p: Vector3) -> bool:
	if surface(p, 0.0)[0] + 0.35 > p.y or solid.fills(p, 0.3) or KeepWalls.at(w.terrain, p) != null or _in_temple(p) and solid.head(p) < INF: return false
	return w.fac.shell.is_empty() or not (_under_roof(p + Vector3.DOWN * 0.3) or w.fac.wall(p - Vector3(0.3, 0, 0.3), p + Vector3(0.3, 0, 0.3), false) or w.fac.wall(p - Vector3(0.3, 0, -0.3), p + Vector3(0.3, 0, -0.3), false))
var _pivot := Vector3.ZERO   ## what the camera turns round
## [from, direction] of the middle of the picture. From behind it begins beside your head: what stands between the camera and you is not what you point at.
func gaze() -> Array[Vector3]:
	var o := cam.global_position; var d := -cam.global_basis.z
	if not (Settings.v.seen or inside() or vehicle or worm or puppet or dead or filmed or glass): o += d * maxf((_pivot - o).dot(d), 0.0)
	return [o, d]

func _roof(a: Vector3, b: Vector3) -> bool: var r: Factory.B = w.fac.piece(Factory.tile(b), 1); return r != null and a.y < r.level + Data.ROOM_H and b.y > r.level + Data.ROOM_H - 0.2

const ARM := 60.0      ## metres from your body to where you may build, as Sim._build has it
const WORK := ["deposit", "mend", "tow", "thump", "bed", "tent", "tend", "feast"]   ## what nobody does with full hands
func _aim() -> void:
	if under: under = []; _show_dive()
	target = {}; if dead: target = w.feature("lazarus").offer(); return
	var ray := sky.ray(); var o := ray[0]; var d := ray[1]; var fly := sky.on(); var hit: Vector3 = w.terrain.nat.raycast(o, d, Data.SKY.sight if fly else 140.0); cursor = hit if hit.is_finite() and hit.distance_to(pos) < ARM else Vector3.INF
	if build != "":
		if decked(): w.feature("village").ghost()
		else: _ghost(); _show_dive()
		return
	for g in _ghosts: g.visible = false
	if on < 0 or tumbling or guide.is_valid():   # nothing to reach for, but whoever has you may have something to say
		if not w.title: for f: Feature in w.features.values(): if f.busy(): target = f.aim(o, d); if target: target.by = f.id; break
		return
	if vehicle or worm: return
	if not stands():
		if w.feature("flood").sits(): target = w.aim(o, d)
		return
	var trowel = w.feature("trowel"); if trowel and trowel.out: trowel.look(o, d); return
	if not removing: target = w.aim(o, d); if target and (on or not target.has("late")): return
	if on: target = w.feature("village").label(); return   # what stands and drives down there is out of reach
	var late := target; target = {}; var best := 9.0
	var aimed: Factory.B = sky.pick(hit, removing) if fly else null
	if fly and not removing and aimed and aimed.kind in PANELS and late.get("use", "") == "" and not w.playing(): _name(aimed); target.use = "panel"; if aimed.kind == "stop": target.text = w.feature("chariots").called(aimed)
	if target: return   # what you point at comes before what stands beside your body
	if w.playing(): target = late; return   # no doors, wheels or boards in a game
	for e in w.ents.view.values():
		if e.sub in Data.LENT: continue
		if e.kind in Data.DRIVEN and e.driver == 0 and (e.kind == "harvester" or e.state not in ["away", "home"]) and e.state not in ["out", "land"]:
			var q: float = w.ents.gap(e, p2())
			if q < 5.0 and q < best: best = q; target = {use = "", text = "Nobody can fly now"} if e.kind in Data.FLIES and w.mod("flight") <= 0.0 else {use = "enter", id = e.id, text = EntView.offer(e)}
		elif e.kind == "wreck" and e.pos.distance_to(p2()) < 9.0 and e.pos.distance_to(p2()) - 4.0 < best:
			best = e.pos.distance_to(p2()) - 4.0; var near: bool = w.ents.view.values().any(func(h): return h.kind == "harvester" and h.sub == "" and h.pos.distance_to(e.pos) < Data.TOW.hook)
			target = {use = "tow", id = e.id, text = "Let go of the cable" if e.hopper else "Hook it to your harvester"} if near or e.hopper else {use = "", text = "Too heavy. Bring a harvester"}
		elif e.kind == "worm" and e.state == "circle" and e.driver == 0 and e.pos.distance_to(p2()) < 24.0 * EntView.girth(e.sub) and w.has_gear("hooks") and w.feature("brood").answers(e): target = {use = "mount", id = e.id, text = "Climb on"}; return
	var usable: bool = late.get("use", "") != ""   # what can only be read hides nothing
	if usable and target.get("use", "") == "" and (target or not late.get("aside", false)): target = late
	if target: return
	var b := aimed; if not fly: for i in 14: var q := pos + Vector3.UP * 1.2 + d * i * 0.6; b = w.fac.at(Vector2i(floori(q.x * 0.5), floori(q.z * 0.5))); if b: break
	if removing and cursor.is_finite() and not fly: b = w.fac.at(Vector2i(floori(cursor.x * 0.5), floori(cursor.z * 0.5))) if b == null else b
	var shell: Factory.B = w.fac.look(o, d, 14.0) if not fly else null; if removing and shell and (b == null or shell.def.layer): b = shell
	elif b == null and shell and shell.hp < shell.maxhp * 0.98: b = shell
	if b:
		_name(b)
		if not removing and (not fly or Factory.gap(b, p2()) < 8.0):   # the body has to be there for these
			if b.kind in ["crafter", "sorter", "port"]: target.use = "panel"
			elif b.kind == "stop": target.use = "panel"; target.text = w.feature("chariots").called(b)
			elif b.kind == "thumper": target.use = "thump"; target.text = "Sound the ram's horn"
			elif b.kind == "catapult": target.use = "launch"; target.text = "Climb in"
			elif b.kind == "bed":
				var c: Feature = w.feature("callings"); var sleep: bool = w.feature("years").sleep
				if c and c.wakes(b.id) and not sleep: target.use = "calling"; target.text = c.bed_text()
				else: target.use = "bed"; target.text = "Sleep here" if sleep else "Make this bed yours"
			elif b.kind == "tent": target.merge(w.feature("tent").offer(b), true)
			elif b.kind == "station" and Factory.gap(b, p2()) < Factory.use(b): target.use = "station"; target.text = b.def.prompt
			elif b.kind in ["grower", "table"]: target.merge(w.feature("farm").offer(b), true)
			elif b.kind == "mast": target.use = "hub"; target.text = "Open the market"
			elif not usable and not w.near_ruin(p2()) and (Factory.draws(b.type) or Switches.may(b) or w.feature("flow").forks(b)): target.use = "panel"
	if usable and not target.has("use") and not late.get("aside", false): target = late; return
	var home: Factory.B = w.fac.store_near(p2()) if not removing and (b == null or b.def.has("reach")) else null
	if home: target = {use = "deposit", text = "Unload pack"} if w.can_unload() else ({use = "hub" if home.type == "hub" else "stores", text = "Open the market" if home.type == "hub" else "Open the stores"} if b or home.center().distance_to(p2()) < 6.0 else {})
	if not removing and (b and b.hp < b.maxhp * 0.98 and (not fly or b.center().distance_to(p2()) < w.gift("mend")) or not target.has("use") and w.near_ruin(p2())): target = {b = b, use = "mend", text = "Mend everything near" + ("   %s %d%%" % [b.def.name, b.hp / b.maxhp * 100.0] if b else "")}
	if late and not target or usable and (target.get("use", "") == "" or b == null and target.use in ["hub", "stores"]): target = late   # beside the crosshair: after all that, but before a window that opens from anywhere near home
	if p2().distance_to(w.terrain.landmarks.box) < 3.0: target = {use = "", text = "Put your hand in the box (hold)"}

const PANELS := ["crafter", "sorter", "port", "stop"]   ## a window that opens from anywhere
func _name(b: Factory.B) -> void:
	var bad: String = w.trouble(b); target = {b = b, text = b.def.name + w.feature("trowel").numeral(b) + ("   " + bad if bad else "")}
	if not bad: for f: Feature in w.features.values(): var s := f.word(b); if s: target.text += "   " + s

func _taken(t: Vector2i) -> bool: var b: Factory.B = w.fac.at(t); return b != null and not Factory.beltlike(b) and not (b.kind in Factory.RAILS and Data.BUILDINGS[build].kind in Factory.RAILS)
## A line may be drawn from machine to machine: the parts on top of them fall away. If it ends beside a machine, it turns into it.
func _ends() -> void:
	var from: Factory.B = w.fac.at(path[0][0]); var to: Factory.B = w.fac.at(path[-1][0])
	while path.size() > 1 and _taken(path[0][0]): path.pop_front()
	while path.size() > 1 and _taken(path[-1][0]): path.pop_back()
	if path.size() > 1 and build.begins_with("belt"):   # ending on another line joins it from the side instead of cutting it
		var last_b: Factory.B = w.fac.at(path[-1][0]); var d: Vector2i = path[-1][0] - path[-2][0]; if last_b and last_b.kind == "belt" and Factory.DIRS[last_b.rot].x * d.x + Factory.DIRS[last_b.rot].y * d.y == 0: path.pop_back(); path[-1][1] = Factory.DIRS.find(d); return
	if not build.begins_with("belt") or to and _taken(to.pos): return
	var e: Array = path[-1]; if w.fac.at(e[0] + Factory.DIRS[e[1]]): return
	for i in 4:
		var b: Factory.B = w.fac.at(e[0] + Factory.DIRS[i]); if b and b != from and not Factory.beltlike(b) and i != (int(e[1]) + 2) % 4 and b.kind in ["hub", "crafter", "grower", "crate", "seller", "burner"]: e[1] = i; rot = i; return
## start: also whether the tile it begins on leads somewhere else. That is a warning: whoever draws from there wants it to turn.
func _blocked(start := true) -> String:
	if Data.BUILDINGS[build].kind in Factory.RAILS and path.size() > 1:   # tracks go on over tracks
		for t in path: var o: Factory.B = w.fac.at(t[0]); var no: String = "" if build == "track" and o and o.kind in Factory.RAILS else w.fac.can_place(build, t[0]); if no != "": return no
		return ""
	var first: Factory.B = w.fac.at(path[0][0]); var again := first != null and first.kind == "belt" and first.type == build
	if start and again and first.rot != path[0][1] and w.fac.at(path[0][0] + Factory.DIRS[first.rot]): return "Branch off with a parting of waters"
	for i in range(1, path.size()):
		var b: Factory.B = w.fac.at(path[i][0])
		if b == null: var no: String = w.fac.can_place(build, path[i][0]); if no != "": return no if _no_dive == "" else _no_dive
		if b == null: continue
		if not Factory.beltlike(b): return "Something is in the way" if _no_dive == "" else _no_dive
		if b.kind == "belt" and b.rot != path[i][1]: return "Another stream is in the way" if _no_dive == "" else _no_dive
	return "" if again and (path.size() > 1 or first.rot != path[0][1]) else w.fac.can_place(build, path[0][0])
## Why one of these pieces cannot stand. The middle of a roof has nothing to rest on until the pieces before it lie.
func _unfit() -> String:
	for i in path.size(): var no: String = w.fac.can_place(build, path[i][0], path[i][1]); if no != "" and (i == 0 or Data.BUILDINGS[build].layer != 1 or w.fac.piece(path[i][0], 0) == null): return no
	return ""
## The same for foundations and roofs, which fill a field, for walls, which make a line, and for a whole room.
func _ghost_room() -> void:
	var d: Dictionary = Data.BUILDINGS[build]; var cost: Dictionary = w.build_cost(build); var n := 1
	if d.kind == "kit":
		path = [[tile_at(cursor), rot]]; why = w.fac.can_place(build, path[0][0], rot); cost = w.fac.kit_cost(path[0][0], rot, w.mod("build_cost"))
		if _kit_rot != rot or _ghosts.size() != 1:
			for g in _ghosts: g.queue_free()
			var all := Node3D.new(); w.add_child(all); _ghosts = [all]; _kit_rot = rot
			for q in Factory.kit(Vector2i.ZERO, rot): var g := Mats.node(q[0]); g.transform = w.builds.piece_at(q[0], q[1], q[2], 0.0); all.add_child(g); for m in g.find_children("*", "MeshInstance3D", true, false): m.material_override = ghost_mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghosts[0].visible = true; _ghosts[0].position = Vector3(path[0][0].x * 2.0, w.fac.level_for("floor", path[0][0], 0) + 0.02, path[0][0].y * 2.0)
	else:
		var t := tile_at(cursor); var r := 0
		if d.layer == 2: var e := _wall_at(cursor); if e.is_empty(): return
		if d.layer == 2: r = _wall_at(cursor)[1]
		if drag.x == 9999: _edge = r; rot = r; path = [[t, r]]
		elif d.layer == 2:
			var v := t - drag; var l := v.y if r == 0 else v.x; for i in mini(absi(l), 39) + 1: path.append([drag + (Vector2i(0, i * signi(l)) if r == 0 else Vector2i(i * signi(l), 0)), r])
		else:
			for y in mini(absi(t.y - drag.y), 8) + 1: for x in mini(absi(t.x - drag.x), 8) + 1: path.append([drag + Vector2i(x * signi(t.x - drag.x), y * signi(t.y - drag.y)), 0])
		var free := path.filter(func(q): return not w.fac.shell.has(Factory.key(build, q[0], q[1]))); if free: path = free
		why = _unfit(); n = path.size()
		while _ghosts.size() < path.size():
			var g := Mats.node(build); w.add_child(g); _ghosts.append(g); for m in g.find_children("*", "MeshInstance3D", true, false): m.material_override = ghost_mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in _ghosts.size(): _ghosts[i].visible = i < path.size(); if i < path.size(): _ghosts[i].transform = w.builds.piece_at(build, path[i][0], path[i][1]).translated(Vector3.UP * 0.02)
	if why == "": why = w.cant_afford(cost, n)
	_tint()
func _tint() -> void: Hues.ghost(ghost_mat, "free" if why == "" else "stuck"); ghost_mat.set_shader_parameter("body", 0.6 if decked() else 0.0)
## Track as it will lie: each tile bends towards the next one of the line and towards what is there already.
func _ghost_track() -> void:
	var plan := {}; for q in path: plan[q[0]] = true
	while _ghosts.size() > path.size() and _ghosts.size() > 80: _ghosts.pop_back().queue_free()
	for i in mini(path.size(), 80):
		var t: Vector2i = path[i][0]; var has: Array = Factory.DIRS.map(func(d): return plan.has(t + d) or w.fac.rails.has_rail(t.x + d.x, t.y + d.y)); var q := Factory.track_shape(has); var shape: String = BuildView.TRACKS[q.x]
		if i >= _ghosts.size(): _ghosts.append(null)
		var g: Node3D = _ghosts[i]
		if g == null or g.get_meta("shape", "") != shape:
			if g: g.queue_free()
			g = Mats.node(shape); g.set_meta("shape", shape); w.add_child(g); _ghosts[i] = g; if build == "beacon": var post := Mats.node("beacon"); post.name = "post"; g.add_child(post)
			for m in g.find_children("*", "MeshInstance3D", true, false): m.material_override = ghost_mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = true; g.transform = (w.builds.track_at(t, q.x, q.y)[0] as Transform3D).translated(Vector3.UP * 0.03); if build == "beacon": g.get_node("post").position = BuildView.POST[q.x]
	for i in range(path.size(), _ghosts.size()): _ghosts[i].visible = false
## Where a drawn stream meets something it goes under it, once burrows are learned.
func _dive() -> void:
	if path.size() < 2 or not build.begins_with("belt") or not w.may_build("tunnel"): return
	var q := Dive.plan(w.fac, build, path, Dive.tier(build, w.st.techs)); path = q.path; under = q.under; _no_dive = q.why
static func _arrows(n: int) -> MultiMeshInstance3D:
	var r := Mats.multi(Mats.model("arrow")[0].mesh, n, false); var m := ShaderMaterial.new(); m.shader = load("res://shaders/dive.gdshader"); r.material_override = m; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return r
## So that they are drawn once before they are needed, see Warm.
static func rehearse(stand: Node3D) -> void: var r := _arrows(1); r.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO)); r.multimesh.visible_instance_count = 1; stand.add_child(r)
## Arrows along the way below, seen through whatever stands there.
func _show_dive() -> void:
	var mm := _dives.multimesh; var arrow: Transform3D = Mats.model("arrow")[0].xf; mm.visible_instance_count = mini(under.size(), mm.instance_count)
	for i in mm.visible_instance_count: var c: Vector2 = (Vector2(under[i][0]) + Vector2(0.5, 0.5)) * Data.TILE; mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, BuildView.yaw(under[i][1])).scaled(Vector3.ONE * 1.4), Vector3(c.x, w.terrain.height(c.x, c.y) + 0.6, c.y)) * arrow)
func _ghost() -> void:
	path = []; why = ""; _no_dive = ""; under = []; if not cursor.is_finite(): for g in _ghosts: g.visible = false
	if not cursor.is_finite(): why = "Too far away"; return
	if Data.BUILDINGS[build].kind in ["shell", "kit"]: _ghost_room(); return
	var t := tile_at(cursor)
	if drag.x != 9999 and Data.BUILDINGS[build].size == 1 and drag != t:
		var a := drag; var dx := signi(t.x - a.x); var dz := signi(t.y - a.y); var xfirst := absi(t.x - a.x) >= absi(t.y - a.y); var steps := 0
		while a != t and steps < 80:
			steps += 1; var s := Vector2i(dx, 0) if (xfirst and a.x != t.x) or a.y == t.y else Vector2i(0, dz); path.append([a, Factory.DIRS.find(s) if build.begins_with("belt") else rot]); a += s
		path.append([t, path.back()[1]]); rot = path.back()[1]
		_ends(); _dive()
	else: path = [[t, rot]]
	var rails: bool = Data.BUILDINGS[build].kind in Factory.RAILS; if rails: _ghost_track()
	if not rails:
		for i in mini(path.size(), 80):
			var shape: String = "tunnel" if path[i].size() > 2 else build; if i < _ghosts.size() and _ghosts[i].get_meta("shape", shape) == shape: continue
			var g := Mats.node(shape); g.set_meta("shape", shape); w.add_child(g)
			if i < _ghosts.size(): _ghosts[i].queue_free(); _ghosts[i] = g
			else: _ghosts.append(g)
			if Data.BUILDINGS[shape].kind in Factory.LOGISTICS and shape != "splitter": var a := Mats.node("arrow"); a.position.y = 0.62; g.add_child(a)
			for m in g.find_children("*", "MeshInstance3D", true, false): m.material_override = ghost_mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	why = _blocked() if Data.BUILDINGS[build].size == 1 else w.fac.can_place(build, path[0][0], rot)
	if why == "": why = w.cant_afford(w.outlay(build, w.feature("trowel").line_cost(build, path if build != "track" else path.filter(func(q): return not w.fac.rails.has_rail(q[0].x, q[0].y)))))   # over track that is there it goes on for nothing
	_tint()
	if rails: return
	for i in _ghosts.size():
		var g: Node3D = _ghosts[i]; var seen := g.visible; g.visible = i < path.size(); if not g.visible: continue
		var n: int = Data.BUILDINGS[build].size; var t2: Vector2i = path[i][0]; var c := (Vector2(t2) + Vector2(n, n) * 0.5) * 2.0; var to := Transform3D(Basis(Vector3.UP, BuildView.yaw(path[i][1])), Vector3(c.x, w.builds.base_y(build, t2) + 0.03, c.y))
		if seen and path.size() == 1: BuildView.glide(g, to, get_process_delta_time())
		else: g.transform = to
## How far the camera stands off. Behind a vehicle it glides on a spring as the way opens or closes, on foot it goes there at once.
func _ease(to: float, dt: float) -> void:
	if not vehicle or _back <= 0.0: _back = to; _back_v = 0.0; return
	var h := dt; while h > 0.0: var d := minf(h, 0.01); h -= d; _back_v += ((to - _back) * 4.0 - _back_v * 4.0) * d; _back += _back_v * d
