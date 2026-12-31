extends Feature
## The building you point at comes into your hand, as it stands there. On empty ground, the last one you had.
## With the settings of a machine in hand, a press on another of its type gives it those, and dragging on paints every further one.

const Trow := preload("res://scripts/client/features/trowel.gd")

var last := ""      ## the type you had in hand last
var along := []     ## [recipe, filter] that comes with it, [] for a fresh one
var _rot := 0
var painting := false            ## held down over machines that take what is in hand
var _here: Factory.B             ## the machine of that type under the crosshair, or null
var _done := {}                  ## id -> true, painted during this press
var _glow: Array[MultiMeshInstance3D] = []; var _glow_key := []; var _mat: ShaderMaterial

func _ready() -> void:
	_mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/ghost.gdshader"); _mat.set_shader_parameter("col", Trow.TRIM); _mat.set_shader_parameter("body", 0.25)

func command(a: String) -> bool:
	if a != "copy": return false
	var p := w.player; if not p.hands() or not p.stands() or w.playing(): return true
	var b: Factory.B = w.feature("village").pointed(Data.VILLAGE.reach) if p.decked() else under(p.sky.ray()[0], p.sky.ray()[1])
	if b: take(b)
	elif last != "" and (not p.decked() or last in Data.DECK_MAY): if _hand(last, along): p.rot = _rot
	return true

func take(b: Factory.B) -> void:
	if b.type in ["hub", "hatch"]: w.hud.toast("Nobody builds that", "bad"); return
	if not w.may_build(b.type): var d: Dictionary = Data.BUILDINGS[b.type]; w.hud.toast("%s has to be won first" % d.name if d.has("writ") else "%s has to be learned first" % Data.TECHS[d.tech].name, "bad"); return
	var deck := w.player.decked()
	if Tiers.OF.has(b.type): w.feature("trowel").chosen[b.type] = b.tier
	if _hand(b.type, [] if deck else _settings(b)): w.player.rot = b.rot
func _hand(type: String, with: Array) -> bool:
	w.player.set_build(type); if w.player.build != type: return false
	last = type; along = with; Sfx.play("click"); return true
## What was set on it, without the marks of a gift, see `Factory.mark`.
func _settings(b: Factory.B) -> Array:
	if not b.kind in ["crafter", "sorter", "port"] and not Factory.draws(b.type): return []
	var r := str(Factory.keeps(b)) if b.kind == "port" else (b.recipe if Data.RECIPES.has(b.recipe) else "")
	return [r, b.filter.trim_prefix(Factory.GIFT)]

## The first building along the ray, or null: machines and streams by their field and height, pieces of a room where the ray goes through them.
func under(o: Vector3, d: Vector3) -> Factory.B:
	var f: Factory = w.fac; var a := o
	for i in int((Trowel.REACH + o.distance_to(w.player.pos)) * 4.0):
		var q := a + d * 0.25; var t := Factory.tile(q)
		var wall := f.edge(Factory.tile(a), t); if wall and q.y > wall.level and q.y < wall.level + Data.ROOM_H: return _near(wall)
		var roof := f.piece(t, 1); if roof and (a.y - roof.level - Data.ROOM_H) * (q.y - roof.level - Data.ROOM_H) <= 0.0: return _near(roof)
		var g: float = w.terrain.height(q.x, q.z); var m := f.at(t)
		if m:
			var base := f.level_at(m.pos); if q.y < (g if is_nan(base) else base) + (0.6 if Factory.beltlike(m) or m.type == "track" else 1.5 + m.size * 1.4): return _near(m)
		var floor_ := f.piece(t, 0); if floor_ and q.y <= floor_.level: return _near(floor_)
		if q.y < g: return null
		a = q
	return null
func _near(b: Factory.B) -> Factory.B: return b if Factory.gap(b, w.player.p2()) <= Trowel.REACH else null

