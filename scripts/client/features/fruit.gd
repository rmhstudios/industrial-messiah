extends Feature
## The tree of the forbidden fruit: where it stands, the fruit on its low bough, what the fruit would give, and how it is eaten.
## The curses that run stand beside the gauges. The rules are in `Fruit`, the numbers in `Data.FRUIT`.

const BOUGH := Vector3(2.4, 2.55, 2.6)   ## where the stem hangs, seen from the trunk. Over the ground the same as `Fruit.BOUGH`
const BIG := 1.55                      ## how much larger than its model it hangs there
const HEART := Vector3(0, -0.235 * BIG, 0)   ## the middle of the fruit, seen from there
const NEAR := 5.0; const CONE := 14.0   ## metres over the ground and degrees within which you can take it
const STAR := Vector2(8, 13)           ## metres between which the rim of light behind it becomes a star with the fruit in its middle
const CORE := Vector2(18, 28)          ## then the fruit is too small to see and the star comes before it, clear of trunk and leaves
const RISE := Vector2(28, 45); const HIGH := 9.5   ## and at last it stands over the crown, as many metres above the fruit, where no roof hides it. Whoever comes near sees it come down
const SWAY := 4.0; const WAIT := 1.5    ## degrees, and seconds after a bite until the host must have heard of it
var at := Vector2.INF; var hang := []   ## where the tree stands, and [gift, rank that ripened it]
var curses := {}                        ## curse -> seconds left, counted down here between two states
var hold := 0.0                         ## seconds it has been held
var _tree: Node3D; var _fruit := Node3D.new(); var _star := MeshInstance3D.new(); var _shine := ShaderMaterial.new(); var _lamp := OmniLight3D.new(); var _row: Array; var _bare: Array
var _on := false; var _bit := -1; var _bit_t := 0.0; var _gone := -1; var _only := 0; var _new := true; var _t := 0.0   ## _bit: the rank whose fruit you bit into, _gone: whose is eaten for certain
var _plate := UI.Plate.new(Vector4(20, 10, 22, 13), {cut = Vector4(14, 14, 14, 14)}); var _name := UI.title("", 22, UI.GOOD); var _say := UI.wrap(UI.label("", 15), 180); var _ring := UI.Ring.new(54.0); var _marks := {}; var _all := UI.h(7); var _behind := 0

func _ready() -> void:
	_fruit.visible = false; add_child(_fruit); var f := Mats.node("forbidden"); f.scale = Vector3.ONE * BIG; f.rotation.y = 0.25; _fruit.add_child(f); for m: MeshInstance3D in f.get_children(): m.layers = 2   # its own lamp hangs so near that it would only bleach it
	_shine.shader = load("res://shaders/ripe.gdshader"); var sheet := QuadMesh.new(); sheet.material = _shine; _star.mesh = sheet; _star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _star.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0); _fruit.add_child(_star)
	_lamp.light_color = Color(1.0, 0.36, 0.20); _lamp.omni_range = 13.0; _lamp.shadow_enabled = false; _lamp.light_cull_mask = 1; _lamp.position = HEART + Vector3(0, 0, 0.45); _fruit.add_child(_lamp)
	var b := UI.v(1); _plate.add_child(b); for l: Label in [_name, _say, UI.label("and a curse", 15, UI.BAD, "slant", 500)]: b.add_child(l)
	_plate.visible = false; _plate.mouse_filter = Control.MOUSE_FILTER_IGNORE; w.hud._pin(_plate, 0.5, 0.5, Vector2(62, -20), Vector2.ZERO); _plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	var k := UI.Keys.make("{use}", 16, 0.5); k.set_anchors_preset(Control.PRESET_FULL_RECT); k.size_flags_vertical = Control.SIZE_FILL; _ring.add_child(k); _ring.color = UI.SPICE; _ring.visible = false; w.hud.main.add_child(_ring); _all.visible = false; w.hud.vitals.add_child(_all)
	for c: String in Data.FRUIT.curses:
		var q := UI.v(1); q.size_flags_vertical = Control.SIZE_SHRINK_CENTER; q.visible = false; var r := UI.Ring.new(54.0); r.color = UI.BAD; var i := UI.icon("curse_" + c, 34.0); i.set_anchors_preset(Control.PRESET_FULL_RECT); for s in 4: i.set_offset(s, 10.0 if s < 2 else -10.0)
		r.add_child(i); var l := UI.label("", 14, UI.BONE, "num", 700); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; q.add_child(r); q.add_child(l); _all.add_child(q); _marks[c] = [q, r, l]

