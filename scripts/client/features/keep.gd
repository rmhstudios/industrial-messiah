extends Feature
## The keeps of the captains: what stands there, what moves in it, what lights it, and what you can do at the angel, the caskets and the altar.
## Where the pieces go and how each moves is `KeepView`, one for each keep, the rules are in scripts/sim/parts/keep.gd.

signal at_gate(id: String, at: Transform3D)   ## you stand before a standing keep for the first time in this world, for whoever plays a scene there

const FAR_AT := 300.0; const BACK := 10.0    ## metres to the middle beyond which only the shape is drawn, and how much further it takes to change back
const LAMPS := [6, 8]; const LIT := 90.0; const SHADOWED := 35.0; const FADE := 3.5   ## lamps that cast shadows and lamps that do not, metres up to which one is lit and up to which it casts, how much of it comes or goes in a second
const DOOR := 0.4                            ## seconds in which the light changes under a door

var K: Dictionary = Data.KEEPS   ## how long to hold, how near to stand, seals. The host judges all of it
var keeps := {}          ## id -> KeepView
var rows := {}           ## id -> a row of `Rows.KeepState`
var _seen := {}          ## id -> {chamber number: you have been in it}
var _rooms := {}         ## id -> KeepView.chambers
var _slots := []         ## [light, lamp it shows or [], how much of it]. The first `LAMPS[0]` cast shadows
var _lamp_t := 0.0; var _wanted := [[], []]
var _hold := -1.0; var _keep := ""; var _sure := {}   ## _sure: "id/i" -> seconds a casket you have opened stays open without the host's word
var _at_gate := {}; var _altar := ""; var _t := 0.0
var _ring := UI.Ring.new(54.0)

func _ready() -> void:
	for k in Keeps.IDS: var v := KeepView.new(); add_child(v); v.build(w.terrain, k); v.visible = false; keeps[k] = v; _rooms[k] = KeepView.chambers(k); _seen[k] = {}
	for i in LAMPS[0] + LAMPS[1]: var l := OmniLight3D.new(); l.visible = false; l.omni_attenuation = 1.1; l.light_specular = 0.4; l.shadow_enabled = i < LAMPS[0]; l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID; l.distance_fade_enabled = true; l.distance_fade_begin = LIT; l.distance_fade_shadow = SHADOWED; add_child(l); _slots.append([l, [], 0.0])
	var k_ := UI.Keys.make("{use}", UI.TEXT, 0.5); k_.set_anchors_preset(Control.PRESET_FULL_RECT); k_.size_flags_vertical = Control.SIZE_FILL; _ring.add_child(k_); _ring.color = UI.SPICE; _ring.visible = false; w.hud.main.add_child(_ring)
	Settings.changed.connect(_opts); _opts()
func _opts() -> void: for i in LAMPS[0]: _slots[i][0].shadow_enabled = Settings.v.shadow > 0
## Every mesh that any keep shows, once, and a lamp that casts shadows.
func warm(stand: Node3D) -> void:
	for l: Array in KeepView.meshes.values():
		for q: Dictionary in l: var m := Mats.multi(q.mesh, 1); m.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO)); m.multimesh.visible_instance_count = 1; stand.add_child(m)
	var o := OmniLight3D.new(); o.shadow_enabled = true; o.omni_range = 4.0; stand.add_child(o)

## The keep as it stands there, for captains and scenes.
func props(k: String) -> KeepView: return keeps.get(k)
func flags(k: String) -> int: return rows[k][Rows.KeepState.FLAGS] if rows.has(k) else 0
func stands(k: String) -> bool: return flags(k) & 1 != 0
func own(k: String) -> bool: return flags(k) & 64 != 0
## [place, a word] of the nearest keep that stands and is not the crew's, for the guide, leaving out those of `but`. []: none, or you are in it.
func nearest(but := []) -> Array:
	var best := []; var far := INF; var p := w.player.p2()
	for k: String in rows:
		if not stands(k) or own(k) or k in but: continue
		var d := Keeps.middle(w.terrain, k).distance_to(p)
		if d < far: far = d; best = [] if Keeps.here(w.terrain, p) == k else [Keeps.frame(w.terrain, k) * (Keeps.pairs(k, "G")[0][0] as Vector2), Data.KEEPS.captains[Keeps.IDS.find(k)]]
	return best

