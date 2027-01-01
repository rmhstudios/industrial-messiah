class_name Pool
extends RefCounted
## Living water round the viewer: tells the solver who stands or strikes in it, hands its picture to the shaders, and shows and plays what splashes. See native/src/water.rs.

const REACH := 19.0   ## metres from the viewer within which limbs count
const HULLS := {harvester = 2.4, worm = 3.0, boat = 0.7}   ## how thick what drives or swims is where it meets the water
var w; var nat := NativeWater.new(); var tex: ImageTexture; var _built := -1; var _was := PackedFloat32Array()   ## the limbs of the picture before

func _init(world) -> void:
	w = world; var n := NativeWater.size(); tex = ImageTexture.create_from_image(Image.create_empty(n, n, false, Image.FORMAT_RGBAH)); RenderingServer.global_shader_parameter_set("pool_t", tex); RenderingServer.global_shader_parameter_set("pool_w", Vector4.ZERO); w.builds.belt_view.float_on(nat)
## The land or its rivers have changed.
func anew() -> void: _built = -1
func update(dt: float, eye: Vector3) -> void:
	var c: Camera3D = w.get_viewport().get_camera_3d(); var f := -c.global_basis.z if c else Vector3.FORWARD; var mid := eye + Vector3(f.x, 0, f.z) * 7.0
	var a: PackedFloat32Array = w.figs.nat.limbs(mid, REACH); var k := 1 << 20
	for id in w.ents.view: var e: Dictionary = w.ents.view[id]; var r: float = HULLS.get(e.kind, 0.0); if r > 0.0 and absf(e.pos.x - mid.x) < 24.0 and absf(e.pos.y - mid.z) < 24.0: a.append_array([k + (int(id) % 4096) * 8192, e.pos.x, w.garden.level if e.kind == "boat" else w.terrain.height(e.pos.x, e.pos.y) + r * 0.5, e.pos.y, r])
	var now: int = w.builds.changes; var out := nat.step(dt, mid, a, w.terrain.nat, w.garden.nat, w.builds.belt_view, now != _built); _built = now
	var b := nat.picture(); if not b.is_empty(): var n := NativeWater.size(); tex.update(Image.create_from_data(n, n, false, Image.FORMAT_RGBAH, b))
	RenderingServer.global_shader_parameter_set("pool_w", nat.window())
	for i in range(0, out.size(), 4):
		var p := Vector3(out[i], out[i + 1], out[i + 2]); var s := out[i + 3]; if s < 0.0: w.fx.burst("drip", p); continue
		w.fx.burst("splash" if s > 0.35 else "spray", p); if s > 0.35: Sfx.play("splash", p, 0.03 + s * 0.03 if _wades(a, p, dt) else minf(0.25 + s * 0.5, 0.8))
	_was = a
## Somebody only walks there, legs and swinging hands? Then it is heard as softly as a step on land. Whoever jumps or falls in is loud: the chest comes down too.
func _wades(a: PackedFloat32Array, p: Vector3, dt: float) -> bool:
	for i in range(0, a.size(), 5): if a[i + 1] == p.x and a[i + 3] == p.z:   # the solver answers with the very place it was given
		var k := int(a[i]); if k >= 1 << 20 or k % 16 > 7: return false   # a hull or a blade
		var chest := i + (4 - k % 16) * 5; for j in range(0, _was.size(), 5): if _was[j] == a[chest]: return _was[j + 2] - a[chest + 2] < 4.0 * dt
		return true
	return false
## Metres of water over the ground there, streams included.
func deep(p: Vector3) -> float: var q := nat.deep(p); return maxf(0.0, q.y - p.y) if q.x > 0.0 else 0.0
