class_name Between
extends Node
## Frame generation for every graphics card. The world is drawn, painted and moved only every second to fourth time, into a picture of its own.
## In between the last painting is moved to where you look now, which takes one light shader, and the HUD is drawn on top as always.
## Nothing in the world may move in between: the engine measures motion from one frame to the next, and upscaling needs it. So World._process asks `step`.
## See "Frame generation" in docs/rendering/frames.md.

var w: World; var n := 1   ## pictures shown for each one drawn. 1: off, and nothing here exists
var sub: SubViewport; var eye: Camera3D; var sheet: CanvasLayer; var mat: ShaderMaterial; var fx: Flow
var _k := 0; var _sum := 0.0; var _since := 0.0; var _span := 0.016; var fresh := true
var _at := Transform3D.IDENTITY; var _was := Transform3D.IDENTITY; var _hub := Vector3.ZERO; var _hub_was := Vector3.ZERO
var _look := Basis.IDENTITY; var _look_was := Basis.IDENTITY; var _yaw := 0.0; var _carry := 0.0   ## where the mouse points at each painting, and how far the world's last step turned that along: in a vehicle
var pace := Pace.new(); var _last := 0; var _asked := 0   ## when the last drawn picture was begun, in µs, and the options it is all measured with

func _ready() -> void:
	process_priority = 90; Settings.changed.connect(_opts); _opts()
func _exit_tree() -> void: _off(false)
func _opts() -> void:
	var h: int = Settings.v.hash(); if h != _asked: _asked = h; pace.reset(Settings.rests)   # a rest changes no option
	var to: int = 1 if w.title or DisplayServer.get_name() == "headless" else 1 + Settings.made()
	if to != n: _last = 0
	if to > 1 and sub == null: _on()
	elif to < 2: _off()
	n = to; _k = n; Settings.shown = n
	if n > 1: Settings.view(sub)

func _on() -> void:
	var root := get_viewport(); sub = SubViewport.new(); sub.world_3d = root.find_world_3d(); sub.render_target_update_mode = SubViewport.UPDATE_DISABLED; sub.audio_listener_enable_3d = false; sub.gui_disable_input = true; sub.handle_input_locally = false; sub.size = wide(root.size); add_child(sub)
	eye = Camera3D.new(); sub.add_child(eye); eye.current = true; fx = Flow.new(); eye.compositor = Compositor.new(); w.post_layer.reparent(sub)
	sheet = CanvasLayer.new(); sheet.layer = 0; add_child(sheet); var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; mat = ShaderMaterial.new(); mat.shader = load("res://shaders/between.gdshader"); r.material = mat; sheet.add_child(r)
	mat.set_shader_parameter("pic", sub.get_texture()); root.disable_3d = true; Settings.scene = sub; Settings.world_ms = 0.0; _was = Transform3D.IDENTITY; _span = 0.016
func _off(back := true) -> void:
	if sub == null: return
	Settings.scene = null; Settings.shown = 1; if is_inside_tree(): get_viewport().disable_3d = false
	if back and w.post_layer.get_parent() == sub: w.post_layer.reparent(w)
	mat.set_shader_parameter("flow", null); fx.tex.texture_rd_rid = RID(); RenderingServer.call_on_render_thread(fx.release); sheet.queue_free(); sub.queue_free(); sub = null; eye = null; fx = null

## The painting is a little wider than the window, so that there is something to show when you turn.
static func wide(s: Vector2i) -> Vector2i: return Vector2i(s.x + 2 * ceili(s.x * 0.03), s.y)
## From the middle of the window to the middle of the painting, for whoever tells the brush where something is.
func across(x: float) -> float: return x if n < 2 else 0.5 + (x - 0.5) * get_viewport().size.x / float(sub.size.x)

## Whether the world moves on in this frame, and by how much. Below 0: only the view does.
func step(dt: float) -> float:
	if n < 2:
		if Settings.v.gen > 0: _judge()   # resting: it is still watched
		return dt
	_sum += dt; _k += 1; w.player.gamepad.turn(dt); if sub.size != wide(get_viewport().size): _k = n
	fresh = _k >= n; if not fresh: return -1.0
	_k = 0; _judge(); _yaw = w.player.yaw; var all := _sum; _sum = 0.0; return all
