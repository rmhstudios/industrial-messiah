class_name Armoury
extends VBoxContainer
## The armoury in the window of the carpenter's shop: which weapons there are, what they cost, which two are carried and what is set into them.
## Opened by the feature `arms`, the rules are in scripts/sim/parts/arms.gd.
## The window is kept and made anew by the hud as it sees fit, so what is chosen is remembered here and the rest is drawn from what is known.

const SHADE := Color(0.3, 0.2, 0.42, 0.4)   ## what nobody knows how to make is seen as its shadow
const HOLDS := ["first", "second", "third"]   ## strongholds by their pattern, 4 5 6: the field they stand at

static var page := 0        ## 0 the weapons, 1 the other things made here, see windows/workshop.gd
static var pick := "sword"  ## the weapon on the right
static var mark := "coal"   ## the imbuement of which the line at the foot tells

var w: World
var _sig := ""; var _list: VBoxContainer; var _name: Label; var _kind: Label; var _pips: HBoxContainer; var _view: View; var _line: Label; var _act: HBoxContainer; var _places: HBoxContainer; var _tiles: GridContainer; var _foot: HBoxContainer

static func lay(world: World, v: Control) -> void:
	var b := Armoury.new(); b.w = world; (v.get_meta("arms", v) as Control).add_child(b); world.hud.live.append(b.look); b.look()

func _init() -> void:
	add_theme_constant_override("separation", 10)
	var top := UI.h(14); add_child(top)
	_list = UI.v(4); _list.custom_minimum_size.x = 250; top.add_child(_list)
	var card := UI.card(10); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(card); var v := UI.v(6); card.add_child(v)
	var h := UI.h(12); v.add_child(h); _name = UI.label("", UI.TITLE, UI.BONE, "body", 600); h.add_child(_name); _kind = UI.label("", UI.NOTE, UI.DIM); h.add_child(_kind); h.add_child(UI.gap()); _pips = UI.h(0); h.add_child(_pips)
	_view = View.new(); _view.custom_minimum_size = Vector2(0, 136); v.add_child(_view)
	_line = UI.label("", UI.NOTE); v.add_child(_line)
	_act = UI.h(10); _act.custom_minimum_size.y = 36; v.add_child(_act)
	_places = UI.h(8); v.add_child(_places)
	_tiles = UI.grid(3, 4); add_child(_tiles)
	_foot = UI.h(12); _foot.custom_minimum_size.y = 36; add_child(_foot)

# ---------------------------------------------------------------- what is known
func _me() -> String: return w.my_stat()[Rows.Crew.NAME]
## All that is mine, as the part has it. Before the host has said anything: the sword, as everybody has it.
func row() -> Dictionary: return w.feature("arms").rows.get(_me(), {own = {sword = [1, ["", ""]]}, hold = ["sword", ""], have = []})
func tier(n: String) -> int: return row().own.get(n, [0])[0]
func _best() -> int: return row().own.values().reduce(func(m, r): return maxi(m, r[0]), 1)
## Whether anybody knows yet how this one is made. A client hears only of the banners that are down now: of a hold that was broken and has its banner
## again it knows from what the crew owns, or from what the part tells under "\nknown".
func known(n: String) -> bool:
	if Net.sim: return Net.sim.parts.arms.known(n)
	var d: Dictionary = Data.WEAPONS[n]; var rows: Dictionary = w.feature("arms").rows
	if not d.has("pattern") or n in rows.get(Arms.KNOWN, []): return true
	if w.mod("raids") <= 0.0: return w.st.level >= Data.ERGS[int(d.pattern) - 3].level
	var camp: Array = w.feature("strongholds").rows.get(d.pattern, [])
	return camp.size() > 6 and camp[6] == 1 or rows.values().any(func(r): return r is Dictionary and r.get("own", {}).has(n))
static func title(n: String, t: int) -> String: var d: Dictionary = Data.WEAPONS[n]; return d.get("top", d.name) if t >= 5 else d.name
## Where this imbuement sits, "" for nowhere.
func _sits(id: String) -> String:
	var own: Dictionary = row().own
	for n: String in own: if id in (own[n][1] as Array).slice(0, Arms.places(own[n][0])): return n
	return ""

