extends Feature
## Switching single machines off: in the window of each, or with the switch in hand, painted onto a row. What rests carries a sign that says who did it.
## The rules are in the part of the same name.

const NEAR := 18.0                 ## metres at which the sign shows the name, too
const HIGH := [160.0, 48, 40.0]    ## from above: metres at which signs show, how many of them, and how near the pointer, in pixels, for the name
var out := false                   ## the switch is in your hand
var on_ := false                   ## it wakes them, else it puts them to rest
var _drawing := false; var _done := {}; var _here: Factory.B
var _mats: Array[ShaderMaterial] = []; var _glow: Array[Node] = []; var _key := []

func _ready() -> void:
	for c: Color in [UI.AMBER, UI.GOOD]: var m := ShaderMaterial.new(); m.shader = load("res://shaders/ghost.gdshader"); m.set_shader_parameter("col", c); m.set_shader_parameter("body", 0.35); _mats.append(m)

func hello(d: Dictionary) -> void:
	w.fac.rested = d.get("off", {}).duplicate()
func on(m: String, d: Variant) -> bool:
	if m != "rested": return false
	_have(d[0], d[1]); return true
func _have(ids: Variant, who: String) -> void:
	for i in ids:
		if who != "": w.fac.rested[i] = who
		else: w.fac.rested.erase(i)
		w.builds.turn[i] = true
	_key = []
## Asked, and shown before the host has heard of it.
func ask(ids: Array, wake: bool) -> void:
	Net.send("rest", [ids, not wake]); if Net.sim == null: _have(ids, "" if wake else w.me().get("name", Net.my_name))
	Sfx.play("click"); w.hud.refresh()

# ---------------------------------------------------------------- what one reads
## Why it stands still, "" if not for this.
func rests(b: Factory.B) -> String:
	var who: String = w.fac.rested.get(b.id, ""); if who == "": return ""
	var mine: String = w.me().get("name", Net.my_name)
	return "rests, switched off" + ("" if who == mine and w.ents.people.size() < 2 else " by " + ("you" if who == mine else who))
## In the window of the machine, above its foot.
func window(c: Control, b: Factory.B, hud: Node) -> void:
	if not Switches.may(b) or b.id >= Guess.TEMP: return
	var r := UI.h(10); var l := UI.label("", 14, UI.AMBER); r.add_child(l); r.add_child(UI.gap()); var many := UI.button("", func(): var wake: bool = w.fac.rested.has(b.id); hud.close(); take(wake)); many.set_meta("what", "switch_many"); r.add_child(many)
	var one := UI.button("", func(): ask([b.id], w.fac.rested.has(b.id)); hud._rebuild()); one.set_meta("what", "switch"); r.add_child(one); c.add_child(r)
	var f := func() -> void:
		var off: bool = w.fac.rested.has(b.id); var t := rests(b); l.text = t.left(1).to_upper() + t.substr(1); one.text = "Wake" if off else "Rest"; many.text = "Wake more" if off else "Rest more"
	f.call(); hud.live.append(f)
## The signs over them, the nearest first, twelve at most. From above all in the picture, and a name where you point.
func signs(c: Control) -> void:
	for s in marked(c.size):
		var q: Vector2 = s[1]; var a: float = s[3]; c.draw_circle(q, 15.0, Color(UI.AMBER, a), true, -1, true); c.draw_circle(q, 13.0, Color(UI.PIT, 0.95 * a), true, -1, true)
		for x in [-5.0, 1.5]: c.draw_rect(Rect2(q + Vector2(x, -6), Vector2(3.5, 12)), Color(UI.BONE, a))
		if s[4]: w.hud._word(q + Vector2(0, 31), s[2], 13, UI.BONE)
## [metres, where on screen, who, how clear, whether with the name]
func marked(size: Vector2) -> Array:
	var cam := w.player.cam; var l := []; var room := Rect2(Vector2.ZERO, size).grow(20.0); var high := w.player.sky.on(); var to: Vector2 = w.player.sky.point()
	for i: int in w.fac.rested:
		var b: Factory.B = w.fac.all.get(i); if b == null or not b.data.has("xf"): continue
		var at: Vector3 = b.data.xf.origin + Vector3.UP * (Data.TOP.get(b.type, 2.0) + 1.0); var d := at.distance_to(cam.global_position); if d > (HIGH[0] if high else 42.0) or cam.is_position_behind(at): continue
		var q := cam.unproject_position(at); if room.has_point(q): l.append([d, q, w.fac.rested[i], 1.0 if high else clampf(1.5 - d / 32.0, 0.0, 1.0), q.distance_to(to) < HIGH[2] if high else d < NEAR])
	l.sort_custom(func(x, y): return x[0] < y[0]); return l.slice(0, HIGH[1] if high else 12)

# ---------------------------------------------------------------- in your hand
func busy() -> bool: return out
func pad_mode() -> String: return "trowel" if out else ""
func hint() -> String: return ("{hit} wake, drag for more     {swap} rest" if on_ else "{hit} rest, drag for more     {swap} wake") + "     {done} done"
func _may() -> bool:
	var p := w.player; return p.hands() and p.stands() and p.on == 0 and p.vehicle == 0 and p.worm == 0 and not p.bound and not p.swims and not p.idle() and p.build == "" and not p.removing and not w.feature("trowel").out and not w.playing()
func take(wake: bool) -> void:
	w.player.set_build(""); if not _may(): return
	out = true; on_ = wake; _done = {}; if w.busy() != self: away()
func away() -> void: out = false; _drawing = false; _here = null; _light()
func command(a: String) -> bool:
	if not out: return false
	if a == "swap": on_ = not on_; _drawing = false; Sfx.play("click"); return true
	return false
func guard(down: bool) -> bool:
	if not out: return false
	if down: away()
	return true
func press() -> bool:
	if not out: return false
	_drawing = true; _done = {}; _paint(_aim()); return true
func release() -> void: _drawing = false
func _aim() -> Factory.B: var r := w.player.sky.ray(); var b: Factory.B = w.feature("copy").under(r[0], r[1]); return b if b and b.id < Guess.TEMP and Switches.may(b) else null
func _paint(b: Factory.B) -> void:
	if b == null or _done.has(b.id): return
	_done[b.id] = true; if w.fac.rested.has(b.id) == on_: ask([b.id], on_); w.player.gesture(Figures.PLACE)
func step(_dt: float) -> void:
	if not out: return
	if not _may(): away(); return
	_here = _aim() if w.player.control else null; if _drawing: _paint(_here)
	_light()
## The machine you point at glows while a press would change it.
func _light() -> void:
	var b := _here if _here and w.fac.all.get(_here.id) == _here and _here.data.has("xf") and w.fac.rested.has(_here.id) == on_ else null
	var key := [b.id, w.builds.shape(b), b.data.xf, on_] if b else [0]; if key == _key: return
	_key = key; for n in _glow: n.queue_free()
	_glow.clear(); if b == null: return
	for part in Mats.model(key[1]):
		var n := Mats.multi(part.mesh, 1, false); n.material_override = _mats[int(on_)]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); _glow.append(n)
		n.multimesh.set_instance_transform(0, (b.data.xf as Transform3D).scaled_local(Vector3.ONE * 1.02) * part.xf); n.multimesh.visible_instance_count = 1