# ---------------------------------------------------------------- what the host says
## With the world, behind the loading cover: levelling the ground under a keep takes too long for a moment of play.
func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void:
	var told := {}
	for r: Array in d.get("k", []):
		var k: String = Keeps.IDS[r[Rows.KeepState.INDEX]]; var first: bool = not rows.has(k) or not keeps[k].visible; rows[k] = r; told[k] = true; _show(k, first)
	for k: String in rows.keys(): if not told.has(k): rows.erase(k); keeps[k].visible = false; _ore(k, false); KeepWalls.fall(w.terrain, k)   # no keep in this world, or not under its rules
func _show(k: String, at_once: bool) -> void:
	var v: KeepView = keeps[k]; var f := flags(k); var up := f & 1 != 0; var beaten := f & 32 != 0
	v.visible = up or beaten; _ore(k, up); _walls(k, f, v.visible); if not v.visible: return
	v.fall(not up, at_once); if not up and v.falling(): _dust(v)
	v.fires(up); v.bars(3 if beaten else f >> 1 & 3, at_once)
	var open: bool = f & 8 == 0 and (beaten or f & 6 == 6); if not at_once and v.leaf_open() != open: Sfx.play("clang", v.world_at(Keeps.pairs(k, "I")[0][0], 2.0), 1.0, 0.6)
	v.gate(open, at_once); v.angel(f & 16 != 0, at_once)
	var c := v.caskets; for i in c.size(): v.casket(i, rows[k][Rows.KeepState.CASKETS] & 1 << _chamber(k, c[i]) != 0 or _sure.has("%s/%d" % [k, i]), at_once)
## A guest has no rules of its own: the ground under a keep and what stands in the way come to them from what the host says, as `KeepRules._shut` does it.
func _walls(k: String, f: int, there: bool) -> void:
	if there: w.terrain.level_keep(k)
	if f & 1 == 0: KeepWalls.fall(w.terrain, k); return
	var kw := KeepWalls.raise(w.terrain, k); kw.block(KeepWalls.INNER, f & 8 != 0 or f & 6 != 6 and f & 64 == 0); kw.block(KeepWalls.GATE, false); kw.block(KeepWalls.CELL, f & 16 == 0 and not (f >> 1 & 3) & 1 << KeepRules.plan(k).angel)
## The veins under a standing keep stay shut, and would stick through its floors.
func _ore(k: String, under: bool) -> void:
	var at := w.terrain.ores.filter(func(o): return Keeps.here(w.terrain, o.pos) == k).map(func(o): return o.pos)
	for n in w.get_children(): if n.get_class() == "Node3D" and Vector2(n.position.x, n.position.z) in at: n.visible = not under
func _chamber(k: String, t: Vector2i) -> int:
	for n: int in _rooms[k]: if t in _rooms[k][n]: return n
	return 0
func _dust(v: KeepView) -> void: for i in 24: var q := Vector2(-34.0 + 68.0 * fmod(i * 0.618, 1.0), 33.0 * (1.0 if i % 2 else -1.0)); w.fx.burst("land", v.world_at(q if i % 3 else Vector2(q.y, q.x), 1.0))

# ---------------------------------------------------------------- what you can do there
## The keep round you and where you stand on its map, ["", ...] outside of all.
func _where(p: Vector3) -> Array:
	var k := Keeps.here(w.terrain, Vector2(p.x, p.z), 2.0); return [k, Keeps.to_map(w.terrain, k, Vector2(p.x, p.z)) if k else Vector2.ZERO]
func _facing(dir: Vector3, at: Vector3) -> bool: var d := at - w.player.pos; return Vector2(dir.x, dir.z).angle_to(Vector2(d.x, d.z)) ** 2 < 0.8 or Vector2(d.x, d.z).length() < 0.9
func aim(_o: Vector3, dir: Vector3) -> Dictionary:
	var p := w.player; if p.on or p.vehicle or p.worm or not p.hands() or w.playing(): return {}
	var q := _where(p.pos); var k: String = q[0]; if k == "" or not rows.has(k) or not keeps[k].visible: return {}
	var v: KeepView = keeps[k]; var f := flags(k); if absf(p.pos.y - v.position.y) > 2.0: return {}
	var a := v.angel_p
	if f & 1 and not f & 16 and q[1].distance_to(a) < float(K.get("bond", 3.0)) and _facing(dir, v.world_at(a)): return {use = "bond", keep = k, text = "Free the angel (hold)"}
	var c := v.caskets
	for i in c.size():
		var s := Keeps.spot(c[i].x, c[i].y); var n := _chamber(k, c[i])
		if f & 1 and q[1].distance_to(s) < float(K.get("casket", 2.6)) and not rows[k][Rows.KeepState.CASKETS] & 1 << n and not _sure.has("%s/%d" % [k, i]) and _facing(dir, v.world_at(s)): return {use = "casket", keep = k, n = n, i = i, text = "Open"}
	var al := v.altar_p
	if f & 32 and q[1].distance_to(al) < float(K.get("altar", 3.5)) and _facing(dir, v.world_at(al)): return {use = "altar", keep = k, text = "Altar"}
	return {}