## Once for each drawn picture, by the clock on the wall: `dt` is slowed and hurried by `Engine.time_scale`. See `Pace`.
func _judge() -> void:
	if w.director or w.title or Warm.up or Settings.temp or Settings.away or Settings.calm or Settings.trying or (n < 2) != Settings.rests or DisplayServer.get_name() == "headless": pace.pause(); _last = 0; return
	if pace.resting != Settings.rests: pace.reset(Settings.rests)   # a changed option has ended it, or it began in the world before
	var now := Time.get_ticks_usec(); var ms := (now - _last) / 1000.0; var first := _last == 0; _last = now; if first: return
	var hz := DisplayServer.screen_get_refresh_rate(); var beat := 1000.0 / (hz if hz > 0.0 else 60.0); var capped := Engine.max_fps > 0 and 1000.0 / Engine.max_fps > beat; if capped: beat = 1000.0 / Engine.max_fps
	var want := 1 + int(Settings.v.gen); var took := Settings.world_ms if n > 1 else RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	var say := pace.feed(ms, want, beat, took, capped); if say == 0: return
	var why := ""
	if say == 1: why = "drawn every %.1f ms, the screen wants %d pictures in %.1f ms" % [pace.seen, want, want * beat] if pace.seen > (want + 0.5) * beat else "the world takes %.1f ms, the frame rate limit gives a picture %.1f ms" % [pace.world, beat]
	Settings.rest.call_deferred(say == 1, why)   # it frees nodes that this frame still uses
## After everything has moved: either the world is drawn once more, or the last painting follows the eye.
func _process(dt: float) -> void:
	if n < 2: return
	_clock()
	var c := get_viewport().get_camera_3d(); if c == null: return
	if fresh: _draw(c, dt)
	else: _follow(c, dt)
func _draw(c: Camera3D, dt: float) -> void:
	var size := wide(get_viewport().size); if sub.size != size: sub.size = size
	_span = maxf(_since + dt, 0.001); _since = 0.0; _was = _at; _at = c.global_transform; var p := w.player; _carry = angle_difference(_yaw, p.yaw); _look_was = _look; _look = Basis.from_euler(Vector3(p.pitch, p.yaw, 0)); _hub_was = _hub; _hub = p.view.hub(_at.origin)
	if _was.origin.distance_to(_at.origin) > 6.0 or absf(_carry) > 0.5: _was = _at; _look_was = _look; _hub_was = _hub; _carry = 0.0   # a jump, not a movement
	eye.global_transform = _at; eye.fov = c.fov; eye.near = c.near; eye.far = c.far; eye.keep_aspect = c.keep_aspect; eye.cull_mask = c.cull_mask; eye.environment = c.environment; eye.attributes = c.attributes
	var list: Array = c.compositor.compositor_effects.duplicate() if c.compositor else []; list.append(fx); if eye.compositor.compositor_effects != list: eye.compositor.compositor_effects = list
	@warning_ignore("integer_division")
	var proj := eye.get_camera_projection(); fx.now(_at, Vector2(1.0 / proj.x.x, 1.0 / proj.y.y), Vector2(c.near, 1.0 / c.far), (size + Vector2i.ONE) / 2); sub.render_target_update_mode = SubViewport.UPDATE_ONCE; mat.set_shader_parameter("ahead", 0.0); mat.set_shader_parameter("part", float(get_viewport().size.x) / size.x)
func _follow(c: Camera3D, dt: float) -> void:
	if not fx.tex.texture_rd_rid.is_valid(): return   # nothing noted yet: the last painting stays
	if mat.get_shader_parameter("flow") == null: mat.set_shader_parameter("flow", fx.tex)
	_since += dt; var k := minf(_since / _span, 1.0); var now := ahead(_was, _at, k); var guess := now; var p := w.player
	if p.view.steers():   # what the mouse did since is known. Only what the ground and the vehicle do is a guess
		var free := Transform3D(_at.basis * _look.inverse(), Vector3.ZERO); var tilt := ahead(Transform3D(_was.basis * _look_was.inverse(), Vector3.ZERO), free, k).basis
		var to := tilt * Basis.from_euler(Vector3(p.pitch, p.yaw + _carry * k, 0)); now = Transform3D(to.orthonormalized(), _hub + (_hub - _hub_was) * k + to * _at.basis.inverse() * (_at.origin - _hub))
	c.global_transform = now; w.drift(); mat.set_shader_parameter("ahead", maxf(k, 0.001)); mat.set_shader_parameter("turn", Projection(now.affine_inverse() * _at)); mat.set_shader_parameter("guess", Projection(guess.affine_inverse() * _at)); mat.set_shader_parameter("lens", Vector4(fx.lens.x, fx.lens.y, fx.lens.x, fx.lens.y))
