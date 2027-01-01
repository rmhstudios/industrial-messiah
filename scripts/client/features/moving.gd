extends "res://scripts/client/features/clear.gd"
## Picking up what stands and setting it down elsewhere. The frame is that for taking down, but nothing is lost: what was picked up hangs at the pointer as light, as a tablet does, and stands
## where it stood until it is set down. All of it finds room, or it stays in your hand. The rules are in the part of the same name.

const Tablets := preload("res://scripts/client/features/tablets.gd")
var out := false                                        ## it is what your hands do
var held: Array = []                                    ## Factory.B in your hand
var turns := 0; var at := Vector2i.ZERO                 ## as for a tablet: the way it lies, see Pattern.way, and its corner
var _once := false                                      ## it began in a window, for this one machine
var _rose := false                                      ## the view from above came with it and goes with it
var _home := Vector2i.ZERO; var _ways: Array = []; var _g: Tablets.Ghosts; var _sides: Array = [null, null]; var _light_mat := ShaderMaterial.new()
var _states := PackedByteArray(); var _dream := {}; var _i := 0; var _asked_of := []; var _seen := 0; var _late := false; var _level := 0.0; var _red := 0; var _wants := false   ## see `tablets`
var _tag: PanelContainer; var _cannot: Label; var _shake := 0.0
var _was := {}                                          ## request -> {id: [tile, turn, filter]}: where it stood before you moved it, until the host has answered

func _init() -> void: hue = "free"
func _ready() -> void:
	super(); _light_mat.shader = load("res://shaders/ghost.gdshader")
	_tag = UI.card(10); _tag.mouse_filter = Control.MOUSE_FILTER_IGNORE; _cannot = UI.label("", 14, UI.BAD); _tag.add_child(_cannot); w.hud._pin(_tag, 0.5, 0.5, Vector2(84, 0), Vector2.ZERO); _tag.grow_vertical = Control.GROW_DIRECTION_BOTH; _tag.visible = false

# ---------------------------------------------------------------- in your hands
func busy() -> bool: return out
func pad_mode() -> String: return "hang" if held else "trowel" if out else ""
func hint() -> String:
	if held: return "{hit} set down     {turn} turn     {mirror} mirror     {done} leave it"
	return "{hit} pick up     {guard} let it stand" if _frame.drawn and not _one() else "{hit} pick up, drag: an area     {swap} take down     {done} done"
func _may() -> bool:
	var p := w.player; return p.hands() and p.stands() and p.on == 0 and p.vehicle == 0 and p.worm == 0 and not p.dead and not p.bound and not p.swims and not p.idle() and p.build == "" and not p.removing and not w.feature("trowel").out and not w.playing()
## l: what is in your hand at once. Without it the frame comes first.
func take(l := []) -> void:
	w.player.set_build(""); if not _may(): return
	away(); out = true; if w.busy() != self: out = false; return
	if not w.player.overview: _rose = true; w.player.sky.show(true)
	_once = not l.is_empty(); if l: _hold(l)
	w.hud.refresh()
func away() -> void:
	if not out: return
	_drop(); _end(); out = false; if _rose: _rose = false; w.player.sky.show(false)
	w.hud.refresh()
func window(f: Control, b: Factory.B, hud: Node) -> void:
	if not Moving.may(b) or b.id >= Guess.TEMP: return
	var q := UI.button("Move", func(): hud.close(); take([b])); q.set_meta("what", "move"); f.add_child(q)
func command(a: String) -> bool:
	var p := w.player
	if not out:
		if a != "swap" or not p.removing or p.decked(): return false
		take(); return true
	match a:
		"swap": if held.is_empty(): _rose = false; away(); p.command("remove")
		"turn", "turn_back": if held and not _wants: turns = Pattern.turned(turns, 1 if a == "turn" else -1)
		"mirror": if held and not _wants: _mirror()
		_: return false
	return true
func press() -> bool:
	if held: _wants = _g.visible; return true
	return super()
func guard(down: bool) -> bool:
	if not out: return false
	if down:
		if _frame.drawn: _end()
		elif held and not _once: _drop()
		else: away()
	return true
func _unhandled_input(e: InputEvent) -> void:
	if out and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and w.player.control: away(); get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- picking up