## Chosen in a menu: a fresh one, whatever came along before.
func chose() -> void: along = []
func step(_dt: float) -> void:
	var p := w.player
	if p.build != "":
		if p.build != last: last = p.build; along = []
		_rot = p.rot
	_here = _aim() if _can() else null
	if painting:
		if _can(): _paint(_here)
		else: painting = false
	if _here or painting:   # nothing is built here, so neither a picture of it nor its price. The trowel has had its turn this frame
		for g: Node3D in p._ghosts: g.visible = false
		w.feature("trowel")._card.visible = false
	_light()

# ---------------------------------------------------------------- painting
## Has what is in hand anything to give? A wellhouse that was never set has not.
func _says() -> bool:
	if along.size() != 2: return false
	if along[1] != "": return true
	return along[0] != "" and not (Data.BUILDINGS[last].kind == "port" and along[0] == str(Data.PORT_KEEP[1]))
func _can() -> bool:
	var p := w.player; return p.build != "" and p.build == last and _says() and p.hands() and p.stands() and p.on == 0 and not w.playing()
func _aim() -> Factory.B: var r := w.player.sky.ray(); var b := under(r[0], r[1]); return b if b and b.type == w.player.build else null
func busy() -> bool: return painting or _here != null and w.fac.all.get(_here.id) == _here and _can()
func hint() -> String: return "{hit} paint, drag for more     {done} done" if busy() else ""
func press() -> bool:
	var b := _aim() if _can() else null; if b == null: return false
	painting = true; _done = {}; _here = b; _paint(b); return true
func release() -> void: painting = false
## Gives a machine what differs, asked as its window asks it. Each once a press. One the host has not confirmed yet waits.
func _paint(b: Factory.B) -> void:
	if b == null or b.id >= Guess.TEMP or _done.has(b.id): return
	_done[b.id] = true; var sent := false
	if along[1] != "" and b.filter.trim_prefix(Factory.GIFT) != along[1]: w.guess.act("filter", [b.id, along[1]]); w.fac.set_filter(b, along[1]); sent = true
	# a new item brings its own number to keep, so the number follows it
	if along[0] != "" and (str(Factory.keeps(b)) != along[0] or sent if b.kind == "port" else b.recipe != along[0]): w.guess.act("recipe", [b.id, along[0]]); w.fac.set_recipe(b, along[0]); sent = true
	if sent: w.player.gesture(Figures.PLACE); Sfx.play("click"); w.hud.refresh()
## The machine under the crosshair glows while a press would paint it.
func _light() -> void:
	var b := _here if _here and w.fac.all.get(_here.id) == _here and _here.data.has("xf") else null
	var key := [b.id, w.builds.shape(b), b.data.xf] if b else []
	if key == _glow_key: return
	_glow_key = key; for n in _glow: n.queue_free()
	_glow.clear(); if b == null: return
	for part in Mats.model(key[1]):
		var n := Mats.multi(part.mesh, 1, false); n.material_override = _mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); _glow.append(n)
		n.multimesh.set_instance_transform(0, (b.data.xf as Transform3D).scaled_local(Vector3.ONE * 1.02) * part.xf); n.multimesh.visible_instance_count = 1
## What the request to build carries after the rest: the tier, then what comes along.
func more(type: String) -> Array:
	var t = w.feature("trowel"); return [t.build_tier(type)] + along if type == last and along else t.more(type)
func ghost_word(type: String, _at: Vector2) -> String:
	if type != last or along.is_empty(): return ""
	var l := PackedStringArray()
	if Data.RECIPES.has(along[0]): l.append(Data.ITEMS[Data.RECIPES[along[0]].output.keys()[0]].name)
	var goods := Factory.picks(along[1]).filter(func(k): return Data.ITEMS.has(k)).map(func(k): return Data.ITEMS[k].name)   # or a group of power, which is no good
	if goods: l.append(("All but " if along[1].begins_with(Factory.BUT) else "") + ", ".join(goods))
	if Data.BUILDINGS[type].kind == "port": l.append("keeps %s" % along[0])
	return ", ".join(l)
