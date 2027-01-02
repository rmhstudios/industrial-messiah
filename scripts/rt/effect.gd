class_name RTEffect
extends CompositorEffect
## The GPU half: one TLAS rebuild, one trace dispatch, temporal filter, wavelet blur, composite.
## On a Mac the first two happen in MacRays, one frame late. See "On a Mac" in docs/rendering/ray-tracing.md.

var layer := {"terrain": 2, "person/": 4}   ## what turns or sways is 8, beasts are 16, the rest is 1. See raygen.txt
var sea := -INF   ## how high the flood stands
var rd: RenderingDevice; var level := 1; var half := true; var cells := {}; var order: Array = []; var fresh := {}   ## cells: name -> instances. fresh: name -> [[mesh, transform], ...] waiting to replace them
var reset := true; var static_dirty := true; var mats: Array = []; var first := {}; var geos := {}; var _dy: Array = []; var _sky := {}; var mx := Mutex.new(); var ready := false; var failed := ""
var pos_b := PackedByteArray(); var nrm_b := PackedByteArray(); var idx_b := PackedByteArray(); var blas := {}; var tlas: RID; var pipe: RID; var sbt: RID; var hr := 0; var sh := {}; var cp := {}; var bufs := {}; var tex := {}; var size := Vector2i.ZERO; var frame := 0; var flip := 0; var prev := Transform3D.IDENTITY; var samp: RID; var near: RID; var inst: Array[RDAccelerationStructureInstance] = []; var n_static := 0; var near_far := Vector2(0.08, 4200.0)
var mac: MacRays; var late := false; var held := {}; var which := {}   ## late: the light comes from last frame's picture. held: all that MacRays needs to trace it. which: mesh -> its number there
func _init() -> void: effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_OPAQUE; needs_normal_roughness = true; access_resolved_color = true; access_resolved_depth = true

## Another colour for the ground, the first material. On a Mac what was loaded stays.
func ground(c: Color) -> void:
	if mats.is_empty(): return
	mats[0][0] = c
	if ready and mac == null and bufs.has("m"): var b := PackedFloat32Array([c.r, c.g, c.b]).to_byte_array(); RenderingServer.call_on_render_thread(func(): rd.buffer_update(bufs.m, 0, b.size(), b))
## parts: [positions, normals, indices, albedo, roughness, emission, metallic, kind]
func add_mesh(name: String, parts: Array) -> void:
	first[name] = mats.size(); var g := []
	for p in parts:
		@warning_ignore("integer_division")
		var base := pos_b.size() / 12; g.append([pos_b.size() / 12, p[0].size() / 12, idx_b.size() / 4, p[2].size() / 4]); mats.append([p[3], p[4], p[5], p[6], p[7], 0, idx_b.size() / 4]); pos_b.append_array(p[0]); nrm_b.append_array(p[1]); idx_b.append_array(NativeTerrain.rebase(p[2], base))
	geos[name] = g
## new_cells: scenery that changed since the last call. names: which cells to trace now, or null for the same as before.
func submit(new_cells: Dictionary, names: Variant, d: Array, sky: SkyView) -> void:
	mx.lock(); fresh.merge(new_cells, true); _dy = d; if names != null: order = names; static_dirty = true
	if not new_cells.is_empty(): static_dirty = true
	var e := sky.env; var hz := sky.hz_c.srgb_to_linear(); var zn := sky.zn_c.srgb_to_linear(); var k: float = e.ambient_light_energy * e.background_energy_multiplier; var f := e.fog_light_color.srgb_to_linear(); var sc := sky.sun.light_color.srgb_to_linear() * sky.sun.light_energy
	_sky = {sun = sky.sun.global_basis.z, col = Color(sc.r * 0.77, sc.g * 0.91, sc.b * 1.16),   # as bright and as cool as the picture without rays
		 hz = hz * k * 1.40, zn = zn * k * 1.6, fog = Color(f.r * e.fog_light_energy, f.g * e.fog_light_energy, f.b * e.fog_light_energy, e.fog_density * 2.6)}; mx.unlock()

func _u(t: int, b: int, r: RID, s := RID()) -> RDUniform:
	var x := RDUniform.new(); x.uniform_type = t as RenderingDevice.UniformType; x.binding = b; if s.is_valid(): x.add_id(s)
	x.add_id(r); return x