func use(t: Dictionary) -> bool:
	match t.get("use", ""):
		"bond": _hold = 0.0; _keep = t.keep; return true
		"casket":
			Net.send("casket", [t.keep, t.n]); var r: Array = rows[t.keep]   # it opens at once where the host will let it: a cleared chamber, or a keep that is beaten
			if r[Rows.KeepState.CLEARED] & 1 << t.n or r[Rows.KeepState.FLAGS] & (32 | 64): _sure["%s/%d" % [t.keep, t.i]] = 2.0; keeps[t.keep].casket(t.i, true); Sfx.play("open", w.player.pos)
			return true
		"altar": _altar = t.keep; w.hud.open(id); return true
	return false
func released(_a: String) -> void: _hold = -1.0
func page_size() -> Vector2: return Vector2(520, 200)
## What the altar offers: the captain again for seals, and what is to become of the keep.
func draw_page(c: Control) -> void:
	var k := _altar; var names: Array = K.get("names", []); w.hud.header(c, names[Keeps.IDS.find(k)] if k and names else "Altar"); var h := UI.h(12); c.add_child(h); if not rows.has(k): return
	var f := flags(k); var boons: Feature = w.feature("boons"); var seals := Boons.price(boons.wins(k)); var add := func(t: String, what: String, enabled: bool) -> void:
		var b := UI.button(t, func() -> void: Net.send("altar", [k, what]); w.hud.close()); b.disabled = not enabled; h.add_child(b)
	if f & 32 and rows[k][Rows.KeepState.CAPTAIN] == 3: add.call("Call him back · %d seals" % seals, "call", w.my_stat()[Rows.Crew.PACK].get("seal", 0) >= seals)
	if f & 1:
		if f & 32 and not f & 64: add.call("Let it stand", "stand", true); add.call("Let it fall", "fall", true)
		elif f & 64: add.call("Let it fall", "fall", true)
	if f & 32 and rows[k][Rows.KeepState.CAPTAIN] == 3: c.add_child(UI.label("Beat him again: %s" % boons.next(k), UI.NOTE, UI.GOOD))

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	_t += dt
	for q: String in _sure.keys(): _sure[q] -= dt; if _sure[q] <= 0.0: _sure.erase(q)
	_holding(dt)
	var cam := w.cam_pos(); var clock: float = w.ents.beat.t if w.ents.beat.t >= 0.0 else _t; var roof := 0.0
	for k: String in keeps:
		var v: KeepView = keeps[k]; if not v.visible: continue
		var by := Vector2(cam.x - v.position.x, cam.z - v.position.z).length(); var away: bool = by > Levels.plain(FAR_AT) + (0.0 if v.far.visible else BACK); v.near.visible = not away; v.far.visible = away
		v.step(dt, clock, by); if by < 60.0: var under := _roofed(k, v, cam); roof = maxf(roof, float(under)); _under(k, v, under)
	w.sky.under = move_toward(w.sky.under, roof, dt / DOOR)
	_lamps(dt, cam); _gates()
func _holding(dt: float) -> void:
	var t: Dictionary = w.player.target; var holding: bool = _hold >= 0.0 and t.get("by", "") == id and t.get("use", "") == "bond"
	_hold = _hold + dt if holding else -1.0; _ring.visible = holding
	if not holding: return
	var long: float = K.get("hold", 3.0); _ring.value = _hold / long; _ring.position = _ring.get_parent_control().size * 0.5 + Vector2(36, -27)
	if _hold >= long: Net.send("bond", [_keep]); _hold = -1.0; _ring.visible = false
func _roofed(k: String, v: KeepView, p: Vector3) -> bool:
	return not v.down and p.y - v.position.y < float(Keeps.HIGH[k]) + 1.5 and KeepView.under_roof(k, Keeps.tile(Keeps.to_map(w.terrain, k, Vector2(p.x, p.z))))
