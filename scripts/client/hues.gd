class_name Hues extends RefCounted
## Colours that tell something apart: whether a thing may stand, whether a lamp is free, the four houses, enough and too little. Set 0 is the usual one, the
## others are made for eyes that see no red, no green or no blue (tests/hues_test.gd holds them to it). With signs on, a pattern or a shape says the same.
## Nothing else in the client writes such a colour down. What keeps one is made with `dye` or `ghost`, which follow the settings by themselves.

const SETS := [   ## plot: the kinds of buildings on the map. houses: in the order of Data.HOUSES, which holds those of the usual set
	{free = Color(0.35, 0.75, 1.0), stuck = Color(1.0, 0.25, 0.12), trim = Color(1.0, 0.78, 0.25), lamp_free = Color("ffc93c"), lamp_held = Color("ff6f55"), good = Color("176e47"), bad = Color("b82046"), plot = {make = Color("7b3fc4"), farm = Color("1d6b2c"), power = Color("e0a800"), guard = Color("fffaf0"), stream = Color("1673c9"), track = Color("8a4b1c"), rest = Color("3a2349")}},
	{free = Color(0.25, 0.55, 1.0), stuck = Color(1.0, 0.78, 0.10), trim = Color(0.72, 0.88, 1.0), lamp_free = Color("ffe05a"), lamp_held = Color("2860f0"), good = Color("0a5fb4"), bad = Color("a34100"), houses = [Color("710000"), Color("192395"), Color("e2ba40"), Color("47d8e1")], plot = {make = Color("8a9deb"), farm = Color("19bb58"), power = Color("ffff3a"), guard = Color("fffaf0"), stream = Color("5f05ed"), track = Color("762200"), rest = Color("3a2349")}},
	{free = Color(0.25, 0.55, 1.0), stuck = Color(1.0, 0.74, 0.05), trim = Color(0.72, 0.88, 1.0), lamp_free = Color("ffe05a"), lamp_held = Color("2860f0"), good = Color("0a5fb4"), bad = Color("a04400"), houses = [Color("720000"), Color("0b1fa6"), Color("f2bc10"), Color("45d8e6")], plot = {make = Color("d68bfb"), farm = Color("650005"), power = Color("ffff00"), guard = Color("fffaf0"), stream = Color("4941f0"), track = Color("de9454"), rest = Color("3a2349")}},
	{free = Color(0.20, 0.92, 0.85), stuck = Color(1.0, 0.14, 0.22), trim = Color(0.88, 0.94, 1.0), lamp_free = Color("50e8e0"), lamp_held = Color("e01030"), good = Color("006e68"), bad = Color("b80f3c"), houses = [Color("d01030"), Color("34109c"), Color("ecc13c"), Color("10d860")], plot = {make = Color("f40006"), farm = Color("700a02"), power = Color("21ff02"), guard = Color("fffaf0"), stream = Color("686eff"), track = Color("eb17fa"), rest = Color("3a2349")}},
]
const SHAPES := {round = 0, diamond = 1, square = 2, triangle = 3}
static var n := 0; static var signs := false
static var _kept := {}   ## id of a material -> [weakref, "dye" or the kind of ghost, house, how much lighter]

static func pick(k: String) -> Color: return SETS[n][k]
static func plot(kind: String) -> Color: return SETS[n].plot[kind]
static func house(i: int) -> Color: return Data.HOUSES[i].color if n == 0 else SETS[n].houses[i]

## The two settings, at the start and whenever one of them changes. Everything that is there already follows. root: where the labels hang.
static func put(of: int, on: bool, root: Node = null) -> void:
	var was := [UI.GOOD, UI.BAD, n, signs]; n = clampi(of, 0, SETS.size() - 1); signs = on
	UI.GOOD = pick("good"); UI.BAD = pick("bad"); UI.SAYS.good = UI.GOOD; UI.SAYS.bad = UI.BAD
	var rs := RenderingServer; rs.global_shader_parameter_set("signs", 1.0 if signs else 0.0)
	for h in 4:   # as the figures wear it: linear, and as dark as the usual ones
		var c: Color = house(h).srgb_to_linear(); rs.global_shader_parameter_set("house%d" % (h + 1), [Vector3(.20, .012, .012), Vector3(.02, .07, .24), Vector3(.42, .27, .03), Vector3(.03, .12, .03)][h] if n == 0 else Vector3(c.r, c.g, c.b) * 0.72)
	var f: Color = pick("lamp_free").srgb_to_linear(); var l: Color = pick("lamp_held").srgb_to_linear(); var held := Vector3(l.r, l.g, l.b) * 2.8
	rs.global_shader_parameter_set("lamp_free", Vector4(f.r, f.g, f.b, float(n > 0)))   # in the usual set it burns as every flame does
	rs.global_shader_parameter_set("lamp_held_lo", Vector3(2.4, 0.20, 0.10) if n == 0 else held); rs.global_shader_parameter_set("lamp_held_hi", Vector3(2.9, 1.0, 0.45) if n == 0 else held + Vector3.ONE * 0.3)
	for id in _kept.keys(): _again(id)
	if root and (was[2] != n or was[3] != signs): _repaint(root, was[0], was[1])