func _src(n: String) -> String: return FileAccess.get_file_as_string("res://scripts/rt/%s.txt" % n)
func _setup() -> void:
	ready = true; rd = RenderingServer.get_rendering_device(); late = RT.on_mac() or OS.has_environment("RT_LATE"); var hc := "#version 460\n" + ("#define LATE\n" if late else "") + _src("common")
	for n in ["temporal", "blur", "composite"]:
		var c := RDShaderSource.new(); c.source_compute = hc + _src(n); var q := rd.shader_compile_spirv_from_source(c); if q.compile_error_compute != "": failed = q.compile_error_compute; push_error("RT %s: %s" % [n, failed]); return
		sh[n] = rd.shader_create_from_spirv(q); cp[n] = rd.compute_pipeline_create(sh[n])
	bufs.cfg = rd.storage_buffer_create(256); var s := RDSamplerState.new(); s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; samp = rd.sampler_create(s); near = rd.sampler_create(RDSamplerState.new())
	var m := StreamPeerBuffer.new()
	for x in mats:
		for f in [x[0].r, x[0].g, x[0].b, x[1], x[2].r, x[2].g, x[2].b, x[3]]: m.put_float(f)
		m.put_u32(x[5]); m.put_u32(x[6]); m.put_u32(x[4]); m.put_u32(0)
	if RT.on_mac(): _setup_mac(m.data_array)
	else: _setup_vulkan(m.data_array)
	pos_b.clear(); nrm_b.clear(); idx_b.clear()
func _setup_mac(m: PackedByteArray) -> void:
	mac = MacRays.open(rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_LOGICAL_DEVICE, RID(), 0), rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_COMMAND_QUEUE, RID(), 0)); if mac == null: failed = "Metal"; return
	var g := PackedInt32Array(); for k in geos: which[k] = which.size(); g.append(geos[k].size()); for x in geos[k]: g.append(x[2]); g.append(x[3])
	failed = mac.load(pos_b, nrm_b, idx_b, m, g, RayTracing.MAX + 600); if failed != "": push_error("Metal rays: " + failed)
func _setup_vulkan(m: PackedByteArray) -> void:
	var B := RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT | RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT; var hd := "#version 460\n#extension GL_EXT_ray_tracing : require\n" + _src("common"); var src := RDShaderSource.new(); src.source_raygen = hd + _src("raygen"); src.source_miss = hd + _src("miss"); src.source_closest_hit = hd + _src("hit")
	var sp := rd.shader_compile_spirv_from_source(src); failed = sp.compile_error_raygen + sp.compile_error_miss + sp.compile_error_closest_hit; if failed != "": push_error("RT shader: " + failed); return
	sh.trace = rd.shader_create_from_spirv(sp); var ps := RDPipelineShader.new(); ps.shader = sh.trace; var hg := RDHitGroup.new(); hg.closest_hit_shader = ps; pipe = rd.raytracing_pipeline_create([ps], [ps], [hg], 1); sbt = rd.hit_sbt_create(pipe, 1); hr = rd.hit_sbt_range_alloc(sbt, 1); rd.hit_sbt_range_update(sbt, hr, 0, [0])
	@warning_ignore("integer_division")
	bufs.v = rd.vertex_buffer_create(pos_b.size(), pos_b, B); bufs.i = rd.index_buffer_create(idx_b.size() / 4, RenderingDevice.INDEX_BUFFER_FORMAT_UINT32, idx_b, false, B); bufs.n = rd.storage_buffer_create(nrm_b.size(), nrm_b); bufs.ix = rd.storage_buffer_create(idx_b.size(), idx_b); bufs.m = rd.storage_buffer_create(m.size(), m); var total := pos_b.size() / 12
	for k in geos:
		var L: Array[RDAccelerationStructureGeometry] = []
		for g in geos[k]: var a := RDAccelerationStructureGeometry.new(); a.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT; a.vertex_buffer = bufs.v; a.vertex_stride = 12; a.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT; a.vertex_count = total; a.index_buffer = bufs.i; a.index_offset = g[2] * 4; a.index_count = g[3]; L.append(a)
		blas[k] = rd.blas_create(L, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT); rd.blas_build(blas[k])
	tlas = rd.tlas_create(RayTracing.MAX + 600, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT)
