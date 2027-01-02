extends Feature
## A camera for pictures. The view leaves your head and flies free, with your choice of hour, lens, focus and blur. Client only: no rule knows of it
## and nothing is saved. Alone the world waits meanwhile, as for a menu (`HUD.freeze`), with others it goes on and the camera ends when something
## happens to you. While the world stands, `World._process` does too, so what follows the camera is called from here, see `_follow`.

const PACE := 4.0; const FAST := 14.0; const LEASH := 80.0   ## m/s, m/s while running, metres from your body
const MM := Vector2(14.0, 200.0); const NEAREST := 0.3; const FARTHEST := 200.0   ## focal lengths of a picture 36 mm wide, and how near and far one can focus
const WIDE := 36.0; const STOPS := Vector2(16.0, 1.4); const CIRCLE := 0.03   ## mm across the picture, aperture from no blur to all of it, mm a point may spread and still be sharp
const AMOUNT := 0.25; const SAID := 3.0   ## the engine's blur at all of it, seconds a word stands in the panel
var active := false; var eye := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var vel := Vector3.ZERO
var mm := 24.0; var dist := 5.0; var blur := 0.0; var saving := false
var _attr := CameraAttributesPractical.new(); var _was := {}; var _under := false; var _turning := false; var _bare := false; var _said := 0.0; var _widest := MM.x
var _layer := CanvasLayer.new(); var _root := Control.new(); var panel: UI.Plate; var _hints: UI.Plate; var _keys: UI.Keys; var _mark := Control.new(); var _note: Label
var _rows := {}   ## name -> [slider, the value beside its name]

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; _layer.layer = 6; _layer.visible = false; add_child(_layer)
	_root.theme = UI.theme(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.mouse_filter = Control.MOUSE_FILTER_IGNORE; _layer.add_child(_root)
	_mark.set_anchors_preset(Control.PRESET_FULL_RECT); _mark.mouse_filter = Control.MOUSE_FILTER_IGNORE; _mark.draw.connect(_cross); _root.add_child(_mark)
	panel = UI.Plate.new(Vector4(18, 10, 18, 16), {cut = Vector4(16, 16, 16, 16)}); var v := UI.v(8); panel.add_child(v); v.add_child(UI.title("Camera", UI.GREAT, UI.STAMP))
	_row(v, "hour", "Hour", [0.0, 24.0, 0.05], func(x: float): w.hour = fposmod(x / 24.0, 1.0))
	_row(v, "lens", "Lens", [0.0, 1.0, 0.002], func(x: float): mm = _log(x, _widest, MM.y))
	_row(v, "focus", "Focus", [0.0, 1.0, 0.002], func(x: float): dist = _log(x, NEAREST, FARTHEST))
	_row(v, "blur", "Blur", [0.0, 1.0, 0.01], func(x: float): blur = x)
	v.add_child(UI.button("Focus on middle", focus)); v.add_child(UI.button("Save", save, true)); v.add_child(UI.button("Done", stop))
	_note = UI.label("", UI.NOTE, UI.DIM); _note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _note.custom_minimum_size.y = 18; v.add_child(_note)
	w.hud.anchor(panel, 1, 0.5, Vector2(-12, 0), Vector2.ZERO, _root); panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_keys = UI.Keys.make("", UI.NOTE, 0.5); _hints = UI.tag(Vector4(16, 7, 16, 7)); _hints.add_child(_keys); w.hud.anchor(_hints, 0.5, 1.0, Vector2(0, -12), Vector2.ZERO, _root); _hints.grow_horizontal = Control.GROW_DIRECTION_BOTH; _hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
func _row(v: VBoxContainer, key: String, name_: String, r: Array, f: Callable) -> void:
	var head := UI.h(10); head.add_child(UI.label(name_, UI.NOTE)); head.add_child(UI.gap()); var says := UI.label("", UI.NOTE, UI.DIM, "num", 600); head.add_child(says); v.add_child(head)
	var s := UI.slider(r[0], r, f, 210.0); s.set_meta("what", key); v.add_child(s); _rows[key] = [s, says]
func _exit_tree() -> void: stop()
func page() -> Array: return ["lens", "Camera", start]

static func _log(t: float, a: float, b: float) -> float: return a * pow(b / a, t)
static func _at(x: float, a: float, b: float) -> float: return clampf(log(x / a) / log(b / a), 0.0, 1.0)
## Degrees from top to bottom that a lens of `f` mm sees in a picture of this shape, and back.
func _shape() -> float: var s := get_viewport().get_visible_rect().size; return s.x / maxf(s.y, 1.0)
func fov_of(f: float) -> float: return rad_to_deg(2.0 * atan(WIDE * 0.5 / (f * _shape())))
func mm_of(fov: float) -> float: return WIDE * 0.5 / (tan(deg_to_rad(fov) * 0.5) * _shape())

# ---------------------------------------------------------------- coming and going
## Not while something else has the picture or your body.
func may() -> bool:
	var p := w.player; var hud = w.hud; if active or w.title or p.dead or p.puppet or p.shut or not p.camera_owned or p.sky.on() or p.on < 0 or p.tumbling or p.guide.is_valid(): return false
	if Scene.running() or is_instance_valid(Loading.now) and Loading.now.visible or is_instance_valid(hud.last) or hud.covered or hud.still: return false
	return not w.feature("votes").open_
func start() -> void:
	if not may(): return
	var p := w.player; var hud = w.hud; var cam := p.cam; if hud.win: hud.close()
	if Pad.host != hud: return
	_was = {into = p.view.own_blend, near = cam.near, root = hud.root.visible, hp = float(w.my_stat()[Rows.Crew.HP]), on = p.on, vehicle = p.vehicle, worm = p.worm, hidden = []}
	eye = cam.global_position; var e := cam.global_basis.get_euler(); yaw = e.y; pitch = e.x; vel = Vector3.ZERO; _under = eye.y < w.terrain.height(eye.x, eye.z)
	p.builder.set_build(""); p.gamepad.pad_let_go(); p.sky.let_go(); p.cab.leave(); p.camera_owned = false; p.filmed = true; p.view.own_blend = 0.0; p.target = {}
	for c in cam.get_children(): if c != w.ink_quad and c is Node3D and c.visible: _was.hidden.append(c); c.visible = false   # what hangs before your eyes
	mm = mm_of(Settings.v.fov); _widest = minf(MM.x, mm); blur = 0.0; var body := eye.distance_to(p.pos + Vector3.UP * 1.3); cam.fov = fov_of(mm); dist = clampf(body if body > 1.0 else aimed(), NEAREST, FARTHEST)
	cam.attributes = _attr; active = true; _bare = false; _turning = false; _said = 0.0; _note.text = ""; w.hour = -1.0
	_rows.lens[0].set_value_no_signal(_at(mm, _widest, MM.y)); _rows.focus[0].set_value_no_signal(_at(dist, NEAREST, FARTHEST)); _rows.blur[0].set_value_no_signal(0.0)
	_layer.visible = true; hud.root.visible = false; hud.tab = ""; hud.lead(panel); hud.waits = true; hud.freeze(hud.may_pause()); Pad.mouse(true); Sfx.play("open")
	_drive(0.0); _show()
func stop() -> void:
	if not active: return
	active = false; _layer.visible = false; var p := w.player; var hud = w.hud; var cam := p.cam
	cam.attributes = null; cam.near = _was.near; cam.fov = Settings.v.fov; p.camera_owned = true; p.filmed = false; p.view.own_blend = _was.into
	for c in _was.hidden: if is_instance_valid(c): c.visible = true
	if w.between: w.between.process_mode = PROCESS_MODE_INHERIT
	if w.hour >= 0.0: w.hour = -1.0; w.sky.clock = w.st.clock; w.sky.update(); w.tv.clock = w.sky.clock
	hud.root.visible = _was.root; if hud.aside == panel: hud.aside = null
	if not hud.win: hud.waits = false; hud.freeze(false); p.control = not Con.shown() and not hud.chat.visible; Pad.mouse(Con.shown() or hud.chat.visible)
	Sfx.play("close")
## Something has happened to you, or wants the picture.
func _over() -> bool:
	var p := w.player; var hud = w.hud
	return p.dead or float(w.my_stat()[Rows.Crew.HP]) < _was.hp - 0.01 or p.on != _was.on or p.vehicle != _was.vehicle or p.worm != _was.worm or p.tumbling or p.guide.is_valid() or p.shut or Scene.running() or hud.covered or hud.still or is_instance_valid(hud.last) or w.feature("votes").open_

# ---------------------------------------------------------------- keys and buttons
func command(a: String) -> bool:
	if a != "lens": return false
	start(); return true
## A controller, told by `HUD.pad_do`: Menu ends it, View hides the panel.
func pad(a: String) -> void:
	if a == "pause": stop()
	elif a in ["map", "bare"]: _bare = not _bare
## Before the HUD and the player, which come earlier in the tree.
func _unhandled_input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventMouseMotion:
		if _turning: _turn(e.relative * 0.0024 * Settings.v.sens * Vector2(1.0, float(Settings.v.sens_y) * (-1.0 if Settings.v.invert else 1.0)))
		get_viewport().set_input_as_handled(); return
	if not (e is InputEventKey or e is InputEventMouseButton): return
	if e is InputEventKey and e.physical_keycode in [KEY_QUOTELEFT, KEY_F11]: return   # the console and the window
	get_viewport().set_input_as_handled(); var deed := Binds.action(e)
	if not e.pressed:
		if (e.button_index if e is InputEventMouseButton else e.physical_keycode) in Binds.codes("guard"): _hold(false)
		return
	if e.is_echo(): return
	if e is InputEventKey and e.physical_keycode == KEY_ESCAPE: stop(); return
	match deed:
		"lens": stop()
		"guard": _hold(true)
		"hit": focus()
		"bare": _bare = not _bare
		"picture": save()
func _hold(x: bool) -> void: if x != _turning: _turning = x; Pad.mouse(not x)
## A long lens sees less, so the same push turns it less.
func _turn(v: Vector2) -> void: var k := minf(1.0, fov_of(mm) / maxf(Settings.v.fov, 1.0)); yaw = wrapf(yaw - v.x * k, -PI, PI); pitch = clampf(pitch - v.y * k, -1.54, 1.54)

# ---------------------------------------------------------------- flying
func _process(dt: float) -> void:
	if not active: return
	if _over(): stop(); return
	var real := dt / maxf(Engine.time_scale, 0.01); var p := w.player; var hud = w.hud
	p.control = false; if Pad.on and hud.aside != panel: hud.lead(panel)
	if _turning and not Binds.down("guard"): _hold(false)   # let go where nobody heard it
	_said = maxf(0.0, _said - real); if _said == 0.0: _note.text = ""
	_drive(minf(real, 0.1)); _show()
	if hud.frozen: _follow(minf(real, 0.1))
	elif w.between: w.between.process_mode = PROCESS_MODE_INHERIT
func _drive(dt: float) -> void:
	var p := w.player; var held_down := func(a: String) -> float: return float(Binds.down(a))
	var held: bool = not Con.shown() and not w.hud.chat.visible
	var go := Vector2.ZERO; var up := 0.0
	if held: go = (Vector2(held_down.call("right") - held_down.call("left"), held_down.call("back") - held_down.call("forward")) + Pad.move()).limit_length(); up = maxf(held_down.call("jump"), held_down.call("climb")) - maxf(held_down.call("sneak"), held_down.call("descend")) + Pad.trigger("rt") - Pad.trigger("lt")
	var fast := Binds.down("run") or Pad.on and Input.is_joy_button_pressed(Pad.dev, JOY_BUTTON_LEFT_STICK)
	var look := Pad.look(dt); if look != Vector2.ZERO: _turn(look)
	var to := (Basis(Vector3.UP, yaw) * Vector3(go.x, 0, go.y) + Vector3.UP * clampf(up, -1.0, 1.0)) * (FAST if fast else PACE); vel = vel.lerp(to, 1.0 - exp(-dt * 6.0))
	eye = held_in(eye + vel * dt); p.cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), eye)
	p.cam.fov = fov_of(mm); p.cam.near = 0.05; p.cam.far = Settings.v.view * 1.6 + 400.0; _optics()