## A cloth in the colour of a house, and with its pattern. `m` is a surface of its own.
static func dye(m: ShaderMaterial, h: int, lighten := 0.0) -> void: _kept[m.get_instance_id()] = [weakref(m), "dye", h, lighten]; _again(m.get_instance_id())
## The light of a ghost: "free", "stuck" or "trim".
static func ghost(m: ShaderMaterial, kind: String) -> void: _kept[m.get_instance_id()] = [weakref(m), kind]; _again(m.get_instance_id())
static func _again(id: int) -> void:
	var q: Array = _kept[id]; var m: ShaderMaterial = q[0].get_ref()
	if m == null: _kept.erase(id); return
	if q[1] != "dye": m.set_shader_parameter("col", pick(q[1])); m.set_shader_parameter("no", float(q[1] == "stuck")); return
	m.set_shader_parameter("tint", house(q[2]).lightened(q[3])); m.set_shader_parameter("blazon", q[2] + 1)
## Labels, gauges and plates that were made in the good or the bad colour of before take the new one. All else is drawn anew.
static func _repaint(x: Node, good: Color, bad: Color) -> void:
	@warning_ignore("incompatible_ternary")
	var now := func(c: Variant) -> Variant: return UI.GOOD if c == good else UI.BAD if c == bad else null
	if x is Control and x.has_theme_color_override("font_color"): var c: Variant = now.call(x.get_theme_color("font_color")); if c != null: x.add_theme_color_override("font_color", c)
	var plate: bool = x is UI.Plate
	if plate or x is CanvasItem and "color" in x:
		var c: Variant = now.call(x.m.get_shader_parameter("bar") if plate else x.get("color"))
		@warning_ignore("standalone_ternary")
		if c != null: x.call("put", "bar", c) if plate else x.set("color", c)
	if x is CanvasItem: x.queue_redraw()
	for k in x.get_children(true): _repaint(k, good, bad)

# ---------------------------------------------------------------- numbers
## A number that only its colour calls too little, or a pin that is under its low mark (-1) or over its high one (1).
static func lack(t: String, short_: bool) -> String: return "! " + t if signs and short_ else t
static func stands(t: String, at: int) -> String: return ("▼ " if at < 0 else "▲ ") + t if signs and at != 0 else t

# ---------------------------------------------------------------- the maps
## A shape in the colour of a house, with its pattern: 0 level stripes, 1 upright ones, 2 chequers, 3 spots.
static func fill(c: CanvasItem, pts: PackedVector2Array, h: int, col: Color) -> void:
	c.draw_colored_polygon(pts, col); if not signs: return
	var r := Rect2(pts[0], Vector2.ZERO); for p in pts: r = r.expand(p)
	var ink := UI.BONE if col.get_luminance() > 0.3 else UI.INK
	for q: PackedVector2Array in marks(h, r): for part: PackedVector2Array in Geometry2D.intersect_polygons(q, pts): if part.size() > 2 and not Geometry2D.triangulate_polygon(part).is_empty(): c.draw_colored_polygon(part, ink)
static func marks(h: int, r: Rect2) -> Array:
	var out := []; var d := maxf(2.2, minf(r.size.x, r.size.y) / 4.0); var box := func(x: float, y: float, w: float, t: float) -> PackedVector2Array: return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + t), Vector2(x, y + t)])
	match h:
		0: for i in ceili(r.size.y / d / 2.0): out.append(box.call(r.position.x - 1.0, r.position.y + d * (i * 2 + 0.5), r.size.x + 2.0, d))
		1: for i in ceili(r.size.x / d / 2.0): out.append(box.call(r.position.x + d * (i * 2 + 0.5), r.position.y - 1.0, d, r.size.y + 2.0))
		2: for i in ceili(r.size.x / d / 1.4): for j in ceili(r.size.y / d / 1.4): if (i + j) % 2 == 0: out.append(box.call(r.position.x + i * d * 1.4, r.position.y + j * d * 1.4, d * 1.4, d * 1.4))
		3: for i in ceili(r.size.x / d / 2.0): for j in ceili(r.size.y / d / 2.0): out.append(_spot(r.position + Vector2(i, j) * d * 2.0 + Vector2.ONE * d * 0.9, d * 0.65))
	return out
static func _spot(at: Vector2, r: float) -> PackedVector2Array:
	var o := PackedVector2Array(); for k in 8: o.append(at + Vector2.from_angle(k * TAU / 8.0) * r)
	return o
