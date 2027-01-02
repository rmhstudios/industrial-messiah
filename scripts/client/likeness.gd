class_name Likeness
extends Control
## "Your likeness": choose what your pilgrim looks like, on the pilgrim itself, standing there. The menu (on a Booth) and the game
## (hud.gd) both open it. It lies over the whole picture and catches the hand that turns the figure, the plate with the choices is
## beside it. What is chosen is on at once, for everybody, and is written to the profile, see Look.

const TABS := ["Body", "Face", "Hair", "Beard", "Raiment", "Crown"]
const WIDE := 640.0   ## of the plate, with its margin
## Where the eye rests on each page: metres above the ground, and how many metres of the picture's height are seen.
const VIEWS := [[0.98, 2.35], [1.63, 0.62], [1.52, 0.95], [1.56, 0.70], [0.92, 2.25], [1.66, 0.95]]

var look := World.mine(); var done: Callable; var tab := 0; var body: VBoxContainer; var plate: Control
var spin := 0.35; var zoom := 1.0; var _spin := 0.35; var _zoom := 1.0; var _at := Vector2(0.98, 2.35); var _back: Array[PackedByteArray] = []; var _last := -1; var _still := 9.0; var _drag := false; var _undo: Button

func _init() -> void: set_anchors_preset(Control.PRESET_FULL_RECT); mouse_default_cursor_shape = Control.CURSOR_DRAG; theme = UI.theme()
## Fills the plate. finish: what Done does.
func fill(c: VBoxContainer, frame: Control, finish: Callable) -> void:
	done = finish; plate = frame; body = c; frame.set_meta("turn", turn); _page()

# ---------------------------------------------------------------- the plate
func go(i: int) -> void: tab = i; zoom = 1.0; _page()
func _page() -> void:
	for q in body.get_children(): body.remove_child(q); q.queue_free()
	var r := UI.head(body, "Your likeness"); r.add_theme_constant_override("separation", 8); _undo = UI.button("Undo", undo); _undo.disabled = _back.is_empty(); r.add_child(_undo); r.add_child(UI.button("Surprise me", _any)); r.add_child(UI.button("Done", done, true))
	var t := UI.tabs(TABS, tab, go, UI.NOTE); t.set_meta("main", true); for b: Control in t.get_child(0).get_children(): b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(t); var under := UI.v(body.get_theme_constant("separation")); body.add_child(UI.yielding(under))
	match tab:
		0:
			_said(under, "Begin from", ""); var g := UI.grid(3, 8); under.add_child(g)
			for i in Look.SAINTS.size():
				var b := _picture(Look.SIZE, i, "", look == Look.saint(i), _become.bind(i), Vector2(173, 170)); (b.get_child(0) as Control).offset_bottom = -30; var n := UI.label(Look.SAINTS[i][0], UI.NOTE, UI.BONE, "body", 600); n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); n.offset_top = -32; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; n.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(n); g.add_child(b)
			_colours(under, "Skin", Look.SKIN); _slider(under, "Height", Look.TALL); _slider(under, "Build", Look.BROAD)
		1: for q in [["Width", Look.WIDE], ["Jaw", Look.JAW], ["Chin", Look.CHIN], ["Cheeks", Look.CHEEK], ["Nose", Look.NOSE], ["Eyes", Look.EYES], ["Lips", Look.LIPS], ["Brow", Look.BROW]]: _slider(under, q[0], q[1])
		2:
			_choices(under, "Hair", Look.HAIR, 5); _colours(under, "Colour", Look.HAIRC); var h: Array = Look.HAIRS[look[Look.HAIR]]
			if h[0]: _slider(under, "Fullness", Look.VOLUME)
			if h[3] > 0.0: _slider(under, "Length", Look.LENGTH)
		3:
			_choices(under, "Beard", Look.BEARD, 5); _colours(under, "Colour", Look.HAIRC); if Look.BEARDS[look[Look.BEARD]][0]: _slider(under, "Length", Look.BEARDL)
		4:
			_choices(under, "Raiment", Look.ROBE); _choices(under, "Hem", Look.TRIM); _choices(under, "Cloak", Look.CLOAK); _colours(under, "Linen", Look.LINEN); if look[Look.ROBE] != 1: _colours(under, "Wool", Look.WOOL)
			_colours(under, "Cord", Look.CORD); if look[Look.TRIM]: _colours(under, "Hem", Look.TRIMC)
			if look[Look.CLOAK] and not look[Look.DYE]: _colours(under, "Cloak", Look.CLOAKC)
		5:
			_choices(under, "Crown", Look.CROWN); if look[Look.CROWN] >= 5 and not look[Look.DYE]: _colours(under, "Cloth", Look.BANDC)   # dyed, it goes with the robe
			elif look[Look.CROWN] == 1: _colours(under, "Cord", Look.CORD)
			_choices(under, "Light", Look.LIGHT); if Look.LIGHTS[look[Look.LIGHT]][0]: _colours(under, "Colour", Look.LIGHTC)
