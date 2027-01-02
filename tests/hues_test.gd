extends Node
## Colours you can tell apart, see Hues: every set as the eyes it is made for see it (Machado and others 2009, severity 1.0, on linear light; far apart in
## CIELAB), and that all that wears such a colour follows the settings.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
const EYES := [[], [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],   # no red
	[Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)],   # no green
	[Vector3(1.255528, -0.076749, -0.178779), Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.303900)]]   # no blue
const APART := 55.0   ## ΔE that everything of a set for one of them keeps. The usual set comes down to 11
const KINDS := 48.0   ## and the seven kinds of buildings on the map, which are many for so few colours. The usual ones come down to 6
static func lab(c: Color, eye: int) -> Vector3:
	var l := c.srgb_to_linear(); var v := Vector3(l.r, l.g, l.b); if eye: v = Vector3(v.dot(EYES[eye][0]), v.dot(EYES[eye][1]), v.dot(EYES[eye][2])).clamp(Vector3.ZERO, Vector3.ONE)
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > pow(6.0 / 29.0, 3.0) else t / (3.0 * pow(6.0 / 29.0, 2.0)) + 4.0 / 29.0
	var x: float = f.call(v.dot(Vector3(0.4124, 0.3576, 0.1805)) / 0.9505); var y: float = f.call(v.dot(Vector3(0.2126, 0.7152, 0.0722))); var z: float = f.call(v.dot(Vector3(0.0193, 0.1192, 0.9505)) / 1.089)
	return Vector3(116.0 * y - 16.0, 500.0 * (x - y), 200.0 * (y - z))
static func apart(a: Color, b: Color, eye: int) -> float: return lab(a, eye).distance_to(lab(b, eye))
static func contrast(a: Color, b: Color) -> float:
	var l := func(c: Color) -> float: var q := c.srgb_to_linear(); return 0.2126 * q.r + 0.7152 * q.g + 0.0722 * q.b + 0.05
	return maxf(l.call(a), l.call(b)) / minf(l.call(a), l.call(b))
## The least distance of each thing that colour tells apart, with set `of` as eye `eye` sees it.
func least(of: int, eye: int) -> Dictionary:
	var s: Dictionary = Hues.SETS[of]; var houses := INF; var h: Array = range(4).map(func(i): return Data.HOUSES[i].color if of == 0 else s.houses[i])
	for i in 4: for j in i: houses = minf(houses, minf(apart(h[i], h[j], eye), apart(h[i].lightened(0.12), h[j].lightened(0.12), eye)))   # as they are on the maps, too
	var kinds := INF; var p: Array = s.plot.values(); for i in p.size(): for j in i: kinds = minf(kinds, apart(p[i], p[j], eye))
	return {kinds = kinds, ghost = apart(s.free, s.stuck, eye), trowel = apart(s.trim, s.stuck, eye), lamps = apart(s.lamp_free, s.lamp_held, eye), numbers = apart(s.good, s.bad, eye), houses = houses}

func test_hues_apart() -> void:
	ok(Hues.SETS.size() == Settings.DEFS.hues[4].size(), "one set for each choice")
	for of in [1, 2, 3]:
		var q := least(of, of); print("  set %d as its eyes see it: %s, the usual one: %s" % [of, q, least(0, of)])
		for k: String in q: ok(minf(q[k], least(of, 0)[k]) >= (KINDS if k == "kinds" else APART), "set %d, %s: %.1f and %.1f to all others" % [of, k, q[k], least(of, 0)[k]])
		ok(q.values().min() > 2.0 * least(0, of).values().min(), "and far better than the usual one")
		for ink: Color in [Hues.SETS[of].good, Hues.SETS[of].bad]: for paper: Color in [UI.INK, UI.WARM]: ok(contrast(ink, paper) >= 4.5, "set %d, %s on %s: %.2f to 1" % [of, ink.to_html(), paper.to_html(), contrast(ink, paper)])
func test_hues_usual() -> void:   # nothing changes for whoever chose nothing
	Hues.put(0, false); var s: Dictionary = Hues.SETS[0]; ok(s.free == Color(0.35, 0.75, 1.0) and s.stuck == Color(1.0, 0.25, 0.12) and s.trim == Color(1.0, 0.78, 0.25), "the ghosts")
	ok(UI.GOOD == Color("176e47") and UI.BAD == Color("b82046"), "the numbers"); for i in 4: ok(Hues.house(i) == Data.HOUSES[i].color, "house %d" % i)
	ok(Hues.lack("3", true) == "3" and Hues.stands("3", -1) == "3", "no signs without patterns")