## Where the camera may be: near your body, and over the ground. Under the ground, in a room or a cavern, and on the Behemoth: over your feet.
func held_in(at: Vector3) -> Vector3:
	var p := w.player; var body := p.pos + Vector3.UP * 1.6; at = body + (at - body).limit_length(LEASH)
	at.y = maxf(at.y, p.pos.y + 0.15 if _under or p.decked() else w.terrain.height(at.x, at.z) + 0.25); return at
## A real lens: the longer and the wider open, the less is sharp, and the farther you focus, the more.
func _optics() -> void:
	var h := mm * mm / (lerpf(STOPS.x, STOPS.y, blur) * CIRCLE) * 0.001   ## focused from there on, all behind is sharp
	var blurred := blur > 0.0; _attr.dof_blur_amount = blur * AMOUNT; _attr.dof_blur_near_enabled = blurred; _attr.dof_blur_far_enabled = blurred and dist < h
	if not blurred: return
	var near := h * dist / (h + dist); _attr.dof_blur_near_distance = near; _attr.dof_blur_near_transition = near * 0.75
	if dist < h: var far := h * dist / (h - dist); _attr.dof_blur_far_distance = far; _attr.dof_blur_far_transition = far
## What `World._process` keeps round the camera, with no time passing for the world. Frame generation draws every picture anew meanwhile.
func _follow(real: float) -> void:
	var c := eye; var p := w.player
	if w.hour >= 0.0: w.sky.clock = w.hour
	w.sky.update(); w.tv.clock = w.sky.clock; w.depths.update(real, c); w.builds.dark = 1.0 if Data.below(c.x) else w.sky.dark; w.builds.update(0.0, c)
	w.figs.close = c.distance_to(p.pos) + 1.0; w.ents.own(0.0); w.figs.update(0.0, c, w.sky.storm, real); w.pool.update(0.0, w.middle())
	w.tv.update(c, 0.0); w.garden.update(w.middle(), 0.0); w.lens(); w.drift()
	if w.between: w.between.process_mode = PROCESS_MODE_ALWAYS; w.between.fresh = true