# ---------------------------------------------------------------- the window
## Draws all of it again when something it shows has changed.
func look() -> void:
	if not visible or w.hud == null: return
	var goods := {}
	for c: Dictionary in Data.ARM_TIERS.map(func(t): return t.goods) + Data.IMBUE.values().map(func(d): return d.get("goods", {})): for k: String in c: goods[k] = w.have(k)
	goods.fang = w.have("fang")
	var sig := str([pick, mark, row(), goods, w.st.level, w.st.techs.size(), w.hud.off("workshop"), Data.WEAPONS.keys().filter(known), w.gratis])
	if sig == _sig: return
	_sig = sig; _draw_list(); _draw_weapon(); _draw_imbues(); _offer_first()
## Where the highlight of a controller begins: on what can be done with the weapon shown, else on its row.
func _offer_first() -> void:
	var win: Node = self
	while win and not win.has_meta("slot"): win = win.get_parent()
	if win == null: return
	var first: Array = _act.get_children().filter(func(c): return c is Button and not c.disabled)
	win.set_meta("first", first[0] if first else _list.get_child(Data.WEAPONS.keys().find(pick)))
static func _clear(c: Control) -> void: for q in c.get_children(): c.remove_child(q); q.queue_free()
## A button that the highlight of a controller finds again after the window was drawn anew.
func _button(t: String, what: String, f: Callable, primary := false) -> Button: var b := UI.button(t, f, primary); b.set_meta("what", what); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return b
## A plate that can be pressed, with whatever is laid on it.
func _plate(what: String, on: bool, sz: Vector2, f: Callable) -> Array:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = sz; b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; b.set_meta("what", what); UI.faces(b, on); b.pressed.connect(func(): Sfx.play("click"); f.call())
	var h := UI.h(8); h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); h.offset_left = 8; h.offset_right = -10; h.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(h); return [b, h]
static func _quiet(l: Control) -> Control: l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return l

func _draw_list() -> void:
	_clear(_list); var hold: Array = row().hold
	for n: String in Data.WEAPONS:
		var t := tier(n); var q := _plate("arm_" + n, pick == n, Vector2(250, 52), _choose.bind(n)); var h: HBoxContainer = q[1]; _list.add_child(q[0])
		var pic := UI.icon("arm_" + n, 50); h.add_child(_quiet(pic)); if t == 0 and not known(n): pic.modulate = SHADE
		var v := UI.v(1); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(v)
		v.add_child(_quiet(UI.label(title(n, t), UI.NOTE, UI.BONE if t else UI.DIM, "body", 600))); if t: v.add_child(_quiet(UI.pips(t, 5)))
		h.add_child(UI.gap()); var at := hold.find(n); if at >= 0: h.add_child(_quiet(UI.label("%d" % (at + 1), UI.LEAD, UI.SPICE_PEN, "body", 800)))

## Harm of a quick and of a slow blow at a tier.
static func _harm(n: String, t: int) -> String: return "%d, slow %d" % [roundi(Arms.hit(n, t, 0)), roundi(Arms.hit(n, t, 3))]
func _draw_weapon() -> void:
	var n := pick; var d: Dictionary = Data.WEAPONS[n]; var t := tier(n)
	_name.text = title(n, t); _kind.text = "%s, %s" % [String(d["class"]).capitalize(), "two hands" if d.two else "one hand"]
	_clear(_pips); if t: _pips.add_child(_quiet(UI.label(Data.ARM_TIERS[t - 1].name, UI.NOTE, UI.DIM))); var gap := Control.new(); gap.custom_minimum_size.x = 8; _pips.add_child(gap); _pips.add_child(UI.pips(t, 5))
	_view.put(n, maxi(t, 1), ImbueFx.pair(ImbueFx.acting(n, row().own[n])) if t else Vector2i.ZERO); _view.self_modulate = SHADE if t == 0 and not known(n) else Color.WHITE
	var next := t + 1 if t else Arms.start_tier(_best())
	_line.text = "Harm %s" % _harm(n, t if t else next) + ("   →   %s %s" % [Data.ARM_TIERS[next - 1].name, _harm(n, next)] if t and t < 5 else "")
	_clear(_act)
	if t == 0 and not known(n):
		var where: String = "Rank %d" % Data.ERGS[int(d.pattern) - 3].level if w.mod("raids") <= 0.0 else "Its pattern lies in the stronghold of the %s field" % HOLDS[int(d.pattern) - 4]
		_act.add_child(_quiet(UI.label(where, UI.NOTE, UI.SPICE_PEN))); _places_row(n, t); return
	if t < 5:
		var cost := Arms.make_cost(n, next) if t == 0 else Arms.raise_cost(n, next); var rank: Dictionary = Data.ARM_TIERS[next - 1]
		var why := ""
		if t and not w.st.techs.has(rank.get("tech", "")) and rank.has("tech"): why = "Research %s" % Data.TECHS[rank.tech].name
		elif t and w.st.level < rank.rank: why = "Rank %d" % rank.rank
		var here: bool = w.hud.off("workshop") == 0.0
		var b := _button(why if why else "Make" if t == 0 else "Raise", "act", _work.bind("arm_make" if t == 0 else "arm_raise", n, cost), true)
		b.disabled = why != "" or here and w.cant_afford(cost) != ""; _act.add_child(b)
		var c := UI.cost(cost, w.stock()); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _act.add_child(c)
	_act.add_child(UI.gap())
	if t:
		var hold: Array = row().hold
		for i in 2:
			var on: bool = hold[i] == n; var b := _button(["First", "Second"][i], "hold%d" % i, _carry.bind(n, i), on); _act.add_child(b)
			b.disabled = i == 0 and on or i == 1 and hold[0] == n and hold[1] == ""   # the first place is never empty
	_places_row(n, t)