## Graphics time of the last drawn world, in ms, 0 where the driver does not tell. The engine loses it: times arrive some frames later, and it only
## keeps those of pictures drawn in that very frame.
func _clock() -> void:
	var rd := RenderingServer.get_rendering_device(); if rd == null: return
	var id := str(sub.get_viewport_rid().get_id()); var from := -1
	for i in rd.get_captured_timestamps_count():
		var k := rd.get_captured_timestamp_name(i); if not k.ends_with(id): continue
		if k.begins_with("vp_begin_"): from = rd.get_captured_timestamp_gpu_time(i)
		elif from >= 0 and k.begins_with("vp_end_"): Settings.world_ms = maxf(0.0, (rd.get_captured_timestamp_gpu_time(i) - from) / 1e6)
## Goes on as from `a` to `b`, by a share of that way.
static func ahead(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var q := (b.basis.get_rotation_quaternion() * a.basis.get_rotation_quaternion().inverse()).normalized(); if q.w < 0.0: q = -q
	return Transform3D(Basis(Quaternion.IDENTITY.slerp(q, k)) * b.basis, b.origin + (b.origin - a.origin) * k)

## Notes how far away everything is and how far it moved, right after the world is drawn.
class Flow extends CompositorEffect:
	var tex := Texture2DRD.new(); var lens := Vector2.ONE; var _sh := RID(); var _pipe := RID(); var _rid := RID(); var _near := RID(); var _size := Vector2i.ZERO; var _args := []; var _old := []
	func _init() -> void: effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT; needs_motion_vectors = true; access_resolved_depth = true
	func now(at: Transform3D, l: Vector2, clip: Vector2, size: Vector2i) -> void: lens = l; _args = [at, l, clip, size]
	func _render_callback(_t: int, data: RenderData) -> void:
		var rd := RenderingServer.get_rendering_device(); var rb: RenderSceneBuffersRD = data.get_render_scene_buffers(); if rd == null or rb == null or _args.is_empty(): return
		var dep := rb.get_depth_layer(0); var mot := rb.get_velocity_texture(); if not dep.is_valid() or not mot.is_valid(): return
		if not _pipe.is_valid():
			_sh = rd.shader_create_from_spirv((load("res://shaders/between.glsl") as RDShaderFile).get_spirv()); _pipe = rd.compute_pipeline_create(_sh); var st := RDSamplerState.new(); _near = rd.sampler_create(st)
		if _args[3] != _size: _make(rd, _args[3])
		var old := _old if _old else _args; _old = _args; var f := PackedFloat32Array(); var b: Transform3D = (old[0] as Transform3D).affine_inverse() * (_args[0] as Transform3D)
		for c in [b.basis.x, b.basis.y, b.basis.z]: f.append_array([c.x, c.y, c.z, 0.0])
		f.append_array([b.origin.x, b.origin.y, b.origin.z, 1.0, _args[1].x, _args[1].y, old[1].x, old[1].y, _args[2].x, _args[2].y, 0.0, 0.0]); var push := f.to_byte_array(); push.append_array(PackedInt32Array([_size.x, _size.y, 0, 0]).to_byte_array())
		var u := []; for q in [[0, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_near, dep]], [1, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_near, mot]], [2, RenderingDevice.UNIFORM_TYPE_IMAGE, [_rid]]]:
			var x := RDUniform.new(); x.binding = q[0]; x.uniform_type = q[1]; for i in q[2]: x.add_id(i)
			u.append(x)
		@warning_ignore("integer_division")
		var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pipe); rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(_sh, 0, u), 0); rd.compute_list_set_push_constant(l, push, push.size()); rd.compute_list_dispatch(l, (_size.x + 7) / 8, (_size.y + 7) / 8, 1); rd.compute_list_end()
	func _make(rd: RenderingDevice, s: Vector2i) -> void:
		var o := _rid; _size = s; var f := RDTextureFormat.new(); f.width = s.x; f.height = s.y; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		_rid = rd.texture_create(f, RDTextureView.new()); tex.texture_rd_rid = _rid; if o.is_valid(): rd.free_rid(o)
	func release() -> void:
		var rd := RenderingServer.get_rendering_device(); for r in [_rid, _pipe, _sh, _near]: if r.is_valid(): rd.free_rid(r)
		_rid = RID(); _pipe = RID(); _sh = RID(); _near = RID(); _size = Vector2i.ZERO