# ---------------------------------------------------------------- focus and the picture
## How far away what is in the middle of the picture is.
func aimed() -> float:
	var o := w.player.cam.global_position; var d := -w.player.cam.global_basis.z; var best := FARTHEST
	var hit: Vector3 = w.terrain.nat.raycast(o, d, best); if hit.is_finite() and not _under: best = o.distance_to(hit)
	best = minf(best, w.solid.reach(o, d, best))
	var bodies := [[w.player.pos + Vector3.UP, 0.6]]
	for who in w.ents.people: var q: Dictionary = w.ents.people[who]; if who != w.my_id and q.has("at"): bodies.append([q.at + Vector3.UP, 0.6])
	for e: Dictionary in w.ents.view.values(): if e.get("node"): bodies.append([e.node.global_position + Vector3.UP, 8.0 if Data.GIANTS.has(e.sub) else (3.0 if e.kind == "harvester" else 0.8)])
	for q: Array in bodies:
		var along := (q[0] - o).dot(d) as float; if along > 0.0 and along < best and (o + d * along).distance_to(q[0]) < q[1]: best = along
	return maxf(best, NEAREST)
func focus() -> void: dist = clampf(aimed(), NEAREST, FARTHEST); _rows.focus[0].set_value_no_signal(_at(dist, NEAREST, FARTHEST))
## The picture and nothing on it: all that is ours is hidden for the one frame that is kept.
func save() -> void:
	if saving or not active: return
	saving = true; var hud = w.hud; var pad_on := Pad.view.visible; _layer.visible = false; Pad.view.visible = false
	var done := false
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame; await RenderingServer.frame_post_draw; done = hud.keep_picture()
	saving = false; Pad.view.visible = pad_on; if not is_inside_tree(): return
	_layer.visible = active
	if done: hud.toast("Picture saved"); _note.text = "Picture saved"; _said = SAID