## The places for imbuements in this weapon: what sits there, pressed to take it out, or from which tier there is one.
func _places_row(n: String, t: int) -> void:
	_clear(_places); var q: Array = row().own.get(n, [0, ["", ""]])
	for i in 2:
		var id: String = q[1][i] if i < Arms.places(t) else ""
		var b := _button(Data.IMBUE[id].name + "  ✕" if id else "Empty" if i < Arms.places(t) else "Tier %d" % [3, 5][i], "place%d" % i, _place.bind(n, i, ""))
		b.disabled = id == ""; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _places.add_child(b)

func _draw_imbues() -> void:
	_clear(_tiles); var r := row()
	for id: String in Data.IMBUE:
		var def: Dictionary = Data.IMBUE[id]; var owned: bool = id in r.have; var q := _plate("imbue_" + id, mark == id, Vector2(280, 34), _mark.bind(id)); var h: HBoxContainer = q[1]; _tiles.add_child(q[0])
		var pic := UI.icon("imbue_" + id, 26); h.add_child(_quiet(pic)); if def.get("won", false) and not owned: pic.modulate = SHADE
		h.add_child(_quiet(UI.label("?" if def.get("won", false) and not owned else def.name, UI.NOTE, UI.BONE if owned else UI.DIM, "body", 600)))
		h.add_child(UI.gap()); var sits_at := _sits(id); if sits_at: h.add_child(_quiet(UI.icon("arm_" + sits_at, 32)))
		elif owned: h.add_child(_quiet(UI.label("Owned", UI.NOTE, UI.GOOD)))
	_clear(_foot); var d: Dictionary = Data.IMBUE[mark]; var got: bool = mark in r.have; var here: bool = w.hud.off("workshop") == 0.0
	if d.get("won", false) and not got: _foot.add_child(_quiet(UI.label("A captain has it", UI.NOTE, UI.DIM))); return
	_foot.add_child(_quiet(UI.label(d.say, UI.NOTE)))
	_foot.add_child(UI.gap())
	if not got:
		var c := UI.cost(d.goods, w.stock()); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _foot.add_child(c)
		var b := _button("Make", "imbue", _work.bind("imbue_make", mark, d.goods), true); b.disabled = here and w.cant_afford(d.goods) != ""; _foot.add_child(b); return
	var t := tier(pick); var at := _sits(mark)
	if at == pick: return   # its place above takes it out
	var free := range(Arms.places(t)).filter(func(i): return row().own[pick][1][i] == "")
	var why := "Already in the Flaming sword" if mark == "coal" and pick == "sword" and t >= 5 else "Tier 3" if t and t < 3 else "No free place" if t and free.is_empty() else ""
	if t and free and d.get("won", false): var other: String = row().own[pick][1][1 - free[0]]; if other and Data.IMBUE[other].get("won", false): why = "A weapon can hold only one of the captains' gifts"
	if t == 0: return
	if why: _foot.add_child(_quiet(UI.label(why, UI.NOTE, UI.DIM))); return
	_foot.add_child(_button("Set", "imbue", _place.bind(pick, free[0], mark), true))

