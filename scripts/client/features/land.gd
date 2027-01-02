extends Feature
## Living and withered land as the host knows it: how much life is left where, and over which streams a thorn grew. The garden goes
## after it, machines, the map and thorns show it. The rules are in scripts/sim/parts/land.gd, the numbers are `Data.LAND`.

const D := Data.LAND; const MOST := 512     ## thorns that can be shown
const GROW := 6.0; const YOUNG := 8         ## seconds a new thorn takes, and how many grow at once. More stand at once
const HIGH := 3.0         ## metres above or below you a blow still meets one
const TRUST := 3.0        ## seconds a thorn you cleared stays away without a word from the host
var nat := NativeLand.new()
var thorns := {}          ## stream id -> true, by the host
var _cut := {}            ## thorns you cleared -> until when the host may not know of it yet
var _young := {}          ## id -> age
var _row := {}            ## id -> [its place in the MultiMesh, how it stands]
var _on := {}             ## tile -> {id: true}, those that are seen there. More than one where a stream lies hidden under another
var _ids := []            ## the other way round: who stands in which place
var _late := {}           ## those that found no room, first come first served
var _mm: MultiMeshInstance3D; var _now := 0.0
static var _lit := false  ## the map shows the land
var _map: ImageTexture; var _old := true; var _switch: UI.Switch
var legend: HBoxContainer; var keys: HBoxContainer   ## its row under the legend of the map, which fertile land shares: the window has no room for another

func _ready() -> void: _mm = Mats.multi(Mats.model("thorn")[0].mesh, MOST); _mm.multimesh.visible_instance_count = 0; add_child(_mm); w.builds.changed.connect(_stream)
func warm(stand: Node3D) -> void:
	var m := Mats.multi(_mm.multimesh.mesh, 1); m.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.05), Vector3.ZERO)); m.multimesh.visible_instance_count = 1; stand.add_child(m); _picture()

func hello(d: Dictionary) -> void:
	if d.has("life"): nat.fill(d.life.decompress(65536, FileAccess.COMPRESSION_ZSTD))
	for bid in thorns: w.builds.hinder(bid, "thorn", 1.0)
	thorns.clear(); _cut.clear(); _young.clear(); _row.clear(); _on.clear(); _ids.clear(); _late.clear(); _mm.multimesh.visible_instance_count = 0; for bid in d.get("thorns", []): _grow(bid)
	_old = true; w.garden.follow(nat, true)
func on(m: String, d: Variant) -> bool:
	match m:
		"land": nat.apply(d[0]); _old = true
		"thorns":
			for bid in d[0]:
				if not thorns.has(bid) and not _cut.has(bid) and _young.size() < YOUNG: _young[bid] = 0.0
				_grow(bid)
			for bid in d[1]: thorns.erase(bid); _cut.erase(bid); _young.erase(bid); _hide(bid); w.builds.hinder(bid, "thorn", 1.0)
		_: return false
	return true

# ---------------------------------------------------------------- thorns
## By the host's word, and until its word it slows the stream: one you cut is gone at once, but goods go by what the host does.
func _grow(bid: int) -> void: thorns[bid] = true; _show(bid); w.builds.hinder(bid, "thorn", D.thorn.pace)
## Does a thorn stand over that stream, as far as you can see?
func stands(bid: int) -> bool: return thorns.has(bid) and not _cut.has(bid) and w.fac.all.has(bid)
func blow(at: Vector3, way: Vector3, most: int) -> void:
	if thorns.is_empty(): return
	var p := w.player; var ids := _reach(p.swung, way, most) if p.act in [Figures.LIGHT, Figures.HEAVY] else []   # first what you aimed at, though the stream has carried you off since
	for bid in _reach(at, way, most): if ids.size() < most and not bid in ids: ids.append(bid)
	if ids.is_empty(): return
	for bid in ids: var o: Vector3 = (_row[bid][1] if _row.has(bid) else _place(bid)).origin + Vector3.UP * 0.4; _cut[bid] = _now + TRUST; _young.erase(bid); _hide(bid); w.fx.burst("step", o); Sfx.play("thorn", o)
	Pad.buzz(0.35, 0.1, 0.08); Net.send("thorns", [ids])
func _reach(at: Vector3, way: Vector3, most: int) -> Array:
	var by := []; var n := ceili(D.thorn.reach * 0.5); var c := Factory.tile(at); for y in range(-n, n + 1): for x in range(-n, n + 1): by.append_array(_met(c + Vector2i(x, y), at.y))
	return Land.reach(by, Vector2(at.x, at.z), Vector2(way.x, way.z).normalized(), most)
