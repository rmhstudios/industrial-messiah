extends Feature
## Hold the key over a colour, let go or press the left mouse button, and your robe takes it. It is only looks: no Part, the look goes out as from the page, see
## `World.wear`. The HUD draws the ring and the drop, see `HUD._draw_dye`.

const LEAST := 0.12    ## seconds: anything shorter was a slip
const EVERY := 0.1     ## seconds between two looks at the colour
const REACH := 40.0; const NEAR := 0.45; const TALL := 1.8   ## metres to a person, beside them, and their height
const GROUND := Color("b9dab4"); const SKY := Color("aecff3")   ## where there is no picture to read
var held := false; var known := false; var colour := Color.WHITE   ## the key is held, there is a colour, and it is the one the robe would take
var eye := DyeEye.new(); var _t := 0.0; var _next := 0.0; var _frames := 0; var _asked := 0; var _since := 0   ## answers up to _since are of no use any more

func _ready() -> void: add_child(eye)
func warm(_stand: Node3D) -> void: if DyeEye.sees(): eye.open(SubViewport.UPDATE_ONCE); eye.ask(func(_px): pass)
func _notification(what: int) -> void: if what == NOTIFICATION_APPLICATION_FOCUS_OUT and held: _end()   # another program takes the key away, that is no letting go

## On foot, at a wheel, on a serpent or a seat. Not fallen, carried, thrown, afloat or with a window open.
func _may() -> bool: var p := w.player; return p.control and not p.dead and not p.tumbling and not p.guide.is_valid() and (p.on == 0 or p.aboard())
func command(a: String) -> bool:
	if a != "dye" or not _may(): return false
	if w.player.builder.build != "" or w.player.builder.removing: w.player.builder.set_build("")   # the plan would lie on what you look at
	var t := w.feature("tablets"); if t and t.mode: t.unhang()   # so would a tablet
	held = true; known = false; _t = 0.0; _next = 0.0; _frames = 0; _since = _asked; eye.open(); return true
func released(_a: String) -> void:
	var take := held and known and _t >= LEAST and _may(); _end(); if not take: return
	w.wear(Look.dyed(World.mine(), colour)); var at: Vector3 = w.me().get("at", w.player.pos) + Vector3.UP * 1.25; w.fx.burst("dye", at); Sfx.play("dye", at)
## With the key held the mouse takes the colour as well, and does nothing else.
func press() -> bool:
	if not held: return false
	if known and _t >= LEAST: released("")
	return true
func dropped(_a: String) -> void: _end()
func _end() -> void: held = false; known = false; eye.shut()
func step(dt: float) -> void:
	if not held: return
	if not _may(): _end(); return
	_t += dt; _next -= dt; _frames += 1; if _next <= 0.0: _look()

func _look() -> void:
	var g := w.player.sight.gaze(); var o := g[0]; var d := g[1]; var who := person(o, d)
	if who: _next = EVERY; _since = _asked; _found(Look.robe_of(Look.clean(w.looks.get(who)))); return
	if not DyeEye.sees(): _next = EVERY; _found(_guess(o, d)); return
	if _frames > DyeEye.CLEAR: _next = EVERY; _asked += 1; eye.ask(_seen.bind(_asked))
func _seen(px: PackedByteArray, n: int) -> void: if held and n > _since: _since = n; _found(Look.mean(px))
func _found(c: Color) -> void: colour = Look.robe_of(Look.dyed(World.mine(), c)); known = true

## Whoever stands under the crosshair with nothing before them, 0 for nobody.
func person(o: Vector3, d: Vector3) -> int:
	var ground: Vector3 = w.terrain.nat.raycast(o, d, REACH); var far := o.distance_to(ground) if ground.is_finite() else REACH; var best := 0
	for who: int in w.ents.people:
		var p: Dictionary = w.ents.people[who]; if who == w.my_id or p.get("on", 0) == -w.my_id: continue   # on your own shoulder: at your ear, not before you
		var at: Vector3 = p.get("at", p.pos); var q := Geometry3D.get_closest_points_between_segments(o, o + d * far, at, at + Vector3.UP * (TALL if not EntView.lies(p) else 0.2))
		if q[0].distance_to(q[1]) <= NEAR and _building(o, d, o.distance_to(q[0])) == null: far = o.distance_to(q[0]); best = who
	return best
## The first building within `far` metres.
func _building(o: Vector3, d: Vector3, far: float) -> Factory.B:
	var t := 0.0
	while t < far:
		var q := o + d * t; var b := w.fac.at(Factory.tile(q)); if b and b.data.has("xf") and q.y < b.data.xf.origin.y + Data.TOP.get(b.type, 2.0): var room := w.fac.look(o, d, t); return room if room else b
		t += 0.25
	return w.fac.look(o, d, far)
func _guess(o: Vector3, d: Vector3) -> Color:
	var ground: Vector3 = w.terrain.nat.raycast(o, d, 140.0); var b := _building(o, d, minf(o.distance_to(ground), 140.0) if ground.is_finite() else 140.0)
	return _most(b.type) if b else GROUND if ground.is_finite() else SKY
## The colour of the material that covers most of a model.
func _most(type: String) -> Color:
	var size := {}
	for p in Mats.model(type):
		for i in p.mesh.get_surface_count():
			var k := Mats.kind(p.mesh.surface_get_material(i)); var a: Array = p.mesh.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var s := 0.0
			for j in range(0, ix.size() - 2, 3): s += (v[ix[j + 1]] - v[ix[j]]).cross(v[ix[j + 2]] - v[ix[j]]).length()
			size[k] = size.get(k, 0.0) + s
	var best := ""; for k: String in size: if size[k] > size.get(best, 0.0): best = k
	return Mats.SLOTS[best][1] if Mats.SLOTS.has(best) else Mats.LEAF[best][0] if Mats.LEAF.has(best) else GROUND