# ---------------------------------------------------------------- doing
func _choose(n: String) -> void: pick = n; look()
func _mark(id: String) -> void: mark = id; look()
## A copy of my row to write the guess into.
func _guessed() -> Dictionary: var r := row().duplicate(true); w.feature("arms").rows[_me()] = r; return r
## Made or raised: only at the shop. The result is shown at once, the host's word replaces it.
func _work(act: String, id: String, cost: Dictionary) -> void:
	if w.hud.off("workshop") != 0.0: w.hud.go_to("workshop"); return
	var next := Arms.start_tier(_best()); var q := Net.send(act, [id])
	if Net.sim == null and not w.gratis: w.guess.spend(q, cost)
	var r := _guessed()
	match act:
		"arm_make": r.own[id] = [next, ["", ""]]
		"arm_raise": r.own[id][0] += 1
		"imbue_make": r.have.append(id)
	look()
func _carry(n: String, i: int) -> void:
	var h: Array = row().hold.duplicate()
	if i == 0: h = [n, h[0] if h[1] == n else h[1]]
	elif h[1] == n: h[1] = ""
	elif h[0] == n: h = [h[1], n]
	else: h[1] = n
	Net.send("arm_hold", h); _guessed().hold = h; look()
## Sets `id` into a place of a weapon, "" takes out what is there. It leaves whatever it sat in.
func _place(n: String, i: int, id: String) -> void:
	if w.hud.off("workshop") != 0.0: w.hud.go_to("workshop"); return
	Net.send("imbue_set", [n, i, id]); var r := _guessed()
	if id: for q: Array in r.own.values(): for k in 2: if q[1][k] == id: q[1][k] = ""
	r.own[n][1][i] = id; look()

## Makes what a weapon is seen in: a world of its own with the sun and the sky of a bright room, a camera and the model. -> the model's holder
static func stage(vp: SubViewport, n: String, tier_: int) -> MultiMeshInstance3D:
	var m := Mats.multi(Figures.arm_mesh(n), 1); m.multimesh.visible_instance_count = 1; m.multimesh.set_instance_custom_data(0, Color(tier_, 0, 0, 0)); m.multimesh.set_instance_transform(0, Transform3D.IDENTITY); vp.add_child(m); return m
static func room(vp: SubViewport, across: float) -> void:
	vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = across; cam.position = Vector3(0, 0, 5); vp.add_child(cam)
	var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("c9d4ea"); env.ambient_light_energy = 0.75; var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, -0.5, 0); sun.light_color = Color("fff1d6"); sun.light_energy = 1.5; vp.add_child(sun)
## The model lies along -z. Here its point is to the right, its flat to the eye, and it is rolled by `roll` about its own length, tipped by `tip`.
## `size`: the longest side of the model, so that its middle is in the middle.
static func laid(mesh: Mesh, roll: float, tip: float, fit: float) -> Transform3D:
	var box := mesh.get_aabb(); var k := fit / box.size.z
	var b := Basis(Vector3.BACK, tip) * Basis(Vector3.RIGHT, roll + PI * 0.5) * Basis(Vector3.UP, -PI * 0.5)
	return Transform3D(b.scaled(Vector3.ONE * k), -(b * box.get_center()) * k)

## The weapon large, turning a little to and fro so that both its faces catch the light. All five are made with the window, behind the cover.
class View extends TextureRect:
	var vp := SubViewport.new(); var all := {}; var n := ""; var _t := 0.0
	func _init() -> void:
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE; stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; mouse_filter = Control.MOUSE_FILTER_IGNORE
		vp.size = Vector2i(1100, 300); add_child(vp); Armoury.room(vp, 0.62); texture = vp.get_texture()
		for k: String in Data.WEAPONS: all[k] = Armoury.stage(vp, k, 1); all[k].visible = false
	func put(of: String, t: int, set_: Vector2i) -> void:
		for k: String in all: all[k].visible = k == of
		n = of; all[of].multimesh.set_instance_custom_data(0, Color(t, set_.x + set_.y * 16, 0, 0)); _turn()
	## The fang is a knife and stays one: it is not drawn as long as the spear.
	func _turn() -> void:
		var m: MultiMesh = all[n].multimesh; m.set_instance_transform(0, Armoury.laid(m.mesh, sin(_t * 0.7) * 0.85, 0.035, 1.7 if n == "fang" else 2.35))
	func _process(dt: float) -> void:
		var on := is_visible_in_tree(); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		if on and n: _t += dt; _turn()
	func _notification(what: int) -> void: if what == NOTIFICATION_VISIBILITY_CHANGED: vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