## The colour of the shade is that of the keep you are in, and stays while its light fades.
func _under(k: String, v: KeepView, under: bool) -> void:
	if under: w.sky.hush = [KeepView.STYLE[k].shade, KeepView.STYLE[k].dim]
	var q := _where(w.player.pos); if q[0] != k or v.down: return
	var n := _chamber(k, Keeps.tile(q[1])); if n: _seen[k][n] = true
## The nearest flames are lamps: six with shadows, eight without. A lamp that is wanted no more goes out slowly before it lights another.
func _lamps(dt: float, cam: Vector3) -> void:
	_lamp_t -= dt
	if _lamp_t <= 0.0:
		_lamp_t = 0.15; var near := []
		for k: String in keeps:
			var v: KeepView = keeps[k]; if not v.visible or v.down or v.far.visible: continue
			for l: Array in v.lamps:
				var d: float = l[0].distance_to(cam); if d < LIT and not (l[4] == "angel" and flags(k) & 16): near.append([d, l])
		near.sort_custom(func(a, b): return a[0] < b[0])
		_wanted = [near.slice(0, LAMPS[0]).map(func(q): return q[1]), near.slice(LAMPS[0], LAMPS[0] + LAMPS[1]).map(func(q): return q[1])]
	var from := 0
	for pool in 2:
		var free: Array = _wanted[pool].duplicate()
		for i in range(from, from + LAMPS[pool]): var s: Array = _slots[i]; if s[1]: free.erase(s[1])
		for i in range(from, from + LAMPS[pool]):
			var s: Array = _slots[i]; var light: OmniLight3D = s[0]
			if not s[1] and free: s[1] = free.pop_front(); var l: Array = s[1]; light.position = l[0]; light.light_color = l[1]; light.omni_range = l[2]
			if not s[1]: continue
			s[2] = move_toward(s[2], float(s[1] in _wanted[pool]), dt * FADE); light.visible = s[2] > 0.0
			light.light_energy = s[1][3] * s[2] * (1.0 + 0.06 * sin(_t * 9.0 + i * 2.1) + 0.04 * sin(_t * 23.0 + i))
			if s[2] <= 0.0: s[1] = []
		from += LAMPS[pool]
func _gates() -> void:
	if w.player.dead: return
	for k: String in keeps:
		if _at_gate.has(k) or not stands(k): continue
		var g: Transform3D = keeps[k].gate_at(); if g.origin.distance_to(w.player.pos) < 12.0: _at_gate[k] = true; at_gate.emit(k, g)

# ---------------------------------------------------------------- the maps
## A standing keep, in the colour of its house.
func map(c: Control, at: Callable) -> void:
	for k: String in keeps:
		if not stands(k): continue
		var q: Vector2 = at.call(Keeps.middle(w.terrain, k)); if not q.is_finite(): continue
		var h := Keeps.IDS.find(k); var col := Hues.house(h); var box := Rect2(q - Vector2(6, 6), Vector2(12, 12))
		c.draw_rect(box.grow(1.5), Color(UI.INK, 0.9), false, 4.0); c.draw_rect(box, col.lightened(0.15), false, 2.0)
		if Hues.signs: Hues.fill(c, Hues.square(q, 5.0), h, col.lightened(0.15))
		for d: Vector2 in [Vector2(-6, -6), Vector2(6, -6), Vector2(-6, 6), Vector2(6, 6)]: c.draw_rect(Rect2(q + d - Vector2(2, 2), Vector2(4, 4)), col.lightened(0.15))
## Its plan, as far as the crew has seen it.
func on_map(m: Control, to_map: Callable, k: float) -> void:
	for n: String in keeps:
		if not stands(n): continue
		var f := Keeps.frame(w.terrain, n); var cell := Vector2.ONE * (Keeps.TILE + 0.6 / k); var walls := {}; var floors := []
		var bits: int = rows[n][Rows.KeepState.BANDED] | rows[n][Rows.KeepState.CLEARED]
		for i: int in _rooms[n]:
			if not _seen[n].has(i) and not bits & 1 << i: continue
			for t: Vector2i in _rooms[n][i]:
				floors.append(t)
				for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]: if "#U".contains(Keeps.at(n, t.x + d.x, t.y + d.y)): walls[t + d] = true
		Chart.ground(m, to_map, k)
		for l in [[floors, Color(UI.BONE, 0.75)], [walls.keys(), Color(UI.INK, 0.9)]]:
			for t: Vector2i in l[0]: m.draw_rect(Rect2(f * Keeps.spot(t.x, t.y) - cell * 0.5, cell), l[1])
		Chart.done(m)