# ---------------------------------------------------------------- on the screen
func _show() -> void:
	if w.hour < 0.0: _rows.hour[0].set_value_no_signal(w.sky.clock * 24.0)
	@warning_ignore("integer_division")
	var t := int(roundf(_rows.hour[0].value * 60.0)) % 1440; _rows.hour[1].text = "%02d:%02d" % [t / 60, t % 60]
	_rows.lens[1].text = "%d mm" % roundf(mm); _rows.focus[1].text = "%.1f m" % dist if dist < 10.0 else "%d m" % roundf(dist); _rows.blur[1].text = "%d%%" % roundf(blur * 100.0)
	panel.visible = not _bare; _hints.visible = not _bare; _mark.visible = not _bare and blur > 0.0; if _mark.visible: _mark.queue_redraw()
	_keys.text = "{walk} move     {rs} look     {rt} up     {lt} down     {back} hide     {b} leave" if Pad.on else "{walk} move     {jump} up     {sneak} down     {run} faster     hold {guard} to turn     {hit} focus     {bare} hide     {picture} save     ESC leave"
	_keys.room = _root.size.x - 80.0
## Where focusing goes.
func _cross() -> void:
	var c := _mark.size * 0.5
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: _mark.draw_line(c + d * 6.0, c + d * 12.0, Color(UI.INK, 0.9), 2.0, true)