func _inst(e: Array) -> RDAccelerationStructureInstance: var n := RDAccelerationStructureInstance.new(); var key: String = e[0]; n.blas = blas[key]; n.transform = e[1]; n.id = first[key]; n.mask = layer.get(key, 1); n.hit_sbt_range = hr; n.flags = RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FACING_CULL_DISABLE_BIT; return n
func _textures(s: Vector2i) -> void:
	for t in tex.values(): rd.free_rid(t)
	tex.clear(); size = s; reset = true; held = {}; var f := RDTextureFormat.new(); f.width = s.x; f.height = s.y; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	for n in ["irr", "ref", "i0", "i1", "r0", "r1", "b0", "b1", "g0", "g1"]: f.format = RenderingDevice.DATA_FORMAT_R32G32_UINT if n[0] == "g" else RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; tex[n] = rd.texture_create(f, RDTextureView.new())

## Which copies of which meshes stand where, scenery first.
func _gather_vulkan(again: bool, new_cells: Dictionary, names: Array, dy: Array) -> void:
	if again:
		for c in new_cells:
			var L: Array[RDAccelerationStructureInstance] = []; for e in new_cells[c]: if blas.has(e[0]): L.append(_inst(e))
			cells[c] = L
		inst.clear(); for c in names: if cells.has(c) and inst.size() + cells[c].size() <= RayTracing.MAX: inst.append_array(cells[c])   # nearest first
		n_static = inst.size()
	inst.resize(n_static); for e in dy: if blas.has(e[0]) and inst.size() < RayTracing.MAX + 590: inst.append(_inst(e))
	rd.tlas_build(tlas, inst)
## The same as plain numbers: twelve for the place, three for mesh, first material and mask.
func _gather_mac(again: bool, new_cells: Dictionary, names: Array, dy: Array) -> Array:
	if again:
		for c in new_cells: cells[c] = _numbers(new_cells[c])
		fixed = [PackedFloat32Array(), PackedInt32Array()]
		for c in names: if cells.has(c) and (fixed[1].size() + cells[c][1].size()) / 3 <= RayTracing.MAX: fixed[0].append_array(cells[c][0]); fixed[1].append_array(cells[c][1])   # nearest first
	var d := _numbers(dy.slice(0, 590)); return [fixed[0] + d[0], fixed[1] + d[1]]
var fixed := []
func _numbers(L: Array) -> Array:
	var at := PackedFloat32Array(); var ids := PackedInt32Array()
	for e in L: if which.has(e[0]): var x: Transform3D = e[1]; var b := x.basis; var o := x.origin; at.append_array([b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, o.x, o.y, o.z]); ids.append_array([which[e[0]], first[e[0]], layer.get(e[0], 1)])
	return [at, ids]