func _aim() -> Factory.B: var r := w.player.sky.ray(); var b: Factory.B = w.feature("copy").under(r[0], r[1]); return b if b and b.id < Guess.TEMP else null
func _under() -> int: var b := _aim(); return b.id if b else 0
func _single(b: Factory.B) -> Array: var l := super(b) if Moving.may(b) else []; return l if l.all(Moving.may) else []
func _area() -> Array: return Region.clear(w.fac, _frame.rect, w.player.p2(), Player.ARM, Guess.TEMP, Moving.may).filter(Moving.may)
func _do(one: bool, many: bool, l: Array) -> void:
	if many: _most()
	elif l: _hold(l); Sfx.play("cloth"); w.hud.refresh()
	elif one: var b := _aim(); if b: w.hud.toast("%s: %s" % [b.def.name, "something stands on it" if Moving.may(b) else "it cannot be moved"], "bad")
func _point() -> void:
	var b := _aim() if w.player.control else null; var key := hash([b.id, b.type, b.tier, b.pos, b.rot, b.data.get("xf"), w.fac.shell.size()]) if b else 0; if key == _key: return
	_key = key; picks = _single(b) if b else []; _light()
func _say() -> void: _frame.show_as("Pick up %d" % picks.size() if not _many() else "%d / %d" % [picks.size(), Data.CLEAR.pieces], Hues.pick(hue) if picks else UI.DIM, _many())

func step(dt: float) -> void:
	if not out: return
	if not _may(): away(); return
	_shake -= dt
	if held.is_empty(): super(dt); return
	_follow(dt)

# ---------------------------------------------------------------- hanging at the pointer
func _hold(l: Array) -> void:
	_end(); held = l; picks = l; _light(); var t := Moving.pattern(l); _home = Moving.box(l).position; _ways = []; _ways.resize(Pattern.WAYS); _sides = [_ghosts(t), null]; _g = _sides[0]
	turns = 0; at = _home; _g.transform = _stand(at, 0); _asked_of = []; _states = PackedByteArray(); _wants = false; _red = 0
func _drop() -> void:
	for g in _sides: if g: g.queue_free()
	_sides = [null, null]; _g = null; held = []; picks = []; _key = 0; _wants = false; _tag.visible = false; _light(); w.hud.refresh()
func _ghosts(t: Dictionary) -> Tablets.Ghosts: var g := Tablets.Ghosts.new(); g.setup(t, _light_mat, w.builds); g.visible = false; add_child(g); return g
func _mirror() -> void:
	var yaw := w.player.yaw; turns = Pattern.flipped(turns, absf(cos(yaw)) >= absf(sin(yaw))); var i := turns >> 2; if not _sides[i]: _sides[i] = _ghosts(Pattern.way(Moving.pattern(held), i << 2))
	var g: Tablets.Ghosts = _sides[i]; g.transform = _stand(at, turns); g.visible = _g.visible; _g.visible = false; _g = g; _asked_of = []
## The rows in the order they are set down, and where its floors lie.
func _way(k: int) -> Dictionary:
	if not _ways[k]:
		var t := Pattern.way(Moving.pattern(held), k); var floors := {}; for r in t.rows: if Pattern.layer(r[0]) == 0: floors[Vector2i(r[1], r[2])] = true
		_ways[k] = {size = t.size, rows = Moving.ordered(t.rows), floors = floors}
	return _ways[k]
func _stand(corner: Vector2i, k: int) -> Transform3D:
	var s: Vector2i = Moving.box(held).size; var o: Vector2i = corner + [Vector2i.ZERO, Vector2i(s.y, 0), s, Vector2i(0, s.x)][k & 3]; return Transform3D(Basis(Vector3.UP, (k & 3) * -PI * 0.5), Vector3(o.x, 0, o.y) * 2.0)
func _follow(dt: float) -> void:
	if w.builds.changes != _seen:
		_seen = w.builds.changes; _late = true; if held.any(func(b): return w.fac.all.get(b.id) != b): _drop(); return   # somebody took it down
	var c := w.player.cursor
	if not _wants:
		if not c.is_finite(): _g.visible = false; _tag.visible = false; return
		at = w.player.tile_at(c) - _way(turns).size / 2
		var o: Vector2 = w.hud.beside(_tag, Vector2(28, 0)) if w.player.sky.points() else Vector2(84, 0); o.x += sin(_shake * 60.0) * 5.0 * maxf(0.0, _shake / 0.3); _tag.offset_left = o.x; _tag.offset_right = o.x; _tag.offset_top = o.y; _tag.offset_bottom = o.y
	BuildView.glide(_g, _stand(at, turns), dt); _g.visible = true; _ask(); if _wants and _i == held.size(): _put()
