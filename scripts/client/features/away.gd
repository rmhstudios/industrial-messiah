extends Feature
## The page "While you were away": opens by itself once when you come back to a garden that went on without you, and stays in the Journal until you
## leave. What it says comes from scripts/sim/parts/away.gd. Nothing waits for it, and the world goes on behind it.

const TITLE := "While you were away"
const DEEDS := {built = "Built %s", felled = "Raiders slain %s", slain = "Serpents beaten %s", found = "Researched %s", raised = "Raised %s", sold = "Sold ◎ %s", fell = "Deaths %s"}   ## the words of the list under Continue where it has them
var data := {}       ## what the host told, see the part. {}: nothing to read
var _due := false    ## not shown yet

func hello(d: Dictionary) -> void: if d.get("page") is Dictionary: data = d.page; _due = true
func page() -> Array: return [id, TITLE] if data else []
func command(a: String) -> bool:
	if a != id: return false
	w.hud.toggle(id); return true

## The loading cover still hides the world.
static func _covered() -> bool: return Warm.up or is_instance_valid(Loading.now) and Loading.now.visible
## Nothing else wants you just now.
func _free_() -> bool:
	var h = w.hud; return h.win == null and not h.chat.visible and not Con.shown() and not is_instance_valid(h.over) and not is_instance_valid(h.last) and not Scene.running() and w.st.raid.is_empty() and w.st.players.all(func(p): return p[Rows.Crew.DEAD] <= 0.0)
func step(_dt: float) -> void:
	if not _due or _covered(): return
	_due = false
	if w.title or w.director: return   # a picture, or a staged one
	if _free_(): w.hud.open(id); return
	w.hud.toast("%s: it waits in the Journal" % TITLE); Tidings.lines[-1].page = id

# ---------------------------------------------------------------- the page
var _before := {}
func rehearse(start: bool) -> void:
	if not start: data = _before; return
	_before = data; data = sample()
## Much of everything, for the loading cover and for the pictures of all windows.
static func sample() -> Dictionary:
	var by := {Ada = {built = 214.0, found = 3.0, sold = 900.0, fell = 1.0}, "Sabri of the long river" = {felled = 31.0, slain = 2.0, raised = 4.0, fell = 2.0, built = 12.0}, Ilyra = {built = 96.0, felled = 9.0}, Tahn = {sold = 3900.0, built = 7.0}}
	return {time = 4520.0, days = 3, rank = 1, to = 3, techs = ["harvester", "refining", "thumpers", "law"], built = {belt1 = 320, wall = 48, turret = 6, smelter = 4, assembler = 2, crate = 3, generator = 2, harpoon = 1, miner = 12}, lost = {turret = 2, wall = 14}, raids = [2, 1], giants = ["behemoth"], by = by}
func page_size() -> Vector2: return Vector2(1040, 640)
func draw_page(c: Control) -> void:
	var hud = w.hud; hud.header(c, TITLE); var v := UI.v(10); hud.add_scroll(c, v, Vector2(960, 540))
	if data.is_empty(): return
	var head := UI.h(28); v.add_child(head)
	var long := "%d day%s, %s" % [data.days, "" if data.days == 1 else "s", UI.clock(data.time)] if data.days > 0 else UI.clock(data.time)
	head.add_child(UI.label(long, UI.TITLE, UI.BONE, "body", 600))
	if data.to != data.rank: head.add_child(UI.label("%s → %s" % [Data.PROPHECIES[data.rank].title, Data.PROPHECIES[data.to].title], UI.TITLE, UI.AMBER, "body", 600))
	var techs: Array = data.techs.filter(func(t): return Data.TECHS.has(t))
	if techs:
		var f := _flow(v, "Researched", 16)
		for t: String in techs:
			var q := UI.h(6); if ResourceLoader.exists("res://assets/icons/%s.png" % t): q.add_child(UI.icon(t, 28))
			q.add_child(UI.label(Data.TECHS[t].name, UI.NOTE, UI.GOOD)); f.add_child(q)
	for q in [["Built", data.built, UI.BONE], ["Lost", data.lost, UI.BAD]]:
		var kinds: Array = q[1].keys().filter(func(k): return Data.BUILDINGS.has(k)); if kinds.is_empty(): continue
		kinds.sort_custom(func(a, b): return q[1][a] > q[1][b]); var f := _flow(v, q[0], 4)
		for k: String in kinds: f.add_child(_building(k, q[1][k], q[2]))
	if data.raids[0] + data.raids[1] > 0:
		var f := _flow(v, "Raids", 24)
		if data.raids[0]: f.add_child(UI.label("Won %d" % data.raids[0], UI.NOTE, UI.GOOD))
		if data.raids[1]: f.add_child(UI.label("Lost %d" % data.raids[1], UI.NOTE, UI.BAD))
	for g: String in data.giants: if Data.GIANTS.has(g): v.add_child(UI.label("The %s was lost" % Data.GIANTS[g].name, UI.NOTE, UI.BAD))
	var names: Array = data.by.keys(); if names.is_empty(): return
	v.add_child(UI.line()); names.sort_custom(func(a, b): return _weight(data.by[a]) > _weight(data.by[b]))
	for n: String in names: v.add_child(_who(n, data.by[n]))
## A row with its name in front, what belongs to it behind, broken where it does not fit.
static func _flow(v: Control, label_text: String, sep: int) -> HFlowContainer:
	var r := UI.h(12); v.add_child(r); var l := UI.label(label_text, UI.NOTE, UI.DIM); l.custom_minimum_size.x = 112; l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; r.add_child(l)
	var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", sep); f.add_theme_constant_override("v_separation", 8); f.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(f); return f
## Its picture as the build menu shows it, the number beside it and the name below.
static func _building(k: String, n: int, tone: Color) -> Control:
	var b := UI.v(0); b.custom_minimum_size.x = 84; var h := UI.h(2); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(UI.icon(k, 44)); h.add_child(UI.label("×%d" % n, UI.TEXT, tone, "num", 700)); b.add_child(h)
	var l := UI.wrap(UI.label(Data.BUILDINGS[k].name, UI.NOTE, UI.DIM), 84); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(l); return b
static func _weight(d: Dictionary) -> float:
	var x := 0.0; for k in d: x += d[k] * Data.AWAY.worth.get(k, 0.0)
	return x
## One of the others and the most they did, the greatest first.
static func _who(who_name: String, d: Dictionary) -> Control:
	var r := UI.h(20); var l := UI.label(who_name, UI.TEXT, UI.EYES_PEN, "body", 600); l.custom_minimum_size.x = 220; r.add_child(l)
	var did := d.keys().filter(func(k): return DEEDS.has(k)); did.sort_custom(func(a, b): return d[a] * Data.AWAY.worth.get(a, 0.0) > d[b] * Data.AWAY.worth.get(b, 0.0))
	for k: String in did.slice(0, Data.AWAY.deeds): r.add_child(UI.label(DEEDS[k] % Data.fmt(d[k]), UI.NOTE))
	return r