func _render_callback(_t: int, data: RenderData) -> void:
	if _dy.is_empty() or failed != "": return
	if not ready: _setup()
	if failed != "": return
	var rb: RenderSceneBuffersRD = data.get_render_scene_buffers(); var sd := data.get_render_scene_data(); var s := rb.get_internal_size(); if s.x < 8 or not rb.has_texture("forward_clustered", "normal_roughness"): return
	if s != size: _textures(s)
	if frame == 0 and OS.has_environment("RT_DEBUG"): print("RT projection ", sd.get_cam_projection(), " near/far ", sd.get_cam_projection().get_z_near(), " ", sd.get_cam_projection().get_z_far())
	mx.lock(); var dy := _dy; var k := _sky; var again := static_dirty; static_dirty = false; var new_cells := fresh; if again: fresh = {}
	var names := order; mx.unlock()
	var sent := _gather_mac(again, new_cells, names, dy) if mac else []; if mac == null: _gather_vulkan(again, new_cells, names, dy)
	frame += 1; flip = 1 - flip; var cam := sd.get_cam_transform(); var pj := sd.get_cam_projection(); var pv := prev.affine_inverse(); prev = cam; var f := PackedFloat32Array()
	for t: Transform3D in [cam, pv]:
		for c in [t.basis.x, t.basis.y, t.basis.z]: f.append_array([c.x, c.y, c.z, 0.0])
		f.append_array([t.origin.x, t.origin.y, t.origin.z, 1.0])
	f.append_array([pj.x.x, absf(pj.y.y), near_far.x, near_far.y, s.x, s.y, 1.0 / s.x, 1.0 / s.y, k.sun.x, k.sun.y, k.sun.z, 0.011, k.col.r, k.col.g, k.col.b, 1.0 if half else 0.0, k.zn.r, k.zn.g, k.zn.b, maxf(sea, -999.0), k.hz.r, k.hz.g, k.hz.b, float(sea > -INF), k.fog.r, k.fog.g, k.fog.b, k.fog.a, level, frame % 65536, 1.0 if reset else 0.0, 28.0]); var fb := f.to_byte_array(); rd.buffer_update(bufs.cfg, 0, fb.size(), fb)
	var SB := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; var IM := RenderingDevice.UNIFORM_TYPE_IMAGE; var TX := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; var dep := rb.get_depth_layer(0); var nor := rb.get_texture("forward_clustered", "normal_roughness"); var cfg := _u(SB, 15, bufs.cfg); var cs := UniformSetCacheRD
	var trace := func() -> void:
		@warning_ignore("integer_division")
		var us := cs.get_cache(sh.trace, 0, [_u(RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE, 0, tlas), _u(IM, 1, tex.irr), _u(IM, 2, tex.ref), _u(SB, 3, bufs.n), _u(SB, 4, bufs.ix), _u(SB, 5, bufs.m), _u(TX, 6, dep, near), _u(TX, 7, nor, near), cfg]); var L := rd.raytracing_list_begin(); rd.raytracing_list_bind_raytracing_pipeline(L, pipe); rd.raytracing_list_bind_uniform_set(L, us, 0); rd.raytracing_list_trace_rays(L, 0, sbt, (s.x + 1) / 2 if half else s.x, s.y, 1); rd.raytracing_list_end()
	if mac and frame % 20 == 0 and OS.has_environment("RT_DEBUG"): print("RT chip ms %.1f" % mac.ms())
	if mac:   # Godot only takes notes now and draws later. So what lies in these textures is still the last frame, and that is what gets traced
		var now := {cfg = fb, at = sent[0], ids = sent[1], tex = PackedInt64Array([_metal(dep), _metal(nor), _metal(tex.irr), _metal(tex.ref)]), size = s}; var was := held; held = now; if was.is_empty() or was.tex != now.tex: return
		failed = mac.trace(was.cfg, was.at, was.ids, was.tex, s); if failed != "": push_error("Metal rays: " + failed); return
	elif not late: trace.call()
	elif held.is_empty() or held.size != s: trace.call(); held = {size = s}; return
	var o := str(flip); var h := str(1 - flip); _run("temporal", [_u(TX, 0, tex.irr, near), _u(TX, 1, tex.ref, near), _u(TX, 2, tex["i" + h], samp), _u(TX, 3, tex["r" + h], samp), _u(TX, 4, tex["g" + h], near), _u(TX, 5, dep, near), _u(IM, 6, tex["i" + o]), _u(IM, 7, tex["r" + o]), _u(IM, 8, tex["g" + o]), _u(TX, 9, nor, near), cfg]); reset = false
	var a: RID = tex["i" + o]; for i in (3 if level == 1 else 4): var b: RID = tex.b0 if i % 2 == 0 else tex.b1; _run("blur", [_u(TX, 0, a, near), _u(TX, 1, tex["g" + o], near), _u(IM, 3, b), cfg], PackedInt32Array([1 << i, 0, 0, 0]).to_byte_array()); a = b
	_run("composite", [_u(IM, 0, rb.get_color_layer(0)), _u(TX, 1, a, near), _u(TX, 2, tex["r" + o], near), _u(TX, 3, tex["g" + o], near), cfg])
	if late and mac == null: trace.call()
func _metal(r: RID) -> int: return rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_TEXTURE, r, 0)
func _run(n: String, u: Array, pc := PackedByteArray()) -> void:
	var us := UniformSetCacheRD.get_cache(sh[n], 0, u); var L := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(L, cp[n]); rd.compute_list_bind_uniform_set(L, us, 0); if pc: rd.compute_list_set_push_constant(L, pc, pc.size())
	@warning_ignore("integer_division")
	rd.compute_list_dispatch(L, (size.x + 7) / 8, (size.y + 7) / 8, 1); rd.compute_list_end()
func release() -> void:
	if rd == null: return
	for x in tex.values() + [tlas] + blas.values() + [sbt, pipe] + cp.values() + sh.values() + bufs.values() + [samp, near]: if x is RID and x.is_valid(): rd.free_rid(x)
	tex.clear(); blas.clear(); mac = null; failed = "released"