## A slice of the question whether there is room, as `tablets` asks it, but with what is in your hand thought away.
func _ask() -> void:
	var way := _way(turns); var rows: Array = way.rows; var now := [at, turns]; var new: bool = now != _asked_of or _late and _i == rows.size() and not _wants; if not new and _i == rows.size(): return
	w.fac.part_with(held); if _late: w.fac.stir(_dream)
	if new: _asked_of = now; _late = false; _i = 0; _dream = {}; if way.floors: _level = w.fac.level_for("floor", at + (way.floors.keys()[0] as Vector2i), 0)
	var i := _i; _i = Pattern.check(w.fac, Moving.ALL, rows, at, _states, _i, Tablets.SLICE, _dream, Tablets.SLICE_US)
	for k in range(i, _i):
		var r: Array = rows[k]; var t := at + Vector2i(r[1], r[2]); var room := Pattern.layer(r[0]) >= 0; var on: bool = not way.floors.is_empty() if room else way.floors.has(Vector2i(r[1], r[2]))
		_g.put(r[6], (_level if on else (w.fac.level_for(r[0], t, r[3]) if room else w.builds.base_y(r[0], t))) + 0.03, Tablets.can() if _states[k] == Pattern.FREE else Tablets.taken())
	w.fac.rejoin(); _g.send()
	if _i == rows.size(): _red = rows.size() - _states.count(Pattern.FREE); _tag.visible = _red > 0; _cannot.text = "%d cannot stand here" % _red; _tag.reset_size()
func _put() -> void:
	_wants = false; if _red > 0: _shake = 0.3; Sfx.play("bad"); return
	var ids := held.map(func(b): return b.id); var to := [ids, at, turns]; var same := at == _home and turns == 0; var once := _once; w.player.gesture(Figures.PLACE); _drop(); if not same: w.guess.act("move", to)
	if once: away()

# ---------------------------------------------------------------- what stands elsewhere now
func on(m: String, d: Variant) -> bool:
	if m != "resettled": return false
	var rows := Moving.read(d[2], d[3]); var mine: bool = d[0] == w.my_id
	if mine and rows.is_empty(): refused(d[1]); return true
	if mine: _was.erase(d[1])
	for r in rows: for q in _was: if _was[q].has(r[0]): _was[q][r[0]] = r.slice(1)
	_stand_at(rows); return true
## For Guess, on the machine of a guest: it stands there at once.
func guess(q: int, d: Array) -> void:
	var l: Array = d[0].map(func(i): return w.fac.all[i]); var to := Moving.fit(w.fac, l, Moving.places(l, d[1], d[2])); if to.is_empty(): return
	var due := Moving.owed(to[0], to[1], w.covenant, w.back); if not w.gratis: w.guess._spend(q, due)
	put(q, range(l.size()).map(func(i): return [to[0][i].id] + to[1][i]))
## rows: [id, tile, turn, filter] of what goes there with request `q`.
func put(q: int, rows: Array) -> void:
	var had := {}; for r in rows: var b: Factory.B = w.fac.all.get(r[0]); if b: had[b.id] = [b.pos, b.rot, b.filter]
	_was[q] = had; _stand_at(rows)
func refused(q: int) -> void: if _was.has(q): var had: Dictionary = _was[q]; _was.erase(q); _stand_at(had.keys().map(func(i): return [i] + had[i]))
func _stand_at(rows: Array) -> void:
	var l := []; var to := []
	for r in rows:
		var b: Factory.B = w.fac.all.get(r[0]); if b == null or b.pos == r[1] and b.rot == r[2]: continue
		l.append(b); to.append([r[1], r[2], b.filter if r[3] == null else r[3]])
	if l.is_empty(): return
	for i in l.size(): w.guess.confirm([l[i].id, l[i].type, to[i][0], to[i][1]])   # what you put there and the host does not know yet makes room
	var was := l.map(func(b): return [b.pos, b.size]); for b in l: w.builds.removed(b, true)
	w.fac.move(l, to); for b in l: w.builds.added(b, true)
	for q in was: w.builds.around(q[0], q[1])
	Sfx.play("build", w.terrain.at(l[0].center())); w.hud.refresh()