# ---------------------------------------------------------------- what the host tells
func hello(d: Dictionary) -> void: state(d); _new = false
func state(d: Dictionary) -> void:
	_root(d.get("at", Vector2.INF), d.get("turn", 0.0)); _only = d.get("only", 0); var left: Dictionary = d.get("curses", {})
	for k in left: if absf(left[k] - curses.get(k, -9.0)) > 1.5: curses[k] = float(left[k])   # else it would jump to and fro
	for k in curses.keys(): if not left.has(k): curses.erase(k)
	var h: Array = d.get("hang", []); if h and h[1] == _gone: h = []   # said before it was eaten
	if h and (hang.is_empty() or hang[1] != h[1]) and not _new and not w.title: Sfx.play("ripe", _fruit.global_position)
	hang = h.duplicate(); if _bit >= 0 and (hang.is_empty() or hang[1] != _bit or _bit_t <= 0.0): _bit = -1   # it was not to be: there it hangs again
	_show()
func on(m: String, d: Variant) -> bool:
	if m != "ate": return false
	if _bit < 0: Sfx.play("bite", _fruit.global_position)   # else you have heard it already
	if hang: _gone = hang[1]
	hang = []; _bit = -1; curses[d[2]] = float(d[3]); _show(); if w.title: return true
	var g: Dictionary = Data.FRUIT.gifts[d[1]]; var c: Dictionary = Data.FRUIT.curses[d[2]];
	var who := Pattern.seen(d[0]).strip_edges(); w.hud.big("%s did eat." % (who if who else "A certain labourer"), "", UI.BONE, 2.6); w.hud.big(g.name, words(d[1]), UI.GOOD, 3.0); w.hud.big(c.name, "%s, for %d minutes" % [c.say, roundi(d[3] / 60.0)], UI.BAD, 3.0); return true
static func words(gift: String) -> String: var g: Dictionary = Data.FRUIT.gifts[gift]; return g.say % roundi(absf(g.gain) * 100.0)
## What everybody sees at once, whatever told of it.
func _show() -> void: _fruit.visible = not hang.is_empty() and hang[1] != _bit and at.is_finite(); w.figs.dress(_behind > 0 or curses.has("shame") and w.mod("wane") > 0.0)
func _root(q: Vector2, turn: float) -> void:
	if q == at: return
	if _tree: _tree.queue_free(); _tree = null; w.statics.erase(_row); w.fac.keep_out.erase(_bare); w.garden.unroot(at)
	at = q; if not q.is_finite(): return
	_tree = Mats.node("knowledge"); _tree.transform = Transform3D(Basis(Vector3.UP, turn), w.terrain.at(q)); add_child(_tree); _fruit.position = _tree.transform * BOUGH; _fruit.rotation.y = turn
	_row = ["knowledge", _tree.transform]; w.statics.append(_row); _bare = [q, Data.FRUIT.room]; w.fac.keep_out.append(_bare); w.garden.root(q, 0.9, 3)

# ---------------------------------------------------------------- eating
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	if not _fruit.visible or w.player.on or not w.player.hands() or w.player.extra or w.player.p2().distance_to(Vector2(_fruit.position.x, _fruit.position.z)) > NEAR or dir.angle_to(_fruit.transform * HEART - o) > deg_to_rad(CONE): return {}
	return {use = "", text = "Only the host may eat"} if _only and _only != w.my_id else {use = "bite", text = "Eat (hold)"}
func use(target: Dictionary) -> bool:
	if target.get("use", "") == "bite" and not _on: _on = true; hold = 0.0
	return true
func released(_a: String) -> void: _on = false
func _bite() -> void:
	_on = false; _bit = hang[1]; _bit_t = WAIT; Sfx.play("bite", _fruit.global_position); Net.send("bite", [_bit]); _show()