func _said(to: Control, t: String, of: String) -> Label:
	var r := UI.h(10); r.custom_minimum_size.y = 24; r.add_child(UI.label(t, UI.NOTE, UI.BONE, "body", 700)); var l := UI.label(of, UI.NOTE, UI.DIM); r.add_child(l); to.add_child(r); return l
func _choices(to: Control, t: String, i: int, across := 7) -> void:
	var l: Array = Look.CHOICES[i]; var said := _said(to, t, l[look[i]][1]); var g := UI.grid(across, 6); to.add_child(g); var s := floorf((536.0 - 6.0 * (across - 1)) / across)
	for k in l.size():
		if not _locked(i, k): g.add_child(_picture(i, k, l[k][1], look[i] == k, _choose.bind(i, k), Vector2(s, s))); continue
		# Not to be had yet: it can be pointed at and pressed, with a controller too, and says why
		var tell := func(): said.text = LOST
		var b := _picture(i, k, "%s. %s" % [l[k][1], LOST], false, tell, Vector2(s, s)); (b.get_child(0) as Control).modulate.a = 0.3; b.mouse_entered.connect(tell); b.mouse_exited.connect(func(): said.text = l[look[i]][1]); b.set_meta("locked", true)
		var lock := UI.Lock.make(22); lock.set_anchors_and_offsets_preset(Control.PRESET_CENTER); lock.offset_left = -11; lock.offset_top = -11; lock.offset_right = 11; lock.offset_bottom = 11; b.add_child(lock); g.add_child(b)
## Choices that have to be earned, see `Look.LOCKED`. Whoever wears one keeps it.
const LOST := "Lies in the lost treasury"
func _locked(i: int, k: int) -> bool: var a: String = Look.LOCKED.get(i, {}).get(k, ""); return a != "" and look[i] != k and not a in Settings.achievements
func _picture(i: int, k: int, t: String, on: bool, f: Callable, s: Vector2) -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = s; b.tooltip_text = t; b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; UI.faces(b, on); b.pressed.connect(func(): Sfx.play("click"); f.call())
	var p := TextureRect.new(); p.texture = Look.picture(i, k); p.set_anchors_preset(Control.PRESET_FULL_RECT); p.offset_left = 4; p.offset_top = 4; p.offset_right = -4; p.offset_bottom = -4; p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(p); return b
func _colours(to: Control, t: String, i: int) -> void:
	var l: Array = Look.COLOURS[i]; var r := UI.h(12); to.add_child(r); var n := UI.label(t, UI.NOTE); n.custom_minimum_size.x = 60; r.add_child(n); var g := UI.h(0); r.add_child(g)
	for k in l.size(): var s := Swatch.new(); s.color = Color(l[k] as String); s.on = look[i] == k and not (look[Look.DYE] and i == Look.robe(look)); s.pressed.connect(func(): Sfx.play("click"); _choose(i, k)); g.add_child(s)
func _slider(to: Control, t: String, i: int) -> void:
	var r := UI.h(12); r.custom_minimum_size.y = 46 if tab == 1 else 38; var n := UI.label(t, UI.NOTE); n.custom_minimum_size.x = 100; r.add_child(n); var s := UI.slider(look[i] - Look.MID, [-Look.MID, Look.MID, 1.0], func(x: float): _put(i, int(x) + Look.MID, true), 380); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(s); to.add_child(r)

## A drop of colour.
class Swatch extends BaseButton:
	var color := Color.WHITE; var on := false
	func _init() -> void: custom_minimum_size = Vector2(29, 34); focus_mode = Control.FOCUS_NONE; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var c := size * 0.5; var r := 13.5 if on else (12.0 if is_hovered() else 11.0)
		if on: draw_circle(c, r + 2.0, UI.SPICE, true, -1, true); draw_circle(c, r - 1.0, UI.INK, true, -1, true); r -= 3.0
		draw_circle(c, r, color, true, -1, true); draw_arc(c, r, 0, TAU, 40, Color(UI.BONE, 0.7), 1.3, true)