## Letters that can be read, on every paper and in every set: 4.5 to 1, and 3 for what cannot be used and the line round a field.
func test_hues_paper() -> void:
	var papers := {INK = UI.INK, IRON = UI.IRON, PIT = UI.PIT, STONE = UI.STONE, WARM = UI.WARM, SUNK = UI.SUNK, OFF = UI.OFF, MARK = UI.MARK, pointed = Color("ffdf9c"), pressed = Color("ffd98f")}
	var pens := {BONE = UI.BONE, DIM = UI.DIM, SPICE_PEN = UI.SPICE_PEN, EYES_PEN = UI.EYES_PEN}
	for i in Hues.SETS.size(): pens["good %d" % i] = Hues.SETS[i].good; pens["bad %d" % i] = Hues.SETS[i].bad
	for a: String in pens: for b: String in papers: ok(contrast(pens[a], papers[b]) >= 4.5, "%s on %s: %.2f to 1" % [a, b, contrast(pens[a], papers[b])])
	var e := UI.edit("", "Name", func(_t): pass); var hint := e.get_theme_color("font_placeholder_color"); ok(hint.a == 1.0 and contrast(hint, UI.SUNK) >= 4.5 and contrast(hint, e.get_theme_color("font_color")) >= 2.0, "what a field asks for: %.2f on it, %.2f to what is typed" % [contrast(hint, UI.SUNK), contrast(hint, e.get_theme_color("font_color"))])
	for s: String in ["normal", "focus"]:
		var q: UI.Cast = e.get_theme_stylebox(s); ok(q.edge.a == 1.0 and contrast(q.edge, q.low) >= 3.0, "the edge of a field, %s, to its fill: %.2f" % [s, contrast(q.edge, q.low)])
		for b: String in ["INK", "IRON", "STONE", "WARM", "SUNK", "OFF"]: ok(contrast(q.edge, papers[b]) >= 3.0, "the edge of a field on %s: %.2f" % [b, contrast(q.edge, papers[b])])
	var off := [UI.button("No", func(): pass), UI.signed("check", "No", func(): pass), UI.choice(["No"], 0, func(_i): pass)]
	for c: Button in off:
		var ink := c.get_theme_color("font_disabled_color"); ok(ink.a == 1.0 and contrast(ink, UI.OFF) >= 3.0 and contrast(ink, UI.OFF) < 4.5, "disabled letters: %.2f to 1, and pale still" % contrast(ink, UI.OFF))
	ok(off[1].get_theme_color("icon_disabled_color") == UI.FADED and e.get_theme_color("font_uneditable_color") == UI.FADED, "signs and fields too")
	for c: Control in off + [e]: c.free()

func test_hues_follow() -> void:
	ok(Data.HOUSES.map(func(h): return h.name.trim_prefix("House of ")) == ["Hiddekel", "Gihon", "Pison", "Euphrates"], "the patterns go by this order: level, upright, chequers, spots")
	var r := Rect2(0, 0, 40, 40); var flat: PackedVector2Array = Hues.marks(0, r)[0]; var up: PackedVector2Array = Hues.marks(1, r)[0]
	ok(flat[1].x - flat[0].x > flat[2].y - flat[1].y and up[1].x - up[0].x < up[2].y - up[1].y and Hues.marks(2, r)[0].size() == 4 and Hues.marks(3, r)[0].size() == 8, "stripes, chequers, spots")
	for h in [1, 2, 3]:
		var drawn := 0.0; for q: Vector2 in Hues.runs(h, 500.0): drawn += q.y - q.x
		ok(drawn > 100.0 and drawn < 400.0, "line %d is broken: %d of 500" % [h, drawn])
	var cloth := ShaderMaterial.new(); cloth.shader = load("res://shaders/surf.gdshader"); Hues.dye(cloth, 1, 0.12); var light := ShaderMaterial.new(); light.shader = load("res://shaders/ghost.gdshader"); Hues.ghost(light, "stuck")
	var box := VBoxContainer.new(); add_child(box); var says := UI.label("3", 14, UI.BAD); box.add_child(says); var bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(90, 12), UI.GOOD); box.add_child(bar); var note := UI.tag(Vector4(8, 8, 8, 8), UI.BAD); box.add_child(note)
	ok(cloth.get_shader_parameter("tint") == Data.HOUSES[1].color.lightened(0.12) and cloth.get_shader_parameter("blazon") == 2 and light.get_shader_parameter("col") == Hues.SETS[0].stuck and light.get_shader_parameter("no") == 1.0, "as they are made")
	Settings.put("hues", 2); Settings.put("signs", true)
	ok(cloth.get_shader_parameter("tint") == Hues.SETS[2].houses[1].lightened(0.12), "the cloth that hangs already"); ok(light.get_shader_parameter("col") == Hues.SETS[2].stuck, "the ghost in the hand")
	ok(says.get_theme_color("font_color") == Hues.SETS[2].bad and bar.color == Hues.SETS[2].good and note.m.get_shader_parameter("bar") == Hues.SETS[2].bad, "a number, a gauge and a plate that are there")
	ok(UI.SAYS.bad == Hues.SETS[2].bad and Hues.lack("3", true) == "! 3" and Hues.lack("3", false) == "3" and Hues.stands("3", -1) == "▼ 3" and Hues.stands("3", 1) == "▲ 3" and Hues.stands("3", 0) == "3", "and the signs")
	for c in ["▲", "▼"]: ok(UI.font("num", 600).has_char(c.unicode_at(0)), "the fonts have %s" % c)
	Settings.put("hues", 0); Settings.put("signs", false); ok(says.get_theme_color("font_color") == Color("b82046") and light.get_shader_parameter("col") == Hues.SETS[0].stuck, "and back")
	box.free()
