class_name Readout
extends UI.Plate
## The card under the prompt about the machine you look at: what it makes and how fast, what is inside, its power. The host alone knows how it does,
## so it is asked, see the part `flow`. Nothing here is made while the same goods are shown.

const ASK := 0.5              ## seconds between two questions
const UNDER := 6.0            ## gap below the prompt
const CLEAR := 40.0           ## and where there is no room below, that far above the crosshair or pointer
var _b: Factory.B; var _d: Array = []; var _wait := 0.0; var _due := false; var _says := false   ## _due: something may read differently now
var _make := UI.h(6); var _bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(180, 6), UI.SPICE); var _held := UI.h(6)
var _power := _line(); var _fuel := _line(); var _slow := _line(UI.AMBER); var _made := {}   ## row -> [the goods it shows, their numbers]

func _init() -> void:
	super(Vector4(14, 8, 14, 9), {cut = Vector4(13, 13, 13, 13), bar_w = 0.0})
	var v := UI.v(4); add_child(v)
	for c: Control in [_make, _bar, _held, _power, _fuel, _slow]: c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(c)
static func _line(c := UI.BONE) -> Label: var l := UI.label("", UI.NOTE, c, "num", 600); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; return l

## What the host says of a machine: [id, gauge, inside, out, held].
func take(d: Array) -> void: if _b and d[0] == _b.id: _d = d; _due = true

func frame(hud: Object, off: Vector2, dt: float) -> void:
	var w: World = hud.w; var b: Factory.B = w.player.target.get("b") if hud.prompt.visible else null
	if b and (w.fac.all.get(b.id) != b or b.id >= Guess.TEMP or Factory.beltlike(b) or b.kind == "hub" or w.player.builder.removing): b = null
	if b != _b: _b = b; _d = []; _wait = 0.0; _bar.shown = 0.0
	if b == null: visible = false; return
	_wait -= dt; if _wait <= 0.0: _wait = ASK; _due = true; Net.send("flow", [b.id])
	if _due: _due = false; _says = _fill(w, b)
	visible = _says
	if visible: _place(hud, off)

## True if there is anything to say.
func _fill(w: World, b: Factory.B) -> bool:
	var g: PackedFloat32Array = _d[1] if _d else PackedFloat32Array(); var inv := _counts(2); var out := _counts(3)
	var rc: Dictionary = Data.RECIPES.get(b.recipe, {}) if b.kind in ["crafter", "grower"] else {}
	# what it makes
	var goods: Array = []; var nums: Array = []; var rate := ""
	if not g.is_empty() and g[1] > 0.0: rate = "%d a minute" % roundi(g[1]) if absf(g[0] - g[1]) < 1.0 else "%d of %d a minute" % [roundi(g[0]), roundi(g[1])]
	if rc:
		goods = rc.input.keys() + [""] + rc.output.keys(); for k in rc.input: nums.append(str(rc.input[k]))
		nums.append(""); for k in rc.output: nums.append(str(rc.output[k]))
	elif b.kind in ["miner", "derrick"]:
		var k: String = "raw_spice" if b.kind == "derrick" else b.data.get("item", "")
		if k != "": goods = [k]; nums = [""]
	elif b.kind == "port":
		if Data.ITEMS.has(b.filter): goods = [b.filter]; nums = [""]; rate = "%s in your stores" % Data.fmt(w.st.storage.get(b.filter, 0))
	if goods: rate = String(rc.get("name", Data.ITEMS[goods.back() if not rc else rc.output.keys()[0]].name)) + ("   " + rate if rate else "")   # the picture alone says it only to whoever knows it
	_row(_make, goods, nums, rate if goods else "")
	_bar.visible = not rc.is_empty() and not g.is_empty()
	if _bar.visible: if g[4] < _bar.shown - 0.5: _bar.shown = 0.0; _bar.value = g[4]
	# what is inside
	goods = []; nums = []; var bad: Array = []; var tail := ""
	if rc:
		if _d:
			for k in rc.input: goods.append(k); nums.append(Data.fmt(inv.get(k, 0))); if inv.get(k, 0) < rc.input[k]: bad.append(goods.size() - 1)
			goods.append(""); nums.append("")
			for k in rc.output: goods.append(k); nums.append(Data.fmt(out.get(k, 0)))
	elif _d and not b.kind in ["crafter", "miner", "derrick", "port"]:
		for k in out: inv[k] = inv.get(k, 0) + out[k]
		var l := inv.keys(); l.sort_custom(func(p, q): return inv[p] > inv[q] if inv[p] != inv[q] else Data.IDX[p] < Data.IDX[q])
		for k in l.slice(0, 6): goods.append(k); nums.append(Data.fmt(inv[k]))
		var cap: int = b.def.get("cap", 0)
		if cap: tail = "%s / %s" % [Data.fmt(_d[4]), Data.fmt(cap)] if _d[4] > 0 else "Empty"
	_row(_held, goods, nums, tail, bad)
	# power
	var takes: bool = b.def.power < 0; var has := not g.is_empty()
	_power.visible = has and (takes and g[2] < 0.0 or b.def.power > 0)
	if _power.visible:
		var short := takes and g[3] < 0.995
		_say(_power, ("Power %s of %s kW" % [_kw(-g[2] * g[3]), _kw(-g[2])] if short else "Power %s kW" % _kw(-g[2])) if takes else "Gives %s kW" % _kw(g[2]), UI.BAD if short else UI.BONE)
	_fuel.visible = has and b.kind == "burner"
	if _fuel.visible: _say(_fuel, "Fuel for %s" % UI.clock(g[6]))
	_slow.visible = has and g[5] < 0.999 and b.kind != "grower" and w.feature("law").rests(b) == "" and not w.fac.rested.has(b.id)   # who switched it off, a commandment and what a field lacks are said behind the name already
	if _slow.visible: _say(_slow, "Held still" if g[5] <= 0.0 else "Slowed to %d%%" % roundi(g[5] * 100.0), UI.AMBER)
	return [_make, _held, _power, _fuel, _slow].any(func(c): return c.visible)

