class_name RTEffect
extends CompositorEffect
## The GPU half: one TLAS rebuild, one trace dispatch, temporal filter, wavelet blur, composite.

var rd: RenderingDevice; var level := 1; var half := true; var cells := {}; var order: Array = []; var fresh := {}   ## cells: name -> instances. fresh: name -> [[mesh, transform], ...] waiting to replace them
var reset := true; var static_dirty := true; var mats: Array = []; var first := {}; var geos := {}; var _dy: Array = []; var _sky := {}; var mx := Mutex.new(); var ready := false; var failed := ""
var pos_b := PackedByteArray(); var nrm_b := PackedByteArray(); var idx_b := PackedByteArray(); var blas := {}; var tlas: RID; var pipe: RID; var sbt: RID; var hr := 0; var sh := {}; var cp := {}; var bufs := {}; var tex := {}; var size := Vector2i.ZERO; var frame := 0; var flip := 0; var prev := Transform3D.IDENTITY; var samp: RID; var near: RID; var inst: Array[RDAccelerationStructureInstance] = []; var n_static := 0; var near_far := Vector2(0.08, 4200.0)
func _init() -> void: effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_OPAQUE; needs_normal_roughness = true; access_resolved_color = true; access_resolved_depth = true

## parts: [positions, normals, indices, albedo, roughness, emission, metallic, kind]
func add_mesh(name: String, parts: Array) -> void:
	first[name] = mats.size(); var g := []
	for p in parts:
		var base := pos_b.size() / 12; g.append([pos_b.size() / 12, p[0].size() / 12, idx_b.size() / 4, p[2].size() / 4]); mats.append([p[3], p[4], p[5], p[6], p[7], 0, idx_b.size() / 4]); pos_b.append_array(p[0]); nrm_b.append_array(p[1]); idx_b.append_array(NativeTerrain.rebase(p[2], base))
	geos[name] = g
## new_cells: scenery that changed since the last call. names: which cells to trace now, or null for the same as before.
func submit(new_cells: Dictionary, names: Variant, d: Array, sky: SkyView) -> void:
	mx.lock(); fresh.merge(new_cells, true); _dy = d; if names != null: order = names; static_dirty = true
	if not new_cells.is_empty(): static_dirty = true
	var e := sky.env; var hz := sky.hz_c.srgb_to_linear(); var zn := sky.zn_c.srgb_to_linear(); var k: float = e.ambient_light_energy * e.background_energy_multiplier; var f := e.fog_light_color.srgb_to_linear(); var sc := sky.sun.light_color.srgb_to_linear() * sky.sun.light_energy
	_sky = {sun = sky.sun.global_basis.z, col = sc, hz = hz * k, zn = zn * k, fog = Color(f.r * e.fog_light_energy, f.g * e.fog_light_energy, f.b * e.fog_light_energy, e.fog_density)}; mx.unlock()

func _u(t: int, b: int, r: RID, s := RID()) -> RDUniform:
	var x := RDUniform.new(); x.uniform_type = t; x.binding = b; if s.is_valid(): x.add_id(s)
	x.add_id(r); return x