## What a blow from height `y` can clear on that tile, [[id, middle of its stream]]: whatever is seen there, and one that found no room to be shown.
func _met(t: Vector2i, y: float) -> Array:
	var l: Array = _on[t].keys() if _on.has(t) else []; var b := w.fac.at(t) if _late else null; if b and stands(b.id) and not b.id in l: l.append(b.id)
	return l.filter(func(bid): return absf((_row[bid][1] if _row.has(bid) else _place(bid)).origin.y - y) < HIGH).map(func(bid): return [bid, (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE])
## Over its stream, one way round or the other, no two alike.
func _place(bid: int) -> Transform3D:
	var b: Factory.B = w.fac.all[bid]; var x: Transform3D = b.data.xf if b.data.has("xf") else w.builds.transform_of(b); var h := hash(bid)
	return x * Transform3D(Basis(Vector3.UP, (h & 1) * PI + ((h >> 1 & 255) / 255.0 - 0.5) * 0.24).scaled(Vector3.ONE * lerpf(0.85, 1.15, (h >> 9 & 255) / 255.0)), Vector3.ZERO)
## One row at a time: there may be hundreds, and a stroke of yours is not to wait for them.
func _show(bid: int) -> void:
	if not stands(bid): return
	var at: int = _row[bid][0] if _row.has(bid) else _ids.size(); if at >= MOST: _late[bid] = true; return
	if at == _ids.size(): _ids.append(bid); _mm.multimesh.visible_instance_count = _ids.size()
	_row[bid] = [at, _place(bid)]; _on.get_or_add(w.fac.all[bid].pos, {})[bid] = true; _write(bid)
func _hide(bid: int) -> void:
	if _late.erase(bid) or not _row.has(bid): return
	var t := Factory.tile(_row[bid][1].origin); if _on.has(t): _on[t].erase(bid); if _on[t].is_empty(): _on.erase(t)
	var at: int = _row[bid][0]; var last: int = _ids.pop_back(); _row.erase(bid); _mm.multimesh.visible_instance_count = _ids.size()
	if last != bid: _ids[at] = last; _row[last][0] = at; _write(last)   # the last one takes its place
	for q: int in _late: _late.erase(q); _show(q); break
func _write(bid: int) -> void: var r: Array = _row[bid]; _mm.multimesh.set_instance_transform(r[0], _small(r[1], _young[bid]) if _young.has(bid) else r[1])
## A stream turned, came back or is gone, maybe before the host says so of its thorn.
func _stream(b: Factory.B, there: bool) -> void:
	if not there: _hide(b.id)
	elif thorns.has(b.id): _grow(b.id)
## Canes come out of the banks: low first, then they arch.
static func _small(x: Transform3D, t: float) -> Transform3D: var k := smoothstep(0.0, 1.0, t / GROW); return x * Transform3D(Basis.IDENTITY.scaled(Vector3(lerpf(0.75, 1.0, k), maxf(0.02, k), lerpf(0.4, 1.0, k))), Vector3.ZERO)
func step(dt: float) -> void:
	_now += dt; for bid in _cut.keys(): if _now > _cut[bid]: _cut.erase(bid); _show(bid)
	for bid in _young.keys():
		_young[bid] += dt; if _row.has(bid): _write(bid)
		if _young[bid] >= GROW: _young.erase(bid)

# ---------------------------------------------------------------- what it does to a machine
## [what it says, whether that is a gift of living land], or [] where the land neither gives nor takes.
func _says(b: Factory.B) -> Array:
	var v := nat.at(b.center()); var g := NativeLand.green(v); var d := NativeLand.dry(v); var n := 0; var t := ""
	if b.kind == "shrine": n = Land.house(v); return ["%d of 10 pilgrims" % n, n == 10]
	if b.kind == "grower": n = roundi((1.0 - g) * 100.0) if g > 0.01 else 0; return ["grows %d%% slower" % n, false] if n else []
	if b.kind == "crafter": n = roundi((D.more * g + D.fast * w.mod("dry_gift") * d) * 100.0); t = "%d%% more" if g > 0.0 else "%d%% faster"
	elif b.type == "windtrap" or b.kind == "wind": n = roundi(D.lily * (g + d) * 100.0); t = "%d%% more" if g > 0.0 else "%d%% less"
	return [t % n, g > 0.0] if n else []
func of_machine(b: Factory.B) -> Control:
	var s := _says(b); if s.is_empty(): return null
	var r := UI.h(7); r.add_child(UI.Sprig.make(s[1])); r.add_child(UI.label(s[0], 16, UI.STAMP, "body", 600)); return r
func word(b: Factory.B) -> String: var s := [] if b.kind == "crafter" else _says(b); return s[0] if s else ""

# ---------------------------------------------------------------- the map
func map_side(v: VBoxContainer) -> void:
	var r := UI.h(8); legend = r; v.add_child(r); r.add_child(UI.label("Land", 13, UI.DIM)); r.add_child(UI.gap()); keys = UI.h(8); r.add_child(keys)
	for q in [["Alive", true], ["Withered", false]]: keys.add_child(UI.Ground.make(q[1])); keys.add_child(UI.label(q[0], 13, UI.DIM)); keys.add_child(UI.gap())
	_switch = UI.toggle(_lit, _turn); r.add_child(_switch)
## The same without a hand, for staged pictures.
func light(lit: bool) -> void:
	_turn(lit); if is_instance_valid(_switch): _switch.on = lit; _switch.k = float(lit); _switch.queue_redraw()
## Its layer and that of fertile land would hide each other: one at a time.
func _turn(lit: bool) -> void: _lit = lit; if lit: w.feature("fertile").light(false)
func on_map(m: Control, to_map: Callable, k: float) -> void:
	if _lit and _old: _picture()
	if _lit and _map: Chart.sheet(m, to_map, k, _map)
func _picture() -> void:
	_old = false; var px := nat.map_rgba(UI.GROWN, UI.STRAW); if px.is_empty(): return
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, px)
	if _map: _map.update(im)
	else: _map = ImageTexture.create_from_image(im)