## Item index and count, as the host sends them, by name.
func _counts(at: int) -> Dictionary:
	var r := {}; if _d: for i in range(0, _d[at].size(), 2): r[Data.KEYS[_d[at][i]]] = _d[at][i + 1]
	return r
static func _kw(x: float) -> String: return str(roundi(x)) if x >= 10.0 or absf(x - roundf(x)) < 0.05 else "%.1f" % x
static func _say(l: Label, t: String, c := UI.BONE) -> void:
	if l.text != t: l.text = t
	if l.get_theme_color("font_color") != c: l.add_theme_color_override("font_color", c)

## A row of goods, each a number and its picture, "" among them is the arrow from what goes in to what comes out. `tail` stands after them all.
## Made anew only when the goods change.
func _row(r: HBoxContainer, goods: Array, nums: Array, tail := "", bad: Array = []) -> void:
	r.visible = not goods.is_empty() or tail != ""; if not r.visible: return
	var made: Array = _made.get(r, [null, []])
	if made[0] != goods:
		for c in r.get_children(): r.remove_child(c); c.queue_free()
		var labels: Array = []
		for k: String in goods:
			if k == "": r.add_child(UI.label("→", UI.TEXT, UI.DIM)); labels.append(null); continue
			var q := UI.h(4); var n := UI.label("", UI.NOTE, UI.BONE, "num", 600); q.add_child(n); q.add_child(UI.Chip.make(k, 18)); r.add_child(q); labels.append(n)
		var amount := UI.label("", UI.NOTE, UI.BONE, "num", 600); r.add_child(amount); labels.append(amount); made = [goods.duplicate(), labels]; _made[r] = made
	var l: Array = made[1]
	for i in goods.size():
		if l[i] == null: continue
		var n: Label = l[i]
		n.visible = nums[i] != ""
		_say(n, Hues.lack(nums[i], i in bad), UI.BAD if i in bad else UI.BONE)
	var t: Label = l.back(); t.visible = tail != ""; _say(t, tail)

## Under the prompt, whole on the screen. Where it would lie on what your body holds or fall off, above the crosshair or pointer.
func _place(hud: Object, off: Vector2) -> void:
	var main: Control = hud.main; var s := get_combined_minimum_size(); var mid: Vector2 = main.size * 0.5
	var x := clampf(mid.x + off.x - s.x * 0.5, 8.0, maxf(8.0, main.size.x - s.x - 8.0))
	var y: float = mid.y + off.y + hud.prompt.get_combined_minimum_size().y + UNDER
	if hud.prompt_g.visible: y = maxf(y, hud.prompt_g.position.y + hud.prompt_g.size.y + UNDER)
	var vit: Control = hud.vit
	if y + s.y > main.size.y - 8.0 or vit.visible and Rect2(x, y, s.x, s.y).intersects(Rect2(vit.position, vit.size)):
		y = maxf(8.0, (hud.w.player.sky.point().y if hud.w.player.sky.points() else mid.y) - CLEAR - s.y)
	position = Vector2(x, y); size = s