func _src(n: String) -> String: return FileAccess.get_file_as_string("res://scripts/rt/%s.txt" % n)
func _setup() -> void:
	ready = true; rd = RenderingServer.get_rendering_device(); var B := RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT | RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT; var hd := "#version 460\n#extension GL_EXT_ray_tracing : require\n" + _src("common"); var src := RDShaderSource.new(); src.source_raygen = hd + _src("raygen"); src.source_miss = hd + _src("miss"); src.source_closest_hit = hd + _src("hit")
	var sp := rd.shader_compile_spirv_from_source(src); failed = sp.compile_error_raygen + sp.compile_error_miss + sp.compile_error_closest_hit; if failed != "": push_error("RT shader: " + failed); return
	sh.trace = rd.shader_create_from_spirv(sp); var ps := RDPipelineShader.new(); ps.shader = sh.trace; var hg := RDHitGroup.new(); hg.closest_hit_shader = ps; pipe = rd.raytracing_pipeline_create([ps], [ps], [hg], 1); sbt = rd.hit_sbt_create(pipe, 1); hr = rd.hit_sbt_range_alloc(sbt, 1); rd.hit_sbt_range_update(sbt, hr, 0, [0])
	for n in ["temporal", "blur", "composite"]:
		var c := RDShaderSource.new(); c.source_compute = "#version 460\n" + _src("common") + _src(n); var q := rd.shader_compile_spirv_from_source(c); if q.compile_error_compute != "": failed = q.compile_error_compute; push_error("RT %s: %s" % [n, failed]); return
		sh[n] = rd.shader_create_from_spirv(q); cp[n] = rd.compute_pipeline_create(sh[n])
	bufs.v = rd.vertex_buffer_create(pos_b.size(), pos_b, B); bufs.i = rd.index_buffer_create(idx_b.size() / 4, RenderingDevice.INDEX_BUFFER_FORMAT_UINT32, idx_b, false, B); bufs.n = rd.storage_buffer_create(nrm_b.size(), nrm_b); bufs.ix = rd.storage_buffer_create(idx_b.size(), idx_b); bufs.cfg = rd.storage_buffer_create(256); var total := pos_b.size() / 12
	var m := StreamPeerBuffer.new()
	for x in mats:
		for f in [x[0].r, x[0].g, x[0].b, x[1], x[2].r, x[2].g, x[2].b, x[3]]: m.put_float(f)
		m.put_u32(x[5]); m.put_u32(x[6]); m.put_u32(x[4]); m.put_u32(0)
	bufs.m = rd.storage_buffer_create(m.data_array.size(), m.data_array)
	for k in geos:
		var L: Array[RDAccelerationStructureGeometry] = []
		for g in geos[k]: var a := RDAccelerationStructureGeometry.new(); a.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT; a.vertex_buffer = bufs.v; a.vertex_stride = 12; a.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT; a.vertex_count = total; a.index_buffer = bufs.i; a.index_offset = g[2] * 4; a.index_count = g[3]; L.append(a)
		blas[k] = rd.blas_create(L, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT); rd.blas_build(blas[k])
	tlas = rd.tlas_create(RayTracing.MAX + 600, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT); var s := RDSamplerState.new(); s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; samp = rd.sampler_create(s); near = rd.sampler_create(RDSamplerState.new()); pos_b.clear(); nrm_b.clear(); idx_b.clear()
func _inst(e: Array) -> RDAccelerationStructureInstance: var n := RDAccelerationStructureInstance.new(); var key: String = e[0]; n.blas = blas[key]; n.transform = e[1]; n.id = first[key]; n.mask = 2 if key == "terrain" else 1; n.hit_sbt_range = hr; n.flags = RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FACING_CULL_DISABLE_BIT; return n
func _textures(s: Vector2i) -> void:
	for t in tex.values(): rd.free_rid(t)
	tex.clear(); size = s; reset = true; var f := RDTextureFormat.new(); f.width = s.x; f.height = s.y; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	for n in ["irr", "ref", "i0", "i1", "r0", "r1", "b0", "b1", "g0", "g1"]: f.format = RenderingDevice.DATA_FORMAT_R32G32_UINT if n[0] == "g" else RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; tex[n] = rd.texture_create(f, RDTextureView.new())