static func square(at: Vector2, half: float) -> PackedVector2Array: return PackedVector2Array([at + Vector2(-half, -half), at + Vector2(half, -half), at + Vector2(half, half), at + Vector2(-half, half)])

## The line of a house: [drawn, left out, ...] in pixels. The first, Hiddekel, is a double line instead.
const RUNS := [[], [13.0, 7.0], [20.0, 6.0, 4.0, 6.0], [3.5, 6.5]]
static func ring(m: CanvasItem, at: Vector2, r: float, col: Color, h: int) -> void:
	if not signs: m.draw_arc(at, r, 0, TAU, 64, col, 5.0, true); return
	for q: Array in [[Color(UI.BONE, 0.6), 2.0], [col, 0.0]]:   # an edge under it, or gold is lost on the fields
		if h == 0:
			for d in [-3.0, 3.0]: m.draw_arc(at, r + d, 0, TAU, 96, q[0], 2.4 + q[1], true)
		else:
			for part: Vector2 in runs(h, TAU * r): m.draw_arc(at, r, (part.x - q[1] * 0.5) / r, (part.y + q[1] * 0.5) / r, 6, q[0], 5.0 + q[1], true)
## The drawn parts of a line so long, each from and to.
static func runs(h: int, long: float) -> Array:
	var l: Array = RUNS[h]; var all := 0.0; for x: float in l: all += x
	var out := []; var k := long / (all * maxf(1.0, roundf(long / all))); var a := 0.0   # it closes on itself
	while a < long - 0.5:
		for i in l.size():
			if i % 2 == 0: out.append(Vector2(a, a + l[i] * k))
			a += l[i] * k
	return out

## A mark of the maps: round, or with signs a shape that says what it is.
static func pip(c: CanvasItem, at: Vector2, r: float, col: Color, shape: int, rim := 0.0) -> void:
	if not signs or shape == 0:
		if rim > 0.0: c.draw_circle(at, r + rim, Color(UI.INK, 0.75))
		c.draw_circle(at, r, col, true, -1, true); return
	var o := outline(at, r * 1.5, shape); c.draw_colored_polygon(o, col); o.append(o[0]); c.draw_polyline(o, UI.INK, 1.2, true)
static func outline(at: Vector2, r: float, shape: int) -> PackedVector2Array:
	if shape == SHAPES.square: return square(at, r * 0.75)
	var o := PackedVector2Array(); for i in (3 if shape == SHAPES.triangle else 4): o.append(at + Vector2.from_angle(i * TAU / (3 if shape == SHAPES.triangle else 4) - PI * 0.5) * r * (1.15 if shape == SHAPES.triangle else 1.0))
	return o

## The sign of a kind of building on its square: machines a slope, fields a dot, power a cross, streams a level line, tracks an upright one. Defences have
## their rim and the rest stays plain. px: how long a pixel is where it is drawn. On a square of less than 6 pixels nothing could be read.
static func stamp(c: CanvasItem, kind: String, r: Rect2, px := 1.0) -> void:
	if not signs or r.size.x < 6.0 * px or kind in ["guard", "rest"]: return
	var col := plot(kind); var ink := UI.INK if col.get_luminance() > 0.3 else UI.BONE; var o := r.get_center(); var h := r.size.x * 0.32; var t := maxf(1.2 * px, r.size.x * 0.14)
	if kind == "farm": c.draw_rect(Rect2(o - Vector2.ONE * h * 0.6, Vector2.ONE * h * 1.2), ink); return
	if kind in ["stream", "power"]: c.draw_line(o - Vector2(h, 0), o + Vector2(h, 0), ink, t)
	if kind in ["track", "power"]: c.draw_line(o - Vector2(0, h), o + Vector2(0, h), ink, t)
	if kind == "make": c.draw_line(o + Vector2(-h, h), o + Vector2(h, -h), ink, t)

## A little drawing for a legend. draws: func(c: Control).
static func swatch(wide: float, tall: float, draws: Callable) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(wide, tall); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.draw.connect(draws.bind(c)); return c
## The legend of a house: its colour, and with signs its pattern and the line round its fields.
static func legend(h: int) -> Control:
	var col := house(h).lightened(0.12)
	return swatch(36.0 if signs else 9.0, 15.0 if signs else 9.0, func(c: Control) -> void:
		if not signs: c.draw_rect(Rect2(Vector2.ZERO, c.size), col); return
		fill(c, square(Vector2(7.5, c.size.y * 0.5), 7.5), h, col)
		if h == 0:
			for y in [-2.8, 2.8]: c.draw_line(Vector2(18, c.size.y * 0.5 + y), Vector2(36, c.size.y * 0.5 + y), col, 2.2)
		else: for q: Vector2 in runs(h, 18.0): c.draw_line(Vector2(18 + q.x, c.size.y * 0.5), Vector2(18 + q.y, c.size.y * 0.5), col, 4.0))