func step(dt: float) -> void:
	_t += dt; _bit_t -= dt; var t: Dictionary = w.player.target; var mine: bool = t.get("by", "") == id and _fruit.visible
	_on = _on and mine and t.get("use", "") == "bite"; hold = hold + dt if _on else 0.0; if hold >= Data.FRUIT.hold: _bite(); mine = false
	if _fruit.visible: _breathe()
	_count(dt); _draw(mine)
func _breathe() -> void:
	_fruit.rotation.z = deg_to_rad(SWAY) * sin(_t * 1.31); _fruit.rotation.x = deg_to_rad(SWAY * 0.6) * sin(_t * 0.83 + 1.0); var c := get_viewport().get_camera_3d(); if c == null: return
	_lamp.light_energy = 0.4 + 4.5 * w.sky.dark   # by day it would only wash out what it lights
	var heart := _fruit.transform * HEART; var d := c.global_position.distance_to(heart); var k := smoothstep(CORE.x, CORE.y, d); var from := heart + Vector3.UP * HIGH * smoothstep(RISE.x, RISE.y, d)
	_shine.set_shader_parameter("far", smoothstep(STAR.x, STAR.y, d)); _shine.set_shader_parameter("heart", lerpf(0.36, 0.20, k))
	_star.scale = Vector3.ONE * lerpf(1.9, (0.34 - 0.07 * w.sky.dark * k) * pow(d, 0.8), smoothstep(STAR.x, STAR.y, d))   # metres. It shrinks more slowly than all else, so that from the far end of the garden it is still a star
	_star.position = _fruit.transform.affine_inverse() * (from + (from - c.global_position) / maxf(d, 0.01) * lerpf(0.45, -4.0, k))
func _count(dt: float) -> void:
	if curses.is_empty() and not _all.visible and _behind == 0: return
	var by := w.mod("wane"); for k in curses: curses[k] = maxf(0.0, curses[k] - dt * by)
	var row := curses.keys(); row.sort_custom(func(a, b): return curses[a] > curses[b]); w.hud.keep_vitals = not row.is_empty(); _all.visible = not row.is_empty() or _behind > 0
	for k in _marks: _marks[k][0].visible = curses.has(k) or _behind > 0
	for i in row.size():
		var m: Array = _marks[row[i]]; if m[0].get_index() != i: _all.move_child(m[0], i)
		m[1].value = curses[row[i]] / Data.FRUIT.curse; var s := UI.clock(curses[row[i]]); if m[2].text != s: m[2].text = s
func _draw(mine: bool) -> void:
	var seen: bool = mine and w.hud.prompt.visible or _behind > 0; if seen != _plate.visible: _plate.visible = seen
	if mine and _name.text != Data.FRUIT.gifts[hang[0]].name: _name.text = Data.FRUIT.gifts[hang[0]].name; _say.text = words(hang[0]); _plate.reset_size()
	var key: Control = w.hud.prompt_b if Pad.on else w.hud.prompt_k; var on_: bool = mine and _on or _behind > 0; if on_ != _ring.visible: _ring.visible = on_; for c: Control in [w.hud.prompt_b, w.hud.prompt_k]: c.modulate.a = 0.0 if on_ else 1.0   # it brings its own key
	if not on_: return
	_ring.value = clampf(hold / Data.FRUIT.hold, 0.0, 1.0); _ring.shown = _ring.value; _ring.queue_redraw()
	_ring.size = _ring.custom_minimum_size; _ring.position = key.global_position - w.hud.main.global_position + Vector2(key.size.x + 4.0 - _ring.size.x, (key.size.y - _ring.size.y) * 0.5)   # clear of the words
## Everything at once behind the cover: letters, rings, signs and leaves.
func warm(stand: Node3D) -> void:
	var s := _star.duplicate(); s.transform = Transform3D(Basis().scaled(Vector3.ONE * 0.05), Vector3.ZERO); stand.add_child(s)
	_behind = 1; _show(); for i in 4: await get_tree().process_frame
	_behind = 0; _show()