func _render_callback(_t: int, data: RenderData) -> void:
	if _dy.is_empty() or failed != "": return
	if not ready: _setup()
	if failed != "": return
	var rb: RenderSceneBuffersRD = data.get_render_scene_buffers(); var sd := data.get_render_scene_data(); var s := rb.get_internal_size(); if s.x < 8 or not rb.has_texture("forward_clustered", "normal_roughness"): return
	if s != size: _textures(s)
	if frame == 0 and OS.has_environment("RT_DEBUG"): print("RT projection ", sd.get_cam_projection(), " near/far ", sd.get_cam_projection().get_z_near(), " ", sd.get_cam_projection().get_z_far())
	mx.lock(); var dy := _dy; var k := _sky; var again := static_dirty; static_dirty = false; var new_cells := fresh; if again: fresh = {}
	var names := order; mx.unlock()
	if again:
		for c in new_cells:
			var L: Array[RDAccelerationStructureInstance] = []; for e in new_cells[c]: if blas.has(e[0]): L.append(_inst(e))
			cells[c] = L
		inst.clear(); for c in names: if cells.has(c) and inst.size() + cells[c].size() <= RayTracing.MAX: inst.append_array(cells[c])   # nearest first
		n_static = inst.size()
	inst.resize(n_static); for e in dy: if blas.has(e[0]) and inst.size() < RayTracing.MAX + 590: inst.append(_inst(e))
	rd.tlas_build(tlas, inst); frame += 1; flip = 1 - flip; var cam := sd.get_cam_transform(); var pj := sd.get_cam_projection(); var pv := prev.affine_inverse(); prev = cam; var f := PackedFloat32Array()
	for t: Transform3D in [cam, pv]:
		for c in [t.basis.x, t.basis.y, t.basis.z]: f.append_array([c.x, c.y, c.z, 0.0])
		f.append_array([t.origin.x, t.origin.y, t.origin.z, 1.0])
	f.append_array([pj.x.x, absf(pj.y.y), near_far.x, near_far.y, s.x, s.y, 1.0 / s.x, 1.0 / s.y, k.sun.x, k.sun.y, k.sun.z, 0.011, k.col.r, k.col.g, k.col.b, 1.0 if half else 0.0, k.zn.r, k.zn.g, k.zn.b, 0, k.hz.r, k.hz.g, k.hz.b, 0, k.fog.r, k.fog.g, k.fog.b, k.fog.a, level, frame % 65536, 1.0 if reset else 0.0, 28.0]); reset = false; var fb := f.to_byte_array(); rd.buffer_update(bufs.cfg, 0, fb.size(), fb)
	var SB := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; var IM := RenderingDevice.UNIFORM_TYPE_IMAGE; var TX := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; var dep := rb.get_depth_layer(0); var nor := rb.get_texture("forward_clustered", "normal_roughness"); var cfg := _u(SB, 15, bufs.cfg); var cs := UniformSetCacheRD
	var us := cs.get_cache(sh.trace, 0, [_u(RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE, 0, tlas), _u(IM, 1, tex.irr), _u(IM, 2, tex.ref), _u(SB, 3, bufs.n), _u(SB, 4, bufs.ix), _u(SB, 5, bufs.m), _u(TX, 6, dep, near), _u(TX, 7, nor, near), cfg]); var L := rd.raytracing_list_begin(); rd.raytracing_list_bind_raytracing_pipeline(L, pipe); rd.raytracing_list_bind_uniform_set(L, us, 0); rd.raytracing_list_trace_rays(L, 0, sbt, (s.x + 1) / 2 if half else s.x, s.y, 1); rd.raytracing_list_end()
	var o := str(flip); var h := str(1 - flip); _run("temporal", [_u(TX, 0, tex.irr, near), _u(TX, 1, tex.ref, near), _u(TX, 2, tex["i" + h], samp), _u(TX, 3, tex["r" + h], samp), _u(TX, 4, tex["g" + h], near), _u(TX, 5, dep, near), _u(IM, 6, tex["i" + o]), _u(IM, 7, tex["r" + o]), _u(IM, 8, tex["g" + o]), _u(TX, 9, nor, near), cfg])
	var a: RID = tex["i" + o]; for i in (3 if level == 1 else 4): var b: RID = tex.b0 if i % 2 == 0 else tex.b1; _run("blur", [_u(TX, 0, a, near), _u(TX, 1, tex["g" + o], near), _u(IM, 3, b), cfg], PackedInt32Array([1 << i, 0, 0, 0]).to_byte_array()); a = b
	_run("composite", [_u(IM, 0, rb.get_color_layer(0)), _u(TX, 1, a, near), _u(TX, 2, tex["r" + o], near), _u(TX, 3, tex["g" + o], near), cfg])
func _run(n: String, u: Array, pc := PackedByteArray()) -> void:
	var us := UniformSetCacheRD.get_cache(sh[n], 0, u); var L := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(L, cp[n]); rd.compute_list_bind_uniform_set(L, us, 0); if pc: rd.compute_list_set_push_constant(L, pc, pc.size())
	rd.compute_list_dispatch(L, (size.x + 7) / 8, (size.y + 7) / 8, 1); rd.compute_list_end()
func release() -> void:
	if rd == null: return
	for x in tex.values() + [tlas] + blas.values() + [sbt, pipe] + cp.values() + sh.values() + bufs.values() + [samp, near]: if x is RID and x.is_valid(): rd.free_rid(x)
	tex.clear(); blas.clear(); failed = "released"
