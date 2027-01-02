extends CompositorEffect
## Finds broken pixels: not a number, endless or below zero. Paints them loud magenta and counts them, before glow and the
## painting could smear one of them over half the picture. Used by `--shot blink`, see tests/blink.sh.

const CODE := "#version 450
layout(local_size_x = 8, local_size_y = 8) in; layout(set = 0, binding = 0, rgba16f) uniform image2D c; layout(set = 0, binding = 1, std430) buffer N { uint n; uint at; };
void main() { ivec2 q = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(q, imageSize(c)))) return; vec4 v = imageLoad(c, q); uvec3 b = floatBitsToUint(v.rgb) & 0x7f800000u;
	if (any(equal(b, uvec3(0x7f800000u))) || any(lessThan(v.rgb, vec3(-0.001)))) { atomicAdd(n, 1u); at = uint(q.x) | uint(q.y) << 16; imageStore(c, q, vec4(900.0, 0.0, 900.0, 1.0)); } }"
var rd: RenderingDevice; var sh: RID; var pipe: RID; var buf: RID; var found := 0; var spot := Vector2i.ZERO
func _init(when := EFFECT_CALLBACK_TYPE_POST_TRANSPARENT) -> void: effect_callback_type = when
func _render_callback(_t: int, data: RenderData) -> void:
	if rd == null:
		rd = RenderingServer.get_rendering_device(); var s := RDShaderSource.new(); s.source_compute = CODE; var sp := rd.shader_compile_spirv_from_source(s); if sp.compile_error_compute != "": printerr(sp.compile_error_compute); return
		sh = rd.shader_create_from_spirv(sp); pipe = rd.compute_pipeline_create(sh); buf = rd.storage_buffer_create(8, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]))
	if not pipe.is_valid(): return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD; var z := b.get_internal_size(); if z.x == 0: return
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = 0; u.add_id(b.get_color_layer(0)); var o := RDUniform.new(); o.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; o.binding = 1; o.add_id(buf)
	@warning_ignore("integer_division")
	var set_ := UniformSetCacheRD.get_cache(sh, 0, [u, o]); var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, pipe); rd.compute_list_bind_uniform_set(l, set_, 0); rd.compute_list_dispatch(l, (z.x + 7) / 8, (z.y + 7) / 8, 1); rd.compute_list_end()
## Broken pixels since the last call. Stalls the graphics card, for tests only.
func take() -> int:
	if rd == null or not buf.is_valid(): return -1
	var d := [0]; RenderingServer.call_on_render_thread(func(): var q := rd.buffer_get_data(buf); d[0] = q.decode_u32(0); spot = Vector2i(q.decode_u16(4), q.decode_u16(6)); rd.buffer_update(buf, 0, 8, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]))); RenderingServer.force_sync(); return d[0]
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd: for r in [pipe, sh, buf]: if r.is_valid(): rd.free_rid(r)
