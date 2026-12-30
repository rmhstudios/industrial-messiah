class_name ImbueFx extends MultiMeshInstance3D
## What the imbuements look like: on the blade in somebody's hand, in what falls from it, and on whom it meets. Held and fed by the feature `arms`.
## One batch for everybody, made once. NativeImbue places the motes and writes the batch in one go, shaders/imbue.gdshader moves them.
## The pattern in the steel and the line along the edge are the weapon's own surface, shaders/imbued.gdshaderinc. Here is the light round the blade and what floats off it.

const HELD := 160; const LOOSE := 1024      ## places for glows and marks, and for what has left a blade
const FULL := 15.0                          ## metres up to which wisps are shown, beyond it only the glow
const BIG := {1: 0.054, 2: 0.054, 3: 0.046, 4: 0.054, 5: 0.046, 6: 0.057, 7: 0.057, 8: 0.049, 9: 0.049, 10: 0.054, 11: 0.049, 12: 0.061, 13: 0.054, 14: 0.24}   ## half as thick as a wisp is
const RATE := {1: 5.0, 2: 3.0, 3: 3.0, 4: 3.0, 5: 2.0, 6: 2.5, 7: 3.5, 8: 3.0, 9: 1.5, 10: 2.5, 11: 2.0, 12: 7.0}   ## how many leave a blade at rest each second. A swing sheds many more
## What a raider shows: bit of Arms.LIT, kind, wisps a second, how high they begin. The broken halo is one mark that stays over them.
const ILLS := [[Arms.BURNS, 12, 46.0, 0.95], [Arms.SLOWED, 2, 32.0, 0.45], [Arms.VENOM, 13, 28.0, 1.2], [Arms.GALLED, 7, 28.0, 1.6], [Arms.OUT, 14, 0.0, 2.2]]

var w: World
var lit := {}        ## id of a raider -> bits of Arms.LIT
var eyes: Array = [] ## ids that somebody's eye is on
var held := {}       ## id -> [figure, imbues, step it was last said in]
var nat := NativeImbue.new()   ## where every mote is born and rides: native/src/imbue.rs
var now := 0.0; var spent := 0   ## microseconds the last step took
var _n := 0; var _mat := ShaderMaterial.new(); var _land := false

func _init() -> void:
	_mat.shader = load("res://shaders/imbue.gdshader"); _mat.render_priority = 2
	var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = _mat
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = HELD + LOOSE
	multimesh = mm; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200))
	var big := PackedFloat32Array(); var rate := PackedFloat32Array(); big.resize(16); rate.resize(16)
	for k: int in BIG: big[k] = BIG[k]
	for k: int in RATE: rate[k] = RATE[k]
	var ills := PackedVector4Array(); for i: Array in ILLS: ills.append(Vector4(i[0], i[1], i[2], i[3]))
	nat.setup(mm.get_rid(), HELD, LOOSE, FULL, big, rate, ills)
static func _num(id: String) -> int: return Data.IMBUE[id].num
## q: [tier, what is set into it], as a row of the part `arms` has it. -> what acts in this weapon: what sits in the places its tier has, and the coal of the flaming sword.
static func acting(weapon: String, q: Array) -> Array:
	var l: Array = q[1].slice(0, Arms.places(q[0])).filter(func(i): return i != "")
	if weapon == "sword" and q[0] >= 5 and not "coal" in l: l.append("coal")
	return l
## What the surface of the weapon is told: the first is the pattern in it, the second the line along its edge.
static func pair(acts: Array) -> Vector2i: return Vector2i(_num(acts[0]) if acts else 0, _num(acts[1]) if acts.size() > 1 else 0)

## Somebody holds this weapon this frame. Called again each frame for as long as they do.
func hold(id: int, fig: int, imbues: Array) -> void:
	if imbues: held[id] = [fig, imbues.map(_num), _n]
	else: held.erase(id)
## -> [guard, tip] of their blade in the world, empty without one.
func _edge(id: int) -> PackedVector3Array:
	if not held.has(id): return PackedVector3Array()
	return w.figs.nat.edge(held[id][0])
func mote(kind: int, at: Vector3, vel: Vector3, life: float, size := 0.0) -> void: nat.mote(kind, at, vel, life, size)
func bolt(a: Vector3, b: Vector3, life := 0.28, width := 0.22) -> void: nat.bolt(a, b, life, width)

# ---------------------------------------------------------------- every frame
## Only who and where is gathered here; every mote is placed in one go on the other side.
func step(dt: float) -> void:
	var t0 := Time.get_ticks_usec(); now += dt; _n += 1; _mat.set_shader_parameter("now", now)
	if not _land and w.terrain: _land = true; nat.walk_on(w.terrain.nat)
	var who := PackedInt32Array(); var edges := PackedVector3Array()
	for id: int in held.keys():
		var h: Array = held[id]
		if _n - h[2] > 2: held.erase(id); continue
		var e: PackedVector3Array = w.figs.nat.blade(h[0]); if e.size() < 3: continue
		var l: Array = h[1]; who.append(id); who.append(l[0]); who.append(l[1] if l.size() > 1 else 0); edges.append_array(e)
	var view: Dictionary = w.ents.view; var foes := PackedVector4Array(); var on := PackedVector2Array()
	for id: int in lit:
		var e: Variant = view.get(id); if e: foes.append(Vector4(e.pos.x, e.pos.y, lit[id], id))
	for id: int in eyes:
		var e: Variant = view.get(id); if e: on.append(e.pos)
	nat.step(now, dt, w.cam_pos(), clampf(Settings.v.particles, 0.0, 1.5), who, edges, foes, on)
	spent = Time.get_ticks_usec() - t0
# ---------------------------------------------------------------- what happens once
## Their blade has met somebody: a burst of what is in it, at the tip.
func struck(id: int) -> void:
	var e := _edge(id); if e.size() < 2 or Settings.v.particles < 0.05: return
	for kind: int in held[id][1]:
		nat.burst(kind, e[0].lerp(e[1], 0.85), ceili(14 * minf(Settings.v.particles, 1.0)))
		if kind == 3: for i in 3: bolt(e[1], e[1] + Vector3(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8), randf_range(-0.8, 0.8)), 0.18, 0.12)
## The fourth blow leaps from one to another.
func leap(a: Vector3, b: Vector3) -> void:
	bolt(a, b, 0.4, 0.34); bolt(a, b, 0.3, 0.2)
	for i in 8: mote(3, b, Vector3(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)), 0.4, 0.05)
## Almond blossom goes out from whoever turned a blow aside, as far as it heals.
func blossom(at: Vector3) -> void:
	for i in 36:
		var an := i * TAU / 36.0; var out := Vector3(cos(an), 0, sin(an))
		mote(6, at + out * 0.6 + Vector3(0, 0.5 + (i % 3) * 0.3, 0), out * float(Data.ARMS.blossom) * 1.1, 0.95, 0.10)
