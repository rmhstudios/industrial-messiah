extends Feature
## What is seen of the part `writings`: the writings that the scriptorium teaches in this world, at the head of the Research window, and the mark on
## supplied defence, a column that is full, low or empty. A machine's window lists a writing beside the usual recipe, see windows/machine.gd.

var study: Array = []          ## writings the scriptorium teaches here
var sup := {}                  ## building id -> 0 empty, 1 low, 2 full
var _mm: MultiMeshInstance3D
const WIDE := 0.16; const TALL := 0.7; const MOST := 256

func _ready() -> void: _mm = _marks(); add_child(_mm)
static func _marks() -> MultiMeshInstance3D:
	var box := BoxMesh.new(); box.size = Vector3.ONE; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; box.material = m
	return Mats.multi(box, MOST * 2, false, true)
func warm(stand: Node3D) -> void:
	var m := _marks(); m.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.01), Vector3.ZERO)); m.multimesh.set_instance_color(0, UI.GOOD); m.multimesh.visible_instance_count = 1; stand.add_child(m)

func state(d: Dictionary) -> void:
	var now: Array = d.get("study", []); if now != study: study = now.duplicate(); w.hud.refresh()
	@warning_ignore("integer_division")
	sup.clear(); var l: PackedInt32Array = d.get("sup", PackedInt32Array()); for i in l.size() / 2: sup[l[i * 2]] = l[i * 2 + 1]
	_draw_marks()
func _draw_marks() -> void:
	var mm := _mm.multimesh; var n := 0
	for bid: int in sup:
		var b: Factory.B = w.fac.all.get(bid); if b == null or n >= MOST * 2: continue
		var c := b.center(); var base := Vector3(c.x, w.fac.base_y(b.type, b.pos) + Data.SUPPLY.high.get(b.type, 3.0), c.y); var l: int = sup[bid]
		var fill: float = [0.12, 0.4, 1.0][l]
		mm.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3(WIDE * 0.7, TALL, WIDE * 0.7)), base)); mm.set_instance_color(n, UI.BONE)
		mm.set_instance_transform(n + 1, Transform3D(Basis.IDENTITY.scaled(Vector3(WIDE, TALL * fill, WIDE)), base + Vector3.UP * TALL * (fill - 1.0) * 0.5)); mm.set_instance_color(n + 1, [UI.BAD, UI.AMBER, UI.GOOD][l]); n += 2
	mm.visible_instance_count = n
func word(b: Factory.B) -> String: return "%s: %s" % [Data.ITEMS[b.def.burn].name, ["empty", "low", "full"][sup[b.id]]] if sup.has(b.id) else ""

## Under a writing whose usual recipe is made elsewhere: that one, to hold it against. Nothing to press.
func usual(k: String) -> Control:
	var d: Dictionary = Data.RECIPES[k]; var r := UI.h(6); r.add_child(UI.label(Data.BUILDINGS[d.machine].name, UI.NOTE, UI.DIM))
	for i in d.input: r.add_child(UI.label("%d" % d.input[i], UI.NOTE, UI.DIM)); r.add_child(UI.Chip.make(i, 18))
	r.add_child(UI.label("→", UI.NOTE, UI.DIM)); for i in d.output: r.add_child(UI.label("%d" % d.output[i], UI.NOTE, UI.DIM)); r.add_child(UI.Chip.make(i, 18))
	r.add_child(UI.gap()); r.add_child(UI.label("%.0f / min" % (60.0 / d.time * d.output.values()[0]), UI.NOTE, UI.DIM)); return r

## The writings to be learned here, each with what it takes and gives. Nothing where the works are won by fighting.
func card(v: Control, hud: Node, se: Search) -> void:
	if study.is_empty(): return
	var g := UI.grid(2, 12); var head_ := UI.caps("Writings", UI.TEXT, UI.AMBER); v.add_child(head_); v.add_child(g); se.group(g, head_)
	for recipe: String in study:
		var d: Dictionary = Data.RECIPES[recipe]; var open_: bool = w.st.level >= Writings.rank(recipe); var p := UI.card(12); p.custom_minimum_size = Vector2(470, 96); p.modulate.a = 1.0 if open_ else 0.5; g.add_child(p)
		var words: Array = [d.name, Data.BUILDINGS[d.machine].name] + d.output.keys().map(func(i): return Data.ITEMS[i].name); Search.mark(p, words)
		var q := UI.v(6); p.add_child(q); var head := UI.h(8); q.add_child(head); head.add_child(UI.label(d.name, UI.NOTE, UI.BONE, "body", 600)); head.add_child(UI.gap()); head.add_child(UI.label(Data.BUILDINGS[d.machine].name, UI.NOTE, UI.DIM))
		var r := UI.h(6); q.add_child(r)
		for i in d.input: r.add_child(UI.label("%d" % d.input[i], UI.NOTE)); r.add_child(UI.Chip.make(i, 20))
		r.add_child(UI.label("→", UI.TEXT, UI.DIM)); for i in d.output: r.add_child(UI.label("%d" % d.output[i], UI.NOTE)); r.add_child(UI.Chip.make(i, 20))
		if not open_: q.add_child(UI.label("Opens at rank %d" % Writings.rank(recipe), UI.NOTE, UI.DIM)); continue
		var row := UI.h(8); q.add_child(row); var it := Writings.price(recipe, w.crew); var co: float = float(Data.WRITING_PRICES[d.field].cost) * float(Data.CREWS[w.crew].cost) * w.mod("research")
		row.add_child(UI.cost(it, w.stock(), co, w.st.credits)); row.add_child(UI.gap()); var b := UI.button("Learn", func(): w.guess.act("writ", [recipe]), true, UI.NOTE); row.add_child(b)
		Search.mark(p, words, func(): return w.cant_afford(it) == "" and w.st.credits >= co)
		var f := func() -> void: b.disabled = hud.off("study") != 0.0 or w.cant_afford(it) != "" or w.st.credits < co
		f.call(); hud.live.append(f)
