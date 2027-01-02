extends Feature
## `moving` picks up with the same frame, so what differs stands in functions of its own.
## What is about to be taken down glows red: the thing you point at with the tool in hand, on foot, from above and on the deck of the Behemoth.
## Taking down a whole area: from above, with the tool for taking down in hand, a frame is drawn around it. What goes glows, the plate at the frame says
## what comes back, and letting go does it. All of it is one deed for `undo`. A press that is not drawn takes down the one thing there, as ever.

var hue := "stuck"                                     ## what they glow in, see Hues
var picks: Array = []                                  ## Factory.B that glow
var _frame: AreaFrame; var _first := 0; var _key := 0  ## _first: id of what the button went down on
var _above := false                                    ## they stand on the deck, which goes on and takes the glow along
var _mat := ShaderMaterial.new(); var _lit: Array[Node] = []

func _ready() -> void:
	process_priority = 95; _frame = AreaFrame.new(w, Data.CLEAR.side); _frame.process_priority = 95; add_child(_frame)   # after Between
	_mat.shader = load("res://shaders/ghost.gdshader"); Hues.ghost(_mat, hue); _mat.set_shader_parameter("body", 0.7)

func busy() -> bool: var p := w.player; return p.builder.removing and p.sky.on() and not p.decked()
func hint() -> String: return "{hit} take down     {guard} let it stand" if _frame.drawn and not _one() else "{hit} take down, drag: an area     {swap} pick up     {remove} done"
func press() -> bool:
	if not busy() or not _frame.begin(): return false
	_first = _under(); _key = 0; return true
func guard(down: bool) -> bool:
	if not down: return true
	if not _frame.drawn: return false
	_end(); return true
func release() -> void:
	if not _frame.drawn: return
	var one := _one(); var many := _many(); var l := picks.filter(func(b): return w.fac.all.get(b.id) == b); _end()
	if w.player.control and busy(): _do(one, many, l)   # else a window came between
func _do(one: bool, many: bool, l: Array) -> void:
	var p := w.player
	if one:
		if p.target.has("b"): w.guess.act("remove", [p.target.b.id]); p.tools.gesture(Figures.PLACE)
	elif many: _most()
	elif l: w.guess.act("clear", [l.map(func(b): return b.id)]); p.tools.gesture(Figures.PLACE)
func _most() -> void: w.hud.toast("At most %d at once" % Data.CLEAR.pieces, "bad")
func _single(b: Factory.B) -> Array: return Region.one(w.fac, b)
func _area() -> Array: return Region.clear(w.fac, _frame.rect, w.player.p2(), Data.BUILD_REACH, Guess.TEMP)
func _under() -> int: return w.player.target.b.id if w.player.target.has("b") else 0
## Not drawn: still on the tile or the building where it began.
func _one() -> bool: return _frame.rect.size.x * _frame.rect.size.y <= 1 or _first != 0 and _under() == _first
func _many() -> bool: return picks.size() > Data.CLEAR.pieces
func _end() -> void: _frame.away(); picks = []; _key = 0; _light()

func step(_dt: float) -> void:
	if _above: for n: Node3D in _lit: n.transform = w.feature("village").view.transform
	if not _frame.drawn: _point(); return
	if not busy(): _end(); return
	_frame.follow(); var one := _one(); _frame.visible = not one; _frame.plate.visible = not one
	var key := hash([_frame.rect, one, w.fac.all.size(), w.fac.shell.size()]); if key == _key: return
	_key = key; _above = false; picks = ([] if _first == 0 or not w.fac.all.has(_first) else _single(w.fac.all[_first])) if one else _area(); _light(); _say()
## Not drawn, or not yet: what one press would take.
func _point() -> void:
	var p := w.player; var b: Factory.B = p.target.b if p.builder.removing and p.control and not w.playing() and p.target.has("b") else null; var above := p.decked()
	var key := hash([b.id, b.type, b.tier, b.pos, b.rot, b.data.get("xf"), above, w.fac.shell.size()]) if b else 0; if key == _key: return
	_key = key; _above = above; picks = [] if b == null else [b] if above else Region.one(w.fac, b); _light()
func _say() -> void:
	_frame.show_as("Take down %d" % picks.size() if not _many() else "%d / %d" % [picks.size(), Data.CLEAR.pieces], Hues.pick("stuck") if picks else UI.DIM, _many()); var sum := {}
	for b: Factory.B in picks: var c: Dictionary = w.back(Factory.worth(b, w.covenant)); for k in c: sum[k] = sum.get(k, 0) + c[k]
	var m := _frame.more; for c in m.get_children(): m.remove_child(c); c.queue_free()
	for k in sum: var q := UI.h(4); q.add_child(UI.Chip.make(k, 16)); q.add_child(UI.label("+" + UI.short(sum[k]), UI.NOTE, UI.GOOD)); m.add_child(q)
	m.visible = not sum.is_empty(); _frame.pin()
func _light() -> void:
	for n in _lit: n.queue_free()
	_lit.clear(); var by := {}
	for b: Factory.B in picks:
		if not _above and not b.data.has("xf"): continue
		var k: String = b.type if _above else w.builds.shape(b); if not by.has(k): by[k] = []
		by[k].append((w.feature("village").view.place(b.type, b.pos, b.rot) if _above else b.data.xf as Transform3D).scaled_local(Vector3.ONE * 1.02).translated(Vector3.UP * (0.04 if Factory.beltlike(b) else 0.0)))
	for k in by: for part in Mats.model(k):
		var n := Mats.multi(part.mesh, by[k].size(), false); n.material_override = _mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; if _above: n.transform = w.feature("village").view.transform
		add_child(n); _lit.append(n)
		for i in by[k].size(): n.multimesh.set_instance_transform(i, by[k][i] * part.xf)
		n.multimesh.visible_instance_count = by[k].size()
