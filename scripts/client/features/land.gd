extends Feature
## Living and withered land as the host knows it: how much life is left where, and over which streams a thorn grew. The garden goes
## after it, machines, the map and thorns show it. The rules are in scripts/sim/parts/land.gd, the numbers are `Data.LAND`.

const D := Data.LAND; const MOST := 512     ## thorns that can be shown
const GROW := 6.0; const YOUNG := 8         ## seconds a new thorn takes, and how many grow at once. More stand at once
const TRUST := 3.0        ## seconds a thorn you cleared stays away without a word from the host
var nat := NativeLand.new()
var thorns := {}          ## stream id -> true, by the host
var _cut := {}            ## thorns you cleared -> until when the host may not know of it yet
var _young := {}          ## id -> age
var _row := {}            ## id -> [its place in the MultiMesh, how it stands]
var _mm: MultiMeshInstance3D; var _now := 0.0; var _redo := false; var _built := 0
static var _lit := false  ## the map shows the land
var _map: ImageTexture; var _old := true; var _switch: UI.Switch

func _ready() -> void: _mm = Mats.multi(Mats.model("thorn")[0].mesh, MOST); add_child(_mm)
func warm(stand: Node3D) -> void:
	var m := Mats.multi(_mm.multimesh.mesh, 1); m.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.05), Vector3.ZERO)); m.multimesh.visible_instance_count = 1; stand.add_child(m); _picture()

func hello(d: Dictionary) -> void:
	if d.has("life"): nat.fill(d.life.decompress(65536, FileAccess.COMPRESSION_ZSTD))
	thorns.clear(); _cut.clear(); _young.clear(); for id in d.get("thorns", []): thorns[id] = true
	_old = true; _redo = true; w.garden.follow(nat, true)
func on(m: String, d: Variant) -> bool:
	match m:
		"land": nat.apply(d[0]); _old = true
		"thorns":
			for id in d[0]:
				if not thorns.has(id) and not _cut.has(id) and _young.size() < YOUNG: _young[id] = 0.0
				thorns[id] = true
			for id in d[1]: thorns.erase(id); _cut.erase(id); _young.erase(id)
			_redo = true
		_: return false
	return true

# ---------------------------------------------------------------- thorns
## Does a thorn stand over that stream, as far as you can see?
func stands(id: int) -> bool: return thorns.has(id) and not _cut.has(id) and w.fac.all.has(id)
func blow(at: Vector3, way: Vector3, most: int) -> void:
	if thorns.is_empty(): return
	var ids := Land.reach(thorns.keys().filter(stands).map(func(id): return [id, w.fac.all[id].center()]), Vector2(at.x, at.z), Vector2(way.x, way.z).normalized(), most); if ids.is_empty(): return
	for id in ids: var o: Vector3 = _place(id).origin + Vector3.UP * 0.4; _cut[id] = _now + TRUST; _young.erase(id); w.fx.burst("step", o); Sfx.play("thorn", o)
	_redo = true; Pad.buzz(0.35, 0.1, 0.08); Net.send("thorns", [ids])
## Over its stream, one way round or the other, no two alike.
func _place(id: int) -> Transform3D:
	var b: Factory.B = w.fac.all[id]; var x: Transform3D = b.data.xf if b.data.has("xf") else w.builds.transform_of(b); var h := hash(id)
	return x * Transform3D(Basis(Vector3.UP, (h & 1) * PI + ((h >> 1 & 255) / 255.0 - 0.5) * 0.24).scaled(Vector3.ONE * lerpf(0.85, 1.15, (h >> 9 & 255) / 255.0)), Vector3.ZERO)
func _stand() -> void:
	_redo = false; _row.clear(); var n := 0
	for id in thorns:
		if n >= MOST: break
		if stands(id): var x := _place(id); _row[id] = [n, x]; _mm.multimesh.set_instance_transform(n, x if not _young.has(id) else _small(x, _young[id])); n += 1
	_mm.multimesh.visible_instance_count = n
## Canes come out of the banks: low first, then they arch.
static func _small(x: Transform3D, t: float) -> Transform3D: var k := smoothstep(0.0, 1.0, t / GROW); return x * Transform3D(Basis.IDENTITY.scaled(Vector3(lerpf(0.75, 1.0, k), maxf(0.02, k), lerpf(0.4, 1.0, k))), Vector3.ZERO)
func step(dt: float) -> void:
	_now += dt; if thorns.is_empty() and not _redo: return
	for id in _cut.keys(): if _now > _cut[id]: _cut.erase(id); _redo = true
	if _built != w.fac.all.size(): _built = w.fac.all.size(); if not w.fac.all.has_all(_row.keys()): _redo = true   # a stream may be gone before the host says so of its thorn
	for id in _young.keys():
		_young[id] += dt; if _row.has(id) and not _redo: _mm.multimesh.set_instance_transform(_row[id][0], _small(_row[id][1], _young[id]))
		if _young[id] >= GROW: _young.erase(id)
	if _redo: _stand()

# ---------------------------------------------------------------- what it does to a machine
## [what it says, whether that is a gift of living land], or [] where the land neither gives nor takes.
func _says(b: Factory.B) -> Array:
	var v := nat.at(b.center()); var g := NativeLand.green(v); var d := NativeLand.dry(v); var n := 0; var t := ""
	if b.kind == "shrine": n = Land.house(v); return ["%d of 10 pilgrims" % n, n == 10]
	if b.kind == "crafter": n = roundi((D.more * g + D.fast * w.mod("dry_gift") * d) * 100.0); t = "%d %% more" if g > 0.0 else "%d %% faster"
	elif b.type == "windtrap" or b.kind == "wind": n = roundi(D.lily * (g + d) * 100.0); t = "%d %% more" if g > 0.0 else "%d %% less"
	return [t % n, g > 0.0] if n else []
func of_machine(b: Factory.B) -> Control:
	var s := _says(b); if s.is_empty(): return null
	var r := UI.h(7); r.add_child(UI.Sprig.make(s[1])); r.add_child(UI.label(s[0], 16, UI.STAMP, "body", 600)); return r
func word(b: Factory.B) -> String: var s := [] if b.kind == "crafter" else _says(b); return s[0] if s else ""

# ---------------------------------------------------------------- the map
func map_side(v: VBoxContainer) -> void:
	var r := UI.h(8); r.add_child(UI.label("Land", 13, UI.DIM)); r.add_child(UI.gap()); _switch = UI.toggle(_lit, func(on: bool): _lit = on); r.add_child(_switch); v.add_child(r)
## The same without a hand, for staged pictures.
func light(on: bool) -> void: _lit = on; _switch.on = on; _switch.k = float(on); _switch.queue_redraw()
func on_map(m: Control, to_map: Callable, k: float) -> void:
	if _lit and _old: _picture()
	if _lit and _map: m.draw_texture_rect(_map, Rect2(to_map.call(Vector2(-1024, -1024)), Vector2.ONE * 2048.0 * k), false)
func _picture() -> void:
	_old = false; var px := nat.map_rgba(UI.GOOD.lightened(0.35), UI.RUST); if px.is_empty(): return
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, px)
	if _map: _map.update(im)
	else: _map = ImageTexture.create_from_image(im)