# ---------------------------------------------------------------- changing something
func _put(i: int, v: int, slides := false) -> void:
	if look[i] == v: return
	if not slides or _last != i or _still > 1.5: _keep()   # one drag of a slider is one step back
	_last = i if slides else -1; _still = 0.0; look[i] = v; _show()
func _choose(i: int, v: int) -> void:
	if _locked(i, v): return
	if look[Look.DYE] and i == Look.robe(look): _keep(); _last = -1; look = Look.undyed(look); look[i] = v; _show(); _page()   # a colour for the robe takes the dye out
	elif look[i] != v: _put(i, v); _page()
func _keep() -> void:
	_back.append(look.duplicate()); if _back.size() > 200: _back.pop_front()
	if is_instance_valid(_undo): _undo.disabled = false
func _become(i: int) -> void: if look != Look.saint(i): _keep(); _last = -1; look = Look.saint(i); _show(); _page()
func _any() -> void: _keep(); _last = -1; look = Look.any(randi()); _show(); _page()
func undo() -> void: if _back: look = _back.pop_back(); _last = -1; _show(); _page()
func _show() -> void:
	if world(): world().wear(look)
	else: Settings.profile.look = Look.to_text(look); Settings.save()   # the menu makes its stage a moment later, and that asks for itself
func _shortcut_input(e: InputEvent) -> void: if is_visible_in_tree() and e is InputEventKey and e.pressed and e.keycode == KEY_Z and e.is_command_or_control_pressed(): undo(); accept_event()

# ---------------------------------------------------------------- looking at it
var in_: Node   ## where the figure stands, a World or the menu's Booth
func world() -> Node: return in_ if is_instance_valid(in_) else null
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: _drag = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom *= 0.88
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom /= 0.88
	elif e is InputEventMagnifyGesture: zoom /= e.factor
	elif e is InputEventMouseMotion and _drag: spin -= e.relative.x * 0.009
	zoom = clampf(zoom, 0.5, 1.8); accept_event()
## The right stick: about, and closer or farther.
func turn(v: Vector2, dt: float) -> void: spin += v.x * dt * 3.0; zoom = clampf(zoom * exp(v.y * dt * 1.5), 0.5, 1.8)
func _process(dt: float) -> void:
	_light(dt); _still += dt
	var k := 1.0 - exp(-dt * 7.0); _spin = lerpf(_spin, spin, 1.0 - exp(-dt * 12.0)); _zoom = lerpf(_zoom, zoom, k); _at = _at.lerp(Vector2(VIEWS[tab][0], VIEWS[tab][1]), k)
func _exit_tree() -> void:
	if is_instance_valid(_lamp): _lamp.queue_free()
## At night colours cannot be told apart, so a lamp is held up beside the camera.
var _lamp: OmniLight3D
func _light(dt: float) -> void:
	var w := world() as World; if w == null or w.sky.dark < 0.05: return
	if _lamp == null: _lamp = OmniLight3D.new(); _lamp.omni_range = 7.0; _lamp.omni_attenuation = 0.8; _lamp.light_color = Color("fff0dc"); _lamp.light_energy = 0.0; _lamp.light_specular = 0.0; w.add_child(_lamp)
	var c := w.player.cam.global_transform; _lamp.global_position = c.origin + c.basis.y * 0.5 - c.basis.x * 0.7; _lamp.light_energy = lerpf(_lamp.light_energy, w.sky.dark * 1.6 * clampf(_at.y * _zoom, 0.6, 2.4), 1.0 - exp(-dt * 3.0))
func turned() -> float: return _spin
## The camera that looks at somebody standing at `foot`. yaw: the side it stands on. far: metres it can stand back. -> [Transform3D, angle, how near things
## may come: what grows between the two is not drawn]
func eye(foot: Vector3, yaw: float, far := 4.2) -> Array:
	var tall := _at.y * _zoom; far = minf(far, clampf(tall * 1.9, 1.15, 4.2)); var h := lerpf(1.62 * Look.tall(look), _at.x * Look.tall(look), clampf(_zoom, 0.0, 1.0) if _zoom < 1.0 else 1.0); var s := size; var free := (s.x - WIDE * plate.scale.x) * 0.5 if is_instance_valid(plate) else s.x * 0.5
	var b := Basis(Vector3.UP, yaw); var side := (0.5 - free / maxf(s.x, 1.0)) * tall * s.x / maxf(s.y, 1.0); return [Transform3D(b, foot + Vector3.UP * h + b.x * side + b.z * far), rad_to_deg(2.0 * atan(tall * 0.5 / far)), maxf(0.05, far - 1.25)]
