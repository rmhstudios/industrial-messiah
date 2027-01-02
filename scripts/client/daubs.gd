class_name Daubs
extends CompositorEffect
## Keeps every dab of the paint texture `Screen` on its place in the world, see shaders/daubs.glsl. Sits on the camera that is painted, runs once the world is drawn and
## before the painter reads `tex`. One layer for each size of dab.

const SIZE := [0.030, 0.0135]   ## in screen heights, as in post.gdshader
var tex: Array[Texture2DRD] = [Texture2DRD.new(), Texture2DRD.new()]
var drift := Vector2.ZERO; var clip := Vector2(0.08, 4200.0); var layers := 2   ## what World.drift says: how far the view has turned, near and far, how many layers are painted
var again := false   ## it rested, so what it saw last is no picture to go on from
var _sh := RID(); var _pipe := RID(); var _near := RID(); var _l := [{}, {}]; var _was := PackedFloat32Array(); var _t := 0; var _n := 0; var _eye := Vector3.ZERO
func _init() -> void: effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT; needs_motion_vectors = true; access_resolved_depth = true
## Has it laid out anything yet? Until then the painter keeps to a grid.
func ready() -> bool: return tex[0].texture_rd_rid.is_valid() and (layers < 2 or tex[1].texture_rd_rid.is_valid())
func _render_callback(_ty: int, data: RenderData) -> void:
	var rd := RenderingServer.get_rendering_device(); var rb: RenderSceneBuffersRD = data.get_render_scene_buffers(); var sd := data.get_render_scene_data(); if rd == null or rb == null or sd == null: return
	var dep := rb.get_depth_layer(0); var mot := rb.get_velocity_texture(); if not dep.is_valid() or not mot.is_valid(): return
	if not _pipe.is_valid(): _sh = rd.shader_create_from_spirv((load("res://shaders/daubs.glsl") as RDShaderFile).get_spirv()); _pipe = rd.compute_pipeline_create(_sh); _near = rd.sampler_create(RDSamplerState.new())
	var c := sd.get_cam_transform(); var pr := sd.get_cam_projection(); var z := rb.get_target_size(); var asp := float(z.x) / maxf(z.y, 1.0); var b := c.basis; var o := c.origin
	var cam := PackedFloat32Array([b.x.x, b.x.y, b.x.z, absf(1.0 / pr.x.x), b.y.x, b.y.y, b.y.z, absf(1.0 / pr.y.y), b.z.x, b.z.y, b.z.z, clip.x, o.x, o.y, o.z, 1.0 / clip.y])
	var now := Time.get_ticks_usec(); var dt := clampf((now - _t) * 1e-6, 0.0, 0.1); _t = now; var cut := again or _was.is_empty() or o.distance_to(_eye) > 12.0; if cut: _was = cam; again = false
	_n = (_n + 1) % 4096; _eye = o
	for k in layers:
		var s: float = SIZE[k]; var g := Vector2i(ceili(asp / s) + 3, ceili(1.0 / s) + 3); var l: Dictionary = _l[k]; var new: bool = l.get("grid") != g; if new: _make(rd, k, g); l = _l[k]
		var n := g.x * g.y; var off := drift / s; rd.buffer_clear(l.c, 0, n * 8)
		var head := cam + _was + PackedFloat32Array([g.x, g.y, s, asp, off.x - floorf(off.x), off.y - floorf(off.y), 1.0 if cut or new else dt, _n]); rd.buffer_update(l.p, 0, head.size() * 4, head.to_byte_array()); var u := UniformSetCacheRD.get_cache(_sh, 0, [_u(0, [_near, dep]), _u(1, [_near, mot]), _u(2, [l.a], RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER), _u(3, [l.b], RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER), _u(4, [l.c], RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER), _u(5, [l.t], RenderingDevice.UNIFORM_TYPE_IMAGE), _u(6, [l.p], RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER)])
		var q := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(q, _pipe); rd.compute_list_bind_uniform_set(q, u, 0)
		for i in 3:
			@warning_ignore("integer_division")
			var push := PackedInt32Array([i, 0, 0, 0]).to_byte_array(); rd.compute_list_set_push_constant(q, push, push.size()); rd.compute_list_dispatch(q, (n * (1 if i == 2 else 2) + 63) / 64, 1, 1); rd.compute_list_add_barrier(q)
		rd.compute_list_end()
	_was = cam
func _u(b: int, r: Array, t := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE) -> RDUniform:
	var x := RDUniform.new(); x.binding = b; x.uniform_type = t; for i in r: x.add_id(i)
	return x
func _make(rd: RenderingDevice, k: int, g: Vector2i) -> void:
	var was: Dictionary = _l[k]; var n := g.x * g.y; var f := RDTextureFormat.new(); f.width = g.x * 2; f.height = g.y; f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	var none := PackedByteArray(); none.resize(n * 64); var l := {grid = g, a = rd.storage_buffer_create(n * 64, none), b = rd.storage_buffer_create(n * 64, none), c = rd.storage_buffer_create(n * 8), p = rd.uniform_buffer_create(160), t = rd.texture_create(f, RDTextureView.new())}
	_l[k] = l; tex[k].texture_rd_rid = l.t; for i in ["a", "b", "c", "p", "t"]: if was.has(i): rd.free_rid(was[i])
## On the render thread, once nothing is painted with it any more.
func release() -> void:
	var rd := RenderingServer.get_rendering_device(); if rd == null: return
	for l: Dictionary in _l: for i in ["a", "b", "c", "p", "t"]: if l.has(i): rd.free_rid(l[i])
	for r in [_pipe, _sh, _near]: if r.is_valid(): rd.free_rid(r)
	_l = [{}, {}]; _pipe = RID(); _sh = RID(); _near = RID(); _was = PackedFloat32Array()
